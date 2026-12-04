extends RefCounted
class_name WuxiaEnemyAI

## 《青溪寒刃》M5 智能战术敌方战斗 AI 与武学决策引擎
## - 完整多行动 AP 决策循环（绝不浪费剩余 AP；支持 逃离险地 + 走位绕障 + 连招/辅助）
## - 地形与地表连锁意识（主动躲避火海/毒瘴；护院泼酒 -> 弩手火箭焚酒/打碎酒坛燃火海；拱桥震落青溪）
## - 拱桥瓶颈破堵寻路器（多角度侧翼 + 桥面三车道偏移 z=-1.5/0/+1.5，杜绝桥上互卡跳过回合）
## - 四大差异化敌方原型 + 激怒平民兜底 AI（boss_commander / vanguard_bruiser / skirmisher_alchemist / tactical_archer / provoked_civilian）
## - 100% 尊重主角【留步反撩】反击架势，附完整镜头跟拍、角色台词、VFX、SFX、震屏与战报

const FALLBACK_CIVILIAN_MOVES: Dictionary = {
	"_civ_punch": {
		"name": "搏命乱拳",
		"ap": 1,
		"qi": 0,
		"cd": 0,
		"range": 2.3,
		"dmg": 10,
		"poise_dmg": 8,
		"knockback": 0.0,
		"type": "attack",
		"enemy_only": true,
	},
	"_civ_throw_stone": {
		"name": "掷石驱敌",
		"ap": 1,
		"qi": 0,
		"cd": 1,
		"range": 6.5,
		"dmg": 7,
		"poise_dmg": 6,
		"knockback": 0.0,
		"type": "attack",
		"ranged": true,
		"enemy_only": true,
	},
}

const ARCH_BRIDGE_LANES: Array[float] = [0.0, -1.5, 1.5, -2.0, 2.0]
const ARCHER_BRIDGE_VANTAGE_XS: Array[float] = [2.4, 1.1, -0.2, -1.6, -3.2, -4.6]


static func get_enemy_archetype(enemy, data: Dictionary) -> String:
	if enemy == null:
		return "vanguard_bruiser"
	var uid: String = String(enemy.unit_id)
	var enemies_arr: Array = data.get("enemies", [])
	for item in enemies_arr:
		if item is Dictionary:
			var ed: Dictionary = item as Dictionary
			if String(ed.get("id", "")) == uid:
				var arch: String = String(ed.get("ai_archetype", ""))
				if not arch.is_empty():
					return arch
	if enemy is Object and (enemy as Object).has_meta("ai_archetype"):
		var meta_arch: String = String((enemy as Object).get_meta("ai_archetype"))
		if not meta_arch.is_empty():
			return meta_arch
	if bool(enemy.is_boss):
		return "boss_commander"
	if float(enemy.atk_range) >= 5.0:
		return "tactical_archer"
	var m_ids: Array = enemy.move_ids if ("move_ids" in enemy) else []
	if bool(enemy.is_npc) or m_ids.is_empty():
		return "provoked_civilian"
	return "vanguard_bruiser"


