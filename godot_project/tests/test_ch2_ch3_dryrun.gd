extends SceneTree

## 《青溪寒刃》第二章（徽州）+ 第三章（断剑庄）只加载不接入无头干跑测试
## - 验证主场景冷启动完全未加载两章内容；
## - 在临时测试场景中注入假坐标加载两章数据（不改动真实游戏流程），
## - 逐个执行第二章 19 个 + 第三章 18 个 = 37 个 action_defs（含关键条件分支），
## - 并验证两章的 on_item_acquired、on_npc_dead、inc_counter、encounter_round_events、
##   encounter_victory_dialogue、encounter_victory_actions 与字库 0 缺字。

const MAIN_SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"
const CH2_DATA_PATH := "res://data/crpg_ch2_huizhou.json"
const CH3_DATA_PATH := "res://data/crpg_ch3_duanjian.json"
const FONT_MEDIUM_PATH := "res://assets/fonts/LXGWWenKaiGB-Medium.ttf"
const WuxiaActionRunnerScript = preload("res://scripts/crpg/wuxia_action_runner.gd")
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")
const CRPGUnitScript = preload("res://scripts/crpg/crpg_unit.gd")
const TEMP_SAVE_DIR := "user://test_ch2_ch3_dryrun_saves/"

var _passed: int = 0
var _failed: int = 0


