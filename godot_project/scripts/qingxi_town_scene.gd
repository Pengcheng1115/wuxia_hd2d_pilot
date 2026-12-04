extends Node3D

## 青溪渡 · HD-2D 江湖小镇 (Qingxi Crossing)
## 12 Colab Hunyuan3D-2.1 -> 2048 Normal+PBR Blender 5.2.1 Chinese Wuxia GLBs
## Assembled into a real, playable Jiangnan waterside Jianghu town with:
## - Depth-absorbing emerald creek, curved stone embankment, walkable single-arch stone bridge
## - Macro-weathered bluestone flagstones & mossy earth banks (zero tiling grid)
## - Dual lighting modes (`V` key): Morning Mist Chiaroscuro <-> Twilight Red Lanterns
## - 4x4 HD-2D pixel swordsman with volumetric normal map, WASD/Shift movement & `E` Jianghu dialogue
## - Automated 1080p multi-shot & FPS capture mode (`--capture-town`)

var _cam_pivot: Node3D
var _cam: Camera3D
var _yaw_deg: float = -24.0
var _pitch_deg: float = -38.0
var _dist: float = 24.5
var _focus: Vector3 = Vector3(-1.5, 1.3, 2.5)
var _dragging_rmb: bool = false
var _last_mouse: Vector2 = Vector2.ZERO

var _tilt_mat: ShaderMaterial
var _tilt_on: bool = true
var _dusk_mode: bool = false
var _capture_mode: bool = false

var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _bounce: DirectionalLight3D
var _lantern_lights: Array[OmniLight3D] = []
var _godrays: Array[MeshInstance3D] = []
var _boat_node: Node3D
var _boat_base_y: float = -0.60
var _t: float = 0.0

# Player & animation
var _player: CharacterBody3D
var _hero_mesh: MeshInstance3D
var _hero_mat: StandardMaterial3D
var _hero_cols: int = 4
var _hero_rows: int = 4
var _hero_dir_row: int = 0 # 0=down, 1=left, 2=right, 3=up
var _hero_walk_t: float = 0.0
var _hero_moving: bool = false

# UI & Jianghu interaction
var _hud_panel: PanelContainer
var _hud_title: Label
var _hud_hint: Label
var _prompt_box: PanelContainer
var _prompt_lbl: Label
var _dialog_panel: PanelContainer
var _dialog_name: Label
var _dialog_body: Label
var _dialog_open: bool = false
var _pois: Array[Dictionary] = []
var _active_poi_idx: int = -1
var _font_brush: Font
var _font_body: Font

var _fps_samples: Array[float] = []
var _collider_boxes: Array[AABB] = []


func _ready() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false

	_load_fonts()
	_build_environment_and_lights()
	_build_terrain_and_creek()
	_build_distant_ink_mountains()
	_spawn_town_architecture_and_props()
	_build_atmosphere_effects()
	_spawn_hero()
	_register_pois()
	_build_camera_and_ui()
	_apply_lighting_mood(false)

	var args := OS.get_cmdline_user_args()
	if "--capture-town" in args:
		_capture_mode = true
		call_deferred("_run_capture_sequence")


func _load_fonts() -> void:
	if ResourceLoader.exists("res://assets/fonts/MaShanZheng-Regular.ttf"):
		_font_brush = load("res://assets/fonts/MaShanZheng-Regular.ttf")
	if ResourceLoader.exists("res://assets/fonts/LXGWWenKaiGB-Medium.ttf"):
		_font_body = load("res://assets/fonts/LXGWWenKaiGB-Medium.ttf")
	elif ResourceLoader.exists("res://assets/fonts/LXGWWenKaiGB-Regular.ttf"):
		_font_body = load("res://assets/fonts/LXGWWenKaiGB-Regular.ttf")


func _build_environment_and_lights() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sun_angle_max = 22.0
	sky.sky_material = _sky_mat
	_env.sky = sky

	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.56
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 2.6

	_env.ssao_enabled = true
	_env.ssao_radius = 0.82
	_env.ssao_intensity = 1.50
	_env.ssao_power = 1.35

	_env.glow_enabled = true
	_env.glow_hdr_threshold = 1.02
	_env.glow_intensity = 0.34
	_env.glow_bloom = 0.08

	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 32.0
	_env.fog_depth_end = 135.0
	_env.fog_height = 4.2
	_env.fog_height_density = 0.018

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_split_1 = 0.30
	_sun.directional_shadow_max_distance = 105.0
	_sun.shadow_opacity = 0.84
	_sun.shadow_bias = 0.055
	_sun.look_at_from_position(Vector3(24.0, 21.0, 18.0), Vector3.ZERO, Vector3.UP)
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	_fill.shadow_enabled = false
	_fill.look_at_from_position(Vector3(-20.0, 14.0, -18.0), Vector3.ZERO, Vector3.UP)
	add_child(_fill)

	_bounce = DirectionalLight3D.new()
	_bounce.shadow_enabled = false
	_bounce.look_at_from_position(Vector3(6.0, -12.0, 10.0), Vector3(0.0, 4.0, 0.0), Vector3.UP)
	add_child(_bounce)


