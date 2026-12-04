extends Node3D

## Wuxia HD-2D Pilot Showcase — Qingxi Crossing (青溪驿)
## Demonstrates 4 Colab Hunyuan3D-2.1 -> Blender 5.2.1 cleaned Chinese architectural/landscape GLBs
## inside a Godot 4.7.2 Forward+ HD-2D miniature diorama with bamboo grove, stone plaza, creek, lanterns,
## and locked-comfort HD-2D camera + automated multi-angle capture mode (`--capture-pilot`).

var _cam_pivot: Node3D
var _cam: Camera3D
var _yaw_deg: float = -22.0
var _pitch_deg: float = -38.0
var _dist: float = 27.0
var _focus: Vector3 = Vector3(0.0, 1.2, 1.0)
var _tilt_mat: ShaderMaterial
var _tilt_on: bool = true
var _player: Node3D
var _hud_label: Label
var _dragging_rmb: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _capture_mode: bool = false
var _fps_samples: Array[float] = []


func _ready() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false

	_build_environment()
	_build_diorama_base()
	_build_bamboo_and_lanterns()
	_spawn_wuxia_assets()
	_spawn_xia_scale_actor()
	_build_camera_and_hud()

	var args := OS.get_cmdline_user_args()
	if "--capture-pilot" in args:
		_capture_mode = true
		call_deferred("_run_capture_sequence")


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.45, 0.64, 0.78)
	sky_mat.sky_horizon_color = Color(0.86, 0.87, 0.82)
	sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.28)
	sky_mat.ground_horizon_color = Color(0.74, 0.78, 0.75)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color(0.72, 0.80, 0.86)
	env.ambient_light_energy = 0.78

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 2.6

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.45
	env.ssao_power = 1.35

	env.glow_enabled = true
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.32
	env.glow_bloom = 0.08

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.83, 0.84)
	env.fog_density = 0.24
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 128.0
	env.fog_height = 4.5
	env.fog_height_density = 0.018

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm Jianghu morning/late-afternoon sun
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.light_energy = 2.05
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 85.0
	sun.shadow_opacity = 0.80
	sun.shadow_bias = 0.06
	sun.look_at_from_position(Vector3(18, 22, 16), Vector3.ZERO, Vector3.UP)
	add_child(sun)

	# Cool jade sky fill (no shadows)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.54, 0.74, 0.88)
	fill.light_energy = 0.52
	fill.shadow_enabled = false
	fill.look_at_from_position(Vector3(-18, 14, -14), Vector3.ZERO, Vector3.UP)
	add_child(fill)


