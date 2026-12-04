extends SceneTree

## 《青溪寒刃》M5.5 核心玩法与止血修瑕无头回归测试套件
## 运行方式：
##   Godot --headless --path godot_project --script res://tests/test_m55_crpg_regression.gd
## 退出码：0 = 全部必检回归断言通过；1 = 存在失败项

const SCENE_PATH := "res://scenes/qingxi_crpg_m0.tscn"

var _passed: int = 0
var _failed: int = 0
var _results: Array[Dictionary] = []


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


func _run_all_tests() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		_record("load_main_scene", false, "无法加载 %s" % SCENE_PATH)
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	# Sanity check core subsystems
	var core_ready: bool = (
		scene._party.size() >= 3
		and scene._enemies.size() >= 4
		and scene._items_db != null
		and scene._stealth_sys != null
		and scene._dos2_tactics != null
		and scene._dialogue_ui != null
	)
	_record("00_scene_boot_and_subsystems", core_ready, "party=%d enemies=%d npcs=%d" % [scene._party.size(), scene._enemies.size(), scene._town_npcs.size()])
	if not core_ready:
		quit(1)
		return

	var sj = scene._party[0]
	var sbx = scene._party[1]
	var lqs = scene._party[2]
	var cao = scene._enemies[0]
	var guard_b = scene._enemies[1]

	# =========================================================================
	# TEST 1 (BUG-1): 武器 base_dmg 增减实时改变主动技能伤害 & 预判 100% 一致
	# =========================================================================
	scene._enter_battle("normal")
	await process_frame
	# Isolate Shen Juan vs guard_bridge on same elevation, clear flanking
	sbx.position = Vector3(-18.0, 0.15, 6.0)
	lqs.position = Vector3(-19.0, 0.15, 4.0)
	sj.position = Vector3(-4.1, 1.48, 0.35)
	guard_b.position = Vector3(-2.6, 1.48, 0.35)

	var mv_slash: Dictionary = scene._data["moves"]["duanmai_slash"]

	# 1a: Unequipped (+0)
	scene._items_db.unequip_slot(sj, "weapon")
	var bonus_0: int = scene._items_db.get_equip_dmg_bonus(sj)
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = false
	sj.ap = 6
	var pred_0: Dictionary = scene._dos2_tactics.predict_skill_outcome(sj, "duanmai_slash", mv_slash, guard_b.position, guard_b, scene._enemies, scene._party, scene._surface_grid)
	var hp_pre_0: int = int(guard_b.hp)
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var loss_0: int = hp_pre_0 - int(guard_b.hp)

	# 1b: Starter Coroner Blade (+4)
	scene._items_db.equip_item(sj, "wpn_coroner_blade")
	var bonus_4: int = scene._items_db.get_equip_dmg_bonus(sj)
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = false
	sj.ap = 6
	var pred_4: Dictionary = scene._dos2_tactics.predict_skill_outcome(sj, "duanmai_slash", mv_slash, guard_b.position, guard_b, scene._enemies, scene._party, scene._surface_grid)
	var hp_pre_4: int = int(guard_b.hp)
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var loss_4: int = hp_pre_4 - int(guard_b.hp)

	# 1c: Heavy Ghost Saber (+8)
	scene._items_db.add_item("wpn_ghost_saber", 1, false)
	scene._items_db.equip_item(sj, "wpn_ghost_saber")
	var bonus_8: int = scene._items_db.get_equip_dmg_bonus(sj)
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = false
	sj.ap = 6
	var pred_8: Dictionary = scene._dos2_tactics.predict_skill_outcome(sj, "duanmai_slash", mv_slash, guard_b.position, guard_b, scene._enemies, scene._party, scene._surface_grid)
	var hp_pre_8: int = int(guard_b.hp)
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var loss_8: int = hp_pre_8 - int(guard_b.hp)

	# Restore starter blade
	scene._items_db.equip_item(sj, "wpn_coroner_blade")
	scene._items_db.remove_item("wpn_ghost_saber", 1, false)

	var t1_ok: bool = (
		bonus_0 == 0 and bonus_4 == 4 and bonus_8 == 8
		and int(pred_8["dmg_est"]) > int(pred_4["dmg_est"]) and int(pred_4["dmg_est"]) > int(pred_0["dmg_est"])
		and loss_8 > loss_4 and loss_4 > loss_0
		and int(pred_0["dmg_est"]) == loss_0
		and int(pred_4["dmg_est"]) == loss_4
		and int(pred_8["dmg_est"]) == loss_8
	)
	_record(
		"01_bug1_weapon_dmg_skill_and_prediction",
		t1_ok,
		"bonus=[%d,%d,%d] pred=[%d,%d,%d] actual=[%d,%d,%d]" % [
			bonus_0, bonus_4, bonus_8,
			int(pred_0["dmg_est"]), int(pred_4["dmg_est"]), int(pred_8["dmg_est"]),
			loss_0, loss_4, loss_8,
		]
	)

	# =========================================================================
	# TEST 2 (BUG-5b): 敌方 counter_stance 被近战命中真实触发霸体反劈
	# =========================================================================
	guard_b.alive = true; guard_b.visible = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0
	guard_b.counter_stance = true
	sj.alive = true; sj.hp = sj.max_hp; sj.poise = sj.max_poise; sj.ap = 6
	var sj_hp_before_ctr: int = int(sj.hp)
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var ctr_log_hit: bool = scene._combat_log_body.text.find("霸体反劈") >= 0
	var t2_ok: bool = (not bool(guard_b.counter_stance)) and (int(sj.hp) < sj_hp_before_ctr) and ctr_log_hit
	_record(
		"02_bug5_enemy_counter_stance_triggers",
		t2_ok,
		"counter_consumed=%s sj_hp=%d->%d log_ok=%s" % [str(not bool(guard_b.counter_stance)), sj_hp_before_ctr, int(sj.hp), str(ctr_log_hit)]
	)

	# =========================================================================
	# TEST 3 (BUG-5c / M5.6 真架势校验): 离地灼烧 / 中毒 / 湿身在真实 poise > 0 下扣血与递减
	# =========================================================================
	sj.position = Vector3(-18.0, 0.15, 4.0) # Dry clean ground far from creek & surfaces
	sj.alive = true; sj.hp = sj.max_hp; sj.poise = sj.max_poise; sj.broken_turns = 0
	sj.burning_turns = 2
	sj.poison_turns = 2
	sj.wet_turns = 2
	var hp_dot_0: int = int(sj.hp)
	scene._start_unit_turn(sj)
	var hp_dot_1: int = int(sj.hp)
	var b1: int = int(sj.burning_turns)
	var p1: int = int(sj.poison_turns)
	var w1: int = int(sj.wet_turns)
	scene._start_unit_turn(sj)
	var hp_dot_2: int = int(sj.hp)
	var b2: int = int(sj.burning_turns)
	var p2: int = int(sj.poison_turns)
	var w2: int = int(sj.wet_turns)
	# With poise > 0: burn=round(8*0.7)=6 + poison=round(6*0.7)=4 => 10 hp/turn
	var t3_ok: bool = (
		(hp_dot_0 - hp_dot_1 == 10)
		and (hp_dot_1 - hp_dot_2 == 10)
		and b1 == 1 and p1 == 1 and w1 == 1
		and b2 == 0 and p2 == 0 and w2 == 0
	)
	_record(
		"03_bug5_off_surface_dot_decay",
		t3_ok,
		"poise=%d hp=%d->%d->%d turns=(%d,%d,%d)->(%d,%d,%d)" % [int(sj.poise), hp_dot_0, hp_dot_1, hp_dot_2, b1, p1, w1, b2, p2, w2]
	)

	# =========================================================================
	# TEST 4 (BUG-5a): 全员阵亡触发战败判定不卡死 + 原地重振恢复
	# =========================================================================
	for pm in scene._party:
		pm.hp = 0
		pm.alive = false
		pm.visible = false
	scene._check_battle_end()
	var defeat_shown: bool = (not scene._in_battle) and bool(scene._defeat_triggered) and (scene._defeat_overlay != null) and scene._defeat_overlay.visible
	scene._recover_from_defeat()
	var all_revived := true
	for pm2 in scene._party:
		if not bool(pm2.alive) or int(pm2.hp) != int(pm2.max_hp) or int(pm2.poise) != int(pm2.max_poise):
			all_revived = false
	var t4_ok: bool = defeat_shown and all_revived and (not scene._defeat_overlay.visible) and (not scene._in_battle)
	_record("04_bug5_party_wipe_defeat_and_recovery", t4_ok, "defeat_shown=%s all_revived=%s" % [str(defeat_shown), str(all_revived)])

	# =========================================================================
	# TEST 5 (BUG-2): 探索期潜行进入红锥真实触发 check_spotted() 破隐 + 2.0s 冷却
	# =========================================================================
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state if scene.get_world_3d() != null else null
	cao.alive = true; cao.visible = true
	cao.position = Vector3(-0.6, 1.60, 0.0)
	cao.set_facing_dir(Vector3(-1.0, 0.0, 0.0))
	sj.position = Vector3(-9.5, 0.15, 2.5)
	scene._stealth_cooldown_sec = 0.0
	scene._stealth_sys.set_stealth(sj, true, scene._enemies + scene._town_npcs, space)
	var stealthed_pre: bool = scene._stealth_sys.is_unit_stealthed(sj)
	# Walk inside Boss Cao's red vision cone (2.4m in front)
	sj.position = Vector3(-3.0, 1.48, 0.0)
	var spot_res: Dictionary = scene._tick_stealth_detection(0.20, true)
	var broken_stealth: bool = not scene._stealth_sys.is_unit_stealthed(sj)
	var cd_active: bool = scene._stealth_cooldown_sec >= 1.9
	# Try toggling stealth immediately during cooldown -> MUST be rejected!
	scene._toggle_stealth_action()
	var still_blocked_by_cd: bool = not scene._stealth_sys.is_unit_stealthed(sj)
	var spotter_barked: bool = cao.has_active_bark()
	# Verify exploration-mode 2D bark pill pool ACTUALLY renders enemy spotted bark!
	scene._set_shot(cao.position + Vector3(0.0, 1.0, 0.0), -18.0, -34.0, 18.0)
	scene._hide_all_hud_for_base = false
	scene._update_unit_bars_2d()
	var enemy_bark_pill_rendered := false
	for bp_d: Dictionary in scene._bark_pills:
		var bp_p: Control = bp_d["panel"] as Control
		var bp_l: Label = bp_d["label"] as Label
		if bp_p.visible and bp_l.text == String(cao.bark_text):
			enemy_bark_pill_rendered = true
			break
	var t5_ok: bool = stealthed_pre and bool(spot_res.get("spotted", false)) and broken_stealth and cd_active and still_blocked_by_cd and spotter_barked and enemy_bark_pill_rendered
	_record(
		"05_bug2_live_stealth_spotted_and_cooldown",
		t5_ok,
		"spotted=%s broken=%s cd=%.2f blocked=%s bark=%s pill_2d=%s" % [
			str(spot_res.get("spotted", false)), str(broken_stealth), scene._stealth_cooldown_sec, str(still_blocked_by_cd), str(spotter_barked), str(enemy_bark_pill_rendered)
		]
	)
	scene._stealth_cooldown_sec = 0.0

	# =========================================================================
	# TEST 6 (BUG-4): 装备加技艺后 CRPGDialogueUI 动态检定门槛实时达标
	# =========================================================================
	scene._dialogue_ui.set_party_units(scene._party)
	var weishi_base: int = int(scene._dialogue_ui._best_party_for_skill("weishi").get("val", 0))
	var test_dlg := {
		"speaker": "黑面曹 · 检定测试",
		"portrait_id": "boss_cao",
		"body": "若无足够威势，休想令盐帮退步。",
		"options": [
			{"text": "以威势喝退盐帮", "skill": "weishi", "threshold": weishi_base + 2, "result_text": "盐帮众人骇然退后！"},
		],
	}
	scene._dialogue_ui.open_dialogue(test_dlg, scene._flags)
	var pre_opts: Array = scene._dialogue_ui.get_current_options()
	var pre_passed: bool = (not pre_opts.is_empty()) and bool((pre_opts[0] as Dictionary).get("passed", true))
	scene._dialogue_ui.close_dialogue()

	# Equip trk_iron_ring (+2 weishi) onto Lu Qingshuang (who has highest base weishi)
	scene._items_db.add_item("trk_iron_ring", 1, false)
	scene._items_db.equip_item(lqs, "trk_iron_ring")
	var weishi_boosted: int = int(scene._dialogue_ui._best_party_for_skill("weishi").get("val", 0))
	scene._dialogue_ui.open_dialogue(test_dlg, scene._flags)
	var post_opts: Array = scene._dialogue_ui.get_current_options()
	var post_passed: bool = (not post_opts.is_empty()) and bool((post_opts[0] as Dictionary).get("passed", false))
	scene._dialogue_ui.close_dialogue()

	# Unequip and verify revert
	scene._items_db.unequip_slot(lqs, "trinket")
	scene._items_db.remove_item("trk_iron_ring", 1, false)
	var weishi_reverted: int = int(scene._dialogue_ui._best_party_for_skill("weishi").get("val", 0))
	var t6_ok: bool = (not pre_passed) and post_passed and (weishi_boosted == weishi_base + 2) and (weishi_reverted == weishi_base)
	_record(
		"06_bug4_dialogue_dynamic_equip_skill_check",
		t6_ok,
		"weishi=%d->%d->%d pre_pass=%s post_pass=%s" % [weishi_base, weishi_boosted, weishi_reverted, str(pre_passed), str(post_passed)]
	)

	# =========================================================================
	# TEST 7: 24 枚物品图标 100% 真实存在 + 室内铁匠/当铺商铺非空 + 战报无省略号
	# =========================================================================
	var missing_icons: Array[String] = []
	for ik: String in scene._items_db.ITEM_ICON_KEYS:
		var p_ik := "res://assets/ui/item_icons/%s.png" % ik
		if not (ResourceLoader.exists(p_ik) or FileAccess.file_exists(p_ik)):
			missing_icons.append(p_ik)
	var bad_item_paths: Array[String] = []
	for iid_k in scene._items_db.ITEMS.keys():
		var item_copy: Dictionary = scene._items_db.get_item(String(iid_k))
		var ipath: String = String(item_copy.get("icon_path", ""))
		if ipath.is_empty() or not (ResourceLoader.exists(ipath) or FileAccess.file_exists(ipath)):
			bad_item_paths.append("%s->%s" % [String(iid_k), ipath])
		elif scene._items_db.load_item_icon_texture(String(iid_k)) == null:
			bad_item_paths.append("%s->unloadable" % String(iid_k))

	# M5.6: Locate REAL scene NPCs blacksmith_zhao & pawn_keeper (NO fake dicts!) and execute REAL buy_from_merchant on shop shelves!
	var real_zhao = null
	var real_pawn = null
	for tn_s in scene._town_npcs:
		if is_instance_valid(tn_s):
			if String(tn_s.unit_id) == "blacksmith_zhao":
				real_zhao = tn_s
			elif String(tn_s.unit_id) == "pawn_keeper":
				real_pawn = tn_s
	var z_shop_cnt := 0
	var p_shop_cnt := 0
	var shops_ok := false
	if real_zhao != null and real_pawn != null:
		var inv_zhao: Dictionary = scene._items_db.get_or_init_unit_inventory(real_zhao)
		var inv_pawn: Dictionary = scene._items_db.get_or_init_unit_inventory(real_pawn)
		var zs: Array = inv_zhao.get("shop", []) as Array
		var ps: Array = inv_pawn.get("shop", []) as Array
		z_shop_cnt = zs.size()
		p_shop_cnt = ps.size()
		if bool(inv_zhao.get("is_merchant", false)) and z_shop_cnt >= 5 and bool(inv_pawn.get("is_merchant", false)) and p_shop_cnt >= 5:
			var sv_silver: int = int(scene._items_db.silver)
			scene._items_db.silver = maxi(sv_silver, 300)
			var zid := String((zs[0] as Dictionary).get("id", ""))
			var pid := String((ps[0] as Dictionary).get("id", ""))
			var bz: Dictionary = scene._items_db.buy_from_merchant(inv_zhao, zid, 1)
			var bp: Dictionary = scene._items_db.buy_from_merchant(inv_pawn, pid, 1)
			shops_ok = bool(bz.get("ok", false)) and bool(bp.get("ok", false))
			if bool(bz.get("ok", false)):
				scene._items_db.remove_item(zid, 1, false)
			if bool(bp.get("ok", false)):
				scene._items_db.remove_item(pid, 1, false)
			scene._items_db.silver = sv_silver

	var long_log := "沈倦施展断脉直斩命中黑面曹触发霸体反劈并引燃花雕酒海造成高额伤害"
	scene._combat_log_lines.clear()
	scene._push_combat_log(long_log)
	var log_ok: bool = (scene._combat_log_body.text.find(long_log) >= 0) and (scene._combat_log_body.text.find("…") == -1)

	var t7_ok: bool = missing_icons.is_empty() and bad_item_paths.is_empty() and shops_ok and log_ok
	_record(
		"07_item_icons_24_real_indoor_shops_and_combat_log",
		t7_ok,
		"icons_24_missing=%d items_bad=%d real_zhao=%s(%d) real_pawn=%s(%d) shops_buy=%s log_ok=%s" % [
			missing_icons.size(), bad_item_paths.size(),
			str(real_zhao != null), z_shop_cnt, str(real_pawn != null), p_shop_cnt, str(shops_ok), str(log_ok)
		]
	)

	# =========================================================================
	# TEST 8: 妙手探囊警觉持久化 API 探测（集成后严格验证累加不归零）
	# =========================================================================
	var persist_getters: Array[String] = [
		"get_pickpocket_used_alert",
		"get_victim_alert_used",
		"get_target_alert_used",
		"get_pickpocket_alert_used",
		"get_alert_used",
	]
	var found_getter := ""
	for gn: String in persist_getters:
		if scene._stealth_sys.has_method(gn):
			found_getter = gn
			break
	if found_getter != "":
		sj.position = Vector3(1.05, 1.56, 0.0) # behind Boss Cao
		scene._stealth_sys.set_stealth(sj, true, [cao], space)
		var a0: int = int(scene._stealth_sys.call(found_getter, cao))
		var st_r: Dictionary = scene._stealth_sys.attempt_steal_item(
			sj, cao, {"id": "key_salt_cellar", "qty": 1, "alert": 3}, a0, scene._items_db, [cao], space
		)
		var a1: int = int(scene._stealth_sys.call(found_getter, cao))
		# Verify reopening pickpocket modal preserves persisted alert (does NOT reset to 0!)
		scene._crpg_menus.open_pickpocket(sj, cao, scene._items_db, scene._stealth_sys, [cao], space, scene._party)
		var modal_alert: int = int(scene._crpg_menus._pp_used_alert)
		scene._crpg_menus.close_all_modals()
		var t8_ok: bool = bool(st_r.get("ok", false)) and (a1 >= a0 + 3) and (modal_alert == a1)
		_record("08_pickpocket_alert_persistence", t8_ok, "api=%s alert=%d->%d modal_reopen=%d" % [found_getter, a0, a1, modal_alert])
	else:
		_record("08_pickpocket_alert_persistence", false, "missing_persist_getter")

	# =========================================================================
	# TEST 9: 20 世界容器楼层剖切同步（室外隐藏 2F/地下盐窖，切入地窖后显现）
	# =========================================================================
	if scene._stealth_sys.has_method("sync_container_visibility"):
		scene._stealth_sys.sync_container_visibility("", 0)
		var vis_out := 0
		var hid_cellar_out := false
		for c_rec: Dictionary in scene._stealth_sys.containers:
			if bool(c_rec.get("floor_visible", true)):
				vis_out += 1
			if int(c_rec.get("floor_idx", 0)) == -1 and not bool(c_rec.get("floor_visible", true)):
				hid_cellar_out = true
		scene._stealth_sys.sync_container_visibility("apothecary_cellar", -1)
		var show_cellar_in := false
		for c_rec2: Dictionary in scene._stealth_sys.containers:
			if String(c_rec2.get("building_id", "")) == "apothecary_cellar" and int(c_rec2.get("floor_idx", 0)) == -1 and bool(c_rec2.get("floor_visible", false)):
				show_cellar_in = true
		scene._stealth_sys.sync_container_visibility("", 0)
		var t9_ok: bool = (vis_out > 0) and hid_cellar_out and show_cellar_in
		_record("09_container_cutaway_floor_sync", t9_ok, "vis_out=%d cellar_hid_out=%s cellar_shown_in=%s" % [vis_out, str(hid_cellar_out), str(show_cellar_in)])
	else:
		_record("09_container_cutaway_floor_sync", false, "missing_sync_container_visibility")

	# =========================================================================
	# TEST 10 (M5.6 P0-1): 私产箱目击败露按真实按钮触发 caught 弹窗且不被 _rebuild_loot_modal / close_all_modals 覆写销毁
	# =========================================================================
	var priv_cnt: Dictionary = {}
	for c_p: Dictionary in scene._stealth_sys.containers:
		if bool(c_p.get("is_private", false)) and (int(c_p.get("silver", 0)) > 0 or not (c_p.get("items", []) as Array).is_empty()):
			priv_cnt = c_p
			break
	var t10_ok := false
	var t10_mode := ""
	if not priv_cnt.is_empty():
		var cp_p: Vector3 = priv_cnt["pos"] as Vector3
		sj.position = cp_p + Vector3(0.0, 0.0, 0.8)
		cao.alive = true; cao.visible = true
		cao.position = cp_p + Vector3(0.0, 0.0, 3.0)
		cao.set_facing_dir(Vector3(0.0, 0.0, -1.0))
		scene._stealth_sys.clear_all_stealth(scene._party)
		scene._crpg_menus.open_loot_container(priv_cnt, scene._items_db, scene._party, 0, scene._stealth_sys)
		# Find the real "全部窃取" Button inside the live loot modal and click it!
		var take_all_btn: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "全部窃取")
		if take_all_btn != null:
			take_all_btn.pressed.emit()
			t10_mode = String(scene._crpg_menus._active_mode)
			t10_ok = (t10_mode == "caught") and scene._crpg_menus.is_any_modal_open()
		scene._crpg_menus.close_all_modals()
	_record("10_p0_1_private_loot_caught_modal_persists", t10_ok, "active_mode=%s" % t10_mode)

	# =========================================================================
	# TEST 11 (M5.6 P0-2): 破势敌人禁反劈 + 霸体反劈反杀当前玩家立即推进回合不卡死人
	# =========================================================================
	scene._enter_battle("normal")
	await process_frame
	sj.alive = true; sj.visible = true; sj.hp = sj.max_hp; sj.poise = sj.max_poise; sj.ap = 6
	sbx.alive = true; sbx.visible = true; sbx.hp = sbx.max_hp
	lqs.alive = true; lqs.visible = true; lqs.hp = lqs.max_hp
	sj.position = Vector3(-4.1, 1.48, 0.35)
	guard_b.alive = true; guard_b.visible = true; guard_b.position = Vector3(-2.6, 1.48, 0.35)
	# 11a: broken enemy with counter_stance MUST NOT counter-cleave
	guard_b.hp = guard_b.max_hp; guard_b.poise = 0; guard_b.broken_turns = 1; guard_b.counter_stance = true
	var sj_hp_brk: int = int(sj.hp)
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var broken_no_counter: bool = (int(sj.hp) == sj_hp_brk)
	# 11b: unbroken enemy counter-cleave killing low-HP player MUST immediately advance turn
	guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = true
	sj.hp = 4; sj.poise = sj.max_poise; sj.ap = 6
	var sj_tidx: int = scene._turn_order.find(sj)
	if sj_tidx >= 0:
		scene._turn_idx = sj_tidx
	scene._execute_skill(sj, "duanmai_slash", guard_b.position, guard_b)
	var sj_was_dead: bool = not bool(sj.alive)
	var turn_after_kill: int = scene._turn_idx
	var turn_advanced_on_counter_kill: bool = sj_was_dead and (turn_after_kill != sj_tidx)
	# Restore party cleanly & leave battle
	scene._recover_from_defeat()
	var t11_ok: bool = broken_no_counter and turn_advanced_on_counter_kill
	_record("11_p0_2_broken_no_counter_and_counter_kill_advances_turn", t11_ok, "broken_no_ctr=%s sj_dead=%s turn=%d->%d" % [str(broken_no_counter), str(sj_was_dead), sj_tidx, turn_after_kill])

	# =========================================================================
	# TEST 12 (M5.6 P0-3 + P1-2): 偷袭秒杀最后 1 敌不进 0 敌空战 + 野外激怒市民原地开战不瞬移拉桥头盐帮
	# =========================================================================
	# 12a (P0-3)
	for ei_z in range(scene._enemies.size()):
		var ez = scene._enemies[ei_z]
		if ei_z == 1:
			ez.alive = true; ez.visible = true; ez.hp = 5; ez.poise = 0; ez.broken_turns = 1
		else:
			ez.alive = false; ez.visible = false; ez.hp = 0
	sj.position = (guard_b.position as Vector3) + Vector3(1.5, 0.0, 0.0)
	scene._stealth_sys.set_stealth(sj, true, [guard_b], space)
	scene._perform_exploration_ambush(sj, guard_b)
	var zero_enemy_clean_exit: bool = (not scene._in_battle) and (not bool(guard_b.alive))
	scene._recover_from_defeat()

	# 12b (P1-2): Provoke Wuguan disciple far away (x ~ 42) -> fights in-place without West Plaza teleport or Boss Cao pull!
	var wuguan_npc = null
	for tn_w in scene._town_npcs:
		if is_instance_valid(tn_w) and String(tn_w.unit_id).begins_with("npc_disciple_"):
			wuguan_npc = tn_w
			break
	var local_provoke_ok := false
	var sj_x_after := -999.0
	var cao_pulled := true
	if wuguan_npc != null:
		sj.position = (wuguan_npc.position as Vector3) + Vector3(0.0, 0.0, 2.2)
		scene._on_steal_caught_resolved("fight", wuguan_npc, {})
		var b_foes: Array = scene._get_battle_enemies()
		sj_x_after = float(sj.position.x)
		cao_pulled = (cao in b_foes)
		local_provoke_ok = scene._in_battle and (sj_x_after > 20.0) and (wuguan_npc in b_foes) and (not cao_pulled)
		scene._recover_from_defeat()
	var t12_ok: bool = zero_enemy_clean_exit and local_provoke_ok
	_record("12_p0_3_ambush_zero_exit_and_p1_2_in_place_provoke", t12_ok, "zero_exit=%s sj_x=%.1f cao_pulled=%s" % [str(zero_enemy_clean_exit), sj_x_after, str(cao_pulled)])

	# =========================================================================
	# TEST 13 (M5.6 P1-3): 赔礼防白嫖与不扣自有物 + 探索迷烟弹潜行 + 切人/弹窗潜行漏洞 + 目击探囊警觉持久化 + 右键窃取冷却/正面校验
	# =========================================================================
	# 13a: bribe_return refuses <15 silver AND never deducts player's own non-stolen item
	scene._items_db.add_item("con_jinchuang", 1, false)
	var own_pre: int = scene._items_db.count_item("con_jinchuang")
	var sv_s13: int = int(scene._items_db.silver)
	scene._items_db.silver = 5
	scene._on_steal_caught_resolved("bribe_return", cao, {"id": "con_jinchuang", "qty": 1, "actually_stolen": true})
	var poor_bribe_fought: bool = scene._in_battle and (int(scene._items_db.silver) == 5)
	scene._recover_from_defeat()
	scene._items_db.silver = 80
	scene._on_steal_caught_resolved("bribe_return", cao, {"id": "con_jinchuang", "qty": 1, "actually_stolen": true})
	var own_item_safe: bool = (scene._items_db.count_item("con_jinchuang") == own_pre) and (int(scene._items_db.silver) == 65)
	scene._items_db.silver = sv_s13
	scene._items_db.remove_item("con_jinchuang", 1, false)

	# 13b: Out-of-battle smoke bomb grants stealth via REAL inventory "使用" UI button click (NO manual signal emit!)
	scene._stealth_sys.clear_all_stealth(scene._party)
	scene._items_db.add_item("con_smoke_bomb", 1, false)
	scene._crpg_menus.open_inventory(scene._party, 0, scene._items_db, false)
	scene._crpg_menus._inv_selected_id = "con_smoke_bomb"
	scene._crpg_menus._inv_selected_stolen = false
	scene._crpg_menus._rebuild_inventory_modal()
	var use_smoke_btn: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "使用")
	var smoke_btn_found: bool = use_smoke_btn != null
	if use_smoke_btn != null:
		use_smoke_btn.pressed.emit()
	var smoke_stealth_ok: bool = smoke_btn_found and scene._stealth_sys.is_unit_stealthed(sj)
	scene._crpg_menus.close_all_modals()

	# 13c: Split-party 2-hero stealth (leader far away + companion inside Cao's cone) keeps cones synced & pauses in modal!
	scene._stealth_sys.clear_all_stealth(scene._party)
	scene._stealth_cooldown_sec = 0.0
	cao.alive = true; cao.visible = true; cao.position = Vector3(-0.6, 1.60, 0.0); cao.set_facing_dir(Vector3(-1.0, 0.0, 0.0))
	sj.position = Vector3(-28.0, 0.15, 8.0) # leader stealthed far away (>26m from Cao!)
	sbx.position = Vector3(-3.0, 1.48, 0.0) # 2nd stealthed hero inside Cao's vision cone!
	scene._stealth_sys.set_stealth(sj, true, [cao], space)
	scene._stealth_sys.set_stealth(sbx, true, [cao], space)
	scene._crpg_menus.open_inventory(scene._party, 0, scene._items_db, false)
	var modal_pause_tick: Dictionary = scene._tick_stealth_detection(0.20, false)
	var paused_in_modal: bool = (not bool(modal_pause_tick.get("spotted", false))) and scene._stealth_sys.is_unit_stealthed(sbx)
	scene._crpg_menus.close_all_modals()
	var comp_spot_tick: Dictionary = scene._tick_stealth_detection(0.20, true)
	var companion_spotted_ok: bool = bool(comp_spot_tick.get("spotted", false)) and (not scene._stealth_sys.is_unit_stealthed(sbx)) and scene._stealth_sys.is_unit_stealthed(sj)

	# 13d: Witness-spotted pickpocket persists alert + RMB pickpocket honors cooldown & can_pickpocket
	var alert_before_w: int = scene._stealth_sys.get_pickpocket_used_alert(cao)
	sj.position = Vector3(-2.6, 1.48, 0.0) # directly in front of Cao
	scene._stealth_sys.set_stealth(sj, true, [cao], space)
	var w_steal: Dictionary = scene._stealth_sys.attempt_steal_item(sj, cao, {"id": "con_huadiao", "qty": 1, "alert": 2}, alert_before_w, scene._items_db, [cao], space)
	var alert_after_w: int = scene._stealth_sys.get_pickpocket_used_alert(cao)
	var witness_alert_persisted: bool = (not bool(w_steal.get("ok", false))) and (alert_after_w >= alert_before_w + 2)
	scene._stealth_cooldown_sec = 1.8
	scene._stealth_sys.clear_all_stealth(scene._party)
	scene._on_context_action_chosen("pickpocket", {"unit": cao})
	var rmb_cd_blocked: bool = (not scene._crpg_menus.is_any_modal_open()) and (not scene._stealth_sys.is_unit_stealthed(sj))
	scene._stealth_cooldown_sec = 0.0

	var t13_ok: bool = poor_bribe_fought and own_item_safe and smoke_stealth_ok and paused_in_modal and companion_spotted_ok and witness_alert_persisted and rmb_cd_blocked
	_record("13_p1_3_thievery_stealth_and_bribe_hardening", t13_ok, "poor=%s own=%s smoke=%s modal=%s comp=%s wit_alert=%d->%d rmb_cd=%s" % [
		str(poor_bribe_fought), str(own_item_safe), str(smoke_stealth_ok), str(paused_in_modal), str(companion_spotted_ok), alert_before_w, alert_after_w, str(rmb_cd_blocked)
	])

	# =========================================================================
	# TEST 14 (M5.6 P1-4): 陆青霜反击武器加成 + 范围架势预判/反劈提示 + 敌方移动借机反击 + 室内死人剖切不复活 + 战中投掷射程校验
	# =========================================================================
	guard_b.alive = true; guard_b.visible = true; guard_b.hp = guard_b.max_hp; guard_b.position = Vector3(-2.6, 1.48, 0.35)
	scene._enter_battle("normal")
	await process_frame
	# 14a: AoE poise multiplier & melee counter_stance warning in predict_skill_outcome
	guard_b.alive = true; guard_b.visible = true; guard_b.position = Vector3(-2.6, 1.48, 0.35)
	guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = true
	sj.position = Vector3(-4.1, 1.48, 0.35)
	var pred_ctr: Dictionary = scene._dos2_tactics.predict_skill_outcome(sj, "duanmai_slash", mv_slash, guard_b.position, guard_b, scene._get_battle_enemies(), scene._party, scene._surface_grid)
	var ctr_warn_ok := false
	for tg in (pred_ctr.get("tags", []) as Array):
		if String(tg).find("霸体守势") >= 0:
			ctr_warn_ok = true
	# Also verify default smart-hover (_selected_move_id == "") actually renders the counter_stance warning in _cursor_pill_lbl!
	var sj_i14: int = scene._turn_order.find(sj)
	if sj_i14 >= 0:
		scene._turn_idx = sj_i14
	sj.ap = 6; sj.qi = sj.max_qi; sj.skill_cooldowns.clear()
	sbx.position = Vector3(-6.8, 1.05, -0.6); lqs.position = Vector3(-7.2, 0.92, 0.7)
	scene._selected_move_id = ""
	scene._hide_all_hud_for_base = false
	scene._set_shot(guard_b.position + Vector3(0.0, 1.0, 0.0), -18.0, -36.0, 16.0)
	var gb_proj: Dictionary = scene._project_unit_head_2d(guard_b, 0.06)
	var gb_mid: Vector2 = ((gb_proj["head"] as Vector2) + (gb_proj["foot"] as Vector2)) * 0.5
	scene._update_battle_hover(gb_mid)
	var hover_pill_txt: String = String(scene._cursor_pill_lbl.text) if scene._cursor_pill_lbl != null else ""
	ctr_warn_ok = ctr_warn_ok and (scene._cursor_pill != null and scene._cursor_pill.visible and hover_pill_txt.find("霸体守势") >= 0)
	var mv_aoe: Dictionary = scene._data["moves"]["poison_mist"]
	var pred_aoe_guard: Dictionary = scene._dos2_tactics.predict_skill_outcome(sbx, "poison_mist", mv_aoe, guard_b.position, guard_b, scene._get_battle_enemies(), scene._party, scene._surface_grid)
	guard_b.poise = 0; guard_b.broken_turns = 1
	var pred_aoe_brk: Dictionary = scene._dos2_tactics.predict_skill_outcome(sbx, "poison_mist", mv_aoe, guard_b.position, guard_b, scene._get_battle_enemies(), scene._party, scene._surface_grid)
	var aoe_poise_pred_ok: bool = int(pred_aoe_brk.get("dmg_est", 0)) > int(pred_aoe_guard.get("dmg_est", 0))
	guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.counter_stance = false

	# 14b: Symmetrical player opportunity attack when enemy disengages melee
	var ai_scr = load("res://scripts/crpg/wuxia_enemy_ai.gd")
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.ap = 4; guard_b.position = Vector3(-3.0, 1.48, 0.35)
	sj.alive = true; sj.poise = sj.max_poise; sj.broken_turns = 0; sj.position = Vector3(-4.2, 1.48, 0.35)
	var gb_hp_pre_opp: int = int(guard_b.hp)
	var opp_path := {"points": [Vector3(-3.0, 1.48, 0.35), Vector3(0.5, 1.55, 0.35)], "length_m": 3.5, "ap_cost": 1, "next_free_m": 0.0}
	await ai_scr._execute_move_path(scene, guard_b, opp_path, scene._dos2_tactics, scene._surface_grid, scene._sfx, scene._cam, true, scene._party)
	var enemy_opp_atk_ok: bool = int(guard_b.hp) < gb_hp_pre_opp

	# 14c: In-battle throwable rejects out-of-range without consuming AP or item
	scene._items_db.add_item("con_huadiao", 1, false)
	var wine_pre: int = scene._items_db.count_item("con_huadiao")
	sj.position = Vector3(-28.0, 0.15, 0.0) # > 20m away from all bridge enemies
	for e_far in scene._get_battle_enemies():
		e_far.position = Vector3(2.0, 1.5, 0.0)
		e_far.alive = true
	var sj_idx_t: int = scene._turn_order.find(sj)
	if sj_idx_t >= 0:
		scene._turn_idx = sj_idx_t
	sj.ap = 4
	scene._hovered_unit = null
	scene._on_inventory_use_in_battle(sj, "con_huadiao")
	var throw_range_guard_ok: bool = (scene._items_db.count_item("con_huadiao") == wine_pre) and (int(sj.ap) == 4)
	scene._items_db.remove_item("con_huadiao", 1, false)

	# 14d: Dead indoor NPC stays invisible during cutaway floor sync
	var dead_indoor_ok := true
	if scene._chunk_mgr != null and scene._chunk_mgr.all_cutaway_buildings is Array and not scene._chunk_mgr.all_cutaway_buildings.is_empty():
		var dead_probe = null
		for cb_d in scene._chunk_mgr.all_cutaway_buildings:
			var fns: Array = (cb_d as Dictionary).get("floor_npcs", []) as Array
			if not fns.is_empty():
				dead_probe = (fns[0] as Dictionary).get("node", null)
				if dead_probe != null and is_instance_valid(dead_probe):
					dead_probe.alive = false
					dead_probe.visible = false
					var c_pos: Vector3 = (cb_d as Dictionary).get("center", Vector3.ZERO) as Vector3
					var cut_scr = load("res://scripts/crpg/wuxia_cutaway_system.gd")
					cut_scr.update_all(scene._chunk_mgr.all_cutaway_buildings, scene._cutaway_states, c_pos, scene._cam.global_position, 0.1, true)
					dead_indoor_ok = not bool(dead_probe.visible)
					dead_probe.alive = true
					break

	# 14e: Lu Qingshuang counter scales with weapon equip bonus & respects broken_turns
	var e_mid: String = String(guard_b.move_ids[0]) if not guard_b.move_ids.is_empty() else "salt_chop"
	lqs.alive = true; lqs.hp = lqs.max_hp; lqs.poise = lqs.max_poise; lqs.broken_turns = 0; lqs.counter_stance = true
	lqs.position = Vector3(-4.0, 1.48, 0.35)
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.ap = 6; guard_b.position = Vector3(-2.6, 1.48, 0.35)
	scene._items_db.unequip_slot(lqs, "weapon")
	var hp_lqs_0: int = int(guard_b.hp)
	await ai_scr._execute_enemy_skill(scene, guard_b, e_mid, lqs.position, lqs, scene._party, scene._get_battle_enemies(), scene._data, scene._surface_grid, scene._combat_vfx, scene._sfx, space, true, true)
	var ctr_loss_0: int = hp_lqs_0 - int(guard_b.hp)
	scene._items_db.add_item("wpn_ghost_saber", 1, false)
	scene._items_db.equip_item(lqs, "wpn_ghost_saber")
	lqs.hp = lqs.max_hp; lqs.poise = lqs.max_poise; lqs.broken_turns = 0; lqs.counter_stance = true
	guard_b.alive = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise; guard_b.broken_turns = 0; guard_b.ap = 6
	var hp_lqs_8: int = int(guard_b.hp)
	await ai_scr._execute_enemy_skill(scene, guard_b, e_mid, lqs.position, lqs, scene._party, scene._get_battle_enemies(), scene._data, scene._surface_grid, scene._combat_vfx, scene._sfx, space, true, true)
	var ctr_loss_8: int = hp_lqs_8 - int(guard_b.hp)
	var lqs_ctr_weapon_ok: bool = (ctr_loss_0 > 0) and (ctr_loss_8 > ctr_loss_0)
	scene._items_db.equip_item(lqs, "wpn_broken_greatsword")
	scene._items_db.remove_item("wpn_ghost_saber", 1, false)
	scene._recover_from_defeat()

	var t14_ok: bool = ctr_warn_ok and aoe_poise_pred_ok and enemy_opp_atk_ok and throw_range_guard_ok and dead_indoor_ok and lqs_ctr_weapon_ok
	_record("14_p1_4_combat_symmetry_predictions_and_cutaway", t14_ok, "ctr_warn=%s aoe_poise=%s opp=%s throw_rng=%s dead_in=%s lqs_ctr=%d->%d" % [
		str(ctr_warn_ok), str(aoe_poise_pred_ok), str(enemy_opp_atk_ok), str(throw_range_guard_ok), str(dead_indoor_ok), ctr_loss_0, ctr_loss_8
	])

	# =========================================================================
	# TEST 15 (M5.6 R1): 人物查探「直接偷袭」真按钮闭环 + 战中隐藏非战斗按钮 + 视线锥与破隐集合/3高度低掩体一致性
	# =========================================================================
	scene._recover_from_defeat()
	await process_frame
	# 15a: Combat inspect hides non-combat buttons (直接偷袭/妙手窃取/交谈/交易)
	scene._enter_battle("normal")
	await process_frame
	scene._crpg_menus.open_inspect(sj, cao, scene._items_db, true, true)
	var battle_inspect_no_ambush: bool = (_find_button_by_text(scene._crpg_menus._modal_panel, "直接偷袭") == null) and (_find_button_by_text(scene._crpg_menus._modal_panel, "妙手窃取") == null)
	scene._crpg_menus.close_all_modals()
	scene._recover_from_defeat()
	await process_frame
	# 15b: Exploration inspect REAL "直接偷袭" button actually triggers ambush & enters battle!
	guard_b.alive = true; guard_b.visible = true; guard_b.hp = guard_b.max_hp; guard_b.poise = guard_b.max_poise
	guard_b.position = Vector3(-2.6, 1.48, 0.35); guard_b.set_facing_dir(Vector3(-1.0, 0.0, 0.0))
	sj.position = Vector3(-1.2, 1.54, 0.35); sj.set_facing_dir(Vector3(-1.0, 0.0, 0.0))
	var gb_hp_pre_ins: int = int(guard_b.hp)
	scene._crpg_menus.open_inspect(sj, guard_b, scene._items_db, true, false)
	var ins_ambush_btn: Button = _find_button_by_text(scene._crpg_menus._modal_panel, "直接偷袭")
	if ins_ambush_btn != null:
		ins_ambush_btn.pressed.emit()
	var inspect_ambush_works: bool = (ins_ambush_btn != null) and scene._in_battle and (int(guard_b.hp) < gb_hp_pre_ins)
	scene._recover_from_defeat()
	await process_frame
	# 15c: Stealth cone cap parity (MAX_CONES>=24, check_spotted strictly bounded to active cone watchers & 3-height low cover blocks spotting!)
	scene._stealth_sys.clear_all_stealth(scene._party)
	sj.position = Vector3(-10.1, 0.15, 2.85) # directly behind west-south BridgeStoneLanternCol (-9.15, y, 2.85)
	cao.alive = true; cao.visible = true; cao.position = Vector3(-7.4, 0.48, 2.85); cao.set_facing_dir(Vector3(-1.0, 0.0, 0.0))
	scene._stealth_sys.set_stealth(sj, true, [cao], space)
	var cover_spot: Dictionary = scene._stealth_sys.check_spotted(sj.position, [cao], space, sj)
	var lantern_cover_blocks: bool = not bool(cover_spot.get("spotted", true))
	scene._stealth_sys.clear_all_stealth(scene._party)
	var cone_parity_ok: bool = (scene._stealth_sys.MAX_CONES >= 24) and lantern_cover_blocks
	var t15_ok: bool = battle_inspect_no_ambush and inspect_ambush_works and cone_parity_ok
	_record("15_m56_r1_inspect_buttons_and_stealth_parity", t15_ok, "combat_hide=%s ambush_btn=%s cover_blk=%s max_cones=%d" % [
		str(battle_inspect_no_ambush), str(inspect_ambush_works), str(lantern_cover_blocks), scene._stealth_sys.MAX_CONES
	])

	# =========================================================================
	# TEST 16 (M5.6 R3 P1-1 + P2-2/P2-4): [M] 大地图热键受战斗/对话/强约束弹窗阻挡 + 敌回合禁 [I] + 赶路写探索日志
	# =========================================================================
	var ev_m := InputEventKey.new()
	ev_m.physical_keycode = KEY_M
	ev_m.pressed = true
	var ev_i := InputEventKey.new()
	ev_i.physical_keycode = KEY_I
	ev_i.pressed = true
	# 16a: Blocked during caught modal
	scene._crpg_menus.open_caught_modal(cao, "盐帮账册", scene._party, {"is_silver": true, "amount": 5, "actually_stolen": true}, scene._items_db)
	scene._unhandled_input(ev_m)
	var m_blk_caught: bool = not bool(scene._world_map_ui.visible)
	scene._crpg_menus.close_all_modals()
	# 16b: Blocked during dialogue
	scene._dialogue_ui.open_dialogue({"speaker": "校验", "portrait_id": "boss_cao", "body": "测试大地图热键拦截。", "options": [{"text": "关闭", "result_text": "好"}]}, scene._flags)
	scene._unhandled_input(ev_m)
	var m_blk_dlg: bool = not bool(scene._world_map_ui.visible)
	scene._dialogue_ui.close_dialogue()
	# 16c: Blocked during battle + [I] blocked while _battle_busy
	scene._enter_battle("normal")
	await process_frame
	scene._unhandled_input(ev_m)
	var m_blk_battle: bool = not bool(scene._world_map_ui.visible)
	scene._battle_busy = true
	scene._unhandled_input(ev_i)
	var i_blk_busy: bool = not scene._crpg_menus.is_any_modal_open()
	scene._battle_busy = false
	scene._recover_from_defeat()
	await process_frame
	# 16d: Works cleanly in free exploration & world map travel routes to exploration log strip
	scene._unhandled_input(ev_m)
	var m_open_free: bool = bool(scene._world_map_ui.visible)
	scene._unhandled_input(ev_m)
	var m_close_free: bool = not bool(scene._world_map_ui.visible)
	scene._on_world_map_travel("qingxi", "青溪渡", false)
	var travel_log_ok: bool = (scene._last_crpg_log.find("青溪渡") >= 0) and (scene._explore_log_lbl != null and scene._explore_log_lbl.text.find("青溪渡") >= 0)
	var t16_ok: bool = m_blk_caught and m_blk_dlg and m_blk_battle and i_blk_busy and m_open_free and m_close_free and travel_log_ok
	_record("16_m56_r3_hotkey_modal_guards_and_travel_log", t16_ok, "m_caught=%s m_dlg=%s m_btl=%s i_busy=%s m_toggle=%s/%s travel_log=%s" % [
		str(m_blk_caught), str(m_blk_dlg), str(m_blk_battle), str(i_blk_busy), str(m_open_free), str(m_close_free), str(travel_log_ok)
	])

	print("M55_REGRESSION_SUMMARY: ", JSON.stringify({
		"passed": _passed,
		"failed": _failed,
		"total": _passed + _failed,
		"results": _results,
	}))
	scene.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)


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