func _apply_lighting_mood(dusk: bool) -> void:
	_dusk_mode = dusk
	if not dusk:
		# Morning Mist Chiaroscuro (bright, warm Jiangnan sunlight + cool misty jade shadows)
		_sky_mat.sky_top_color = Color(0.42, 0.62, 0.77)
		_sky_mat.sky_horizon_color = Color(0.86, 0.86, 0.80)
		_sky_mat.ground_bottom_color = Color(0.22, 0.28, 0.26)
		_sky_mat.ground_horizon_color = Color(0.72, 0.77, 0.74)
		_env.ambient_light_color = Color(0.68, 0.78, 0.84)
		_env.ambient_light_energy = 0.74
		_env.tonemap_exposure = 0.96
		_env.fog_light_color = Color(0.76, 0.82, 0.81)
		_env.fog_density = 0.26
		_sun.light_color = Color(1.0, 0.86, 0.64)
		_sun.light_energy = 2.15
		_sun.look_at_from_position(Vector3(24.0, 20.0, 18.0), Vector3.ZERO, Vector3.UP)
		_fill.light_color = Color(0.48, 0.72, 0.88)
		_fill.light_energy = 0.56
		_bounce.light_color = Color(0.92, 0.72, 0.46)
		_bounce.light_energy = 0.24
		for pl in _lantern_lights:
			pl.light_energy = 1.65
			pl.omni_range = 7.5
		for gr in _godrays:
			gr.visible = true
	else:
		# Twilight Red Lanterns (deep moody indigo dusk + blazing warm amber lanterns Chiaroscuro)
		_sky_mat.sky_top_color = Color(0.04, 0.07, 0.16)
		_sky_mat.sky_horizon_color = Color(0.20, 0.16, 0.22)
		_sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.09)
		_sky_mat.ground_horizon_color = Color(0.11, 0.13, 0.19)
		_env.ambient_light_color = Color(0.20, 0.30, 0.50)
		_env.ambient_light_energy = 0.36
		_env.tonemap_exposure = 1.02
		_env.fog_light_color = Color(0.13, 0.18, 0.28)
		_env.fog_density = 0.34
		_sun.light_color = Color(0.92, 0.50, 0.32)
		_sun.light_energy = 0.48
		_sun.look_at_from_position(Vector3(-26.0, 11.0, 14.0), Vector3.ZERO, Vector3.UP)
		_fill.light_color = Color(0.26, 0.44, 0.78)
		_fill.light_energy = 0.36
		_bounce.light_color = Color(0.75, 0.42, 0.20)
		_bounce.light_energy = 0.14
		for pl in _lantern_lights:
			pl.light_energy = 5.2
			pl.omni_range = 14.5
		for gr in _godrays:
			gr.visible = false
	if _hud_title:
		var mood := "暮色华灯" if _dusk_mode else "晨雾清溪"
		_hud_title.text = "青溪渡 · 江湖水乡小镇  [%s]" % mood


func _make_ground_mat(mode: int, col_a: Color, col_b: Color, grout: Color, scale_val: float, wet_boost: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/wuxia_ground_macro.gdshader")
	sm.set_shader_parameter("surface_mode", mode)
	sm.set_shader_parameter("col_a", col_a)
	sm.set_shader_parameter("col_b", col_b)
	sm.set_shader_parameter("grout_col", grout)
	sm.set_shader_parameter("moss_col", Color(0.18, 0.29, 0.16))
	sm.set_shader_parameter("tile_scale", scale_val)
	sm.set_shader_parameter("wet_waterline_y", -0.45)
	sm.set_shader_parameter("wetness_boost", wet_boost)
	return sm


func _add_block(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_y: float = 0.0, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _build_terrain_and_creek() -> void:
	var root := Node3D.new()
	root.name = "TerrainAndCreek"
	add_child(root)

	var mat_plaza := _make_ground_mat(0, Color(0.39, 0.42, 0.41), Color(0.51, 0.52, 0.48), Color(0.18, 0.21, 0.20), 0.75, 0.12)
	var mat_grass := _make_ground_mat(1, Color(0.24, 0.34, 0.20), Color(0.35, 0.42, 0.24), Color(0.18, 0.24, 0.15), 1.0, 0.05)
	var mat_stone := _make_ground_mat(2, Color(0.45, 0.47, 0.45), Color(0.57, 0.57, 0.53), Color(0.21, 0.23, 0.22), 0.85, 0.15)
	var mat_bed := _make_ground_mat(1, Color(0.14, 0.19, 0.15), Color(0.20, 0.24, 0.18), Color(0.10, 0.13, 0.11), 0.7, 0.8)

	# Deep carved riverbed floor (Y = -2.45m so emerald depth shader shows rich shallow-to-deep absorption!)
	_add_block(root, Vector3(11.0, -3.45, 0.0), Vector3(180.0, 2.0, 180.0), mat_bed)

	# Subtle deep bank slope below waterline (depth >= 1.1m so no wide white foam terraces)
	_add_block(root, Vector3(6.1, -2.05, 0.0), Vector3(1.6, 1.0, 140.0), mat_bed)
	_add_block(root, Vector3(15.7, -2.05, 0.0), Vector3(1.6, 1.0, 140.0), mat_bed)

	# West Main Town Bank (X: -48 .. +5.4, top at Y = 0.0)
	_add_block(root, Vector3(-21.3, -1.25, 0.0), Vector3(53.4, 2.5, 92.0), mat_grass, 0.0, true)
	# Cut-stone river embankment wall along West bank (X = +5.4)
	_add_block(root, Vector3(5.35, -0.58, 0.0), Vector3(0.95, 1.36, 70.0), mat_stone, 0.0, false)
	# Embankment stone coping lip
	_add_block(root, Vector3(5.35, 0.14, -18.0), Vector3(1.15, 0.22, 31.0), mat_stone, 0.0, true)
	_add_block(root, Vector3(5.35, 0.14, 18.0), Vector3(1.15, 0.22, 23.0), mat_stone, 0.0, true)

	# East Garden & Pavilion Bank (X: +16.4 .. +64, top at Y = 0.15)
	_add_block(root, Vector3(40.2, -1.18, 0.0), Vector3(47.6, 2.66, 92.0), mat_grass, 0.0, true)
	# Cut-stone embankment along East bank (X = +16.4)
	_add_block(root, Vector3(16.45, -0.52, 0.0), Vector3(0.95, 1.48, 70.0), mat_stone, 0.0, false)
	_add_block(root, Vector3(16.45, 0.22, -16.0), Vector3(1.15, 0.22, 28.0), mat_stone, 0.0, true)
	_add_block(root, Vector3(16.45, 0.22, 16.5), Vector3(1.15, 0.22, 26.0), mat_stone, 0.0, true)

	# Bluestone Main Jianghu Avenue (South Paifang -> Central Market Square -> North Wuguan)
	_add_block(root, Vector3(-2.5, 0.03, 3.0), Vector3(6.4, 0.08, 36.0), mat_plaza)
	# Central Market Courtyard & Bridge Approach
	_add_block(root, Vector3(-1.5, 0.04, 0.5), Vector3(13.8, 0.09, 13.5), mat_plaza)
	# West Branch Lane to Inn & Teahouse
	_add_block(root, Vector3(-10.5, 0.03, -2.0), Vector3(11.5, 0.08, 12.0), mat_plaza)

	# Elevated Stone Plinth for Drunken Moon Inn (NW landmark, Y = +0.55)
	_add_block(root, Vector3(-11.5, 0.275, -7.8), Vector3(11.6, 0.55, 10.2), mat_stone, 0.0, true)
	for s in range(3):
		_add_block(root, Vector3(-11.5, 0.09 + s * 0.16, -2.2 - s * 0.42), Vector3(4.6, 0.16, 0.48), mat_stone, 0.0, true)

	# Elevated Stone Terrace for Qingfeng Wuguan (North focal hall, Y = +0.85)
	_add_block(root, Vector3(-1.8, 0.425, -16.2), Vector3(14.0, 0.85, 11.2), mat_stone, 0.0, true)
	for s in range(5):
		_add_block(root, Vector3(-1.8, 0.09 + s * 0.16, -9.4 - s * 0.40), Vector3(5.6, 0.16, 0.46), mat_stone, 0.0, true)

	# Stone Courtyard Apron for East Waterside Pavilion (Y = +0.20)
	_add_block(root, Vector3(21.4, 0.18, 0.2), Vector3(9.4, 0.14, 9.4), mat_plaza)
	_add_block(root, Vector3(18.0, 0.17, 0.2), Vector3(3.4, 0.12, 3.8), mat_plaza)

	# Weathered antique plank timber ferry pier descending to the Jiangnan Sampan Boat
	var mat_wood := _make_ground_mat(2, Color(0.25, 0.19, 0.13), Color(0.34, 0.26, 0.18), Color(0.12, 0.09, 0.06), 1.4, 0.25)
	_add_block(root, Vector3(5.9, -0.05, 9.2), Vector3(2.4, 0.16, 4.0), mat_wood, 0.0, true)
	_add_block(root, Vector3(7.5, -0.22, 9.2), Vector3(2.4, 0.14, 3.0), mat_wood, 0.0, true)
	# Pier pilings dipping cleanly into creek bed
	for px: float in [6.3, 8.3]:
		for pz: float in [7.9, 10.5]:
			var pile := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.13
			cm.bottom_radius = 0.15
			cm.height = 2.6
			pile.mesh = cm
			pile.material_override = mat_wood
			pile.position = Vector3(px, -1.05, pz)
			root.add_child(pile)

	# Invisible walkable arch-bridge collision ramp matching `wuxia_bridge` curve (X: 4.8 .. 17.0, Z = 0.2)
	var bridge_col := StaticBody3D.new()
	bridge_col.name = "WalkableBridgeDeck"
	root.add_child(bridge_col)
	var segs := 9
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var tm := (t0 + t1) * 0.5
		var x0 := lerpf(4.8, 17.0, t0)
		var x1 := lerpf(4.8, 17.0, t1)
		var y0 := 0.05 + sin(t0 * PI) * 1.48
		var y1 := 0.05 + sin(t1 * PI) * 1.48
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var dx := x1 - x0
		var dy := y1 - y0
		bs.size = Vector3(sqrt(dx * dx + dy * dy) + 0.15, 0.30, 3.0)
		cs.shape = bs
		cs.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.15, 0.2)
		cs.rotation.z = atan2(dy, dx)
		bridge_col.add_child(cs)

	# Single continuous Emerald Depth-Absorbing Creek Water Surface (zero segment seams!)
	var water_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 160.0)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	water_mi.mesh = pm
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/wuxia_water_emerald.gdshader")
	water_mi.material_override = wmat
	water_mi.position = Vector3(10.9, -0.50, 0.0)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water_mi)


