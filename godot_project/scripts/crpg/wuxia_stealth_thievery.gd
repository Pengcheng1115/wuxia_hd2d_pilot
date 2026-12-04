extends Node3D
class_name WuxiaStealthThievery

## 《青溪寒刃》武侠 CRPG 潜行视线锥、直接暗影偷袭、妙手探囊窃取、与 20 处可交互世界箱匣/摸尸系统
## - 仅在潜行开启时渲染最多 10 具对象池化 3D 地面视线扇形锥（非潜行 0 绘制开销）
## - 完整射线遮挡（建筑墙体/货棚挡视线）+ 背后夹角判定（dot < -0.15）
## - 暗影偷袭 1.8x 暴击 + 60% 最大架势削减（归零即刻破势）；明面先手强袭 1.25x + 25% 架势削减
## - 20 处青溪渡真实坐标落地箱匣/酒桶/药柜/兵器架/密匣/荷包 + 敌方战败黄金摸尸信标

const MAX_CONES: int = 24
const CONE_MAX_DIST: float = 22.0
const ENEMY_VISION_RADIUS: float = 7.5
const ENEMY_VISION_HALF_DEG: float = 40.0 # 80 deg total arc
const NPC_VISION_RADIUS: float = 5.5
const NPC_VISION_HALF_DEG: float = 30.0 # 60 deg total arc
const SNEAK_MELEE_RANGE: float = 3.8
const PICKPOCKET_RANGE: float = 2.8
const LOS_RAY_HEIGHTS: Array[float] = [0.42, 0.90, 1.32]

var stealth_active: bool = false
var stealthed_units: Dictionary = {} # unit_id -> bool
var npc_pickpocket_alert: Dictionary = {} # unit_id -> int (persisted pickpocket alertness across modal close/reopen!)
var containers: Array[Dictionary] = []

var _cone_root: Node3D = null
var _cone_pool: Array[Dictionary] = []
var _active_cone_watchers: Array = []
var _enemy_cone_mesh: ArrayMesh = null
var _npc_cone_mesh: ArrayMesh = null
var _pulse_t: float = 0.0

var _containers_root: Node3D = null
var _corpse_beacons: Array[Dictionary] = []
var _cone_pool_ready: bool = false
var _last_active_building_id: String = ""
var _last_active_floor: int = 1
var _pending_world_container_states: Dictionary = {}
var _initial_container_defaults: Dictionary = {}

# Guaranteed anti-softlock death relic fallback map for Chapter 1 key NPCs
const KEY_NPC_DEATH_RELICS: Dictionary = {
	"liu_ruyan": [{"id": "clue_liu_letter", "qty": 1}],
	"hu_banxian": [{"id": "clue_hu_ledger", "qty": 1}, {"id": "key_pawnshop_vault", "qty": 1}],
	"liqi_assassin": [{"id": "clue_liqi_token", "qty": 1}],
	"liqi_assassin_npc": [{"id": "clue_liqi_token", "qty": 1}],
	"yan_tieyi": [{"id": "clue_yan_edict", "qty": 1}, {"id": "key_watergate_sluice", "qty": 1}],
	"yan_tieyi_npc": [{"id": "clue_yan_edict", "qty": 1}, {"id": "key_watergate_sluice", "qty": 1}],
	"yinjiuniang_npc": [{"id": "clue_yin_dagger_notes", "qty": 1}],
	"yinjiuniang": [{"id": "clue_yin_dagger_notes", "qty": 1}],
}


static func get_key_npc_death_relics(unit_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if KEY_NPC_DEATH_RELICS.has(unit_id):
		for entry_v in (KEY_NPC_DEATH_RELICS[unit_id] as Array):
			if entry_v is Dictionary:
				out.append((entry_v as Dictionary).duplicate(true))
	return out


func _ready() -> void:
	_ensure_cone_pool()


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.08)
	_pulse_t += dt
	# Gentle vertical bob on golden corpse loot beacons (0 cost if none exist)
	for cb: Dictionary in _corpse_beacons:
		var beacon = cb.get("beacon", null)
		if beacon != null and is_instance_valid(beacon):
			var base_y: float = float(cb.get("base_y", 0.55))
			(beacon as Node3D).position.y = base_y + sin(_pulse_t * 3.4) * 0.08
			(beacon as Node3D).rotation.y += dt * 1.4


# ======================== 3D POOLED VISION CONES ========================
func _ensure_cone_pool() -> void:
	if _cone_pool_ready:
		return
	_cone_pool_ready = true

	_enemy_cone_mesh = _build_fan_mesh(ENEMY_VISION_HALF_DEG, 22)
	_npc_cone_mesh = _build_fan_mesh(NPC_VISION_HALF_DEG, 18)

	_cone_root = Node3D.new()
	_cone_root.name = "StealthVisionConesRoot"
	_cone_root.visible = false
	add_child(_cone_root)

	for i in range(MAX_CONES):
		var mi := MeshInstance3D.new()
		mi.name = "VisionCone_%d" % i
		mi.mesh = _enemy_cone_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visible = false

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
		mat.render_priority = 3
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(0.95, 0.24, 0.16, 0.36)
		mi.material_override = mat

		_cone_root.add_child(mi)
		_cone_pool.append({
			"mesh_inst": mi,
			"mat": mat,
			"last_pos": Vector3(9999.0, 9999.0, 9999.0),
			"last_yaw": -999.0,
			"last_rad": -1.0,
			"last_half_deg": -1.0,
			"last_rebuild_t": -999.0,
			"last_watcher_id": "",
		})


func _build_fan_mesh(half_angle_deg: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad: float = deg_to_rad(half_angle_deg)
	var origin := Vector3.ZERO
	var col_center := Color(1.0, 0.36, 0.22, 0.92)
	var col_mid := Color(1.0, 0.56, 0.24, 0.52)
	var col_edge := Color(1.0, 0.72, 0.30, 0.18)
	var col_rim := Color(1.0, 0.32, 0.20, 0.85)

	# Inner fan (0.0 -> 0.86) + crisp glowing outer rim band (0.86 -> 1.00)
	for i in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-half_rad, half_rad, u0)
		var a1: float = lerpf(-half_rad, half_rad, u1)
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))

		var p_mid0 := d0 * 0.55
		var p_mid1 := d1 * 0.55
		var p_in0 := d0 * 0.92
		var p_in1 := d1 * 0.92
		var p_out0 := d0 * 1.00
		var p_out1 := d1 * 1.00

		# Core triangle
		st.set_color(col_center); st.add_vertex(origin)
		st.set_color(col_mid); st.add_vertex(p_mid0)
		st.set_color(col_mid); st.add_vertex(p_mid1)

		# Mid-to-outer soft gradient quad
		st.set_color(col_mid); st.add_vertex(p_mid0)
		st.set_color(col_edge); st.add_vertex(p_in0)
		st.set_color(col_edge); st.add_vertex(p_in1)

		st.set_color(col_mid); st.add_vertex(p_mid0)
		st.set_color(col_edge); st.add_vertex(p_in1)
		st.set_color(col_mid); st.add_vertex(p_mid1)

		# Crisp thin outer boundary arc
		st.set_color(col_rim); st.add_vertex(p_in0)
		st.set_color(col_rim); st.add_vertex(p_out0)
		st.set_color(col_rim); st.add_vertex(p_out1)

		st.set_color(col_rim); st.add_vertex(p_in0)
		st.set_color(col_rim); st.add_vertex(p_out1)
		st.set_color(col_rim); st.add_vertex(p_in1)

	return st.commit()


# ======================== STEALTH STATE & SPOTTING ========================
func is_unit_stealthed(unit) -> bool:
	if unit == null:
		return false
	return bool(stealthed_units.get(String(unit.unit_id), false))


func toggle_stealth(unit, all_watchers: Array = [], space: PhysicsDirectSpaceState3D = null) -> Dictionary:
	if unit == null:
		return {"active": false, "unit_id": "", "spotted_warning": false, "msg": "未指定潜行角色。"}
	var cur: bool = is_unit_stealthed(unit)
	return set_stealth(unit, not cur, all_watchers, space)


func set_stealth(unit, enable: bool, all_watchers: Array = [], space: PhysicsDirectSpaceState3D = null) -> Dictionary:
	_ensure_cone_pool()
	if unit == null:
		return {"active": false, "unit_id": "", "spotted_warning": false, "msg": "未指定角色。"}
	var uid: String = String(unit.unit_id)
	stealthed_units[uid] = enable
	if unit.has_method("set_stealth_visual"):
		unit.set_stealth_visual(enable)

	var any_on: bool = false
	for k in stealthed_units.keys():
		if bool(stealthed_units[k]):
			any_on = true
			break
	stealth_active = any_on

	if _cone_root != null:
		_cone_root.visible = stealth_active
		if not stealth_active:
			for slot: Dictionary in _cone_pool:
				(slot["mesh_inst"] as MeshInstance3D).visible = false

	var spotted_warning: bool = false
	var spotter_name: String = ""
	if enable and not all_watchers.is_empty():
		update_vision_cones(unit.position as Vector3, all_watchers, 0.0, space)
		var sp: Dictionary = check_spotted(unit.position as Vector3, all_watchers, space, unit)
		if bool(sp.get("spotted", false)):
			spotted_warning = true
			var spotter = sp.get("spotter", null)
			if spotter != null:
				spotter_name = String(spotter.display_name)

	var msg: String = ""
	if enable:
		if spotted_warning:
			msg = "%s俯身潜行，但正落入%s的视线范围，切忌轻举妄动！" % [String(unit.display_name), spotter_name]
		else:
			msg = "%s收敛气息遁入暗影（已显示周围戒备视线锥）。" % String(unit.display_name)
	else:
		msg = "%s起身解除潜行。" % String(unit.display_name)

	return {
		"active": enable,
		"stealth_active": stealth_active,
		"unit_id": uid,
		"spotted_warning": spotted_warning,
		"msg": msg,
	}


func clear_all_stealth(party: Array = []) -> void:
	for u in party:
		if u != null and is_instance_valid(u):
			stealthed_units[String(u.unit_id)] = false
			if u.has_method("set_stealth_visual"):
				u.set_stealth_visual(false)
	stealthed_units.clear()
	stealth_active = false
	if _cone_root != null:
		_cone_root.visible = false
	for slot: Dictionary in _cone_pool:
		(slot["mesh_inst"] as MeshInstance3D).visible = false


func get_unit_facing(u) -> Vector3:
	if u == null:
		return Vector3(0.0, 0.0, 1.0)
	var f_val = u.get("_facing_world")
	if f_val is Vector3:
		var fv: Vector3 = Vector3((f_val as Vector3).x, 0.0, (f_val as Vector3).z)
		if fv.length_squared() > 0.0001:
			return fv.normalized()
	return Vector3(0.0, 0.0, 1.0)


func get_watcher_vision_params(watcher) -> Dictionary:
	if watcher == null:
		return {"radius": NPC_VISION_RADIUS, "half_angle_deg": NPC_VISION_HALF_DEG, "is_enemy": false}
	var is_enemy: bool = (not bool(watcher.is_player)) and (not bool(watcher.is_npc))
	if is_enemy:
		return {
			"radius": ENEMY_VISION_RADIUS + (1.0 if bool(watcher.is_boss) else 0.0),
			"half_angle_deg": ENEMY_VISION_HALF_DEG,
			"is_enemy": true,
		}
	return {
		"radius": NPC_VISION_RADIUS,
		"half_angle_deg": NPC_VISION_HALF_DEG,
		"is_enemy": false,
	}


