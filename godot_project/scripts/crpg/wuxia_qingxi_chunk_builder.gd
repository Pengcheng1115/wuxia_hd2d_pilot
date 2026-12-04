extends RefCounted
class_name WuxiaQingxiChunkBuilder

## Builds Chunk(0,0) 「青溪渡大区」(220m x 220m) with:
## - Central Qingxi canal (X in [-7.5, +7.5]) + pebble riverbed + damp embankments + 3 walkable stone bridges
## - 4 bridgehead stone lanterns casting warm amber light onto arch stone & canal ripples
## - 4 straight 8m-wide bluestone/cobble streets with full curb borders reaching all 4 chunk borders (+/-110m)
## - 4 spacious Jiangnan public plazas + West Wharf double piers + animated Wupeng boats + lit forged-iron watergate
## - 12 large 100% seamless 360-degree cutaway buildings (Drunken Moon 2F Inn, Qingfeng Wuguan
##   with Courtyard, Apothecary + Seamless Underground Salt Cellar & Wharf Tunnel, + 9 shops/halls)
## - 36m spatial static mesh batching + MultiMesh grass, riverside reeds, wildflowers & grass-edge mossy pebbles
##   + 28 dynamic willows + 58 bamboo clumps + 12 pine rocks + 360-degree Song-style ink mountains.

const Blueprint = preload("res://scripts/crpg/wuxia_qingxi_blueprint.gd")
const BuildingKit = preload("res://scripts/crpg/wuxia_chinese_building_kit.gd")
const Batcher = preload("res://scripts/crpg/wuxia_material_batcher.gd")
const NpcLifeScript = preload("res://scripts/crpg/wuxia_npc_life.gd")

static var _GLB_SCENE_CACHE: Dictionary = {}
static var _FOLIAGE_SHADER: Shader = null
static var _FOLIAGE_MAT_CACHE: Dictionary = {}
static var _OPAQUE_MAT_CACHE: Dictionary = {}


static func _collect_glb_meshes(node: Node, acc_xf: Transform3D, out: Array) -> void:
	var cur_xf := acc_xf
	if node is Node3D:
		cur_xf = acc_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var m_dup := mi.mesh.duplicate() as Mesh
			for si in range(m_dup.get_surface_count()):
				var mat := mi.get_active_material(si)
				if mat != null:
					m_dup.surface_set_material(si, mat)
			out.append({"mesh": m_dup, "xf": cur_xf})
	for c in node.get_children():
		_collect_glb_meshes(c, cur_xf, out)


static func _spawn_glb_multimesh(
	parent: Node3D,
	tag: String,
	path: String,
	instances: Array,
	col_box: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	apply_wind: bool = false,
	wind_str: float = 0.14,
	weather_stone: bool = false,
	vis_end: float = 0.0
) -> void:
	if instances.is_empty() or not ResourceLoader.exists(path):
		return
	var ps: PackedScene = _GLB_SCENE_CACHE.get(path, null) as PackedScene
	if ps == null:
		ps = load(path) as PackedScene
		_GLB_SCENE_CACHE[path] = ps
	if ps == null:
		return
	var tmpl := ps.instantiate() as Node3D
	_tune_glb_node(tmpl, cast_shadow, apply_wind, wind_str, weather_stone)
	var mesh_entries: Array = []
	for ch in tmpl.get_children():
		_collect_glb_meshes(ch, Transform3D.IDENTITY, mesh_entries)
	if tmpl is MeshInstance3D:
		_collect_glb_meshes(tmpl, Transform3D.IDENTITY, mesh_entries)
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
			var rot_y: float = float(it.get("rot_y", 0.0))
			var scl: Vector3 = it.get("scl", Vector3.ONE) as Vector3
			var inst_xf := Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)).scaled(scl), pos) * sub_xf
			mm.set_instance_transform(i, inst_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_MM_%d" % [tag, mi_idx]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 6.0
		parent.add_child(mmi)

	if col_box.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.name = "%s_Colliders" % tag
		sb.collision_layer = 1
		sb.collision_mask = 0
		var bs := BoxShape3D.new()
		bs.size = col_box
		for it: Dictionary in instances:
			var pos: Vector3 = it["pos"] as Vector3
			var rot_y: float = float(it.get("rot_y", 0.0))
			var cs := CollisionShape3D.new()
			cs.shape = bs
			cs.position = pos + Vector3(0.0, col_box.y * 0.5, 0.0)
			cs.rotation_degrees.y = rot_y
			sb.add_child(cs)
		parent.add_child(sb)


static func _spawn_glb(
	parent: Node3D,
	tag: String,
	path: String,
	pos: Vector3,
	rot_y: float = 0.0,
	scl: Vector3 = Vector3.ONE,
	col_box: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true,
	apply_wind: bool = false,
	wind_str: float = 0.16,
	weather_stone: bool = false
) -> Node3D:
	var holder := Node3D.new()
	holder.name = tag
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)

	if ResourceLoader.exists(path):
		var ps: PackedScene = _GLB_SCENE_CACHE.get(path, null) as PackedScene
		if ps == null:
			ps = load(path) as PackedScene
			_GLB_SCENE_CACHE[path] = ps
		if ps != null:
			var inst := ps.instantiate() as Node3D
			inst.scale = scl
			_tune_glb_node(inst, cast_shadow, apply_wind, wind_str, weather_stone)
			holder.add_child(inst)

	if col_box.length_squared() > 0.01:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_box
		cs.shape = bs
		cs.position = Vector3(0.0, col_box.y * 0.5, 0.0)
		sb.add_child(cs)
		holder.add_child(sb)
	return holder