func _build_distant_ink_mountains() -> void:
	# Multi-layered misty Chinese ink-wash mountain silhouettes surrounding the valley
	var mroot := Node3D.new()
	mroot.name = "InkMountains"
	add_child(mroot)

	var layers := [
		{"dist": 68.0, "h": 24.0, "col": Color(0.28, 0.39, 0.40), "count": 9, "seed": 11},
		{"dist": 98.0, "h": 38.0, "col": Color(0.42, 0.52, 0.54), "count": 11, "seed": 22},
		{"dist": 130.0, "h": 54.0, "col": Color(0.56, 0.65, 0.67), "count": 12, "seed": 33},
	]
	for layer: Dictionary in layers:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(layer["seed"])
		var mat := StandardMaterial3D.new()
		mat.albedo_color = layer["col"] as Color
		mat.roughness = 0.98
		mat.metallic = 0.0
		var cnt: int = int(layer["count"])
		for i in range(cnt):
			var ang: float = (float(i) / float(cnt)) * TAU + rng.randf_range(-0.14, 0.14)
			var r: float = float(layer["dist"]) + rng.randf_range(-8.0, 8.0)
			var h: float = float(layer["h"]) * rng.randf_range(0.72, 1.35)
			var w: float = h * rng.randf_range(1.4, 2.2)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 10
			sm.rings = 5
			mi.mesh = sm
			mi.material_override = mat
			mi.position = Vector3(cos(ang) * r, h * 0.25 - 4.0, sin(ang) * r)
			mi.scale = Vector3(w * 0.65, h * 0.72, w * 0.45)
			mi.rotation_degrees.y = rad_to_deg(-ang)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mroot.add_child(mi)