static func _is_over_canal_water(px: float, pz: float) -> bool:
	# 1. Chunk(0,0) Qingxi canal + inner embankment coping (abs(x) < 8.48), excluding 3 walkable bridges
	if absf(px) < 8.48:
		if absf(pz) <= 2.04:
			return false
		if absf(pz + 44.0) <= 2.00:
			return false
		if absf(pz - 44.0) <= 2.00:
			return false
		return true

	# 2. Chunk(1,0) Yanyu Flower-Boat Canal (X in [208.0, 232.0]), excluding North Bridge (Z=-44),
	#    Central Flower Boat Deck & East-West Gangplanks (Z in [-13.5, 13.5]), and South Watergate Bridge (Z=+44)
	if px > 208.0 and px < 232.0 and absf(pz) <= 108.0:
		if absf(pz) <= 13.5:
			return false
		if absf(pz + 44.0) <= 2.35:
			return false
		if absf(pz - 44.0) <= 2.35:
			return false
		return true

	return false


static func _eval_bridge_arch_y(px: float, pz: float) -> float:
	# Chunk(0,0) Qingxi Bridges
	if absf(px) <= 9.25:
		var t: float = clampf((px + 9.2) / 18.4, 0.0, 1.0)
		if absf(pz) <= 2.38:
			return 0.06 + sin(t * PI) * 1.55
		if absf(pz + 44.0) <= 2.28 or absf(pz - 44.0) <= 2.28:
			return 0.06 + sin(t * PI) * 0.72
	# Chunk(1,0) Yanyu Canal Bridges, Gangplanks & 1F Flower Boat Deck
	if px >= 207.5 and px <= 232.5:
		var ty: float = clampf((px - 207.5) / 25.0, 0.0, 1.0)
		if absf(pz + 44.0) <= 2.45:
			return 0.08 + sin(ty * PI) * 0.78
		if absf(pz - 44.0) <= 2.45:
			return 0.08 + sin(ty * PI) * 0.62
		if px >= 211.5 and px <= 228.5 and absf(pz) <= 13.5:
			return 0.30
		if absf(pz) <= 2.45:
			var edge_t: float = clampf(minf(px - 207.5, 232.5 - px) / 4.5, 0.0, 1.0)
			return lerpf(0.10, 0.30, edge_t)
	return -999.0


func _sample_ground_y(px: float, pz: float, ref_y: float, eff_space: PhysicsDirectSpaceState3D) -> float:
	var by: float = _eval_bridge_arch_y(px, pz)
	if by > -500.0 and absf(by - ref_y) <= 1.85:
		return by
	if eff_space != null:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(px, ref_y + 1.85, pz),
			Vector3(px, ref_y - 2.40, pz)
		)
		q.collision_mask = 1
		var hit: Dictionary = eff_space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			if hp.y > -0.30 and hp.y < ref_y + 1.65:
				return hp.y
	return maxf(0.08, ref_y)


func _build_clipped_cone_mesh(wp: Vector3, yaw: float, rad: float, half_angle_deg: float, eff_space: PhysicsDirectSpaceState3D) -> ArrayMesh:
	const RAY_SEGS: int = 48
	const RING_STEPS: int = 5
	const STEP_M: float = 0.65

	var half_rad: float = deg_to_rad(half_angle_deg)
	var ray_r: PackedFloat32Array = PackedFloat32Array()
	var ray_dx: PackedFloat32Array = PackedFloat32Array()
	var ray_dz: PackedFloat32Array = PackedFloat32Array()
	ray_r.resize(RAY_SEGS + 1)
	ray_dx.resize(RAY_SEGS + 1)
	ray_dz.resize(RAY_SEGS + 1)

	var start_in_water: bool = _is_over_canal_water(wp.x, wp.z)

	for i in range(RAY_SEGS + 1):
		var u: float = float(i) / float(RAY_SEGS)
		var ang: float = yaw + lerpf(-half_rad, half_rad, u)
		var dx: float = sin(ang)
		var dz: float = cos(ang)
		ray_dx[i] = dx
		ray_dz[i] = dz

		var r_max: float = rad
		# 1. High-resolution 3-height terrain-sloped physics occlusion (cleanly clips stone lantern pillars/pedestals, walls & bridge rails!)
		if eff_space != null:
			var end_x: float = wp.x + dx * rad
			var end_z: float = wp.z + dz * rad
			var end_g_y: float = _sample_ground_y(end_x, end_z, minf(wp.y, 0.15), eff_space)
			for h_off: float in LOS_RAY_HEIGHTS:
				var rf_p := Vector3(wp.x, wp.y + h_off, wp.z)
				var rt_p := Vector3(end_x, end_g_y + h_off, end_z)
				var rq := PhysicsRayQueryParameters3D.create(rf_p, rt_p)
				rq.collision_mask = 1
				var hit: Dictionary = eff_space.intersect_ray(rq)
				if not hit.is_empty():
					var hp: Vector3 = hit["position"] as Vector3
					var hit_d: float = Vector2(hp.x - wp.x, hp.z - wp.z).length()
					r_max = minf(r_max, maxf(0.28, hit_d - 0.14))

		# 2. Canal water boundary clip (step every 0.65m + 4-iter binary search so ZERO triangles ever cross onto water!)
		if not start_in_water:
			var prev_d: float = 0.0
			var d_cur: float = STEP_M
			while d_cur <= r_max + 0.001:
				var probe_d: float = minf(d_cur, r_max)
				var px: float = wp.x + dx * probe_d
				var pz: float = wp.z + dz * probe_d
				if _is_over_canal_water(px, pz):
					var lo: float = prev_d
					var hi: float = probe_d
					for _bi in range(4):
						var mid_d: float = (lo + hi) * 0.5
						if _is_over_canal_water(wp.x + dx * mid_d, wp.z + dz * mid_d):
							hi = mid_d
						else:
							lo = mid_d
					r_max = maxf(0.18, lo - 0.08)
					break
				prev_d = probe_d
				if probe_d >= r_max:
					break
				d_cur += STEP_M
		else:
			r_max = 0.0
		ray_r[i] = r_max

	# Smooth uniform-gradient vertex alpha (prevents harsh concentric banding stripes when cones overlap!)
	var ring_fracs: Array[float] = [0.0, 0.24, 0.48, 0.72, 0.93, 1.0]
	var ring_cols: Array[Color] = [
		Color(0.95, 0.30, 0.20, 0.52),
		Color(0.95, 0.34, 0.22, 0.44),
		Color(0.95, 0.38, 0.22, 0.36),
		Color(0.95, 0.42, 0.24, 0.28),
		Color(0.95, 0.44, 0.24, 0.22),
		Color(0.98, 0.26, 0.18, 0.84),
	]
	var col_rim_in := Color(0.98, 0.26, 0.18, 0.84)
	var col_rim_out := Color(0.98, 0.28, 0.18, 0.88)

	var grid: Array[Array] = []
	var origin_y: float = _sample_ground_y(wp.x, wp.z, wp.y, eff_space) + 0.072
	for i in range(RAY_SEGS + 1):
		var col_pts: Array[Vector3] = []
		var rmax_i: float = ray_r[i]
		var dx_i: float = ray_dx[i]
		var dz_i: float = ray_dz[i]
		for k in range(RING_STEPS + 1):
			var dist_k: float = rmax_i * ring_fracs[k]
			if k == 0 or dist_k < 0.001:
				col_pts.append(Vector3(0.0, origin_y, 0.0))
			else:
				var lx: float = dx_i * dist_k
				var lz: float = dz_i * dist_k
				var gy: float = _sample_ground_y(wp.x + lx, wp.z + lz, wp.y, eff_space) + 0.072
				col_pts.append(Vector3(lx, gy, lz))
		grid.append(col_pts)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(RAY_SEGS):
		var ra: float = ray_r[i]
		var rb: float = ray_r[i + 1]
		if ra <= 0.05 and rb <= 0.05:
			continue
		var pts_a: Array = grid[i]
		var pts_b: Array = grid[i + 1]
		# Inner translucent fill bands (k = 0 .. RING_STEPS - 2)
		for k in range(RING_STEPS - 1):
			var a0: Vector3 = pts_a[k] as Vector3
			var a1: Vector3 = pts_a[k + 1] as Vector3
			var b0: Vector3 = pts_b[k] as Vector3
			var b1: Vector3 = pts_b[k + 1] as Vector3
			var c0: Color = ring_cols[k]
			var c1: Color = ring_cols[k + 1]
			if k == 0:
				st.set_color(c0); st.add_vertex(a0)
				st.set_color(c1); st.add_vertex(a1)
				st.set_color(c1); st.add_vertex(b1)
			else:
				st.set_color(c0); st.add_vertex(a0)
				st.set_color(c1); st.add_vertex(a1)
				st.set_color(c1); st.add_vertex(b1)

				st.set_color(c0); st.add_vertex(a0)
				st.set_color(c1); st.add_vertex(b1)
				st.set_color(c0); st.add_vertex(b0)

		# Crisp thin vermilion boundary rim (0.92 -> 1.00)
		var r_a0: Vector3 = pts_a[RING_STEPS - 1] as Vector3
		var r_a1: Vector3 = pts_a[RING_STEPS] as Vector3
		var r_b0: Vector3 = pts_b[RING_STEPS - 1] as Vector3
		var r_b1: Vector3 = pts_b[RING_STEPS] as Vector3
		st.set_color(col_rim_in); st.add_vertex(r_a0)
		st.set_color(col_rim_out); st.add_vertex(r_a1)
		st.set_color(col_rim_out); st.add_vertex(r_b1)

		st.set_color(col_rim_in); st.add_vertex(r_a0)
		st.set_color(col_rim_out); st.add_vertex(r_b1)
		st.set_color(col_rim_in); st.add_vertex(r_b0)

	return st.commit()


func select_active_watchers(ref_pts: Array[Vector3], watchers: Array) -> Array[Dictionary]:
	# Shared priority filter used by BOTH update_vision_cones() and check_spotted() -> ZERO invisible-cone spotting!
	var cands: Array[Dictionary] = []
	for w in watchers:
		if w == null or not is_instance_valid(w) or not bool(w.alive):
			continue
		if bool(w.is_player):
			continue
		if w is Node3D and not (w as Node3D).visible:
			continue
		var wp: Vector3 = w.position as Vector3
		var d_xz: float = 9999.0
		for rp: Vector3 in ref_pts:
			d_xz = minf(d_xz, Vector2(wp.x - rp.x, wp.z - rp.z).length())
		if d_xz > CONE_MAX_DIST:
			continue
		var is_enemy: bool = not bool(w.is_npc)
		var vigilant_meta: bool = false
		if w.has_method("has_meta") and w.has_meta("vigilant"):
			vigilant_meta = bool(w.get_meta("vigilant"))
		if not is_enemy and not vigilant_meta and d_xz > 15.0:
			continue
		var sort_score: float = d_xz - (6.0 if is_enemy else 0.0)
		cands.append({"watcher": w, "dist": d_xz, "score": sort_score, "is_enemy": is_enemy})

	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)
	if cands.size() > MAX_CONES:
		cands.resize(MAX_CONES)
	return cands


