extends RefCounted
class_name WuxiaMaterialBatcher

## Jiangnan HD-2D Material Factory + R6-grade 36m Spatial Static Mega-Batcher.
## - Caches shared PBR world relief materials, forged iron, woven carpets, radial contact shadows,
##   and per-building cutaway ShaderMaterials.
## - Batches thousands of static terrain/road/embankment/wall/curb MeshInstances into
##   spatial 36m chunks grouped by (cell_x, cell_z, material_key, shadow_mode), keeping
##   220m+ chunks running smoothly at 90-120 FPS on RTX 3060.

const SHADER_RELIEF: String = "res://shaders/r34_wuxia/wuxia_world_relief.gdshader"
const SHADER_CUTAWAY: String = "res://shaders/r34_wuxia/wuxia_cutaway_wall.gdshader"

const META_NO_BATCH: String = "_wuxia_no_batch"
const META_MAT_KEY: String = "_wuxia_mat_key"

var _shader_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _solid_cache: Dictionary = {}
var _fallback_white: ImageTexture = null
var _fallback_normal: ImageTexture = null
var _contact_shadow_tex: GradientTexture2D = null
var _contact_shadow_mats: Dictionary = {}

var _batch_active: bool = false
var _batch_root: Node3D = null
var _chunk_size_m: float = 36.0
var _pending_boxes: Array[Dictionary] = []
var _last_stats: Dictionary = {}


func _ensure_fallbacks() -> void:
	if _fallback_white == null:
		var iw := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		iw.fill(Color.WHITE)
		_fallback_white = ImageTexture.create_from_image(iw)
	if _fallback_normal == null:
		var inrm := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		inrm.fill(Color(0.5, 0.5, 1.0, 1.0))
		_fallback_normal = ImageTexture.create_from_image(inrm)


func _ensure_contact_shadow_tex() -> GradientTexture2D:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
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
	_contact_shadow_tex = gt
	return _contact_shadow_tex


func _get_shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path] as Shader
	var sh: Shader = load(path) as Shader if ResourceLoader.exists(path) else null
	_shader_cache[path] = sh
	return sh