static func _tune_glb_node(node: Node, cast_shadow: bool, apply_wind: bool, wind_str: float, weather_stone: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not apply_wind:
			mi.layers = 1 # Ensure stone bridges & solid props always receive Layer-1 ContactShadowDecals!
		var m := mi.mesh
		if m != null:
			for si in range(m.get_surface_count()):
				var sm := mi.get_active_material(si)
				if sm is StandardMaterial3D:
					var std_src := sm as StandardMaterial3D
					var orig_is_alpha: bool = std_src.albedo_texture != null and (std_src.resource_name.contains("Card") or std_src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
					if apply_wind and orig_is_alpha:
						var species := "Pine"
						if std_src.resource_name.contains("Willow"):
							species = "Willow"
						elif std_src.resource_name.contains("Bamboo"):
							species = "Bamboo"
						var fkey := "%s|%d|%d" % [species, std_src.albedo_texture.get_instance_id(), int(round(wind_str * 100.0))]
						var wsh: ShaderMaterial = _FOLIAGE_MAT_CACHE.get(fkey, null) as ShaderMaterial
						if wsh == null:
							if _FOLIAGE_SHADER == null:
								_FOLIAGE_SHADER = load("res://shaders/wuxia_foliage_wind.gdshader") as Shader
							wsh = ShaderMaterial.new()
							wsh.shader = _FOLIAGE_SHADER
							wsh.set_shader_parameter("albedo_tex", std_src.albedo_texture)
							wsh.set_shader_parameter("alpha_scissor", 0.36)
							wsh.set_shader_parameter("wind_strength", wind_str)
							wsh.set_shader_parameter("wind_speed", 1.50)
							if species == "Willow":
								wsh.set_shader_parameter("tint_color", Color(0.58, 0.72, 0.52))
								wsh.set_shader_parameter("saturation_boost", 0.90)
								wsh.set_shader_parameter("value_scale", 0.68)
								wsh.set_shader_parameter("backlight_strength", 0.24)
							elif species == "Bamboo":
								wsh.set_shader_parameter("tint_color", Color(0.62, 0.78, 0.54))
								wsh.set_shader_parameter("saturation_boost", 0.94)
								wsh.set_shader_parameter("value_scale", 0.74)
								wsh.set_shader_parameter("backlight_strength", 0.24)
							else:
								wsh.set_shader_parameter("tint_color", Color(0.60, 0.75, 0.54))
								wsh.set_shader_parameter("saturation_boost", 0.94)
								wsh.set_shader_parameter("value_scale", 0.72)
								wsh.set_shader_parameter("backlight_strength", 0.22)
							_FOLIAGE_MAT_CACHE[fkey] = wsh
						mi.set_surface_override_material(si, wsh)
					else:
						var rname_low: String = std_src.resource_name.to_lower()
						var is_taihu: bool = rname_low.find("taihu") >= 0
						var is_pavilion: bool = rname_low.find("pavilion") >= 0
						var okey := "%d|%d|%d|%d" % [std_src.get_instance_id(), 1 if weather_stone else 0, 1 if is_taihu else 0, 1 if is_pavilion else 0]
						var st: StandardMaterial3D = _OPAQUE_MAT_CACHE.get(okey, null) as StandardMaterial3D
						if st == null:
							st = std_src.duplicate() as StandardMaterial3D
							st.roughness = maxf(st.roughness, 0.72)
							if is_taihu:
								# Carved weathered grey-jade Taihu scholar limestone (eliminates pitch-black low-poly blob!)
								if ResourceLoader.exists("res://assets/textures/r33_relief/river_granite.png"):
									st.albedo_texture = load("res://assets/textures/r33_relief/river_granite.png")
								if ResourceLoader.exists("res://assets/textures/r33_relief/river_granite_normal.png"):
									st.normal_enabled = true
									st.normal_texture = load("res://assets/textures/r33_relief/river_granite_normal.png")
									st.normal_scale = 1.15
								st.uv1_triplanar = true
								st.uv1_scale = Vector3(0.42, 0.42, 0.42)
								st.albedo_color = Color(0.76, 0.80, 0.77)
								st.metallic = 0.0
								st.roughness = 0.82
								st.metallic_specular = 0.30
							elif is_pavilion:
								st.albedo_color = Color(0.74, 0.72, 0.68)
								st.roughness = 0.86
								st.metallic_specular = 0.24
							elif weather_stone:
								st.albedo_color = Color(0.64, 0.67, 0.65)
								st.roughness = 0.66
								st.metallic_specular = 0.44
							else:
								st.albedo_color = Color(0.90, 0.89, 0.87)
							_OPAQUE_MAT_CACHE[okey] = st
						mi.set_surface_override_material(si, st)
	for c in node.get_children():
		_tune_glb_node(c, cast_shadow, apply_wind, wind_str, weather_stone)


static func _build_ground_and_canal(parent: Node3D, batcher: Batcher) -> void:
	var terrain := Node3D.new()
	terrain.name = "TerrainAndCanal"
	parent.add_child(terrain)

	var mat_grass := batcher.get_world_mat("jiangnan_moss_earth", 3.4, Color(0.76, 0.80, 0.71), 0.78, 0.0, 0.58, 0.18)
	# 铺装地面（主路/街巷/广场）走方案 B；其余部件仍用旧贴图
	var mat_bluestone := batcher.get_paved_ground_mat("jiangnan_bluestone", 2.0, Color(0.84, 0.87, 0.86), 1.16, 0.022, 0.30, 0.40)
	var mat_cobble := batcher.get_paved_ground_mat("jiangnan_alley_cobble", 2.1, Color(0.82, 0.85, 0.83), 1.14, 0.022, 0.32, 0.38)
	var mat_embank := batcher.get_world_mat("jiangnan_embankment_stone", 2.0, Color(0.55, 0.59, 0.57), 1.22, 0.024, 0.28, 0.42)
	var mat_curb := batcher.get_world_mat("jiangnan_plinth_curb", 1.6, Color(0.58, 0.62, 0.60), 1.16, 0.018, 0.32, 0.38)

	# Authentic submerged pebble riverbed & dark damp stone shoals (eliminates blue-painted concrete ditch look!)
	var bed_tint: Color = Color(0.54, 0.62, 0.58) if batcher.has_pbr_tex("jiangnan_riverbed_pebbles") else Color(0.11, 0.16, 0.14)
	var mat_bed := batcher.get_world_mat("jiangnan_riverbed_pebbles", 2.2, bed_tint, 1.16, 0.016, 0.36, 0.30)
	var mat_shoal := batcher.get_world_mat("jiangnan_embankment_stone", 2.0, Color(0.30, 0.36, 0.35), 1.20, 0.018, 0.26, 0.44)

	# Riverbed STRICTLY under the central canal trench (X in [-11, +11]) so Underground Salt Cellar (X[-42..-20], Y=-3.4) is 100% clear!
	batcher.add_box(terrain, Vector3(0.0, Blueprint.RIVERBED_Y - 1.0, 0.0), Vector3(22.0, 2.0, 260.0), mat_bed, Vector3.ZERO, false, 1, false, true)
	# Dark damp submerged embankment stone shoals along both canal walls
	for sx: float in [-6.85, 6.85]:
		batcher.add_box(terrain, Vector3(sx, -1.26, 0.0), Vector3(2.1, 0.42, 226.0), mat_shoal, Vector3.ZERO, false, 1, false, true)
		batcher.add_box(terrain, Vector3(sx * 0.90, -1.78, 0.0), Vector3(1.5, 0.48, 226.0), mat_shoal, Vector3.ZERO, false, 1, false, true)

	# East Bank continuous ground: X in [+7.5, +115.0], Z in [-115.0, +115.0]
	batcher.add_box(terrain, Vector3(61.25, -1.25, 0.0), Vector3(107.5, 2.50, 230.0), mat_grass, Vector3.ZERO, true, 1, false, true)

	# West Bank ground SPLIT cleanly around Apothecary Underground Cellar cutout Rect2(-44, 17, 35, 18) -> X[-44..-9], Z[+17..+35]!
	# 1. Far-West strip: X[-115..-44], Z[-115..+115]
	batcher.add_box(terrain, Vector3(-79.5, -1.25, 0.0), Vector3(71.0, 2.50, 230.0), mat_grass, Vector3.ZERO, true, 1, false, true)
	# 2. Mid-West North of cellar: X[-44..-7.5], Z[-115..+17]
	batcher.add_box(terrain, Vector3(-25.75, -1.25, -49.0), Vector3(36.5, 2.50, 132.0), mat_grass, Vector3.ZERO, true, 1, false, true)
	# 3. Mid-West South of cellar: X[-44..-7.5], Z[+35..+115]
	batcher.add_box(terrain, Vector3(-25.75, -1.25, 75.0), Vector3(36.5, 2.50, 80.0), mat_grass, Vector3.ZERO, true, 1, false, true)
	# 4. Thin West bank lip east of cellar tunnel exit: X[-9..-7.5], Z[+17..+35] (leaving gap at Z[+24..+28] for wharf stone gate!)
	batcher.add_box(terrain, Vector3(-8.25, -1.25, 20.5), Vector3(1.5, 2.50, 7.0), mat_grass, Vector3.ZERO, true, 1, false, true)
	batcher.add_box(terrain, Vector3(-8.25, -1.25, 31.5), Vector3(1.5, 2.50, 7.0), mat_grass, Vector3.ZERO, true, 1, false, true)

	# Heavy deep-set Jiangnan stone canal embankments & coping stones (leave gaps for 3 bridges + corpse steps + wharf piers + tunnel gate)
	for side_x: float in [-7.65, 7.65]:
		batcher.add_box(terrain, Vector3(side_x, -0.78, 0.0), Vector3(1.08, 1.82, 224.0), mat_embank, Vector3.ZERO, false, 1, false, true)
		var segs: Array = [[-110.0, -47.0], [-41.0, -3.5], [3.5, 9.0], [13.5, 18.0], [32.5, 41.0], [47.0, 110.0]]
		if side_x > 0.0:
			segs = [[-110.0, -47.0], [-41.0, -3.5], [3.5, 41.0], [47.0, 110.0]]
		for sg: Array in segs:
			var z0: float = float(sg[0])
			var z1: float = float(sg[1])
			batcher.add_box(terrain, Vector3(side_x, 0.14, (z0 + z1) * 0.5), Vector3(1.22, 0.26, z1 - z0), mat_curb, Vector3.ZERO, true, 1, false, true)

	# Heavy stone buttress pilasters along both canal walls every 8m for authentic Jiangnan masonry weight
	var z_pil: float = -102.0
	while z_pil <= 102.0:
		if absf(z_pil) > 5.0 and absf(z_pil + 44.0) > 5.0 and absf(z_pil - 44.0) > 5.0 and not (z_pil > 9.0 and z_pil < 34.0):
			for sx_p: float in [-7.12, 7.12]:
				batcher.add_box(terrain, Vector3(sx_p, -0.58, z_pil), Vector3(0.58, 1.80, 0.88), mat_embank, Vector3.ZERO, false, 1, false, true)
				batcher.add_box(terrain, Vector3(sx_p, 0.25, z_pil), Vector3(0.72, 0.18, 1.02), mat_curb, Vector3.ZERO, false, 1, false, true)
		z_pil += 8.0

	# Main Arterials & Plazas (skip cellar cutout X[-44..-9], Z[+17..+35] on West Main street because cellar_ceiling provides it!)
	# West Main Street (X = -22, width 8m)
	batcher.add_box(terrain, Vector3(Blueprint.WEST_MAIN_X, 0.03, -46.5), Vector3(8.0, 0.08, 127.0), mat_cobble, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(Blueprint.WEST_MAIN_X, 0.03, 72.5), Vector3(8.0, 0.08, 75.0), mat_cobble, Vector3.ZERO, false, 1, false, true)
	# 2026-12-04 收口：西大街盐窖顶板段（Z 16.8..35）原由剖切顶板（cutaway 着色器，画不出方案 B 分区）代铺，
	# 与相邻方案 B 路面形成直缝。在其上加一段方案 B 路面 + 两侧压边石，单独成网格（不合批），
	# 人进入盐窖（剖切楼层 -1，顶板被切开）时由场景脚本隐藏，见 qingxi_crpg_scene._sync_cellar_road_overlay()。
	var cellar_road := Node3D.new()
	cellar_road.name = "CellarRoadOverlay"
	terrain.add_child(cellar_road)
	batcher.add_box(cellar_road, Vector3(Blueprint.WEST_MAIN_X, 0.03, 25.9), Vector3(8.0, 0.08, 18.2), mat_cobble, Vector3.ZERO, false, 1, false, false)
	for cx_c: float in [-26.2, -17.8]:
		batcher.add_box(cellar_road, Vector3(cx_c, 0.07, 26.1), Vector3(0.34, 0.14, 18.6), mat_curb, Vector3.ZERO, false, 1, false, false)
	# East Main Street (X = +22, width 8m)
	batcher.add_box(terrain, Vector3(Blueprint.EAST_MAIN_X, 0.03, 0.0), Vector3(8.0, 0.08, 220.0), mat_cobble, Vector3.ZERO, false, 1, false, true)
	# Center East-West Avenue (Z = 0, width 8m)
	batcher.add_box(terrain, Vector3(-59.0, 0.035, 0.0), Vector3(102.0, 0.08, 8.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(59.0, 0.035, 0.0), Vector3(102.0, 0.08, 8.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# North & South Cross Streets (Z = -44, +44, width 6.4m)
	for cz: float in [Blueprint.NORTH_CROSS_Z, Blueprint.SOUTH_CROSS_Z]:
		batcher.add_box(terrain, Vector3(-59.0, 0.03, cz), Vector3(102.0, 0.08, 6.4), mat_cobble, Vector3.ZERO, false, 1, false, true)
		batcher.add_box(terrain, Vector3(59.0, 0.03, cz), Vector3(102.0, 0.08, 6.4), mat_cobble, Vector3.ZERO, false, 1, false, true)

	# 4 Spacious Public Plazas
	# 1. West Bridge Market Plaza (X[-26.0..-8.25], Z[-11.5..+13.5]) — 2026-12-04 外缘延到 -26 与南北街外沿齐平，消除左下三道直缝
	batcher.add_box(terrain, Vector3(-17.125, 0.045, 1.0), Vector3(17.75, 0.09, 25.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# 2. East Waterside Pavilion & Martial Plaza (X[+8.25..+26.0], Z[-13.0..+13.0]) — 同上，东侧镜像
	batcher.add_box(terrain, Vector3(17.125, 0.045, 0.0), Vector3(17.75, 0.09, 26.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# 3. Inn Forecourt Plaza (X[-53.0..-29.0], Z[-11.2..-3.2])
	batcher.add_box(terrain, Vector3(-41.0, 0.045, -7.2), Vector3(24.0, 0.09, 8.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# 4. North Market & Shrine Square (X[-33.0..-11.0], Z[-84.0..-64.0])
	batcher.add_box(terrain, Vector3(-22.0, 0.045, -74.0), Vector3(22.0, 0.09, 20.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)

	# Complete Bluestone Road & Plaza Curbs eliminating every grass-to-stone hard right-angle seam!
	# A. North-South Main Street Curbs (West & East Main Streets)
	for sx_c: float in [-26.2, -17.8, 17.8, 26.2]:
		var ns_segs: Array = [[-106.0, -84.2], [-63.8, -47.4], [-40.6, -13.4], [13.6, 16.8], [35.4, 40.6], [47.4, 106.0]]
		if sx_c > 0.0:
			ns_segs = [[-106.0, -47.4], [-40.6, -13.4], [13.4, 40.6], [47.4, 106.0]]
		for seg_z: Array in ns_segs:
			var za: float = float(seg_z[0])
			var zb: float = float(seg_z[1])
			if zb > za + 0.8:
				batcher.add_box(terrain, Vector3(sx_c, 0.07, (za + zb) * 0.5), Vector3(0.34, 0.14, zb - za), mat_curb, Vector3.ZERO, false, 1, false, true)

	# B. Center East-West Avenue Curbs (Z = +/-4.15, clear of Inn Forecourt Plaza X[-53..-29] on north side!)
	for seg_x: Array in [[-106.0, -53.2], [-28.8, -26.3], [26.3, 106.0]]:
		var xa: float = float(seg_x[0]); var xb: float = float(seg_x[1])
		if xb > xa + 0.6:
			batcher.add_box(terrain, Vector3((xa + xb) * 0.5, 0.07, -4.15), Vector3(xb - xa, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
	for seg_x_s: Array in [[-106.0, -26.3], [26.3, 106.0]]:
		var xa: float = float(seg_x_s[0]); var xb: float = float(seg_x_s[1])
		batcher.add_box(terrain, Vector3((xa + xb) * 0.5, 0.07, 4.15), Vector3(xb - xa, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)

	# C. North & South Cross Street Curbs (Z = -44 +/- 3.35, +44 +/- 3.35)
	for cz_c: float in [Blueprint.NORTH_CROSS_Z, Blueprint.SOUTH_CROSS_Z]:
		for dz_c: float in [-3.35, 3.35]:
			for seg_cx: Array in [[-106.0, -26.3], [-17.7, -8.3], [8.3, 17.7], [26.3, 106.0]]:
				var xa: float = float(seg_cx[0]); var xb: float = float(seg_cx[1])
				batcher.add_box(terrain, Vector3((xa + xb) * 0.5, 0.07, cz_c + dz_c), Vector3(xb - xa, 0.14, 0.32), mat_curb, Vector3.ZERO, false, 1, false, true)

	# D. 4 Public Plazas Perimeter Stone Curbs
	# 1. West Bridge Market Plaza (N & S edges)
	batcher.add_box(terrain, Vector3(-13.0, 0.075, -11.65), Vector3(9.6, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(-14.2, 0.075, 13.65), Vector3(7.2, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
	# 1b. 2026-12-04 收口：西桥头广场外缘（贴草地，x=-26.2）补压边石，避开中轴大道 |z|<=4.3 的通行口
	for wz_seg: Array in [[-11.6, -4.3], [4.3, 13.6]]:
		batcher.add_box(terrain, Vector3(-26.2, 0.075, (float(wz_seg[0]) + float(wz_seg[1])) * 0.5), Vector3(0.34, 0.14, float(wz_seg[1]) - float(wz_seg[0])), mat_curb, Vector3.ZERO, false, 1, false, true)
	# 2. East Waterside Pavilion Plaza (N & S edges)
	batcher.add_box(terrain, Vector3(13.0, 0.075, -13.15), Vector3(9.6, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(13.0, 0.075, 13.15), Vector3(9.6, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
	# 2b. 2026-12-04 收口：东桥头广场外缘（x=+26.2）同样补压边石
	for ez_seg: Array in [[-13.1, -4.3], [4.3, 13.1]]:
		batcher.add_box(terrain, Vector3(26.2, 0.075, (float(ez_seg[0]) + float(ez_seg[1])) * 0.5), Vector3(0.34, 0.14, float(ez_seg[1]) - float(ez_seg[0])), mat_curb, Vector3.ZERO, false, 1, false, true)
	# 3. Inn Forecourt Plaza (W & E outer edges framing grass)
	batcher.add_box(terrain, Vector3(-53.15, 0.075, -7.7), Vector3(0.34, 0.14, 7.2), mat_curb, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(-28.85, 0.075, -7.7), Vector3(0.34, 0.14, 7.2), mat_curb, Vector3.ZERO, false, 1, false, true)
	# 4. North Market & Shrine Square (W, E, and N/S wings outside West Main Street)
	batcher.add_box(terrain, Vector3(-33.15, 0.075, -74.0), Vector3(0.34, 0.14, 20.4), mat_curb, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(-10.85, 0.075, -74.0), Vector3(0.34, 0.14, 20.4), mat_curb, Vector3.ZERO, false, 1, false, true)
	for nz_sq: float in [-84.15, -63.85]:
		batcher.add_box(terrain, Vector3(-29.7, 0.075, nz_sq), Vector3(7.0, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)
		batcher.add_box(terrain, Vector3(-14.3, 0.075, nz_sq), Vector3(7.0, 0.14, 0.34), mat_curb, Vector3.ZERO, false, 1, false, true)

	# Water-landing steps at West Plaza South (corpse investigation site at X=-8.2, Z=+11.0)
	for si in range(3):
		batcher.add_box(terrain, Vector3(-7.4 + float(si) * 0.36, -0.14 - float(si) * 0.18, 11.2), Vector3(0.45, 0.18, 3.4), mat_curb, Vector3.ZERO, false, 1, false, true)

	# Emerald Animated Water Plane (single mesh, zero shadow casting)
	var water_mi := MeshInstance3D.new()
	water_mi.name = "QingxiEmeraldCanal"
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(18.0, 260.0)
	water_mi.mesh = wpm
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/wuxia_water_emerald.gdshader")
	wmat.set_shader_parameter("refl_soften", 1.0 if WuxiaChineseBuildingKit.ART_POLISH else 0.0)
	water_mi.material_override = wmat
	water_mi.position = Vector3(0.0, Blueprint.WATER_Y, 0.0)
	water_mi.layers = 4 # Layer 3 only -> strictly immune to Layer-1 ContactShadowDecal & tactical decals!
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(water_mi)


static func _build_bridges(parent: Node3D, batcher: Batcher, lantern_lights_out: Array) -> void:
	var broot := Node3D.new()
	broot.name = "QingxiBridges"
	parent.add_child(broot)

	var mat_stone := batcher.get_world_mat("jiangnan_bluestone", 1.8, Color(0.76, 0.79, 0.77), 1.18, 0.018, 0.30, 0.40)
	var mat_rail := batcher.get_world_mat("jiangnan_plinth_curb", 1.5, Color(0.66, 0.70, 0.68), 1.16, 0.015, 0.32, 0.38)
	var mat_cap := batcher.get_world_mat("jiangnan_slate_tile", 1.2, Color(0.48, 0.52, 0.56), 1.15, 0.0, 0.36, 0.36)
	var mat_lantern_glow := batcher.get_solid_mat(Color(0.94, 0.62, 0.26), 0.46, Color(0.95, 0.52, 0.16), 0.95)
	var mat_iron := batcher.get_iron_mat()

	for b: Dictionary in Blueprint.get_bridges():
		var bz: float = float(b["z"])
		var x0: float = float(b["x_start"])
		var x1: float = float(b["x_end"])
		var bw: float = float(b["width"])
		var ah: float = float(b["arch_h"])
		var use_glb: bool = bool(b.get("use_glb", false))

		if use_glb:
			_spawn_glb(broot, "ArchBridge_Center", "res://assets/models/wuxia_bridge.glb",
				Vector3(0.0, -0.92, bz), 90.0, Vector3(1.52, 1.02, 2.06), Vector3.ZERO, true, false, 0.0, true)
			# Carved bluestone bridgehead approach aprons, bolster stones (抱鼓石) & 4 Warm Stone Lanterns!
			# Anchored flanking bridge balustrade ends (x=+/-9.15, z=+/-2.85) so combat units near west plaza NEVER clip lantern pedestals!
			for bx_end: float in [-9.15, 9.15]:
				batcher.add_box(broot, Vector3(bx_end, 0.06, bz), Vector3(2.2, 0.14, bw + 1.8), mat_stone, Vector3.ZERO, false, 1, false, true)
				for bs_z: float in [-bw * 0.5 - 0.55, bw * 0.5 + 0.55]:
					var lpos := Vector3(bx_end, 0.0, bz + bs_z)
					# Carved bolster pedestal + solid full-height stone lantern collider (carves crisp stealth-cone shadow wedge!)
					batcher.add_box(broot, lpos + Vector3(0.0, 0.52, 0.0), Vector3(0.72, 0.92, 0.64), mat_rail, Vector3.ZERO, false, 1, true, true)
					var lcol_body := StaticBody3D.new()
					lcol_body.name = "BridgeStoneLanternCol"
					lcol_body.collision_layer = 1
					lcol_body.collision_mask = 0
					var lcs := CollisionShape3D.new()
					var lcb := BoxShape3D.new()
					lcb.size = Vector3(0.84, 2.20, 0.78)
					lcs.shape = lcb
					lcs.position = lpos + Vector3(0.0, 1.10, 0.0)
					lcol_body.add_child(lcs)
					broot.add_child(lcol_body)
					# Sculpted Jiangnan bridgehead stone lantern (石灯笼) atop each bolster
					batcher.add_box(broot, lpos + Vector3(0.0, 1.06, 0.0), Vector3(0.48, 0.14, 0.48), mat_rail, Vector3.ZERO, false, 1, true, true)
					batcher.add_box(broot, lpos + Vector3(0.0, 1.38, 0.0), Vector3(0.32, 0.52, 0.32), mat_rail, Vector3.ZERO, false, 1, true, true)
					batcher.add_box(broot, lpos + Vector3(0.0, 1.78, 0.0), Vector3(0.32, 0.30, 0.32), mat_lantern_glow, Vector3.ZERO, false, 1, false, true)
					for crx: float in [-0.15, 0.15]:
						for crz: float in [-0.15, 0.15]:
							batcher.add_box(broot, lpos + Vector3(crx, 1.78, crz), Vector3(0.045, 0.34, 0.045), mat_iron, Vector3.ZERO, false, 1, false, true)
					batcher.add_box(broot, lpos + Vector3(0.0, 1.99, 0.0), Vector3(0.62, 0.11, 0.62), mat_cap, Vector3.ZERO, false, 1, true, true)
					batcher.add_box(broot, lpos + Vector3(0.0, 2.11, 0.0), Vector3(0.36, 0.12, 0.36), mat_cap, Vector3.ZERO, false, 1, false, true)
					batcher.add_box(broot, lpos + Vector3(0.0, 2.23, 0.0), Vector3(0.14, 0.14, 0.14), mat_rail, Vector3.ZERO, false, 1, false, true)
					# Warm amber OmniLight3D illuminates arch relief & reflects off Qingxi canal ripples in night combat!
					var bl := OmniLight3D.new()
					bl.name = "BridgeStoneLanternLight"
					bl.light_color = Color(1.0, 0.66, 0.30)
					bl.light_energy = 0.72
					bl.omni_range = 8.4
					bl.omni_attenuation = 1.38
					bl.distance_fade_enabled = true
					bl.distance_fade_begin = 32.0
					bl.distance_fade_length = 10.0
					bl.shadow_enabled = false
					bl.position = lpos + Vector3(0.0, 1.84, 0.0)
					broot.add_child(bl)
					lantern_lights_out.append(bl)

		# Smooth 11-segment arched walkable deck + stone balustrades (Layer 1)
		var segs: int = 11
		var col_body := StaticBody3D.new()
		col_body.name = "BridgeDeck_%s" % str(b["id"])
		col_body.collision_layer = 1
		col_body.collision_mask = 0
		broot.add_child(col_body)

		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var xa: float = lerpf(x0, x1, t0)
			var xb: float = lerpf(x0, x1, t1)
			var ya: float = 0.06 + sin(t0 * PI) * ah
			var yb: float = 0.06 + sin(t1 * PI) * ah
			var dx: float = xb - xa
			var dy: float = yb - ya
			var seg_len: float = sqrt(dx * dx + dy * dy) + 0.16
			var mid_x: float = (xa + xb) * 0.5
			var mid_y: float = (ya + yb) * 0.5
			var rot_z_rad: float = atan2(dy, dx)
			var rot_z_deg: float = rad_to_deg(rot_z_rad)

			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(seg_len, 0.30, bw)
			cs.shape = bs
			cs.position = Vector3(mid_x, mid_y - 0.15, bz)
			cs.rotation.z = rot_z_rad
			col_body.add_child(cs)

			if not use_glb:
				batcher.add_box(broot, Vector3(mid_x, mid_y - 0.18, bz), Vector3(seg_len, 0.36, bw), mat_stone, Vector3(0.0, 0.0, rot_z_deg), false, 1, true, true)
				for side_z: float in [-bw * 0.5 + 0.18, bw * 0.5 - 0.18]:
					batcher.add_box(broot, Vector3(mid_x, mid_y + 0.42, bz + side_z), Vector3(seg_len, 0.78, 0.24), mat_rail, Vector3(0.0, 0.0, rot_z_deg), true, 1, false, true)
		if not use_glb:
			# Bridge stone piers anchored into canal bed
			for px: float in [-4.5, 4.5]:
				batcher.add_box(broot, Vector3(px, -1.0, bz), Vector3(1.1, 2.5, bw + 0.4), mat_rail, Vector3.ZERO, false, 1, false, true)


static func _build_chunk_edge_gateways(parent: Node3D, batcher: Batcher, font_body: Font) -> void:
	# Mark all 4 seamless Chunk expansion edges with sculpted Jiangnan stone lantern mileposts (MultiMesh -> 0 extra MeshInstance3Ds!)
	var mat_post := batcher.get_world_mat("jiangnan_embankment_stone", 1.6, Color(0.68, 0.71, 0.69), 1.16, 0.015, 0.34, 0.36)
	var mat_base := batcher.get_world_mat("jiangnan_plinth_curb", 1.4, Color(0.60, 0.64, 0.62), 1.14, 0.014, 0.34, 0.36)
	var mat_cap := batcher.get_world_mat("jiangnan_slate_tile", 1.6, Color(0.36, 0.42, 0.46), 1.14, 0.012, 0.36, 0.36)
	var mat_lan := batcher.get_solid_mat(Color(0.94, 0.48, 0.20), 0.38, Color(0.98, 0.56, 0.22), 1.15)
	var gateways: Array = [
		{"pos": Vector3(-22.0, 0.0, -104.0), "rot": 0.0, "txt": "北往 · 水车与上游水道"},
		{"pos": Vector3(-22.0, 0.0, 104.0), "rot": 180.0, "txt": "南往 · 沧州官道大渡口"},
		{"pos": Vector3(-104.0, 0.0, 0.0), "rot": 90.0, "txt": "西往 · 翠微竹林古道"},
		{"pos": Vector3(104.0, 0.0, 0.0), "rot": -90.0, "txt": "东往 · 烟雨画舫渡"},
	]
	var pier_xfs: Array[Transform3D] = []
	var gw_root := Node3D.new()
	gw_root.name = "ChunkEdgeGateways"
	parent.add_child(gw_root)
	var col_sb := StaticBody3D.new()
	col_sb.name = "GatewayPierColliders"
	col_sb.collision_layer = 1
	col_sb.collision_mask = 0
	gw_root.add_child(col_sb)
	var gw_xfs: Array[Transform3D] = []
	for gw: Dictionary in gateways:
		var gp: Vector3 = gw["pos"] as Vector3
		var ry: float = float(gw["rot"])
		var gw_xf := Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), gp)
		gw_xfs.append(gw_xf)
		for sx: float in [-4.7, 4.7]:
			var pxf: Transform3D = gw_xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 0.0))
			pier_xfs.append(pxf)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.06, 2.60, 1.06)
			cs.shape = bs
			cs.transform = pxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.30, 0.0))
			col_sb.add_child(cs)
		# Mount crisp double-sided milestone calligraphy on a carved Jiangnan roadside stone stele beside the left pier (ZERO "parking-lot height-limit bar" across the avenue!)
		for face_sgn: float in [-1.0, 1.0]:
			var lbl := Label3D.new()
			lbl.text = str(gw["txt"])
			lbl.font_size = 30
			lbl.pixel_size = 0.0080
			lbl.modulate = Color(0.97, 0.89, 0.64)
			lbl.outline_size = 6
			lbl.outline_modulate = Color(0.05, 0.05, 0.06)
			if font_body != null:
				lbl.font = font_body
			var lbl_local := Transform3D(Basis(Vector3.UP, 0.0 if face_sgn > 0.0 else PI), Vector3(-6.15, 2.05, face_sgn * 0.24))
			lbl.transform = gw_xf * lbl_local
			lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			gw_root.add_child(lbl)

	# Authentic Jiangnan Sculpted Roadside Stone Stele (古道石碑: stepped stone plinth + inscribed dark slate tablet + pitched hipped stone cap, zero overhead crossbar!)
	var mat_stele_face := batcher.get_world_mat("jiangnan_embankment_stone", 1.4, Color(0.24, 0.27, 0.30), 1.12, 0.014, 0.34, 0.36)
	var gw_stele_specs: Array = [
		["EdgeSteleBase_MM", Vector3(2.85, 0.48, 0.86), Vector3(-6.15, 0.24, 0.0), mat_base],
		["EdgeStelePlinth_MM", Vector3(2.55, 0.24, 0.66), Vector3(-6.15, 0.58, 0.0), mat_post],
		["EdgeSteleTablet_MM", Vector3(2.38, 2.15, 0.38), Vector3(-6.15, 1.76, 0.0), mat_stele_face],
		["EdgeSteleCapLow_MM", Vector3(2.86, 0.20, 0.78), Vector3(-6.15, 2.92, 0.0), mat_cap],
		["EdgeSteleCapTop_MM", Vector3(2.10, 0.22, 0.48), Vector3(-6.15, 3.10, 0.0), mat_cap],
	]
	for gws: Array in gw_stele_specs:
		var gbm := BoxMesh.new()
		gbm.size = gws[1] as Vector3
		var gmm := MultiMesh.new()
		gmm.transform_format = MultiMesh.TRANSFORM_3D
		gmm.mesh = gbm
		gmm.instance_count = gw_xfs.size()
		var goff: Vector3 = gws[2] as Vector3
		for gi in range(gw_xfs.size()):
			gmm.set_instance_transform(gi, gw_xfs[gi] * Transform3D(Basis.IDENTITY, goff))
		var gmmi := MultiMeshInstance3D.new()
		gmmi.name = str(gws[0])
		gmmi.multimesh = gmm
		gmmi.material_override = gws[3] as Material
		gmmi.layers = 1
		gmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gw_root.add_child(gmmi)

	# Instanced 5-tier Jiangnan sculpted stone lantern piers (ZERO MeshInstance3D overhead!)
	var tier_specs: Array = [
		["EdgePierBase_MM", Vector3(1.06, 0.40, 1.06), 0.20, mat_base, true],
		["EdgePierShaft_MM", Vector3(0.62, 1.76, 0.62), 1.28, mat_post, true],
		["EdgePierLantern_MM", Vector3(0.46, 0.44, 0.46), 2.38, mat_lan, false],
		["EdgePierCapLow_MM", Vector3(1.18, 0.22, 1.18), 2.74, mat_cap, true],
		["EdgePierCapTop_MM", Vector3(0.68, 0.20, 0.68), 2.94, mat_cap, false],
	]
	for ts: Array in tier_specs:
		var bm := BoxMesh.new()
		bm.size = ts[1] as Vector3
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = pier_xfs.size()
		var y_off := Vector3(0.0, float(ts[2]), 0.0)
		for pi in range(pier_xfs.size()):
			mm.set_instance_transform(pi, pier_xfs[pi] * Transform3D(Basis.IDENTITY, y_off))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = str(ts[0])
		mmi.multimesh = mm
		mmi.material_override = ts[3] as Material
		mmi.layers = 1
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(ts[4]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gw_root.add_child(mmi)


static func _build_wharf_street_props_and_foliage(
	parent: Node3D,
	batcher: Batcher,
	boats_out: Array,
	lantern_lights_out: Array,
	alt_labels_out: Array,
	inn_south_hangings_out: Array = [],
	cellar_surface_nodes_out: Array = [],
	connected_edges: Array = []
) -> void:
	var props := Node3D.new()
	props.name = "TownPropsAndFoliage"
	parent.add_child(props)

	# Iconic South Entrance Paifang spanning West Main Street
	_spawn_glb(props, "Paifang_SouthGate", "res://assets/models/wuxia_paifang.glb", Vector3(-22.0, 0.06, 72.0), 0.0, Vector3(1.18, 1.15, 1.12), Vector3.ZERO, true)
	for px: float in [-26.0, -18.0]:
		var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.6, 5.2, 1.8)
		cs.shape = bs; sb.position = Vector3(px, 2.6, 72.0); sb.add_child(cs); props.add_child(sb)

	# East Plaza Hexagonal Jiangnan Pavilion (landmark!) + carved weathered bluestone floor inlay (replaces pale plastic plinth deck!)
	_spawn_glb(props, "Pavilion_EastPlaza", "res://assets/models/wuxia_pavilion.glb", Vector3(15.5, 0.12, -6.5), -30.0, Vector3(1.08, 1.08, 1.08), Vector3(4.8, 5.0, 4.8), true)
	var pav_floor := MeshInstance3D.new()
	pav_floor.name = "PavilionBluestoneDeck"
	var pav_cm := CylinderMesh.new()
	pav_cm.top_radius = 2.22
	pav_cm.bottom_radius = 2.24
	pav_cm.height = 0.05
	pav_cm.radial_segments = 6
	pav_cm.rings = 1
	pav_floor.mesh = pav_cm
	pav_floor.material_override = batcher.get_world_mat("jiangnan_bluestone", 1.4, Color(0.64, 0.68, 0.66), 1.18, 0.016, 0.34, 0.36)
	pav_floor.position = Vector3(15.5, 0.59, -6.5)
	pav_floor.rotation_degrees = Vector3(0.0, -30.0, 0.0)
	pav_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(pav_floor)
	# West Wharf Double Timber Piers (flush with stone bank at Y=0.06!) + Two Gently Bobbing Wupeng Boats!
	for pier_z: float in [20.5, 30.2]:
		_spawn_glb(props, "WharfPier", "res://assets/models/props/wuxia_wharf_pier.glb", Vector3(-6.2, -0.44, pier_z), 180.0, Vector3(1.08, 0.96, 1.12), Vector3.ZERO, false)
		var pcol := StaticBody3D.new(); pcol.collision_layer = 1; pcol.collision_mask = 0
		var pcs := CollisionShape3D.new(); var pbs := BoxShape3D.new(); pbs.size = Vector3(4.2, 0.26, 4.6)
		pcs.shape = pbs; pcs.position = Vector3(-6.2, -0.06, pier_z); pcol.add_child(pcs); props.add_child(pcol)

	var b1 := _spawn_glb(props, "WupengBoat_1", "res://assets/models/wuxia_dock_boat.glb", Vector3(-2.6, -0.46, 20.5), 184.0, Vector3(0.84, 0.84, 0.84), Vector3.ZERO, false)
	var b2 := _spawn_glb(props, "WupengBoat_2", "res://assets/models/wuxia_dock_boat.glb", Vector3(-2.4, -0.46, 30.4), 174.0, Vector3(0.82, 0.82, 0.82), Vector3.ZERO, false)
	var b3 := _spawn_glb(props, "WupengBoat_North", "res://assets/models/wuxia_dock_boat.glb", Vector3(2.2, -0.46, -24.0), 8.0, Vector3(0.80, 0.80, 0.80), Vector3.ZERO, false)
	boats_out.append({"node": b1, "base_y": -0.46, "phase": 0.0})
	boats_out.append({"node": b2, "base_y": -0.46, "phase": 1.8})
	boats_out.append({"node": b3, "base_y": -0.46, "phase": 3.5})

	# Carved Stone Watergate Archway + Full-Height Forged-Iron Portcullis Bars + Warm Amber-Lit Recessed Vault Interior at (-9.4, 0.0, 26.0)
	var mat_arch := batcher.get_world_mat("jiangnan_embankment_stone", 1.8, Color(0.62, 0.66, 0.64), 1.22, 0.020, 0.30, 0.40)
	var mat_iron_bar := batcher.get_iron_mat(Color(1.38, 1.46, 1.56), 1.0, 0.72, 0.28)
	var mat_vault_stone := batcher.get_world_mat("interior_cellar_stone", 1.8, Color(0.68, 0.64, 0.58), 1.16, 0.0, 0.34, 0.34)
	var mat_wet_waterway := batcher.get_world_mat("jiangnan_bluestone", 1.6, Color(0.42, 0.48, 0.46), 1.18, 0.014, 0.22, 0.46)
	var mat_landing := batcher.get_world_mat("jiangnan_bluestone", 1.8, Color(0.76, 0.79, 0.77), 1.16, 0.018, 0.30, 0.40)
	var mat_sconce_glow := batcher.get_solid_mat(Color(1.0, 0.84, 0.48), 0.28, Color(1.0, 0.68, 0.28), 3.6)
	# Solid stone landing apron outside watergate + lit wet-stone tunnel floor & stepped inner arch masonry recess (NO pitch-black void!)
	batcher.add_box(props, Vector3(-8.4, -0.10, 26.0), Vector3(2.4, 0.24, 5.6), mat_landing, Vector3.ZERO, true, 1, false, true)
	batcher.add_box(props, Vector3(-9.95, -0.10, 26.0), Vector3(2.9, 0.24, 3.70), mat_wet_waterway, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-9.4, 1.25, 23.8), Vector3(1.55, 2.5, 0.90), mat_arch, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(props, Vector3(-9.4, 1.25, 28.2), Vector3(1.55, 2.5, 0.90), mat_arch, Vector3.ZERO, true, 1, true, true)
	# Stepped stone arch voussoirs, keystone & illuminated recessed stone vault lining (visual backdrop behind portcullis!)
	batcher.add_box(props, Vector3(-9.4, 2.62, 24.45), Vector3(1.60, 0.68, 1.20), mat_arch, Vector3(-32.0, 0.0, 0.0), false, 1, true, true)
	batcher.add_box(props, Vector3(-9.4, 2.62, 27.55), Vector3(1.60, 0.68, 1.20), mat_arch, Vector3(32.0, 0.0, 0.0), false, 1, true, true)
	batcher.add_box(props, Vector3(-9.4, 3.02, 26.0), Vector3(1.68, 0.66, 2.95), mat_arch, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(props, Vector3(-9.4, 3.42, 26.0), Vector3(1.90, 0.24, 5.50), mat_landing, Vector3.ZERO, false, 1, false, true)
	# Lit recessed inner vault jambs & arched tunnel back-lintel catching warm orange sconce glow right behind the bars
	batcher.add_box(props, Vector3(-10.15, 1.38, 24.22), Vector3(1.30, 2.60, 0.24), mat_vault_stone, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-10.15, 1.38, 27.78), Vector3(1.30, 2.60, 0.24), mat_vault_stone, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-10.45, 2.52, 26.0), Vector3(0.55, 0.95, 3.60), mat_vault_stone, Vector3.ZERO, false, 1, false, true)
	# Full-height forged-iron portcullis bars (Y=0.22..2.66) + 3 heavy crossbeams on canal-facing East arch face (X=-8.70)
	for bz_i: float in [24.55, 25.13, 25.71, 26.29, 26.87, 27.45]:
		batcher.add_box(props, Vector3(-8.70, 1.44, bz_i), Vector3(0.14, 2.44, 0.14), mat_iron_bar, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(props, Vector3(-8.70, 0.66, 26.0), Vector3(0.18, 0.16, 3.62), mat_iron_bar, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(props, Vector3(-8.70, 1.52, 26.0), Vector3(0.18, 0.16, 3.62), mat_iron_bar, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(props, Vector3(-8.70, 2.34, 26.0), Vector3(0.18, 0.16, 3.62), mat_iron_bar, Vector3.ZERO, false, 1, false, true)
	# Dual glowing amber oil-lantern sconces inside arch jambs + strong center vault light (bright silhouette backdrop day & night!)
	batcher.add_box(props, Vector3(-9.55, 2.66, 26.0), Vector3(0.08, 0.36, 0.08), mat_iron_bar, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-9.55, 2.34, 26.0), Vector3(0.26, 0.32, 0.26), mat_sconce_glow, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-9.65, 1.48, 24.42), Vector3(0.22, 0.28, 0.18), mat_sconce_glow, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(props, Vector3(-9.65, 1.48, 27.58), Vector3(0.22, 0.28, 0.18), mat_sconce_glow, Vector3.ZERO, false, 1, false, true)
	var gate_lt := OmniLight3D.new()
	gate_lt.name = "WatergateVaultLantern"
	gate_lt.light_color = Color(1.0, 0.70, 0.34)
	gate_lt.light_energy = 4.6
	gate_lt.omni_range = 10.5
	gate_lt.omni_attenuation = 0.85
	gate_lt.distance_fade_enabled = true
	gate_lt.distance_fade_begin = 22.0
	gate_lt.distance_fade_length = 6.0
	gate_lt.shadow_enabled = false
	gate_lt.position = Vector3(-9.35, 1.58, 26.0)
	props.add_child(gate_lt)
	alt_labels_out.append({"pos": Vector3(-9.2, 3.7, 26.0), "text": "码头水门暗道（直通药铺地下盐窖）"})

	# Village Stone Wells, Market Stalls, Tea Stalls, Wine Banners & Cargo Crates across plazas
	_spawn_glb(props, "StoneWell_West", "res://assets/models/props/wuxia_stone_well.glb", Vector3(-13.8, 0.06, -5.8), 0.0, Vector3(1.02, 1.02, 1.02), Vector3(1.5, 1.8, 1.5), true)
	_spawn_glb(props, "StoneWell_North", "res://assets/models/props/wuxia_stone_well.glb", Vector3(-15.5, 0.06, -68.0), 30.0, Vector3(1.0, 1.0, 1.0), Vector3(1.5, 1.8, 1.5), false)
	for ms: Array in [
		[Vector3(-12.5, 0.06, 5.4), -90.0, false], [Vector3(-12.5, 0.06, -9.8), -90.0, false],
		[Vector3(13.2, 0.06, 6.2), 90.0, false], [Vector3(13.2, 0.06, 11.4), 90.0, false],
		[Vector3(-33.0, 0.06, -7.8), 0.0, true], [Vector3(-49.0, 0.06, -7.8), 0.0, true],
		[Vector3(-28.0, 0.06, -50.0), 90.0, false], [Vector3(29.0, 0.06, 50.0), -90.0, false],
	]:
		var ms_node := _spawn_glb(props, "MarketStall", "res://assets/models/props/wuxia_market_stall.glb", ms[0] as Vector3, float(ms[1]), Vector3(1.04, 1.04, 1.04), Vector3(2.4, 2.2, 1.6), false)
		if bool(ms[2]) and ms_node != null:
			inn_south_hangings_out.append(ms_node)

	var wine_banner_inn := _spawn_glb(props, "WineBanner_Inn", "res://assets/models/props/wuxia_wine_banner.glb", Vector3(-37.5, 0.06, -9.4), 0.0, Vector3(1.12, 1.12, 1.12), Vector3.ZERO, false)
	if wine_banner_inn != null:
		inn_south_hangings_out.append(wine_banner_inn)
	_spawn_glb(props, "WineBanner_Tea", "res://assets/models/props/wuxia_wine_banner.glb", Vector3(-37.5, 0.06, -50.8), 0.0, Vector3(1.06, 1.06, 1.06), Vector3.ZERO, false)
	_spawn_glb(props, "HerbRack_Out1", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(-33.5, 0.06, 9.2), 0.0, Vector3(1.08, 1.08, 1.08), Vector3(2.4, 1.5, 0.9), false)
	_spawn_glb(props, "HerbRack_Out2", "res://assets/models/props/wuxia_herb_rack.glb", Vector3(-38.0, 0.06, 9.2), 0.0, Vector3(1.08, 1.08, 1.08), Vector3(2.4, 1.5, 0.9), false)
	var cargo_wharf_nd := _spawn_glb(props, "Cargo_Wharf", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(-14.0, 0.06, 16.2), 12.0, Vector3(1.12, 1.12, 1.12), Vector3(2.0, 1.2, 1.4), false)
	if cargo_wharf_nd != null:
		cellar_surface_nodes_out.append(cargo_wharf_nd)
	_spawn_glb(props, "Cargo_SaltYard", "res://assets/models/props/wuxia_cargo_crates.glb", Vector3(31.5, 0.06, 15.0), -18.0, Vector3(1.18, 1.18, 1.18), Vector3(2.2, 1.2, 1.4), false)

	# Perimeter scenic traditional Jiangnan residences (GLB accents on outer districts, never blocking roads!)
	for dec: Array in [
		["res://assets/models/wuxia_house_a.glb", Vector3(-76.0, 0.0, -58.0), 0.0, 1.18],
		["res://assets/models/wuxia_house_a.glb", Vector3(-76.0, 0.0, 58.0), 180.0, 1.15],
		["res://assets/models/wuxia_house_a.glb", Vector3(74.0, 0.0, -58.0), 0.0, 1.18],
		["res://assets/models/wuxia_house_a.glb", Vector3(74.0, 0.0, 58.0), 180.0, 1.15],
		["res://assets/models/wuxia_shop.glb", Vector3(72.0, 0.0, 18.0), -90.0, 1.14],
		["res://assets/models/wuxia_pavilion.glb", Vector3(-86.0, 0.0, -82.0), 35.0, 1.08],
		["res://assets/models/wuxia_pavilion.glb", Vector3(82.0, 0.0, -24.0), -45.0, 1.06],
	]:
		var ds: float = float(dec[3])
		_spawn_glb(props, "OuterHouse", str(dec[0]), dec[1] as Vector3, float(dec[2]), Vector3(ds, ds, ds), Vector3(7.4 * ds, 6.5, 6.2 * ds), false)

	# Corpse Clue Prop at West Bank River Steps — Crisp Hand-Painted HD-2D Drowned Courier on Reed Mat (replaces low-poly capsule GLB!)
	var corpse_holder := Node3D.new()
	corpse_holder.name = "CorpseClueProp"
	corpse_holder.position = Vector3(-8.4, 0.06, 11.2)
	corpse_holder.rotation_degrees.y = -20.0
	props.add_child(corpse_holder)
	# Soft damp ground stain shadow beneath reed mat
	var csh := MeshInstance3D.new()
	csh.name = "CorpseContactShadow"
	var cpm := PlaneMesh.new()
	cpm.size = Vector2(2.50, 1.78)
	csh.mesh = cpm
	csh.position = Vector3(0.0, 0.018, 0.0)
	var csmat := StandardMaterial3D.new()
	csmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	csmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	csmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var cg := GradientTexture2D.new()
	cg.fill = GradientTexture2D.FILL_RADIAL
	cg.fill_from = Vector2(0.5, 0.5)
	cg.fill_to = Vector2(0.5, 0.05)
	var cgrad := Gradient.new()
	cgrad.colors = PackedColorArray([Color(0.03, 0.04, 0.05, 0.64), Color(0.03, 0.04, 0.05, 0.0)])
	cg.gradient = cgrad
	csmat.albedo_texture = cg
	csh.material_override = csmat
	csh.layers = 2
	csh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpse_holder.add_child(csh)
	# Grounded HD-2D drowned courier lying flush on damp riverside bluestone (ZERO dark box pad, ZERO floating poster glare!)
	var cquad := MeshInstance3D.new()
	cquad.name = "CorpseClueHD2DQuad"
	var cqm := QuadMesh.new()
	cqm.size = Vector2(1.96, 1.30)
	cquad.mesh = cqm
	cquad.position = Vector3(0.0, 0.145, 0.0)
	cquad.rotation_degrees = Vector3(-78.0, 0.0, 0.0)
	var cqmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/props/corpse_clue_hd2d.png"):
		cqmat.albedo_texture = load("res://assets/textures/props/corpse_clue_hd2d.png")
	cqmat.albedo_color = Color(0.60, 0.60, 0.57)
	cqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cqmat.alpha_scissor_threshold = 0.48
	cqmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cqmat.roughness = 0.96
	cqmat.metallic_specular = 0.14
	cqmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cquad.material_override = cqmat
	cquad.layers = 2
	cquad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpse_holder.add_child(cquad)

	# Dynamic Alpha-Card Chinese Foliage: 26 Willows along the 220m canal + 12 Pine Rocks + 54 Bamboo Clumps!
	var willow_p: String = "res://assets/models/wuxia_willow_v2.glb"
	var bamboo_p: String = "res://assets/models/wuxia_bamboo_v2.glb"
	var pine_p: String = "res://assets/models/wuxia_pine_rock_v2.glb"

	var willow_zs: Array[float] = [-96.0, -82.0, -66.0, -54.0, -32.0, -18.0, 16.0, 36.0, 54.0, 68.0, 84.0, 98.0]
	# Keep East bank clear around canal Watermill (Z in [-84, -68]); spatially cell-bucketed MultiMesh keeps shadows, wind & frustum culling identical while freeing ~65 MeshInstance3Ds for dual-town streaming!
	var willow_cells: Dictionary = {}
	for idx in range(willow_zs.size()):
		var wz: float = willow_zs[idx]
		var s_l: float = 0.96 + float(idx % 3) * 0.12
		var s_r: float = 1.02 + float((idx + 1) % 3) * 0.11
		var cast_s: bool = absf(wz) < 38.0
		var sh_tag: int = 1 if cast_s else 0
		if not (wz > 14.0 and wz < 42.0):
			var wp_l := Vector3(-9.8, 0.0, wz)
			var wck_l := "%d_%d_%d" % [int(floor(wp_l.x / 48.0)), int(floor(wp_l.z / 48.0)), sh_tag]
			if not willow_cells.has(wck_l):
				willow_cells[wck_l] = {"shadow": cast_s, "items": []}
			(willow_cells[wck_l]["items"] as Array).append({"pos": wp_l, "rot_y": float(idx * 37), "scl": Vector3(s_l, s_l, s_l)})
		if not (wz > -86.0 and wz < -64.0):
			var wp_r := Vector3(9.8, 0.0, wz + 3.5)
			var wck_r := "%d_%d_%d" % [int(floor(wp_r.x / 48.0)), int(floor(wp_r.z / 48.0)), sh_tag]
			if not willow_cells.has(wck_r):
				willow_cells[wck_r] = {"shadow": cast_s, "items": []}
			(willow_cells[wck_r]["items"] as Array).append({"pos": wp_r, "rot_y": float(idx * 53 + 110), "scl": Vector3(s_r, s_r, s_r)})
	for wck: String in willow_cells.keys():
		var wd: Dictionary = willow_cells[wck] as Dictionary
		var w_vis: float = 0.0 if bool(wd["shadow"]) else 108.0
		_spawn_glb_multimesh(props, "WillowCell_%s" % wck, willow_p, wd["items"] as Array, Vector3(1.1, 4.2, 1.1), bool(wd["shadow"]), true, 0.22, false, w_vis)

	var pine_cells: Dictionary = {}
	for p_item: Array in [
		[Vector3(12.2, 0.0, -12.0), -25.0, 1.08], [Vector3(-12.5, 0.0, -14.5), 40.0, 1.04],
		[Vector3(28.5, 0.0, -39.0), 135.0, 1.06], [Vector3(-56.0, 0.0, -36.0), 65.0, 1.12],
		[Vector3(62.0, 0.0, -36.0), -110.0, 1.10], [Vector3(-56.0, 0.0, 38.0), 22.0, 1.08],
		[Vector3(62.0, 0.0, 36.0), 160.0, 1.08], [Vector3(-28.0, 0.0, -94.0), 18.0, 1.14],
		[Vector3(28.0, 0.0, -94.0), -45.0, 1.14], [Vector3(-30.0, 0.0, 82.0), 95.0, 1.10],
		[Vector3(30.0, 0.0, 82.0), -80.0, 1.10], [Vector3(-84.0, 0.0, -18.0), 12.0, 1.15],
	]:
		var pp: Vector3 = p_item[0] as Vector3
		var ps_f: float = float(p_item[2])
		var pck := Vector2i(int(floor(pp.x / 48.0)), int(floor(pp.z / 48.0)))
		if not pine_cells.has(pck):
			pine_cells[pck] = []
		(pine_cells[pck] as Array).append({"pos": pp, "rot_y": float(p_item[1]), "scl": Vector3(ps_f, ps_f, ps_f)})
	for pck: Vector2i in pine_cells.keys():
		_spawn_glb_multimesh(props, "PineRockCell_%d_%d" % [pck.x, pck.y], pine_p, pine_cells[pck] as Array, Vector3(2.4, 4.0, 2.0), false, true, 0.07, false, 96.0)

	# Perimeter lush bamboo groves spatially bucketed into 48m cells so off-screen groves frustum-cull 100%!
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	var bamboo_rings: Array[Vector3] = []
	for bx_z: float in [-96.0, -78.0, -60.0, -36.0, -16.0, 16.0, 36.0, 62.0, 82.0, 98.0]:
		bamboo_rings.append(Vector3(-88.0 + rng.randf_range(-6.0, 5.0), 0.0, bx_z))
		bamboo_rings.append(Vector3(88.0 + rng.randf_range(-5.0, 6.0), 0.0, bx_z))
	for bz_x: float in [-74.0, -56.0, -32.0, 32.0, 56.0, 74.0]:
		bamboo_rings.append(Vector3(bz_x, 0.0, -98.0 + rng.randf_range(-4.0, 4.0)))
		bamboo_rings.append(Vector3(bz_x, 0.0, 96.0 + rng.randf_range(-4.0, 4.0)))
	# Mid-town scenic bamboo accents in corners behind courtyard walls
	for mid_b: Vector3 in [
		Vector3(-56.0, 0.0, -28.0), Vector3(-56.0, 0.0, -10.0), Vector3(-56.0, 0.0, 30.0),
		Vector3(62.0, 0.0, -18.0), Vector3(62.0, 0.0, 16.0), Vector3(62.0, 0.0, -72.0),
		Vector3(-60.0, 0.0, -76.0), Vector3(-60.0, 0.0, 72.0), Vector3(60.0, 0.0, 72.0),
	]:
		bamboo_rings.append(mid_b)
	var bamboo_cells: Dictionary = {}
	for bi in range(bamboo_rings.size()):
		var bp: Vector3 = bamboo_rings[bi]
		var bs_f: float = rng.randf_range(1.06, 1.32)
		var bck := Vector2i(int(floor(bp.x / 48.0)), int(floor(bp.z / 48.0)))
		if not bamboo_cells.has(bck):
			bamboo_cells[bck] = []
		(bamboo_cells[bck] as Array).append({"pos": bp, "rot_y": rng.randf_range(0.0, 360.0), "scl": Vector3(bs_f, bs_f, bs_f)})
	for bck: Vector2i in bamboo_cells.keys():
		_spawn_glb_multimesh(props, "BambooCell_%d_%d" % [bck.x, bck.y], bamboo_p, bamboo_cells[bck] as Array, Vector3(1.5, 4.5, 1.5), false, true, 0.14, false, 98.0)

	# Street Lantern Posts along main avenues (inn-facade posts hide cleanly with inn cutaway so ZERO tiled eave tips poke into 1F floor!)
	var lantern_pts: Array[Vector3] = [
		Vector3(-17.4, 0.0, -8.5), Vector3(-17.4, 0.0, 9.5), Vector3(-17.4, 0.0, 41.2), Vector3(-17.4, 0.0, -38.0),
		Vector3(17.4, 0.0, -8.5), Vector3(17.4, 0.0, 9.5), Vector3(17.4, 0.0, 38.0), Vector3(17.4, 0.0, -38.0),
		Vector3(-34.0, 0.0, -9.8), Vector3(-48.0, 0.0, -9.8), Vector3(36.0, 0.0, -6.2), Vector3(52.0, 0.0, -6.2),
		Vector3(-31.0, 0.0, 5.2), Vector3(-26.5, 0.0, 68.0), Vector3(-17.5, 0.0, 68.0), Vector3(31.0, 0.0, 16.0),
	]
	var lantern_cells: Dictionary = {}
	for li in range(lantern_pts.size()):
		var lp: Vector3 = lantern_pts[li]
		var is_inn_south_post: bool = (absf(lp.z - (-9.8)) < 0.25 and lp.x <= -32.0 and lp.x >= -50.0)
		var pl := OmniLight3D.new()
		pl.name = "StreetLanternLight_%d" % li
		pl.light_color = Color(1.0, 0.72, 0.40)
		pl.light_energy = 0.72
		pl.omni_range = 7.5
		pl.distance_fade_enabled = true
		pl.distance_fade_begin = 20.0
		pl.distance_fade_length = 6.0
		pl.shadow_enabled = false
		if is_inn_south_post:
			var post_nd := _spawn_glb(props, "InnSouthLanternPost_%d" % li, "res://assets/models/wuxia_lantern_post.glb", lp, float(li * 45), Vector3(0.95, 0.95, 0.95), Vector3.ZERO, false)
			if post_nd != null:
				pl.position = Vector3(0.0, 2.35, 0.0)
				post_nd.add_child(pl)
				inn_south_hangings_out.append(post_nd)
			else:
				pl.position = lp + Vector3(0.0, 2.35, 0.0)
				props.add_child(pl)
			lantern_lights_out.append(pl)
			continue
		var lck := Vector2i(0 if lp.x < 0.0 else 1, 0 if lp.z < 0.0 else 1)
		if not lantern_cells.has(lck):
			lantern_cells[lck] = []
		(lantern_cells[lck] as Array).append({"pos": lp, "rot_y": float(li * 45), "scl": Vector3(0.95, 0.95, 0.95)})
		pl.position = lp + Vector3(0.0, 2.35, 0.0)
		props.add_child(pl)
		lantern_lights_out.append(pl)
	for lck: Vector2i in lantern_cells.keys():
		_spawn_glb_multimesh(props, "StreetLanternQ_%d_%d" % [lck.x, lck.y], "res://assets/models/wuxia_lantern_post.glb", lantern_cells[lck] as Array, Vector3.ZERO, false, false, 0.14, false, 86.0)

	# MultiMesh 3D Grass, Canal Reeds, Jiangnan Wildflowers & Mossy Cobble Edge Scatter (4 Draw Calls total!)
	_build_multimesh_grass_and_reeds(props, batcher)
	# 360-Degree Distant Song-Style Ink Mountains framing open horizon edges (skip connected neighbor edges!)
	_build_distant_ink_mountains(props, connected_edges)


static func _build_multimesh_grass_and_reeds(parent: Node3D, batcher: Batcher) -> void:
	var grass_sh: Shader = load("res://shaders/r34_wuxia/wuxia_grass_blades_3d.gdshader") as Shader
	if grass_sh == null:
		return

	var gtex_path := "res://assets/textures/qingxi_pbr/jiangnan_moss_earth.png"
	var gtex: Texture2D = load(gtex_path) as Texture2D if ResourceLoader.exists(gtex_path) else null

	# Build slim 5-blade curved grass tuft with PROPER vertex colors (COLOR.r=0 at root, 1 at tip -> ZERO white spikes!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(5):
		var ang: float = float(bi) * (TAU / 5.0) + 0.25
		var ox: float = cos(ang) * 0.06
		var oz: float = sin(ang) * 0.06
		var tx: float = -sin(ang) * 0.042
		var tz: float = cos(ang) * 0.042
		var lean_x: float = cos(ang) * 0.075
		var lean_z: float = sin(ang) * 0.075
		var h: float = 0.24 + float(bi % 3) * 0.055
		st.set_normal(Vector3(cos(ang) * 0.3, 0.95, sin(ang) * 0.3).normalized())
		st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(ox - tx, 0.0, oz - tz))
		st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(ox + tx, 0.0, oz + tz))
		st.set_color(Color(1.0, 1.0, 1.0, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(Vector3(ox + lean_x, h, oz + lean_z))
	var tuft_mesh: ArrayMesh = st.commit()

	# Strictly exclude EVERY building, courtyard, public plaza, wharf & cellar so ZERO blades poke through stone!
	var bld_rects: Array[Rect2] = []
	for b: Dictionary in Blueprint.get_buildings():
		bld_rects.append(Blueprint.get_footprint_rect(b).grow(3.2))
	bld_rects.append(Blueprint.CELLAR_CUTOUT_RECT.grow(2.2))
	bld_rects.append(Rect2(28.0, -22.0, 32.0, 17.0))   # Wuguan martial courtyard
	bld_rects.append(Rect2(-54.0, -12.5, 26.0, 10.5))  # Inn forecourt plaza
	bld_rects.append(Rect2(-26.5, -14.0, 19.5, 48.0))  # West Bridge Market Plaza + West Wharf
	bld_rects.append(Rect2(7.5, -15.0, 19.5, 30.0))    # East Waterside Pavilion Plaza
	bld_rects.append(Rect2(-34.0, -86.0, 24.0, 24.0))  # North Market & Shrine Square

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261131
	var positions: Array[Transform3D] = []
	for _k in range(11000):
		var gx: float = rng.randf_range(-104.0, 104.0)
		var gz: float = rng.randf_range(-104.0, 104.0)
		if absf(gx) < 10.0 or absf(gx - Blueprint.WEST_MAIN_X) < 5.6 or absf(gx - Blueprint.EAST_MAIN_X) < 5.6:
			continue
		if absf(gz) < 5.8 or absf(gz - Blueprint.NORTH_CROSS_Z) < 4.8 or absf(gz - Blueprint.SOUTH_CROSS_Z) < 4.8:
			continue
		var p2 := Vector2(gx, gz)
		var blocked := false
		for r: Rect2 in bld_rects:
			if r.has_point(p2):
				blocked = true
				break
		if blocked:
			continue
		var s: float = rng.randf_range(0.80, 1.32)
		var b_xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(gx, 0.0, gz))
		positions.append(b_xf)

	var gmat := ShaderMaterial.new()
	gmat.shader = grass_sh
	if gtex != null:
		gmat.set_shader_parameter("ground_grass_tex", gtex)
	gmat.set_shader_parameter("is_flower_mode", false)
	gmat.set_shader_parameter("ground_tile_m", 3.4)
	gmat.set_shader_parameter("tip_tint", Color(0.36, 0.45, 0.27))
	gmat.set_shader_parameter("wind_strength", 0.08)
	gmat.set_shader_parameter("wind_speed", 1.65)
	gmat.set_shader_parameter("fade_start", 34.0)
	gmat.set_shader_parameter("fade_end", 54.0)

	# Spatially chunk grass MultiMeshes into 52m cells so off-screen grass frustum-culls 100%!
	var grass_cells: Dictionary = {}
	for xf: Transform3D in positions:
		var gck := Vector2i(int(floor(xf.origin.x / 52.0)), int(floor(xf.origin.z / 52.0)))
		if not grass_cells.has(gck):
			grass_cells[gck] = []
		(grass_cells[gck] as Array).append(xf)
	for gck: Vector2i in grass_cells.keys():
		var arr: Array = grass_cells[gck] as Array
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tuft_mesh
		mm.instance_count = arr.size()
		for i in range(arr.size()):
			mm.set_instance_transform(i, arr[i] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "JiangnanGrass_%d_%d" % [gck.x, gck.y]
		mmi.multimesh = mm
		mmi.material_override = gmat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 92.0
		mmi.visibility_range_end_margin = 6.0
		parent.add_child(mmi)

	# 2. Tall Swaying Qingxi Canal-Bank Reed Clumps (芦苇簇 — 1 Draw Call, ~480 clumps)
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(6):
		var ang: float = float(ri) * (TAU / 6.0) + 0.18
		var ox: float = cos(ang) * 0.11
		var oz: float = sin(ang) * 0.11
		var tx: float = -sin(ang) * 0.048
		var tz: float = cos(ang) * 0.048
		var lean_x: float = cos(ang) * 0.24
		var lean_z: float = sin(ang) * 0.24
		var h: float = 0.68 + float(ri % 3) * 0.16
		st_r.set_normal(Vector3(cos(ang) * 0.35, 0.92, sin(ang) * 0.35).normalized())
		st_r.set_color(Color(0.0, 0.0, 0.0, 1.0)); st_r.set_uv(Vector2(0.0, 1.0)); st_r.add_vertex(Vector3(ox - tx, 0.0, oz - tz))
		st_r.set_color(Color(0.0, 0.0, 0.0, 1.0)); st_r.set_uv(Vector2(1.0, 1.0)); st_r.add_vertex(Vector3(ox + tx, 0.0, oz + tz))
		st_r.set_color(Color(1.0, 1.0, 1.0, 1.0)); st_r.set_uv(Vector2(0.5, 0.0)); st_r.add_vertex(Vector3(ox + lean_x, h, oz + lean_z))
	var reed_mesh: ArrayMesh = st_r.commit()

	var reed_xfs: Array[Transform3D] = []
	for _rk in range(620):
		var side_sign: float = -1.0 if (rng.randf() < 0.5) else 1.0
		var rx: float = side_sign * rng.randf_range(8.35, 10.65)
		var rz: float = rng.randf_range(-102.0, 102.0)
		# Clear bridges, plazas, West Wharf & corpse steps, willow trunk bases, and East Watermill
		if absf(rz) < 14.5 or absf(rz + 44.0) < 5.5 or absf(rz - 44.0) < 5.5:
			continue
		if side_sign < 0.0 and rz > 8.5 and rz < 37.5:
			continue
		if side_sign > 0.0 and rz > -86.5 and rz < -65.5:
			continue
		var near_willow := false
		for wz_c: float in [-96.0, -82.0, -66.0, -54.0, -32.0, -18.0, 16.0, 36.0, 54.0, 68.0, 84.0, 98.0]:
			var check_z: float = wz_c if side_sign < 0.0 else (wz_c + 3.5)
			if absf(rz - check_z) < 2.0 and absf(rx) > 8.8:
				near_willow = true
				break
		if near_willow:
			continue
		var rs: float = rng.randf_range(0.78, 1.28)
		reed_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(rs, rs, rs)), Vector3(rx, 0.0, rz)))

	if not reed_xfs.is_empty():
		var mm_r := MultiMesh.new()
		mm_r.transform_format = MultiMesh.TRANSFORM_3D
		mm_r.mesh = reed_mesh
		mm_r.instance_count = reed_xfs.size()
		for i in range(reed_xfs.size()):
			mm_r.set_instance_transform(i, reed_xfs[i])
		var mmi_r := MultiMeshInstance3D.new()
		mmi_r.name = "QingxiCanalReeds"
		mmi_r.multimesh = mm_r
		var rmat := ShaderMaterial.new()
		rmat.shader = grass_sh
		if gtex != null:
			rmat.set_shader_parameter("ground_grass_tex", gtex)
		rmat.set_shader_parameter("is_flower_mode", false)
		rmat.set_shader_parameter("ground_tile_m", 3.4)
		rmat.set_shader_parameter("tip_tint", Color(0.62, 0.58, 0.34))
		rmat.set_shader_parameter("wind_strength", 0.14)
		rmat.set_shader_parameter("wind_speed", 1.85)
		rmat.set_shader_parameter("fade_start", 36.0)
		rmat.set_shader_parameter("fade_end", 58.0)
		mmi_r.material_override = rmat
		mmi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi_r)

	# 3. Jiangnan Wildflower Clusters near road curbs, riverside & meadows (1 Draw Call, ~950 clusters)
	var st_f := SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fi in range(4):
		var ang: float = float(fi) * (TAU / 4.0) + 0.35
		var ox: float = cos(ang) * 0.09
		var oz: float = sin(ang) * 0.09
		var tx: float = -sin(ang) * 0.055
		var tz: float = cos(ang) * 0.055
		var h: float = 0.21 + float(fi % 2) * 0.06
		st_f.set_normal(Vector3(cos(ang) * 0.2, 0.98, sin(ang) * 0.2).normalized())
		st_f.set_color(Color(0.0, 0.0, 0.0, 1.0)); st_f.set_uv(Vector2(0.0, 1.0)); st_f.add_vertex(Vector3(ox - tx, 0.0, oz - tz))
		st_f.set_color(Color(0.0, 0.0, 0.0, 1.0)); st_f.set_uv(Vector2(1.0, 1.0)); st_f.add_vertex(Vector3(ox + tx, 0.0, oz + tz))
		st_f.set_color(Color(1.0, 1.0, 1.0, 1.0)); st_f.set_uv(Vector2(0.5, 0.0)); st_f.add_vertex(Vector3(ox + cos(ang) * 0.05, h, oz + sin(ang) * 0.05))
	var flower_mesh: ArrayMesh = st_f.commit()

	var flower_palette: Array[Color] = [
		Color(0.95, 0.93, 0.84, 1.0), # White Jiangnan jasmine/daisy
		Color(0.96, 0.82, 0.30, 1.0), # Rapeseed gold
		Color(0.54, 0.76, 0.94, 1.0), # Forget-me-not celadon blue
		Color(0.94, 0.72, 0.78, 1.0), # Soft peach wildflower
	]
	var flower_xfs: Array[Transform3D] = []
	var flower_cols: Array[Color] = []
	for _fk in range(1800):
		var fx: float = rng.randf_range(-96.0, 96.0)
		var fz: float = rng.randf_range(-96.0, 96.0)
		if absf(fx) < 9.2 or absf(fx - Blueprint.WEST_MAIN_X) < 5.0 or absf(fx - Blueprint.EAST_MAIN_X) < 5.0:
			continue
		if absf(fz) < 5.0 or absf(fz - Blueprint.NORTH_CROSS_Z) < 4.3 or absf(fz - Blueprint.SOUTH_CROSS_Z) < 4.3:
			continue
		var fp2 := Vector2(fx, fz)
		var fblocked := false
		for r: Rect2 in bld_rects:
			if r.has_point(fp2):
				fblocked = true
				break
		if fblocked:
			continue
		# Bias slightly denser near road edges & canal banks for lush organic transitions
		var near_edge: bool = (absf(fx) < 13.5 or absf(absf(fx) - 22.0) < 7.8 or absf(fz) < 8.5 or absf(absf(fz) - 44.0) < 7.0)
		if not near_edge and rng.randf() > 0.38:
			continue
		var fs: float = rng.randf_range(0.85, 1.35)
		flower_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fs, fs, fs)), Vector3(fx, 0.0, fz)))
		flower_cols.append(flower_palette[rng.randi() % flower_palette.size()])
		if flower_xfs.size() >= 950:
			break

	if not flower_xfs.is_empty():
		var mm_f := MultiMesh.new()
		mm_f.transform_format = MultiMesh.TRANSFORM_3D
		mm_f.use_custom_data = true
		mm_f.mesh = flower_mesh
		mm_f.instance_count = flower_xfs.size()
		for i in range(flower_xfs.size()):
			mm_f.set_instance_transform(i, flower_xfs[i])
			mm_f.set_instance_custom_data(i, flower_cols[i])
		var mmi_f := MultiMeshInstance3D.new()
		mmi_f.name = "JiangnanWildflowers"
		mmi_f.multimesh = mm_f
		var fmat := ShaderMaterial.new()
		fmat.shader = grass_sh
		if gtex != null:
			fmat.set_shader_parameter("ground_grass_tex", gtex)
		fmat.set_shader_parameter("is_flower_mode", true)
		fmat.set_shader_parameter("ground_tile_m", 3.4)
		fmat.set_shader_parameter("wind_strength", 0.065)
		fmat.set_shader_parameter("wind_speed", 1.55)
		fmat.set_shader_parameter("fade_start", 28.0)
		fmat.set_shader_parameter("fade_end", 48.0)
		mmi_f.material_override = fmat
		mmi_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi_f)

	# 4. Mossy Grass-Edge Pebbles & Bank Stones (零星苔藓鹅卵石 — 1 Draw Call, ~420 stones)
	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_p := Vector3(0.0, 0.11, 0.0)
	var ring_n: int = 6
	for pi in range(ring_n):
		var a0: float = float(pi) * (TAU / float(ring_n))
		var a1: float = float((pi + 1) % ring_n) * (TAU / float(ring_n))
		var r0: float = 0.22 + 0.04 * sin(a0 * 2.0)
		var r1: float = 0.22 + 0.04 * sin(a1 * 2.0)
		var v0 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0 * 0.78)
		var v1 := Vector3(cos(a1) * r1, 0.0, sin(a1) * r1 * 0.78)
		var fn := (v1 - top_p).cross(v0 - top_p).normalized()
		st_p.set_normal(fn)
		st_p.set_uv(Vector2(0.5, 0.5)); st_p.add_vertex(top_p)
		st_p.set_uv(Vector2(0.0, 1.0)); st_p.add_vertex(v1)
		st_p.set_uv(Vector2(1.0, 1.0)); st_p.add_vertex(v0)
	st_p.generate_tangents()
	var pebble_mesh: ArrayMesh = st_p.commit()

	var peb_xfs: Array[Transform3D] = []
	for _pk in range(1400):
		var px: float = rng.randf_range(-92.0, 92.0)
		var pz: float = rng.randf_range(-92.0, 92.0)
		if absf(px) < 8.4 or absf(px - Blueprint.WEST_MAIN_X) < 4.5 or absf(px - Blueprint.EAST_MAIN_X) < 4.5:
			continue
		if absf(pz) < 4.5 or absf(pz - Blueprint.NORTH_CROSS_Z) < 3.8 or absf(pz - Blueprint.SOUTH_CROSS_Z) < 3.8:
			continue
		# Concentrate pebbles strictly along curb & canal transitions (within 2.2m of road/river edge)
		var on_transition: bool = (absf(px) < 11.4 or absf(absf(px) - 22.0) < 6.4 or absf(pz) < 6.4 or absf(absf(pz) - 44.0) < 5.6)
		if not on_transition:
			continue
		var pp2 := Vector2(px, pz)
		var pblocked := false
		for r: Rect2 in bld_rects:
			if r.has_point(pp2):
				pblocked = true
				break
		if pblocked:
			continue
		var ps_xz: float = rng.randf_range(0.65, 1.45)
		var ps_y: float = rng.randf_range(0.55, 1.15)
		peb_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(ps_xz, ps_y, ps_xz)), Vector3(px, -0.01, pz)))
		if peb_xfs.size() >= 420:
			break

	if not peb_xfs.is_empty():
		var mm_p := MultiMesh.new()
		mm_p.transform_format = MultiMesh.TRANSFORM_3D
		mm_p.mesh = pebble_mesh
		mm_p.instance_count = peb_xfs.size()
		for i in range(peb_xfs.size()):
			mm_p.set_instance_transform(i, peb_xfs[i])
		var mmi_p := MultiMeshInstance3D.new()
		mmi_p.name = "GrassEdgeMossyPebbles"
		mmi_p.multimesh = mm_p
		mmi_p.material_override = batcher.get_world_mat("jiangnan_embankment_stone", 1.2, Color(0.56, 0.62, 0.56), 1.16, 0.0, 0.36, 0.34)
		mmi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi_p)


static func _build_distant_ink_mountains(parent: Node3D, connected_edges: Array = []) -> void:
	var mroot := Node3D.new()
	mroot.name = "DistantInkMountains"
	parent.add_child(mroot)
	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://shaders/r34_wuxia/wuxia_mountain_ink.gdshader")
	var conn_east: bool = ("east" in connected_edges)
	var conn_west: bool = ("west" in connected_edges)
	var conn_north: bool = ("north" in connected_edges)
	var conn_south: bool = ("south" in connected_edges)
	# Frame the 220m valley cleanly with majestic Song-style ink peaks on open horizons; skip connected Chunk edges so zero mountains poke into neighboring towns!
	var specs: Array = [
		["res://assets/models/r27_kits/mountain_peak_a.glb", Vector3(0.0, -3.5, -124.0), -6.0, Vector3(3.4, 4.3, 1.7)],
		["res://assets/models/r27_kits/mountain_peak_b.glb", Vector3(-86.0, -3.5, -120.0), 18.0, Vector3(3.1, 3.9, 1.6)],
		["res://assets/models/r27_kits/mountain_peak_b.glb", Vector3(86.0, -3.5, -120.0), -22.0, Vector3(3.1, 3.9, 1.6)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(-132.0, -3.5, -35.0), 86.0, Vector3(2.8, 3.4, 1.5)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(132.0, -3.5, -35.0), -86.0, Vector3(2.8, 3.4, 1.5)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(-132.0, -3.5, 58.0), 94.0, Vector3(2.6, 2.8, 1.4)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(140.0, -4.0, 58.0), -94.0, Vector3(2.5, 2.4, 1.4)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(0.0, -4.0, 142.0), 178.0, Vector3(3.0, 2.4, 1.5)],
	]
	for i in range(specs.size()):
		var sp: Array = specs[i] as Array
		var mpos: Vector3 = sp[1] as Vector3
		if conn_east and mpos.x > 110.0:
			continue
		if conn_west and mpos.x < -110.0:
			continue
		if conn_north and mpos.z < -110.0:
			continue
		if conn_south and mpos.z > 110.0:
			continue
		var p: String = str(sp[0])
		if not ResourceLoader.exists(p):
			continue
		var ps_m: PackedScene = _GLB_SCENE_CACHE.get(p, null) as PackedScene
		if ps_m == null:
			ps_m = load(p) as PackedScene
			_GLB_SCENE_CACHE[p] = ps_m
		if ps_m == null:
			continue
		var inst := ps_m.instantiate() as Node3D
		inst.name = "InkPeak_%d" % i
		inst.position = mpos
		inst.rotation_degrees.y = float(sp[2])
		inst.scale = sp[3] as Vector3
		_override_mat_all(inst, mmat)
		mroot.add_child(inst)


static func _override_mat_all(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_override_mat_all(c, mat)


static func build_qingxi_chunk(
	chunk_root: Node3D,
	_coord: Vector2i,
	batcher: Batcher,
	unit_script: GDScript,
	font_body: Font,
	connected_edges: Array = []
) -> Dictionary:
	var overlap_errs: int = Blueprint.audit_zero_overlaps()
	var cutaway_buildings: Array[Dictionary] = []
	var pois: Array[Dictionary] = []
	var units: Array = []
	var alt_labels: Array[Dictionary] = []
	var boats: Array[Dictionary] = []
	var wheels: Array[Node3D] = []
	var lantern_lights: Array[Light3D] = []

	batcher.begin_batch(chunk_root, 36.0)
	_build_ground_and_canal(chunk_root, batcher)
	_build_bridges(chunk_root, batcher, lantern_lights)
	_build_chunk_edge_gateways(chunk_root, batcher, font_body)
	var inn_south_hangings: Array = []
	var cellar_surface_nodes: Array = []
	_build_wharf_street_props_and_foliage(chunk_root, batcher, boats, lantern_lights, alt_labels, inn_south_hangings, cellar_surface_nodes, connected_edges)

	var bld_root := Node3D.new()
	bld_root.name = "SeamlessCutawayBuildings"
	chunk_root.add_child(bld_root)
	for bspec: Dictionary in Blueprint.get_buildings():
		var cb: Dictionary = BuildingKit.build_building(
			bld_root, bspec, batcher, unit_script, font_body, pois, units, alt_labels, wheels
		)
		if String(cb.get("id", "")) == "inn_drunken_moon" and not inn_south_hangings.is_empty():
			var grps: Dictionary = cb.get("groups", {}) as Dictionary
			if grps.has("roof") and grps["roof"] is Dictionary:
				var rg_i: Dictionary = grps["roof"] as Dictionary
				if not rg_i.has("hangings"):
					rg_i["hangings"] = []
				var rharr: Array = rg_i["hangings"] as Array
				for hn in inn_south_hangings:
					rharr.append(hn)
		elif String(cb.get("id", "")) == "apothecary_cellar" and not cellar_surface_nodes.is_empty():
			var grps_cel: Dictionary = cb.get("groups", {}) as Dictionary
			if grps_cel.has("cellar_ceiling") and grps_cel["cellar_ceiling"] is Dictionary:
				var cg_cel: Dictionary = grps_cel["cellar_ceiling"] as Dictionary
				if cg_cel.has("meshes") and cg_cel["meshes"] is Array:
					var marr_c: Array = cg_cel["meshes"] as Array
					for csn in cellar_surface_nodes:
						marr_c.append(csn)
		cutaway_buildings.append(cb)

	# M4-B Core Town Physicality Layer (courtyard walls, tea canopies, notice board, lantern festoons, wooden dummies, carts)
	var canopy_roofs: Array[Dictionary] = []
	var life_builder = NpcLifeScript.new()
	life_builder.build_core_town_density(chunk_root, batcher, lantern_lights, canopy_roofs, cutaway_buildings)
	life_builder.free()

	var batch_stats: Dictionary = batcher.end_batch()

	return {
		"overlap_errors": overlap_errs,
		"batch_stats": batch_stats,
		"cutaway_buildings": cutaway_buildings,
		"canopy_roofs": canopy_roofs,
		"pois": pois,
		"units": units,
		"alt_labels": alt_labels,
		"boats": boats,
		"wheels": wheels,
		"lantern_lights": lantern_lights,
	}