func _is_los_occluded(wp: Vector3, target_pos: Vector3, space: PhysicsDirectSpaceState3D, ignore_unit = null, watcher = null) -> bool:
	# Uses the EXACT SAME 3 ray heights [0.42, 0.90, 1.32] as _build_clipped_cone_mesh() so crate/stall/lantern shadows match 100%!
	if space == null:
		return false
	for h_off: float in LOS_RAY_HEIGHTS:
		var rf := Vector3(wp.x, wp.y + h_off, wp.z)
		var rt := Vector3(target_pos.x, target_pos.y + h_off, target_pos.z)
		var query := PhysicsRayQueryParameters3D.create(rf, rt, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var collider = hit.get("collider", null)
			if collider != ignore_unit and collider != watcher:
				return true
	return false


func update_vision_cones(ref_pos: Vector3, watchers: Array, delta: float = 0.0, space: PhysicsDirectSpaceState3D = null, stealthed_positions: Array = []) -> void:
	_ensure_cone_pool()
	_pulse_t += delta
	if not stealth_active:
		_active_cone_watchers.clear()
		if _cone_root != null:
			_cone_root.visible = false
		for slot: Dictionary in _cone_pool:
			(slot["mesh_inst"] as MeshInstance3D).visible = false
		return

	if _cone_root != null:
		_cone_root.visible = true

	var eff_space: PhysicsDirectSpaceState3D = space
	if eff_space == null and is_inside_tree() and get_world_3d() != null:
		eff_space = get_world_3d().direct_space_state

	var ref_pts: Array[Vector3] = []
	for sp_raw in stealthed_positions:
		if sp_raw is Vector3:
			ref_pts.append(sp_raw as Vector3)
	if ref_pts.is_empty():
		ref_pts.append(ref_pos)

	var cands: Array[Dictionary] = select_active_watchers(ref_pts, watchers)
	_active_cone_watchers.clear()
	for cd: Dictionary in cands:
		_active_cone_watchers.append(cd["watcher"])

	var pulse: float = 0.88 + 0.12 * sin(_pulse_t * 3.2)
	var used: int = mini(MAX_CONES, cands.size())
	for i in range(MAX_CONES):
		var slot: Dictionary = _cone_pool[i]
		var mi: MeshInstance3D = slot["mesh_inst"] as MeshInstance3D
		var mat: StandardMaterial3D = slot["mat"] as StandardMaterial3D
		if i >= used:
			mi.visible = false
			continue
		var w = cands[i]["watcher"]
		var is_enemy: bool = bool(cands[i]["is_enemy"])
		var vp: Dictionary = get_watcher_vision_params(w)
		var rad: float = float(vp["radius"])
		var half_deg: float = float(vp["half_angle_deg"])
		var fwd: Vector3 = get_unit_facing(w)
		var wp: Vector3 = w.position as Vector3
		var yaw: float = atan2(fwd.x, fwd.z)
		var wid: String = String(w.unit_id)

		var last_pos: Vector3 = slot.get("last_pos", Vector3(9999.0, 9999.0, 9999.0)) as Vector3
		var last_yaw: float = float(slot.get("last_yaw", -999.0))
		var last_rad: float = float(slot.get("last_rad", -1.0))
		var last_hdeg: float = float(slot.get("last_half_deg", -1.0))
		var last_wid: String = String(slot.get("last_watcher_id", ""))
		var last_t: float = float(slot.get("last_rebuild_t", -999.0))
		var moved: bool = wp.distance_squared_to(last_pos) > 0.008 or absf(angle_difference(yaw, last_yaw)) > 0.025
		var changed_cfg: bool = (wid != last_wid) or absf(rad - last_rad) > 0.05 or absf(half_deg - last_hdeg) > 0.5
		var need_rebuild: bool = changed_cfg or (moved and (_pulse_t - last_t >= 0.10 or last_t < -100.0)) or (not mi.visible)

		if need_rebuild:
			mi.mesh = _build_clipped_cone_mesh(wp, yaw, rad, half_deg, eff_space)
			slot["last_pos"] = wp
			slot["last_yaw"] = yaw
			slot["last_rad"] = rad
			slot["last_half_deg"] = half_deg
			slot["last_watcher_id"] = wid
			slot["last_rebuild_t"] = _pulse_t

		# Tiny per-slot Y micro-offset eliminates Z-fighting banding stripes when two bridge cones overlap!
		mi.position = Vector3(wp.x, float(i) * 0.0042, wp.z)
		mi.rotation = Vector3.ZERO
		mi.scale = Vector3.ONE
		mi.visible = true

		# Restrained smooth alpha so overlapping cones stay clean without zebra banding!
		if is_enemy:
			mat.albedo_color = Color(0.92, 0.22, 0.16, 0.23 * pulse)
		else:
			mat.albedo_color = Color(0.90, 0.58, 0.20, 0.18 * pulse)


func check_spotted(actor_pos: Vector3, watchers: Array, space: PhysicsDirectSpaceState3D = null, ignore_unit = null) -> Dictionary:
	var best_spotter = null
	var best_dist: float = 9999.0
	var in_any_cone: bool = false

	# Strictly enforce identical watcher set & MAX_CONES cap as update_vision_cones() (0 invisible-cone spotting!)
	var eval_watchers: Array = []
	if stealth_active and not _active_cone_watchers.is_empty() and watchers.size() > 1:
		for aw in _active_cone_watchers:
			if aw in watchers:
				eval_watchers.append(aw)
	if eval_watchers.is_empty():
		var ref_arr: Array[Vector3] = [actor_pos]
		for cd: Dictionary in select_active_watchers(ref_arr, watchers):
			eval_watchers.append(cd["watcher"])

	for w in eval_watchers:
		if w == null or not is_instance_valid(w) or not bool(w.alive):
			continue
		if w == ignore_unit or bool(w.is_player):
			continue
		if w is Node3D and not (w as Node3D).visible:
			continue
		var wp: Vector3 = w.position as Vector3
		var diff := Vector3(actor_pos.x - wp.x, 0.0, actor_pos.z - wp.z)
		var dist: float = diff.length()
		var vp: Dictionary = get_watcher_vision_params(w)
		var radius: float = float(vp["radius"])
		if dist > radius or dist < 0.001:
			continue
		# Vertical floor separation check (e.g. 2F or underground cellar cannot spot ground floor!)
		if absf(actor_pos.y - wp.y) > 2.6:
			continue

		var fwd: Vector3 = get_unit_facing(w)
		var dir: Vector3 = diff / dist
		var cos_limit: float = cos(deg_to_rad(float(vp["half_angle_deg"])))
		if fwd.dot(dir) < cos_limit:
			continue

		# Unified 3-height physics LOS occlusion matching _build_clipped_cone_mesh() exactly!
		var occluded: bool = _is_los_occluded(wp, actor_pos, space, ignore_unit, w)

		if not occluded:
			in_any_cone = true
			if dist < best_dist:
				best_dist = dist
				best_spotter = w

	return {
		"spotted": best_spotter != null,
		"spotter": best_spotter,
		"dist": best_dist if best_spotter != null else -1.0,
		"in_cone": in_any_cone,
	}


func is_behind_target(actor_pos: Vector3, target) -> bool:
	if target == null:
		return false
	var tp: Vector3 = target.position as Vector3
	var to_actor := Vector3(actor_pos.x - tp.x, 0.0, actor_pos.z - tp.z)
	if to_actor.length_squared() < 0.0001:
		return false
	var fwd: Vector3 = get_unit_facing(target)
	return fwd.dot(to_actor.normalized()) < -0.15


# ======================== DIRECT SNEAK ATTACK / AMBUSH RESOLVER ========================
func can_sneak_attack(attacker, target, watchers: Array = [], space: PhysicsDirectSpaceState3D = null) -> Dictionary:
	if attacker == null or target == null or not bool(attacker.alive) or not bool(target.alive):
		return {
			"can_attack": false,
			"in_range": false,
			"needs_approach": false,
			"dist": 999.0,
			"is_stealthed": false,
			"is_behind": false,
			"qualifies_ambush": false,
			"mode": "none",
		}
	var ap: Vector3 = attacker.position as Vector3
	var tp: Vector3 = target.position as Vector3
	var dist: float = Vector2(ap.x - tp.x, ap.z - tp.z).length()
	var atk_r: float = maxf(SNEAK_MELEE_RANGE, float(attacker.atk_range))
	var in_range: bool = dist <= atk_r
	var stealthed: bool = is_unit_stealthed(attacker)
	var behind: bool = is_behind_target(ap, target)

	var watch_arr: Array = watchers if not watchers.is_empty() else [target]
	var spot_res: Dictionary = check_spotted(ap, watch_arr, space, attacker)
	var unspotted: bool = not bool(spot_res.get("spotted", false))
	var qualifies_ambush: bool = stealthed and (behind or unspotted)

	return {
		"can_attack": true,
		"in_range": in_range,
		"needs_approach": not in_range,
		"dist": dist,
		"is_stealthed": stealthed,
		"is_behind": behind,
		"unspotted": unspotted,
		"qualifies_ambush": qualifies_ambush,
		"mode": "ambush" if qualifies_ambush else "shaken",
	}


func execute_ambush_strike(attacker, target, is_stealthed: bool, is_behind: bool, combat_vfx = null, sfx = null) -> Dictionary:
	if attacker == null or target == null or not bool(attacker.alive) or not bool(target.alive):
		return {"mode": "none", "dmg": 0, "poise_shred": 0, "broke": false, "killed": false, "log": "目标已无法偷袭。"}

	var is_ambush: bool = is_stealthed
	var mode: String = "ambush" if is_ambush else "shaken"
	var dmg_mult: float = 1.8 if is_ambush else 1.25
	var poise_ratio: float = 0.60 if is_ambush else 0.25

	var dmg: int = maxi(1, int(round(float(attacker.base_dmg) * dmg_mult)))
	var poise_shred: int = maxi(1, int(round(float(target.max_poise) * poise_ratio)))

	# Break attacker stealth on strike
	if is_unit_stealthed(attacker):
		set_stealth(attacker, false)

	# Attack lunge & hit recoil animations
	if attacker.has_method("play_attack_lunge"):
		attacker.play_attack_lunge(target.position as Vector3, false)
	if target.has_method("play_hit_recoil"):
		target.play_hit_recoil(attacker.position as Vector3, is_ambush)

	# Apply exact ambush damage & poise shred (bypassing intact-poise 0.7x mitigation for true ambush impact!)
	target.hp = maxi(0, int(target.hp) - dmg)
	var broke: bool = false
	if int(target.broken_turns) <= 0:
		target.poise = maxi(0, int(target.poise) - poise_shred)
		if int(target.poise) <= 0:
			target.broken_turns = 1
			broke = true

	var killed: bool = false
	if int(target.hp) <= 0:
		target.alive = false
		killed = true
		if target is Node3D:
			(target as Node3D).visible = false
		target.set_physics_process(false)

	# Popups, VFX, and SFX
	var tp: Vector3 = target.position as Vector3
	var ap: Vector3 = attacker.position as Vector3
	var target_in_tree: bool = (target is Node) and (target as Node).is_inside_tree()
	if target_in_tree and target.has_method("spawn_popup"):
		if is_ambush:
			target.spawn_popup("暗影偷袭! -%d" % dmg, Color(1.0, 0.84, 0.26), 1.45)
		else:
			target.spawn_popup("先手强袭! -%d" % dmg, Color(1.0, 0.54, 0.24), 1.32)
		if broke:
			target.spawn_popup("破势!", Color(1.0, 0.84, 0.16), 1.55)
		if killed:
			target.spawn_popup("伏诛!", Color(1.0, 0.24, 0.18), 1.55)

	if combat_vfx != null:
		if is_ambush and combat_vfx.has_method("play_execute_cross"):
			combat_vfx.play_execute_cross(tp)
		elif combat_vfx.has_method("play_slash_arc"):
			combat_vfx.play_slash_arc(ap, tp, "blade", Color(1.0, 0.82, 0.36) if is_ambush else Color(0.95, 0.56, 0.28))
		if combat_vfx.has_method("play_hit_burst"):
			combat_vfx.play_hit_burst(tp, Color(1.0, 0.78, 0.26) if is_ambush else Color(1.0, 0.48, 0.24), broke, is_ambush)

	if sfx != null and sfx.has_method("play"):
		sfx.play("heavy_execute" if is_ambush else "blade_slash")
		if broke:
			sfx.play("poise_break")

	if target.has_method("refresh_status_label"):
		target.refresh_status_label()

	var pos_tag: String = "自背后" if is_behind else "趁其不备"
	var log_str: String = ""
	if is_ambush:
		log_str = "%s%s发动【暗影偷袭】！重创%s %d 点气血，震碎 %d 点架势%s！" % [
			String(attacker.display_name), pos_tag, String(target.display_name), dmg, poise_shred,
			"并当场破势" if broke else "",
		]
	else:
		log_str = "%s发动【先手强袭】突袭%s，造成 %d 点伤害、削减 %d 点架势%s！" % [
			String(attacker.display_name), String(target.display_name), dmg, poise_shred,
			"并触发破势" if broke else "",
		]

	return {
		"mode": mode,
		"dmg": dmg,
		"poise_shred": poise_shred,
		"broke": broke,
		"killed": killed,
		"log": log_str,
	}


# ======================== PICKPOCKET / THIEVERY ========================
static func _resolve_target_uid(target) -> String:
	if target == null:
		return ""
	if target is String:
		return String(target)
	if target is Object and "unit_id" in target:
		return String(target.unit_id)
	return str(target)


func get_pickpocket_used_alert(target) -> int:
	var uid: String = _resolve_target_uid(target)
	if uid.is_empty():
		return 0
	return int(npc_pickpocket_alert.get(uid, 0))


func set_pickpocket_used_alert(target, used: int) -> void:
	var uid: String = _resolve_target_uid(target)
	if uid.is_empty():
		return
	npc_pickpocket_alert[uid] = maxi(0, used)


func reset_pickpocket_alert(target = null) -> void:
	if target == null:
		npc_pickpocket_alert.clear()
		return
	var uid: String = _resolve_target_uid(target)
	if not uid.is_empty():
		npc_pickpocket_alert.erase(uid)


func get_thief_capacity(hero) -> int:
	if hero == null:
		return 12
	var qiaoshou: int = 4
	if hero.skills_crpg is Dictionary:
		qiaoshou = int((hero.skills_crpg as Dictionary).get("qiaoshou", 4))
	return 4 + qiaoshou * 2


func can_pickpocket(thief, target, watchers: Array = [], space: PhysicsDirectSpaceState3D = null) -> Dictionary:
	if thief == null or target == null or not bool(thief.alive) or not bool(target.alive):
		return {"ok": false, "dist": 999.0, "stealthed": false, "behind": false, "spotted_by_target": false, "reason": "目标无效。"}
	var ap: Vector3 = thief.position as Vector3
	var tp: Vector3 = target.position as Vector3
	var dist: float = Vector2(ap.x - tp.x, ap.z - tp.z).length()
	var stealthed: bool = is_unit_stealthed(thief)
	var behind: bool = is_behind_target(ap, target)

	if dist > PICKPOCKET_RANGE:
		return {
			"ok": false,
			"dist": dist,
			"stealthed": stealthed,
			"behind": behind,
			"spotted_by_target": false,
			"reason": "距离过远（需靠近至 %.1fm 内，当前 %.1fm）。" % [PICKPOCKET_RANGE, dist],
		}
	if not stealthed and not behind:
		return {
			"ok": false,
			"dist": dist,
			"stealthed": false,
			"behind": false,
			"spotted_by_target": false,
			"reason": "须先【潜行】或绕至目标背后方可妙手探囊。",
		}

	var self_spot: Dictionary = check_spotted(ap, [target], space, thief)
	if bool(self_spot.get("spotted", false)):
		return {
			"ok": false,
			"dist": dist,
			"stealthed": stealthed,
			"behind": behind,
			"spotted_by_target": true,
			"reason": "正被%s正面盯住，无法下手！" % String(target.display_name),
		}

	# Optional nearby witness warning (still allows opening modal, witness checked on steal!)
	var witness_spot: Dictionary = check_spotted(ap, watchers, space, thief) if not watchers.is_empty() else {"spotted": false, "spotter": null}
	return {
		"ok": true,
		"dist": dist,
		"stealthed": stealthed,
		"behind": behind,
		"spotted_by_target": false,
		"witness_warning": bool(witness_spot.get("spotted", false)),
		"reason": "",
	}


func attempt_steal_item(thief, target, item_entry: Dictionary, used_alert: int, items_db, watchers: Array = [], space: PhysicsDirectSpaceState3D = null) -> Dictionary:
	if thief == null or target == null or items_db == null:
		return {"ok": false, "caught": false, "witness": null, "used_alert": used_alert, "capacity": 12, "reason": "探囊目标无效。"}

	var cap: int = get_thief_capacity(thief)
	var is_silver: bool = bool(item_entry.get("is_silver", false))
	var item_id: String = String(item_entry.get("id", ""))
	var item_alert: int = int(item_entry.get("alert", 2 if is_silver else items_db.get_item_alert(item_id)))
	var next_alert: int = used_alert + item_alert

	# 1. Capacity check
	if next_alert > cap:
		set_pickpocket_used_alert(target, next_alert)
		return {
			"ok": false,
			"caught": true,
			"witness": target,
			"used_alert": next_alert,
			"capacity": cap,
			"stolen_item": item_entry,
			"reason": "探囊警觉值超出【巧手】上限（%d/%d），被%s当场捉住手腕！" % [next_alert, cap, String(target.display_name)],
		}

	# 2. Witness vision check (exclude thief; target itself only spots if thief is in front cone)
	if not watchers.is_empty():
		var spot_res: Dictionary = check_spotted(thief.position as Vector3, watchers, space, thief)
		if bool(spot_res.get("spotted", false)):
			var witness = spot_res.get("spotter", target)
			set_pickpocket_used_alert(target, next_alert)
			return {
				"ok": false,
				"caught": true,
				"witness": witness,
				"used_alert": next_alert,
				"capacity": cap,
				"stolen_item": item_entry,
				"reason": "行窃动作落入%s视线，被当场撞破！" % String(witness.display_name),
			}

	# 3. Transfer silently from target inventory to party bag / silver!
	var target_inv: Dictionary = items_db.get_or_init_unit_inventory(target)
	if is_silver:
		var amt: int = int(target_inv.get("silver", 0))
		if amt <= 0:
			return {"ok": false, "caught": false, "witness": null, "used_alert": used_alert, "capacity": cap, "reason": "对方钱袋已空。"}
		target_inv["silver"] = 0
		items_db.silver += amt
		set_pickpocket_used_alert(target, next_alert)
		return {
			"ok": true,
			"caught": false,
			"witness": null,
			"used_alert": next_alert,
			"capacity": cap,
			"stolen_item": {"is_silver": true, "amount": amt, "name": "碎银 %d 两" % amt},
			"msg": "%s神不知鬼不觉摸走%s的 %d 两碎银！" % [String(thief.display_name), String(target.display_name), amt],
		}

	var target_items: Array = target_inv.get("items", []) as Array
	var found_idx: int = -1
	for i in range(target_items.size()):
		var ti: Dictionary = target_items[i] as Dictionary
		if String(ti.get("id", "")) == item_id and not bool(ti.get("loot_only", false)) and int(ti.get("qty", 0)) > 0:
			found_idx = i
			break
	if found_idx < 0:
		return {"ok": false, "caught": false, "witness": null, "used_alert": used_alert, "capacity": cap, "reason": "该物已不在对方身上。"}

	var entry_ref: Dictionary = target_items[found_idx] as Dictionary
	entry_ref["qty"] = int(entry_ref.get("qty", 1)) - 1
	if int(entry_ref["qty"]) <= 0:
		target_items.remove_at(found_idx)

	items_db.add_item(item_id, 1, true)
	set_pickpocket_used_alert(target, next_alert)
	var iname: String = items_db.get_item_name(item_id)
	return {
		"ok": true,
		"caught": false,
		"witness": null,
		"used_alert": next_alert,
		"capacity": cap,
		"stolen_item": {"id": item_id, "qty": 1, "name": iname},
		"msg": "%s妙手空空，自%s怀中窃得【%s】！" % [String(thief.display_name), String(target.display_name), iname],
	}


# ======================== 20 WORLD INTERACTIVE CONTAINERS & CORPSE LOOT ========================
func spawn_world_containers(parent: Node3D, batcher, _items_db = null) -> void:
	containers.clear()
	_corpse_beacons.clear()
	if _containers_root != null and is_instance_valid(_containers_root):
		_containers_root.queue_free()

	_containers_root = Node3D.new()
	_containers_root.name = "WuxiaWorldContainers"
	if parent != null:
		parent.add_child(_containers_root)
	else:
		add_child(_containers_root)

	var mat_wood: Material = _resolve_mat(batcher, "wood")
	var mat_dark_wood: Material = _resolve_mat(batcher, "dark_wood")
	var mat_iron: Material = _resolve_mat(batcher, "iron")
	var mat_burlap: Material = _resolve_mat(batcher, "burlap")
	var mat_ceramic: Material = _resolve_mat(batcher, "ceramic")
	var mat_jade_glint: StandardMaterial3D = _make_glint_mat(Color(0.76, 0.62, 0.34), 0.14)
	var mat_gold_glint: StandardMaterial3D = _make_glint_mat(Color(0.84, 0.68, 0.34), 0.18)
	var mat_red_glint: StandardMaterial3D = _make_glint_mat(Color(0.78, 0.32, 0.24), 0.16)
	set_meta("_mat_wood", mat_wood)
	set_meta("_mat_dark_wood", mat_dark_wood)
	set_meta("_mat_iron", mat_iron)
	set_meta("_mat_burlap", mat_burlap)
	set_meta("_mat_ceramic", mat_ceramic)
	set_meta("_mat_gold_glint", mat_gold_glint)

	var specs: Array[Dictionary] = [
		{
			"id": "cnt_west_plaza_pouch", "name": "遗落碎银荷包", "kind": "pouch",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-19.0, 0.08, 8.6), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 14,
			"items": [{"id": "tool_lockpick", "qty": 1}, {"id": "con_osmanthus_cake", "qty": 1}],
		},
		{
			"id": "cnt_tea_pavilion_box", "name": "茶棚木食盒", "kind": "basket",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-16.0, 0.08, 11.4), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": true, "owner_id": "npc_hawker_tea1", "silver": 6,
			"items": [{"id": "con_songluo_tea", "qty": 2}, {"id": "con_osmanthus_cake", "qty": 1}, {"id": "misc_tea_brick", "qty": 1}],
		},
		{
			"id": "cnt_bridge_salt_chest", "name": "盐帮铁箍暗箱", "kind": "strongbox",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-10.5, 0.08, -3.8), "locked": true, "lock_dc": 5, "key_id": "key_salt_cellar",
			"is_private": true, "owner_id": "boss_cao", "silver": 28,
			"items": [{"id": "con_thunder_bomb", "qty": 1}, {"id": "arm_salt_leather", "qty": 1}, {"id": "misc_silver_ingot", "qty": 1}],
		},
		{
			"id": "cnt_wharf_smuggle_crate", "name": "码头走私盐货箱", "kind": "crate",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-12.2, 0.08, 22.6), "locked": true, "lock_dc": 6, "key_id": "key_salt_cellar",
			"is_private": true, "owner_id": "boss_cao", "silver": 35,
			"items": [{"id": "clue_wharf_manifest", "qty": 1}, {"id": "con_huadiao", "qty": 2}, {"id": "misc_silver_ingot", "qty": 1}],
		},
		{
			"id": "cnt_wharf_barrel", "name": "渡口失主木桶", "kind": "barrel",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-10.2, 0.08, 17.6), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 9,
			"items": [{"id": "con_jinchuang", "qty": 1}, {"id": "boot_straw_sandal", "qty": 1}],
		},
		{
			"id": "cnt_inn_wine_cask", "name": "醉月客栈花雕酒桶", "kind": "cask",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-35.2, 0.08, -7.2), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": true, "owner_id": "street_waiter", "silver": 0,
			"items": [{"id": "con_aged_wine", "qty": 2}, {"id": "con_huadiao", "qty": 2}],
		},
		{
			"id": "cnt_inn_lobby_strongbox", "name": "客栈账房铁钱匣", "kind": "strongbox",
			"building_id": "inn_drunken_moon", "floor_idx": 1,
			"pos": Vector3(-42.8, 0.08, -16.8), "locked": true, "lock_dc": 7, "key_id": "",
			"is_private": true, "owner_id": "innkeeper_sun", "silver": 46,
			"items": [{"id": "misc_abacus", "qty": 1}, {"id": "misc_jade_hairpin", "qty": 1}],
		},
		{
			"id": "cnt_inn_2f_chest", "name": "醉月二楼密客漆匣", "kind": "strongbox",
			"building_id": "inn_drunken_moon", "floor_idx": 2,
			"pos": Vector3(-35.2, 3.72, -23.6), "locked": true, "lock_dc": 7, "key_id": "",
			"is_private": true, "owner_id": "innkeeper_sun", "silver": 32,
			"items": [{"id": "con_smoke_bomb", "qty": 2}, {"id": "trk_silver_compass", "qty": 1}],
		},
		{
			"id": "cnt_herb_drawer", "name": "济世药铺百草药柜", "kind": "drawer",
			"building_id": "apothecary_cellar", "floor_idx": 1,
			"pos": Vector3(-38.5, 0.08, 17.2), "locked": true, "lock_dc": 5, "key_id": "key_herb_cellar",
			"is_private": true, "owner_id": "apothecary_chen", "silver": 12,
			"items": [{"id": "con_yulu_pill", "qty": 1}, {"id": "con_jinchuang", "qty": 2}, {"id": "con_antidote_powder", "qty": 2}],
		},
		{
			"id": "cnt_cellar_secret_box", "name": "地下私盐秘匣", "kind": "strongbox",
			"building_id": "apothecary_cellar", "floor_idx": -1,
			"pos": Vector3(-34.6, -3.32, 22.4), "locked": true, "lock_dc": 8, "key_id": "key_salt_cellar",
			"is_private": true, "owner_id": "boss_cao", "silver": 68,
			"items": [{"id": "trk_hanya_scroll", "qty": 1}, {"id": "con_thunder_bomb", "qty": 2}, {"id": "misc_silver_ingot", "qty": 2}],
		},
		{
			"id": "cnt_wuguan_weapon_rack", "name": "清风武馆演武兵架", "kind": "rack",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(33.2, 0.08, -14.8), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": true, "owner_id": "master_zhou", "silver": 0,
			"items": [{"id": "wpn_bamboo_staff", "qty": 1}, {"id": "boot_wuguan_cloth", "qty": 1}, {"id": "con_jinchuang", "qty": 1}],
		},
		{
			"id": "cnt_wuguan_hall_trunk", "name": "武馆正堂秘藏铁箱", "kind": "strongbox",
			"building_id": "wuguan_qingfeng", "floor_idx": 1,
			"pos": Vector3(44.0, 0.08, -25.2), "locked": true, "lock_dc": 6, "key_id": "",
			"is_private": true, "owner_id": "master_zhou", "silver": 30,
			"items": [{"id": "trk_iron_ring", "qty": 1}, {"id": "con_yulu_pill", "qty": 1}],
		},
		{
			"id": "cnt_east_noodle_basket", "name": "东岸面棚调料竹筐", "kind": "basket",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(16.8, 0.08, 9.6), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": true, "owner_id": "npc_hawker_east2", "silver": 5,
			"items": [{"id": "con_qingxi_noodle", "qty": 2}, {"id": "con_soup_bun", "qty": 1}],
		},
		{
			"id": "cnt_east_plaza_sack", "name": "东广场遗弃行囊", "kind": "pouch",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(12.2, 0.08, -4.4), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 12,
			"items": [{"id": "tool_lockpick", "qty": 2}, {"id": "con_poison_dart", "qty": 1}],
		},
		{
			"id": "cnt_salt_warehouse_chest", "name": "九幽盐栈重锁货匣", "kind": "strongbox",
			"building_id": "salt_warehouse_east", "floor_idx": 1,
			"pos": Vector3(41.5, 0.08, 19.0), "locked": true, "lock_dc": 7, "key_id": "key_salt_cellar",
			"is_private": true, "owner_id": "boss_cao", "silver": 55,
			"items": [{"id": "arm_chain_vest", "qty": 1}, {"id": "con_thunder_bomb", "qty": 1}],
		},
		{
			"id": "cnt_smithy_anvil_box", "name": "铁坊淬火工具箱", "kind": "chest",
			"building_id": "smithy_qingxi", "floor_idx": 1,
			"pos": Vector3(-65.0, 0.08, -14.2), "locked": true, "lock_dc": 5, "key_id": "",
			"is_private": true, "owner_id": "blacksmith_zhao", "silver": 15,
			"items": [{"id": "wpn_willow_blade", "qty": 1}, {"id": "tool_lockpick", "qty": 2}],
		},
		{
			"id": "cnt_escort_old_trunk", "name": "沈记旧镖局焦木铁箱", "kind": "strongbox",
			"building_id": "escort_agency_old", "floor_idx": 1,
			"pos": Vector3(-66.5, 0.08, 17.5), "locked": true, "lock_dc": 5, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 24,
			"items": [{"id": "boot_cloud_step", "qty": 1}, {"id": "trk_coroner_lantern", "qty": 1}],
		},
		{
			"id": "cnt_notice_post_satchel", "name": "告示亭暗藏信袋", "kind": "pouch",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-26.2, 0.08, -5.8), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 8,
			"items": [{"id": "tool_lockpick", "qty": 1}, {"id": "con_smoke_bomb", "qty": 1}],
		},
		{
			"id": "cnt_north_bank_basket", "name": "北岸芦苇鱼篓", "kind": "basket",
			"building_id": "", "floor_idx": 0,
			"pos": Vector3(-10.4, 0.08, -13.6), "locked": false, "lock_dc": 0, "key_id": "",
			"is_private": false, "owner_id": "", "silver": 4,
			"items": [{"id": "misc_fresh_carp", "qty": 2}, {"id": "wpn_fish_fillet_knife", "qty": 1}],
		},
		{
			"id": "cnt_silk_shop_coffer", "name": "锦绣绸庄妆奁木匣", "kind": "chest",
			"building_id": "silk_emporium", "floor_idx": 1,
			"pos": Vector3(43.5, 0.08, 56.0), "locked": true, "lock_dc": 6, "key_id": "",
			"is_private": true, "owner_id": "npc_artisan_silk", "silver": 38,
			"items": [{"id": "arm_silk_gown", "qty": 1}, {"id": "misc_jade_hairpin", "qty": 1}, {"id": "misc_silk_bolt", "qty": 1}],
		},
	]

	for s: Dictionary in specs:
		var node := Node3D.new()
		node.name = "Container_" + String(s["id"])
		node.position = s["pos"] as Vector3
		_containers_root.add_child(node)

		var kind: String = String(s["kind"])
		var glint_mat: StandardMaterial3D = mat_gold_glint if kind == "strongbox" else (mat_red_glint if bool(s["is_private"]) else mat_jade_glint)
		var glint_mesh: MeshInstance3D = _build_container_visual(node, kind, mat_wood, mat_dark_wood, mat_iron, mat_burlap, mat_ceramic, glint_mat)

		var cdict: Dictionary = {
			"id": String(s["id"]),
			"name": String(s["name"]),
			"kind": kind,
			"building_id": String(s.get("building_id", "")),
			"floor_idx": int(s.get("floor_idx", 0)),
			"floor_visible": true,
			"pos": s["pos"] as Vector3,
			"locked": bool(s["locked"]),
			"lock_dc": int(s["lock_dc"]),
			"key_id": String(s["key_id"]),
			"is_private": bool(s["is_private"]),
			"owner_id": String(s["owner_id"]),
			"items": (s["items"] as Array).duplicate(true),
			"silver": int(s["silver"]),
			"opened": false,
			"node": node,
			"glint_mesh": glint_mesh,
		}
		_initial_container_defaults[String(s["id"])] = {
			"locked": bool(s["locked"]),
			"opened": false,
			"silver": int(s["silver"]),
			"items": (s["items"] as Array).duplicate(true),
		}
		containers.append(cdict)

	# Immediately hide 2F & underground cellar containers on spawn (outdoors by default!)
	sync_container_visibility("", 1)


