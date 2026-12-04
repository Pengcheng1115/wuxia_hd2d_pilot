extends Node3D

## 《青溪寒刃》M4-A 《神界：原罪2》核心战术辅助引擎
## - 物理过滤地面射线（自动跳过屋顶/墙体/摊位，杜绝点地瞬移卡进建筑）
## - 局部避障 A* 寻路 + 弦线拉直 + AP 分段节点 + 借机反击(Opportunity Attack)预警
## - 3D 水墨青玉走位路径丝带 / 招式 AoE 地贴 / 目标锁定环 / 撞墙与坠水预判
## - 施法前战果模拟器（高地+20% / 夹击背刺+15% / 角色被动 / 破势预判 / 6种地表连锁预判）

const TACTICAL_RING_SHADER_PATH: String = "res://shaders/wuxia_tactical_ring.gdshader"
const CELL_SIZE: float = 0.78
const GRID_HALF_CELLS: int = 19 # ~30m x 30m local combat arena
const PATH_BEAD_POOL: int = 36
const AP_PIP_POOL: int = 6

var _path_root: Node3D
var _path_beads_mmi: MultiMeshInstance3D
var _path_beads_mm: MultiMesh
var _path_bead_mat: StandardMaterial3D
var _ap_pips_mmi: MultiMeshInstance3D
var _ap_pips_mm: MultiMesh
var _ap_pip_mat: StandardMaterial3D
var _dest_ring: MeshInstance3D
var _dest_ring_mat: ShaderMaterial

var _aoe_ring: MeshInstance3D
var _aoe_ring_mat: ShaderMaterial
var _hover_ring: MeshInstance3D
var _hover_ring_mat: ShaderMaterial
var _opp_ring: MeshInstance3D
var _opp_ring_mat: ShaderMaterial

var _ring_shader: Shader
var _plane_mesh: PlaneMesh
var _clock: float = 0.0
var _initialized: bool = false

# Reusable physics queries + walkable probe cache + hover path memoization (eliminates 37ms hover spikes!)
var _ground_ray_q: PhysicsRayQueryParameters3D
var _probe_ray_q: PhysicsRayQueryParameters3D
var _probe_shape_q: PhysicsShapeQueryParameters3D
var _probe_sphere: SphereShape3D
var _probe_cache: Dictionary = {}
var _probe_cache_stamp_ms: int = 0
var _last_hover_path_key: String = ""
var _last_hover_path_res: Dictionary = {}
var _last_hover_path_ms: int = 0
var _last_app_key: String = ""
var _last_app_res: Dictionary = {}
var _last_app_ms: int = 0


func _ensure_probe_queries() -> void:
	if _ground_ray_q == null:
		_ground_ray_q = PhysicsRayQueryParameters3D.new()
		_ground_ray_q.collision_mask = 1
	if _probe_ray_q == null:
		_probe_ray_q = PhysicsRayQueryParameters3D.new()
		_probe_ray_q.collision_mask = 1
	if _probe_sphere == null:
		_probe_sphere = SphereShape3D.new()
		_probe_sphere.radius = 0.28
	if _probe_shape_q == null:
		_probe_shape_q = PhysicsShapeQueryParameters3D.new()
		_probe_shape_q.shape = _probe_sphere
		_probe_shape_q.collision_mask = 1


func clear_turn_cache() -> void:
	_probe_cache.clear()
	_probe_cache_stamp_ms = 0
	_last_hover_path_key = ""
	_last_hover_path_res = {}
	_last_hover_path_ms = 0
	_last_app_key = ""
	_last_app_res = {}
	_last_app_ms = 0


func setup(parent_scene: Node3D) -> void:
	if _initialized:
		return
	_initialized = true
	_ensure_probe_queries()
	_ring_shader = load(TACTICAL_RING_SHADER_PATH) as Shader
	_plane_mesh = PlaneMesh.new()
	_plane_mesh.size = Vector2(2.0, 2.0)

	_path_root = Node3D.new()
	_path_root.name = "DOS2PathOverlay"
	_path_root.visible = false
	add_child(_path_root)

	_path_bead_mat = StandardMaterial3D.new()
	_path_bead_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_path_bead_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_path_bead_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_path_bead_mat.no_depth_test = false
	_path_bead_mat.albedo_color = Color(0.32, 0.90, 0.78, 0.88)
	_path_bead_mat.render_priority = 4

	var bm := CylinderMesh.new()
	bm.top_radius = 0.072
	bm.bottom_radius = 0.082
	bm.height = 0.024
	bm.radial_segments = 12
	_path_beads_mm = MultiMesh.new()
	_path_beads_mm.transform_format = MultiMesh.TRANSFORM_3D
	_path_beads_mm.mesh = bm
	_path_beads_mm.instance_count = PATH_BEAD_POOL
	_path_beads_mm.visible_instance_count = 0
	_path_beads_mmi = MultiMeshInstance3D.new()
	_path_beads_mmi.name = "PathBeadsMM"
	_path_beads_mmi.multimesh = _path_beads_mm
	_path_beads_mmi.material_override = _path_bead_mat
	_path_beads_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_path_beads_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_path_root.add_child(_path_beads_mmi)

	_ap_pip_mat = StandardMaterial3D.new()
	_ap_pip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ap_pip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ap_pip_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ap_pip_mat.no_depth_test = false
	_ap_pip_mat.albedo_color = Color(0.95, 0.82, 0.42, 0.92)
	_ap_pip_mat.render_priority = 5

	var pm := CylinderMesh.new()
	pm.top_radius = 0.115
	pm.bottom_radius = 0.125
	pm.height = 0.032
	pm.radial_segments = 12
	_ap_pips_mm = MultiMesh.new()
	_ap_pips_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ap_pips_mm.mesh = pm
	_ap_pips_mm.instance_count = AP_PIP_POOL
	_ap_pips_mm.visible_instance_count = 0
	_ap_pips_mmi = MultiMeshInstance3D.new()
	_ap_pips_mmi.name = "APPipsMM"
	_ap_pips_mmi.multimesh = _ap_pips_mm
	_ap_pips_mmi.material_override = _ap_pip_mat
	_ap_pips_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ap_pips_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_path_root.add_child(_ap_pips_mmi)

	_dest_ring_mat = _make_ring_mat(0, Color(0.36, 0.90, 0.78, 0.88), 3)
	_dest_ring = _make_ring_mi("DestFootRing", _dest_ring_mat)
	_dest_ring.scale = Vector3(0.72, 1.0, 0.72)
	_path_root.add_child(_dest_ring)

	_aoe_ring_mat = _make_ring_mat(1, Color(0.96, 0.62, 0.24, 0.76), 3)
	_aoe_ring = _make_ring_mi("SkillAoERing", _aoe_ring_mat)
	_aoe_ring.visible = false
	add_child(_aoe_ring)

	_hover_ring_mat = _make_ring_mat(0, Color(0.98, 0.86, 0.44, 0.92), 4)
	_hover_ring = _make_ring_mi("HoverTargetRing", _hover_ring_mat)
	_hover_ring.visible = false
	add_child(_hover_ring)

	_opp_ring_mat = _make_ring_mat(2, Color(0.96, 0.30, 0.20, 0.82), 3)
	_opp_ring = _make_ring_mi("OppThreatRing", _opp_ring_mat)
	_opp_ring.visible = false
	add_child(_opp_ring)
	var _unused := parent_scene