func _make_stone_texture(base_a: Color, base_b: Color, grout: Color, grid: int, seed_val: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cell := sz / grid
	for y in range(sz):
		for x in range(sz):
			var gx := x / cell
			var gy := y / cell
			var lx := x % cell
			var ly := y % cell
			var offset_x := (cell / 2) if (gy % 2 == 1) else 0
			var bx := ((x + offset_x) % sz) / cell
			var blx := (x + offset_x) % cell
			var is_grout := (ly == 0 or ly == cell - 1 or blx == 0)
			var h := float(((bx * 73 + gy * 151 + seed_val) % 97)) / 97.0
			var jitter := (rng.randf() - 0.5) * 0.08
			var col := base_a.lerp(base_b, clampf(h + jitter, 0.0, 1.0))
			if is_grout:
				col = grout
			elif ly == 1 or blx == 1:
				col = col.lightened(0.08)
			elif ly == cell - 2:
				col = col.darkened(0.10)
			# Subtle moss specks along edges
			if not is_grout and (ly <= 2 or ly >= cell - 3) and rng.randf() < 0.14:
				col = col.lerp(Color(0.24, 0.34, 0.22), 0.45)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_mat(tex: Texture2D, uv_scale: Vector3, rough: float = 0.88) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_scale = uv_scale
	m.roughness = rough
	m.metallic = 0.0
	return m


func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_y_deg: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	parent.add_child(mi)
	return mi


func _build_diorama_base() -> void:
	var base := Node3D.new()
	base.name = "DioramaBase"
	add_child(base)

	var grass_tex := _make_stone_texture(Color(0.28, 0.38, 0.24), Color(0.36, 0.44, 0.28), Color(0.24, 0.34, 0.21), 8, 101)
	var slate_tex := _make_stone_texture(Color(0.42, 0.45, 0.44), Color(0.52, 0.54, 0.51), Color(0.22, 0.25, 0.24), 4, 202)
	var curb_tex := _make_stone_texture(Color(0.55, 0.56, 0.52), Color(0.64, 0.63, 0.58), Color(0.30, 0.32, 0.30), 4, 303)
	var soil_tex := _make_stone_texture(Color(0.32, 0.28, 0.22), Color(0.40, 0.35, 0.28), Color(0.26, 0.23, 0.18), 8, 404)

	var mat_grass := _make_mat(grass_tex, Vector3(14, 14, 1), 0.94)
	var mat_slate := _make_mat(slate_tex, Vector3(8, 8, 1), 0.82)
	var mat_curb := _make_mat(curb_tex, Vector3(4, 2, 1), 0.85)
	var mat_soil := _make_mat(soil_tex, Vector3(10, 10, 1), 0.95)

	# Outer valley terrain + ink-wash distant mountain silhouettes
	_add_box(base, Vector3(0.0, -2.4, 0.0), Vector3(140.0, 2.0, 140.0), mat_soil)
	# Main courtyard plateau (West + North)
	_add_box(base, Vector3(-4.5, -0.7, -3.5), Vector3(32.0, 1.4, 30.0), mat_grass)
	# South entrance approach terrace
	_add_box(base, Vector3(0.0, -0.7, 14.5), Vector3(18.0, 1.4, 14.0), mat_grass)
	# East waterside terrace for Pavilion
	_add_box(base, Vector3(13.8, -0.55, 1.5), Vector3(13.0, 1.5, 14.0), mat_curb)

	# Blue-stone courtyard avenue (South Gate -> Courtyard -> Inn)
	_add_box(base, Vector3(0.0, 0.04, 5.5), Vector3(5.6, 0.14, 22.0), mat_slate)
	_add_box(base, Vector3(-4.5, 0.04, -3.8), Vector3(18.0, 0.14, 11.5), mat_slate)
	# Elevated stone plinth for the Inn (north-west focal landmark)
	_add_box(base, Vector3(-5.8, 0.28, -5.8), Vector3(12.2, 0.56, 10.6), mat_curb)
	# 3-step entrance stairs to Inn
	for s in range(3):
		_add_box(base, Vector3(-5.8, 0.09 + s * 0.16, 0.1 - s * 0.42), Vector3(4.2, 0.16, 0.48), mat_curb)

	# Stone bridge connecting central plaza to East Pavilion island
	_add_box(base, Vector3(5.6, 0.14, 1.5), Vector3(4.8, 0.24, 3.0), mat_curb)
	_add_box(base, Vector3(5.6, 0.62, 0.12), Vector3(4.6, 0.72, 0.22), mat_curb)
	_add_box(base, Vector3(5.6, 0.62, 2.88), Vector3(4.6, 0.72, 0.22), mat_curb)

	# Creek water plane running North-South between Plaza and Pavilion
	var water_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(22.0, 66.0)
	water_mi.mesh = pm
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/wuxia_water.gdshader")
	water_mi.material_override = wmat
	water_mi.position = Vector3(10.0, -0.52, 0.0)
	base.add_child(water_mi)

	# Distant ink-wash layered misty mountain backdrop (no harsh cone polygons)
	var mtn_cols := [Color(0.32, 0.43, 0.45), Color(0.46, 0.56, 0.58), Color(0.60, 0.68, 0.69)]
	var mtn_specs := [
		Vector4(-32, -38, 22, 16), Vector4(-8, -46, 30, 22), Vector4(24, -42, 26, 19),
		Vector4(44, -28, 20, 14), Vector4(-46, -20, 22, 15),
	]
	for i in range(mtn_specs.size()):
		var sp: Vector4 = mtn_specs[i]
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = sp.z * 0.22
		cm.bottom_radius = sp.z
		cm.height = sp.w
		cm.radial_segments = 7
		mi.mesh = cm
		var mm := StandardMaterial3D.new()
		mm.albedo_color = mtn_cols[i % mtn_cols.size()]
		mm.roughness = 0.98
		mi.material_override = mm
		mi.position = Vector3(sp.x, sp.w * 0.42 - 2.0, sp.y)
		mi.scale = Vector3(1.4, 1.0, 0.65)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(mi)


func _build_bamboo_and_lanterns() -> void:
	var veg := Node3D.new()
	veg.name = "BambooAndLanterns"
	add_child(veg)

	var mat_stalk := StandardMaterial3D.new()
	mat_stalk.albedo_color = Color(0.24, 0.44, 0.22)
	mat_stalk.roughness = 0.72

	var mat_leaf := StandardMaterial3D.new()
	mat_leaf.albedo_color = Color(0.18, 0.38, 0.20)
	mat_leaf.roughness = 0.85
	mat_leaf.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rng := RandomNumberGenerator.new()
	rng.seed = 8848
	var clusters: Array[Vector3] = [
		Vector3(-15.5, 0.0, -10.0), Vector3(-16.0, 0.0, -2.5), Vector3(-13.5, 0.0, 5.5),
		Vector3(-10.5, 0.0, -13.5), Vector3(3.5, 0.0, -12.5), Vector3(19.5, 0.0, -5.5),
		Vector3(19.8, 0.0, 9.5), Vector3(-9.0, 0.0, 12.5), Vector3(8.5, 0.0, 13.0),
	]
	var stalk_mesh := CylinderMesh.new()
	stalk_mesh.top_radius = 0.055
	stalk_mesh.bottom_radius = 0.085
	stalk_mesh.height = 1.0
	stalk_mesh.radial_segments = 6

	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(1.15, 0.06, 0.34)

	for c: Vector3 in clusters:
		for k in range(7):
			var p: Vector3 = c + Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-2.2, 2.2))
			var h: float = rng.randf_range(5.2, 8.8)
			var st := MeshInstance3D.new()
			st.mesh = stalk_mesh
			st.material_override = mat_stalk
			st.scale = Vector3(1.0, h, 1.0)
			st.position = Vector3(p.x, h * 0.5, p.z)
			st.rotation_degrees = Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(0, 360), rng.randf_range(-5.5, 5.5))
			veg.add_child(st)
			for j in range(4):
				var lf := MeshInstance3D.new()
				lf.mesh = leaf_mesh
				lf.material_override = mat_leaf
				var ly: float = h * rng.randf_range(0.55, 0.98)
				lf.position = Vector3(p.x + rng.randf_range(-0.45, 0.45), ly, p.z + rng.randf_range(-0.45, 0.45))
				lf.rotation_degrees = Vector3(rng.randf_range(-22, 22), rng.randf_range(0, 360), rng.randf_range(-18, 18))
				lf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				veg.add_child(lf)

	# Warm crimson Chinese lanterns along the bridge & inn steps (signature HD-2D chiaroscuro accents)
	var lantern_pts: Array[Vector3] = [
		Vector3(-3.3, 2.45, 0.1), Vector3(-8.3, 2.45, 0.1),
		Vector3(3.4, 1.85, 0.15), Vector3(7.8, 1.85, 2.85),
		Vector3(-3.8, 2.25, 11.9), Vector3(3.8, 2.25, 11.9),
	]
	var mat_pole := StandardMaterial3D.new()
	mat_pole.albedo_color = Color(0.20, 0.12, 0.09)
	mat_pole.roughness = 0.85

	var mat_lnt := StandardMaterial3D.new()
	mat_lnt.albedo_color = Color(0.95, 0.25, 0.14)
	mat_lnt.emission_enabled = true
	mat_lnt.emission = Color(1.0, 0.42, 0.16)
	mat_lnt.emission_energy_multiplier = 2.6

	for lp: Vector3 in lantern_pts:
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.07
		cm.height = lp.y + 0.35
		pole.mesh = cm
		pole.material_override = mat_pole
		pole.position = Vector3(lp.x, (lp.y + 0.35) * 0.5, lp.z)
		veg.add_child(pole)

		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.48
		orb.mesh = sm
		orb.material_override = mat_lnt
		orb.position = lp
		veg.add_child(orb)

		var pl := OmniLight3D.new()
		pl.light_color = Color(1.0, 0.56, 0.24)
		pl.light_energy = 2.2
		pl.omni_range = 8.5
		pl.shadow_enabled = false
		pl.position = lp
		veg.add_child(pl)

	# Floating golden bamboo leaves / sunlight dust motes
	var gp := GPUParticles3D.new()
	gp.amount = 90
	gp.lifetime = 8.0
	gp.preprocess = 3.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(18.0, 6.0, 16.0)
	pmat.direction = Vector3(0.45, -0.35, 0.15)
	pmat.initial_velocity_min = 0.45
	pmat.initial_velocity_max = 1.1
	pmat.gravity = Vector3(0.0, -0.06, 0.0)
	pmat.scale_min = 0.08
	pmat.scale_max = 0.16
	gp.process_material = pmat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var pimg := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py in range(32):
		for px in range(32):
			var dx := (float(px) / 31.0 - 0.5) * 2.0
			var dy := (float(py) / 31.0 - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.1, 1.0, r), 0.0, 1.0) * 0.55
			pimg.set_pixel(px, py, Color(1.0, 0.90, 0.62, a))
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = ImageTexture.create_from_image(pimg)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dmat
	gp.draw_pass_1 = qm
	gp.position = Vector3(0.0, 5.0, 0.0)
	veg.add_child(gp)