func append_world_containers(defs: Array, parent: Node3D = null, batcher = null, _items_db = null) -> int:
	if defs.is_empty():
		return 0
	if _containers_root == null or not is_instance_valid(_containers_root):
		_containers_root = Node3D.new()
		_containers_root.name = "WuxiaWorldContainers"
		if parent != null:
			parent.add_child(_containers_root)
		else:
			add_child(_containers_root)

	var mat_wood: Material = get_meta("_mat_wood", _resolve_mat(batcher, "wood")) as Material
	var mat_dark_wood: Material = get_meta("_mat_dark_wood", _resolve_mat(batcher, "dark_wood")) as Material
	var mat_iron: Material = get_meta("_mat_iron", _resolve_mat(batcher, "iron")) as Material
	var mat_burlap: Material = get_meta("_mat_burlap", _resolve_mat(batcher, "burlap")) as Material
	var mat_ceramic: Material = get_meta("_mat_ceramic", _resolve_mat(batcher, "ceramic")) as Material
	var mat_jade_glint: StandardMaterial3D = _make_glint_mat(Color(0.76, 0.62, 0.34), 0.14)
	var mat_gold_glint: StandardMaterial3D = get_meta("_mat_gold_glint", _make_glint_mat(Color(0.84, 0.68, 0.34), 0.18)) as StandardMaterial3D
	var mat_red_glint: StandardMaterial3D = _make_glint_mat(Color(0.78, 0.32, 0.24), 0.16)

	var existing_ids: Dictionary = {}
	for ex: Dictionary in containers:
		existing_ids[String(ex.get("id", ""))] = true

	var added: int = 0
	for raw_def in defs:
		if not (raw_def is Dictionary):
			continue
		var s: Dictionary = raw_def as Dictionary
		var cid: String = String(s.get("id", ""))
		if cid.is_empty() or existing_ids.has(cid):
			continue
		existing_ids[cid] = true

		var pos_v := Vector3.ZERO
		var raw_pos = s.get("pos", Vector3.ZERO)
		if raw_pos is Vector3:
			pos_v = raw_pos as Vector3
		elif raw_pos is Array and (raw_pos as Array).size() >= 3:
			var pa: Array = raw_pos as Array
			pos_v = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))

		var bid: String = String(s.get("building_id", ""))
		var fl_idx: int = int(s.get("floor_idx", 0))
		if not s.has("building_id"):
			var inferred := _infer_corpse_location_tag(pos_v)
			bid = String(inferred.get("building_id", ""))
			fl_idx = int(inferred.get("floor_idx", 0))

		var node := Node3D.new()
		node.name = "Container_" + cid
		node.position = pos_v
		_containers_root.add_child(node)

		var kind: String = String(s.get("kind", "strongbox"))
		var is_priv: bool = bool(s.get("is_private", false))
		var glint_mat: StandardMaterial3D = mat_gold_glint if kind == "strongbox" else (mat_red_glint if is_priv else mat_jade_glint)
		var glint_mesh: MeshInstance3D = _build_container_visual(node, kind, mat_wood, mat_dark_wood, mat_iron, mat_burlap, mat_ceramic, glint_mat)

		var items_copy: Array = []
		for it_v in s.get("items", []):
			if it_v is Dictionary:
				var it: Dictionary = it_v as Dictionary
				var q: int = int(it.get("qty", 1))
				if q > 0 and not String(it.get("id", "")).is_empty():
					items_copy.append({"id": String(it["id"]), "qty": q})

		var cdict: Dictionary = {
			"id": cid,
			"name": String(s.get("name", cid)),
			"kind": kind,
			"building_id": bid,
			"floor_idx": fl_idx,
			"floor_visible": true,
			"pos": pos_v,
			"locked": bool(s.get("locked", false)),
			"lock_dc": int(s.get("lock_dc", 0)),
			"key_id": String(s.get("key_id", "")),
			"is_private": is_priv,
			"owner_id": String(s.get("owner_id", "")),
			"items": items_copy,
			"silver": int(s.get("silver", 0)),
			"opened": false,
			"node": node,
			"glint_mesh": glint_mesh,
		}

		_initial_container_defaults[cid] = {
			"locked": bool(cdict["locked"]),
			"opened": false,
			"silver": int(cdict["silver"]),
			"items": (cdict["items"] as Array).duplicate(true),
		}
		# Apply pending deserialized state if save was loaded before this chunk mounted!
		if _pending_world_container_states.has(cid):
			var sc: Dictionary = _pending_world_container_states[cid] as Dictionary
			_apply_saved_container_dict(cdict, sc)
			_pending_world_container_states.erase(cid)

		containers.append(cdict)
		added += 1

	sync_container_visibility(_last_active_building_id, _last_active_floor)
	return added


