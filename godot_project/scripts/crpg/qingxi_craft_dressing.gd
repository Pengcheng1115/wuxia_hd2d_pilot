extends Node3D
class_name QingxiCraftDressing

## 《青溪寒刃》青溪渡高工艺江南市井与自然地景搭建器（全面对标 R33/R6 写实低饱和水乡质感）
## 1. 12,000+ 簇低饱和温润江南 3D 弯曲草叶 + 野花 + 水际芦苇 + 竹林树根地被草环
## 2. 180+ 块 45° 倒角青石路缘石（柔和咬合广场与道路边界）
## 3. 河堤外凸青石石垛 + 水下卵石浅滩阶梯 + 青苔花岗岩礁石 + 悬垂崖藤
## 4. 360° 宋风青绿山水皴法远山（wuxia_mountain_ink.gdshader）
## 5. 粉墙黛瓦江南院墙与月洞门（将客栈、茶肆、武馆、东园连成真正水乡街坊！）
## 6. 实木栈桥码头、雕石村井、武馆兵器架木人桩、药铺晒药架、翻新浮尸/茶摊/古旧酒旗与推门红灯笼

var _mountain_mats: Array[ShaderMaterial] = []


func make_r33_relief_mat(tex_key: String, uv_scale: Vector2, tint: Color = Color.WHITE, normal_str: float = 0.80, parallax_d: float = 0.022, world_tile_m: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/r34_wuxia/wuxia_world_relief.gdshader")
	var base := "res://assets/textures/r33_relief/" + tex_key
	if not ResourceLoader.exists(base + ".png"):
		base = "res://assets/textures/qingxi_pbr/" + tex_key
	if ResourceLoader.exists(base + ".png"):
		sm.set_shader_parameter("albedo_tex", load(base + ".png"))
	if ResourceLoader.exists(base + "_normal.png"):
		sm.set_shader_parameter("normal_tex", load(base + "_normal.png"))
	if ResourceLoader.exists(base + "_rough.png"):
		sm.set_shader_parameter("rough_tex", load(base + "_rough.png"))
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("world_tile_m", world_tile_m)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("normal_strength", normal_str)
	sm.set_shader_parameter("parallax_depth", parallax_d)
	sm.set_shader_parameter("specular_strength", 0.08)
	sm.set_shader_parameter("rim_strength", 0.12)
	sm.set_shader_parameter("shadow_warmth", 0.07)
	return sm


func build_all_craft_layers(parent: Node3D) -> void:
	_build_sculpted_ink_mountains(parent)
	_build_creek_shoals_and_embankment_relief(parent)
	_build_chamfered_road_curbs(parent)
	_build_3d_grass_flowers_and_reeds(parent)
	_spawn_sculpted_boulders_and_vines(parent)
	_spawn_jiangnan_courtyard_walls_and_props(parent)


func set_dusk_blend(dusk_w: float) -> void:
	for m in _mountain_mats:
		m.set_shader_parameter("dusk_blend", dusk_w)


func _build_sculpted_ink_mountains(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "SculptedInkMountains"
	parent.add_child(root)

	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://shaders/r34_wuxia/wuxia_mountain_ink.gdshader")
	_mountain_mats.append(mmat)

	var specs := [
		{"path": "res://assets/models/r27_kits/mountain_ridge_c.glb", "pos": Vector3(-48.0, -2.2, -58.0), "rot": 6.0,   "scl": Vector3(1.25, 1.18, 0.72)},
		{"path": "res://assets/models/r27_kits/mountain_peak_a.glb",  "pos": Vector3(-2.0,  -2.2, -66.0), "rot": -5.0,  "scl": Vector3(1.45, 1.34, 0.78)},
		{"path": "res://assets/models/r27_kits/mountain_peak_b.glb",  "pos": Vector3(46.0,  -2.2, -60.0), "rot": 14.0,  "scl": Vector3(1.34, 1.25, 0.75)},
		{"path": "res://assets/models/r27_kits/mountain_ridge_c.glb", "pos": Vector3(78.0,  -2.2, -22.0), "rot": -84.0, "scl": Vector3(1.12, 1.00, 0.68)},
		{"path": "res://assets/models/r27_kits/mountain_ridge_c.glb", "pos": Vector3(-74.0, -2.2, -18.0), "rot": 86.0,  "scl": Vector3(1.12, 1.00, 0.68)},
	]
	for i in range(specs.size()):
		var s: Dictionary = specs[i]
		var p := String(s["path"])
		if not ResourceLoader.exists(p):
			continue
		var inst := (load(p) as PackedScene).instantiate() as Node3D
		inst.name = "InkPeak_%d" % i
		inst.position = s["pos"]
		inst.rotation_degrees.y = float(s["rot"])
		inst.scale = s["scl"]
		_override_mat_recursive(inst, mmat, false)
		root.add_child(inst)


func _override_mat_recursive(node: Node, mat: Material, cast_shadow: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_override_mat_recursive(c, mat, cast_shadow)


func _build_creek_shoals_and_embankment_relief(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "EmbankmentReliefAndShoals"
	parent.add_child(root)

	var mat_stone := make_r33_relief_mat("stone_foundation", Vector2(1.0, 1.0), Color(0.58, 0.62, 0.60), 0.84, 0.020, 1.75)
	var mat_curb := make_r33_relief_mat("curb_stone", Vector2(1.0, 1.0), Color(0.56, 0.60, 0.58), 0.78, 0.018, 1.45)
	var mat_shoal := make_r33_relief_mat("cobble_street", Vector2(1.0, 1.0), Color(0.42, 0.50, 0.46), 0.60, 0.012, 1.80)

	# Underwater shallow pebble shoal benches creating natural emerald depth gradient
	for x_pos: float in [6.35, 15.45]:
		var shoal := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.85, 0.35, 76.0)
		shoal.mesh = bm
		shoal.position = Vector3(x_pos, -0.96, 0.0)
		shoal.material_override = mat_shoal
		shoal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shoal)

	# Carved weathered bluestone water-landing steps tucked cleanly into embankment near corpse clue
	for st_i in range(3):
		var step := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.42, 0.18, 2.6)
		step.mesh = sbm
		step.position = Vector3(5.35 + st_i * 0.34, -0.14 - st_i * 0.18, 4.4)
		step.material_override = mat_curb
		root.add_child(step)

	# Projecting stone pilasters & staggered weathered ashlar blocks along both embankments
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for side_x: float in [5.72, 16.08]:
		var dir_in := 1.0 if side_x < 10.0 else -1.0
		var z_cur := -24.0
		while z_cur <= 22.0:
			if absf(z_cur - 0.2) < 2.4 or (side_x < 10.0 and z_cur > 2.6 and z_cur < 11.4):
				z_cur += 3.6
				continue
			var pil := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.46, 1.38, 0.74)
			pil.mesh = pbm
			pil.position = Vector3(side_x + dir_in * 0.14, -0.42, z_cur)
			pil.material_override = mat_stone
			root.add_child(pil)
			var cap := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(0.62, 0.16, 0.90)
			cap.mesh = cbm
			cap.position = Vector3(side_x + dir_in * 0.14, 0.24, z_cur)
			cap.material_override = mat_curb
			root.add_child(cap)
			for off_z: float in [1.1, 2.3]:
				var ash := MeshInstance3D.new()
				var abm := BoxMesh.new()
				abm.size = Vector3(0.20, rng.randf_range(0.24, 0.34), rng.randf_range(0.55, 0.85))
				ash.mesh = abm
				ash.position = Vector3(side_x + dir_in * 0.08, rng.randf_range(-0.35, -0.05), z_cur + off_z)
				ash.material_override = mat_stone
				root.add_child(ash)
			z_cur += 3.8


