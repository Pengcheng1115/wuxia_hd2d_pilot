extends Node3D

## 《青溪寒刃》独立武侠战斗 VFX 控制器（M3 视觉严审精修版）
## - 全部网格 cast_shadow = OFF, gi_mode = DISABLED，轻量共享几何，零垃圾泄漏
## - 崩山推掌：3 道 48 分段纤薄同心风压气浪环 + 8 道疾射风压气丝 + 接地碎石小尘爆（彻底删除低模黄球/圆锥）
## - 寒鸦处决：2 道真水墨飞白交叉 X 斩弧 + 24 片真实弯曲缺口纯黑寒鸦羽毛 + 不遮挡角色与破势跪姿
## - 全部命中点光严格限流 energy <= 1.15, omni_range <= 2.8m, attenuation = 2.4, y + 1.45m（绝不穿桥照亮河面！）

const TACTICAL_RING_SHADER_PATH: String = "res://shaders/wuxia_tactical_ring.gdshader"
const SLASH_ARC_SHADER_PATH: String = "res://shaders/wuxia_slash_arc.gdshader"
const SHOCK_RING_SHADER_PATH: String = "res://shaders/wuxia_shockwave_ring.gdshader"
const KNOCKBACK_BEAD_COUNT: int = 10

var _initialized: bool = false
var _clock: float = 0.0

var _ring_shader: Shader = null
var _slash_shader: Shader = null
var _shock_ring_shader: Shader = null
var _smoke_radial_tex: GradientTexture2D = null

# Shared reusable meshes (allocated once in setup)
var _slash_arc_mesh: ArrayMesh = null
var _annulus_xz_mesh: ArrayMesh = null
var _annulus_xy_mesh: ArrayMesh = null
var _wind_filament_mesh: BoxMesh = null
var _spark_mesh: ArrayMesh = null
var _debris_mesh: BoxMesh = null
var _feather_mesh: ArrayMesh = null
var _shard_mesh: ArrayMesh = null
var _caltrop_mesh: ArrayMesh = null
var _needle_mesh: CylinderMesh = null
var _jar_mesh: SphereMesh = null
var _bead_mesh: SphereMesh = null
var _plane_unit_mesh: PlaneMesh = null

# Active self-updating timed VFX slots
var _effects: Array[Dictionary] = []

# Pooled parabolic knockback preview (10 flowing glowing beads + ground ink warning seal)
var _kb_root: Node3D = null
var _kb_beads: Array[MeshInstance3D] = []
var _kb_bead_mat: StandardMaterial3D = null
var _kb_seal: MeshInstance3D = null
var _kb_seal_mat: ShaderMaterial = null
var _kb_from: Vector3 = Vector3.ZERO
var _kb_to: Vector3 = Vector3.ZERO
var _kb_is_creek: bool = false


func setup(root: Node3D) -> void:
	if root != null and is_instance_valid(root) and get_parent() != root:
		if get_parent() != null:
			get_parent().remove_child(self)
		root.add_child(self)
	_ensure_init()
	clear_all()


func _ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	if ResourceLoader.exists(TACTICAL_RING_SHADER_PATH):
		_ring_shader = load(TACTICAL_RING_SHADER_PATH) as Shader
	if ResourceLoader.exists(SLASH_ARC_SHADER_PATH):
		_slash_shader = load(SLASH_ARC_SHADER_PATH) as Shader
	if ResourceLoader.exists(SHOCK_RING_SHADER_PATH):
		_shock_ring_shader = load(SHOCK_RING_SHADER_PATH) as Shader

	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	sgrad.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
	_smoke_radial_tex = GradientTexture2D.new()
	_smoke_radial_tex.width = 64
	_smoke_radial_tex.height = 64
	_smoke_radial_tex.fill = GradientTexture2D.FILL_RADIAL
	_smoke_radial_tex.fill_from = Vector2(0.5, 0.5)
	_smoke_radial_tex.fill_to = Vector2(0.5, 0.04)
	_smoke_radial_tex.gradient = sgrad

	# Outer slender calligraphic arc (r_in = 1.08 leaves character chest/face cleanly open!)
	_slash_arc_mesh = _build_slash_arc_mesh(28, -96.0, 96.0, 1.08, 2.04)
	# Ultra-smooth 48-segment wide-feathered shockwave rings (soft ink-brush gradient, ZERO plastic rim!)
	_annulus_xz_mesh = _build_annulus_xz_mesh(0.70, 1.00, 48)
	_annulus_xy_mesh = _build_annulus_xy_mesh(0.84, 1.00, 48)

	# Sleek translucent ink-ribbon & tapered fine ember slivers (replaces blocky box sparks!)
	_wind_filament_mesh = BoxMesh.new()
	_wind_filament_mesh.size = Vector3(0.012, 0.012, 0.52)

	_spark_mesh = _build_spark_sliver_mesh(0.014, 0.18)

	_debris_mesh = BoxMesh.new()
	_debris_mesh.size = Vector3(0.07, 0.048, 0.08)

	_feather_mesh = _build_crow_feather_mesh()
	_shard_mesh = _build_diamond_mesh(0.046, 0.20)
	_caltrop_mesh = _build_caltrop_mesh(0.068)

	_needle_mesh = CylinderMesh.new()
	_needle_mesh.top_radius = 0.004
	_needle_mesh.bottom_radius = 0.017
	_needle_mesh.height = 0.54
	_needle_mesh.radial_segments = 8

	_jar_mesh = SphereMesh.new()
	_jar_mesh.radius = 0.115
	_jar_mesh.height = 0.22
	_jar_mesh.radial_segments = 12
	_jar_mesh.rings = 8

	_bead_mesh = SphereMesh.new()
	_bead_mesh.radius = 0.082
	_bead_mesh.height = 0.164
	_bead_mesh.radial_segments = 10
	_bead_mesh.rings = 6

	_plane_unit_mesh = PlaneMesh.new()
	_plane_unit_mesh.size = Vector2(2.0, 2.0)

	_build_knockback_preview_pool()