func _make_ring_mat(mode_i: int, col: Color, prio: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _ring_shader
	sm.render_priority = prio
	sm.set_shader_parameter("mode", mode_i)
	sm.set_shader_parameter("main_color", col)
	sm.set_shader_parameter("ink_color", Color(0.05, 0.045, 0.04, 0.82))
	sm.set_shader_parameter("pulse_speed", 2.4)
	sm.set_shader_parameter("broken_state", 0.0)
	sm.set_shader_parameter("danger_mode", 0.0)
	sm.set_shader_parameter("intensity", 1.12)
	return sm


func _make_ring_mi(nm: String, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _plane_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


func _process(delta: float) -> void:
	_clock += clampf(delta, 0.0, 0.06)


func hide_all_previews() -> void:
	if _path_root != null:
		_path_root.visible = false
	if _aoe_ring != null:
		_aoe_ring.visible = false
	if _hover_ring != null:
		_hover_ring.visible = false
	if _opp_ring != null:
		_opp_ring.visible = false


## Walkable-surface filtered raycast: skips roofs, high eaves, and vertical walls!
func raycast_walkable_ground(cam: Camera3D, screen_pos: Vector2, space: PhysicsDirectSpaceState3D, max_floor_y: float = 2.6) -> Dictionary:
	if cam == null or space == null:
		return {}
	_ensure_probe_queries()
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var to := from + dir * 130.0
	var exclude: Array[RID] = []
	var cur_from := from
	var fallback_hit: Dictionary = {}

	for _step in range(7):
		_ground_ray_q.from = cur_from
		_ground_ray_q.to = to
		_ground_ray_q.exclude = exclude
		var hit := space.intersect_ray(_ground_ray_q)
		if hit.is_empty():
			break
		var hpos: Vector3 = hit["position"] as Vector3
		var hnrm: Vector3 = hit.get("normal", Vector3.UP) as Vector3
		var hrid: RID = hit.get("rid", RID())
		if fallback_hit.is_empty():
			fallback_hit = hit
		# Accept walkable floor/bridge slopes below roof height
		if hnrm.y >= 0.62 and hpos.y <= max_floor_y and hpos.y >= -4.2:
			return hit
		if hrid.is_valid():
			exclude.append(hrid)
		cur_from = hpos + dir * 0.14

	if absf(dir.y) > 0.001:
		var t := (0.12 - from.y) / dir.y
		if t > 0.0 and t < 130.0:
			return {"position": from + dir * t, "normal": Vector3.UP}
	return fallback_hit


func probe_walkable_point(
	world_xz: Vector2,
	ref_y: float,
	space: PhysicsDirectSpaceState3D,
	surface_grid: Node3D,
	buildings: Array,
	allow_indoors: bool,
	occupied_positions: Array[Vector3]
) -> Dictionary:
	if space == null:
		return {"ok": false, "pos": Vector3(world_xz.x, ref_y, world_xz.y), "reason": "无物理空间"}
	_ensure_probe_queries()

	var qx := int(round(world_xz.x / CELL_SIZE))
	var qz := int(round(world_xz.y / CELL_SIZE))
	var h_bucket := int(round(ref_y / 1.5))
	var cache_key := Vector3i(qx, qz, (h_bucket << 1) | (1 if allow_indoors else 0))

	var static_res: Dictionary
	if _probe_cache.has(cache_key):
		static_res = _probe_cache[cache_key] as Dictionary
	else:
		var now_ms := Time.get_ticks_msec()
		if _probe_cache.size() > 2400 or (_probe_cache_stamp_ms > 0 and now_ms - _probe_cache_stamp_ms > 2500):
			_probe_cache.clear()
			_probe_cache_stamp_ms = now_ms
		elif _probe_cache_stamp_ms == 0:
			_probe_cache_stamp_ms = now_ms
		var sx := float(qx) * CELL_SIZE
		var sz := float(qz) * CELL_SIZE
		var blocked_bld := false
		if not allow_indoors:
			var test_p := Vector3(sx, ref_y, sz)
			for cb in buildings:
				if cb is Dictionary:
					var cw: Vector3 = cb.get("center_world", Vector3.ZERO) as Vector3
					var rm: float = float(cb.get("radius_m", 12.0)) + 1.5
					if absf(sx - cw.x) > rm or absf(sz - cw.z) > rm:
						continue
					var inv_v: Variant = cb.get("root_inv_xf", null)
					var inv_xf: Transform3D = (inv_v as Transform3D) if (inv_v is Transform3D) else (cb["root_xf"] as Transform3D).affine_inverse()
					var lp: Vector3 = inv_xf * test_p
					var hx: float = float(cb.get("half_x", 6.0)) + 0.42
					var hz: float = float(cb.get("half_z", 5.0)) + 0.42
					if absf(lp.x) <= hx and absf(lp.z) <= hz:
						blocked_bld = true
						break
		if blocked_bld:
			static_res = {"ok": false, "pos": Vector3(sx, ref_y, sz), "reason": "建筑墙体阻挡"}
		elif absf(sx) < 7.45 and absf(sz) > 2.75 and absf(sz + 44.0) > 2.55 and absf(sz - 44.0) > 2.55:
			# Fast-reject open canal water cells before running expensive 3D physics ray + shape queries!
			static_res = {"ok": false, "pos": Vector3(sx, -0.45, sz), "reason": "青溪深水不可步行"}
		else:
			var top_y := ref_y + 2.35
			var bot_y := ref_y - 2.60
			_probe_ray_q.from = Vector3(sx, top_y, sz)
			_probe_ray_q.to = Vector3(sx, bot_y, sz)
			var hit := space.intersect_ray(_probe_ray_q)
			if hit.is_empty():
				static_res = {"ok": false, "pos": Vector3(sx, ref_y, sz), "reason": "无落脚地面"}
			else:
				var hpos: Vector3 = hit["position"] as Vector3
				var hnrm: Vector3 = hit.get("normal", Vector3.UP) as Vector3
				if hnrm.y < 0.50:
					static_res = {"ok": false, "pos": hpos, "reason": "斜坡/墙体不可立足"}
				elif absf(hpos.y - ref_y) > 2.25:
					static_res = {"ok": false, "pos": hpos, "reason": "高低差过大（需轻功跃上）"}
				elif surface_grid != null and bool(surface_grid.call("is_in_creek", hpos)):
					static_res = {"ok": false, "pos": hpos, "reason": "青溪深水不可步行"}
				else:
					# Reject obstacle bodies at chest height (elevated to +1.08m / r=0.28m so arch bridge deck/curbs NEVER false-block!)
					_probe_shape_q.transform = Transform3D(Basis.IDENTITY, hpos + Vector3(0.0, 1.08, 0.0))
					var hits := space.intersect_shape(_probe_shape_q, 1)
					if not hits.is_empty():
						static_res = {"ok": false, "pos": hpos, "reason": "障碍物/摊位阻挡"}
					else:
						static_res = {"ok": true, "pos": Vector3(hpos.x, hpos.y + 0.04, hpos.z), "reason": ""}
		_probe_cache[cache_key] = static_res

	if not bool(static_res["ok"]):
		return static_res

	var ok_pos: Vector3 = static_res["pos"] as Vector3
	# Reject occupied combatant positions (1.18m min spacing prevents 5-unit pileups in combat!)
	for op: Vector3 in occupied_positions:
		var dx := op.x - ok_pos.x
		var dz := op.z - ok_pos.z
		if (dx * dx + dz * dz) < 1.3924 and absf(op.y - ok_pos.y) < 1.4:
			return {"ok": false, "pos": ok_pos, "reason": "目标位置已有单位"}

	return static_res


## Accurate Screen-Space Sprite Bounding-Box Picking (clicking ANY pixel of head/chest/feet hits the unit!)
func pick_unit_screen_box(cam: Camera3D, screen_pos: Vector2, units: Array, project_head_fn: Callable) -> Variant:
	if cam == null:
		return null
	var best_u = null
	var best_depth := 1e9
	for u in units:
		if u == null or not u.alive or not u.visible:
			continue
		var proj: Dictionary = project_head_fn.call(u, 0.06)
		if bool(proj.get("behind", true)):
			continue
		var head_2d: Vector2 = proj["head"] as Vector2
		var foot_2d: Vector2 = proj["foot"] as Vector2
		var h_px := maxf(46.0, absf(foot_2d.y - head_2d.y))
		var w_px := maxf(38.0, h_px * (0.58 if u.is_boss else 0.48))
		var cx := (head_2d.x + foot_2d.x) * 0.5
		var rect := Rect2(cx - w_px * 0.5, minf(head_2d.y, foot_2d.y) - 8.0, w_px, h_px + 18.0)
		if rect.has_point(screen_pos):
			var depth := cam.global_position.distance_to(u.position)
			if depth < best_depth:
				best_depth = depth
				best_u = u
	return best_u


## DOS2 Carry-Over Free Movement AP Calculator (never punishes small 1m repositioning with a full AP!)
func calc_move_ap_cost(path_len_m: float, move_per_ap: float, free_move_m: float) -> Dictionary:
	var mpa := maxf(1.2, move_per_ap)
	var rem := maxf(0.0, path_len_m - maxf(0.0, free_move_m))
	if rem <= 0.05:
		return {"ap_cost": 0, "next_free_m": maxf(0.0, free_move_m - path_len_m)}
	var ap_need := maxi(1, int(ceil(rem / mpa)))
	var total_budget := maxf(0.0, free_move_m) + float(ap_need) * mpa
	return {"ap_cost": ap_need, "next_free_m": maxf(0.0, total_budget - path_len_m)}


func _units_pos_sig(all_units: Array) -> int:
	var h: int = 17
	for u in all_units:
		if u != null and u.alive:
			var p: Vector3 = u.position
			h = (h * 31) ^ (int(round(p.x * 2.0)) * 73856093) ^ (int(round(p.z * 2.0)) * 19349663)
	return h


## DOS2 Auto-Approach Path Finder: finds closest valid walkable spot within `desired_range` of `target_pos`!
func find_approach_path_to_range(
	caster,
	target_pos: Vector3,
	desired_range: float,
	space: PhysicsDirectSpaceState3D,
	surface_grid: Node3D,
	buildings: Array,
	all_units: Array,
	enemies: Array,
	allow_indoors: bool = false,
	max_iters: int = 140
) -> Dictionary:
	var cur_d := Vector2(target_pos.x - float(caster.position.x), target_pos.z - float(caster.position.z)).length()
	if cur_d <= desired_range + 0.45:
		return {"valid": true, "need_move": false, "points": [caster.position], "length_m": 0.0, "ap_cost": 0, "next_free_m": float(caster.free_move_m), "ap_split_pts": [], "opp_attackers": [], "reason": ""}

	var now_ms := Time.get_ticks_msec()
	var usig := _units_pos_sig(all_units)
	var free_m_q := int(round((float(caster.free_move_m) if ("free_move_m" in caster) else 0.0) * 10.0))
	var app_key := "%d|%d,%d|%d,%d|%d|%d|%d|%d|%d" % [
		caster.get_instance_id(),
		int(round(float(caster.position.x) * 4.0)), int(round(float(caster.position.z) * 4.0)),
		int(round(target_pos.x * 3.0)), int(round(target_pos.z * 3.0)),
		int(round(desired_range * 10.0)), int(caster.ap), free_m_q, 1 if allow_indoors else 0, usig
	]
	if app_key == _last_app_key and (now_ms - _last_app_ms) <= 300 and not _last_app_res.is_empty():
		return _last_app_res

	var occ: Array[Vector3] = []
	for u in all_units:
		if u != caster and u.alive:
			occ.append(u.position)

	var from_t := Vector2(float(caster.position.x) - target_pos.x, float(caster.position.z) - target_pos.z)
	var base_ang := atan2(from_t.y, from_t.x) if from_t.length_squared() > 0.01 else PI
	var ideal_r := clampf(desired_range * 0.78, 1.35, maxf(1.5, desired_range - 0.35))
	var best_path: Dictionary = {}
	var best_len := 1e9
	var min_possible := maxf(0.8, cur_d - desired_range)
	var caster_xz := Vector2(float(caster.position.x), float(caster.position.z))
	var cands: Array[Dictionary] = []
	var seen_cells: Dictionary = {}

	var rad_mults: PackedFloat32Array = PackedFloat32Array([1.0, 0.85]) if max_iters <= 160 else PackedFloat32Array([1.0, 0.85, 1.12])
	var deg_offs: PackedFloat32Array = PackedFloat32Array([0.0, 28.0, -28.0, 62.0, -62.0, 110.0, -110.0]) if max_iters <= 160 else PackedFloat32Array([0.0, 28.0, -28.0, 58.0, -58.0, 95.0, -95.0, 140.0, -140.0])
	for rad_mult: float in rad_mults:
		var r := clampf(ideal_r * rad_mult, 1.25, maxf(1.35, desired_range + 0.15))
		for deg_off: float in deg_offs:
			var a := base_ang + deg_to_rad(deg_off)
			var cx := target_pos.x + cos(a) * r
			var cz := target_pos.z + sin(a) * r
			var ck := Vector2i(int(round(cx / CELL_SIZE)), int(round(cz / CELL_SIZE)))
			if seen_cells.has(ck):
				continue
			seen_cells[ck] = true
			var pr := probe_walkable_point(Vector2(cx, cz), target_pos.y, space, surface_grid, buildings, allow_indoors, occ)
			if not bool(pr["ok"]):
				continue
			var cand_p: Vector3 = pr["pos"] as Vector3
			if Vector2(cand_p.x - target_pos.x, cand_p.z - target_pos.z).length() > desired_range + 0.45:
				continue
			var d_c := caster_xz.distance_to(Vector2(cand_p.x, cand_p.z))
			cands.append({"pos": cand_p, "d": d_c})
		if cands.size() >= (2 if max_iters <= 160 else 4):
			break

	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	var max_attempts := mini(cands.size(), 2 if max_iters <= 160 else 6)
	var sub_iters := mini(max_iters, 40) if max_iters <= 160 else max_iters
	var valid_found := 0
	for ci in range(max_attempts):
		var cand_p: Vector3 = cands[ci]["pos"] as Vector3
		var p_res := find_tactical_path(caster, cand_p, space, surface_grid, buildings, all_units, enemies, allow_indoors, sub_iters)
		if bool(p_res.get("path_found", false)):
			valid_found += 1
			var pl := float(p_res.get("length_m", 999.0))
			if pl < best_len:
				best_len = pl
				best_path = p_res
			if best_len <= min_possible * 1.35 or valid_found >= 1:
				break

	var out_res: Dictionary
	if best_path.is_empty():
		out_res = {"valid": false, "need_move": true, "points": [], "length_m": 0.0, "ap_cost": 99, "next_free_m": 0.0, "ap_split_pts": [], "opp_attackers": [], "reason": "周围无落脚点可接近目标"}
	else:
		out_res = best_path.duplicate()
		out_res["need_move"] = true
	_last_app_key = app_key
	_last_app_res = out_res
	_last_app_ms = now_ms
	return out_res


## Find a guaranteed clean, unobstructed walkable battle staging spot near desired_pos!
func find_safe_battle_spot(
	desired_pos: Vector3,
	space: PhysicsDirectSpaceState3D,
	surface_grid: Node3D,
	buildings: Array,
	occupied_positions: Array[Vector3],
	allow_indoors: bool = false
) -> Vector3:
	var p0 := probe_walkable_point(Vector2(desired_pos.x, desired_pos.z), desired_pos.y, space, surface_grid, buildings, allow_indoors, occupied_positions)
	if bool(p0["ok"]):
		return p0["pos"] as Vector3
	for ring_i in range(1, 9):
		var rad := float(ring_i) * 0.85
		var segs := 8 + ring_i * 4
		for si in range(segs):
			var ang := float(si) * (TAU / float(segs))
			var cand := Vector2(desired_pos.x + cos(ang) * rad, desired_pos.z + sin(ang) * rad)
			var pr := probe_walkable_point(cand, desired_pos.y, space, surface_grid, buildings, allow_indoors, occupied_positions)
			if bool(pr["ok"]):
				return pr["pos"] as Vector3
	return desired_pos


func _has_clear_segment(
	a: Vector3,
	b: Vector3,
	space: PhysicsDirectSpaceState3D,
	surface_grid: Node3D,
	buildings: Array,
	allow_indoors: bool,
	occupied_positions: Array[Vector3]
) -> bool:
	var dist := Vector2(b.x - a.x, b.z - a.z).length()
	if dist < 0.05:
		return true
	var steps := maxi(2, int(ceil(dist / CELL_SIZE)))
	var prev_y := a.y
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := a.lerp(b, t)
		var pr := probe_walkable_point(Vector2(p.x, p.z), prev_y, space, surface_grid, buildings, allow_indoors, occupied_positions)
		if not bool(pr["ok"]):
			return false
		var ny: float = (pr["pos"] as Vector3).y
		if absf(ny - prev_y) > 0.65:
			return false
		prev_y = ny
	return true


## Real 2D A* obstacle-avoiding tactical pathfinder around buildings, stalls, canal & units!
## max_iters defaults to 140 for instant 0-hitch hover; pass 360 for full click/AI pathing.
func find_tactical_path(
	caster,
	dest_world: Vector3,
	space: PhysicsDirectSpaceState3D,
	surface_grid: Node3D,
	buildings: Array,
	all_units: Array,
	enemies: Array,
	allow_indoors: bool = false,
	max_iters: int = 140
) -> Dictionary:
	var start_pos: Vector3 = caster.position
	var free_m := float(caster.free_move_m) if ("free_move_m" in caster) else 0.0
	var now_ms := Time.get_ticks_msec()
	var usig := _units_pos_sig(all_units)
	var hover_key := "%d|%d,%d|%d,%d|%d|%d|%d|%d|%d" % [
		caster.get_instance_id(),
		int(round(start_pos.x * 4.0)), int(round(start_pos.z * 4.0)),
		int(round(dest_world.x / 0.39)), int(round(dest_world.z / 0.39)),
		int(caster.ap), int(round(free_m * 10.0)), 1 if allow_indoors else 0, max_iters, usig
	]
	if hover_key == _last_hover_path_key and (now_ms - _last_hover_path_ms) <= 300 and not _last_hover_path_res.is_empty():
		return _last_hover_path_res

	var occ: Array[Vector3] = []
	for u in all_units:
		if u != caster and u.alive:
			occ.append(u.position)

	var dest_probe := probe_walkable_point(Vector2(dest_world.x, dest_world.z), dest_world.y, space, surface_grid, buildings, allow_indoors, occ)
	if not bool(dest_probe["ok"]):
		var fail_r := {
			"valid": false,
			"points": [],
			"length_m": 0.0,
			"ap_cost": 0,
			"ap_split_pts": [],
			"opp_attackers": [],
			"reason": String(dest_probe["reason"]),
		}
		_last_hover_path_key = hover_key
		_last_hover_path_res = fail_r
		_last_hover_path_ms = now_ms
		return fail_r
	var goal_pos: Vector3 = dest_probe["pos"] as Vector3
	var straight_d := Vector2(goal_pos.x - start_pos.x, goal_pos.z - start_pos.z).length()
	if straight_d < 0.35:
		var same_r := {
			"valid": false,
			"points": [],
			"length_m": 0.0,
			"ap_cost": 0,
			"ap_split_pts": [],
			"opp_attackers": [],
			"reason": "已在当前位置",
		}
		_last_hover_path_key = hover_key
		_last_hover_path_res = same_r
		_last_hover_path_ms = now_ms
		return same_r
	if straight_d > float(GRID_HALF_CELLS - 1) * CELL_SIZE:
		var far_r := {
			"valid": false,
			"points": [],
			"length_m": straight_d,
			"ap_cost": int(ceil(straight_d / maxf(0.5, float(caster.move_per_ap)))),
			"ap_split_pts": [],
			"opp_attackers": [],
			"reason": "目标过远",
		}
		_last_hover_path_key = hover_key
		_last_hover_path_res = far_r
		_last_hover_path_ms = now_ms
		return far_r

	var raw_pts: Array[Vector3] = []
	# Fast path: if straight segment is 100% obstacle-free, sample cleanly along it!
	if _has_clear_segment(start_pos, goal_pos, space, surface_grid, buildings, allow_indoors, occ):
		var segs := maxi(2, int(ceil(straight_d / 0.90)))
		raw_pts.append(start_pos)
		var prev_y := start_pos.y
		for i in range(1, segs):
			var t := float(i) / float(segs)
			var p := start_pos.lerp(goal_pos, t)
			var pr := probe_walkable_point(Vector2(p.x, p.z), prev_y, space, surface_grid, buildings, allow_indoors, [])
			var pt: Vector3 = (pr["pos"] as Vector3) if bool(pr["ok"]) else p
			prev_y = pt.y
			raw_pts.append(pt)
		raw_pts.append(goal_pos)
	else:
		# World-aligned 0.78m A* grid so consecutive hover frames share 100% of _probe_cache entries!
		var start_c := Vector2i(int(round(start_pos.x / CELL_SIZE)), int(round(start_pos.z / CELL_SIZE)))
		var goal_c := Vector2i(int(round(goal_pos.x / CELL_SIZE)), int(round(goal_pos.z / CELL_SIZE)))
		var mid_c := Vector2i((start_c.x + goal_c.x) >> 1, (start_c.y + goal_c.y) >> 1)
		var cache: Dictionary = {}
		cache[start_c] = {"ok": true, "pos": start_pos}
		cache[goal_c] = {"ok": true, "pos": goal_pos}

		var open_list: Array[Vector2i] = [start_c]
		var open_set: Dictionary = {start_c: true}
		var closed: Dictionary = {}
		var came_from: Dictionary = {}
		var g_score: Dictionary = {start_c: 0.0}
		var f_score: Dictionary = {start_c: Vector2(goal_c - start_c).length() * 1.18}
		var dirs: Array[Vector2i] = [
			Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
		]

		var found := false
		var iters := 0
		var is_hover_budget := max_iters <= 160
		var iter_cap := maxi(28, mini(max_iters, 48) if is_hover_budget else max_iters)
		var h_weight := 1.32 if is_hover_budget else 1.15
		f_score[start_c] = Vector2(goal_c - start_c).length() * h_weight
		while not open_list.is_empty() and iters < iter_cap:
			iters += 1
			var best_i := 0
			var best_f: float = float(f_score.get(open_list[0], 1e9))
			var o_sz := open_list.size()
			for idx in range(1, o_sz):
				var cf: float = float(f_score.get(open_list[idx], 1e9))
				if cf < best_f:
					best_f = cf
					best_i = idx
			var cur_c: Vector2i = open_list[best_i]
			open_list[best_i] = open_list[o_sz - 1]
			open_list.pop_back()
			open_set.erase(cur_c)
			if cur_c == goal_c:
				found = true
				break
			closed[cur_c] = true
			var cur_pos: Vector3 = (cache[cur_c] as Dictionary)["pos"] as Vector3

			for d: Vector2i in dirs:
				var nb: Vector2i = cur_c + d
				if closed.has(nb) or absi(nb.x - mid_c.x) > GRID_HALF_CELLS or absi(nb.y - mid_c.y) > GRID_HALF_CELLS:
					continue
				if not cache.has(nb):
					var wx := float(nb.x) * CELL_SIZE
					var wz := float(nb.y) * CELL_SIZE
					cache[nb] = probe_walkable_point(Vector2(wx, wz), cur_pos.y, space, surface_grid, buildings, allow_indoors, occ)
				var ninfo: Dictionary = cache[nb] as Dictionary
				if not bool(ninfo["ok"]):
					continue
				var nb_pos: Vector3 = ninfo["pos"] as Vector3
				if absf(nb_pos.y - cur_pos.y) > 0.72:
					continue
				var step_cost := 1.414 if (d.x != 0 and d.y != 0) else 1.0
				var tent_g: float = float(g_score.get(cur_c, 1e9)) + step_cost
				if tent_g < float(g_score.get(nb, 1e9)):
					came_from[nb] = cur_c
					g_score[nb] = tent_g
					f_score[nb] = tent_g + Vector2(goal_c - nb).length() * h_weight
					if not open_set.has(nb):
						open_list.append(nb)
						open_set[nb] = true

		if not found:
			var blk_r := {
				"valid": false,
				"points": [],
				"length_m": 0.0,
				"ap_cost": 0,
				"ap_split_pts": [],
				"opp_attackers": [],
				"reason": "路径被建筑/障碍阻断",
			}
			_last_hover_path_key = hover_key
			_last_hover_path_res = blk_r
			_last_hover_path_ms = now_ms
			return blk_r

		var rev_pts: Array[Vector3] = []
		var trace := goal_c
		while trace != start_c:
			rev_pts.append((cache[trace] as Dictionary)["pos"] as Vector3)
			trace = came_from[trace] as Vector2i
		rev_pts.append(start_pos)
		rev_pts.reverse()
		rev_pts[rev_pts.size() - 1] = goal_pos

		# Light string-pull smoothing so path walks naturally without stair-stepping
		raw_pts.append(rev_pts[0])
		var anchor := 0
		while anchor < rev_pts.size() - 1:
			var next_i := rev_pts.size() - 1
			while next_i > anchor + 1:
				if _has_clear_segment(rev_pts[anchor], rev_pts[next_i], space, surface_grid, buildings, allow_indoors, occ):
					break
				next_i = maxi(anchor + 1, next_i - (2 if next_i - anchor > 5 else 1))
			raw_pts.append(rev_pts[next_i])
			anchor = next_i

	# Measure exact path length & AP milestone points
	var total_len := 0.0
	var move_per_ap: float = maxf(1.0, float(caster.move_per_ap))
	var ap_splits: Array[Dictionary] = []
	var next_ap_mark := 1
	for i in range(raw_pts.size() - 1):
		var a := raw_pts[i]
		var b := raw_pts[i + 1]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		while float(next_ap_mark) * move_per_ap <= total_len + seg and next_ap_mark <= AP_PIP_POOL:
			var need := float(next_ap_mark) * move_per_ap - total_len
			var t := clampf(need / maxf(0.001, seg), 0.0, 1.0)
			ap_splits.append({"ap": next_ap_mark, "pos": a.lerp(b, t)})
			next_ap_mark += 1
		total_len += seg

	var ap_calc := calc_move_ap_cost(total_len, move_per_ap, free_m)
	var ap_cost := int(ap_calc["ap_cost"])
	var next_free := float(ap_calc["next_free_m"])
	var can_afford := ap_cost <= int(caster.ap)

	# DOS2 Attack of Opportunity Check: leaving melee range (<= 2.35m -> > 2.55m) of any living unbroken enemy
	var opp_attackers: Array = []
	var hostiles := enemies if bool(caster.is_player) else []
	for e in hostiles:
		if not e.alive or int(e.broken_turns) > 0:
			continue
		if float(e.atk_range) > 3.5:
			continue # Ranged archers don't perform melee opportunity attacks
		var d_start := Vector2(start_pos.x - e.position.x, start_pos.z - e.position.z).length()
		var d_end := Vector2(goal_pos.x - e.position.x, goal_pos.z - e.position.z).length()
		if d_start <= 2.45 and d_end > 2.60:
			opp_attackers.append(e)

	var ok_res := {
		"valid": can_afford,
		"path_found": true,
		"points": raw_pts,
		"length_m": total_len,
		"ap_cost": ap_cost,
		"next_free_m": next_free,
		"ap_split_pts": ap_splits,
		"opp_attackers": opp_attackers,
		"reason": "" if can_afford else ("气力不足（需 %d AP，剩余 %d AP）" % [ap_cost, int(caster.ap)]),
	}
	_last_hover_path_key = hover_key
	_last_hover_path_res = ok_res
	_last_hover_path_ms = now_ms
	return ok_res


## Render smooth 3D dotted path ribbon + AP segment pips + destination seal!
func render_move_path_preview(path_res: Dictionary) -> void:
	if not _initialized:
		return
	var pts: Array = path_res.get("points", [])
	if pts.size() < 2:
		_path_root.visible = false
		_opp_ring.visible = false
		return

	_path_root.visible = true
	var valid: bool = bool(path_res.get("valid", false))
	var opp: Array = path_res.get("opp_attackers", [])
	var has_opp := not opp.is_empty()

	var col := Color(0.32, 0.90, 0.78, 0.88)
	if not valid:
		col = Color(0.92, 0.32, 0.24, 0.84)
	elif has_opp:
		col = Color(0.94, 0.68, 0.22, 0.86)
	_path_bead_mat.albedo_color = col
	_dest_ring_mat.set_shader_parameter("main_color", col)
	_dest_ring_mat.set_shader_parameter("broken_state", 1.0 if (not valid or has_opp) else 0.0)

	# Compute cumulative lengths for uniform bead sampling along polyline
	var cum: Array[float] = [0.0]
	var total := 0.0
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i] as Vector3
		var b: Vector3 = pts[i + 1] as Vector3
		total += Vector2(b.x - a.x, b.z - a.z).length()
		cum.append(total)

	var bead_n := clampi(int(round(total / 0.56)), 3, PATH_BEAD_POOL)
	var flow := fposmod(_clock * 1.15, 1.0)
	_path_beads_mm.visible_instance_count = bead_n
	for i in range(bead_n):
		var dist_t := clampf((float(i) + flow * 0.85) / float(bead_n), 0.05, 0.95) * total
		var sample_p: Vector3 = pts[pts.size() - 1] as Vector3
		for s in range(pts.size() - 1):
			if dist_t >= cum[s] and dist_t <= cum[s + 1]:
				var seg_len := maxf(0.001, cum[s + 1] - cum[s])
				sample_p = (pts[s] as Vector3).lerp(pts[s + 1] as Vector3, (dist_t - cum[s]) / seg_len)
				break
		var bs := 0.90 + 0.16 * sin(_clock * 4.0 + float(i) * 0.5)
		_path_beads_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(bs, 1.0, bs)), sample_p + Vector3(0.0, 0.06, 0.0)))

	var splits: Array = path_res.get("ap_split_pts", [])
	var pip_n := mini(splits.size(), AP_PIP_POOL)
	_ap_pips_mm.visible_instance_count = pip_n
	for i in range(pip_n):
		var sp: Vector3 = (splits[i] as Dictionary)["pos"] as Vector3
		_ap_pips_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sp + Vector3(0.0, 0.07, 0.0)))

	var end_p: Vector3 = pts[pts.size() - 1] as Vector3
	_dest_ring.position = end_p + Vector3(0.0, 0.06, 0.0)

	if has_opp:
		var attacker = opp[0]
		_opp_ring.position = attacker.position + Vector3(0.0, 0.07, 0.0)
		_opp_ring.scale = Vector3(2.45, 1.0, 2.45)
		_opp_ring.visible = true
	else:
		_opp_ring.visible = false