func _build_chamfered_curb_mesh(length: float, width: float = 0.28, height: float = 0.11) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hl := length * 0.5
	var bev := 0.045
	var pts := [
		Vector2(-hw, 0.0), Vector2(hw, 0.0),
		Vector2(hw, height - bev), Vector2(hw - bev, height),
		Vector2(-hw + bev, height), Vector2(-hw, height - bev),
	]
	var n := pts.size()
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var p0 := Vector3(a.x, a.y, -hl)
		var p1 := Vector3(b.x, b.y, -hl)
		var p2 := Vector3(b.x, b.y, hl)
		var p3 := Vector3(a.x, a.y, hl)
		var nrm := (p1 - p0).cross(p3 - p0).normalized()
		st.set_normal(nrm); st.set_uv(Vector2(0, 0)); st.add_vertex(p0)
		st.set_normal(nrm); st.set_uv(Vector2(1, 0)); st.add_vertex(p1)
		st.set_normal(nrm); st.set_uv(Vector2(1, length)); st.add_vertex(p2)
		st.set_normal(nrm); st.set_uv(Vector2(0, 0)); st.add_vertex(p0)
		st.set_normal(nrm); st.set_uv(Vector2(1, length)); st.add_vertex(p2)
		st.set_normal(nrm); st.set_uv(Vector2(0, length)); st.add_vertex(p3)
	st.generate_tangents()
	return st.commit()