func _apply_contact_shadow(parent: Node3D, rx: float, rz: float, alpha: float = 0.46) -> void:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / (sz - 1) - 0.5) * 2.0
			var ny := (float(y) / (sz - 1) - 0.5) * 2.0
			var r := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - smoothstep(0.32, 1.0, r), 0.0, 1.0) * alpha
			img.set_pixel(x, y, Color(0.03, 0.05, 0.06, a))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(rx * 2.0, rz * 2.0)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	mi.position = Vector3(0.0, 0.03, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _spawn_glb(parent: Node3D, name_tag: String, path: String, pos: Vector3, rot_y: float, scl: Vector3, shadow_r: Vector2, col_box: Vector3 = Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.name = name_tag
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)

	if shadow_r.x > 0.1:
		_apply_contact_shadow(holder, shadow_r.x, shadow_r.y)

	if ResourceLoader.exists(path):
		var packed := load(path)
		if packed is PackedScene:
			var inst := (packed as PackedScene).instantiate() as Node3D
			inst.scale = scl
			holder.add_child(inst)
			_tune_glb_materials(inst)
	else:
		push_warning("Missing asset GLB: " + path)

	if col_box.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_box
		cs.shape = bs
		cs.position = Vector3(0.0, col_box.y * 0.5, 0.0)
		sb.add_child(cs)
		holder.add_child(sb)
	return holder


func _tune_glb_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := mi.mesh
		if mesh:
			for si in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.metallic = minf(sm.metallic, 0.08)
					sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mi.set_surface_override_material(si, sm)
	for c in node.get_children():
		_tune_glb_materials(c)


func _spawn_lantern_post(parent: Node3D, tag: String, pos: Vector3, rot_y: float = 0.0) -> void:
	var h := _spawn_glb(parent, tag, "res://assets/models/wuxia_lantern_post.glb", pos, rot_y, Vector3.ONE, Vector2(0.85, 0.85), Vector3(0.55, 2.8, 0.55))
	_set_shadows_recursive(h, false)
	# Warm lantern glow bulb nestled right beneath the lantern cap + dynamic 3D OmniLight
	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.54, 0.22)
	pl.light_energy = 1.8
	pl.omni_range = 8.5
	pl.shadow_enabled = false
	pl.position = Vector3(0.0, 2.25, 0.0)
	h.add_child(pl)
	_lantern_lights.append(pl)


func _set_shadows_recursive(node: Node, cast_on: bool) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_set_shadows_recursive(c, cast_on)


