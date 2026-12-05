extends RefCounted
class_name WuxiaChineseBuildingKit

## Jiangnan Chinese 360-Degree Seamless Cutaway Building Kit for 《青溪寒刃》
## - Builds authentic Jiangnan white-stucco & dark-slate-tile architecture with upturned eaves,
##   diagonal roof rake ridges, carved crimson pillars with bluestone pillar bases (柱础石),
##   3-layer sculpted gold-framed calligraphic plaques, stone door thresholds (青石门槛),
##   interior timber baseboards, woven brocade carpets, and grounded furniture contact shadows.
## - Every building has independent ShaderMaterial cutaway groups ("roof", "wall_N/S/E/W",
##   plus optional "floor_2f_deck" and "cellar_ceiling") compatible with WuxiaCutawaySystem.
## - ZERO black-screen portals, ZERO hollow dead boxes.

const Batcher = preload("res://scripts/crpg/wuxia_material_batcher.gd")
static var _GLB_CACHE: Dictionary = {}
static var _CUR_BATCH: Dictionary = {}
# 2026-12-04 美术质感轮开关（场景按 --polish-off 设成 false，出改前对比图用）
static var ART_POLISH: bool = true
static var _SHADOW_TEX: GradientTexture2D = null
static var _SHADOW_VCOL_MAT: StandardMaterial3D = null


static func _get_shadow_vcol_mat() -> StandardMaterial3D:
	if _SHADOW_VCOL_MAT != null:
		return _SHADOW_VCOL_MAT
	if _SHADOW_TEX == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.46, 0.76, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 0.74),
			Color(1.0, 1.0, 1.0, 0.24),
			Color(1.0, 1.0, 1.0, 0.0),
		])
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_SHADOW_TEX = gt
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.vertex_color_is_srgb = true
	smat.albedo_texture = _SHADOW_TEX
	smat.albedo_color = Color.WHITE
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.cull_mode = BaseMaterial3D.CULL_BACK
	smat.render_priority = 1
	_SHADOW_VCOL_MAT = smat
	return _SHADOW_VCOL_MAT


static func _find_batch_container(node: Node3D) -> Dictionary:
	var containers: Array = _CUR_BATCH.get("containers", []) as Array
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null:
		if containers.has(cur):
			return {"container": cur as Node3D, "xf": xf}
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return {}


static func _queue_contact_shadow(parent: Node3D, pos: Vector3, sz: Vector2, alpha: float, batcher: Batcher) -> void:
	if bool(_CUR_BATCH.get("active", false)):
		var info := _find_batch_container(parent)
		if not info.is_empty():
			var cont: Node3D = info["container"] as Node3D
			var rel_xf: Transform3D = (info["xf"] as Transform3D) * Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 0.022, 0.0))
			var skey := str(cont.get_instance_id())
			var sbuckets: Dictionary = _CUR_BATCH["shadow_buckets"] as Dictionary
			if not sbuckets.has(skey):
				sbuckets[skey] = {"container": cont, "quads": []}
			(sbuckets[skey]["quads"] as Array).append({"xf": rel_xf, "sz": sz, "alpha": clampf(alpha, 0.05, 0.90)})
			return
	if batcher != null:
		batcher.add_contact_shadow_decal(parent, pos, sz, alpha)


static func _append_box_to_st(st: SurfaceTool, xf: Transform3D, sz: Vector3, vcol: Color = Color.WHITE, use_vcol: bool = false) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var nbasis: Basis = xf.basis.orthonormalized()

	var faces: Array = [
		# +Y top
		{"n": Vector3(0, 1, 0), "v": [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)]},
		# -Y bottom
		{"n": Vector3(0, -1, 0), "v": [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)]},
		# +Z front
		{"n": Vector3(0, 0, 1), "v": [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)]},
		# -Z back
		{"n": Vector3(0, 0, -1), "v": [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)]},
		# +X right
		{"n": Vector3(1, 0, 0), "v": [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)]},
		# -X left
		{"n": Vector3(-1, 0, 0), "v": [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)]},
	]
	if use_vcol:
		st.set_color(vcol)
	for fd: Dictionary in faces:
		var wn: Vector3 = (nbasis * (fd["n"] as Vector3)).normalized()
		var verts: Array = fd["v"] as Array
		var p0: Vector3 = xf * (verts[0] as Vector3)
		var p1: Vector3 = xf * (verts[1] as Vector3)
		var p2: Vector3 = xf * (verts[2] as Vector3)
		var p3: Vector3 = xf * (verts[3] as Vector3)

		st.set_normal(wn)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)

		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)


static func _append_cyl_to_st(st: SurfaceTool, xf: Transform3D, r_top: float, r_bot: float, h: float, segs: int = 12) -> void:
	var hh: float = h * 0.5
	var nb: Basis = xf.basis.orthonormalized()
	var n_up: Vector3 = (nb * Vector3.UP).normalized()
	var n_dn: Vector3 = (nb * Vector3.DOWN).normalized()
	var c_top: Vector3 = xf * Vector3(0.0, hh, 0.0)
	var c_bot: Vector3 = xf * Vector3(0.0, -hh, 0.0)
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var ca0 := cos(a0); var sa0 := sin(a0)
		var ca1 := cos(a1); var sa1 := sin(a1)
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var p_t0: Vector3 = xf * Vector3(ca0 * r_top, hh, sa0 * r_top)
		var p_t1: Vector3 = xf * Vector3(ca1 * r_top, hh, sa1 * r_top)
		var p_b0: Vector3 = xf * Vector3(ca0 * r_bot, -hh, sa0 * r_bot)
		var p_b1: Vector3 = xf * Vector3(ca1 * r_bot, -hh, sa1 * r_bot)
		var n0: Vector3 = (nb * Vector3(ca0, 0.0, sa0)).normalized()
		var n1: Vector3 = (nb * Vector3(ca1, 0.0, sa1)).normalized()
		# Side quad (2 tris). Godot front faces are clockwise, same as _append_box_to_st:
		# the old order was counter-clockwise, so batched barrels/posts rendered inside-out
		# (outer wall culled, downward-facing bottom cap seen from above = black "jar mouth" ovals).
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_t0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_b1)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p_t1)
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_t0)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p_b0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_b1)
		# Top cap
		if r_top > 0.002:
			st.set_normal(n_up); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c_top)
			st.set_normal(n_up); st.set_uv(Vector2(0.5 + ca0 * 0.5, 0.5 + sa0 * 0.5)); st.add_vertex(p_t0)
			st.set_normal(n_up); st.set_uv(Vector2(0.5 + ca1 * 0.5, 0.5 + sa1 * 0.5)); st.add_vertex(p_t1)
		# Bottom cap
		if r_bot > 0.002:
			st.set_normal(n_dn); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c_bot)
			st.set_normal(n_dn); st.set_uv(Vector2(0.5 + ca1 * 0.5, 0.5 + sa1 * 0.5)); st.add_vertex(p_b1)
			st.set_normal(n_dn); st.set_uv(Vector2(0.5 + ca0 * 0.5, 0.5 + sa0 * 0.5)); st.add_vertex(p_b0)


static func _canonical_cut_tile(tex_key: String, world_tile_m: float) -> float:
	# Normalize micro-variations in tile scale on trim/stone/wood so same cutaway group batches cleanly!
	match tex_key:
		"interior_wood_wall":
			return 1.5
		"jiangnan_embankment_stone":
			return 1.8
		"jiangnan_plinth_curb":
			return 1.5
		"jiangnan_slate_tile":
			return 2.1
		_:
			return world_tile_m


static func _flush_building_batches(b_ctx: Dictionary, groups: Dictionary) -> void:
	# 1. Flush cutaway group boxes & gable triangles as ONE multi-surface ArrayMesh per (parent, group_key[, cast_shadow])!
	var compact_cut: bool = bool(b_ctx.get("compact_cutaway", false))
	var cut_buckets: Dictionary = b_ctx.get("cut_buckets", {}) as Dictionary
	var cut_merged: Dictionary = {}
	for bkey in cut_buckets.keys():
		var bk: Dictionary = cut_buckets[bkey] as Dictionary
		var boxes: Array = bk["boxes"] as Array
		var tris: Array = bk["tris"] as Array
		if boxes.is_empty() and tris.is_empty():
			continue
		var parent: Node3D = bk["parent"] as Node3D
		var gkey: String = str(bk["group_key"])
		var sh: bool = bool(bk["shadow"])
		var mkey := "%d|%s" % [parent.get_instance_id(), gkey] if compact_cut else ("%d|%s|%d" % [parent.get_instance_id(), gkey, 1 if sh else 0])
		if not cut_merged.has(mkey):
			cut_merged[mkey] = {"parent": parent, "group_key": gkey, "shadow": sh, "subs": []}
		elif sh:
			cut_merged[mkey]["shadow"] = true
		(cut_merged[mkey]["subs"] as Array).append(bk)

	var cut_idx: int = 0
	for mkey in cut_merged.keys():
		var mg: Dictionary = cut_merged[mkey] as Dictionary
		var parent: Node3D = mg["parent"] as Node3D
		var gkey: String = str(mg["group_key"])
		var sh: bool = bool(mg["shadow"])
		var subs: Array = mg["subs"] as Array
		var am := ArrayMesh.new()
		var surf_idx: int = 0
		for sub_item in subs:
			var bk: Dictionary = sub_item as Dictionary
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for it: Dictionary in (bk["boxes"] as Array):
				_append_box_to_st(st, it["xf"] as Transform3D, it["sz"] as Vector3, it["col"] as Color, true)
			for td: Dictionary in (bk["tris"] as Array):
				st.set_color(td["col"] as Color)
				st.set_normal(td["n"] as Vector3)
				var pts: Array = td["p"] as Array
				var uvs: Array = td["u"] as Array
				for vi in range(3):
					st.set_uv(uvs[vi] as Vector2)
					st.add_vertex(pts[vi] as Vector3)
			st.generate_tangents()
			st.commit(am)
			am.surface_set_material(surf_idx, bk["mat"] as Material)
			surf_idx += 1
		var mi := MeshInstance3D.new()
		mi.name = "CutBatch_%s_%d" % [gkey, cut_idx]
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		var grp: Dictionary = groups[gkey] as Dictionary
		(grp["meshes"] as Array).append(mi)
		cut_idx += 1

	# 2. Flush static interior/exterior prop boxes as ONE multi-surface ArrayMesh per (container, cast_shadow)!
	var prop_buckets: Dictionary = b_ctx.get("prop_buckets", {}) as Dictionary
	var prop_merged: Dictionary = {}
	for pkey in prop_buckets.keys():
		var pb: Dictionary = prop_buckets[pkey] as Dictionary
		var boxes: Array = pb.get("boxes", []) as Array
		var cyls: Array = pb.get("cyls", []) as Array
		if boxes.is_empty() and cyls.is_empty():
			continue
		var cont: Node3D = pb["container"] as Node3D
		var sh: bool = bool(pb["shadow"])
		var pmkey := "%d|%d" % [cont.get_instance_id(), 1 if sh else 0]
		if not prop_merged.has(pmkey):
			prop_merged[pmkey] = {"container": cont, "shadow": sh, "subs": []}
		(prop_merged[pmkey]["subs"] as Array).append(pb)

	var prop_idx: int = 0
	for pmkey in prop_merged.keys():
		var pmg: Dictionary = prop_merged[pmkey] as Dictionary
		var cont: Node3D = pmg["container"] as Node3D
		var sh: bool = bool(pmg["shadow"])
		var am_p := ArrayMesh.new()
		var s_idx: int = 0
		for sub_item in (pmg["subs"] as Array):
			var pb: Dictionary = sub_item as Dictionary
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for it: Dictionary in (pb.get("boxes", []) as Array):
				_append_box_to_st(st, it["xf"] as Transform3D, it["sz"] as Vector3, Color.WHITE, false)
			for ic: Dictionary in (pb.get("cyls", []) as Array):
				_append_cyl_to_st(st, ic["xf"] as Transform3D, float(ic["rt"]), float(ic["rb"]), float(ic["h"]), int(ic["segs"]))
			st.generate_tangents()
			st.commit(am_p)
			am_p.surface_set_material(s_idx, pb["mat"] as Material)
			s_idx += 1
		var mi := MeshInstance3D.new()
		mi.name = "PropBatch_%d" % prop_idx
		mi.mesh = am_p
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cont.add_child(mi)
		prop_idx += 1

	# 3. Flush furniture contact shadow decals (ONE MeshInstance3D per container via vertex-color alpha!)
	var shadow_buckets: Dictionary = b_ctx.get("shadow_buckets", {}) as Dictionary
	var sh_idx: int = 0
	for skey in shadow_buckets.keys():
		var sb: Dictionary = shadow_buckets[skey] as Dictionary
		var cont: Node3D = sb["container"] as Node3D
		var quads: Array = sb["quads"] as Array
		if quads.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for qd: Dictionary in quads:
			var xf: Transform3D = qd["xf"] as Transform3D
			var sz: Vector2 = qd["sz"] as Vector2
			var qa: float = float(qd["alpha"])
			var hx: float = sz.x * 0.5
			var hz: float = sz.y * 0.5
			var p0: Vector3 = xf * Vector3(-hx, 0.0, -hz)
			var p1: Vector3 = xf * Vector3( hx, 0.0, -hz)
			var p2: Vector3 = xf * Vector3( hx, 0.0,  hz)
			var p3: Vector3 = xf * Vector3(-hx, 0.0,  hz)
			st.set_color(Color(0.035, 0.030, 0.025, qa))
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
		var mi := MeshInstance3D.new()
		mi.name = "ContactShadowBatch_%d" % sh_idx
		mi.mesh = st.commit()
		mi.material_override = _get_shadow_vcol_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		cont.add_child(mi)
		sh_idx += 1


static func _register_group_mat(grp: Dictionary, sm: ShaderMaterial) -> void:
	var mats: Array = grp["mats"] as Array
	if not mats.has(sm):
		mats.append(sm)


static func _register_group_mesh(grp: Dictionary, mi: MeshInstance3D, w_y_min: float, w_y_max: float) -> void:
	(grp["meshes"] as Array).append(mi)
	grp["y_min"] = minf(float(grp.get("y_min", 999.0)), w_y_min)
	grp["y_max"] = maxf(float(grp.get("y_max", -999.0)), w_y_max)


static func _add_cut_box(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	pos: Vector3,
	sz: Vector3,
	tex_key: String,
	world_tile_m: float = 2.4,
	tint: Color = Color.WHITE,
	rot_deg: Vector3 = Vector3.ZERO,
	with_col: bool = false,
	double_sided: bool = false,
	cast_shadow: bool = true,
	emissive_e: float = 0.0
) -> MeshInstance3D:
	var grp: Dictionary = groups[group_key] as Dictionary
	var wp_lo: Vector3 = root_xf * (pos - Vector3(0.0, sz.y * 0.5, 0.0))
	var wp_hi: Vector3 = root_xf * (pos + Vector3(0.0, sz.y * 0.5, 0.0))
	grp["y_min"] = minf(float(grp.get("y_min", 999.0)), minf(wp_lo.y, wp_hi.y))
	grp["y_max"] = maxf(float(grp.get("y_max", -999.0)), maxf(wp_lo.y, wp_hi.y))

	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
		(grp["colliders"] as Array).append(sb)

	if bool(_CUR_BATCH.get("active", false)):
		var eff_tile: float = _canonical_cut_tile(tex_key, world_tile_m)
		var sm: ShaderMaterial = batcher.get_cutaway_group_mat(
			group_mats, group_key, tex_key, eff_tile, Color.WHITE, double_sided, emissive_e
		)
		_register_group_mat(grp, sm)
		var bkey := "%d|%s|%d|%d" % [parent.get_instance_id(), group_key, sm.get_instance_id(), 1 if cast_shadow else 0]
		var cbuckets: Dictionary = _CUR_BATCH["cut_buckets"] as Dictionary
		if not cbuckets.has(bkey):
			cbuckets[bkey] = {"parent": parent, "group_key": group_key, "mat": sm, "shadow": cast_shadow, "boxes": [], "tris": []}
		var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), pos)
		(cbuckets[bkey]["boxes"] as Array).append({"xf": xf, "sz": sz, "col": tint.srgb_to_linear()})
		return null

	var sm_fb: ShaderMaterial = batcher.get_cutaway_group_mat(
		group_mats, group_key, tex_key, world_tile_m, tint, double_sided, emissive_e
	)
	_register_group_mat(grp, sm_fb)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = sm_fb
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	(grp["meshes"] as Array).append(mi)
	return mi


static func _add_prop_box(
	parent: Node3D,
	pos: Vector3,
	sz: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	with_col: bool = false,
	cast_shadow: bool = false,
	allow_batch: bool = true
) -> MeshInstance3D:
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)

	if allow_batch and bool(_CUR_BATCH.get("active", false)):
		var info := _find_batch_container(parent)
		if not info.is_empty():
			var cont: Node3D = info["container"] as Node3D
			var rel_xf: Transform3D = (info["xf"] as Transform3D) * Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), pos)
			var pkey := "%d|%d|%d" % [cont.get_instance_id(), mat.get_instance_id(), 1 if cast_shadow else 0]
			var pbuckets: Dictionary = _CUR_BATCH["prop_buckets"] as Dictionary
			if not pbuckets.has(pkey):
				pbuckets[pkey] = {"container": cont, "mat": mat, "shadow": cast_shadow, "boxes": []}
			(pbuckets[pkey]["boxes"] as Array).append({"xf": rel_xf, "sz": sz})
			return null

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_prop_cyl(
	parent: Node3D,
	pos: Vector3,
	r_top: float,
	r_bot: float,
	h: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	segs: int = 12,
	with_col: bool = false,
	cast_shadow: bool = false
) -> MeshInstance3D:
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = maxf(r_top, r_bot)
		csh.height = h
		cs.shape = csh
		sb.add_child(cs)
		parent.add_child(sb)
	if bool(_CUR_BATCH.get("active", false)):
		var info := _find_batch_container(parent)
		if not info.is_empty():
			var cont: Node3D = info["container"] as Node3D
			var rel_xf: Transform3D = (info["xf"] as Transform3D) * Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), pos)
			var pkey := "%d|%d|%d" % [cont.get_instance_id(), mat.get_instance_id(), 1 if cast_shadow else 0]
			var pbuckets: Dictionary = _CUR_BATCH["prop_buckets"] as Dictionary
			if not pbuckets.has(pkey):
				pbuckets[pkey] = {"container": cont, "mat": mat, "shadow": cast_shadow, "boxes": [], "cyls": []}
			if not (pbuckets[pkey] as Dictionary).has("cyls"):
				(pbuckets[pkey] as Dictionary)["cyls"] = []
			((pbuckets[pkey] as Dictionary)["cyls"] as Array).append({"xf": rel_xf, "rt": r_top, "rb": r_bot, "h": h, "segs": segs})
			return null
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


static func _spawn_glb(
	parent: Node3D,
	tag: String,
	path: String,
	pos: Vector3,
	rot_y: float = 0.0,
	scl: float = 1.0,
	col_sz: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	batcher: Batcher = null,
	shadow_sz: Vector2 = Vector2.ZERO,
	shadow_alpha: float = 0.54
) -> Node3D:
	var h := Node3D.new()
	h.name = tag
	h.position = pos
	h.rotation_degrees.y = rot_y
	parent.add_child(h)
	if ResourceLoader.exists(path):
		var ps: PackedScene = _GLB_CACHE.get(path, null) as PackedScene
		if ps == null:
			ps = load(path) as PackedScene
			_GLB_CACHE[path] = ps
		if ps != null:
			var inst := ps.instantiate() as Node3D
			inst.scale = Vector3(scl, scl, scl)
			_set_shadow_recursive(inst, cast_shadow)
			h.add_child(inst)
	if col_sz.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_sz
		cs.shape = bs
		cs.position = Vector3(0.0, col_sz.y * 0.5, 0.0)
		sb.add_child(cs)
		h.add_child(sb)
	if batcher != null:
		var eff_sh: Vector2 = shadow_sz
		if eff_sh.length_squared() <= 0.01 and col_sz.length_squared() > 0.01:
			eff_sh = Vector2(col_sz.x * 1.36, col_sz.z * 1.36)
		if eff_sh.length_squared() > 0.01:
			_queue_contact_shadow(h, Vector3.ZERO, eff_sh, shadow_alpha, batcher)
	return h


static func _collect_glb_meshes_kit(n: Node, parent_xf: Transform3D, out_entries: Array) -> void:
	var cur_xf: Transform3D = parent_xf
	if n is Node3D:
		cur_xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			out_entries.append({"mesh": mi.mesh, "xf": cur_xf})
	for ch in n.get_children():
		_collect_glb_meshes_kit(ch, cur_xf, out_entries)


static func _spawn_glb_mm(
	parent: Node3D,
	tag: String,
	path: String,
	instances: Array,
	col_box: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	batcher: Batcher = null,
	shadow_sz: Vector2 = Vector2.ZERO,
	shadow_alpha: float = 0.50
) -> void:
	if instances.is_empty() or not ResourceLoader.exists(path):
		return
	var ps: PackedScene = _GLB_CACHE.get(path, null) as PackedScene
	if ps == null:
		ps = load(path) as PackedScene
		_GLB_CACHE[path] = ps
	if ps == null:
		return
	var tmpl := ps.instantiate() as Node3D
	var mesh_entries: Array = []
	for ch in tmpl.get_children():
		_collect_glb_meshes_kit(ch, Transform3D.IDENTITY, mesh_entries)
	if tmpl is MeshInstance3D:
		_collect_glb_meshes_kit(tmpl, Transform3D.IDENTITY, mesh_entries)
	tmpl.free()
	for mi_idx in range(mesh_entries.size()):
		var me: Dictionary = mesh_entries[mi_idx] as Dictionary
		var sub_xf: Transform3D = me["xf"] as Transform3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = me["mesh"] as Mesh
		mm.instance_count = instances.size()
		for i in range(instances.size()):
			var it: Dictionary = instances[i] as Dictionary
			var pos: Vector3 = it["pos"] as Vector3
			var ry: float = float(it.get("rot_y", 0.0))
			var sc: float = float(it.get("scl", 1.0))
			var inst_xf := Transform3D(Basis(Vector3.UP, deg_to_rad(ry)).scaled(Vector3(sc, sc, sc)), pos) * sub_xf
			mm.set_instance_transform(i, inst_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_MM_%d" % [tag, mi_idx]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	if col_box.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.name = "%s_Col" % tag
		sb.collision_layer = 1
		sb.collision_mask = 0
		var bs := BoxShape3D.new()
		bs.size = col_box
		for it_c: Dictionary in instances:
			var cs := CollisionShape3D.new()
			cs.shape = bs
			cs.position = (it_c["pos"] as Vector3) + Vector3(0.0, col_box.y * 0.5, 0.0)
			cs.rotation_degrees.y = float(it_c.get("rot_y", 0.0))
			sb.add_child(cs)
		parent.add_child(sb)
	if batcher != null:
		var eff_sh: Vector2 = shadow_sz
		if eff_sh.length_squared() <= 0.01 and col_box.length_squared() > 0.01:
			eff_sh = Vector2(col_box.x * 1.30, col_box.z * 1.30)
		if eff_sh.length_squared() > 0.01:
			for it_s: Dictionary in instances:
				_queue_contact_shadow(parent, it_s["pos"] as Vector3, eff_sh, shadow_alpha, batcher)


static func _set_shadow_recursive(n: Node, on: bool) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_set_shadow_recursive(c, on)


static func _add_woven_carpet(
	parent: Node3D,
	batcher: Batcher,
	pos: Vector3,
	sz: Vector2,
	tex_key: String = "interior_carpet_crimson",
	rot_y: float = 0.0
) -> void:
	var holder := Node3D.new()
	holder.name = "WovenCarpet"
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)

	var mat_gold_trim := batcher.get_world_mat("interior_wood_wall", 1.2, Color(0.62, 0.46, 0.20), 0.85, 0.0, 0.56, 0.26)
	var mat_carpet := batcher.get_carpet_mat(tex_key, 2.2)
	# Subtle antique-gold brocade outer border (0.014m) + main woven rug body (0.018m -> ZERO Z-fight!)
	_add_prop_box(holder, Vector3(0.0, 0.007, 0.0), Vector3(sz.x + 0.28, 0.014, sz.y + 0.28), mat_gold_trim, Vector3.ZERO, false, false)
	_add_prop_box(holder, Vector3(0.0, 0.009, 0.0), Vector3(sz.x, 0.018, sz.y), mat_carpet, Vector3.ZERO, false, false)


static func _add_indoor_lantern(
	parent: Node3D,
	lights_arr: Array,
	pos: Vector3,
	floor_tag: int = 1,
	energy: float = 1.55,
	rng: float = 11.5,
	col: Color = Color(1.0, 0.76, 0.46)
) -> void:
	_spawn_glb(parent, "IndoorLantern", "res://assets/models/interiors/int_palace_lantern.glb", pos, 0.0, 0.92)
	var pl := OmniLight3D.new()
	pl.light_color = col
	pl.light_energy = energy
	pl.omni_range = rng
	pl.omni_attenuation = 1.25
	pl.distance_fade_enabled = true
	pl.distance_fade_begin = 16.0
	pl.distance_fade_length = 6.0
	pl.shadow_enabled = false
	pl.visible = false
	pl.position = pos + Vector3(0.0, -0.35, 0.0)
	parent.add_child(pl)
	lights_arr.append({"light": pl, "base": energy, "floor": floor_tag})


## Grounded Jiangnan carved-walnut standing palace lantern (落地雕木宫灯架) — ZERO floating ceiling rods after cutaway!
static func _add_standing_palace_lantern(
	parent: Node3D,
	lights_arr: Array,
	batcher: Batcher,
	pos: Vector3,
	arm_dir: Vector3,
	floor_tag: int = 2,
	energy: float = 1.55,
	rng: float = 13.5,
	col: Color = Color(1.0, 0.76, 0.46)
) -> void:
	var mat_walnut := batcher.get_world_mat("interior_wood_wall", 1.6, Color(0.32, 0.20, 0.12), 1.05, 0.0, 0.40, 0.34)
	var mat_gold := batcher.get_solid_mat(Color(0.84, 0.66, 0.26), 0.34, Color.BLACK, 0.0, 0.55)
	var mat_crimson := batcher.get_solid_mat(Color(0.66, 0.16, 0.12), 0.52)
	var mat_silk_glow := batcher.get_solid_mat(Color(1.0, 0.86, 0.58), 0.35, Color(1.0, 0.68, 0.30), 1.45)

	var dir_xz := Vector3(arm_dir.x, 0.0, arm_dir.z)
	if dir_xz.length_squared() < 0.01:
		dir_xz = Vector3(-1.0, 0.0, 0.0)
	else:
		dir_xz = dir_xz.normalized()
	var arm_yaw := rad_to_deg(atan2(dir_xz.x, dir_xz.z))

	# Stepped carved wooden base pedestal + vertical post + cantilevered scroll arm
	_add_prop_box(parent, pos + Vector3(0.0, 0.05, 0.0), Vector3(0.56, 0.10, 0.56), mat_walnut)
	_add_prop_box(parent, pos + Vector3(0.0, 0.14, 0.0), Vector3(0.36, 0.08, 0.36), mat_walnut)
	_add_prop_box(parent, pos + Vector3(0.0, 0.20, 0.0), Vector3(0.18, 0.06, 0.18), mat_gold)
	_add_prop_box(parent, pos + Vector3(0.0, 1.24, 0.0), Vector3(0.09, 2.04, 0.09), mat_walnut)
	_add_prop_box(parent, pos + Vector3(0.0, 2.28, 0.0), Vector3(0.15, 0.08, 0.15), mat_gold)
	var arm_mid: Vector3 = pos + Vector3(0.0, 2.18, 0.0) + dir_xz * 0.20
	_add_prop_box(parent, arm_mid, Vector3(0.07, 0.07, 0.44), mat_walnut, Vector3(0.0, arm_yaw, 0.0))
	var lan_c: Vector3 = pos + Vector3(0.0, 1.84, 0.0) + dir_xz * 0.36
	# Lantern suspension link + pagoda cap + silk glow body + bottom tassel collar
	_add_prop_box(parent, lan_c + Vector3(0.0, 0.28, 0.0), Vector3(0.03, 0.14, 0.03), mat_gold)
	_add_prop_box(parent, lan_c + Vector3(0.0, 0.21, 0.0), Vector3(0.40, 0.06, 0.40), mat_walnut)
	_add_prop_box(parent, lan_c, Vector3(0.30, 0.36, 0.30), mat_silk_glow)
	for sx: float in [-0.16, 0.16]:
		for sz: float in [-0.16, 0.16]:
			_add_prop_box(parent, lan_c + Vector3(sx, 0.0, sz), Vector3(0.035, 0.38, 0.035), mat_walnut)
	_add_prop_box(parent, lan_c + Vector3(0.0, -0.20, 0.0), Vector3(0.36, 0.05, 0.36), mat_walnut)
	_add_prop_box(parent, lan_c + Vector3(0.0, -0.32, 0.0), Vector3(0.06, 0.20, 0.06), mat_crimson)

	var pl := OmniLight3D.new()
	pl.light_color = col
	pl.light_energy = energy
	pl.omni_range = rng
	pl.omni_attenuation = 1.12
	pl.distance_fade_enabled = true
	pl.distance_fade_begin = 28.0
	pl.distance_fade_length = 8.0
	pl.shadow_enabled = false
	pl.visible = false
	pl.position = lan_c + Vector3(0.0, 0.25, 0.0)
	parent.add_child(pl)
	lights_arr.append({"light": pl, "base": energy, "floor": floor_tag})


## Sculpted forged-iron cellar wall torch sconce (壁挂铁架火把) — all primitives auto-batched into 0 extra MeshInstance3Ds!
static func _add_cellar_wall_torch(
	parent: Node3D,
	lights_arr: Array,
	pos: Vector3,
	inward_dir: Vector3,
	mat_iron: Material,
	mat_walnut: Material,
	mat_flame_outer: Material,
	mat_flame_core: Material,
	col: Color,
	floor_tag: int = -1
) -> void:
	var dir_n := Vector3(inward_dir.x, 0.0, inward_dir.z)
	dir_n = dir_n.normalized() if dir_n.length_squared() > 0.01 else Vector3(0.0, 0.0, 1.0)
	var yaw_d := rad_to_deg(atan2(dir_n.x, dir_n.z))
	# Forged iron wall backplate + mounting rivets + upper/lower iron ring brackets
	_add_prop_box(parent, pos, Vector3(0.20, 0.56, 0.06), mat_iron, Vector3(0.0, yaw_d, 0.0))
	_add_prop_box(parent, pos + Vector3(0.0, 0.10, 0.0) + dir_n * 0.13, Vector3(0.14, 0.055, 0.26), mat_iron, Vector3(0.0, yaw_d, 0.0))
	_add_prop_box(parent, pos + Vector3(0.0, -0.14, 0.0) + dir_n * 0.09, Vector3(0.11, 0.05, 0.18), mat_iron, Vector3(0.0, yaw_d, 0.0))
	# Angled charred wooden torch shaft tilted 22 deg inward into vault
	var shaft_c: Vector3 = pos + Vector3(0.0, 0.04, 0.0) + dir_n * 0.20
	_add_prop_cyl(parent, shaft_c, 0.046, 0.032, 0.62, mat_walnut, Vector3(22.0, yaw_d, 0.0), 8)
	# Flared forged-iron fire basket / brazier cup + protective rim
	var cup_c: Vector3 = pos + Vector3(0.0, 0.34, 0.0) + dir_n * 0.32
	_add_prop_cyl(parent, cup_c, 0.135, 0.058, 0.16, mat_iron, Vector3(14.0, yaw_d, 0.0), 8)
	_add_prop_cyl(parent, cup_c + Vector3(0.0, 0.07, 0.0) + dir_n * 0.02, 0.155, 0.145, 0.04, mat_iron, Vector3(14.0, yaw_d, 0.0), 8)
	# Layered tapered flame cones (warm orange outer plume + bright golden inner core)
	var fl_base: Vector3 = cup_c + Vector3(0.0, 0.20, 0.0) + dir_n * 0.03
	_add_prop_cyl(parent, fl_base, 0.018, 0.11, 0.32, mat_flame_outer, Vector3(0.0, yaw_d, 0.0), 8)
	_add_prop_cyl(parent, fl_base + Vector3(0.0, 0.04, 0.0), 0.010, 0.062, 0.26, mat_flame_core, Vector3(0.0, yaw_d, 0.0), 8)

	var c_pl := OmniLight3D.new()
	c_pl.light_color = col
	c_pl.light_energy = 1.85
	c_pl.omni_range = 9.5
	c_pl.omni_attenuation = 1.55
	c_pl.distance_fade_enabled = true
	c_pl.distance_fade_begin = 28.0
	c_pl.distance_fade_length = 8.0
	c_pl.shadow_enabled = false
	c_pl.visible = false
	c_pl.position = fl_base + dir_n * 0.42
	parent.add_child(c_pl)
	lights_arr.append({"light": c_pl, "base": 1.85, "floor": floor_tag})


## 落地三足铁火盆（美术质感轮）：铁盆 + 炭床 + 三簇火焰 + 一盏暖色点光，全部合批
static func _add_cellar_brazier(
	parent: Node3D,
	lights_arr: Array,
	pos: Vector3,
	mat_iron: Material,
	mat_coal: Material,
	mat_flame_outer: Material,
	mat_flame_core: Material
) -> void:
	for li in range(3):
		var ang: float = TAU * float(li) / 3.0 + 0.35
		var leg_off := Vector3(cos(ang), 0.0, sin(ang)) * 0.24
		var tilt_axis_deg: float = rad_to_deg(ang)
		_add_prop_cyl(parent, pos + leg_off + Vector3(0.0, 0.30, 0.0), 0.026, 0.032, 0.62, mat_iron, Vector3(0.0, -tilt_axis_deg, 9.0), 6)
	_add_prop_cyl(parent, pos + Vector3(0.0, 0.10, 0.0), 0.30, 0.30, 0.035, mat_iron, Vector3.ZERO, 10)
	var bowl_c: Vector3 = pos + Vector3(0.0, 0.70, 0.0)
	_add_prop_cyl(parent, bowl_c, 0.36, 0.20, 0.22, mat_iron, Vector3.ZERO, 12)
	_add_prop_cyl(parent, bowl_c + Vector3(0.0, 0.12, 0.0), 0.40, 0.38, 0.045, mat_iron, Vector3.ZERO, 12)
	_add_prop_cyl(parent, bowl_c + Vector3(0.0, 0.12, 0.0), 0.31, 0.31, 0.05, mat_coal, Vector3.ZERO, 10)
	for fi in range(3):
		var fa: float = TAU * float(fi) / 3.0
		var f_off := Vector3(cos(fa), 0.0, sin(fa)) * 0.11
		var fh: float = 0.40 + 0.08 * float(fi)
		_add_prop_cyl(parent, bowl_c + f_off + Vector3(0.0, 0.15 + fh * 0.5, 0.0), 0.02, 0.13, fh, mat_flame_outer, Vector3.ZERO, 8)
		_add_prop_cyl(parent, bowl_c + f_off + Vector3(0.0, 0.15 + fh * 0.42, 0.0), 0.01, 0.07, fh * 0.78, mat_flame_core, Vector3.ZERO, 8)
	var b_pl := OmniLight3D.new()
	b_pl.name = "CellarBrazierLight"
	b_pl.light_color = Color(1.0, 0.60, 0.28)
	b_pl.light_energy = 3.2
	b_pl.omni_range = 7.5
	b_pl.omni_attenuation = 1.35
	b_pl.shadow_enabled = false
	b_pl.light_specular = 0.35
	b_pl.visible = false
	b_pl.position = bowl_c + Vector3(0.0, 0.75, 0.0)
	parent.add_child(b_pl)
	lights_arr.append({"light": b_pl, "base": 3.2, "floor": -1})