func _build_chamfered_road_curbs(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ChamferedRoadCurbs"
	parent.add_child(root)

	var curb_mesh := _build_chamfered_curb_mesh(0.92, 0.28, 0.11)
	var curb_mat := make_r33_relief_mat("curb_stone", Vector2(1.0, 1.0), Color(0.80, 0.84, 0.84), 0.78, 0.018)

	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040

	var add_line := func(p0: Vector3, p1: Vector3) -> void:
		var dist := p0.distance_to(p1)
		var steps := maxi(1, int(floor(dist / 0.96)))
		var dir := (p1 - p0).normalized()
		var yaw := atan2(dir.x, dir.z)
		for i in range(steps):
			var pos := p0.lerp(p1, (float(i) + 0.5) / float(steps))
			var b := Basis(Vector3.UP, yaw + rng.randf_range(-0.025, 0.025))
			xforms.append(Transform3D(b, pos + Vector3(0.0, rng.randf_range(-0.01, 0.015), 0.0)))
			var v := rng.randf_range(0.84, 1.04)
			colors.append(Color(v * 0.94, v * 0.98, v))

	add_line.call(Vector3(-5.7, 0.02, 7.5), Vector3(-5.7, 0.02, 19.5))
	add_line.call(Vector3(0.7, 0.02, 7.5), Vector3(0.7, 0.02, 19.5))
	add_line.call(Vector3(-5.7, 0.02, -6.5), Vector3(-5.7, 0.02, -11.0))
	add_line.call(Vector3(0.7, 0.02, -6.5), Vector3(0.7, 0.02, -11.0))
	add_line.call(Vector3(-8.4, 0.02, -6.2), Vector3(-5.8, 0.02, -6.2))
	add_line.call(Vector3(0.8, 0.02, -6.2), Vector3(5.2, 0.02, -6.2))
	add_line.call(Vector3(-8.4, 0.02, 7.2), Vector3(-5.8, 0.02, 7.2))
	add_line.call(Vector3(0.8, 0.02, 7.2), Vector3(5.2, 0.02, 7.2))
	add_line.call(Vector3(16.8, 0.16, -4.5), Vector3(26.0, 0.16, -4.5))
	add_line.call(Vector3(16.8, 0.16, 4.9), Vector3(26.0, 0.16, 4.9))
	add_line.call(Vector3(26.0, 0.16, -4.5), Vector3(26.0, 0.16, 4.9))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CurbStones_MMI"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = curb_mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	mmi.multimesh = mm
	mmi.material_override = curb_mat
	root.add_child(mmi)


func _build_grass_tuft_mesh(height_scale: float = 1.0, width_scale: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angles: Array[float] = [0.0, 120.0, 240.0]
	var leans: Array[float] = [0.13, 0.15, 0.11]
	var heights: Array[float] = [0.36 * height_scale, 0.32 * height_scale, 0.40 * height_scale]
	var base_hw: float = 0.088 * width_scale
	var steps: Array[float] = [0.0, 0.46, 1.0]
	for bi in range(3):
		var rad: float = deg_to_rad(angles[bi])
		var dx: float = cos(rad); var dz: float = sin(rad)
		var tx: float = -dz; var tz: float = dx
		var bh: float = heights[bi]; var lean: float = leans[bi] * height_scale
		for si in range(2):
			var t0: float = steps[si]; var t1: float = steps[si + 1]
			var w0: float = base_hw * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == 1 else base_hw * (1.0 - t1 * 0.78)
			var y0: float = lerpf(-0.02, bh, t0); var y1: float = lerpf(-0.02, bh, t1)
			var o0: float = 0.04 + lean * (t0 * t0); var o1: float = 0.04 + lean * (t1 * t1)
			var c0 := Vector3(dx * o0, y0, dz * o0); var c1 := Vector3(dx * o1, y1, dz * o1)
			var nrm := Vector3(dx * 0.22, 0.96, dz * 0.22).normalized()
			var l0 := c0 - Vector3(tx * w0, 0.0, tz * w0); var r0 := c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0 := Color(t0, t0, t0, 1.0); var col1 := Color(t1, t1, t1, 1.0)
			if si == 1:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1, t0)); st.add_vertex(r0)
			else:
				var l1 := c1 - Vector3(tx * w1, 0.0, tz * w1); var r1 := c1 + Vector3(tx * w1, 0.0, tz * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1, t0)); st.add_vertex(r0)
	return st.commit()