func _spawn_town_architecture_and_props() -> void:
	var arch := Node3D.new()
	arch.name = "TownArchitecture"
	add_child(arch)

	# 1. South Entrance Stone Memorial Archway (Paifang) spanning the bluestone main road
	_spawn_glb(arch, "Paifang_SouthGate", "res://assets/models/wuxia_paifang.glb", Vector3(-2.5, 0.05, 16.5), 0.0, Vector3(1.02, 1.02, 1.02), Vector2(4.6, 2.0))
	# Two flanking pillar colliders for paifang so player walks cleanly through central bay!
	for px: float in [-5.8, 0.8]:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 5.0, 1.8)
		cs.shape = bs
		sb.position = Vector3(px, 2.5, 16.5)
		sb.add_child(cs)
		arch.add_child(sb)

	# 2. Drunken Moon Inn (NW high-plinth focal landmark, facing SE plaza)
	_spawn_glb(arch, "Inn_DrunkenMoon", "res://assets/models/wuxia_inn.glb", Vector3(-11.5, 0.55, -7.8), 12.0, Vector3(1.05, 1.05, 1.05), Vector2(5.4, 4.6), Vector3(8.2, 7.0, 6.8))
	# Warm entrance doorway glow for the Inn
	var inn_light := OmniLight3D.new()
	inn_light.light_color = Color(1.0, 0.60, 0.26)
	inn_light.light_energy = 2.0
	inn_light.omni_range = 10.0
	inn_light.position = Vector3(-10.5, 3.0, -3.2)
	arch.add_child(inn_light)
	_lantern_lights.append(inn_light)

	# 3. Qingfeng Wuguan (North elevated martial arts hall facing South down the main road)
	_spawn_glb(arch, "Wuguan_NorthHall", "res://assets/models/wuxia_wuguan.glb", Vector3(-1.8, 0.85, -16.2), 0.0, Vector3(1.08, 1.08, 1.08), Vector2(6.2, 4.5), Vector3(10.0, 6.5, 7.2))
	var wg_light := OmniLight3D.new()
	wg_light.light_color = Color(1.0, 0.58, 0.24)
	wg_light.light_energy = 2.0
	wg_light.omni_range = 11.0
	wg_light.position = Vector3(-1.8, 3.2, -11.2)
	arch.add_child(wg_light)
	_lantern_lights.append(wg_light)

	# 4. Jiangnan Horse-Head Wall Teahouse (shifted SW to give generous alley clearance from Drunken Moon Inn)
	_spawn_glb(arch, "Teahouse_West", "res://assets/models/wuxia_house_a.glb", Vector3(-14.6, 0.0, 4.5), 82.0, Vector3(1.0, 1.0, 1.0), Vector2(4.8, 4.4), Vector3(7.4, 7.0, 6.4))

	# 5. Roadside Wine & Herbalist Shop (SW commercial street facing East, clear of paifang lanterns)
	_spawn_glb(arch, "Shop_WineHerbs", "res://assets/models/wuxia_shop.glb", Vector3(-10.5, 0.0, 11.8), 72.0, Vector3(1.04, 1.04, 1.04), Vector2(4.0, 3.6), Vector3(5.8, 4.6, 4.8))
	var shop_light := OmniLight3D.new()
	shop_light.light_color = Color(1.0, 0.58, 0.24)
	shop_light.light_energy = 1.9
	shop_light.omni_range = 9.0
	shop_light.position = Vector3(-7.6, 2.3, 11.4)
	arch.add_child(shop_light)
	_lantern_lights.append(shop_light)

	# 6. Single-Arch Carved Stone Canal Bridge spanning Qingxi Creek (sunk -0.25m & widened so both piers lock solidly into stone embankments!)
	_spawn_glb(arch, "Bridge_QingxiArch", "res://assets/models/wuxia_bridge.glb", Vector3(11.15, -0.60, 0.2), 90.0, Vector3(1.12, 1.05, 1.48), Vector2(0.0, 0.0))

	# 7. Waterside Double-Eave Pavilion (East bank facing the stone bridge exit)
	_spawn_glb(arch, "Pavilion_EastGarden", "res://assets/models/wuxia_pavilion.glb", Vector3(21.4, 0.22, 0.2), -78.0, Vector3(1.02, 1.02, 1.02), Vector2(3.8, 3.8), Vector3(4.6, 5.0, 4.6))
	var pav_light := OmniLight3D.new()
	pav_light.light_color = Color(1.0, 0.62, 0.28)
	pav_light.light_energy = 2.0
	pav_light.omni_range = 10.0
	pav_light.position = Vector3(21.4, 3.2, 0.2)
	arch.add_child(pav_light)
	_lantern_lights.append(pav_light)

	# 8. Second Jiangnan Waterside Residence (NE bank framing the river bend)
	_spawn_glb(arch, "WatersideManor_NE", "res://assets/models/wuxia_house_a.glb", Vector3(22.5, 0.15, -12.6), -42.0, Vector3(1.06, 1.06, 1.06), Vector2(5.0, 4.6), Vector3(7.6, 7.2, 6.6))

	# 9. Ancient Pine & Taihu Scholar Rock (Courtyard garden landmark between Inn, Wuguan & Creek)
	_spawn_glb(arch, "PineRock_Courtyard", "res://assets/models/wuxia_pine_rock.glb", Vector3(2.8, 0.0, -7.2), -28.0, Vector3(1.05, 1.05, 1.05), Vector2(3.0, 2.4), Vector3(3.4, 4.2, 2.2))
	# Secondary pine-rock accent behind East Pavilion
	_spawn_glb(arch, "PineRock_EastHill", "res://assets/models/wuxia_pine_rock.glb", Vector3(25.8, 0.15, 7.5), 145.0, Vector3(0.95, 0.95, 0.95), Vector2(2.8, 2.2), Vector3(3.0, 4.0, 2.0))

	# 10. Jiangnan Black-Canopy Sampan Boat moored properly in creek waterline right beside the ferry pier
	_boat_node = _spawn_glb(arch, "DockBoat_Wupeng", "res://assets/models/wuxia_dock_boat.glb", Vector3(9.65, _boat_base_y, 9.3), 6.0, Vector3(0.80, 0.80, 0.80), Vector2(0.0, 0.0))

	# 11. Authentic 3D Weeping Willows framing the river banks & sealing upstream horizon (shifted clear of foreground cameras)
	var willows := [
		{"pos": Vector3(3.6, 0.0, 14.4), "rot": 25.0, "s": 1.02},
		{"pos": Vector3(19.0, 0.15, -6.8), "rot": -135.0, "s": 1.02},
		{"pos": Vector3(19.2, 0.15, 11.8), "rot": -70.0, "s": 1.08},
		{"pos": Vector3(3.8, 0.0, -16.8), "rot": 60.0, "s": 0.96},
		{"pos": Vector3(11.5, -0.2, -26.5), "rot": 15.0, "s": 1.25},
	]
	for i in range(willows.size()):
		var w: Dictionary = willows[i]
		var s: float = float(w["s"])
		_spawn_glb(arch, "Willow_%d" % i, "res://assets/models/wuxia_willow.glb", w["pos"], float(w["rot"]), Vector3(s, s, s), Vector2(3.6, 3.6), Vector3(1.4, 4.5, 1.4))

	# 12. Sculpted 3D Jade Bamboo Clumps framing the Jianghu valley & sealing upstream creek bend
	var bamboos := [
		{"pos": Vector3(-19.5, 0.0, -12.5), "rot": 15.0, "s": 1.15},
		{"pos": Vector3(-20.2, 0.0, -4.0), "rot": 88.0, "s": 1.05},
		{"pos": Vector3(-19.4, 0.0, 8.0), "rot": 142.0, "s": 1.10},
		{"pos": Vector3(-14.2, 0.0, 17.0), "rot": 35.0, "s": 1.05},
		{"pos": Vector3(-9.5, 0.0, -18.5), "rot": 210.0, "s": 1.20},
		{"pos": Vector3(4.5, 0.0, -22.0), "rot": 65.0, "s": 1.18},
		{"pos": Vector3(8.5, 0.0, -27.5), "rot": 120.0, "s": 1.25},
		{"pos": Vector3(15.5, 0.15, -26.0), "rot": 35.0, "s": 1.22},
		{"pos": Vector3(27.5, 0.15, -4.2), "rot": -40.0, "s": 1.18},
		{"pos": Vector3(28.0, 0.15, 2.2), "rot": 115.0, "s": 1.12},
		{"pos": Vector3(24.5, 0.15, 13.5), "rot": 175.0, "s": 1.10},
		{"pos": Vector3(19.5, 0.15, -19.5), "rot": 52.0, "s": 1.22},
		{"pos": Vector3(-16.5, 0.0, 19.5), "rot": 240.0, "s": 1.08},
		{"pos": Vector3(3.8, 0.0, 19.2), "rot": 10.0, "s": 1.02},
	]
	for i in range(bamboos.size()):
		var b: Dictionary = bamboos[i]
		var s: float = float(b["s"])
		var bnode := _spawn_glb(arch, "BambooClump_%d" % i, "res://assets/models/wuxia_bamboo_clump.glb", b["pos"], float(b["rot"]), Vector3(s, s, s), Vector2(2.6, 2.6), Vector3(1.8, 4.5, 1.8))
		_set_shadows_recursive(bnode, false)

	# 13. Antique Chinese Palace Lantern Posts placed cleanly clear of stairs & shop fronts
	var lanterns: Array[Vector3] = [
		Vector3(-7.0, 0.0, 15.0), Vector3(1.6, 0.0, 14.8),
		Vector3(-6.8, 0.0, 4.8), Vector3(2.2, 0.0, 3.6),
		Vector3(4.4, 0.0, -2.6), Vector3(17.6, 0.15, 3.8),
		Vector3(-6.2, 0.0, -5.8), Vector3(2.8, 0.0, -11.5),
		Vector3(5.6, 0.0, 7.2), Vector3(17.8, 0.15, -8.5),
	]
	for i in range(lanterns.size()):
		_spawn_lantern_post(arch, "LanternPost_%d" % i, lanterns[i], float(i * 45))


