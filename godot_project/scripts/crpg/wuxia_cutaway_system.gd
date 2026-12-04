extends RefCounted
class_name WuxiaCutawaySystem

## 360-Degree Seamless Directional Cutaway System for 《青溪寒刃》 (Ported & Extended from R6)
## - ZERO black-screen door transitions (max_screen_fade == 0.0).
## - Supports multi-story seamless buildings (e.g. 2F Drunken Moon Inn):
##     * On 1F: roof + floor_2f_deck + 2F props smoothly hide so 1F is 100% open & bright.
##     * Walking up wooden stairs to 2F automatically raises eff_dado_y and shows 2F deck & furniture.
## - Supports seamless underground cellars (e.g. Apothecary -> Underground Salt Cellar -> Wharf Tunnel):
##     * Descending stairs smoothly hides cellar_ceiling & ground slab above while keeping tunnel open.
## - Supports 360-degree camera orbit (Q/E/RMB): foreground walls drop to dado_cut_y dynamically.
## - Single-pass closed-building interior culling (14m wake distance) prevents RenderingServer thrashing.

const WALL_GROUP_KEYS: Array[String] = ["wall_N", "wall_S", "wall_E", "wall_W"]
const ALL_GROUP_KEYS: Array[String] = ["roof", "floor_2f_deck", "cellar_ceiling", "wall_N", "wall_S", "wall_E", "wall_W"]

const CUT_DURATION_SEC: float = 0.22
const DOOR_OPEN_SEC: float = 0.22
const DOOR_CLOSE_SEC: float = 0.34
const CLOSED_DOOR_WAKE_M: float = 5.5
const VESTIBULE_DIST_M: float = 2.10
const FOREGROUND_DOT_THRESHOLD: float = 0.05