static func get_enemy_moves_for(enemy, data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if enemy == null:
		return out
	var raw_ids: Array = []
	if "move_ids" in enemy and enemy.move_ids is Array and not (enemy.move_ids as Array).is_empty():
		raw_ids = enemy.move_ids as Array
	else:
		var uid: String = String(enemy.unit_id)
		var enemies_arr: Array = data.get("enemies", [])
		for item in enemies_arr:
			if item is Dictionary and String((item as Dictionary).get("id", "")) == uid:
				raw_ids = (item as Dictionary).get("moves", [])
				break
	var moves_db: Dictionary = data.get("moves", {})
	for m in raw_ids:
		var mid: String = String(m)
		if moves_db.has(mid) or FALLBACK_CIVILIAN_MOVES.has(mid):
			if not out.has(mid):
				out.append(mid)
	if out.is_empty():
		out.append("_civ_punch")
		out.append("_civ_throw_stone")
	return out


static func _get_move_def(mid: String, data: Dictionary, enemy) -> Dictionary:
	var moves_db: Dictionary = data.get("moves", {})
	if moves_db.has(mid):
		return (moves_db[mid] as Dictionary).duplicate()
	if FALLBACK_CIVILIAN_MOVES.has(mid):
		var d: Dictionary = (FALLBACK_CIVILIAN_MOVES[mid] as Dictionary).duplicate()
		if mid == "_civ_punch" and enemy != null:
			d["dmg"] = maxi(7, int(round(float(enemy.base_dmg) * 0.72)))
		return d
	return {}


static func run_enemy_turn(
	scene: Node,
	enemy,
	party: Array,
	enemies: Array,
	data: Dictionary,
	tactics,
	surface_grid,
	combat_vfx,
	sfx,
	cam: Camera3D,
	buildings: Array,
	allow_indoors: bool,
	fast_mode: bool = false
) -> Dictionary:
	var summary: Dictionary = {
		"enemy_id": String(enemy.unit_id) if enemy != null else "",
		"archetype": "",
		"actions": [],
		"ap_spent": 0,
		"skills_used": [],
		"moved_m": 0.0,
		"dmg_dealt": 0,
	}
	if enemy == null or not bool(enemy.alive) or not _battle_still_active(scene):
		return summary

	var archetype: String = get_enemy_archetype(enemy, data)
	summary["archetype"] = archetype
	var move_list: Array[String] = get_enemy_moves_for(enemy, data)
	var space: PhysicsDirectSpaceState3D = _get_space(scene)
	var all_units: Array = []
	for p in party:
		all_units.append(p)
	for e in enemies:
		if not all_units.has(e):
			all_units.append(e)

	_set_focus(scene, (enemy.position as Vector3) + Vector3(0.0, 1.30, 0.0))
	await _pause(scene, 0.02 if fast_mode else 0.28)
	if not bool(enemy.alive) or not _battle_still_active(scene):
		return summary

	var max_actions: int = 3
	var actions_taken: int = 0
	var escaped_hazard: bool = false
	var pure_moves_taken: int = 0
	var barked_this_turn: bool = false
	var casts_this_turn: Dictionary = {}

	while int(enemy.ap) > 0 and bool(enemy.alive) and actions_taken < max_actions:
		if not _battle_still_active(scene):
			break
		var living_heroes: Array = _get_living_units(party)
		if living_heroes.is_empty():
			break

		var acted_this_step: bool = false

		# ── STEP 1: HAZARD ESCAPE CHECK (Fire / Poison Surface Awareness) ──
		var cur_surf: String = _get_surface_at(surface_grid, enemy.position as Vector3)
		if not escaped_hazard and (cur_surf == "fire" or cur_surf == "poison") and int(enemy.ap) >= 1:
			var has_immediate_kill: bool = _has_lethal_cast_in_place(enemy, living_heroes, move_list, data, surface_grid, casts_this_turn)
			var keep_for_kill: bool = has_immediate_kill and int(enemy.hp) > 26 and int(enemy.ap) <= 2
			if not keep_for_kill:
				var esc_choice: Dictionary = _find_hazard_escape(
					enemy, living_heroes, move_list, data, archetype,
					tactics, surface_grid, space, buildings, all_units, party, allow_indoors
				)
				if not esc_choice.is_empty():
					escaped_hazard = true
					if String(esc_choice.get("kind", "")) == "leap":
						var leap_mid: String = String(esc_choice["mid"])
						var leap_pos: Vector3 = esc_choice["target_pos"] as Vector3
						var leap_res: Dictionary = await _execute_enemy_skill(
							scene, enemy, leap_mid, leap_pos, null,
							party, enemies, data, surface_grid, combat_vfx, sfx, space,
							fast_mode, barked_this_turn
						)
						if bool(leap_res.get("barked", false)):
							barked_this_turn = true
						casts_this_turn[leap_mid] = int(casts_this_turn.get(leap_mid, 0)) + 1
						_accumulate_summary(summary, leap_res, "hazard_leap", leap_mid)
						actions_taken += 1
						acted_this_step = true
					elif String(esc_choice.get("kind", "")) == "move":
						if not barked_this_turn:
							enemy.show_bark("先撤出这片险地！" if cur_surf == "fire" else "快退开毒瘴！", 2.0, Color(1.0, 0.78, 0.50))
							barked_this_turn = true
						var m_res: Dictionary = await _execute_move_path(
							scene, enemy, esc_choice["path"] as Dictionary, tactics, surface_grid, sfx, cam, fast_mode, party
						)
						_accumulate_move_summary(summary, m_res, "hazard_escape")
						actions_taken += 1
						acted_this_step = true

		if acted_this_step:
			_refresh_scene_ui(scene)
			await _pause(scene, 0.02 if fast_mode else 0.24)
			continue

		# ── STEP 2: UNIFIED UTILITY EVALUATION ACROSS ALL LEGAL ACTIONS ──
		var best_action: Dictionary = _choose_best_action(
			enemy, archetype, move_list, living_heroes, party, enemies,
			data, tactics, surface_grid, space, buildings, all_units, allow_indoors,
			casts_this_turn, pure_moves_taken
		)
		var kind: String = String(best_action.get("kind", "wait"))
		if kind == "wait" or float(best_action.get("score", -999.0)) <= 1.0:
			break

		# ── STEP 3: EXECUTE CHOSEN TACTICAL ACTION ──
		if kind == "skill":
			var mid: String = String(best_action["mid"])
			var t_pos: Vector3 = best_action["target_pos"] as Vector3
			var t_unit = best_action.get("target_unit", null)
			var s_res: Dictionary = await _execute_enemy_skill(
				scene, enemy, mid, t_pos, t_unit,
				party, enemies, data, surface_grid, combat_vfx, sfx, space,
				fast_mode, barked_this_turn
			)
			if bool(s_res.get("barked", false)):
				barked_this_turn = true
			casts_this_turn[mid] = int(casts_this_turn.get(mid, 0)) + 1
			_accumulate_summary(summary, s_res, "skill", mid)
			actions_taken += 1

		elif kind == "move_then_skill":
			var path_d: Dictionary = best_action["path"] as Dictionary
			var m_res2: Dictionary = await _execute_move_path(
				scene, enemy, path_d, tactics, surface_grid, sfx, cam, fast_mode, party
			)
			_accumulate_move_summary(summary, m_res2, "tactical_approach")
			if not bool(enemy.alive) or not _battle_still_active(scene):
				break
			var mid2: String = String(best_action["mid"])
			var mv2: Dictionary = _get_move_def(mid2, data, enemy)
			var ap_need2: int = int(mv2.get("ap", 1))
			var t_unit2 = best_action.get("target_unit", null)
			var t_pos2: Vector3 = best_action["target_pos"] as Vector3
			if t_unit2 != null and bool(t_unit2.alive):
				t_pos2 = t_unit2.position as Vector3
			var eff_r2: float = _effective_skill_range(enemy.position as Vector3, t_pos2, mv2)
			var dist2: float = _flat_dist(enemy.position as Vector3, t_pos2)
			var mtype2: String = String(mv2.get("type", "attack"))
			var can_now: bool = (int(enemy.ap) >= ap_need2) and (mtype2 in ["self_stance", "ally_buff"] or dist2 <= eff_r2 + 0.95)
			if can_now and (t_unit2 == null or bool(t_unit2.alive)):
				await _pause(scene, 0.02 if fast_mode else 0.14)
				var s_res2: Dictionary = await _execute_enemy_skill(
					scene, enemy, mid2, t_pos2, t_unit2,
					party, enemies, data, surface_grid, combat_vfx, sfx, space,
					fast_mode, barked_this_turn
				)
				if bool(s_res2.get("barked", false)):
					barked_this_turn = true
				casts_this_turn[mid2] = int(casts_this_turn.get(mid2, 0)) + 1
				_accumulate_summary(summary, s_res2, "combo_skill", mid2)
			actions_taken += 1

		elif kind == "move":
			var path_m: Dictionary = best_action["path"] as Dictionary
			var move_tag: String = String(best_action.get("reason", "reposition"))
			if not barked_this_turn and move_tag == "civilian_flee":
				enemy.show_bark("救命啊！快逃！", 2.0, Color(0.96, 0.88, 0.66))
				barked_this_turn = true
			var m_res3: Dictionary = await _execute_move_path(
				scene, enemy, path_m, tactics, surface_grid, sfx, cam, fast_mode, party
			)
			_accumulate_move_summary(summary, m_res3, move_tag)
			pure_moves_taken += 1
			actions_taken += 1

		_refresh_scene_ui(scene)
		if int(enemy.ap) > 0 and bool(enemy.alive) and actions_taken < max_actions:
			await _pause(scene, 0.02 if fast_mode else 0.30)

	return summary


# ==============================================================================
# UTILITY DECISION ENGINE
# ==============================================================================

static func _choose_best_action(
	enemy,
	archetype: String,
	move_list: Array[String],
	living_heroes: Array,
	party: Array,
	enemies: Array,
	data: Dictionary,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	allow_indoors: bool,
	casts_this_turn: Dictionary,
	pure_moves_taken: int
) -> Dictionary:
	var best: Dictionary = {"kind": "wait", "score": 0.0}
	var e_pos: Vector3 = enemy.position as Vector3
	var cur_ap: int = int(enemy.ap)
	var living_allies: Array = _get_living_units(enemies)
	var team_has_fire: bool = _team_has_fire_skill(living_allies, data)
	var nearest_hero = _find_nearest_unit(e_pos, living_heroes)
	var nearest_hero_dist: float = _flat_dist(e_pos, nearest_hero.position as Vector3) if nearest_hero != null else 999.0

	# 1. Evaluate ALL direct skills castable from current position
	for mid in move_list:
		var mv: Dictionary = _get_move_def(mid, data, enemy)
		if mv.is_empty():
			continue
		if not _can_use_skill_now(enemy, mid, mv, casts_this_turn):
			continue
		var mtype: String = String(mv.get("type", "attack"))

		if mtype == "ally_buff":
			var cand_buff: Dictionary = _score_ally_buff(enemy, mid, mv, living_allies, living_heroes, e_pos)
			if float(cand_buff.get("score", -999.0)) > float(best["score"]):
				best = cand_buff

		elif mtype == "self_stance":
			var cand_stance: Dictionary = _score_self_stance(enemy, mid, mv, living_heroes, e_pos)
			if float(cand_stance.get("score", -999.0)) > float(best["score"]):
				best = cand_stance

		elif mtype == "ally":
			var cand_heal: Dictionary = _score_ally_heal(enemy, mid, mv, living_allies, e_pos)
			if float(cand_heal.get("score", -999.0)) > float(best["score"]):
				best = cand_heal

		elif mtype == "leap":
			var cand_leap: Dictionary = _score_tactical_leap(
				enemy, mid, mv, living_heroes, move_list, data, archetype,
				tactics, surface_grid, space, buildings, all_units, allow_indoors
			)
			if float(cand_leap.get("score", -999.0)) > float(best["score"]):
				best = cand_leap

		elif mtype == "area":
			var cand_area: Dictionary = _score_area_skill(
				enemy, mid, mv, living_heroes, living_allies, e_pos, surface_grid, team_has_fire
			)
			if float(cand_area.get("score", -999.0)) > float(best["score"]):
				best = cand_area

		elif mtype == "attack":
			for hero in living_heroes:
				var h_pos: Vector3 = hero.position as Vector3
				var eff_rng: float = _effective_skill_range(e_pos, h_pos, mv)
				if _flat_dist(e_pos, h_pos) <= eff_rng + 0.65:
					var sc: float = _score_attack_target(
						enemy, hero, mid, mv, e_pos, living_heroes, living_allies,
						surface_grid, space, archetype
					)
					if sc > float(best["score"]):
						best = {
							"kind": "skill",
							"score": sc,
							"mid": mid,
							"target_unit": hero,
							"target_pos": h_pos,
							"reason": "direct_attack",
						}

	# 2. Evaluate MOVE-THEN-SKILL combinations (approach / flank / bridge high-ground -> cast!)
	if cur_ap >= 2:
		var occ: Array[Vector3] = _build_occupied_positions(all_units, enemy)
		for mid in move_list:
			var mv: Dictionary = _get_move_def(mid, data, enemy)
			if mv.is_empty():
				continue
			var ap_c: int = int(mv.get("ap", 1))
			var move_ap_budget: int = cur_ap - ap_c
			if move_ap_budget <= 0:
				continue
			if not _can_use_skill_with_budget(enemy, mid, mv, ap_c, casts_this_turn):
				continue
			var mtype: String = String(mv.get("type", "attack"))

			if mtype == "attack":
				var is_ranged: bool = _is_ranged_move(mv)
				for hero in living_heroes:
					var h_pos: Vector3 = hero.position as Vector3
					var cur_eff_rng: float = _effective_skill_range(e_pos, h_pos, mv)
					var cur_d: float = _flat_dist(e_pos, h_pos)
					# Skip move+attack if already comfortably in range (unless ranged unit wants to step away from melee or grab high ground)
					if cur_d <= cur_eff_rng + 0.55 and not (is_ranged and nearest_hero_dist < 3.4):
						continue
					var approach: Dictionary = _find_best_approach_for_skill(
						enemy, hero.position as Vector3, mv, move_ap_budget, archetype,
						tactics, surface_grid, space, buildings, all_units, party, occ, allow_indoors
					)
					if approach.is_empty():
						continue
					var land_pos: Vector3 = approach["land_pos"] as Vector3
					var sc_from_land: float = _score_attack_target(
						enemy, hero, mid, mv, land_pos, living_heroes, living_allies,
						surface_grid, space, archetype
					)
					var move_cost_ap: int = int((approach["path"] as Dictionary).get("ap_cost", 1))
					var opp_pen: float = _calc_enemy_opp_penalty(e_pos, land_pos, living_heroes)
					var combo_sc: float = sc_from_land - float(move_cost_ap) * 6.0 - opp_pen
					if is_ranged and (land_pos.y - e_pos.y) >= 0.35:
						combo_sc += 12.0
					if combo_sc > float(best["score"]):
						best = {
							"kind": "move_then_skill",
							"score": combo_sc,
							"mid": mid,
							"target_unit": hero,
							"target_pos": h_pos,
							"path": approach["path"],
							"reason": "approach_and_attack",
						}

			elif mtype == "area":
				var area_pts: Array[Vector3] = _sample_area_aim_points(living_heroes, float(mv.get("surface_radius", 2.4)))
				for aim_p in area_pts:
					var cur_eff_r: float = _effective_skill_range(e_pos, aim_p, mv)
					if _flat_dist(e_pos, aim_p) <= cur_eff_r + 0.55:
						continue
					var approach_a: Dictionary = _find_best_approach_for_skill(
						enemy, aim_p, mv, move_ap_budget, archetype,
						tactics, surface_grid, space, buildings, all_units, party, occ, allow_indoors
					)
					if approach_a.is_empty():
						continue
					var land_a: Vector3 = approach_a["land_pos"] as Vector3
					var area_sc: float = _score_area_point(enemy, mid, mv, aim_p, living_heroes, living_allies, surface_grid, team_has_fire)
					var move_ap_a: int = int((approach_a["path"] as Dictionary).get("ap_cost", 1))
					var opp_a: float = _calc_enemy_opp_penalty(e_pos, land_a, living_heroes)
					var combo_a: float = area_sc - float(move_ap_a) * 6.5 - opp_a
					if combo_a > float(best["score"]):
						best = {
							"kind": "move_then_skill",
							"score": combo_a,
							"mid": mid,
							"target_unit": null,
							"target_pos": aim_p,
							"path": approach_a["path"],
							"reason": "approach_and_area",
						}

			elif mtype == "ally":
				# Allow moving to heal a critically injured Boss or teammate!
				for ally in living_allies:
					if ally == enemy:
						continue
					var a_ratio: float = float(ally.hp) / float(maxi(1, int(ally.max_hp)))
					var thresh: float = 0.62 if bool(ally.is_boss) else 0.50
					if a_ratio >= thresh:
						continue
					var a_pos: Vector3 = ally.position as Vector3
					if _flat_dist(e_pos, a_pos) <= float(mv.get("range", 4.0)) + 0.55:
						continue
					var approach_h: Dictionary = _find_best_approach_for_skill(
						enemy, a_pos, mv, move_ap_budget, archetype,
						tactics, surface_grid, space, buildings, all_units, party, occ, allow_indoors
					)
					if approach_h.is_empty():
						continue
					var move_ap_h: int = int((approach_h["path"] as Dictionary).get("ap_cost", 1))
					var heal_sc: float = 62.0 + (1.0 - a_ratio) * 55.0 + (22.0 if bool(ally.is_boss) else 0.0) - float(move_ap_h) * 8.0
					if heal_sc > float(best["score"]):
						best = {
							"kind": "move_then_skill",
							"score": heal_sc,
							"mid": mid,
							"target_unit": ally,
							"target_pos": a_pos,
							"path": approach_h["path"],
							"reason": "approach_and_heal",
						}

	# 3. Pure Tactical Repositioning / Advance / Kite / Civilian Flee
	if pure_moves_taken < 1 and cur_ap >= 1:
		var want_pure_move: bool = (String(best.get("kind", "wait")) == "wait") or (float(best.get("score", 0.0)) < 26.0)
		var hp_ratio_self: float = float(enemy.hp) / float(maxi(1, int(enemy.max_hp)))
		var civ_flee: bool = (archetype == "provoked_civilian" and hp_ratio_self < 0.55 and nearest_hero_dist < 6.5)
		var archer_kite: bool = (archetype == "tactical_archer" and nearest_hero_dist < 3.4 and String(best.get("mid", "")) != "spy_backflip")
		if want_pure_move or civ_flee or archer_kite:
			var move_cand: Dictionary = _find_best_pure_move(
				enemy, archetype, living_heroes, cur_ap, civ_flee, archer_kite,
				tactics, surface_grid, space, buildings, all_units, party, allow_indoors
			)
			if not move_cand.is_empty() and float(move_cand.get("score", -999.0)) > float(best["score"]):
				best = move_cand

	return best


static func _score_attack_target(
	enemy,
	hero,
	mid: String,
	mv: Dictionary,
	cast_pos: Vector3,
	living_heroes: Array,
	living_allies: Array,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	archetype: String
) -> float:
	var h_pos: Vector3 = hero.position as Vector3
	var is_ranged: bool = _is_ranged_move(mv)
	var elem: String = String(mv.get("element", ""))
	var surf: String = String(mv.get("surface", ""))
	var sr: float = float(mv.get("surface_radius", 2.0))
	var kb: float = float(mv.get("knockback", 0.0))
	var ap_c: int = int(mv.get("ap", 1))

	var high_ground: bool = (cast_pos.y - h_pos.y) >= 0.55
	var flanked: bool = false
	if not is_ranged:
		for ally in living_allies:
			if ally != enemy and _flat_dist(ally.position as Vector3, h_pos) <= 2.8:
				flanked = true
				break

	var mult: float = (1.20 if high_ground else 1.0) * (1.12 if flanked else 1.0)
	var poise_mult: float = 1.50 if int(hero.broken_turns) > 0 else (0.70 if int(hero.poise) > 0 else 1.0)
	var base_d: float = float(mv.get("dmg", enemy.base_dmg))
	var est_dmg: int = maxi(1, int(round(base_d * mult * poise_mult)))
	var est_poise: int = int(round(float(mv.get("poise_dmg", 12)) * (1.20 if high_ground else 1.0)))

	var score: float = 30.0
	var combo_bonus_dmg: int = 0

	# High-ground bonus (+18)
	if high_ground:
		score += 18.0

	# Poise-broken (+35) or poise-break opportunity (+24)
	if int(hero.broken_turns) > 0:
		score += 35.0
	elif int(hero.poise) > 0 and est_poise >= int(hero.poise):
		score += 24.0

	# Low-HP / Healer priority (+25 / +15)
	var hp_ratio: float = float(hero.hp) / float(maxi(1, int(hero.max_hp)))
	if hp_ratio < 0.50:
		score += 25.0
		if hp_ratio < 0.30:
			score += 10.0
	if String(hero.unit_id) == "subanxia":
		score += 15.0 + (8.0 if archetype == "tactical_archer" else 0.0)

	# Surface / Elemental Combo Synergy (+50 for spy_fire_bolt on alcohol/poison/wine jars!)
	if surface_grid != null and (elem == "fire" or surf == "fire"):
		var hero_surf: String = _get_surface_at(surface_grid, h_pos)
		var hits_jar: bool = _has_intact_jar_near(surface_grid, h_pos, maxf(1.6, sr) + 0.65)
		if hero_surf == "poison":
			score += 58.0
			combo_bonus_dmg += 38
		elif hero_surf == "alcohol":
			score += 52.0
			combo_bonus_dmg += 24
		elif hits_jar:
			score += 48.0
			combo_bonus_dmg += 24
		# Extra heroes caught in reaction radius
		if combo_bonus_dmg > 0:
			for other_h in living_heroes:
				if other_h != hero and _flat_dist(other_h.position as Vector3, h_pos) <= sr * 1.28 + 0.6:
					score += 20.0
			# Friendly-fire awareness
			for ally in living_allies:
				if _flat_dist(ally.position as Vector3, h_pos) <= sr * 1.2 + 0.5:
					score -= 14.0

	# Knockback Canal / Fire / Poison / Wall Crash Opportunity (+45!)
	if kb > 0.1:
		var kb_info: Dictionary = _predict_knockback_outcome(cast_pos, h_pos, kb, surface_grid, space)
		var kb_kind: String = String(kb_info.get("kind", "none"))
		if kb_kind == "creek":
			score += 48.0
			combo_bonus_dmg += 18
		elif kb_kind == "fire" or kb_kind == "poison":
			score += 44.0
			combo_bonus_dmg += 12
		elif kb_kind == "wall":
			score += 26.0
			combo_bonus_dmg += 12
		elif kb_kind == "jar":
			score += 18.0
		# Bridge edge bonus
		if absf(h_pos.x) < 7.2 and absf(h_pos.z) > 0.9:
			score += 8.0

	# Killable priority (+55!)
	if est_dmg + combo_bonus_dmg >= int(hero.hp):
		score += 55.0

	# Respect Player Counter-Stance (avoid recklessly feeding melee kills into Lu Qingshuang's counter!)
	if not is_ranged and bool(hero.counter_stance):
		if int(enemy.hp) <= 28:
			score -= 32.0
		else:
			score -= 12.0

	# Damage & AP efficiency tuning
	score += float(est_dmg) * 0.65 + float(est_poise) * 0.32 - float(ap_c) * 4.0

	# Archetype signature preference
	if archetype == "boss_commander" and mid == "boss_cleave":
		score += 4.0
	elif archetype == "tactical_archer" and mid == "spy_rapid_bolt" and hp_ratio < 0.55:
		score += 6.0
	elif archetype == "vanguard_bruiser" and mid == "bandit_shoulder_ram" and int(hero.broken_turns) <= 0 and int(hero.poise) > 0:
		score += 8.0

	return score


static func _score_ally_buff(enemy, mid: String, mv: Dictionary, living_allies: Array, living_heroes: Array, e_pos: Vector3) -> Dictionary:
	var rad: float = float(mv.get("ally_radius", 10.0))
	var nearby: Array = []
	var damaged_poise_cnt: int = 0
	for ally in living_allies:
		if ally == enemy:
			continue
		if _flat_dist(e_pos, ally.position as Vector3) <= rad:
			nearby.append(ally)
			if int(ally.poise) < int(ally.max_poise) or int(ally.broken_turns) > 0:
				damaged_poise_cnt += 1
	if nearby.is_empty():
		return {"kind": "wait", "score": -999.0}

	var score: float = 38.0 + float(nearby.size()) * 6.0 + float(damaged_poise_cnt) * 20.0
	# Strong commander opener when heroes are still out of immediate melee reach or allies lost poise
	var near_h = _find_nearest_unit(e_pos, living_heroes)
	var h_dist: float = _flat_dist(e_pos, near_h.position as Vector3) if near_h != null else 99.0
	if h_dist > 3.2:
		score += 18.0
	if h_dist > 8.0:
		score += 12.0
	if int(enemy.ap) >= 3:
		score += 8.0
	return {
		"kind": "skill",
		"score": score,
		"mid": mid,
		"target_unit": enemy,
		"target_pos": e_pos,
		"reason": "rally_allies",
	}


static func _score_self_stance(enemy, mid: String, mv: Dictionary, living_heroes: Array, e_pos: Vector3) -> Dictionary:
	if bool(enemy.counter_stance):
		return {"kind": "wait", "score": -999.0}
	var hp_ratio: float = float(enemy.hp) / float(maxi(1, int(enemy.max_hp)))
	var low_poise: bool = (int(enemy.poise) < 20) or (int(enemy.broken_turns) > 0)
	var low_hp: bool = hp_ratio < 0.60
	var leftover_ap: bool = int(enemy.ap) == int(mv.get("ap", 1))
	if not (low_poise or low_hp or leftover_ap):
		return {"kind": "wait", "score": -999.0}

	var score: float = 42.0
	if low_poise:
		score += 34.0
	if low_hp:
		score += 26.0
	if leftover_ap:
		score += 18.0
	var near_h = _find_nearest_unit(e_pos, living_heroes)
	if near_h != null and _flat_dist(e_pos, near_h.position as Vector3) <= 4.8:
		score += 14.0
	return {
		"kind": "skill",
		"score": score,
		"mid": mid,
		"target_unit": enemy,
		"target_pos": e_pos,
		"reason": "iron_guard",
	}


static func _score_ally_heal(enemy, mid: String, mv: Dictionary, living_allies: Array, e_pos: Vector3) -> Dictionary:
	var rng: float = float(mv.get("range", 4.0))
	var best_sc: float = -999.0
	var best_ally = null
	for ally in living_allies:
		if _flat_dist(e_pos, ally.position as Vector3) > rng + 0.55:
			continue
		var ratio: float = float(ally.hp) / float(maxi(1, int(ally.max_hp)))
		var thresh: float = 0.60 if bool(ally.is_boss) else 0.50
		if ratio >= thresh:
			continue
		var sc: float = 64.0 + (1.0 - ratio) * 58.0 + (22.0 if bool(ally.is_boss) else 0.0)
		if sc > best_sc:
			best_sc = sc
			best_ally = ally
	if best_ally == null:
		return {"kind": "wait", "score": -999.0}
	return {
		"kind": "skill",
		"score": best_sc,
		"mid": mid,
		"target_unit": best_ally,
		"target_pos": best_ally.position as Vector3,
		"reason": "heal_ally",
	}


static func _score_area_skill(
	enemy,
	mid: String,
	mv: Dictionary,
	living_heroes: Array,
	living_allies: Array,
	e_pos: Vector3,
	surface_grid,
	team_has_fire: bool
) -> Dictionary:
	var sr: float = float(mv.get("surface_radius", 2.4))
	var aims: Array[Vector3] = _sample_area_aim_points(living_heroes, sr)
	var best_sc: float = -999.0
	var best_aim: Vector3 = e_pos
	for aim in aims:
		var eff_r: float = _effective_skill_range(e_pos, aim, mv)
		if _flat_dist(e_pos, aim) > eff_r + 0.65:
			continue
		var sc: float = _score_area_point(enemy, mid, mv, aim, living_heroes, living_allies, surface_grid, team_has_fire)
		if sc > best_sc:
			best_sc = sc
			best_aim = aim
	if best_sc <= 0.0:
		return {"kind": "wait", "score": -999.0}
	return {
		"kind": "skill",
		"score": best_sc,
		"mid": mid,
		"target_unit": null,
		"target_pos": best_aim,
		"reason": "area_surface",
	}


static func _score_area_point(
	enemy,
	mid: String,
	mv: Dictionary,
	aim: Vector3,
	living_heroes: Array,
	living_allies: Array,
	surface_grid,
	team_has_fire: bool
) -> float:
	var sr: float = float(mv.get("surface_radius", 2.4))
	var surf: String = String(mv.get("surface", ""))
	var hits: int = 0
	var already_coated: int = 0
	for h in living_heroes:
		var hp: Vector3 = h.position as Vector3
		if _flat_dist(hp, aim) <= sr + 0.55:
			hits += 1
			var hs: String = _get_surface_at(surface_grid, hp)
			if hs == surf or hs == "fire":
				already_coated += 1
	if hits == 0:
		return -999.0

	var score: float = 34.0 + float(hits) * 24.0 - float(already_coated) * 14.0
	if surf == "alcohol" and team_has_fire:
		score += 32.0 # Huge priority to set up Archer's fire bolt!
	elif surf == "poison" and hits >= 2:
		score += 22.0
	# Penalize coating own melee allies
	for ally in living_allies:
		if _flat_dist(ally.position as Vector3, aim) <= sr + 0.25:
			score -= 16.0
	# Mild bonus if it also shatters an intact wine jar
	if surface_grid != null and _has_intact_jar_near(surface_grid, aim, sr + 0.5):
		score += 14.0
	var _unused_enemy = enemy
	var _unused_mid: String = mid
	return score


static func _score_tactical_leap(
	enemy,
	mid: String,
	mv: Dictionary,
	living_heroes: Array,
	move_list: Array[String],
	data: Dictionary,
	archetype: String,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	allow_indoors: bool
) -> Dictionary:
	var e_pos: Vector3 = enemy.position as Vector3
	var near_h = _find_nearest_unit(e_pos, living_heroes)
	if near_h == null:
		return {"kind": "wait", "score": -999.0}
	var near_d: float = _flat_dist(e_pos, near_h.position as Vector3)
	var cur_surf: String = _get_surface_at(surface_grid, e_pos)
	var in_hazard: bool = (cur_surf == "fire" or cur_surf == "poison")
	var threatened: bool = (near_d <= 3.5)
	var is_outdoor_bridge_area: bool = (not allow_indoors) and absf(e_pos.x) <= 18.0 and absf(e_pos.z) <= 16.0 and e_pos.y >= -0.6
	var seeking_hg: bool = (archetype == "tactical_archer" and is_outdoor_bridge_area and e_pos.y < 0.85 and int(enemy.ap) >= 3)
	if not (threatened or in_hazard or seeking_hg):
		return {"kind": "wait", "score": -999.0}

	var leap_range: float = float(mv.get("range", 5.0))
	var occ: Array[Vector3] = _build_occupied_positions(all_units, enemy)
	var best_spot: Vector3 = e_pos
	var best_spot_sc: float = -999.0

	var cand_spots: Array[Vector3] = []
	for rad in [3.2, 4.2, 4.9]:
		if rad > leap_range:
			continue
		for deg in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 125.0, -125.0, 155.0, -155.0, 180.0]:
			var a: float = deg_to_rad(deg)
			cand_spots.append(Vector3(e_pos.x + cos(a) * rad, e_pos.y, e_pos.z + sin(a) * rad))
	# Explicit bridge crown & east-slope high-ground anchors (outdoors near bridge ONLY!)
	if is_outdoor_bridge_area:
		for bx in ARCHER_BRIDGE_VANTAGE_XS:
			for bz in [-1.5, 0.0, 1.5]:
				var bp: Vector3 = Vector3(bx, 1.50, bz)
				if _flat_dist(e_pos, bp) <= leap_range and _flat_dist(e_pos, bp) >= 1.5:
					cand_spots.append(bp)

	var rem_ap_after: int = int(enemy.ap) - int(mv.get("ap", 1))
	for raw_p in cand_spots:
		var probed: Dictionary = _probe_spot_safe(raw_p, e_pos.y, tactics, surface_grid, space, buildings, allow_indoors, occ)
		if not bool(probed.get("ok", false)):
			continue
		var sp: Vector3 = probed["pos"] as Vector3
		if _flat_dist(e_pos, sp) > leap_range + 0.15 or _flat_dist(e_pos, sp) < 1.4:
			continue
		var s_surf: String = _get_surface_at(surface_grid, sp)
		if s_surf == "fire" or s_surf == "poison" or s_surf == "water":
			continue

		var min_hd: float = 999.0
		var can_shoot_any: bool = false
		for h in living_heroes:
			var hd: float = _flat_dist(sp, h.position as Vector3)
			if hd < min_hd:
				min_hd = hd
			if hd <= 9.5 + (1.5 if (sp.y - float((h.position as Vector3).y) >= 0.55) else 0.0):
				can_shoot_any = true

		var s_sc: float = 0.0
		if min_hd >= 5.2 and min_hd <= 9.5:
			s_sc += 34.0
		elif min_hd >= 4.0:
			s_sc += 20.0
		else:
			s_sc -= 20.0
		s_sc += (sp.y - e_pos.y) * 26.0
		if sp.y >= 1.10:
			s_sc += 18.0
		if can_shoot_any and rem_ap_after >= 1:
			s_sc += 24.0
		if s_sc > best_spot_sc:
			best_spot_sc = s_sc
			best_spot = sp

	if best_spot_sc <= 0.0:
		return {"kind": "wait", "score": -999.0}

	var total_sc: float = 42.0 + best_spot_sc * 0.45
	if threatened:
		total_sc = 92.0 + best_spot_sc * 0.35
	elif in_hazard:
		total_sc = 86.0 + best_spot_sc * 0.35

	var _unused_ml = move_list
	var _unused_data = data
	return {
		"kind": "skill",
		"score": total_sc,
		"mid": mid,
		"target_unit": null,
		"target_pos": best_spot,
		"reason": "backflip_kite",
	}