func sync_container_visibility(active_building_id: String, active_floor: int) -> void:
	var norm_bid: String = "inn_drunken_moon" if active_building_id == "inn_zuiyue" else active_building_id
	_last_active_building_id = norm_bid
	_last_active_floor = active_floor
	for c: Dictionary in containers:
		var c_bid: String = String(c.get("building_id", ""))
		var c_fl: int = int(c.get("floor_idx", 0))
		var vis: bool = true
		if c_fl == -1:
			# Underground cellar container or corpse loot: visible ONLY when inside cellar floor (-1)!
			vis = (active_floor == -1) and (norm_bid.is_empty() or norm_bid == c_bid or c_bid.is_empty())
		elif c_fl >= 2:
			# 2F container or corpse loot: visible ONLY when inside that building on 2F (active_floor == 2)!
			vis = (not norm_bid.is_empty()) and (norm_bid == c_bid or c_bid.is_empty()) and (active_floor >= 2)
		elif not c_bid.is_empty():
			# 1F indoor container or corpse loot: visible when inside that building on 1F (active_floor == 1 or 0), hidden outdoors/2F/cellar!
			vis = (norm_bid == c_bid) and (active_floor == 1 or active_floor == 0)
		else:
			# Outdoor ground container/corpse: visible everywhere except deep underground cellar (-1)
			vis = (active_floor != -1)

		c["floor_visible"] = vis
		var nd = c.get("node", null)
		if nd != null and is_instance_valid(nd) and nd is Node3D:
			(nd as Node3D).visible = vis