## Hero-quality Cheng Iron-Bound Strongbox (徽州程氏铁箍密箱) — all geometry auto-batched into 0 extra MeshInstance3Ds!
static func _add_cheng_iron_strongbox(
	parent: Node3D,
	lights_arr: Array,
	batcher: Batcher,
	chest_pos: Vector3,
	mat_walnut: Material,
	mat_wood: Material,
	mat_gold: Material,
	mat_crimson: Material,
	mat_stone: Material
) -> void:
	var mat_iron_dark := batcher.get_iron_mat(Color(0.22, 0.25, 0.29), 1.1, 0.80, 0.34)
	var mat_keyhole := batcher.get_solid_mat(Color(0.04, 0.04, 0.045), 0.95)
	var mat_brass_hi := batcher.get_solid_mat(Color(0.94, 0.76, 0.32), 0.24, Color(0.90, 0.68, 0.22), 0.28, 0.72)

	# 1. Stepped carved bluestone & dark timber treasure dais grounding the strongbox
	_add_prop_box(parent, chest_pos + Vector3(0.0, 0.05, 0.0), Vector3(1.88, 0.10, 1.36), mat_stone)
	_add_prop_box(parent, chest_pos + Vector3(0.0, 0.13, 0.0), Vector3(1.66, 0.07, 1.14), mat_iron_dark)

	# 2. Dark lacquered walnut strongbox body with recessed inner wood panels & 4 forged corner feet
	var by := 0.165
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.34, 0.0), Vector3(1.46, 0.66, 0.94), mat_walnut, Vector3.ZERO, true)
	# Recessed warm wood inlay panels on front, back & sides for carpentry relief
	_add_prop_box(parent, chest_pos + Vector3(-0.34, by + 0.34, 0.475), Vector3(0.42, 0.42, 0.025), mat_wood)
	_add_prop_box(parent, chest_pos + Vector3(0.34, by + 0.34, 0.475), Vector3(0.42, 0.42, 0.025), mat_wood)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.34, -0.475), Vector3(1.16, 0.42, 0.025), mat_wood)
	for sx: float in [-1.0, 1.0]:
		_add_prop_box(parent, chest_pos + Vector3(sx * 0.735, by + 0.34, 0.0), Vector3(0.025, 0.42, 0.68), mat_wood)
		# Forged iron side carry handles
		_add_prop_box(parent, chest_pos + Vector3(sx * 0.76, by + 0.40, 0.0), Vector3(0.06, 0.07, 0.32), mat_iron_dark)
		_add_prop_box(parent, chest_pos + Vector3(sx * 0.77, by + 0.31, 0.0), Vector3(0.05, 0.14, 0.24), mat_gold)

	# 3. 3-tier cambered arched chest lid
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.71, 0.0), Vector3(1.54, 0.11, 1.02), mat_walnut)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.80, 0.0), Vector3(1.38, 0.09, 0.86), mat_wood)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.87, 0.0), Vector3(1.18, 0.06, 0.64), mat_walnut)

	# 4. Heavy forged-iron strap hoops wrapping front, back & over the arched lid + corner angle brackets
	for hx: float in [-0.54, 0.0, 0.54]:
		var sw := 0.10 if absf(hx) > 0.1 else 0.08
		_add_prop_box(parent, chest_pos + Vector3(hx, by + 0.38, 0.0), Vector3(sw, 0.72, 1.00), mat_iron_dark)
		_add_prop_box(parent, chest_pos + Vector3(hx, by + 0.78, 0.0), Vector3(sw + 0.01, 0.14, 0.90), mat_iron_dark)
		_add_prop_box(parent, chest_pos + Vector3(hx, by + 0.88, 0.0), Vector3(sw + 0.01, 0.07, 0.68), mat_iron_dark)
	# Upper & lower horizontal perimeter iron bands + corner iron guards
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.66, 0.0), Vector3(1.56, 0.055, 1.04), mat_iron_dark)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.05, 0.0), Vector3(1.54, 0.08, 1.02), mat_iron_dark)
	for cx: float in [-0.73, 0.73]:
		for cz: float in [-0.47, 0.47]:
			_add_prop_box(parent, chest_pos + Vector3(cx, by + 0.35, cz), Vector3(0.11, 0.68, 0.11), mat_iron_dark)
			_add_prop_box(parent, chest_pos + Vector3(cx, by + 0.66, cz), Vector3(0.13, 0.09, 0.13), mat_gold)

	# 5. Ornate antique-gold lock escutcheon plate, heavy brass padlock & Cheng crimson wax seal emblem
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.56, 0.50), Vector3(0.36, 0.32, 0.05), mat_brass_hi)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.64, 0.53), Vector3(0.16, 0.14, 0.05), mat_iron_dark)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.52, 0.545), Vector3(0.16, 0.18, 0.065), mat_brass_hi)
	_add_prop_box(parent, chest_pos + Vector3(0.0, by + 0.51, 0.58), Vector3(0.035, 0.08, 0.02), mat_keyhole)
	# Cheng family crimson lacquer seal strip draped across front-right lid seam
	_add_prop_box(parent, chest_pos + Vector3(0.28, by + 0.62, 0.515), Vector3(0.13, 0.24, 0.03), mat_crimson)
	_add_prop_box(parent, chest_pos + Vector3(0.28, by + 0.62, 0.532), Vector3(0.09, 0.09, 0.02), mat_gold)

	# Subtle golden treasure accent light illuminating iron hoops & brass lock
	var box_pl := OmniLight3D.new()
	box_pl.light_color = Color(1.0, 0.78, 0.38)
	box_pl.light_energy = 0.85
	box_pl.omni_range = 4.4
	box_pl.omni_attenuation = 1.4
	box_pl.shadow_enabled = false
	box_pl.visible = false
	box_pl.position = chest_pos + Vector3(0.0, 1.55, 0.65)
	parent.add_child(box_pl)
	lights_arr.append({"light": box_pl, "base": 0.85, "floor": -1})


static func _add_wall_plaque(
	parent: Node3D,
	batcher: Batcher,
	text_cn: String,
	pos: Vector3,
	rot_y: float,
	font_body: Font,
	w: float = 3.2,
	h: float = 0.90
) -> void:
	# 3-layer sculpted indoor calligraphic plaque: outer gilded bezel + corner bosses + walnut frame + dark lacquer core
	var mat_gold := batcher.get_solid_mat(Color(0.84, 0.66, 0.26), 0.34, Color.BLACK, 0.0, 0.55)
	var mat_walnut := batcher.get_world_mat("interior_wood_wall", 1.4, Color(0.32, 0.20, 0.12), 1.05, 0.0, 0.42, 0.34)
	var mat_lacquer := batcher.get_world_mat("interior_wood_wall", 1.6, Color(0.11, 0.075, 0.055), 0.85, 0.0, 0.34, 0.42)

	var holder := Node3D.new()
	holder.name = "SculptedWallPlaque"
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)

	# Layer 1: Outer carved antique-gold bezel + 4 raised corner finial bosses (金边雕角)
	_add_prop_box(holder, Vector3(0.0, 0.0, 0.0), Vector3(w + 0.14, h + 0.14, 0.09), mat_gold)
	for cx: float in [-1.0, 1.0]:
		for cy: float in [-1.0, 1.0]:
			_add_prop_box(holder, Vector3(cx * (w * 0.5 + 0.03), cy * (h * 0.5 + 0.03), 0.045), Vector3(0.20, 0.20, 0.13), mat_gold)

	# Layer 2: Sculpted 4-sided raised deep walnut molding rails creating a true recessed shadow box
	var rail_t: float = 0.11
	_add_prop_box(holder, Vector3(0.0, h * 0.5 - rail_t * 0.5, 0.055), Vector3(w, rail_t, 0.10), mat_walnut)
	_add_prop_box(holder, Vector3(0.0, -h * 0.5 + rail_t * 0.5, 0.055), Vector3(w, rail_t, 0.10), mat_walnut)
	_add_prop_box(holder, Vector3(-w * 0.5 + rail_t * 0.5, 0.0, 0.055), Vector3(rail_t, h - rail_t * 1.6, 0.10), mat_walnut)
	_add_prop_box(holder, Vector3(w * 0.5 - rail_t * 0.5, 0.0, 0.055), Vector3(rail_t, h - rail_t * 1.6, 0.10), mat_walnut)

	# Layer 3: Recessed dark obsidian-lacquer core + thin inner gold inlay + embossed 3D calligraphy
	_add_prop_box(holder, Vector3(0.0, 0.0, 0.032), Vector3(w - 0.20, h - 0.20, 0.06), mat_lacquer)
	_add_prop_box(holder, Vector3(0.0, h * 0.5 - rail_t - 0.025, 0.068), Vector3(w - 0.24, 0.025, 0.02), mat_gold)
	_add_prop_box(holder, Vector3(0.0, -h * 0.5 + rail_t + 0.025, 0.068), Vector3(w - 0.24, 0.025, 0.02), mat_gold)

	var lbl := Label3D.new()
	lbl.text = text_cn
	lbl.font_size = 60
	lbl.pixel_size = 0.0084
	lbl.modulate = Color(0.98, 0.85, 0.42)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.03, 0.02)
	if font_body != null:
		lbl.font = font_body
	lbl.position = Vector3(0.0, 0.0, 0.095)
	holder.add_child(lbl)


static func _add_cutaway_sign_plaque(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	text_cn: String,
	pos: Vector3,
	rot_y: float,
	font_body: Font
) -> void:
	# 3-layer exterior carved gold-framed plaque (cuts cleanly with building cutaway system!)
	var w: float = 3.50
	var h: float = 0.98
	var rail_t: float = 0.11
	var b_rot := Basis(Vector3.UP, deg_to_rad(rot_y))
	var rot_v := Vector3(0.0, rot_y, 0.0)
	var gold_tint := Color(0.84, 0.66, 0.28)
	var walnut_tint := Color(0.32, 0.20, 0.12)
	var lacquer_tint := Color(0.11, 0.075, 0.055)

	# Layer 1: Outer carved gold bezel + 4 raised corner finial bosses (外金边雕角)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos, Vector3(w + 0.14, h + 0.14, 0.11), "interior_wood_wall", 1.2, gold_tint, rot_v, false, false, false)
	for cx: float in [-1.0, 1.0]:
		for cy: float in [-1.0, 1.0]:
			var cp: Vector3 = pos + b_rot * Vector3(cx * (w * 0.5 + 0.04), cy * (h * 0.5 + 0.04), 0.045)
			_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
				cp, Vector3(0.22, 0.22, 0.15), "interior_wood_wall", 1.0, gold_tint * 1.06, rot_v, false, false, false)

	# Layer 2: Raised deep walnut 4-sided molding rails (深胡桃木框)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + b_rot * Vector3(0.0, h * 0.5 - rail_t * 0.5, 0.065), Vector3(w, rail_t, 0.10), "interior_wood_wall", 1.4, walnut_tint, rot_v, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + b_rot * Vector3(0.0, -h * 0.5 + rail_t * 0.5, 0.065), Vector3(w, rail_t, 0.10), "interior_wood_wall", 1.4, walnut_tint, rot_v, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + b_rot * Vector3(-w * 0.5 + rail_t * 0.5, 0.0, 0.065), Vector3(rail_t, h - rail_t * 1.6, 0.10), "interior_wood_wall", 1.4, walnut_tint, rot_v, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + b_rot * Vector3(w * 0.5 - rail_t * 0.5, 0.0, 0.065), Vector3(rail_t, h - rail_t * 1.6, 0.10), "interior_wood_wall", 1.4, walnut_tint, rot_v, false, false, false)

	# Layer 3: Recessed dark obsidian-lacquer plaque core + embossed golden calligraphy (暗漆匾心 + 立体字)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + b_rot * Vector3(0.0, 0.0, 0.042), Vector3(w - 0.20, h - 0.20, 0.07), "interior_wood_wall", 1.8, lacquer_tint, rot_v, false, false, false)

	var lbl := Label3D.new()
	lbl.text = text_cn
	lbl.font_size = 48
	lbl.pixel_size = 0.0074
	lbl.modulate = Color(0.98, 0.86, 0.44)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.03, 0.02)
	if font_body != null:
		lbl.font = font_body
	lbl.position = pos + b_rot * Vector3(0.0, 0.0, 0.115)
	lbl.rotation_degrees.y = rot_y
	parent.add_child(lbl)
	# Hide exterior plaque smoothly with roof cutaway
	(groups["roof"]["meshes"] as Array).append(lbl)


static func _add_gable_triangle(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	pos: Vector3,
	thickness_x: float,
	span_z: float,
	height_y: float,
	tex_key: String,
	tint: Color
) -> MeshInstance3D:
	var grp: Dictionary = groups[group_key] as Dictionary
	var wp_lo: Vector3 = root_xf * pos
	var wp_hi: Vector3 = root_xf * (pos + Vector3(0.0, height_y, 0.0))
	grp["y_min"] = minf(float(grp.get("y_min", 999.0)), minf(wp_lo.y, wp_hi.y))
	grp["y_max"] = maxf(float(grp.get("y_max", -999.0)), maxf(wp_lo.y, wp_hi.y))

	var hx: float = thickness_x * 0.5
	var hz: float = span_z * 0.5
	if bool(_CUR_BATCH.get("active", false)):
		var sm_b: ShaderMaterial = batcher.get_cutaway_group_mat(group_mats, group_key, tex_key, 2.6, Color.WHITE, true)
		_register_group_mat(grp, sm_b)
		var bkey := "%d|%s|%d|1" % [parent.get_instance_id(), group_key, sm_b.get_instance_id()]
		var cbuckets: Dictionary = _CUR_BATCH["cut_buckets"] as Dictionary
		if not cbuckets.has(bkey):
			cbuckets[bkey] = {"parent": parent, "group_key": group_key, "mat": sm_b, "shadow": true, "boxes": [], "tris": []}
		var lcol: Color = tint.srgb_to_linear()
		var tris: Array = cbuckets[bkey]["tris"] as Array
		tris.append({
			"col": lcol,
			"n": Vector3(1, 0, 0),
			"p": [pos + Vector3(hx, 0.0, -hz), pos + Vector3(hx, 0.0, hz), pos + Vector3(hx, height_y, 0.0)],
			"u": [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)],
		})
		tris.append({
			"col": lcol,
			"n": Vector3(-1, 0, 0),
			"p": [pos + Vector3(-hx, 0.0, hz), pos + Vector3(-hx, 0.0, -hz), pos + Vector3(-hx, height_y, 0.0)],
			"u": [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)],
		})
		return null

	var sm: ShaderMaterial = batcher.get_cutaway_group_mat(group_mats, group_key, tex_key, 2.6, tint, true)
	_register_group_mat(grp, sm)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(1, 0, 0))
	st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(hx, 0.0, -hz))
	st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(hx, 0.0, hz))
	st.set_uv(Vector2(0.5, 1)); st.add_vertex(Vector3(hx, height_y, 0.0))
	st.set_normal(Vector3(-1, 0, 0))
	st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(-hx, 0.0, hz))
	st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(-hx, 0.0, -hz))
	st.set_uv(Vector2(0.5, 1)); st.add_vertex(Vector3(-hx, height_y, 0.0))
	st.generate_tangents()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = sm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	(grp["meshes"] as Array).append(mi)
	return mi


static func _add_gable_triangle_z(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	pos: Vector3,
	span_x: float,
	thickness_z: float,
	height_y: float,
	tex_key: String,
	tint: Color
) -> void:
	var grp: Dictionary = groups[group_key] as Dictionary
	var wp_lo: Vector3 = root_xf * pos
	var wp_hi: Vector3 = root_xf * (pos + Vector3(0.0, height_y, 0.0))
	grp["y_min"] = minf(float(grp.get("y_min", 999.0)), minf(wp_lo.y, wp_hi.y))
	grp["y_max"] = maxf(float(grp.get("y_max", -999.0)), maxf(wp_lo.y, wp_hi.y))
	var hx: float = span_x * 0.5
	var hz: float = thickness_z * 0.5
	if bool(_CUR_BATCH.get("active", false)):
		var sm_b: ShaderMaterial = batcher.get_cutaway_group_mat(group_mats, group_key, tex_key, 2.2, Color.WHITE, true)
		_register_group_mat(grp, sm_b)
		var bkey := "%d|%s|%d|1" % [parent.get_instance_id(), group_key, sm_b.get_instance_id()]
		var cbuckets: Dictionary = _CUR_BATCH["cut_buckets"] as Dictionary
		if not cbuckets.has(bkey):
			cbuckets[bkey] = {"parent": parent, "group_key": group_key, "mat": sm_b, "shadow": true, "boxes": [], "tris": []}
		var lcol: Color = tint.srgb_to_linear()
		var tris: Array = cbuckets[bkey]["tris"] as Array
		tris.append({
			"col": lcol,
			"n": Vector3(0, 0, 1),
			"p": [pos + Vector3(-hx, 0.0, hz), pos + Vector3(hx, 0.0, hz), pos + Vector3(0.0, height_y, hz)],
			"u": [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)],
		})
		tris.append({
			"col": lcol,
			"n": Vector3(0, 0, -1),
			"p": [pos + Vector3(hx, 0.0, -hz), pos + Vector3(-hx, 0.0, -hz), pos + Vector3(0.0, height_y, -hz)],
			"u": [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)],
		})


static func _add_cut_lantern(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	pos: Vector3,
	r_mid: float,
	h: float,
	lan_tint: Color,
	wood_tint: Color,
	emissive_e: float = 0.88
) -> void:
	# Sculpted 8-sided silk Jiangnan palace lantern + walnut top/bottom caps + hanging tassel inside cutaway group (0 extra MeshInstance3Ds!)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + Vector3(0.0, h * 0.56, 0.0), Vector3(0.04, 0.16, 0.04), "interior_wood_wall", 1.2, wood_tint, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + Vector3(0.0, h * 0.46, 0.0), Vector3(r_mid * 1.45, 0.06, r_mid * 1.45), "interior_wood_wall", 1.2, wood_tint, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + Vector3(0.0, -h * 0.46, 0.0), Vector3(r_mid * 1.32, 0.05, r_mid * 1.32), "interior_wood_wall", 1.2, wood_tint, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		pos + Vector3(0.0, -h * 0.66, 0.0), Vector3(0.05, 0.24, 0.05), "jiangnan_crimson_pillar", 1.2, Color(0.76, 0.16, 0.12), Vector3.ZERO, false, false, false)
	if not bool(_CUR_BATCH.get("active", false)):
		return
	var grp: Dictionary = groups[group_key] as Dictionary
	var sm: ShaderMaterial = batcher.get_cutaway_group_mat(group_mats, group_key, "jiangnan_crimson_pillar", 1.2, Color.WHITE, false, emissive_e)
	_register_group_mat(grp, sm)
	var bkey := "%d|%s|%d|0" % [parent.get_instance_id(), group_key, sm.get_instance_id()]
	var cbuckets: Dictionary = _CUR_BATCH["cut_buckets"] as Dictionary
	if not cbuckets.has(bkey):
		cbuckets[bkey] = {"parent": parent, "group_key": group_key, "mat": sm, "shadow": false, "boxes": [], "tris": []}
	var tris: Array = cbuckets[bkey]["tris"] as Array
	var lcol: Color = lan_tint.srgb_to_linear()
	var rings := [
		[-h * 0.44, r_mid * 0.56],
		[-h * 0.20, r_mid * 0.96],
		[0.0, r_mid * 1.04],
		[h * 0.20, r_mid * 0.96],
		[h * 0.44, r_mid * 0.56],
	]
	var segs := 8
	for ri in range(rings.size() - 1):
		var y0: float = float((rings[ri] as Array)[0])
		var r0: float = float((rings[ri] as Array)[1])
		var y1: float = float((rings[ri + 1] as Array)[0])
		var r1: float = float((rings[ri + 1] as Array)[1])
		for si in range(segs):
			var a0: float = float(si) / float(segs) * TAU
			var a1: float = float(si + 1) / float(segs) * TAU
			var ca0 := cos(a0); var sa0 := sin(a0)
			var ca1 := cos(a1); var sa1 := sin(a1)
			var p00 := pos + Vector3(ca0 * r0, y0, sa0 * r0)
			var p10 := pos + Vector3(ca1 * r0, y0, sa1 * r0)
			var p01 := pos + Vector3(ca0 * r1, y1, sa0 * r1)
			var p11 := pos + Vector3(ca1 * r1, y1, sa1 * r1)
			var nm := Vector3(cos((a0 + a1) * 0.5), 0.15, sin((a0 + a1) * 0.5)).normalized()
			tris.append({"col": lcol, "n": nm, "p": [p01, p11, p10], "u": [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]})
			tris.append({"col": lcol, "n": nm, "p": [p01, p10, p00], "u": [Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]})


static func _add_chinese_window(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	center: Vector3,
	win_w: float,
	win_h: float,
	out_dir_z: float,
	wood_tint: Color
) -> void:
	var dz: float = out_dir_z
	# 1. Deep recessed dark-walnut shadow reveal box behind the window frame (gives real architectural depth!)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, 0.0, dz * 0.015), Vector3(win_w + 0.08, win_h + 0.08, 0.05), "interior_wood_wall", 1.4, wood_tint * 0.38, Vector3.ZERO, false, false, false)
	# 2. Recessed warm mulberry-paper lattice backing (low emissive=0.04 so daytime windows look natural & matte, warming softly at night!)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, 0.0, dz * 0.035), Vector3(win_w - 0.06, win_h - 0.06, 0.04), "interior_lattice_paper", 1.2, Color(0.82, 0.75, 0.62), Vector3.ZERO, false, false, false, 0.04)
	# 3. Recessed 3D dark-walnut carved mullion crossbars + inner perimeter sash sitting cleanly between paper and outer frame
	for mx: float in [-win_w * 0.30, 0.0, win_w * 0.30]:
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(mx, 0.0, dz * 0.085), Vector3(0.055, win_h - 0.04, 0.07), "interior_wood_wall", 1.4, wood_tint * 0.62, Vector3.ZERO, false, false, false)
	for my: float in [-win_h * 0.28, 0.0, win_h * 0.28]:
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(0.0, my, dz * 0.085), Vector3(win_w - 0.04, 0.055, 0.07), "interior_wood_wall", 1.4, wood_tint * 0.62, Vector3.ZERO, false, false, false)
	# 4. Deep projecting dark-walnut outer surround frame, projecting top drip-hood lintel & carved bluestone sill
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, win_h * 0.5 + 0.07, dz * 0.14), Vector3(win_w + 0.36, 0.16, 0.28), "interior_wood_wall", 1.6, wood_tint * 0.72, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, win_h * 0.5 + 0.17, dz * 0.18), Vector3(win_w + 0.48, 0.09, 0.32), "jiangnan_slate_tile", 1.4, Color(0.36, 0.40, 0.45), Vector3(dz * 12.0, 0.0, 0.0), false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, -win_h * 0.5 - 0.07, dz * 0.16), Vector3(win_w + 0.42, 0.18, 0.34), "jiangnan_plinth_curb", 1.5, Color(0.58, 0.62, 0.60), Vector3.ZERO, false, false, false)
	for sx: float in [-1.0, 1.0]:
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(sx * (win_w * 0.5 + 0.07), 0.0, dz * 0.13), Vector3(0.16, win_h + 0.16, 0.26), "interior_wood_wall", 1.6, wood_tint * 0.74, Vector3.ZERO, false, false, false)


static func _add_cut_quad(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	desired_n: Vector3,
	tex_key: String,
	world_tile_m: float = 2.0,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	cast_shadow: bool = false,
	emissive_e: float = 0.0
) -> void:
	var grp: Dictionary = groups[group_key] as Dictionary
	var y_lo: float = minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var y_hi: float = maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	var wp_lo: Vector3 = root_xf * Vector3(p0.x, y_lo, p0.z)
	var wp_hi: Vector3 = root_xf * Vector3(p0.x, y_hi, p0.z)
	grp["y_min"] = minf(float(grp.get("y_min", 999.0)), minf(wp_lo.y, wp_hi.y))
	grp["y_max"] = maxf(float(grp.get("y_max", -999.0)), maxf(wp_lo.y, wp_hi.y))

	var a0 := p0; var a1 := p1; var a2 := p2; var a3 := p3
	var n_calc: Vector3 = (a2 - a0).cross(a1 - a0)
	var eff_n: Vector3 = desired_n.normalized() if desired_n.length_squared() > 0.0001 else (n_calc.normalized() if n_calc.length_squared() > 0.0001 else Vector3.UP)
	if n_calc.dot(eff_n) < 0.0:
		var tmp := a1; a1 = a3; a3 = tmp
	var u_len: float = maxf(0.15, a1.distance_to(a0) / maxf(0.4, world_tile_m))
	var v_len: float = maxf(0.15, a3.distance_to(a0) / maxf(0.4, world_tile_m))

	if bool(_CUR_BATCH.get("active", false)):
		var eff_tile: float = _canonical_cut_tile(tex_key, world_tile_m)
		var sm: ShaderMaterial = batcher.get_cutaway_group_mat(
			group_mats, group_key, tex_key, eff_tile, Color.WHITE, double_sided, emissive_e
		)
		_register_group_mat(grp, sm)
		var bkey := "%d|%s|%d|%d" % [parent.get_instance_id(), group_key, sm.get_instance_id(), 1 if cast_shadow else 0]
		var cbuckets: Dictionary = _CUR_BATCH["cut_buckets"] as Dictionary
		if not cbuckets.has(bkey):
			cbuckets[bkey] = {"parent": parent, "group_key": group_key, "mat": sm, "shadow": cast_shadow, "boxes": [], "tris": []}
		var lcol: Color = tint.srgb_to_linear()
		var tris: Array = cbuckets[bkey]["tris"] as Array
		tris.append({"col": lcol, "n": eff_n, "p": [a0, a1, a2], "u": [Vector2(0.0, 0.0), Vector2(u_len, 0.0), Vector2(u_len, v_len)]})
		tris.append({"col": lcol, "n": eff_n, "p": [a0, a2, a3], "u": [Vector2(0.0, 0.0), Vector2(u_len, v_len), Vector2(0.0, v_len)]})


static func _add_fortress_iron_grate_window(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	group_key: String,
	center: Vector3,
	win_w: float,
	win_h: float,
	out_dir_z: float
) -> void:
	# Fortified Mohist stone-arch / lintel sluice embrasure with heavy forged-iron grate bars (ZERO tavern mulberry paper!)
	var dz: float = out_dir_z
	var stone_dark := Color(0.36, 0.40, 0.42)
	var stone_trim := Color(0.56, 0.60, 0.60)
	var iron_col := Color(0.46, 0.50, 0.56)
	var slit_w: float = win_w * 0.78
	var slit_h: float = win_h * 0.72
	# 1. Deep shadowed cool stone embrasure recess (matte dark blue-slate, ZERO warm yellow tavern glow!)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, 0.0, dz * 0.025), Vector3(slit_w, slit_h, 0.05), "jiangnan_embankment_stone", 1.4, Color(0.12, 0.16, 0.20), Vector3.ZERO, false, false, false)
	# 2. Heavy vertical & horizontal forged-iron fortress grate bars
	for bi in range(5):
		var bx: float = lerpf(-slit_w * 0.38, slit_w * 0.38, float(bi) / 4.0)
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(bx, 0.0, dz * 0.075), Vector3(0.065, slit_h + 0.04, 0.065), "jiangnan_plinth_curb", 1.2, iron_col, Vector3.ZERO, false, false, false)
	for by: float in [-slit_h * 0.24, slit_h * 0.24]:
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(0.0, by, dz * 0.085), Vector3(slit_w + 0.06, 0.075, 0.075), "jiangnan_plinth_curb", 1.2, iron_col, Vector3.ZERO, false, false, false)
	# 3. Heavy hewn-granite keystone lintel, stepped stone jambs & sloped granite sill
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, slit_h * 0.5 + 0.14, dz * 0.13), Vector3(slit_w + 0.54, 0.28, 0.26), "jiangnan_plinth_curb", 1.5, stone_trim, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, slit_h * 0.5 + 0.22, dz * 0.16), Vector3(0.36, 0.34, 0.30), "jiangnan_embankment_stone", 1.4, stone_dark, Vector3.ZERO, false, false, false)
	_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
		center + Vector3(0.0, -slit_h * 0.5 - 0.11, dz * 0.15), Vector3(slit_w + 0.52, 0.22, 0.32), "jiangnan_plinth_curb", 1.5, stone_trim, Vector3.ZERO, false, false, false)
	for sx: float in [-1.0, 1.0]:
		_add_cut_box(parent, root_xf, batcher, groups, group_mats, group_key,
			center + Vector3(sx * (slit_w * 0.5 + 0.13), 0.0, dz * 0.12), Vector3(0.26, slit_h + 0.16, 0.24), "jiangnan_embankment_stone", 1.5, stone_dark, Vector3.ZERO, false, false, false)


static func _flower_boat_hull_profile(z: float, w: float) -> Dictionary:
	var az: float = absf(z)
	var hw_top: float
	var y_sheer: float
	var y_water: float
	if az <= 11.2:
		var u: float = az / 11.2
		# Subtle curved Jiangnan midship swell & gentle sheer rise (breaks rigid barge box!)
		hw_top = w * 0.5 + 0.78 + 0.24 * cos(u * PI * 0.5) - 0.26 * (u * u)
		y_sheer = 0.04 + 0.22 * pow(u, 2.1)
		y_water = -0.94
	else:
		var t: float = clampf((az - 11.2) / 8.2, 0.0, 1.0)
		hw_top = (w * 0.5 + 0.52) * pow(maxf(1.0 - t, 0.0), 0.74)
		hw_top = maxf(hw_top, 0.16)
		y_sheer = 0.26 + 1.62 * pow(t, 1.72)
		y_water = -0.94 + 1.88 * pow(t, 2.35)
	var hw_mid: float = hw_top * 0.93
	var hw_bot: float = hw_top * 0.79
	var y_mid: float = lerpf(y_water, y_sheer - 0.16, 0.54)
	return {"hw_top": hw_top, "hw_mid": hw_mid, "hw_bot": hw_bot, "y_sheer": y_sheer, "y_mid": y_mid, "y_water": y_water}


static func _build_flower_boat_hull(
	root: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	w: float,
	d: float,
	plinth_h: float,
	floor_tex: String
) -> void:
	# Continuous 19-station sculpted Jiangnan Pleasure-Boat Hull (curved sheer, flared planks, tapered upturned bow/stern, ZERO 90-deg box corners!)
	var z_pts: Array[float] = [
		-19.4, -18.5, -17.3, -15.8, -14.2, -12.6, -11.2, -8.5, -4.5, 0.0,
		4.5, 8.5, 11.2, 12.6, 14.2, 15.8, 17.3, 18.5, 19.4
	]
	var col_wet := Color(0.16, 0.11, 0.09)
	var col_plank := Color(0.45, 0.26, 0.16)
	var col_gunwale := Color(0.76, 0.21, 0.15)
	var col_gold := Color(0.84, 0.66, 0.30)
	var col_deck := Color(0.74, 0.58, 0.43)

	for i in range(z_pts.size() - 1):
		var z0: float = z_pts[i]
		var z1: float = z_pts[i + 1]
		var p0: Dictionary = _flower_boat_hull_profile(z0, w)
		var p1: Dictionary = _flower_boat_hull_profile(z1, w)
		var yw0: float = float(p0["y_water"]); var yw1: float = float(p1["y_water"])
		var ym0: float = float(p0["y_mid"]); var ym1: float = float(p1["y_mid"])
		var ys0: float = float(p0["y_sheer"]); var ys1: float = float(p1["y_sheer"])
		var hwb0: float = float(p0["hw_bot"]); var hwb1: float = float(p1["hw_bot"])
		var hwm0: float = float(p0["hw_mid"]); var hwm1: float = float(p1["hw_mid"])
		var hwt0: float = float(p0["hw_top"]); var hwt1: float = float(p1["hw_top"])

		for sx: float in [-1.0, 1.0]:
			var out_n := Vector3(sx * 0.92, -0.22, (0.32 if (z0 + z1) > 22.0 else (-0.32 if (z0 + z1) < -22.0 else 0.0))).normalized()
			# Band 1: Wet dark-ebony lower hull strake dipping seamlessly into canal water
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
				Vector3(sx * hwb0, yw0, z0), Vector3(sx * hwb1, yw1, z1),
				Vector3(sx * hwm1, ym1, z1), Vector3(sx * hwm0, ym0, z0),
				out_n, "interior_wood_wall", 1.8, col_wet, true, false)
			# Band 2: Warm lacquered chestnut outward-flared mid-hull planking
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
				Vector3(sx * hwm0, ym0, z0), Vector3(sx * hwm1, ym1, z1),
				Vector3(sx * hwt1, ys1 - 0.15, z1), Vector3(sx * hwt0, ys0 - 0.15, z0),
				out_n, "interior_wood_wall", 1.8, col_plank, true, false)
			# Band 3: Sweeping vermilion-crimson gunwale rail band along sheer line
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
				Vector3(sx * hwt0, ys0 - 0.15, z0), Vector3(sx * hwt1, ys1 - 0.15, z1),
				Vector3(sx * (hwt1 + 0.08), ys1 + 0.06, z1), Vector3(sx * (hwt0 + 0.08), ys0 + 0.06, z0),
				Vector3(sx, 0.18, 0.0), "jiangnan_crimson_pillar", 1.6, col_gunwale, true, false)
			# Band 4: Slim antique-gold gunwale top molding cap
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
				Vector3(sx * (hwt0 + 0.08), ys0 + 0.06, z0), Vector3(sx * (hwt1 + 0.08), ys1 + 0.06, z1),
				Vector3(sx * (hwt1 - 0.14), ys1 + 0.07, z1), Vector3(sx * (hwt0 - 0.14), ys0 + 0.07, z0),
				Vector3.UP, "jiangnan_crimson_pillar", 1.4, col_gold, true, false)

		# Curved continuous foredeck / aftdeck & outer walkway deck surface filling seamlessly inside gunwales
		_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(-hwt0 + 0.06, ys0 - 0.04, z0), Vector3(hwt0 - 0.06, ys0 - 0.04, z0),
			Vector3(hwt1 - 0.06, ys1 - 0.04, z1), Vector3(-hwt1 + 0.06, ys1 - 0.04, z1),
			Vector3.UP, "interior_timber_floor", 2.0, col_deck, true, false)
		# Curved hull keel underside seal (prevents any hollow bottom gap at upturned bow/stern!)
		_add_cut_quad(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(-hwb0, yw0, z0), Vector3(-hwb1, yw1, z1),
			Vector3(hwb1, yw1, z1), Vector3(hwb0, yw0, z0),
			Vector3.DOWN, "interior_wood_wall", 1.8, col_wet, true, false)

	# Curved open bow (+Z) & stern (-Z) carved vermilion balustrades + sculpted gilded upturned prow finials!
	var prow_zs: Array[float] = [12.6, 14.2, 15.8, 17.3]
	for bz_s: float in [-1.0, 1.0]:
		for pi in range(prow_zs.size() - 1):
			var za: float = bz_s * prow_zs[pi]
			var zb: float = bz_s * prow_zs[pi + 1]
			var pa: Dictionary = _flower_boat_hull_profile(za, w)
			var pb: Dictionary = _flower_boat_hull_profile(zb, w)
			var ya: float = float(pa["y_sheer"]); var yb: float = float(pb["y_sheer"])
			var xa: float = float(pa["hw_top"]) - 0.18; var xb: float = float(pb["hw_top"]) - 0.18
			for sx: float in [-1.0, 1.0]:
				var va := Vector3(sx * xa, ya + 0.56, za)
				var vb := Vector3(sx * xb, yb + 0.56, zb)
				var mid_r := (va + vb) * 0.5
				var dv := vb - va
				var rlen: float = dv.length() + 0.06
				var ryaw: float = rad_to_deg(atan2(dv.x, dv.z))
				var rpitch: float = -rad_to_deg(atan2(dv.y, maxf(0.05, Vector2(dv.x, dv.z).length())))
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					mid_r, Vector3(0.11, 0.10, rlen), "jiangnan_crimson_pillar", 1.4, col_gunwale, Vector3(rpitch, ryaw, 0.0), false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					mid_r + Vector3(0.0, -0.24, 0.0), Vector3(0.08, 0.07, rlen), "interior_wood_wall", 1.4, col_plank, Vector3(rpitch, ryaw, 0.0), false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(sx * xb, yb + 0.28, zb), Vector3(0.12, 0.58, 0.12), "jiangnan_crimson_pillar", 1.4, col_gunwale, Vector3.ZERO, false, false, false)
		# Upturned bow/stern gilded scrollwork prow ornament & mooring bollard
		var p_tip: Dictionary = _flower_boat_hull_profile(bz_s * 18.8, w)
		var y_tip: float = float(p_tip["y_sheer"])
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, y_tip + 0.34, bz_s * 19.35), Vector3(0.76, 0.24, 1.25), "jiangnan_crimson_pillar", 1.4, col_gunwale, Vector3(-bz_s * 38.0, 0.0, 0.0), false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, y_tip + 0.72, bz_s * 19.85), Vector3(0.46, 0.20, 0.78), "jiangnan_crimson_pillar", 1.4, col_gold, Vector3(-bz_s * 48.0, 0.0, 0.0), false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, float(_flower_boat_hull_profile(bz_s * 17.3, w)["y_sheer"]) + 0.30, bz_s * 17.3), Vector3(0.32, 0.54, 0.32), "interior_wood_wall", 1.4, col_plank, Vector3.ZERO, false, false, false)

	# East & West boarding apron decks flush with Z=0 gangways + main cabin 1F floor slab
	for side_d_fb: float in [-1.0, 1.0]:
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(side_d_fb * (w * 0.5 + 0.52), 0.01, 0.0), Vector3(1.24, 0.16, 6.2), "interior_timber_floor", 1.8, col_deck, Vector3.ZERO, false, false, false)
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
		Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w + 0.10, plinth_h, d + 0.10), floor_tex, 2.4, Color(0.92, 0.86, 0.78), Vector3.ZERO, false, false, false)


