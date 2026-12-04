extends Node3D
class_name QingxiInteriorsManager

## 《青溪寒刃》序章 4 处高工艺推门 3D 剖切室内管理器
## 1. inn_1f       — 醉月客栈 1F 大堂（柜台/酒架/八仙桌/后厨烫酒灶/楼梯直通2F/孙掌柜/店小二/花三爷/盐帮护卫）
## 2. inn_2f       — 醉月客栈 2F 东厢房（水墨屏风/书案盐引密契/架子床/后窗潜入点/钱算盘/提刑司暗卫）
## 3. wuguan_hall  — 清风武馆正堂（青石练武地/双侧兵器架与木人桩/水墨屏风/周镇山馆主）
## 4. shop_cellar  — 青溪酒肆药铺 & 地下盐窖（百子药柜/晒药架/陈老掌柜 + 石梯直下潮湿地下盐窖/巨缸盐袋/铁箍密箱）

var _interiors: Dictionary = {}
var _all_interior_units: Array = []
var _all_lights: Array[OmniLight3D] = []
var _t: float = 0.0


func _make_pbr_mat(tex_key: String, world_tile_m: float = 2.0, tint: Color = Color.WHITE, rough_min: float = 0.50) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/r34_wuxia/wuxia_world_relief.gdshader")
	var base := "res://assets/textures/qingxi_pbr/" + tex_key
	if ResourceLoader.exists(base + ".png"):
		sm.set_shader_parameter("albedo_tex", load(base + ".png"))
	if ResourceLoader.exists(base + "_normal.png"):
		sm.set_shader_parameter("normal_tex", load(base + "_normal.png"))
	if ResourceLoader.exists(base + "_rough.png"):
		sm.set_shader_parameter("rough_tex", load(base + "_rough.png"))
	sm.set_shader_parameter("world_tile_m", world_tile_m)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("normal_strength", 0.72)
	sm.set_shader_parameter("parallax_depth", 0.015)
	sm.set_shader_parameter("roughness_min", rough_min)
	sm.set_shader_parameter("specular_strength", 0.08)
	return sm


