extends SceneTree

## 《青溪寒刃》第一章（M7 · 烟雨画舫渡）端到端无头回归测试套件（T0..T10）
## 覆盖：
##   T0: 双 Chunk 蓝图零重叠 + 冷启/双镇总 Mesh < 950 + active_world_rect 扩展至 326.5
##   T1: 步行无缝穿越 X=110 界碑 + Chunk 标题切换 + 音频空间权重过渡 + 西侧无山体阻挡
##   T2: 七方势力声望系统（7 势力齐全 / 幂等因果同步 / 6 档态度 / 历史日志 / [J] 页签）
##   T3: 殷九娘 3 路招募 + 5 人编队（4 出战 + 1 替补互换）+ 全队代检（巧手7/内察7）+ 4 招与影刃追魂实伤
##   T4: 听月花魁画舫水上遭遇战（真实 AI + 运河 is_in_creek 判定与湿身/凝冰 + 柳如烟离间防 [R] 复刷）
##   T5: 九渡总闸房遭遇战（墨家水闸泄洪策略收益 + 防 [R] 复刷 + 真实 AI）
##   T6: 第一章关键 NPC 亡故遗物接棒与独狼交互防软锁
##   T7: 存读档 v1 -> v2 自动迁移 + 跨 Chunk 烟雨画舫渡无损存读档还原
##   T8: [M] 江湖舆图双镇直达传送（青溪渡 <-> 烟雨画舫渡）
##   T9: M6 留档 4 项代码边界 P2 回归（28m 跨区过滤 / 援兵遗物清理 / 花三爷反目提示 / 双镇民守卫独立溅射）
##   T10: 霞鹜文楷（LXGWWenKaiGB-Medium.ttf）核验 crpg_ch1_yanyu.json 与全部第一章文案 0 缺字
##
## 运行方式：Godot_v4.7.2 --headless --path godot_project --script res://tests/test_ch1_yanyu.gd

const MAIN_SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"
const CH1_DATA_PATH := "res://data/crpg_ch1_yanyu.json"
const FONT_MEDIUM_PATH := "res://assets/fonts/LXGWWenKaiGB-Medium.ttf"
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")
const WuxiaQingxiBlueprintScript = preload("res://scripts/crpg/wuxia_qingxi_blueprint.gd")
const TEMP_SAVE_DIR := "user://test_ch1_yanyu_saves/"

var _passed: int = 0
var _failed: int = 0
var _results: Array[String] = []