func _build_atmosphere_effects() -> void:
	var fx := Node3D.new()
	fx.name = "AtmosphereFX"
	add_child(fx)

	# 4 Volumetric Morning Mist God-Ray beams clearly streaming across bamboo, bridge & courtyard
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = load("res://shaders/wuxia_godray.gdshader")
	ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.88, 0.62))
	ray_mat.set_shader_parameter("intensity", 0.22)

	var ray_specs := [
		{"pos": Vector3(-5.0, 8.5, -1.0), "r_top": 1.8, "r_bot": 4.4, "h": 18.0},
		{"pos": Vector3(11.0, 9.0, 1.0), "r_top": 2.2, "r_bot": 5.0, "h": 19.0},
		{"pos": Vector3(19.5, 8.5, -3.5), "r_top": 1.6, "r_bot": 4.2, "h": 18.0},
		{"pos": Vector3(-2.0, 8.5, 13.0), "r_top": 1.8, "r_bot": 4.6, "h": 18.0},
	]
	for rs: Dictionary in ray_specs:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(rs["r_top"])
		cm.bottom_radius = float(rs["r_bot"])
		cm.height = float(rs["h"])
		cm.cap_top = false
		cm.cap_bottom = false
		cm.radial_segments = 18
		mi.mesh = cm
		mi.material_override = ray_mat
		mi.position = rs["pos"] as Vector3
		mi.rotation_degrees = Vector3(20.0, 0.0, -32.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(mi)
		_godrays.append(mi)

	# Soft floating morning sunlight motes & drifting willow/bamboo flecks
	var gp := GPUParticles3D.new()
	gp.amount = 110
	gp.lifetime = 9.0
	gp.preprocess = 4.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(26.0, 7.0, 22.0)
	pmat.direction = Vector3(0.45, -0.28, 0.18)
	pmat.initial_velocity_min = 0.35
	pmat.initial_velocity_max = 0.95
	pmat.gravity = Vector3(0.0, -0.05, 0.0)
	pmat.scale_min = 0.04
	pmat.scale_max = 0.09
	gp.process_material = pmat

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var pimg := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py in range(32):
		for px in range(32):
			var dx := (float(px) / 31.0 - 0.5) * 2.0
			var dy := (float(py) / 31.0 - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.08, 1.0, r), 0.0, 1.0) * 0.50
			pimg.set_pixel(px, py, Color(1.0, 0.91, 0.66, a))
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = ImageTexture.create_from_image(pimg)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dmat
	gp.draw_pass_1 = qm
	gp.position = Vector3(2.0, 5.5, 0.0)
	fx.add_child(gp)


func _spawn_hero() -> void:
	_player = CharacterBody3D.new()
	_player.name = "WuxiaHero"
	_player.position = Vector3(-2.5, 0.15, 7.8)
	_player.floor_max_angle = deg_to_rad(46.0)
	_player.floor_snap_length = 0.35
	add_child(_player)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	_player.add_child(col)

	var tex_path := "res://assets/sprites/wuxia_hero_sheet.png"
	var nrm_path := "res://assets/sprites/wuxia_hero_sheet_normal.png"
	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	var nrm: Texture2D = load(nrm_path) if ResourceLoader.exists(nrm_path) else null

	_hero_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.98, 2.46)
	qm.center_offset = Vector3(0.0, 1.18, 0.0)
	_hero_mesh.mesh = qm

	_hero_mat = StandardMaterial3D.new()
	if tex:
		_hero_mat.albedo_texture = tex
	_hero_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_hero_mat.texture_repeat = false
	_hero_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_hero_mat.alpha_scissor_threshold = 0.5
	_hero_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hero_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_hero_mat.billboard_keep_scale = true
	_hero_mat.roughness = 0.86
	_hero_mat.metallic_specular = 0.20
	if nrm:
		_hero_mat.normal_enabled = true
		_hero_mat.normal_texture = nrm
		_hero_mat.normal_scale = 0.85
	_hero_mat.rim_enabled = true
	_hero_mat.rim = 0.22
	_hero_mat.rim_tint = 0.55

	_hero_mesh.material_override = _hero_mat
	_hero_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_player.add_child(_hero_mesh)
	_apply_contact_shadow(_player, 0.88, 0.66, 0.80)
	_update_hero_uv(0, 0)


func _update_hero_uv(row: int, col: int) -> void:
	if _hero_mat == null:
		return
	var sx := 1.0 / float(_hero_cols)
	var sy := 1.0 / float(_hero_rows)
	_hero_mat.uv1_scale = Vector3(sx, sy, 1.0)
	_hero_mat.uv1_offset = Vector3(float(col) * sx, float(row) * sy, 0.0)


func _register_pois() -> void:
	_pois = [
		{
			"pos": Vector3(-2.5, 0.1, 14.2),
			"title": "青溪渡石牌坊",
			"hint": "[E] 查看青溪渡界碑",
			"text": "青溪渡坐落江南山水交汇处，南出官道、东通水驿。近来听闻武林各派齐聚北面清风武馆，镇上客栈茶坊日夜人声鼎沸。"
		},
		{
			"pos": Vector3(-9.6, 0.4, -2.0),
			"title": "醉月楼 · 江湖客栈",
			"hint": "[E] 听醉月楼掌柜闲谈",
			"text": "客官一路风尘，上房备好热茶与陈年花雕。昨夜听闻有位使快剑的黑衣侠客在东岸听泉亭独坐至天明，也不知在等何人。"
		},
		{
			"pos": Vector3(-1.8, 0.5, -9.2),
			"title": "清风武馆",
			"hint": "[E] 阅读武馆演武帖",
			"text": "『凡入清风门下切磋者，不论门户出身，点到为止。剑走轻灵、掌稳中宫，胜者可借阅后堂残卷《青溪剑谱》。』"
		},
		{
			"pos": Vector3(6.2, 0.1, 8.8),
			"title": "青溪水驿 · 乌篷渡口",
			"hint": "[E] 询问船家渡口水路",
			"text": "少侠可是要乘船去下游姑苏城？今日晨雾尚浓，待午后雾散便可解缆启程；趁这工夫不妨过石拱桥去东岸凉亭喝盏新茶。"
		},
	]