func _infer_corpse_location_tag(pos: Vector3, cutaway_buildings: Array = []) -> Dictionary:
	if pos.y < -1.4:
		return {"building_id": "apothecary_cellar", "floor_idx": -1, "area_tag": "济世药铺·地下盐窖"}
	for cb_v in cutaway_buildings:
		if not (cb_v is Dictionary):
			continue
		var cb: Dictionary = cb_v as Dictionary
		var bid := String(cb.get("id", ""))
		if bid.is_empty() or not cb.has("local_inner_rect") or not cb.has("root_inv_xf"):
			continue
		var lp: Vector3 = (cb["root_inv_xf"] as Transform3D) * pos
		var lir: Rect2 = cb["local_inner_rect"] as Rect2
		if lir.grow(0.35).has_point(Vector2(lp.x, lp.z)):
			var f2_y: float = float(cb.get("floor_2f_y", -999.0))
			var fl := 2 if (f2_y > 0.5 and pos.y >= f2_y - 0.85) else 1
			return {"building_id": bid, "floor_idx": fl, "area_tag": _format_building_area_tag(bid, fl, pos)}
	# Chunk(1,0) Yanyu Flower-Boat Town coordinate fallbacks
	if pos.x >= 211.5 and pos.x <= 228.5 and pos.z >= -13.5 and pos.z <= 13.5:
		if pos.y >= 2.6:
			return {"building_id": "yanyu_flower_boat", "floor_idx": 2, "area_tag": "烟雨画舫渡·听月画舫 2F"}
		return {"building_id": "yanyu_flower_boat", "floor_idx": 1, "area_tag": "烟雨画舫渡·听月画舫 1F"}
	if pos.x >= 174.5 and pos.x <= 193.5 and pos.z >= -27.5 and pos.z <= -12.5:
		return {"building_id": "yanyu_black_pawnshop", "floor_idx": 1, "area_tag": "烟雨画舫渡·无影当行"}
	if pos.x >= 240.5 and pos.x <= 259.5 and pos.z >= 34.5 and pos.z <= 49.5:
		return {"building_id": "yanyu_watergate_hall", "floor_idx": 1, "area_tag": "烟雨画舫渡·九渡总闸房"}
	if pos.x >= 110.0:
		return {"building_id": "", "floor_idx": 0, "area_tag": "烟雨画舫渡·水街"}
	# Chunk(0,0) Qingxi Town coordinate fallbacks
	if pos.y > 2.2 and pos.x >= -54.0 and pos.x <= -28.0 and pos.z >= -28.0 and pos.z <= -8.0:
		return {"building_id": "inn_drunken_moon", "floor_idx": 2, "area_tag": "青溪渡·醉月客栈 2F"}
	if pos.x >= -52.5 and pos.x <= -29.5 and pos.z >= -26.0 and pos.z <= -10.0:
		return {"building_id": "inn_drunken_moon", "floor_idx": 1, "area_tag": "青溪渡·醉月客栈 1F"}
	if pos.x >= -50.5 and pos.x <= -31.5 and pos.z >= 10.5 and pos.z <= 27.5:
		return {"building_id": "apothecary_cellar", "floor_idx": 1, "area_tag": "青溪渡·济世药铺"}
	if pos.x >= 31.5 and pos.x <= 56.5 and pos.z >= -34.0 and pos.z <= -20.0:
		return {"building_id": "wuguan_qingfeng", "floor_idx": 1, "area_tag": "青溪渡·清风武馆"}
	return {"building_id": "", "floor_idx": 0, "area_tag": "青溪渡·街坊"}


static func _format_building_area_tag(bid: String, fl: int, pos: Vector3) -> String:
	match bid:
		"yanyu_flower_boat":
			return "烟雨画舫渡·听月画舫 %dF" % fl
		"yanyu_black_pawnshop":
			return "烟雨画舫渡·无影当行"
		"yanyu_watergate_hall":
			return "烟雨画舫渡·九渡总闸房"
		"yanyu_rain_teahouse":
			return "烟雨画舫渡·烟雨茶楼"
		"yanyu_boatyard":
			return "烟雨画舫渡·运河修船坊"
		"yanyu_silk_pavilion":
			return "烟雨画舫渡·红袖坊"
		"yanyu_east_inn":
			return "烟雨画舫渡·东岸临江驿舍"
		"inn_drunken_moon", "inn_zuiyue":
			return "青溪渡·醉月客栈 %dF" % fl
		"apothecary_cellar":
			return "青溪渡·济世药铺"
		"wuguan_qingfeng":
			return "青溪渡·清风武馆"
		_:
			return "烟雨画舫渡·水街" if pos.x >= 110.0 else "青溪渡·街坊"


func spawn_corpse_loot(unit, loot_dict: Dictionary, cutaway_buildings: Array = []) -> Dictionary:
	if unit == null:
		return {}
	var uid: String = String(unit.unit_id)
	var pos: Vector3 = Vector3((unit.position as Vector3).x, (unit.position as Vector3).y + 0.06, (unit.position as Vector3).z)
	var cid: String = "corpse_" + uid
	var loc_tag := _infer_corpse_location_tag(pos, cutaway_buildings)

	var merged_items: Array = []
	var seen_ids: Dictionary = {}
	for it_v in (loot_dict.get("items", []) as Array):
		if it_v is Dictionary:
			var it: Dictionary = (it_v as Dictionary).duplicate(true)
			var iid := String(it.get("id", ""))
			if not iid.is_empty() and int(it.get("qty", 0)) > 0:
				merged_items.append(it)
				seen_ids[iid] = true
	if KEY_NPC_DEATH_RELICS.has(uid):
		for rel_v in (KEY_NPC_DEATH_RELICS[uid] as Array):
			if rel_v is Dictionary:
				var rel: Dictionary = rel_v as Dictionary
				var rid := String(rel.get("id", ""))
				if not rid.is_empty() and not seen_ids.has(rid):
					merged_items.append(rel.duplicate(true))
					seen_ids[rid] = true

	return _spawn_corpse_loot_raw(
		cid,
		String(loot_dict.get("name", "%s的遗物" % String(unit.display_name))),
		pos,
		String(loc_tag["building_id"]),
		int(loc_tag["floor_idx"]),
		int(loot_dict.get("silver", 0)),
		merged_items
	)


func _spawn_corpse_loot_raw(cid: String, cname: String, pos: Vector3, bid: String, fl_idx: int, silver_amt: int, items_list: Array) -> Dictionary:
	if items_list.is_empty() and silver_amt <= 0:
		return {}
	# Avoid duplicating existing corpse container with same id
	for ex: Dictionary in containers:
		if String(ex.get("id", "")) == cid:
			return ex

	if _containers_root == null or not is_instance_valid(_containers_root):
		_containers_root = Node3D.new()
		_containers_root.name = "WuxiaWorldContainers"
		add_child(_containers_root)

	var node := Node3D.new()
	node.name = "CorpseLoot_" + cid
	node.position = pos
	_containers_root.add_child(node)

	# Authentic textured Jiangnan cloth satchel & iron-clasped scroll pack (replaces flat blocky cubes!)
	var mw: Material = get_meta("_mat_wood", _make_solid_fallback(Color(0.38, 0.26, 0.16), 0.82)) as Material
	var mdw: Material = get_meta("_mat_dark_wood", _make_solid_fallback(Color(0.24, 0.16, 0.11), 0.85)) as Material
	var mir: Material = get_meta("_mat_iron", _make_solid_fallback(Color(0.32, 0.35, 0.38), 0.45)) as Material
	var mbu: Material = get_meta("_mat_burlap", _make_solid_fallback(Color(0.56, 0.46, 0.32), 0.88)) as Material
	var mce: Material = get_meta("_mat_ceramic", _make_solid_fallback(Color(0.42, 0.28, 0.22), 0.60)) as Material
	var mgl: StandardMaterial3D = get_meta("_mat_gold_glint", _make_glint_mat(Color(0.88, 0.72, 0.36), 0.32)) as StandardMaterial3D
	var beacon: MeshInstance3D = _build_container_visual(node, "pouch", mw, mdw, mir, mbu, mce, mgl)
	if beacon != null:
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_corpse_beacons.append({"beacon": beacon, "base_y": beacon.position.y})

	var cdict: Dictionary = {
		"id": cid,
		"name": cname,
		"kind": "corpse",
		"building_id": bid,
		"floor_idx": fl_idx,
		"floor_visible": true,
		"pos": pos,
		"locked": false,
		"lock_dc": 0,
		"key_id": "",
		"is_private": false,
		"owner_id": "",
		"items": items_list.duplicate(true),
		"silver": silver_amt,
		"opened": false,
		"node": node,
		"glint_mesh": beacon,
	}
	containers.append(cdict)
	sync_container_visibility(_last_active_building_id, _last_active_floor)
	return cdict


func clear_corpse_loots() -> void:
	for i in range(containers.size() - 1, -1, -1):
		var c: Dictionary = containers[i]
		if String(c.get("kind", "")) == "corpse":
			var nd = c.get("node", null)
			if nd != null and is_instance_valid(nd):
				(nd as Node).queue_free()
			containers.remove_at(i)
	_corpse_beacons.clear()


func remove_corpse_loot_for_unit(unit_id: String) -> bool:
	if unit_id.is_empty():
		return false
	var target_cid := unit_id if unit_id.begins_with("corpse_") else ("corpse_" + unit_id)
	var removed := false
	for i in range(containers.size() - 1, -1, -1):
		var c: Dictionary = containers[i]
		if String(c.get("kind", "")) == "corpse" and String(c.get("id", "")) == target_cid:
			var gm = c.get("glint_mesh", null)
			for bi in range(_corpse_beacons.size() - 1, -1, -1):
				if _corpse_beacons[bi].get("beacon", null) == gm:
					_corpse_beacons.remove_at(bi)
			var nd = c.get("node", null)
			if nd != null and is_instance_valid(nd):
				(nd as Node).queue_free()
			containers.remove_at(i)
			removed = true
	return removed


