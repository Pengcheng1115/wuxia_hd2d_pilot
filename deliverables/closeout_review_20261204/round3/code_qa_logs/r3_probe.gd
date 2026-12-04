extends SceneTree
# Round3 只读探针（审查官自写，不改工程）：
# 1) 正常游玩路径（非 capture）下逐帧记录 曝光乘数 / 地窖灯光状态 / 补光显隐 / 路面覆盖层显隐 / 盐窖顶板 cut_ratio
#    注意：在 process_frame 处采样 = 上一帧 _process 结束后的状态 = 上一帧实际渲染所用状态
# 2) 地窖战开战/脱战、读档（地窖档 <-> 地面档）、切到烟雨画舫渡后补光与覆盖层是否残留
# 3) 补光 light_cull_mask 与地窖范围内所有几何体 layers 的交叉核对
const SAVE_DIR := "res://../deliverables/closeout_review_20261204/round3/code_qa_logs/probe_saves"

var s

func _initialize() -> void:
	call_deferred("_run")

func _cb_ceiling_ratio() -> float:
	for cb in s._chunk_mgr.all_cutaway_buildings:
		if str(cb.get("id", "")) == "apothecary_cellar":
			var g: Dictionary = cb.get("groups", {})
			if g.has("cellar_ceiling"):
				return float((g["cellar_ceiling"] as Dictionary).get("cut_ratio", -1.0))
	return -2.0

func _state() -> String:
	var fr = s._cellar_fill_root
	var fill_vis = (fr != null and is_instance_valid(fr) and fr.visible)
	var ov = s._cellar_road_overlay
	var ov_vis = "null" if (ov == null or not is_instance_valid(ov)) else str(ov.visible)
	return "mult=%.2f fl=%d cel_light=%s fill=%s overlay=%s ceil_cut=%.2f sun=%.2f amb=%.2f tm=%.2f battle=%s enc=%s" % [
		s._cam_attrs.exposure_multiplier, s._active_cutaway_floor, str(s._cellar_lighting_active), str(fill_vis), ov_vis,
		_cb_ceiling_ratio(), s._sun.light_energy, s._env.ambient_light_energy, s._env.tonemap_exposure, str(s._in_battle), s._active_encounter_id]

func _rec(tag: String, n: int) -> void:
	print("---- ", tag)
	var prev := ""
	for i in n:
		await process_frame
		var st := _state()
		var mism := ""
		# 渲染帧失配：灯光已是地窖而乘数不是地窖值，或反之
		var in_cel: bool = s._cellar_lighting_active
		var m: float = s._cam_attrs.exposure_multiplier
		if in_cel and absf(m - 2.0) > 0.01 and not s._in_battle:
			mism = "  <<MISMATCH cellar-light with non-cellar mult"
		if (not in_cel) and absf(m - 2.0) < 0.01:
			mism = "  <<MISMATCH surface-light with cellar mult"
		if st != prev or mism != "":
			print("  f%02d %s%s" % [i, st, mism])
		prev = st

func _leader():
	return s._party[s._active_party_idx]

func _move_party_to(p: Vector3) -> void:
	for u in s._party:
		if u != null and is_instance_valid(u):
			u.position = p + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
	_leader().position = p