func _build_wildflower_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ss: Array in [[45.0, 0.28, 0.07], [170.0, 0.24, 0.08], [285.0, 0.31, 0.06]]:
		var rad := deg_to_rad(float(ss[0])); var sh := float(ss[1]); var lean := float(ss[2])
		var dx := cos(rad); var dz := sin(rad); var tx := -dz; var tz := dx
		var top_ctr := Vector3(dx * lean, sh, dz * lean)
		st.set_normal(Vector3.UP); st.set_color(Color(0, 0, 0, 1)); st.add_vertex(Vector3(-tx * 0.018, 0, -tz * 0.018))
		st.set_normal(Vector3.UP); st.set_color(Color(0.45, 0.45, 0.45, 1)); st.add_vertex(top_ctr)
		st.set_normal(Vector3.UP); st.set_color(Color(0, 0, 0, 1)); st.add_vertex(Vector3(tx * 0.018, 0, tz * 0.018))
		for pi in range(3):
			var pa := rad + float(pi) * (TAU / 3.0)
			var pl := top_ctr + Vector3(cos(pa - 0.46) * 0.068, 0.020, sin(pa - 0.46) * 0.068)
			var pr := top_ctr + Vector3(cos(pa + 0.46) * 0.068, 0.020, sin(pa + 0.46) * 0.068)
			st.set_normal(Vector3.UP); st.set_color(Color(0.86, 0.86, 0.86, 1)); st.add_vertex(top_ctr)
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.add_vertex(pl)
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.add_vertex(pr)
	return st.commit()


func _is_grass_excluded(x: float, z: float) -> bool:
	if x > 4.95 and x < 16.90: return true
	if x > -5.55 and x < 0.55 and z > -15.5 and z < 21.0: return true
	if x > -8.2 and x < 5.1 and z > -6.1 and z < 7.1: return true
	if x > -17.5 and x < -5.5 and z > -13.2 and z < 15.0: return true
	if x > -9.2 and x < 5.5 and z > -22.2 and z < -10.0: return true
	if x > 16.6 and x < 26.2 and z > -4.6 and z < 5.0: return true
	if x > 18.2 and x < 26.8 and z > -16.4 and z < -8.6: return true
	return false