func try_unlock_container(container: Dictionary, hero, items_db) -> Dictionary:
	if container.is_empty():
		return {"ok": false, "msg": "目标容器无效。"}
	if not bool(container.get("locked", false)):
		return {"ok": true, "used_key": false, "msg": "箱匣本就未上锁。"}
	if items_db == null:
		return {"ok": false, "msg": "缺少物品系统引用。"}

	var key_id: String = String(container.get("key_id", ""))
	if not key_id.is_empty() and items_db.count_item(key_id) > 0:
		container["locked"] = false
		return {
			"ok": true,
			"used_key": true,
			"msg": "以【%s】清脆启锁，打开了%s！" % [items_db.get_item_name(key_id), String(container.get("name", "箱匣"))],
		}

	if items_db.count_item("tool_lockpick") <= 0:
		var key_hint: String = "或寻得【%s】" % items_db.get_item_name(key_id) if not key_id.is_empty() else ""
		return {
			"ok": false,
			"used_key": false,
			"msg": "行囊中缺少【万能铁丝撬锁器】%s，无法开启此锁。" % key_hint,
		}

	var dc: int = int(container.get("lock_dc", 5))
	var qiaoshou: int = 4
	var hero_name: String = "侠客"
	if hero != null:
		hero_name = String(hero.display_name)
		if hero.skills_crpg is Dictionary:
			qiaoshou = int((hero.skills_crpg as Dictionary).get("qiaoshou", 4))

	items_db.remove_item("tool_lockpick", 1, false)
	if qiaoshou >= dc:
		container["locked"] = false
		return {
			"ok": true,
			"used_key": false,
			"msg": "%s巧手拨簧（巧手 %d ≥ %d），消耗 1 枚撬锁器无声开启【%s】！" % [hero_name, qiaoshou, dc, String(container.get("name", "箱匣"))],
		}

	return {
		"ok": false,
		"used_key": false,
		"need_qiaoshou": dc,
		"have_qiaoshou": qiaoshou,
		"msg": "咔嚓！铁丝撬锁器折断了（%s巧手 %d < 需 %d），可换苏半夏或穿戴轻功靴再试。" % [hero_name, qiaoshou, dc],
	}


func loot_item_from_container(container: Dictionary, item_idx: int, items_db) -> Dictionary:
	if container.is_empty() or items_db == null:
		return {"ok": false, "msg": "容器无效。"}
	if bool(container.get("locked", false)):
		return {"ok": false, "msg": "箱匣仍在上锁，请先开锁。"}
	var items_arr: Array = container.get("items", []) as Array
	if item_idx < 0 or item_idx >= items_arr.size():
		return {"ok": false, "msg": "该物品已被取走。"}

	var entry: Dictionary = items_arr[item_idx] as Dictionary
	var iid: String = String(entry.get("id", ""))
	var qty: int = int(entry.get("qty", 1))
	var stolen: bool = bool(container.get("is_private", false))
	items_db.add_item(iid, qty, stolen)
	items_arr.remove_at(item_idx)
	_refresh_container_opened_state(container)
	return {
		"ok": true,
		"item_id": iid,
		"qty": qty,
		"stolen": stolen,
		"msg": "%s【%s】x%d。" % ["窃取" if stolen else "拾取", items_db.get_item_name(iid), qty],
	}


func loot_silver_from_container(container: Dictionary, items_db) -> Dictionary:
	if container.is_empty() or items_db == null:
		return {"ok": false, "msg": "容器无效。"}
	if bool(container.get("locked", false)):
		return {"ok": false, "msg": "箱匣仍在上锁，请先开锁。"}
	var amt: int = int(container.get("silver", 0))
	if amt <= 0:
		return {"ok": false, "msg": "内中已无银两。"}
	container["silver"] = 0
	items_db.silver += amt
	_refresh_container_opened_state(container)
	return {
		"ok": true,
		"silver": amt,
		"stolen": bool(container.get("is_private", false)),
		"msg": "收入碎银 %d 两。" % amt,
	}


func loot_all_from_container(container: Dictionary, items_db) -> Dictionary:
	if container.is_empty() or items_db == null:
		return {"ok": false, "taken_count": 0, "silver": 0, "msg": "容器无效。"}
	if bool(container.get("locked", false)):
		return {"ok": false, "taken_count": 0, "silver": 0, "msg": "箱匣仍在上锁，请先开锁。"}

	var stolen: bool = bool(container.get("is_private", false))
	var taken_silver: int = int(container.get("silver", 0))
	if taken_silver > 0:
		items_db.silver += taken_silver
		container["silver"] = 0

	var items_arr: Array = container.get("items", []) as Array
	var taken_count: int = 0
	for raw_e in items_arr:
		var e: Dictionary = raw_e as Dictionary
		var iid: String = String(e.get("id", ""))
		var qty: int = int(e.get("qty", 1))
		if qty > 0:
			items_db.add_item(iid, qty, stolen)
			taken_count += qty
	items_arr.clear()
	_refresh_container_opened_state(container)

	var verb: String = "顺手牵羊卷走" if stolen else "搜刮收起"
	return {
		"ok": true,
		"taken_count": taken_count,
		"silver": taken_silver,
		"stolen": stolen,
		"msg": "%s【%s】内全部物品（共 %d 件，银 %d 两）。" % [verb, String(container.get("name", "箱匣")), taken_count, taken_silver],
	}


func _refresh_container_opened_state(container: Dictionary) -> void:
	var items_arr: Array = container.get("items", []) as Array
	var silver_left: int = int(container.get("silver", 0))
	var empty_now: bool = items_arr.is_empty() and silver_left <= 0
	container["opened"] = empty_now
	var gm = container.get("glint_mesh", null)
	if gm != null and is_instance_valid(gm):
		(gm as MeshInstance3D).visible = not empty_now


func is_container_empty(container: Dictionary) -> bool:
	var items_arr: Array = container.get("items", []) as Array
	return items_arr.is_empty() and int(container.get("silver", 0)) <= 0


# ======================== ALT HIGHLIGHT LABELS & WORLD PICKING ========================
func get_alt_labels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in containers:
		if not bool(c.get("floor_visible", true)):
			continue
		if is_container_empty(c):
			continue
		var kind: String = String(c.get("kind", "chest"))
		var is_priv: bool = bool(c.get("is_private", false))
		var locked: bool = bool(c.get("locked", false))
		var cname: String = String(c.get("name", "箱匣"))
		var pos: Vector3 = (c["pos"] as Vector3) + Vector3(0.0, 0.95, 0.0)

		var col: Color = Color(0.95, 0.96, 0.94) # White: public
		var prefix: String = ""
		if kind == "corpse":
			col = Color(1.0, 0.86, 0.36) # Gold: corpse loot
			prefix = "[摸尸] "
		elif is_priv:
			col = Color(0.98, 0.36, 0.30) # Red: private/theft
			prefix = "[私产·锁] " if locked else "[私产] "
		elif kind == "strongbox" or locked:
			col = Color(0.98, 0.84, 0.40) # Gold: strongbox / secret chest
			prefix = "[秘匣·锁] " if locked else "[秘匣] "

		out.append({
			"pos": pos,
			"text": prefix + cname,
			"color": col,
			"container_id": String(c.get("id", "")),
			"is_private": is_priv,
			"kind": kind,
		})
	return out