# ==============================================================================
# BRIDGE BOTTLENECK SOLVER & PATHFINDING
# ==============================================================================

static func _find_hazard_escape(
	enemy,
	living_heroes: Array,
	move_list: Array[String],
	data: Dictionary,
	archetype: String,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	party: Array,
	allow_indoors: bool
) -> Dictionary:
	# First check if spy_backflip is available to escape cleanly without opportunity attacks
	if move_list.has("spy_backflip"):
		var bmv: Dictionary = _get_move_def("spy_backflip", data, enemy)
		if _can_use_skill_now(enemy, "spy_backflip", bmv, {}):
			var leap_c: Dictionary = _score_tactical_leap(
				enemy, "spy_backflip", bmv, living_heroes, move_list, data, archetype,
				tactics, surface_grid, space, buildings, all_units, allow_indoors
			)
			if float(leap_c.get("score", -999.0)) > 10.0:
				return {
					"kind": "leap",
					"mid": "spy_backflip",
					"target_pos": leap_c["target_pos"],
				}

	var e_pos: Vector3 = enemy.position as Vector3
	var mpa: float = maxf(1.2, float(enemy.move_per_ap))
	var esc_ap_cap: int = mini(2, int(enemy.ap))
	var max_d: float = minf(6.2, float(esc_ap_cap) * mpa + float(enemy.free_move_m))
	var occ: Array[Vector3] = _build_occupied_positions(all_units, enemy)
	var near_h = _find_nearest_unit(e_pos, living_heroes)
	var is_ranged: bool = (archetype == "tactical_archer")

	var best_path: Dictionary = {}
	var best_sc: float = -999.0

	var esc_rads: Array[float] = [2.0, 3.0, 4.2, 5.4]
	for rad in esc_rads:
		if rad > max_d + 0.25:
			continue
		for deg in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			var a: float = deg_to_rad(deg)
			var cand_raw: Vector3 = Vector3(e_pos.x + cos(a) * rad, e_pos.y, e_pos.z + sin(a) * rad)
			var pr: Dictionary = _probe_spot_safe(cand_raw, e_pos.y, tactics, surface_grid, space, buildings, allow_indoors, occ)
			if not bool(pr.get("ok", false)):
				continue
			var sp: Vector3 = pr["pos"] as Vector3
			var surf: String = _get_surface_at(surface_grid, sp)
			if surf == "fire" or surf == "poison" or surf == "water":
				continue
			var path_res: Dictionary = _compute_path(enemy, sp, tactics, surface_grid, space, buildings, all_units, party, allow_indoors)
			if not bool(path_res.get("path_found", false)):
				continue
			var ap_c: int = int(path_res.get("ap_cost", 99))
			if ap_c > esc_ap_cap or ap_c <= 0:
				continue
			var sc: float = 54.0 - float(ap_c) * 18.0 - _calc_enemy_opp_penalty(e_pos, sp, living_heroes) * 0.45
			if near_h != null:
				var hd: float = _flat_dist(sp, near_h.position as Vector3)
				if is_ranged:
					sc += clampf(hd * 3.0, 0.0, 26.0) + (sp.y - e_pos.y) * 14.0
				else:
					sc += maxf(0.0, 16.0 - absf(hd - 2.2) * 3.5)
			if sc > best_sc:
				best_sc = sc
				best_path = path_res

	if best_path.is_empty():
		return {}
	return {"kind": "move", "path": best_path}