static func _fb_roof_point(u: float, v: float, side_x: float, eave_y: float, ridge_h: float, half_x: float, half_z: float) -> Vector3:
	# Continuous Song/Ming concave Xieshan roof surface with seamless organic corner flying-eave sweep-up (ZERO detached corner squares!)
	var av: float = absf(v)
	var sv: float = 1.0 if v >= 0.0 else -1.0
	var x_mag: float = u * half_x
	var z_mag: float = av * half_z
	# Smooth concave Chinese ju-zhe roof pitch
	var y: float = eave_y + ridge_h * pow(maxf(1.0 - u, 0.0), 1.56)
	# Xieshan end-hip taper past |v| > 0.74 so roof wraps gracefully into a traditional hip-and-gable silhouette
	if av > 0.74:
		var et: float = clampf((av - 0.74) / 0.26, 0.0, 1.0)
		var hip_y: float = eave_y + ridge_h * pow(maxf(1.0 - et, 0.0), 1.48)
		y = minf(y, lerpf(y, hip_y, clampf(et * 1.15, 0.0, 1.0)))
	# Organic continuous upturned corner flying eaves (feiyan qiaojiao) integrated straight into surface mesh!
	var cu: float = clampf((u - 0.52) / 0.48, 0.0, 1.0)
	var cv: float = clampf((av - 0.62) / 0.38, 0.0, 1.0)
	var corner_f: float = pow(cu, 1.85) * pow(cv, 1.85)
	y += 0.68 * corner_f
	x_mag += 0.52 * corner_f
	z_mag += 0.46 * corner_f
	return Vector3(side_x * x_mag, y, sv * z_mag)


static func _build_flower_boat_roof(
	root: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	w: float,
	d: float,
	plinth_h: float,
	eff_2f_local_y: float,
	eave_y: float,
	roof_tex: String
) -> void:
	# === HERO LANDMARK: Sculpted Double-Eave Curved Xieshan Pleasure Boat (Continuous Curved Tile Roof + Swept Corners, ZERO floating corner slabs!) ===
	var fb_roof_tint := Color(0.56, 0.66, 0.74)
	var fb_roof_rib := Color(0.46, 0.55, 0.63)
	var fb_ridge_tint := Color(0.42, 0.48, 0.56)
	var fb_gold_trim := Color(0.86, 0.68, 0.30)
	var fb_wood_trim := Color(0.54, 0.34, 0.20)
	var fb_red_col := Color(0.80, 0.22, 0.15)
	var fb_lan_tint := Color(0.92, 0.22, 0.10)

	# 1. East & West facade warm lattice windows + 2F red-lacquer colonnade + silk palace lanterns (ALL exterior lanterns in "roof" group -> 0 leak in 2F cutaway!)
	for side_x: float in [-1.0, 1.0]:
		var wgrp: String = "wall_E" if side_x > 0.0 else "wall_W"
		var wx_wall: float = side_x * (w * 0.5 + 0.04)
		var wx_ver: float = side_x * (w * 0.5 + 0.72)
		for wz_win: float in [-9.0, -4.8, 4.8, 9.0]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_wall, plinth_h + 2.05, wz_win), Vector3(0.08, 1.56, 2.45), "interior_lattice_paper", 1.2, Color(0.98, 0.84, 0.54), Vector3.ZERO, false, false, false, 0.42)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_wall + side_x * 0.05, plinth_h + 2.05, wz_win), Vector3(0.08, 1.68, 0.10), "interior_wood_wall", 1.4, fb_wood_trim, Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_wall + side_x * 0.05, plinth_h + 2.05, wz_win), Vector3(0.08, 0.09, 2.58), "interior_wood_wall", 1.4, fb_wood_trim, Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_wall, eff_2f_local_y + 1.72, wz_win), Vector3(0.08, 1.42, 2.30), "interior_lattice_paper", 1.2, Color(0.98, 0.86, 0.58), Vector3.ZERO, false, false, false, 0.48)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_wall + side_x * 0.05, eff_2f_local_y + 1.72, wz_win), Vector3(0.08, 1.54, 0.09), "interior_wood_wall", 1.4, fb_wood_trim, Vector3.ZERO, false, false, false)
		# 2F gallery deck & crimson handrails
		_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
			Vector3(side_x * (w * 0.5 + 0.46), eff_2f_local_y - 0.08, 0.0), Vector3(1.02, 0.14, d + 0.9), "interior_timber_floor", 2.0, Color(0.68, 0.54, 0.40), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
			Vector3(wx_ver, eff_2f_local_y + 0.84, 0.0), Vector3(0.12, 0.10, d + 0.8), "jiangnan_crimson_pillar", 1.6, fb_red_col, Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
			Vector3(wx_ver, eff_2f_local_y + 0.42, 0.0), Vector3(0.08, 0.07, d + 0.7), "interior_wood_wall", 1.5, fb_wood_trim, Vector3.ZERO, false, false, false)
		for vz_col: float in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(wx_ver, eff_2f_local_y + 1.82, vz_col), Vector3(0.18, 3.64, 0.18), "jiangnan_crimson_pillar", 1.6, fb_red_col, Vector3.ZERO, false, false, false)
			if absf(vz_col) > 1.0:
				_add_cut_lantern(root, root_xf, batcher, groups, group_mats, "roof",
					Vector3(wx_ver + side_x * 0.36, eave_y - 0.52, vz_col), 0.21, 0.48, fb_lan_tint, fb_wood_trim, 0.86)
				if absf(vz_col) >= 7.5:
					_add_cut_lantern(root, root_xf, batcher, groups, group_mats, "roof",
						Vector3(wx_ver + side_x * 0.30, eff_2f_local_y - 0.62, vz_col), 0.19, 0.44, fb_lan_tint, fb_wood_trim, 0.82)
		for vz_bal: float in [-10.8, -9.4, -6.6, -5.2, -2.6, -1.3, 1.3, 2.6, 5.2, 6.6, 9.4, 10.8]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, wgrp,
				Vector3(wx_ver, eff_2f_local_y + 0.42, vz_bal), Vector3(0.07, 0.80, 0.07), "jiangnan_crimson_pillar", 1.4, fb_red_col, Vector3.ZERO, false, false, false)

	# South & North 2F open viewing balconies + crimson colonnade + warm hanging lanterns
	for side_z: float in [-1.0, 1.0]:
		var zgrp: String = "wall_S" if side_z > 0.0 else "wall_N"
		var vz_e: float = side_z * (d * 0.5 + 0.72)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, zgrp,
			Vector3(0.0, eff_2f_local_y - 0.08, side_z * (d * 0.5 + 0.46)), Vector3(w + 1.4, 0.14, 1.02), "interior_timber_floor", 2.0, Color(0.68, 0.54, 0.40), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, zgrp,
			Vector3(0.0, eff_2f_local_y + 0.84, vz_e), Vector3(w + 1.4, 0.12, 0.10), "jiangnan_crimson_pillar", 1.6, fb_red_col, Vector3.ZERO, false, false, false)
		for vx_col: float in [-5.6, -2.8, 0.0, 2.8, 5.6]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(vx_col, eff_2f_local_y + 1.82, vz_e), Vector3(0.18, 3.64, 0.18), "jiangnan_crimson_pillar", 1.6, fb_red_col, Vector3.ZERO, false, false, false)
			if absf(vx_col) > 0.5:
				_add_cut_lantern(root, root_xf, batcher, groups, group_mats, "roof",
					Vector3(vx_col, eave_y - 0.52, vz_e + side_z * 0.34), 0.21, 0.48, fb_lan_tint, fb_wood_trim, 0.86)

	# 2. Continuous Mitered Curved Lower Waist Eave Ring (腰檐连续环绕 + 柔和拐角起翘，彻底消除孤立黑灰斜板!)
	var ix_w: float = w * 0.5 + 0.22
	var ox_w: float = w * 0.5 + 1.48
	var iz_w: float = d * 0.5 + 0.22
	var oz_w: float = d * 0.5 + 1.48
	var wy_in: float = eff_2f_local_y - 0.04
	var wy_out: float = eff_2f_local_y - 0.44
	var wy_cor: float = eff_2f_local_y - 0.20  # Gentle organic corner upward sweep integrated into mitered ring!
	var w_segs: int = 8
	for side_x: float in [-1.0, 1.0]:
		for si in range(w_segs):
			var t0: float = lerpf(-1.0, 1.0, float(si) / float(w_segs))
			var t1: float = lerpf(-1.0, 1.0, float(si + 1) / float(w_segs))
			var c0: float = pow(clampf((absf(t0) - 0.65) / 0.35, 0.0, 1.0), 1.8)
			var c1: float = pow(clampf((absf(t1) - 0.65) / 0.35, 0.0, 1.0), 1.8)
			var q0 := Vector3(side_x * ix_w, wy_in, t0 * iz_w)
			var q1 := Vector3(side_x * ix_w, wy_in, t1 * iz_w)
			var q2 := Vector3(side_x * (ox_w + 0.14 * c1), lerpf(wy_out, wy_cor, c1), t1 * (oz_w + 0.14 * c1))
			var q3 := Vector3(side_x * (ox_w + 0.14 * c0), lerpf(wy_out, wy_cor, c0), t0 * (oz_w + 0.14 * c0))
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "roof", q0, q1, q2, q3, Vector3(side_x * 0.32, 0.94, 0.0), roof_tex, 1.8, fb_roof_tint, true, true)
	for side_z: float in [-1.0, 1.0]:
		for si in range(6):
			var t0: float = lerpf(-1.0, 1.0, float(si) / 6.0)
			var t1: float = lerpf(-1.0, 1.0, float(si + 1) / 6.0)
			var c0: float = pow(clampf((absf(t0) - 0.58) / 0.42, 0.0, 1.0), 1.8)
			var c1: float = pow(clampf((absf(t1) - 0.58) / 0.42, 0.0, 1.0), 1.8)
			var q0 := Vector3(t0 * ix_w, wy_in, side_z * iz_w)
			var q1 := Vector3(t1 * ix_w, wy_in, side_z * iz_w)
			var q2 := Vector3(t1 * (ox_w + 0.14 * c1), lerpf(wy_out, wy_cor, c1), side_z * (oz_w + 0.14 * c1))
			var q3 := Vector3(t0 * (ox_w + 0.14 * c0), lerpf(wy_out, wy_cor, c0), side_z * (oz_w + 0.14 * c0))
			_add_cut_quad(root, root_xf, batcher, groups, group_mats, "roof", q0, q1, q2, q3, Vector3(0.0, 0.94, side_z * 0.32), roof_tex, 1.8, fb_roof_tint, true, true)

	# 3. Continuous Curved Upper Xieshan Double-Slope + Hipped-End Roof (6x14 smooth parametric tile grid with seamless upturned corners!)
	var fb_ridge_h: float = 3.55
	var fb_half_x: float = w * 0.5 + 1.42
	var fb_half_z: float = d * 0.5 + 1.56
	var u_steps: int = 6
	var v_steps: int = 14
	for side_x: float in [-1.0, 1.0]:
		for ui in range(u_steps):
			var u0: float = float(ui) / float(u_steps)
			var u1: float = float(ui + 1) / float(u_steps)
			var shade_u: float = lerpf(1.08, 0.92, u0)
			for vi in range(v_steps):
				var v0: float = lerpf(-1.0, 1.0, float(vi) / float(v_steps))
				var v1: float = lerpf(-1.0, 1.0, float(vi + 1) / float(v_steps))
				var p00 := _fb_roof_point(u0, v0, side_x, eave_y, fb_ridge_h, fb_half_x, fb_half_z)
				var p10 := _fb_roof_point(u1, v0, side_x, eave_y, fb_ridge_h, fb_half_x, fb_half_z)
				var p11 := _fb_roof_point(u1, v1, side_x, eave_y, fb_ridge_h, fb_half_x, fb_half_z)
				var p01 := _fb_roof_point(u0, v1, side_x, eave_y, fb_ridge_h, fb_half_x, fb_half_z)
				var n_est := (p11 - p00).cross(p10 - p00)
				if n_est.y < 0.0:
					n_est = -n_est
				# Subtle alternating glazed-tile course shading breaks monotone flat slate slab!
				var course_t: float = 1.04 if (vi % 2 == 0) else 0.94
				_add_cut_quad(root, root_xf, batcher, groups, group_mats, "roof",
					p00, p10, p11, p01, n_est.normalized(), roof_tex, 1.8, fb_roof_tint * (shade_u * course_t), true, true)
		# Warm timber eave soffit strip underneath main eave + slender raised glazed ceramic tile ribs (筒瓦楞)
		for vi_r in range(1, v_steps):
			var vr: float = lerpf(-0.92, 0.92, float(vi_r) / float(v_steps))
			if vi_r % 2 != 0:
				continue
			for ui_r in range(u_steps):
				var ra := _fb_roof_point(float(ui_r) / float(u_steps), vr, side_x, eave_y + 0.05, fb_ridge_h, fb_half_x, fb_half_z)
				var rb := _fb_roof_point(float(ui_r + 1) / float(u_steps), vr, side_x, eave_y + 0.05, fb_ridge_h, fb_half_x, fb_half_z)
				var rmid := (ra + rb) * 0.5
				var rdv := rb - ra
				var rlen: float = rdv.length() + 0.04
				var rroll: float = rad_to_deg(atan2(rdv.y, maxf(0.05, absf(rdv.x)))) * (1.0 if side_x > 0.0 else -1.0)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
					rmid, Vector3(rlen, 0.09, 0.14), "jiangnan_embankment_stone", 1.4, fb_roof_rib, Vector3(0.0, 0.0, rroll), false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(side_x * (w * 0.5 + 0.65), eave_y - 0.10, 0.0), Vector3(1.15, 0.10, d + 1.4), "interior_wood_wall", 1.8, fb_wood_trim, Vector3(0.0, 0.0, -side_x * 8.0), false, true, false)

	# 4. Ornate Central Carved Ridge (重檐正脊) + Gilded Lotus Crest Finial (宝顶) + Curved Xieshan Gable Screens + Corner Hanging Lanterns!
	var ridge_len_z: float = fb_half_z * 1.48
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
		Vector3(0.0, eave_y + fb_ridge_h + 0.16, 0.0), Vector3(0.40, 0.34, ridge_len_z), "jiangnan_embankment_stone", 1.8, fb_ridge_tint, Vector3.ZERO, false, false, true)
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
		Vector3(0.0, eave_y + fb_ridge_h + 0.38, 0.0), Vector3(0.24, 0.16, ridge_len_z - 0.8), "jiangnan_crimson_pillar", 1.6, fb_gold_trim, Vector3.ZERO, false, false, false)
	# Ornate 2-tier gilded central pearl finial (宝顶)
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
		Vector3(0.0, eave_y + fb_ridge_h + 0.68, 0.0), Vector3(0.46, 0.44, 0.72), "jiangnan_crimson_pillar", 1.4, fb_gold_trim, Vector3.ZERO, false, false, false)
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
		Vector3(0.0, eave_y + fb_ridge_h + 1.02, 0.0), Vector3(0.24, 0.34, 0.32), "jiangnan_crimson_pillar", 1.4, fb_gold_trim, Vector3.ZERO, false, false, false)
	for sgn_z: float in [-1.0, 1.0]:
		var rz_end: float = sgn_z * ridge_len_z * 0.5
		# Sculpted upturned Chiwen dragon-tail ridge finials
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(0.0, eave_y + fb_ridge_h + 0.54, rz_end), Vector3(0.38, 0.74, 0.52), "jiangnan_crimson_pillar", 1.4, fb_gold_trim, Vector3(sgn_z * 26.0, 0.0, 0.0), false, false, false)
		# Carved crimson-and-walnut triangular Xieshan gable screen (镂空山花) cleanly tucked beneath ridge ends!
		_add_gable_triangle_z(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(0.0, eave_y + 1.15, rz_end - sgn_z * 0.12), fb_half_x * 1.12, 0.24, fb_ridge_h - 1.10, "interior_wood_wall", Color(0.62, 0.30, 0.18))
		# Diagonal curved corner hip ridges (垂脊) seamlessly hugging the exact curved corner vertices + gilded upturned corner tips!
		for cx_f: float in [-1.0, 1.0]:
			var p_in := _fb_roof_point(0.20, sgn_z * 0.74, cx_f, eave_y + 0.08, fb_ridge_h, fb_half_x, fb_half_z)
			var p_mid := _fb_roof_point(0.66, sgn_z * 0.88, cx_f, eave_y + 0.08, fb_ridge_h, fb_half_x, fb_half_z)
			var p_tip := _fb_roof_point(1.0, sgn_z * 1.0, cx_f, eave_y + 0.10, fb_ridge_h, fb_half_x, fb_half_z)
			for seg_pair in [[p_in, p_mid, fb_ridge_tint], [p_mid, p_tip, fb_gold_trim]]:
				var sa: Vector3 = (seg_pair as Array)[0] as Vector3
				var sb: Vector3 = (seg_pair as Array)[1] as Vector3
				var sc_col: Color = (seg_pair as Array)[2] as Color
				var sdv := sb - sa
				var slen: float = sdv.length() + 0.10
				var syaw: float = rad_to_deg(atan2(sdv.x, sdv.z))
				var spitch: float = -rad_to_deg(atan2(sdv.y, maxf(0.05, Vector2(sdv.x, sdv.z).length())))
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
					(sa + sb) * 0.5, Vector3(0.22, 0.18, slen), "jiangnan_crimson_pillar" if sc_col == fb_gold_trim else "jiangnan_embankment_stone", 1.4, sc_col, Vector3(spitch, syaw, 0.0), false, false, false)
			# Corner hanging palace lantern cleanly tucked beneath the upturned corner flying eave!
			_add_cut_lantern(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(p_tip.x - cx_f * 0.45, eave_y - 0.44, p_tip.z - sgn_z * 0.45), 0.22, 0.50, fb_lan_tint, fb_wood_trim, 0.90)


static func _add_carved_railing(
	parent: Node3D,
	p_start: Vector3,
	p_end: Vector3,
	rail_h: float,
	mat_walnut: Material,
	mat_cap: Material,
	with_col: bool = false
) -> void:
	var delta_v: Vector3 = p_end - p_start
	var horiz_len: float = maxf(0.1, Vector2(delta_v.x, delta_v.z).length())
	var total_len: float = maxf(0.1, delta_v.length())
	var yaw_rad: float = atan2(delta_v.x, delta_v.z)
	var pitch_rad: float = -atan2(delta_v.y, horiz_len)
	var holder := Node3D.new()
	holder.position = p_start
	holder.rotation.y = yaw_rad
	parent.add_child(holder)

	# Sloped/horizontal top handrail & mid-rail
	var mid_p := Vector3(0.0, delta_v.y * 0.5, horiz_len * 0.5)
	_add_prop_box(holder, mid_p + Vector3(0.0, rail_h, 0.0), Vector3(0.11, 0.09, total_len + 0.14), mat_cap, Vector3(rad_to_deg(pitch_rad), 0.0, 0.0), with_col)
	_add_prop_box(holder, mid_p + Vector3(0.0, rail_h * 0.45, 0.0), Vector3(0.07, 0.06, total_len), mat_walnut, Vector3(rad_to_deg(pitch_rad), 0.0, 0.0))
	# Vertical wooden balusters & carved end newel posts
	var posts: int = maxi(2, int(round(horiz_len / 0.65)))
	for i in range(posts + 1):
		var t: float = float(i) / float(posts)
		var is_end: bool = (i == 0 or i == posts)
		var pw: float = 0.13 if is_end else 0.065
		var ph: float = (rail_h + 0.16) if is_end else rail_h
		_add_prop_box(holder, Vector3(0.0, delta_v.y * t + ph * 0.5, horiz_len * t), Vector3(pw, ph, pw), mat_cap if is_end else mat_walnut)


static func _build_door_assembly(
	parent: Node3D,
	root_xf: Transform3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	wall_group_key: String,
	local_pos: Vector3,
	local_yaw_deg: float,
	door_w: float,
	door_h: float,
	door_tint: Color
) -> Dictionary:
	var door_holder := Node3D.new()
	door_holder.name = "AutoDoor"
	door_holder.position = local_pos
	door_holder.rotation_degrees.y = local_yaw_deg
	parent.add_child(door_holder)

	# Bind door leaves to the wall's cutaway ShaderMaterial (merged wood + brass into 1 mesh per rotating leaf!)
	var grp: Dictionary = groups[wall_group_key] as Dictionary
	var mat_door: ShaderMaterial = batcher.get_cutaway_group_mat(group_mats, wall_group_key, "interior_wood_wall", 1.5, Color.WHITE, true)
	_register_group_mat(grp, mat_door)
	var leaf_w: float = door_w * 0.5 - 0.04
	var l_door_col: Color = door_tint.srgb_to_linear()
	var l_brass_col: Color = Color(0.84, 0.68, 0.30).srgb_to_linear()

	var piv_l := Node3D.new()
	piv_l.name = "DoorLeafL"
	piv_l.position = Vector3(-door_w * 0.5, 0.0, 0.0)
	door_holder.add_child(piv_l)
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_l, Transform3D(Basis.IDENTITY, Vector3(leaf_w * 0.5, door_h * 0.5, 0.0)), Vector3(leaf_w, door_h, 0.12), l_door_col, true)
	_append_box_to_st(st_l, Transform3D(Basis.IDENTITY, Vector3(leaf_w - 0.22, door_h * 0.48, 0.08)), Vector3(0.14, 0.14, 0.06), l_brass_col, true)
	st_l.generate_tangents()
	var ml := MeshInstance3D.new()
	ml.mesh = st_l.commit()
	ml.material_override = mat_door
	ml.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piv_l.add_child(ml)

	var piv_r := Node3D.new()
	piv_r.name = "DoorLeafR"
	piv_r.position = Vector3(door_w * 0.5, 0.0, 0.0)
	door_holder.add_child(piv_r)
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_r, Transform3D(Basis.IDENTITY, Vector3(-leaf_w * 0.5, door_h * 0.5, 0.0)), Vector3(leaf_w, door_h, 0.12), l_door_col, true)
	_append_box_to_st(st_r, Transform3D(Basis.IDENTITY, Vector3(-leaf_w + 0.22, door_h * 0.48, 0.08)), Vector3(0.14, 0.14, 0.06), l_brass_col, true)
	st_r.generate_tangents()
	var mr := MeshInstance3D.new()
	mr.mesh = st_r.commit()
	mr.material_override = mat_door
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piv_r.add_child(mr)

	var wp_lo: Vector3 = root_xf * local_pos
	var wp_hi: Vector3 = root_xf * (local_pos + Vector3(0.0, door_h, 0.0))
	for dm in [ml, mr]:
		_register_group_mesh(grp, dm, minf(wp_lo.y, wp_hi.y), maxf(wp_lo.y, wp_hi.y))

	var col_body := StaticBody3D.new()
	col_body.name = "DoorCollider"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(door_w, door_h, 0.22)
	cs.shape = bs
	cs.position = Vector3(0.0, door_h * 0.5, 0.0)
	col_body.add_child(cs)
	door_holder.add_child(col_body)

	var d_xf: Transform3D = root_xf * Transform3D(Basis(Vector3.UP, deg_to_rad(local_yaw_deg)), local_pos)
	return {
		"door_holder": door_holder,
		"door_pos": d_xf * Vector3.ZERO,
		"door_out": d_xf * Vector3(0.0, 0.0, 1.5),
		"door_in": d_xf * Vector3(0.0, 0.0, -1.5),
		"door_piv_l": piv_l,
		"door_piv_r": piv_r,
		"door_col_body": col_body,
	}


static func _build_walkable_stair_ramp(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	width: float,
	step_count: int,
	mat_step: Material
) -> void:
	# Visual steps (no physics bumps) + single smooth inclined box collider so CharacterBody3D glides cleanly!
	var delta_v: Vector3 = end_pos - start_pos
	var horiz_v := Vector3(delta_v.x, 0.0, delta_v.z)
	var horiz_len: float = maxf(0.2, horiz_v.length())
	var yaw_rad: float = atan2(horiz_v.x, horiz_v.z)
	var rise: float = delta_v.y
	var step_h: float = absf(rise) / float(maxi(1, step_count))
	var step_d: float = horiz_len / float(maxi(1, step_count))

	var holder := Node3D.new()
	holder.position = start_pos
	holder.rotation.y = yaw_rad
	parent.add_child(holder)

	for i in range(step_count):
		var t: float = (float(i) + 0.5) / float(step_count)
		var sy: float = rise * t
		var sz: float = horiz_len * t
		_add_prop_box(holder, Vector3(0.0, sy - step_h * 0.5, sz), Vector3(width, step_h + 0.08, step_d + 0.08), mat_step, Vector3.ZERO, false, false)

	# Smooth inclined ramp collider (Layer 1)
	var total_len: float = sqrt(horiz_len * horiz_len + rise * rise)
	var pitch_rad: float = -atan2(rise, horiz_len)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.24, total_len + 0.35)
	cs.shape = bs
	cs.position = Vector3(0.0, rise * 0.5 - 0.12, horiz_len * 0.5)
	cs.rotation.x = pitch_rad
	sb.add_child(cs)
	holder.add_child(sb)


static func _add_static_box_col(parent: Node3D, pos: Vector3, sz: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)