func has_pbr_tex(tex_key: String, suffix: String = "") -> bool:
	if tex_key.begins_with("res://"):
		return ResourceLoader.exists(tex_key)
	var candidates: Array[String] = [
		"res://assets/textures/qingxi_pbr/%s%s.png" % [tex_key, suffix],
		"res://assets/textures/r33_relief/%s%s.png" % [tex_key, suffix],
		"res://assets/textures/props/%s%s.png" % [tex_key, suffix],
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			return true
	return false


func _resolve_pbr_tex(tex_key: String, suffix: String = "") -> Texture2D:
	_ensure_fallbacks()
	var cache_k: String = tex_key + suffix
	if _tex_cache.has(cache_k):
		return _tex_cache[cache_k] as Texture2D

	var candidates: Array[String] = [
		"res://assets/textures/qingxi_pbr/%s%s.png" % [tex_key, suffix],
		"res://assets/textures/r33_relief/%s%s.png" % [tex_key, suffix],
		"res://assets/textures/props/%s%s.png" % [tex_key, suffix],
	]
	if tex_key.begins_with("res://"):
		candidates.push_front(tex_key)
	for p in candidates:
		if ResourceLoader.exists(p):
			var t: Texture2D = load(p) as Texture2D
			if t != null:
				_tex_cache[cache_k] = t
				return t
	var fb: Texture2D = _fallback_normal if suffix == "_normal" else _fallback_white
	_tex_cache[cache_k] = fb
	return fb


func get_world_mat(
	tex_key: String,
	world_tile_m: float = 2.2,
	tint: Color = Color.WHITE,
	normal_str: float = 1.08,
	parallax_d: float = 0.020,
	rough_min: float = 0.34,
	spec_str: float = 0.36,
	rim_str: float = 0.14
) -> ShaderMaterial:
	var key: String = "W|%s|%.2f|%s|%.2f|%.3f|%.2f|%.2f|%.2f" % [
		tex_key, world_tile_m, tint.to_html(false), normal_str, parallax_d, rough_min, spec_str, rim_str
	]
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = _get_shader(SHADER_RELIEF)
	sm.set_shader_parameter("albedo_tex", _resolve_pbr_tex(tex_key, ""))
	sm.set_shader_parameter("normal_tex", _resolve_pbr_tex(tex_key, "_normal"))
	sm.set_shader_parameter("rough_tex", _resolve_pbr_tex(tex_key, "_rough"))
	sm.set_shader_parameter("uv_scale", Vector2.ONE)
	sm.set_shader_parameter("world_tile_m", world_tile_m)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("normal_strength", normal_str)
	sm.set_shader_parameter("parallax_depth", parallax_d)
	sm.set_shader_parameter("roughness_min", rough_min)
	sm.set_shader_parameter("specular_strength", spec_str)
	sm.set_shader_parameter("rim_strength", rim_str)
	sm.set_shader_parameter("shadow_warmth", 0.075)
	sm.set_meta(META_MAT_KEY, key)
	_mat_cache[key] = sm
	return sm


## 2026-12-04 用户定稿：地面方案 B（沧州古砌）只用于铺装地面（主路/街巷/广场）。
## 用独立贴图键 ground_b_*（qingxi_pbr/ground_b_<key>*.png）并在该材质上开 ground_style_mode=2；
## 草地、屋顶、墙裙台基、侧边石台等共用 <key> 的部件保持改动前的旧贴图与 mode 0。
const PAVED_GROUND_STYLE_MODE := 2

func get_paved_ground_mat(
	tex_key: String,
	world_tile_m: float = 2.2,
	tint: Color = Color.WHITE,
	normal_str: float = 1.08,
	parallax_d: float = 0.020,
	rough_min: float = 0.34,
	spec_str: float = 0.36,
	rim_str: float = 0.14
) -> ShaderMaterial:
	var b_key: String = "ground_b_" + tex_key
	if not has_pbr_tex(b_key):
		# 缺 B 贴图时退回普通材质，不改写与草地/墙根等共用的旧材质缓存
		push_warning("get_paved_ground_mat: 缺少 %s 贴图，退回旧材质" % b_key)
		return get_world_mat(tex_key, world_tile_m, tint, normal_str, parallax_d, rough_min, spec_str, rim_str)
	var sm := get_world_mat(b_key, world_tile_m, tint, normal_str, parallax_d, rough_min, spec_str, rim_str)
	sm.set_shader_parameter("ground_style_mode", PAVED_GROUND_STYLE_MODE)
	# 第七轮后：铺装地面加磨损斑和大块明暗起伏，遮住贴图平铺。
	sm.set_shader_parameter("ground_wear", 1.0 if WuxiaChineseBuildingKit.ART_POLISH else 0.0)
	sm.set_meta("paved_ground", true)
	return sm


func get_iron_mat(tint: Color = Color(0.84, 0.86, 0.90), world_tile_m: float = 1.2, metallic_val: float = 0.72, rough_val: float = 0.44) -> StandardMaterial3D:
	var has_tex: bool = has_pbr_tex("jiangnan_forged_iron")
	var eff_tint: Color = tint if has_tex else Color(0.32, 0.35, 0.38)
	var key: String = "IRON|%s|%.2f|%.2f|%.2f|%d" % [eff_tint.to_html(false), world_tile_m, metallic_val, rough_val, 1 if has_tex else 0]
	if _solid_cache.has(key):
		return _solid_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = eff_tint
	m.metallic = metallic_val
	m.roughness = rough_val if has_tex else maxf(0.28, rough_val - 0.04)
	m.metallic_specular = 0.68
	if has_tex:
		m.albedo_texture = _resolve_pbr_tex("jiangnan_forged_iron", "")
		m.normal_enabled = true
		m.normal_texture = _resolve_pbr_tex("jiangnan_forged_iron", "_normal")
		m.normal_scale = 1.18
		m.roughness_texture = _resolve_pbr_tex("jiangnan_forged_iron", "_rough")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.uv1_triplanar = true
		var s: float = 1.0 / maxf(0.25, world_tile_m)
		m.uv1_scale = Vector3(s, s, s)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set_meta(META_MAT_KEY, key)
	_solid_cache[key] = m
	return m


func get_carpet_mat(tex_key: String = "interior_carpet_crimson", world_tile_m: float = 2.2, tint: Color = Color.WHITE) -> ShaderMaterial:
	var has_tex: bool = has_pbr_tex(tex_key)
	var eff_tint: Color = tint * Color(0.95, 0.93, 0.91)
	if not has_tex:
		eff_tint = Color(0.54, 0.16, 0.15) if tex_key.contains("crimson") else Color(0.17, 0.25, 0.40)
	return get_world_mat(tex_key, world_tile_m, eff_tint, 0.96, 0.0, 0.72, 0.16, 0.10)


func add_contact_shadow_decal(parent: Node3D, pos: Vector3, sz: Vector2, alpha: float = 0.52) -> MeshInstance3D:
	var a_key: int = int(round(clampf(alpha, 0.05, 0.90) * 100.0))
	var smat: StandardMaterial3D = _contact_shadow_mats.get(a_key, null) as StandardMaterial3D
	if smat == null:
		smat = StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_texture = _ensure_contact_shadow_tex()
		smat.albedo_color = Color(0.035, 0.030, 0.025, float(a_key) / 100.0)
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		smat.cull_mode = BaseMaterial3D.CULL_BACK
		smat.render_priority = 1
		_contact_shadow_mats[a_key] = smat
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var pm := PlaneMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.material_override = smat
	mi.position = pos + Vector3(0.0, 0.022, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func get_solid_mat(col: Color, rough: float = 0.84, emit_col: Color = Color.BLACK, emit_e: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "S|%s|%.2f|%s|%.2f|%.2f" % [col.to_html(false), rough, emit_col.to_html(false), emit_e, metallic]
	if _solid_cache.has(key):
		return _solid_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	if emit_e > 0.001:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	m.set_meta(META_MAT_KEY, key)
	_solid_cache[key] = m
	return m


func get_tex_mat(tex_path: String, rough: float = 0.80, emit_e: float = 0.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "T|%s|%.2f|%.2f|%s" % [tex_path, rough, emit_e, tint.to_html(false)]
	if _solid_cache.has(key):
		return _solid_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	var t: Texture2D = _resolve_pbr_tex(tex_path, "")
	m.albedo_texture = t
	if emit_e > 0.001:
		m.emission_enabled = true
		m.emission_texture = t
		m.emission = tint
		m.emission_energy_multiplier = emit_e
	m.set_meta(META_MAT_KEY, key)
	_solid_cache[key] = m
	return m


func get_cutaway_group_mat(
	group_mats: Dictionary,
	group_key: String,
	tex_key: String,
	world_tile_m: float = 2.4,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	emissive_e: float = 0.0,
	emissive_col: Color = Color(1.0, 0.78, 0.46),
	rough_min: float = 0.36,
	normal_str: float = 1.12,
	spec_str: float = 0.34
) -> ShaderMaterial:
	var key: String = "%s|%s|%.2f|%s|%s|%.2f|%.2f|%.2f" % [
		group_key, tex_key, world_tile_m, tint.to_html(false), "DB" if double_sided else "CB", emissive_e, normal_str, rough_min
	]
	if group_mats.has(key):
		return group_mats[key] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = _get_shader(SHADER_CUTAWAY)
	sm.set_shader_parameter("double_sided", 1.0 if double_sided else 0.0)
	sm.set_shader_parameter("albedo_tex", _resolve_pbr_tex(tex_key, ""))
	sm.set_shader_parameter("normal_tex", _resolve_pbr_tex(tex_key, "_normal"))
	sm.set_shader_parameter("rough_tex", _resolve_pbr_tex(tex_key, "_rough"))
	sm.set_shader_parameter("uv_scale", Vector2.ONE)
	sm.set_shader_parameter("world_tile_m", world_tile_m)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("normal_strength", normal_str)
	sm.set_shader_parameter("roughness_min", rough_min)
	sm.set_shader_parameter("specular_strength", spec_str)
	sm.set_shader_parameter("emissive_strength", emissive_e)
	sm.set_shader_parameter("emissive_color", emissive_col)
	sm.set_shader_parameter("u_cut_enabled", 0.0)
	sm.set_shader_parameter("u_cut_world_y", 999.0)
	sm.set_shader_parameter("u_cut_rim_band", 0.22)
	sm.set_shader_parameter("u_cut_rim_color", Color(0.11, 0.12, 0.14))
	sm.set_shader_parameter("fade_opacity", 1.0)
	group_mats[key] = sm
	return sm


func begin_batch(root_parent: Node3D, chunk_size_m: float = 36.0) -> void:
	_batch_active = true
	_batch_root = root_parent
	_chunk_size_m = maxf(12.0, chunk_size_m)
	_pending_boxes.clear()


func add_box(
	parent: Node3D,
	pos: Vector3,
	sz: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	with_col: bool = false,
	col_layer: int = 1,
	cast_shadow: bool = true,
	allow_batch: bool = true
) -> MeshInstance3D:
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)

	if allow_batch and _batch_active and _batch_root != null:
		var xf := _compute_rel_xf(parent, _batch_root) * Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), pos)
		_pending_boxes.append({
			"xf": xf,
			"sz": sz,
			"mat": mat,
			"shadow": cast_shadow,
		})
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


func _compute_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _append_box_to_st(st: SurfaceTool, xf: Transform3D, sz: Vector3) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var nbasis: Basis = xf.basis.orthonormalized()

	var faces: Array = [
		# +Y top
		{"n": Vector3(0, 1, 0), "v": [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		# -Y bottom
		{"n": Vector3(0, -1, 0), "v": [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		# +Z front
		{"n": Vector3(0, 0, 1), "v": [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		# -Z back
		{"n": Vector3(0, 0, -1), "v": [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		# +X right
		{"n": Vector3(1, 0, 0), "v": [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.z, 0), Vector2(sz.z, sz.y), Vector2(0, sz.y)]},
		# -X left
		{"n": Vector3(-1, 0, 0), "v": [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.z, 0), Vector2(sz.z, sz.y), Vector2(0, sz.y)]},
	]
	for fd: Dictionary in faces:
		var wn: Vector3 = (nbasis * (fd["n"] as Vector3)).normalized()
		var verts: Array = fd["v"] as Array
		var uvs: Array = fd["u"] as Array
		var p0: Vector3 = xf * (verts[0] as Vector3)
		var p1: Vector3 = xf * (verts[1] as Vector3)
		var p2: Vector3 = xf * (verts[2] as Vector3)
		var p3: Vector3 = xf * (verts[3] as Vector3)
		var u0: Vector2 = uvs[0] as Vector2
		var u1: Vector2 = uvs[1] as Vector2
		var u2: Vector2 = uvs[2] as Vector2
		var u3: Vector2 = uvs[3] as Vector2

		st.set_normal(wn)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u1); st.add_vertex(p1)
		st.set_uv(u2); st.add_vertex(p2)

		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u3); st.add_vertex(p3)


func end_batch() -> Dictionary:
	_batch_active = false
	if _batch_root == null or _pending_boxes.is_empty():
		_last_stats = {"input_boxes": 0, "merged_meshes": 0}
		return _last_stats

	var buckets: Dictionary = {}
	for item: Dictionary in _pending_boxes:
		var xf: Transform3D = item["xf"] as Transform3D
		var mat: Material = item["mat"] as Material
		var sh: bool = bool(item["shadow"])
		var cx: int = int(floor(xf.origin.x / _chunk_size_m))
		var cz: int = int(floor(xf.origin.z / _chunk_size_m))
		var mk: String = str(mat.get_meta(META_MAT_KEY, str(mat.get_instance_id()))) if mat != null else "null"
		var bkey: String = "%d_%d|%s|%d" % [cx, cz, mk, 1 if sh else 0]
		if not buckets.has(bkey):
			buckets[bkey] = {"mat": mat, "shadow": sh, "items": []}
		(buckets[bkey]["items"] as Array).append(item)

	var holder := Node3D.new()
	holder.name = "StaticSpatialBatches"
	_batch_root.add_child(holder)

	var merged_count: int = 0
	for bkey in buckets.keys():
		var bk: Dictionary = buckets[bkey] as Dictionary
		var items: Array = bk["items"] as Array
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it: Dictionary in items:
			_append_box_to_st(st, it["xf"] as Transform3D, it["sz"] as Vector3)
		st.generate_tangents()
		var am: ArrayMesh = st.commit()
		var mi := MeshInstance3D.new()
		mi.name = "Batch_%d" % merged_count
		mi.mesh = am
		mi.material_override = bk["mat"] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(bk["shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		merged_count += 1

	var in_count: int = _pending_boxes.size()
	_pending_boxes.clear()
	_batch_root = null
	_last_stats = {"input_boxes": in_count, "merged_meshes": merged_count}
	return _last_stats