func _apply_ground_contact_shadow(parent: Node3D, radius_x: float, radius_z: float) -> void:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / (sz - 1) - 0.5) * 2.0
			var ny := (float(y) / (sz - 1) - 0.5) * 2.0
			var r := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - smoothstep(0.35, 1.0, r), 0.0, 1.0) * 0.48
			img.set_pixel(x, y, Color(0.04, 0.06, 0.07, a))
	var tex := ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	mi.position = Vector3(0.0, 0.02, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _spawn_wuxia_assets() -> void:
	var placements := [
		{"name": "wuxia_inn", "path": "res://assets/models/wuxia_inn.glb", "pos": Vector3(-5.8, 0.56, -5.8), "rot_y": 0.0, "shadow_r": Vector2(5.8, 4.8)},
		{"name": "wuxia_pavilion", "path": "res://assets/models/wuxia_pavilion.glb", "pos": Vector3(13.2, 0.20, 1.5), "rot_y": -78.0, "shadow_r": Vector2(3.8, 3.8)},
		{"name": "wuxia_paifang", "path": "res://assets/models/wuxia_paifang.glb", "pos": Vector3(0.0, 0.11, 10.6), "rot_y": 0.0, "shadow_r": Vector2(4.5, 2.2)},
		{"name": "wuxia_pine_rock", "path": "res://assets/models/wuxia_pine_rock.glb", "pos": Vector3(3.4, 0.05, -4.6), "rot_y": -25.0, "shadow_r": Vector2(3.2, 2.8)},
	]
	for item in placements:
		var holder := Node3D.new()
		holder.name = String(item["name"])
		holder.position = item["pos"]
		holder.rotation_degrees.y = float(item["rot_y"])
		add_child(holder)
		var sr: Vector2 = item["shadow_r"]
		_apply_ground_contact_shadow(holder, sr.x, sr.y)

		var p: String = item["path"]
		if ResourceLoader.exists(p):
			var packed := load(p)
			if packed is PackedScene:
				var inst := (packed as PackedScene).instantiate()
				holder.add_child(inst)
				_tune_imported_materials(inst)
		else:
			push_warning("Missing GLB: " + p)


func _tune_imported_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := mi.mesh
		if mesh:
			for si in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.roughness = clampf(sm.roughness, 0.72, 0.96)
					sm.metallic = minf(sm.metallic, 0.12)
					mi.set_surface_override_material(si, sm)
	for c in node.get_children():
		_tune_imported_materials(c)


func _spawn_xia_scale_actor() -> void:
	# 1.75m wandering swordsman pixel sprite placeholder for immediate scale reference
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var px := func(x0: int, y0: int, x1: int, y1: int, col: Color):
		for yy in range(maxi(0, y0), mini(48, y1)):
			for xx in range(maxi(0, x0), mini(32, x1)):
				img.set_pixel(xx, yy, col)
	# Conical bamboo hat (douli)
	px.call(6, 5, 26, 9, Color(0.68, 0.56, 0.34))
	px.call(10, 2, 22, 6, Color(0.58, 0.46, 0.28))
	# Head & hair
	px.call(13, 9, 19, 15, Color(0.92, 0.78, 0.66))
	px.call(12, 9, 14, 17, Color(0.12, 0.11, 0.14))
	px.call(18, 9, 20, 17, Color(0.12, 0.11, 0.14))
	# Teal-white Jianghu robe & dark sash
	px.call(10, 15, 22, 34, Color(0.84, 0.88, 0.87))
	px.call(9, 16, 12, 29, Color(0.20, 0.42, 0.46))
	px.call(20, 16, 23, 29, Color(0.20, 0.42, 0.46))
	px.call(10, 24, 22, 27, Color(0.18, 0.24, 0.30))
	px.call(11, 34, 15, 46, Color(0.16, 0.17, 0.20))
	px.call(17, 34, 21, 46, Color(0.16, 0.17, 0.20))
	# Sheathed sword across back
	for i in range(18):
		px.call(21 - i / 2, 10 + i, 23 - i / 2, 12 + i, Color(0.28, 0.20, 0.16))

	var tex := ImageTexture.create_from_image(img)
	_player = Node3D.new()
	_player.name = "SwordsmanRef"
	_player.position = Vector3(-0.6, 0.12, 3.6)
	add_child(_player)

	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.pixel_size = 1.75 / 44.0
	sp.centered = false
	sp.offset = Vector2(-16.0, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_player.add_child(sp)
	_apply_ground_contact_shadow(_player, 0.55, 0.42)


func _build_camera_and_hud() -> void:
	_cam_pivot = Node3D.new()
	add_child(_cam_pivot)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.2
	_cam.far = 220.0
	_cam_pivot.add_child(_cam)
	_update_camera()

	var cl := CanvasLayer.new()
	add_child(cl)

	var post := ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tilt_mat = ShaderMaterial.new()
	_tilt_mat.shader = load("res://shaders/wuxia_post_grade.gdshader")
	post.material = _tilt_mat
	cl.add_child(post)

	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	cl.add_child(panel)
	_hud_label = Label.new()
	_hud_label.text = "青溪驿 · HD-2D 武侠 3D 验证 | WASD 移动 | 右键拖拽/QE 旋转 | 滚轮缩放 | T 移轴 | 1-5 切机位"
	_hud_label.add_theme_font_size_override("font_size", 16)
	panel.add_child(_hud_label)


func _update_camera() -> void:
	_cam_pivot.position = _focus
	_cam_pivot.rotation_degrees = Vector3(_pitch_deg, _yaw_deg, 0.0)
	_cam.position = Vector3(0.0, 0.0, _dist)


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_rmb = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist = clampf(_dist * 0.9, 10.0, 38.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist = clampf(_dist / 0.9, 10.0, 38.0)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging_rmb:
		var mm := event as InputEventMouseMotion
		var d := mm.position - _last_mouse
		_last_mouse = mm.position
		_yaw_deg -= d.x * 0.28
		_pitch_deg = clampf(_pitch_deg - d.y * 0.22, -56.0, -24.0)
		_update_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.physical_keycode:
			KEY_Q:
				_yaw_deg -= 45.0
				_update_camera()
			KEY_E:
				_yaw_deg += 45.0
				_update_camera()
			KEY_T:
				_tilt_on = not _tilt_on
				_tilt_mat.set_shader_parameter("tilt_shift_strength", 0.72 if _tilt_on else 0.0)
			KEY_1:
				_set_shot(Vector3(1.0, 1.4, 1.2), -22.0, -36.0, 29.0)
			KEY_2:
				_set_shot(Vector3(-5.8, 3.6, -5.8), -20.0, -26.0, 16.5)
			KEY_3:
				_set_shot(Vector3(13.2, 2.5, 1.5), -32.0, -26.0, 13.5)
			KEY_4:
				_set_shot(Vector3(0.0, 2.8, 10.6), -18.0, -22.0, 14.0)
			KEY_5:
				_set_shot(Vector3(3.4, 2.2, -4.6), -28.0, -24.0, 11.5)


func _set_shot(f: Vector3, yaw: float, pitch: float, dist: float) -> void:
	_focus = f
	_yaw_deg = yaw
	_pitch_deg = pitch
	_dist = dist
	_update_camera()


func _process(delta: float) -> void:
	if delta > 0.0001:
		_fps_samples.append(1.0 / delta)
	if _capture_mode:
		return
	var move := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		move.z += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		move.x += 1.0
	if move.length_squared() > 0.001:
		var dir := move.normalized().rotated(Vector3.UP, deg_to_rad(_yaw_deg))
		_player.position += dir * 5.2 * delta
		_player.position.x = clampf(_player.position.x, -16.0, 17.0)
		_player.position.z = clampf(_player.position.z, -12.0, 16.0)
		_focus = _focus.lerp(_player.position + Vector3(0.0, 1.2, 0.0), 1.0 - exp(-6.0 * delta))
		_update_camera()


func _run_capture_sequence() -> void:
	var out_dir := ProjectSettings.globalize_path("res://../deliverables/godot_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var shots := [
		{"file": "shot_overview.png", "focus": Vector3(1.2, 1.6, 1.2), "yaw": -22.0, "pitch": -36.0, "dist": 29.5},
		{"file": "shot_wuxia_inn.png", "focus": Vector3(-5.8, 3.7, -5.8), "yaw": -22.0, "pitch": -24.0, "dist": 16.0},
		{"file": "shot_wuxia_pavilion.png", "focus": Vector3(13.2, 2.5, 1.5), "yaw": -32.0, "pitch": -24.0, "dist": 13.0},
		{"file": "shot_wuxia_paifang.png", "focus": Vector3(0.0, 2.9, 10.6), "yaw": -18.0, "pitch": -21.0, "dist": 13.5},
		{"file": "shot_wuxia_pine_rock.png", "focus": Vector3(3.4, 2.2, -4.6), "yaw": -28.0, "pitch": -23.0, "dist": 11.2},
	]

	# Hide HUD text cleanly on closeups, keep clean presentation
	_hud_label.get_parent().visible = false
	_fps_samples.clear()

	for s in shots:
		_set_shot(s["focus"], s["yaw"], s["pitch"], s["dist"])
		for _i in range(28):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var p := out_dir.path_join(String(s["file"]))
		img.save_png(p)
		print("CAPTURED: ", p)

	# Compute honest steady-state FPS after warm frames
	var steady := _fps_samples.slice(20) if _fps_samples.size() > 25 else _fps_samples
	var sum_fps := 0.0
	for v in steady:
		sum_fps += v
	var avg_fps := sum_fps / maxf(1.0, float(steady.size()))
	var report := {
		"avg_fps": snappedf(avg_fps, 0.1),
		"samples": steady.size(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	}
	var rp := out_dir.path_join("godot_capture_report.json")
	var f := FileAccess.open(rp, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("CAPTURE_REPORT: ", JSON.stringify(report))
	get_tree().quit()