static func _find_best_approach_for_skill(
	enemy,
	target_pos: Vector3,
	mv: Dictionary,
	move_ap_budget: int,
	archetype: String,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	party: Array,
	occ: Array[Vector3],
	allow_indoors: bool
) -> Dictionary:
	var e_pos: Vector3 = enemy.position as Vector3
	var mpa: float = maxf(1.2, float(enemy.move_per_ap))
	var max_walk_m: float = float(move_ap_budget) * mpa + float(enemy.free_move_m)
	var base_rng: float = float(mv.get("range", 2.5))
	var is_ranged: bool = _is_ranged_move(mv)
	var cur_d: float = _flat_dist(e_pos, target_pos)
	var max_possible_rng: float = base_rng + (1.5 if is_ranged else 0.0)
	if cur_d - max_possible_rng > max_walk_m + 1.6:
		return {}

	var best_path: Dictionary = {}
	var best_land: Vector3 = e_pos
	var best_rank: float = -1e9

	# Fast path 1: Use WuxiaDos2Tactics.find_approach_path_to_range when safely inside 13.0m A* grid radius
	if tactics != null and space != null and not is_ranged and cur_d <= 12.8:
		var ap_path: Dictionary = tactics.find_approach_path_to_range(
			enemy, target_pos, base_rng, space, surface_grid, buildings, all_units, party, allow_indoors
		)
		if bool(ap_path.get("path_found", false)) and int(ap_path.get("ap_cost", 99)) <= move_ap_budget:
			var pts: Array = ap_path.get("points", [])
			if pts.size() >= 2:
				var lp: Vector3 = pts[pts.size() - 1] as Vector3
				var lsurf: String = _get_surface_at(surface_grid, lp)
				if lsurf != "fire" and lsurf != "poison":
					best_path = ap_path
					best_land = lp
					best_rank = 30.0 - float(ap_path.get("ap_cost", 1)) * 8.0 - float(ap_path.get("length_m", 0.0)) * 0.8 + (lp.y - target_pos.y) * 8.0

	# Bridge Bottleneck & Flank Multi-Sampler
	var candidates: Array[Vector3] = []
	var to_t: Vector2 = Vector2(target_pos.x - e_pos.x, target_pos.z - e_pos.z)
	var fwd_n: Vector2 = to_t.normalized() if to_t.length_squared() > 0.01 else Vector2(-1.0, 0.0)
	var from_t_ang: float = atan2(e_pos.z - target_pos.z, e_pos.x - target_pos.x)

	var is_outdoor_bridge_area: bool = (not allow_indoors) and absf(e_pos.x) <= 18.0 and absf(e_pos.z) <= 16.0 and e_pos.y >= -0.6
	if is_ranged:
		# Sample bridge crown high-ground vantages ONLY outdoors near the bridge; sample full-world indoor/cellar lanes everywhere!
		if is_outdoor_bridge_area:
			for bx in ARCHER_BRIDGE_VANTAGE_XS:
				for bz in [-1.5, 0.0, 1.5]:
					var vpos: Vector3 = Vector3(bx, 1.45, bz)
					var step_d: float = _flat_dist(e_pos, vpos)
					if step_d >= 0.8 and step_d <= minf(max_walk_m + 0.6, 12.0):
						candidates.append(vpos)
		for frac in [0.35, 0.55, 0.76, 0.95]:
			var sd: float = minf(max_walk_m * frac, 11.2)
			var cx: float = e_pos.x + fwd_n.x * sd
			var on_bridge_span: bool = (not allow_indoors) and absf(cx) < 7.2 and absf(e_pos.z) < 8.0 and e_pos.y >= -0.6
			for z_off in [-2.0, -1.0, 0.0, 1.0, 2.0]:
				var raw_z: float = e_pos.z + fwd_n.y * sd + z_off
				var cz: float = clampf(raw_z, -2.2, 2.2) if on_bridge_span else clampf(raw_z, -95.0, 95.0)
				candidates.append(Vector3(cx, e_pos.y, cz))
	else:
		# Sample melee flank angles & bridge lane offsets around target (min 1.55m separation prevents crowding!)
		for rad in [clampf(base_rng * 0.82, 1.55, base_rng), clampf(base_rng * 0.96, 1.70, base_rng + 0.12)]:
			for deg_off in [0.0, 38.0, -38.0, 76.0, -76.0, 114.0, -114.0]:
				var a: float = from_t_ang + deg_to_rad(deg_off)
				candidates.append(Vector3(target_pos.x + cos(a) * rad, target_pos.y, target_pos.z + sin(a) * rad))
		# Explicit bridge-entry lane offsets when fighting near the west/east arch approaches
		if is_outdoor_bridge_area and absf(target_pos.x) < 10.5:
			var side_sign: float = 1.0 if e_pos.x >= target_pos.x else -1.0
			for bz in [-1.5, 0.0, 1.5]:
				candidates.append(Vector3(target_pos.x + side_sign * clampf(base_rng * 0.86, 1.65, 2.4), target_pos.y, bz))

	for raw_c in candidates:
		if _flat_dist(e_pos, raw_c) > minf(max_walk_m + 0.8, 12.6):
			continue
		var probe_ref_y: float = target_pos.y if not is_ranged else (maxf(e_pos.y, 1.25) if is_outdoor_bridge_area else e_pos.y)
		var pr: Dictionary = _probe_spot_safe(raw_c, probe_ref_y, tactics, surface_grid, space, buildings, allow_indoors, occ)
		if not bool(pr.get("ok", false)):
			continue
		var lp: Vector3 = pr["pos"] as Vector3
		var eff_r_here: float = _effective_skill_range(lp, target_pos, mv)
		var d_to_t: float = _flat_dist(lp, target_pos)
		if d_to_t > eff_r_here + 0.45:
			continue
		var lsurf: String = _get_surface_at(surface_grid, lp)
		if lsurf == "fire" or lsurf == "poison":
			continue

		var p_res: Dictionary = _compute_path(enemy, lp, tactics, surface_grid, space, buildings, all_units, party, allow_indoors)
		if not bool(p_res.get("path_found", false)):
			continue
		var ap_cost: int = int(p_res.get("ap_cost", 99))
		if ap_cost > move_ap_budget:
			continue

		var rank: float = 30.0 - float(ap_cost) * 9.0 - float(p_res.get("length_m", 0.0)) * 0.65
		if (lp.y - target_pos.y) >= 0.55:
			rank += 18.0 if is_ranged else 10.0
		if is_ranged:
			# Strongly prefer strict base range & staying out of melee danger
			if d_to_t <= base_rng:
				rank += 12.0
			if d_to_t >= 4.5:
				rank += 14.0
			else:
				rank -= 18.0
		if archetype == "tactical_archer" and is_outdoor_bridge_area and lp.y >= 1.25:
			rank += 10.0

		if rank > best_rank:
			best_rank = rank
			best_path = p_res
			best_land = lp

	if best_path.is_empty():
		return {}
	return {"path": best_path, "land_pos": best_land, "rank": best_rank}