func _record(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[PASS] %s%s" % [name, (" — " + detail) if detail != "" else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [name, (" — " + detail) if detail != "" else ""])


func _initialize() -> void:
	call_deferred("_run_all")


func _cleanup_temp_saves() -> void:
	for sid in WuxiaSaveSystemScript.SLOT_IDS:
		WuxiaSaveSystemScript.delete_slot(sid, TEMP_SAVE_DIR)
	var abs_d := ProjectSettings.globalize_path(TEMP_SAVE_DIR)
	if DirAccess.dir_exists_absolute(abs_d):
		DirAccess.remove_absolute(abs_d)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	return parsed as Dictionary if (parsed is Dictionary) else {}


func _collect_strings(v: Variant, out: Array[String]) -> void:
	if v is String:
		out.append(v as String)
	elif v is Array:
		for it in (v as Array):
			_collect_strings(it, out)
	elif v is Dictionary:
		for k in (v as Dictionary).keys():
			_collect_strings((v as Dictionary)[k], out)


func _spawn_scene():
	var ps := load(MAIN_SCENE_PATH) as PackedScene
	var s = ps.instantiate()
	s._save_base_dir = TEMP_SAVE_DIR
	root.add_child(s)
	await process_frame
	await process_frame
	return s


func _mount_chapter_dryrun(scene, ch_data: Dictionary, base_x: float) -> void:
	# Inject fake coordinates for null spawns/positions and mount strictly inside this temporary scene instance
	if ch_data.has("item_defs") and ch_data["item_defs"] is Dictionary:
		scene.register_extra_item_defs(ch_data["item_defs"] as Dictionary)

	for dict_key in ["moves", "story_cgs", "dialogues"]:
		var dst: Dictionary = scene._data.get(dict_key, {}) as Dictionary
		var src: Dictionary = ch_data.get(dict_key, {}) as Dictionary
		for k in src.keys():
			dst[k] = src[k]
		scene._data[dict_key] = dst

	# Encounter enemies with fake non-overlapping spawns near base_x
	var enc_dst: Dictionary = scene._data.get("encounter_enemies", {}) as Dictionary
	var enc_src: Dictionary = ch_data.get("encounter_enemies", {}) as Dictionary
	var enc_idx := 0
	for enc_k in enc_src.keys():
		var arr_out: Array = []
		var e_idx := 0
		for ed_v in (enc_src[enc_k] as Array):
			if ed_v is Dictionary:
				var ed: Dictionary = (ed_v as Dictionary).duplicate(true)
				if ed.get("spawn", null) == null:
					ed["spawn"] = [base_x + 4.0 + float(e_idx) * 2.2, 0.2, 2.0 + float(enc_idx) * 3.0]
				arr_out.append(ed)
				e_idx += 1
		enc_dst[enc_k] = arr_out
		enc_idx += 1
	scene._data["encounter_enemies"] = enc_dst

	# Town NPCs with fake spawns
	var npc_idx := 0
	for nd_v in ch_data.get("town_npcs", []):
		if nd_v is Dictionary:
			var nd: Dictionary = (nd_v as Dictionary).duplicate(true)
			if nd.get("spawn", null) == null:
				nd["spawn"] = [base_x - 3.0 - float(npc_idx) * 1.8, 0.2, -4.0]
			var u = CRPGUnitScript.new()
			u.setup_from_dict(nd, false, scene._font_body, true)
			if scene._units_root != null:
				scene._units_root.add_child(u)
			else:
				scene.add_child(u)
			scene._town_npcs.append(u)
			npc_idx += 1

	# Containers with fake positions
	var cnt_idx := 0
	for cd_v in ch_data.get("containers", []):
		if cd_v is Dictionary:
			var cd: Dictionary = (cd_v as Dictionary).duplicate(true)
			cd["pos"] = Vector3(base_x, 0.1, -8.0 - float(cnt_idx) * 2.0)
			scene._stealth_sys.containers.append(cd)
			cnt_idx += 1

	if ch_data.has("action_defs") and ch_data["action_defs"] is Dictionary:
		scene.register_action_defs(ch_data["action_defs"] as Dictionary)
	if ch_data.has("on_item_acquired") and ch_data["on_item_acquired"] is Dictionary:
		scene.register_on_item_acquired(ch_data["on_item_acquired"] as Dictionary)
	if ch_data.has("on_npc_dead") and ch_data["on_npc_dead"] is Dictionary:
		scene.register_on_npc_dead(ch_data["on_npc_dead"] as Dictionary)
	if ch_data.has("encounter_round_events") and ch_data["encounter_round_events"] is Dictionary:
		var ev_map: Dictionary = ch_data["encounter_round_events"] as Dictionary
		for ek in ev_map.keys():
			for ev_v in (ev_map[ek] as Array):
				if ev_v is Dictionary:
					scene.register_battle_round_event(String(ek), ev_v as Dictionary)
	if ch_data.has("encounter_victory_dialogue") and ch_data["encounter_victory_dialogue"] is Dictionary:
		scene.register_encounter_victory_dialogue(ch_data["encounter_victory_dialogue"] as Dictionary)
	if ch_data.has("encounter_victory_actions") and ch_data["encounter_victory_actions"] is Dictionary:
		scene.register_encounter_victory_actions(ch_data["encounter_victory_actions"] as Dictionary)


func _run_action_checked(scene, action_name: String, ran_set: Dictionary) -> Dictionary:
	var steps: Array = scene._action_defs.get(action_name, []) as Array
	var res: Dictionary = WuxiaActionRunnerScript.execute_steps(scene, steps)
	if not bool(res.get("did_travel", false)):
		scene._sync_quests_and_hud(true)
	ran_set[action_name] = true
	return res


func _is_container_locked(scene, cid: String) -> bool:
	for cv in scene._stealth_sys.containers:
		if cv is Dictionary and String((cv as Dictionary).get("id", "")) == cid:
			return bool((cv as Dictionary).get("locked", true))
	return true


func _run_all() -> void:
	_cleanup_temp_saves()
	var ch2 := _load_json(CH2_DATA_PATH)
	var ch3 := _load_json(CH3_DATA_PATH)

	# ── D0: Verify live game does NOT load Ch2 or Ch3 ──
	var s_live = await _spawn_scene()
	var live_dlgs: Dictionary = s_live._data.get("dialogues", {}) as Dictionary
	var live_acts: Dictionary = s_live._action_defs
	var iso_ok: bool = (
		not live_dlgs.has("ch2_wang_yuanwai_talk")
		and not live_dlgs.has("ch3_gate_talk")
		and not live_acts.has("ch2_finish")
		and not live_acts.has("ch3_finish")
	)
	_record("D0_live_scene_isolates_ch2_ch3", iso_ok, "dlgs=%d acts=%d" % [live_dlgs.size(), live_acts.size()])
	s_live.queue_free()
	await process_frame

	# ── D1: Chapter 2 dry-run — execute ALL 19 action_defs + branches + hooks ──
	var s2 = await _spawn_scene()
	_mount_chapter_dryrun(s2, ch2, -6.0)
	var ch2_defs: Dictionary = ch2.get("action_defs", {}) as Dictionary
	var ch2_ran: Dictionary = {}
	var ch2_errs: Array[String] = []

	var r := _run_action_checked(s2, "show_cg_ch2_arrival", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var cg_arr_ok: bool = bool(s2._flags.get("ch2_arrival_cg_shown", false))
	s2._dialogue_ui.close_story_cg()

	r = _run_action_checked(s2, "ch2_give_invite", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var inv_ok: bool = s2._items_db.count_item("clue_ch2_invite") == 1 and bool(s2._flags.get("has_ch2_invite", false))

	r = _run_action_checked(s2, "ch2_enter_banquet", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var banq_ok: bool = bool(s2._flags.get("ch2_banquet_started", false)) and s2._npc_runtime_overrides.has("cheng_wanjin_npc")
	s2._dialogue_ui.close_story_cg()

	r = _run_action_checked(s2, "show_cg_ch2_banquet", ch2_ran)
	ch2_errs.append_array(r["errors"])
	s2._dialogue_ui.close_story_cg()

	r = _run_action_checked(s2, "ch2_enter_search", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var search_ok: bool = bool(s2._flags.get("ch2_search_mode", false)) and s2._find_unit_by_id(s2._town_npcs, "chu_huaishan_npc") == null

	r = _run_action_checked(s2, "ch2_unlock_vault_backdoor", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var backdoor_ok: bool = s2._dynamic_triggers.has("ch2_vault_backdoor_entry")

	# Vault battle BEFORE lure: all 3 enemies present
	r = _run_action_checked(s2, "start_ch2_vault_battle", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var vault_full_ok: bool = bool(s2._in_battle) and s2._active_battle_enemies.size() == 3
	s2._exit_battle_clean("")

	# Lure sets ch2_vault_guard_a_lured -> start_ch2_vault_battle now removes vault_guard_a!
	r = _run_action_checked(s2, "ch2_vault_lure", ch2_ran)
	ch2_errs.append_array(r["errors"])
	r = _run_action_checked(s2, "start_ch2_vault_battle", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var vault_lured_ok: bool = bool(s2._in_battle) and s2._find_unit_by_id(s2._active_battle_enemies, "vault_guard_a") == null and s2._active_battle_enemies.size() == 2
	s2._exit_battle_clean("")

	r = _run_action_checked(s2, "start_ch2_vault_battle_shaken", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var vault_shaken_ok: bool = bool(s2._in_battle) and s2._find_unit_by_id(s2._active_battle_enemies, "vault_guard_a") == null
	s2._exit_battle_clean("")

	# Baicao resolve: exposed -> no antidote; deal -> gives antidote
	s2._flags["ch2_baicao_exposed"] = true
	r = _run_action_checked(s2, "ch2_baicao_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var baicao_exp_ok: bool = s2._items_db.count_item("clue_ch2_hanchan_antidote") == 0
	s2._flags.erase("ch2_baicao_exposed")
	r = _run_action_checked(s2, "ch2_baicao_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var baicao_deal_ok: bool = s2._items_db.count_item("clue_ch2_hanchan_antidote") == 1 and bool(s2._flags.get("has_hanchan_antidote", false))

	# Uncle resolve with recognized -> spawns garden trigger
	s2._flags["ch2_uncle_recognized"] = true
	r = _run_action_checked(s2, "ch2_uncle_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var uncle_ok: bool = s2._dynamic_triggers.has("ch2_uncle_garden_talk")

	r = _run_action_checked(s2, "ch2_give_cheng_pass", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var pass_ok: bool = s2._items_db.count_item("key_cheng_pass") == 1

	# Cheng resolve: extorted (+800 silver once_flag idempotent) & assassinated (dead + key + unlock cabinet)
	var sil0: int = int(s2._items_db.silver)
	s2._flags["ch2_cheng_extorted"] = true
	r = _run_action_checked(s2, "ch2_cheng_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	r = _run_action_checked(s2, "ch2_cheng_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var cheng_ext_ok: bool = int(s2._items_db.silver) == sil0 + 800
	s2._flags.erase("ch2_cheng_extorted")
	s2._flags["ch2_cheng_assassinated"] = true
	r = _run_action_checked(s2, "ch2_cheng_resolve", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var cheng_ass_ok: bool = (
		bool(s2._flags.get("npc_dead_cheng_wanjin", false))
		and s2._items_db.count_item("key_cheng_study") == 1
		and not _is_container_locked(s2, "ch2_cheng_study_cabinet")
	)

	# Remaining Ch2 encounters
	for enc_act in ["start_ch2_teahouse_battle", "start_ch2_banquet_battle", "start_ch2_study_battle", "start_ch2_ambush_battle_shaken"]:
		r = _run_action_checked(s2, enc_act, ch2_ran)
		ch2_errs.append_array(r["errors"])
		if bool(s2._in_battle):
			s2._exit_battle_clean("")

	# Bamboo ambush round 3 Baiya cameo
	r = _run_action_checked(s2, "start_ch2_ambush_battle", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var st2 := 0
	while bool(s2._in_battle) and int(s2._battle_round) < 3 and st2 < 40:
		s2._battle_busy = false
		s2._end_active_turn()
		st2 += 1
	var cap_u = s2._find_unit_by_id(s2._active_battle_enemies, "hanya_captain")
	var baiya_ch2_ok: bool = (
		int(s2._battle_round) == 3
		and bool(s2._dialogue_ui.is_open())
		and bool(s2._flags.get("ch2_baiya_intervened", false))
		and cap_u != null and not bool(cap_u.alive) and bool(cap_u.get_meta("scripted_removed", false))
	)
	s2._dialogue_ui.close_dialogue()
	s2._exit_battle_clean("")

	# Ch2 finish: with 1 chapter done -> fengling NOT unlocked; with ch3_complete also set -> fengling unlocked!
	r = _run_action_checked(s2, "ch2_finish", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var fin1_ok: bool = bool(s2._flags.get("ch2_complete", false)) and s2._world_map_ui.is_node_completed("huizhou_city") and not ("fengling_inn" in s2._world_map_ui.get_unlocked_nodes())
	s2._flags["ch3_complete"] = true
	r = _run_action_checked(s2, "ch2_finish", ch2_ran)
	ch2_errs.append_array(r["errors"])
	var fin2_ok: bool = ("fengling_inn" in s2._world_map_ui.get_unlocked_nodes()) and bool(s2._flags.get("ch5_fengling_unlocked", false))

	# Ch2 on_item_acquired (both ledgers share evidence_laundering +1 once) & on_npc_dead (bao_qi -> key_juyin_vault)
	s2._items_db.add_item("clue_ch2_cheng_master_ledger", 1, false)
	s2._items_db.add_item("clue_ch2_cheng_private_ledger", 1, false)
	s2._sync_quests_and_hud(true)
	var ch2_ev_cnt_ok: bool = int(s2._flags.get("evidence_laundering", 0)) == 1 and bool(s2._flags.get("has_ch2_ledger", false)) and bool(s2._flags.get("story_ningjing_revealed", false))
	s2.apply_data_remove_npc("bao_qi_npc", true)
	s2._sync_quests_and_hud(true)
	var ch2_dead_ok: bool = s2._items_db.count_item("key_juyin_vault") == 1

	var ch2_all_covered: bool = ch2_ran.size() == ch2_defs.size()
	var d1_ok: bool = (
		ch2_all_covered and ch2_errs.is_empty() and s2._unknown_action_warnings.is_empty()
		and cg_arr_ok and inv_ok and banq_ok and search_ok and backdoor_ok
		and vault_full_ok and vault_lured_ok and vault_shaken_ok
		and baicao_exp_ok and baicao_deal_ok and uncle_ok and pass_ok
		and cheng_ext_ok and cheng_ass_ok and baiya_ch2_ok
		and fin1_ok and fin2_ok and ch2_ev_cnt_ok and ch2_dead_ok
	)
	_record("D1_ch2_dryrun_all_19_actions_and_hooks", d1_ok, "ran=%d/%d errs=%s vault_lured=%s baiya=%s ev_cnt=%s dead=%s" % [
		ch2_ran.size(), ch2_defs.size(), str(ch2_errs), str(vault_lured_ok), str(baiya_ch2_ok), str(ch2_ev_cnt_ok), str(ch2_dead_ok)
	])
	s2.queue_free()
	await process_frame

	# ── D2: Chapter 3 dry-run — execute ALL 21 action_defs + 3 new Ch3 engine fields + hooks ──
	var s3 = await _spawn_scene()
	_mount_chapter_dryrun(s3, ch3, -6.0)
	var ch3_defs: Dictionary = ch3.get("action_defs", {}) as Dictionary
	var ch3_ran: Dictionary = {}
	var ch3_errs: Array[String] = []

	r = _run_action_checked(s3, "show_cg_ch3_gate", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_gate_cg_ok: bool = bool(s3._flags.get("ch3_arrived", false))
	s3._dialogue_ui.close_story_cg()

	# Test encounter_victory_actions: start_ch3_gate_duel -> win -> auto-runs ch3_enter_gate!
	r = _run_action_checked(s3, "start_ch3_gate_duel", ch3_ran)
	ch3_errs.append_array(r["errors"])
	for eg in s3._active_battle_enemies:
		eg.alive = false
		eg.hp = 0
	s3._check_battle_end()
	ch3_ran["ch3_enter_gate"] = true
	var c3_vic_act_ok: bool = bool(s3._flags.get("ch3_entered", false))

	r = _run_action_checked(s3, "ch3_enter_night", ch3_ran)
	ch3_errs.append_array(r["errors"])

	s3._flags["ch3_autopsy_vein"] = true
	s3._flags["ch3_autopsy_ink"] = true
	r = _run_action_checked(s3, "ch3_autopsy_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_aut_ok: bool = s3._items_db.count_item("clue_ch3_linmo_autopsy") == 1 and s3._items_db.count_item("clue_ch3_pine_ink") == 1 and bool(s3._flags.get("has_ch3_autopsy", false))

	s3._flags["ch3_reported_truth"] = true
	r = _run_action_checked(s3, "ch3_report_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_rep_ok: bool = s3._dynamic_triggers.has("ch3_xie_private_deal")

	# Test encounter_victory_dialogue on hansong_fight -> opens ch3_after_hansong
	r = _run_action_checked(s3, "start_ch3_hansong_fight", ch3_ran)
	ch3_errs.append_array(r["errors"])
	for eh in s3._active_battle_enemies:
		eh.alive = false
		eh.hp = 0
	s3._check_battle_end()
	var c3_han_dlg_ok: bool = bool(s3._dialogue_ui.is_open())
	s3._dialogue_ui.close_dialogue()

	s3._flags["ch3_hansong_spared"] = true
	r = _run_action_checked(s3, "ch3_hansong_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	# P1-B: sparing Han Song after victory_dialogue must NOT mark npc_dead_han_song true!
	var c3_han_res_ok: bool = (
		bool(s3._flags.get("ch3_hansong_out", false))
		and s3._items_db.count_item("clue_ch3_hansong_confession") == 1
		and not bool(s3._flags.get("npc_dead_han_song", false))
	)

	r = _run_action_checked(s3, "ch3_grave_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_grave_ok: bool = bool(s3._flags.get("story_duanmai_is_key", false)) and s3._dynamic_triggers.has("ch3_bamboo_night") and s3._items_db.count_item("clue_duanmai_vol2_copy") == 1

	r = _run_action_checked(s3, "ch3_steal_vol2", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_steal_ok: bool = not _is_container_locked(s3, "ch3_xie_study_cabinet") and s3._items_db.count_item("clue_duanmai_vol2") == 1 and bool(s3._flags.get("story_ningjing_revealed", false))

	s3._flags["ch3_xie_deal"] = true
	r = _run_action_checked(s3, "ch3_deal_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_deal_ok: bool = s3._find_unit_by_id(s3._town_npcs, "yanwutai_stele") == null

	r = _run_action_checked(s3, "ch3_wen_ally", ch3_ran)
	ch3_errs.append_array(r["errors"])

	# Yanwutai normal & shaken (with ch3_hansong_out == true -> han_song removed!)
	r = _run_action_checked(s3, "start_ch3_yanwutai", ch3_ran)
	ch3_errs.append_array(r["errors"])
	s3._dialogue_ui.close_story_cg()
	var c3_yw_no_han: bool = bool(s3._in_battle) and s3._find_unit_by_id(s3._active_battle_enemies, "han_song") == null
	s3._exit_battle_clean("")

	r = _run_action_checked(s3, "start_ch3_yanwutai_shaken", ch3_ran)
	ch3_errs.append_array(r["errors"])
	s3._dialogue_ui.close_story_cg()
	var c3_yws_ok: bool = bool(s3._in_battle) and s3._find_unit_by_id(s3._active_battle_enemies, "han_song") == null and s3._find_unit_by_id(s3._active_battle_enemies, "qingya_inner_disciple_b") == null
	for ey in s3._active_battle_enemies:
		ey.alive = false
		ey.hp = 0
	s3._check_battle_end()
	var c3_yw_vic_dlg_ok: bool = bool(s3._dialogue_ui.is_open())
	s3._dialogue_ui.close_dialogue()

	s3._flags["ch3_xie_crippled"] = true
	r = _run_action_checked(s3, "ch3_duel_resolve", ch3_ran)
	ch3_errs.append_array(r["errors"])
	# P1-B: crippling Xie Guzhou after victory_dialogue must NOT mark npc_dead_xie_guzhou true!
	var c3_duel_res_ok: bool = (
		bool(s3._flags.get("ch3_luqing_candidate", false))
		and s3._items_db.count_item("key_xie_study") == 1
		and not bool(s3._flags.get("npc_dead_xie_guzhou", false))
	)

	# Baiya duel round 3 -> end_encounter: true!
	r = _run_action_checked(s3, "start_ch3_baiya_duel", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var st3 := 0
	while bool(s3._in_battle) and int(s3._battle_round) < 3 and st3 < 40:
		s3._battle_busy = false
		s3._end_active_turn()
		st3 += 1
	var c3_baiya_end_ok: bool = (
		not bool(s3._in_battle)
		and bool(s3._dialogue_ui.is_open())
		and bool(s3._flags.get("ch3_baiya_seen", false))
		and not bool(s3._flags.get("enc_win_ch3_baiya_duel", false))
		and not bool(s3._flags.get("npc_dead_baiya", false))
	)
	s3._dialogue_ui.close_dialogue()

	r = _run_action_checked(s3, "ch3_after_baiya", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_after_baiya_ok: bool = s3._dynamic_triggers.has("ch3_epilogue")

	s3._flags["ch2_complete"] = true
	r = _run_action_checked(s3, "ch3_finish", ch3_ran)
	ch3_errs.append_array(r["errors"])
	var c3_fin_ok: bool = bool(s3._flags.get("ch3_complete", false)) and s3._world_map_ui.is_node_completed("duanjian_manor") and ("fengling_inn" in s3._world_map_ui.get_unlocked_nodes())

	# Test Ch3 on_npc_dead hook for wen_boyan
	s3.apply_data_remove_npc("wen_boyan_npc", true)
	s3._sync_quests_and_hud(true)
	var c3_dead_ok: bool = bool(s3._flags.get("ch3_wen_dead", false))

	var ch3_all_covered: bool = ch3_ran.size() == ch3_defs.size()
	var d2_ok: bool = (
		ch3_all_covered and ch3_errs.is_empty() and s3._unknown_action_warnings.is_empty()
		and c3_gate_cg_ok and c3_vic_act_ok and c3_aut_ok and c3_rep_ok
		and c3_han_dlg_ok and c3_han_res_ok and c3_grave_ok and c3_steal_ok
		and c3_deal_ok and c3_yw_no_han and c3_yws_ok and c3_yw_vic_dlg_ok
		and c3_duel_res_ok and c3_baiya_end_ok and c3_after_baiya_ok and c3_fin_ok and c3_dead_ok
	)
	_record("D2_ch3_dryrun_all_18_actions_and_ch3_fields", d2_ok, "ran=%d/%d errs=%s vic_act=%s vic_dlg=%s baiya_end=%s fin=%s" % [
		ch3_ran.size(), ch3_defs.size(), str(ch3_errs), str(c3_vic_act_ok), str(c3_yw_vic_dlg_ok), str(c3_baiya_end_ok), str(c3_fin_ok)
	])
	s3.queue_free()
	await process_frame

	# ── D3: Ch2 + Ch3 JSON font glyph check (0 missing glyphs) ──
	var font_res := load(FONT_MEDIUM_PATH) as Font
	var all_strs: Array[String] = []
	_collect_strings(ch2, all_strs)
	_collect_strings(ch3, all_strs)
	var seen: Dictionary = {}
	var missing := 0
	for cs in all_strs:
		for i in range(cs.length()):
			var ch_s := cs.substr(i, 1)
			var code := cs.unicode_at(i)
			if code <= 32 or seen.has(ch_s):
				continue
			seen[ch_s] = true
			if font_res != null and not font_res.has_char(code):
				missing += 1
	_record("D3_ch2_ch3_font_0_missing_glyphs", missing == 0, "chars=%d missing=%d" % [seen.size(), missing])

	await process_frame
	_cleanup_temp_saves()
	print("CH2_CH3_DRYRUN_SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