func _make_solid_mat(col: Color, rough: float = 0.85, emit_col: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, with_col: bool = false, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	parent.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _spawn_glb(parent: Node3D, tag: String, path: String, pos: Vector3, rot_y: float = 0.0, scl: float = 1.0, col_sz: Vector3 = Vector3.ZERO) -> Node3D:
	var h := Node3D.new()
	h.name = tag
	h.position = pos
	h.rotation_degrees.y = rot_y
	parent.add_child(h)
	if ResourceLoader.exists(path):
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		inst.scale = Vector3(scl, scl, scl)
		h.add_child(inst)
	if col_sz.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_sz
		cs.shape = bs
		cs.position = Vector3(0.0, col_sz.y * 0.5, 0.0)
		sb.add_child(cs)
		h.add_child(sb)
	return h


func _make_tex_mat(tex_path: String, rough: float = 0.80, emit_e: float = 0.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	if ResourceLoader.exists(tex_path):
		var tx: Texture2D = load(tex_path)
		m.albedo_texture = tx
		if emit_e > 0.0:
			m.emission_enabled = true
			m.emission_texture = tx
			m.emission_energy_multiplier = emit_e
	return m


func _add_lantern(parent: Node3D, pos: Vector3, energy: float = 1.65, rng: float = 9.0, col: Color = Color(1.0, 0.74, 0.44)) -> void:
	_spawn_glb(parent, "Lantern", "res://assets/models/interiors/int_palace_lantern.glb", pos + Vector3(0.0, 0.1, 0.0), 0.0, 0.96)
	var pl := OmniLight3D.new()
	pl.light_color = col
	pl.light_energy = energy
	pl.omni_range = rng
	pl.shadow_enabled = false
	pl.position = pos
	parent.add_child(pl)
	_all_lights.append(pl)


func _build_cutaway_room_shell(
	root: Node3D, w: float, d: float, h: float,
	mat_floor: Material, mat_wall_back: Material, mat_wood_trim: Material,
	mat_cap: Material, mat_lattice: Material, win_xs: Array = [],
	side_scroll_tex: String = "res://assets/textures/props/calligraphy_scroll.png"
) -> void:
	# Grounded dark outer stage void skirt (clean theatrical cutaway framing)
	_add_box(root, Vector3(0.0, -0.42, 0.0), Vector3(w + 26.0, 0.20, d + 26.0), _make_solid_mat(Color(0.032, 0.034, 0.040), 0.98), false)
	# Walkable interior floor slab
	_add_box(root, Vector3(0.0, -0.15, 0.0), Vector3(w, 0.30, d), mat_floor, true)

	var wt := 0.34
	# Back (North, -Z), Left (West, -X), Right (East, +X) cutaway walls + dark top caps
	_add_box(root, Vector3(0.0, h * 0.5, -d * 0.5 - wt * 0.5), Vector3(w + wt * 2.0, h, wt), mat_wall_back, true)
	_add_box(root, Vector3(-w * 0.5 - wt * 0.5, h * 0.5, 0.0), Vector3(wt, h, d), mat_wall_back, true)
	_add_box(root, Vector3(w * 0.5 + wt * 0.5, h * 0.5, 0.0), Vector3(wt, h, d), mat_wall_back, true)
	_add_box(root, Vector3(0.0, h + 0.04, -d * 0.5 - wt * 0.5), Vector3(w + wt * 1.9, 0.08, wt * 0.88), mat_cap)
	_add_box(root, Vector3(-w * 0.5 - wt * 0.5, h + 0.04, 0.0), Vector3(wt * 0.88, 0.08, d), mat_cap)
	_add_box(root, Vector3(w * 0.5 + wt * 0.5, h + 0.04, 0.0), Vector3(wt * 0.88, 0.08, d), mat_cap)

	# Low cutaway front (South, +Z) curb walls flanking doorway opening
	var side_w := (w - 2.6) * 0.5
	_add_box(root, Vector3(-w * 0.5 + side_w * 0.5, 0.28, d * 0.5 + wt * 0.5), Vector3(side_w, 0.56, wt), mat_wood_trim, true)
	_add_box(root, Vector3(w * 0.5 - side_w * 0.5, 0.28, d * 0.5 + wt * 0.5), Vector3(side_w, 0.56, wt), mat_wood_trim, true)
	_add_box(root, Vector3(0.0, 0.05, d * 0.5 + 0.05), Vector3(2.6, 0.10, 0.32), mat_wood_trim)

	# Structural Jiangnan rosewood pillars, tie-beams & wainscot paneling along North, West & East walls!
	for px: float in [-w * 0.46, 0.0, w * 0.46]:
		_add_box(root, Vector3(px, h * 0.5, -d * 0.48), Vector3(0.24, h, 0.24), mat_wood_trim)
	_add_box(root, Vector3(0.0, h - 0.18, -d * 0.48), Vector3(w, 0.24, 0.22), mat_wood_trim)
	_add_box(root, Vector3(0.0, 0.46, -d * 0.49), Vector3(w, 0.92, 0.08), mat_wood_trim)
	# Side wall timber pilasters, upper eaves-beam & lower wainscoting (breaks up bare plaster walls!)
	for sx: float in [-1.0, 1.0]:
		var wx_wall := sx * (w * 0.5 - 0.05)
		_add_box(root, Vector3(wx_wall, 0.46, 0.0), Vector3(0.09, 0.92, d), mat_wood_trim)
		_add_box(root, Vector3(wx_wall, h - 0.18, 0.0), Vector3(0.20, 0.24, d), mat_wood_trim)
		for pz: float in [-d * 0.30, 0.0, d * 0.30]:
			_add_box(root, Vector3(wx_wall, h * 0.5, pz), Vector3(0.20, h, 0.20), mat_wood_trim)

	# Decorative hanging calligraphy wall scroll / tavern menu board centered CLEANLY inside the East plaster bay between z=0 and z=+0.30*d (ZERO pillar clipping!)
	if side_scroll_tex != "" and ResourceLoader.exists(side_scroll_tex):
		var smat := _make_tex_mat(side_scroll_tex, 0.84, 0.0)
		var is_wide := side_scroll_tex.contains("menu_board")
		var sw := 1.48 if is_wide else 0.82
		var sh := 1.04 if is_wide else 1.62
		_add_box(root, Vector3(w * 0.5 - 0.08, 2.08, d * 0.155), Vector3(0.05, sh, sw), smat)

	# Carved Chinese lattice windows (with real wood mullion grid texture + 3D cross-bars, ZERO flat yellow slabs!)
	if win_xs.size() > 0:
		var ray_mat := ShaderMaterial.new()
		ray_mat.shader = load("res://shaders/r34_wuxia/wuxia_godray_v2.gdshader")
		ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.88, 0.64))
		ray_mat.set_shader_parameter("intensity", 0.068)
		for wx_v in win_xs:
			var wx := float(wx_v)
			_add_box(root, Vector3(wx, 2.25, -d * 0.5 + 0.02), Vector3(2.04, 1.48, 0.07), mat_wood_trim)
			_add_box(root, Vector3(wx, 2.25, -d * 0.5 + 0.045), Vector3(1.84, 1.30, 0.03), mat_lattice)
			# Crisp 3D dark-rosewood mullion crossbars in front of mulberry paper
			for mx: float in [-0.46, 0.0, 0.46]:
				_add_box(root, Vector3(wx + mx, 2.25, -d * 0.5 + 0.068), Vector3(0.045, 1.32, 0.03), mat_wood_trim)
			for my: float in [-0.32, 0.0, 0.32]:
				_add_box(root, Vector3(wx, 2.25 + my, -d * 0.5 + 0.068), Vector3(1.86, 0.045, 0.03), mat_wood_trim)
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.58; cm.bottom_radius = 1.35; cm.height = 4.0
			cm.cap_top = false; cm.cap_bottom = false
			beam.mesh = cm
			beam.material_override = ray_mat
			beam.position = Vector3(wx + 0.30, 1.42, -d * 0.5 + 1.40)
			beam.rotation_degrees = Vector3(36.0, 0.0, -14.0)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(beam)