static func _find_best_pure_move(
	enemy,
	archetype: String,
	living_heroes: Array,
	cur_ap: int,
	civ_flee: bool,
	archer_kite: bool,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	party: Array,
	allow_indoors: bool
) -> Dictionary:
	var e_pos: Vector3 = enemy.position as Vector3
	var near_h = _find_nearest_unit(e_pos, living_heroes)
	if near_h == null:
		return {}
	var h_pos: Vector3 = near_h.position as Vector3
	var cur_hd: float = _flat_dist(e_pos, h_pos)
	var mpa: float = maxf(1.2, float(enemy.move_per_ap))
	var step_ap_cap: int = mini(cur_ap, 2)
	var max_walk_m: float = minf(float(step_ap_cap) * mpa + float(enemy.free_move_m), 11.4)
	var occ: Array[Vector3] = _build_occupied_positions(all_units, enemy)

	var dir2: Vector2 = Vector2(h_pos.x - e_pos.x, h_pos.z - e_pos.z)
	var fwd: Vector2 = dir2.normalized() if dir2.length_squared() > 0.01 else Vector2(-1.0, 0.0)
	if civ_flee or archer_kite:
		fwd = -fwd
	var perp: Vector2 = Vector2(-fwd.y, fwd.x)

	var candidates: Array[Vector3] = []
	var dists: Array[float] = [minf(mpa * 0.90, max_walk_m), minf(mpa * 1.75, max_walk_m), minf(2.2, max_walk_m)]
	for d in dists:
		if d < 0.95:
			continue
		for lat in [0.0, -1.5, 1.5, -2.4, 2.4]:
			var pt: Vector3 = Vector3(e_pos.x + fwd.x * d + perp.x * lat, e_pos.y, e_pos.z + fwd.y * d + perp.y * lat)
			candidates.append(pt)
	var is_outdoor_bridge_area_m: bool = (not allow_indoors) and absf(e_pos.x) <= 18.0 and absf(e_pos.z) <= 16.0 and e_pos.y >= -0.6
	# Bridge lane bypass waypoints when advancing across or onto the arch bridge
	if is_outdoor_bridge_area_m and not civ_flee and not archer_kite:
		for step_x in [e_pos.x + fwd.x * minf(mpa * 0.95, 4.0), e_pos.x + fwd.x * minf(mpa * 1.85, 7.2)]:
			if absf(step_x) <= 8.5:
				for bz in ARCH_BRIDGE_LANES:
					candidates.append(Vector3(step_x, e_pos.y, bz))
	# Archer high-ground bridge anchors (outdoors near bridge ONLY!)
	if is_outdoor_bridge_area_m and archetype == "tactical_archer":
		for bx in ARCHER_BRIDGE_VANTAGE_XS:
			for bz in [-1.5, 0.0, 1.5]:
				var bp: Vector3 = Vector3(bx, 1.45, bz)
				if _flat_dist(e_pos, bp) <= max_walk_m and _flat_dist(e_pos, bp) >= 1.2:
					candidates.append(bp)

	var best_path: Dictionary = {}
	var best_sc: float = -999.0

	for raw_p in candidates:
		if _flat_dist(e_pos, raw_p) > 12.2:
			continue
		var pr: Dictionary = _probe_spot_safe(raw_p, e_pos.y, tactics, surface_grid, space, buildings, allow_indoors, occ)
		if not bool(pr.get("ok", false)):
			continue
		var sp: Vector3 = pr["pos"] as Vector3
		if _flat_dist(e_pos, sp) < 0.95:
			continue
		var surf: String = _get_surface_at(surface_grid, sp)
		if surf == "fire" or surf == "poison" or surf == "water":
			continue

		var p_res: Dictionary = _compute_path(enemy, sp, tactics, surface_grid, space, buildings, all_units, party, allow_indoors)
		if not bool(p_res.get("path_found", false)):
			continue
		var ap_cost: int = int(p_res.get("ap_cost", 99))
		if ap_cost > cur_ap or ap_cost <= 0:
			continue

		var new_hd: float = _flat_dist(sp, h_pos)
		var sc: float = 0.0
		if civ_flee:
			var gained: float = new_hd - cur_hd
			if gained < 0.8:
				continue
			sc = 32.0 + gained * 8.0 - _calc_enemy_opp_penalty(e_pos, sp, living_heroes) * 0.5
		elif archer_kite:
			var gained_k: float = new_hd - cur_hd
			if gained_k < 0.8:
				continue
			sc = 34.0 + gained_k * 7.5 + (sp.y - e_pos.y) * 16.0 - _calc_enemy_opp_penalty(e_pos, sp, living_heroes) * 0.6
		elif archetype == "tactical_archer":
			# Advance toward 6.5..9.0m optimal high-ground shooting band
			var old_err: float = absf(cur_hd - 7.8)
			var new_err: float = absf(new_hd - 7.8)
			if new_err >= old_err - 0.5 and (sp.y - e_pos.y) < 0.35:
				continue
			sc = 28.0 + (old_err - new_err) * 6.5 + (sp.y - e_pos.y) * 20.0 - float(ap_cost) * 4.0
		else:
			# Melee advance: MUST meaningfully close distance!
			var closed: float = cur_hd - new_hd
			if closed < 0.85:
				continue
			sc = 24.0 + closed * 7.0 - float(ap_cost) * 3.5 + (sp.y - h_pos.y) * 4.0 - _calc_enemy_opp_penalty(e_pos, sp, living_heroes) * 0.5

		if sc > best_sc:
			best_sc = sc
			best_path = p_res

	# Last-resort bottleneck bypass: ask tactics.find_safe_battle_spot around a step toward/away from target
	if best_path.is_empty() and tactics != null and space != null and tactics.has_method("find_safe_battle_spot"):
		var desired_step: Vector3 = Vector3(e_pos.x + fwd.x * minf(mpa * 0.9, 3.0), e_pos.y, e_pos.z + fwd.y * minf(mpa * 0.9, 3.0))
		var safe_alt: Vector3 = tactics.find_safe_battle_spot(desired_step, space, surface_grid, buildings, occ, allow_indoors)
		var alt_surf: String = _get_surface_at(surface_grid, safe_alt)
		if _flat_dist(e_pos, safe_alt) >= 0.85 and alt_surf != "fire" and alt_surf != "poison" and alt_surf != "water":
			var alt_path: Dictionary = _compute_path(enemy, safe_alt, tactics, surface_grid, space, buildings, all_units, party, allow_indoors)
			if bool(alt_path.get("path_found", false)) and int(alt_path.get("ap_cost", 99)) <= cur_ap:
				best_path = alt_path
				best_sc = 18.0

	if best_path.is_empty():
		return {}

	var tag: String = "civilian_flee" if civ_flee else ("archer_kite" if archer_kite else "tactical_advance")
	return {
		"kind": "move",
		"score": best_sc,
		"path": best_path,
		"reason": tag,
	}


# ==============================================================================
# ACTION EXECUTION (MOVEMENT + SKILLS + VFX + SFX + KNOCKBACK + COUNTER-STANCE)
# ==============================================================================

static func _execute_move_path(
	scene: Node,
	enemy,
	path_res: Dictionary,
	tactics,
	surface_grid,
	sfx,
	cam: Camera3D,
	fast_mode: bool,
	party: Array = []
) -> Dictionary:
	var pts: Array = path_res.get("points", [])
	if pts.size() < 2:
		return {"ap_spent": 0, "moved_m": 0.0}

	var start_pos: Vector3 = enemy.position as Vector3
	var end_pos: Vector3 = pts[pts.size() - 1] as Vector3

	# Symmetrical DOS2 Opportunity Attack: enemy disengaging from melee range of alive non-broken player heroes!
	if not party.is_empty() and scene != null and scene.has_method("_trigger_opportunity_attacks"):
		var opp_heroes: Array = []
		for h in party:
			if h == null or not is_instance_valid(h) or not bool(h.alive):
				continue
			if int(h.broken_turns) > 0:
				continue
			var d_start: float = _flat_dist(start_pos, h.position as Vector3)
			var d_end: float = _flat_dist(end_pos, h.position as Vector3)
			if d_start <= 2.45 and d_end > 2.55:
				opp_heroes.append(h)
		if not opp_heroes.is_empty():
			scene.call("_trigger_opportunity_attacks", enemy, opp_heroes)
			if not bool(enemy.alive):
				return {"ap_spent": 0, "moved_m": 0.0}

	var path_len: float = float(path_res.get("length_m", 0.0))
	if path_len <= 0.05:
		for i in range(pts.size() - 1):
			path_len += _flat_dist(pts[i] as Vector3, pts[i + 1] as Vector3)

	var spend_ap: int = int(path_res.get("ap_cost", 1))
	var next_free: float = float(path_res.get("next_free_m", 0.0))
	if tactics != null and tactics.has_method("calc_move_ap_cost"):
		var ap_c: Dictionary = tactics.calc_move_ap_cost(path_len, float(enemy.move_per_ap), float(enemy.free_move_m))
		spend_ap = mini(int(enemy.ap), int(ap_c.get("ap_cost", spend_ap)))
		next_free = float(ap_c.get("next_free_m", 0.0))
	else:
		spend_ap = mini(int(enemy.ap), maxi(1, spend_ap))

	enemy.ap = maxi(0, int(enemy.ap) - spend_ap)
	if "free_move_m" in enemy:
		enemy.free_move_m = next_free

	if sfx != null and sfx.has_method("play"):
		sfx.play("step")

	var walk_speed: float = 16.0 if fast_mode else 5.8
	enemy.walk_along_path(pts, cam, walk_speed)

	var tree: SceneTree = scene.get_tree() if (scene != null and is_instance_valid(scene)) else null
	if fast_mode:
		await _pause(scene, 0.02)
		if bool(enemy.alive):
			enemy.position = end_pos
			if "_walk_path_active" in enemy:
				enemy._walk_path_active = false
	elif tree != null:
		var wait_t: float = 0.0
		while bool(enemy.is_moving_tactical()) and wait_t < 1.85 and bool(enemy.alive) and _battle_still_active(scene):
			_set_focus(scene, (enemy.position as Vector3) + Vector3(0.0, 1.30, 0.0))
			await tree.process_frame
			wait_t += scene.get_process_delta_time()
		if bool(enemy.alive) and bool(enemy.is_moving_tactical()):
			enemy.position = end_pos
			if "_walk_path_active" in enemy:
				enemy._walk_path_active = false

	if surface_grid != null and bool(enemy.alive):
		if _get_surface_at(surface_grid, enemy.position as Vector3) == "water":
			enemy.wet_turns = 2
	enemy.refresh_status_label()
	return {"ap_spent": spend_ap, "moved_m": path_len}


