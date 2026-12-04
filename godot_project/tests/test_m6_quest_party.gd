extends SceneTree

## 《青溪寒刃》M6（需求 1 & 2）全链路无头回归测试套件
## 覆盖：动态任务日志与物品/Flag双向实时联动 + 花三爷入队机制（零双胞胎）+ 4人出战与客栈替补编队 + 战斗技能与模态护栏
## 运行方式：
##   Godot --headless --path godot_project --script res://tests/test_m6_quest_party.gd

const SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"
const TEMP_SAVE_DIR := "user://test_m6_quest_party_saves/"
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")

var _passed: int = 0
var _failed: int = 0
var _results: Array[Dictionary] = []


func _cleanup_temp_saves() -> void:
	for sid in ["autosave", "quicksave", "slot_1", "slot_2", "slot_3"]:
		WuxiaSaveSystemScript.delete_slot(sid, TEMP_SAVE_DIR)
	var abs_dir := ProjectSettings.globalize_path(TEMP_SAVE_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)


func _record(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[PASS] %s%s" % [name, (" — " + detail) if detail != "" else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [name, (" — " + detail) if detail != "" else ""])
	_results.append({"name": name, "ok": ok, "detail": detail})


func _initialize() -> void:
	call_deferred("_run_all_tests")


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


func _node_contains_label_text(node: Node, needle: String) -> bool:
	if node == null:
		return false
	if node is Label and (node as Label).text.find(needle) >= 0:
		return true
	for ch in node.get_children():
		if _node_contains_label_text(ch, needle):
			return true
	return false


func _find_button_in_card(node: Node, card_needle: String, btn_needle: String) -> Button:
	if node == null:
		return null
	# Search deepest PanelContainer children FIRST so we match the specific hero card, not the outer modal shell!
	for ch in node.get_children():
		var found := _find_button_in_card(ch, card_needle, btn_needle)
		if found != null:
			return found
	if node is PanelContainer and _node_contains_label_text(node, card_needle):
		return _find_button_by_text(node, btn_needle)
	return null


func _count_uid(arr: Array, uid: String) -> int:
	var c := 0
	for u in arr:
		if u != null and is_instance_valid(u) and String(u.unit_id) == uid:
			c += 1
	return c


func _run_all_tests() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		_record("00_load_main_scene", false, "无法加载 %s" % SCENE_PATH)
		quit(1)
		return

	_cleanup_temp_saves()
	var scene := packed.instantiate()
	scene._save_base_dir = TEMP_SAVE_DIR
	root.add_child(scene)
	await process_frame
	await process_frame

	# ── TEST 0: Boot & Quest Log Initial State ──
	var ql = scene._quest_log
	var q_cnts: Dictionary = ql.get_counts() if ql != null else {}
	var hua_npc_before: int = _count_uid(scene._town_npcs, "huasanye")
	var t0_ok: bool = (
		ql != null
		and int(q_cnts.get("total", 0)) == 5
		and int(q_cnts.get("active", 0)) == 5
		and scene._party.size() == 3
		and scene._reserve_party.is_empty()
		and hua_npc_before == 1
		and scene._quest_title_lbl != null
		and scene._quest_title_lbl.text.find("青溪夜尸") >= 0
	)
	_record("00_m6_boot_quest_log_and_hud", t0_ok, "quests=%s party=%d hua_npc=%d plaque=%s" % [
		str(q_cnts), scene._party.size(), hua_npc_before,
		scene._quest_title_lbl.text if scene._quest_title_lbl != null else "null"
	])
	if not t0_ok:
		scene.queue_free()
		await process_frame
		quit(1)
		return

	# ── TEST 1: Dialogue Flag + Auto Quest Item Issuance -> Live Main Quest Stage Progression ──
	var mq_stage_0: int = int(ql.get_quest("mq_qingxi_corpse")["stage_idx"])
	scene._open_crpg_dialogue("corpse_case")
	await process_frame
	scene._dialogue_ui.handle_shortcut_key(KEY_1) # 剖验尸身 -> clue_poison_found
	scene._dialogue_ui.handle_shortcut_key(KEY_E) # 继续 -> emit dialogue_action
	await process_frame
	var mq_stage_1: int = int(ql.get_quest("mq_qingxi_corpse")["stage_idx"])

	scene._open_crpg_dialogue("apothecary_chen_talk")
	await process_frame
	scene._dialogue_ui.handle_shortcut_key(KEY_1) # 讨要醉仙草 -> has_sleep_herb + clue_sleep_herb
	# P0 regression test: pressing [Esc] on result page MUST flush dialogue_action & grant clue_sleep_herb (ZERO soft-lock!)
	scene._dialogue_ui.handle_shortcut_key(KEY_ESCAPE)
	await process_frame
	var mq_stage_2: int = int(ql.get_quest("mq_qingxi_corpse")["stage_idx"])
	var has_herb_item: int = int(scene._items_db.count_item("clue_sleep_herb"))
	var plaque_sub_2: String = scene._quest_sub_lbl.text if scene._quest_sub_lbl != null else ""
	var t1_ok: bool = (
		mq_stage_0 == 0
		and mq_stage_1 == 1
		and mq_stage_2 == 2
		and has_herb_item == 1
		and plaque_sub_2.find("山雨欲来") >= 0
	)
	_record("01_quest_flag_realtime_linkage_and_esc_flush", t1_ok, "stages=%d->%d->%d herb_item=%d sub=%s" % [
		mq_stage_0, mq_stage_1, mq_stage_2, has_herb_item, plaque_sub_2
	])

	# ── TEST 2: Bidirectional Item <-> Quest Realtime Linkage (Including Genuine Steal-Caught bribe_return Rollback!) ──
	scene._flags["clue_cheng_manor"] = true
	scene._items_db.add_item("clue_spy_edict", 1, false)
	scene._items_db.add_item("clue_wharf_manifest", 1, true) # Marked stolen!
	await process_frame # _process detects bag_revision change automatically!
	var wh_done_st: String = String(ql.get_quest("sq_town_whispers")["status"])
	var wh_done_stage: int = int(ql.get_quest("sq_town_whispers")["stage_idx"])

	# Trigger genuine steal-caught modal -> click "归还并赔礼 15两银子" -> remove_stolen_only() must bump bag_revision & revert quest!
	var bag_rev_before_ret: int = int(scene._items_db.bag_revision)
	var silver_before_ret: int = int(scene._items_db.silver)
	if silver_before_ret < 30:
		scene._items_db.silver = 50
		silver_before_ret = 50
	var caught_victim = scene._town_npcs[0]
	scene._crpg_menus.open_caught_modal(caught_victim, "码头货单箱", scene._party, {"id": "clue_wharf_manifest", "qty": 1, "actually_stolen": true}, scene._items_db)
	await process_frame
	var btn_bribe: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "归还并赔礼")
	var clicked_bribe := (btn_bribe != null and not btn_bribe.disabled)
	if clicked_bribe:
		btn_bribe.pressed.emit()
	await process_frame
	var bag_rev_after_ret: int = int(scene._items_db.bag_revision)
	var manifest_left: int = int(scene._items_db.count_item("clue_wharf_manifest"))
	var wh_revert_st: String = String(ql.get_quest("sq_town_whispers")["status"])
	var wh_revert_stage: int = int(ql.get_quest("sq_town_whispers")["stage_idx"])

	# Add key_salt_cellar -> cellar quest objective sq_cel_key turns done!
	scene._items_db.add_item("key_salt_cellar", 1, false)
	await process_frame
	var cel_key_done := false
	for ob_v in (ql.get_quest("sq_salt_cellar")["objectives"] as Array):
		if ob_v is Dictionary and String((ob_v as Dictionary)["id"]) == "sq_cel_key":
			cel_key_done = bool((ob_v as Dictionary)["done"])
	var t2_ok: bool = (
		wh_done_st == "completed" and wh_done_stage == 3
		and clicked_bribe
		and bag_rev_after_ret > bag_rev_before_ret
		and manifest_left == 0
		and wh_revert_st == "active" and wh_revert_stage == 2
		and cel_key_done
	)
	_record("02_quest_item_add_and_steal_return_revert", t2_ok, "whispers=%s(%d)->%s(%d) rev=%d->%d left=%d cel_key=%s" % [
		wh_done_st, wh_done_stage, wh_revert_st, wh_revert_stage,
		bag_rev_before_ret, bag_rev_after_ret, manifest_left, str(cel_key_done)
	])

	# ── TEST 3: Quest Log Modal [J], Filter, Track Switch & Lore Reader Return ──
	scene._unhandled_input(_make_key(KEY_J))
	await process_frame
	var ql_open_ok: bool = (String(scene._crpg_menus._active_mode) == "quest_log")
	# Select side quest directly and click track button
	scene._crpg_menus._ql_selected_id = "sq_huasanye_ally"
	scene._crpg_menus._rebuild_quest_log_modal()
	var btn_track: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "设为右上追踪")
	if btn_track != null:
		btn_track.pressed.emit()
	await process_frame
	var tracked_switched: bool = (
		String(ql.tracked_quest_id) == "sq_huasanye_ally"
		and scene._quest_title_lbl.text.find("花三爷") >= 0
	)
	# Switch back to main quest and test clicking "研读" on owned clue item -> returns to quest_log!
	scene._crpg_menus._ql_selected_id = "mq_qingxi_corpse"
	scene._crpg_menus._rebuild_quest_log_modal()
	var btn_track_m: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "设为右上追踪")
	if btn_track_m != null:
		btn_track_m.pressed.emit()
	var btn_read: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "研读")
	var read_mode_ok := false
	var back_to_ql_ok := false
	if btn_read != null:
		btn_read.pressed.emit()
		await process_frame
		read_mode_ok = (String(scene._crpg_menus._active_mode) == "book")
		var btn_back: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "返回卷宗")
		if btn_back != null:
			btn_back.pressed.emit()
			await process_frame
			back_to_ql_ok = (String(scene._crpg_menus._active_mode) == "quest_log")
	scene._unhandled_input(_make_key(KEY_J))
	await process_frame
	var ql_closed_ok: bool = not scene._crpg_menus.is_any_modal_open()
	var t3_ok: bool = ql_open_ok and tracked_switched and read_mode_ok and back_to_ql_ok and ql_closed_ok
	_record("03_quest_log_modal_hotkey_and_tracking", t3_ok, "open=%s track=%s read=%s back=%s close=%s" % [
		str(ql_open_ok), str(tracked_switched), str(read_mode_ok), str(back_to_ql_ok), str(ql_closed_ok)
	])

	# ── TEST 4: Huasanye Recruitment via Genuine Dialogue (ZERO Twin, Gear & Quest Complete!) ──
	var lockpicks_before: int = int(scene._items_db.count_item("tool_lockpick"))
	scene._open_crpg_dialogue("huasanye_talk")
	await process_frame
	var opts_hua: Array = scene._dialogue_ui.get_current_options()
	var has_paid_opt := false
	for ov in opts_hua:
		if ov is Dictionary and String((ov as Dictionary).get("opt", {}).get("action", "")) == "recruit_huasanye_paid":
			has_paid_opt = true
	scene._dialogue_ui.handle_shortcut_key(KEY_1) # 邀入青溪小队 (jibian 5 -> 4)
	scene._dialogue_ui.handle_shortcut_key(KEY_E) # 继续 -> recruit_huasanye
	await process_frame
	await process_frame
	var hua_u = scene._find_unit_by_id(scene._party, "huasanye")
	var hua_npc_after: int = _count_uid(scene._town_npcs, "huasanye")
	var hua_poi_left := 0
	for pv in scene._pois:
		if pv is Dictionary and String((pv as Dictionary).get("dialogue_id", "")) == "huasanye_talk":
			hua_poi_left += 1
	var dup_rec: Dictionary = scene.recruit_companion("huasanye", 0)
	var sq_hua_done: bool = (String(ql.get_quest("sq_huasanye_ally")["status"]) == "completed")
	var lockpicks_after: int = int(scene._items_db.count_item("tool_lockpick"))
	var hua_wpn: String = String((scene._items_db.equipped.get("huasanye", {}) as Dictionary).get("weapon", ""))
	var t4_ok: bool = (
		has_paid_opt
		and scene._party.size() == 4
		and hua_u != null
		and bool(hua_u.is_player)
		and not bool(hua_u.is_npc)
		and hua_npc_after == 0
		and hua_poi_left == 0
		and scene._party_cards.size() == 4
		and hua_wpn == "wpn_iron_fan"
		and int(hua_u.skills_crpg.get("qiaoshou", 0)) >= 11
		and int(hua_u.skills_crpg.get("jibian", 0)) >= 9
		and sq_hua_done
		and (lockpicks_after == lockpicks_before + 2)
		and not bool(dup_rec.get("ok", true))
	)
	_record("04_huasanye_dialogue_recruit_no_twin", t4_ok, "party=%d npc_left=%d poi_left=%d wpn=%s qs=%d jb=%d sq_done=%s" % [
		scene._party.size(), hua_npc_after, hua_poi_left, hua_wpn,
		int(hua_u.skills_crpg.get("qiaoshou", 0)) if hua_u != null else -1,
		int(hua_u.skills_crpg.get("jibian", 0)) if hua_u != null else -1,
		str(sq_hua_done),
	])

	# ── TEST 5: 4-Hero Exploration Switch [4], Follow Formation & Tea Canopy Cutaway Protection ──
	scene._unhandled_input(_make_key(KEY_4))
	await process_frame
	var switched_4: bool = (scene._active_party_idx == 3 and scene._party[3] == hua_u)
	scene._place_party_formation(Vector3(-14.0, 0.15, 6.0), Vector3(1.0, 0.0, 0.0))
	scene._reset_leader_trail()
	var min_sep_4 := 99.0
	for _step in range(36):
		var mres: Dictionary = scene._step_exploration_movement(Vector2(0.0, -1.0), false, 0.033)
		min_sep_4 = minf(min_sep_4, float(mres.get("min_sep", 0.0)))
	# Verify plaza tea canopy cuts away when party walks under West Plaza Tea Pavilion (-16.2, 9.6) and restores when clear!
	scene._snap_seamless_at(Vector3(-16.2, 0.15, 9.6), -24.0, -34.0, 19.6, Vector3(0.82, 0.0, -0.57))
	var west_canopy_cut := false
	var west_canopy_restored := false
	if scene._chunk_mgr != null and not scene._chunk_mgr.all_canopy_roofs.is_empty():
		var wcp: Dictionary = scene._chunk_mgr.all_canopy_roofs[0] as Dictionary
		var wgrp: Dictionary = wcp.get("group", {}) as Dictionary
		west_canopy_cut = float(wgrp.get("cut_ratio", 0.0)) >= 0.95
		scene._snap_seamless_at(Vector3(-16.2, 0.15, 1.2), -24.0, -34.0, 19.6, Vector3(0.82, 0.0, -0.57))
		west_canopy_restored = float(wgrp.get("cut_ratio", 1.0)) <= 0.05
	var t5_ok: bool = switched_4 and (min_sep_4 >= 0.65) and west_canopy_cut and west_canopy_restored
	_record("05_four_hero_switch_follow_and_canopy_cutaway", t5_ok, "idx=%d min_sep=%.2fm canopy_cut=%s restored=%s" % [
		scene._active_party_idx, min_sep_4, str(west_canopy_cut), str(west_canopy_restored)
	])

	# ── TEST 6: Party Roster [P] Real UI Button Reserve Swap + Inn Camp + Reserve Bark + Gear Retained ──
	var best_qs_4: Dictionary = scene._dialogue_ui._best_party_for_skill("qiaoshou")
	scene._unhandled_input(_make_key(KEY_P))
	await process_frame
	var pr_open_ok: bool = (String(scene._crpg_menus._active_mode) == "party_roster")
	# Click the REAL "暂赴客栈替补" button on Hua Sanye's card inside the Party Roster modal!
	var hua_res_btn: Button = _find_button_in_card(scene._crpg_menus._modal_panel, "花三爷", "暂赴客栈替补")
	var clicked_res_btn := (hua_res_btn != null and not hua_res_btn.disabled)
	if clicked_res_btn:
		hua_res_btn.pressed.emit()
	await process_frame
	var best_qs_3: Dictionary = scene._dialogue_ui._best_party_for_skill("qiaoshou")
	var in_camp_floor := false
	if not scene._camp_building_cb.is_empty():
		for fn_v in (scene._camp_building_cb.get("floor_npcs", []) as Array):
			if fn_v is Dictionary and (fn_v as Dictionary).get("node", null) == hua_u:
				in_camp_floor = true
				break
	var hua_wpn_kept: String = String((scene._items_db.equipped.get("huasanye", {}) as Dictionary).get("weapon", ""))
	# Verify reserve companion bark renders via bark_pool and clears via clear_all_barks()!
	scene._crpg_menus.close_all_modals()
	var hua_camp_p: Vector3 = scene._camp_slots.get("huasanye", hua_u.position) as Vector3
	scene._snap_seamless_at(hua_camp_p + Vector3(2.2, 0.0, -1.2), -20.0, -34.0, 17.5, Vector3(-0.85, 0.0, 0.52))
	hua_u.show_bark("客栈清静，前头若有硬仗随时唤我归队。", 4.0, Color(0.86, 0.96, 0.96))
	scene._update_unit_bars_2d()
	var reserve_bark_rendered := false
	for bp_chk: Dictionary in scene._bark_pills:
		var bp_p := bp_chk["panel"] as Control
		var bp_l := bp_chk["label"] as Label
		if bp_p.visible and bp_l.text.find("客栈清静") >= 0:
			reserve_bark_rendered = true
			break
	scene.clear_all_barks()
	var reserve_bark_cleared: bool = not hua_u.has_active_bark()
	var t6_ok: bool = (
		pr_open_ok
		and clicked_res_btn
		and String(best_qs_4["id"]) == "huasanye"
		and scene._party.size() == 3
		and scene._reserve_party.size() == 1
		and scene._active_party_idx == 0
		and scene._party_cards.size() == 3
		and String(best_qs_3["id"]) != "huasanye"
		and int(best_qs_4["val"]) > int(best_qs_3["val"])
		and in_camp_floor
		and hua_wpn_kept == "wpn_iron_fan"
		and reserve_bark_rendered
		and reserve_bark_cleared
	)
	_record("06_party_roster_ui_button_reserve_and_bark", t6_ok, "btn=%s qs:%s(%d)->%s(%d) party=%d res=%d camp=%s bark=%s/%s" % [
		str(clicked_res_btn), String(best_qs_4["id"]), int(best_qs_4["val"]),
		String(best_qs_3["id"]), int(best_qs_3["val"]),
		scene._party.size(), scene._reserve_party.size(), str(in_camp_floor),
		str(reserve_bark_rendered), str(reserve_bark_cleared),
	])

	# ── TEST 7: MC Lock, 2-Hero Duo, Rejoin & Camp Dialogue Rejoin ──
	var mc_block: Dictionary = scene.move_companion_to_reserve("shenjuan")
	var sbx_res: Dictionary = scene.move_companion_to_reserve("subanxia")
	var duo_ok: bool = (bool(sbx_res.get("ok", false)) and scene._party.size() == 2 and scene._reserve_party.size() == 2 and scene._party_cards.size() == 2)
	# Rejoin Huasanye via real camp dialogue!
	scene._crpg_menus.close_all_modals()
	scene._open_reserve_companion_dialogue(hua_u)
	await process_frame
	scene._dialogue_ui.handle_shortcut_key(KEY_1) # 归队出战
	scene._dialogue_ui.handle_shortcut_key(KEY_E)
	await process_frame
	var hua_rejoined_via_dlg: bool = (scene._party.size() == 3 and _count_uid(scene._party, "huasanye") == 1)
	# Rejoin Su Banxia via roster API -> back to 4 heroes!
	var sbx_back: Dictionary = scene.move_companion_to_active("subanxia")
	var full4_again: bool = (bool(sbx_back.get("ok", false)) and scene._party.size() == 4 and scene._reserve_party.is_empty() and scene._party_cards.size() == 4)
	var t7_ok: bool = (not bool(mc_block.get("ok", true))) and duo_ok and hua_rejoined_via_dlg and full4_again
	_record("07_reserve_rejoin_swap_and_mc_lock", t7_ok, "mc_blk=%s duo=%s dlg_rejoin=%s full4=%s" % [
		str(not bool(mc_block.get("ok", true))), str(duo_ok), str(hua_rejoined_via_dlg), str(full4_again)
	])

	# ── TEST 8: 4-Hero Combat Widgets + Hover Prediction Match + Huasanye Skills & Thousand Tricks Passive ──
	scene._snap_seamless_at(Vector3(-10.4, 0.15, 2.0), -22.0, -40.0, 19.2, Vector3(1.0, 0.0, 0.0))
	scene._enter_battle("normal")
	await process_frame
	var btl_res_blk: Dictionary = scene.move_companion_to_reserve("huasanye")
	var hua_in_turn_order: bool = (hua_u in scene._turn_order)
	var player_in_turn := 0
	for tu in scene._turn_order:
		if tu != null and bool(tu.is_player):
			player_in_turn += 1
	# Verify Hua Sanye has 2D overhead HP/poise widget AND offscreen pointer, and bar renders visible on screen!
	scene._set_shot(Vector3(-8.5, 1.35, 0.5), -24.0, -41.0, 19.6)
	scene._update_unit_bars_2d()
	var hua_has_widgets: bool = scene._unit_bar_widgets.has("huasanye") and scene._offscreen_pointers.has("huasanye")
	var hua_bar_vis: bool = hua_has_widgets and bool(((scene._unit_bar_widgets["huasanye"] as Dictionary)["root"] as Control).visible)
	# Verify zero enemy-on-hero overlap at battle start!
	var min_enemy_hero_sep := 99.0
	for hu in scene._party:
		for eu in scene._get_battle_enemies():
			if hu.alive and eu.alive:
				min_enemy_hero_sep = minf(min_enemy_hero_sep, Vector2(float(hu.position.x) - float(eu.position.x), float(hu.position.z) - float(eu.position.z)).length())
	# Position Huasanye cleanly in range of guard_bridge (full HP/poise) & guard_plaza (for non-broken iron_fan_break!)
	var guard_b = scene._enemies[1]
	var guard_p = scene._enemies[2]
	hua_u.position = Vector3(-9.5, 0.15, 0.4)
	guard_b.position = Vector3(-4.5, 1.10, 0.4)
	guard_p.position = Vector3(-12.5, 0.15, -3.2)
	guard_p.poise = guard_p.max_poise
	guard_p.broken_turns = 0
	hua_u.ap = 6
	hua_u.qi = 80
	hua_u.passive_used_this_turn = false
	var silver_before_hit: int = int(scene._items_db.silver)
	var hp_before_dart: int = int(guard_b.hp)
	# 8a: smoke_vanish grants stealth crit
	scene._execute_skill(hua_u, "smoke_vanish", hua_u.position, hua_u)
	var stealth_crit_on: bool = bool(hua_u.get_meta("combat_stealth_crit", false))
	var ap_before_dart: int = int(hua_u.ap)
	# 8b: Predict fan_dart BEFORE execution — must include "千机巧手 +25%" and match actual dealt damage!
	var mv_dart: Dictionary = scene._data["moves"]["fan_dart"]
	var dart_pred: Dictionary = scene._dos2_tactics.predict_skill_outcome(hua_u, "fan_dart", mv_dart, guard_b.position, guard_b, scene._get_battle_enemies(), scene._party, scene._surface_grid)
	var dart_has_tt_tag: bool = ("千机巧手 +25%" in (dart_pred.get("tags", []) as Array))
	scene._execute_skill(hua_u, "fan_dart", guard_b.position, guard_b)
	var dmg_dart: int = hp_before_dart - int(guard_b.hp)
	var dart_pred_match: bool = (dmg_dart == int(dart_pred.get("dmg_est", -1)))
	var silver_gained: int = int(scene._items_db.silver) - silver_before_hit
	var ap_after_dart: int = int(hua_u.ap) # spent 1 AP, refunded 1 AP => unchanged!
	# 8c: caltrop_snare applies thousand_tricks +25% in BOTH prediction and execution & creates poison surface!
	var mv_calt: Dictionary = scene._data["moves"]["caltrop_snare"]
	var calt_pred: Dictionary = scene._dos2_tactics.predict_skill_outcome(hua_u, "caltrop_snare", mv_calt, guard_b.position, guard_b, scene._get_battle_enemies(), scene._party, scene._surface_grid)
	var calt_has_tt_tag: bool = ("千机巧手 +25%" in (calt_pred.get("tags", []) as Array))
	var hp_before_calt: int = int(guard_b.hp)
	scene._execute_skill(hua_u, "caltrop_snare", guard_b.position, guard_b)
	var dmg_calt: int = hp_before_calt - int(guard_b.hp)
	var calt_pred_match: bool = (dmg_calt == int(calt_pred.get("dmg_est", -1)))
	var has_poison_surf: bool = (String(scene._surface_grid.get_surface_at(guard_b.position)) == "poison")
	# 8d: iron_fan_break on NON-BROKEN guard_plaza deals genuine heavy poise drop (>= 24, NO fallback!)
	var poise_before_brk: int = int(guard_p.poise)
	hua_u.ap = 4
	scene._execute_skill(hua_u, "iron_fan_break", guard_p.position, guard_p)
	var poise_drop: int = poise_before_brk - int(guard_p.poise)
	var t8_ok: bool = (
		not bool(btl_res_blk.get("ok", true))
		and hua_in_turn_order
		and player_in_turn == 4
		and hua_has_widgets
		and hua_bar_vis
		and min_enemy_hero_sep >= 1.5
		and stealth_crit_on
		and dart_has_tt_tag
		and dart_pred_match
		and dmg_dart >= 25
		and silver_gained == 8
		and ap_after_dart == ap_before_dart
		and calt_has_tt_tag
		and calt_pred_match
		and has_poison_surf
		and poise_drop >= 24
	)
	_record("08_four_hero_battle_widgets_pred_and_skills", t8_ok, "widgets=%s/%s sep=%.2f dart=%d(pred=%d) calt=%d(pred=%d) +s=%d poise_drop=%d" % [
		str(hua_has_widgets), str(hua_bar_vis), min_enemy_hero_sep,
		dmg_dart, int(dart_pred.get("dmg_est", -1)),
		dmg_calt, int(calt_pred.get("dmg_est", -1)),
		silver_gained, poise_drop
	])

	# ── TEST 9: Battle Victory + Salt Permit -> Main Quest Full Completion ──
	for e_k in scene._get_battle_enemies():
		if e_k != null and is_instance_valid(e_k) and bool(e_k.alive):
			e_k.apply_damage(999, 999)
	scene._check_battle_end()
	await process_frame
	var bridge_flag_ok: bool = bool(scene._flags.get("bridge_battle_won", false))
	scene._open_crpg_dialogue("qian_suanpan_talk")
	await process_frame
	scene._dialogue_ui.handle_shortcut_key(KEY_1) # 揭穿黑吃黑 -> got_salt_permit + clue_salt_permit
	scene._dialogue_ui.handle_shortcut_key(KEY_E)
	await process_frame
	var mq_final: Dictionary = ql.get_quest("mq_qingxi_corpse")
	var permit_in_bag: int = int(scene._items_db.count_item("clue_salt_permit"))
	var t9_ok: bool = (
		bridge_flag_ok
		and permit_in_bag == 1
		and String(mq_final["status"]) == "completed"
		and int(mq_final["stage_idx"]) == 4
	)
	_record("09_battle_victory_and_main_quest_completion", t9_ok, "bridge_won=%s permit=%d mq_status=%s stage=%d" % [
		str(bridge_flag_ok), permit_in_bag, String(mq_final["status"]), int(mq_final["stage_idx"])
	])

	# ── TEST 10: Modal Hotkey & Visible HUD Button Guards Under Caught / Map / Dialogue / Battle-Busy ──
	var guard_npc = scene._town_npcs[0]
	scene._crpg_menus.open_caught_modal(guard_npc, "私产茶盒", scene._party, {"id": "con_soup_bun", "qty": 1}, scene._items_db)
	await process_frame
	scene._unhandled_input(_make_key(KEY_J))
	var j_blk_caught: bool = (String(scene._crpg_menus._active_mode) == "caught")
	scene._unhandled_input(_make_key(KEY_P))
	var p_blk_caught: bool = (String(scene._crpg_menus._active_mode) == "caught")
	scene._crpg_menus.close_all_modals()

	scene._world_map_ui.open_map("qingxi_town")
	await process_frame
	scene._unhandled_input(_make_key(KEY_J))
	scene._unhandled_input(_make_key(KEY_P))
	scene._toggle_inventory_action()
	var jp_blk_map: bool = not scene._crpg_menus.is_any_modal_open()
	scene._world_map_ui.close_map()

	scene._open_crpg_dialogue("boatman_wu_talk")
	await process_frame
	scene._unhandled_input(_make_key(KEY_J))
	scene._unhandled_input(_make_key(KEY_P))
	scene._toggle_inventory_action()
	var jp_blk_dlg: bool = not scene._crpg_menus.is_any_modal_open()
	scene._dialogue_ui.close_dialogue()

	# Verify _in_battle && _battle_busy blocks [I]/[J]/[P] hotkeys AND visible HUD buttons (_roster_hud_btn / _battle_inv_btn)!
	scene._in_battle = true
	scene._battle_busy = true
	scene._unhandled_input(_make_key(KEY_I))
	scene._unhandled_input(_make_key(KEY_J))
	scene._unhandled_input(_make_key(KEY_P))
	var hotkeys_blk_busy: bool = not scene._crpg_menus.is_any_modal_open()
	if scene._roster_hud_btn != null:
		scene._roster_hud_btn.pressed.emit()
	if scene._battle_inv_btn != null:
		scene._battle_inv_btn.pressed.emit()
	scene._toggle_quest_log_action()
	var hud_btns_blk_busy: bool = not scene._crpg_menus.is_any_modal_open()
	scene._in_battle = false
	scene._battle_busy = false

	var t10_ok: bool = j_blk_caught and p_blk_caught and jp_blk_map and jp_blk_dlg and hotkeys_blk_busy and hud_btns_blk_busy
	_record("10_modal_hotkey_and_hud_guards_incl_battle_busy", t10_ok, "caught=%s/%s map=%s dlg=%s busy_key=%s busy_btn=%s" % [
		str(j_blk_caught), str(p_blk_caught), str(jp_blk_map), str(jp_blk_dlg), str(hotkeys_blk_busy), str(hud_btns_blk_busy)
	])

	scene.queue_free()
	await process_frame
	await process_frame

	# ── TEST 11: Genuine 25-Tael Paid Recruitment Execution + Result-Page [Esc] Flush (Fresh Scene!) ──
	var scene2 := packed.instantiate()
	scene2._save_base_dir = TEMP_SAVE_DIR
	root.add_child(scene2)
	await process_frame
	await process_frame
	scene2._items_db.silver = 10
	scene2._open_crpg_dialogue("huasanye_talk")
	await process_frame
	var low_silver_blocked := false
	for ov2 in scene2._dialogue_ui.get_current_options():
		if ov2 is Dictionary and String((ov2 as Dictionary).get("opt", {}).get("action", "")) == "recruit_huasanye_paid":
			low_silver_blocked = not bool((ov2 as Dictionary).get("passed", true))
	scene2._dialogue_ui.close_dialogue()

	scene2._items_db.silver = 40
	scene2._open_crpg_dialogue("huasanye_talk")
	await process_frame
	var enough_silver_passed := false
	for ov3 in scene2._dialogue_ui.get_current_options():
		if ov3 is Dictionary and String((ov3 as Dictionary).get("opt", {}).get("action", "")) == "recruit_huasanye_paid":
			enough_silver_passed = bool((ov3 as Dictionary).get("passed", false))
	# Execute genuine 25-tael paid recruitment (KEY_2) AND press [Esc] on result page (must NOT soft-lock!)
	scene2._dialogue_ui.handle_shortcut_key(KEY_2)
	scene2._dialogue_ui.handle_shortcut_key(KEY_ESCAPE)
	await process_frame
	await process_frame
	var paid_silver_deducted: bool = (int(scene2._items_db.silver) == 15)
	var paid_hua_joined: bool = (scene2._party.size() == 4 and scene2._find_unit_by_id(scene2._party, "huasanye") != null and _count_uid(scene2._town_npcs, "huasanye") == 0)
	var paid_hua_has_widgets: bool = scene2._unit_bar_widgets.has("huasanye") and scene2._offscreen_pointers.has("huasanye")
	var t11_ok: bool = low_silver_blocked and enough_silver_passed and paid_silver_deducted and paid_hua_joined and paid_hua_has_widgets
	_record("11_paid_recruitment_25_silver_and_esc_no_softlock", t11_ok, "low_blk=%s ok_opt=%s silver=%d party=%d widgets=%s" % [
		str(low_silver_blocked), str(enough_silver_passed), int(scene2._items_db.silver), scene2._party.size(), str(paid_hua_has_widgets)
	])

	print("M6_REGRESSION_SUMMARY: ", JSON.stringify({
		"passed": _passed,
		"failed": _failed,
		"total": _passed + _failed,
		"results": _results,
	}))
	scene2.queue_free()
	await process_frame
	_cleanup_temp_saves()
	quit(1 if _failed > 0 else 0)