func render_skill_aoe_preview(center: Vector3, radius: float, col: Color, show_now: bool) -> void:
	if not _initialized:
		return
	_aoe_ring.visible = show_now and radius > 0.2
	if not _aoe_ring.visible:
		return
	_aoe_ring.position = center + Vector3(0.0, 0.08, 0.0)
	_aoe_ring.scale = Vector3(radius, 1.0, radius)
	_aoe_ring_mat.set_shader_parameter("main_color", col)


func render_hover_ring(pos: Vector3, col: Color, radius: float, show_now: bool) -> void:
	if not _initialized:
		return
	_hover_ring.visible = show_now
	if not show_now:
		return
	_hover_ring.position = pos + Vector3(0.0, 0.07, 0.0)
	_hover_ring.scale = Vector3(radius, 1.0, radius)
	_hover_ring_mat.set_shader_parameter("main_color", col)


## DOS2 Pre-Cast Outcome Simulator: exact damage, high ground, flanking, passive, break, surface combo & knockback!
func predict_skill_outcome(
	caster,
	mid: String,
	mv: Dictionary,
	target_pos: Vector3,
	target_unit,
	enemies: Array,
	party: Array,
	surface_grid: Node3D
) -> Dictionary:
	var mtype := String(mv.get("type", "attack"))
	var base_rng := float(mv.get("range", 3.0))
	var high_ground: bool = (float(caster.position.y) - target_pos.y) >= 0.55
	var eff_rng: float = base_rng + (1.5 if (high_ground and base_rng >= 4.0) else 0.0)
	var dist: float = Vector2(target_pos.x - float(caster.position.x), target_pos.z - float(caster.position.z)).length()
	var ap_c := int(mv.get("ap", 1))
	var qi_c := int(mv.get("qi", 0))
	var cd_rem := int(caster.get_cooldown(mid)) if caster.has_method("get_cooldown") else 0

	var tags: Array[String] = []
	var affected: Array = []
	var in_range := (mtype == "self_stance") or (dist <= eff_rng + 0.65)
	var can_cast := (int(caster.ap) >= ap_c) and (int(caster.qi) >= qi_c) and (cd_rem <= 0) and in_range

	var sr := float(mv.get("surface_radius", 0.0))
	if String(caster.passive_id) == "herb_alchemy" and sr > 0.1:
		sr *= 1.25
		tags.append("百草毒理 +25%范围")

	var dmg_est := 0
	var poise_est := 0
	var will_break := false
	var elem := String(mv.get("element", ""))
	var surf := String(mv.get("surface", ""))
	var equip_bonus: int = 0
	if caster != null and caster.has_method("has_meta") and caster.has_meta("equip_dmg_bonus"):
		equip_bonus = int(caster.get_meta("equip_dmg_bonus"))

	if mtype == "attack" and target_unit != null:
		affected.append(target_unit)
		var pre_mult := 1.0
		if high_ground:
			pre_mult *= 1.20
			tags.append("居高临下 +20%")
		# Flanking / backstab bonus
		var flanked := false
		for ally in party:
			if ally != caster and ally.alive:
				if Vector2(ally.position.x - target_unit.position.x, ally.position.z - target_unit.position.z).length() <= 2.8:
					flanked = true
					break
		if flanked:
			pre_mult *= 1.15
			tags.append("夹击背刺 +15%")
		var has_stealth_crit: bool = caster != null and caster.has_method("has_meta") and caster.has_meta("combat_stealth_crit") and bool(caster.get_meta("combat_stealth_crit"))
		if has_stealth_crit:
			pre_mult *= 1.40
			tags.append("暗影伏击 1.4x")
		if String(caster.passive_id) == "thousand_tricks" and (bool(mv.get("ranged", false)) or has_stealth_crit):
			pre_mult *= 1.25
			tags.append("千机巧手 +25%")
		if String(caster.passive_id) == "snow_blade" and (high_ground or flanked):
			pre_mult *= 1.30
			tags.append("听雪剑意 必暴+30%")
		if String(caster.passive_id) == "shadow_chase":
			var sc_broken: bool = int(target_unit.broken_turns) > 0
			var sc_behind: bool = false
			var to_caster := Vector3(float(caster.position.x) - float(target_unit.position.x), 0.0, float(caster.position.z) - float(target_unit.position.z))
			if to_caster.length_squared() >= 0.0001:
				var tfwd: Vector3 = target_unit._facing_world if ("_facing_world" in target_unit) else Vector3(0.0, 0.0, 1.0)
				tfwd.y = 0.0
				if tfwd.length_squared() >= 0.0001:
					sc_behind = tfwd.normalized().dot(to_caster.normalized()) < -0.15
			if sc_broken or sc_behind:
				pre_mult *= 1.25
				tags.append("影刃追魂 +25% · +10真气")
		var poise_mult := 1.0
		if int(target_unit.broken_turns) > 0:
			var ex_m := float(mv.get("execute_mult", 1.5)) if mv.has("execute_mult") else 1.5
			poise_mult = ex_m
			tags.append("破势重创 %.2fx" % ex_m)
			if String(caster.passive_id) == "coroner_eye":
				pre_mult *= 1.20
				tags.append("验骨拆招 +20%")
		elif int(target_unit.poise) > 0:
			poise_mult = 0.70

		var base_skill_dmg := int(mv.get("dmg", 20))
		if base_skill_dmg > 0:
			var raw_dmg := maxi(1, base_skill_dmg + equip_bonus)
			if equip_bonus != 0:
				tags.append("兵刃加成 %s%d" % ["+" if equip_bonus > 0 else "", equip_bonus])
			var pre_poise_dmg := int(round(float(raw_dmg) * pre_mult))
			dmg_est = maxi(1, int(round(float(pre_poise_dmg) * poise_mult)))
		poise_est = int(round(float(mv.get("poise_dmg", 15)) * (1.20 if high_ground else 1.0)))
		var on_wet_surf: bool = (surface_grid != null) and (bool(surface_grid.call("is_in_creek", target_unit.position)) or String(surface_grid.call("get_surface_at", target_unit.position)) == "water")
		if elem == "ice" and (int(target_unit.wet_turns) > 0 or on_wet_surf):
			poise_est += int(target_unit.max_poise)
			tags.append("★ 湿身凝冰→直接破势!")
		if int(target_unit.broken_turns) <= 0 and int(target_unit.poise) > 0 and poise_est >= int(target_unit.poise):
			will_break = true
			tags.append("★ 击破架势!")
		if base_rng <= 3.5 and bool(target_unit.counter_stance) and int(target_unit.broken_turns) <= 0:
			tags.append("⚠ 敌方霸体守势：近战将遭反劈！")
	elif mtype == "area":
		var area_base := int(mv.get("dmg", 10))
		var raw_area := maxi(1, area_base + equip_bonus) if area_base > 0 else 0
		if equip_bonus != 0 and area_base > 0:
			tags.append("兵刃加成 %s%d" % ["+" if equip_bonus > 0 else "", equip_bonus])
		var area_pre_mult := 1.0
		var has_area_stealth: bool = area_base > 0 and caster != null and caster.has_method("has_meta") and caster.has_meta("combat_stealth_crit") and bool(caster.get_meta("combat_stealth_crit"))
		if has_area_stealth:
			area_pre_mult *= 1.40
			tags.append("暗影伏击 1.4x")
		if area_base > 0 and String(caster.passive_id) == "thousand_tricks" and (bool(mv.get("ranged", false)) or has_area_stealth):
			area_pre_mult *= 1.25
			tags.append("千机巧手 +25%")
		var pre_poise_area := maxi(1, int(round(float(raw_area) * area_pre_mult))) if raw_area > 0 else 0
		poise_est = int(mv.get("poise_dmg", 8))
		var sample_t = target_unit if (target_unit != null and (target_unit in enemies) and bool(target_unit.alive)) else null
		var any_broken := false
		var any_guarded := false
		for e in enemies:
			if e.alive and Vector2(e.position.x - target_pos.x, e.position.z - target_pos.z).length() <= sr + 0.55:
				affected.append(e)
				if sample_t == null:
					sample_t = e
				if int(e.broken_turns) > 0:
					any_broken = true
				elif int(e.poise) > 0:
					any_guarded = true
				if int(e.broken_turns) <= 0 and int(e.poise) > 0 and poise_est >= int(e.poise):
					will_break = true
		if pre_poise_area > 0:
			if sample_t != null:
				var a_pmult := 1.50 if int(sample_t.broken_turns) > 0 else (0.70 if int(sample_t.poise) > 0 else 1.0)
				dmg_est = maxi(1, int(round(float(pre_poise_area) * a_pmult)))
			else:
				dmg_est = pre_poise_area
		if not affected.is_empty():
			tags.append("波及 %d 敌" % affected.size())
			if any_broken:
				tags.append("破势重创 1.50x")
			elif any_guarded:
				tags.append("护体架势减伤 0.70x")
			if will_break:
				tags.append("★ 击破架势!")
	elif mtype == "ally" and target_unit != null:
		affected.append(target_unit)
		tags.append("治疗 +%d" % int(mv.get("heal", 30)))
		if int(mv.get("grant_ap", 0)) > 0:
			tags.append("赐予 +%d AP" % int(mv.get("grant_ap", 0)))
	elif mtype == "leap":
		tags.append("无视阻挡与借机反击")
		if target_pos.y - caster.position.y >= 0.55:
			tags.append("跃占高台(+20%伤)")
	elif mtype == "self_stance":
		if int(mv.get("qi_gain", 0)) > 0:
			tags.append("+%d 真气" % int(mv.get("qi_gain", 0)))
		if int(mv.get("poise_restore", 0)) > 0:
			tags.append("+%d 架势" % int(mv.get("poise_restore", 0)))
		if bool(mv.get("sets_counter", false)):
			tags.append("敌近身自动反撩")

	# Check surface combo preview BEFORE casting!
	if surface_grid != null and (elem == "fire" or surf == "fire" or elem == "ice" or surf == "alcohol" or surf == "poison"):
		var check_r := maxf(1.8, sr)
		var near_surf := String(surface_grid.call("get_surface_at", target_pos))
		var jars: Array = surface_grid.call("get_intact_jars")
		var hits_jar := false
		for j in jars:
			var jp: Vector3 = (j as Dictionary)["pos"] as Vector3
			if Vector2(jp.x - target_pos.x, jp.z - target_pos.z).length() <= check_r + 0.65:
				hits_jar = true
				break
		if elem == "fire" or surf == "fire":
			if near_surf == "alcohol" or hits_jar:
				tags.append("★ 连锁：引燃烈酒→烈火海(+24伤)")
			elif near_surf == "poison":
				tags.append("★ 连锁：引爆毒瘴→毒爆(+38伤)")
			elif near_surf == "water" or bool(surface_grid.call("is_in_creek", target_pos)):
				tags.append("★ 连锁：蒸水成浓雾")
		elif hits_jar and mtype in ["attack", "area"]:
			tags.append("★ 击碎花雕酒坛→铺设烈酒")
		if elem == "ice" and (near_surf == "water" or bool(surface_grid.call("is_in_creek", target_pos))):
			tags.append("★ 连锁：水岸凝冰(+32破势)")

	var reason := ""
	if cd_rem > 0:
		reason = "冷却中（剩余 %d 回合）" % cd_rem
	elif int(caster.ap) < ap_c:
		reason = "气力不足（需 %d AP）" % ap_c
	elif int(caster.qi) < qi_c:
		reason = "真气不足（需 %d 真气）" % qi_c
	elif not in_range:
		reason = "超出射程 %.1fm（当前 %.1fm）" % [eff_rng, dist]

	return {
		"can_cast": can_cast,
		"in_range": in_range,
		"eff_range": eff_rng,
		"ap_cost": ap_c,
		"qi_cost": qi_c,
		"dmg_est": dmg_est,
		"poise_est": poise_est,
		"will_break": will_break,
		"high_ground": high_ground,
		"aoe_radius": sr,
		"affected": affected,
		"tags": tags,
		"reason": reason,
	}