static func _execute_enemy_skill(
	scene: Node,
	enemy,
	mid: String,
	target_pos: Vector3,
	target_unit,
	party: Array,
	enemies: Array,
	data: Dictionary,
	surface_grid,
	combat_vfx,
	sfx,
	space: PhysicsDirectSpaceState3D,
	fast_mode: bool,
	already_barked: bool
) -> Dictionary:
	var mv: Dictionary = _get_move_def(mid, data, enemy)
	if mv.is_empty() or not bool(enemy.alive):
		return {"ap_spent": 0, "dmg_dealt": 0, "moved_m": 0.0, "barked": false}

	var ap_c: int = int(mv.get("ap", 1))
	var cd_t: int = int(mv.get("cd", 0))
	var mtype: String = String(mv.get("type", "attack"))
	var mname: String = String(mv.get("name", mid))

	enemy.ap = maxi(0, int(enemy.ap) - ap_c)
	if cd_t > 0 and enemy.has_method("set_cooldown"):
		enemy.set_cooldown(mid, cd_t)

	var focus_pt: Vector3 = (enemy.position as Vector3).lerp(target_pos, 0.45) + Vector3(0.0, 1.30, 0.0)
	_set_focus(scene, focus_pt)

	var dmg_dealt: int = 0
	var moved_m: float = 0.0
	var did_bark: bool = false

	# Signature character bark + overhead skill popup
	if not already_barked:
		var bark_line: String = _pick_skill_bark(mid, target_pos, surface_grid, space, enemy.position as Vector3, float(mv.get("knockback", 0.0)))
		if not bark_line.is_empty():
			var bcol: Color = Color(1.0, 0.68, 0.46) if bool(enemy.is_boss) else Color(1.0, 0.78, 0.62)
			enemy.show_bark(bark_line, 2.2, bcol)
			did_bark = true
	enemy.spawn_popup(mname, Color(1.0, 0.74, 0.42), 1.16)

	if mtype == "ally_buff":
		var rad: float = float(mv.get("ally_radius", 10.0))
		var p_rest: int = int(mv.get("poise_restore", 14))
		var g_ap: int = int(mv.get("grant_ap", 1))
		enemy.play_attack_lunge((enemy.position as Vector3) + (enemy._facing_world as Vector3) * 1.4, true)
		_play_sfx(sfx, "turn_start")
		if combat_vfx != null and combat_vfx.has_method("play_stance_aura_burst"):
			combat_vfx.play_stance_aura_burst(enemy.position as Vector3, Color(1.0, 0.56, 0.24))
		_trigger_hit_feedback(scene, 0.16, false)

		var buffed_cnt: int = 0
		var nearest_ally = null
		var nearest_d: float = 999.0
		for ally in enemies:
			if ally == null or not bool(ally.alive) or ally == enemy:
				continue
			var ad: float = _flat_dist(enemy.position as Vector3, ally.position as Vector3)
			if ad <= rad:
				ally.poise = mini(int(ally.max_poise), int(ally.poise) + p_rest)
				if int(ally.broken_turns) > 0 and int(ally.poise) >= int(float(ally.max_poise) * 0.4):
					ally.broken_turns = 0
				ally.spawn_popup("号令 +%d势" % p_rest, Color(1.0, 0.80, 0.36), 1.18)
				ally.refresh_status_label()
				if combat_vfx != null and combat_vfx.has_method("play_stance_aura_burst"):
					combat_vfx.play_stance_aura_burst(ally.position as Vector3, Color(1.0, 0.68, 0.28))
				buffed_cnt += 1
				if ad < nearest_d:
					nearest_d = ad
					nearest_ally = ally
		var grant_txt: String = ""
		if nearest_ally != null and g_ap > 0:
			nearest_ally.ap = mini(int(nearest_ally.max_ap), int(nearest_ally.ap) + g_ap)
			nearest_ally.spawn_popup("+%d AP!" % g_ap, Color(1.0, 0.90, 0.38), 1.28)
			grant_txt = "，%s获赐 +%d AP" % [String(nearest_ally.display_name), g_ap]
		var counter_txt: String = ""
		if bool(mv.get("sets_counter", false)):
			enemy.counter_stance = true
			enemy.spawn_popup("铁桶反击!", Color(1.0, 0.80, 0.34), 1.22)
			enemy.refresh_status_label()
			counter_txt = "并自持反击守势"
		_push_log(scene, "%s暴喝【%s】：%d名同伙回复 +%d 架势%s%s！" % [String(enemy.display_name), mname, buffed_cnt, p_rest, grant_txt, counter_txt])

	elif mtype == "self_stance":
		var p_rest2: int = int(mv.get("poise_restore", 22))
		enemy.play_attack_lunge((enemy.position as Vector3) + (enemy._facing_world as Vector3) * 1.4, false)
		_play_sfx(sfx, "heal_chime")
		enemy.poise = mini(int(enemy.max_poise), int(enemy.poise) + p_rest2)
		enemy.broken_turns = 0
		if bool(mv.get("sets_counter", false)):
			enemy.counter_stance = true
		enemy.spawn_popup("霸体守势 +%d势!" % p_rest2, Color(1.0, 0.78, 0.34), 1.28)
		if combat_vfx != null and combat_vfx.has_method("play_stance_aura_burst"):
			combat_vfx.play_stance_aura_burst(enemy.position as Vector3, Color(1.0, 0.58, 0.24))
		enemy.refresh_status_label()
		_push_log(scene, "%s施展【%s】，回复 %d 架势并进入横刀反击守势！" % [String(enemy.display_name), mname, p_rest2])

	elif mtype == "ally":
		var ally_t = target_unit if (target_unit != null and bool(target_unit.alive)) else enemy
		var heal_v: int = int(mv.get("heal", 26))
		enemy.play_attack_lunge(ally_t.position as Vector3, false)
		_play_sfx(sfx, "heal_chime")
		if combat_vfx != null:
			if ally_t != enemy and combat_vfx.has_method("play_projectile_arc"):
				combat_vfx.play_projectile_arc(enemy.position as Vector3, ally_t.position as Vector3, "silver_needle_ap")
			elif combat_vfx.has_method("play_stance_aura_burst"):
				combat_vfx.play_stance_aura_burst(ally_t.position as Vector3, Color(0.42, 0.94, 0.62))
		ally_t.heal(heal_v)
		_push_log(scene, "%s替%s施展【%s】，恢复 %d 点气血！" % [String(enemy.display_name), String(ally_t.display_name), mname, heal_v])

	elif mtype == "leap":
		var from_p: Vector3 = enemy.position as Vector3
		moved_m = _flat_dist(from_p, target_pos)
		_play_sfx(sfx, "qinggong")
		if combat_vfx != null and combat_vfx.has_method("play_qinggong_trail"):
			combat_vfx.play_qinggong_trail(from_p, target_pos)
		enemy.launch_arc(target_pos, 2.2, 0.04 if fast_mode else 0.34)
		var tree: SceneTree = scene.get_tree() if (scene != null and is_instance_valid(scene)) else null
		if fast_mode:
			await _pause(scene, 0.02)
			enemy.position = target_pos
			if "_arc_active" in enemy:
				enemy._arc_active = false
		elif tree != null:
			var wt: float = 0.0
			while bool(enemy.is_moving_tactical()) and wt < 0.7 and bool(enemy.alive):
				_set_focus(scene, (enemy.position as Vector3) + Vector3(0.0, 1.30, 0.0))
				await tree.process_frame
				wt += scene.get_process_delta_time()
			if bool(enemy.is_moving_tactical()):
				enemy.position = target_pos
				if "_arc_active" in enemy:
					enemy._arc_active = false
		_push_log(scene, "%s施展【%s】轻身倒翻脱困，抢占有利身位！" % [String(enemy.display_name), mname])

	elif mtype == "area":
		var surf_k: String = String(mv.get("surface", ""))
		var sr: float = float(mv.get("surface_radius", 2.4))
		enemy.play_attack_lunge(target_pos, true)
		_play_sfx(sfx, "jar_shatter" if surf_k == "alcohol" else "qinggong")
		if combat_vfx != null and combat_vfx.has_method("play_projectile_arc"):
			combat_vfx.play_projectile_arc(enemy.position as Vector3, target_pos, "throw_wine" if surf_k == "alcohol" else "poison_mist")
		if surface_grid != null:
			surface_grid.check_and_shatter_jars(target_pos, sr)
			if not surf_k.is_empty():
				surface_grid.add_surface(surf_k, target_pos, sr, 4)
		var hit_cnt: int = 0
		var raw_admg: int = int(mv.get("dmg", 6))
		var raw_apdm: int = int(mv.get("poise_dmg", 5))
		for h in party:
			if h != null and bool(h.alive) and _flat_dist(h.position as Vector3, target_pos) <= sr + 0.55:
				var a_res: Dictionary = h.apply_damage(raw_admg, raw_apdm)
				dmg_dealt += int(a_res.get("hp_loss", 0))
				var broke_a: bool = bool(a_res.get("broke", false))
				h.play_hit_recoil(target_pos, broke_a)
				if broke_a:
					_play_sfx(sfx, "poise_break")
				hit_cnt += 1
		var surf_cn: String = "烈酒" if surf_k == "alcohol" else ("毒瘴" if surf_k == "poison" else "险地")
		_push_log(scene, "%s施展【%s】铺设 %.1fm【%s】（波及 %d 侠客）！" % [String(enemy.display_name), mname, sr, surf_cn, hit_cnt])

	elif mtype == "attack":
		var is_ranged: bool = _is_ranged_move(mv)
		# Respect Player Reaction Counter-Stance (【留步反撩】) on melee attacks (disabled if broken, scales with equipped weapon!)
		if not is_ranged and target_unit != null and bool(target_unit.alive) and bool(target_unit.counter_stance) and int(target_unit.broken_turns) <= 0:
			target_unit.counter_stance = false
			target_unit.play_attack_lunge(enemy.position as Vector3, false)
			_play_sfx(sfx, "blade_slash")
			if combat_vfx != null and combat_vfx.has_method("play_slash_arc"):
				combat_vfx.play_slash_arc(target_unit.position as Vector3, enemy.position as Vector3, "counter", Color(0.42, 0.96, 0.92))
			target_unit.spawn_popup("留步反撩!", Color(0.62, 0.94, 1.0), 1.45)
			var eq_b: int = int(target_unit.get_meta("equip_dmg_bonus")) if (target_unit.has_method("has_meta") and target_unit.has_meta("equip_dmg_bonus")) else 0
			var c_res: Dictionary = enemy.apply_damage(maxi(1, 26 + eq_b), 24)
			enemy.play_hit_recoil(target_unit.position as Vector3, true)
			if combat_vfx != null and combat_vfx.has_method("play_hit_burst"):
				combat_vfx.play_hit_burst((enemy.position as Vector3) + Vector3(0.0, 1.05, 0.0), Color(0.42, 0.96, 0.92), bool(c_res.get("broke", false)), true)
			if bool(c_res.get("broke", false)):
				_play_sfx(sfx, "poise_break")
			_trigger_hit_feedback(scene, 0.28, true)
			_push_log(scene, "%s触发【留步反撩】截断%s攻势，造成 %d 伤害！" % [String(target_unit.display_name), String(enemy.display_name), int(c_res.get("hp_loss", 0))])
			if not bool(enemy.alive):
				return {"ap_spent": ap_c, "dmg_dealt": 0, "moved_m": 0.0, "barked": did_bark}

		var hit_pos: Vector3 = (target_unit.position as Vector3) if target_unit != null else target_pos
		var elem: String = String(mv.get("element", ""))
		var kb: float = float(mv.get("knockback", 0.0))
		var is_palm: bool = (mid == "boss_shove_wave" or mid == "bandit_shoulder_ram")
		var is_heavy: bool = (mid in ["boss_cleave", "boss_shove_wave", "bandit_shoulder_ram", "spy_fire_bolt"])
		var hit_col: Color = Color(1.0, 0.44, 0.14) if elem == "fire" else (Color(1.0, 0.54, 0.20) if is_heavy else Color(0.96, 0.36, 0.24))

		enemy.play_attack_lunge(hit_pos, is_palm)
		# Audio feedback
		if mid == "spy_fire_bolt":
			_play_sfx(sfx, "crossbow_shot")
			_play_sfx(sfx, "fire_burst")
		elif is_ranged:
			_play_sfx(sfx, "crossbow_shot")
		elif mid == "boss_cleave":
			_play_sfx(sfx, "heavy_execute")
			_play_sfx(sfx, "palm_hit")
		elif is_palm:
			_play_sfx(sfx, "palm_hit")
		else:
			_play_sfx(sfx, "blade_slash")

		# Visual combat VFX
		if combat_vfx != null:
			if mid == "spy_fire_bolt":
				combat_vfx.play_projectile_arc(enemy.position as Vector3, hit_pos, "yang_flame_sword")
			elif mid == "spy_rapid_bolt":
				combat_vfx.play_projectile_arc(enemy.position as Vector3, hit_pos, "ice_needle")
			elif mid == "_civ_throw_stone":
				combat_vfx.play_projectile_arc(enemy.position as Vector3, hit_pos, "throw_wine")
			elif mid == "boss_cleave":
				combat_vfx.play_palm_shockwave(enemy.position as Vector3, hit_pos, Color(1.0, 0.44, 0.18))
				combat_vfx.play_slash_arc(enemy.position as Vector3, hit_pos, "blade", Color(1.0, 0.48, 0.18))
			elif is_palm:
				combat_vfx.play_palm_shockwave(enemy.position as Vector3, hit_pos, Color(1.0, 0.60, 0.22))
			else:
				combat_vfx.play_slash_arc(enemy.position as Vector3, hit_pos, "blade", hit_col)
		elif enemy.has_method("spawn_slash_vfx"):
			enemy.spawn_slash_vfx(hit_pos, hit_col)

		var high_ground: bool = (float((enemy.position as Vector3).y) - hit_pos.y) >= 0.55
		var flanked: bool = false
		if not is_ranged and target_unit != null:
			for ally in enemies:
				if ally != enemy and ally != null and bool(ally.alive) and _flat_dist(ally.position as Vector3, hit_pos) <= 2.8:
					flanked = true
					break
		var bonus_mult: float = (1.20 if high_ground else 1.0) * (1.12 if flanked else 1.0)
		var raw_d: int = int(round(float(mv.get("dmg", enemy.base_dmg)) * bonus_mult))
		var raw_pd: int = int(round(float(mv.get("poise_dmg", 12)) * (1.20 if high_ground else 1.0)))

		# Direct attack damage first, then surface reactions & wine jar shattering (captures full fire-sea/poison-blast dmg!)
		if target_unit != null and bool(target_unit.alive):
			var a_res2: Dictionary = target_unit.apply_damage(raw_d, raw_pd)
			dmg_dealt += int(a_res2.get("hp_loss", 0))
			var broke_now: bool = bool(a_res2.get("broke", false))
			target_unit.play_hit_recoil(enemy.position as Vector3, is_heavy or broke_now)
			if combat_vfx != null and combat_vfx.has_method("play_hit_burst"):
				combat_vfx.play_hit_burst(hit_pos + Vector3(0.0, 1.05, 0.0), hit_col, broke_now, is_heavy)
			if broke_now:
				_play_sfx(sfx, "poise_break")
			_trigger_hit_feedback(scene, 0.30 if (is_heavy or broke_now) else 0.18, true)
			var tag_parts: Array[String] = []
			if high_ground:
				tag_parts.append("高台+20%")
			if flanked:
				tag_parts.append("夹击")
			if broke_now:
				tag_parts.append("击破架势")
			var tag_s: String = ("（" + "·".join(tag_parts) + "）") if not tag_parts.is_empty() else ""
			_push_log(scene, "%s以【%s】命中%s，造成 %d 伤害%s！" % [String(enemy.display_name), mname, String(target_unit.display_name), int(a_res2.get("hp_loss", 0)), tag_s])

		if surface_grid != null:
			var hp_sum_before: int = 0
			for p_chk in party:
				if p_chk != null and bool(p_chk.alive):
					hp_sum_before += int(p_chk.hp)
			var surf_n: String = String(mv.get("surface", ""))
			var surf_r: float = float(mv.get("surface_radius", 2.0))
			if not surf_n.is_empty() or elem == "fire":
				surface_grid.check_and_shatter_jars(hit_pos, maxf(1.4, surf_r))
			elif is_heavy:
				surface_grid.check_and_shatter_jars(hit_pos, 1.3)
			if not surf_n.is_empty():
				surface_grid.add_surface(surf_n, hit_pos, surf_r, 3)
			var hp_sum_after: int = 0
			for p_chk2 in party:
				if p_chk2 != null and bool(p_chk2.alive):
					hp_sum_after += int(p_chk2.hp)
			if hp_sum_before > hp_sum_after:
				dmg_dealt += (hp_sum_before - hp_sum_after)

		if target_unit != null and bool(target_unit.alive):
			# Knockback Physics (Wall Crash / Qingxi Canal Splash / Fire-Poison Shove!)
			if kb > 0.1:
				var kb_dmg: int = _apply_enemy_knockback(scene, enemy, target_unit, mname, kb, surface_grid, space)
				dmg_dealt += kb_dmg

	enemy.refresh_status_label()
	return {"ap_spent": ap_c, "dmg_dealt": dmg_dealt, "moved_m": moved_m, "barked": did_bark}