func _spawn_int_unit(parent: Node3D, unit_script: GDScript, font_body: Font, cfg: Dictionary) -> Node:
	var u = unit_script.new()
	u.setup_from_dict(cfg, false, font_body, true)
	parent.add_child(u)
	_all_interior_units.append(u)
	return u


func build_all_interiors(parent: Node3D, unit_script: GDScript, font_body: Font) -> void:
	var mat_timber := _make_pbr_mat("interior_timber_floor", 2.4, Color(0.92, 0.88, 0.84), 0.52)
	var mat_stone := _make_pbr_mat("interior_stone_tile", 2.2, Color(0.88, 0.92, 0.94), 0.48)
	var mat_cellar := _make_pbr_mat("interior_cellar_stone", 2.0, Color(0.76, 0.78, 0.80), 0.64)
	var mat_stucco := _make_pbr_mat("jiangnan_stucco_wall", 2.6, Color(0.90, 0.86, 0.80), 0.84)
	var mat_wood_wall := _make_pbr_mat("interior_wood_wall", 2.0, Color(0.88, 0.84, 0.80), 0.62)
	var mat_cap := _make_solid_mat(Color(0.055, 0.052, 0.050), 0.95)
	var mat_lattice := _make_tex_mat("res://assets/textures/props/window_lattice_wood.png", 0.78, 0.24, Color(0.96, 0.92, 0.84))
	var mat_plaque := _make_solid_mat(Color(0.16, 0.11, 0.08), 0.58)
	var mat_gold_frame := _make_solid_mat(Color(0.76, 0.60, 0.28), 0.42)

	# =========================================================================
	# 1. 醉月客栈 · 一楼大堂 (inn_1f) at X=200
	# =========================================================================
	var o1 := Vector3(200.0, 0.0, 0.0)
	var r1 := Node3D.new(); r1.name = "Interior_Inn1F"; r1.position = o1; parent.add_child(r1)
	_build_cutaway_room_shell(r1, 14.0, 10.6, 3.8, mat_timber, mat_stucco, mat_wood_wall, mat_cap, mat_lattice, [-3.6, 3.6], "res://assets/textures/props/tavern_menu_board.png")
	# Short cantilevered side wall lantern brackets (ZERO mid-room horizontal beams blocking characters!)
	_add_box(r1, Vector3(-5.1, 3.65, -1.6), Vector3(3.8, 0.16, 0.18), mat_wood_wall)
	_add_box(r1, Vector3(5.1, 3.65, -1.6), Vector3(3.8, 0.16, 0.18), mat_wood_wall)
	_add_box(r1, Vector3(-5.8, 3.65, 2.2), Vector3(2.4, 0.16, 0.18), mat_wood_wall)
	_add_box(r1, Vector3(5.8, 3.65, 2.2), Vector3(2.4, 0.16, 0.18), mat_wood_wall)

	_spawn_glb(r1, "TavernCounter", "res://assets/models/interiors/int_tavern_counter.glb", Vector3(-3.6, 0.0, -2.3), 0.0, 1.0, Vector3(3.4, 1.2, 0.9))
	_spawn_glb(r1, "KitchenHearth", "res://assets/models/interiors/int_kitchen_hearth.glb", Vector3(4.6, 0.0, -4.15), 0.0, 1.0, Vector3(2.2, 1.6, 1.1))
	_spawn_glb(r1, "Table_SW", "res://assets/models/interiors/int_banquet_table.glb", Vector3(-3.3, 0.0, 2.3), 10.0, 1.0, Vector3(1.2, 0.9, 1.2))
	_spawn_glb(r1, "Table_Mid", "res://assets/models/interiors/int_banquet_table.glb", Vector3(0.6, 0.0, 1.5), -6.0, 1.0, Vector3(1.2, 0.9, 1.2))
	_spawn_glb(r1, "Table_SE", "res://assets/models/interiors/int_banquet_table.glb", Vector3(4.3, 0.0, 2.1), 16.0, 1.0, Vector3(1.2, 0.9, 1.2))
	_spawn_glb(r1, "InkScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(-5.60, 0.0, -0.35), 40.0, 0.90, Vector3(2.2, 2.0, 0.4))
	for si in range(7):
		_add_box(r1, Vector3(1.2, 0.14 + si * 0.24, -1.6 - si * 0.44), Vector3(1.85, 0.24, 0.48), mat_wood_wall, true)
	_add_lantern(r1, Vector3(-3.4, 3.05, -1.6), 1.60, 10.0)
	_add_lantern(r1, Vector3(3.4, 3.05, -1.6), 1.55, 10.0)
	_add_lantern(r1, Vector3(-5.1, 3.05, 2.2), 1.20, 9.5)
	_add_lantern(r1, Vector3(5.1, 3.05, 2.2), 1.20, 9.5)

	# NPCs positioned cleanly clear of stools & furniture!
	_spawn_int_unit(r1, unit_script, font_body, {"id": "innkeeper_sun", "name": "孙掌柜", "sprite_8dir": "res://assets/sprites/wuxia_8dir/innkeeper_sun_sheet.png", "spawn": [-3.6, 0.05, -3.15], "facing_deg": 0.0})
	_spawn_int_unit(r1, unit_script, font_body, {"id": "waiter_xiaoer", "name": "店小二", "sprite_8dir": "res://assets/sprites/wuxia_8dir/waiter_xiaoer_sheet.png", "spawn": [4.1, 0.05, -2.5], "facing_deg": -35.0})
	_spawn_int_unit(r1, unit_script, font_body, {"id": "huasanye", "name": "花三爷", "sprite_8dir": "res://assets/sprites/wuxia_8dir/huasanye_sheet.png", "spawn": [-5.45, 0.05, 2.2], "facing_deg": 65.0})
	_spawn_int_unit(r1, unit_script, font_body, {"id": "inn_guard", "name": "盐帮护卫", "sprite_8dir": "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png", "spawn": [0.1, 0.05, -1.8], "facing_deg": 10.0})

	_interiors["inn_1f"] = {
		"id": "inn_1f",
		"title": "醉月客栈 · 一楼大堂",
		"origin": o1,
		"spawn": o1 + Vector3(0.0, 0.12, 3.9),
		"bounds_min": o1 + Vector3(-6.4, -1.0, -4.7),
		"bounds_max": o1 + Vector3(6.4, 4.0, 4.7),
		"cam_yaw": -14.0, "cam_pitch": -39.0, "cam_dist": 16.5,
		"portals": [
			{"pos": o1 + Vector3(0.0, 0.1, 4.85), "target": "exterior", "return_pos": Vector3(-8.4, 0.15, -1.2), "hint": "[E] 推门返回【青溪渡街市】"},
			{"pos": o1 + Vector3(1.2, 1.5, -4.1), "target": "inn_2f", "hint": "[E] 登上楼梯前往【醉月客栈 · 二楼东厢房】"},
		],
		"pois": [
			{"pos": o1 + Vector3(-3.6, 0.1, -1.7), "hint": "[E] 与孙掌柜搭话打听二楼动静", "dialogue_id": "innkeeper_sun_talk"},
			{"pos": o1 + Vector3(4.1, 0.1, -2.5), "hint": "[E] 查看后厨温酒炉灶（店小二）", "dialogue_id": "waiter_xiaoer_talk"},
			{"pos": o1 + Vector3(-5.45, 0.1, 2.2), "hint": "[E] 与窗角神秘客「花三爷」密谈", "dialogue_id": "huasanye_talk"},
		],
	}

	# =========================================================================
	# 2. 醉月客栈 · 二楼东厢房 (inn_2f) at X=260
	# =========================================================================
	var o2 := Vector3(260.0, 0.0, 0.0)
	var r2 := Node3D.new(); r2.name = "Interior_Inn2F"; r2.position = o2; parent.add_child(r2)
	_build_cutaway_room_shell(r2, 12.2, 9.4, 3.6, mat_timber, mat_stucco, mat_wood_wall, mat_cap, mat_lattice, [2.6])
	# Short side-wall lantern brackets only (keeps center cutaway 100% open!)
	_add_box(r2, Vector3(-4.4, 3.48, -1.2), Vector3(3.4, 0.16, 0.18), mat_wood_wall)
	_add_box(r2, Vector3(4.4, 3.48, -1.2), Vector3(3.4, 0.16, 0.18), mat_wood_wall)

	_spawn_glb(r2, "CanopyBed", "res://assets/models/interiors/int_canopy_bed.glb", Vector3(-4.1, 0.0, -3.1), 0.0, 1.0, Vector3(2.2, 1.6, 1.6))
	_spawn_glb(r2, "InkScreen2F", "res://assets/models/interiors/int_ink_screen.glb", Vector3(-1.0, 0.0, -2.6), 24.0, 0.96, Vector3(2.3, 2.0, 0.4))
	_spawn_glb(r2, "ScholarDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(2.7, 0.0, -2.4), -10.0, 1.0, Vector3(1.8, 1.0, 1.0))
	_spawn_glb(r2, "TeaTable2F", "res://assets/models/interiors/int_banquet_table.glb", Vector3(2.2, 0.0, 1.8), 8.0, 0.94, Vector3(1.2, 0.9, 1.2))
	_add_lantern(r2, Vector3(-3.0, 2.95, -1.2), 1.45, 9.0)
	_add_lantern(r2, Vector3(3.0, 2.95, -1.2), 1.65, 9.5)

	_spawn_int_unit(r2, unit_script, font_body, {"id": "qian_suanpan", "name": "钱算盘", "sprite_8dir": "res://assets/sprites/wuxia_8dir/qian_suanpan_sheet.png", "spawn": [2.75, 0.05, -1.15], "facing_deg": -15.0})
	_spawn_int_unit(r2, unit_script, font_body, {"id": "inn2f_spy", "name": "提刑司暗卫", "sprite_8dir": "res://assets/sprites/wuxia_8dir/spy_archer_sheet.png", "spawn": [4.55, 0.05, -0.35], "facing_deg": -65.0})

	_interiors["inn_2f"] = {
		"id": "inn_2f",
		"title": "醉月客栈 · 二楼东厢房",
		"origin": o2,
		"spawn": o2 + Vector3(-0.4, 0.12, 3.4),
		"bounds_min": o2 + Vector3(-5.6, -1.0, -4.1),
		"bounds_max": o2 + Vector3(5.6, 4.0, 4.1),
		"cam_yaw": -18.0, "cam_pitch": -38.0, "cam_dist": 15.2,
		"portals": [
			{"pos": o2 + Vector3(0.0, 0.1, 4.25), "target": "inn_1f", "hint": "[E] 沿木梯返回【醉月客栈 · 一楼大堂】"},
		],
		"pois": [
			{"pos": o2 + Vector3(2.75, 0.1, -1.15), "hint": "[E] 与盐帮账房「钱算盘」摊牌争夺盐引密契", "dialogue_id": "qian_suanpan_talk"},
		],
	}

	# =========================================================================
	# 3. 清风武馆 · 正堂演武厅 (wuguan_hall) at X=320
	# =========================================================================
	var o3 := Vector3(320.0, 0.0, 0.0)
	var r3 := Node3D.new(); r3.name = "Interior_Wuguan"; r3.position = o3; parent.add_child(r3)
	_build_cutaway_room_shell(r3, 14.4, 11.0, 4.1, mat_stone, mat_stucco, mat_wood_wall, mat_cap, mat_lattice, [-4.3, 4.3])
	# Short cantilevered side brackets ONLY (ZERO cross-room beams cutting across Master Zhou's face/sightline!)
	_add_box(r3, Vector3(-5.7, 3.96, -2.5), Vector3(3.0, 0.18, 0.20), mat_wood_wall)
	_add_box(r3, Vector3(5.7, 3.96, -2.5), Vector3(3.0, 0.18, 0.20), mat_wood_wall)
	_add_box(r3, Vector3(-5.7, 3.96, 1.8), Vector3(3.0, 0.18, 0.20), mat_wood_wall)
	_add_box(r3, Vector3(5.7, 3.96, 1.8), Vector3(3.0, 0.18, 0.20), mat_wood_wall)

	# Grand calligraphic plaque frame above North center wall
	_add_box(r3, Vector3(0.0, 3.25, -5.28), Vector3(3.10, 0.92, 0.12), mat_gold_frame)
	_add_box(r3, Vector3(0.0, 3.25, -5.24), Vector3(2.90, 0.74, 0.12), mat_plaque)
	var plq_lbl := Label3D.new()
	plq_lbl.text = "清 风 正 气"
	plq_lbl.font_size = 64
	plq_lbl.pixel_size = 0.0085
	plq_lbl.modulate = Color(0.95, 0.80, 0.36)
	plq_lbl.outline_size = 6
	plq_lbl.outline_modulate = Color(0.06, 0.04, 0.02)
	if font_body:
		plq_lbl.font = font_body
	plq_lbl.position = Vector3(0.0, 3.25, -5.14)
	r3.add_child(plq_lbl)

	_spawn_glb(r3, "WuguanScreen", "res://assets/models/interiors/int_ink_screen.glb", Vector3(0.0, 0.0, -4.45), 0.0, 1.05, Vector3(2.8, 2.2, 0.4))
	_spawn_glb(r3, "MasterDesk", "res://assets/models/interiors/int_scholar_desk.glb", Vector3(0.0, 0.0, -2.85), 0.0, 1.0, Vector3(1.8, 1.0, 1.0))
	_spawn_glb(r3, "WeaponRack_West", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(-5.0, 0.0, -1.6), 90.0, 1.08, Vector3(0.9, 1.8, 3.2))
	_spawn_glb(r3, "WeaponRack_East", "res://assets/models/props/wuxia_wuguan_rack.glb", Vector3(5.0, 0.0, -1.6), -90.0, 1.08, Vector3(0.9, 1.8, 3.2))
	_spawn_glb(r3, "TeaTable_WG", "res://assets/models/interiors/int_banquet_table.glb", Vector3(-4.2, 0.0, 2.6), 0.0, 0.95, Vector3(1.2, 0.9, 1.2))
	_add_lantern(r3, Vector3(-4.6, 3.45, -2.5), 1.65, 11.0)
	_add_lantern(r3, Vector3(4.6, 3.45, -2.5), 1.65, 11.0)
	_add_lantern(r3, Vector3(-4.6, 3.45, 1.8), 1.40, 10.0)
	_add_lantern(r3, Vector3(4.6, 3.45, 1.8), 1.40, 10.0)

	_spawn_int_unit(r3, unit_script, font_body, {"id": "master_zhou", "name": "周镇山", "sprite_8dir": "res://assets/sprites/wuxia_8dir/master_zhou_sheet.png", "spawn": [0.0, 0.05, -1.35], "facing_deg": 0.0})

	_interiors["wuguan_hall"] = {
		"id": "wuguan_hall",
		"title": "清风武馆 · 正堂演武厅",
		"origin": o3,
		"spawn": o3 + Vector3(0.0, 0.12, 4.1),
		"bounds_min": o3 + Vector3(-6.6, -1.0, -4.8),
		"bounds_max": o3 + Vector3(6.6, 4.2, 4.9),
		"cam_yaw": 0.0, "cam_pitch": -38.0, "cam_dist": 16.8,
		"portals": [
			{"pos": o3 + Vector3(0.0, 0.1, 5.05), "target": "exterior", "return_pos": Vector3(-1.8, 0.15, -8.4), "hint": "[E] 推门返回【青溪渡武馆阶前】"},
		],
		"pois": [
			{"pos": o3 + Vector3(0.0, 0.1, -1.35), "hint": "[E] 拜会清风武馆馆主「周镇山」", "dialogue_id": "master_zhou_talk"},
		],
	}

	# =========================================================================
	# 4. 青溪酒肆药铺 & 地下盐窖 (shop_cellar) at X=380
	# =========================================================================
	var o4 := Vector3(380.0, 0.0, 0.0)
	var r4 := Node3D.new(); r4.name = "Interior_ShopCellar"; r4.position = o4; parent.add_child(r4)
	_build_cutaway_room_shell(r4, 16.4, 9.6, 3.6, mat_timber, mat_stucco, mat_wood_wall, mat_cap, mat_lattice, [-4.4], "")
	# Short cantilevered side brackets for lanterns (ZERO cross-room sightline beams!)
	_add_box(r4, Vector3(-6.6, 3.48, 0.6), Vector3(3.2, 0.16, 0.18), mat_wood_wall)
	_add_box(r4, Vector3(6.6, 3.48, -0.4), Vector3(3.2, 0.16, 0.18), mat_cellar)
	# Dark damp cellar masonry wall lining East underground salt vault (blocks any bright plaster look!)
	_add_box(r4, Vector3(4.8, 1.76, -4.74), Vector3(6.8, 3.52, 0.12), mat_cellar)
	_add_box(r4, Vector3(8.12, 1.76, 0.0), Vector3(0.12, 3.52, 9.5), mat_cellar)
	# Stone partition wall with archway cleanly flush UNDER the 3.60m cap line!
	_add_box(r4, Vector3(1.2, 1.75, -2.8), Vector3(0.38, 3.50, 3.8), mat_cellar, true)
	_add_box(r4, Vector3(1.2, 1.75, 2.8), Vector3(0.38, 3.50, 3.8), mat_cellar, true)
	_add_box(r4, Vector3(1.2, 3.02, 0.0), Vector3(0.40, 0.96, 2.2), mat_cellar, false)
	_add_box(r4, Vector3(4.8, 0.02, 0.0), Vector3(6.8, 0.08, 9.4), mat_cellar, false)
	# West Apothecary: Twin crisp 36-drawer herb cabinets + DEDICATED Apothecary Counter (brass scale, mortar, herb packets!)
	_spawn_glb(r4, "HerbCabinet_1", "res://assets/models/interiors/int_herb_cabinet.glb", Vector3(-5.7, 0.0, -4.25), 0.0, 1.0, Vector3(2.6, 2.4, 0.7))
	_spawn_glb(r4, "HerbCabinet_2", "res://assets/models/interiors/int_herb_cabinet.glb", Vector3(-2.5, 0.0, -4.25), 0.0, 1.0, Vector3(2.6, 2.4, 0.7))
	_spawn_glb(r4, "ShopCounter", "res://assets/models/interiors/int_apothecary_counter.glb", Vector3(-4.0, 0.0, -1.45), 0.0, 1.0, Vector3(2.8, 1.1, 0.8))
	_spawn_glb(r4, "HerbRack_Int", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(-6.4, 0.0, 1.7), 80.0, 1.0, Vector3(1.6, 1.6, 0.7))
	# East Underground Salt Cellar props: Giant Huadiao wine vats, Huizhou salt sacks & iron-bound evidence chest
	_spawn_glb(r4, "CellarVat_N", "res://assets/models/interiors/int_cellar_vat.glb", Vector3(5.6, 0.06, -2.5), -20.0, 1.08, Vector3(2.0, 1.3, 1.5))
	_spawn_glb(r4, "CellarVat_S", "res://assets/models/interiors/int_cellar_vat.glb", Vector3(5.8, 0.06, 2.2), 145.0, 1.04, Vector3(2.0, 1.3, 1.5))
	_spawn_glb(r4, "CellarCrates", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(3.2, 0.06, -3.2), 15.0, 1.0, Vector3(1.4, 1.0, 1.2))
	# Lanterns moved cleanly clear of Apothecary Chen & cabinet face, plus moody warm amber cellar lantern!
	_add_lantern(r4, Vector3(-5.2, 2.95, 0.6), 1.45, 9.5, Color(1.0, 0.78, 0.50))
	_add_lantern(r4, Vector3(5.0, 2.85, -0.4), 1.50, 8.2, Color(1.0, 0.56, 0.24))

	_spawn_int_unit(r4, unit_script, font_body, {"id": "apothecary_chen", "name": "陈老掌柜", "sprite_8dir": "res://assets/sprites/wuxia_8dir/apothecary_chen_sheet.png", "spawn": [-4.0, 0.05, -2.45], "facing_deg": 0.0})

	_interiors["shop_cellar"] = {
		"id": "shop_cellar",
		"title": "青溪酒肆药铺 · 地下盐窖",
		"origin": o4,
		"spawn": o4 + Vector3(-2.6, 0.12, 3.6),
		"bounds_min": o4 + Vector3(-7.6, -1.0, -4.2),
		"bounds_max": o4 + Vector3(7.6, 4.0, 4.2),
		"cam_yaw": -10.0, "cam_pitch": -40.0, "cam_dist": 17.6,
		"portals": [
			{"pos": o4 + Vector3(-0.2, 0.1, 4.35), "target": "exterior", "return_pos": Vector3(-7.2, 0.15, 11.4), "hint": "[E] 推门返回【青溪西街酒肆】"},
		],
		"pois": [
			{"pos": o4 + Vector3(-4.0, 0.1, -0.7), "hint": "[E] 向陈老掌柜询问「醉仙草」与地下盐窖", "dialogue_id": "apothecary_chen_talk"},
			{"pos": o4 + Vector3(5.4, 0.1, -1.4), "hint": "[E] 查验地下盐窖深处的「徽州程氏铁箍密箱」", "dialogue_id": "cellar_chest_inspect"},
		],
	}


func get_interior(id: String) -> Dictionary:
	return _interiors.get(id, {})


func sync_all_npc_facings(cam: Camera3D, pitch_deg: float) -> void:
	for u in _all_interior_units:
		if is_instance_valid(u):
			u.set_camera_pitch_deg(pitch_deg)
			u.sync_camera_facing(cam)


func step_lights(delta: float) -> void:
	_t += delta
	for i in range(_all_lights.size()):
		var pl := _all_lights[i]
		if is_instance_valid(pl):
			pl.light_energy = 1.95 * (0.95 + 0.05 * sin(_t * 4.4 + float(i) * 1.9))