static func build_building(
	parent: Node3D,
	spec: Dictionary,
	batcher: Batcher,
	unit_script: GDScript,
	font_body: Font,
	pois_out: Array,
	units_out: Array,
	alt_labels_out: Array,
	wheels_out: Array,
	world_offset: Vector3 = Vector3.ZERO
) -> Dictionary:
	var bid: String = str(spec["id"])
	var pos: Vector3 = spec["pos"] as Vector3
	var world_pos: Vector3 = pos + world_offset
	var sz: Vector3 = spec["size"] as Vector3
	var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
	var w: float = sz.x
	var d: float = sz.z
	var wall_h: float = float(spec.get("wall_h", 4.5))
	var roof_h: float = float(spec.get("roof_h", 2.3))
	var floors: int = int(spec.get("floors", 1))
	var floor_2f_y: float = float(spec.get("floor_2f_y", -999.0))
	var kind: String = str(spec.get("kind", "shop"))
	var door_w: float = float(spec.get("door_w", 3.0))
	var door_mode: String = str(spec.get("door_mode", "standard"))
	var compact_cut: bool = bool(spec.get("compact_cutaway_meshes", false))
	var door_h: float = 2.85
	var wt: float = 0.42
	var plinth_h: float = float(spec.get("plinth_h", 0.24))
	var eff_2f_local_y: float = (3.67 if kind == "flower_boat" else (plinth_h + floor_2f_y))

	var root := Node3D.new()
	root.name = "Bld_%s" % bid
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	_CUR_BATCH = {
		"active": true,
		"compact_cutaway": compact_cut,
		"root": root,
		"containers": [root],
		"cut_buckets": {},
		"prop_buckets": {},
		"shadow_buckets": {},
	}

	var basis_r := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var root_xf := Transform3D(basis_r, world_pos)
	var root_inv_xf := root_xf.affine_inverse()

	# World-space outward normals of the 4 local walls (+Z=S, -Z=N, +X=E, -X=W)
	var groups: Dictionary = {
		"roof": {"mats": [], "meshes": [], "colliders": [], "hangings": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0},
		"wall_S": {"normal": basis_r * Vector3(0.0, 0.0, 1.0), "mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0},
		"wall_N": {"normal": basis_r * Vector3(0.0, 0.0, -1.0), "mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0},
		"wall_E": {"normal": basis_r * Vector3(1.0, 0.0, 0.0), "mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0},
		"wall_W": {"normal": basis_r * Vector3(-1.0, 0.0, 0.0), "mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0},
	}
	if floors >= 2:
		groups["floor_2f_deck"] = {"mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0}
	if bool(spec.get("has_cellar", false)):
		groups["cellar_ceiling"] = {"mats": [], "meshes": [], "colliders": [], "cut_ratio": 0.0, "y_min": 999.0, "y_max": -999.0}

	var group_mats: Dictionary = {}
	var wall_tex: String = str(spec.get("wall_tex", "jiangnan_stucco_wall"))
	var floor_tex: String = str(spec.get("floor_tex", "interior_timber_floor"))
	var roof_tex: String = str(spec.get("roof_tex", "jiangnan_slate_tile"))
	var wall_tint := Color(0.91, 0.88, 0.83) if wall_tex == "jiangnan_stucco_wall" else (Color(0.56, 0.24, 0.18) if kind == "flower_boat" else Color(0.86, 0.83, 0.78))
	var wood_tint := Color(0.68, 0.56, 0.45)
	var crimson_tint := Color(0.76, 0.30, 0.24)
	var roof_tint := Color(0.70, 0.75, 0.80)

	# 1. Foundation Stone Plinth & Interior 1F Floor Slab (R6-level normal relief + wood/stone specular sheen!)
	var mat_plinth := batcher.get_world_mat("jiangnan_embankment_stone", 2.0, Color(0.70, 0.73, 0.71), 1.18, 0.020, 0.32, 0.38)
	var mat_floor := batcher.get_world_mat(floor_tex, 2.4, Color(0.92, 0.88, 0.84), 1.08, 0.015, 0.72, 0.26)
	var mat_thresh := batcher.get_world_mat("jiangnan_plinth_curb", 1.5, Color(0.62, 0.66, 0.64), 1.18, 0.016, 0.30, 0.40)
	var mat_sill_wood := batcher.get_world_mat("interior_wood_wall", 1.4, Color(0.42, 0.30, 0.22), 1.05, 0.0, 0.36, 0.34)

	if not bool(spec.get("has_cellar", false)):
		if compact_cut:
			# Compact cutaway mode: merge plinth + 1F floor slab into wall_N below dado_cut_y (NEVER clipped by cutaway, 0 extra MeshInstance3Ds!)
			_add_static_box_col(root, Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w - 0.1, plinth_h, d - 0.1))
			if kind == "flower_boat":
				_build_flower_boat_hull(root, root_xf, batcher, groups, group_mats, w, d, plinth_h, floor_tex)
			else:
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(0.0, plinth_h * 0.5 - 0.055, 0.0), Vector3(w + 0.88, plinth_h + 0.06, d + 0.88), "jiangnan_embankment_stone", 2.0, Color(0.70, 0.73, 0.71), Vector3.ZERO, false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w - 0.1, plinth_h, d - 0.1), floor_tex, 2.4, Color(0.92, 0.88, 0.84), Vector3.ZERO, false, false, false)
		else:
			# Strictly sink foundation plinth top to Y = 0.215m (2.5cm BELOW mat_floor top Y = 0.240m -> ZERO coplanar Z-fighting!)
			batcher.add_box(root, Vector3(0.0, plinth_h * 0.5 - 0.055, 0.0), Vector3(w + 0.88, plinth_h + 0.06, d + 0.88), mat_plinth, Vector3.ZERO, false, 1, false, true)
			batcher.add_box(root, Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w - 0.1, plinth_h, d - 0.1), mat_floor, Vector3.ZERO, true, 1, false, true)
	else:
		# Apothecary with underground cellar (yaw=+90 deg -> world_x=-41+lz, world_z=19-lx):
		# Exact South-East stairwell cutout: local lx in [-7.0, -3.6], lz in [+1.2, +8.4] (world X[-39.8..-32.6], Z[+22.6..+26.0])!
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(1.95, plinth_h * 0.5, 0.0), Vector3(11.1, plinth_h, d), floor_tex, 2.4, Color(0.92, 0.88, 0.84), Vector3.ZERO, true, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(-5.55, plinth_h * 0.5, -3.9), Vector3(3.9, plinth_h, 10.2), floor_tex, 2.4, Color(0.92, 0.88, 0.84), Vector3.ZERO, true, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(-7.25, plinth_h * 0.5, 5.1), Vector3(0.5, plinth_h, 7.8), floor_tex, 2.4, Color(0.92, 0.88, 0.84), Vector3.ZERO, true, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(-5.30, plinth_h * 0.5, 8.7), Vector3(3.4, plinth_h, 0.6), floor_tex, 2.4, Color(0.92, 0.88, 0.84), Vector3.ZERO, true, false, false)

	# Smooth front entry ramp up to plinth_h + Carved Bluestone Door Threshold (青石门槛) + Interior Walnut Sill!
	if bool(spec.get("has_cellar", false)):
		# Place Apothecary entry steps inside cellar_ceiling cutaway group so ZERO mossy stone blocks float on cellar North wall!
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(0.0, plinth_h * 0.25, d * 0.5 + 0.95), Vector3(door_w + 1.6, plinth_h * 0.5, 0.68), "jiangnan_plinth_curb", 1.8, Color(0.76, 0.78, 0.74), Vector3.ZERO, true, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(0.0, plinth_h * 0.50, d * 0.5 + 0.30), Vector3(door_w + 1.6, plinth_h, 0.72), "jiangnan_plinth_curb", 1.8, Color(0.76, 0.78, 0.74), Vector3.ZERO, true, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(0.0, plinth_h + 0.024, d * 0.5 - wt * 0.5 + 0.02), Vector3(door_w + 0.72, 0.068, 0.58), "jiangnan_plinth_curb", 1.5, Color(0.62, 0.66, 0.64), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "cellar_ceiling",
			Vector3(0.0, plinth_h + 0.014, d * 0.5 - wt - 0.09), Vector3(door_w + 0.44, 0.028, 0.22), "interior_wood_wall", 1.4, Color(0.42, 0.30, 0.22), Vector3.ZERO, false, false, false)
	elif door_mode == "east_west":
		# Flower Boat East & West boarding sills flush with Z=0 gangways (0 extra MeshInstance3Ds!)
		for sx_t: float in [-1.0, 1.0]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
				Vector3(sx_t * (w * 0.5 - wt * 0.5), plinth_h + 0.015, 0.0), Vector3(0.56, 0.04, door_w + 0.6), "interior_wood_wall", 1.4, Color(0.46, 0.30, 0.20), Vector3.ZERO, false, false, false)
	elif compact_cut:
		# Smooth inclined entry ramp collider on root + 2 bluestone step visuals merged into wall_N (below dado_cut_y -> 0 extra MeshInstance3Ds!)
		var r_pitch: float = rad_to_deg(atan2(plinth_h, 1.30))
		_add_static_box_col(root, Vector3(0.0, plinth_h * 0.5 - 0.12, d * 0.5 + 0.60), Vector3(door_w + 1.6, 0.24, 1.55), Vector3(r_pitch, 0.0, 0.0))
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, plinth_h * 0.25, d * 0.5 + 0.92), Vector3(door_w + 1.6, plinth_h * 0.5, 0.70), "jiangnan_plinth_curb", 1.8, Color(0.70, 0.73, 0.71), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, plinth_h * 0.50, d * 0.5 + 0.32), Vector3(door_w + 1.6, plinth_h, 0.72), "jiangnan_plinth_curb", 1.8, Color(0.70, 0.73, 0.71), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, plinth_h + 0.024, d * 0.5 - wt * 0.5 + 0.02), Vector3(door_w + 0.72, 0.068, 0.58), "jiangnan_plinth_curb", 1.5, Color(0.62, 0.66, 0.64), Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, plinth_h + 0.014, d * 0.5 - wt - 0.09), Vector3(door_w + 0.44, 0.028, 0.22), "interior_wood_wall", 1.4, Color(0.42, 0.30, 0.22), Vector3.ZERO, false, false, false)
	else:
		_build_walkable_stair_ramp(root, Vector3(0.0, 0.0, d * 0.5 + 1.25), Vector3(0.0, plinth_h, d * 0.5 - 0.05), door_w + 1.6, 2, mat_plinth)
		batcher.add_box(root, Vector3(0.0, plinth_h + 0.024, d * 0.5 - wt * 0.5 + 0.02), Vector3(door_w + 0.72, 0.068, 0.58), mat_thresh, Vector3.ZERO, false, 1, false, true)
		batcher.add_box(root, Vector3(0.0, plinth_h + 0.014, d * 0.5 - wt - 0.09), Vector3(door_w + 0.44, 0.028, 0.22), mat_sill_wood, Vector3.ZERO, false, 1, false, true)

	# 2. Four Cardinal Cutaway Walls with Bluestone Dado Skirt, Crimson Lacquer Columns + Stone Pillar Bases (柱础石)
	var side_door_str: String = str(spec.get("side_door", ""))
	var doors: Array = []
	var is_crimson_pillar: bool = kind in ["grand_inn_2f", "wuguan_hall", "river_shrine", "teahouse", "manor_hall", "flower_boat", "yanyu_teahouse", "yanyu_silk_pavilion"]
	var pillar_tex: String = "jiangnan_crimson_pillar" if is_crimson_pillar else "interior_wood_wall"
	var col_tint: Color = (Color(0.94, 0.90, 0.88) if batcher.has_pbr_tex("jiangnan_crimson_pillar") else crimson_tint) if is_crimson_pillar else (wood_tint * 0.86)
	var dado_h: float = 0.58
	var seg_w: float = (w - door_w) * 0.5
	var lintel_h: float = maxf(0.8, wall_h - door_h)
	var main_door: Dictionary = {}

	if door_mode == "east_west":
		# Flower Boat: South (+Z) and North (-Z) are solid ornate bow/stern facades with wide lattice windows & red lacquer columns!
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
			Vector3(0.0, plinth_h + wall_h * 0.5, d * 0.5 - wt * 0.5), Vector3(w, wall_h, wt), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
			Vector3(0.0, plinth_h + wall_h - 0.16, d * 0.5 + 0.12), Vector3(w + 0.42, 0.30, 0.30), "interior_wood_wall", 1.8, wood_tint * 0.82, Vector3.ZERO, false, false, false)
		for wx_fb: float in [-w * 0.28, 0.0, w * 0.28]:
			_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_S", Vector3(wx_fb, plinth_h + 2.05, d * 0.5), 2.35, 1.48, 1.0, wood_tint)
			if floors >= 2:
				_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_S", Vector3(wx_fb, eff_2f_local_y + 1.80, d * 0.5), 2.25, 1.38, 1.0, wood_tint)
		for px_fb: float in [-w * 0.5 + 0.22, -w * 0.18, w * 0.18, w * 0.5 - 0.22]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(px_fb, plinth_h + wall_h * 0.5, d * 0.5 + 0.10), Vector3(0.30, wall_h, 0.30), pillar_tex, 1.6, col_tint, Vector3.ZERO, false, false, false)
		var sign_pos_fb := Vector3(0.0, eff_2f_local_y + 0.68, d * 0.5 + 1.35)
		_add_cutaway_sign_plaque(root, root_xf, batcher, groups, group_mats, "wall_S", str(spec.get("sign_text", bid)), sign_pos_fb, 0.0, font_body)
	else:
		# Front wall (+Z = wall_S) with wide main doorway
		for sx: float in [-1.0, 1.0]:
			var cx: float = sx * (door_w * 0.5 + seg_w * 0.5)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(cx, plinth_h + wall_h * 0.5, d * 0.5 - wt * 0.5), Vector3(seg_w, wall_h, wt), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
			# Dark bluestone dado skirt at wall base (breaks flat box look!)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(cx, plinth_h + dado_h * 0.5, d * 0.5 + 0.04), Vector3(seg_w + 0.04, dado_h, 0.10), "jiangnan_embankment_stone", 1.8, Color(0.56, 0.60, 0.58), Vector3.ZERO, false, false, false)
			# 3-layer recessed Chinese carved lattice window (fortress stone-iron embrasure for Mohist watergate hall!)
			if seg_w >= 4.0:
				var wx: float = sx * (door_w * 0.5 + seg_w * 0.5)
				if kind == "watergate_house":
					_add_fortress_iron_grate_window(root, root_xf, batcher, groups, group_mats, "wall_S", Vector3(wx, plinth_h + 2.25, d * 0.5), 2.30, 1.48, 1.0)
				else:
					_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_S", Vector3(wx, plinth_h + 2.25, d * 0.5), 2.30, 1.48, 1.0, wood_tint)
					if floors >= 2:
						_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_S", Vector3(wx, plinth_h + floor_2f_y + 1.85, d * 0.5), 2.25, 1.38, 1.0, wood_tint)
		# Lintel & horizontal walnut eave tie beam above front wall
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
			Vector3(0.0, plinth_h + door_h + lintel_h * 0.5, d * 0.5 - wt * 0.5), Vector3(door_w + 0.1, lintel_h, wt), wall_tex, 2.6, wall_tint, Vector3.ZERO, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
			Vector3(0.0, plinth_h + wall_h - 0.16, d * 0.5 + 0.12), Vector3(w + 0.42, 0.30, 0.30), "interior_wood_wall", 1.8, wood_tint * 0.82, Vector3.ZERO, false, false, false)
		# Front porch columns using PBR crimson lacquer / walnut wood + 2-tier Carved Bluestone Pillar Bases (柱础石) + Top Brackets!
		for px: float in [-w * 0.5 + 0.22, -door_w * 0.5 - 0.18, door_w * 0.5 + 0.18, w * 0.5 - 0.22]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(px, plinth_h + 0.08, d * 0.5 + 0.10), Vector3(0.52, 0.16, 0.52), "jiangnan_plinth_curb", 1.4, Color(0.62, 0.66, 0.64), Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(px, plinth_h + 0.23, d * 0.5 + 0.10), Vector3(0.42, 0.14, 0.42), "jiangnan_embankment_stone", 1.4, Color(0.54, 0.58, 0.56), Vector3.ZERO, false, false, false)
			if floors >= 2:
				var h1_sh: float = maxf(1.0, floor_2f_y - 0.30)
				var h2_sh: float = maxf(1.0, wall_h - floor_2f_y)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
					Vector3(px, plinth_h + 0.30 + h1_sh * 0.5, d * 0.5 + 0.10), Vector3(0.32, h1_sh, 0.32), pillar_tex, 1.6, col_tint, Vector3.ZERO, false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
					Vector3(px, plinth_h + floor_2f_y + h2_sh * 0.5, d * 0.5 + 0.10), Vector3(0.28, h2_sh, 0.28), "interior_wood_wall", 1.6, Color(0.34, 0.25, 0.19), Vector3.ZERO, false, false, false)
			else:
				var shaft_h: float = maxf(1.2, wall_h - 0.30)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
					Vector3(px, plinth_h + 0.30 + shaft_h * 0.5, d * 0.5 + 0.10), Vector3(0.32, shaft_h, 0.32), pillar_tex, 1.6, col_tint, Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(px, plinth_h + wall_h - 0.34, d * 0.5 + 0.12), Vector3(0.48, 0.18, 0.44), "interior_wood_wall", 1.4, wood_tint * 0.76, Vector3.ZERO, false, false, false)

		if door_mode == "open_archway":
			var d_xf_open: Transform3D = root_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, plinth_h, d * 0.5 - wt * 0.5))
			main_door = {
				"door_pos": d_xf_open * Vector3.ZERO,
				"door_out": d_xf_open * Vector3(0.0, 0.0, 1.5),
				"door_in": d_xf_open * Vector3(0.0, 0.0, -1.5),
			}
			doors.append(main_door)
		else:
			main_door = _build_door_assembly(
				root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(0.0, plinth_h, d * 0.5 - wt * 0.5), 0.0, door_w, door_h,
				crimson_tint if kind in ["grand_inn_2f", "wuguan_hall", "river_shrine", "black_pawnshop"] else wood_tint
			)
			doors.append(main_door)

		# Carved multi-tier Jiangnan bluestone drum bolsters (抱鼓石门墩) flanking grand entrance steps!
		if is_crimson_pillar and not bool(spec.get("has_cellar", false)) and not compact_cut:
			for bsx: float in [-1.0, 1.0]:
				var bx_d: float = bsx * (door_w * 0.5 + 0.58)
				var bz_d: float = d * 0.5 + 0.62
				batcher.add_box(root, Vector3(bx_d, 0.12, bz_d), Vector3(0.76, 0.24, 0.86), mat_plinth, Vector3.ZERO, true, 1, true, true)
				batcher.add_box(root, Vector3(bx_d, 0.34, bz_d), Vector3(0.54, 0.22, 0.64), mat_thresh, Vector3.ZERO, false, 1, true, true)
				batcher.add_box(root, Vector3(bx_d, 0.68, bz_d), Vector3(0.40, 0.48, 0.56), mat_thresh, Vector3.ZERO, false, 1, true, true)
				batcher.add_box(root, Vector3(bx_d, 0.68, bz_d), Vector3(0.38, 0.46, 0.52), mat_plinth, Vector3(45.0, 0.0, 0.0), false, 1, true, true)
				batcher.add_box(root, Vector3(bx_d, 0.98, bz_d), Vector3(0.46, 0.14, 0.48), mat_thresh, Vector3.ZERO, false, 1, false, true)

		var sign_pos: Vector3 = Vector3(0.0, plinth_h + floor_2f_y + 0.68, d * 0.5 + 1.48) if floors >= 2 else Vector3(0.0, plinth_h + door_h + 0.56, d * 0.5 + 0.38)
		_add_cutaway_sign_plaque(root, root_xf, batcher, groups, group_mats, "wall_S", str(spec.get("sign_text", bid)), sign_pos, 0.0, font_body)

	# Back wall (-Z = wall_N) with bluestone dado, timber beam & recessed lattice windows
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
		Vector3(0.0, plinth_h + wall_h * 0.5, -d * 0.5 + wt * 0.5), Vector3(w, wall_h, wt), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
	if kind != "flower_boat":
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
			Vector3(0.0, plinth_h + dado_h * 0.5, -d * 0.5 - 0.04), Vector3(w + 0.08, dado_h, 0.10), "jiangnan_embankment_stone", 1.8, Color(0.56, 0.60, 0.58), Vector3.ZERO, false, false, false)
	_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
		Vector3(0.0, plinth_h + wall_h - 0.16, -d * 0.5 - 0.10), Vector3(w + 0.36, 0.28, 0.24), "interior_wood_wall", 1.8, wood_tint * 0.82, Vector3.ZERO, false, false, false)
	for wx: float in [-w * 0.28, w * 0.28]:
		if kind == "watergate_house":
			_add_fortress_iron_grate_window(root, root_xf, batcher, groups, group_mats, "wall_N", Vector3(wx, plinth_h + 2.35, -d * 0.5 + wt), 2.25, 1.44, 1.0)
		else:
			_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_N", Vector3(wx, plinth_h + 2.35, -d * 0.5 + wt), 2.25, 1.44, 1.0, wood_tint)
			if floors >= 2:
				_add_chinese_window(root, root_xf, batcher, groups, group_mats, "wall_N", Vector3(wx, eff_2f_local_y + 1.80, -d * 0.5 + wt), 2.15, 1.32, 1.0, wood_tint)

	# West wall (-X = wall_W) — double door when door_mode == "east_west" (Flower Boat), otherwise solid wall with pilasters
	if door_mode == "east_west":
		var fb_seg: float = (d - wt * 1.8 - door_w) * 0.5
		for sz_w: float in [-1.0, 1.0]:
			var cz_w: float = sz_w * (door_w * 0.5 + fb_seg * 0.5)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
				Vector3(-w * 0.5 + wt * 0.5, plinth_h + wall_h * 0.5, cz_w), Vector3(wt, wall_h, fb_seg), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
				Vector3(-w * 0.5 - 0.08, plinth_h + wall_h * 0.5, sz_w * (door_w * 0.5 + 0.18)), Vector3(0.28, wall_h, 0.28), pillar_tex, 1.6, col_tint, Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
			Vector3(-w * 0.5 + wt * 0.5, plinth_h + door_h + lintel_h * 0.5, 0.0), Vector3(wt, lintel_h, door_w + 0.1), wall_tex, 2.6, wall_tint, Vector3.ZERO, false)
		var west_d: Dictionary = _build_door_assembly(root, root_xf, batcher, groups, group_mats, "wall_W", Vector3(-w * 0.5 + wt * 0.5, plinth_h, 0.0), -90.0, door_w, door_h, crimson_tint)
		doors.append(west_d)
		main_door = west_d
		_add_cutaway_sign_plaque(root, root_xf, batcher, groups, group_mats, "wall_W", str(spec.get("sign_text", bid)), Vector3(-w * 0.5 - 0.32, plinth_h + door_h + 0.52, 0.0), -90.0, font_body)
	else:
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
			Vector3(-w * 0.5 + wt * 0.5, plinth_h + wall_h * 0.5, 0.0), Vector3(wt, wall_h, d - wt * 1.8), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
			Vector3(-w * 0.5 - 0.04, plinth_h + dado_h * 0.5, 0.0), Vector3(0.10, dado_h, d), "jiangnan_embankment_stone", 1.8, Color(0.56, 0.60, 0.58), Vector3.ZERO, false, false, false)
		for pz_w: float in [-d * 0.28, d * 0.28]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
				Vector3(-w * 0.5 - 0.06, plinth_h + 0.12, pz_w), Vector3(0.32, 0.24, 0.42), "jiangnan_plinth_curb", 1.4, Color(0.60, 0.64, 0.62), Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_W",
				Vector3(-w * 0.5 - 0.05, plinth_h + 0.24 + (wall_h - 0.24) * 0.5, pz_w), Vector3(0.20, wall_h - 0.24, 0.26), pillar_tex, 1.8, col_tint if is_crimson_pillar else (wood_tint * 0.84), Vector3.ZERO, false, false, false)

	# East wall (+X = wall_E) with optional side door OR east_west boat door
	if side_door_str == "east" or door_mode == "east_west":
		var sd_w: float = door_w if door_mode == "east_west" else 2.6
		var sd_seg: float = (d - wt * 1.8 - sd_w) * 0.5
		for sz_s: float in [-1.0, 1.0]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
				Vector3(w * 0.5 - wt * 0.5, plinth_h + wall_h * 0.5, sz_s * (sd_w * 0.5 + sd_seg * 0.5)), Vector3(wt, wall_h, sd_seg), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
			if door_mode != "east_west":
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
					Vector3(w * 0.5 + 0.04, plinth_h + dado_h * 0.5, sz_s * (sd_w * 0.5 + sd_seg * 0.5)), Vector3(0.10, dado_h, sd_seg), "jiangnan_embankment_stone", 1.8, Color(0.56, 0.60, 0.58), Vector3.ZERO, false, false, false)
			else:
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
					Vector3(w * 0.5 + 0.08, plinth_h + wall_h * 0.5, sz_s * (sd_w * 0.5 + 0.18)), Vector3(0.28, wall_h, 0.28), pillar_tex, 1.6, col_tint, Vector3.ZERO, false, false, false)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
			Vector3(w * 0.5 - wt * 0.5, plinth_h + door_h + lintel_h * 0.5, 0.0), Vector3(wt, lintel_h, sd_w + 0.1), wall_tex, 2.6, wall_tint, Vector3.ZERO, false)
		var side_d: Dictionary = _build_door_assembly(root, root_xf, batcher, groups, group_mats, "wall_E", Vector3(w * 0.5 - wt * 0.5, plinth_h, 0.0), 90.0, sd_w, door_h, crimson_tint)
		doors.append(side_d)
		if door_mode != "east_west":
			_build_walkable_stair_ramp(root, Vector3(w * 0.5 + 1.25, 0.0, 0.0), Vector3(w * 0.5 - 0.05, plinth_h, 0.0), sd_w + 1.2, 2, mat_plinth)
			batcher.add_box(root, Vector3(w * 0.5 - wt * 0.5 + 0.02, plinth_h + 0.024, 0.0), Vector3(0.58, 0.068, sd_w + 0.66), mat_thresh, Vector3.ZERO, false, 1, false, true)
			batcher.add_box(root, Vector3(w * 0.5 - wt - 0.09, plinth_h + 0.014, 0.0), Vector3(0.22, 0.028, sd_w + 0.40), mat_sill_wood, Vector3.ZERO, false, 1, false, true)
	else:
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
			Vector3(w * 0.5 - wt * 0.5, plinth_h + wall_h * 0.5, 0.0), Vector3(wt, wall_h, d - wt * 1.8), wall_tex, 2.6, wall_tint, Vector3.ZERO, true)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
			Vector3(w * 0.5 + 0.04, plinth_h + dado_h * 0.5, 0.0), Vector3(0.10, dado_h, d), "jiangnan_embankment_stone", 1.8, Color(0.56, 0.60, 0.58), Vector3.ZERO, false, false, false)
		for pz_e: float in [-d * 0.28, d * 0.28]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
				Vector3(w * 0.5 + 0.06, plinth_h + 0.12, pz_e), Vector3(0.32, 0.24, 0.42), "jiangnan_plinth_curb", 1.4, Color(0.60, 0.64, 0.62), Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_E",
				Vector3(w * 0.5 + 0.05, plinth_h + 0.24 + (wall_h - 0.24) * 0.5, pz_e), Vector3(0.20, wall_h - 0.24, 0.26), pillar_tex, 1.8, col_tint if is_crimson_pillar else (wood_tint * 0.84), Vector3.ZERO, false, false, false)

	# 3. Authentic Jiangnan Roof Assembly
	var eave_y: float = plinth_h + wall_h
	if kind == "flower_boat":
		_build_flower_boat_roof(root, root_xf, batcher, groups, group_mats, w, d, plinth_h, eff_2f_local_y, eave_y, roof_tex)
	else:
		# Standard Jiangnan Sweeping Dark-Slate Roof + 4 Diagonal Rake Ridges (垂脊) + Upturned Flying Eaves + Shadow Soffits!
		var over_x: float = 1.55
		var over_z: float = 1.45
		var half_span: float = d * 0.5 + over_z
		var slope_len: float = sqrt(half_span * half_span + roof_h * roof_h) + 0.28
		var pitch_deg: float = rad_to_deg(atan2(roof_h, half_span))

		# Front & Back tiled slopes
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(0.0, eave_y + roof_h * 0.5, half_span * 0.5), Vector3(w + over_x * 2.0, 0.24, slope_len),
			roof_tex, 2.2, roof_tint, Vector3(pitch_deg, 0.0, 0.0), false, true, true)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(0.0, eave_y + roof_h * 0.5, -half_span * 0.5), Vector3(w + over_x * 2.0, 0.24, slope_len),
			roof_tex, 2.2, roof_tint, Vector3(-pitch_deg, 0.0, 0.0), false, true, true)
		# Four diagonal carved slate rake ridges (四条斜向垂脊) framing both gable roof edges!
		for rx_r: float in [-w * 0.5 - over_x + 0.20, w * 0.5 + over_x - 0.20]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(rx_r, eave_y + roof_h * 0.5 + 0.16, half_span * 0.5), Vector3(0.32, 0.26, slope_len + 0.16),
				"jiangnan_embankment_stone", 1.5, Color(0.25, 0.28, 0.32), Vector3(pitch_deg, 0.0, 0.0), false, false, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(rx_r, eave_y + roof_h * 0.5 + 0.16, -half_span * 0.5), Vector3(0.32, 0.26, slope_len + 0.16),
				"jiangnan_embankment_stone", 1.5, Color(0.25, 0.28, 0.32), Vector3(-pitch_deg, 0.0, 0.0), false, false, true)
		# Sweeping upturned corner flying-eave wings (飞檐翘角) at all 4 corners!
		for cx_s: float in [-1.0, 1.0]:
			for cz_s: float in [-1.0, 1.0]:
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
					Vector3(cx_s * (w * 0.5 + over_x + 0.24), eave_y + 0.22, cz_s * (half_span + 0.16)),
					Vector3(1.18, 0.18, 1.18), roof_tex, 1.6, roof_tint * 0.90,
					Vector3(-cz_s * 16.0, 0.0, cx_s * 18.0), false, true, false)
		# Sculpted eave drip-edge fascia trim + recessed dark shadow soffit board & timber rafters (檐口阴影板 + 檐椽)
		for ez_s: float in [-1.0, 1.0]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(0.0, eave_y - 0.03, ez_s * (half_span - 0.06)), Vector3(w + over_x * 2.04, 0.22, 0.22),
				"jiangnan_embankment_stone", 1.4, Color(0.22, 0.25, 0.28), Vector3.ZERO, false, false, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(0.0, eave_y - 0.14, ez_s * (d * 0.5 + 0.62)), Vector3(w + over_x * 1.88, 0.14, 1.28),
				"interior_wood_wall", 1.8, Color(0.24, 0.18, 0.14), Vector3(ez_s * 9.0, 0.0, 0.0), false, true, false)
		# Ridge beam & decorative upturned ridge end tips (正脊 + 吻兽)
		_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
			Vector3(0.0, eave_y + roof_h + 0.16, 0.0), Vector3(w + over_x * 2.2, 0.38, 0.46),
			"jiangnan_embankment_stone", 1.8, Color(0.26, 0.29, 0.33), Vector3.ZERO, false, false, true)
		for rx: float in [-w * 0.5 - over_x, w * 0.5 + over_x]:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(rx, eave_y + roof_h + 0.42, 0.0), Vector3(0.48, 0.58, 0.48),
				"jiangnan_embankment_stone", 1.5, Color(0.22, 0.25, 0.30), Vector3(0.0, 0.0, -20.0 if rx > 0.0 else 20.0), false, false, false)
		# Exact triangular gable walls strictly tucked underneath roof slopes (ZERO box corner poke-through!)
		for gx: float in [-w * 0.5 + 0.22, w * 0.5 - 0.22]:
			_add_gable_triangle(root, root_xf, batcher, groups, group_mats, "roof",
				Vector3(gx, eave_y - 0.05, 0.0), 0.40, d - 0.28, roof_h - 0.12, wall_tex, wall_tint)
		# Second-tier waist eave skirt for 2-story buildings (front facade on Grand Inn)
		if floors >= 2:
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(0.0, eff_2f_local_y + 0.02, d * 0.5 + 0.78), Vector3(w + 1.8, 0.22, 1.55),
				roof_tex, 2.0, roof_tint, Vector3(16.0, 0.0, 0.0), false, true, false)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_S",
				Vector3(0.0, eff_2f_local_y - 0.16, d * 0.5 + 1.48), Vector3(w + 1.84, 0.16, 0.18),
				"interior_wood_wall", 1.5, Color(0.26, 0.19, 0.14), Vector3.ZERO, false, false, false)

	# 4. Interior Props Containers (1F, 1F Ceiling Lanterns, optional 2F, optional Cellar + Shared Cellar Stairs)
	var props_1f := Node3D.new()
	props_1f.name = "Interior1F"
	props_1f.position = Vector3(0.0, plinth_h, 0.0)
	root.add_child(props_1f)
	(_CUR_BATCH["containers"] as Array).append(props_1f)

	# Interior walnut baseboard trim strips framing the 1F room perimeter cleanly (木地脚收边条!)
	var bb_h: float = 0.15
	var bb_t: float = 0.06
	_add_prop_box(props_1f, Vector3(0.0, bb_h * 0.5, -d * 0.5 + wt + bb_t * 0.5), Vector3(w - wt * 2.0, bb_h, bb_t), mat_sill_wood)
	if door_mode == "east_west":
		_add_prop_box(props_1f, Vector3(0.0, bb_h * 0.5, d * 0.5 - wt - bb_t * 0.5), Vector3(w - wt * 2.0, bb_h, bb_t), mat_sill_wood)
		var b_sd_fb: float = maxf(0.4, (d - wt * 2.0 - door_w) * 0.5)
		for bsz_fb: float in [-1.0, 1.0]:
			_add_prop_box(props_1f, Vector3(-w * 0.5 + wt + bb_t * 0.5, bb_h * 0.5, bsz_fb * (door_w * 0.5 + b_sd_fb * 0.5)), Vector3(bb_t, bb_h, b_sd_fb), mat_sill_wood)
			_add_prop_box(props_1f, Vector3(w * 0.5 - wt - bb_t * 0.5, bb_h * 0.5, bsz_fb * (door_w * 0.5 + b_sd_fb * 0.5)), Vector3(bb_t, bb_h, b_sd_fb), mat_sill_wood)
	else:
		_add_prop_box(props_1f, Vector3(-w * 0.5 + wt + bb_t * 0.5, bb_h * 0.5, 0.0), Vector3(bb_t, bb_h, d - wt * 2.0), mat_sill_wood)
		for bsx: float in [-1.0, 1.0]:
			var b_sw: float = maxf(0.4, seg_w - wt)
			_add_prop_box(props_1f, Vector3(bsx * (door_w * 0.5 + b_sw * 0.5), bb_h * 0.5, d * 0.5 - wt - bb_t * 0.5), Vector3(b_sw, bb_h, bb_t), mat_sill_wood)
		if side_door_str == "east":
			var b_sd: float = maxf(0.4, (d - wt * 2.0 - 2.6) * 0.5)
			for bsz: float in [-1.0, 1.0]:
				_add_prop_box(props_1f, Vector3(w * 0.5 - wt - bb_t * 0.5, bb_h * 0.5, bsz * (1.3 + b_sd * 0.5)), Vector3(bb_t, bb_h, b_sd), mat_sill_wood)
		else:
			_add_prop_box(props_1f, Vector3(w * 0.5 - wt - bb_t * 0.5, bb_h * 0.5, 0.0), Vector3(bb_t, bb_h, d - wt * 2.0), mat_sill_wood)

	var ceiling_1f := Node3D.new()
	ceiling_1f.name = "Ceiling1F"
	ceiling_1f.position = Vector3(0.0, plinth_h, 0.0)
	root.add_child(ceiling_1f)
	(_CUR_BATCH["containers"] as Array).append(ceiling_1f)

	var props_2f: Node3D = null
	if floors >= 2:
		props_2f = Node3D.new()
		props_2f.name = "Interior2F"
		props_2f.position = Vector3(0.0, eff_2f_local_y, 0.0)
		root.add_child(props_2f)
		(_CUR_BATCH["containers"] as Array).append(props_2f)

	var props_cellar: Node3D = null
	var cellar_stairs: Node3D = null
	if bool(spec.get("has_cellar", false)):
		props_cellar = Node3D.new()
		props_cellar.name = "InteriorCellar"
		parent.add_child(props_cellar)
		(_CUR_BATCH["containers"] as Array).append(props_cellar)
		cellar_stairs = Node3D.new()
		cellar_stairs.name = "CellarSharedStairs"
		parent.add_child(cellar_stairs)
		(_CUR_BATCH["containers"] as Array).append(cellar_stairs)

	var lights_arr: Array = []
	var floor_npcs: Array = []

	_populate_interior(
		kind, spec, root, root_xf, props_1f, ceiling_1f, props_2f, props_cellar, cellar_stairs,
		batcher, groups, group_mats, lights_arr, floor_npcs,
		unit_script, font_body, pois_out, units_out, wheels_out, world_offset
	)

	_flush_building_batches(_CUR_BATCH, groups)
	_CUR_BATCH = {}

	# Invisible SHADOWS_ONLY interior sun-shield for hero cutaway buildings: blocks harsh outdoor directional sunlight
	# from blasting onto interior floors/carpets after roof & foreground walls drop, while remaining 100% invisible to camera!
	var sun_blocker_mi: MeshInstance3D = null
	if kind in ["grand_inn_2f", "wuguan_hall", "apothecary_cellar", "flower_boat", "black_pawnshop", "watergate_house"]:
		sun_blocker_mi = MeshInstance3D.new()
		sun_blocker_mi.name = "IndoorSunBlocker"
		var blk_box := BoxMesh.new()
		blk_box.size = Vector3(w + 1.40, wall_h + 1.20, d + 1.40)
		sun_blocker_mi.mesh = blk_box
		var blk_mat := StandardMaterial3D.new()
		blk_mat.albedo_color = Color(0.05, 0.05, 0.05, 1.0)
		blk_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sun_blocker_mi.material_override = blk_mat
		sun_blocker_mi.position = Vector3(0.0, plinth_h + (wall_h + 1.20) * 0.5 + 0.04, 0.0)
		sun_blocker_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sun_blocker_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sun_blocker_mi.visible = false
		root.add_child(sun_blocker_mi)

	var alt_local_pos := Vector3(-w * 0.5 - 0.6, plinth_h + 4.1, 0.0) if door_mode == "east_west" else Vector3(0.0, plinth_h + 3.8, d * 0.5 + 0.5)
	alt_labels_out.append({
		"pos": root_xf * alt_local_pos,
		"text": str(spec.get("sign_text", bid)) + "（无缝可进）",
		"building_id": bid,
	})

	var shifted_cellar_rects: Array = []
	for cr in (spec.get("cellar_world_rects", []) as Array):
		if cr is Rect2:
			var r_c: Rect2 = cr as Rect2
			shifted_cellar_rects.append(Rect2(r_c.position + Vector2(world_offset.x, world_offset.z), r_c.size))
		else:
			shifted_cellar_rects.append(cr)

	var abs_yaw: float = absf(wrapf(yaw_deg, -180.0, 180.0))
	var fp_wx: float = d if absf(abs_yaw - 90.0) < 1.0 else w
	var fp_wz: float = w if absf(abs_yaw - 90.0) < 1.0 else d
	var fp_world_rect := Rect2(world_pos.x - fp_wx * 0.5, world_pos.z - fp_wz * 0.5, fp_wx, fp_wz)

	var cb_entry: Dictionary = {
		"id": bid,
		"pos": world_pos,
		"footprint_world_rect": fp_world_rect,
		"title_cn": str(spec.get("title_cn", bid)),
		"title_2f": str(spec.get("title_2f", "")),
		"title_cellar": str(spec.get("title_cellar", "")),
		"root": root,
		"root_xf": root_xf,
		"root_inv_xf": root_inv_xf,
		"center_world": root_xf * Vector3(0.0, plinth_h, 0.0),
		"half_x": w * 0.5,
		"half_z": d * 0.5,
		"wall_h": wall_h,
		"sun_blocker": sun_blocker_mi,
		"floor_y": world_pos.y + plinth_h,
		"dado_cut_y": world_pos.y + plinth_h + 0.78,
		"floor_2f_y": (world_pos.y + eff_2f_local_y) if floors >= 2 else -999.0,
		"has_cellar": bool(spec.get("has_cellar", false)),
		"cellar_floor_y": (float(spec.get("cellar_floor_y", -999.0)) + world_offset.y) if bool(spec.get("has_cellar", false)) else -999.0,
		"cellar_world_rects": shifted_cellar_rects,
		"local_inner_rect": Rect2(-w * 0.5 + 0.15, -d * 0.5 + 0.15, w - 0.30, d - 0.30),
		"local_min_y": -0.65,
		"local_max_y": wall_h + 1.5,
		"radius_m": maxf(w, d) * 0.62,
		"cam_dist": float(spec.get("cam_dist", 21.0)),
		"doors": doors,
		"door_pos": main_door.get("door_pos", world_pos),
		"door_out": main_door.get("door_out", world_pos),
		"door_in": main_door.get("door_in", world_pos),
		"groups": groups,
		"interior_props_root": props_1f,
		"ceiling_1f_root": ceiling_1f,
		"interior_2f_props_root": props_2f,
		"cellar_props_root": props_cellar,
		"cellar_stairs_root": cellar_stairs,
		"interior_lights": lights_arr,
		"floor_npcs": floor_npcs,
	}
	return cb_entry


static func _spawn_npc_world(
	parent: Node3D,
	unit_script: GDScript,
	font_body: Font,
	cfg: Dictionary,
	units_out: Array,
	floor_npcs: Array,
	floor_tag: int,
	world_offset: Vector3 = Vector3.ZERO
) -> Node:
	var target_parent: Node3D = parent
	if world_offset.length_squared() > 0.001 and parent != null:
		var wsu := parent.get_node_or_null("WorldSpaceUnits") as Node3D
		if wsu == null:
			wsu = Node3D.new()
			wsu.name = "WorldSpaceUnits"
			wsu.position = -world_offset
			parent.add_child(wsu)
		target_parent = wsu
	var u = unit_script.new()
	u.setup_from_dict(cfg, false, font_body, true)
	target_parent.add_child(u)
	units_out.append(u)
	floor_npcs.append({"node": u, "floor": floor_tag})
	return u