func _record(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		var line := "[PASS] %s%s" % [name, (" — " + detail) if detail != "" else ""]
		_results.append(line)
		print(line)
	else:
		_failed += 1
		var line := "[FAIL] %s%s" % [name, (" — " + detail) if detail != "" else ""]
		_results.append(line)
		printerr(line)


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _cleanup_temp_saves() -> void:
	for sid in WuxiaSaveSystemScript.SLOT_IDS:
		WuxiaSaveSystemScript.delete_slot(sid, TEMP_SAVE_DIR)
	var abs_d := ProjectSettings.globalize_path(TEMP_SAVE_DIR)
	if DirAccess.dir_exists_absolute(abs_d):
		DirAccess.remove_absolute(abs_d)


func _count_mesh_instances(node: Node) -> int:
	var n: int = 1 if (node is MeshInstance3D) else 0
	for ch in node.get_children():
		n += _count_mesh_instances(ch)
	return n


func _make_key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


func _find_button_by_text(node: Node, needle: String) -> Button:
	if node == null:
		return null
	if node is Button and (node as Button).text.find(needle) >= 0:
		return node as Button
	for ch in node.get_children():
		var found: Button = _find_button_by_text(ch, needle)
		if found != null:
			return found
	return null


func _node_has_text(node: Node, needle: String) -> bool:
	if node == null:
		return false
	if node is Label and (node as Label).text.find(needle) >= 0:
		return true
	if node is RichTextLabel and (node as RichTextLabel).text.find(needle) >= 0:
		return true
	if node is Button and (node as Button).text.find(needle) >= 0:
		return true
	for ch in node.get_children():
		if _node_has_text(ch, needle):
			return true
	return false


func _count_uid_across_pools(s, uid: String) -> int:
	var seen: Dictionary = {}
	for u in (s._party + s._reserve_party + s._town_npcs + s._enemies):
		if u != null and is_instance_valid(u) and String(u.unit_id) == uid:
			seen[u.get_instance_id()] = true
	return seen.size()


func _find_container(s, cid: String) -> Dictionary:
	if s._stealth_sys == null:
		return {}
	for c_v in s._stealth_sys.containers:
		if c_v is Dictionary and String((c_v as Dictionary).get("id", "")) == cid:
			return c_v as Dictionary
	return {}


func _find_any_unit(s, uid: String):
	for pool in [s._town_npcs, s._enemies, s._party, s._reserve_party]:
		var u = s._find_unit_by_id(pool, uid)
		if u != null:
			return u
	return null


func _collect_json_strings(val, out: Array[String]) -> void:
	if val is String:
		out.append(val)
	elif val is Array:
		for it in (val as Array):
			_collect_json_strings(it, out)
	elif val is Dictionary:
		for v in (val as Dictionary).values():
			_collect_json_strings(v, out)


func _run_all_tests() -> void:
	_cleanup_temp_saves()
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		_record("00_scene_load", false, "failed to load %s" % MAIN_SCENE_PATH)
		_finish()
		return

	var s = packed.instantiate()
	s._save_base_dir = TEMP_SAVE_DIR
	root.add_child(s)
	await process_frame
	await process_frame

	# ── T0: Dual-Chunk Zero Overlaps + Cold-Start & Dual-Town Mesh Budget + active_world_rect ──
	var yanyu_bp_scr = load("res://scripts/crpg/wuxia_yanyu_blueprint.gd")
	var qingxi_overlaps: int = int(WuxiaQingxiBlueprintScript.audit_zero_overlaps())
	var yanyu_overlaps: int = int(yanyu_bp_scr.audit_zero_overlaps()) if yanyu_bp_scr != null and yanyu_bp_scr.has_method("audit_zero_overlaps") else -1
	var mesh_base: int = _count_mesh_instances(s)
	var cold_chunk0_loaded: bool = s._chunk_mgr != null and s._chunk_mgr.is_chunk_loaded(Vector2i(0, 0))
	var cold_chunk1_unloaded: bool = s._chunk_mgr != null and (not s._chunk_mgr.is_chunk_loaded(Vector2i(1, 0)))
	var chunk1_registered: bool = s._chunk_mgr != null and s._chunk_mgr.has_registered_chunk(Vector2i(1, 0))

	# Save genuine PRE-YANYU baseline BEFORE Chunk(1,0) ever mounts (for authentic cross-chunk rollback anti-softlock test!)
	var sv_pre_yanyu: Dictionary = s.save_game_slot("slot_3", TEMP_SAVE_DIR)

	# Walk/stream across X=20..115 to trigger seamless mounting of Chunk(1,0)
	for px in [22.0, 55.0, 92.0, 115.0]:
		s._chunk_mgr.update_streaming(Vector3(px, 0.15, 0.0))
		await process_frame
	var chunk1_mounted: bool = s._chunk_mgr.is_chunk_loaded(Vector2i(1, 0))
	var mesh_dual: int = _count_mesh_instances(s)
	var world_rect: Rect2 = s._chunk_mgr.active_world_rect
	var rect_covers_3265: bool = (world_rect.position.x <= -106.0) and (world_rect.end.x >= 326.0)
	_record("T0_dual_chunk_overlaps_mesh_and_rect",
		qingxi_overlaps == 0 and yanyu_overlaps == 0 and mesh_base < 950 and cold_chunk0_loaded and cold_chunk1_unloaded and chunk1_registered and chunk1_mounted and mesh_dual < 950 and rect_covers_3265 and bool(sv_pre_yanyu.get("ok", false)),
		"overlaps=%d/%d mesh=%d->%d(<950) cold=%s/%s mounted=%s rect_x=[%.1f..%.1f]" % [
			qingxi_overlaps, yanyu_overlaps, mesh_base, mesh_dual,
			str(cold_chunk0_loaded), str(cold_chunk1_unloaded), str(chunk1_mounted),
			world_rect.position.x, world_rect.end.x
		])

	# Save pristine baseline (with both chunks registered) for later clean resets
	var sv_base_t0: Dictionary = s.save_game_slot("slot_2", TEMP_SAVE_DIR)

	# ── T1: GENUINE Seamless Walk Across X=110 Boundary (ZERO teleport!) + Live HUD Title / WorldNode / Arrived Flag + Audio + Open Corridor ──
	s._flags.erase("ch1_yanyu_arrived")
	s._active_world_node = "qingxi_town"
	s._snap_seamless_at(Vector3(107.2, 0.15, 0.0), 0.0, -34.0, 22.0, Vector3(1.0, 0.0, 0.0))
	await process_frame
	var start_x_t1: float = float(s._party[0].position.x)
	var title_before: String = String(s._top_title_lbl.text) if s._top_title_lbl != null else String(s._chunk_mgr.get_current_chunk_title(s._party[0].position))
	# Walk genuinely east across X=110.0 via real physics movement (NO _snap_seamless_at after crossing!)
	for _st in range(60):
		s._step_exploration_movement(Vector2(1.0, 0.0), true, 1.0 / 30.0)
		await process_frame
	await process_frame
	var walked_x_t1: float = float(s._party[0].position.x)
	var crossed_x110_real: bool = (start_x_t1 < 109.5) and (walked_x_t1 > 110.5)
	var title_after: String = String(s._top_title_lbl.text) if s._top_title_lbl != null else ""
	var chunk_title_at_player: String = String(s._chunk_mgr.get_current_chunk_title(s._party[0].position))
	var wnode_switched_ok: bool = (String(s._active_world_node) == "yanyu_boat") and bool(s._flags.get("ch1_yanyu_arrived", false))
	var title_switched_ok: bool = (title_before.find("青溪") >= 0) and (title_after.find("烟雨画舫渡") >= 0) and (chunk_title_at_player.find("烟雨画舫渡") >= 0)

	var conn_edges: Array = s._chunk_mgr.get_connected_edges(Vector2i(0, 0))
	var east_edge_ok: bool = conn_edges.has("east")
	# Check horizontal physics ray along Z=0 corridor X=102 -> 142 (must NOT hit any east mountain wall!)
	var west_corridor_clear := true
	var space_t1: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state if s.get_world_3d() != null else null
	if space_t1 != null:
		var rq := PhysicsRayQueryParameters3D.create(Vector3(102.0, 1.2, 0.0), Vector3(142.0, 1.2, 0.0))
		rq.collision_mask = 1
		var hit_m: Dictionary = space_t1.intersect_ray(rq)
		if not hit_m.is_empty():
			west_corridor_clear = false

	# Audio spatial mix transitions in Yanyu Boat Crossing
	var ad = s._audio_dir
	var audio_yanyu_ok := false
	if ad != null:
		ad.update_mix(0.5, Vector3(208.0, 0.15, 0.0), false, false, "", 1, true)
		var canal_w_ok: bool = float(ad.ambience_weights.get("canal", 0.0)) > 0.65 and float(ad.ambience_weights.get("cellar", 0.0)) < 0.05
		ad.update_mix(0.5, Vector3(220.0, 0.35, 0.0), false, false, "yanyu_flower_boat", 1, true)
		var boat_w_ok: bool = float(ad.ambience_weights.get("inn", 0.0)) > 0.65
		ad.update_mix(0.5, Vector3(250.0, 0.14, 42.0), false, false, "yanyu_watergate_hall", 1, true)
		var gate_w_ok: bool = float(ad.ambience_weights.get("cellar", 0.0)) > 0.65
		audio_yanyu_ok = canal_w_ok and boat_w_ok and gate_w_ok
	_record("T1_cross_x110_title_audio_and_open_corridor",
		crossed_x110_real and wnode_switched_ok and title_switched_ok and east_edge_ok and west_corridor_clear and audio_yanyu_ok,
		"walk_x=%.1f->%.1f wnode=%s arrived=%s title='%s'->'%s' east_conn=%s corridor_clear=%s audio_yanyu=%s" % [
			start_x_t1, walked_x_t1, String(s._active_world_node), str(bool(s._flags.get("ch1_yanyu_arrived", false))),
			title_before, title_after, str(east_edge_ok), str(west_corridor_clear), str(audio_yanyu_ok)
		])

	# ── T2: Seven-Faction Reputation System (7 Factions, Idempotent Causal Sync, 6 Tiers, History, [J] Tab) ──
	var fs = s._faction_sys
	var fs_exists: bool = (fs != null)
	var all_factions: Array = fs.get_all_factions() if fs_exists else []
	var expected_fids: Array[String] = ["qingya", "jiuyou", "xueyilou", "tixingsi", "chengshi", "yaowang", "moying"]
	var all_7_present := (all_factions.size() == 7)
	for fid in expected_fids:
		if not fs_exists or fs.get_faction(fid).is_empty():
			all_7_present = false

	var tiers_ok := false
	if fs_exists:
		var fs_scr = fs.get_script()
		tiers_ok = (
			String(fs_scr.get_standing_cn(-60)) == "死敌"
			and String(fs_scr.get_standing_cn(-50)) == "死敌"
			and String(fs_scr.get_standing_cn(-49)) == "敌视"
			and String(fs_scr.get_standing_cn(-20)) == "敌视"
			and String(fs_scr.get_standing_cn(-19)) == "戒备"
			and String(fs_scr.get_standing_cn(-5)) == "戒备"
			and String(fs_scr.get_standing_cn(-4)) == "中立"
			and String(fs_scr.get_standing_cn(0)) == "中立"
			and String(fs_scr.get_standing_cn(14)) == "中立"
			and String(fs_scr.get_standing_cn(15)) == "友善"
			and String(fs_scr.get_standing_cn(44)) == "友善"
			and String(fs_scr.get_standing_cn(45)) == "结盟"
			and String(fs_scr.get_standing_cn(55)) == "结盟"
		)

	var idempotent_ok := false
	var history_ok := false
	var ser_roundtrip_ok := false
	if fs_exists:
		fs.reset()
		var q_rep0: int = int(fs.get_rep("qingya"))
		var x_rep0: int = int(fs.get_rep("xueyilou"))
		var m_rep0: int = int(fs.get_rep("moying"))
		var test_flags := {
			"wuguan_allied": true,
			"ch1_contract_burned": true,
			"ch1_watergate_flooded": true,
		}
		var chg1: Array = fs.sync_from_flags(test_flags, false)
		var q_rep1: int = int(fs.get_rep("qingya"))
		var x_rep1: int = int(fs.get_rep("xueyilou"))
		var m_rep1: int = int(fs.get_rep("moying"))
		var chg2: Array = fs.sync_from_flags(test_flags, false)
		idempotent_ok = (
			not chg1.is_empty()
			and chg2.is_empty()
			and (q_rep1 == q_rep0 + 25)
			and (x_rep1 == x_rep0 - 25)
			and (m_rep1 == m_rep0 + 20)
			and int(fs.get_rep("qingya")) == q_rep1
			and int(fs.get_rep("xueyilou")) == x_rep1
		)
		history_ok = (fs.get_history_log() as Array).size() >= 3
		var ser_d: Dictionary = fs.serialize_state()
		fs.reset()
		fs.deserialize_state(ser_d)
		ser_roundtrip_ok = (int(fs.get_rep("qingya")) == q_rep1 and int(fs.get_rep("xueyilou")) == x_rep1 and int(fs.get_rep("moying")) == m_rep1)

	# Verify [J] modal switches to "factions" tab cleanly and renders all 7 faction names
	s._toggle_quest_log_action()
	await process_frame
	s._crpg_menus.set_quest_journal_tab("factions")
	await process_frame
	var j_factions_tab_ok: bool = (
		String(s._crpg_menus._active_mode) == "quest_log"
		and _node_has_text(s._crpg_menus._modal_panel, "青崖剑派")
		and _node_has_text(s._crpg_menus._modal_panel, "血衣楼")
		and _node_has_text(s._crpg_menus._modal_panel, "墨影机巧")
		and _node_has_text(s._crpg_menus._modal_panel, "结盟（≥+45）")
		and _node_has_text(s._crpg_menus._modal_panel, "戒备（-19~-5）")
	)
	s._crpg_menus.close_all_modals()
	await process_frame

	_record("T2_seven_factions_idempotent_tiers_and_ui",
		all_7_present and tiers_ok and idempotent_ok and history_ok and ser_roundtrip_ok and j_factions_tab_ok,
		"7f=%s tiers=%s idemp=%s hist=%s ser=%s j_tab=%s" % [
			str(all_7_present), str(tiers_ok), str(idempotent_ok),
			str(history_ok), str(ser_roundtrip_ok), str(j_factions_tab_ok)
		])

	# ── T3: Yin Jiuniang 3-Path Recruitment + 5-Hero Roster (4 Active + 1 Reserve Swap) + Skill Assist + 4 Moves & Shadow Chase Passive ──
	# Check all 3 recruitment dialogue paths exist when conditions are met!
	s._items_db.add_item("clue_blood_contract", 1, false)
	s._flags["has_blood_contract"] = true
	s._flags["enc_win_yanyu_boat"] = true
	s._sync_quests_and_hud(true)
	s._open_crpg_dialogue("yinjiuniang_talk")
	await process_frame
	var path1_contract: bool = _find_button_by_text(s._dialogue_ui._options_box, "归还焚契") != null
	var path2_weishi_jibian: bool = (_find_button_by_text(s._dialogue_ui._options_box, "威势镇服") != null) or (_find_button_by_text(s._dialogue_ui._options_box, "机变攻心") != null)
	var path3_slay_liqi: bool = _find_button_by_text(s._dialogue_ui._options_box, "斩厉七收编") != null
	s._dialogue_ui.close_dialogue()
	await process_frame
	s._flags.erase("enc_win_yanyu_boat")

	# Recruit Huasanye first (party=4), then recruit Yin Jiuniang via real dialogue button (5th hero -> 4 active + 1 reserve!)
	var rec_hua: Dictionary = s.recruit_companion("huasanye", 0)
	s._open_crpg_dialogue("yinjiuniang_talk")
	await process_frame
	var btn_rec_yin: Button = _find_button_by_text(s._dialogue_ui._options_box, "归还焚契")
	var clicked_rec_yin := false
	if btn_rec_yin != null and not btn_rec_yin.disabled:
		btn_rec_yin.pressed.emit()
		await process_frame
		s._dialogue_ui.handle_shortcut_key(KEY_E)
		clicked_rec_yin = true
	await process_frame
	await process_frame

	var total_roster_5: bool = (s._party.size() == 4) and (s._reserve_party.size() == 1) and ((s._party.size() + s._reserve_party.size()) == 5)
	var yin_zero_twin: bool = (_count_uid_across_pools(s, "yinjiuniang") + _count_uid_across_pools(s, "yinjiuniang_npc")) == 1

	# Swap Yin Jiuniang into active party if she landed in reserve (and test bidirectional swap!)
	var swap_ok := false
	if s._find_unit_by_id(s._reserve_party, "yinjiuniang") != null:
		var sw1: Dictionary = s.move_companion_to_active("yinjiuniang", "luqingshuang")
		swap_ok = bool(sw1.get("ok", false)) and s._find_unit_by_id(s._party, "yinjiuniang") != null and s._find_unit_by_id(s._reserve_party, "luqingshuang") != null
	elif s._find_unit_by_id(s._party, "yinjiuniang") != null:
		var sw_out: Dictionary = s.move_companion_to_reserve("yinjiuniang")
		var sw_in: Dictionary = s.move_companion_to_active("yinjiuniang")
		swap_ok = bool(sw_out.get("ok", false)) and bool(sw_in.get("ok", false)) and s._find_unit_by_id(s._party, "yinjiuniang") != null

	# Verify party-wide skill assist picks up Yin Jiuniang's qiaoshou=7 & neicha=7!
	var yin_u = s._find_unit_by_id(s._party, "yinjiuniang")
	var skills_assist_ok := false
	if yin_u != null:
		var best_qs := 0
		var best_nc := 0
		for pu in s._party:
			best_qs = maxi(best_qs, int((pu.skills_crpg as Dictionary).get("qiaoshou", 0)))
			best_nc = maxi(best_nc, int((pu.skills_crpg as Dictionary).get("neicha", 0)))
		skills_assist_ok = (int((yin_u.skills_crpg as Dictionary).get("qiaoshou", 0)) >= 7 and int((yin_u.skills_crpg as Dictionary).get("neicha", 0)) >= 7 and best_qs >= 7 and best_nc >= 7)

	# Verify Yin Jiuniang's 4 moves exist & passive "shadow_chase" deals +25% dmg & +10 qi on broken target in real battle!
	var yin_moves_ok := true
	for mid in ["yin_shadow_slash", "yin_cold_venom_dagger", "yin_phantom_step", "yin_throat_execute"]:
		if not (s._data.get("moves", {}) as Dictionary).has(mid):
			yin_moves_ok = false

	var passive_real_dmg_ok := false
	var shadow_chase_pred_ok := false
	var kill_refund_exact_ok := false
	var dmg_normal := 0
	var dmg_broken := 0
	var qi_delta_broken := 0
	if yin_u != null and yin_moves_ok:
		s._snap_seamless_at(Vector3(-9.2, 0.15, 0.5), -24.0, -40.0, 20.0, Vector3(1.0, 0.0, 0.0))
		s._enter_battle("normal")
		await process_frame
		var dummy_e = s._get_battle_enemies()[0] if not s._get_battle_enemies().is_empty() else null
		if dummy_e != null:
			var mv_ss: Dictionary = (s._data["moves"] as Dictionary)["yin_shadow_slash"] as Dictionary
			# Hit 1: unbroken front-facing target
			dummy_e.alive = true
			dummy_e.hp = 200
			dummy_e.max_hp = 200
			dummy_e.poise = 40
			dummy_e.broken_turns = 0
			yin_u.position = (dummy_e.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
			dummy_e.set_facing_dir(Vector3(-1.0, 0.0, 0.0)) # Facing Yin (NOT back-facing)
			yin_u.ap = 6
			yin_u.qi = 30
			var pred_norm: Dictionary = s._dos2_tactics.predict_skill_outcome(yin_u, "yin_shadow_slash", mv_ss, dummy_e.position as Vector3, dummy_e, s._get_battle_enemies(), s._party, s._surface_grid)
			var hp_b1: int = int(dummy_e.hp)
			s._execute_skill(yin_u, "yin_shadow_slash", dummy_e.position as Vector3, dummy_e)
			await process_frame
			dmg_normal = hp_b1 - int(dummy_e.hp)

			# Hit 2: broken-poise target -> Shadow Chase (+25% dmg & +10 qi) in BOTH live combat & DOS2 prediction!
			dummy_e.alive = true
			dummy_e.hp = 200
			dummy_e.poise = 0
			dummy_e.broken_turns = 1
			yin_u.ap = 6
			yin_u.qi = 30
			var pred_brk: Dictionary = s._dos2_tactics.predict_skill_outcome(yin_u, "yin_shadow_slash", mv_ss, dummy_e.position as Vector3, dummy_e, s._get_battle_enemies(), s._party, s._surface_grid)
			var pred_has_tag := false
			for pt_v in pred_brk.get("tags", []):
				if String(pt_v).find("影刃追魂") >= 0:
					pred_has_tag = true
					break
			var qi_b2: int = int(yin_u.qi)
			var hp_b2: int = int(dummy_e.hp)
			s._execute_skill(yin_u, "yin_shadow_slash", dummy_e.position as Vector3, dummy_e)
			await process_frame
			dmg_broken = hp_b2 - int(dummy_e.hp)
			qi_delta_broken = int(yin_u.qi) - qi_b2
			var move_qi_cost: int = int(mv_ss.get("qi", 0))
			passive_real_dmg_ok = (dmg_normal > 0) and (dmg_broken > dmg_normal) and (qi_delta_broken >= 10 - move_qi_cost)
			shadow_chase_pred_ok = pred_has_tag and int(pred_brk.get("dmg_est", 0)) == dmg_broken and int(pred_norm.get("dmg_est", 0)) == dmg_normal

			# Hit 3: Verify yin_throat_execute kill_ap_refund grants EXACTLY +2 AP (NOT double +4 AP!)
			dummy_e.alive = true
			dummy_e.hp = 5
			dummy_e.poise = 0
			dummy_e.broken_turns = 1
			yin_u.ap = 5
			yin_u.qi = 60
			yin_u.skill_cooldowns.clear()
			s._execute_skill(yin_u, "yin_throat_execute", dummy_e.position as Vector3, dummy_e)
			await process_frame
			# Starts at 5 AP -> spends 3 AP (=2) -> kills -> refunds EXACTLY +2 AP (=4, NOT 6!)
			kill_refund_exact_ok = (not bool(dummy_e.alive)) and (int(yin_u.ap) == 4)
		s._exit_battle_clean("")
		await process_frame

	_record("T3_yinjiuniang_3path_5party_assist_and_passive",
		path1_contract and path2_weishi_jibian and path3_slay_liqi and bool(rec_hua.get("ok", false)) and clicked_rec_yin and total_roster_5 and yin_zero_twin and swap_ok and skills_assist_ok and yin_moves_ok and passive_real_dmg_ok and shadow_chase_pred_ok and kill_refund_exact_ok,
		"3paths=%s/%s/%s 5p=%s twin0=%s swap=%s assist=%s moves=%s passive=%s(dmg %d->%d qi+%d) pred=%s kill_ap=%s" % [
			str(path1_contract), str(path2_weishi_jibian), str(path3_slay_liqi),
			str(total_roster_5), str(yin_zero_twin), str(swap_ok), str(skills_assist_ok),
			str(yin_moves_ok), str(passive_real_dmg_ok), dmg_normal, dmg_broken, qi_delta_broken,
			str(shadow_chase_pred_ok), str(kill_refund_exact_ok)
		])

	# ── T4: Yanyu Flower Boat Water Encounter (Real AI + Canal is_in_creek Safe vs Water + Liu Ruyan Payoff Anti-Farm) ──
	var sg = s._surface_grid
	var deck_safe: bool = (sg != null) and (not sg.is_in_creek(Vector3(220.0, 0.35, 0.0)))
	var gangplank_safe: bool = (sg != null) and (not sg.is_in_creek(Vector3(210.8, 0.32, 0.0)))
	var nbridge_safe: bool = (sg != null) and (not sg.is_in_creek(Vector3(220.0, 0.35, -44.0)))
	var sbridge_safe: bool = (sg != null) and (not sg.is_in_creek(Vector3(220.0, 0.35, 44.0)))
	var open_canal_wet: bool = (sg != null) and sg.is_in_creek(Vector3(220.0, -0.45, -24.0)) and sg.is_in_creek(Vector3(214.0, -0.45, 24.0))
	var canal_ice_ok := false
	if sg != null:
		sg.add_surface("ice", Vector3(220.0, -0.45, -24.0), 2.0, 2)
		canal_ice_ok = (String(sg.get_surface_at(Vector3(220.0, -0.45, -24.0))) == "ice")
		sg.clear_all()
	var creek_logic_ok: bool = deck_safe and gangplank_safe and nbridge_safe and sbridge_safe and open_canal_wet and canal_ice_ok

	s._flags["ch1_liu_allied"] = true
	s._on_dialogue_action("start_yanyu_boat_battle_shaken", "")
	await process_frame
	await process_frame
	var boat_enemies: Array = (s._get_battle_enemies() as Array).duplicate()
	var boat_started_ok: bool = bool(s._in_battle) and (String(s._active_encounter_id) == "yanyu_boat_ambush") and (boat_enemies.size() == 4)
	var liqi_u = s._find_unit_by_id(boat_enemies, "liqi_assassin")
	var liqi_hp_1: int = int(liqi_u.hp) if liqi_u != null else -1
	var liqi_poise_1: int = int(liqi_u.poise) if liqi_u != null else -1
	var liu_payoff_applied: bool = (liqi_u != null) and (liqi_poise_1 < int(liqi_u.max_poise) or liqi_hp_1 < int(liqi_u.max_hp))

	# Retreat [R] and re-enter -> Liu Ruyan shaken payoff MUST NOT re-farm!
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	s._on_dialogue_action("start_yanyu_boat_battle_shaken", "")
	await process_frame
	var liqi_u2 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var liu_payoff_no_refarm: bool = (liqi_u2 != null) and (int(liqi_u2.hp) == liqi_hp_1) and (int(liqi_u2.poise) == liqi_poise_1)

	# Run REAL enemy AI turn for Li Qi!
	var boat_ai_ok := false
	if liqi_u2 != null:
		liqi_u2.ap = 4
		liqi_u2.broken_turns = 0
		liqi_u2.stunned_ap_penalty = 0
		s._last_enemy_ai_results.clear()
		await s._run_enemy_ai(liqi_u2)
		await process_frame
		if not s._last_enemy_ai_results.is_empty():
			var b_ar: Dictionary = s._last_enemy_ai_results[s._last_enemy_ai_results.size() - 1]
			boat_ai_ok = int(b_ar.get("ap_spent", 0)) > 0 or not (b_ar.get("actions", []) as Array).is_empty()

	# Heal party & settle boat encounter victory cleanly
	for pu_h in s._party:
		pu_h.alive = true
		pu_h.hp = pu_h.max_hp
		pu_h.poise = pu_h.max_poise
	for be_k in s._get_battle_enemies():
		if is_instance_valid(be_k) and bool(be_k.alive):
			be_k.apply_damage(999, 999)
	s._check_battle_end()
	await process_frame
	await process_frame
	var boat_won_ok: bool = (not bool(s._in_battle)) and (bool(s._flags.get("enc_win_yanyu_boat", false)) or bool(s._flags.get("yanyu_boat_battle_won", false)))
	_record("T4_yanyu_boat_water_ai_creek_and_payoff_guard",
		creek_logic_ok and boat_started_ok and liu_payoff_applied and liu_payoff_no_refarm and boat_ai_ok and boat_won_ok,
		"creek=%s start=%s payoff=%s no_refarm=%s ai=%s won=%s" % [
			str(creek_logic_ok), str(boat_started_ok), str(liu_payoff_applied),
			str(liu_payoff_no_refarm), str(boat_ai_ok), str(boat_won_ok)
		])

	# ── T5: Nine-Ferries Watergate Encounter + Mohist Sluice Flood Pre-Battle Payoff & Anti-Farm (STRICT > rep assertion on clean baseline!) ──
	s._flags.erase("ch1_watergate_flooded")
	s._faction_sys.reset()
	s._faction_sys.sync_from_flags(s._flags, true)
	var moying_before: int = int(s._faction_sys.get_rep("moying"))
	s._on_dialogue_action("trigger_watergate_flood", "ch1_watergate_flooded")
	await process_frame
	var flood_flag_ok: bool = bool(s._flags.get("ch1_watergate_flooded", false))
	var moying_boosted: bool = int(s._faction_sys.get_rep("moying")) > moying_before

	s._on_dialogue_action("start_yanyu_watergate_battle_shaken", "")
	await process_frame
	await process_frame
	var wg_enemies: Array = (s._get_battle_enemies() as Array).duplicate()
	var wg_started_ok: bool = bool(s._in_battle) and (String(s._active_encounter_id) == "yanyu_watergate") and (wg_enemies.size() == 3)
	var yan_u = s._find_unit_by_id(wg_enemies, "yan_tieyi")
	var yan_hp_1: int = int(yan_u.hp) if yan_u != null else -1
	var yan_poise_1: int = int(yan_u.poise) if yan_u != null else -1
	var flood_payoff_ok: bool = (yan_u != null) and (yan_hp_1 < int(yan_u.max_hp) or yan_poise_1 < int(yan_u.max_poise) or int(yan_u.wet_turns) > 0)

	# Retreat [R] and re-enter -> flood payoff MUST NOT re-farm!
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	s._on_dialogue_action("start_yanyu_watergate_battle_shaken", "")
	await process_frame
	var yan_u2 = s._find_unit_by_id(s._get_battle_enemies(), "yan_tieyi")
	var flood_no_refarm: bool = (yan_u2 != null) and (int(yan_u2.hp) == yan_hp_1) and (int(yan_u2.poise) == yan_poise_1)

	# Run REAL enemy AI turn for Yan Tieyi!
	var wg_ai_ok := false
	if yan_u2 != null:
		yan_u2.ap = 4
		yan_u2.broken_turns = 0
		yan_u2.stunned_ap_penalty = 0
		s._last_enemy_ai_results.clear()
		await s._run_enemy_ai(yan_u2)
		await process_frame
		if not s._last_enemy_ai_results.is_empty():
			var w_ar: Dictionary = s._last_enemy_ai_results[s._last_enemy_ai_results.size() - 1]
			wg_ai_ok = int(w_ar.get("ap_spent", 0)) > 0 or not (w_ar.get("actions", []) as Array).is_empty()

	for pu_h2 in s._party:
		pu_h2.alive = true
		pu_h2.hp = pu_h2.max_hp
		pu_h2.poise = pu_h2.max_poise
	for we_k in s._get_battle_enemies():
		if is_instance_valid(we_k) and bool(we_k.alive):
			we_k.apply_damage(999, 999)
	s._check_battle_end()
	await process_frame
	await process_frame
	var wg_won_ok: bool = (not bool(s._in_battle)) and (bool(s._flags.get("enc_win_yanyu_watergate", false)) or bool(s._flags.get("yanyu_watergate_battle_won", false)))
	_record("T5_yanyu_watergate_flood_payoff_ai_and_guard",
		flood_flag_ok and moying_boosted and wg_started_ok and flood_payoff_ok and flood_no_refarm and wg_ai_ok and wg_won_ok,
		"flood=%s moying=%s start=%s payoff=%s no_refarm=%s ai=%s won=%s" % [
			str(flood_flag_ok), str(moying_boosted), str(wg_started_ok),
			str(flood_payoff_ok), str(flood_no_refarm), str(wg_ai_ok), str(wg_won_ok)
		])

	# ── T6: Chapter 1 Anti-Softlock (Kill 4 Key NPCs -> Relics -> Dead Block -> Quest & Solo Fallback 0 Softlock) ──
	# Roll back to clean slot_2 and mount Chunk(1,0) so all 4 Ch1 key NPCs are alive
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame

	var ch1_kill_spec: Array[Dictionary] = [
		{"uids": ["liu_ruyan"], "dlg": "liu_ruyan_talk", "relic": "clue_liu_letter"},
		{"uids": ["hu_banxian"], "dlg": "hu_banxian_talk", "relic": "clue_hu_ledger"},
		{"uids": ["liqi_assassin_npc", "liqi_assassin"], "dlg": "liqi_assassin_talk", "relic": "clue_liqi_token"},
		{"uids": ["yan_tieyi_npc", "yan_tieyi"], "dlg": "yan_tieyi_talk", "relic": "clue_yan_edict"},
	]
	for ks: Dictionary in ch1_kill_spec:
		for uid_cand: String in (ks["uids"] as Array):
			var ku = _find_any_unit(s, uid_cand)
			if ku != null and bool(ku.alive):
				ku.apply_damage(999, 999)
	s._spawn_corpse_loots_for_dead_enemies()
	await process_frame

	var ch1_dead_blocked := true
	var ch1_relics_found := true
	for ks2: Dictionary in ch1_kill_spec:
		var dlg_id: String = String(ks2["dlg"])
		s._open_crpg_dialogue(dlg_id)
		if s._dialogue_ui.is_open():
			ch1_dead_blocked = false
			s._dialogue_ui.close_dialogue()
		var need_relic: String = String(ks2["relic"])
		var found_r := false
		for uid_c: String in (ks2["uids"] as Array):
			var cd: Dictionary = _find_container(s, "corpse_" + uid_c)
			if not cd.is_empty():
				for it_v in (cd.get("items", []) as Array):
					if String((it_v as Dictionary).get("id", "")) == need_relic:
						found_r = true
						s._stealth_sys.loot_all_from_container(cd, s._items_db)
						break
		if not found_r:
			ch1_relics_found = false

	# Verify solo fallback dialogues open & advance Ch1 main/side quests cleanly!
	s._open_crpg_dialogue("ch1_solo_boat_altar")
	await process_frame
	var solo_boat_open: bool = bool(s._dialogue_ui.is_open())
	var btn_altar: Button = _find_button_by_text(s._dialogue_ui._options_box, "独狼检证")
	if btn_altar != null:
		btn_altar.pressed.emit()
		await process_frame
		s._dialogue_ui.handle_shortcut_key(KEY_E)
	s._dialogue_ui.close_dialogue()
	await process_frame

	s._open_crpg_dialogue("ch1_solo_watergate_lever")
	await process_frame
	var solo_wg_open: bool = bool(s._dialogue_ui.is_open())
	var btn_lever: Button = _find_button_by_text(s._dialogue_ui._options_box, "独狼开闸")
	if btn_lever != null:
		btn_lever.pressed.emit()
		await process_frame
		s._dialogue_ui.handle_shortcut_key(KEY_E)
	s._dialogue_ui.close_dialogue()
	await process_frame

	s._sync_quests_and_hud(true)
	var mq1_d: Dictionary = s._quest_log.get_quest("mq_ch1_yanyu_plot")
	var sq_wg_d: Dictionary = s._quest_log.get_quest("sq_ch1_watergate_lock")
	var sq_pw_d: Dictionary = s._quest_log.get_quest("sq_ch1_pawnshop_ledger")
	var ch1_quests_zero_softlock: bool = (
		not mq1_d.is_empty()
		and String(mq1_d.get("status", "")) == "completed"
		and String(sq_wg_d.get("status", "")) == "completed"
		and String(sq_pw_d.get("status", "")) == "completed"
	)
	_record("T6_ch1_anti_softlock_relics_and_solo_fallback",
		ch1_dead_blocked and ch1_relics_found and solo_boat_open and solo_wg_open and ch1_quests_zero_softlock,
		"dead_blk=%s relics=%s solo=%s/%s mq=%s wg=%s pawn=%s" % [
			str(ch1_dead_blocked), str(ch1_relics_found), str(solo_boat_open), str(solo_wg_open),
			String(mq1_d.get("status", "missing")), String(sq_wg_d.get("status", "missing")), String(sq_pw_d.get("status", "missing"))
		])

	# ── T7: Save/Load v1 -> v2 REAL Scene Load + Cross-Chunk Rollback Anti-Softlock + Yanyu Lossless Restore ──
	# 7a) Kill ALL 5 Ch1 NPCs & loot ALL 4 Ch1 containers while Chunk(1,0) is mounted, THEN load genuine PRE-YANYU save (slot_3) & v1 save via s.load_game_slot()!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	for kill_u_id: String in ["liu_ruyan", "hu_banxian", "liqi_assassin_npc", "yan_tieyi_npc", "yinjiuniang_npc"]:
		var ku_rb = _find_any_unit(s, kill_u_id)
		if ku_rb != null:
			ku_rb.apply_damage(999, 999)
	s._spawn_corpse_loots_for_dead_enemies()
	for loot_cid: String in ["ch1_pawn_vault", "ch1_boat_2f_chest", "ch1_watergate_box", "ch1_dock_smuggle"]:
		var lc_d: Dictionary = _find_container(s, loot_cid)
		if not lc_d.is_empty():
			lc_d["locked"] = false
			s._stealth_sys.loot_all_from_container(lc_d, s._items_db)
	# Roll back via REAL s.load_game_slot() to pre-Yanyu save (slot_3 saved BEFORE Chunk(1,0) mounted!)
	var ld_pre_yanyu: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	var pre_yanyu_revived_ok := bool(ld_pre_yanyu.get("ok", false))
	for chk_u_id: String in ["liu_ruyan", "hu_banxian", "liqi_assassin_npc", "yan_tieyi_npc", "yinjiuniang_npc"]:
		var ru_chk = _find_any_unit(s, chk_u_id)
		if ru_chk == null or (not bool(ru_chk.alive)) or int(ru_chk.hp) <= 0:
			pre_yanyu_revived_ok = false
	for chk_did: String in ["liu_ruyan_talk", "hu_banxian_talk", "liqi_assassin_talk", "yan_tieyi_talk", "yinjiuniang_talk"]:
		if s._is_dialogue_blocked_by_dead_npc(chk_did):
			pre_yanyu_revived_ok = false
	var pre_yanyu_chests_ok := true
	for chk_cid: String in ["ch1_pawn_vault", "ch1_boat_2f_chest", "ch1_watergate_box", "ch1_dock_smuggle"]:
		var cc_d: Dictionary = _find_container(s, chk_cid)
		if cc_d.is_empty() or (not bool(cc_d.get("locked", false))) or bool(cc_d.get("opened", true)) or (cc_d.get("items", []) as Array).is_empty():
			pre_yanyu_chests_ok = false

	# Also synthesize authentic M6 v1 save JSON & load into LIVE scene via s.load_game_slot() + verify v99 refusal!
	var v1_path := WuxiaSaveSystemScript.get_slot_path("slot_3", TEMP_SAVE_DIR)
	var v1_abs := ProjectSettings.globalize_path(v1_path)
	var vf := FileAccess.open(v1_abs, FileAccess.WRITE)
	vf.store_string(JSON.stringify({
		"version": 1,
		"flags": {"wuguan_allied": true},
		"party": [{"id": "shenjuan", "hp": 100, "pos": [-15.2, 0.15, 1.8]}],
		"world": {"dusk_mode": false},
	}, "  "))
	vf.close()
	var ld_v1: Dictionary = WuxiaSaveSystemScript.load_safe(v1_path)
	var v1_data: Dictionary = ld_v1.get("data", {}) as Dictionary
	var ld_v1_live: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	var v1_liu = _find_any_unit(s, "liu_ruyan")
	var v1_migrated_ok: bool = (
		bool(ld_v1.get("ok", false))
		and bool(ld_v1_live.get("ok", false))
		and int(v1_data.get("version", 0)) == 2
		and (v1_data.get("factions", null) is Dictionary)
		and String(v1_data.get("active_world_node", "")) == "qingxi_town"
		and v1_liu != null and bool(v1_liu.alive)
	)
	var vf_fut := FileAccess.open(v1_abs, FileAccess.WRITE)
	vf_fut.store_string("{\"version\": 99, \"flags\": {}, \"party\": [], \"world\": {}}")
	vf_fut.close()
	var v99_refused: bool = not bool(WuxiaSaveSystemScript.load_safe(v1_path).get("ok", true))

	# 7b) Save rich state in Yanyu (5 heroes, custom 7-faction rep, looted Ch1 container, Ch1 quests) -> move back to Qingxi & corrupt state -> load!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(212.5, 0.32, 0.0))
	await process_frame
	s.recruit_companion("huasanye", 0)
	s._on_dialogue_action("recruit_yinjiuniang", "yinjiuniang_recruited")
	await process_frame
	s._snap_seamless_at(Vector3(212.5, 0.32, 0.0), -20.0, -34.0, 20.0, Vector3(1.0, 0.0, 0.0))
	s._faction_sys.modify_rep("moying", 22, "单测校验墨影声望")
	s._faction_sys.modify_rep("xueyilou", -18, "单测校验血衣楼声望")
	var saved_moying: int = int(s._faction_sys.get_rep("moying"))
	var saved_xueyi: int = int(s._faction_sys.get_rep("xueyilou"))
	var dock_cnt: Dictionary = _find_container(s, "ch1_dock_smuggle")
	var dock_unlock_ok := false
	if not dock_cnt.is_empty():
		s._items_db.add_item("tool_lockpick", 2, false)
		var best_qs_hero = s._party[0]
		var best_qs_val := -1
		for pu_qs in s._party:
			var qv: int = int((pu_qs.skills_crpg as Dictionary).get("qiaoshou", 0))
			if qv > best_qs_val:
				best_qs_val = qv
				best_qs_hero = pu_qs
		var unl_r: Dictionary = s._stealth_sys.try_unlock_container(dock_cnt, best_qs_hero, s._items_db)
		dock_unlock_ok = bool(unl_r.get("ok", false)) and (not bool(dock_cnt.get("locked", true)))
		s._stealth_sys.loot_all_from_container(dock_cnt, s._items_db)
	s._flags["ch1_yanyu_arrived"] = true
	s._sync_quests_and_hud(true)
	var sv_yanyu: Dictionary = s.save_game_slot("slot_1", TEMP_SAVE_DIR)

	# Return to Qingxi & mutate state
	s._snap_seamless_at(Vector3(-15.2, 0.15, 1.8), -24.0, -34.0, 24.0, Vector3(1.0, 0.0, 0.0))
	s._faction_sys.reset()
	s._items_db.silver = 11
	s._flags.erase("ch1_yanyu_arrived")
	var ld_yanyu: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	await process_frame
	await process_frame
	var dock_cnt_post: Dictionary = _find_container(s, "ch1_dock_smuggle")
	var yanyu_restore_ok: bool = (
		bool(sv_yanyu.get("ok", false))
		and bool(ld_yanyu.get("ok", false))
		and dock_unlock_ok
		and s._chunk_mgr.is_chunk_loaded(Vector2i(1, 0))
		and float(s._party[0].position.x) > 190.0
		and int(s._faction_sys.get_rep("moying")) == saved_moying
		and int(s._faction_sys.get_rep("xueyilou")) == saved_xueyi
		and (s._party.size() + s._reserve_party.size()) == 5
		and (not dock_cnt_post.is_empty() and (not bool(dock_cnt_post.get("locked", true))) and (dock_cnt_post.get("items", []) as Array).is_empty())
		and not s._quest_log.get_quest("mq_ch1_yanyu_plot").is_empty()
	)
	_record("T7_save_v1_to_v2_and_cross_chunk_restore",
		pre_yanyu_revived_ok and pre_yanyu_chests_ok and v1_migrated_ok and v99_refused and yanyu_restore_ok,
		"rollback_npc=%s rollback_chests=%s v1_mig=%s v99_ref=%s yanyu_load=%s unl=%s pos_x=%.1f rep=%d/%d roster=%d+%d" % [
			str(pre_yanyu_revived_ok), str(pre_yanyu_chests_ok), str(v1_migrated_ok), str(v99_refused),
			str(yanyu_restore_ok), str(dock_unlock_ok), float(s._party[0].position.x),
			int(s._faction_sys.get_rep("moying")), int(s._faction_sys.get_rep("xueyilou")),
			s._party.size(), s._reserve_party.size()
		])

	# ── T8: [M] World Map Dual-Town Fast Travel (Qingxi <-> Yanyu) ──
	var map_ui = s._world_map_ui
	var unlocked_nodes: Array = map_ui.get_unlocked_nodes() if (map_ui != null and map_ui.has_method("get_unlocked_nodes")) else []
	var both_unlocked: bool = unlocked_nodes.has("qingxi_town") and unlocked_nodes.has("yanyu_boat")
	s._on_world_map_travel("qingxi_town", "青溪渡", false)
	await process_frame
	var qx_x: float = float(s._party[0].position.x)
	var back_qingxi_ok: bool = (qx_x < 20.0) and (String(map_ui.get_current_node()) == "qingxi_town")
	s._on_world_map_travel("yanyu_boat", "烟雨画舫渡", false)
	await process_frame
	var yy_x: float = float(s._party[0].position.x)
	var to_yanyu_ok: bool = (
		s._chunk_mgr.is_chunk_loaded(Vector2i(1, 0))
		and yy_x >= 115.0
		and String(map_ui.get_current_node()) == "yanyu_boat"
	)
	_record("T8_world_map_dual_town_fast_travel",
		both_unlocked and back_qingxi_ok and to_yanyu_ok,
		"unlocked=%s to_qx=%s(x=%.1f) to_yy=%s(x=%.1f)" % [
			str(unlocked_nodes), str(back_qingxi_ok), qx_x, str(to_yanyu_ok), yy_x
		])

	# ── T9: M6 4 Code-Boundary P2 Regressions ──
	# Roll back to clean slot_2 in Qingxi
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame

	# 9a) Cross-zone provoked 28m filter: provoke far NPC (Wuguan, X~44) and near NPC (West Inn, X~-40), retreat, press [B] beside near NPC -> ONLY <=28m joins!
	var near_npc = s._find_unit_by_id(s._town_npcs, "inn_guard")
	var far_npc = s._find_unit_by_id(s._town_npcs, "master_zhou")
	var p2_28m_ok := false
	if near_npc != null and far_npc != null:
		s._provoke_unit_into_combat(near_npc, false)
		s._provoke_unit_into_combat(far_npc, false)
		s._snap_seamless_at((near_npc.position as Vector3) + Vector3(1.8, 0.0, 0.6), -20.0, -34.0, 20.0, Vector3(-1.0, 0.0, 0.0))
		await process_frame
		s._unhandled_input(_make_key(KEY_B))
		await process_frame
		var foes_b: Array = s._get_battle_enemies()
		p2_28m_ok = bool(s._in_battle) and (near_npc in foes_b) and (not (far_npc in foes_b))
		s._exit_battle_clean("")
		await process_frame

	# 9b) Dynamic reinforcement corpse cleanup on retreat + wipe reset
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s.start_named_encounter("cellar", "normal")
	await process_frame
	var xbow_r = s._find_unit_by_id(s._get_battle_enemies(), "cellar_crossbow")
	var p2_reinf_corpse_ok := false
	if xbow_r != null:
		xbow_r.apply_damage(999, 999)
		s._spawn_corpse_loots_for_dead_enemies()
		var had_corpse_mid: bool = not _find_container(s, "corpse_cellar_crossbow").is_empty()
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		s.start_named_encounter("cellar", "normal")
		await process_frame
		s._handle_party_defeat()
		await process_frame
		s._recover_from_defeat()
		await process_frame
		var corpse_cleared_post: bool = _find_container(s, "corpse_cellar_crossbow").is_empty()
		p2_reinf_corpse_ok = had_corpse_mid and corpse_cleared_post

	# 9c) Unrecruited Huasanye provoked + fled alive -> npc_hostile_huasanye = true & [J]/[P] show hostile warning!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	var hua_p2 = s._find_unit_by_id(s._town_npcs, "huasanye")
	var p2_hua_hostile_ok := false
	if hua_p2 != null:
		s._party[0].position = (hua_p2.position as Vector3) + Vector3(1.6, 0.0, 0.0)
		s._perform_exploration_ambush(s._party[0], hua_p2)
		await process_frame
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		s._sync_quests_and_hud(true)
		var q_hua: Dictionary = s._quest_log.get_quest("sq_huasanye_ally")
		var q_has_hostile: bool = (String(q_hua.get("hud_hint", "")).find("反目") >= 0) or (String(q_hua.get("stage_title", "")).find("反目") >= 0) or (String(q_hua.get("summary", "")).find("反目") >= 0)
		s._toggle_party_roster_action()
		await process_frame
		var p_has_hostile: bool = _node_has_text(s._crpg_menus._modal_panel, "反目")
		s._crpg_menus.close_all_modals()
		await process_frame
		p2_hua_hostile_ok = bool(s._flags.get("npc_hostile_huasanye", false)) and q_has_hostile and p_has_hostile

	# 9d) Two separate provoked civilian battles independently trigger nearby guard opening splash!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	var civ1 = s._find_unit_by_id(s._town_npcs, "innkeeper_sun")
	var civ2 = s._find_unit_by_id(s._town_npcs, "master_zhou")
	var vig_guards: Array = []
	for tn_u in s._town_npcs:
		if tn_u != null and is_instance_valid(tn_u) and tn_u != civ1 and tn_u != civ2 and tn_u.has_meta("vigilant") and bool(tn_u.get_meta("vigilant")):
			vig_guards.append(tn_u)
	var guard_a = vig_guards[0] if vig_guards.size() >= 1 else null
	var guard_b = vig_guards[1] if vig_guards.size() >= 2 else null
	var p2_dual_splash_ok := false
	if civ1 != null and civ2 != null and guard_a != null and guard_b != null:
		# Ensure civ1 & civ2 stay well clear (>15m) of other vigilant guards so guard_a / guard_b are the sole local guards pulled!
		for vg_other in vig_guards:
			if vg_other != guard_a and vg_other != guard_b:
				vg_other.position = Vector3(-95.0, 0.15, -95.0)
		# Fight 1: stealth ambush civ1 beside guard_a -> guard_a takes opening ambush splash!
		guard_a.position = (civ1.position as Vector3) + Vector3(2.4, 0.0, 0.0)
		var ga_poise0: int = int(guard_a.poise)
		var ga_hp0: int = int(guard_a.hp)
		s._party[0].position = (civ1.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
		s._stealth_sys.set_stealth(s._party[0], true)
		s._perform_exploration_ambush(s._party[0], civ1)
		await process_frame
		var splash1_ok: bool = (int(guard_a.hp) < ga_hp0) or (int(guard_a.poise) < ga_poise0) or (int(guard_a.stunned_ap_penalty) > 0)
		s._exit_battle_clean("轻功脱战!")
		await process_frame

		# Fight 2: stealth ambush civ2 beside guard_b -> MUST ALSO trigger independent opening splash on guard_b!
		guard_b.position = (civ2.position as Vector3) + Vector3(2.4, 0.0, 0.0)
		var gb_poise0: int = int(guard_b.poise)
		var gb_hp0: int = int(guard_b.hp)
		s._party[0].position = (civ2.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
		s._stealth_sys.set_stealth(s._party[0], true)
		s._perform_exploration_ambush(s._party[0], civ2)
		await process_frame
		var splash2_ok: bool = (int(guard_b.hp) < gb_hp0) or (int(guard_b.poise) < gb_poise0) or (int(guard_b.stunned_ap_penalty) > 0)
		s._exit_battle_clean("")
		await process_frame
		p2_dual_splash_ok = splash1_ok and splash2_ok

	_record("T9_m6_4code_boundary_p2_regressions",
		p2_28m_ok and p2_reinf_corpse_ok and p2_hua_hostile_ok and p2_dual_splash_ok,
		"28m=%s reinf_corpse=%s hua_hostile=%s dual_splash=%s" % [
			str(p2_28m_ok), str(p2_reinf_corpse_ok), str(p2_hua_hostile_ok), str(p2_dual_splash_ok)
		])

	# ── T10: LXGWWenKaiGB-Medium.ttf Zero Missing Glyphs Across crpg_ch1_yanyu.json + Factions + Ch1 Quests ──
	var font_res: FontFile = load(FONT_MEDIUM_PATH) as FontFile
	var texts_t10: Array[String] = []
	var ch1_raw := FileAccess.get_file_as_string(CH1_DATA_PATH)
	var j10 := JSON.new()
	if j10.parse(ch1_raw) == OK:
		_collect_json_strings(j10.data, texts_t10)
	if s._faction_sys != null:
		_collect_json_strings(s._faction_sys.get_all_factions(), texts_t10)
	if s._quest_log != null:
		s._quest_log.unlock_chapter1_quests(true)
		_collect_json_strings(s._quest_log.get_all_quests(), texts_t10)

	var unique_cjk: Dictionary = {}
	var missing_glyphs: Array[String] = []
	if font_res != null:
		for txt: String in texts_t10:
			for ci in range(txt.length()):
				var cp: int = txt.unicode_at(ci)
				if cp >= 0x80 and not unique_cjk.has(cp):
					unique_cjk[cp] = true
					if not font_res.has_char(cp):
						missing_glyphs.append(txt.substr(ci, 1))
	_record("T10_lxgw_wenkai_zero_missing_glyphs_ch1",
		font_res != null and unique_cjk.size() >= 300 and missing_glyphs.is_empty(),
		"checked_cjk=%d missing=%d (%s)" % [unique_cjk.size(), missing_glyphs.size(), "".join(missing_glyphs)])

	# ── T11: Round-1 Review P0/P1 Targeted Regressions (Dialogue Scroll In-Viewport, Spy Edict Branch, Boss Shell Ambush/Retreat, Liu Post-Win Guard, Faction Log Newest-First, Map Tooltip Bounds) ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	var vp_t11 := s.get_viewport().get_visible_rect().size
	if vp_t11.x < 100.0:
		vp_t11 = Vector2(1920.0, 1080.0)

	# 11a) First-open dialogue scroll MUST sit cleanly inside viewport!
	s._open_crpg_dialogue("yinjiuniang_talk")
	await process_frame
	await process_frame
	var sw_rect: Rect2 = s._dialogue_ui._scroll_wrap.get_global_rect()
	var dlg_scroll_ok: bool = (
		bool(s._dialogue_ui._scroll_wrap.visible)
		and sw_rect.size.y >= 260.0
		and sw_rect.position.y >= 0.0
		and sw_rect.end.y <= vp_t11.y + 1.0
		and sw_rect.end.x <= vp_t11.x + 1.0
	)
	s._dialogue_ui.close_dialogue()
	await process_frame

	# 11b) Cross-chapter clue_spy_edict -> has_spy_edict unlocks Yan Tieyi 【手谕质问】!
	s._items_db.add_item("clue_spy_edict", 1, false)
	s._flags.erase("has_spy_edict")
	s._sync_quests_and_hud(true)
	s._open_crpg_dialogue("yan_tieyi_talk")
	await process_frame
	var spy_edict_branch_ok: bool = bool(s._flags.get("has_spy_edict", false)) and (_find_button_by_text(s._dialogue_ui._options_box, "手谕质问") != null)
	s._dialogue_ui.close_dialogue()
	await process_frame

	# 11c) Boss story shell ambush carries damage to real Boss, hides Liu Ruyan bystander, restores shell on [R] retreat, and hides Liu battle option after win!
	var liqi_shell = _find_any_unit(s, "liqi_assassin_npc")
	var liu_byst = _find_any_unit(s, "liu_ruyan")
	var boss_shell_flow_ok := false
	var bs_detail := "missing_shell"
	if liqi_shell != null:
		s._party[0].position = (liqi_shell.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
		s._perform_exploration_ambush(s._party[0], liqi_shell)
		await process_frame
		await process_frame
		var liqi_live = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
		var carried_dmg: bool = (liqi_live != null) and (int(liqi_live.hp) < int(liqi_live.max_hp))
		var no_twin_vis: bool = not bool(liqi_shell.visible)
		var liu_sheltered: bool = (liu_byst == null) or (not bool(liu_byst.visible))
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		# Return to 2F where liqi_assassin_npc stands so cutaway reveals 2F, verifying shell is cleanly visible & alive!
		s._snap_seamless_at((liqi_shell.position as Vector3) + Vector3(-1.4, 0.0, 0.0), -20.0, -34.0, 20.0, Vector3(1.0, 0.0, 0.0))
		await process_frame
		var shell_restored_retreat: bool = bool(liqi_shell.visible) and bool(liqi_shell.alive) and (liqi_shell in s._town_npcs)
		# Simulate victory and check liu_ruyan_talk hides option 4 (拔剑掀桌)
		s._flags["enc_win_yanyu_boat"] = true
		s._open_crpg_dialogue("liu_ruyan_talk")
		await process_frame
		var post_win_guarded: bool = (_find_button_by_text(s._dialogue_ui._options_box, "拔剑掀桌") == null)
		s._dialogue_ui.close_dialogue()
		await process_frame
		boss_shell_flow_ok = carried_dmg and no_twin_vis and liu_sheltered and shell_restored_retreat and post_win_guarded
		bs_detail = "dmg=%s twin=%s liu=%s ret=%s win=%s" % [str(carried_dmg), str(no_twin_vis), str(liu_sheltered), str(shell_restored_retreat), str(post_win_guarded)]

	# 11d) [J] Seven Factions history log newest-first (>24 entries keeps newest #26 at top!)
	s._faction_sys.reset()
	for hi_t in range(1, 27):
		s._faction_sys.modify_rep("qingya", 1, "单测日志第%d条" % hi_t)
	s._sync_quests_and_hud(true)
	s._toggle_quest_log_action()
	await process_frame
	s._crpg_menus.set_quest_journal_tab("factions")
	await process_frame
	var fac_log_newest_ok: bool = _node_has_text(s._crpg_menus._modal_panel, "单测日志第26条") and (not _node_has_text(s._crpg_menus._modal_panel, "单测日志第1条"))
	s._crpg_menus.close_all_modals()
	await process_frame

	# 11e) [M] World Map tooltip stays strictly inside viewport & reports 7 interiors for Yanyu!
	var map_tip_ok := false
	if s._world_map_ui != null:
		s._world_map_ui.open_map("yanyu_boat")
		await process_frame
		await process_frame
		var tip_r: Rect2 = s._world_map_ui._tooltip_panel.get_global_rect()
		var tip_txt: String = String(s._world_map_ui._tooltip_body.text)
		map_tip_ok = bool(s._world_map_ui._tooltip_panel.visible) and (tip_r.end.x <= vp_t11.x + 1.0) and (tip_r.end.y <= vp_t11.y + 1.0) and (tip_txt.find("7 处") >= 0)
		s._world_map_ui.close_map()
		await process_frame

	_record("T11_r1_review_p0_p1_regressions",
		dlg_scroll_ok and spy_edict_branch_ok and boss_shell_flow_ok and fac_log_newest_ok and map_tip_ok,
		"scroll=%s(y=%.0f..%.0f) spy_edict=%s boss_shell=%s(%s) fac_newest=%s map_tip=%s" % [
			str(dlg_scroll_ok), sw_rect.position.y, sw_rect.end.y,
			str(spy_edict_branch_ok), str(boss_shell_flow_ok), bs_detail, str(fac_log_newest_ok), str(map_tip_ok)
		])

	# ── T12: Round-2 Review Targeted Regressions (No Double Corpse Bag, Retreat+Save/Load Zero Twins, Sneak-Kill Wipe Shell Reset, Boat Live Peak Mesh < 950 & Boss Facing, Water Surface Reactions, Minimal v1 Quest Reset, 2F Cutaway Pill Suppression, Map East/West Alignment) ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame

	# 12a) Boat encounter live combat peak Mesh < 950 + Boss faces party + victory spawns SINGLE corpse bag (NO duplicate shell corpse!)
	s.start_named_encounter("yanyu_boat_ambush", "normal")
	await process_frame
	var liqi_b12 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var boss_faces_party_ok := false
	if liqi_b12 != null:
		var p_avg := Vector3.ZERO
		for pu12 in s._party:
			p_avg += pu12.position as Vector3
		p_avg /= float(maxi(1, s._party.size()))
		var to_party_xz := Vector2(p_avg.x - float(liqi_b12.position.x), p_avg.z - float(liqi_b12.position.z)).normalized()
		var face_xz := Vector2(float(liqi_b12._facing_world.x), float(liqi_b12._facing_world.z)).normalized()
		boss_faces_party_ok = to_party_xz.dot(face_xz) > 0.70
	if s._surface_grid != null and liqi_b12 != null:
		s._surface_grid.add_surface("alcohol", (liqi_b12.position as Vector3) + Vector3(-1.0, 0.0, 0.8), 2.4, 4)
		s._surface_grid.add_surface("fire", (liqi_b12.position as Vector3) + Vector3(-1.0, 0.0, 0.8), 2.2, 4)
	await process_frame
	var boat_live_peak_mesh: int = _count_mesh_instances(s)
	var boat_peak_mesh_ok: bool = (boat_live_peak_mesh < 950)
	# Kill all enemies -> check victory marks liqi_assassin_npc corpse_loot_spawned so no duplicate shell corpse spawns!
	for eb12 in s._get_battle_enemies():
		eb12.apply_damage(999, 999)
	s._check_battle_end()
	await process_frame
	s._spawn_corpse_loots_for_dead_enemies()
	var single_boss_corpse_ok: bool = (not _find_container(s, "corpse_liqi_assassin").is_empty()) and _find_container(s, "corpse_liqi_assassin_npc").is_empty()

	# 12b) [R] retreat + save/load preserves combat_hidden -> ZERO twin Bosses visible!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	s.start_named_encounter("yanyu_watergate", "normal")
	await process_frame
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	s.save_game_slot("slot_1", TEMP_SAVE_DIR)
	s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	await process_frame
	var yan_dyn12 = s._find_unit_by_id(s._enemies, "yan_tieyi")
	var yan_sh12 = s._find_unit_by_id(s._town_npcs, "yan_tieyi_npc")
	var retreat_save_zero_twin_ok: bool = (
		yan_sh12 != null and bool(yan_sh12.alive) and bool(yan_sh12.visible)
		and (yan_dyn12 == null or (not bool(yan_dyn12.visible) and bool(yan_dyn12.get_meta("combat_hidden", false))))
	)

	# 12c) Sneak-kill Boss story shell + party wipe -> _recover_from_defeat cleanly revives story shell & clears npc_dead!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	var liqi_sh_wk = _find_any_unit(s, "liqi_assassin_npc")
	var sneak_kill_wipe_ok := false
	if liqi_sh_wk != null:
		liqi_sh_wk.hp = 1
		s._party[0].position = (liqi_sh_wk.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
		s._perform_exploration_ambush(s._party[0], liqi_sh_wk)
		await process_frame
		s._handle_party_defeat()
		await process_frame
		s._recover_from_defeat()
		await process_frame
		sneak_kill_wipe_ok = (
			bool(liqi_sh_wk.alive)
			and int(liqi_sh_wk.hp) == int(liqi_sh_wk.max_hp)
			and (not bool(s._flags.get("npc_dead_liqi_assassin_npc", false)))
			and (not bool(liqi_sh_wk.get_meta("combat_hidden", false)))
			and (liqi_sh_wk in s._town_npcs)
		)

	# 12d) Watergate flood 'water' surface patch triggers fire->mist & ice->ice reactions cleanly!
	var water_surf_react_ok := false
	if s._surface_grid != null:
		s._surface_grid.clear_all()
		var wp12 := Vector3(249.5, 0.14, 42.0)
		s._surface_grid.add_surface("water", wp12, 3.8, 6)
		var is_water_init: bool = (String(s._surface_grid.get_surface_at(wp12)) == "water")
		s._surface_grid.add_surface("fire", wp12, 2.0, 3)
		var became_mist: bool = (String(s._surface_grid.get_surface_at(wp12)) == "mist")
		s._surface_grid.clear_all()
		s._surface_grid.add_surface("water", wp12, 3.8, 6)
		s._surface_grid.add_surface("ice", wp12, 2.0, 3)
		var became_ice: bool = (String(s._surface_grid.get_surface_at(wp12)) == "ice")
		s._surface_grid.clear_all()
		water_surf_react_ok = is_water_init and became_mist and became_ice

	# 12e) Minimal v1 save lacking 'quest_log' cleanly resets _quest_log (zero Ch1 quest leak!)
	s._quest_log.unlock_chapter1_quests(true)
	var min_v1_data: Dictionary = s.capture_save_data()
	min_v1_data.erase("quest_log")
	(min_v1_data["flags"] as Dictionary).erase("ch1_yanyu_arrived")
	min_v1_data["active_world_node"] = "qingxi_town"
	s.apply_save_data(min_v1_data)
	await process_frame
	var min_v1_quest_reset_ok: bool = s._quest_log.get_quest("mq_ch1_yanyu_plot").is_empty()

	# 12f) 2F cutaway suppresses external '听月画舫（无缝可进）' alt pill + World Map has Yanyu EAST of Qingxi!
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	s._snap_seamless_at(Vector3(218.4, 3.93, -1.2), -18.0, -40.0, 20.5, Vector3(0.55, 0.0, -0.84), Vector3(1.6, 1.35, -2.0))
	s._alt_highlight_on = true
	s._update_alt_pills()
	var boat_pill_suppressed_ok := true
	for pill_chk: PanelContainer in s._alt_pills:
		if pill_chk.visible and (pill_chk.get_child(0) as Label).text.find("无缝可进") >= 0 and (pill_chk.get_child(0) as Label).text.find("听") >= 0:
			boat_pill_suppressed_ok = false
	s._alt_highlight_on = false
	s._update_alt_pills()

	var map_east_west_ok := false
	if s._world_map_ui != null:
		var qx_nd: Dictionary = s._world_map_ui._nodes_by_id.get("qingxi_town", {}) as Dictionary
		var yy_nd: Dictionary = s._world_map_ui._nodes_by_id.get("yanyu_boat", {}) as Dictionary
		map_east_west_ok = float(yy_nd.get("norm_x", 0.0)) > float(qx_nd.get("norm_x", 1.0))

	_record("T12_r2_review_fixes_regressions",
		boat_peak_mesh_ok and boss_faces_party_ok and single_boss_corpse_ok and retreat_save_zero_twin_ok and sneak_kill_wipe_ok and water_surf_react_ok and min_v1_quest_reset_ok and boat_pill_suppressed_ok and map_east_west_ok,
		"peak_mesh=%d(<950) face=%s single_corpse=%s ret_twin=%s wipe_sh=%s water_rx=%s v1_qrst=%s pill_2f=%s map_ew=%s" % [
			boat_live_peak_mesh, str(boss_faces_party_ok), str(single_boss_corpse_ok),
			str(retreat_save_zero_twin_ok), str(sneak_kill_wipe_ok), str(water_surf_react_ok),
			str(min_v1_quest_reset_ok), str(boat_pill_suppressed_ok), str(map_east_west_ok)
		])

	# ── T13: Round-3 Review Hardening (Minimal v1 Direct Load Rollback + Mid-Battle Boss Kill & [R] Retreat Shell/Fallback Sync) ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame

	# 13a) Dirty world state (corpse + looted locked chest + mutated silver/bag) -> direct load minimal v1 save lacking containers_state & items_db -> FULL rollback!
	var liu_13 = _find_any_unit(s, "liu_ruyan")
	if liu_13 != null:
		liu_13.apply_damage(999, 999)
	s._spawn_corpse_loots_for_dead_enemies()
	var vault_13: Dictionary = _find_container(s, "ch1_pawn_vault")
	if not vault_13.is_empty():
		vault_13["locked"] = false
		s._stealth_sys.loot_all_from_container(vault_13, s._items_db)
	s._items_db.silver = 999
	s._items_db.add_item("clue_liqi_token", 1, false)
	var min_v1_p13 := WuxiaSaveSystemScript.get_slot_path("slot_3", TEMP_SAVE_DIR)
	var vf13 := FileAccess.open(ProjectSettings.globalize_path(min_v1_p13), FileAccess.WRITE)
	vf13.store_string(JSON.stringify({
		"version": 1,
		"flags": {"wuguan_allied": true},
		"party": [{"id": "shenjuan", "hp": 100, "pos": [-15.2, 0.15, 1.8]}],
		"world": {"dusk_mode": false},
	}, "  "))
	vf13.close()
	var ld_v1_13: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	var vault_post13: Dictionary = _find_container(s, "ch1_pawn_vault")
	var v1_dirty_rollback_ok: bool = (
		bool(ld_v1_13.get("ok", false))
		and _find_container(s, "corpse_liu_ruyan").is_empty()
		and (not vault_post13.is_empty()) and bool(vault_post13.get("locked", false)) and (not bool(vault_post13.get("opened", true)))
		and (not (vault_post13.get("items", []) as Array).is_empty())
		and int(s._items_db.silver) == 88
		and int(s._items_db.count_item("clue_liqi_token")) == 0
	)

	# 13b) Kill dynamic Boss liqi_assassin mid-battle while minions survive -> [R] retreat -> story shell MUST stay dead/un-talkable, NO duplicate corpse, and solo fallback altar unlocks!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	s.start_named_encounter("yanyu_boat_ambush", "normal")
	await process_frame
	var liqi_dyn13 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var mid_boss_retreat_ok := false
	if liqi_dyn13 != null:
		liqi_dyn13.apply_damage(999, 999)
		s._spawn_corpse_loots_for_dead_enemies()
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		s._spawn_corpse_loots_for_dead_enemies()
		var liqi_sh13 = _find_any_unit(s, "liqi_assassin_npc")
		s._open_crpg_dialogue("liqi_assassin_talk")
		var liqi_dlg_blocked: bool = not bool(s._dialogue_ui.is_open())
		if s._dialogue_ui.is_open():
			s._dialogue_ui.close_dialogue()
		var no_dup_corpse13: bool = _find_container(s, "corpse_liqi_assassin_npc").is_empty()
		# Move leader beside 2F solo altar and verify prompt unlocks!
		s._snap_seamless_at(Vector3(219.6, 3.93, -3.2), -20.0, -34.0, 20.0, Vector3(1.0, 0.0, 0.0))
		await process_frame
		await process_frame
		var solo_altar_ready: bool = String(s._active_interact.get("dialogue_id", "")) == "ch1_solo_boat_altar"
		mid_boss_retreat_ok = (
			liqi_sh13 != null
			and (not bool(liqi_sh13.alive))
			and (not bool(liqi_sh13.visible))
			and bool(s._flags.get("npc_dead_liqi_assassin_npc", false))
			and liqi_dlg_blocked
			and no_dup_corpse13
			and solo_altar_ready
		)

	_record("T13_r3_review_boss_retreat_and_v1_rollback",
		v1_dirty_rollback_ok and mid_boss_retreat_ok,
		"v1_dirty_rb=%s(silver=%d) mid_boss_retreat=%s" % [
			str(v1_dirty_rollback_ok), int(s._items_db.silver), str(mid_boss_retreat_ok)
		])

	# ── T14: Round-4 Review Regressions (All 3 Water Materials Dusk Sync + Parameterized Canal Uniforms + Boss Shell Light-Wound [R] Retreat -> Sneak Ambush No-Full-Heal) ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame

	# 14a) All 3 canal/sluice water materials sync u_dusk_blend & carry exact canal geometry uniforms (no Qingxi X=0 hardcode!)
	s._apply_lighting_mood(true)
	await process_frame
	var wmats_14: Array = s._find_all_water_canal_mats()
	var dusk_all_3_ok: bool = (wmats_14.size() == 3)
	for wm_i in wmats_14:
		if absf(float((wm_i as ShaderMaterial).get_shader_parameter("u_dusk_blend")) - 1.0) > 0.01:
			dusk_all_3_ok = false
	var yy_water_nd := s._chunk_mgr.find_child("YanyuEmeraldCanal", true, false) as MeshInstance3D
	var wg_water_nd := s._chunk_mgr.find_child("WatergateAnimatedSluiceWater", true, false) as MeshInstance3D
	var water_params_ok := false
	if yy_water_nd != null and yy_water_nd.material_override is ShaderMaterial and wg_water_nd != null and wg_water_nd.material_override is ShaderMaterial:
		var ym := yy_water_nd.material_override as ShaderMaterial
		var wgm := wg_water_nd.material_override as ShaderMaterial
		water_params_ok = (
			absf(float(ym.get_shader_parameter("canal_center_x")) - 220.0) < 0.5
			and absf(float(ym.get_shader_parameter("canal_half_width")) - 13.0) < 0.5
			and float(ym.get_shader_parameter("flower_boat_refl")) > 0.5
			and float(wgm.get_shader_parameter("canal_axis_x")) > 0.5
			and float(wgm.get_shader_parameter("sluice_indoor")) > 0.5
			and float(wgm.get_shader_parameter("canal_half_width")) < 2.0
		)
	s._apply_lighting_mood(false)
	await process_frame
	for wm_j in wmats_14:
		if absf(float((wm_j as ShaderMaterial).get_shader_parameter("u_dusk_blend"))) > 0.01:
			dusk_all_3_ok = false

	# 14b) Boss dialogue battle light wound (158 -> 130 HP) -> [R] retreat -> story shell preserves 130/158 (NOT 100/100!) -> sneak ambush strictly lowers HP below 130 (NO full-heal exploit!)
	s.start_named_encounter("yanyu_boat_ambush", "normal")
	await process_frame
	var liqi_dyn14 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var boss_shell_wound_ok := false
	var shell_hp_after_ret := -1
	var boss_hp_after_sneak := -1
	if liqi_dyn14 != null:
		liqi_dyn14.hp = 130
		liqi_dyn14.poise = 32
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		var liqi_sh14 = _find_any_unit(s, "liqi_assassin_npc")
		if liqi_sh14 != null:
			shell_hp_after_ret = int(liqi_sh14.hp)
			var shell_stats_ok: bool = (int(liqi_sh14.max_hp) == 158) and (int(liqi_sh14.hp) == 130) and liqi_sh14.has_meta("_encounter_profile_applied")
			# Now ambush the restored story shell!
			var amb_atk = s._party[0]
			amb_atk.position = (liqi_sh14.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
			s._perform_exploration_ambush(amb_atk, liqi_sh14)
			await process_frame
			var liqi_dyn14_post = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
			if liqi_dyn14_post != null:
				boss_hp_after_sneak = int(liqi_dyn14_post.hp)
				boss_shell_wound_ok = shell_stats_ok and (boss_hp_after_sneak > 0) and (boss_hp_after_sneak < 130)
			if bool(s._in_battle):
				s._exit_battle_clean("")
				await process_frame

	_record("T14_r4_water_dusk_params_and_boss_shell_wound_retreat",
		dusk_all_3_ok and water_params_ok and boss_shell_wound_ok,
		"dusk3=%s(n=%d) wparams=%s shell_wound=%s(ret=%d->sneak=%d)" % [
			str(dusk_all_3_ok), wmats_14.size(), str(water_params_ok),
			str(boss_shell_wound_ok), shell_hp_after_ret, boss_hp_after_sneak
		])

	# ── T15: Round-5 Final P1 Regressions (Quick Ambush Hidden Filter, Outdoor [B] Cross-Chunk Guard, Full-HP Poise-Only Save/Load Shell Ambush, Water Surface DOS2 Preview & Ice Slip) ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame

	# 15a) [P1-1] Kill minions & [R] retreat while Boss liqi_assassin lives -> pressing [F] on empty 1F MUST NOT hit combat_hidden dynamic liqi_assassin!
	s.start_named_encounter("yanyu_boat_ambush", "normal")
	await process_frame
	var liqi_15 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var liqi_15_pos := (liqi_15.position as Vector3) if liqi_15 != null else Vector3(220.0, 0.35, 0.0)
	for e_m15 in s._get_battle_enemies():
		if e_m15 != liqi_15 and bool(e_m15.alive):
			e_m15.apply_damage(999, 999)
	s._spawn_corpse_loots_for_dead_enemies()
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	s._snap_seamless_at(liqi_15_pos + Vector3(-1.2, 0.0, 0.0), -20.0, -34.0, 20.0, Vector3(1.0, 0.0, 0.0))
	await process_frame
	s._trigger_quick_ambush()
	await process_frame
	var p1_1_no_ghost_ambush_ok: bool = (not bool(s._in_battle)) and (liqi_15 == null or bool(liqi_15.get_meta("combat_hidden", false)))
	if bool(s._in_battle):
		s._exit_battle_clean("")
		await process_frame

	# 15b) [P1-2] After [R] retreat from yanyu_watergate, stepping outdoors within 28m and pressing [B] MUST NOT pull 220m-away Qingxi Bridge enemies or trigger fake kill!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(250.0, 0.14, 42.0))
	await process_frame
	s.start_named_encounter("yanyu_watergate", "normal")
	await process_frame
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	s._snap_seamless_at(Vector3(238.0, 0.14, 42.0), -20.0, -34.0, 20.0, Vector3(1.0, 0.0, 0.0))
	await process_frame
	s._trigger_contextual_battle_hotkey()
	await process_frame
	var p1_2_no_cross_chunk_b_ok: bool = not bool(s._in_battle)
	if bool(s._in_battle):
		s._exit_battle_clean("")
		await process_frame

	# 15c) [P1-3] Boss poise-only damage (hp==max_hp, poise<max_poise) -> [R] retreat -> save/load -> ambush shell MUST preserve reduced poise!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	s._chunk_mgr.ensure_chunk_loaded_at(Vector3(220.0, 0.15, 0.0))
	await process_frame
	s.start_named_encounter("yanyu_boat_ambush", "normal")
	await process_frame
	var liqi_p15 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
	var p1_3_poise_persist_ok := false
	var poise_post15 := -1
	if liqi_p15 != null:
		liqi_p15.hp = int(liqi_p15.max_hp)
		liqi_p15.poise = 18
		s._exit_battle_clean("轻功脱战!")
		await process_frame
		s.save_game_slot("slot_1", TEMP_SAVE_DIR)
		s.load_game_slot("slot_1", TEMP_SAVE_DIR)
		await process_frame
		var sh_p15 = _find_any_unit(s, "liqi_assassin_npc")
		if sh_p15 != null:
			var amb_u15 = s._party[0]
			amb_u15.position = (sh_p15.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
			s._perform_exploration_ambush(amb_u15, sh_p15)
			await process_frame
			var liqi_post15 = s._find_unit_by_id(s._get_battle_enemies(), "liqi_assassin")
			if liqi_post15 != null:
				poise_post15 = int(liqi_post15.poise)
				p1_3_poise_persist_ok = (poise_post15 <= 18) and (poise_post15 < int(liqi_post15.max_poise))
			if bool(s._in_battle):
				s._exit_battle_clean("")
				await process_frame

	# 15d) [P2-1 + REAL EXECUTE] Flood 'water' surface triggers BOTH DOS2 preview tags AND genuine _execute_skill wet-freeze poise break even when wet_turns == 0!
	var p2_1_water_pred_ok := false
	if s._surface_grid != null and s._dos2_tactics != null:
		s._surface_grid.clear_all()
		var wp15 := Vector3(249.5, 0.14, 42.0)
		s._surface_grid.add_surface("water", wp15, 3.5, 6)
		var sub_15 = s._find_unit_by_id(s._party, "subanxia")
		var dummy_e15 = _find_any_unit(s, "yan_tieyi_npc")
		if sub_15 != null and dummy_e15 != null:
			var old_pos_d: Vector3 = dummy_e15.position as Vector3
			var old_wet_d: int = int(dummy_e15.wet_turns)
			var old_hp_d: int = int(dummy_e15.hp)
			var old_poise_d: int = int(dummy_e15.poise)
			var old_brk_d: int = int(dummy_e15.broken_turns)
			dummy_e15.position = wp15
			dummy_e15.wet_turns = 0
			dummy_e15.hp = int(dummy_e15.max_hp)
			dummy_e15.poise = int(dummy_e15.max_poise)
			dummy_e15.broken_turns = 0
			sub_15.position = wp15 + Vector3(-2.5, 0.0, 0.0)
			sub_15.ap = 4
			sub_15.qi = 80
			sub_15.skill_cooldowns.clear()
			var ice_mv: Dictionary = (s._data.get("moves", {}) as Dictionary).get("ice_needle", {}) as Dictionary
			var pred_ice: Dictionary = s._dos2_tactics.predict_skill_outcome(sub_15, "ice_needle", ice_mv, wp15, dummy_e15, [dummy_e15], s._party, s._surface_grid)
			var tags_s := " ".join(pred_ice.get("tags", []) as Array)
			var pred_ok_15: bool = (tags_s.find("湿身凝冰") >= 0) and (tags_s.find("凝冰") >= 0)
			# Now execute REAL ice_needle onto water-soaked target with wet_turns==0 -> MUST break poise AND freeze water -> ice!
			s._execute_skill(sub_15, "ice_needle", wp15, dummy_e15)
			var exec_broke_15: bool = (int(dummy_e15.broken_turns) > 0) and (String(s._surface_grid.get_surface_at(wp15)) == "ice")
			p2_1_water_pred_ok = pred_ok_15 and exec_broke_15
			dummy_e15.position = old_pos_d
			dummy_e15.wet_turns = old_wet_d
			dummy_e15.hp = old_hp_d
			dummy_e15.poise = old_poise_d
			dummy_e15.broken_turns = old_brk_d
		s._surface_grid.clear_all()

	_record("T15_r5_final_p1_regressions",
		p1_1_no_ghost_ambush_ok and p1_2_no_cross_chunk_b_ok and p1_3_poise_persist_ok and p2_1_water_pred_ok,
		"no_ghost_f=%s no_cross_b=%s poise_persist=%s(p=%d) water_pred=%s" % [
			str(p1_1_no_ghost_ambush_ok), str(p1_2_no_cross_chunk_b_ok),
			str(p1_3_poise_persist_ok), poise_post15, str(p2_1_water_pred_ok)
		])

	s.queue_free()
	await process_frame
	_cleanup_temp_saves()
	_finish()


func _finish() -> void:
	print("=== CH1 YANYU REGRESSION SUMMARY (%d PASS / %d FAIL) ===" % [_passed, _failed])
	for line in _results:
		print("  ", line)
	quit(0 if _failed == 0 else 1)
