extends SceneTree

## 《青溪寒刃》收口轮阶段 1 + 审查修复专项无头回归测试套件（T1..T11）
## 覆盖：
##   T1: 第二章/第三章 action_defs 语法校验 + 确认两章未接入实机 + P2-2 硬编码重名拦截
##   T2: 数据化动作 + P1-2 autosave 正常写盘与 _capture_mode=true 跳过断言
##   T3: 数据化动作（遭遇战 normal vs shaken 对比 + remove_enemies、招募、CG、大地图跳转）
##   T4: 对话引擎扩展 requires_flag_2 双标记门禁
##   T5: 对话引擎扩展 party_active_<id> 仅出战小队有效（替补不算）
##   T6: 战斗第 N 回合脚本插入对话 + remove_enemies（不算玩家击杀）+ 关对话恢复战斗
##   T7: 任务栏 Bug 修复验证（追踪序章主线与未完成序章支线均切 mq_ch1_yanyu_plot）
##   T8: 序章 3 处正史补丁 + 15 处审查对白修订 + 全量字库 0 缺字检查
##   T9: 大地图 8 节点与标题「沧州九渡 江湖舆图」校验
##   T10: P1-1 数据化状态进存档（大地图解锁/完成、spawn_trigger、move_npc、remove_npc、unlock_container）读档恢复 + 旧档回滚
##   T11: P1-3 on_item_acquired / on_npc_dead / inc_counter + 第三章三字段（encounter_victory_dialogue / encounter_victory_actions / end_encounter）+ P2-1/P2-3

const MAIN_SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"
const PROLOGUE_DATA_PATH := "res://data/crpg_m0_prototype.json"
const CH1_DATA_PATH := "res://data/crpg_ch1_yanyu.json"
const CH2_DATA_PATH := "res://data/crpg_ch2_huizhou.json"
const CH3_DATA_PATH := "res://data/crpg_ch3_duanjian.json"
const WORLD_MAP_DATA_PATH := "res://data/world_map_nodes.json"
const FONT_MEDIUM_PATH := "res://assets/fonts/LXGWWenKaiGB-Medium.ttf"
const WuxiaActionRunnerScript = preload("res://scripts/crpg/wuxia_action_runner.gd")
const WuxiaSaveSystemScript = preload("res://scripts/crpg/wuxia_save_system.gd")
const TEMP_SAVE_DIR := "user://test_stage1_polish_saves/"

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
	call_deferred("_run_all_tests")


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


func _find_button_by_text(node: Node, needle: String) -> Button:
	if node == null:
		return null
	if node is Button and String((node as Button).text).find(needle) >= 0:
		return node as Button
	for ch in node.get_children():
		var found := _find_button_by_text(ch, needle)
		if found != null:
			return found
	return null


func _spawn_fresh_scene():
	var ps := load(MAIN_SCENE_PATH) as PackedScene
	var s = ps.instantiate()
	# Note (P1-2): _ready() recomputes _capture_mode from CLI args (false here), so autosave writes cleanly to TEMP_SAVE_DIR.
	s._save_base_dir = TEMP_SAVE_DIR
	root.add_child(s)
	await process_frame
	await process_frame
	return s


func _collect_strings(v: Variant, out: Array[String]) -> void:
	if v is String:
		out.append(v as String)
	elif v is Array:
		for it in (v as Array):
			_collect_strings(it, out)
	elif v is Dictionary:
		for k in (v as Dictionary).keys():
			_collect_strings((v as Dictionary)[k], out)