static func _populate_interior(
	kind: String,
	spec: Dictionary,
	root: Node3D,
	root_xf: Transform3D,
	p1: Node3D,
	c1: Node3D,
	p2: Node3D,
	pc: Node3D,
	cellar_stairs: Node3D,
	batcher: Batcher,
	groups: Dictionary,
	group_mats: Dictionary,
	lights_arr: Array,
	floor_npcs: Array,
	unit_script: GDScript,
	font_body: Font,
	pois_out: Array,
	units_out: Array,
	wheels_out: Array,
	world_offset: Vector3 = Vector3.ZERO
) -> void:
	var sz: Vector3 = spec["size"] as Vector3
	var w: float = sz.x
	var d: float = sz.z
	var plinth_h: float = float(spec.get("plinth_h", 0.24))
	var mat_wood := batcher.get_world_mat("interior_wood_wall", 1.8, Color(0.84, 0.76, 0.68), 1.06, 0.0, 0.36, 0.34)
	var mat_walnut := batcher.get_world_mat("interior_wood_wall", 1.6, Color(0.60, 0.44, 0.32), 1.08, 0.0, 0.38, 0.34)
	var mat_stone := batcher.get_world_mat("interior_cellar_stone", 2.0, Color(0.76, 0.78, 0.80), 1.18, 0.016, 0.34, 0.38)
	var mat_crimson := batcher.get_world_mat("jiangnan_crimson_pillar", 1.6, Color(0.88, 0.84, 0.82) if batcher.has_pbr_tex("jiangnan_crimson_pillar") else Color(0.58, 0.18, 0.14), 1.05, 0.0, 0.38, 0.34)
	var mat_gold := batcher.get_solid_mat(Color(0.58, 0.46, 0.24), 0.46, Color.BLACK, 0.0, 0.38)
	var mat_dark_collar := batcher.get_solid_mat(Color(0.055, 0.058, 0.062), 0.96)
	var mat_menu := batcher.get_tex_mat("res://assets/textures/props/tavern_menu_board.png", 0.80)
	var mat_scroll := batcher.get_tex_mat("res://assets/textures/props/calligraphy_scroll.png", 0.80)

	for wk in ["wall_N", "wall_S", "wall_E", "wall_W"]:
		if not (groups[wk] as Dictionary).has("hangings"):
			(groups[wk] as Dictionary)["hangings"] = []

	match kind:
		"grand_inn_2f":
			# === 1F GRAND HALL (22m x 15m = 330 sqm!) ===
			# Rich Jiangnan woven brocade carpets breaking up the timber floor (R6 Eastport Tavern ambiance!)
			_add_woven_carpet(p1, batcher, Vector3(-0.2, 0.0, 2.2), Vector2(4.2, 7.6), "interior_carpet_crimson")
			_add_woven_carpet(p1, batcher, Vector3(-5.8, 0.0, -0.4), Vector2(5.2, 3.8), "interior_carpet_indigo")

			_spawn_glb(p1, "TavernCounter", "res://assets/models/interiors/int_tavern_counter.glb", Vector3(-5.8, 0.0, -3.6), 0.0, 1.15, Vector3(3.8, 1.2, 1.0), false, batcher, Vector2(4.8, 1.8), 0.58)
			_spawn_glb(p1, "KitchenHearth", "res://assets/models/interiors/int_kitchen_hearth.glb", Vector3(7.6, 0.0, -5.2), 0.0, 1.12, Vector3(2.4, 1.6, 1.2), false, batcher, Vector2(3.2, 2.0), 0.58)
			# M6 Art P2 Polish: Kitchen Brick Hearth firebox arch, glowing 3D charcoal/ember bed, copper wine kettle, firewood & warm hearth glow (0 extra MeshInstance3Ds!)
			var mat_inn_brick := batcher.get_world_mat("jiangnan_embankment_stone", 1.5, Color(0.54, 0.44, 0.40), 1.22, 0.014, 0.52, 0.24)
			var mat_inn_iron := batcher.get_iron_mat(Color(0.28, 0.30, 0.34), 1.1, 0.76, 0.42)
			var mat_inn_copper := batcher.get_solid_mat(Color(0.76, 0.46, 0.24), 0.30, Color.BLACK, 0.0, 0.68)
			var mat_inn_coal := batcher.get_solid_mat(Color(0.09, 0.08, 0.08), 0.94)
			var mat_inn_ember1 := batcher.get_solid_mat(Color(0.92, 0.28, 0.05), 0.78, Color(1.0, 0.32, 0.06), 1.95)
			var mat_inn_ember2 := batcher.get_solid_mat(Color(1.0, 0.56, 0.14), 0.72, Color(1.0, 0.58, 0.12), 2.55)
			# Recessed firebox surround & brick soot arch on South face of KitchenHearth (7.6, 0, -5.2)
			_add_prop_box(p1, Vector3(7.6, 0.46, -4.56), Vector3(1.16, 0.84, 0.26), mat_inn_brick)
			_add_prop_box(p1, Vector3(7.6, 0.38, -4.46), Vector3(0.76, 0.54, 0.18), mat_dark_collar)
			_add_prop_box(p1, Vector3(7.6, 0.74, -4.44), Vector3(1.24, 0.14, 0.34), mat_inn_brick)
			_add_prop_box(p1, Vector3(7.6, 0.14, -4.40), Vector3(0.72, 0.10, 0.28), mat_inn_coal)
			for ec_spec: Array in [
				[Vector3(7.38, 0.22, -4.38), Vector3(0.18, 0.12, 0.16), Vector3(10, 22, -8), mat_inn_ember1],
				[Vector3(7.60, 0.25, -4.40), Vector3(0.22, 0.15, 0.18), Vector3(-12, 34, 10), mat_inn_ember2],
				[Vector3(7.82, 0.21, -4.38), Vector3(0.18, 0.12, 0.16), Vector3(14, -18, 12), mat_inn_ember1],
				[Vector3(7.50, 0.28, -4.43), Vector3(0.14, 0.13, 0.14), Vector3(-8, 15, -14), mat_inn_ember2],
			]:
				_add_prop_box(p1, ec_spec[0] as Vector3, ec_spec[1] as Vector3, ec_spec[3] as Material, ec_spec[2] as Vector3)
			# Copper wine-warming kettle atop stove + stacked firewood logs beside hearth
			_add_prop_cyl(p1, Vector3(7.25, 1.08, -5.05), 0.16, 0.21, 0.26, mat_inn_copper, Vector3.ZERO, 10)
			_add_prop_cyl(p1, Vector3(7.25, 1.24, -5.05), 0.10, 0.14, 0.08, mat_inn_iron, Vector3.ZERO, 10)
			for log_i in range(3):
				_add_prop_cyl(p1, Vector3(8.98, 0.10 + float(log_i) * 0.11, -5.10 + float(log_i % 2) * 0.08), 0.065, 0.070, 0.62, mat_walnut, Vector3(90.0, 12.0 * float(log_i), 0.0), 8)
			var hearth_lt := OmniLight3D.new()
			hearth_lt.name = "InnKitchenHearthEmberLight"
			hearth_lt.light_color = Color(1.0, 0.46, 0.14)
			hearth_lt.light_energy = 1.65
			hearth_lt.omni_range = 5.8
			hearth_lt.omni_attenuation = 1.45
			hearth_lt.shadow_enabled = false
			hearth_lt.visible = false
			hearth_lt.position = Vector3(7.6, 0.65, -3.95)
			p1.add_child(hearth_lt)
			lights_arr.append({"light": hearth_lt, "base": 1.65, "floor": 1})

			_spawn_glb(p1, "InkScreen1F", "res://assets/models/interiors/int_ink_screen.glb", Vector3(-8.8, 0.0, -0.5), 35.0, 1.02, Vector3(2.4, 2.0, 0.45), false, batcher, Vector2(3.1, 1.05), 0.50)
			# Five spacious banquet tables (SW table shifted east to (-5.2, 3.6) so Huasanye corner dialogue & tea seat never clip!)
			for tpos: Vector3 in [
				Vector3(-5.2, 0.0, 3.6), Vector3(-1.4, 0.0, 2.8), Vector3(4.2, 0.0, 3.1),
				Vector3(7.6, 0.0, 1.4), Vector3(-2.6, 0.0, -2.0)
			]:
				_spawn_glb(p1, "BanquetTable", "res://assets/models/interiors/int_banquet_table.glb", tpos, 6.0, 1.0, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.35, 2.35), 0.54)
			for jpos: Vector3 in [Vector3(-3.0, 0.0, -4.8), Vector3(5.6, 0.0, -4.6), Vector3(9.4, 0.0, 3.8)]:
				_spawn_glb(p1, "InnWineJar", "res://assets/models/props/wuxia_wine_jar.glb", jpos, 15.0, 1.05, Vector3(0.8, 1.0, 0.8), false, batcher, Vector2(1.25, 1.25), 0.52)
			var menu_m := _add_prop_box(p1, Vector3(w * 0.5 - 0.48, 2.15, 2.5), Vector3(0.06, 1.12, 1.65), mat_menu, Vector3.ZERO, false, false, false)
			var scr_m := _add_prop_box(p1, Vector3(-w * 0.5 + 0.48, 2.25, -3.0), Vector3(0.06, 1.68, 0.88), mat_scroll, Vector3.ZERO, false, false, false)
			(groups["wall_E"]["hangings"] as Array).append(menu_m)
			(groups["wall_W"]["hangings"] as Array).append(scr_m)

			# Walkable wide wooden staircase with authentic carved dark walnut balustrade, stepped tread nosing, side stringer beams & under-stair timber enclosure (M6 Art P2 Polish!)
			var f2y: float = float(spec.get("floor_2f_y", 3.65))
			_build_walkable_stair_ramp(p1, Vector3(2.2, 0.0, -0.4), Vector3(2.2, f2y, -5.8), 2.5, 12, mat_wood)
			# Crisp dark-walnut tread nosing lip on every step + sculpted side stringer boards + gilded newel caps
			var st_pitch_deg: float = rad_to_deg(atan2(f2y, 5.4))
			var st_len: float = sqrt(5.4 * 5.4 + f2y * f2y)
			for sx_st: float in [0.95, 3.45]:
				_add_prop_box(p1, Vector3(sx_st, f2y * 0.5 - 0.08, -3.10), Vector3(0.16, 0.34, st_len + 0.25), mat_walnut, Vector3(st_pitch_deg, 0.0, 0.0))
				# Gilded lotus newel finial caps at foot & head of handrail
				_add_prop_box(p1, Vector3(sx_st, 1.12, -0.4), Vector3(0.18, 0.10, 0.18), mat_gold)
				_add_prop_box(p1, Vector3(sx_st, f2y + 1.12, -5.8), Vector3(0.18, 0.10, 0.18), mat_gold)
			for step_i in range(12):
				var st_t: float = (float(step_i) + 1.0) / 12.0
				var st_y: float = f2y * st_t
				var st_z: float = lerpf(-0.4, -5.8, (float(step_i) + 0.18) / 12.0)
				_add_prop_box(p1, Vector3(2.2, st_y - 0.02, st_z), Vector3(2.56, 0.055, 0.11), mat_walnut)
			# Under-stair paneled wood spandrel enclosure & recessed wine bottle niche (cures hollow stair underside!)
			_add_prop_box(p1, Vector3(2.2, 0.78, -4.45), Vector3(2.42, 1.56, 2.65), mat_walnut)
			_add_prop_box(p1, Vector3(2.2, 0.42, -2.55), Vector3(2.38, 0.84, 1.30), mat_walnut)
			_add_prop_box(p1, Vector3(0.97, 0.82, -4.45), Vector3(0.06, 1.24, 2.20), mat_wood)
			_add_prop_box(p1, Vector3(3.43, 0.82, -4.45), Vector3(0.06, 1.24, 2.20), mat_wood)
			_add_carved_railing(p1, Vector3(0.95, 0.0, -0.4), Vector3(0.95, f2y, -5.8), 0.92, mat_walnut, mat_wood)
			_add_carved_railing(p1, Vector3(3.45, 0.0, -0.4), Vector3(3.45, f2y, -5.8), 0.92, mat_walnut, mat_wood)

			# Grounded 1F corner carved-walnut standing palace lantern stands (rich warm amber glow dominating shaded interior!)
			for lan1_spec in [
				[Vector3(-9.6, 0.0, -5.8), Vector3(0.8, 0.0, 0.6)],
				[Vector3(9.4, 0.0, -5.6), Vector3(-0.8, 0.0, 0.6)],
				[Vector3(-9.6, 0.0, 5.6), Vector3(0.8, 0.0, -0.6)],
				[Vector3(9.4, 0.0, 5.4), Vector3(-0.8, 0.0, -0.6)],
			]:
				_add_standing_palace_lantern(p1, lights_arr, batcher, lan1_spec[0] as Vector3, lan1_spec[1] as Vector3, 1, 2.55, 16.5, Color(1.0, 0.74, 0.40))
			var inn1_mid := OmniLight3D.new()
			inn1_mid.name = "Inn1FWarmCenterFill"
			inn1_mid.light_color = Color(1.0, 0.78, 0.48)
			inn1_mid.light_energy = 1.85
			inn1_mid.omni_range = 16.0
			inn1_mid.omni_attenuation = 1.15
			inn1_mid.shadow_enabled = false
			inn1_mid.visible = false
			inn1_mid.position = Vector3(-1.5, 3.0, 0.5)
			p1.add_child(inn1_mid)
			lights_arr.append({"light": inn1_mid, "base": 1.85, "floor": 1})

			# === 2F GALLERY & EAST SUITE ===
			var deck_y: float = plinth_h + f2y - 0.14
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(-5.0, deck_y, 0.0), Vector3(11.6, 0.28, d - 0.8), "interior_timber_floor", 2.4, Color(0.90, 0.85, 0.78), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(7.1, deck_y, 0.0), Vector3(7.2, 0.28, d - 0.8), "interior_timber_floor", 2.4, Color(0.90, 0.85, 0.78), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(2.2, deck_y, 3.4), Vector3(2.8, 0.28, 7.2), "interior_timber_floor", 2.4, Color(0.90, 0.85, 0.78), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(2.2, deck_y, -6.5), Vector3(2.8, 0.28, 1.4), "interior_timber_floor", 2.4, Color(0.90, 0.85, 0.78), Vector3.ZERO, true)

			if p2 != null:
				_add_woven_carpet(p2, batcher, Vector3(7.0, 0.0, -1.2), Vector2(4.8, 6.4), "interior_carpet_crimson")
				_add_woven_carpet(p2, batcher, Vector3(-6.8, 0.0, -0.6), Vector2(4.6, 5.8), "interior_carpet_indigo")
				# West 2F corridor brocade runner & North-wall tea credenza (eliminates blank upper-left expanse in 2F combat!)
				_add_woven_carpet(p2, batcher, Vector3(-2.1, 0.0, -3.1), Vector2(3.8, 5.2), "interior_carpet_indigo")
				_add_prop_box(p2, Vector3(-2.2, 0.46, -6.35), Vector3(2.35, 0.92, 0.68), mat_walnut)
				_add_prop_box(p2, Vector3(-2.2, 0.94, -6.35), Vector3(2.48, 0.07, 0.76), mat_wood)
				_add_prop_box(p2, Vector3(-2.2, 0.50, -5.99), Vector3(1.85, 0.56, 0.04), mat_wood)
				_add_prop_box(p2, Vector3(-2.6, 0.52, -5.96), Vector3(0.14, 0.14, 0.04), mat_gold)
				_add_prop_box(p2, Vector3(-1.8, 0.52, -5.96), Vector3(0.14, 0.14, 0.04), mat_gold)
				_add_prop_cyl(p2, Vector3(-2.9, 1.18, -6.32), 0.14, 0.18, 0.42, mat_crimson, Vector3.ZERO, 10)
				_add_prop_cyl(p2, Vector3(-1.4, 1.14, -6.32), 0.11, 0.15, 0.34, mat_walnut, Vector3.ZERO, 10)

				# 2F North wall interior timber wainscoting, pilasters & cornice rail (grouped into wall_N so cutaway stays 100% synced!)
				var w2_base_y: float = plinth_h + f2y
				var w2_h: float = maxf(2.6, float(spec.get("wall_h", 7.4)) - f2y)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(0.0, w2_base_y + 0.44, -d * 0.5 + 0.46), Vector3(w - 0.9, 0.88, 0.09), "interior_wood_wall", 1.5, Color(0.44, 0.31, 0.21), Vector3.ZERO, false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(0.0, w2_base_y + 0.92, -d * 0.5 + 0.48), Vector3(w - 0.8, 0.10, 0.14), "interior_wood_wall", 1.5, Color(0.32, 0.21, 0.14), Vector3.ZERO, false, false, false)
				_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
					Vector3(0.0, w2_base_y + w2_h - 0.24, -d * 0.5 + 0.48), Vector3(w - 0.8, 0.20, 0.16), "interior_wood_wall", 1.5, Color(0.32, 0.21, 0.14), Vector3.ZERO, false, false, false)
				for px_2n: float in [-4.0, -0.4, 4.0]:
					_add_cut_box(root, root_xf, batcher, groups, group_mats, "wall_N",
						Vector3(px_2n, w2_base_y + w2_h * 0.5, -d * 0.5 + 0.49), Vector3(0.24, w2_h, 0.16), "jiangnan_crimson_pillar", 1.6, Color(0.76, 0.30, 0.24), Vector3.ZERO, false, false, false)
				var scr_2f := _add_prop_box(p2, Vector3(-2.2, 2.08, -d * 0.5 + 0.50), Vector3(1.26, 1.92, 0.06), mat_scroll, Vector3.ZERO, false, false, false)
				(groups["wall_N"]["hangings"] as Array).append(scr_2f)
				var plq_2f := _add_prop_box(p2, Vector3(2.1, 2.38, -d * 0.5 + 0.50), Vector3(2.15, 0.78, 0.06), mat_menu, Vector3.ZERO, false, false, false)
				(groups["wall_N"]["hangings"] as Array).append(plq_2f)

				_spawn_glb(p2, "CanopyBed2F", "res://assets/models/interiors/int_canopy_bed.glb", Vector3(7.8, 0.0, -4.6), 0.0, 1.05, Vector3(2.3, 1.6, 1.7), false, batcher, Vector2(3.0, 2.3), 0.58)
				_spawn_glb(p2, "InkScreen2F", "res://assets/models/interiors/int_ink_screen.glb", Vector3(4.6, 0.0, -4.0), 14.0, 0.96, Vector3(2.2, 2.0, 0.4), false, batcher, Vector2(2.8, 0.95), 0.48)
				_spawn_glb(p2, "ScholarDesk2F", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(7.6, 0.0, -2.1), -10.0, 1.04, Vector3(1.9, 1.0, 1.1), false, batcher, Vector2(2.5, 1.65), 0.54)
				_spawn_glb(p2, "TeaTable2F_E", "res://assets/models/interiors/int_banquet_table.glb", Vector3(8.4, 0.0, 5.2), 8.0, 0.94, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.2, 2.2), 0.52)
				_spawn_glb(p2, "CanopyBed2F_W", "res://assets/models/interiors/int_canopy_bed.glb", Vector3(-7.8, 0.0, -4.4), 0.0, 1.05, Vector3(2.3, 1.6, 1.7), false, batcher, Vector2(3.0, 2.3), 0.58)
				_spawn_glb(p2, "Desk2F_W", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(-6.4, 0.0, 3.2), 18.0, 1.0, Vector3(1.8, 1.0, 1.0), false, batcher, Vector2(2.4, 1.55), 0.52)
				# Carved dark walnut stairwell guardrails on 2F (matching 1F stairs cleanly!)
				_add_carved_railing(p2, Vector3(0.85, 0.0, -5.8), Vector3(0.85, 0.0, -0.3), 0.95, mat_walnut, mat_wood, true)
				_add_carved_railing(p2, Vector3(3.55, 0.0, -5.8), Vector3(3.55, 0.0, -0.3), 0.95, mat_walnut, mat_wood, true)
				_add_carved_railing(p2, Vector3(0.85, 0.0, -0.3), Vector3(3.55, 0.0, -0.3), 0.95, mat_walnut, mat_wood, true)
				# Grounded 2F carved-walnut standing palace lantern stands (warm lantern glow dominating roof-shaded 2F hall!)
				for lan_spec in [
					[Vector3(9.6, 0.0, 5.4), Vector3(-1.0, 0.0, -0.4)],
					[Vector3(9.6, 0.0, -5.8), Vector3(-1.0, 0.0, 0.5)],
					[Vector3(-0.1, 0.0, -6.1), Vector3(-0.3, 0.0, 1.0)],
					[Vector3(-9.4, 0.0, 4.8), Vector3(1.0, 0.0, -0.3)],
				]:
					_add_standing_palace_lantern(p2, lights_arr, batcher, lan_spec[0] as Vector3, lan_spec[1] as Vector3, 2, 2.15, 15.5, Color(1.0, 0.72, 0.36))
				var inn2_mid := OmniLight3D.new()
				inn2_mid.name = "Inn2FWarmCenterFill"
				inn2_mid.light_color = Color(1.0, 0.74, 0.42)
				inn2_mid.light_energy = 1.45
				inn2_mid.omni_range = 15.5
				inn2_mid.omni_attenuation = 1.18
				inn2_mid.shadow_enabled = false
				inn2_mid.visible = false
				inn2_mid.position = Vector3(1.2, 2.9, 0.8)
				p2.add_child(inn2_mid)
				lights_arr.append({"light": inn2_mid, "base": 1.45, "floor": 2})

			var w_sun: Vector3 = root_xf * Vector3(-5.8, plinth_h + 0.04, -5.0)
			var w_xiaoer: Vector3 = root_xf * Vector3(6.4, plinth_h + 0.04, -3.4)
			var w_hua: Vector3 = root_xf * Vector3(-8.4, plinth_h + 0.04, 3.4)
			var w_guard: Vector3 = root_xf * Vector3(8.6, plinth_h + 0.04, -1.6)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "innkeeper_sun", "name": "孙掌柜", "sprite_8dir": "res://assets/sprites/wuxia_8dir/innkeeper_sun_sheet.png", "spawn": [w_sun.x, w_sun.y, w_sun.z], "facing_deg": 0.0}, units_out, floor_npcs, 1)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "waiter_xiaoer", "name": "店小二", "sprite_8dir": "res://assets/sprites/wuxia_8dir/waiter_xiaoer_sheet.png", "spawn": [w_xiaoer.x, w_xiaoer.y, w_xiaoer.z], "facing_deg": -35.0}, units_out, floor_npcs, 1)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "huasanye", "name": "花三爷", "sprite_8dir": "res://assets/sprites/wuxia_8dir/huasanye_sheet.png", "spawn": [w_hua.x, w_hua.y, w_hua.z], "facing_deg": 60.0}, units_out, floor_npcs, 1)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "inn_guard", "name": "盐帮护卫", "sprite_8dir": "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png", "spawn": [w_guard.x, w_guard.y, w_guard.z], "facing_deg": -85.0}, units_out, floor_npcs, 1)

			var w_qian: Vector3 = root_xf * Vector3(7.4, plinth_h + f2y + 0.04, 2.8)
			var w_spy2: Vector3 = root_xf * Vector3(8.6, plinth_h + f2y + 0.04, 0.8)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "qian_suanpan", "name": "钱算盘", "sprite_8dir": "res://assets/sprites/wuxia_8dir/qian_suanpan_sheet.png", "spawn": [w_qian.x, w_qian.y, w_qian.z], "facing_deg": -20.0}, units_out, floor_npcs, 2)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "inn2f_spy", "name": "提刑司暗卫", "sprite_8dir": "res://assets/sprites/wuxia_8dir/spy_archer_sheet.png", "spawn": [w_spy2.x, w_spy2.y, w_spy2.z], "facing_deg": -70.0}, units_out, floor_npcs, 2)

			pois_out.append({"pos": root_xf * Vector3(-5.8, plinth_h + 0.1, -2.4), "hint": "[E] 与孙掌柜搭话打听二楼动静", "dialogue_id": "innkeeper_sun_talk", "radius": 3.2})
			pois_out.append({"pos": w_xiaoer, "hint": "[E] 查看后厨温酒炉灶（店小二）", "dialogue_id": "waiter_xiaoer_talk", "radius": 3.0})
			pois_out.append({"pos": w_hua, "hint": "[E] 与窗角神秘客「花三爷」密谈", "dialogue_id": "huasanye_talk", "radius": 3.2})
			pois_out.append({"pos": w_qian, "hint": "[E] 与二楼盐帮账房「钱算盘」摊牌争夺盐引密契", "dialogue_id": "qian_suanpan_talk", "radius": 3.2})

		"wuguan_hall":
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 2.2), Vector2(5.2, 5.2), "interior_carpet_indigo")
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, -3.2), Vector2(6.0, 3.2), "interior_carpet_crimson")
			_add_wall_plaque(p1, batcher, "清 风 正 气", Vector3(0.0, 3.45, -d * 0.5 + 0.56), 0.0, font_body, 3.8, 1.05)
			_spawn_glb(p1, "WuguanScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(0.0, 0.0, -4.6), 0.0, 1.15, Vector3(2.8, 2.2, 0.45), false, batcher, Vector2(3.5, 1.1), 0.52)
			_spawn_glb(p1, "MasterDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(0.0, 0.0, -2.5), 0.0, 1.08, Vector3(2.0, 1.0, 1.1), false, batcher, Vector2(2.7, 1.7), 0.56)
			for wx_r: float in [-9.2, -5.8, 5.8, 9.2]:
				_spawn_glb(p1, "WuguanRack", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(wx_r, 0.0, -3.5), 0.0, 1.06, Vector3(3.0, 1.8, 0.9), false, batcher, Vector2(3.4, 1.4), 0.52)
			_spawn_glb(p1, "TeaTable_WG_W", "res://assets/models/interiors/int_banquet_table.glb", Vector3(-7.4, 0.0, 3.0), 0.0, 1.0, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.3, 2.3), 0.54)
			_spawn_glb(p1, "TeaTable_WG_E", "res://assets/models/interiors/int_banquet_table.glb", Vector3(7.4, 0.0, 3.0), 0.0, 1.0, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.3, 2.3), 0.54)
			for lp: Vector3 in [Vector3(-6.8, 3.6, -2.2), Vector3(6.8, 3.6, -2.2), Vector3(-6.8, 3.6, 2.6), Vector3(6.8, 3.6, 2.6)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.65, 14.0)

			var w_zhou: Vector3 = root_xf * Vector3(0.0, plinth_h + 0.04, -0.8)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "master_zhou", "name": "周镇山", "sprite_8dir": "res://assets/sprites/wuxia_8dir/master_zhou_sheet.png", "spawn": [w_zhou.x, w_zhou.y, w_zhou.z], "facing_deg": 0.0}, units_out, floor_npcs, 1)
			pois_out.append({"pos": w_zhou, "hint": "[E] 拜会清风武馆馆主「周镇山」", "dialogue_id": "master_zhou_talk", "radius": 3.4})

			# Attached south martial courtyard (28m x 13.5m open arena) with continuous tiled coping walls!
			var mat_yard := batcher.get_world_mat("jiangnan_bluestone", 2.0, Color(0.84, 0.86, 0.85), 1.16, 0.018, 0.30, 0.40)
			var mat_cwall := batcher.get_world_mat("jiangnan_stucco_wall", 2.4, Color(0.88, 0.86, 0.82), 1.10, 0.0, 0.38, 0.32)
			var mat_cap := batcher.get_world_mat("jiangnan_slate_tile", 1.8, Color(0.66, 0.70, 0.75), 1.15, 0.0, 0.36, 0.36)
			batcher.add_box(root, Vector3(0.0, 0.04, d * 0.5 + 6.8), Vector3(28.0, 0.10, 13.6), mat_yard, Vector3.ZERO, true, 1, false, true)
			for sx: float in [-1.0, 1.0]:
				batcher.add_box(root, Vector3(sx * 9.0, 1.35, d * 0.5 + 13.4), Vector3(10.0, 2.7, 0.42), mat_cwall, Vector3.ZERO, true, 1, true, true)
				batcher.add_box(root, Vector3(sx * 9.0, 2.82, d * 0.5 + 13.4), Vector3(10.4, 0.24, 0.72), mat_cap, Vector3.ZERO, false, 1, false, true)
				# Carved multi-tier bluestone courtyard gate piers flanking the Wuguan entrance opening
				var gpx: float = sx * 4.05
				var gpz: float = d * 0.5 + 13.4
				batcher.add_box(root, Vector3(gpx, 0.24, gpz), Vector3(0.92, 0.48, 0.92), mat_stone, Vector3.ZERO, true, 1, true, true)
				batcher.add_box(root, Vector3(gpx, 1.68, gpz), Vector3(0.68, 2.52, 0.68), mat_cwall, Vector3.ZERO, false, 1, true, true)
				batcher.add_box(root, Vector3(gpx, 3.04, gpz), Vector3(1.06, 0.24, 1.06), mat_cap, Vector3.ZERO, false, 1, true, true)
				batcher.add_box(root, Vector3(gpx, 3.24, gpz), Vector3(0.68, 0.18, 0.68), mat_cap, Vector3.ZERO, false, 1, false, true)
			# Connect east & west courtyard walls flush to main hall corner walls!
			batcher.add_box(root, Vector3(13.8, 1.35, d * 0.5 + 6.7), Vector3(0.42, 2.7, 13.8), mat_cwall, Vector3.ZERO, true, 1, true, true)
			batcher.add_box(root, Vector3(13.8, 2.82, d * 0.5 + 6.7), Vector3(0.72, 0.24, 14.0), mat_cap, Vector3.ZERO, false, 1, false, true)
			batcher.add_box(root, Vector3(12.9, 1.35, d * 0.5), Vector3(2.2, 2.7, 0.42), mat_cwall, Vector3.ZERO, true, 1, false, true)
			batcher.add_box(root, Vector3(-13.8, 1.35, d * 0.5 + 2.8), Vector3(0.42, 2.7, 5.8), mat_cwall, Vector3.ZERO, true, 1, true, true)
			batcher.add_box(root, Vector3(-13.8, 2.82, d * 0.5 + 2.8), Vector3(0.72, 0.24, 6.0), mat_cap, Vector3.ZERO, false, 1, false, true)
			batcher.add_box(root, Vector3(-12.9, 1.35, d * 0.5), Vector3(2.2, 2.7, 0.42), mat_cwall, Vector3.ZERO, true, 1, false, true)
			batcher.add_box(root, Vector3(-13.8, 1.35, d * 0.5 + 11.2), Vector3(0.42, 2.7, 4.6), mat_cwall, Vector3.ZERO, true, 1, true, true)
			batcher.add_box(root, Vector3(-13.8, 2.82, d * 0.5 + 11.2), Vector3(0.72, 0.24, 4.8), mat_cap, Vector3.ZERO, false, 1, false, true)
			# Outdoor martial yard weapon racks are built flush against E/W courtyard walls in wuxia_npc_life.gd (no mismatched bare dummy GLB clipping disciples!)

		"apothecary_cellar":
			# === 1F APOTHECARY HALL (15m x 18m rotated +90 deg) ===
			_add_woven_carpet(p1, batcher, Vector3(1.4, 0.0, 0.8), Vector2(4.2, 3.8), "interior_carpet_indigo")
			for hx: float in [-4.5, 0.0, 4.5]:
				_spawn_glb(p1, "HerbCabinet", "res://assets/models/interiors/int_herb_cabinet.glb", Vector3(hx, 0.0, -7.2), 0.0, 1.06, Vector3(3.2, 2.2, 0.85), false, batcher, Vector2(3.7, 1.4), 0.56)
			_spawn_glb(p1, "ApothCounter", "res://assets/models/interiors/int_apothecary_counter.glb", Vector3(1.2, 0.0, -2.4), 0.0, 1.08, Vector3(3.4, 1.1, 0.95), false, batcher, Vector2(4.1, 1.6), 0.56)
			_spawn_glb(p1, "ApothTable", "res://assets/models/interiors/int_banquet_table.glb", Vector3(3.6, 0.0, 3.4), 0.0, 0.96, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.2, 2.2), 0.52)
			_spawn_glb(p1, "ApothRack", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(4.8, 0.0, -2.5), -90.0, 1.02, Vector3(0.9, 1.6, 2.4), false, batcher, Vector2(2.9, 1.35), 0.52)
			# Carved dark wood balustrade guarding the South-East cellar stair opening (local lx in [-7.0..-3.6], lz in [1.2..8.4])!
			_add_carved_railing(p1, Vector3(-3.55, 0.0, 1.2), Vector3(-3.55, 0.0, 8.4), 0.92, mat_walnut, mat_wood, true)
			# Dark-stone stairwell pit shell inside p1 (auto-hides on fl_idx == -1) so 1F cutaway NEVER shows white sky under stairs!
			var mat_pit_dark := batcher.get_solid_mat(Color(0.07, 0.068, 0.065), 0.96)
			_add_prop_box(p1, Vector3(-5.30, -3.82, 5.40), Vector3(5.0, 0.36, 11.4), mat_pit_dark)
			_add_prop_box(p1, Vector3(-5.30, -2.05, 10.6), Vector3(5.0, 3.50, 0.36), mat_pit_dark)
			_add_prop_box(p1, Vector3(-5.30, -2.05, 0.80), Vector3(5.0, 3.50, 0.36), mat_pit_dark)
			_add_prop_box(p1, Vector3(-3.35, -2.05, 5.70), Vector3(0.36, 3.50, 10.4), mat_pit_dark)
			_add_prop_box(p1, Vector3(-7.25, -2.05, 5.70), Vector3(0.36, 3.50, 10.4), mat_pit_dark)
			for lp: Vector3 in [Vector3(-2.4, 3.4, -3.2), Vector3(3.8, 3.4, -3.2), Vector3(3.8, 3.4, 3.5)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.55, 12.5)

			var w_chen: Vector3 = root_xf * Vector3(1.2, plinth_h + 0.04, -4.0)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "apothecary_chen", "name": "陈老掌柜", "sprite_8dir": "res://assets/sprites/wuxia_8dir/apothecary_chen_sheet.png", "spawn": [w_chen.x, w_chen.y, w_chen.z], "facing_deg": 90.0}, units_out, floor_npcs, 1)
			pois_out.append({"pos": root_xf * Vector3(1.2, plinth_h + 0.1, -1.0), "hint": "[E] 询问陈老掌柜抓药与地下盐窖暗道", "dialogue_id": "apothecary_chen_talk", "radius": 3.4})

			# === SEAMLESS UNDERGROUND SALT CELLAR (22m x 14m at Y=-3.4m) + WHARF TUNNEL ===
			if pc != null:
				var cy: float = float(spec.get("cellar_floor_y", -3.4))
				# Shared descending stone stairs visible from BOTH 1F apothecary AND underground cellar!
				var st_parent: Node3D = cellar_stairs if cellar_stairs != null else pc
				_build_walkable_stair_ramp(st_parent, Vector3(-39.6, plinth_h, 24.3), Vector3(-32.8, cy, 24.3), 2.9, 12, mat_stone)
				_add_prop_box(st_parent, Vector3(-36.2, cy + 1.5, 22.65), Vector3(7.2, 3.3, 0.34), mat_stone)
				_add_prop_box(st_parent, Vector3(-36.2, cy + 1.5, 25.95), Vector3(7.2, 3.3, 0.34), mat_stone)

				# Dedicated matte damp subterranean stone materials (eliminates greasy glossy floor/wall look!)
				var mat_cellar_floor := batcher.get_world_mat("interior_cellar_stone", 2.2, Color(0.56, 0.59, 0.62), 1.15, 0.012, 0.86, 0.12)
				var mat_cellar_wall := batcher.get_world_mat("jiangnan_embankment_stone", 2.0, Color(0.46, 0.45, 0.44), 1.22, 0.015, 0.92, 0.10)
				var mat_cellar_dado := batcher.get_world_mat("jiangnan_plinth_curb", 1.6, Color(0.36, 0.37, 0.39), 1.20, 0.010, 0.90, 0.12)
				var mat_cellar_plank := batcher.get_world_mat("interior_wood_wall", 1.8, Color(0.33, 0.28, 0.23) if ART_POLISH else Color(0.38, 0.30, 0.23), 1.10, 0.0, 0.82, 0.14)

				# Underground Cellar main vault floor: world X[-42, -20], Z[+19, +33] (22m x 14m, 100% clear of riverbed!)
				_add_prop_box(pc, Vector3(-31.0, cy - 0.18, 26.0), Vector3(23.0, 0.36, 15.0), mat_cellar_floor, Vector3.ZERO, true)
				# Central timber duckboard runner & stone curb border breaking up flat floor expanse
				_add_prop_box(pc, Vector3(-28.4, cy + 0.012, 25.8), Vector3(11.6, 0.024, 2.25), mat_cellar_plank, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-31.0, cy + 0.018, 19.65), Vector3(21.6, 0.036, 0.52), mat_cellar_dado, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-31.0, cy + 0.018, 32.35), Vector3(21.6, 0.036, 0.52), mat_cellar_dado, Vector3.ZERO, false)

				# Expanded unshaded obsidian subterranean earth-cut shroud raised ABOVE all cellar wall tops & tunnel flanks (Y=+0.62m -> 100% matte black cutaway cross-section, ZERO blue-lit wall-cap roof illusion!)
				var mat_cellar_shroud := StandardMaterial3D.new()
				mat_cellar_shroud.albedo_color = Color(0.012, 0.014, 0.020)
				mat_cellar_shroud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat_cellar_shroud.roughness = 1.0
				# Exterior earth-cut shroud slabs flush with inner cellar wall rim (top Y = +0.62m)
				_add_prop_box(pc, Vector3(-30.0, 0.31, 2.58), Vector3(92.0, 0.62, 33.16), mat_cellar_shroud)
				_add_prop_box(pc, Vector3(-30.0, 0.31, 49.42), Vector3(92.0, 0.62, 33.16), mat_cellar_shroud)
				_add_prop_box(pc, Vector3(-58.0, 0.31, 26.0), Vector3(32.2, 0.62, 15.60), mat_cellar_shroud)
				_add_prop_box(pc, Vector3(-2.6, 0.31, 21.15), Vector3(35.2, 0.62, 5.70), mat_cellar_shroud)
				_add_prop_box(pc, Vector3(-2.6, 0.31, 30.85), Vector3(35.2, 0.62, 5.70), mat_cellar_shroud)
				_add_prop_box(pc, Vector3(3.0, 0.31, 26.0), Vector3(24.0, 0.62, 5.40), mat_cellar_shroud)

				# Thick overlapped cellar stone perimeter walls (tucked cleanly under the obsidian earth-cut cap Y=+0.50m!) + stepped stone wainscoting!
				_add_prop_box(pc, Vector3(-31.0, cy + 1.92, 18.8), Vector3(23.2, 3.84, 0.72), mat_cellar_wall, Vector3.ZERO, true)
				_add_prop_box(pc, Vector3(-31.0, cy + 1.92, 33.2), Vector3(23.2, 3.84, 0.72), mat_cellar_wall, Vector3.ZERO, true)
				_add_prop_box(pc, Vector3(-42.2, cy + 1.92, 26.0), Vector3(0.72, 3.84, 15.2), mat_cellar_wall, Vector3.ZERO, true)
				_add_prop_box(pc, Vector3(-19.8, cy + 1.92, 21.3), Vector3(0.84, 3.84, 5.8), mat_cellar_wall, Vector3.ZERO, true)
				_add_prop_box(pc, Vector3(-19.8, cy + 1.92, 30.7), Vector3(0.84, 3.84, 5.8), mat_cellar_wall, Vector3.ZERO, true)
				# Stepped lower stone plinth dado around vault walls (breaks sterile 90-degree flat-box look!)
				_add_prop_box(pc, Vector3(-31.0, cy + 0.42, 19.28), Vector3(22.2, 0.84, 0.28), mat_cellar_dado, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-31.0, cy + 0.42, 32.72), Vector3(22.2, 0.84, 0.28), mat_cellar_dado, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-41.72, cy + 0.42, 26.0), Vector3(0.28, 0.84, 14.0), mat_cellar_dado, Vector3.ZERO, false)
				# Matte unshaded obsidian cutaway cap along wall tops (eliminates blue ambient glare on horizontal cutaway edges!)
				_add_prop_box(pc, Vector3(-31.0, cy + 3.95, 18.75), Vector3(23.4, 0.14, 0.92), mat_cellar_shroud, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-31.0, cy + 3.95, 33.25), Vector3(23.4, 0.14, 0.92), mat_cellar_shroud, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-19.75, cy + 3.95, 21.3), Vector3(1.10, 0.14, 5.9), mat_cellar_shroud, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-19.75, cy + 3.95, 30.7), Vector3(1.10, 0.14, 5.9), mat_cellar_shroud, Vector3.ZERO, false)
				for cbp: Vector3 in [
					Vector3(-42.0, cy + 1.92, 19.0), Vector3(-20.0, cy + 1.92, 19.0),
					Vector3(-42.0, cy + 1.92, 33.0), Vector3(-20.0, cy + 1.92, 33.0),
					Vector3(-19.9, cy + 1.92, 23.8), Vector3(-19.9, cy + 1.92, 28.2),
				]:
					_add_prop_box(pc, cbp, Vector3(1.06, 3.84, 1.06), mat_cellar_dado, Vector3.ZERO, false)

				# Tunnel going East from Cellar (-20, -3.4, 26) up to Wharf Stone Watergate (-9.2, 0.0, 26)!
				_add_prop_box(pc, Vector3(-17.8, cy - 0.18, 26.0), Vector3(4.4, 0.36, 4.6), mat_cellar_floor, Vector3.ZERO, true)
				_build_walkable_stair_ramp(pc, Vector3(-16.0, cy, 26.0), Vector3(-9.2, 0.0, 26.0), 3.4, 12, mat_cellar_floor)
				_add_prop_box(pc, Vector3(-14.5, cy + 1.92, 23.8), Vector3(11.8, 3.84, 0.64), mat_cellar_wall, Vector3.ZERO, true)
				_add_prop_box(pc, Vector3(-14.5, cy + 1.92, 28.2), Vector3(11.8, 3.84, 0.64), mat_cellar_wall, Vector3.ZERO, true)
				# Subterranean stone retaining flanks tucked cleanly below obsidian cutaway shroud (top Y=+0.44m < shroud Y=+0.62m!)
				_add_prop_box(pc, Vector3(-14.5, cy + 1.90, 22.85), Vector3(12.2, 3.80, 1.55), mat_cellar_wall, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-14.5, cy + 1.90, 29.15), Vector3(12.2, 3.80, 1.55), mat_cellar_wall, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-19.15, cy + 1.90, 21.15), Vector3(1.25, 3.80, 6.2), mat_cellar_wall, Vector3.ZERO, false)
				_add_prop_box(pc, Vector3(-19.15, cy + 1.90, 30.85), Vector3(1.25, 3.80, 6.2), mat_cellar_wall, Vector3.ZERO, false)

				# Tightened overlapping cutaway ground ceiling slabs covering cellar & tunnel COMPLETELY (ZERO top-right gap!)
				var id_xf := Transform3D.IDENTITY
				_add_cut_box(root.get_parent(), id_xf, batcher, groups, group_mats, "cellar_ceiling",
					Vector3(-20.2, -0.18, 20.4), Vector3(23.8, 0.36, 7.2), "jiangnan_alley_cobble", 2.0, Color(0.82, 0.85, 0.83), Vector3.ZERO, true, false, false)
				_add_cut_box(root.get_parent(), id_xf, batcher, groups, group_mats, "cellar_ceiling",
					Vector3(-20.4, -0.18, 26.0), Vector3(23.4, 0.36, 4.8), "jiangnan_alley_cobble", 2.0, Color(0.82, 0.85, 0.83), Vector3.ZERO, true, false, false)
				_add_cut_box(root.get_parent(), id_xf, batcher, groups, group_mats, "cellar_ceiling",
					Vector3(-38.0, -0.18, 27.4), Vector3(12.8, 0.36, 2.4), "jiangnan_moss_earth", 3.0, Color(0.76, 0.80, 0.72), Vector3.ZERO, true, false, false)
				_add_cut_box(root.get_parent(), id_xf, batcher, groups, group_mats, "cellar_ceiling",
					Vector3(-26.3, -0.18, 31.6), Vector3(35.8, 0.36, 7.2), "jiangnan_moss_earth", 3.0, Color(0.76, 0.80, 0.72), Vector3.ZERO, true, false, false)

				# Varied, non-repetitive smugglers' salt-cellar staging (breaks up mechanical cloning AND trims GLB mesh budget!)
				var mat_iron_cellar := batcher.get_iron_mat(Color(0.24, 0.27, 0.31), 1.1, 0.78, 0.36)
				# North & South wall timber-framed stone pilasters + 45-deg knee braces breaking up 90-degree vault box
				for px_c: float in [-36.2, -30.2, -24.2]:
					_add_prop_box(pc, Vector3(px_c, cy + 1.92, 19.30), Vector3(0.54, 3.84, 0.42), mat_cellar_dado)
					_add_prop_box(pc, Vector3(px_c, cy + 1.95, 19.56), Vector3(0.24, 3.80, 0.24), mat_walnut)
					_add_prop_box(pc, Vector3(px_c, cy + 3.25, 19.90), Vector3(0.20, 0.88, 0.20), mat_walnut, Vector3(42.0, 0.0, 0.0))
					_add_prop_box(pc, Vector3(px_c, cy + 3.65, 19.86), Vector3(0.32, 0.28, 0.96), mat_walnut)
					# Mirror timber wall-posts along South wall
					_add_prop_box(pc, Vector3(px_c, cy + 1.95, 32.56), Vector3(0.24, 3.80, 0.24), mat_walnut)
					_add_prop_box(pc, Vector3(px_c, cy + 3.25, 32.18), Vector3(0.20, 0.88, 0.20), mat_walnut, Vector3(-42.0, 0.0, 0.0))

				# North aisle: alternating distinct silhouettes (barrel rack -> rotated SaltVat -> smugglers' tally bench/crates -> reversed SaltVat)
				_add_prop_box(pc, Vector3(-32.2, cy + 0.14, 20.55), Vector3(2.45, 0.28, 1.15), mat_walnut)
				for bx_c: float in [-33.0, -32.2, -31.4]:
					_add_prop_cyl(pc, Vector3(bx_c, cy + 0.72, 20.55), 0.33, 0.31, 0.88, mat_wood, Vector3.ZERO, 10)
					_add_prop_cyl(pc, Vector3(bx_c, cy + 0.94, 20.55), 0.35, 0.35, 0.06, mat_iron_cellar, Vector3.ZERO, 10)
					_add_prop_cyl(pc, Vector3(bx_c, cy + 0.52, 20.55), 0.34, 0.34, 0.06, mat_iron_cellar, Vector3.ZERO, 10)
				_spawn_glb(pc, "CellarJarN", "res://assets/models/props/wuxia_wine_jar.glb", Vector3(-30.5, cy, 20.8), 32.0, 0.92, Vector3(0.8, 1.0, 0.8), false, batcher, Vector2(1.1, 1.1), 0.50)
				_spawn_glb(pc, "SaltVat_N1", "res://assets/models/interiors/int_cellar_vat.glb", Vector3(-28.0, cy, 20.55), 16.0, 0.80, Vector3(2.0, 1.2, 1.2), false, batcher, Vector2(2.3, 1.45), 0.54)
				_add_prop_box(pc, Vector3(-24.8, cy + 0.42, 20.45), Vector3(2.10, 0.10, 0.96), mat_wood)
				for lx_t: float in [-25.7, -23.9]:
					for lz_t: float in [20.08, 20.82]:
						_add_prop_box(pc, Vector3(lx_t, cy + 0.21, lz_t), Vector3(0.11, 0.42, 0.11), mat_walnut)
				_add_prop_box(pc, Vector3(-25.25, cy + 0.72, 20.45), Vector3(0.76, 0.52, 0.62), mat_walnut, Vector3(0.0, 8.0, 0.0))
				_add_prop_box(pc, Vector3(-25.25, cy + 0.72, 20.45), Vector3(0.80, 0.08, 0.66), mat_iron_cellar, Vector3(0.0, 8.0, 0.0))
				_add_prop_box(pc, Vector3(-24.25, cy + 0.52, 20.45), Vector3(0.54, 0.08, 0.42), mat_gold, Vector3(0.0, -14.0, 0.0))
				_spawn_glb(pc, "SaltVat_N2", "res://assets/models/interiors/int_cellar_vat.glb", Vector3(-21.6, cy, 20.65), -156.0, 0.76, Vector3(1.9, 1.1, 1.1), false, batcher, Vector2(2.15, 1.35), 0.52)

				# South aisle: low wall-hugging crates & casks (NO oversized foreground vat clipping camera bottom edge!)
				_spawn_glb(pc, "CellarCrates_SW", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-37.8, cy, 29.6), 14.0, 0.90, Vector3(1.8, 1.2, 1.4), false, batcher, Vector2(2.20, 1.65), 0.56)
				_spawn_glb(pc, "SaltVat_S1", "res://assets/models/interiors/int_cellar_vat.glb", Vector3(-33.8, cy, 31.2), 168.0, 0.78, Vector3(2.0, 1.1, 1.1), false, batcher, Vector2(2.25, 1.40), 0.54)
				_add_prop_box(pc, Vector3(-28.4, cy + 0.34, 31.45), Vector3(1.15, 0.68, 0.82), mat_walnut, Vector3(0.0, -10.0, 0.0))
				_add_prop_box(pc, Vector3(-28.4, cy + 0.34, 31.45), Vector3(1.19, 0.08, 0.86), mat_iron_cellar, Vector3(0.0, -10.0, 0.0))
				_add_prop_cyl(pc, Vector3(-26.8, cy + 0.40, 31.55), 0.32, 0.30, 0.80, mat_walnut, Vector3.ZERO, 10)
				_add_prop_cyl(pc, Vector3(-26.8, cy + 0.60, 31.55), 0.34, 0.34, 0.06, mat_iron_cellar, Vector3.ZERO, 10)
				# Compact wall-side salt crate & keg at SE corner (replaces camera-blocking SaltVat_S2!)
				_add_prop_box(pc, Vector3(-22.2, cy + 0.32, 31.65), Vector3(1.12, 0.64, 0.76), mat_wood, Vector3(0.0, 12.0, 0.0))
				_add_prop_box(pc, Vector3(-22.2, cy + 0.32, 31.65), Vector3(1.16, 0.07, 0.80), mat_iron_cellar, Vector3(0.0, 12.0, 0.0))
				_add_prop_cyl(pc, Vector3(-20.9, cy + 0.36, 31.45), 0.28, 0.26, 0.72, mat_walnut, Vector3.ZERO, 10)

				# Hero focal objective: Sculpted Cheng Iron-Bound Strongbox (徽州程氏铁箍密箱)
				var chest_pos := Vector3(-23.8, cy, 26.6)
				_add_cheng_iron_strongbox(pc, lights_arr, batcher, chest_pos, mat_walnut, mat_wood, mat_gold, mat_crimson, mat_cellar_dado)
				_queue_contact_shadow(pc, chest_pos, Vector2(2.25, 1.65), 0.62, batcher)

				# Sculpted forged-iron cellar wall torch sconces (restrained atmospheric firelight pools — ZERO orange blowout!)
				var mat_flame_outer := batcher.get_solid_mat(Color(1.0, 0.46, 0.12), 0.28, Color(1.0, 0.42, 0.08), 2.10)
				var mat_flame_core := batcher.get_solid_mat(Color(1.0, 0.88, 0.48), 0.18, Color(1.0, 0.76, 0.30), 2.65)
				# 美术质感轮：北墙火把从 2.08m 降到 1.62m，战斗机位下不再被顶部回合条挡住
				var torch_y: float = 1.62 if ART_POLISH else 2.08
				for sc_info in [
					[Vector3(-35.5, cy + torch_y, 19.28), Vector3(0.0, 0.0, 1.0), Color(1.0, 0.58, 0.24)],
					[Vector3(-27.2, cy + torch_y, 19.28), Vector3(0.0, 0.0, 1.0), Color(1.0, 0.58, 0.24)],
					[Vector3(-21.2, cy + torch_y, 19.28), Vector3(0.0, 0.0, 1.0), Color(1.0, 0.56, 0.22)],
					[Vector3(-32.5, cy + 2.08, 32.72), Vector3(0.0, 0.0, -1.0), Color(1.0, 0.60, 0.26)],
					[Vector3(-22.5, cy + 2.08, 32.72), Vector3(0.0, 0.0, -1.0), Color(1.0, 0.58, 0.24)],
					[Vector3(-16.2, cy + 2.05, 24.16), Vector3(0.0, 0.0, 1.0), Color(1.0, 0.56, 0.22)],
				]:
					_add_cellar_wall_torch(
						pc, lights_arr, sc_info[0] as Vector3, sc_info[1] as Vector3,
						mat_iron_cellar, mat_walnut, mat_flame_outer, mat_flame_core, sc_info[2] as Color
					)
				# 美术质感轮：两只落地铁火盆，让地窖的光有看得见的来源（光照到人物，地窖战人物不再发灰）
				if ART_POLISH:
					var mat_coal := batcher.get_solid_mat(Color(0.16, 0.05, 0.03), 0.92, Color(1.0, 0.30, 0.06), 1.7)
					for bz_pos: Vector3 in [Vector3(-34.4, cy, 22.15), Vector3(-20.85, cy, 28.9)]:
						_add_cellar_brazier(pc, lights_arr, bz_pos, mat_iron_cellar, mat_coal, mat_flame_outer, mat_flame_core)
				# Balanced central + west cellar warm firelight fills (0 extra meshes, floor=-1 gated, eliminates crushed black floor & reveals stone/barrel depth!)
				var cel_mid_lt := OmniLight3D.new()
				cel_mid_lt.name = "CellarCenterWarmFill"
				cel_mid_lt.light_color = Color(1.0, 0.78, 0.48)
				cel_mid_lt.light_energy = 2.65
				cel_mid_lt.omni_range = 14.5
				cel_mid_lt.omni_attenuation = 1.05
				cel_mid_lt.shadow_enabled = false
				cel_mid_lt.visible = false
				cel_mid_lt.position = Vector3(-28.0, cy + 3.15, 25.5)
				pc.add_child(cel_mid_lt)
				lights_arr.append({"light": cel_mid_lt, "base": 2.65, "floor": -1})

				var cel_west_lt := OmniLight3D.new()
				cel_west_lt.name = "CellarWestAlcoveFill"
				cel_west_lt.light_color = Color(0.86, 0.76, 0.62)
				cel_west_lt.light_energy = 1.95
				cel_west_lt.omni_range = 12.0
				cel_west_lt.omni_attenuation = 1.08
				cel_west_lt.shadow_enabled = false
				cel_west_lt.visible = false
				cel_west_lt.position = Vector3(-34.2, cy + 2.85, 25.4)
				pc.add_child(cel_west_lt)
				lights_arr.append({"light": cel_west_lt, "base": 1.95, "floor": -1})

				# M6-3 Underground Salt Cellar Overseer guarding the Cheng strongbox (floor -1, visible only inside cellar!)
				var w_cellar_boss := Vector3(-26.4, cy + 0.04, 25.0)
				_spawn_npc_world(root.get_parent(), unit_script, font_body, {
					"id": "cellar_overseer",
					"name": "疤面洪",
					"title": "盐窖管事",
					"sprite_8dir": "res://assets/sprites/wuxia_8dir/cellar_overseer_sheet.png",
					"scale": 1.06,
					"tint": [1.0, 1.0, 1.0],
					"spawn": [w_cellar_boss.x, w_cellar_boss.y, w_cellar_boss.z],
					"facing_deg": -90.0,
				}, units_out, floor_npcs, -1)

				pois_out.append({"pos": w_cellar_boss + Vector3(-0.8, 0.1, 0.0), "hint": "[E] 与地下盐窖管事「疤面洪」对峙（可诈令或强闯开战）", "dialogue_id": "cellar_overseer_talk", "radius": 3.4})
				pois_out.append({"pos": chest_pos + Vector3(0.0, 0.1, -0.6), "hint": "[E] 查验地下盐窖深处的「徽州程氏铁箍密箱」", "dialogue_id": "cellar_chest_inspect", "radius": 3.4})

		"teahouse":
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 1.8), Vector2(6.8, 5.6), "interior_carpet_indigo")
			_add_prop_box(p1, Vector3(0.0, 0.25, -3.6), Vector3(6.2, 0.50, 3.2), mat_wood, Vector3.ZERO, true)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.50, -3.55), Vector2(5.4, 2.5), "interior_carpet_crimson")
			_spawn_glb(p1, "TeaScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(0.0, 0.50, -4.7), 0.0, 1.0, Vector3(2.4, 2.0, 0.4), false, batcher, Vector2(3.0, 1.0), 0.48)
			_spawn_glb(p1, "TeaDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(0.0, 0.50, -3.2), 0.0, 0.92, Vector3(1.6, 1.0, 0.9), false, batcher, Vector2(2.2, 1.45), 0.52)
			for tp: Vector3 in [Vector3(-4.8, 0.0, 0.6), Vector3(0.0, 0.0, 1.4), Vector3(4.8, 0.0, 0.6), Vector3(-4.8, 0.0, 3.8), Vector3(4.8, 0.0, 3.8)]:
				_spawn_glb(p1, "TeaTable", "res://assets/models/props/wuxia_tea_table.glb", tp, 0.0, 1.05, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.15, 2.15), 0.52)
			for lp: Vector3 in [Vector3(-4.2, 3.3, -1.5), Vector3(4.2, 3.3, -1.5), Vector3(0.0, 3.3, 2.8)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.50, 12.0)
			var w_st: Vector3 = root_xf * Vector3(0.0, plinth_h + 0.54, -2.5)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "storyteller_tea", "name": "说书老先生", "sprite_8dir": "res://assets/sprites/wuxia_8dir/apothecary_chen_sheet.png", "spawn": [w_st.x, w_st.y, w_st.z], "facing_deg": 0.0}, units_out, floor_npcs, 1)
			pois_out.append({"pos": root_xf * Vector3(0.0, plinth_h + 0.1, -1.2), "hint": "[E] 听茶肆说书先生讲十五年前寒鸦谷旧闻", "dialogue_id": "teahouse_rumor_talk", "radius": 3.4})

		"pawnshop":
			_spawn_glb(p1, "PawnCounter", "res://assets/models/interiors/int_tavern_counter.glb", Vector3(0.0, 0.0, -2.6), 0.0, 1.15, Vector3(3.8, 1.3, 1.0), false, batcher, Vector2(4.7, 1.75), 0.58)
			_spawn_glb(p1, "PawnShelfW", "res://assets/models/interiors/int_herb_cabinet.glb", Vector3(-5.0, 0.0, -4.6), 0.0, 1.0, Vector3(3.0, 2.0, 0.8), false, batcher, Vector2(3.5, 1.35), 0.54)
			_spawn_glb(p1, "PawnShelfE", "res://assets/models/interiors/int_herb_cabinet.glb", Vector3(5.0, 0.0, -4.6), 0.0, 1.0, Vector3(3.0, 2.0, 0.8), false, batcher, Vector2(3.5, 1.35), 0.54)
			_spawn_glb(p1, "PawnCrates", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-5.4, 0.0, 2.4), 12.0, 1.05, Vector3(1.8, 1.2, 1.2), false, batcher, Vector2(2.4, 1.75), 0.54)
			for lp: Vector3 in [Vector3(-3.8, 3.3, -1.5), Vector3(3.8, 3.3, -1.5), Vector3(0.0, 3.3, 2.4)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.45, 11.5)
			var w_pw: Vector3 = root_xf * Vector3(0.0, plinth_h + 0.04, -4.0)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "pawn_keeper", "name": "当铺老朝奉", "sprite_8dir": "res://assets/sprites/wuxia_8dir/innkeeper_sun_sheet.png", "spawn": [w_pw.x, w_pw.y, w_pw.z], "facing_deg": 180.0}, units_out, floor_npcs, 1)

		"smithy":
			# === M5.6 Authentic Jiangnan HD-2D Martial Blacksmith Workshop (ZERO blocky placeholder cubes!) ===
			var mat_iron := batcher.get_iron_mat(Color(0.70, 0.74, 0.78), 1.1, 0.78, 0.34)
			var mat_iron_dark := batcher.get_iron_mat(Color(0.28, 0.31, 0.35), 1.1, 0.74, 0.44)
			var mat_steel := batcher.get_iron_mat(Color(0.90, 0.94, 0.98), 0.9, 0.88, 0.22)
			var mat_hearth_stone := batcher.get_world_mat("jiangnan_embankment_stone", 1.5, Color(0.62, 0.61, 0.62), 1.24, 0.018, 0.42, 0.34)
			var mat_soot_stone := batcher.get_world_mat("interior_stone_tile", 1.8, Color(0.64, 0.62, 0.59), 1.18, 0.014, 0.46, 0.30)
			var mat_charcoal := batcher.get_solid_mat(Color(0.08, 0.075, 0.075), 0.94)
			var mat_ember_deep := batcher.get_solid_mat(Color(0.76, 0.16, 0.03), 0.86, Color(0.95, 0.22, 0.03), 1.55)
			var mat_ember_hot := batcher.get_solid_mat(Color(0.98, 0.44, 0.08), 0.82, Color(1.0, 0.48, 0.10), 2.15)
			var mat_hot_blank := batcher.get_solid_mat(Color(0.94, 0.34, 0.07), 0.52, Color(1.0, 0.38, 0.08), 1.65)
			var mat_quench_water := batcher.get_solid_mat(Color(0.13, 0.23, 0.27), 0.06, Color(0.05, 0.10, 0.12), 0.35, 0.24)
			var mat_oak_stump := batcher.get_world_mat("interior_wood_wall", 1.1, Color(0.72, 0.54, 0.36), 1.14, 0.0, 0.44, 0.30)

			# 1. Architectural Timber Columns, Wainscoting, Wall Beams & Floor Zoning (cures bare tiled stone walls!)
			# Soot-darkened flagstone hearth apron under forge/anvil + indigo woven runner under counter/desk zone
			_add_prop_box(p1, Vector3(-3.3, 0.012, -2.2), Vector3(7.4, 0.024, 5.8), mat_soot_stone)
			_add_woven_carpet(p1, batcher, Vector3(3.6, 0.0, 1.3), Vector2(4.2, 5.2), "interior_carpet_indigo")

			# Interior dark-walnut timber pilasters, bluestone plinths, dado wainscoting & header beams on North & East walls
			var north_z := -d * 0.5 + 0.44
			var east_x := w * 0.5 - 0.44
			# Horizontal walnut chair-rail, mid wainscoting & top header tie-beam along North wall
			_add_prop_box(p1, Vector3(0.0, 0.56, north_z + 0.04), Vector3(w - 0.9, 1.02, 0.08), mat_walnut)
			_add_prop_box(p1, Vector3(0.0, 1.10, north_z + 0.08), Vector3(w - 0.85, 0.10, 0.14), mat_wood)
			_add_prop_box(p1, Vector3(0.0, 3.68, north_z + 0.12), Vector3(w - 0.8, 0.26, 0.28), mat_walnut)
			for px_n: float in [-7.25, -2.55, 2.55, 7.25]:
				_add_prop_box(p1, Vector3(px_n, 0.14, north_z + 0.12), Vector3(0.38, 0.28, 0.36), mat_hearth_stone)
				_add_prop_box(p1, Vector3(px_n, 1.98, north_z + 0.12), Vector3(0.26, 3.42, 0.26), mat_walnut)
				_add_prop_box(p1, Vector3(px_n, 3.44, north_z + 0.18), Vector3(0.42, 0.22, 0.38), mat_wood)
			# East wall timber wainscoting, pilasters & header beam
			_add_prop_box(p1, Vector3(east_x - 0.04, 0.56, 0.0), Vector3(0.08, 1.02, d - 0.9), mat_walnut)
			_add_prop_box(p1, Vector3(east_x - 0.08, 1.10, 0.0), Vector3(0.14, 0.10, d - 0.85), mat_wood)
			_add_prop_box(p1, Vector3(east_x - 0.12, 3.68, 0.0), Vector3(0.28, 0.26, d - 0.8), mat_walnut)
			for pz_e: float in [-2.35, 2.35]:
				_add_prop_box(p1, Vector3(east_x - 0.12, 0.14, pz_e), Vector3(0.36, 0.28, 0.38), mat_hearth_stone)
				_add_prop_box(p1, Vector3(east_x - 0.12, 1.98, pz_e), Vector3(0.26, 3.42, 0.26), mat_walnut)
				_add_prop_box(p1, Vector3(east_x - 0.18, 3.44, pz_e), Vector3(0.38, 0.22, 0.42), mat_wood)
			# Gilded calligraphic smithy plaque ("百炼寒锋") on North wall + hanging weapon blueprint scroll on East wall
			_add_wall_plaque(p1, batcher, "百 炼 寒 锋", Vector3(1.1, 3.02, -d * 0.5 + 0.56), 0.0, font_body, 2.8, 0.80)
			var sm_scr := _add_prop_box(p1, Vector3(east_x - 0.14, 2.25, 2.4), Vector3(0.06, 1.48, 0.82), mat_scroll, Vector3.ZERO, false, false, false)
			(groups["wall_E"]["hangings"] as Array).append(sm_scr)

			# Wall-mounted Horizontal Forged-Blade Display Rack on North wall (between forge bellows and weapon rack)
			var rack_x := 0.95
			var rack_z := north_z + 0.14
			_add_prop_box(p1, Vector3(rack_x - 0.72, 1.88, rack_z), Vector3(0.10, 0.92, 0.14), mat_walnut)
			_add_prop_box(p1, Vector3(rack_x + 0.72, 1.88, rack_z), Vector3(0.10, 0.92, 0.14), mat_walnut)
			_add_prop_box(p1, Vector3(rack_x, 1.88, rack_z - 0.03), Vector3(1.62, 0.78, 0.05), mat_wood)
			for bi in range(3):
				var by := 1.60 + float(bi) * 0.28
				# Steel blade + brass crossguard + dark wrapped hilt resting horizontally across pegs
				_add_prop_box(p1, Vector3(rack_x + 0.16, by, rack_z + 0.08), Vector3(1.18 - float(bi) * 0.08, 0.055, 0.025), mat_steel)
				_add_prop_box(p1, Vector3(rack_x - 0.44, by, rack_z + 0.08), Vector3(0.06, 0.16, 0.06), mat_gold)
				_add_prop_box(p1, Vector3(rack_x - 0.62, by, rack_z + 0.08), Vector3(0.32, 0.055, 0.055), mat_walnut)

			# 2. Sculpted Jiangnan Masonry Blast Forge with Recessed Firebox, 3D Glowing Coal Bed, Animated Flames & Sparks!
			var fx := -4.75
			var fz := -3.95
			_queue_contact_shadow(p1, Vector3(fx, 0.0, fz), Vector2(3.8, 2.7), 0.64, batcher)
			# Lower masonry hearth table + protruding stone work-ledge + forged-iron corner straps
			_add_prop_box(p1, Vector3(fx, 0.46, fz), Vector3(2.90, 0.92, 1.95), mat_hearth_stone, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(fx, 0.96, fz + 0.08), Vector3(3.06, 0.12, 2.12), mat_soot_stone)
			_add_prop_box(p1, Vector3(fx, 0.50, fz + 0.99), Vector3(2.96, 0.08, 0.05), mat_iron_dark)
			for fcx: float in [-1.42, 1.42]:
				_add_prop_box(p1, Vector3(fx + fcx, 0.46, fz + 0.97), Vector3(0.10, 0.94, 0.10), mat_iron_dark)
			# Left & right masonry firebox jambs + recessed blackened hearth backwall + stepped arch lintel
			_add_prop_box(p1, Vector3(fx - 1.06, 1.56, fz - 0.06), Vector3(0.72, 1.18, 1.62), mat_hearth_stone)
			_add_prop_box(p1, Vector3(fx + 1.06, 1.56, fz - 0.06), Vector3(0.72, 1.18, 1.62), mat_hearth_stone)
			_add_prop_box(p1, Vector3(fx, 1.56, fz - 0.64), Vector3(1.56, 1.18, 0.48), mat_dark_collar)
			# Arched masonry hood beam & stepped 3-tier tapered chimney rising cleanly to roof line
			_add_prop_box(p1, Vector3(fx, 2.24, fz - 0.04), Vector3(2.94, 0.28, 1.78), mat_soot_stone)
			_add_prop_box(p1, Vector3(fx, 2.26, fz + 0.87), Vector3(2.98, 0.09, 0.06), mat_iron_dark)
			_add_prop_box(p1, Vector3(fx, 2.68, fz - 0.18), Vector3(2.38, 0.62, 1.48), mat_hearth_stone)
			_add_prop_box(p1, Vector3(fx, 3.22, fz - 0.30), Vector3(1.76, 0.54, 1.24), mat_soot_stone)
			_add_prop_box(p1, Vector3(fx, 3.82, fz - 0.38), Vector3(1.26, 0.72, 1.04), mat_hearth_stone)
			_add_prop_box(p1, Vector3(fx, 3.00, fz - 0.18), Vector3(2.44, 0.07, 1.54), mat_iron_dark)
			# Recessed charred-coal bed + 12 irregular 3D tilted coal & molten ember chunks (ZERO flat glowing square!)
			_add_prop_box(p1, Vector3(fx, 1.04, fz + 0.06), Vector3(1.42, 0.10, 1.08), mat_charcoal)
			var coal_specs: Array = [
				[Vector3(-0.42, 1.10, 0.24), Vector3(0.26, 0.14, 0.22), Vector3(12, 24, -8), 0],
				[Vector3(-0.14, 1.15, 0.18), Vector3(0.24, 0.18, 0.22), Vector3(-16, 38, 14), 2],
				[Vector3(0.16, 1.16, 0.12), Vector3(0.26, 0.18, 0.24), Vector3(18, -22, 10), 2],
				[Vector3(0.42, 1.10, 0.22), Vector3(0.24, 0.14, 0.22), Vector3(-10, 44, -14), 0],
				[Vector3(-0.28, 1.13, -0.10), Vector3(0.28, 0.16, 0.24), Vector3(14, -32, 12), 1],
				[Vector3(0.02, 1.20, -0.02), Vector3(0.30, 0.20, 0.26), Vector3(-12, 18, -16), 2],
				[Vector3(0.30, 1.13, -0.14), Vector3(0.26, 0.16, 0.22), Vector3(22, 30, -10), 1],
				[Vector3(-0.08, 1.12, 0.34), Vector3(0.22, 0.12, 0.20), Vector3(8, -15, 18), 1],
				[Vector3(0.22, 1.11, 0.32), Vector3(0.22, 0.12, 0.20), Vector3(-14, 28, -12), 0],
				[Vector3(-0.46, 1.09, -0.20), Vector3(0.26, 0.14, 0.24), Vector3(16, 12, 8), 0],
			]
			for cs: Array in coal_specs:
				var cmat_u: Material = mat_charcoal if int(cs[3]) == 0 else (mat_ember_deep if int(cs[3]) == 1 else mat_ember_hot)
				_add_prop_box(p1, Vector3(fx, 0.0, fz) + (cs[0] as Vector3), cs[1] as Vector3, cmat_u, cs[2] as Vector3)
			# Real animated flame tongues inside the recessed forge firebox (reuses wuxia_ink_flame.gdshader!)
			if ResourceLoader.exists("res://shaders/wuxia_ink_flame.gdshader"):
				var f_sh := load("res://shaders/wuxia_ink_flame.gdshader") as Shader
				for fqi in range(3):
					var fmat_s := ShaderMaterial.new()
					fmat_s.shader = f_sh
					fmat_s.render_priority = 2
					fmat_s.set_shader_parameter("phase_seed", 1.2 + float(fqi) * 2.15)
					fmat_s.set_shader_parameter("speed", 4.6 + float(fqi) * 0.4)
					fmat_s.set_shader_parameter("width_scale", 0.96)
					fmat_s.set_shader_parameter("skew_bias", (float(fqi) - 1.0) * 0.14)
					fmat_s.set_shader_parameter("heat_boost", 1.15)
					var fmi := MeshInstance3D.new()
					var fqm := QuadMesh.new()
					fqm.size = Vector2(0.56, 0.66)
					fmi.mesh = fqm
					fmi.material_override = fmat_s
					fmi.position = Vector3(fx + (float(fqi) - 1.0) * 0.22, 1.46, fz + 0.06)
					fmi.rotation_degrees = Vector3(0.0, -28.0 + float(fqi) * 46.0, 0.0)
					fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					fmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
					p1.add_child(fmi)
			# Soft rising glowing forge embers drifting into the chimney hood
			var f_gp := GPUParticles3D.new()
			f_gp.name = "ForgeEmbers"
			f_gp.amount = 16
			f_gp.lifetime = 1.35
			f_gp.preprocess = 0.5
			f_gp.position = Vector3(fx, 1.28, fz + 0.08)
			var fpmat := ParticleProcessMaterial.new()
			fpmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			fpmat.emission_box_extents = Vector3(0.45, 0.08, 0.34)
			fpmat.direction = Vector3(0.06, 1.0, 0.04)
			fpmat.spread = 22.0
			fpmat.initial_velocity_min = 0.55
			fpmat.initial_velocity_max = 1.25
			fpmat.gravity = Vector3(0.0, 0.18, 0.0)
			fpmat.scale_min = 0.45
			fpmat.scale_max = 0.90
			var fg_ramp := GradientTexture1D.new()
			var fg_g := Gradient.new()
			fg_g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
			fg_g.colors = PackedColorArray([Color(1.0, 0.78, 0.30, 0.92), Color(0.98, 0.38, 0.06, 0.75), Color(0.65, 0.10, 0.02, 0.0)])
			fg_ramp.gradient = fg_g
			fpmat.color_ramp = fg_ramp
			f_gp.process_material = fpmat
			var f_rad := GradientTexture2D.new()
			f_rad.width = 32; f_rad.height = 32; f_rad.fill = GradientTexture2D.FILL_RADIAL
			f_rad.fill_from = Vector2(0.5, 0.5); f_rad.fill_to = Vector2(0.5, 0.04)
			var f_rg := Gradient.new()
			f_rg.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			f_rg.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
			f_rad.gradient = f_rg
			var f_eq := QuadMesh.new(); f_eq.size = Vector2(0.075, 0.075)
			var f_emat := StandardMaterial3D.new()
			f_emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			f_emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			f_emat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			f_emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			f_emat.vertex_color_use_as_albedo = true
			f_emat.albedo_texture = f_rad
			f_eq.material = f_emat
			f_gp.draw_pass_1 = f_eq
			f_gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f_gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			p1.add_child(f_gp)
			# Dedicated warm forge hearth OmniLight illuminating coals, anvil & smith!
			var forge_lt := OmniLight3D.new()
			forge_lt.name = "ForgeHearthLight"
			forge_lt.position = Vector3(fx + 0.15, 1.58, fz + 0.55)
			forge_lt.light_color = Color(1.0, 0.46, 0.14)
			forge_lt.light_energy = 2.25
			forge_lt.omni_range = 8.8
			forge_lt.omni_attenuation = 1.65
			forge_lt.shadow_enabled = false
			p1.add_child(forge_lt)
			lights_arr.append({"light": forge_lt, "base_energy": 2.25, "floor": 1})

			# Slatted wooden coal bunker next to forge (West side)
			_add_prop_box(p1, Vector3(-6.75, 0.34, -3.75), Vector3(0.88, 0.68, 1.25), mat_walnut, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-6.75, 0.68, -3.75), Vector3(0.76, 0.14, 1.12), mat_charcoal)
			_add_prop_box(p1, Vector3(-6.68, 0.76, -3.65), Vector3(0.32, 0.16, 0.36), mat_charcoal, Vector3(12, 22, -8))

			# 3. Traditional Chinese Pull-Piston Box Bellows (木风箱: framed legs, warm cedar chest, crisp brushed-steel pull-rod T-handle & blast tuyere!)
			var bx := -2.05
			var bz := -4.10
			_queue_contact_shadow(p1, Vector3(bx, 0.0, bz), Vector2(1.9, 1.35), 0.54, batcher)
			for blx: float in [-0.56, 0.56]:
				for blz: float in [-0.34, 0.34]:
					_add_prop_box(p1, Vector3(bx + blx, 0.14, bz + blz), Vector3(0.11, 0.28, 0.11), mat_walnut)
			_add_prop_box(p1, Vector3(bx, 0.56, bz), Vector3(1.28, 0.64, 0.78), mat_oak_stump, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(bx, 0.91, bz), Vector3(1.38, 0.08, 0.88), mat_walnut)
			_add_prop_box(p1, Vector3(bx, 0.26, bz), Vector3(1.36, 0.07, 0.84), mat_walnut)
			_add_prop_box(p1, Vector3(bx - 0.62, 0.56, bz), Vector3(0.06, 0.66, 0.82), mat_iron_dark)
			_add_prop_box(p1, Vector3(bx + 0.62, 0.56, bz), Vector3(0.06, 0.66, 0.82), mat_iron_dark)
			# Brushed-steel pull-rod + prominent walnut T-handle protruding East & forged blast pipe feeding into forge firebox West!
			_add_prop_cyl(p1, Vector3(bx + 1.00, 0.58, bz), 0.032, 0.032, 0.76, mat_steel, Vector3(0.0, 0.0, 90.0), 8)
			_add_prop_cyl(p1, Vector3(bx + 1.38, 0.58, bz), 0.044, 0.044, 0.50, mat_walnut, Vector3(90.0, 0.0, 0.0), 8)
			_add_prop_cyl(p1, Vector3(bx - 1.02, 0.54, bz + 0.08), 0.085, 0.11, 0.86, mat_iron, Vector3(0.0, 0.0, 90.0), 10)

			# 4. Authentic Forged-Iron Horned Anvil on Iron-Banded Cylindrical Oak Tree-Stump + Hammer & Glowing Blade Blank!
			var ax := -1.65
			var az := -1.05
			_queue_contact_shadow(p1, Vector3(ax, 0.0, az), Vector2(1.45, 1.45), 0.60, batcher)
			_add_prop_cyl(p1, Vector3(ax, 0.31, az), 0.37, 0.41, 0.62, mat_oak_stump, Vector3.ZERO, 12, true)
			_add_prop_cyl(p1, Vector3(ax, 0.18, az), 0.405, 0.415, 0.055, mat_iron_dark, Vector3.ZERO, 12)
			_add_prop_cyl(p1, Vector3(ax, 0.50, az), 0.382, 0.388, 0.055, mat_iron_dark, Vector3.ZERO, 12)
			# Sculpted 4-tier forged-iron horned anvil: stepped base, narrow waist, broad deck, tapered conical horn & heel!
			_add_prop_box(p1, Vector3(ax, 0.66, az), Vector3(0.68, 0.10, 0.42), mat_iron_dark)
			_add_prop_box(p1, Vector3(ax, 0.78, az), Vector3(0.42, 0.18, 0.28), mat_iron_dark)
			_add_prop_box(p1, Vector3(ax - 0.04, 0.94, az), Vector3(0.84, 0.17, 0.35), mat_iron)
			_add_prop_box(p1, Vector3(ax - 0.50, 0.95, az), Vector3(0.20, 0.12, 0.26), mat_iron)
			_add_prop_cyl(p1, Vector3(ax + 0.56, 0.95, az), 0.024, 0.125, 0.46, mat_iron, Vector3(0.0, 0.0, -90.0), 10)
			# Forging hammer & red-hot half-forged sword blank resting atop the anvil deck
			_add_prop_box(p1, Vector3(ax - 0.16, 1.045, az + 0.02), Vector3(0.44, 0.028, 0.065), mat_hot_blank, Vector3(0.0, 14.0, 0.0))
			_add_prop_cyl(p1, Vector3(ax + 0.18, 1.055, az - 0.04), 0.020, 0.024, 0.38, mat_walnut, Vector3(0.0, -34.0, 90.0), 8)
			_add_prop_box(p1, Vector3(ax + 0.04, 1.075, az - 0.10), Vector3(0.14, 0.085, 0.085), mat_steel, Vector3(0.0, -34.0, 0.0))

			# 5. Stave-Built Iron-Banded Wooden Quenching Barrel with Deep Recessed Dark Water & Subtle Steam (ZERO flat cyan cube!)
			var qx := -3.45
			var qz := -0.90
			_queue_contact_shadow(p1, Vector3(qx, 0.0, qz), Vector2(1.42, 1.42), 0.58, batcher)
			_add_prop_cyl(p1, Vector3(qx, 0.39, qz), 0.47, 0.41, 0.78, mat_oak_stump, Vector3.ZERO, 14, true)
			_add_prop_cyl(p1, Vector3(qx, 0.66, qz), 0.476, 0.468, 0.055, mat_iron_dark, Vector3.ZERO, 14)
			_add_prop_cyl(p1, Vector3(qx, 0.22, qz), 0.438, 0.428, 0.055, mat_iron_dark, Vector3.ZERO, 14)
			# Dark recessed rim collar + deep slate-indigo water surface sunk inside barrel rim
			_add_prop_cyl(p1, Vector3(qx, 0.79, qz), 0.472, 0.468, 0.035, mat_walnut, Vector3.ZERO, 14)
			_add_prop_cyl(p1, Vector3(qx, 0.76, qz), 0.405, 0.405, 0.04, mat_quench_water, Vector3.ZERO, 14)
			# Forged iron quenching tongs resting diagonally across barrel rim
			_add_prop_box(p1, Vector3(qx + 0.08, 0.825, qz + 0.02), Vector3(0.76, 0.026, 0.038), mat_iron_dark, Vector3(0.0, 28.0, 0.0))
			_add_prop_box(p1, Vector3(qx + 0.08, 0.825, qz - 0.02), Vector3(0.76, 0.026, 0.038), mat_iron_dark, Vector3(0.0, 21.0, 0.0))

			# Stacked dark pig-iron ingots on low timber pallet beside hearth
			_add_prop_box(p1, Vector3(-5.15, 0.06, 0.35), Vector3(1.15, 0.12, 0.78), mat_walnut)
			for ii in range(3):
				_add_prop_box(p1, Vector3(-5.42 + float(ii) * 0.27, 0.18, 0.35), Vector3(0.22, 0.12, 0.56), mat_iron_dark)
			for ii2 in range(2):
				_add_prop_box(p1, Vector3(-5.28 + float(ii2) * 0.27, 0.30, 0.35), Vector3(0.22, 0.12, 0.54), mat_iron)
			_add_prop_box(p1, Vector3(-5.15, 0.42, 0.35), Vector3(0.22, 0.12, 0.52), mat_steel)

			# 6. Grounded Workshop Furniture, Tool Bench & Wall-Bracketed Lanterns (ZERO floating lanterns or grain sacks!)
			_spawn_glb(p1, "SmithRack1", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(4.9, 0.0, -4.1), 0.0, 1.08, Vector3(3.0, 1.8, 0.9), false, batcher, Vector2(3.4, 1.4), 0.54)
			_spawn_glb(p1, "SmithRack2", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(6.35, 0.0, -0.3), -90.0, 1.02, Vector3(0.9, 1.8, 2.8), false, batcher, Vector2(1.4, 3.2), 0.54)
			_spawn_glb(p1, "SmithDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(4.5, 0.0, 2.3), -25.0, 1.0, Vector3(1.8, 1.0, 1.0), false, batcher, Vector2(2.4, 1.55), 0.54)
			_spawn_glb(p1, "SmithOilJar", "res://assets/models/props/wuxia_wine_jar.glb", Vector3(2.8, 0.0, -4.2), 18.0, 1.02, Vector3(0.75, 0.95, 0.75), false, batcher, Vector2(1.2, 1.2), 0.52)
			# Handcrafted Blacksmith Tool Bench + Steel Forging Tools & Iron Blank Stack in SW workshop corner (replaces generic grain crates!)
			var tbx := -5.45
			var tbz := 2.75
			_queue_contact_shadow(p1, Vector3(tbx, 0.0, tbz), Vector2(2.6, 1.45), 0.56, batcher)
			for tlx: float in [-0.95, 0.95]:
				for tlz: float in [-0.38, 0.38]:
					_add_prop_box(p1, Vector3(tbx + tlx, 0.38, tbz + tlz), Vector3(0.12, 0.76, 0.12), mat_walnut)
			_add_prop_box(p1, Vector3(tbx, 0.78, tbz), Vector3(2.25, 0.10, 0.96), mat_oak_stump, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(tbx, 0.24, tbz), Vector3(2.05, 0.07, 0.80), mat_walnut)
			# Finished broadsword, steel ingot bars & forging mallet laid neatly atop bench
			_add_prop_box(p1, Vector3(tbx - 0.35, 0.86, tbz - 0.10), Vector3(0.95, 0.03, 0.09), mat_steel, Vector3(0.0, 8.0, 0.0))
			_add_prop_box(p1, Vector3(tbx - 0.86, 0.86, tbz - 0.03), Vector3(0.06, 0.08, 0.16), mat_gold, Vector3(0.0, 8.0, 0.0))
			_add_prop_box(p1, Vector3(tbx + 0.52, 0.88, tbz + 0.14), Vector3(0.32, 0.10, 0.16), mat_iron)
			_add_prop_box(p1, Vector3(tbx + 0.52, 0.98, tbz + 0.14), Vector3(0.28, 0.09, 0.14), mat_steel)
			_add_prop_cyl(p1, Vector3(tbx + 0.05, 0.86, tbz + 0.22), 0.022, 0.024, 0.42, mat_walnut, Vector3(0.0, 35.0, 90.0), 8)
			_add_prop_box(p1, Vector3(tbx - 0.12, 0.88, tbz + 0.32), Vector3(0.14, 0.09, 0.09), mat_iron_dark, Vector3(0.0, 35.0, 0.0))
			# Wall-mounted timber bracket arms holding all 3 workshop lanterns (ZERO mid-air floating lanterns!)
			for wb: Array in [
				[Vector3(-3.3, 3.22, north_z + 0.44), Vector3(0.12, 0.12, 0.86), Vector3(-3.3, 3.16, north_z + 0.78)],
				[Vector3(3.6, 3.22, north_z + 0.44), Vector3(0.12, 0.12, 0.86), Vector3(3.6, 3.16, north_z + 0.78)],
				[Vector3(east_x - 0.44, 3.22, 1.35), Vector3(0.86, 0.12, 0.12), Vector3(east_x - 0.78, 3.16, 1.35)],
			]:
				_add_prop_box(p1, wb[0] as Vector3, wb[1] as Vector3, mat_walnut)
				_add_indoor_lantern(p1, lights_arr, wb[2] as Vector3, 1, 1.55, 13.0, Color(1.0, 0.62, 0.28))
			var w_sm: Vector3 = root_xf * Vector3(-1.0, plinth_h + 0.04, 0.6)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "blacksmith_zhao", "name": "赵铁匠", "sprite_8dir": "res://assets/sprites/wuxia_8dir/artisan_smith_sheet.png", "spawn": [w_sm.x, w_sm.y, w_sm.z], "facing_deg": 0.0}, units_out, floor_npcs, 1)
			pois_out.append({"pos": w_sm, "hint": "[E] 向赵铁匠打听寒鸦铁印铸造来历", "dialogue_id": "smithy_iron_talk", "radius": 3.4})

		"escort_old":
			_spawn_glb(p1, "EscortDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(0.0, 0.0, -3.4), 0.0, 1.08, Vector3(2.0, 1.0, 1.1), false, batcher, Vector2(2.6, 1.65), 0.54)
			_spawn_glb(p1, "EscortScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(0.0, 0.0, -5.0), 0.0, 1.06, Vector3(2.6, 2.0, 0.4), false, batcher, Vector2(3.2, 1.05), 0.50)
			_spawn_glb(p1, "EscortRack", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(-6.2, 0.0, -2.2), 90.0, 1.06, Vector3(0.9, 1.8, 3.0), false, batcher, Vector2(3.4, 1.4), 0.54)
			_spawn_glb(p1, "EscortCargo", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(5.6, 0.0, 2.2), -25.0, 1.18, Vector3(2.2, 1.2, 1.4), false, batcher, Vector2(2.7, 1.95), 0.56)
			_spawn_glb(p1, "EscortTable", "res://assets/models/interiors/int_banquet_table.glb", Vector3(-4.2, 0.0, 2.8), 0.0, 1.0, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.25, 2.25), 0.52)
			for lp: Vector3 in [Vector3(-4.8, 3.3, -2.0), Vector3(4.8, 3.3, -2.0), Vector3(0.0, 3.3, 2.8)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.40, 12.0)

		"salt_warehouse":
			# Varied authentic cargo warehouse: grouped salt vats, stacked cargo pallets, ledger counter, scale & wine jars!
			for vp: Vector3 in [Vector3(-4.6, 0.0, -7.2), Vector3(-2.6, 0.0, -7.4), Vector3(4.4, 0.0, -7.0), Vector3(4.6, 0.0, -4.6)]:
				_spawn_glb(p1, "WarehouseVat", "res://assets/models/interiors/int_cellar_vat.glb", vp, 22.0, 1.12, Vector3(1.2, 1.3, 1.2), false, batcher, Vector2(1.75, 1.75), 0.56)
			_spawn_glb(p1, "WarehouseCrates1", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-4.2, 0.0, -2.6), 12.0, 1.24, Vector3(2.2, 1.2, 1.5), false, batcher, Vector2(2.8, 2.05), 0.58)
			_spawn_glb(p1, "WarehouseCrates2", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(3.8, 0.0, 1.6), -18.0, 1.16, Vector3(2.0, 1.2, 1.4), false, batcher, Vector2(2.6, 1.9), 0.56)
			_spawn_glb(p1, "WarehouseCrates3", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-4.4, 0.0, 4.4), 5.0, 1.12, Vector3(2.0, 1.2, 1.4), false, batcher, Vector2(2.5, 1.85), 0.56)
			_spawn_glb(p1, "WarehouseCounter", "res://assets/models/interiors/int_apothecary_counter.glb", Vector3(0.4, 0.0, -4.2), 0.0, 1.08, Vector3(3.2, 1.1, 0.95), false, batcher, Vector2(4.0, 1.6), 0.56)
			_spawn_glb(p1, "WarehouseDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(3.6, 0.0, 6.8), -90.0, 1.04, Vector3(1.8, 1.0, 1.0), false, batcher, Vector2(2.45, 1.6), 0.54)
			for jp: Vector3 in [Vector3(-1.4, 0.0, -6.4), Vector3(1.8, 0.0, -6.6), Vector3(-3.8, 0.0, 1.2)]:
				_spawn_glb(p1, "WarehouseJar", "res://assets/models/props/wuxia_wine_jar.glb", jp, 0.0, 1.08, Vector3(0.8, 1.0, 0.8), false, batcher, Vector2(1.28, 1.28), 0.54)
			for lp: Vector3 in [Vector3(-3.6, 3.6, -5.2), Vector3(3.6, 3.6, -5.2), Vector3(3.6, 3.6, 4.2)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.55, 13.5)
			var w_whg: Vector3 = root_xf * Vector3(-1.6, plinth_h + 0.04, 3.6)
			_spawn_npc_world(root.get_parent(), unit_script, font_body, {"id": "warehouse_guard", "name": "盐栈看守", "sprite_8dir": "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png", "spawn": [w_whg.x, w_whg.y, w_whg.z], "facing_deg": -90.0}, units_out, floor_npcs, 1)

		"silk_shop":
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.8), Vector2(4.4, 6.0), "interior_carpet_crimson")
			_add_woven_carpet(p1, batcher, Vector3(4.4, 0.0, 2.2), Vector2(3.0, 3.2), "interior_carpet_indigo")
			_spawn_glb(p1, "SilkCounter", "res://assets/models/interiors/int_apothecary_counter.glb", Vector3(0.0, 0.0, -2.4), 0.0, 1.12, Vector3(3.4, 1.1, 0.95), false, batcher, Vector2(4.2, 1.65), 0.56)
			_spawn_glb(p1, "SilkRackW", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(-5.2, 0.0, -3.5), 0.0, 1.08, Vector3(2.4, 1.6, 0.9), false, batcher, Vector2(3.0, 1.4), 0.52)
			_spawn_glb(p1, "SilkRackE", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(5.2, 0.0, -3.5), 0.0, 1.08, Vector3(2.4, 1.6, 0.9), false, batcher, Vector2(3.0, 1.4), 0.52)
			_spawn_glb(p1, "SilkTable", "res://assets/models/props/wuxia_tea_table.glb", Vector3(3.8, 0.0, 2.4), 0.0, 1.05, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.15, 2.15), 0.52)
			for lp: Vector3 in [Vector3(-4.0, 3.3, -1.6), Vector3(4.0, 3.3, -1.6), Vector3(0.0, 3.3, 2.4)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.50, 11.5)

		"manor_hall":
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.2), Vector2(6.2, 7.4), "interior_carpet_crimson")
			_add_woven_carpet(p1, batcher, Vector3(-5.8, 0.0, -2.6), Vector2(3.8, 4.6), "interior_carpet_indigo")
			_add_wall_plaque(p1, batcher, "徽 商 聚 德", Vector3(0.0, 3.4, -d * 0.5 + 0.56), 0.0, font_body, 3.4, 0.96)
			_spawn_glb(p1, "ManorScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(0.0, 0.0, -4.6), 0.0, 1.14, Vector3(2.8, 2.2, 0.45), false, batcher, Vector2(3.4, 1.1), 0.52)
			_spawn_glb(p1, "ManorDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(0.0, 0.0, -2.2), 0.0, 1.12, Vector3(2.0, 1.0, 1.1), false, batcher, Vector2(2.7, 1.7), 0.56)
			_spawn_glb(p1, "ManorBed", "res://assets/models/interiors/int_canopy_bed.glb", Vector3(-6.2, 0.0, -3.4), 90.0, 1.05, Vector3(1.8, 1.6, 2.3), false, batcher, Vector2(3.0, 2.3), 0.58)
			_spawn_glb(p1, "ManorTable", "res://assets/models/interiors/int_banquet_table.glb", Vector3(5.6, 0.0, 2.2), 0.0, 1.05, Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.35, 2.35), 0.54)
			for lp: Vector3 in [Vector3(-5.2, 3.5, -2.0), Vector3(5.2, 3.5, -2.0), Vector3(-5.2, 3.5, 2.8), Vector3(5.2, 3.5, 2.8)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.55, 13.0)

		"river_shrine":
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, -0.2), Vector2(3.4, 6.8), "interior_carpet_crimson")
			_add_wall_plaque(p1, batcher, "泽 佑 青 溪", Vector3(0.0, 3.4, -d * 0.5 + 0.56), 0.0, font_body, 3.4, 0.95)
			_add_prop_box(p1, Vector3(0.0, 0.55, -5.0), Vector3(4.6, 1.1, 1.5), mat_crimson, Vector3.ZERO, true)
			_queue_contact_shadow(p1, Vector3(0.0, 0.0, -5.0), Vector2(5.4, 2.2), 0.58, batcher)
			_add_prop_box(p1, Vector3(0.0, 1.65, -5.2), Vector3(1.2, 1.8, 0.9), mat_gold, Vector3.ZERO, false)
			var mat_bronze := batcher.get_iron_mat(Color(0.56, 0.46, 0.30), 1.0)
			_add_prop_box(p1, Vector3(0.0, 0.55, -1.8), Vector3(1.3, 1.1, 1.3), mat_bronze, Vector3.ZERO, true)
			_queue_contact_shadow(p1, Vector3(0.0, 0.0, -1.8), Vector2(1.9, 1.9), 0.56, batcher)
			for lp: Vector3 in [Vector3(-3.6, 3.4, -3.5), Vector3(3.6, 3.4, -3.5), Vector3(0.0, 3.4, 2.8)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.60, 12.5, Color(1.0, 0.72, 0.36))
			pois_out.append({"pos": root_xf * Vector3(0.0, plinth_h + 0.1, 0.2), "hint": "[E] 查探青溪河神古祠香案残碑", "dialogue_id": "shrine_stele_talk", "radius": 3.4})

		"watermill":
			# Rotating giant timber waterwheel on north/canal side (8 paddles merged into 1 rotating ArrayMesh!)
			var wheel := Node3D.new()
			wheel.name = "MillWaterWheel"
			wheel.position = Vector3(-w * 0.5 - 0.85, 1.85, 0.0)
			root.add_child(wheel)
			var st_w := SurfaceTool.new()
			st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
			for sp_i in range(8):
				var ang: float = float(sp_i) * 22.5
				var pxf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(ang), 0.0, 0.0)), Vector3.ZERO)
				_append_box_to_st(st_w, pxf, Vector3(0.55, 0.22, 4.2), Color.WHITE, false)
			st_w.generate_tangents()
			var wmi := MeshInstance3D.new()
			wmi.name = "WheelPaddles"
			wmi.mesh = st_w.commit()
			wmi.material_override = mat_wood
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wheel.add_child(wmi)
			wheels_out.append(wheel)

			_add_prop_box(p1, Vector3(-2.0, 0.55, -2.5), Vector3(2.2, 1.1, 2.2), mat_stone, Vector3.ZERO, true)
			_queue_contact_shadow(p1, Vector3(-2.0, 0.0, -2.5), Vector2(2.9, 2.9), 0.58, batcher)
			_spawn_glb(p1, "MillCrates1", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(3.2, 0.0, -4.5), 15.0, 1.15, Vector3(2.0, 1.2, 1.4), false, batcher, Vector2(2.6, 1.9), 0.56)
			_spawn_glb(p1, "MillCrates2", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(3.2, 0.0, 3.5), -15.0, 1.15, Vector3(2.0, 1.2, 1.4), false, batcher, Vector2(2.6, 1.9), 0.56)
			for lp: Vector3 in [Vector3(-2.4, 3.3, -2.5), Vector3(2.6, 3.3, 2.0)]:
				_add_indoor_lantern(p1, lights_arr, lp, 1, 1.50, 12.0)

		"flower_boat":
			# === 「听月花魁大画舫」1F 歌舞厅 + 2F 绣阁暗室 (Blender PBR GLB MultiMesh Furniture + Zero Glowing Yellow Blocks!) ===
			var _woff_fb := world_offset
			var mat_silk_drape := batcher.get_solid_mat(Color(0.62, 0.16, 0.15), 0.62)
			var mat_bronze_trim := batcher.get_solid_mat(Color(0.54, 0.42, 0.24), 0.44, Color.BLACK, 0.0, 0.38)
			var mat_jade := batcher.get_solid_mat(Color(0.32, 0.60, 0.52), 0.32, Color.BLACK, 0.0, 0.16)
			# 1F Silk-and-Bamboo Grand Salon (central aisle cleared for liu_ruyan(0,4.2), combat 4v4 & wine jars!)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.2), Vector2(5.6, 11.2), "interior_carpet_crimson")
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 8.8), Vector2(7.4, 3.6), "interior_carpet_indigo")
			_add_wall_plaque(p1, batcher, "听 月 吟 霜", Vector3(0.0, 3.10, -d * 0.5 + 0.54), 0.0, font_body, 3.4, 0.92)

			# South Raised Silk-and-Bamboo Performance Stage (warm walnut carved railings — ZERO bright yellow bars!)
			_add_prop_box(p1, Vector3(0.0, 0.18, 9.6), Vector3(8.4, 0.36, 4.2), mat_walnut, Vector3.ZERO, true)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.36, 9.6), Vector2(7.6, 3.4), "interior_carpet_crimson")
			_add_carved_railing(p1, Vector3(-4.1, 0.36, 7.6), Vector3(-1.9, 0.36, 7.6), 0.68, mat_crimson, mat_walnut)
			_add_carved_railing(p1, Vector3(1.9, 0.36, 7.6), Vector3(4.1, 0.36, 7.6), 0.68, mat_crimson, mat_walnut)
			# Guqin performance table + authentic Blender PBR Ink Folding Screen atop stage!
			_spawn_glb_mm(p1, "Boat1FStageScreen", "res://assets/models/interiors/int_ink_screen.glb", [
				{"pos": Vector3(0.0, 0.36, 10.95), "rot_y": 180.0, "scl": 1.12},
			], Vector3(2.8, 2.0, 0.45), false, batcher, Vector2(3.2, 1.0), 0.48)
			_add_prop_box(p1, Vector3(0.0, 0.76, 9.3), Vector3(2.10, 0.10, 0.72), mat_walnut, Vector3.ZERO, true)
			for qlx: float in [-0.88, 0.88]:
				_add_prop_box(p1, Vector3(qlx, 0.54, 9.3), Vector3(0.12, 0.38, 0.64), mat_walnut)
			_add_prop_box(p1, Vector3(0.0, 0.86, 9.3), Vector3(1.26, 0.08, 0.24), mat_crimson)

			# Flanking lakeside carved Banquet Tables (Blender PBR GLB via 0-mesh MultiMesh!) + Decorative Wine Jars!
			_spawn_glb_mm(p1, "Boat1FBanquetTables", "res://assets/models/interiors/int_banquet_table.glb", [
				{"pos": Vector3(-4.8, 0.0, 5.8), "rot_y": 12.0, "scl": 0.92},
				{"pos": Vector3(4.8, 0.0, 5.8), "rot_y": -14.0, "scl": 0.92},
				{"pos": Vector3(-4.8, 0.0, -4.4), "rot_y": 8.0, "scl": 0.92},
				{"pos": Vector3(4.8, 0.0, -5.6), "rot_y": -10.0, "scl": 0.92},
				{"pos": Vector3(4.5, 0.0, -9.8), "rot_y": 22.0, "scl": 0.92},
			], Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.2, 2.2), 0.50)
			_spawn_glb_mm(p1, "Boat1FDecorJars", "res://assets/models/props/wuxia_wine_jar.glb", [
				{"pos": Vector3(-4.6, 0.0, 7.2), "rot_y": 15.0, "scl": 0.92},
				{"pos": Vector3(4.7, 0.0, 7.4), "rot_y": -25.0, "scl": 0.92},
				{"pos": Vector3(5.0, 0.0, -11.2), "rot_y": 40.0, "scl": 0.95},
			], Vector3.ZERO, false, batcher, Vector2(1.0, 1.0), 0.46)

			# Carved interior crimson pillars with dark-walnut bracket capitals (ZERO blank white scroll boxes!)
			for dr_z: float in [-8.2, -3.2, 3.2, 8.2]:
				for dr_x: float in [-w * 0.5 + 0.62, w * 0.5 - 0.62]:
					_add_prop_box(p1, Vector3(dr_x, 0.14, dr_z), Vector3(0.36, 0.28, 0.36), mat_stone)
					_add_prop_box(p1, Vector3(dr_x, 1.76, dr_z), Vector3(0.24, 3.05, 0.24), mat_crimson)
					_add_prop_box(p1, Vector3(dr_x, 3.30, dr_z), Vector3(0.38, 0.16, 0.38), mat_walnut)
					_add_prop_box(p1, Vector3(dr_x, 3.16, dr_z), Vector3(0.30, 0.08, 0.30), mat_bronze_trim)

			# Walkable Grand Carved Staircase in NW bay with stepped tread nosings, side stringers & warm walnut rails (M6 Inn standard!)
			var fb_rise: float = 3.60
			_build_walkable_stair_ramp(p1, Vector3(-4.4, 0.0, -5.5), Vector3(-4.4, fb_rise, -11.2), 2.0, 12, mat_wood)
			var fb_st_pitch: float = rad_to_deg(atan2(fb_rise, 5.7))
			var fb_st_len: float = sqrt(5.7 * 5.7 + fb_rise * fb_rise)
			for sxf: float in [-5.4, -3.4]:
				_add_prop_box(p1, Vector3(sxf, fb_rise * 0.5 - 0.08, -8.35), Vector3(0.14, 0.32, fb_st_len + 0.20), mat_walnut, Vector3(fb_st_pitch, 0.0, 0.0))
			for fsi in range(12):
				var fst: float = (float(fsi) + 1.0) / 12.0
				_add_prop_box(p1, Vector3(-4.4, fb_rise * fst - 0.02, lerpf(-5.5, -11.2, (float(fsi) + 0.18) / 12.0)), Vector3(2.06, 0.055, 0.11), mat_walnut)
			_add_prop_box(p1, Vector3(-4.4, 0.72, -9.85), Vector3(1.94, 1.44, 2.45), mat_walnut)
			_add_carved_railing(p1, Vector3(-5.4, 0.0, -5.5), Vector3(-5.4, fb_rise, -11.2), 0.90, mat_crimson, mat_walnut)
			_add_carved_railing(p1, Vector3(-3.4, 0.0, -5.5), Vector3(-3.4, fb_rise, -11.2), 0.90, mat_crimson, mat_walnut)

			# 4 Grounded 1F Standing Palace Lanterns + Dual Warm Salon Fills (ensures dusk combat Boss Li Qi stays crisp & well-lit!)
			for fl1_sp in [
				[Vector3(-5.4, 0.0, 9.2), Vector3(0.8, 0.0, -0.5)],
				[Vector3(5.4, 0.0, 9.2), Vector3(-0.8, 0.0, -0.5)],
				[Vector3(-5.4, 0.0, -10.8), Vector3(0.8, 0.0, 0.5)],
				[Vector3(5.4, 0.0, -10.8), Vector3(-0.8, 0.0, 0.5)],
			]:
				_add_standing_palace_lantern(p1, lights_arr, batcher, fl1_sp[0] as Vector3, fl1_sp[1] as Vector3, 1, 2.45, 17.5, Color(1.0, 0.70, 0.38))
			for fill_p1: Array in [
				["FlowerBoat1FWarmFill", Vector3(0.0, 3.05, 1.8), 1.95],
				["FlowerBoat1FNorthWarmFill", Vector3(0.4, 3.05, -4.0), 2.15],
			]:
				var fb1_fill := OmniLight3D.new()
				fb1_fill.name = str(fill_p1[0])
				fb1_fill.light_color = Color(1.0, 0.78, 0.50)
				fb1_fill.light_energy = float(fill_p1[2])
				fb1_fill.omni_range = 17.5
				fb1_fill.omni_attenuation = 1.12
				fb1_fill.shadow_enabled = false
				fb1_fill.visible = false
				fb1_fill.position = fill_p1[1] as Vector3
				p1.add_child(fb1_fill)
				lights_arr.append({"light": fb1_fill, "base": float(fill_p1[2]), "floor": 1})

			# Exterior glowing red-lantern ambience lights illuminating the Flower Boat facade in ch1_02 (faded past 28m for 108+ FPS in ch1_01!)
			for ext_lp: Vector3 in [Vector3(-8.4, 4.6, 0.0), Vector3(0.0, 4.2, 14.5)]:
				var fb_ext := OmniLight3D.new()
				fb_ext.name = "FlowerBoatExteriorLanternLight"
				fb_ext.light_color = Color(1.0, 0.58, 0.24)
				fb_ext.light_energy = 1.65
				fb_ext.omni_range = 14.0
				fb_ext.omni_attenuation = 1.25
				fb_ext.distance_fade_enabled = true
				fb_ext.distance_fade_begin = 26.0
				fb_ext.distance_fade_length = 6.0
				fb_ext.shadow_enabled = false
				fb_ext.position = ext_lp
				root.add_child(fb_ext)

			# === 2F DECK CUTAWAY (top at local Y = 3.67 -> world Y = 3.92, split cleanly around NW stairwell X[-5.5..-3.3], Z[-11.4..-5.3] for w=13.6!) ===
			var fb_deck_y: float = 3.67 - 0.14
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(1.55, fb_deck_y, 0.0), Vector3(9.7, 0.28, d - 0.8), "interior_timber_floor", 2.4, Color(0.90, 0.84, 0.76), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(-4.85, fb_deck_y, 3.65), Vector3(3.1, 0.28, 17.9), "interior_timber_floor", 2.4, Color(0.90, 0.84, 0.76), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(-5.95, fb_deck_y, -8.95), Vector3(0.9, 0.28, 7.3), "interior_timber_floor", 2.4, Color(0.90, 0.84, 0.76), Vector3.ZERO, true)
			_add_cut_box(root, root_xf, batcher, groups, group_mats, "floor_2f_deck",
				Vector3(-4.40, fb_deck_y, -12.0), Vector3(2.2, 0.28, 1.2), "interior_timber_floor", 2.4, Color(0.90, 0.84, 0.76), Vector3.ZERO, true)

			if p2 != null:
				# 2F Embroidered Boudoir & Secret Assassin Alcove (ALL Blender PBR GLB furniture — ZERO blocky fluorescent red/yellow beds!)
				_add_woven_carpet(p2, batcher, Vector3(0.4, 0.0, -3.2), Vector2(5.6, 7.6), "interior_carpet_crimson")
				_add_woven_carpet(p2, batcher, Vector3(0.0, 0.0, 6.8), Vector2(6.8, 5.0), "interior_carpet_indigo")
				# Warm carved crimson-and-walnut stairwell balustrades on 2F (ZERO bright yellow rods!)
				_add_carved_railing(p2, Vector3(-5.45, 0.0, -11.3), Vector3(-5.45, 0.0, -5.3), 0.92, mat_crimson, mat_walnut, true)
				_add_carved_railing(p2, Vector3(-3.35, 0.0, -11.3), Vector3(-3.35, 0.0, -5.3), 0.92, mat_crimson, mat_walnut, true)
				_add_carved_railing(p2, Vector3(-5.45, 0.0, -5.3), Vector3(-3.35, 0.0, -5.3), 0.92, mat_crimson, mat_walnut, true)

				# Authentic Blender PBR Carved Canopy Bed (pulled South clear of right North window!), Ink Folding Screen, Scholar Boudoir Desk & Moon-Viewing Tea Table!
				_spawn_glb_mm(p2, "Boat2FCanopyBed", "res://assets/models/interiors/int_canopy_bed.glb", [
					{"pos": Vector3(4.1, 0.0, -9.05), "rot_y": 0.0, "scl": 1.04},
				], Vector3(2.5, 1.8, 1.9), false, batcher, Vector2(3.1, 2.4), 0.54)
				_spawn_glb_mm(p2, "Boat2FInkScreen", "res://assets/models/interiors/int_ink_screen.glb", [
					{"pos": Vector3(-0.2, 0.0, -8.8), "rot_y": 6.0, "scl": 1.06},
					{"pos": Vector3(4.7, 0.0, 3.2), "rot_y": -78.0, "scl": 0.92},
				], Vector3(2.4, 2.0, 0.45), false, batcher, Vector2(2.9, 1.0), 0.48)
				_spawn_glb_mm(p2, "Boat2FScholarDesk", "res://assets/models/interiors/int_scholar_desk.glb", [
					{"pos": Vector3(4.6, 0.0, -3.0), "rot_y": -90.0, "scl": 1.04},
					{"pos": Vector3(-4.8, 0.0, 1.8), "rot_y": 82.0, "scl": 0.96},
				], Vector3(1.4, 1.0, 2.0), false, batcher, Vector2(2.0, 2.5), 0.50)
				_spawn_glb_mm(p2, "Boat2FBanquetTable", "res://assets/models/interiors/int_banquet_table.glb", [
					{"pos": Vector3(0.0, 0.0, 7.6), "rot_y": 10.0, "scl": 1.00},
					{"pos": Vector3(-4.2, 0.0, 7.2), "rot_y": -15.0, "scl": 0.90},
				], Vector3(1.3, 0.9, 1.3), false, batcher, Vector2(2.3, 2.3), 0.50)
				_spawn_glb_mm(p2, "Boat2FDecorJars", "res://assets/models/props/wuxia_wine_jar.glb", [
					{"pos": Vector3(-2.4, 0.0, -10.4), "rot_y": 18.0, "scl": 0.90},
					{"pos": Vector3(5.3, 0.0, -6.2), "rot_y": -32.0, "scl": 0.92},
				], Vector3.ZERO, false, batcher, Vector2(1.0, 1.0), 0.44)
				# Dark-lacquer carved gold plaque centered cleanly between the two North windows (ZERO blank white rectangle cutouts!)
				_add_wall_plaque(p2, batcher, "绣 阁 藏 锋", Vector3(0.0, 2.65, -d * 0.5 + 0.54), 0.0, font_body, 3.0, 0.84)
				# Small carved tea credenza with celadon vase (NO floating red bar across north window!)
				_add_prop_box(p2, Vector3(-5.0, 0.44, -2.0), Vector3(0.76, 0.88, 1.85), mat_walnut, Vector3.ZERO, true)
				_add_prop_box(p2, Vector3(-5.0, 0.90, -2.0), Vector3(0.84, 0.06, 1.94), mat_wood)
				_add_prop_cyl(p2, Vector3(-5.0, 1.12, -2.4), 0.11, 0.15, 0.36, mat_jade, Vector3.ZERO, 10)

				# Standing palace lanterns cleanly placed clear of NE canopy bed (ZERO bed-frame clipping!)
				for fl2_sp in [
					[Vector3(-5.4, 0.0, 10.6), Vector3(0.8, 0.0, -0.6)],
					[Vector3(5.4, 0.0, 10.6), Vector3(-0.8, 0.0, -0.6)],
					[Vector3(-5.5, 0.0, -11.4), Vector3(0.8, 0.0, 0.6)],
					[Vector3(5.5, 0.0, -5.6), Vector3(-0.8, 0.0, 0.2)],
				]:
					_add_standing_palace_lantern(p2, lights_arr, batcher, fl2_sp[0] as Vector3, fl2_sp[1] as Vector3, 2, 2.25, 16.0, Color(1.0, 0.68, 0.36))
				var fb2_fill := OmniLight3D.new()
				fb2_fill.name = "FlowerBoat2FWarmFill"
				fb2_fill.light_color = Color(1.0, 0.74, 0.44)
				fb2_fill.light_energy = 1.75
				fb2_fill.omni_range = 17.5
				fb2_fill.omni_attenuation = 1.15
				fb2_fill.shadow_enabled = false
				fb2_fill.visible = false
				fb2_fill.position = Vector3(0.0, 2.95, -1.8)
				p2.add_child(fb2_fill)
				lights_arr.append({"light": fb2_fill, "base": 1.75, "floor": 2})

		"black_pawnshop":
			# === 「无影当行 · 暗桩古玩当铺」(18m x 14m, Warm Timber Floor + GLB Cabinets + Clear North Lattice Windows!) ===
			var mat_porcelain := batcher.get_solid_mat(Color(0.64, 0.78, 0.76), 0.26, Color.BLACK, 0.0, 0.14)
			var mat_celadon_p := batcher.get_solid_mat(Color(0.46, 0.64, 0.56), 0.28, Color.BLACK, 0.0, 0.14)
			var mat_bronze_pw := batcher.get_iron_mat(Color(0.54, 0.45, 0.28), 1.0, 0.54, 0.42)
			var mat_silk_box := batcher.get_solid_mat(Color(0.64, 0.20, 0.18), 0.56)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 2.6), Vector2(7.4, 4.6), "interior_carpet_indigo")
			_add_woven_carpet(p1, batcher, Vector3(0.2, 0.0, -4.0), Vector2(8.8, 3.0), "interior_carpet_crimson")
			_add_wall_plaque(p1, batcher, "无 影 当 行", Vector3(0.0, 3.25, -d * 0.5 + 0.54), 0.0, font_body, 3.4, 0.92)

			# High Chinese Pawn Counter (高柜) in warm rosewood/walnut with recessed dark-bronze appraisal bars (ZERO bright yellow bar!)
			_add_prop_box(p1, Vector3(-1.1, 0.72, -1.6), Vector3(9.4, 1.44, 0.96), mat_walnut, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-1.1, 1.48, -1.6), Vector3(9.6, 0.10, 1.14), mat_wood)
			_add_prop_box(p1, Vector3(-1.1, 0.72, -1.09), Vector3(8.8, 1.04, 0.05), mat_crimson)
			_add_prop_box(p1, Vector3(-1.1, 2.58, -1.6), Vector3(9.5, 0.12, 0.14), mat_walnut)
			_add_prop_box(p1, Vector3(-1.1, 2.06, -1.6), Vector3(9.4, 0.05, 0.07), mat_bronze_pw)
			for bar_i in range(19):
				var bx_bar: float = -5.55 + float(bar_i) * 0.49
				if absf(bx_bar - 0.0) < 0.44:
					continue
				_add_prop_box(p1, Vector3(bx_bar, 2.04, -1.6), Vector3(0.06, 1.02, 0.06), mat_walnut)

			# Authentic Blender PBR Apothecary/Archive Drawer Cabinet on WEST wall (100% clear of BOTH North lattice windows at X=-5.04 & +5.04!)
			_spawn_glb_mm(p1, "PawnHerbArchive", "res://assets/models/interiors/int_herb_cabinet.glb", [
				{"pos": Vector3(-7.55, 0.0, -3.6), "rot_y": 90.0, "scl": 1.06},
			], Vector3(0.95, 2.3, 3.2), false, batcher, Vector2(1.4, 3.6), 0.50)
			# East backroom Scholar Ledger Desk & Ink Folding Screen (clear of ch1_pawn_vault at (-1.8, -3.5)!)
			_spawn_glb_mm(p1, "PawnScholarDesk", "res://assets/models/interiors/int_scholar_desk.glb", [
				{"pos": Vector3(5.2, 0.0, -4.4), "rot_y": -14.0, "scl": 1.04},
			], Vector3(1.9, 1.0, 1.1), false, batcher, Vector2(2.5, 1.6), 0.50)
			_spawn_glb_mm(p1, "PawnInkScreen", "res://assets/models/interiors/int_ink_screen.glb", [
				{"pos": Vector3(-4.8, 0.0, -4.1), "rot_y": 14.0, "scl": 0.90},
			], Vector3(2.2, 1.9, 0.4), false, batcher, Vector2(2.6, 0.9), 0.46)
			_spawn_glb_mm(p1, "PawnWaitingTable", "res://assets/models/interiors/int_banquet_table.glb", [
				{"pos": Vector3(-5.0, 0.0, 3.8), "rot_y": 15.0, "scl": 0.90},
			], Vector3(1.2, 0.9, 1.2), false, batcher, Vector2(2.0, 2.0), 0.48)

			# Open-Back Carved Rosewood Curio Display Shelves (博古架) along West & East walls stocked with celadon vases, bronze tripods & crimson brocade boxes!
			for sh_x: float in [-7.65, 7.65]:
				var in_dir: float = 1.0 if sh_x < 0.0 else -1.0
				# Open-frame side stiles + 4 wooden shelves (NOT solid black box slabs!)
				for sz_post: float in [-0.75, 1.65, 4.05]:
					_add_prop_box(p1, Vector3(sh_x, 1.25, sz_post), Vector3(0.58, 2.50, 0.10), mat_walnut, Vector3.ZERO, true)
				for sh_y: float in [0.18, 0.86, 1.54, 2.22, 2.48]:
					_add_prop_box(p1, Vector3(sh_x, sh_y, 1.65), Vector3(0.62, 0.08, 4.95), mat_wood)
				# Curio treasures clearly visible on every shelf tier
				for row_y: float in [0.90, 1.58]:
					for iz in range(4):
						var cz_cur: float = -0.15 + float(iz) * 1.20
						if iz % 3 == 0:
							_add_prop_cyl(p1, Vector3(sh_x + in_dir * 0.04, row_y + 0.24, cz_cur), 0.11, 0.16, 0.44, mat_porcelain, Vector3.ZERO, 10)
						elif iz % 3 == 1:
							_add_prop_cyl(p1, Vector3(sh_x + in_dir * 0.04, row_y + 0.20, cz_cur), 0.14, 0.12, 0.36, mat_bronze_pw, Vector3.ZERO, 10)
						else:
							_add_prop_box(p1, Vector3(sh_x + in_dir * 0.04, row_y + 0.14, cz_cur), Vector3(0.30, 0.22, 0.42), mat_silk_box)
							_add_prop_cyl(p1, Vector3(sh_x + in_dir * 0.04, row_y + 0.36, cz_cur), 0.09, 0.12, 0.24, mat_celadon_p, Vector3.ZERO, 8)
			# Keep North wall cleanly framed below 「无 影 当 行」 plaque (ZERO blank white vertical scroll strip!)

			for pl_pw in [
				[Vector3(-7.2, 0.0, 5.4), Vector3(0.8, 0.0, -0.5)],
				[Vector3(7.2, 0.0, 5.4), Vector3(-0.8, 0.0, -0.5)],
				[Vector3(6.8, 0.0, -5.6), Vector3(-0.7, 0.0, 0.6)],
			]:
				_add_standing_palace_lantern(p1, lights_arr, batcher, pl_pw[0] as Vector3, pl_pw[1] as Vector3, 1, 2.05, 15.0, Color(1.0, 0.74, 0.42))
			var pw_fill := OmniLight3D.new()
			pw_fill.name = "PawnshopWarmFill"
			pw_fill.light_color = Color(1.0, 0.78, 0.48)
			pw_fill.light_energy = 1.65
			pw_fill.omni_range = 16.0
			pw_fill.omni_attenuation = 1.15
			pw_fill.shadow_enabled = false
			pw_fill.visible = false
			pw_fill.position = Vector3(0.0, 3.05, 0.2)
			p1.add_child(pw_fill)
			lights_arr.append({"light": pw_fill, "base": 1.65, "floor": 1})

		"watergate_house":
			# === 「九渡总闸房 · 机括水闸暗室」(Deep Recessed Emerald Sluice + Weathered Metallic Bronze & Forged-Steel Mohist Winch + Industrial Props!) ===
			# Balanced weathered bronze/brass & hammered steel with deep sculptural shading (NO flat blown-out yellow, NO pitch-black crush!)
			var mat_wg_iron := batcher.get_world_mat("jiangnan_forged_iron", 1.2, Color(1.06, 1.12, 1.20), 1.24, 0.0, 0.32, 0.54, 0.32)
			var mat_wg_bronze := batcher.get_solid_mat(Color(0.54, 0.38, 0.19), 0.34, Color(0.14, 0.09, 0.03), 0.04, 0.42)
			var mat_wg_brass := batcher.get_solid_mat(Color(0.76, 0.58, 0.28), 0.26, Color(0.18, 0.12, 0.04), 0.06, 0.46)
			var mat_wg_wetbed := batcher.get_solid_mat(Color(0.03, 0.07, 0.08), 0.40)
			var mat_wg_fl1 := batcher.get_solid_mat(Color(1.0, 0.46, 0.12), 0.28, Color(1.0, 0.42, 0.08), 2.05)
			var mat_wg_fl2 := batcher.get_solid_mat(Color(1.0, 0.88, 0.48), 0.18, Color(1.0, 0.76, 0.30), 2.55)
			_add_wall_plaque(p1, batcher, "九 渡 总 闸", Vector3(0.0, 3.25, -d * 0.5 + 0.54), 0.0, font_body, 3.4, 0.92)

			# 1. Deep Recessed Animated Ink-Emerald Sluice Channel (exact world-space canal uniforms + dark trough bed & edge shadows!)
			_add_prop_box(p1, Vector3(-6.6, 0.02, 0.0), Vector3(3.15, 0.04, d - 1.3), mat_wg_wetbed)
			var wg_water_mi := MeshInstance3D.new()
			wg_water_mi.name = "WatergateAnimatedSluiceWater"
			var wg_wpm := PlaneMesh.new()
			wg_wpm.size = Vector2(2.95, d - 1.5)
			wg_water_mi.mesh = wg_wpm
			wg_water_mi.position = Vector3(-6.6, 0.14, 0.0)
			var wg_wpos_world: Vector3 = root_xf * (Vector3(0.0, plinth_h, 0.0) + wg_water_mi.position)
			var wg_wmat := ShaderMaterial.new()
			wg_wmat.shader = load("res://shaders/wuxia_water_emerald.gdshader")
			wg_wmat.set_shader_parameter("refl_soften", 1.0 if WuxiaChineseBuildingKit.ART_POLISH else 0.0)
			wg_wmat.set_shader_parameter("shallow_col", Color(0.055, 0.20, 0.19))
			wg_wmat.set_shader_parameter("mid_col", Color(0.024, 0.11, 0.12))
			wg_wmat.set_shader_parameter("deep_col", Color(0.008, 0.042, 0.058))
			wg_wmat.set_shader_parameter("flow_speed", 0.78)
			wg_wmat.set_shader_parameter("canal_center_x", wg_wpos_world.x)
			wg_wmat.set_shader_parameter("canal_center_z", wg_wpos_world.z)
			wg_wmat.set_shader_parameter("canal_half_width", 1.48)
			wg_wmat.set_shader_parameter("canal_axis_x", 1.0)
			wg_wmat.set_shader_parameter("sluice_indoor", 1.0)
			wg_wmat.set_shader_parameter("flower_boat_refl", 0.0)
			wg_water_mi.material_override = wg_wmat
			wg_water_mi.layers = 4
			wg_water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p1.add_child(wg_water_mi)
			# Heavy recessed dark-stone sluice canal coping walls, wet inner curb ledges & wet inspection stone steps
			_add_prop_box(p1, Vector3(-4.92, 0.26, 0.0), Vector3(0.64, 0.52, d - 1.2), mat_stone, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-8.22, 0.26, 0.0), Vector3(0.64, 0.52, d - 1.2), mat_stone)
			_add_prop_box(p1, Vector3(-5.20, 0.18, 0.0), Vector3(0.14, 0.22, d - 1.4), mat_wg_wetbed)
			_add_prop_box(p1, Vector3(-7.94, 0.18, 0.0), Vector3(0.14, 0.22, d - 1.4), mat_wg_wetbed)
			for ws_i in range(3):
				_add_prop_box(p1, Vector3(-4.42 + float(ws_i) * 0.32, 0.32 - float(ws_i) * 0.09, 0.8), Vector3(0.36, 0.12, 2.4), mat_stone)
			# Low forged-iron safety railing along East edge of sluice channel + stone Water-Level Gauge Tablet (水则碑)
			_add_prop_box(p1, Vector3(-4.72, 0.94, -3.6), Vector3(0.08, 0.08, 4.4), mat_wg_iron)
			for sr_z: float in [-5.6, -3.6, -1.6]:
				_add_prop_box(p1, Vector3(-4.72, 0.72, sr_z), Vector3(0.10, 0.54, 0.10), mat_wg_iron)
			_add_prop_box(p1, Vector3(-4.22, 0.78, 2.75), Vector3(0.34, 1.56, 0.62), mat_stone, Vector3.ZERO, true)
			for gtick in range(5):
				_add_prop_box(p1, Vector3(-4.04, 0.32 + float(gtick) * 0.24, 2.75), Vector3(0.05, 0.04, 0.42), mat_wg_brass)

			# 2. Heavy Forged-Iron Sluice Portcullis Gate & Riveted Overhead Gantry Beam (铁闸门槽) at local (-6.6, 0, +5.2)
			for gx_s: float in [-8.0, -5.2]:
				_add_prop_box(p1, Vector3(gx_s, 1.80, 5.2), Vector3(0.54, 3.60, 0.64), mat_stone, Vector3.ZERO, true)
				_add_prop_box(p1, Vector3(gx_s + (0.28 if gx_s < -6.6 else -0.28), 1.80, 5.2), Vector3(0.18, 3.45, 0.32), mat_wg_iron)
			_add_prop_box(p1, Vector3(-6.6, 3.48, 5.2), Vector3(3.65, 0.52, 0.74), mat_wg_iron)
			_add_prop_box(p1, Vector3(-6.6, 3.78, 5.2), Vector3(3.30, 0.18, 0.54), mat_wg_brass)
			for gb_i in range(7):
				var gbx: float = -7.65 + float(gb_i) * 0.35
				_add_prop_box(p1, Vector3(gbx, 1.60, 5.2), Vector3(0.14, 3.05, 0.14), mat_wg_iron)
			_add_prop_box(p1, Vector3(-6.6, 1.15, 5.2), Vector3(2.75, 0.18, 0.22), mat_wg_bronze)
			_add_prop_box(p1, Vector3(-6.6, 2.25, 5.2), Vector3(2.75, 0.18, 0.22), mat_wg_bronze)

			# 3. Massive Mohist Burnished-Bronze & Forged-Steel Gear Winch, Spoked Cogwheels, Hoist Chains & Handwheel Console!
			var wx_m := -5.6
			var wz_m := -2.0
			_add_prop_box(p1, Vector3(wx_m, 0.78, wz_m - 1.15), Vector3(1.85, 1.56, 0.46), mat_stone, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(wx_m, 0.78, wz_m + 1.15), Vector3(1.85, 1.56, 0.46), mat_stone, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(wx_m, 1.60, wz_m - 1.15), Vector3(1.56, 0.18, 0.54), mat_wg_bronze)
			_add_prop_box(p1, Vector3(wx_m, 1.60, wz_m + 1.15), Vector3(1.56, 0.18, 0.54), mat_wg_bronze)
			# Heavy horizontal forged-steel winch drum, ribbed brass collars & interlocking spoked Mohist bronze cogwheels
			_add_prop_cyl(p1, Vector3(wx_m, 1.62, wz_m), 0.42, 0.42, 2.25, mat_wg_iron, Vector3(90.0, 0.0, 0.0), 12)
			_add_prop_cyl(p1, Vector3(wx_m, 1.62, wz_m), 0.46, 0.46, 0.18, mat_wg_brass, Vector3(90.0, 0.0, 0.0), 12)
			_add_prop_cyl(p1, Vector3(wx_m, 1.62, wz_m), 0.18, 0.18, 3.05, mat_wg_brass, Vector3(90.0, 0.0, 0.0), 10)
			for cog_z: float in [wz_m - 0.88, wz_m + 0.88]:
				_add_prop_cyl(p1, Vector3(wx_m, 1.62, cog_z), 1.04, 1.04, 0.22, mat_wg_bronze, Vector3(90.0, 0.0, 0.0), 16)
				_add_prop_cyl(p1, Vector3(wx_m, 1.62, cog_z), 0.68, 0.68, 0.25, mat_wg_iron, Vector3(90.0, 0.0, 0.0), 14)
				_add_prop_cyl(p1, Vector3(wx_m, 1.62, cog_z), 0.34, 0.34, 0.28, mat_wg_brass, Vector3(90.0, 0.0, 0.0), 12)
				for ti in range(8):
					var tang: float = float(ti) * 22.5
					_add_prop_box(p1, Vector3(wx_m, 1.62, cog_z), Vector3(2.38, 0.19, 0.18), mat_wg_brass, Vector3(0.0, 0.0, tang))
			# Heavy Twin Slope-Aligned Forged-Iron Tension Chains & Grooved Burnished-Brass Pulley Sheaves
			var ch_dz: float = 4.8 - (-1.6)
			var ch_dy: float = 3.38 - 1.84
			var ch_len: float = sqrt(ch_dz * ch_dz + ch_dy * ch_dy)
			var ch_pitch_deg: float = rad_to_deg(atan2(ch_dy, ch_dz))
			for ch_x: float in [-6.15, -7.05]:
				_add_prop_cyl(p1, Vector3(ch_x, 2.61, 1.60), 0.072, 0.072, ch_len, mat_wg_iron, Vector3(90.0 - ch_pitch_deg, 0.0, 0.0), 10)
				for lk_i in range(9):
					var lt_c: float = (float(lk_i) + 0.5) / 9.0
					var lz_c: float = lerpf(-1.45, 4.65, lt_c)
					var ly_c: float = lerpf(1.88, 3.34, lt_c)
					_add_prop_cyl(p1, Vector3(ch_x, ly_c, lz_c), 0.115 if (lk_i % 2 == 0) else 0.095, 0.115 if (lk_i % 2 == 0) else 0.095, 0.26, mat_wg_brass if (lk_i % 2 == 0) else mat_wg_iron, Vector3(90.0 - ch_pitch_deg, 0.0, 0.0), 10)
				_add_prop_cyl(p1, Vector3(ch_x, 3.42, 4.92), 0.30, 0.30, 0.16, mat_wg_brass, Vector3(0.0, 0.0, 90.0), 14)
				_add_prop_cyl(p1, Vector3(ch_x, 3.42, 4.92), 0.13, 0.13, 0.24, mat_wg_iron, Vector3(0.0, 0.0, 90.0), 10)
				_add_prop_cyl(p1, Vector3(ch_x, 1.88, -1.60), 0.24, 0.24, 0.16, mat_wg_brass, Vector3(0.0, 0.0, 90.0), 12)
			# Heavy Mohist Bronze Release Console with gleaming spoked brass handwheel & forged-steel housing
			_add_prop_box(p1, Vector3(-3.95, 0.14, -1.6), Vector3(1.18, 0.28, 1.18), mat_stone, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-3.95, 0.68, -1.6), Vector3(0.86, 0.86, 0.86), mat_wg_iron, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-3.95, 1.14, -1.6), Vector3(0.96, 0.14, 0.96), mat_wg_brass)
			_add_prop_cyl(p1, Vector3(-3.95, 1.50, -1.6), 0.095, 0.125, 0.66, mat_wg_iron, Vector3(0.0, 0.0, -20.0), 10)
			_add_prop_cyl(p1, Vector3(-3.70, 1.80, -1.6), 0.46, 0.46, 0.09, mat_wg_brass, Vector3(0.0, 0.0, 70.0), 14)
			_add_prop_cyl(p1, Vector3(-3.70, 1.80, -1.6), 0.30, 0.30, 0.10, mat_wg_iron, Vector3(0.0, 0.0, 70.0), 12)
			_add_prop_cyl(p1, Vector3(-3.70, 1.80, -1.6), 0.12, 0.12, 0.18, mat_wg_brass, Vector3(0.0, 0.0, 70.0), 10)
			for hw_ang: float in [0.0, 45.0, 90.0, 135.0]:
				_add_prop_box(p1, Vector3(-3.70, 1.80, -1.6), Vector3(0.065, 0.075, 0.88), mat_wg_brass, Vector3(hw_ang, 0.0, 70.0))

			# East/South guard weapon racks + military supply crates + authentic Mohist spare bronze cogwheel & coiled iron chains (ZERO Huadiao wine jars!)
			_spawn_glb_mm(p1, "WatergateWeaponRack", "res://assets/models/props/wuxia_wuguan_rack.glb", [
				{"pos": Vector3(6.8, 0.0, -4.6), "rot_y": -90.0, "scl": 1.05},
			], Vector3(1.0, 1.9, 3.0), false, batcher, Vector2(1.4, 3.2), 0.50)
			_spawn_glb_mm(p1, "WatergateCrates", "res://assets/models/props/wuxia_cargo_crates.glb", [
				{"pos": Vector3(6.6, 0.0, 3.4), "rot_y": -18.0, "scl": 1.12},
			], Vector3(1.8, 1.2, 1.6), false, batcher, Vector2(2.2, 2.0), 0.52)
			# Spare Mohist bronze cogwheel resting cleanly inside East-side workbay (not clipped at bottom frame!) + iron-hooped grease barrel
			_add_prop_box(p1, Vector3(5.6, 0.14, -1.6), Vector3(1.25, 0.28, 1.40), mat_walnut, Vector3.ZERO, true)
			_add_prop_cyl(p1, Vector3(5.6, 0.82, -1.6), 0.62, 0.62, 0.16, mat_wg_bronze, Vector3(12.0, 0.0, 78.0), 14)
			_add_prop_cyl(p1, Vector3(5.6, 0.82, -1.6), 0.34, 0.34, 0.20, mat_wg_iron, Vector3(12.0, 0.0, 78.0), 12)
			for st_i in range(6):
				_add_prop_box(p1, Vector3(5.6, 0.82, -1.6), Vector3(0.14, 1.42, 0.14), mat_wg_brass, Vector3(float(st_i) * 30.0, 0.0, 78.0))
			_add_prop_cyl(p1, Vector3(5.8, 0.34, 4.8), 0.36, 0.34, 0.68, mat_walnut, Vector3.ZERO, 12, true)
			_add_prop_cyl(p1, Vector3(5.8, 0.16, 4.8), 0.37, 0.37, 0.06, mat_wg_iron, Vector3.ZERO, 12)
			_add_prop_cyl(p1, Vector3(5.8, 0.52, 4.8), 0.37, 0.37, 0.06, mat_wg_brass, Vector3.ZERO, 12)

			# Forged-iron wall torches illuminating sluice water & bronze gears (floor=1!)
			for wt_sp in [
				[Vector3(-3.0, 2.05, -d * 0.5 + 0.52), Vector3(0.0, 0.0, 1.0)],
				[Vector3(3.4, 2.05, -d * 0.5 + 0.52), Vector3(0.0, 0.0, 1.0)],
				[Vector3(w * 0.5 - 0.52, 2.05, 0.0), Vector3(-1.0, 0.0, 0.0)],
				[Vector3(-4.6, 2.05, d * 0.5 - 0.52), Vector3(0.0, 0.0, -1.0)],
			]:
				_add_cellar_wall_torch(p1, lights_arr, wt_sp[0] as Vector3, wt_sp[1] as Vector3, mat_wg_iron, mat_walnut, mat_wg_fl1, mat_wg_fl2, Color(1.0, 0.62, 0.28), 1)
			var wg_fill := OmniLight3D.new()
			wg_fill.name = "WatergateCenterFill"
			wg_fill.light_color = Color(0.95, 0.78, 0.56)
			wg_fill.light_energy = 1.65
			wg_fill.omni_range = 16.0
			wg_fill.omni_attenuation = 1.15
			wg_fill.shadow_enabled = false
			wg_fill.visible = false
			wg_fill.position = Vector3(0.5, 2.95, 0.0)
			p1.add_child(wg_fill)
			lights_arr.append({"light": wg_fill, "base": 1.65, "floor": 1})
			# Balanced warm metallic accent lights highlighting machined bronze gear crevices without blowing out yellow!
			var wg_gear_lt := OmniLight3D.new()
			wg_gear_lt.name = "WatergateSluiceAccent"
			wg_gear_lt.light_color = Color(1.0, 0.82, 0.56)
			wg_gear_lt.light_energy = 2.15
			wg_gear_lt.omni_range = 12.0
			wg_gear_lt.omni_attenuation = 1.10
			wg_gear_lt.shadow_enabled = false
			wg_gear_lt.visible = false
			wg_gear_lt.position = Vector3(-3.4, 2.35, -0.4)
			p1.add_child(wg_gear_lt)
			lights_arr.append({"light": wg_gear_lt, "base": 2.15, "floor": 1})
			var wg_winch_lt := OmniLight3D.new()
			wg_winch_lt.name = "WatergateWinchKeyLight"
			wg_winch_lt.light_color = Color(1.0, 0.84, 0.60)
			wg_winch_lt.light_energy = 1.65
			wg_winch_lt.omni_range = 9.5
			wg_winch_lt.omni_attenuation = 1.15
			wg_winch_lt.shadow_enabled = false
			wg_winch_lt.visible = false
			wg_winch_lt.position = Vector3(-5.6, 3.10, -1.6)
			p1.add_child(wg_winch_lt)
			lights_arr.append({"light": wg_winch_lt, "base": 1.65, "floor": 1})

			# Interactive Mohist Sluice Mechanism POI (triggers watergate_mechanism_talk -> flood!)
			pois_out.append({
				"pos": root_xf * Vector3(-4.0, plinth_h + 0.1, -1.6),
				"hint": "[E] 查探墨家水闸齿轮机括（可泄洪破敌）",
				"dialogue_id": "watergate_mechanism_talk",
				"radius": 3.6,
			})

		"yanyu_teahouse":
			# === 「烟雨听曲茶楼」(16m x 13m, open waterfront archway, 100% batched!) ===
			var mat_tea_jade := batcher.get_solid_mat(Color(0.36, 0.66, 0.58), 0.28)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.8), Vector2(6.6, 5.4), "interior_carpet_indigo")
			_add_wall_plaque(p1, batcher, "烟 雨 茶 楼", Vector3(0.0, 3.15, -d * 0.5 + 0.54), 0.0, font_body, 3.2, 0.88)
			_add_prop_box(p1, Vector3(0.0, 0.22, -4.0), Vector3(6.4, 0.44, 2.8), mat_walnut, Vector3.ZERO, true)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.44, -4.0), Vector2(5.6, 2.2), "interior_carpet_crimson")
			_add_prop_box(p1, Vector3(0.0, 0.82, -3.5), Vector3(1.8, 0.76, 0.8), mat_wood)
			for tt_p: Vector3 in [Vector3(-4.6, 0.0, 0.6), Vector3(0.0, 0.0, 1.4), Vector3(4.6, 0.0, 0.6), Vector3(-4.6, 0.0, 3.6), Vector3(4.6, 0.0, 3.6)]:
				_add_prop_box(p1, tt_p + Vector3(0.0, 0.38, 0.0), Vector3(1.15, 0.76, 1.15), mat_walnut, Vector3.ZERO, true)
				_add_prop_box(p1, tt_p + Vector3(0.0, 0.78, 0.0), Vector3(1.24, 0.06, 1.24), mat_wood)
				_add_prop_cyl(p1, tt_p + Vector3(0.0, 0.90, 0.0), 0.10, 0.13, 0.18, mat_tea_jade, Vector3.ZERO, 8)
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(-6.4, 0.0, -4.6), Vector3(0.8, 0.0, 0.5), 1, 1.85, 14.0, Color(1.0, 0.74, 0.40))
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(6.4, 0.0, -4.6), Vector3(-0.8, 0.0, 0.5), 1, 1.85, 14.0, Color(1.0, 0.74, 0.40))

		"yanyu_boatyard":
			# === 「运河修船坊」(14m x 16m, wooden skiff keel on trestles, cedar planks, oars & pitch vat!) ===
			var mat_by_iron := batcher.get_iron_mat(Color(0.28, 0.30, 0.34), 1.1, 0.74, 0.42)
			_add_wall_plaque(p1, batcher, "漕 运 船 坊", Vector3(0.0, 3.15, -d * 0.5 + 0.54), 0.0, font_body, 3.2, 0.88)
			# Half-built wooden river skiff resting on twin timber trestles
			for tr_z: float in [-2.4, 1.2]:
				_add_prop_box(p1, Vector3(-1.6, 0.42, tr_z), Vector3(2.2, 0.84, 0.28), mat_walnut, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-1.6, 0.96, -0.6), Vector3(2.0, 0.36, 6.2), mat_wood, Vector3.ZERO, true)
			for rib_i in range(5):
				var rz_b: float = -2.8 + float(rib_i) * 1.1
				_add_prop_box(p1, Vector3(-2.55, 1.32, rz_b), Vector3(0.14, 0.68, 0.14), mat_walnut, Vector3(0.0, 0.0, 14.0))
				_add_prop_box(p1, Vector3(-0.65, 1.32, rz_b), Vector3(0.14, 0.68, 0.14), mat_walnut, Vector3(0.0, 0.0, -14.0))
			# Stacked cedar planks & carpentry bench along East wall + caulking pitch cauldron
			_add_prop_box(p1, Vector3(4.2, 0.36, -3.6), Vector3(1.6, 0.72, 4.4), mat_wood, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(4.2, 0.44, 2.4), Vector3(1.4, 0.88, 3.2), mat_walnut, Vector3.ZERO, true)
			_add_prop_cyl(p1, Vector3(3.6, 0.42, -0.4), 0.46, 0.42, 0.82, mat_by_iron, Vector3.ZERO, 10, true)
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(-5.2, 0.0, -6.2), Vector3(0.8, 0.0, 0.5), 1, 1.75, 14.0, Color(1.0, 0.72, 0.38))
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(5.2, 0.0, 5.8), Vector3(-0.8, 0.0, -0.5), 1, 1.75, 14.0, Color(1.0, 0.72, 0.38))

		"yanyu_silk_pavilion":
			# === 「红袖坊 · 江南绣庄」(16m x 14m, yaw=-90 -> clear around ch1_silk_coffer local (+2.0, 0, +5.0)!) ===
			var mat_bolt_red := batcher.get_solid_mat(Color(0.76, 0.18, 0.18), 0.56)
			var mat_bolt_blue := batcher.get_solid_mat(Color(0.20, 0.36, 0.56), 0.56)
			var mat_bolt_jade := batcher.get_solid_mat(Color(0.28, 0.58, 0.48), 0.56)
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.6), Vector2(6.4, 6.2), "interior_carpet_crimson")
			_add_wall_plaque(p1, batcher, "红 袖 绣 庄", Vector3(0.0, 3.15, -d * 0.5 + 0.54), 0.0, font_body, 3.2, 0.88)
			# Brocade cutting counter in rear center (local Z=-2.4)
			_add_prop_box(p1, Vector3(0.0, 0.48, -2.4), Vector3(5.4, 0.96, 1.05), mat_walnut, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(0.0, 0.98, -2.4), Vector3(5.6, 0.06, 1.18), mat_crimson)
			# Silk bolt display shelves on West & East walls
			for sx_s: float in [-6.2, 6.2]:
				_add_prop_box(p1, Vector3(sx_s, 1.15, -1.2), Vector3(0.85, 2.30, 6.6), mat_walnut, Vector3.ZERO, true)
				for bi in range(4):
					var bz_b: float = -3.6 + float(bi) * 1.6
					var bm_u: Material = mat_bolt_red if (bi % 3 == 0) else (mat_bolt_blue if (bi % 3 == 1) else mat_bolt_jade)
					_add_prop_cyl(p1, Vector3(sx_s + (-0.25 if sx_s > 0.0 else 0.25), 0.92, bz_b), 0.16, 0.16, 1.15, bm_u, Vector3.ZERO, 8)
					_add_prop_cyl(p1, Vector3(sx_s + (-0.25 if sx_s > 0.0 else 0.25), 1.72, bz_b), 0.15, 0.15, 0.92, mat_gold, Vector3(90.0, 0.0, 0.0), 8)
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(-6.2, 0.0, 4.6), Vector3(0.8, 0.0, -0.5), 1, 1.85, 14.0, Color(1.0, 0.72, 0.40))
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(6.2, 0.0, -5.0), Vector3(-0.8, 0.0, 0.5), 1, 1.85, 14.0, Color(1.0, 0.72, 0.40))

		"yanyu_east_inn":
			# === 「东岸临江驿舍」(14m x 14m, traveler counter, wine casks, banquet tables!) ===
			_add_woven_carpet(p1, batcher, Vector3(0.0, 0.0, 0.8), Vector2(5.2, 6.8), "interior_carpet_crimson")
			_add_wall_plaque(p1, batcher, "临 江 驿 舍", Vector3(0.0, 3.15, -d * 0.5 + 0.54), 0.0, font_body, 3.2, 0.88)
			_add_prop_box(p1, Vector3(-2.4, 0.52, -3.8), Vector3(4.6, 1.04, 1.0), mat_walnut, Vector3.ZERO, true)
			_add_prop_box(p1, Vector3(-2.4, 1.06, -3.8), Vector3(4.8, 0.08, 1.12), mat_wood)
			for ck_x: float in [2.4, 3.4, 4.4]:
				_add_prop_cyl(p1, Vector3(ck_x, 0.46, -4.4), 0.34, 0.32, 0.92, mat_walnut, Vector3.ZERO, 10, true)
			for et_p: Vector3 in [Vector3(-3.8, 0.0, 1.4), Vector3(3.6, 0.0, 1.4), Vector3(3.6, 0.0, -1.6)]:
				_add_prop_box(p1, et_p + Vector3(0.0, 0.38, 0.0), Vector3(1.3, 0.76, 1.3), mat_walnut, Vector3.ZERO, true)
				_add_prop_box(p1, et_p + Vector3(0.0, 0.78, 0.0), Vector3(1.38, 0.06, 1.38), mat_wood)
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(-5.4, 0.0, 4.6), Vector3(0.8, 0.0, -0.5), 1, 1.85, 14.0, Color(1.0, 0.74, 0.40))
			_add_standing_palace_lantern(p1, lights_arr, batcher, Vector3(5.4, 0.0, -4.6), Vector3(-0.8, 0.0, 0.5), 1, 1.85, 14.0, Color(1.0, 0.74, 0.40))