func _run() -> void:
	var sc = (load("res://scenes/qingxi_crpg_m0.tscn") as PackedScene).instantiate()
	s = sc
	root.add_child(s)
	for i in 12:
		await process_frame
	print("capture_mode=", s._capture_mode)
	# A. 先瞬移到药铺前街面（地面），稳定
	s._snap_seamless_at(Vector3(-22.0, 0.1, 25.0), -22.0, -34.0, 21.5)
	for i in 30:
		await process_frame
	print("A_on_street_over_cellar: ", _state())
	var ov = s.find_child("CellarRoadOverlay", true, false)
	if ov != null:
		var nm := 0
		var info := []
		for ch in ov.get_children():
			if ch is MeshInstance3D:
				nm += 1
				var mi := ch as MeshInstance3D
				var aabb := mi.get_aabb()
				info.append("%s pos=%s size=%s layers=%d" % [mi.name, str(mi.global_position), str((mi.mesh as BoxMesh).size if mi.mesh is BoxMesh else Vector3.ZERO), mi.layers])
		print("overlay meshes=", nm, " ", info)
	# B. 正常游玩路径：直接改位置（不走 snap），让 _process 的剖切/灯光/曝光逐帧更新
	_move_party_to(Vector3(-30.0, -3.36, 26.0))
	await _rec("B_ENTER_CELLAR(play path)", 20)
	# 补光节点信息
	var fr = s._cellar_fill_root
	if fr != null:
		for ol in fr.get_children():
			print("  fill ", ol.name, " pos=", ol.global_position, " cull=", ol.light_cull_mask, " range=", ol.omni_range, " energy=", ol.light_energy, " shadow=", ol.shadow_enabled)
	# C. 地窖范围（含补光 11m 覆盖）内几何体 layers 统计：被补光照到(layers&1)的 vs 不照的(只看可见实例)
	var lit := {}
	var unlit := {}
	var unit_layer1 := []
	var stack: Array = [s]
	var fill_pts: Array = []
	if fr != null:
		for ol in fr.get_children():
			fill_pts.append(ol.global_position)
	while not stack.is_empty():
		var n = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			var gi := n as GeometryInstance3D
			var gp: Vector3 = gi.global_position
			var near := false
			for fp in fill_pts:
				if gp.distance_to(fp) <= 11.0:
					near = true
					break
			if not near:
				continue
			var key := gi.get_class()
			var anc = gi.get_parent()
			var is_unit := false
			while anc != null:
				if anc in s._party or anc in s._enemies or anc in s._town_npcs or anc in s._reserve_party:
					is_unit = true
					break
				anc = anc.get_parent()
			if is_unit:
				key = "UNIT:" + gi.name
			if (gi.layers & 1) != 0:
				lit[key] = int(lit.get(key, 0)) + 1
				if is_unit:
					unit_layer1.append(str(gi.get_path()))
			else:
				unlit[key] = int(unlit.get(key, 0)) + 1
		# 地表层（y > -0.5）且在补光范围内的几何体（可能被地下补光穿透照亮）
	print("C lit_by_fill(layers&1) near=", lit)
	print("C not_lit(layers&1==0) near=", unlit)
	print("C unit_children_on_layer1=", unit_layer1.slice(0, 12), " total=", unit_layer1.size())
	var surf := 0
	var surf_names := {}
	stack = [s]
	while not stack.is_empty():
		var n2 = stack.pop_back()
		for ch2 in n2.get_children():
			stack.append(ch2)
		if n2 is GeometryInstance3D and (n2 as GeometryInstance3D).is_visible_in_tree() and ((n2 as GeometryInstance3D).layers & 1) != 0:
			var g2 := n2 as GeometryInstance3D
			var ab: AABB = g2.global_transform * g2.get_aabb()
			if ab.end.y > 0.3:
				for fp2 in fill_pts:
					# AABB 最近点距离
					var cp := Vector3(clampf(fp2.x, ab.position.x, ab.end.x), clampf(fp2.y, ab.position.y, ab.end.y), clampf(fp2.z, ab.position.z, ab.end.z))
					if cp.distance_to(fp2) < 9.0 and ab.end.y > 0.3 and ab.size.length() < 60.0:
						surf += 1
						surf_names[String(g2.name)] = 1
						break
	print("C surface_geom_above_ground_within_9m_of_fill(visible,layer1) count=", surf, " sample=", surf_names.keys().slice(0, 20))
	for i in 60:
		await process_frame
	print("B_settled: ", _state())
	# D. 存地窖档
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var sv1 = s.save_game_slot("slot_1", ProjectSettings.globalize_path(SAVE_DIR))
	print("D save_in_cellar ok=", sv1.get("ok", false), " msg=", sv1.get("msg", ""))
	# E. 出地窖（游玩路径）回广场
	_move_party_to(Vector3(-14.5, 0.15, 1.8))
	await _rec("E_EXIT_TO_PLAZA(play path)", 20)
	var sv2 = s.save_game_slot("slot_2", ProjectSettings.globalize_path(SAVE_DIR))
	print("E save_on_plaza ok=", sv2.get("ok", false))
	# F. 在广场读地窖档
	var l1 = s.load_game_slot("slot_1", ProjectSettings.globalize_path(SAVE_DIR))
	print("F load_cellar_save ok=", l1.get("ok", false))
	await _rec("F_after_load_cellar", 8)
	# G. 在地窖读广场档
	var l2 = s.load_game_slot("slot_2", ProjectSettings.globalize_path(SAVE_DIR))
	print("G load_plaza_save ok=", l2.get("ok", false))
	await _rec("G_after_load_plaza", 8)
	# H. 地窖战：瞬移进地窖，开战，再脱战
	s._snap_seamless_at(Vector3(-30.0, -3.36, 26.0), -22.0, -34.0, 15.0)
	await _rec("H0_snap_cellar", 4)
	var r = s.start_named_encounter("cellar")
	print("H start_named_encounter(cellar) -> ", r)
	await _rec("H1_in_cellar_battle", 10)
	s._exit_battle_clean()
	await _rec("H2_after_exit_battle", 10)
	# I. 切到烟雨画舫渡（地图切换）
	s._snap_seamless_at(Vector3(186.0, 0.14, 1.5), -24.0, -32.0, 24.5)
	await _rec("I_yanyu", 6)
	# J. 回青溪 地窖 -> 直接 snap 到画舫（模拟大地图跳转期间从地窖离开）
	s._snap_seamless_at(Vector3(-30.0, -3.36, 26.0), -22.0, -34.0, 15.0)
	await _rec("J0_cellar_again", 3)
	s._snap_seamless_at(Vector3(186.0, 0.14, 1.5), -24.0, -32.0, 24.5)
	await _rec("J1_snap_cellar_to_yanyu", 4)
	# 清理探针存档
	for sid in ["slot_1", "slot_2"]:
		s.get_script()
	s.queue_free()
	await process_frame
	await process_frame
	quit(0)