func _run_all_tests() -> void:
	_cleanup_temp_saves()
	var s = await _spawn_fresh_scene()

	# ── T1: Ch2 (19) & Ch3 (21) action_defs validation + isolated from live game + P2-2 collision guard ──
	var ch2_json := _load_json(CH2_DATA_PATH)
	var ch3_json := _load_json(CH3_DATA_PATH)
	var ch2_defs: Dictionary = ch2_json.get("action_defs", {}) as Dictionary
	var ch3_defs: Dictionary = ch3_json.get("action_defs", {}) as Dictionary
	var val_res: Dictionary = WuxiaActionRunnerScript.validate_action_defs(ch2_defs)
	var val3_res: Dictionary = WuxiaActionRunnerScript.validate_action_defs(ch3_defs)
	var col_res: Dictionary = WuxiaActionRunnerScript.validate_action_defs({"start_battle": [{"op": "set_flag", "flag": "bad"}]})
	var ch2_not_loaded: bool = not (s._data.get("dialogues", {}) as Dictionary).has("ch2_wang_yuanwai_talk")
	var ch3_not_loaded: bool = not (s._data.get("dialogues", {}) as Dictionary).has("ch3_gate_talk")
	var ch2_ev_ok: bool = (ch2_json.get("encounter_round_events", {}) as Dictionary).has("ch2_bamboo_ambush")
	var ch3_ev_ok: bool = (ch3_json.get("encounter_round_events", {}) as Dictionary).has("ch3_baiya_duel")
	var t1_ok: bool = (
		bool(val_res.get("ok", false))
		and int(val_res.get("action_count", 0)) >= 19
		and bool(val3_res.get("ok", false))
		and int(val3_res.get("action_count", 0)) >= 18
		and (not bool(col_res.get("ok", true)))
		and ch2_not_loaded
		and ch3_not_loaded
		and ch2_ev_ok
		and ch3_ev_ok
	)
	_record("T1_ch2_ch3_action_defs_and_isolated", t1_ok, "ch2=%d/%d ch3=%d/%d collision_blocked=%s isolated=%s/%s" % [
		int(val_res.get("action_count", 0)), int(val_res.get("step_count", 0)),
		int(val3_res.get("action_count", 0)), int(val3_res.get("step_count", 0)),
		str(not bool(col_res.get("ok", true))), str(ch2_not_loaded), str(ch3_not_loaded)
	])

	# ── T2: Data-driven action ops (flag/item/silver/npc/trigger/map/autosave/guards) ──
	var silver_before := int(s._items_db.silver)
	var herb_before := int(s._items_db.count_item("clue_sleep_herb"))
	s.register_action_defs({
		"test_ops_bundle": [
			{"op": "set_flag", "flag": "t_flag_a"},
			{"op": "set_flag", "flag": "t_flag_b"},
			{"op": "clear_flag", "flag": "t_flag_b"},
			{"op": "add_item", "item_id": "clue_sleep_herb", "qty": 1, "unique": true},
			{"op": "add_silver", "amount": 150, "once_flag": "t_silver_once"},
			{"op": "add_silver", "amount": 999, "once_flag": "t_silver_once"},
			{"op": "move_npc", "npc_id": "boatman_wu", "pos": [-10.0, 0.14, 16.0], "facing_deg": 45.0},
			{"op": "spawn_trigger", "id": "t_dyn_trig", "dialogue_id": "boatman_wu_talk", "hint": "[E] 动态测试触发点", "pos": [-12.0, 0.15, 2.0]},
			{"op": "unlock_map_node", "node_id": "huizhou_city"},
			{"op": "complete_map_node", "node_id": "qingxi_town"},
			{"op": "autosave", "reason": "数据化动作测试"},
		],
		"test_ops_cleanup": [
			{"op": "remove_item", "item_id": "clue_sleep_herb", "qty": 1, "if_flag": "t_flag_a"},
			{"op": "remove_silver", "amount": 50, "if_not_flag": "t_flag_b"},
			{"op": "remove_npc", "npc_id": "street_waiter", "mark_dead": false},
		],
	})
	s._on_dialogue_action("test_ops_bundle", "")
	var after_add_herb := int(s._items_db.count_item("clue_sleep_herb"))
	var after_add_silver := int(s._items_db.silver)
	var boatman_u = s._find_unit_by_id(s._town_npcs, "boatman_wu")
	var npc_moved_ok: bool = (boatman_u != null) and boatman_u.position.distance_to(Vector3(-10.0, 0.14, 16.0)) < 0.05
	var trig_ok: bool = s._dynamic_triggers.has("t_dyn_trig")
	var map_ops_ok: bool = ("huizhou_city" in s._world_map_ui.get_unlocked_nodes()) and s._world_map_ui.is_node_completed("qingxi_town")
	var save_ok: bool = FileAccess.file_exists(WuxiaSaveSystemScript.get_slot_path("autosave", TEMP_SAVE_DIR))
	# P1-2: explicitly verify capture_mode skips autosave cleanly
	s._capture_mode = true
	var skip_res: Dictionary = s.trigger_autosave("捕获模式应跳过")
	s._capture_mode = false
	var skip_ok: bool = bool(skip_res.get("skipped", false)) and not bool(skip_res.get("ok", false))
	s._on_dialogue_action("test_ops_cleanup", "")
	var after_rem_herb := int(s._items_db.count_item("clue_sleep_herb"))
	var after_rem_silver := int(s._items_db.silver)
	var waiter_removed_ok: bool = (s._find_unit_by_id(s._town_npcs, "street_waiter") == null) and bool(s._flags.get("npc_removed_street_waiter", false))
	var t2_ok: bool = (
		bool(s._flags.get("t_flag_a", false))
		and not bool(s._flags.get("t_flag_b", false))
		and after_add_herb == maxi(1, herb_before)
		and after_rem_herb == 0
		and after_add_silver == silver_before + 150
		and after_rem_silver == silver_before + 100
		and npc_moved_ok
		and trig_ok
		and map_ops_ok
		and save_ok
		and skip_ok
		and waiter_removed_ok
	)
	_record("T2_data_action_core_ops", t2_ok, "silver=%d->%d->%d npc_mv=%s trig=%s map=%s save=%s cap_skip=%s rem=%s" % [
		silver_before, after_add_silver, after_rem_silver, str(npc_moved_ok), str(trig_ok), str(map_ops_ok), str(save_ok), str(skip_ok), str(waiter_removed_ok)
	])

	# ── T3: Data-driven encounter (normal vs shaken diff + remove_enemies), recruit_companion, show_cg, world_travel ──
	s.register_action_defs({
		"test_recruit_hua": [{"op": "recruit_companion", "companion_id": "huasanye", "cost_silver": 0}],
		"test_show_cg": [{"op": "show_cg", "cg_key": "opening"}],
		"test_travel_yanyu": [{"op": "world_travel", "node_id": "yanyu_boat", "node_name": "烟雨画舫渡", "advance_dusk": false}],
		"test_enc_normal": [{"op": "start_encounter", "encounter_id": "cellar", "mode": "normal", "remove_enemies": ["cellar_crossbow"]}],
		"test_enc_remove": [{"op": "start_encounter", "encounter_id": "cellar", "mode": "shaken", "remove_enemies": ["cellar_crossbow"]}],
	})
	s._on_dialogue_action("test_recruit_hua", "")
	var rec_ok: bool = s._find_unit_by_id(s._party, "huasanye") != null
	s._on_dialogue_action("test_show_cg", "")
	var cg_ok: bool = bool(s._dialogue_ui._cg_active)
	s._dialogue_ui.close_story_cg()
	s._on_dialogue_action("test_travel_yanyu", "")
	var travel_ok: bool = String(s._active_world_node) == "yanyu_boat" and float(s._party[0].position.x) >= 115.0
	# P2-6: Compare normal vs shaken on the SAME encounter (cellar)
	s._on_dialogue_action("test_enc_normal", "")
	var normal_poise_sum := 0
	for ebn in s._active_battle_enemies:
		normal_poise_sum += int(ebn.poise)
	s._exit_battle_clean("")
	s._on_dialogue_action("test_enc_remove", "")
	var enc_started_ok: bool = bool(s._in_battle) and String(s._active_encounter_id) == "cellar"
	var rem_enemy_ok: bool = s._find_unit_by_id(s._active_battle_enemies, "cellar_crossbow") == null and s._active_battle_enemies.size() == 2
	var shaken_poise_sum := 0
	for eb in s._active_battle_enemies:
		shaken_poise_sum += int(eb.poise)
	var shaken_ok: bool = shaken_poise_sum < normal_poise_sum
	s._exit_battle_clean("")
	var t3_ok: bool = rec_ok and cg_ok and travel_ok and enc_started_ok and rem_enemy_ok and shaken_ok
	_record("T3_data_action_encounter_recruit_cg_travel", t3_ok, "rec=%s cg=%s travel=%s enc=%s rem=%s poise_norm=%d>shaken=%d" % [
		str(rec_ok), str(cg_ok), str(travel_ok), str(enc_started_ok), str(rem_enemy_ok), normal_poise_sum, shaken_poise_sum
	])

	# ── T4: Dialogue requires_flag_2 ──
	(s._data["dialogues"] as Dictionary)["t_dual_flag_dlg"] = {
		"speaker": "测试门房",
		"portrait_id": "shenjuan",
		"body": "双标记测试。",
		"options": [
			{"text": "双标记选项", "skill": "", "threshold": 0, "requires_flag": "tf_one", "requires_flag_2": "tf_two", "result_text": "通过", "action": "close"},
			{"text": "离开", "skill": "", "threshold": 0, "result_text": "走", "action": "close"},
		]
	}
	s._flags["tf_one"] = true
	s._flags.erase("tf_two")
	s._open_crpg_dialogue("t_dual_flag_dlg")
	var hidden_when_one := _find_button_by_text(s._dialogue_ui._options_box, "双标记选项") == null
	s._dialogue_ui.close_dialogue()
	s._flags["tf_two"] = true
	s._open_crpg_dialogue("t_dual_flag_dlg")
	var shown_when_both := _find_button_by_text(s._dialogue_ui._options_box, "双标记选项") != null
	s._dialogue_ui.close_dialogue()
	_record("T4_dialogue_requires_flag_2", hidden_when_one and shown_when_both, "hidden_1=%s shown_2=%s" % [str(hidden_when_one), str(shown_when_both)])

	# ── T5: party_active_<id> flag (active only; reserve does NOT count) ──
	s._sync_quests_and_hud(true)
	var sub_active_1: bool = bool(s._flags.get("party_active_subanxia", false))
	s.move_companion_to_reserve("subanxia")
	var sub_active_2: bool = bool(s._flags.get("party_active_subanxia", false))
	s.move_companion_to_active("subanxia")
	var sub_active_3: bool = bool(s._flags.get("party_active_subanxia", false))
	var t5_ok: bool = sub_active_1 and (not sub_active_2) and sub_active_3
	_record("T5_party_active_flag_excludes_reserve", t5_ok, "active=%s reserve=%s rejoined=%s" % [str(sub_active_1), str(sub_active_2), str(sub_active_3)])

	# ── T6: Mid-battle round N scripted dialogue + non-player-kill enemy removal ──
	(s._data["dialogues"] as Dictionary)["t_mid_battle_cameo"] = {
		"speaker": "竹梢白影",
		"portrait_id": "",
		"body": "第三回合白影落刀。",
		"options": [
			{"text": "继续战斗", "skill": "", "threshold": 0, "result_text": "白影离去。", "flag": "t_cameo_done", "action": "close"},
		]
	}
	s.register_battle_round_event("inn_2f", {
		"round": 3,
		"once_key": "t_inn_r3_cameo",
		"dialogue_id": "t_mid_battle_cameo",
		"remove_enemies": ["inn2f_bodyguard"],
		"count_as_player_kill": false,
		"set_flags": ["t_r3_fired"],
	})
	s.start_named_encounter("inn_2f", "normal")
	var safety_steps := 0
	while bool(s._in_battle) and int(s._battle_round) < 3 and safety_steps < 40:
		s._battle_busy = false
		s._end_active_turn()
		safety_steps += 1
	var r3_reached: bool = int(s._battle_round) == 3
	var r3_dlg_open: bool = bool(s._dialogue_ui.is_open())
	var r3_flag_set: bool = bool(s._flags.get("t_r3_fired", false))
	var bg_u = s._find_unit_by_id(s._active_battle_enemies, "inn2f_bodyguard")
	var bg_removed_clean: bool = (bg_u != null) and (not bool(bg_u.alive)) and bool(bg_u.get_meta("scripted_removed", false)) and (not bool(s._flags.get("npc_dead_inn2f_bodyguard", false)))
	# Close dialogue and verify battle resumes cleanly
	s._dialogue_ui.close_dialogue()
	var battle_still_live: bool = bool(s._in_battle) and (not bool(s._pending_battle_turn_after_dialogue))
	s._exit_battle_clean("")
	var t6_ok: bool = r3_reached and r3_dlg_open and r3_flag_set and bg_removed_clean and battle_still_live
	_record("T6_battle_round_scripted_dialogue", t6_ok, "r3=%s dlg=%s flag=%s removed=%s resumed=%s" % [
		str(r3_reached), str(r3_dlg_open), str(r3_flag_set), str(bg_removed_clean), str(battle_still_live)
	])

	# ── T7: Quest plaque auto-switch to Chapter 1 on arrival (both prologue main & uncompleted side) ──
	var s2 = await _spawn_fresh_scene()
	var start_q := String(s2._quest_log.tracked_quest_id)
	s2._on_world_map_travel("yanyu_boat", "烟雨画舫渡", false)
	var after_q := String(s2._quest_log.tracked_quest_id)
	# P2-4: also verify manually tracked uncompleted prologue side quest switches to Ch1 main
	var s2_side = await _spawn_fresh_scene()
	s2_side._quest_log.set_tracked_quest("sq_salt_cellar")
	var start_side_q := String(s2_side._quest_log.tracked_quest_id)
	s2_side._on_world_map_travel("yanyu_boat", "烟雨画舫渡", false)
	var after_side_q := String(s2_side._quest_log.tracked_quest_id)
	s2_side.queue_free()
	var t7_ok: bool = (start_q == "mq_qingxi_corpse") and (after_q == "mq_ch1_yanyu_plot") and (start_side_q == "sq_salt_cellar") and (after_side_q == "mq_ch1_yanyu_plot")
	_record("T7_quest_bar_auto_switch_ch1", t7_ok, "main=%s->%s side=%s->%s" % [start_q, after_q, start_side_q, after_side_q])

	# ── T8: Prologue 3 patches + dialogue cleanup + 0 missing glyphs ──
	var pro_d := _load_json(PROLOGUE_DATA_PATH)
	var ch1_d := _load_json(CH1_DATA_PATH)
	var patch_title_ok: bool = String(pro_d.get("case_title", "")) == "序章 · 青溪夜尸与盐引交易"
	var cellar_txt := String((((pro_d.get("dialogues", {}) as Dictionary).get("cellar_chest_inspect", {}) as Dictionary).get("options", [{}]) as Array)[0].get("result_text", ""))
	var patch_cellar_ok: bool = (cellar_txt.find("东南藩王私军") < 0) and (cellar_txt.find("东南") >= 0)
	var corpse_txt := String((((pro_d.get("dialogues", {}) as Dictionary).get("corpse_case", {}) as Dictionary).get("options", [{}]) as Array)[0].get("result_text", ""))
	var patch_corpse_ok: bool = (corpse_txt.find("沈记") >= 0) and (corpse_txt.find("苏半夏顺手翻开") < 0)
	var qian_txt := String((((pro_d.get("dialogues", {}) as Dictionary).get("qian_suanpan_talk", {}) as Dictionary).get("options", [{}]) as Array)[0].get("result_text", ""))
	var patch_qian_ok: bool = (qian_txt.find("人是我毒的，可药是他们给的——") >= 0) and (qian_txt.find("原来桥下那具尸首真是你们灭的口") < 0)
	var hubx_opt := String((((ch1_d.get("dialogues", {}) as Dictionary).get("hu_banxian_talk", {}) as Dictionary).get("options", [{}]) as Array)[0].get("text", ""))
	var liu_txt := String((((ch1_d.get("dialogues", {}) as Dictionary).get("liu_ruyan_talk", {}) as Dictionary).get("options", [{}, {}]) as Array)[1].get("result_text", ""))
	var altar_txt := String((((ch1_d.get("dialogues", {}) as Dictionary).get("ch1_solo_boat_altar", {}) as Dictionary).get("options", [{}]) as Array)[0].get("result_text", ""))
	var review15_ok: bool = (
		patch_qian_ok
		and (hubx_opt.find("百两封口银") < 0)
		and (liu_txt.find("解锁殷九娘直招") < 0)
		and (altar_txt.find("人都死了，账还在") >= 0)
		and (altar_txt.find("请开启北侧绣阁密匣") < 0)
	)
	var all_dlg_strs: Array[String] = []
	_collect_strings(pro_d.get("dialogues", {}), all_dlg_strs)
	_collect_strings(ch1_d.get("dialogues", {}), all_dlg_strs)
	var bad_sys := 0
	var bad_tag_excl := 0
	var re_tag := RegEx.new()
	re_tag.compile("【[^】]*】")
	for ds in all_dlg_strs:
		if ds.find("按 Alt") >= 0 or ds.find("无需推门切图") >= 0 or ds.find("按 P") >= 0 or ds.find("按 [C]") >= 0:
			bad_sys += 1
		for m in re_tag.search_all(ds):
			var seg := m.get_string()
			if seg.find("！") >= 0 or seg.find("!") >= 0 or seg.find("彻底") >= 0 or seg.find("100%") >= 0 or seg.find("暴涨") >= 0:
				bad_tag_excl += 1
	var font_res := load(FONT_MEDIUM_PATH) as Font
	var missing_glyphs := 0
	var check_strs: Array[String] = []
	_collect_strings(pro_d, check_strs)
	_collect_strings(ch1_d, check_strs)
	_collect_strings(_load_json(WORLD_MAP_DATA_PATH), check_strs)
	var seen_chars: Dictionary = {}
	for cs in check_strs:
		for i in range(cs.length()):
			var ch_s := cs.substr(i, 1)
			var code := cs.unicode_at(i)
			if code <= 32 or seen_chars.has(ch_s):
				continue
			seen_chars[ch_s] = true
			if font_res != null and not font_res.has_char(code):
				missing_glyphs += 1
	var t8_ok: bool = patch_title_ok and patch_cellar_ok and patch_corpse_ok and review15_ok and bad_sys == 0 and bad_tag_excl == 0 and missing_glyphs == 0
	_record("T8_prologue_patches_dialogue_cleanup_fonts", t8_ok, "title=%s cellar=%s corpse=%s review15=%s bad_sys=%d bad_tag=%d missing_glyphs=%d chars=%d" % [
		str(patch_title_ok), str(patch_cellar_ok), str(patch_corpse_ok), str(review15_ok), bad_sys, bad_tag_excl, missing_glyphs, seen_chars.size()
	])

	# ── T9: World Map 8 Nodes ──
	var wm_d := _load_json(WORLD_MAP_DATA_PATH)
	var wm_nodes: Array = wm_d.get("nodes", []) as Array
	var expected_names := [
		"青溪渡", "烟雨画舫渡", "徽州古城 · 聚银商坊", "翠微竹海 · 断剑庄",
		"金陵暗坊 · 提刑司大狱", "风陵驿 · 黄沙客栈", "雪岭 · 寒鸦谷", "沧州水陆总舵",
	]
	var got_names: Array[String] = []
	for wn in wm_nodes:
		if wn is Dictionary:
			got_names.append(String((wn as Dictionary).get("name", "")))
	var names_match := (got_names == expected_names)
	var title_ok := String(wm_d.get("title", "")) == "沧州九渡 江湖舆图"
	var ui_count_ok: bool = (int(s2._world_map_ui._nodes_by_id.size()) == 8)
	var t9_ok: bool = names_match and title_ok and ui_count_ok
	_record("T9_world_map_8_nodes", t9_ok, "count=%d title_ok=%s names_ok=%s" % [wm_nodes.size(), str(title_ok), str(names_match)])

	# ── T10: P1-1 Data-driven state persists across Save -> Fresh Scene Load + Rollback ──
	var s_sav = await _spawn_fresh_scene()
	# Save a pristine baseline slot_1 first for rollback verification
	var base_save_r: Dictionary = s_sav.save_game_slot("slot_1", TEMP_SAVE_DIR)
	s_sav.register_action_defs({
		"p11_mutate_all": [
			{"op": "unlock_map_node", "node_id": "huizhou_city"},
			{"op": "unlock_map_node", "node_id": "fengling_inn"},
			{"op": "complete_map_node", "node_id": "huizhou_city"},
			{"op": "spawn_trigger", "id": "p11_garden_trig", "dialogue_id": "boatman_wu_talk", "hint": "[E] 假山密谈", "pos": [-11.5, 0.15, 3.2]},
			{"op": "move_npc", "npc_id": "boatman_wu", "pos": [-9.5, 0.14, 15.2], "facing_deg": 60.0},
			{"op": "remove_npc", "npc_id": "street_waiter", "mark_dead": false},
			{"op": "remove_npc", "npc_id": "apothecary_chen", "mark_dead": true},
			{"op": "unlock_container", "container_id": "cnt_bridge_salt_chest"},
		]
	})
	s_sav._on_dialogue_action("p11_mutate_all", "")
	var mut_save_r: Dictionary = s_sav.save_game_slot("slot_2", TEMP_SAVE_DIR)
	var s_load = await _spawn_fresh_scene()
	var load_r: Dictionary = s_load.load_game_slot("slot_2", TEMP_SAVE_DIR)
	var p11_map_ok: bool = (
		("huizhou_city" in s_load._world_map_ui.get_unlocked_nodes())
		and ("fengling_inn" in s_load._world_map_ui.get_unlocked_nodes())
		and s_load._world_map_ui.is_node_completed("huizhou_city")
	)
	var p11_trig_ok: bool = s_load._dynamic_triggers.has("p11_garden_trig")
	var p11_poi_ok := false
	for pv in s_load._pois:
		if String((pv as Dictionary).get("id", "")) == "p11_garden_trig":
			p11_poi_ok = ((pv as Dictionary).get("pos", Vector3.ZERO) as Vector3).distance_to(Vector3(-11.5, 0.15, 3.2)) < 0.05
			break
	var bm_re = s_load._find_unit_by_id(s_load._town_npcs, "boatman_wu")
	var p11_move_ok: bool = (bm_re != null) and bm_re.position.distance_to(Vector3(-9.5, 0.14, 15.2)) < 0.05
	var p11_move_poi_ok := false
	for pv_m in s_load._pois:
		if String((pv_m as Dictionary).get("dialogue_id", "")) == "boatman_wu_talk":
			p11_move_poi_ok = ((pv_m as Dictionary).get("pos", Vector3.ZERO) as Vector3).distance_to(Vector3(-9.5, 0.14, 15.2)) < 0.05
			break
	var p11_rem_ok: bool = (
		s_load._find_unit_by_id(s_load._town_npcs, "street_waiter") == null
		and s_load._find_unit_by_id(s_load._town_npcs, "apothecary_chen") == null
		and bool(s_load._flags.get("npc_removed_street_waiter", false))
		and bool(s_load._flags.get("npc_dead_apothecary_chen", false))
		and s_load._is_dialogue_blocked_by_dead_npc("street_waiter_talk")
		and s_load._is_dialogue_blocked_by_dead_npc("apothecary_chen_talk")
	)
	var p11_cnt_ok := false
	for cv in s_load._stealth_sys.containers:
		if cv is Dictionary and String((cv as Dictionary).get("id", "")) == "cnt_bridge_salt_chest":
			p11_cnt_ok = not bool((cv as Dictionary).get("locked", true))
			break
	# Rollback check: load pristine slot_1 on same scene instance (verifies static POI unblocks & position reverts!)
	var rb_r: Dictionary = s_load.load_game_slot("slot_1", TEMP_SAVE_DIR)
	var p11_rb_poi_ok := false
	for pv_rb in s_load._pois:
		if String((pv_rb as Dictionary).get("dialogue_id", "")) == "boatman_wu_talk":
			p11_rb_poi_ok = ((pv_rb as Dictionary).get("pos", Vector3.ZERO) as Vector3).distance_to(Vector3(-9.5, 0.14, 15.2)) > 0.5
			break
	var p11_rb_ok: bool = (
		bool(rb_r.get("ok", false))
		and not ("fengling_inn" in s_load._world_map_ui.get_unlocked_nodes())
		and not s_load._world_map_ui.is_node_completed("huizhou_city")
		and not s_load._dynamic_triggers.has("p11_garden_trig")
		and s_load._find_unit_by_id(s_load._town_npcs, "street_waiter") != null
		and not s_load._is_dialogue_blocked_by_dead_npc("street_waiter_talk")
		and p11_rb_poi_ok
	)
	var t10_ok: bool = bool(base_save_r.get("ok", false)) and bool(mut_save_r.get("ok", false)) and bool(load_r.get("ok", false)) and p11_map_ok and p11_trig_ok and p11_poi_ok and p11_move_ok and p11_move_poi_ok and p11_rem_ok and p11_cnt_ok and p11_rb_ok
	_record("T10_p11_data_state_save_load_restore", t10_ok, "map=%s trig=%s/%s move=%s/%s rem=%s cnt=%s rollback=%s" % [
		str(p11_map_ok), str(p11_trig_ok), str(p11_poi_ok), str(p11_move_ok), str(p11_move_poi_ok), str(p11_rem_ok), str(p11_cnt_ok), str(p11_rb_ok)
	])

	# ── T11: P1-3 (on_item_acquired, on_npc_dead, inc_counter) + Ch3 3 fields + P2-1/P2-3 ──
	var s3 = await _spawn_fresh_scene()
	s3.register_on_item_acquired({
		"clue_salt_ledger": [
			{"op": "set_flag", "flag": "t11_ledger_seen"},
			{"op": "inc_counter", "key": "evidence_laundering", "delta": 1, "once_flag": "_t11_ev_once"},
		],
	})
	s3.register_on_npc_dead({
		"street_waiter": [
			{"op": "set_flag", "flag": "t11_waiter_dead_hook"},
			{"op": "add_item", "item_id": "clue_salt_ledger", "qty": 1, "unique": true},
		],
	})
	s3.apply_data_remove_npc("street_waiter", true)
	s3._sync_quests_and_hud(true)
	# Calling sync again should NOT double-increment counter
	s3._sync_quests_and_hud(true)
	var hook_dead_ok: bool = bool(s3._flags.get("t11_waiter_dead_hook", false)) and s3._items_db.count_item("clue_salt_ledger") == 1
	var hook_item_ok: bool = bool(s3._flags.get("t11_ledger_seen", false)) and int(s3._flags.get("evidence_laundering", 0)) == 1
	# Test P2-3: failed start_encounter must NOT set once_flag
	s3.register_action_defs({
		"t11_bad_enc": [{"op": "start_encounter", "encounter_id": "nonexistent_enc_xyz", "once_flag": "t11_should_not_set"}],
		"t11_victory_act": [{"op": "set_flag", "flag": "t11_victory_action_ran"}],
	})
	s3._on_dialogue_action("t11_bad_enc", "")
	var p23_ok: bool = not bool(s3._flags.get("t11_should_not_set", false))
	# Test P2-1: unknown action records warning
	var warn_before: int = s3._unknown_action_warnings.size()
	s3._on_dialogue_action("totally_nonexistent_action_xyz", "")
	var p21_ok: bool = s3._unknown_action_warnings.size() == warn_before + 1
	# Test Ch3 victory_actions & victory_dialogue
	(s3._data["dialogues"] as Dictionary)["t11_vic_dlg"] = {
		"speaker": "胜后对白", "portrait_id": "", "body": "战后弹出。",
		"options": [{"text": "好", "skill": "", "threshold": 0, "result_text": "完。", "action": "close"}]
	}
	s3.register_encounter_victory_actions({"inn_2f": "t11_victory_act"})
	s3.register_encounter_victory_dialogue({"inn_2f": "t11_vic_dlg"})
	s3.start_named_encounter("inn_2f", "normal")
	for e_v in s3._active_battle_enemies:
		e_v.alive = false
		e_v.hp = 0
	s3._check_battle_end()
	var vic_act_ok: bool = bool(s3._flags.get("t11_victory_action_ran", false))
	var vic_dlg_ok: bool = bool(s3._dialogue_ui.is_open())
	s3._dialogue_ui.close_dialogue()
	# Test Ch3 end_encounter: true on round 3 (must exit battle WITHOUT enc_win_* & allow autosave in dialogue action)
	(s3._data["dialogues"] as Dictionary)["t11_end_enc_dlg"] = {
		"speaker": "白面具人", "portrait_id": "", "body": "三回合停战。",
		"options": [{"text": "收刀", "skill": "", "threshold": 0, "result_text": "人已走。", "action": "t11_post_end_save"}]
	}
	s3.register_action_defs({"t11_post_end_save": [{"op": "set_flag", "flag": "t11_after_end_ok"}, {"op": "autosave", "reason": "停战后存档"}]})
	s3.register_battle_round_event("cellar", {
		"round": 3,
		"once_key": "t11_cellar_r3_end",
		"dialogue_id": "t11_end_enc_dlg",
		"remove_enemies": ["cellar_overseer"],
		"count_as_player_kill": false,
		"set_flags": ["t11_r3_ended"],
		"end_encounter": true,
	})
	s3._flags.erase("enc_win_cellar")
	s3._flags.erase("cellar_battle_won")
	s3.start_named_encounter("cellar", "normal")
	var safety3 := 0
	while bool(s3._in_battle) and int(s3._battle_round) < 3 and safety3 < 40:
		s3._battle_busy = false
		s3._end_active_turn()
		safety3 += 1
	var end_enc_ok: bool = (
		not bool(s3._in_battle)
		and bool(s3._dialogue_ui.is_open())
		and bool(s3._flags.get("t11_r3_ended", false))
		and not bool(s3._flags.get("enc_win_cellar", false))
		and not bool(s3._flags.get("npc_dead_cellar_overseer", false))
	)
	# Trigger post-end dialogue option action to prove autosave succeeds immediately after end_encounter!
	WuxiaSaveSystemScript.delete_slot("autosave", TEMP_SAVE_DIR)
	s3._on_dialogue_action("t11_post_end_save", "")
	var end_save_ok: bool = bool(s3._flags.get("t11_after_end_ok", false)) and FileAccess.file_exists(WuxiaSaveSystemScript.get_slot_path("autosave", TEMP_SAVE_DIR))
	s3._dialogue_ui.close_dialogue()
	var t11_ok: bool = hook_dead_ok and hook_item_ok and p23_ok and p21_ok and vic_act_ok and vic_dlg_ok and end_enc_ok and end_save_ok
	_record("T11_p13_hooks_ch3_fields_p2_guards", t11_ok, "dead=%s item=%s p23=%s p21=%s vic_act=%s vic_dlg=%s end_enc=%s/%s" % [
		str(hook_dead_ok), str(hook_item_ok), str(p23_ok), str(p21_ok), str(vic_act_ok), str(vic_dlg_ok), str(end_enc_ok), str(end_save_ok)
	])

	s.queue_free()
	s2.queue_free()
	s_sav.queue_free()
	s_load.queue_free()
	s3.queue_free()
	await process_frame
	await process_frame
	_cleanup_temp_saves()
	print("STAGE1_POLISH_SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