func _make_mi(mesh: Mesh, mat: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


func _make_unshaded_mat(col: Color, additive: bool = false, priority: int = 3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_color = col
	mat.render_priority = priority
	return mat


func _make_slash_mat(core_col: Color, ink_col: Color, arc_w: float, hdr: float, seed_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.render_priority = 5
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("ink_color", ink_col)
	mat.set_shader_parameter("progress", 0.08)
	mat.set_shader_parameter("arc_width", clampf(arc_w, 0.18, 0.56))
	mat.set_shader_parameter("hdr_boost", clampf(hdr, 1.15, 1.35))
	mat.set_shader_parameter("seed", seed_val)
	return mat


func _orient_neg_z_along(node: Node3D, dir: Vector3) -> void:
	var d := dir
	if d.length_squared() < 0.0001:
		d = Vector3(1.0, 0.0, 0.0)
	else:
		d = d.normalized()
	var up := Vector3.UP if absf(d.y) < 0.96 else Vector3.RIGHT
	node.basis = Basis.looking_at(d, up)


func _build_slash_arc_mesh(segs: int, start_deg: float, end_deg: float, r_in: float, r_out: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var s_rad := deg_to_rad(start_deg)
	var e_rad := deg_to_rad(end_deg)
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := lerpf(s_rad, e_rad, t)
		var ca := cos(a)
		var sa := sin(a)
		var lift := sin(t * PI) * 0.12
		verts.append(Vector3(ca * r_in, lift * 0.30, sa * r_in))
		uvs.append(Vector2(t, 0.0))
		verts.append(Vector3(ca * r_out, lift, sa * r_out))
		uvs.append(Vector2(t, 1.0))
		if i < segs:
			var b := i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_annulus_xz_mesh(r_in: float, r_out: float, segs: int = 48) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := t * TAU
		var sa := sin(a)
		var ca := cos(a)
		verts.append(Vector3(ca * r_in, 0.0, sa * r_in))
		uvs.append(Vector2(t, 0.0))
		verts.append(Vector3(ca * r_out, 0.0, sa * r_out))
		uvs.append(Vector2(t, 1.0))
		if i < segs:
			var b := i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_annulus_xy_mesh(r_in: float, r_out: float, segs: int = 48) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := t * TAU
		var sa := sin(a)
		var ca := cos(a)
		verts.append(Vector3(ca * r_in, sa * r_in, 0.0))
		uvs.append(Vector2(t, 0.0))
		verts.append(Vector3(ca * r_out, sa * r_out, 0.0))
		uvs.append(Vector2(t, 1.0))
		if i < segs:
			var b := i * 2
			indices.append(b)
			indices.append(b + 1)
			indices.append(b + 2)
			indices.append(b + 1)
			indices.append(b + 3)
			indices.append(b + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_diamond_mesh(w: float, h: float) -> ArrayMesh:
	# Tapered calligraphic ribbon sliver (sleek ink/ember wisp instead of blunt plastic diamond!)
	var hw := w * 0.44
	var hh := h * 0.5
	var verts := PackedVector3Array([
		Vector3(0.0, hh, 0.0),
		Vector3(hw, hh * 0.16, 0.0),
		Vector3(hw * 0.52, -hh * 0.38, 0.0),
		Vector3(0.0, -hh, 0.0),
		Vector3(-hw * 0.52, -hh * 0.38, 0.0),
		Vector3(-hw, hh * 0.16, 0.0),
	])
	var indices := PackedInt32Array([0, 1, 5, 1, 2, 5, 2, 4, 5, 2, 3, 4])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_spark_sliver_mesh(w: float, l: float) -> ArrayMesh:
	# Tapered dual-plane elongated spark sliver aligned along -Z (no blocky square ends!)
	var hw := w * 0.5
	var hl := l * 0.5
	var verts := PackedVector3Array([
		Vector3(0.0, 0.0, -hl), Vector3(hw, 0.0, -hl * 0.15), Vector3(0.0, 0.0, hl), Vector3(-hw, 0.0, -hl * 0.15),
		Vector3(0.0, 0.0, -hl), Vector3(0.0, hw, -hl * 0.15), Vector3(0.0, 0.0, hl), Vector3(0.0, -hw, -hl * 0.15),
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_caltrop_mesh(r: float = 0.068) -> ArrayMesh:
	# Authentic 4-pronged dark-iron tetrahedral wuxia caltrop (淬毒铁蒺藜 — ZERO neon green sphere!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips: Array[Vector3] = [
		Vector3(0.0, r, 0.0),
		Vector3(r * 0.94, -r * 0.34, 0.0),
		Vector3(-r * 0.47, -r * 0.34, r * 0.81),
		Vector3(-r * 0.47, -r * 0.34, -r * 0.81),
	]
	var core_r := r * 0.24
	for tip in tips:
		var d := tip.normalized()
		var up_v := Vector3.RIGHT if absf(d.y) > 0.9 else Vector3.UP
		var u1 := d.cross(up_v).normalized() * core_r
		var u2 := d.cross(u1).normalized() * core_r
		var b0 := u1
		var b1 := -u1 * 0.5 + u2 * 0.866
		var b2 := -u1 * 0.5 - u2 * 0.866
		for tri in [[b0, b1, tip], [b1, b2, tip], [b2, b0, tip]]:
			var p0: Vector3 = tri[0]
			var p1: Vector3 = tri[1]
			var p2: Vector3 = tri[2]
			var n := (p1 - p0).cross(p2 - p0).normalized()
			st.set_normal(n); st.add_vertex(p0)
			st.set_normal(n); st.add_vertex(p1)
			st.set_normal(n); st.add_vertex(p2)
	return st.commit()


## Realistic Curved Crow Feather Mesh (0.22m wide x 0.72m long, bowed rachis, pointed tip, 2 authentic barb notches!)
func _build_crow_feather_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Normalized spine stations t in [0..1] along length 0.72m: [t, left_w, right_w]
	# Includes subtle quill stem at bottom (t=0..0.14) and two distinct barb notches (left @ t=0.45, right @ t=0.70)
	var stations: Array = [
		[0.00, 0.008, 0.008],
		[0.14, 0.012, 0.012],
		[0.24, 0.068, 0.056],
		[0.36, 0.112, 0.088],
		[0.43, 0.118, 0.096],
		[0.46, 0.048, 0.098], # Left barb notch!
		[0.50, 0.114, 0.098],
		[0.64, 0.102, 0.090],
		[0.68, 0.094, 0.040], # Right barb notch!
		[0.72, 0.088, 0.082],
		[0.84, 0.058, 0.050],
		[0.94, 0.024, 0.020],
		[1.00, 0.002, 0.002],
	]

	var col_outer := Color(0.025, 0.025, 0.036, 0.98)
	var col_spine := Color(0.082, 0.090, 0.122, 0.98)

	var left_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	for s_arr: Array in stations:
		var t := float(s_arr[0])
		var lw := float(s_arr[1])
		var rw := float(s_arr[2])
		var y := (t - 0.5) * 0.72
		var x_bow := sin(t * PI) * 0.072 + t * t * 0.032
		var z_cup := sin(t * PI) * 0.042
		mid_pts.append(Vector3(x_bow, y, z_cup))
		left_pts.append(Vector3(x_bow - lw, y - lw * 0.16, z_cup - lw * 0.18))
		right_pts.append(Vector3(x_bow + rw, y - rw * 0.14, z_cup - rw * 0.18))

	for i in range(stations.size() - 1):
		# Left vane strip
		st.set_color(col_outer); st.add_vertex(left_pts[i])
		st.set_color(col_spine); st.add_vertex(mid_pts[i])
		st.set_color(col_spine); st.add_vertex(mid_pts[i + 1])
		st.set_color(col_outer); st.add_vertex(left_pts[i])
		st.set_color(col_spine); st.add_vertex(mid_pts[i + 1])
		st.set_color(col_outer); st.add_vertex(left_pts[i + 1])
		# Right vane strip
		st.set_color(col_spine); st.add_vertex(mid_pts[i])
		st.set_color(col_outer); st.add_vertex(right_pts[i])
		st.set_color(col_outer); st.add_vertex(right_pts[i + 1])
		st.set_color(col_spine); st.add_vertex(mid_pts[i])
		st.set_color(col_outer); st.add_vertex(right_pts[i + 1])
		st.set_color(col_spine); st.add_vertex(mid_pts[i + 1])

	return st.commit()


func _build_knockback_preview_pool() -> void:
	_kb_root = Node3D.new()
	_kb_root.name = "KnockbackArcPreview"
	_kb_root.visible = false
	add_child(_kb_root)

	_kb_bead_mat = _make_unshaded_mat(Color(1.0, 0.34, 0.16, 0.90), true, 4)
	_kb_beads.clear()
	for i in range(KNOCKBACK_BEAD_COUNT):
		var b := _make_mi(_bead_mesh, _kb_bead_mat, "KB_Bead_%d" % i)
		_kb_root.add_child(b)
		_kb_beads.append(b)

	_kb_seal_mat = ShaderMaterial.new()
	_kb_seal_mat.shader = _ring_shader
	_kb_seal_mat.render_priority = 4
	_kb_seal_mat.set_shader_parameter("mode", 2)
	_kb_seal_mat.set_shader_parameter("main_color", Color(0.98, 0.34, 0.18, 0.88))
	_kb_seal_mat.set_shader_parameter("ink_color", Color(0.05, 0.04, 0.04, 0.82))
	_kb_seal_mat.set_shader_parameter("danger_mode", 0.0)
	_kb_seal_mat.set_shader_parameter("intensity", 1.15)

	_kb_seal = _make_mi(_plane_unit_mesh, _kb_seal_mat, "KB_LandingSeal")
	_kb_seal.scale = Vector3(1.12, 1.0, 1.12)
	_kb_root.add_child(_kb_seal)


## Strictly Clamped Hit Flash Light: energy <= 1.15, omni_range <= 2.8m, attenuation = 2.4 -> ZERO under-bridge water bleed!
func _spawn_flash_light(pos: Vector3, col: Color, energy: float, radius: float, dur: float) -> void:
	var lt := OmniLight3D.new()
	var safe_e := minf(energy, 1.15)
	lt.light_color = col
	lt.light_energy = safe_e
	lt.omni_range = minf(radius, 2.8)
	lt.omni_attenuation = 2.4
	lt.shadow_enabled = false
	lt.position = pos
	add_child(lt)
	_effects.append({
		"kind": "light",
		"node": lt,
		"base_energy": safe_e,
		"age": 0.0,
		"dur": dur,
	})


func _spawn_slash_ribbon(center: Vector3, yaw_rad: float, roll_deg: float, pitch_deg: float, scale_m: float, core_col: Color, ink_col: Color, dur: float, delay: float, seed_val: float, arc_w: float = 0.44, hdr: float = 1.26) -> void:
	var mat := _make_slash_mat(core_col, ink_col, arc_w, hdr, seed_val)
	var mi := _make_mi(_slash_arc_mesh, mat, "SlashArc")
	mi.position = center
	mi.rotation = Vector3(deg_to_rad(pitch_deg), yaw_rad, deg_to_rad(roll_deg))
	mi.scale = Vector3(scale_m * 0.86, scale_m, scale_m * 0.86)
	mi.visible = (delay <= 0.001)
	add_child(mi)
	_effects.append({
		"kind": "slash",
		"node": mi,
		"mat": mat,
		"base_scale": scale_m,
		"base_yaw": yaw_rad,
		"age": -delay,
		"dur": dur,
	})


func _spawn_spark_fan(origin: Vector3, main_dir: Vector3, count: int, col_a: Color, col_b: Color, speed_min: float, speed_max: float, dur: float, mesh_override: Mesh = null, additive: bool = true, gravity_y: float = -6.5) -> void:
	var root := Node3D.new()
	root.position = origin
	add_child(root)

	# Soften any overly bright/pure-white spark tints into warm-gold / muted ink-cyan painterly wisps
	var soft_a := Color(minf(col_a.r, 0.94), minf(col_a.g, 0.84), minf(col_a.b, 0.72), minf(col_a.a, 0.74))
	var soft_b := Color(minf(col_b.r, 0.90), minf(col_b.g, 0.80), minf(col_b.b, 0.72), minf(col_b.a, 0.74))
	var mat_a := _make_unshaded_mat(soft_a, false, 5)
	var mat_b := _make_unshaded_mat(soft_b, false, 5)
	var pieces: Array[Dictionary] = []
	var fwd := main_dir.normalized() if main_dir.length_squared() > 0.001 else Vector3(1.0, 0.2, 0.0)
	var right := fwd.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(fwd).normalized()
	var use_mesh: Mesh = mesh_override if mesh_override != null else _spark_mesh

	for i in range(count):
		var use_b := (i % 3 == 0)
		var mi := _make_mi(use_mesh, mat_b if use_b else mat_a, "Sp_%d" % i)
		var spread_a := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.35, 0.35)
		var cone_r := randf_range(0.28, 0.92)
		var dir_v := (fwd * randf_range(0.35, 1.15) + right * cos(spread_a) * cone_r + up * (sin(spread_a) * cone_r + 0.28)).normalized()
		var spd := randf_range(speed_min, speed_max)
		mi.position = dir_v * randf_range(0.05, 0.20)
		var sc := randf_range(0.56, 0.96)
		mi.scale = Vector3.ONE * sc
		_orient_neg_z_along(mi, dir_v)
		root.add_child(mi)
		pieces.append({
			"node": mi,
			"vel": dir_v * spd,
			"spin": Vector3(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0)),
			"orient_vel": (mesh_override == null),
			"base_scale": sc,
		})

	_effects.append({
		"kind": "particles",
		"node": root,
		"mat_a": mat_a,
		"mat_b": mat_b,
		"col_a": soft_a,
		"col_b": soft_b,
		"pieces": pieces,
		"gravity": gravity_y,
		"drag": 2.6,
		"age": 0.0,
		"dur": dur,
	})


## Dedicated 24 Matte Black Curved Crow Feathers burst (high readability against night sky, bridge, and characters!)
func _spawn_crow_feathers(center: Vector3, count: int = 24, dur: float = 0.92) -> void:
	var root := Node3D.new()
	root.name = "CrowFeatherBurst"
	root.position = center
	add_child(root)

	var fmat := _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.97), false, 6)
	fmat.vertex_color_use_as_albedo = true
	var pieces: Array[Dictionary] = []

	for i in range(count):
		var mi := _make_mi(_feather_mesh, fmat, "CrowFeather_%d" % i)
		# Wide golden-angle 360° dispersion starting clear of the central face so every feather silhouette reads cleanly!
		var ang := float(i) * 2.39996 + randf_range(-0.22, 0.22)
		var ring_r := randf_range(0.45, 1.25)
		var y_off := randf_range(-0.35, 0.95)
		var dir_out := Vector3(cos(ang), randf_range(0.18, 0.82), sin(ang)).normalized()
		mi.position = Vector3(cos(ang) * ring_r, y_off, sin(ang) * ring_r)
		mi.rotation = Vector3(randf_range(-1.2, 1.2), randf_range(0.0, TAU), randf_range(-1.2, 1.2))
		var sc := randf_range(0.76, 1.32)
		mi.scale = Vector3.ONE * sc
		root.add_child(mi)
		pieces.append({
			"node": mi,
			"vel": dir_out * randf_range(2.2, 5.2),
			"spin": Vector3(randf_range(-4.5, 4.5), randf_range(-5.5, 5.5), randf_range(-4.5, 4.5)),
			"orient_vel": false,
			"base_scale": sc,
		})

	_effects.append({
		"kind": "particles",
		"node": root,
		"mat_a": fmat,
		"mat_b": fmat,
		"col_a": Color(1.0, 1.0, 1.0, 0.97),
		"col_b": Color(1.0, 1.0, 1.0, 0.97),
		"pieces": pieces,
		"gravity": -1.15,
		"drag": 1.65,
		"age": 0.0,
		"dur": dur,
	})


## 8 Sleek Directional Wind-Pressure Filaments shooting from caster palm toward target chest!
func _spawn_wind_filaments(start_pt: Vector3, fwd: Vector3, col: Color, dur: float = 0.34) -> void:
	var root := Node3D.new()
	root.name = "PalmWindFilaments"
	root.position = start_pt
	add_child(root)

	var qi_col := Color(lerpf(col.r, 0.84, 0.30), lerpf(col.g, 0.78, 0.30), lerpf(col.b, 0.62, 0.30), 0.40)
	var ink_col := Color(0.05, 0.07, 0.09, 0.54)
	var mat_qi := _make_unshaded_mat(qi_col, false, 5)
	var mat_ink := _make_unshaded_mat(ink_col, false, 4)
	var right := fwd.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(fwd).normalized()

	var pieces: Array[Dictionary] = []
	for i in range(8):
		var a := float(i) * (TAU / 8.0) + 0.25
		var rad := 0.20 + float(i % 2) * 0.20
		var off := right * cos(a) * rad + up * sin(a) * rad
		var use_ink := (i % 2 == 0)
		var mi := _make_mi(_wind_filament_mesh, mat_ink if use_ink else mat_qi, "WindLine_%d" % i)
		mi.position = off + fwd * randf_range(0.05, 0.32)
		var dir_v := (fwd + off * 0.24).normalized()
		_orient_neg_z_along(mi, dir_v)
		var sc := randf_range(0.75, 1.15)
		mi.scale = Vector3(1.0, 1.0, sc)
		root.add_child(mi)
		pieces.append({
			"node": mi,
			"vel": dir_v * randf_range(5.0, 7.6),
			"spin": Vector3.ZERO,
			"orient_vel": true,
			"base_scale": sc,
		})

	_effects.append({
		"kind": "particles",
		"node": root,
		"mat_a": mat_qi,
		"mat_b": mat_ink,
		"col_a": qi_col,
		"col_b": ink_col,
		"pieces": pieces,
		"gravity": 0.0,
		"drag": 2.2,
		"age": 0.0,
		"dur": dur,
	})


func _spawn_ground_shock_ring(pos: Vector3, col: Color, start_r: float, end_r: float, dur: float, mode_val: int = 0) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _ring_shader
	mat.render_priority = 4
	mat.set_shader_parameter("mode", mode_val)
	mat.set_shader_parameter("main_color", col)
	mat.set_shader_parameter("ink_color", Color(0.04, 0.035, 0.035, 0.78))
	mat.set_shader_parameter("pulse_speed", 4.0)
	mat.set_shader_parameter("broken_state", 0.0)
	mat.set_shader_parameter("intensity", 1.05)

	var mi := _make_mi(_plane_unit_mesh, mat, "GroundShockRing")
	mi.position = Vector3(pos.x, pos.y + 0.06, pos.z)
	mi.scale = Vector3(start_r, 1.0, start_r)
	add_child(mi)
	_effects.append({
		"kind": "ground_ring",
		"node": mi,
		"mat": mat,
		"col": col,
		"start_r": start_r,
		"end_r": end_r,
		"age": 0.0,
		"dur": dur,
	})


func _spawn_3d_ring(pos: Vector3, col: Color, start_s: float, end_s: float, dur: float, rot_deg: Vector3, additive: bool = false) -> void:
	var soft_col := Color(col.r, col.g, col.b, minf(col.a, 0.56))
	var mat: Material
	if _shock_ring_shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = _shock_ring_shader
		smat.render_priority = 5
		smat.set_shader_parameter("ring_color", soft_col)
		smat.set_shader_parameter("ink_color", Color(0.05, 0.045, 0.04, 0.62))
		smat.set_shader_parameter("seed", randf_range(0.0, 9.5))
		mat = smat
	else:
		mat = _make_unshaded_mat(soft_col, additive, 5)
	var mi := _make_mi(_annulus_xz_mesh, mat, "BurstRing3D")
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = Vector3(start_s, 1.0, start_s)
	add_child(mi)
	_effects.append({
		"kind": "ring3d",
		"node": mi,
		"mat": mat,
		"col": soft_col,
		"start_s": start_s,
		"end_s": end_s,
		"age": 0.0,
		"dur": dur,
	})


## 1. Slender Guofeng Calligraphic Ink Slash / Sword Arc + Directional Sparks + Clamped Hit Flash
func play_slash_arc(caster_pos: Vector3, target_pos: Vector3, style: String = "blade", col: Color = Color(0.88, 0.94, 0.98)) -> void:
	_ensure_init()
	var dir := Vector3(target_pos.x - caster_pos.x, 0.0, target_pos.z - caster_pos.z)
	if dir.length_squared() < 0.001:
		dir = Vector3(1.0, 0.0, 0.0)
	else:
		dir = dir.normalized()
	var base_yaw := atan2(-dir.z, dir.x)
	var hit_center := target_pos + Vector3(0.0, 1.08, 0.0) - dir * 0.25
	var ink := Color(0.015, 0.015, 0.020, 0.97)

	if style == "wind_thrust":
		# 2 bold Sumi-ink Feibai + frost-cyan sword arcs (thick jet-black core + dry-brush white streaks!)
		_spawn_slash_ribbon(hit_center, base_yaw - 0.10, -26.0, 34.0, 1.16, Color(0.74, 0.94, 1.0, 0.97), ink, 0.36, 0.0, 1.3, 0.58, 1.24)
		_spawn_slash_ribbon(hit_center + Vector3(0.0, 0.12, 0.0), base_yaw + 0.18, 28.0, 30.0, 1.06, Color(0.86, 0.96, 1.0, 0.96), ink, 0.36, 0.04, 4.7, 0.54, 1.22)
	elif style == "counter":
		_spawn_slash_ribbon(hit_center, base_yaw + 0.10, -32.0, 32.0, 1.20, Color(0.64, 0.96, 0.90, 0.97), ink, 0.38, 0.0, 2.5, 0.58, 1.24)
		_spawn_slash_ribbon(hit_center + Vector3(0.0, 0.10, 0.0), base_yaw - 0.14, 26.0, 28.0, 1.06, Color(0.94, 0.88, 0.70, 0.95), ink, 0.36, 0.04, 6.1, 0.52, 1.20)
	else:
		_spawn_slash_ribbon(hit_center, base_yaw, -24.0, 30.0, 1.16, col, ink, 0.38, 0.0, 0.9, 0.58, 1.22)
		_spawn_slash_ribbon(hit_center + Vector3(0.0, 0.08, 0.0), base_yaw + 0.20, 26.0, 28.0, 1.02, col.lightened(0.15), ink, 0.36, 0.045, 5.4, 0.52, 1.20)

	_spawn_spark_fan(target_pos + Vector3(0.0, 1.08, 0.0), dir, 10, Color(1.0, 0.88, 0.54, 0.92), Color(0.03, 0.03, 0.035, 0.95), 3.0, 6.6, 0.38, null, false)
	_spawn_flash_light(target_pos + Vector3(0.0, 1.45, 0.0), col, 0.78, 2.3, 0.13)


## 2. Palm Shockwave (崩山推掌 / 拂柳风掌):
##    3 Ultra-Slender 48-seg Concentric Wind Rings (alpha <= 0.54, NO cone/blob!) + 8 Wind Filaments + Ground Rock Dust!
func play_palm_shockwave(caster_pos: Vector3, target_pos: Vector3, col: Color = Color(0.95, 0.86, 0.56)) -> void:
	_ensure_init()
	var palm_origin := caster_pos + Vector3(0.0, 1.08, 0.0)
	var impact_pt := target_pos + Vector3(0.0, 1.06, 0.0)
	var diff := impact_pt - palm_origin
	var dist := maxf(1.2, diff.length())
	var fwd := diff / dist if diff.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
	# Strictly framed BETWEEN Shen Juan's palm and enemy chest so neither character is swallowed!
	var start_pt := palm_origin + fwd * 0.48
	var end_pt := impact_pt - fwd * 0.05

	var pale_qi := Color(
		lerpf(col.r, 0.95, 0.38),
		lerpf(col.g, 0.94, 0.38),
		lerpf(col.b, 0.84, 0.35),
		0.54
	)

	for i in range(3):
		var holder := Node3D.new()
		holder.name = "PalmWindRing_%d" % i
		holder.position = start_pt
		_orient_neg_z_along(holder, fwd)
		var delay := float(i) * 0.038
		holder.visible = (delay <= 0.001)
		add_child(holder)

		var ring_col := pale_qi if i != 1 else Color(0.94, 0.96, 0.90, 0.50)
		var mat_outer := _make_unshaded_mat(ring_col, false, 5)
		var mat_ink := _make_unshaded_mat(Color(0.03, 0.03, 0.035, 0.74), false, 4)
		var mi_outer := _make_mi(_annulus_xy_mesh, mat_outer, "WindQiRing")
		var mi_ink := _make_mi(_annulus_xy_mesh, mat_ink, "InkHairline")
		mi_ink.scale = Vector3(1.05, 1.05, 1.0)
		mi_ink.position = Vector3(0.0, 0.0, 0.02)
		holder.add_child(mi_outer)
		holder.add_child(mi_ink)

		_effects.append({
			"kind": "palm_ring",
			"node": holder,
			"mat_a": mat_outer,
			"mat_b": mat_ink,
			"col_a": ring_col,
			"from": start_pt + fwd * (0.10 * float(i)),
			"to": end_pt + fwd * (0.20 * float(i)),
			"start_s": 0.36 + float(i) * 0.04,
			"end_s": 1.36 - float(i) * 0.12,
			"age": -delay,
			"dur": 0.38,
		})

	# 8 sleek directional wind-pressure filaments shooting straight from palm to enemy
	_spawn_wind_filaments(start_pt, fwd, pale_qi, 0.34)
	# Compact grounded ink ripple + 8 small bluestone debris chips + crisp restrained sparks
	_spawn_ground_shock_ring(target_pos, Color(0.88, 0.78, 0.54, 0.58), 0.38, 1.48, 0.38, 0)
	_spawn_spark_fan(impact_pt, fwd, 8, Color(0.98, 0.92, 0.68, 0.84), Color(0.06, 0.055, 0.05, 0.80), 2.8, 6.2, 0.36, null, false)
	_spawn_spark_fan(target_pos + Vector3(0.0, 0.26, 0.0), (fwd + Vector3(0.0, 0.42, 0.0)).normalized(), 8, Color(0.46, 0.44, 0.40, 0.90), Color(0.24, 0.22, 0.20, 0.88), 2.0, 4.6, 0.48, _debris_mesh, false, -11.0)
	# Strictly clamped flash light raised to y+1.45m (ZERO under-bridge water yellow glare!)
	_spawn_flash_light(target_pos + Vector3(0.0, 1.45, 0.0), pale_qi, 1.05, 2.6, 0.16)


## 3. Cold Crow Execution (寒鸦处决):
##    2 Bold Charred-Ink Sumi-e Feibai X-Cross Slash Arcs (camera-angled for crisp X-cut!) + 24 Curved Matte Black Crow Feathers!
func play_execute_cross(target_pos: Vector3) -> void:
	_ensure_init()
	var center := target_pos + Vector3(0.0, 1.15, 0.0)
	var ink_deep := Color(0.012, 0.012, 0.016, 0.98)

	# 2 unmistakable crossed diagonal Sumi-e Feibai X arcs tilted cleanly toward the tactical camera (thick black ink core + paper-white Feibai + vermilion/frost edge!)
	_spawn_slash_ribbon(center + Vector3(-0.08, 0.14, 0.10), 0.35, 42.0, 52.0, 1.32, Color(0.94, 0.26, 0.18, 0.97), ink_deep, 0.46, 0.0, 1.7, 0.64, 1.24)
	_spawn_slash_ribbon(center + Vector3(0.08, 0.04, 0.14), -0.42, -44.0, 48.0, 1.26, Color(0.84, 0.93, 0.98, 0.97), ink_deep, 0.46, 0.025, 6.4, 0.60, 1.22)

	# 24 authentic curved matte-black crow feathers with barb notches scattering visibly across the frame!
	_spawn_crow_feathers(center, 24, 0.95)

	# Grounded dark-ink shock ring + restrained vermilion-gold impact sparks (NO bright white wash ring over Boss Cao!)
	_spawn_ground_shock_ring(target_pos, Color(0.86, 0.26, 0.20, 0.56), 0.42, 1.62, 0.40, 0)
	_spawn_spark_fan(center, Vector3(0.35, 0.35, 0.25).normalized(), 12, Color(0.98, 0.38, 0.24, 0.92), Color(0.02, 0.02, 0.025, 0.96), 2.8, 6.2, 0.40, null, false)
	_spawn_flash_light(target_pos + Vector3(0.0, 1.50, 0.0), Color(0.95, 0.58, 0.44), 0.78, 2.3, 0.15)


## 4. Projectile Arcs (throw_wine / ice_needle / yang_flame_sword / poison_mist / silver_needle_ap)
func play_projectile_arc(from_pos: Vector3, to_pos: Vector3, kind: String) -> void:
	_ensure_init()
	var start_p := from_pos + Vector3(0.0, 1.15, 0.0)
	var end_p := to_pos + Vector3(0.0, 0.85 if kind != "throw_wine" else 0.18, 0.0)
	var fwd := (end_p - start_p)
	if fwd.length_squared() < 0.001:
		fwd = Vector3(1.0, 0.0, 0.0)
	else:
		fwd = fwd.normalized()

	if kind == "ice_needle":
		var right := fwd.cross(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.RIGHT
		for i in range(3):
			var lat := (float(i) - 1.0) * 0.26
			var p_root := Node3D.new()
			p_root.position = start_p + right * lat
			_orient_neg_z_along(p_root, fwd)
			add_child(p_root)
			var nmat := _make_unshaded_mat(Color(0.46, 0.80, 0.88, 0.74), false, 5)
			var nmi := _make_mi(_needle_mesh, nmat, "IceNeedle_%d" % i)
			nmi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			p_root.add_child(nmi)
			_effects.append({
				"kind": "projectile",
				"proj_type": kind,
				"node": p_root,
				"from": start_p + right * lat,
				"to": end_p + right * (lat * 0.45),
				"arc_h": 0.22,
				"spin": false,
				"impact_once": (i == 1),
				"age": -float(i) * 0.025,
				"dur": 0.19,
			})
	elif kind == "yang_flame_sword":
		var p_root := Node3D.new()
		p_root.position = start_p
		_orient_neg_z_along(p_root, fwd)
		add_child(p_root)
		var fmat := _make_slash_mat(Color(1.0, 0.52, 0.14, 0.95), Color(0.05, 0.02, 0.015, 0.95), 0.44, 1.32, 3.1)
		fmat.set_shader_parameter("progress", 0.85)
		var wave_mi := _make_mi(_slash_arc_mesh, fmat, "FlameWave")
		wave_mi.rotation_degrees = Vector3(0.0, 90.0, 90.0)
		wave_mi.scale = Vector3(0.72, 0.72, 0.72)
		p_root.add_child(wave_mi)
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.52, 0.16)
		fl.light_energy = 1.10
		fl.omni_range = 2.8
		fl.omni_attenuation = 2.4
		fl.shadow_enabled = false
		p_root.add_child(fl)
		_effects.append({
			"kind": "projectile",
			"proj_type": kind,
			"node": p_root,
			"from": start_p,
			"to": end_p,
			"arc_h": 0.28,
			"spin": false,
			"impact_once": true,
			"age": 0.0,
			"dur": 0.20,
		})
	elif kind == "silver_needle_ap":
		var right := fwd.cross(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.RIGHT
		for i in range(3):
			var lat := (float(i) - 1.0) * 0.24
			var p_root := Node3D.new()
			p_root.position = start_p + right * lat
			_orient_neg_z_along(p_root, fwd)
			add_child(p_root)
			var gmat := _make_unshaded_mat(Color(0.42, 0.84, 0.68, 0.74), false, 5)
			var gmi := _make_mi(_needle_mesh, gmat, "SilverNeedle_%d" % i)
			gmi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			gmi.scale = Vector3(0.85, 0.75, 0.85)
			p_root.add_child(gmi)
			_effects.append({
				"kind": "projectile",
				"proj_type": kind,
				"node": p_root,
				"from": start_p + right * lat,
				"to": end_p + Vector3(0.0, 0.25, 0.0),
				"arc_h": 0.95,
				"spin": false,
				"impact_once": (i == 1),
				"age": -float(i) * 0.03,
				"dur": 0.24,
			})
	elif kind == "poison_mist":
		# Cluster of 4 tiny dark-iron forged caltrops (淬毒铁蒺藜) + faint muted jade-ink smoke trail (ZERO neon green sphere!)
		var right := fwd.cross(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.RIGHT
		var iron_mat := StandardMaterial3D.new()
		iron_mat.albedo_color = Color(0.16, 0.20, 0.19, 1.0)
		iron_mat.metallic = 0.68
		iron_mat.roughness = 0.40
		iron_mat.emission_enabled = true
		iron_mat.emission = Color(0.14, 0.34, 0.18)
		iron_mat.emission_energy_multiplier = 0.35
		for ci in range(4):
			var lat := (float(ci) - 1.5) * 0.18
			var p_root := Node3D.new()
			p_root.position = start_p + right * lat
			add_child(p_root)
			var cmi := _make_mi(_caltrop_mesh, iron_mat, "IronCaltrop_%d" % ci)
			p_root.add_child(cmi)
			_effects.append({
				"kind": "projectile",
				"proj_type": kind,
				"node": p_root,
				"from": start_p + right * lat,
				"to": end_p + right * (lat * 1.45) + Vector3(0.0, 0.12, 0.0),
				"arc_h": 1.15 + float(ci % 2) * 0.22,
				"spin": true,
				"impact_once": (ci == 1),
				"age": -float(ci) * 0.018,
				"dur": 0.20,
			})
		# Faint muted sage-ink launch wisp
		if _smoke_radial_tex != null:
			var sm_mat := StandardMaterial3D.new()
			sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			sm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			sm_mat.albedo_texture = _smoke_radial_tex
			sm_mat.albedo_color = Color(0.22, 0.44, 0.26, 0.36)
			sm_mat.render_priority = 4
			var wq := QuadMesh.new()
			wq.size = Vector2(0.38, 0.38)
			var w_root := Node3D.new()
			w_root.position = start_p + fwd * 0.25
			add_child(w_root)
			var wmi := _make_mi(wq, sm_mat, "PoisonWisp")
			w_root.add_child(wmi)
			_effects.append({
				"kind": "projectile",
				"proj_type": "poison_wisp",
				"node": w_root,
				"from": start_p + fwd * 0.25,
				"to": end_p + Vector3(0.0, 0.22, 0.0),
				"arc_h": 0.92,
				"spin": false,
				"impact_once": false,
				"age": 0.02,
				"dur": 0.22,
			})
	else:
		# Shaded terracotta wine jug (compact, lit clay material with ceramic neck rim)
		var p_root := Node3D.new()
		p_root.position = start_p
		add_child(p_root)
		var jmat := StandardMaterial3D.new()
		jmat.albedo_color = Color(0.46, 0.25, 0.15, 1.0)
		jmat.roughness = 0.72
		jmat.metallic = 0.04
		var jmi := _make_mi(_jar_mesh, jmat, "LobWineJar")
		p_root.add_child(jmi)
		var neck := CylinderMesh.new()
		neck.top_radius = 0.055
		neck.bottom_radius = 0.075
		neck.height = 0.08
		neck.radial_segments = 10
		var nmi := _make_mi(neck, jmat, "LobWineNeck")
		nmi.position = Vector3(0.0, 0.12, 0.0)
		p_root.add_child(nmi)
		_effects.append({
			"kind": "projectile",
			"proj_type": kind,
			"node": p_root,
			"from": start_p,
			"to": end_p,
			"arc_h": 1.85,
			"spin": true,
			"impact_once": true,
			"age": 0.0,
			"dur": 0.22,
		})


func _spawn_projectile_impact(kind: String, pos: Vector3) -> void:
	if kind == "throw_wine":
		_spawn_spark_fan(pos + Vector3(0.0, 0.22, 0.0), Vector3.UP, 9, Color(0.84, 0.52, 0.16, 0.76), Color(0.42, 0.22, 0.11, 0.78), 1.8, 4.0, 0.34, _debris_mesh, false, -10.0)
	elif kind == "ice_needle":
		_spawn_spark_fan(pos, Vector3.UP, 7, Color(0.48, 0.78, 0.86, 0.72), Color(0.18, 0.42, 0.52, 0.70), 1.8, 4.4, 0.34, _shard_mesh, false, -3.5)
		_spawn_3d_ring(pos, Color(0.52, 0.84, 0.92, 0.40), 0.30, 1.45, 0.28, Vector3(12.0, 20.0, 8.0), false)
		_spawn_flash_light(pos + Vector3(0.0, 0.60, 0.0), Color(0.52, 0.86, 0.95), 0.95, 2.5, 0.14)
	elif kind == "yang_flame_sword":
		_spawn_spark_fan(pos, Vector3.UP, 10, Color(0.94, 0.62, 0.18, 0.76), Color(0.86, 0.28, 0.06, 0.74), 2.4, 5.4, 0.34, null, false)
		_spawn_flash_light(pos + Vector3(0.0, 0.60, 0.0), Color(0.96, 0.46, 0.14), 1.05, 2.7, 0.16)
	elif kind == "poison_mist":
		_spawn_3d_ring(pos, Color(0.28, 0.78, 0.32, 0.40), 0.45, 2.05, 0.36, Vector3(0.0, 0.0, 0.0), false)
		_spawn_spark_fan(pos, Vector3.UP, 8, Color(0.28, 0.74, 0.34, 0.68), Color(0.12, 0.36, 0.16, 0.68), 1.5, 3.3, 0.42, _shard_mesh, false, -1.2)
	elif kind == "silver_needle_ap":
		_spawn_3d_ring(pos, Color(0.38, 0.86, 0.70, 0.44), 0.40, 1.42, 0.36, Vector3(0.0, 0.0, 0.0), false)
		_spawn_flash_light(pos + Vector3(0.0, 0.60, 0.0), Color(0.42, 0.88, 0.72), 0.90, 2.4, 0.16)
	elif kind == "fan_dart":
		_spawn_spark_fan(pos, Vector3.UP, 14, Color(1.0, 0.84, 0.34, 0.94), Color(0.96, 0.42, 0.14, 0.90), 2.8, 6.2, 0.38, _shard_mesh, false, -5.5)
		_spawn_3d_ring(pos, Color(1.0, 0.78, 0.32, 0.72), 0.34, 1.85, 0.32, Vector3(24.0, 35.0, 14.0), false)
		_spawn_ground_shock_ring(Vector3(pos.x, pos.y - 0.85, pos.z), Color(0.96, 0.76, 0.30, 0.56), 0.30, 1.65, 0.32, 0)
		_spawn_flash_light(pos + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.76, 0.28), 1.45, 3.6, 0.18)


## 4b. Huasanye Signature Secret-Weapon Barrage (【折扇飞蝗】 / 【玄铁碎势】):
## Sweeping ink-gold iron-fan arc + 5 curved fan-dart streak ribbons + immediate impact sparks & golden ring!
func play_fan_dart_barrage(from_pos: Vector3, to_pos: Vector3, is_heavy: bool = false) -> void:
	_ensure_init()
	var start_p := from_pos + Vector3(0.0, 1.18, 0.0)
	var end_p := to_pos + Vector3(0.0, 1.02, 0.0)
	var raw_d := end_p - start_p
	var span := maxf(1.2, raw_d.length())
	var fwd := raw_d.normalized() if raw_d.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
	var right := fwd.cross(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var base_yaw := atan2(fwd.x, fwd.z)

	# 1. Dynamic ink-gold folding-fan wrist flourish arc right in front of Huasanye
	var fan_col := Color(1.0, 0.62, 0.18, 0.96) if is_heavy else Color(1.0, 0.82, 0.36, 0.94)
	_spawn_slash_ribbon(
		start_p + fwd * 0.45,
		base_yaw,
		-14.0,
		10.0,
		1.35 if is_heavy else 1.15,
		fan_col,
		Color(0.05, 0.04, 0.03, 0.92),
		0.36,
		0.0,
		3.7,
		0.50,
		1.38
	)

	# 2. Five (or seven) staggered steel-and-gold locust darts with sleek tapered diamond-needle ink-gold streak tails strictly along +Z!
	var dart_cnt := 7 if is_heavy else 5
	var ribbon_len := clampf(span * 0.40, 1.35, 2.55)
	var ribbon_w := 0.095 if is_heavy else 0.078
	var dart_ribbon_mesh := _build_tapered_dart_ribbon(ribbon_len, ribbon_w)
	var ink_ribbon_mesh := _build_tapered_dart_ribbon(ribbon_len * 0.90, ribbon_w * 1.48)
	var gold_tail_mat := StandardMaterial3D.new()
	gold_tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_tail_mat.vertex_color_use_as_albedo = true
	gold_tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_tail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gold_tail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold_tail_mat.no_depth_test = false
	gold_tail_mat.render_priority = 7
	var ink_tail_mat := _make_unshaded_mat(Color(0.05, 0.04, 0.03, 0.72), false, 6)
	var steel_mat := _make_unshaded_mat(Color(1.0, 0.97, 0.86, 0.98), true, 8)
	for di in range(dart_cnt):
		var frac := (float(di) - float(dart_cnt - 1) * 0.5)
		var norm_i := float(di) / float(max(1, dart_cnt - 1))
		var lat_start := frac * 0.20
		var lat_end := frac * 0.26
		var arc_h := 0.28 + absf(frac) * 0.14
		var p_root := Node3D.new()
		var p_start := start_p + right * lat_start + Vector3(0.0, 0.05 * absf(frac), 0.0)
		var p_end := end_p + right * lat_end + Vector3(0.0, 0.07 * frac, 0.0)
		p_root.position = p_start
		_orient_neg_z_along(p_root, (p_end - p_start).normalized())
		add_child(p_root)

		# Crisp forged locust dart head
		var dhead := _make_mi(_needle_mesh, steel_mat, "FanDartHead_%d" % di)
		dhead.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		dhead.scale = Vector3(1.85, 2.05, 1.85)
		p_root.add_child(dhead)

		# Sleek crossed tapered golden-amber streak ribbon strictly aligned along +Z tail (ZERO blocky crossbars!)
		var t_gold := _make_mi(dart_ribbon_mesh, gold_tail_mat, "FanDartRibbon_%d" % di)
		p_root.add_child(t_gold)

		var t_ink := _make_mi(ink_ribbon_mesh, ink_tail_mat, "FanDartInk_%d" % di)
		t_ink.position = Vector3(0.0, -0.015, 0.05)
		p_root.add_child(t_ink)

		# Stagger volley smoothly so darts form a cascading curved fan stream across the flight corridor
		var stagger_age := lerpf(0.16, 0.01, norm_i)
		_effects.append({
			"kind": "projectile",
			"proj_type": "fan_dart",
			"node": p_root,
			"from": p_start,
			"to": p_end,
			"arc_h": arc_h,
			"spin": false,
			"impact_once": (di == dart_cnt / 2),
			"age": stagger_age,
			"dur": 0.30,
		})

	# 3. Calligraphic wind filaments + bold golden-crimson impact burst (X-slash + additive metallic sparks + shockwave) on target!
	_spawn_wind_filaments(start_p + fwd * 0.35, fwd, Color(1.0, 0.80, 0.32, 0.88), 0.36)
	_spawn_slash_ribbon(end_p + Vector3(0.0, 0.08, 0.0), base_yaw + 0.65, 38.0, 12.0, 1.05 if is_heavy else 0.86, Color(1.0, 0.86, 0.36, 0.96), Color(0.05, 0.04, 0.03, 0.90), 0.32, 0.0, 5.1, 0.44, 1.48)
	_spawn_slash_ribbon(end_p + Vector3(0.0, 0.08, 0.0), base_yaw - 0.55, -42.0, -8.0, 0.96 if is_heavy else 0.78, Color(1.0, 0.60, 0.18, 0.92), Color(0.05, 0.04, 0.03, 0.88), 0.32, 0.0, 8.3, 0.40, 1.42)
	_spawn_spark_fan(end_p, -fwd * 0.45 + Vector3(0.0, 0.68, 0.0), 18 if is_heavy else 14, Color(1.0, 0.88, 0.38, 0.98), Color(1.0, 0.48, 0.14, 0.96), 2.8, 6.4, 0.44, _shard_mesh, true, -5.5)
	_spawn_3d_ring(end_p, Color(1.0, 0.82, 0.34, 0.86), 0.30, 1.85 if is_heavy else 1.56, 0.36, Vector3(26.0, rad_to_deg(base_yaw), 16.0), true)
	_spawn_flash_light(start_p + fwd * 0.4, Color(1.0, 0.80, 0.36), 1.15, 2.8, 0.18)
	_spawn_flash_light(end_p + Vector3(0.0, 0.3, 0.0), Color(1.0, 0.76, 0.28), 1.15, 2.8, 0.24)


func _build_tapered_dart_ribbon(length_m: float, half_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := -0.06
	var z1 := length_m * 0.16
	var z2 := length_m * 0.56
	var z3 := length_m
	var c0 := Color(1.0, 0.98, 0.86, 0.96)
	var c1 := Color(1.0, 0.84, 0.36, 0.88)
	var c2 := Color(0.98, 0.52, 0.14, 0.42)
	var c3 := Color(0.90, 0.32, 0.08, 0.0)
	var stations := [
		[z0, 0.008, c0],
		[z1, half_w, c1],
		[z2, half_w * 0.52, c2],
		[z3, 0.003, c3],
	]
	# Two crossed blades strictly along +Z (horizontal XZ blade + vertical YZ blade) so silhouette tapers smoothly from EVERY camera angle!
	for blade in range(2):
		for si in range(stations.size() - 1):
			var za: float = stations[si][0]
			var wa: float = stations[si][1]
			var ca: Color = stations[si][2]
			var zb: float = stations[si + 1][0]
			var wb: float = stations[si + 1][1]
			var cb: Color = stations[si + 1][2]
			var la := Vector3(-wa, 0.0, za) if blade == 0 else Vector3(0.0, -wa, za)
			var ra := Vector3(wa, 0.0, za) if blade == 0 else Vector3(0.0, wa, za)
			var lb := Vector3(-wb, 0.0, zb) if blade == 0 else Vector3(0.0, -wb, zb)
			var rb := Vector3(wb, 0.0, zb) if blade == 0 else Vector3(0.0, wb, zb)
			st.set_color(ca); st.add_vertex(la)
			st.set_color(ca); st.add_vertex(ra)
			st.set_color(cb); st.add_vertex(rb)
			st.set_color(ca); st.add_vertex(la)
			st.set_color(cb); st.add_vertex(rb)
			st.set_color(cb); st.add_vertex(lb)
	return st.commit()


## 5. Crisp Restrained Hit Burst + Shattered-Guard Poise Break Wave (NO blinding glare or plastic white spikes!)
func play_hit_burst(pos: Vector3, col: Color, is_break: bool = false, is_heavy: bool = false) -> void:
	_ensure_init()
	var sc := 1.12 if is_heavy else 0.88
	var soft_ring := Color(minf(col.r, 0.92), minf(col.g, 0.82), minf(col.b, 0.70), 0.36)
	_spawn_3d_ring(pos, soft_ring, 0.26 * sc, 1.18 * sc, 0.22, Vector3(36.0, randf_range(-40.0, 40.0), 22.0), false)
	_spawn_spark_fan(pos, Vector3(0.0, 0.42, 0.0), 8 if is_heavy else 6, Color(0.92, 0.72, 0.34, 0.74), Color(0.08, 0.09, 0.11, 0.72), 2.2, 4.8, 0.30, null, false)
	_spawn_flash_light(pos + Vector3(0.0, 0.40, 0.0), col, 0.92 if is_heavy else 0.78, 2.5, 0.14)

	if is_break:
		var gold := Color(0.92, 0.72, 0.24, 0.48)
		_spawn_3d_ring(pos, gold, 0.40, 1.82, 0.32, Vector3(14.0, 0.0, 8.0), false)
		_spawn_spark_fan(pos, Vector3.UP, 7, Color(0.94, 0.74, 0.24, 0.74), Color(0.84, 0.38, 0.12, 0.72), 2.6, 5.2, 0.38, _shard_mesh, false, -7.5)
		_spawn_flash_light(pos + Vector3(0.0, 0.40, 0.0), Color(0.96, 0.76, 0.24), 1.05, 2.7, 0.18)


func play_stance_aura_burst(pos: Vector3, col: Color = Color(0.32, 0.92, 0.88)) -> void:
	_ensure_init()
	_spawn_ground_shock_ring(pos, Color(col.r, col.g, col.b, 0.56), 0.40, 1.65, 0.38, 0)
	_spawn_3d_ring(pos + Vector3(0.0, 0.95, 0.0), Color(col.r, col.g, col.b, 0.48), 0.50, 1.45, 0.34, Vector3(0.0, 0.0, 0.0), false)
	_spawn_flash_light(pos + Vector3(0.0, 1.45, 0.0), col, 0.95, 2.4, 0.18)


func play_qinggong_trail(from_pos: Vector3, to_pos: Vector3) -> void:
	_ensure_init()
	var mist_col := Color(0.80, 0.88, 0.84, 0.56)
	_spawn_ground_shock_ring(from_pos, mist_col, 0.35, 1.55, 0.36, 0)
	_spawn_ground_shock_ring(to_pos, Color(0.88, 0.78, 0.54, 0.52), 0.30, 1.45, 0.38, 0)


## 6. Parabolic 10-Bead Knockback Trajectory + Landing Ink Seal
func update_knockback_arc(from_pos: Vector3, to_pos: Vector3, is_creek_drop: bool, visible_now: bool = true) -> void:
	_ensure_init()
	if _kb_root == null:
		return
	_kb_root.visible = visible_now
	if not visible_now:
		return
	_kb_from = from_pos
	_kb_to = to_pos
	_kb_is_creek = is_creek_drop

	var col := Color(0.28, 0.90, 0.96, 0.92) if is_creek_drop else Color(0.98, 0.34, 0.18, 0.92)
	_kb_bead_mat.albedo_color = col
	_kb_seal_mat.set_shader_parameter("main_color", col)
	_kb_seal_mat.set_shader_parameter("danger_mode", 1.0 if is_creek_drop else 0.0)
	_kb_seal.position = Vector3(to_pos.x, (-0.42 if is_creek_drop else to_pos.y + 0.08), to_pos.z)
	_update_knockback_bead_positions()


func hide_knockback_arc() -> void:
	if _kb_root != null:
		_kb_root.visible = false


func _update_knockback_bead_positions() -> void:
	if _kb_root == null or not _kb_root.visible:
		return
	var p0 := _kb_from + Vector3(0.0, 0.85, 0.0)
	var p1 := Vector3(_kb_to.x, (-0.38 if _kb_is_creek else _kb_to.y + 0.16), _kb_to.z)
	var arc_h := 1.85 if _kb_is_creek else 1.05
	var flow := fposmod(_clock * 1.4, 1.0)
	for i in range(_kb_beads.size()):
		var t := clampf((float(i) + flow) / float(KNOCKBACK_BEAD_COUNT), 0.03, 0.98)
		var pos := p0.lerp(p1, t)
		pos.y += sin(t * PI) * arc_h
		var b := _kb_beads[i]
		b.position = pos
		var sc := 0.72 + 0.52 * sin(t * PI)
		b.scale = Vector3.ONE * sc


func has_active_projectiles() -> bool:
	for eff: Dictionary in _effects:
		if String(eff.get("kind", "")) == "projectile":
			return true
	return false


func clear_all() -> void:
	hide_knockback_arc()
	for eff: Dictionary in _effects:
		var nd: Node = eff.get("node", null)
		if nd != null and is_instance_valid(nd):
			nd.queue_free()
	_effects.clear()


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not _initialized:
		return
	var dt := clampf(delta, 0.0, 0.065)
	_clock += dt

	if _kb_root != null and _kb_root.visible:
		_update_knockback_bead_positions()

	for i in range(_effects.size() - 1, -1, -1):
		var eff: Dictionary = _effects[i]
		var nd: Node = eff.get("node", null)
		if nd == null or not is_instance_valid(nd):
			_effects.remove_at(i)
			continue
		var age := float(eff["age"]) + dt
		eff["age"] = age
		if age < 0.0:
			continue
		if nd is Node3D and not (nd as Node3D).visible:
			(nd as Node3D).visible = true
		var dur := maxf(0.02, float(eff["dur"]))
		if age >= dur:
			if String(eff["kind"]) == "projectile" and bool(eff.get("impact_once", false)):
				_spawn_projectile_impact(String(eff["proj_type"]), eff["to"] as Vector3)
			nd.queue_free()
			_effects.remove_at(i)
			continue

		var t := clampf(age / dur, 0.0, 1.0)
		var inv := 1.0 - t
		var ease_out := 1.0 - inv * inv

		match String(eff["kind"]):
			"slash":
				var mi := nd as MeshInstance3D
				var smat := eff["mat"] as ShaderMaterial
				var prog := lerpf(0.08, 1.42, pow(t, 0.78))
				smat.set_shader_parameter("progress", prog)
				var bsc := float(eff["base_scale"])
				var cur_sc := bsc * lerpf(0.88, 1.14, ease_out)
				mi.scale = Vector3(cur_sc, bsc, cur_sc)
				mi.rotation.y = float(eff["base_yaw"]) + t * 0.42
			"palm_ring":
				var n3 := nd as Node3D
				n3.position = (eff["from"] as Vector3).lerp(eff["to"] as Vector3, pow(t, 0.76))
				var sc := lerpf(float(eff["start_s"]), float(eff["end_s"]), ease_out)
				n3.scale = Vector3(sc, sc, 1.0)
				n3.rotate_object_local(Vector3.FORWARD, dt * 3.8)
				var alpha_v := smoothstep(0.0, 0.14, t) * pow(inv, 1.25)
				var ca: Color = eff["col_a"]
				(eff["mat_a"] as StandardMaterial3D).albedo_color = Color(ca.r, ca.g, ca.b, ca.a * alpha_v)
				(eff["mat_b"] as StandardMaterial3D).albedo_color = Color(0.03, 0.03, 0.035, 0.74 * alpha_v)
			"ground_ring":
				var mi := nd as MeshInstance3D
				var gmat := eff["mat"] as ShaderMaterial
				var rr := lerpf(float(eff["start_r"]), float(eff["end_r"]), ease_out)
				mi.scale = Vector3(rr, 1.0, rr)
				var gc: Color = eff["col"]
				gmat.set_shader_parameter("main_color", Color(gc.r, gc.g, gc.b, gc.a * inv))
			"ring3d":
				var mi := nd as MeshInstance3D
				var sc3 := lerpf(float(eff["start_s"]), float(eff["end_s"]), ease_out)
				mi.scale = Vector3(sc3, 1.0, sc3)
				mi.rotation.y += dt * 4.0
				var rc: Color = eff["col"]
				var rmat = eff["mat"]
				if rmat is ShaderMaterial:
					(rmat as ShaderMaterial).set_shader_parameter("ring_color", Color(rc.r, rc.g, rc.b, rc.a * inv))
				elif rmat is StandardMaterial3D:
					(rmat as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, rc.a * inv)
			"particles":
				var drag := float(eff["drag"])
				var grav := float(eff["gravity"])
				var damp := exp(-drag * dt)
				for p: Dictionary in eff["pieces"]:
					var pmi := p["node"] as MeshInstance3D
					var vel: Vector3 = (p["vel"] as Vector3) * damp
					vel.y += grav * dt
					p["vel"] = vel
					pmi.position += vel * dt
					if bool(p["orient_vel"]) and vel.length_squared() > 0.02:
						_orient_neg_z_along(pmi, vel)
					else:
						pmi.rotation += (p["spin"] as Vector3) * dt
					var psc := float(p["base_scale"]) * lerpf(1.0, 0.72, t)
					pmi.scale = Vector3.ONE * psc
				var ca2: Color = eff["col_a"]
				var cb2: Color = eff["col_b"]
				var pa := pow(inv, 0.85)
				(eff["mat_a"] as StandardMaterial3D).albedo_color = Color(ca2.r, ca2.g, ca2.b, ca2.a * pa)
				if eff["mat_b"] != eff["mat_a"]:
					(eff["mat_b"] as StandardMaterial3D).albedo_color = Color(cb2.r, cb2.g, cb2.b, cb2.a * pa)
			"light":
				var lt := nd as OmniLight3D
				lt.light_energy = float(eff["base_energy"]) * inv * inv
			"projectile":
				var n3 := nd as Node3D
				var p_from: Vector3 = eff["from"]
				var p_to: Vector3 = eff["to"]
				var pos_now := p_from.lerp(p_to, t)
				pos_now.y += sin(t * PI) * float(eff["arc_h"])
				var prev_p := n3.position
				n3.position = pos_now
				if bool(eff["spin"]):
					n3.rotation += Vector3(dt * 9.0, dt * 6.0, dt * 11.0)
				else:
					var seg := pos_now - prev_p
					if seg.length_squared() > 0.0002:
						_orient_neg_z_along(n3, seg)