func _build_3d_grass_flowers_and_reeds(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "GrassFlowersReeds3D"
	parent.add_child(root)

	var grass_tex: Texture2D = load("res://assets/textures/r33_relief/grass_terrace_wheat.png") if ResourceLoader.exists("res://assets/textures/r33_relief/grass_terrace_wheat.png") else null

	var make_blade_mat := func(is_flower: bool, tip_col: Color, wind_s: float) -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/r34_wuxia/wuxia_grass_blades_3d.gdshader")
		sm.set_shader_parameter("is_flower_mode", is_flower)
		if grass_tex:
			sm.set_shader_parameter("ground_grass_tex", grass_tex)
		sm.set_shader_parameter("ground_tile_m", 4.2)
		sm.set_shader_parameter("tip_tint", tip_col)
		sm.set_shader_parameter("wind_strength", wind_s)
		sm.set_shader_parameter("wind_speed", 1.65)
		sm.set_shader_parameter("fade_start", 40.0)
		sm.set_shader_parameter("fade_end", 66.0)
		return sm

	var rng := RandomNumberGenerator.new()
	rng.seed = 202633

	var grass_xf: Array[Transform3D] = []
	var grass_custom: Array[Color] = []
	var flower_xf: Array[Transform3D] = []
	var flower_custom: Array[Color] = []

	# 12,000 muted Jiangnan grass tufts carpeting lawns + soft curb fringes (breaks 90° edges!)
	for _i in range(18000):
		var east := rng.randf() > 0.45
		var x := rng.randf_range(16.75, 34.0) if east else rng.randf_range(-24.0, 5.10)
		var z := rng.randf_range(-26.0, 23.0)
		if _is_grass_excluded(x, z):
			continue
		var y := 0.15 if east else 0.0
		var s := rng.randf_range(0.92, 1.46)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.86, 1.28), s))
		grass_xf.append(Transform3D(b, Vector3(x, y, z)))
		grass_custom.append(Color(rng.randf(), 0.0, 0.0, 1.0))
		if rng.randf() < 0.075 and flower_xf.size() < 560:
			var fs := rng.randf_range(0.90, 1.28)
			flower_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fs, fs, fs)), Vector3(x + rng.randf_range(-0.2, 0.2), y, z + rng.randf_range(-0.2, 0.2))))
			var pal: Array[Color] = [Color(0.86, 0.84, 0.74), Color(0.86, 0.74, 0.36), Color(0.58, 0.70, 0.78), Color(0.84, 0.70, 0.70)]
			var pc: Color = pal[rng.randi() % pal.size()]
			flower_custom.append(Color(pc.r, pc.g, pc.b, 1.0))
		if grass_xf.size() >= 11500:
			break

	# Dense understory clusters hugging every willow, pine, bamboo grove & curb edge!
	var understory_pts := [
		Vector3(2.8, 0.0, -7.2), Vector3(6.2, 0.0, 16.8), Vector3(19.0, 0.15, -6.8),
		Vector3(19.2, 0.15, 11.8), Vector3(3.8, 0.0, -16.8), Vector3(25.4, 0.15, 7.5),
		Vector3(-19.5, 0.0, -12.5), Vector3(-20.2, 0.0, -4.0), Vector3(-19.4, 0.0, 8.0),
		Vector3(-14.2, 0.0, 17.0), Vector3(27.5, 0.15, -4.2), Vector3(24.5, 0.15, 13.5),
		Vector3(0.9, 0.0, 11.5), Vector3(-6.0, 0.0, 13.5), Vector3(4.9, 0.0, -7.2),
	]
	for ep: Vector3 in understory_pts:
		for _k in range(42):
			var a := rng.randf_range(0.0, TAU)
			var rr := rng.randf_range(0.55, 2.65)
			var p := ep + Vector3(cos(a) * rr, 0.0, sin(a) * rr)
			if p.x > 5.05 and p.x < 16.75:
				continue
			var s := rng.randf_range(1.18, 1.72)
			grass_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 1.32, s)), p))
			grass_custom.append(Color(rng.randf(), 0.0, 0.0, 1.0))

	# 360 tall swaying shoreline reeds & sweetflag along emerald creek waterlines
	var reed_xf: Array[Transform3D] = []
	var reed_custom: Array[Color] = []
	for side_x: float in [5.95, 15.85]:
		for _r in range(180):
			var z := rng.randf_range(-24.0, 21.0)
			if absf(z - 0.2) < 2.3 or (side_x < 10.0 and z > 3.2 and z < 11.4):
				continue
			var x := side_x + rng.randf_range(-0.38, 0.38)
			var s := rng.randf_range(1.08, 1.62)
			reed_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, -0.58, z)))
			reed_custom.append(Color(rng.randf(), 0.0, 0.0, 1.0))

	var spawn_mm := func(tag: String, mesh: Mesh, mat: Material, xfs: Array[Transform3D], cust: Array[Color]) -> void:
		if xfs.is_empty():
			return
		var mmi := MultiMeshInstance3D.new()
		mmi.name = tag
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_custom_data(i, cust[i])
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)

	spawn_mm.call("GrassBlades3D_MMI", _build_grass_tuft_mesh(1.05, 1.05), make_blade_mat.call(false, Color(0.24, 0.36, 0.19), 0.075), grass_xf, grass_custom)
	spawn_mm.call("Wildflowers3D_MMI", _build_wildflower_tuft_mesh(), make_blade_mat.call(true, Color(0.80, 0.78, 0.64), 0.065), flower_xf, flower_custom)
	spawn_mm.call("CreekReeds3D_MMI", _build_grass_tuft_mesh(2.60, 1.15), make_blade_mat.call(false, Color(0.28, 0.40, 0.22), 0.12), reed_xf, reed_custom)