static func _ease_smooth(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _get_inv_xf(cb: Dictionary) -> Variant:
	var inv_v: Variant = cb.get("root_inv_xf", null)
	if inv_v is Transform3D:
		return inv_v
	var root_v: Variant = cb.get("root", null)
	if root_v is Node3D and is_instance_valid(root_v as Node3D) and (root_v as Node3D).is_inside_tree():
		return (root_v as Node3D).global_transform.affine_inverse()
	return null


static func is_pos_inside(pos: Vector3, cb: Dictionary) -> bool:
	var inv_v: Variant = _get_inv_xf(cb)
	if not (inv_v is Transform3D):
		return false
	var lp: Vector3 = (inv_v as Transform3D) * pos
	var local_min_y: float = float(cb.get("local_min_y", -0.85))
	var local_max_y: float = float(cb.get("local_max_y", 9.8))
	if lp.y < local_min_y or lp.y > local_max_y:
		return false
	var rects_v: Variant = cb.get("local_inner_rects", [])
	if rects_v is Array and not (rects_v as Array).is_empty():
		var pxz := Vector2(lp.x, lp.z)
		for r_item in (rects_v as Array):
			if r_item is Rect2 and (r_item as Rect2).has_point(pxz):
				return true
		return false
	var lir_v: Variant = cb.get("local_inner_rect", null)
	if lir_v is Rect2:
		return (lir_v as Rect2).has_point(Vector2(lp.x, lp.z))
	return false


static func is_pos_in_cellar(pos: Vector3, cb: Dictionary) -> bool:
	if not bool(cb.get("has_cellar", false)):
		return false
	var cellar_y: float = float(cb.get("cellar_floor_y", -3.4))
	if pos.y > cellar_y + 2.35:
		return false
	var world_rects_v: Variant = cb.get("cellar_world_rects", [])
	if world_rects_v is Array:
		var pxz := Vector2(pos.x, pos.z)
		for r_item in (world_rects_v as Array):
			if r_item is Rect2 and (r_item as Rect2).has_point(pxz):
				return true
	return false


static func is_near_door(pos: Vector3, cb: Dictionary, radius: float = 3.55) -> bool:
	var doors_v: Variant = cb.get("doors", [])
	if doors_v is Array and not (doors_v as Array).is_empty():
		for d_item in (doors_v as Array):
			if d_item is Dictionary:
				var dd: Dictionary = d_item as Dictionary
				var dp: Vector3 = dd.get("door_pos", Vector3.ZERO) as Vector3
				if absf(pos.y - dp.y) <= 2.4 and Vector2(pos.x - dp.x, pos.z - dp.z).length() <= radius:
					return true
		return false
	var door_pos: Vector3 = cb.get("door_pos", Vector3.ZERO) as Vector3
	return absf(pos.y - door_pos.y) <= 2.4 and Vector2(pos.x - door_pos.x, pos.z - door_pos.z).length() <= radius


static func _is_in_entry_vestibule(pos: Vector3, cb: Dictionary) -> bool:
	var doors_v: Variant = cb.get("doors", [])
	var door_list: Array = []
	if doors_v is Array and not (doors_v as Array).is_empty():
		door_list = doors_v as Array
	else:
		door_list = [{
			"door_pos": cb.get("door_pos", Vector3.ZERO),
			"door_out": cb.get("door_out", cb.get("door_pos", Vector3.ZERO)),
			"door_in": cb.get("door_in", cb.get("door_pos", Vector3.ZERO)),
		}]
	for d_item in door_list:
		if not (d_item is Dictionary):
			continue
		var dd: Dictionary = d_item as Dictionary
		var dp: Vector3 = dd.get("door_pos", Vector3.ZERO) as Vector3
		if absf(pos.y - dp.y) > 2.35:
			continue
		var d_xz: float = Vector2(pos.x - dp.x, pos.z - dp.z).length()
		if d_xz < VESTIBULE_DIST_M:
			return true
	return false


static func _set_group_shadow_state(grp: Dictionary, cut_active: bool, keep_shadows_only: bool = false) -> void:
	var mode_tag: int = 2 if (cut_active and keep_shadows_only) else (1 if cut_active else 0)
	var prev_mode: int = int(grp.get("_shadow_mode_tag", -1))
	if prev_mode == mode_tag:
		return
	grp["_shadow_mode_tag"] = mode_tag
	var meshes_v: Variant = grp.get("meshes", [])
	if not (meshes_v is Array):
		return
	for m_item in (meshes_v as Array):
		if m_item is MeshInstance3D and is_instance_valid(m_item as MeshInstance3D):
			var mi: MeshInstance3D = m_item as MeshInstance3D
			if not mi.has_meta("_wx_orig_shadow"):
				mi.set_meta("_wx_orig_shadow", int(mi.cast_shadow))
			if mode_tag == 2:
				var orig_cs2: int = int(mi.get_meta("_wx_orig_shadow", int(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)))
				if orig_cs2 != int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				else:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif mode_tag == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				var orig_cs: int = int(mi.get_meta("_wx_orig_shadow", int(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)))
				mi.cast_shadow = orig_cs as GeometryInstance3D.ShadowCastingSetting


static func _apply_roof_group_uniforms(grp: Dictionary, cut_ratio: float, preserve_roof_shadow: bool = false) -> void:
	var r: float = clampf(cut_ratio, 0.0, 1.0)
	var ease_r: float = _ease_smooth(r)
	var y_min: float = float(grp.get("y_min", 3.5))
	var y_max: float = float(grp.get("y_max", 9.0))
	var fully_cut: bool = r > 0.94
	var shadow_only_now: bool = fully_cut and preserve_roof_shadow
	# When roof is fully cut and preserving interior shade, render MeshInstance3D as SHADOWS_ONLY with uncut shader so roof still blocks direct sun!
	var cut_enabled: float = 0.0 if shadow_only_now else (1.0 if r > 0.01 else 0.0)
	var cut_world_y: float = 999.0 if shadow_only_now else (lerpf(y_max + 0.25, y_min - 0.20, ease_r) if r > 0.01 else 999.0)
	var fade_op: float = 1.0 if shadow_only_now else (0.0 if fully_cut else 1.0)

	var mats_v: Variant = grp.get("mats", [])
	if mats_v is Array:
		for m_item in (mats_v as Array):
			if m_item is ShaderMaterial:
				var sm: ShaderMaterial = m_item as ShaderMaterial
				sm.set_shader_parameter("u_cut_enabled", cut_enabled)
				sm.set_shader_parameter("u_cut_world_y", cut_world_y)
				sm.set_shader_parameter("fade_opacity", fade_op)
	var meshes_v: Variant = grp.get("meshes", [])
	if meshes_v is Array:
		var vis: bool = r <= 0.96
		for m_item in (meshes_v as Array):
			if m_item is Node3D and is_instance_valid(m_item as Node3D):
				var nd: Node3D = m_item as Node3D
				var keep_sh_mesh: bool = false
				if shadow_only_now and (nd is MeshInstance3D):
					var mi_r: MeshInstance3D = nd as MeshInstance3D
					var orig_cs_r: int = int(mi_r.get_meta("_wx_orig_shadow", int(mi_r.cast_shadow)))
					keep_sh_mesh = (orig_cs_r != int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
				var want_v: bool = true if keep_sh_mesh else vis
				if nd.visible != want_v:
					nd.visible = want_v
	var hangings_v: Variant = grp.get("hangings", [])
	if hangings_v is Array:
		var hang_vis: bool = r <= 0.35
		for h_item in (hangings_v as Array):
			if h_item is Node3D and is_instance_valid(h_item as Node3D):
				var hnd: Node3D = h_item as Node3D
				if hnd.visible != hang_vis:
					hnd.visible = hang_vis
	_set_group_shadow_state(grp, r > 0.05, shadow_only_now)


static func _apply_wall_group_uniforms(grp: Dictionary, cut_ratio: float, dado_cut_y: float) -> void:
	var r: float = clampf(cut_ratio, 0.0, 1.0)
	var ease_r: float = _ease_smooth(r)
	var y_max: float = float(grp.get("y_max", 7.2))
	var cut_enabled: float = 1.0 if r > 0.01 else 0.0
	var cut_world_y: float = lerpf(y_max + 0.25, dado_cut_y, ease_r) if r > 0.01 else 999.0

	var mats_v: Variant = grp.get("mats", [])
	if mats_v is Array:
		for m_item in (mats_v as Array):
			if m_item is ShaderMaterial:
				var sm: ShaderMaterial = m_item as ShaderMaterial
				sm.set_shader_parameter("u_cut_enabled", cut_enabled)
				sm.set_shader_parameter("u_cut_world_y", cut_world_y)
				sm.set_shader_parameter("fade_opacity", 1.0)
	_set_group_shadow_state(grp, r > 0.05)


static func _apply_doors_state(cb: Dictionary, door_ratio: float, hide_above_ground: bool = false) -> void:
	var dr: float = clampf(door_ratio, 0.0, 1.0)
	var ease_d: float = _ease_smooth(dr)
	var open_rad: float = deg_to_rad(94.0) * ease_d

	var doors_v: Variant = cb.get("doors", [])
	if doors_v is Array and not (doors_v as Array).is_empty():
		for d_item in (doors_v as Array):
			if not (d_item is Dictionary):
				continue
			var dd: Dictionary = d_item as Dictionary
			var dholder: Node3D = dd.get("door_holder", null) as Node3D
			if dholder != null and is_instance_valid(dholder):
				var want_vis: bool = not hide_above_ground
				if dholder.visible != want_vis:
					dholder.visible = want_vis
			var pl: Node3D = dd.get("door_piv_l", null) as Node3D
			var pr: Node3D = dd.get("door_piv_r", null) as Node3D
			if pl != null and is_instance_valid(pl):
				pl.rotation.y = open_rad
			if pr != null and is_instance_valid(pr):
				pr.rotation.y = -open_rad
			var dcb: Variant = dd.get("door_col_body", null)
			if dcb is StaticBody3D and is_instance_valid(dcb as StaticBody3D):
				(dcb as StaticBody3D).collision_layer = 1 if (dr < 0.08 and not hide_above_ground) else 0
	else:
		var pl0: Node3D = cb.get("door_piv_l", null) as Node3D
		var pr0: Node3D = cb.get("door_piv_r", null) as Node3D
		if pl0 != null and is_instance_valid(pl0):
			pl0.rotation.y = open_rad
		if pr0 != null and is_instance_valid(pr0):
			pr0.rotation.y = -open_rad
		var dcb0: Variant = cb.get("door_col_body", null)
		if dcb0 is StaticBody3D and is_instance_valid(dcb0 as StaticBody3D):
			(dcb0 as StaticBody3D).collision_layer = 1 if dr < 0.08 else 0


static func _update_interior_culling(cb: Dictionary, show_1f: bool, show_2f: bool, show_cellar: bool, hide_1f_ceiling: bool = false) -> void:
	var p1: Node3D = cb.get("interior_props_root", null) as Node3D
	if p1 != null and is_instance_valid(p1) and p1.visible != show_1f:
		p1.visible = show_1f

	var c1: Node3D = cb.get("ceiling_1f_root", null) as Node3D
	if c1 != null and is_instance_valid(c1):
		var want_c1: bool = show_1f and not hide_1f_ceiling
		if c1.visible != want_c1:
			c1.visible = want_c1

	var p2: Node3D = cb.get("interior_2f_props_root", null) as Node3D
	if p2 != null and is_instance_valid(p2) and p2.visible != show_2f:
		p2.visible = show_2f

	var pc: Node3D = cb.get("cellar_props_root", null) as Node3D
	if pc != null and is_instance_valid(pc) and pc.visible != show_cellar:
		pc.visible = show_cellar

	var ps_stair: Node3D = cb.get("cellar_stairs_root", null) as Node3D
	if ps_stair != null and is_instance_valid(ps_stair):
		var want_st: bool = show_1f or show_cellar
		if ps_stair.visible != want_st:
			ps_stair.visible = want_st

	var lights_v: Variant = cb.get("interior_lights", [])
	if lights_v is Array:
		for li in (lights_v as Array):
			if li is Dictionary:
				var ld: Dictionary = li as Dictionary
				var lobj: Light3D = ld.get("light", null) as Light3D
				var floor_tag: int = int(ld.get("floor", 1))
				var want_v: bool = (show_1f and not hide_1f_ceiling) if floor_tag == 1 else (show_2f if floor_tag == 2 else show_cellar)
				if lobj != null and is_instance_valid(lobj) and lobj.visible != want_v:
					lobj.visible = want_v


static func update_all(
	buildings: Array[Dictionary],
	states: Dictionary,
	player_pos: Vector3,
	cam_pos: Vector3,
	dt: float,
	instant_snap: bool = false,
	forced_id: String = "",
	forced_floor: int = 0,
	extra_focus_positions: Array = []
) -> Dictionary:
	var safe_dt: float = maxf(0.0, dt)
	var rate: float = 1.0 / CUT_DURATION_SEC
	var active_id: String = ""
	var active_title: String = ""
	var active_floor: int = 1
	var active_cam_dist: float = 0.0
	var max_indoor_blend: float = 0.0

	for cb in buildings:
		var cid: String = str(cb.get("id", ""))
		if cid.is_empty():
			continue

		var st: Dictionary
		if states.has(cid) and states[cid] is Dictionary:
			st = states[cid] as Dictionary
		else:
			st = {
				"is_inside": false,
				"floor_idx": 1,
				"door_open_ratio": 0.0,
				"eff_dado_y": float(cb.get("dado_cut_y", float(cb.get("floor_y", 0.0)) + 0.78)),
				"applied_once": false,
			}
			states[cid] = st

		var applied_once: bool = bool(st.get("applied_once", false))
		var center_world: Vector3 = cb.get("center_world", cb.get("door_pos", Vector3.ZERO)) as Vector3
		var is_forced: bool = (not forced_id.is_empty() and forced_id == cid)
		var prev_inside: bool = bool(st.get("is_inside", false))
		var prev_door: float = float(st.get("door_open_ratio", 0.0))
		var prev_any_cut: bool = bool(st.get("_prev_any_cut", false))
		var wake_r: float = float(cb.get("radius_m", 10.0)) + 15.0
		var wake_r_sq: float = wake_r * wake_r
		var dx_p: float = player_pos.x - center_world.x
		var dz_p: float = player_pos.z - center_world.z
		var d_player_sq: float = dx_p * dx_p + dz_p * dz_p

		# Fast broadphase skip for far-away idle closed buildings (cuts 80%+ per-frame exploration CPU work!)
		if applied_once and not instant_snap and not is_forced and not prev_inside and not prev_any_cut and prev_door <= 0.0005 and d_player_sq > wake_r_sq:
			var any_extra_near: bool = false
			if not bool(cb.get("has_cellar", false)) or player_pos.y >= -0.5:
				for ep_chk in extra_focus_positions:
					if ep_chk is Vector3:
						var ep3: Vector3 = ep_chk as Vector3
						var ex_d: float = ep3.x - center_world.x
						var ez_d: float = ep3.z - center_world.z
						if ex_d * ex_d + ez_d * ez_d <= wake_r_sq:
							any_extra_near = true
							break
			else:
				any_extra_near = true
			if not any_extra_near:
				continue

		var p_in: bool = is_pos_inside(player_pos, cb)
		var p_cellar: bool = is_pos_in_cellar(player_pos, cb)
		var p_vestibule: bool = _is_in_entry_vestibule(player_pos, cb)
		var p_near_door: bool = is_near_door(player_pos, cb, 3.55)

		# M4-A Fix: Check extra focus positions (active battle unit + all party members!) AND eaves overhang occlusion!
		var extra_cut: bool = false
		var inv_xf_cb: Transform3D = _get_inv_xf(cb)
		var hx_cb: float = float(cb.get("half_x", 6.0))
		var hz_cb: float = float(cb.get("half_z", 5.0))
		var wall_h_cb: float = float(cb.get("wall_h", 5.0)) + 3.2
		var cam_lp: Vector3 = inv_xf_cb * cam_pos
		var check_n: int = 1 + extra_focus_positions.size()
		for ci in range(check_n):
			var cp_v: Vector3
			if ci == 0:
				cp_v = player_pos
			else:
				var ep_item: Variant = extra_focus_positions[ci - 1]
				if not (ep_item is Vector3):
					continue
				cp_v = ep_item as Vector3
			if ci > 0 and (is_pos_inside(cp_v, cb) or is_pos_in_cellar(cp_v, cb) or _is_in_entry_vestibule(cp_v, cb)):
				extra_cut = true
				break
			# Eaves-overhang LOS protection: if a combatant stands right behind protruding roof eaves from camera view, cut roof!
			var ulp: Vector3 = inv_xf_cb * cp_v
			if absf(ulp.x) <= hx_cb + 2.4 and absf(ulp.z) <= hz_cb + 2.4:
				for t_f: float in [0.18, 0.35, 0.55]:
					var mp: Vector3 = ulp.lerp(cam_lp, t_f)
					if absf(mp.x) <= hx_cb + 1.35 and absf(mp.z) <= hz_cb + 1.35 and mp.y >= 1.2 and mp.y <= wall_h_cb:
						extra_cut = true
						break
				if extra_cut:
					break

		var want_cut: bool = p_in or p_cellar or p_vestibule or is_forced or extra_cut

		# Floor determination: -1 = Underground Cellar, 1 = 1F, 2 = 2F
		var fl_idx: int = int(st.get("floor_idx", 1))
		var floor_y: float = float(cb.get("floor_y", 0.0))
		var floor_2f_y: float = float(cb.get("floor_2f_y", -999.0))
		var cellar_y: float = float(cb.get("cellar_floor_y", -999.0))

		if is_forced and forced_floor != 0:
			fl_idx = forced_floor
		elif p_cellar:
			fl_idx = -1
		elif (p_in or is_forced) and floor_2f_y > -500.0:
			if fl_idx != 2 and player_pos.y >= floor_2f_y - 0.65:
				fl_idx = 2
			elif fl_idx == 2 and player_pos.y <= floor_2f_y - 1.15:
				fl_idx = 1
			elif fl_idx == -1 and player_pos.y >= floor_y - 0.70:
				fl_idx = 1
		elif want_cut:
			fl_idx = 1
		else:
			fl_idx = 1

		var target_dado_y: float = floor_y + 0.78
		if fl_idx == 2 and floor_2f_y > -500.0:
			target_dado_y = floor_2f_y + 0.78
		elif fl_idx == -1 and cellar_y > -500.0:
			target_dado_y = cellar_y + 0.72

		var eff_dado_y: float = float(st.get("eff_dado_y", target_dado_y))
		eff_dado_y = target_dado_y if instant_snap else move_toward(eff_dado_y, target_dado_y, safe_dt * 14.0)

		# Automatic door swing (dirty-checked so idle closed buildings NEVER write transforms/collision_layer per frame!)
		var want_door: bool = p_near_door or want_cut
		var door_ratio: float = (1.0 if want_door else 0.0) if instant_snap else move_toward(
			prev_door, 1.0 if want_door else 0.0, safe_dt / (DOOR_OPEN_SEC if want_door else DOOR_CLOSE_SEC)
		)
		var hide_ag: bool = want_cut and fl_idx == -1
		var prev_hide_ag: bool = bool(st.get("_last_hide_ag", false))
		if not applied_once or instant_snap or absf(door_ratio - prev_door) > 0.0002 or hide_ag != prev_hide_ag:
			_apply_doors_state(cb, door_ratio, hide_ag)
			st["_last_hide_ag"] = hide_ag

		var to_cam_xz := Vector3(cam_pos.x - center_world.x, 0.0, cam_pos.z - center_world.z)
		to_cam_xz = to_cam_xz.normalized() if to_cam_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)

		var groups: Dictionary = cb.get("groups", {}) as Dictionary
		var any_cut: bool = false

		# Toggle optional indoor sun-blocker shell (SHADOWS_ONLY) so cutaway interiors NEVER get blasted by harsh outdoor directional sunlight!
		var sun_blk: Variant = cb.get("sun_blocker", null)
		if sun_blk is MeshInstance3D and is_instance_valid(sun_blk as MeshInstance3D):
			var want_blk: bool = want_cut and fl_idx >= 1
			if (sun_blk as MeshInstance3D).visible != want_blk:
				(sun_blk as MeshInstance3D).visible = want_blk

		# 1. Roof cutaway (preserves roof shadow casting in SHADOWS_ONLY mode on 1F/2F so indoor warm lanterns dominate!)
		if groups.has("roof") and groups["roof"] is Dictionary:
			var rgrp: Dictionary = groups["roof"] as Dictionary
			var prev_r: float = float(rgrp.get("cut_ratio", 0.0))
			var target_r: float = 1.0 if want_cut else 0.0
			var next_r: float = target_r if instant_snap else move_toward(prev_r, target_r, safe_dt * rate)
			rgrp["cut_ratio"] = next_r
			var want_roof_sh: bool = (fl_idx >= 1)
			var prev_roof_sh: bool = bool(rgrp.get("_prev_roof_sh", false))
			if not applied_once or instant_snap or absf(next_r - prev_r) > 0.0002 or want_roof_sh != prev_roof_sh:
				_apply_roof_group_uniforms(rgrp, next_r, want_roof_sh)
				rgrp["_prev_roof_sh"] = want_roof_sh
			var rhang_v: Variant = rgrp.get("hangings", [])
			if rhang_v is Array and not (rhang_v as Array).is_empty():
				var rh_vis: bool = next_r <= 0.22 and (fl_idx != -1)
				for rhn in (rhang_v as Array):
					if rhn is Node3D and is_instance_valid(rhn as Node3D) and (rhn as Node3D).visible != rh_vis:
						(rhn as Node3D).visible = rh_vis
			max_indoor_blend = maxf(max_indoor_blend, _ease_smooth(next_r))
			if next_r > 0.01:
				any_cut = true

		# 2. Second-floor deck cutaway (hides while on 1F so 1F is unobstructed, solidifies on 2F!)
		if groups.has("floor_2f_deck") and groups["floor_2f_deck"] is Dictionary:
			var dgrp: Dictionary = groups["floor_2f_deck"] as Dictionary
			var prev_d: float = float(dgrp.get("cut_ratio", 0.0))
			var target_d: float = 1.0 if (want_cut and fl_idx <= 1) else 0.0
			var next_d: float = target_d if instant_snap else move_toward(prev_d, target_d, safe_dt * rate * 1.4)
			dgrp["cut_ratio"] = next_d
			if not applied_once or instant_snap or absf(next_d - prev_d) > 0.0002:
				_apply_roof_group_uniforms(dgrp, next_d, false)

		# 3. Underground cellar ceiling & upper floor cutaway (hides ground slab when player is in cellar!)
		if groups.has("cellar_ceiling") and groups["cellar_ceiling"] is Dictionary:
			var cgrp: Dictionary = groups["cellar_ceiling"] as Dictionary
			var prev_c: float = float(cgrp.get("cut_ratio", 0.0))
			var target_c: float = 1.0 if (want_cut and fl_idx == -1) else 0.0
			var next_c: float = target_c if instant_snap else move_toward(prev_c, target_c, safe_dt * rate * 1.4)
			cgrp["cut_ratio"] = next_c
			if not applied_once or instant_snap or absf(next_c - prev_c) > 0.0002:
				_apply_roof_group_uniforms(cgrp, next_c, false)

		# 4. Directional 360-degree foreground walls drop
		var prev_dado: float = float(st.get("_last_dado_applied", eff_dado_y))
		var dado_changed: bool = absf(eff_dado_y - prev_dado) > 0.0005
		for wk in WALL_GROUP_KEYS:
			if not groups.has(wk) or not (groups[wk] is Dictionary):
				continue
			var wgrp: Dictionary = groups[wk] as Dictionary
			var prev_w: float = float(wgrp.get("cut_ratio", 0.0))
			var target_w: float = 0.0
			if want_cut:
				if fl_idx == -1:
					# Underground cellar mode: drop ALL above-ground walls of the parent house so cellar is crystal clear
					target_w = 1.0
				else:
					var wn: Vector3 = wgrp.get("normal", Vector3.ZERO) as Vector3
					var wn_xz := Vector3(wn.x, 0.0, wn.z)
					if wn_xz.length_squared() > 0.0001 and wn_xz.normalized().dot(to_cam_xz) > FOREGROUND_DOT_THRESHOLD:
						target_w = 1.0
			var next_w: float = target_w if instant_snap else move_toward(prev_w, target_w, safe_dt * rate)
			wgrp["cut_ratio"] = next_w
			if (
				not applied_once
				or instant_snap
				or absf(next_w - prev_w) > 0.0002
				or (next_w > 0.01 and dado_changed)
			):
				_apply_wall_group_uniforms(wgrp, next_w, eff_dado_y)
			# Hide wall-mounted hangings (scrolls/menu boards) whenever their wall drops
			var hang_v: Variant = wgrp.get("hangings", [])
			if hang_v is Array and not (hang_v as Array).is_empty():
				var hvis: bool = next_w <= 0.22 and (fl_idx != -1)
				for hn in (hang_v as Array):
					if hn is Node3D and is_instance_valid(hn as Node3D) and (hn as Node3D).visible != hvis:
						(hn as Node3D).visible = hvis
			if next_w > 0.01:
				any_cut = true

		# 5. Single-pass interior culling (cached state signature -> zero redundant per-frame node/light sweeps!)
		var d_player_xz: float = sqrt(d_player_sq)
		var near_wake: bool = want_cut or any_cut or (door_ratio > 0.01) or is_near_door(player_pos, cb, CLOSED_DOOR_WAKE_M)
		var show_1f: bool = near_wake and (fl_idx != -1)
		var show_2f: bool = want_cut and (fl_idx == 2)
		var show_cellar: bool = (fl_idx == -1) or (bool(cb.get("has_cellar", false)) and d_player_xz <= 24.0 and player_pos.y < -0.5)
		var hide_c1: bool = (fl_idx == 2)
		var cull_sig: int = (1 if show_1f else 0) | (2 if show_2f else 0) | (4 if show_cellar else 0) | (8 if hide_c1 else 0)
		if not applied_once or instant_snap or int(st.get("_cull_sig", -1)) != cull_sig:
			_update_interior_culling(cb, show_1f, show_2f, show_cellar, hide_c1)
			st["_cull_sig"] = cull_sig

		# Also sync optional floor-tagged NPCs inside 2F or cellar (only when visible or state changed)
		var floor_npcs_v: Variant = cb.get("floor_npcs", [])
		if floor_npcs_v is Array and not (floor_npcs_v as Array).is_empty() and (show_1f or show_2f or show_cellar or not applied_once or instant_snap or int(st.get("_npc_cull_sig", -1)) != cull_sig):
			st["_npc_cull_sig"] = cull_sig
			for fn_item in (floor_npcs_v as Array):
				if fn_item is Dictionary:
					var fd: Dictionary = fn_item as Dictionary
					var nd: Node3D = fd.get("node", null) as Node3D
					var ftag: int = int(fd.get("floor", 1))
					var nvis: bool = show_1f if ftag == 1 else (show_2f if ftag == 2 else show_cellar)
					if nd != null and is_instance_valid(nd):
						if (("alive" in nd) and not bool(nd.get("alive"))) or bool(nd.get_meta("combat_hidden", false)):
							if nd.visible:
								nd.visible = false
							continue
						if nd.visible != nvis:
							nd.visible = nvis

		st["is_inside"] = want_cut
		st["_prev_any_cut"] = any_cut
		st["floor_idx"] = fl_idx
		st["eff_dado_y"] = eff_dado_y
		st["_last_dado_applied"] = eff_dado_y
		st["door_open_ratio"] = door_ratio
		st["applied_once"] = true
		states[cid] = st

		if want_cut and active_id.is_empty():
			active_id = cid
			active_floor = fl_idx
			active_cam_dist = float(cb.get("cam_dist", 20.0))
			if fl_idx == 2:
				active_title = str(cb.get("title_2f", str(cb.get("title_cn", cid)) + " · 二楼"))
			elif fl_idx == -1:
				active_title = str(cb.get("title_cellar", str(cb.get("title_cn", cid)) + " · 地下盐窖"))
			else:
				active_title = str(cb.get("title_cn", cid))

	return {
		"active_id": active_id,
		"active_title": active_title,
		"active_floor": active_floor,
		"active_cam_dist": active_cam_dist,
		"max_indoor_blend": max_indoor_blend,
	}


static func _segment_hits_aabb(a: Vector3, b: Vector3, bmin: Vector3, bmax: Vector3) -> bool:
	var d: Vector3 = b - a
	var tmin: float = 0.0
	var tmax: float = 1.0
	for axis in range(3):
		var a_v: float = a[axis]
		var d_v: float = d[axis]
		var mn: float = bmin[axis]
		var mx: float = bmax[axis]
		if absf(d_v) < 0.00001:
			if a_v < mn or a_v > mx:
				return false
		else:
			var inv_d: float = 1.0 / d_v
			var t1: float = (mn - a_v) * inv_d
			var t2: float = (mx - a_v) * inv_d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return true


static func update_canopy_roofs(
	canopies: Array[Dictionary],
	focus_positions: Array,
	cam_pos: Vector3,
	dt: float,
	instant_snap: bool = false,
	force_hide_all: bool = false
) -> void:
	if canopies.is_empty():
		return
	var safe_dt: float = maxf(0.0, dt)
	var rate: float = 1.0 / CUT_DURATION_SEC
	for cp: Dictionary in canopies:
		var ctr: Vector3 = cp.get("center", Vector3.ZERO) as Vector3
		var hx: float = float(cp.get("half_x", 3.0))
		var hz: float = float(cp.get("half_z", 2.0))
		var y_min: float = float(cp.get("y_min", ctr.y + 2.5))
		var y_max: float = float(cp.get("y_max", ctr.y + 3.45))
		var bmin := Vector3(ctr.x - hx - 0.38, y_min - 0.35, ctr.z - hz - 0.38)
		var bmax := Vector3(ctr.x + hx + 0.38, y_max + 0.35, ctr.z + hz + 0.38)

		var grp: Dictionary = cp.get("group", {}) as Dictionary
		if grp.is_empty():
			continue
		var prev_r: float = float(grp.get("cut_ratio", 0.0))
		var cp_applied: bool = bool(cp.get("applied_once", false))
		var want_cut := force_hide_all
		if not want_cut:
			for fp_v in focus_positions:
				if not (fp_v is Vector3):
					continue
				var fp: Vector3 = fp_v as Vector3
				# Broadphase distance check skips AABB ray intersection for distant tea canopies!
				if absf(fp.x - ctr.x) > hx + 22.0 or absf(fp.z - ctr.z) > hz + 22.0:
					continue
				if absf(fp.x - ctr.x) <= hx + 0.60 and absf(fp.z - ctr.z) <= hz + 0.60 and absf(fp.y - ctr.y) <= 2.6:
					want_cut = true
					break
				if _segment_hits_aabb(fp + Vector3(0.0, 1.15, 0.0), cam_pos, bmin, bmax):
					want_cut = true
					break
				if _segment_hits_aabb(fp + Vector3(0.0, 0.25, 0.0), cam_pos, bmin, bmax):
					want_cut = true
					break

		var target_r: float = 1.0 if want_cut else 0.0
		if cp_applied and not instant_snap and not force_hide_all and absf(target_r - prev_r) <= 0.0002:
			continue
		var next_r: float = target_r if (instant_snap or force_hide_all) else move_toward(prev_r, target_r, safe_dt * rate)
		grp["cut_ratio"] = next_r
		if not cp_applied or instant_snap or force_hide_all or absf(next_r - prev_r) > 0.0002:
			_apply_roof_group_uniforms(grp, next_r, false)
			cp["applied_once"] = true