static func _apply_enemy_knockback(
	scene: Node,
	enemy,
	target_unit,
	mname: String,
	kb: float,
	surface_grid,
	space: PhysicsDirectSpaceState3D
) -> int:
	var extra_dmg: int = 0
	var t_pos: Vector3 = target_unit.position as Vector3
	var e_pos: Vector3 = enemy.position as Vector3
	var dir: Vector3 = t_pos - e_pos
	dir.y = 0.0
	if dir.length_squared() < 0.0025:
		dir = Vector3(-1.0, 0.0, 0.0)
	var dir_n: Vector3 = dir.normalized()
	var dest: Vector3 = t_pos + dir_n * kb

	var wall_hit: bool = false
	if space != null:
		var wq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(t_pos + Vector3(0.0, 0.95, 0.0), dest + Vector3(0.0, 0.95, 0.0), 1)
		var whit: Dictionary = space.intersect_ray(wq)
		if not whit.is_empty():
			var wp: Vector3 = whit["position"] as Vector3
			dest = wp - dir_n * 0.45
			wall_hit = true

	if wall_hit:
		dest.y = _sample_y(scene, dest, t_pos.y)
		target_unit.launch_arc(dest, 0.55, 0.26)
		var w_res: Dictionary = target_unit.apply_damage(12, 18)
		extra_dmg += int(w_res.get("hp_loss", 0))
		target_unit.spawn_popup("撞墙震伤!", Color(1.0, 0.66, 0.24), 1.34)
		_push_log(scene, "%s被【%s】震撞障碍物，额外受到 12 撞击伤与 18 破势！" % [String(target_unit.display_name), mname])
	elif surface_grid != null and bool(surface_grid.is_in_creek(dest)):
		dest.y = -0.52
		target_unit.launch_arc(dest, 1.85, 0.42)
		target_unit.wet_turns = 3
		var c_res: Dictionary = target_unit.apply_damage(18, 22)
		extra_dmg += int(c_res.get("hp_loss", 0))
		surface_grid.spawn_water_ripple(dest)
		target_unit.spawn_popup("坠水湿身!", Color(0.45, 0.90, 1.0), 1.38)
		_push_log(scene, "%s一记【%s】将%s震落青溪河！触发坠伤与【湿身】！" % [String(enemy.display_name), mname, String(target_unit.display_name)])
	else:
		dest.y = _sample_y(scene, dest, t_pos.y)
		target_unit.launch_arc(dest, 0.78, 0.28)
		if surface_grid != null:
			surface_grid.check_and_shatter_jars(dest, 1.2)
			var dest_surf: String = _get_surface_at(surface_grid, dest)
			if dest_surf == "fire" or dest_surf == "poison":
				var h_res: Dictionary = target_unit.apply_damage(8, 6)
				extra_dmg += int(h_res.get("hp_loss", 0))
				target_unit.spawn_popup("震入火海!" if dest_surf == "fire" else "震入毒瘴!", Color(1.0, 0.50, 0.16), 1.32)
				_push_log(scene, "%s将%s推入%s，造成额外环境伤害！" % [String(enemy.display_name), String(target_unit.display_name), "火海" if dest_surf == "fire" else "毒瘴"])
	return extra_dmg


# ==============================================================================
# HELPERS & SAFE ACCESSORS
# ==============================================================================

static func _pick_skill_bark(mid: String, target_pos: Vector3, surface_grid, space: PhysicsDirectSpaceState3D, e_pos: Vector3, kb: float) -> String:
	match mid:
		"boss_cleave":
			return "断江重劈，统统沉河！"
		"boss_shove_wave":
			var kb_pred: Dictionary = _predict_knockback_outcome(e_pos, target_pos, kb, surface_grid, space)
			if String(kb_pred.get("kind", "")) == "creek":
				return "滚下青溪喝水去吧！"
			return "掀浪震岳，给我退！"
		"boss_rally":
			return "盐帮弟兄顶住，谁敢退半步！"
		"boss_iron_guard":
			return "来啊，老子横刀接着！"
		"spy_rapid_bolt":
			return "袖弩绝命，躲得了么！"
		"spy_fire_bolt":
			var s_at: String = _get_surface_at(surface_grid, target_pos)
			if s_at == "alcohol" or s_at == "poison" or _has_intact_jar_near(surface_grid, target_pos, 2.6):
				return "烈酒配火箭，烧成焦炭！"
			return "火箭焚身，看你往哪躲！"
		"spy_poison_caltrop":
			return "尝尝提刑司的淬毒铁蒺藜！"
		"spy_backflip":
			return "休想近身！"
		"bandit_slash":
			return "吃老子一刀！"
		"bandit_shoulder_ram":
			return "撞碎你这身骨头！"
		"bandit_wine_toss":
			return "泼他一身烈酒，弩手放火！"
		"bandit_salve":
			return "撑住，快敷金疮药！"
		"_civ_punch":
			return "别逼我动手！"
		"_civ_throw_stone":
			return "滚开！官差救命！"
		"liqi_blood_flurry":
			return "血衣双匕，三息取你性命！"
		"liqi_venom_dart":
			return "尝尝血衣楼的淬毒袖镖！"
		"liqi_shadow_leap":
			return "影踪难觅，背后受死！"
		"yan_armor_breaker":
			return "提刑重锏，震碎你的兵刃！"
		"yan_heavy_bolt":
			return "重弩穿甲，休想近闸！"
		"yan_iron_formation":
			return "铁衣列阵，水闸半步不退！"
		_:
			return ""


