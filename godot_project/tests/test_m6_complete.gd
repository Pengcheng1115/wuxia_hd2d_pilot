extends SceneTree

## 《青溪寒刃》M6 全量收官回归单测（M6-3 两场新遭遇战真实AI与3D地表 + M6-4 死人对话拦截/遗册门禁 + M6-5 全状态无损存读档与缺键容灾 + M6-6 丝竹7轨 + R3 P2）
## 运行方式：Godot_v4.7.2 --headless --path godot_project --script res://tests/test_m6_complete.gd

const MAIN_SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")
const TEMP_SAVE_DIR := "user://test_m6_complete_saves/"

var _passed: int = 0
var _failed: int = 0
var _results: Array[String] = []


func _record(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		_results.append("[PASS] %s%s" % [name, (" — " + detail) if detail != "" else ""])
	else:
		_failed += 1
		_results.append("[FAIL] %s%s" % [name, (" — " + detail) if detail != "" else ""])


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


func _count_visible_unit_bars(s) -> int:
	var vis_cnt := 0
	for wid in s._unit_bar_widgets.keys():
		var wd = s._unit_bar_widgets[wid]
		if wd is Dictionary and wd.has("root"):
			var r_nd = wd["root"]
			if r_nd != null and is_instance_valid(r_nd) and (r_nd as Control).visible:
				vis_cnt += 1
	for pid in s._offscreen_pointers.keys():
		var ptr = s._offscreen_pointers[pid]
		if ptr != null and is_instance_valid(ptr) and (ptr as Control).visible:
			vis_cnt += 1
	return vis_cnt


func _collect_turn_bar_labels(s) -> Array[String]:
	var out: Array[String] = []
	if s._turn_order_box == null:
		return out
	for card in s._turn_order_box.get_children():
		if card is PanelContainer:
			var stack: Array = [card]
			var found_name := ""
			while not stack.is_empty():
				var cur = stack.pop_back()
				if cur is Label:
					var t := (cur as Label).text
					if t != "" and t != "行动中" and t != "友军" and t != "敌阵" and t.length() >= 2:
						found_name = t
						break
				for ch in cur.get_children():
					stack.append(ch)
			if found_name != "":
				out.append(found_name)
	return out


func _run_all_tests() -> void:
	_cleanup_temp_saves()
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		_record("scene_load", false, "failed to load main scene")
		_finish()
		return
	var s = packed.instantiate()
	s._save_base_dir = TEMP_SAVE_DIR
	root.add_child(s)
	await process_frame
	await process_frame

	# ── T0: Baseline Mesh Budget & R3 P2 Font Fallback ──
	var mesh_base := _count_mesh_instances(s)
	var brush_ok: bool = (s._font_brush != null) and ((s._font_brush is FontVariation) and not (s._font_brush as FontVariation).fallbacks.is_empty())
	_record("T0_mesh_budget_and_font_fallback", mesh_base < 950 and brush_ok,
		"mesh_base=%d (<950), brush_fallback=%s" % [mesh_base, str(brush_ok)])

	# ── T1: M6-6 Jiangnan BGM (3) + Spatial Ambience (4) Director ──
	var ad = s._audio_dir
	var tracks_ok: bool = (ad != null and ad.get_loaded_track_count() == 7)
	ad.update_mix(0.5, Vector3(-8.5, 0.15, 2.0), false, false, "", 1, true)
	var day_canal_ok: bool = (ad.current_bgm_id == "day" and float(ad.ambience_weights["canal"]) > 0.70 and float(ad.ambience_weights["market"]) > 0.50 and float(ad.ambience_weights["cellar"]) < 0.01)
	ad.update_mix(0.5, Vector3(-41.0, 0.3, -18.0), false, false, "inn_drunken_moon", 1, true)
	var inn_amb_ok: bool = (ad.current_bgm_id == "day" and float(ad.ambience_weights["inn"]) > 0.75 and float(ad.ambience_weights["canal"]) < 0.25)
	ad.update_mix(0.5, Vector3(-28.0, -3.36, 25.0), false, false, "apothecary_cellar", -1, true)
	var cellar_audio_ok: bool = (ad.current_bgm_id == "night" and float(ad.ambience_weights["cellar"]) > 0.85 and float(ad.ambience_weights["market"]) < 0.01)
	ad.update_mix(0.5, Vector3(-8.5, 0.15, 2.0), false, true, "", 1, true)
	var dusk_audio_ok: bool = (ad.current_bgm_id == "night" and float(ad.ambience_weights["market"]) < 0.35)
	ad.update_mix(0.5, Vector3(-8.5, 0.15, 2.0), true, false, "", 1, true)
	var btl_audio_ok: bool = (ad.current_bgm_id == "battle")
	_record("T1_M66_audio_director_7tracks_and_spatial_mix",
		tracks_ok and day_canal_ok and inn_amb_ok and cellar_audio_ok and dusk_audio_ok and btl_audio_ok,
		"tracks=%d/7 day_canal=%s inn=%s cellar=%s dusk=%s btl=%s" % [
			ad.get_loaded_track_count() if ad != null else 0,
			str(day_canal_ok), str(inn_amb_ok), str(cellar_audio_ok), str(dusk_audio_ok), str(btl_audio_ok)
		])

	# Save a pristine pre-recruitment / pre-battle checkpoint in slot_2 for T6 full-state rollback!
	var pre_mut_save: Dictionary = s.save_game_slot("slot_2", TEMP_SAVE_DIR)

	# ── T2: Recruit Huasanye + R3 P2 Reserve Lighting Sync & Key Unlock Toast Visibility After Modal Close ──
	var rec_r: Dictionary = s.recruit_companion("huasanye", 0)
	var mv_res: Dictionary = s.move_companion_to_reserve("luqingshuang")
	s._apply_lighting_mood(true)
	var lqs_res = s._find_unit_by_id(s._reserve_party, "luqingshuang")
	var res_night_ok: bool = (lqs_res != null and absf(float(lqs_res._night_blend) - 1.0) < 0.05)
	s._apply_lighting_mood(false)
	var rejoin_r: Dictionary = s.move_companion_to_active("luqingshuang")
	# R3 P2: Open real loot container modal -> unlock cnt_cellar_secret_box with key -> close modal -> _explore_log_panel MUST be visible!
	s._items_db.add_item("key_salt_cellar", 1, false)
	var cellar_box: Dictionary = {}
	for c_v in s._stealth_sys.containers:
		if String((c_v as Dictionary).get("id", "")) == "cnt_cellar_secret_box":
			cellar_box = c_v as Dictionary
			break
	s._crpg_menus.open_loot_container(cellar_box, s._items_db, s._party, s._active_party_idx, s._stealth_sys)
	await process_frame
	s._last_crpg_log = ""
	var unlock_btn: Button = _find_button_by_text(s._crpg_menus, "】开锁")
	var clicked_unlock_btn := false
	if unlock_btn != null and not unlock_btn.disabled:
		unlock_btn.pressed.emit()
		clicked_unlock_btn = true
	await process_frame # ui_paused_life=true hides panel while modal is open
	s._crpg_menus.close_all_modals()
	await process_frame # closing modal MUST restore _explore_log_panel.visible = true!
	var unlock_bcast_ok: bool = (
		clicked_unlock_btn
		and not bool(cellar_box.get("locked", true))
		and s._last_crpg_log.find("卷宗") >= 0
		and s._explore_log_panel != null
		and bool(s._explore_log_panel.visible)
		and s._explore_log_lbl != null
		and s._explore_log_lbl.text.find("卷宗") >= 0
	)
	_record("T2_R3_P2_reserve_rim_and_unlock_toast_visible",
		bool(rec_r.get("ok", false)) and bool(mv_res.get("ok", false)) and res_night_ok and bool(rejoin_r.get("ok", false)) and unlock_bcast_ok,
		"res_night=%s toast_vis=%s log='%s'" % [str(res_night_ok), str(s._explore_log_panel.visible if s._explore_log_panel != null else false), s._last_crpg_log])

	# ── T3: M6-3 Encounter A — Zuiyue Inn 2F Battle (Real Dialogue Button + Avatars + Real AI Turn + Live Mesh + Modals/Defeat Guards) ──
	# Verify [K] cannot bypass caught punishment modal!
	var caught_v = s._town_npcs[0]
	s._crpg_menus.open_caught_modal(caught_v, "摊主", s._party, {"id": "misc_fresh_carp", "qty": 1, "actually_stolen": false}, s._items_db)
	await process_frame
	s._unhandled_input(_make_key(KEY_K))
	await process_frame
	var caught_k_blocked: bool = (String(s._crpg_menus._active_mode) == "caught")
	s._crpg_menus.close_all_modals()
	await process_frame

	s._flags["upstairs_poisoned"] = true
	s._flags["wuguan_allied"] = true
	s._open_crpg_dialogue("qian_suanpan_talk")
	await process_frame
	var btn_inn_btl: Button = _find_button_by_text(s._dialogue_ui._options_box, "掀桌强夺")
	var clicked_inn_dlg := false
	if btn_inn_btl != null and not btn_inn_btl.disabled:
		btn_inn_btl.pressed.emit()
		await process_frame
		var btn_inn_go: Button = _find_button_by_text(s._dialogue_ui._options_box, "拔剑迎战")
		if btn_inn_go != null:
			btn_inn_go.pressed.emit()
			clicked_inn_dlg = true
	await process_frame
	await process_frame
	var inn_live_mesh := _count_mesh_instances(s)
	var inn_enemies: Array = (s._get_battle_enemies() as Array).duplicate()
	var inn_enemy_cnt: int = inn_enemies.size()
	var inn_all_2f: bool = (inn_enemy_cnt == 3 and s._in_battle and s._active_encounter_id == "inn_2f")
	var inn_poison_applied := true
	var inn_widgets_ok := true
	var inn_avatars_ok := true
	for e_i in inn_enemies:
		if float(e_i.position.y) < 3.0:
			inn_all_2f = false
		if int(e_i.hp) >= int(e_i.max_hp) or int(e_i.stunned_ap_penalty) < 1:
			inn_poison_applied = false
		if not s._unit_bar_widgets.has(String(e_i.unit_id)):
			inn_widgets_ok = false
		var av_p: String = s._resolve_unit_avatar_path(String(e_i.unit_id), false)
		if av_p.is_empty() or not ResourceLoader.exists(av_p):
			inn_avatars_ok = false
	var inn_party_2f: bool = (s._party.size() == 4)
	for p_i in s._party:
		if float(p_i.position.y) < 3.0:
			inn_party_2f = false
	var latch_hidden_in_btl: bool = (s._left_latch_row != null and not bool(s._left_latch_row.visible))
	var menu_portraits_ok := true
	for mp_id in ["inn2f_bodyguard", "inn2f_spy", "cellar_alchemist", "cellar_crossbow", "cellar_overseer"]:
		if s._crpg_menus._load_portrait(mp_id, false) == null or s._crpg_menus._load_portrait(mp_id, true) == null:
			menu_portraits_ok = false
	var inn_cut_ok: bool = (s._active_cutaway_id == "inn_drunken_moon" and s._active_cutaway_floor == 2)
	var save_blocked_in_btl: bool = not bool(s.save_game_slot("slot_3", TEMP_SAVE_DIR).get("ok", true))

	# Run at least 1 REAL enemy AI turn in Inn 2F!
	var inn_ai_acted := false
	var inn_ai_e = s._find_unit_by_id(inn_enemies, "inn2f_spy")
	if inn_ai_e == null and not inn_enemies.is_empty():
		inn_ai_e = inn_enemies[0]
	if inn_ai_e != null:
		inn_ai_e.ap = 4
		inn_ai_e.broken_turns = 0
		inn_ai_e.stunned_ap_penalty = 0
		s._last_enemy_ai_results.clear()
		await s._run_enemy_ai(inn_ai_e)
		await process_frame
		if not s._last_enemy_ai_results.is_empty():
			var ar: Dictionary = s._last_enemy_ai_results[s._last_enemy_ai_results.size() - 1]
			inn_ai_acted = int(ar.get("ap_spent", 0)) > 0 or int(ar.get("actions", []).size()) > 0
	# Ensure party stays alive after AI turn so victory test runs cleanly
	for p_heal in s._party:
		p_heal.alive = true
		p_heal.hp = p_heal.max_hp
		p_heal.poise = p_heal.max_poise
	# Settle Inn 2F victory
	for e_k in inn_enemies:
		if is_instance_valid(e_k) and bool(e_k.alive):
			e_k.apply_damage(999, 999)
	s._check_battle_end()
	await process_frame
	await process_frame
	var inn_won_ok: bool = (not s._in_battle) and bool(s._flags.get("inn_battle_won", false)) and bool(s._flags.get("npc_dead_qian_suanpan", false))
	var inn_zero_leaked_bars: bool = (_count_visible_unit_bars(s) == 0) and (not s._unit_bar_widgets.has("inn2f_bodyguard"))
	var qian_corpse_ok := false
	for c_v in s._stealth_sys.containers:
		var cd: Dictionary = c_v as Dictionary
		if String(cd.get("id", "")) == "corpse_qian_suanpan":
			var has_perm := false
			var has_ledg := false
			for it_v in cd.get("items", []):
				var iid := String((it_v as Dictionary).get("id", ""))
				if iid == "clue_salt_permit":
					has_perm = true
				elif iid == "clue_qian_will_ledger":
					has_ledg = true
			qian_corpse_ok = has_perm and has_ledg and int(cd.get("floor_idx", 0)) == 2
	_record("T3_M63_inn2f_dialogue_ai_avatars_and_cleanup",
		clicked_inn_dlg and caught_k_blocked and inn_all_2f and inn_poison_applied and inn_widgets_ok and inn_avatars_ok and menu_portraits_ok and latch_hidden_in_btl and inn_party_2f and inn_cut_ok and save_blocked_in_btl and inn_ai_acted and inn_live_mesh < 950 and inn_won_ok and inn_zero_leaked_bars and qian_corpse_ok,
		"dlg=%s caught_blk=%s avatars=%s menu_port=%s latch_hid=%s ai=%s live_mesh=%d(<950) zero_bars=%s corpse=%s" % [
			str(clicked_inn_dlg), str(caught_k_blocked), str(inn_avatars_ok), str(menu_portraits_ok), str(latch_hidden_in_btl), str(inn_ai_acted),
			inn_live_mesh, str(inn_zero_leaked_bars), str(qian_corpse_ok)
		])

	# ── T4: M6-3 Encounter B — Salt Cellar (Real Dialogue + Distinct Names/Avatars + Wide Party + Live Mesh <950 + Ranged AI + Surface Y≈-3.30 + Retreat/Defeat Guard) ──
	s._open_crpg_dialogue("cellar_overseer_talk")
	await process_frame
	var btn_cel_btl: Button = _find_button_by_text(s._dialogue_ui._options_box, "诈令乱阵")
	var clicked_cel_dlg := false
	if btn_cel_btl != null and not btn_cel_btl.disabled:
		btn_cel_btl.pressed.emit()
		await process_frame
		var btn_cel_go: Button = _find_button_by_text(s._dialogue_ui._options_box, "拔剑迎战")
		if btn_cel_go != null:
			btn_cel_go.pressed.emit()
			clicked_cel_dlg = true
	await process_frame
	await process_frame
	var cel_live_mesh := _count_mesh_instances(s)
	var cel_enemies: Array = (s._get_battle_enemies() as Array).duplicate()
	var cel_enemy_cnt: int = cel_enemies.size()
	var cel_all_down: bool = (cel_enemy_cnt == 3 and s._in_battle and s._active_encounter_id == "cellar")
	var cel_boss_full_hp := false
	var cel_avatars_ok := true
	for e_c in cel_enemies:
		if String(e_c.unit_id) == "cellar_overseer":
			cel_boss_full_hp = (int(e_c.max_hp) == 128 and int(e_c.hp) == 128)
		if float(e_c.position.y) > -2.0:
			cel_all_down = false
		var cav_p: String = s._resolve_unit_avatar_path(String(e_c.unit_id), false)
		if cav_p.is_empty() or not ResourceLoader.exists(cav_p):
			cel_avatars_ok = false
	var turn_lbls: Array[String] = _collect_turn_bar_labels(s)
	var cel_distinct_names_ok: bool = (turn_lbls.has("盐帮毒师") and turn_lbls.has("暗哨弩手") and turn_lbls.has("疤面洪"))
	var cel_party_down: bool = (s._party.size() == 4)
	var cel_min_sep := 99.0
	for pi in range(s._party.size()):
		if float(s._party[pi].position.y) > -2.0:
			cel_party_down = false
		for pj in range(pi + 1, s._party.size()):
			var d_pp := Vector2(float(s._party[pi].position.x) - float(s._party[pj].position.x), float(s._party[pi].position.z) - float(s._party[pj].position.z)).length()
			cel_min_sep = minf(cel_min_sep, d_pp)
	var cel_cut_ok: bool = (s._active_cutaway_id == "apothecary_cellar" and s._active_cutaway_floor == -1)

	# Run REAL ranged AI turn for cellar_crossbow (previously deadlocked by Z[-18,18] & Y=1.25 clamp!)
	var cel_xbow = s._find_unit_by_id(cel_enemies, "cellar_crossbow")
	var xbow_ai_ok := false
	var xbow_ap_spent := 0
	if cel_xbow != null:
		var xbow_pos0: Vector3 = cel_xbow.position as Vector3
		cel_xbow.ap = 4
		cel_xbow.broken_turns = 0
		s._last_enemy_ai_results.clear()
		await s._run_enemy_ai(cel_xbow)
		await process_frame
		if not s._last_enemy_ai_results.is_empty():
			var xres: Dictionary = s._last_enemy_ai_results[s._last_enemy_ai_results.size() - 1]
			xbow_ap_spent = int(xres.get("ap_spent", 0))
			var xacts: Array = xres.get("actions", []) as Array
			# Must actually spend AP and NOT blindly backflip away without attacking/advancing!
			var xbow_moved_west: bool = float(cel_xbow.position.x) < xbow_pos0.x - 0.3
			xbow_ai_ok = (xbow_ap_spent > 0) and (not xacts.is_empty()) and (xbow_moved_west or xbow_ap_spent >= 2)

	# Run REAL cellar_alchemist AI turn + verify cellar elemental surface Y ≈ -3.30 (NOT floating at -0.42!) & ZERO cross-floor street bleed!
	var cel_alch = s._find_unit_by_id(cel_enemies, "cellar_alchemist")
	var alch_ai_ok := false
	if cel_alch != null:
		cel_alch.ap = 4
		cel_alch.broken_turns = 0
		s._last_enemy_ai_results.clear()
		await s._run_enemy_ai(cel_alch)
		await process_frame
		if not s._last_enemy_ai_results.is_empty():
			var ares: Dictionary = s._last_enemy_ai_results[s._last_enemy_ai_results.size() - 1]
			alch_ai_ok = int(ares.get("ap_spent", 0)) > 0
	# Find a cellar-floor surface patch (Y < -2.0) cast by alchemist (or cast one if AI chose melee/salve) and verify 3D Y ≈ -3.30 + ZERO cross-floor street bleed!
	var cellar_patch: Dictionary = {}
	for p_chk in s._surface_grid._patches:
		if p_chk is Dictionary and float(((p_chk as Dictionary)["pos"] as Vector3).y) < -2.0:
			cellar_patch = p_chk as Dictionary
			break
	if cellar_patch.is_empty():
		s._surface_grid.add_surface("poison", Vector3(-28.0, -3.36, 25.0), 2.4, 3)
		for p_chk2 in s._surface_grid._patches:
			if p_chk2 is Dictionary and float(((p_chk2 as Dictionary)["pos"] as Vector3).y) < -2.0:
				cellar_patch = p_chk2 as Dictionary
				break
	var surf_y_ok := false
	var surf_no_floor_bleed := false
	var surf_y_val := 99.0
	if not cellar_patch.is_empty():
		var sp_nd: Node3D = cellar_patch["node"] as Node3D
		var sp_p: Vector3 = cellar_patch["pos"] as Vector3
		surf_y_val = sp_nd.position.y
		surf_y_ok = (surf_y_val >= -3.45 and surf_y_val <= -3.15)
		var hit_cellar: String = s._surface_grid.get_surface_at(Vector3(sp_p.x, -3.36, sp_p.z))
		var hit_street: String = s._surface_grid.get_surface_at(Vector3(sp_p.x, 0.15, sp_p.z))
		surf_no_floor_bleed = (hit_cellar != "" and hit_street == "")

	# Heal party before defeat/retreat sub-checks
	for p_h2 in s._party:
		p_h2.alive = true
		p_h2.hp = p_h2.max_hp
		p_h2.poise = p_h2.max_poise

	# Verify defeat overlay [F9] fallback (when no quicksave/autosave exists) opens Save/Load ABOVE _defeat_overlay + defeat recovery doesn't resurrect Inn 2F Qian Suanpan!
	WuxiaSaveSystemScript.delete_slot("quicksave", TEMP_SAVE_DIR)
	WuxiaSaveSystemScript.delete_slot("autosave", TEMP_SAVE_DIR)
	s._handle_party_defeat()
	await process_frame
	s._unhandled_input(_make_key(KEY_F9)) # No quicksave/autosave -> MUST open save_load ABOVE _defeat_overlay!
	await process_frame
	var defeat_f9_zorder_ok: bool = (
		String(s._crpg_menus._active_mode) == "save_load"
		and s._crpg_menus.get_index() > s._defeat_overlay.get_index()
	)
	s._crpg_menus.close_all_modals()
	s._recover_from_defeat()
	await process_frame
	var qian_still_dead: bool = bool(s._flags.get("npc_dead_qian_suanpan", false))
	var qian_u = s._find_unit_by_id(s._enemies, "qian_suanpan")
	if qian_u != null:
		qian_still_dead = qian_still_dead and (not bool(qian_u.alive)) and (not bool(qian_u.visible))

	# Re-enter cellar, test [R] retreat doesn't respawn killed dynamic reinforcement + bridge battle does NOT pull cellar enemies + cellar lighting mood!
	s.start_named_encounter("cellar", "normal")
	await process_frame
	var cellar_lighting_ok: bool = (
		s._active_cutaway_floor == -1
		and bool(s._cellar_lighting_active)
		and float(s._sun.light_energy) <= 0.55
		and not bool(s._sun.shadow_enabled)
	)
	var overseer_art_ok: bool = (
		s._resolve_unit_avatar_path("cellar_overseer", false).ends_with("cellar_overseer_avatar.png")
		and s._resolve_unit_avatar_path("cellar_overseer", true).ends_with("cellar_overseer_bust.png")
		and ResourceLoader.exists("res://assets/sprites/wuxia_8dir/cellar_overseer_sheet.png")
	)
	# Test cellar floor=-1 exploration raycast max_y filter hits cellar floor (Y < -2.0) rather than Y=0.0 ceiling slab!
	var space_cel: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state if s.get_world_3d() != null else null
	var cel_ray_ok := false
	if space_cel != null and s._dos2_tactics != null and s._cam != null:
		s._set_shot(Vector3(-27.4, -2.05, 25.5), -14.0, -42.0, 16.4)
		await process_frame
		var scr_pt: Vector2 = s._cam.unproject_position(Vector3(-26.4, -3.36, 25.0))
		var max_ye_chk := -0.8 if s._active_cutaway_floor == -1 else (6.8 if s._active_cutaway_floor == 2 else 3.2)
		var r_cel: Dictionary = s._dos2_tactics.raycast_walkable_ground(s._cam, scr_pt, space_cel, max_ye_chk)
		cel_ray_ok = (not r_cel.is_empty()) and float((r_cel["position"] as Vector3).y) < -2.0
	var cel_x2 = s._find_unit_by_id(s._get_battle_enemies(), "cellar_crossbow")
	if cel_x2 != null:
		cel_x2.apply_damage(999, 999)
		s._spawn_corpse_loots_for_dead_enemies()
	s._exit_battle_clean("轻功脱战!")
	await process_frame
	var retreat_zero_bars: bool = (_count_visible_unit_bars(s) == 0) and (not s._unit_bar_widgets.has("cellar_crossbow"))

	# P1 #1 Regression: After retreating from cellar while cellar enemies live in _enemies, triggering outdoor bridge battle MUST ONLY pull bridge enemies!
	s._snap_seamless_at(Vector3(-8.8, 0.15, 0.5), -24.0, -41.0, 20.6, Vector3(1.0, 0.0, 0.0))
	await process_frame
	var outdoor_lighting_restored: bool = (not bool(s._cellar_lighting_active)) and float(s._sun.light_energy) >= 1.2 and bool(s._sun.shadow_enabled)
	s._enter_battle("normal")
	await process_frame
	var bridge_isolated_ok: bool = (s._in_battle and s._active_encounter_id == "bridge" and not s._get_battle_enemies().is_empty())
	var guard_plaza_clear_ok := true
	for be_chk in s._get_battle_enemies():
		var be_id := String(be_chk.unit_id)
		if be_id in ["cellar_overseer", "cellar_alchemist", "cellar_crossbow", "qian_suanpan", "inn2f_spy", "inn2f_bodyguard"] or float(be_chk.position.y) < -1.0 or float(be_chk.position.y) > 2.8:
			bridge_isolated_ok = false
		if be_id == "guard_plaza":
			var gp2 := Vector2(float(be_chk.position.x), float(be_chk.position.z))
			if gp2.distance_to(Vector2(-9.15, -2.85)) < 2.2 or gp2.distance_to(Vector2(-10.5, -3.8)) < 1.8:
				guard_plaza_clear_ok = false
	s._exit_battle_clean("")
	await process_frame

	s.start_named_encounter("cellar", "normal")
	await process_frame
	var retreat_no_clone: bool = (s._get_battle_enemies().size() == 2) and (s._find_unit_by_id(s._get_battle_enemies(), "cellar_crossbow") == null)
	for e_ck in s._get_battle_enemies():
		e_ck.apply_damage(999, 999)
	s._check_battle_end()
	await process_frame
	await process_frame
	var mesh_post_encounters := _count_mesh_instances(s)
	var cel_won_ok: bool = (not s._in_battle) and bool(s._flags.get("cellar_battle_won", false)) and (_count_visible_unit_bars(s) == 0)
	var cellar_corpse_ok := false
	for c_v in s._stealth_sys.containers:
		var cd: Dictionary = c_v as Dictionary
		if String(cd.get("id", "")) == "corpse_cellar_overseer" and int(cd.get("floor_idx", 0)) == -1:
			cellar_corpse_ok = true
	_record("T4_M63_cellar_real_ai_surface_y_peak_mesh_and_state",
		clicked_cel_dlg and cel_all_down and cel_boss_full_hp and cel_avatars_ok and cel_distinct_names_ok and cel_party_down and cel_min_sep >= 2.2 and cel_cut_ok and cel_live_mesh < 950 and xbow_ai_ok and alch_ai_ok and surf_y_ok and surf_no_floor_bleed and defeat_f9_zorder_ok and qian_still_dead and cellar_lighting_ok and outdoor_lighting_restored and overseer_art_ok and cel_ray_ok and bridge_isolated_ok and guard_plaza_clear_ok and retreat_zero_bars and retreat_no_clone and cel_won_ok and cellar_corpse_ok and mesh_post_encounters < 950,
		"dlg=%s boss_full=%s names=%s lit=%s/%s art=%s ray=%s br_iso=%s gp_clr=%s live_mesh=%d post_mesh=%d" % [
			str(clicked_cel_dlg), str(cel_boss_full_hp), str(cel_distinct_names_ok), str(cellar_lighting_ok), str(outdoor_lighting_restored),
			str(overseer_art_ok), str(cel_ray_ok), str(bridge_isolated_ok), str(guard_plaza_clear_ok),
			cel_live_mesh, mesh_post_encounters
		])

	# ── T5: M6-4 Key NPC Will/Ledger Anti-Softlock + Dead NPC Dialogue Block + Water Log Solo Boat Gate ──
	s._flags.erase("wuguan_allied")
	s._flags.erase("solo_boat_ready")
	s._quest_log.reset()
	s._sync_quests_and_hud(true)
	for kill_id in ["master_zhou", "innkeeper_sun", "apothecary_chen", "boatman_wu"]:
		var ku = s._find_unit_by_id(s._town_npcs, kill_id)
		if ku == null:
			ku = s._find_unit_by_id(s._enemies, kill_id)
		if ku != null:
			ku.apply_damage(999, 999)
	s._spawn_corpse_loots_for_dead_enemies()
	await process_frame

	# Assert dead NPC dialogues & POI clicks are strictly blocked!
	s._open_crpg_dialogue("master_zhou_talk")
	var dead_zhou_blocked: bool = (not s._dialogue_ui.is_open()) and bool(s._is_dialogue_blocked_by_dead_npc("master_zhou_talk"))
	s._open_crpg_dialogue("boatman_wu_talk")
	var dead_boat_blocked: bool = (not s._dialogue_ui.is_open()) and bool(s._is_dialogue_blocked_by_dead_npc("boatman_wu_talk"))
	# Assert solo boat departure is BLOCKED before looting 《水路遗册》!
	s._open_crpg_dialogue("dock_boat_solo_depart")
	var solo_blocked_before_log: bool = (not s._dialogue_ui.is_open()) and (not bool(s._can_solo_boat_depart()))

	var expected_drops := {
		"corpse_master_zhou": "clue_zhou_will",
		"corpse_innkeeper_sun": "clue_innkeeper_ledger",
		"corpse_apothecary_chen": "clue_chen_notes",
		"corpse_boatman_wu": "clue_boatman_log",
	}
	var all_drops_found := true
	for cid in expected_drops.keys():
		var need_item := String(expected_drops[cid])
		var found_c := false
		for c_v in s._stealth_sys.containers:
			var cd: Dictionary = c_v as Dictionary
			if String(cd.get("id", "")) == cid:
				for it_v in cd.get("items", []):
					if String((it_v as Dictionary).get("id", "")) == need_item:
						found_c = true
						s._stealth_sys.loot_all_from_container(cd, s._items_db)
						break
		if not found_c:
			all_drops_found = false
	for c_v in s._stealth_sys.containers:
		var cd: Dictionary = c_v as Dictionary
		if String(cd.get("id", "")) == "corpse_qian_suanpan":
			s._stealth_sys.loot_all_from_container(cd, s._items_db)
			break
	s._sync_quests_and_hud()

	var zhou_quest: Dictionary = s._quest_log.get_quest("sq_wuguan_aid")
	var zhou_fallback_done: bool = (String(zhou_quest.get("status", "")) == "completed" and String(zhou_quest.get("stage_title", "")) == "绝笔遗训")
	var solo_flags_ok: bool = bool(s._flags.get("clue_wine_route", false)) and bool(s._flags.get("has_sleep_herb", false)) and bool(s._flags.get("solo_boat_ready", false)) and bool(s._flags.get("got_salt_permit", false))
	# Now open REAL solo boat departure dialogue & click depart option!
	s._open_crpg_dialogue("dock_boat_solo_depart")
	await process_frame
	var solo_opened_after_log: bool = s._dialogue_ui.is_open()
	var btn_depart: Button = _find_button_by_text(s._dialogue_ui._options_box, "独狼启航")
	if btn_depart != null:
		btn_depart.pressed.emit()
		await process_frame
		s._dialogue_ui.handle_shortcut_key(KEY_E)
	await process_frame
	if s._dialogue_ui.is_open():
		s._dialogue_ui.close_story_cg()
	var mq_after_solo: Dictionary = s._quest_log.get_quest("mq_qingxi_corpse")
	var main_zero_softlock: bool = (String(mq_after_solo.get("status", "")) == "completed" and int(mq_after_solo.get("stage_idx", 0)) == 4)
	_record("T5_M64_dead_npc_block_water_log_gate_and_fallback",
		dead_zhou_blocked and dead_boat_blocked and solo_blocked_before_log and all_drops_found and zhou_fallback_done and solo_flags_ok and solo_opened_after_log and main_zero_softlock,
		"dead_blk=%s/%s solo_pre_blk=%s solo_post_open=%s drops=%s zhou=%s main=%s" % [
			str(dead_zhou_blocked), str(dead_boat_blocked), str(solo_blocked_before_log),
			str(solo_opened_after_log), str(all_drops_found), str(zhou_fallback_done), str(main_zero_softlock)
		])

	# ── T6: M6-5 Full-State Save/Load Rollback + Non-Key NPC Restore + Dangling Pointer Guard + Key-Missing JSON .bak Recovery ──
	# First test full rollback to pre-battle/pre-recruit slot_2 after killing ordinary non-key NPC + live encounter + surface patch!
	var nonkey_npc = s._find_unit_by_id(s._town_npcs, "inn_guard")
	if nonkey_npc != null:
		s._provoke_unit_into_combat(nonkey_npc, false)
		nonkey_npc.apply_damage(999, 999)
	s._surface_grid.add_surface("fire", Vector3(-16.0, 0.15, 2.0), 2.2, 3)
	var ld_pre: Dictionary = s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	var restored_nonkey = s._find_unit_by_id(s._town_npcs, "inn_guard")
	var rollback_full_ok: bool = (
		bool(pre_mut_save.get("ok", false))
		and bool(ld_pre.get("ok", false))
		and s._dynamic_encounter_units.is_empty()
		and s._surface_grid._patches.is_empty()
		and _count_visible_unit_bars(s) == 0
		and restored_nonkey != null
		and bool(restored_nonkey.alive)
		and bool(restored_nonkey.is_npc)
		and not (restored_nonkey in s._enemies)
		and not (restored_nonkey in s._provoked_npcs)
		and s._party.size() == 3
		and s._find_unit_by_id(s._party, "huasanye") == null
	)
	# Re-recruit Huasanye after revert and click his offscreen pointer -> MUST NOT crash (dangling pointer regression)!
	var rerec_r: Dictionary = s.recruit_companion("huasanye", 0)
	var ptr_safe_ok := bool(rerec_r.get("ok", false))
	if s._offscreen_pointers.has("huasanye") and is_instance_valid(s._offscreen_pointers["huasanye"]):
		(s._offscreen_pointers["huasanye"] as Button).pressed.emit()
		ptr_safe_ok = ptr_safe_ok and true
	else:
		ptr_safe_ok = false

	# Rich round-trip + .bak recovery on BOTH truncated JSON and key-missing valid JSON!
	s.move_companion_to_reserve("subanxia")
	s._items_db.silver = 321
	s._flags["custom_save_marker"] = "qingxi_m6_ok"
	s._apply_lighting_mood(true)
	s._audio_dir.set_bgm_muted(true)
	s._audio_dir.set_master_volume(0.55)
	s._quest_log.set_tracked_quest("sq_salt_cellar")
	if not bool(s._split_party):
		s._toggle_split_party()

	var sv1: Dictionary = s.save_game_slot("slot_1", TEMP_SAVE_DIR)
	s._items_db.silver = 456
	var sv2: Dictionary = s.save_game_slot("slot_1", TEMP_SAVE_DIR)
	var save_path_abs := ProjectSettings.globalize_path(WuxiaSaveSystemScript.get_slot_path("slot_1", TEMP_SAVE_DIR))
	var raw_json := FileAccess.get_file_as_string(save_path_abs)
	var plain_json_ok: bool = (raw_json.find("\"version\": %d" % WuxiaSaveSystemScript.SAVE_VERSION) >= 0 and raw_json.find("Object(") < 0 and raw_json.find("Resource") < 0)

	s.move_companion_to_active("subanxia")
	s._items_db.silver = 9
	s._flags.erase("custom_save_marker")
	s._apply_lighting_mood(false)
	s._audio_dir.set_bgm_muted(false)
	s._audio_dir.set_master_volume(0.95)
	s._quest_log.set_tracked_quest("mq_qingxi_corpse")
	if bool(s._split_party):
		s._toggle_split_party()

	var ld_ok: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	var split_ui_sync_ok: bool = bool(s._split_party) and s._left_split_latch != null and String(s._left_split_latch.text) == "拆队 [Tab]"
	var restored_ok: bool = (
		bool(ld_ok.get("ok", false))
		and split_ui_sync_ok
		and int(s._items_db.silver) == 456
		and String(s._flags.get("custom_save_marker", "")) == "qingxi_m6_ok"
		and s._party.size() == 3
		and s._reserve_party.size() == 1
		and s._find_unit_by_id(s._reserve_party, "subanxia") != null
		and s._find_unit_by_id(s._party, "huasanye") != null
		and bool(s._dusk_mode)
		and bool(s._audio_dir.bgm_muted)
		and absf(float(s._audio_dir.master_volume) - 0.55) < 0.02
		and String(s._quest_log.tracked_quest_id) == "sq_salt_cellar"
	)
	if bool(s._split_party):
		s._toggle_split_party()

	# Corrupt primary with key-missing valid JSON -> MUST reject & fall back to .bak (silver=321)!
	var cf_miss := FileAccess.open(save_path_abs, FileAccess.WRITE)
	cf_miss.store_string("{\"version\": 1, \"summary\": {}}")
	cf_miss.close()
	var ld_miss_bak: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	var miss_key_bak_ok: bool = bool(ld_miss_bak.get("ok", false)) and bool(ld_miss_bak.get("used_backup", false)) and int(s._items_db.silver) == 321

	# Corrupt primary with truncated invalid JSON -> MUST recover from .bak (silver=321)!
	var cf := FileAccess.open(save_path_abs, FileAccess.WRITE)
	cf.store_string("{\"version\": 1, \"broken_trunc")
	cf.close()
	var ld_bak: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	var bak_ok: bool = bool(ld_bak.get("ok", false)) and bool(ld_bak.get("used_backup", false)) and int(s._items_db.silver) == 321

	# Corrupt primary with empty party array -> MUST reject & fall back to .bak (silver=321)!
	var cf_empty := FileAccess.open(save_path_abs, FileAccess.WRITE)
	cf_empty.store_string("{\"version\": 1, \"flags\": {}, \"party\": [], \"world\": {}}")
	cf_empty.close()
	var ld_empty_bak: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
	var empty_party_bak_ok: bool = bool(ld_empty_bak.get("ok", false)) and bool(ld_empty_bak.get("used_backup", false)) and int(s._items_db.silver) == 321

	# Future version refusal check
	var future_p := ProjectSettings.globalize_path(WuxiaSaveSystemScript.get_slot_path("slot_3", TEMP_SAVE_DIR))
	var ff := FileAccess.open(future_p, FileAccess.WRITE)
	ff.store_string("{\"version\": 99, \"flags\": {}, \"party\": [], \"world\": {}}")
	ff.close()
	var ld_fut: Dictionary = WuxiaSaveSystemScript.load_safe(WuxiaSaveSystemScript.get_slot_path("slot_3", TEMP_SAVE_DIR))
	var future_refused_ok: bool = (not bool(ld_fut.get("ok", true))) and bool(ld_fut.get("too_new", false))

	s._toggle_save_load_action()
	var sl_modal_ok: bool = (String(s._crpg_menus._active_mode) == "save_load")
	# [N] mute hotkey MUST live-refresh open save_load modal!
	var prev_muted: bool = bool(s._audio_dir.bgm_muted and s._audio_dir.ambience_muted)
	s._unhandled_input(_make_key(KEY_N))
	await process_frame
	var n_refreshed_ok: bool = (bool(s._crpg_menus._sl_audio_state.get("bgm_muted", false)) != prev_muted)
	s._unhandled_input(_make_key(KEY_N))
	await process_frame
	s._crpg_menus.close_all_modals()

	_record("T6_M65_full_rollback_pointer_safety_and_bak_guard",
		rollback_full_ok and ptr_safe_ok and bool(sv1.get("ok", false)) and bool(sv2.get("ok", false)) and plain_json_ok and restored_ok and miss_key_bak_ok and bak_ok and empty_party_bak_ok and future_refused_ok and sl_modal_ok and n_refreshed_ok,
		"rollback=%s ptr_safe=%s plain=%s restored=%s miss_key_bak=%s trunc_bak=%s empty_bak=%s fut=%s modal=%s n_sync=%s" % [
			str(rollback_full_ok), str(ptr_safe_ok), str(plain_json_ok), str(restored_ok),
			str(miss_key_bak_ok), str(bak_ok), str(empty_party_bak_ok), str(future_refused_ok), str(sl_modal_ok), str(n_refreshed_ok)
		])

	# ── T7: M6-4 x M6-5 Provoked & Slain Unrecruited Huasanye Fallback + Save/Load Zero Twin Clone Regression ──
	s._revert_companion_to_inn_npc_for_load("huasanye")
	s._flags.erase("huasanye_recruited")
	s._flags.erase("has_lockpick")
	s._items_db.reset_corpse_extractions(["huasanye"])
	var hua_alive_save: Dictionary = s.save_game_slot("slot_3", TEMP_SAVE_DIR)
	var hua_npc = s._find_unit_by_id(s._town_npcs, "huasanye")
	var hua_dead_ok := false
	var hua_zero_clone_ok := false
	if hua_npc != null:
		# Real gameplay path: provoke unrecruited Huasanye (moves him into _enemies & _provoked_npcs), then kill him!
		s._provoke_unit_into_combat(hua_npc, false)
		hua_npc.apply_damage(999, 999)
		s._spawn_corpse_loots_for_dead_enemies()
		for c_v in s._stealth_sys.containers:
			var cd: Dictionary = c_v as Dictionary
			if String(cd.get("id", "")) == "corpse_huasanye":
				s._stealth_sys.loot_all_from_container(cd, s._items_db)
				break
		s._sync_quests_and_hud()
		var sq_h: Dictionary = s._quest_log.get_quest("sq_huasanye_ally")
		hua_dead_ok = bool(s._flags.get("npc_dead_huasanye", false)) and String(sq_h.get("status", "")) == "completed" and String(sq_h.get("stage_title", "")) == "秘录遗踪"

		# Save while dead provoked Huasanye is in _enemies, then load BOTH dead save, alive-NPC save, and recruited save!
		var hua_dead_save: Dictionary = s.save_game_slot("quicksave", TEMP_SAVE_DIR)
		var ld_hua_dead: Dictionary = s.load_game_slot("quicksave", TEMP_SAVE_DIR)
		await process_frame
		var cnt_dead := 0
		var any_alive_dead := false
		for u_all in (s._party + s._reserve_party + s._town_npcs + s._enemies):
			if u_all != null and is_instance_valid(u_all) and String(u_all.unit_id) == "huasanye":
				cnt_dead += 1
				if bool(u_all.alive) or bool(u_all.visible):
					any_alive_dead = true
		var dead_reload_ok: bool = bool(hua_dead_save.get("ok", false)) and bool(ld_hua_dead.get("ok", false)) and cnt_dead == 1 and (not any_alive_dead)

		# Now roll back to alive unrecruited save -> MUST have exactly 1 living Huasanye in _town_npcs (0 duplicates!)
		var ld_hua_alive: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
		await process_frame
		var cnt_alive := 0
		for u_all2 in (s._party + s._reserve_party + s._town_npcs + s._enemies):
			if u_all2 != null and is_instance_valid(u_all2) and String(u_all2.unit_id) == "huasanye":
				cnt_alive += 1
		var alive_reload_ok: bool = bool(hua_alive_save.get("ok", false)) and bool(ld_hua_alive.get("ok", false)) and cnt_alive == 1 and s._find_unit_by_id(s._town_npcs, "huasanye") != null

		# Provoke again into _enemies, then load recruited save (slot_1) -> MUST clean _enemies shell & have exactly 1 hero Huasanye!
		var hua_npc2 = s._find_unit_by_id(s._town_npcs, "huasanye")
		if hua_npc2 != null:
			s._provoke_unit_into_combat(hua_npc2, false)
		var ld_hua_rec: Dictionary = s.load_game_slot("slot_1", TEMP_SAVE_DIR)
		await process_frame
		var cnt_rec := 0
		for u_all3 in (s._party + s._reserve_party + s._town_npcs + s._enemies):
			if u_all3 != null and is_instance_valid(u_all3) and String(u_all3.unit_id) == "huasanye":
				cnt_rec += 1
		var rec_reload_ok: bool = bool(ld_hua_rec.get("ok", false)) and cnt_rec == 1 and s._find_unit_by_id(s._party, "huasanye") != null and s._find_unit_by_id(s._enemies, "huasanye") == null
		hua_zero_clone_ok = dead_reload_ok and alive_reload_ok and rec_reload_ok
	_record("T7_M64_huasanye_dead_notebook_and_zero_clone_reload", hua_dead_ok and hua_zero_clone_ok,
		"dead_flag=%s zero_clone=%s" % [str(bool(s._flags.get("npc_dead_huasanye", false))), str(hua_zero_clone_ok)])

	# ── T8: R3 Code P1-1 & P1-2 Regression — Ambush Preserves Damage/Poise & Retreat-Boss Save/Load Keeps Moves/Boss Profile ──
	var ld_clean: Dictionary = s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	var boss_hong = s._find_unit_by_id(s._town_npcs, "cellar_overseer")
	var ambush_preserve_ok := false
	var retreat_save_profile_ok := false
	var prebattle_meta_cleared_ok := false
	if bool(ld_clean.get("ok", false)) and boss_hong != null:
		s._flags.erase("cellar_battle_won")
		s._flags.erase("enc_dead_cellar_alchemist")
		s._flags.erase("enc_dead_cellar_crossbow")
		var sj_u = s._party[0]
		sj_u.position = (boss_hong.position as Vector3) + Vector3(-1.4, 0.0, 0.0)
		s._stealth_sys.set_stealth(sj_u, true)
		s._perform_exploration_ambush(sj_u, boss_hong)
		await process_frame
		# Ambush must hit 128-HP Boss and PRESERVE damage (<128) & reduced/broken poise (<44)!
		ambush_preserve_ok = (
			s._in_battle
			and s._active_encounter_id == "cellar"
			and int(boss_hong.max_hp) == 128
			and int(boss_hong.hp) < 128
			and int(boss_hong.poise) < 44
		)
		var hp_after_ambush: int = int(boss_hong.hp)
		s._exit_battle_clean("撤退校验")
		await process_frame
		# Save while Scarface Hong is in retreated enemy state (is_npc=false, encounter_id="cellar"), then reload & verify boss_cleave/is_boss/hp!
		var sv_ret: Dictionary = s.save_game_slot("slot_3", TEMP_SAVE_DIR)
		# Revert to pre-battle save first so Hong goes back to civilian town NPC, check _encounter_profile_applied cleared!
		s.load_game_slot("slot_2", TEMP_SAVE_DIR)
		await process_frame
		var hong_pre = s._find_unit_by_id(s._town_npcs, "cellar_overseer")
		prebattle_meta_cleared_ok = (hong_pre != null and not hong_pre.has_meta("_encounter_profile_applied") and not bool(hong_pre.is_boss))
		# Now reload retreated enemy-state save!
		var ld_ret: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
		await process_frame
		var hong_ret = s._find_unit_by_id(s._enemies, "cellar_overseer")
		retreat_save_profile_ok = (
			bool(sv_ret.get("ok", false))
			and bool(ld_ret.get("ok", false))
			and hong_ret != null
			and bool(hong_ret.is_boss)
			and (hong_ret.move_ids as Array).has("boss_cleave")
			and int(hong_ret.hp) == hp_after_ambush
			and hong_ret.has_meta("_encounter_profile_applied")
		)
	_record("T8_R3_P1_ambush_preserve_and_retreat_boss_reload",
		ambush_preserve_ok and prebattle_meta_cleared_ok and retreat_save_profile_ok,
		"ambush_keep=%s pre_meta_clr=%s retreat_boss=%s" % [
			str(ambush_preserve_ok), str(prebattle_meta_cleared_ok), str(retreat_save_profile_ok)
		])

	# ── T9 (M6 R1 QA Hardening): Defeat-block save, load clears stealth+click queue, 3 non-key dead NPCs blocked, steal->fight named encounter ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	# 9a) Stealth + click queue cleared cleanly on load (even when recruiting/reverting Hua Sanye!)
	var pre_hua_sv: Dictionary = s.save_game_slot("slot_3", TEMP_SAVE_DIR)
	var rec_t9: Dictionary = s.recruit_companion("huasanye", 0)
	var hua_u9 = s._find_unit_by_id(s._party, "huasanye")
	if hua_u9 != null and s._stealth_sys != null:
		s._stealth_sys.set_stealth(hua_u9, true)
	s._explore_click_active = true
	s._pending_ambush_target = s._enemies[0] if not s._enemies.is_empty() else null
	s._stealth_cooldown_sec = 4.0
	s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	var stealth_cleared_on_load: bool = (
		bool(pre_hua_sv.get("ok", false))
		and bool(rec_t9.get("ok", false))
		and not bool(s._stealth_sys.stealth_active)
		and (s._stealth_sys.stealthed_units as Dictionary).is_empty()
		and not bool(s._explore_click_active)
		and s._pending_ambush_target == null
		and is_zero_approx(float(s._stealth_cooldown_sec))
	)

	# 9b) Defeat screen strictly blocks save_game_slot() AND disables modal save buttons
	for pu_d in s._party:
		pu_d.hp = 0
		pu_d.alive = false
	s._handle_party_defeat()
	await process_frame
	var defeat_save_blocked: bool = not bool(s.save_game_slot("slot_3", TEMP_SAVE_DIR).get("ok", true))
	s._toggle_save_load_action()
	var defeat_modal_blocked: bool = bool(s._crpg_menus._sl_in_battle)
	s._crpg_menus.close_all_modals()
	s._recover_from_defeat()
	await process_frame

	# 9c) Dead non-key dialogue NPCs (blacksmith_zhao / storyteller_tea / street_waiter) block dialogue
	var dead_3_blocked := true
	for pair_d in [["blacksmith_zhao", "smithy_iron_talk"], ["storyteller_tea", "teahouse_rumor_talk"], ["street_waiter", "street_waiter_talk"]]:
		var nu_d = s._find_unit_by_id(s._town_npcs, String(pair_d[0]))
		if nu_d != null:
			nu_d.apply_damage(999, 999)
		s._spawn_corpse_loots_for_dead_enemies()
		if not s._is_dialogue_blocked_by_dead_npc(String(pair_d[1])):
			dead_3_blocked = false

	# 9d) Pickpocket caught -> fight on Scarface Hong / Qian Suanpan routes to named encounter with full boss profile & reinforcements!
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	var hong_st = s._find_unit_by_id(s._town_npcs, "cellar_overseer")
	s._on_steal_caught_resolved("fight", hong_st, {})
	await process_frame
	var steal_fight_cellar_ok: bool = (
		bool(s._in_battle)
		and String(s._active_encounter_id) == "cellar"
		and s._get_battle_enemies().size() == 3
		and hong_st != null and bool(hong_st.is_boss)
	)
	if s._in_battle:
		s._exit_battle_clean("校验收束")
	await process_frame

	_record("T9_R4_QA_save_stealth_dead_npc_steal_fight",
		stealth_cleared_on_load and defeat_save_blocked and defeat_modal_blocked and dead_3_blocked and steal_fight_cellar_ok,
		"st_clr=%s def_blk=%s/%s dead3=%s steal_enc=%s" % [
			str(stealth_cleared_on_load), str(defeat_save_blocked), str(defeat_modal_blocked), str(dead_3_blocked), str(steal_fight_cellar_ok)
		])

	# ── T10 (M6 R2 Final Hardening): Floor-Safe Knockback Y, Load Motion+Dialogue Reset, Contextual [B], Surface Floor Isolation, Ambush-Splash Win, Glint Restore, Boatman Log Main Gate ──
	s.load_game_slot("slot_2", TEMP_SAVE_DIR)
	await process_frame
	# 10a) _sample_walkable_y MUST stay on cellar floor (~-3.36) and inn 1F (~0.32), NEVER pop through ceiling/2F deck!
	var cel_kb_y: float = float(s._sample_walkable_y(Vector3(-27.0, -3.36, 25.0), -3.36))
	var inn1f_kb_y: float = float(s._sample_walkable_y(Vector3(-41.0, 0.30, -18.0), 0.30))
	var kb_floor_safe_ok: bool = (cel_kb_y >= -3.65 and cel_kb_y <= -2.85) and (inn1f_kb_y >= -0.05 and inn1f_kb_y <= 1.05)

	# 10b) Loading mid-walk/mid-arc + while dialogue open MUST cancel motion & fully close dialogue (no snapback, no stuck is_open)!
	var sj10 = s._party[0]
	var saved_sj_pos: Vector3 = sj10.position as Vector3
	var sv_t10: Dictionary = s.save_game_slot("slot_3", TEMP_SAVE_DIR)
	sj10.walk_along_path([saved_sj_pos, saved_sj_pos + Vector3(3.0, 0.0, 0.0), saved_sj_pos + Vector3(6.0, 0.0, 0.0)], null, 6.0)
	s._open_crpg_dialogue("boatman_wu_talk")
	await process_frame
	var was_moving_and_dlg: bool = bool(sj10.is_moving_tactical()) and bool(s._dialogue_ui.is_open())
	var ld_t10: Dictionary = s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	await process_frame
	var load_motion_dlg_ok: bool = (
		bool(sv_t10.get("ok", false))
		and bool(ld_t10.get("ok", false))
		and was_moving_and_dlg
		and not bool(sj10.is_moving_tactical())
		and not bool(s._dialogue_ui.is_open())
		and (sj10.position as Vector3).distance_to(saved_sj_pos) < 0.25
	)

	# 10c) Pressing [B] indoors in Inn 1F (far from bridge & no local foes) MUST be blocked, NOT pull 40m-away bridge foes!
	s._snap_seamless_at(Vector3(-41.0, 0.30, -16.0), -20.0, -34.0, 18.0, Vector3(0.0, 0.0, 1.0))
	await process_frame
	s._unhandled_input(_make_key(KEY_B))
	await process_frame
	var key_b_indoor_blocked_ok: bool = not bool(s._in_battle)

	# 10d) _on_surface_reaction in Inn 2F MUST NOT damage enemies on a different floor (e.g. bridge / cellar)
	var cao_ref = s._find_unit_by_id(s._enemies, "boss_cao")
	var cao_hp0: int = int(cao_ref.hp) if cao_ref != null else 0
	s.start_named_encounter("inn_2f", "normal")
	await process_frame
	if cao_ref != null:
		s._on_surface_reaction("隔层隔离校验", Vector3(float(cao_ref.position.x), 3.93, float(cao_ref.position.z)), "fire_sea", 4.0, 25, 10)
	var surf_floor_iso_ok: bool = (cao_ref == null or int(cao_ref.hp) == cao_hp0)
	s._exit_battle_clean("")
	await process_frame

	# 10e) Ambush opening splash killing last wounded encounter foes MUST set cellar_battle_won = true!
	s._flags.erase("cellar_battle_won")
	s._flags["enc_dead_cellar_alchemist"] = true
	s._flags["enc_dead_cellar_crossbow"] = true
	var hong10 = s._find_unit_by_id(s._town_npcs, "cellar_overseer")
	if hong10 == null:
		hong10 = s._find_unit_by_id(s._enemies, "cellar_overseer")
	var ambush_splash_win_ok := false
	if hong10 != null:
		hong10.hp = 5
		hong10.set_meta("_encounter_profile_applied", true)
		s.start_named_encounter("cellar", "ambush", null)
		await process_frame
		ambush_splash_win_ok = (not bool(s._in_battle)) and bool(s._flags.get("cellar_battle_won", false))

	# 10f) World container glint_mesh restored when loading older unopened save + dead boatman without water log keeps MQ active!
	s.load_game_slot("slot_3", TEMP_SAVE_DIR)
	await process_frame
	var w_cnt: Dictionary = {}
	for c10 in s._stealth_sys.containers:
		if String((c10 as Dictionary).get("id", "")) == "cnt_west_plaza_pouch":
			w_cnt = c10 as Dictionary
			break
	var glint_restore_ok := false
	if not w_cnt.is_empty():
		s._stealth_sys.loot_all_from_container(w_cnt, s._items_db)
		var g_after_loot := (w_cnt.get("glint_mesh", null) as MeshInstance3D)
		var hid_after_loot: bool = (g_after_loot == null or not g_after_loot.visible)
		s.load_game_slot("slot_3", TEMP_SAVE_DIR)
		await process_frame
		var g_after_load := (w_cnt.get("glint_mesh", null) as MeshInstance3D)
		glint_restore_ok = hid_after_loot and (g_after_load != null and bool(g_after_load.visible))

	s._flags["got_salt_permit"] = true
	s._flags["bridge_battle_won"] = true
	s._flags["npc_dead_boatman_wu"] = true
	s._flags.erase("solo_boat_ready")
	s._flags.erase("depart_cg_viewed")
	s._items_db.remove_item("clue_boatman_log", 99)
	s._sync_quests_and_hud(true)
	var mq_no_log: Dictionary = s._quest_log.get_quest("mq_qingxi_corpse")
	var boatman_log_gate_ok: bool = (String(mq_no_log.get("status", "")) == "active" and String(mq_no_log.get("hud_hint", "")).find("水路遗册") >= 0)

	_record("T10_R2_P1_knockback_load_keyb_surface_ambush_glint",
		kb_floor_safe_ok and load_motion_dlg_ok and key_b_indoor_blocked_ok and surf_floor_iso_ok and ambush_splash_win_ok and glint_restore_ok and boatman_log_gate_ok,
		"kb_y=%.2f/%.2f ld_mot=%s keyb_blk=%s surf_iso=%s amb_win=%s glint=%s boat_gate=%s" % [
			cel_kb_y, inn1f_kb_y, str(load_motion_dlg_ok), str(key_b_indoor_blocked_ok),
			str(surf_floor_iso_ok), str(ambush_splash_win_ok), str(glint_restore_ok), str(boatman_log_gate_ok)
		])

	s.queue_free()
	await process_frame
	await process_frame

	# ── T11: Final R2 P1+P2 Hardening (Cold-Start Spawn & Canopy Lantern Cutaway + Provoked Huasanye Guard + One-Time Strategy Payoffs + Boss Cao Jibian 5->4 + Dynamic CG Caption) ──
	var s2 := packed.instantiate()
	s2._save_base_dir = TEMP_SAVE_DIR
	root.add_child(s2)
	await process_frame
	await process_frame

	# 11a) Cold-start spawn north of West Tea Canopy (intact roof + visible lantern on frame 1; BOTH hide synchronously when under canopy!)
	var cs_spawn_ok: bool = (not s2._party.is_empty()) and float(s2._party[0].position.z) < 4.5
	var canopy_lantern_sync_ok := false
	if s2._chunk_mgr != null and not s2._chunk_mgr.all_canopy_roofs.is_empty():
		var wcp2: Dictionary = s2._chunk_mgr.all_canopy_roofs[0] as Dictionary
		var wgrp2: Dictionary = wcp2.get("group", {}) as Dictionary
		var whangs: Array = wgrp2.get("hangings", []) as Array
		var intact_cs: bool = float(wgrp2.get("cut_ratio", 1.0)) <= 0.05 and (not whangs.is_empty()) and bool((whangs[0] as Node3D).visible)
		s2._snap_seamless_at(Vector3(-16.2, 0.15, 9.6), -24.0, -34.0, 19.6, Vector3(0.82, 0.0, -0.57))
		var cut_hid_lantern: bool = float(wgrp2.get("cut_ratio", 0.0)) >= 0.95 and (not bool((whangs[0] as Node3D).visible))
		s2._snap_seamless_at(Vector3(-15.2, 0.15, 1.8), -24.0, -36.0, 25.0, Vector3(1.0, 0.0, 0.0))
		var restored_lantern: bool = float(wgrp2.get("cut_ratio", 1.0)) <= 0.05 and bool((whangs[0] as Node3D).visible)
		canopy_lantern_sync_ok = intact_cs and cut_hid_lantern and restored_lantern

	# 11b) Provoked + fled Huasanye MUST be blocked from huasanye_talk & recruit_companion (ZERO twin clone!)
	var hua2 = s2._find_unit_by_id(s2._town_npcs, "huasanye")
	var provoked_hua_guard_ok := false
	if hua2 != null:
		s2._party[0].position = (hua2.position as Vector3) + Vector3(1.6, 0.0, 0.0)
		s2._perform_exploration_ambush(s2._party[0], hua2)
		await process_frame
		s2._exit_battle_clean("轻功脱战!")
		await process_frame
		s2._open_crpg_dialogue("huasanye_talk")
		await process_frame
		var dlg_blocked: bool = not bool(s2._dialogue_ui.is_open())
		var rec_blocked: Dictionary = s2.recruit_companion("huasanye", 0)
		var party_has_hua: bool = s2._find_unit_by_id(s2._party, "huasanye") != null
		var enemy_hua_cnt := 0
		for eu2 in s2._enemies:
			if eu2 != null and is_instance_valid(eu2) and String(eu2.unit_id) == "huasanye":
				enemy_hua_cnt += 1
		provoked_hua_guard_ok = dlg_blocked and (not bool(rec_blocked.get("ok", true))) and (not party_has_hua) and (enemy_hua_cnt == 1)

	# 11c) One-time pre-battle strategy payoffs cannot be farmed via [R] retreat, but restore cleanly on full defeat recovery!
	s2._flags["upstairs_poisoned"] = true
	s2._flags["wuguan_allied"] = true
	s2._flags["clue_poison_found"] = true
	s2._flags["clue_shrine_tunnel"] = true
	s2.start_named_encounter("inn_2f", "normal")
	await process_frame
	var qian2 = s2._find_unit_by_id(s2._get_battle_enemies(), "qian_suanpan")
	var q_hp_after_1: int = int(qian2.hp) if qian2 != null else -1
	var q_poise_after_1: int = int(qian2.poise) if qian2 != null else -1
	s2._exit_battle_clean("轻功脱战!")
	await process_frame
	s2.start_named_encounter("inn_2f", "normal")
	await process_frame
	var q_hp_after_2: int = int(qian2.hp) if qian2 != null else -1
	var q_poise_after_2: int = int(qian2.poise) if qian2 != null else -1
	var inn_payoff_once_ok: bool = (qian2 != null) and (q_hp_after_1 < int(qian2.max_hp)) and (q_hp_after_2 == q_hp_after_1) and (q_poise_after_2 == q_poise_after_1)
	# Defeat wipe resets unbeaten inn_2f payoff guard so fresh retry gets strategy payoff again,
	# AND MUST NOT whitewash unrelated provoked Huasanye (M6 P1-2)!
	s2._handle_party_defeat()
	await process_frame
	s2._recover_from_defeat()
	await process_frame
	var inn_payoff_reset_on_wipe: bool = not bool(s2._flags.get("_enc_payoff_inn_poison", false))
	var cross_wipe_inn_keeps_hua_provoked: bool = (
		(hua2 in s2._provoked_npcs)
		and s2._is_dialogue_blocked_by_provoked_npc("huasanye_talk")
		and (not bool(s2.recruit_companion("huasanye", 0).get("ok", true)))
	)
	# Cellar tunnel +15 qi & -10 poise must also fire strictly once across [R] retreat!
	var sj2 = s2._party[0]
	sj2.qi = 20
	s2.start_named_encounter("cellar", "normal")
	await process_frame
	var sj_qi_1: int = int(sj2.qi)
	var hong2 = s2._find_unit_by_id(s2._get_battle_enemies(), "cellar_overseer")
	var h_poise_1: int = int(hong2.poise) if hong2 != null else -1
	s2._exit_battle_clean("轻功脱战!")
	await process_frame
	s2.start_named_encounter("cellar", "normal")
	await process_frame
	var sj_qi_2: int = int(sj2.qi)
	var h_poise_2: int = int(hong2.poise) if hong2 != null else -1
	var cellar_payoff_once_ok: bool = (sj_qi_1 == 35) and (sj_qi_2 == 35) and (hong2 != null) and (h_poise_2 == h_poise_1)
	s2._exit_battle_clean("")
	await process_frame

	# 11d) clue_poison_found lowers Boss Cao jibian 5 -> 4 while preserving Huasanye jibian 5 + dynamic departure CG caption!
	s2._flags["clue_spy_found"] = true
	s2._open_crpg_dialogue("bridge_confront")
	await process_frame
	var cao_jibian_4_ok: bool = _find_button_by_text(s2._dialogue_ui._options_box, "[机变 4") != null
	# 11e) M6 P1-1: Dialogue ambush/shaken payoffs (离间挑拨/威势镇场/诈令乱阵) & stealth ambush splash fire strictly ONCE across [R] retreat, and reset ONLY on that encounter's wipe!
	var btn_cao_amb: Button = _find_button_by_text(s2._dialogue_ui._options_box, "离间挑拨")
	var clicked_cao_amb := false
	if btn_cao_amb != null and not btn_cao_amb.disabled:
		btn_cao_amb.pressed.emit()
		await process_frame
		var btn_cao_go: Button = _find_button_by_text(s2._dialogue_ui._options_box, "拔剑迎战")
		if btn_cao_go != null:
			btn_cao_go.pressed.emit()
			clicked_cao_amb = true
	await process_frame
	var cao2 = s2._find_unit_by_id(s2._get_battle_enemies(), "boss_cao")
	var guard_b2 = s2._find_unit_by_id(s2._get_battle_enemies(), "guard_bridge")
	var cao_hp_amb1: int = int(cao2.hp) if cao2 != null else -1
	var cao_poise_amb1: int = int(cao2.poise) if cao2 != null else -1
	var cao_amb1_hit_ok: bool = clicked_cao_amb and (cao2 != null) and (cao_hp_amb1 < int(cao2.max_hp)) and bool(s2._flags.get("_enc_payoff_open_bridge", false))
	s2._exit_battle_clean("轻功脱战!")
	await process_frame
	# Re-opening bridge_confront after [R] retreat MUST hide spent 离间挑拨/威势镇场 options!
	s2._open_crpg_dialogue("bridge_confront")
	await process_frame
	var cao_opts_hidden_after_retreat: bool = (_find_button_by_text(s2._dialogue_ui._options_box, "离间挑拨") == null) and (_find_button_by_text(s2._dialogue_ui._options_box, "威势镇场") == null)
	s2._dialogue_ui.close_dialogue()
	await process_frame
	# Even forcing start_battle_ambush or stealth ambush splash after [R] retreat MUST NOT drain Boss Cao's HP/poise/AP again!
	s2._on_dialogue_action("start_battle_ambush", "")
	await process_frame
	var cao_no_refarm_dlg: bool = (cao2 != null) and (int(cao2.hp) == cao_hp_amb1) and (int(cao2.poise) == cao_poise_amb1) and (int(cao2.stunned_ap_penalty) == 0)
	s2._exit_battle_clean("轻功脱战!")
	await process_frame
	if guard_b2 != null and bool(guard_b2.alive):
		sj2.position = (guard_b2.position as Vector3) + Vector3(1.5, 0.0, 0.0)
		s2._stealth_sys.set_stealth(sj2, true)
		s2._perform_exploration_ambush(sj2, guard_b2)
		await process_frame
	var cao_no_refarm_splash: bool = (cao2 != null) and (int(cao2.hp) == cao_hp_amb1) and (int(cao2.poise) == cao_poise_amb1) and (int(cao2.stunned_ap_penalty) == 0)
	# Wipe in bridge -> MUST reset _enc_payoff_open_bridge (re-showing 离间挑拨) AND MUST NOT whitewash provoked Huasanye!
	s2._handle_party_defeat()
	await process_frame
	s2._recover_from_defeat()
	await process_frame
	var bridge_open_reset_on_wipe: bool = not bool(s2._flags.get("_enc_payoff_open_bridge", false))
	s2._open_crpg_dialogue("bridge_confront")
	await process_frame
	var cao_opt_restored_after_wipe: bool = _find_button_by_text(s2._dialogue_ui._options_box, "离间挑拨") != null
	s2._dialogue_ui.close_dialogue()
	var cross_wipe_bridge_keeps_hua_provoked: bool = (
		(hua2 in s2._provoked_npcs)
		and s2._is_dialogue_blocked_by_provoked_npc("huasanye_talk")
		and (not bool(s2.recruit_companion("huasanye", 0).get("ok", true)))
	)
	# Cellar 【诈令乱阵】 must also fire strictly once across [R] retreat!
	s2._open_crpg_dialogue("cellar_overseer_talk")
	await process_frame
	var btn_cel_shk: Button = _find_button_by_text(s2._dialogue_ui._options_box, "诈令乱阵")
	var clicked_cel_shk := false
	if btn_cel_shk != null and not btn_cel_shk.disabled:
		btn_cel_shk.pressed.emit()
		await process_frame
		var btn_cel_go2: Button = _find_button_by_text(s2._dialogue_ui._options_box, "拔剑迎战")
		if btn_cel_go2 != null:
			btn_cel_go2.pressed.emit()
			clicked_cel_shk = true
	await process_frame
	var hong_p_shk1: int = int(hong2.poise) if hong2 != null else -1
	s2._exit_battle_clean("轻功脱战!")
	await process_frame
	s2._open_crpg_dialogue("cellar_overseer_talk")
	await process_frame
	var cel_opt_hidden_after_retreat: bool = _find_button_by_text(s2._dialogue_ui._options_box, "诈令乱阵") == null
	s2._dialogue_ui.close_dialogue()
	s2._on_dialogue_action("start_cellar_battle_shaken", "")
	await process_frame
	var cel_no_refarm_shaken: bool = clicked_cel_shk and (hong2 != null) and (int(hong2.poise) == hong_p_shk1) and cel_opt_hidden_after_retreat
	s2._exit_battle_clean("")
	await process_frame
	var open_payoff_guard_ok: bool = (
		cao_amb1_hit_ok and cao_opts_hidden_after_retreat and cao_no_refarm_dlg and cao_no_refarm_splash
		and bridge_open_reset_on_wipe and cao_opt_restored_after_wipe and cel_no_refarm_shaken
	)

	# 11f) M6 P1-2: Killing a key NPC inside a provoked battle then wiping & rallying MUST erase npc_dead_<uid>,
	# remove orphan corpse_<uid> & _corpse_extracted, sync quest log back, re-allow dialogue/recruit, AND NOT whitewash unrelated earlier provoked NPCs!
	s2._flags.erase("wuguan_allied")
	s2._sync_quests_and_hud(true)
	var zhou2 = s2._find_unit_by_id(s2._town_npcs, "master_zhou")
	var disc_v2 = s2._find_unit_by_id(s2._town_npcs, "npc_disciple_5")
	if disc_v2 == null:
		for tn_v in s2._town_npcs:
			if tn_v != null and is_instance_valid(tn_v) and tn_v != zhou2 and tn_v.has_meta("vigilant") and bool(tn_v.get_meta("vigilant")):
				disc_v2 = tn_v
				break
	var provoked_wipe_clean_ok := false
	var prov_dbg := ""
	if zhou2 != null:
		if disc_v2 != null:
			disc_v2.position = (zhou2.position as Vector3) + Vector3(3.2, 0.0, 1.5)
		sj2.position = (zhou2.position as Vector3) + Vector3(0.0, 0.0, 1.8)
		s2._perform_exploration_ambush(sj2, zhou2)
		await process_frame
		# Ensure a vigilant guard is alive alongside master_zhou so killing master_zhou does NOT immediately end battle in victory!
		if s2._in_battle and s2._get_battle_enemies().size() >= 2:
			zhou2.apply_damage(999, 999)
			s2._spawn_corpse_loots_for_dead_enemies()
			await process_frame
			var zhou_dead_mid: bool = bool(s2._flags.get("npc_dead_master_zhou", false)) and s2._items_db._corpse_extracted.has("master_zhou")
			var zhou_q_mid: String = String(s2._quest_log.get_quest("sq_wuguan_aid").get("stage_title", ""))
			s2._handle_party_defeat()
			await process_frame
			s2._recover_from_defeat()
			await process_frame
			var has_zhou_corpse := false
			for c_z in s2._stealth_sys.containers:
				if String((c_z as Dictionary).get("id", "")) == "corpse_master_zhou":
					has_zhou_corpse = true
					break
			s2._open_crpg_dialogue("master_zhou_talk")
			await process_frame
			var zhou_talk_reopened: bool = bool(s2._dialogue_ui.is_open())
			s2._dialogue_ui.close_dialogue()
			var zhou_q_post: String = String(s2._quest_log.get_quest("sq_wuguan_aid").get("stage_title", ""))
			var zhou_revived_clean: bool = (
				zhou_dead_mid and (zhou_q_mid == "绝笔待拾")
				and (zhou2 in s2._town_npcs) and (not (zhou2 in s2._provoked_npcs)) and (not (zhou2 in s2._enemies))
				and bool(zhou2.alive) and (not bool(s2._flags.get("npc_dead_master_zhou", false)))
				and (not has_zhou_corpse) and (not s2._items_db._corpse_extracted.has("master_zhou"))
				and zhou_talk_reopened and (zhou_q_post == "登门拜会")
				and (hua2 in s2._provoked_npcs)
			)
			# Now kill provoked Huasanye alongside a provoked guard inside Huasanye's own provoked fight -> wipe -> rally -> MUST cleanly unlock recruit_companion("huasanye")!
			var inn_g2 = s2._find_unit_by_id(s2._town_npcs, "inn_guard")
			if inn_g2 != null:
				s2._provoke_unit_into_combat(inn_g2, false)
			var hua_fight_roster: Array = [hua2]
			if inn_g2 != null:
				hua_fight_roster.append(inn_g2)
			s2._enter_battle("normal", hua2, hua_fight_roster, hua2.position as Vector3)
			await process_frame
			hua2.apply_damage(999, 999)
			s2._spawn_corpse_loots_for_dead_enemies()
			await process_frame
			var hua_dead_mid: bool = bool(s2._flags.get("npc_dead_huasanye", false)) and s2._items_db._corpse_extracted.has("huasanye")
			s2._handle_party_defeat()
			await process_frame
			s2._recover_from_defeat()
			await process_frame
			var has_hua_corpse := false
			for c_h in s2._stealth_sys.containers:
				if String((c_h as Dictionary).get("id", "")) == "corpse_huasanye":
					has_hua_corpse = true
					break
			var hua_rec_after_wipe: Dictionary = s2.recruit_companion("huasanye", 0)
			var hua_revived_clean: bool = (
				hua_dead_mid
				and (not bool(s2._flags.get("npc_dead_huasanye", false)))
				and (not has_hua_corpse)
				and (not s2._items_db._corpse_extracted.has("huasanye"))
				and bool(hua_rec_after_wipe.get("ok", false))
			)
			provoked_wipe_clean_ok = zhou_revived_clean and hua_revived_clean and cross_wipe_inn_keeps_hua_provoked and cross_wipe_bridge_keeps_hua_provoked
			prov_dbg = "z=%s(%s->%s) h=%s xinn=%s xbr=%s" % [str(zhou_revived_clean), zhou_q_mid, zhou_q_post, str(hua_revived_clean), str(cross_wipe_inn_keeps_hua_provoked), str(cross_wipe_bridge_keeps_hua_provoked)]
		else:
			prov_dbg = "zhou_btl=%s foes=%d" % [str(s2._in_battle), s2._get_battle_enemies().size()]

	# Also verify dynamic departure CG caption reflects boatman dead vs alive
	s2._flags["npc_dead_boatman_wu"] = true
	s2._open_story_cg_by_key("departure")
	await process_frame
	var cg_solo_cap_ok: bool = String(s2._dialogue_ui._cg_caption.text).find("水路遗册") >= 0 and s2._dialogue_ui._cg_tex.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s2._dialogue_ui.close_story_cg()
	s2._flags.erase("npc_dead_boatman_wu")
	s2._open_story_cg_by_key("departure")
	await process_frame
	var cg_ferry_cap_ok: bool = String(s2._dialogue_ui._cg_caption.text).find("乌篷船") >= 0
	s2._dialogue_ui.close_story_cg()

	_record("T11_R2_final_p1_p2_hardening",
		cs_spawn_ok and canopy_lantern_sync_ok and provoked_hua_guard_ok and inn_payoff_once_ok and inn_payoff_reset_on_wipe and cellar_payoff_once_ok and cao_jibian_4_ok and open_payoff_guard_ok and provoked_wipe_clean_ok and cg_solo_cap_ok and cg_ferry_cap_ok,
		"cs=%s lant=%s prov_hua=%s inn_once=%s wipe_rst=%s cel_once=%s cao4=%s open_guard=%s(%s/%s/%s/%s/%s/%s/%s) prov_wipe=%s(%s) cg_cap=%s/%s" % [
			str(cs_spawn_ok), str(canopy_lantern_sync_ok), str(provoked_hua_guard_ok),
			str(inn_payoff_once_ok), str(inn_payoff_reset_on_wipe), str(cellar_payoff_once_ok),
			str(cao_jibian_4_ok), str(open_payoff_guard_ok),
			str(cao_amb1_hit_ok), str(cao_opts_hidden_after_retreat), str(cao_no_refarm_dlg), str(cao_no_refarm_splash),
			str(bridge_open_reset_on_wipe), str(cao_opt_restored_after_wipe), str(cel_no_refarm_shaken),
			str(provoked_wipe_clean_ok), prov_dbg, str(cg_solo_cap_ok), str(cg_ferry_cap_ok)
		])

	s2.queue_free()
	await process_frame
	_cleanup_temp_saves()
	_finish()


func _finish() -> void:
	print("=== M6 COMPLETE REGRESSION SUMMARY (%d PASS / %d FAIL) ===" % [_passed, _failed])
	for line in _results:
		print("  ", line)
	quit(0 if _failed == 0 else 1)