func _build_camera_and_ui() -> void:
	_cam_pivot = Node3D.new()
	add_child(_cam_pivot)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.25
	_cam.far = 260.0
	_cam_pivot.add_child(_cam)
	_update_camera()

	var cl := CanvasLayer.new()
	add_child(cl)

	var post := ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tilt_mat = ShaderMaterial.new()
	_tilt_mat.shader = load("res://shaders/wuxia_post_grade.gdshader")
	_tilt_mat.set_shader_parameter("tilt_shift_strength", 0.65)
	_tilt_mat.set_shader_parameter("vignette_strength", 0.15)
	post.material = _tilt_mat
	cl.add_child(post)

	# Restrained antique ink-paper top-left HUD bar
	_hud_panel = PanelContainer.new()
	_hud_panel.position = Vector2(20, 18)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.10, 0.11, 0.78)
	st.border_color = Color(0.68, 0.59, 0.42, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_hud_panel.add_theme_stylebox_override("panel", st)
	cl.add_child(_hud_panel)

	var vb := VBoxContainer.new()
	_hud_panel.add_child(vb)

	_hud_title = Label.new()
	_hud_title.text = "青溪渡 · 江湖水乡小镇  [晨雾清溪]"
	if _font_brush:
		_hud_title.add_theme_font_override("font", _font_brush)
	_hud_title.add_theme_font_size_override("font_size", 26)
	_hud_title.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	vb.add_child(_hud_title)

	_hud_hint = Label.new()
	_hud_hint.text = "WASD 行走 | Shift 轻功 | 右键/QE 旋转 | 滚轮缩放 | V 晨雾/华灯夜景 | T 移轴 | E 交互 | 1-6 打卡机位"
	if _font_body:
		_hud_hint.add_theme_font_override("font", _font_body)
	_hud_hint.add_theme_font_size_override("font_size", 14)
	_hud_hint.add_theme_color_override("font_color", Color(0.78, 0.83, 0.80))
	vb.add_child(_hud_hint)

	# Bottom interaction hint pill
	_prompt_box = PanelContainer.new()
	_prompt_box.visible = false
	_prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_box.offset_left = -160
	_prompt_box.offset_right = 160
	_prompt_box.offset_top = -96
	_prompt_box.offset_bottom = -56
	_prompt_box.add_theme_stylebox_override("panel", st)
	cl.add_child(_prompt_box)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_body:
		_prompt_lbl.add_theme_font_override("font", _font_body)
	_prompt_lbl.add_theme_font_size_override("font_size", 17)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	_prompt_box.add_child(_prompt_lbl)

	# Jianghu Dialogue Scroll Box
	_dialog_panel = PanelContainer.new()
	_dialog_panel.visible = false
	_dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialog_panel.offset_left = -380
	_dialog_panel.offset_right = 380
	_dialog_panel.offset_top = -188
	_dialog_panel.offset_bottom = -32
	var dst := st.duplicate() as StyleBoxFlat
	dst.bg_color = Color(0.09, 0.10, 0.11, 0.90)
	dst.border_color = Color(0.78, 0.66, 0.44, 0.92)
	dst.set_border_width_all(2)
	dst.content_margin_left = 22
	dst.content_margin_right = 22
	dst.content_margin_top = 14
	dst.content_margin_bottom = 14
	_dialog_panel.add_theme_stylebox_override("panel", dst)
	cl.add_child(_dialog_panel)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	_dialog_panel.add_child(dvb)

	_dialog_name = Label.new()
	if _font_brush:
		_dialog_name.add_theme_font_override("font", _font_brush)
	_dialog_name.add_theme_font_size_override("font_size", 24)
	_dialog_name.add_theme_color_override("font_color", Color(0.96, 0.84, 0.56))
	dvb.add_child(_dialog_name)

	_dialog_body = Label.new()
	_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		_dialog_body.add_theme_font_override("font", _font_body)
	_dialog_body.add_theme_font_size_override("font_size", 18)
	_dialog_body.add_theme_color_override("font_color", Color(0.92, 0.91, 0.87))
	dvb.add_child(_dialog_body)


func _update_camera() -> void:
	_cam_pivot.position = _focus
	_cam_pivot.rotation_degrees = Vector3(_pitch_deg, _yaw_deg, 0.0)
	_cam.position = Vector3(0.0, 0.0, _dist)


func _set_shot(f: Vector3, yaw: float, pitch: float, dist: float) -> void:
	_focus = f
	_yaw_deg = yaw
	_pitch_deg = pitch
	_dist = dist
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_rmb = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist = clampf(_dist * 0.90, 10.5, 36.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist = clampf(_dist / 0.90, 10.5, 36.0)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging_rmb:
		var mm := event as InputEventMouseMotion
		var d := mm.position - _last_mouse
		_last_mouse = mm.position
		_yaw_deg -= d.x * 0.28
		_pitch_deg = clampf(_pitch_deg - d.y * 0.22, -56.0, -22.0)
		_update_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.physical_keycode:
			KEY_Q:
				_yaw_deg -= 45.0
				_update_camera()
			KEY_E:
				if _dialog_open:
					_dialog_open = false
					_dialog_panel.visible = false
				elif _active_poi_idx >= 0:
					var poi: Dictionary = _pois[_active_poi_idx]
					_dialog_name.text = String(poi["title"])
					_dialog_body.text = String(poi["text"]) + "\n（按 E 键关闭）"
					_dialog_panel.visible = true
					_dialog_open = true
				else:
					_yaw_deg += 45.0
					_update_camera()
			KEY_V:
				_apply_lighting_mood(not _dusk_mode)
			KEY_T:
				_tilt_on = not _tilt_on
				_tilt_mat.set_shader_parameter("tilt_shift_strength", 0.65 if _tilt_on else 0.0)
			KEY_1:
				_set_shot(Vector3(1.5, 1.5, 2.0), -24.0, -37.0, 33.0)
			KEY_2:
				_set_shot(Vector3(-4.5, 1.8, -5.5), -18.0, -30.0, 24.0)
			KEY_3:
				_set_shot(Vector3(12.5, 1.4, 2.0), -34.0, -28.0, 21.0)
			KEY_4:
				_set_shot(Vector3(-2.0, 1.8, 12.5), -16.0, -24.0, 19.5)
			KEY_5:
				_set_shot(Vector3(10.5, 0.8, 8.8), -44.0, -26.0, 15.5)
			KEY_6:
				_set_shot(Vector3(-10.8, 2.6, -6.5), 14.0, -26.0, 17.5)


func _physics_process(delta: float) -> void:
	if _capture_mode:
		return
	var move := Vector2.ZERO
	if not _dialog_open:
		if Input.is_physical_key_pressed(KEY_W):
			move.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			move.y += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			move.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			move.x += 1.0

	var speed := 7.2 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.6
	if move.length_squared() > 0.01:
		_hero_moving = true
		var dir3 := Vector3(move.x, 0.0, move.y).normalized().rotated(Vector3.UP, deg_to_rad(_yaw_deg))
		_player.velocity.x = dir3.x * speed
		_player.velocity.z = dir3.z * speed
		# Determine screen-space facing row matching generated sheet: 0=down, 1=right, 2=left, 3=up
		if absf(move.x) > absf(move.y):
			_hero_dir_row = 2 if move.x < 0.0 else 1
		else:
			_hero_dir_row = 3 if move.y < 0.0 else 0
	else:
		_hero_moving = false
		_player.velocity.x = 0.0
		_player.velocity.z = 0.0

	if not _player.is_on_floor():
		_player.velocity.y -= 18.0 * delta
	else:
		_player.velocity.y = -0.5

	_player.move_and_slide()
	# Keep player safely inside playable town bounds (prevent falling off outer edges or into creek)
	_player.position.x = clampf(_player.position.x, -17.5, 25.5)
	_player.position.z = clampf(_player.position.z, -12.0, 19.5)
	if _player.position.y < -0.35:
		_player.position = Vector3(-2.5, 0.25, 7.8)

	_focus = _focus.lerp(_player.position + Vector3(0.0, 1.35, 0.0), 1.0 - exp(-6.5 * delta))
	_update_camera()


func _process(delta: float) -> void:
	_t += delta
	if delta > 0.0001:
		_fps_samples.append(1.0 / delta)

	# Gentle creek bobbing for the moored Jiangnan sampan boat
	if _boat_node:
		_boat_node.position.y = _boat_base_y + sin(_t * 1.55) * 0.045
		_boat_node.rotation_degrees.z = sin(_t * 1.15) * 1.6

	# Subtle warm lantern flicker
	for i in range(_lantern_lights.size()):
		var base_e := 4.6 if _dusk_mode else 1.65
		_lantern_lights[i].light_energy = base_e * (0.94 + 0.06 * sin(_t * 4.2 + float(i) * 1.7))

	# Hero 4-frame walk animation
	if _hero_moving:
		_hero_walk_t += delta * 7.5
		var col := int(_hero_walk_t) % _hero_cols
		_update_hero_uv(_hero_dir_row, col)
	else:
		_update_hero_uv(_hero_dir_row, 0)

	# Proximity check for Jianghu POIs
	if not _capture_mode and _player:
		var best_idx := -1
		var best_d := 3.6
		for i in range(_pois.size()):
			var p: Vector3 = _pois[i]["pos"]
			var d := Vector2(_player.position.x - p.x, _player.position.z - p.z).length()
			if d < best_d:
				best_d = d
				best_idx = i
		_active_poi_idx = best_idx
		if best_idx >= 0 and not _dialog_open:
			_prompt_lbl.text = String(_pois[best_idx]["hint"])
			_prompt_box.visible = true
		else:
			_prompt_box.visible = false


func _run_capture_sequence() -> void:
	var out_dir := ProjectSettings.globalize_path("res://../deliverables/town_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var shots := [
		{"file": "town_01_morning_overview.png", "dusk": false, "hud": true, "focus": Vector3(2.2, 1.6, 1.5), "yaw": -24.0, "pitch": -37.0, "dist": 34.0},
		{"file": "town_02_dusk_lanterns_overview.png", "dusk": true, "hud": true, "focus": Vector3(2.2, 1.6, 1.5), "yaw": -24.0, "pitch": -37.0, "dist": 34.0},
		{"file": "town_03_bridge_pavilion_creek.png", "dusk": false, "hud": false, "focus": Vector3(14.5, 1.5, 0.2), "yaw": -16.0, "pitch": -28.0, "dist": 19.5},
		{"file": "town_04_market_inn_wuguan.png", "dusk": false, "hud": false, "focus": Vector3(-5.8, 2.0, -5.8), "yaw": -18.0, "pitch": -30.0, "dist": 24.5},
		{"file": "town_05_paifang_shop_hero.png", "dusk": false, "hud": false, "focus": Vector3(-3.8, 1.6, 10.5), "yaw": -18.0, "pitch": -24.0, "dist": 18.5},
		{"file": "town_06_dusk_ferry_boat.png", "dusk": true, "hud": false, "focus": Vector3(10.0, 0.5, 8.8), "yaw": 12.0, "pitch": -26.0, "dist": 14.5},
	]

	for s: Dictionary in shots:
		_apply_lighting_mood(bool(s["dusk"]))
		_hud_panel.visible = bool(s["hud"])
		_set_shot(s["focus"], float(s["yaw"]), float(s["pitch"]), float(s["dist"]))
		for _i in range(28):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var p := out_dir.path_join(String(s["file"]))
		img.save_png(p)
		print("TOWN_CAPTURED: ", p)

	# Dedicated honest 120-frame live play benchmark (with HUD ON, camera orbiting, zero PNG I/O stall)
	_apply_lighting_mood(false)
	_hud_panel.visible = true
	_set_shot(Vector3(2.2, 1.6, 1.5), -24.0, -37.0, 30.0)
	for _w in range(20):
		await get_tree().process_frame
	_fps_samples.clear()
	for fi in range(120):
		_yaw_deg = -24.0 + float(fi) * 0.55
		_update_camera()
		await get_tree().process_frame

	var steady: Array[float] = _fps_samples.duplicate()
	var sum_fps := 0.0
	for v in steady:
		sum_fps += v
	var avg_fps := sum_fps / maxf(1.0, float(steady.size()))
	var sorted: Array[float] = steady.duplicate()
	sorted.sort()
	var p01_idx: int = clampi(int(floor(float(sorted.size()) * 0.01)), 0, maxi(0, sorted.size() - 1))
	var low_1pct: float = float(sorted[p01_idx]) if sorted.size() > 0 else avg_fps

	var report := {
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(low_1pct, 0.1),
		"samples": steady.size(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	}
	var rp := out_dir.path_join("town_capture_report.json")
	var f := FileAccess.open(rp, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("TOWN_REPORT: ", JSON.stringify(report))
	get_tree().quit()