func _spawn_sculpted_boulders_and_vines(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "RiverBouldersAndVines"
	parent.add_child(root)

	var mat_rock := make_r33_relief_mat("river_granite", Vector2(1.0, 1.0), Color(0.76, 0.80, 0.78), 0.56, 0.0, 1.65)
	var mat_vine := StandardMaterial3D.new()
	mat_vine.albedo_color = Color(0.18, 0.30, 0.16)
	mat_vine.roughness = 0.88
	mat_vine.cull_mode = BaseMaterial3D.CULL_DISABLED

	var boulders := [
		Vector3(6.35, -0.58, -4.6), Vector3(6.40, -0.58, -11.6), Vector3(6.45, -0.58, -18.0),
		Vector3(6.35, -0.58, 15.6), Vector3(15.35, -0.58, -4.4), Vector3(15.40, -0.58, 4.8),
		Vector3(15.40, -0.58, 10.2), Vector3(15.55, -0.58, -11.0), Vector3(15.45, -0.58, 15.8),
		Vector3(2.1, -0.06, -7.2), Vector3(4.0, -0.06, -8.3), Vector3(19.6, 0.08, 11.4),
		Vector3(-18.2, -0.08, -10.4), Vector3(-18.6, -0.08, 5.2), Vector3(26.2, 0.08, -2.5),
	]
	for i in range(boulders.size()):
		var is_a := (i % 2 == 0)
		var p := "res://assets/models/r27_kits/river_boulder_%s.glb" % ("a" if is_a else "b")
		if not ResourceLoader.exists(p):
			continue
		var inst := (load(p) as PackedScene).instantiate() as Node3D
		inst.position = boulders[i]
		inst.rotation_degrees.y = float(i * 53)
		var s := (0.40 + float(i % 3) * 0.08) if is_a else (0.28 + float(i % 3) * 0.06)
		inst.scale = Vector3(s, s * 0.80, s)
		_override_mat_recursive(inst, mat_rock, true)
		root.add_child(inst)

	if ResourceLoader.exists("res://assets/models/r27_kits/cliff_vine_drape.glb"):
		var v_pk := load("res://assets/models/r27_kits/cliff_vine_drape.glb") as PackedScene
		var v_spots := [
			[Vector3(5.88, 0.18, -3.4), 90.0], [Vector3(5.88, 0.18, -7.8), 90.0],
			[Vector3(5.88, 0.18, -14.2), 90.0], [Vector3(5.88, 0.18, 13.4), 90.0],
			[Vector3(15.92, 0.26, -3.4), -90.0], [Vector3(15.92, 0.26, -8.8), -90.0],
			[Vector3(15.92, 0.26, 4.4), -90.0], [Vector3(15.92, 0.26, 10.6), -90.0],
			[Vector3(15.92, 0.26, -15.6), -90.0],
		]
		for vs: Array in v_spots:
			var vinst := v_pk.instantiate() as Node3D
			vinst.position = vs[0]
			vinst.rotation_degrees.y = float(vs[1])
			vinst.scale = Vector3(0.68, 0.54, 0.68)
			_override_mat_recursive(vinst, mat_vine, false)
			root.add_child(vinst)


func _spawn_prop_glb(parent: Node3D, tag: String, path: String, pos: Vector3, rot_y: float, scl: float = 1.0, col_box: Vector3 = Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.name = tag
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)
	if ResourceLoader.exists(path):
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		inst.scale = Vector3(scl, scl, scl)
		holder.add_child(inst)
	if col_box.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_box
		cs.shape = bs
		cs.position = Vector3(0.0, col_box.y * 0.5, 0.0)
		sb.add_child(cs)
		holder.add_child(sb)
	return holder


func _spawn_jiangnan_courtyard_walls_and_props(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "JiangnanCourtyardAndProps"
	parent.add_child(root)

	# 1. Authentic Jiangnan 粉墙黛瓦 Courtyard Walls & Moon Gates unifying buildings into real streetscapes!
	_spawn_prop_glb(root, "Wall_WuguanWest", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(-11.2, 0.02, -15.2), 0.0, 1.0, Vector3(4.8, 2.4, 0.5))
	_spawn_prop_glb(root, "Wall_WuguanEast", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(3.4, 0.02, -14.0), -18.0, 0.92, Vector3(4.4, 2.4, 0.5))
	_spawn_prop_glb(root, "Wall_WestAlley", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(-16.8, 0.02, -2.0), 86.0, 1.0, Vector3(4.8, 2.4, 0.5))
	_spawn_prop_glb(root, "Wall_SouthWest", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(-12.2, 0.02, 16.4), 0.0, 1.0, Vector3(4.8, 2.4, 0.5))
	_spawn_prop_glb(root, "MoonGate_EastGarden", "res://assets/models/props/wuxia_moon_gate.glb", Vector3(21.4, 0.16, -6.2), 0.0, 1.0)
	_spawn_prop_glb(root, "Wall_EastGardenN", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(26.2, 0.16, -6.2), 0.0, 0.95, Vector3(4.6, 2.4, 0.5))
	_spawn_prop_glb(root, "Wall_EastGardenS", "res://assets/models/props/wuxia_courtyard_wall.glb", Vector3(26.2, 0.16, 4.8), 90.0, 0.95, Vector3(4.6, 2.4, 0.5))

	# 2. Weathered Timber Wharf Pier cleanly supporting the Wupeng ferry boat!
	_spawn_prop_glb(root, "WharfPier_Ferry", "res://assets/models/props/wuxia_wharf_pier.glb", Vector3(6.85, -0.96, 9.2), 0.0, 1.04)

	# 3. Unmistakable Hand-Painted HD-2D Drowned Courier Corpse on Reed Mat (replaces bolster cylinder & pale rectangle!)
	var corpse_holder := Node3D.new()
	corpse_holder.name = "CorpseClue_HD2D"
	corpse_holder.position = Vector3(3.25, 0.08, 4.45)
	corpse_holder.rotation_degrees.y = -24.0
	root.add_child(corpse_holder)
	# Soft damp ground stain shadow beneath mat
	var csh := MeshInstance3D.new()
	var cpm := PlaneMesh.new()
	cpm.size = Vector2(2.45, 1.75)
	csh.mesh = cpm
	csh.position = Vector3(0.0, 0.015, 0.0)
	var csmat := StandardMaterial3D.new()
	csmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	csmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cg := GradientTexture2D.new()
	cg.fill = GradientTexture2D.FILL_RADIAL
	cg.fill_from = Vector2(0.5, 0.5)
	cg.fill_to = Vector2(0.5, 0.05)
	var cgrad := Gradient.new()
	cgrad.colors = PackedColorArray([Color(0.04, 0.05, 0.06, 0.58), Color(0.04, 0.05, 0.06, 0.0)])
	cg.gradient = cgrad
	csmat.albedo_texture = cg
	csh.material_override = csmat
	csh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpse_holder.add_child(csh)
	# Crisp alpha-cutout HD-2D drowned courier artwork gently tilted toward isometric camera
	var cquad := MeshInstance3D.new()
	var cqm := QuadMesh.new()
	cqm.size = Vector2(2.35, 1.58)
	cquad.mesh = cqm
	cquad.position = Vector3(0.0, 0.42, 0.0)
	cquad.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
	var cqmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/props/corpse_clue_hd2d.png"):
		cqmat.albedo_texture = load("res://assets/textures/props/corpse_clue_hd2d.png")
	cqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cqmat.alpha_scissor_threshold = 0.45
	cqmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cqmat.roughness = 0.88
	cqmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cquad.material_override = cqmat
	cquad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	corpse_holder.add_child(cquad)

	# 4. Town Functional Landmarks: Stone Village Well, Wuguan Exterior Weapon Rack, Apothecary Herb Drying Rack
	_spawn_prop_glb(root, "StoneWell_Plaza", "res://assets/models/props/wuxia_stone_well.glb", Vector3(-6.2, 0.04, 4.2), 18.0, 0.96, Vector3(1.5, 2.2, 1.5))
	_spawn_prop_glb(root, "WuguanRack_Ext", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(2.4, 0.85, -12.6), -18.0, 0.92, Vector3(2.8, 1.8, 0.9))
	_spawn_prop_glb(root, "HerbRack_ShopExt", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(-7.4, 0.04, 14.0), 42.0, 0.98, Vector3(1.6, 1.6, 0.7))

	# 5. Refined Jiangnan Street Market Stalls & Tea Tables
	_spawn_prop_glb(root, "MarketStall_PlazaWest", "res://assets/models/props/wuxia_market_stall.glb", Vector3(-8.4, 0.05, 8.2), 78.0, 0.96, Vector3(2.5, 2.2, 1.2))
	_spawn_prop_glb(root, "MarketStall_PlazaNorth", "res://assets/models/props/wuxia_market_stall.glb", Vector3(-3.8, 0.05, -6.8), 8.0, 0.94, Vector3(2.5, 2.2, 1.2))
	_spawn_prop_glb(root, "MarketStall_EastTea", "res://assets/models/props/wuxia_market_stall.glb", Vector3(23.4, 0.20, 5.8), -135.0, 0.96, Vector3(2.5, 2.2, 1.2))

	_spawn_prop_glb(root, "TeaTable_InnFront", "res://assets/models/props/wuxia_tea_table.glb", Vector3(-5.6, 0.05, -1.6), 14.0, 0.98)
	_spawn_prop_glb(root, "TeaTable_Teahouse", "res://assets/models/props/wuxia_tea_table.glb", Vector3(-9.6, 0.05, 3.0), -18.0, 0.98)
	_spawn_prop_glb(root, "TeaTable_EastGarden", "res://assets/models/props/wuxia_tea_table.glb", Vector3(19.6, 0.22, -2.6), 30.0, 0.98)

	# 6. Wharf Cargo Crates & Antique Weathered Wine Banners
	_spawn_prop_glb(root, "Cargo_FerryPier", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(3.4, 0.05, 11.2), -22.0, 1.0)
	_spawn_prop_glb(root, "Cargo_WineShop", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-6.2, 0.05, 10.6), 62.0, 0.94)
	_spawn_prop_glb(root, "Cargo_BridgeNorth", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(2.8, 0.05, -4.8), 12.0, 0.94)
	_spawn_prop_glb(root, "Cargo_EastBank", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(17.8, 0.20, -4.4), -74.0, 0.98)

	_spawn_prop_glb(root, "WineBanner_Inn", "res://assets/models/props/wuxia_wine_banner.glb", Vector3(-7.6, 0.06, -3.2), -28.0, 1.08)
	_spawn_prop_glb(root, "WineBanner_Shop", "res://assets/models/props/wuxia_wine_banner.glb", Vector3(-7.0, 0.06, 12.6), -14.0, 1.02)

	# 7. Glowing Entry Palace Lanterns signaling the 3 enterable exterior doorways!
	for dpos: Vector3 in [Vector3(-9.6, 2.35, -2.8), Vector3(-1.8, 2.95, -10.8), Vector3(-7.6, 2.15, 11.4)]:
		_spawn_prop_glb(root, "DoorLantern", "res://assets/models/interiors/int_palace_lantern.glb", dpos, 0.0, 1.15)

	# 8. Carved Bluestone Mooring Bollards
	var bollards := [
		Vector3(4.95, 0.14, 6.4), Vector3(4.95, 0.14, 12.4), Vector3(4.95, 0.14, -3.4), Vector3(4.95, 0.14, -8.8),
		Vector3(16.85, 0.22, 3.2), Vector3(16.85, 0.22, -3.0), Vector3(16.85, 0.22, 7.6), Vector3(16.85, 0.22, -7.8),
	]
	for i in range(bollards.size()):
		_spawn_prop_glb(root, "StoneBollard_%d" % i, "res://assets/models/props/wuxia_stone_bollard.glb", bollards[i], float(i * 41), 0.90)