func find_container_near(world_pos: Vector3, max_r: float = 3.2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_r
	for c: Dictionary in containers:
		if not bool(c.get("floor_visible", true)):
			continue
		if is_container_empty(c) and bool(c.get("opened", false)):
			continue
		var cp: Vector3 = c["pos"] as Vector3
		if absf(cp.y - world_pos.y) > 2.2:
			continue
		var d: float = Vector2(cp.x - world_pos.x, cp.z - world_pos.z).length()
		if d <= best_d:
			best_d = d
			best = c
	return best


func pick_container_screen(cam: Camera3D, mouse_pos: Vector2, max_px: float = 54.0) -> Dictionary:
	if cam == null:
		return {}
	var best: Dictionary = {}
	var best_px: float = max_px
	for c: Dictionary in containers:
		if not bool(c.get("floor_visible", true)):
			continue
		if is_container_empty(c) and bool(c.get("opened", false)):
			continue
		var cp: Vector3 = (c["pos"] as Vector3) + Vector3(0.0, 0.38, 0.0)
		if cam.is_position_behind(cp):
			continue
		var sp: Vector2 = cam.unproject_position(cp)
		var d_px: float = sp.distance_to(mouse_pos)
		if d_px <= best_px:
			best_px = d_px
			best = c
	return best


# ======================== INTERNAL 3D PROP BUILDERS ========================
func _resolve_mat(batcher, key: String) -> Material:
	if batcher != null:
		match key:
			"wood":
				return batcher.get_world_mat("interior_wood_wall", 1.2, Color(0.68, 0.50, 0.34), 1.16, 0.0, 0.40, 0.28)
			"dark_wood":
				return batcher.get_world_mat("interior_timber_floor", 1.1, Color(0.36, 0.25, 0.18), 1.18, 0.0, 0.42, 0.30)
			"iron":
				return batcher.get_iron_mat()
			"burlap":
				return batcher.get_world_mat("jiangnan_stucco_wall", 2.4, Color(0.76, 0.65, 0.46), 1.06, 0.0, 0.72, 0.10)
			"ceramic":
				return batcher.get_world_mat("jiangnan_crimson_pillar", 1.0, Color(0.54, 0.34, 0.24), 1.05, 0.0, 0.36, 0.36)
	match key:
		"wood":
			return _make_solid_fallback(Color(0.52, 0.36, 0.22), 0.78)
		"dark_wood":
			return _make_solid_fallback(Color(0.32, 0.22, 0.14), 0.74)
		"iron":
			return _make_solid_fallback(Color(0.28, 0.31, 0.34), 0.45, 0.72)
		"burlap":
			return _make_solid_fallback(Color(0.68, 0.56, 0.38), 0.88)
		_:
			return _make_solid_fallback(Color(0.42, 0.26, 0.18), 0.56)


func _make_solid_fallback(col: Color, rough: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m


func _make_glint_mat(col: Color, emit_e: float = 0.14) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = minf(emit_e, 0.20)
	m.roughness = 0.34
	m.metallic = 0.65
	return m


func _add_prop_box(parent: Node3D, local_pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = local_pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _add_prop_cyl(parent: Node3D, local_pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = local_pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _add_prop_bundle(parent: Node3D, local_pos: Vector3, scl: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.44
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = local_pos
	mi.scale = scl
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _make_part_xf(local_pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	b = b.scaled(scl)
	return Transform3D(b, local_pos)


func _queue_part_box(parts: Array, local_pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	parts.append({"mesh": bm, "xf": _make_part_xf(local_pos, rot_deg), "mat": mat})


func _queue_part_cyl(parts: Array, local_pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 10
	parts.append({"mesh": cm, "xf": _make_part_xf(local_pos, rot_deg), "mat": mat})


func _queue_part_bundle(parts: Array, local_pos: Vector3, scl: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.44
	sm.radial_segments = 10
	sm.rings = 6
	parts.append({"mesh": sm, "xf": _make_part_xf(local_pos, rot_deg, scl), "mat": mat})


func _commit_merged_parts(root: Node3D, parts: Array, mesh_name: String = "ContainerBodyMesh") -> MeshInstance3D:
	var buckets: Dictionary = {}
	for p_v in parts:
		var pd: Dictionary = p_v as Dictionary
		var mat: Material = pd["mat"] as Material
		var mk: int = mat.get_instance_id()
		if not buckets.has(mk):
			buckets[mk] = {"mat": mat, "items": []}
		(buckets[mk]["items"] as Array).append(pd)
	var am := ArrayMesh.new()
	var s_idx := 0
	for mk in buckets.keys():
		var bk: Dictionary = buckets[mk] as Dictionary
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it_v in (bk["items"] as Array):
			var it: Dictionary = it_v as Dictionary
			st.append_from(it["mesh"] as Mesh, 0, it["xf"] as Transform3D)
		st.commit(am)
		am.surface_set_material(s_idx, bk["mat"] as Material)
		s_idx += 1
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)
	return mi


func _build_container_visual(
	root: Node3D,
	kind: String,
	mat_wood: Material,
	mat_dark: Material,
	mat_iron: Material,
	mat_burlap: Material,
	mat_ceramic: Material,
	mat_glint: StandardMaterial3D
) -> MeshInstance3D:
	var glint_pos := Vector3(0.0, 0.36, 0.30)
	var parts: Array = []
	match kind:
		"strongbox", "chest":
			# Carved timber strongbox with forged-iron corner brackets, cross-straps, bevelled lid & bronze lock plate (merged into 1 ArrayMesh!)
			_queue_part_box(parts, Vector3(0.0, 0.22, 0.0), Vector3(0.84, 0.42, 0.54), mat_dark if kind == "strongbox" else mat_wood)
			_queue_part_box(parts, Vector3(0.0, 0.46, 0.0), Vector3(0.88, 0.09, 0.58), mat_wood if kind == "strongbox" else mat_dark)
			_queue_part_box(parts, Vector3(0.0, 0.52, 0.0), Vector3(0.76, 0.06, 0.48), mat_dark)
			_queue_part_box(parts, Vector3(-0.30, 0.27, 0.0), Vector3(0.07, 0.52, 0.59), mat_iron)
			_queue_part_box(parts, Vector3(0.30, 0.27, 0.0), Vector3(0.07, 0.52, 0.59), mat_iron)
			_queue_part_box(parts, Vector3(0.0, 0.04, 0.0), Vector3(0.90, 0.07, 0.60), mat_iron)
			_queue_part_box(parts, Vector3(0.0, 0.36, 0.29), Vector3(0.16, 0.14, 0.04), mat_iron)
			glint_pos = Vector3(0.0, 0.36, 0.31)
		"crate":
			_queue_part_box(parts, Vector3(0.0, 0.34, 0.0), Vector3(0.76, 0.66, 0.72), mat_wood)
			_queue_part_box(parts, Vector3(0.0, 0.67, 0.0), Vector3(0.82, 0.07, 0.78), mat_dark)
			_queue_part_box(parts, Vector3(0.0, 0.04, 0.0), Vector3(0.82, 0.07, 0.78), mat_dark)
			_queue_part_box(parts, Vector3(-0.36, 0.34, 0.0), Vector3(0.06, 0.66, 0.75), mat_dark)
			_queue_part_box(parts, Vector3(0.36, 0.34, 0.0), Vector3(0.06, 0.66, 0.75), mat_dark)
			_queue_part_box(parts, Vector3(0.0, 0.34, 0.37), Vector3(0.74, 0.06, 0.04), mat_iron, Vector3(0.0, 0.0, 28.0))
			glint_pos = Vector3(0.0, 0.69, 0.28)
		"barrel", "cask":
			_queue_part_cyl(parts, Vector3(0.0, 0.38, 0.0), 0.30, 0.28, 0.74, mat_wood if kind == "barrel" else mat_ceramic)
			_queue_part_cyl(parts, Vector3(0.0, 0.56, 0.0), 0.32, 0.32, 0.05, mat_iron)
			_queue_part_cyl(parts, Vector3(0.0, 0.20, 0.0), 0.31, 0.31, 0.05, mat_iron)
			glint_pos = Vector3(0.0, 0.74, 0.14)
		"drawer":
			_queue_part_box(parts, Vector3(0.0, 0.55, 0.0), Vector3(0.95, 1.08, 0.52), mat_dark)
			_queue_part_box(parts, Vector3(0.0, 0.82, 0.27), Vector3(0.82, 0.18, 0.04), mat_wood)
			_queue_part_box(parts, Vector3(0.0, 0.52, 0.27), Vector3(0.82, 0.18, 0.04), mat_wood)
			_queue_part_box(parts, Vector3(0.0, 0.24, 0.27), Vector3(0.82, 0.18, 0.04), mat_wood)
			glint_pos = Vector3(0.0, 0.82, 0.29)
		"rack":
			_queue_part_box(parts, Vector3(-0.46, 0.62, 0.0), Vector3(0.10, 1.24, 0.10), mat_dark)
			_queue_part_box(parts, Vector3(0.46, 0.62, 0.0), Vector3(0.10, 1.24, 0.10), mat_dark)
			_queue_part_box(parts, Vector3(0.0, 0.96, 0.0), Vector3(1.04, 0.09, 0.10), mat_dark)
			_queue_part_box(parts, Vector3(-0.18, 0.78, 0.06), Vector3(0.05, 1.38, 0.05), mat_iron, Vector3(0.0, 0.0, 7.0))
			_queue_part_box(parts, Vector3(0.18, 0.78, 0.06), Vector3(0.05, 1.38, 0.05), mat_iron, Vector3(0.0, 0.0, -5.0))
			glint_pos = Vector3(0.0, 0.99, 0.07)
		"basket":
			_queue_part_cyl(parts, Vector3(0.0, 0.26, 0.0), 0.34, 0.24, 0.50, mat_burlap)
			_queue_part_cyl(parts, Vector3(0.0, 0.51, 0.0), 0.36, 0.35, 0.06, mat_wood)
			_queue_part_cyl(parts, Vector3(0.0, 0.22, 0.0), 0.31, 0.30, 0.05, mat_wood)
			glint_pos = Vector3(0.0, 0.52, 0.24)
		_: # pouch / satchel — compact grounded cloth travel bundle + leather cross-strap + subtle base plinth (NO oversized straw-hat mound!)
			_queue_part_box(parts, Vector3(0.0, 0.012, 0.0), Vector3(0.62, 0.024, 0.52), mat_dark, Vector3(0.0, 18.0, 0.0))
			_queue_part_bundle(parts, Vector3(0.0, 0.13, 0.0), Vector3(0.56, 0.34, 0.44), mat_dark, Vector3(0.0, 18.0, 0.0))
			_queue_part_cyl(parts, Vector3(0.0, 0.22, 0.0), 0.055, 0.08, 0.07, mat_wood)
			_queue_part_bundle(parts, Vector3(0.0, 0.27, 0.0), Vector3(0.24, 0.16, 0.24), mat_burlap, Vector3(0.0, 18.0, 0.0))
			_queue_part_box(parts, Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.045, 0.07), mat_wood, Vector3(0.0, 18.0, 0.0))
			_queue_part_box(parts, Vector3(0.0, 0.14, 0.0), Vector3(0.07, 0.045, 0.38), mat_wood, Vector3(0.0, 18.0, 0.0))
			glint_pos = Vector3(0.0, 0.18, 0.16)

	_commit_merged_parts(root, parts)

	# Discreet antique-brass clasp stud flush on the container front (ZERO glowing floating white/green dot!)
	var glint := _add_prop_box(root, glint_pos, Vector3(0.040, 0.040, 0.025), mat_glint, Vector3(0.0, 0.0, 45.0))
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return glint


# ======================== M6-5 JSON SERIALIZATION ========================
func serialize_state() -> Dictionary:
	var world_cnts: Dictionary = {}
	var corpses: Array = []
	for c: Dictionary in containers:
		var cid := String(c.get("id", ""))
		var items_out: Array = []
		for it_v in c.get("items", []):
			if it_v is Dictionary:
				var it: Dictionary = it_v as Dictionary
				items_out.append({"id": String(it.get("id", "")), "qty": int(it.get("qty", 0))})
		if String(c.get("kind", "")) == "corpse":
			var p: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
			corpses.append({
				"id": cid,
				"name": String(c.get("name", "遗落行囊")),
				"pos": [p.x, p.y, p.z],
				"building_id": String(c.get("building_id", "")),
				"floor_idx": int(c.get("floor_idx", 0)),
				"silver": int(c.get("silver", 0)),
				"items": items_out,
			})
		else:
			world_cnts[cid] = {
				"locked": bool(c.get("locked", false)),
				"opened": bool(c.get("opened", false)),
				"silver": int(c.get("silver", 0)),
				"items": items_out,
			}
	var alert_out: Dictionary = {}
	for k in npc_pickpocket_alert.keys():
		alert_out[String(k)] = int(npc_pickpocket_alert[k])
	return {
		"world_containers": world_cnts,
		"corpses": corpses,
		"pickpocket_alert": alert_out,
	}


func _apply_saved_container_dict(c: Dictionary, sc: Dictionary) -> void:
	c["locked"] = bool(sc.get("locked", false))
	c["opened"] = bool(sc.get("opened", false))
	c["silver"] = int(sc.get("silver", 0))
	var new_items: Array = []
	for it_v in sc.get("items", []):
		if it_v is Dictionary:
			var it: Dictionary = it_v as Dictionary
			var q := int(it.get("qty", 0))
			if q > 0:
				new_items.append({"id": String(it.get("id", "")), "qty": q})
	c["items"] = new_items
	_refresh_container_opened_state(c)


func deserialize_state(data: Dictionary) -> void:
	clear_corpse_loots()
	_pending_world_container_states.clear()
	var wc = data.get("world_containers", {})
	var wc_dict: Dictionary = (wc as Dictionary) if (wc is Dictionary) else {}
	var applied_ids: Dictionary = {}
	for c: Dictionary in containers:
		if String(c.get("kind", "")) == "corpse":
			continue
		var cid := String(c.get("id", ""))
		if wc_dict.has(cid) and wc_dict[cid] is Dictionary:
			_apply_saved_container_dict(c, wc_dict[cid] as Dictionary)
			applied_ids[cid] = true
		elif _initial_container_defaults.has(cid):
			# Cross-chunk rollback: static container mounted later (e.g. ch1_*) absent from older/v1 save -> restore pristine initial loot & lock state!
			_apply_saved_container_dict(c, (_initial_container_defaults[cid] as Dictionary).duplicate(true))
	for k_wc in wc_dict.keys():
		var cid_k := String(k_wc)
		if not applied_ids.has(cid_k) and wc_dict[k_wc] is Dictionary:
			_pending_world_container_states[cid_k] = (wc_dict[k_wc] as Dictionary).duplicate(true)
	for corp_v in data.get("corpses", []):
		if corp_v is Dictionary:
			var cp: Dictionary = corp_v as Dictionary
			var pa: Array = cp.get("pos", [0.0, 0.1, 0.0]) as Array
			var pos_v := Vector3(float(pa[0]), float(pa[1]), float(pa[2])) if pa.size() >= 3 else Vector3.ZERO
			var c_items: Array = []
			for it_v in cp.get("items", []):
				if it_v is Dictionary:
					var it: Dictionary = it_v as Dictionary
					var q := int(it.get("qty", 0))
					if q > 0:
						c_items.append({"id": String(it.get("id", "")), "qty": q})
			_spawn_corpse_loot_raw(
				String(cp.get("id", "corpse_saved")),
				String(cp.get("name", "遗落行囊")),
				pos_v,
				String(cp.get("building_id", "")),
				int(cp.get("floor_idx", 0)),
				int(cp.get("silver", 0)),
				c_items
			)
	npc_pickpocket_alert.clear()
	var pa_in = data.get("pickpocket_alert", {})
	if pa_in is Dictionary:
		for k in (pa_in as Dictionary).keys():
			npc_pickpocket_alert[String(k)] = int((pa_in as Dictionary)[k])
	sync_container_visibility(_last_active_building_id, _last_active_floor)