static func _predict_knockback_outcome(caster_pos: Vector3, target_pos: Vector3, kb: float, surface_grid, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var dir: Vector3 = target_pos - caster_pos
	dir.y = 0.0
	if dir.length_squared() < 0.0025:
		return {"kind": "none", "dest": target_pos}
	var dir_n: Vector3 = dir.normalized()
	var dest: Vector3 = target_pos + dir_n * kb
	if space != null:
		var wq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(target_pos + Vector3(0.0, 0.95, 0.0), dest + Vector3(0.0, 0.95, 0.0), 1)
		var whit: Dictionary = space.intersect_ray(wq)
		if not whit.is_empty():
			return {"kind": "wall", "dest": (whit["position"] as Vector3) - dir_n * 0.45}
	if surface_grid != null:
		if bool(surface_grid.is_in_creek(dest)):
			return {"kind": "creek", "dest": dest}
		var ds: String = _get_surface_at(surface_grid, dest)
		if ds == "fire" or ds == "poison":
			return {"kind": ds, "dest": dest}
		if _has_intact_jar_near(surface_grid, dest, 1.3):
			return {"kind": "jar", "dest": dest}
	return {"kind": "none", "dest": dest}


static func _has_lethal_cast_in_place(enemy, living_heroes: Array, move_list: Array[String], data: Dictionary, surface_grid, casts_this_turn: Dictionary) -> bool:
	var e_pos: Vector3 = enemy.position as Vector3
	for mid in move_list:
		var mv: Dictionary = _get_move_def(mid, data, enemy)
		if mv.is_empty() or String(mv.get("type", "attack")) != "attack":
			continue
		if not _can_use_skill_now(enemy, mid, mv, casts_this_turn):
			continue
		for hero in living_heroes:
			var hp: Vector3 = hero.position as Vector3
			if _flat_dist(e_pos, hp) <= _effective_skill_range(e_pos, hp, mv) + 0.55:
				var hg: float = 1.20 if (e_pos.y - hp.y) >= 0.55 else 1.0
				var pm: float = 1.50 if int(hero.broken_turns) > 0 else (0.70 if int(hero.poise) > 0 else 1.0)
				var est: int = int(round(float(mv.get("dmg", enemy.base_dmg)) * hg * pm))
				if est >= int(hero.hp):
					return true
	var _unused_sg = surface_grid
	return false


static func _can_use_skill_now(enemy, mid: String, mv: Dictionary, casts_this_turn: Dictionary) -> bool:
	var ap_c: int = int(mv.get("ap", 1))
	if int(enemy.ap) < ap_c:
		return false
	return _can_use_skill_with_budget(enemy, mid, mv, ap_c, casts_this_turn)


static func _can_use_skill_with_budget(enemy, mid: String, mv: Dictionary, ap_c: int, casts_this_turn: Dictionary) -> bool:
	if int(enemy.ap) < ap_c:
		return false
	if enemy.has_method("get_cooldown") and int(enemy.get_cooldown(mid)) > 0:
		return false
	var cd_t: int = int(mv.get("cd", 0))
	var max_casts: int = 1 if cd_t > 0 else 2
	if int(casts_this_turn.get(mid, 0)) >= max_casts:
		return false
	return true


static func _is_ranged_move(mv: Dictionary) -> bool:
	return bool(mv.get("ranged", false)) or float(mv.get("range", 2.5)) >= 5.0


static func _effective_skill_range(caster_pos: Vector3, target_pos: Vector3, mv: Dictionary) -> float:
	var base_r: float = float(mv.get("range", 2.5))
	var high_g: bool = (caster_pos.y - target_pos.y) >= 0.55
	return base_r + (1.5 if (high_g and base_r >= 4.0) else 0.0)


static func _sample_area_aim_points(living_heroes: Array, sr: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for h in living_heroes:
		pts.append(h.position as Vector3)
	for i in range(living_heroes.size()):
		for j in range(i + 1, living_heroes.size()):
			var p1: Vector3 = living_heroes[i].position as Vector3
			var p2: Vector3 = living_heroes[j].position as Vector3
			if _flat_dist(p1, p2) <= sr * 2.0 + 0.5:
				pts.append(p1.lerp(p2, 0.5))
	return pts


static func _team_has_fire_skill(living_allies: Array, data: Dictionary) -> bool:
	var moves_db: Dictionary = data.get("moves", {})
	for ally in living_allies:
		var mlist: Array[String] = get_enemy_moves_for(ally, data)
		for mid in mlist:
			if moves_db.has(mid):
				var mv: Dictionary = moves_db[mid] as Dictionary
				if String(mv.get("element", "")) == "fire" or String(mv.get("surface", "")) == "fire":
					return true
	return false


static func _calc_enemy_opp_penalty(start_pos: Vector3, end_pos: Vector3, living_heroes: Array) -> float:
	var pen: float = 0.0
	for h in living_heroes:
		if int(h.broken_turns) > 0:
			continue
		if float(h.atk_range) > 3.5:
			continue
		var d0: float = _flat_dist(start_pos, h.position as Vector3)
		var d1: float = _flat_dist(end_pos, h.position as Vector3)
		if d0 <= 2.45 and d1 > 2.65:
			pen += 22.0
	return pen


static func _probe_spot_safe(
	raw_pos: Vector3,
	ref_y: float,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	allow_indoors: bool,
	occ: Array[Vector3]
) -> Dictionary:
	if tactics != null and space != null:
		return tactics.probe_walkable_point(Vector2(raw_pos.x, raw_pos.z), ref_y, space, surface_grid, buildings, allow_indoors, occ)
	# Headless / no-physics fallback
	if surface_grid != null and bool(surface_grid.is_in_creek(raw_pos)):
		return {"ok": false, "pos": raw_pos, "reason": "creek"}
	for op in occ:
		if _flat_dist(op, raw_pos) < 0.78:
			return {"ok": false, "pos": raw_pos, "reason": "occupied"}
	return {"ok": true, "pos": Vector3(raw_pos.x, ref_y, raw_pos.z), "reason": ""}


static func _compute_path(
	enemy,
	dest: Vector3,
	tactics,
	surface_grid,
	space: PhysicsDirectSpaceState3D,
	buildings: Array,
	all_units: Array,
	party: Array,
	allow_indoors: bool
) -> Dictionary:
	if tactics != null and space != null:
		return tactics.find_tactical_path(enemy, dest, space, surface_grid, buildings, all_units, party, allow_indoors)
	# Fallback straight-line path when called without physics space
	var start_p: Vector3 = enemy.position as Vector3
	var dist: float = _flat_dist(start_p, dest)
	if dist < 0.35:
		return {"valid": false, "path_found": false, "points": [], "length_m": 0.0, "ap_cost": 0}
	var mpa: float = maxf(1.2, float(enemy.move_per_ap))
	var rem: float = maxf(0.0, dist - float(enemy.free_move_m))
	var ap_c: int = 0 if rem <= 0.05 else maxi(1, int(ceil(rem / mpa)))
	var next_f: float = maxf(0.0, float(enemy.free_move_m) + float(ap_c) * mpa - dist)
	return {
		"valid": ap_c <= int(enemy.ap),
		"path_found": true,
		"points": [start_p, dest],
		"length_m": dist,
		"ap_cost": ap_c,
		"next_free_m": next_f,
	}


static func _build_occupied_positions(all_units: Array, exclude_unit) -> Array[Vector3]:
	var occ: Array[Vector3] = []
	for u in all_units:
		if u != null and u != exclude_unit and bool(u.alive):
			occ.append(u.position as Vector3)
	return occ


static func _get_living_units(arr: Array) -> Array:
	var out: Array = []
	for u in arr:
		if u != null and bool(u.alive):
			out.append(u)
	return out


static func _find_nearest_unit(from_pos: Vector3, units: Array):
	var best = null
	var best_d: float = 1e9
	for u in units:
		if u == null or not bool(u.alive):
			continue
		var d: float = _flat_dist(from_pos, u.position as Vector3)
		if d < best_d:
			best_d = d
			best = u
	return best


static func _get_surface_at(surface_grid, pos: Vector3) -> String:
	if surface_grid == null or not surface_grid.has_method("get_surface_at"):
		return ""
	return String(surface_grid.get_surface_at(pos))


static func _has_intact_jar_near(surface_grid, pos: Vector3, radius: float) -> bool:
	if surface_grid == null or not surface_grid.has_method("get_intact_jars"):
		return false
	var jars: Array = surface_grid.get_intact_jars()
	for j in jars:
		if j is Dictionary:
			var jp: Vector3 = (j as Dictionary)["pos"] as Vector3
			if _flat_dist(jp, pos) <= radius:
				return true
	return false


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _get_space(scene: Node) -> PhysicsDirectSpaceState3D:
	if scene is Node3D:
		var w3d: World3D = (scene as Node3D).get_world_3d()
		if w3d != null:
			return w3d.direct_space_state
	return null


static func _battle_still_active(scene: Node) -> bool:
	if scene == null or not is_instance_valid(scene):
		return false
	if "_in_battle" in scene:
		return bool(scene.get("_in_battle"))
	return true


static func _set_focus(scene: Node, goal: Vector3) -> void:
	if scene == null or not is_instance_valid(scene):
		return
	if "_focus_goal" in scene:
		scene.set("_focus_goal", goal)
	if "_focus_gliding" in scene:
		scene.set("_focus_gliding", true)


static func _trigger_hit_feedback(scene: Node, shake_amp: float, do_hitstop: bool) -> void:
	if scene != null and is_instance_valid(scene) and scene.has_method("_trigger_hit_feedback"):
		scene.call("_trigger_hit_feedback", shake_amp, do_hitstop)


static func _push_log(scene: Node, msg: String) -> void:
	if scene != null and is_instance_valid(scene) and scene.has_method("_push_combat_log"):
		scene.call("_push_combat_log", msg)


static func _refresh_scene_ui(scene: Node) -> void:
	if scene != null and is_instance_valid(scene) and scene.has_method("_refresh_battle_ui"):
		scene.call("_refresh_battle_ui")


static func _sample_y(scene: Node, pos: Vector3, fallback_y: float) -> float:
	if scene != null and is_instance_valid(scene) and scene.has_method("_sample_walkable_y"):
		return float(scene.call("_sample_walkable_y", pos, fallback_y))
	return fallback_y


static func _play_sfx(sfx, sfx_id: String) -> void:
	if sfx != null and sfx.has_method("play"):
		sfx.play(sfx_id)


static func _pause(scene: Node, sec: float) -> void:
	if sec <= 0.0 or scene == null or not is_instance_valid(scene):
		return
	var tree: SceneTree = scene.get_tree()
	if tree != null:
		await tree.create_timer(sec).timeout


static func _accumulate_summary(summary: Dictionary, res: Dictionary, kind: String, mid: String) -> void:
	summary["ap_spent"] = int(summary["ap_spent"]) + int(res.get("ap_spent", 0))
	summary["dmg_dealt"] = int(summary["dmg_dealt"]) + int(res.get("dmg_dealt", 0))
	summary["moved_m"] = float(summary["moved_m"]) + float(res.get("moved_m", 0.0))
	(summary["skills_used"] as Array).append(mid)
	(summary["actions"] as Array).append({
		"kind": kind,
		"skill": mid,
		"ap_spent": int(res.get("ap_spent", 0)),
		"dmg_dealt": int(res.get("dmg_dealt", 0)),
		"moved_m": float(res.get("moved_m", 0.0)),
	})


static func _accumulate_move_summary(summary: Dictionary, res: Dictionary, tag: String) -> void:
	summary["ap_spent"] = int(summary["ap_spent"]) + int(res.get("ap_spent", 0))
	summary["moved_m"] = float(summary["moved_m"]) + float(res.get("moved_m", 0.0))
	(summary["actions"] as Array).append({
		"kind": tag,
		"ap_spent": int(res.get("ap_spent", 0)),
		"moved_m": float(res.get("moved_m", 0.0)),
	})
