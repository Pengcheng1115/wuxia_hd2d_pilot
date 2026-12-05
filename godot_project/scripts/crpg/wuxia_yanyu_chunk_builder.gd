extends RefCounted
class_name WuxiaYanyuChunkBuilder

## Builds Chunk(1,0) 「烟雨画舫渡 · 运河水街」(220m x 220m, world center (220, 0, 0), X in [110, 330], Z in [-110, 110]):
## - Seamlessly connects West Z=0 Bluestone Avenue at X=110 directly to Qingxi Town Chunk(0,0) with ZERO seam & ZERO western mountains.
## - Central 23m Yanyu Grand Canal (world X in [208.5, 231.5]) crossed by:
##     1) North Stone Arch Bridge (Z=-44)
##     2) Central 「听月花魁大画舫」 + East/West Boarding Gangways (Z=0)
##     3) South Watergate Iron Bridge (Z=+44)
## - 7 zero-overlap 360-degree seamless cutaway buildings (world coordinates offset by CHUNK_ORIGIN).
## - Lush red-lantern water-street corridors, Paifang archways, bobbing moored Wupeng boats, floating lotus pads & blossoms,
##   willows, bamboo groves, canal reeds, wildflowers, East/North/South Song-style ink mountains, and 12 living water-street NPCs.
## - Strictly budgeted via 36m WuxiaMaterialBatcher + MultiMeshInstance3D so Chunk(1,0) adds <= 95 MeshInstance3D total!

const Blueprint = preload("res://scripts/crpg/wuxia_yanyu_blueprint.gd")
const BuildingKit = preload("res://scripts/crpg/wuxia_chinese_building_kit.gd")
const Batcher = preload("res://scripts/crpg/wuxia_material_batcher.gd")
const QingxiBuilder = preload("res://scripts/crpg/wuxia_qingxi_chunk_builder.gd")


static func _append_box(st: SurfaceTool, xf: Transform3D, sz: Vector3) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var nb: Basis = xf.basis.orthonormalized()
	var faces: Array = [
		{"n": Vector3(0, 1, 0), "v": [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		{"n": Vector3(0, -1, 0), "v": [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		{"n": Vector3(0, 0, 1), "v": [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		{"n": Vector3(0, 0, -1), "v": [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		{"n": Vector3(1, 0, 0), "v": [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.z, 0), Vector2(sz.z, sz.y), Vector2(0, sz.y)]},
		{"n": Vector3(-1, 0, 0), "v": [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.z, 0), Vector2(sz.z, sz.y), Vector2(0, sz.y)]},
	]
	for fd: Dictionary in faces:
		var wn: Vector3 = (nb * (fd["n"] as Vector3)).normalized()
		var verts: Array = fd["v"] as Array
		var uvs: Array = fd["u"] as Array
		var p0: Vector3 = xf * (verts[0] as Vector3)
		var p1: Vector3 = xf * (verts[1] as Vector3)
		var p2: Vector3 = xf * (verts[2] as Vector3)
		var p3: Vector3 = xf * (verts[3] as Vector3)
		st.set_normal(wn)
		st.set_uv(uvs[0] as Vector2); st.add_vertex(p0)
		st.set_uv(uvs[1] as Vector2); st.add_vertex(p1)
		st.set_uv(uvs[2] as Vector2); st.add_vertex(p2)
		st.set_uv(uvs[0] as Vector2); st.add_vertex(p0)
		st.set_uv(uvs[2] as Vector2); st.add_vertex(p2)
		st.set_uv(uvs[3] as Vector2); st.add_vertex(p3)


static func _add_single_mm(parent: Node3D, tag: String, mesh: Mesh, xfs: Array, mat: Material = null, cast_shadow: bool = false, colors: Array = []) -> MultiMeshInstance3D:
	if xfs.is_empty() or mesh == null:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not colors.is_empty():
		mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i] as Transform3D)
		if i < colors.size():
			mm.set_instance_custom_data(i, colors[i] as Color)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = tag
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


static func _build_ground_and_canal(parent: Node3D, batcher: Batcher) -> void:
	var terrain := Node3D.new()
	terrain.name = "YanyuTerrainAndCanal"
	parent.add_child(terrain)

	var mat_grass := batcher.get_world_mat("jiangnan_moss_earth", 3.4, Color(0.75, 0.80, 0.72), 0.78, 0.0, 0.58, 0.18)
	# 铺装地面（主街/水街/广场）走方案 B；运河压顶石等侧边石台仍用旧贴图
	var mat_bluestone := batcher.get_paved_ground_mat("jiangnan_bluestone", 2.0, Color(0.84, 0.87, 0.86), 1.16, 0.022, 0.30, 0.40)
	var mat_coping_legacy := batcher.get_world_mat("jiangnan_bluestone", 2.0, Color(0.84, 0.87, 0.86), 1.16, 0.022, 0.30, 0.40)
	var mat_embank := batcher.get_world_mat("jiangnan_embankment_stone", 2.0, Color(0.54, 0.58, 0.57), 1.22, 0.024, 0.28, 0.42)

	# 1. Submerged canal bed & shoals (X in [-15.0, +15.0], 26m wide open canal X in [-13.0, +13.0])
	batcher.add_box(terrain, Vector3(0.0, Blueprint.RIVERBED_Y - 1.0, 0.0), Vector3(31.0, 2.0, 250.0), mat_embank, Vector3.ZERO, false, 1, false, true)
	for sx: float in [-12.1, 12.1]:
		batcher.add_box(terrain, Vector3(sx, -1.26, 0.0), Vector3(2.2, 0.42, 224.0), mat_embank, Vector3.ZERO, false, 1, false, true)

	# 2. Continuous West Bank (X in [-115, -13.0]) & East Bank (X in [+13.0, +115]) -> overlaps Qingxi border seamlessly!
	batcher.add_box(terrain, Vector3(-64.0, -1.25, 0.0), Vector3(102.0, 2.50, 230.0), mat_grass, Vector3.ZERO, true, 1, false, true)
	batcher.add_box(terrain, Vector3(64.0, -1.25, 0.0), Vector3(102.0, 2.50, 230.0), mat_grass, Vector3.ZERO, true, 1, false, true)

	# 3. Heavy Jiangnan stone canal embankments (X = +/-13.25)
	batcher.add_box(terrain, Vector3(-13.25, -0.78, 0.0), Vector3(1.15, 1.82, 224.0), mat_embank, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(13.25, -0.78, 0.0), Vector3(1.15, 1.82, 224.0), mat_embank, Vector3.ZERO, false, 1, false, true)

	# 4. Main Bluestone Streets & Waterfront Promenades (all unified in 4 spatial cells -> 4 meshes!)
	# West Main Avenue Z=0 connecting flush to Qingxi East Ave at local X=-110 (world X=110)!
	batcher.add_box(terrain, Vector3(-61.75, 0.035, 0.0), Vector3(100.5, 0.08, 8.2), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# East Main Avenue Z=0 continuing to East expansion road milepost (local X=+110)
	batcher.add_box(terrain, Vector3(60.75, 0.035, 0.0), Vector3(98.5, 0.08, 8.2), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# West Water Street Promenade (local X in [-27.2, -13.0], world X in [192.8, 207.0], Z in [-110, +110])
	batcher.add_box(terrain, Vector3(-20.1, 0.04, 0.0), Vector3(14.2, 0.09, 220.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# East Water Street Promenade (local X in [+13.0, +24.2], world X in [233.0, 244.2], Z in [-110, +110])
	batcher.add_box(terrain, Vector3(18.6, 0.04, 0.0), Vector3(11.2, 0.09, 220.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# Canal-edge carved coping curbs merged cleanly into (-1,0) & (0,0)
	batcher.add_box(terrain, Vector3(-13.25, 0.14, 0.0), Vector3(1.10, 0.24, 220.0), mat_coping_legacy, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(terrain, Vector3(13.25, 0.14, 0.0), Vector3(1.10, 0.24, 220.0), mat_coping_legacy, Vector3.ZERO, false, 1, false, true)
	# Unified Pawnshop + Teahouse Forecourt Bluestone Plaza spanning Z in [-13.5, +14.5] (cell (-1,0) -> 0 extra meshes!)
	batcher.add_box(terrain, Vector3(-36.0, 0.04, 0.5), Vector3(18.0, 0.08, 28.0), mat_bluestone, Vector3.ZERO, false, 1, false, true)
	# Sculpted Jiangnan bluestone avenue curbs bordering West & East Main Roads (extended flush past Qingxi border X=94 -> ZERO mid-frame step cut in ch1_00!)
	var mat_curb := batcher.get_world_mat("jiangnan_plinth_curb", 1.8, Color(0.68, 0.71, 0.69), 1.18, 0.016, 0.34, 0.38)
	var curb_bm := BoxMesh.new()
	curb_bm.size = Vector3.ONE
	var curb_xfs: Array[Transform3D] = []
	for cz_road: float in [-4.22, 4.22]:
		curb_xfs.append(Transform3D(Basis.from_scale(Vector3(80.0, 0.16, 0.42)), Vector3(-86.0, 0.09, cz_road)))
		curb_xfs.append(Transform3D(Basis.from_scale(Vector3(84.0, 0.16, 0.42)), Vector3(67.0, 0.09, cz_road)))
	_add_single_mm(terrain, "YanyuRoadCurbs_MM", curb_bm, curb_xfs, mat_curb, false)

	# 5. Emerald Animated Yanyu Canal Water Plane (1 MeshInstance3D, Layer 3 immune to Layer-1 decals!)
	var water_mi := MeshInstance3D.new()
	water_mi.name = "YanyuEmeraldCanal"
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(29.0, 260.0)
	water_mi.mesh = wpm
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/wuxia_water_emerald.gdshader")
	wmat.set_shader_parameter("refl_soften", 1.0 if WuxiaChineseBuildingKit.ART_POLISH else 0.0)
	wmat.set_shader_parameter("canal_center_x", Blueprint.CANAL_CENTER_X)
	wmat.set_shader_parameter("canal_center_z", 0.0)
	wmat.set_shader_parameter("canal_half_width", Blueprint.CANAL_HALF_W)
	wmat.set_shader_parameter("canal_axis_x", 0.0)
	wmat.set_shader_parameter("sluice_indoor", 0.0)
	wmat.set_shader_parameter("flower_boat_refl", 1.0)
	water_mi.material_override = wmat
	water_mi.position = Vector3(0.0, Blueprint.WATER_Y, 0.0)
	water_mi.layers = 4
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(water_mi)

	# 6. Damp Jiangnan Misty Flagstone Rain Puddles, Carved Street-Center Spine & Mossy Curb Accents (2 MultiMeshes -> 0 MeshInstance3D bloat!)
	var st_pud := SurfaceTool.new()
	st_pud.begin(Mesh.PRIMITIVE_TRIANGLES)
	var psegs := 10
	for pi in range(psegs):
		var a0: float = float(pi) / float(psegs) * TAU
		var a1: float = float(pi + 1) / float(psegs) * TAU
		var r0: float = 0.85 + 0.16 * sin(a0 * 3.0 + 0.5)
		var r1: float = 0.85 + 0.16 * sin(a1 * 3.0 + 0.5)
		st_pud.set_normal(Vector3.UP)
		st_pud.set_uv(Vector2(0.5, 0.5)); st_pud.add_vertex(Vector3(0.0, 0.0, 0.0))
		st_pud.set_uv(Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)); st_pud.add_vertex(Vector3(cos(a1) * r1, 0.0, sin(a1) * r1))
		st_pud.set_uv(Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)); st_pud.add_vertex(Vector3(cos(a0) * r0, 0.0, sin(a0) * r0))
	var puddle_mesh := st_pud.commit()
	var mat_puddle := StandardMaterial3D.new()
	mat_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_puddle.albedo_color = Color(0.14, 0.21, 0.24, 0.44)
	mat_puddle.roughness = 0.06
	mat_puddle.metallic = 0.16
	mat_puddle.metallic_specular = 0.92
	mat_puddle.emission_enabled = true
	mat_puddle.emission = Color(0.24, 0.30, 0.34)
	mat_puddle.emission_energy_multiplier = 0.18
	var pud_xfs: Array[Transform3D] = []
	for pp_s in [
		[Vector3(-37.5, 0.088, -3.2), Vector3(2.4, 1.0, 1.5), 18.0],
		[Vector3(-32.2, 0.088, -5.0), Vector3(2.8, 1.0, 1.7), -24.0],
		[Vector3(-27.4, 0.088, -1.8), Vector3(3.1, 1.0, 1.8), 12.0],
		[Vector3(-23.5, 0.088, 1.4), Vector3(2.6, 1.0, 1.6), -32.0],
		[Vector3(-31.0, 0.088, 4.2), Vector3(2.9, 1.0, 1.5), 26.0],
		[Vector3(-36.2, 0.088, 3.8), Vector3(2.2, 1.0, 1.4), -14.0],
		[Vector3(-18.2, 0.088, -3.5), Vector3(2.5, 1.0, 1.9), 42.0],
		[Vector3(-17.4, 0.088, 2.2), Vector3(2.3, 1.0, 1.6), -18.0],
		[Vector3(-24.8, 0.088, -10.8), Vector3(2.7, 1.0, 1.4), 8.0],
		[Vector3(-20.4, 0.088, 11.2), Vector3(2.6, 1.0, 1.5), -28.0],
		[Vector3(-42.0, 0.088, 1.2), Vector3(2.4, 1.0, 1.5), 20.0],
		[Vector3(18.5, 0.088, -4.2), Vector3(2.5, 1.0, 1.7), -15.0],
		[Vector3(17.8, 0.088, 5.4), Vector3(2.4, 1.0, 1.5), 22.0],
	]:
		var pa := pp_s as Array
		pud_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(float(pa[2]))).scaled(pa[1] as Vector3), pa[0] as Vector3))
	var pud_mmi := _add_single_mm(terrain, "YanyuWetPuddles_MM", puddle_mesh, pud_xfs, mat_puddle, false)
	pud_mmi.visibility_range_end = 74.0

	# 2026-12-04 地面方案 B 定稿：旧版大块绿苔垫片(YanyuMossPatches_MM)与截断地毯感条石(YanyuPlazaStoneRunners_MM)已移除，
	# 铺装地面上的苔痕改由 wuxia_world_relief.gdshader 的 ground_style_mode=2（仅铺装材质）在砖缝/墙根/水岸局部生成。


static func _build_bridges_and_gangways(parent: Node3D, batcher: Batcher) -> void:
	var broot := Node3D.new()
	broot.name = "YanyuBridgesAndGangways"
	parent.add_child(broot)

	var mat_stone := batcher.get_world_mat("jiangnan_bluestone", 1.8, Color(0.76, 0.79, 0.77), 1.18, 0.018, 0.30, 0.40)
	var mat_rail := batcher.get_world_mat("jiangnan_plinth_curb", 1.5, Color(0.66, 0.70, 0.68), 1.16, 0.015, 0.32, 0.38)
	var mat_wood := batcher.get_world_mat("interior_wood_wall", 1.8, Color(0.54, 0.36, 0.24), 1.10, 0.0, 0.38, 0.34)
	var mat_iron := batcher.get_iron_mat(Color(0.32, 0.36, 0.42), 1.1, 0.78, 0.36)

	for b: Dictionary in Blueprint.get_bridges():
		var bid: String = str(b["id"])
		var bz: float = float(b["z"])
		var x0: float = float(b["x_start"])
		var x1: float = float(b["x_end"])
		var bw: float = float(b["width"])
		var ah: float = float(b["arch_h"])
		var kind: String = str(b.get("kind", "stone_arch"))

		var col_body := StaticBody3D.new()
		col_body.name = "BridgeDeck_%s" % bid
		col_body.collision_layer = 1
		col_body.collision_mask = 0
		broot.add_child(col_body)

		if kind == "gangway":
			# Smooth inclined timber boarding gangway connecting West/East canal bank directly to Flower Boat 1F deck!
			var y0: float = float(b.get("y_start", 0.06))
			var y1: float = float(b.get("y_end", 0.32))
			var dx: float = x1 - x0
			var dy: float = y1 - y0
			var glen: float = sqrt(dx * dx + dy * dy) + 0.35
			var mid_x: float = (x0 + x1) * 0.5
			var mid_y: float = (y0 + y1) * 0.5
			var rz_rad: float = atan2(dy, dx)
			var rz_deg: float = rad_to_deg(rz_rad)

			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(glen, 0.28, bw)
			cs.shape = bs
			cs.position = Vector3(mid_x, mid_y - 0.14, bz)
			cs.rotation.z = rz_rad
			col_body.add_child(cs)

			batcher.add_box(broot, Vector3(mid_x, mid_y - 0.12, bz), Vector3(glen, 0.24, bw), mat_wood, Vector3(0.0, 0.0, rz_deg), false, 1, false, true)
			# Carved crimson-wood gangway guardrails cleanly inset from boat hull walls (ZERO rail poke-through into hull!)
			var r_x0: float = x0 + 0.35
			var r_x1: float = x1 - 0.35
			var r_mid_x: float = (r_x0 + r_x1) * 0.5
			var r_len: float = maxf(1.2, absf(r_x1 - r_x0))
			for side_z: float in [-bw * 0.5 + 0.14, bw * 0.5 - 0.14]:
				batcher.add_box(broot, Vector3(r_mid_x, mid_y + 0.52, bz + side_z), Vector3(r_len, 0.11, 0.12), mat_wood, Vector3(0.0, 0.0, rz_deg), true, 1, false, true)
				batcher.add_box(broot, Vector3(r_mid_x, mid_y + 0.26, bz + side_z), Vector3(r_len, 0.07, 0.08), mat_wood, Vector3(0.0, 0.0, rz_deg), false, 1, false, true)
				for px_g: float in [r_x0 + 0.15, r_mid_x, r_x1 - 0.15]:
					batcher.add_box(broot, Vector3(px_g, mid_y - 0.15, bz + side_z), Vector3(0.18, 1.55, 0.18), mat_wood, Vector3.ZERO, false, 1, false, true)
		else:
			# North Stone Arch Bridge (Z=-44) & South Watergate Iron Bridge (Z=+44):
			# Merge bridge deck + balustrades + stone piers into 1 multi-surface MultiMeshInstance3D (0 extra MeshInstance3Ds!)
			var segs: int = 11
			var st_deck := SurfaceTool.new()
			st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
			var st_rail := SurfaceTool.new()
			st_rail.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(segs):
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				var xa: float = lerpf(x0, x1, t0)
				var xb: float = lerpf(x0, x1, t1)
				var ya: float = 0.06 + sin(t0 * PI) * ah
				var yb: float = 0.06 + sin(t1 * PI) * ah
				var dx: float = xb - xa
				var dy: float = yb - ya
				var seg_len: float = sqrt(dx * dx + dy * dy) + 0.18
				var mid_x: float = (xa + xb) * 0.5
				var mid_y: float = (ya + yb) * 0.5
				var rot_z_rad: float = atan2(dy, dx)

				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(seg_len, 0.30, bw)
				cs.shape = bs
				cs.position = Vector3(mid_x, mid_y - 0.15, bz)
				cs.rotation.z = rot_z_rad
				col_body.add_child(cs)

				var seg_xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), rot_z_rad), Vector3(mid_x, mid_y - 0.18, bz))
				_append_box(st_deck, seg_xf, Vector3(seg_len, 0.36, bw))
				for side_z: float in [-bw * 0.5 + 0.18, bw * 0.5 - 0.18]:
					var r_xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), rot_z_rad), Vector3(mid_x, mid_y + 0.44, bz + side_z))
					_append_box(st_rail, r_xf, Vector3(seg_len, 0.80, 0.24))
					var rcs := CollisionShape3D.new()
					var rbs := BoxShape3D.new()
					rbs.size = Vector3(seg_len, 0.80, 0.24)
					rcs.shape = rbs
					rcs.position = Vector3(mid_x, mid_y + 0.44, bz + side_z)
					rcs.rotation.z = rot_z_rad
					col_body.add_child(rcs)
			# Bridge stone piers anchored into riverbed + shore approach aprons
			for px_p: float in [-6.0, 6.0]:
				_append_box(st_rail, Transform3D(Basis.IDENTITY, Vector3(px_p, -1.0, bz)), Vector3(1.25, 2.55, bw + 0.45))
			for ap_x: float in [-19.5, 18.0]:
				_append_box(st_deck, Transform3D(Basis.IDENTITY, Vector3(ap_x, 0.045, bz)), Vector3(15.0, 0.10, 6.4))

			st_deck.generate_tangents()
			st_rail.generate_tangents()
			var am := ArrayMesh.new()
			st_deck.commit(am)
			am.surface_set_material(0, mat_stone)
			st_rail.commit(am)
			am.surface_set_material(1, mat_iron if kind == "iron_sluice" else mat_rail)
			_add_single_mm(broot, "BridgeMM_%s" % bid, am, [Transform3D.IDENTITY], null, true)


static func _append_lantern_spindle(st: SurfaceTool, center: Vector3, r_mid: float, h: float, segs: int = 8) -> void:
	# Sculpted 3-tier octagonal Chinese silk palace lantern globe (ZERO blocky cube silhouette!)
	var rings := [
		[-h * 0.50, r_mid * 0.58],
		[-h * 0.24, r_mid * 0.96],
		[0.0, r_mid * 1.04],
		[h * 0.24, r_mid * 0.96],
		[h * 0.50, r_mid * 0.58],
	]
	for ri in range(rings.size() - 1):
		var y0: float = float((rings[ri] as Array)[0])
		var r0: float = float((rings[ri] as Array)[1])
		var y1: float = float((rings[ri + 1] as Array)[0])
		var r1: float = float((rings[ri + 1] as Array)[1])
		var v0: float = float(ri) / float(rings.size() - 1)
		var v1: float = float(ri + 1) / float(rings.size() - 1)
		for si in range(segs):
			var a0: float = float(si) / float(segs) * TAU
			var a1: float = float(si + 1) / float(segs) * TAU
			var ca0 := cos(a0); var sa0 := sin(a0)
			var ca1 := cos(a1); var sa1 := sin(a1)
			var p00 := center + Vector3(ca0 * r0, y0, sa0 * r0)
			var p10 := center + Vector3(ca1 * r0, y0, sa1 * r0)
			var p01 := center + Vector3(ca0 * r1, y1, sa0 * r1)
			var p11 := center + Vector3(ca1 * r1, y1, sa1 * r1)
			var n0 := Vector3(ca0, (y0 / maxf(h, 0.1)) * 0.45, sa0).normalized()
			var n1 := Vector3(ca1, (y1 / maxf(h, 0.1)) * 0.45, sa1).normalized()
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			# Clockwise from outside (Godot front face); the old order rendered the globe inside-out.
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)


static func _add_lantern_glow_mark(parent: Node3D, local_pos: Vector3) -> void:
	var mk := Marker3D.new()
	mk.position = local_pos
	mk.add_to_group("wuxia_lantern_glow")
	parent.add_child(mk)


static func _build_lantern_corridors_and_props(
	parent: Node3D,
	batcher: Batcher,
	boats_out: Array,
	lantern_lights_out: Array,
	alt_labels_out: Array,
	font_body: Font,
	connected_edges: Array
) -> void:
	var props := Node3D.new()
	props.name = "YanyuWaterStreetProps"
	parent.add_child(props)

	var mat_crimson := batcher.get_world_mat("jiangnan_crimson_pillar", 1.6, Color(0.76, 0.22, 0.16), 1.05, 0.0, 0.42, 0.30)
	var mat_walnut_st := batcher.get_world_mat("interior_wood_wall", 1.6, Color(0.46, 0.31, 0.21), 1.06, 0.0, 0.40, 0.34)
	var mat_slate := batcher.get_world_mat("jiangnan_slate_tile", 1.8, Color(0.32, 0.39, 0.44), 1.16, 0.014, 0.36, 0.38)
	var mat_stone := batcher.get_world_mat("jiangnan_embankment_stone", 1.6, Color(0.64, 0.68, 0.66), 1.16, 0.015, 0.34, 0.36)
	var mat_iron_wire := batcher.get_iron_mat(Color(0.18, 0.20, 0.23), 1.0, 0.70, 0.42)
	var mat_lantern_red := batcher.get_solid_mat(Color(0.74, 0.11, 0.08), 0.48, Color(0.90, 0.19, 0.06), 0.54)
	var mat_gold := batcher.get_solid_mat(Color(0.68, 0.52, 0.24), 0.40, Color.BLACK, 0.0, 0.44)
	var mat_tassel := batcher.get_solid_mat(Color(0.72, 0.10, 0.09), 0.62)

	# 1. Authentic Elevated Jiangnan Carved Crimson Lantern Posts (4.85m tall, sculpted 4-slope upturned pavilion cap -> NEVER obscures hero heads!)
	var st_p_stone := SurfaceTool.new(); st_p_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_p_stone, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.0)), Vector3(0.56, 0.36, 0.56))
	_append_box(st_p_stone, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), Vector3(0.42, 0.14, 0.42))
	# Sculpted 4-slope upturned Jiangnan miniature hipped pavilion tile cap (replaces crude flat top boxes!)
	_append_box(st_p_stone, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(-22.0)), Vector3(0.24, 4.78, 0.0)), Vector3(0.58, 0.08, 0.64))
	_append_box(st_p_stone, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(22.0)), Vector3(-0.24, 4.78, 0.0)), Vector3(0.58, 0.08, 0.64))
	_append_box(st_p_stone, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(22.0)), Vector3(0.0, 4.78, 0.24)), Vector3(0.64, 0.08, 0.58))
	_append_box(st_p_stone, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-22.0)), Vector3(0.0, 4.78, -0.24)), Vector3(0.64, 0.08, 0.58))
	_append_box(st_p_stone, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.94, 0.0)), Vector3(0.22, 0.16, 0.22))
	_append_box(st_p_stone, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.08, 0.0)), Vector3(0.10, 0.14, 0.10))
	st_p_stone.generate_tangents()

	var st_p_wood := SurfaceTool.new(); st_p_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_p_wood, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.58, 0.0)), Vector3(0.20, 4.25, 0.20))
	_append_box(st_p_wood, Transform3D(Basis.IDENTITY, Vector3(0.46, 4.44, 0.0)), Vector3(1.16, 0.13, 0.13))
	_append_box(st_p_wood, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(40.0)), Vector3(0.32, 4.08, 0.0)), Vector3(0.72, 0.09, 0.09))
	_append_box(st_p_wood, Transform3D(Basis.IDENTITY, Vector3(0.88, 4.26, 0.0)), Vector3(0.30, 0.07, 0.30))
	_append_box(st_p_wood, Transform3D(Basis.IDENTITY, Vector3(0.88, 3.60, 0.0)), Vector3(0.26, 0.07, 0.26))
	_append_box(st_p_wood, Transform3D(Basis.IDENTITY, Vector3(0.88, 3.38, 0.0)), Vector3(0.06, 0.34, 0.06))
	st_p_wood.generate_tangents()

	var st_p_lan := SurfaceTool.new(); st_p_lan.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_lantern_spindle(st_p_lan, Vector3(0.88, 3.92, 0.0), 0.21, 0.56, 8)
	st_p_lan.generate_tangents()

	var post_mesh := ArrayMesh.new()
	st_p_stone.commit(post_mesh); post_mesh.surface_set_material(0, mat_slate)
	st_p_wood.commit(post_mesh); post_mesh.surface_set_material(1, mat_crimson)
	st_p_lan.commit(post_mesh); post_mesh.surface_set_material(2, mat_lantern_red)

	var post_xfs: Array[Transform3D] = []
	# West Main Avenue flanking crimson lantern posts (strictly clear of stalls & ch1_01 hero sightline!)
	for px_w: float in [-98.0, -84.0, -72.0, -58.0, -46.0]:
		post_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(px_w, 0.04, -4.55)))
		post_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(px_w, 0.04, 4.55)))
	# East Main Avenue flanking lantern posts
	for px_e: float in [34.0, 48.0, 62.0, 78.0]:
		post_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(px_e, 0.04, -4.55)))
		post_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(px_e, 0.04, 4.55)))
	# West & East Canal Waterfront Promenade lantern posts (clear of widened 26m canal, gangways, stalls & watergate camera!)
	for pz_c: float in [-34.0, -24.0, -14.0, -6.5, 6.5, 15.0, 26.0, 35.0]:
		post_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)), Vector3(-14.2, 0.04, pz_c)))
		post_xfs.append(Transform3D(Basis.IDENTITY, Vector3(14.2, 0.04, pz_c)))
	# West Water Street inner lantern posts (cleanly framing stalls without blocking hero path!)
	for pz_w2: float in [-28.0, -10.8, 11.2, 24.5]:
		post_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-25.8, 0.04, pz_w2)))
	# Dedicated paired anchor posts at X=-23.4 & -14.2 for the 2 West Water Street cross-street festoons (9.2m span -> ZERO floating bars!)
	for fz_pair: float in [-14.0, 15.0]:
		post_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-23.4, 0.04, fz_pair)))
	# 第六轮后：灯笼发光点（给水面/湿地面的灯笼暖光条倒影用，不渲染）。
	for pxf: Transform3D in post_xfs:
		_add_lantern_glow_mark(props, pxf * Vector3(0.88, 3.92, 0.0))
	var post_mmi := _add_single_mm(props, "WaterStreetLanternPosts_MM", post_mesh, post_xfs, null, false)
	post_mmi.visibility_range_end = 86.0
	post_mmi.visibility_range_end_margin = 6.0

	# 1b) Graceful Deep-Catenary Overhead Red-Silk Palace Lantern Festoons (deep 0.85m sag + visible drop cords + crimson tassels -> ZERO straight tanghulu skewers!)
	var st_f_wire := SurfaceTool.new(); st_f_wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_f_lan := SurfaceTool.new(); st_f_lan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_f_tas := SurfaceTool.new(); st_f_tas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f_span: float = 9.2
	var f_segs: int = 10
	for fi in range(f_segs):
		var t0: float = float(fi) / float(f_segs)
		var t1: float = float(fi + 1) / float(f_segs)
		var fx0: float = lerpf(-f_span * 0.5, f_span * 0.5, t0)
		var fx1: float = lerpf(-f_span * 0.5, f_span * 0.5, t1)
		var fy0: float = 4.96 - sin(t0 * PI) * 0.85
		var fy1: float = 4.96 - sin(t1 * PI) * 0.85
		var fdx: float = fx1 - fx0; var fdy: float = fy1 - fy0
		var flen: float = sqrt(fdx * fdx + fdy * fdy) + 0.05
		var fang: float = atan2(fdy, fdx)
		_append_box(st_f_wire, Transform3D(Basis(Vector3.FORWARD, fang), Vector3((fx0 + fx1) * 0.5, (fy0 + fy1) * 0.5, 0.0)), Vector3(flen, 0.055, 0.055))
	var fest_lxs: Array[float] = [-3.05, -1.02, 1.02, 3.05]
	for li_f in range(fest_lxs.size()):
		var lx_f: float = fest_lxs[li_f]
		var lt: float = (lx_f + f_span * 0.5) / f_span
		var ly_wire: float = 4.96 - sin(lt * PI) * 0.85
		var drop_h: float = 0.28 + (0.09 if (li_f == 1 or li_f == 2) else 0.0)
		var ly_c: float = ly_wire - drop_h - 0.26
		# Visible vertical iron drop cord connecting cable to elongated palace lantern cap
		_append_box(st_f_wire, Transform3D(Basis.IDENTITY, Vector3(lx_f, ly_wire - drop_h * 0.5, 0.0)), Vector3(0.038, drop_h + 0.06, 0.038))
		_append_lantern_spindle(st_f_lan, Vector3(lx_f, ly_c, 0.0), 0.165, 0.50, 8)
		_append_box(st_f_wire, Transform3D(Basis.IDENTITY, Vector3(lx_f, ly_c + 0.26, 0.0)), Vector3(0.24, 0.065, 0.24))
		_append_box(st_f_wire, Transform3D(Basis.IDENTITY, Vector3(lx_f, ly_c - 0.26, 0.0)), Vector3(0.21, 0.065, 0.21))
		_append_box(st_f_tas, Transform3D(Basis.IDENTITY, Vector3(lx_f, ly_c - 0.44, 0.0)), Vector3(0.055, 0.30, 0.055))
	st_f_wire.generate_tangents(); st_f_lan.generate_tangents(); st_f_tas.generate_tangents()
	var festoon_mesh := ArrayMesh.new()
	st_f_wire.commit(festoon_mesh); festoon_mesh.surface_set_material(0, mat_iron_wire)
	st_f_lan.commit(festoon_mesh); festoon_mesh.surface_set_material(1, mat_lantern_red)
	st_f_tas.commit(festoon_mesh); festoon_mesh.surface_set_material(2, mat_tassel)

	var festoon_xfs: Array[Transform3D] = []
	# Pole-to-pole across West/East Ave (removed awkward -40.0 foreground cut across ch1_01 left edge!) & West Water St!
	for fcx: float in [-84.0, -58.0, -46.0, 48.0, 78.0]:
		festoon_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(fcx, 0.04, 0.0)))
	for fcz: float in [-14.0, 15.0]:
		festoon_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-18.8, 0.04, fcz)))
	for fxf: Transform3D in festoon_xfs:
		for li_g in range(fest_lxs.size()):
			var lt_g: float = (fest_lxs[li_g] + f_span * 0.5) / f_span
			var ly_g: float = 4.96 - sin(lt_g * PI) * 0.85 - (0.28 + (0.09 if (li_g == 1 or li_g == 2) else 0.0)) - 0.26
			_add_lantern_glow_mark(props, fxf * Vector3(fest_lxs[li_g], ly_g, 0.0))
	var fest_mmi := _add_single_mm(props, "RedLanternFestoons_MM", festoon_mesh, festoon_xfs, null, false)
	fest_mmi.visibility_range_end = 82.0
	fest_mmi.visibility_range_end_margin = 6.0
	var _unused_gt := mat_gold

	# 6 Warm amber OmniLight3Ds beneath key focal points (tight distance-fade for 108+ FPS!)
	var light_pts: Array[Vector3] = [
		Vector3(-92.0, 4.0, 0.0), Vector3(-46.0, 4.0, 0.0),
		Vector3(-18.5, 4.0, 0.0), Vector3(-18.5, 4.0, -16.0),
		Vector3(17.8, 4.0, 0.0), Vector3(0.0, 3.6, -44.0),
	]
	for li in range(light_pts.size()):
		var pl := OmniLight3D.new()
		pl.name = "YanyuCorridorLight_%d" % li
		pl.light_color = Color(1.0, 0.62, 0.30)
		pl.light_energy = 0.90
		pl.omni_range = 11.0
		pl.omni_attenuation = 1.30
		pl.distance_fade_enabled = true
		pl.distance_fade_begin = 24.0
		pl.distance_fade_length = 6.0
		pl.shadow_enabled = false
		pl.position = light_pts[li]
		props.add_child(pl)
		lantern_lights_out.append(pl)

	# 2. Iconic West Arrival Paifang (ch1_00 vista!) & Main Street Paifangs (cast_shadow=false & spatially split -> saves 80k+ shadow tris!)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuPaifang_Arr", "res://assets/models/wuxia_paifang.glb", [
		{"pos": Vector3(-92.0, 0.06, 0.0), "rot_y": 90.0, "scl": Vector3(1.18, 1.15, 1.12)},
	], Vector3.ZERO, false, false, 0.14, false, 82.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuPaifang_Main", "res://assets/models/wuxia_paifang.glb", [
		{"pos": Vector3(-50.0, 0.06, 0.0), "rot_y": 90.0, "scl": Vector3(1.14, 1.12, 1.10)},
		{"pos": Vector3(64.0, 0.06, 0.0), "rot_y": 90.0, "scl": Vector3(1.14, 1.12, 1.10)},
	], Vector3.ZERO, false, false, 0.14, false, 86.0)
	for pf_x: float in [-92.0, -50.0, 64.0]:
		for pf_z: float in [-4.3, 4.3]:
			var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.6, 5.2, 1.6)
			cs.shape = bs; cs.position = Vector3(pf_x, 2.6, pf_z); sb.add_child(cs); props.add_child(sb)
	alt_labels_out.append({"pos": Blueprint.CHUNK_ORIGIN + Vector3(-92.0, 5.6, 0.0), "text": "烟雨画舫渡 · 运河水街牌坊"})
	# Carved gilded calligraphy signboard on East Boundary Arrival Paifang (fixes blank main plaque in ch1_00!)
	var pf_plaque_lbl := Label3D.new()
	pf_plaque_lbl.name = "YanyuArrivalPaifangPlaque"
	pf_plaque_lbl.text = "烟 雨 画 舫 渡"
	pf_plaque_lbl.font_size = 56
	pf_plaque_lbl.pixel_size = 0.0082
	pf_plaque_lbl.modulate = Color(0.96, 0.84, 0.44)
	pf_plaque_lbl.outline_size = 10
	pf_plaque_lbl.outline_modulate = Color(0.08, 0.05, 0.03)
	if font_body != null:
		pf_plaque_lbl.font = font_body
	pf_plaque_lbl.position = Vector3(-92.34, 4.78, 0.0)
	pf_plaque_lbl.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	props.add_child(pf_plaque_lbl)

	# 3. Moored Bobbing Wupeng Boats & Timber Wharf Piers along Yanyu Canal (MultiMesh -> 0 MeshInstance3Ds!)
	var pier_insts: Array = [
		{"pos": Vector3(-11.9, -0.44, -22.0), "rot_y": 180.0, "scl": Vector3(1.06, 0.96, 1.10)},
		{"pos": Vector3(-11.9, -0.44, 22.0), "rot_y": 180.0, "scl": Vector3(1.06, 0.96, 1.10)},
		{"pos": Vector3(11.9, -0.44, -22.0), "rot_y": 0.0, "scl": Vector3(1.06, 0.96, 1.10)},
		{"pos": Vector3(11.9, -0.44, 26.0), "rot_y": 0.0, "scl": Vector3(1.06, 0.96, 1.10)},
	]
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuWharfPiers", "res://assets/models/props/wuxia_wharf_pier.glb", pier_insts, Vector3.ZERO, false, false, 0.14, false, 86.0)

	var boat_holder := Node3D.new()
	boat_holder.name = "YanyuBobbingBoats"
	boat_holder.position = Vector3(0.0, -0.46, 0.0)
	props.add_child(boat_holder)
	var boat_insts: Array = [
		{"pos": Vector3(-7.6, 0.0, -22.0), "rot_y": 176.0, "scl": Vector3(0.86, 0.86, 0.86)},
		{"pos": Vector3(7.6, 0.0, -24.0), "rot_y": 8.0, "scl": Vector3(0.84, 0.84, 0.84)},
		{"pos": Vector3(-7.4, 0.0, 22.0), "rot_y": 184.0, "scl": Vector3(0.86, 0.86, 0.86)},
		{"pos": Vector3(7.4, 0.0, 26.0), "rot_y": -6.0, "scl": Vector3(0.84, 0.84, 0.84)},
		{"pos": Vector3(-7.0, 0.0, -58.0), "rot_y": 172.0, "scl": Vector3(0.82, 0.82, 0.82)},
		{"pos": Vector3(6.8, 0.0, -64.0), "rot_y": 12.0, "scl": Vector3(0.82, 0.82, 0.82)},
		{"pos": Vector3(-7.2, 0.0, 58.0), "rot_y": 186.0, "scl": Vector3(0.84, 0.84, 0.84)},
		{"pos": Vector3(7.0, 0.0, 68.0), "rot_y": -10.0, "scl": Vector3(0.82, 0.82, 0.82)},
	]
	QingxiBuilder._spawn_glb_multimesh(boat_holder, "YanyuWupengBoats", "res://assets/models/wuxia_dock_boat.glb", boat_insts, Vector3.ZERO, false, false, 0.14, false, 92.0)
	boats_out.append({"node": boat_holder, "base_y": -0.46, "phase": 0.9})

	# 4. Floating Emerald Lotus Pads & Pink-White Lotus Blossoms on Calm Canal Edges
	_build_canal_lotus_pond(props, batcher)

	# 5. Spatially Split Arrival-Road Props (ch1_00 foreground!) & Water-Street Props (ch1_01) with distance culling for 108+ FPS!
	# 5a) West Arrival Boundary Foreground Props (visible right beside X=110..128 in ch1_00; culled in ch1_01!)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrTeaTables", "res://assets/models/props/wuxia_tea_table.glb", [
		{"pos": Vector3(-103.5, 0.06, 7.6), "rot_y": 18.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(-86.5, 0.06, -7.2), "rot_y": -15.0, "scl": Vector3(1.04, 1.04, 1.04)},
	], Vector3(1.5, 0.9, 1.5), false, false, 0.14, false, 68.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrStoneWells", "res://assets/models/props/wuxia_stone_well.glb", [
		{"pos": Vector3(-103.0, 0.06, -7.8), "rot_y": 22.0, "scl": Vector3(1.05, 1.05, 1.05)},
	], Vector3(1.6, 1.2, 1.6), false, false, 0.14, false, 68.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrWineJars", "res://assets/models/props/wuxia_wine_jar.glb", [
		{"pos": Vector3(-105.0, 0.06, 6.2), "rot_y": 24.0, "scl": Vector3(0.96, 0.96, 0.96)},
		{"pos": Vector3(-104.2, 0.06, 5.7), "rot_y": -32.0, "scl": Vector3(0.85, 0.85, 0.85)},
		{"pos": Vector3(-95.0, 0.06, -6.4), "rot_y": 14.0, "scl": Vector3(0.94, 0.94, 0.94)},
	], Vector3.ZERO, false, false, 0.14, false, 66.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrCourtyardWalls", "res://assets/models/props/wuxia_courtyard_wall.glb", [
		{"pos": Vector3(-99.5, 0.06, -12.6), "rot_y": 0.0, "scl": Vector3(1.12, 1.04, 1.04)},
		{"pos": Vector3(-99.5, 0.06, 12.6), "rot_y": 180.0, "scl": Vector3(1.12, 1.04, 1.04)},
		{"pos": Vector3(-84.0, 0.06, -14.5), "rot_y": 0.0, "scl": Vector3(1.12, 1.05, 1.05)},
		{"pos": Vector3(-84.0, 0.06, 14.5), "rot_y": 180.0, "scl": Vector3(1.12, 1.05, 1.05)},
	], Vector3(5.6, 2.4, 0.7), false, false, 0.14, false, 72.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrStoneLanterns", "res://assets/models/wuxia_lantern_post.glb", [
		{"pos": Vector3(-96.0, 0.06, -5.2), "rot_y": 0.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(-96.0, 0.06, 5.2), "rot_y": 180.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(-88.0, 0.06, -5.2), "rot_y": 0.0, "scl": Vector3(1.02, 1.02, 1.02)},
		{"pos": Vector3(-88.0, 0.06, 5.2), "rot_y": 180.0, "scl": Vector3(1.02, 1.02, 1.02)},
	], Vector3.ZERO, false, false, 0.14, false, 68.0)

	# 5b) Rich Layered Jiangnan Water-Street & Plaza Market Life Props (ch1_01 / ch1_07b, 100% clear of hero walk corridor local X[-36..-28], Z[-3.8..+3.5] & Yin Jiuniang!)
	var stall_insts: Array = [
		{"pos": Vector3(-26.8, 0.06, -12.8), "rot_y": 90.0, "scl": Vector3(1.00, 1.00, 1.00)},
		{"pos": Vector3(-29.8, 0.06, -9.2), "rot_y": 0.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-22.6, 0.06, 5.4), "rot_y": -115.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-31.2, 0.06, 8.0), "rot_y": 168.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-25.8, 0.06, 11.4), "rot_y": 90.0, "scl": Vector3(1.00, 1.00, 1.00)},
		{"pos": Vector3(21.8, 0.06, -8.5), "rot_y": -90.0, "scl": Vector3(1.00, 1.00, 1.00)},
		{"pos": Vector3(21.8, 0.06, 9.2), "rot_y": -90.0, "scl": Vector3(1.00, 1.00, 1.00)},
		{"pos": Vector3(-64.0, 0.06, -6.8), "rot_y": 0.0, "scl": Vector3(1.02, 1.02, 1.02)},
		{"pos": Vector3(-64.0, 0.06, 6.8), "rot_y": 180.0, "scl": Vector3(1.02, 1.02, 1.02)},
	]
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuMarketStalls", "res://assets/models/props/wuxia_market_stall.glb", stall_insts, Vector3(2.2, 2.0, 1.5), false, false, 0.14, false, 78.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuTeaTables", "res://assets/models/props/wuxia_tea_table.glb", [
		{"pos": Vector3(-42.0, 0.06, 8.6), "rot_y": -20.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-25.6, 0.06, -8.6), "rot_y": 18.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-26.4, 0.06, 6.4), "rot_y": -24.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-18.2, 0.06, 3.8), "rot_y": 32.0, "scl": Vector3(1.02, 1.02, 1.02)},
		{"pos": Vector3(-36.4, 0.06, 6.2), "rot_y": 12.0, "scl": Vector3(1.02, 1.02, 1.02)},
		{"pos": Vector3(-31.5, 0.06, 12.6), "rot_y": 12.0, "scl": Vector3(1.02, 1.02, 1.02)},
		{"pos": Vector3(-24.2, 0.06, 17.5), "rot_y": 35.0, "scl": Vector3(1.02, 1.02, 1.02)},
	], Vector3(1.5, 0.9, 1.5), false, false, 0.14, false, 72.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuStreetWineJars", "res://assets/models/props/wuxia_wine_jar.glb", [
		{"pos": Vector3(-43.5, 0.06, -11.5), "rot_y": 14.0, "scl": Vector3(0.96, 0.96, 0.96)},
		{"pos": Vector3(-32.2, 0.06, -8.8), "rot_y": 24.0, "scl": Vector3(0.95, 0.95, 0.95)},
		{"pos": Vector3(-31.5, 0.06, -8.3), "rot_y": -18.0, "scl": Vector3(0.84, 0.84, 0.84)},
		{"pos": Vector3(-28.4, 0.06, -10.4), "rot_y": 42.0, "scl": Vector3(0.92, 0.92, 0.92)},
		{"pos": Vector3(-24.2, 0.06, 5.2), "rot_y": -18.0, "scl": Vector3(0.94, 0.94, 0.94)},
		{"pos": Vector3(-23.6, 0.06, 5.8), "rot_y": 36.0, "scl": Vector3(0.84, 0.84, 0.84)},
		{"pos": Vector3(-16.4, 0.06, 5.2), "rot_y": -32.0, "scl": Vector3(0.92, 0.92, 0.92)},
		{"pos": Vector3(-14.0, 0.06, -10.4), "rot_y": 28.0, "scl": Vector3(0.95, 0.95, 0.95)},
		{"pos": Vector3(-14.2, 0.06, 11.4), "rot_y": -44.0, "scl": Vector3(0.92, 0.92, 0.92)},
	], Vector3.ZERO, false, false, 0.14, false, 70.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuStoneWells", "res://assets/models/props/wuxia_stone_well.glb", [
		{"pos": Vector3(-41.5, 0.06, -8.5), "rot_y": 18.0, "scl": Vector3(1.04, 1.04, 1.04)},
	], Vector3(1.6, 1.2, 1.6), false, false, 0.14, false, 72.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuStoneLanterns", "res://assets/models/wuxia_lantern_post.glb", [
		{"pos": Vector3(-15.0, 0.06, -3.6), "rot_y": 90.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-15.0, 0.06, 3.6), "rot_y": 90.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(15.0, 0.06, -3.6), "rot_y": -90.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(15.0, 0.06, 3.6), "rot_y": -90.0, "scl": Vector3(1.04, 1.04, 1.04)},
	], Vector3.ZERO, false, false, 0.14, false, 74.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuWineBanners", "res://assets/models/props/wuxia_wine_banner.glb", [
		{"pos": Vector3(-28.0, 0.06, -12.5), "rot_y": 0.0, "scl": Vector3(1.10, 1.10, 1.10)},
		{"pos": Vector3(-27.8, 0.06, -8.2), "rot_y": 14.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-21.2, 0.06, 6.4), "rot_y": -110.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-32.8, 0.06, 8.6), "rot_y": 165.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-28.0, 0.06, 14.5), "rot_y": 180.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(22.8, 0.06, -12.5), "rot_y": -90.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(22.8, 0.06, 11.0), "rot_y": -90.0, "scl": Vector3(1.08, 1.08, 1.08)},
	], Vector3.ZERO, false, false, 0.14, false, 76.0)

	QingxiBuilder._spawn_glb_multimesh(props, "YanyuCargoCrates", "res://assets/models/props/wuxia_cargo_crates.glb", [
		{"pos": Vector3(-33.0, 0.06, -9.8), "rot_y": 18.0, "scl": Vector3(1.10, 1.10, 1.10)},
		{"pos": Vector3(-16.2, 0.06, -11.0), "rot_y": -22.0, "scl": Vector3(1.12, 1.12, 1.12)},
		{"pos": Vector3(-16.0, 0.06, 6.4), "rot_y": 24.0, "scl": Vector3(1.12, 1.12, 1.12)},
		{"pos": Vector3(-28.4, 0.06, 8.6), "rot_y": -14.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-38.5, 0.06, 5.4), "rot_y": 16.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-15.4, 0.06, 26.5), "rot_y": 14.0, "scl": Vector3(1.10, 1.10, 1.10)},
		{"pos": Vector3(-15.6, 0.06, -26.5), "rot_y": -18.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(15.2, 0.06, 30.5), "rot_y": 22.0, "scl": Vector3(1.12, 1.12, 1.12)},
		{"pos": Vector3(21.5, 0.06, 52.5), "rot_y": -12.0, "scl": Vector3(1.12, 1.12, 1.12)},
	], Vector3(1.9, 1.2, 1.3), false, false, 0.14, false, 76.0)

	var bollard_insts: Array = []
	for bz_b: float in [-34.0, -26.0, -16.0, 16.0, 26.0, 34.0, 56.0, -56.0]:
		bollard_insts.append({"pos": Vector3(-13.7, 0.08, bz_b), "rot_y": 0.0, "scl": Vector3(0.95, 0.95, 0.95)})
		bollard_insts.append({"pos": Vector3(13.7, 0.08, bz_b), "rot_y": 0.0, "scl": Vector3(0.95, 0.95, 0.95)})
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuStoneBollards", "res://assets/models/props/wuxia_stone_bollard.glb", bollard_insts, Vector3.ZERO, false, false, 0.14, false, 74.0)

	# Spatially bucketed Outer Houses + Arrival Town-Edge Shops (framing ch1_00 East Boundary vista with immediate Yanyu tiled roofs & red lanterns!)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuOuterHouses_Arr", "res://assets/models/wuxia_house_a.glb", [
		{"pos": Vector3(-83.0, 0.0, -13.5), "rot_y": 0.0, "scl": Vector3(1.12, 1.12, 1.12)},
		{"pos": Vector3(-83.0, 0.0, 13.5), "rot_y": 180.0, "scl": Vector3(1.12, 1.12, 1.12)},
	], Vector3(8.0, 6.2, 6.8), false, false, 0.14, false, 86.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuArrShops_Vista", "res://assets/models/wuxia_shop.glb", [
		{"pos": Vector3(-73.0, 0.0, -11.2), "rot_y": 0.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(-73.0, 0.0, 11.2), "rot_y": 180.0, "scl": Vector3(1.06, 1.06, 1.06)},
	], Vector3(6.8, 5.4, 5.8), false, false, 0.14, false, 84.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuOuterHouses_West", "res://assets/models/wuxia_house_a.glb", [
		{"pos": Vector3(-62.0, 0.0, -26.0), "rot_y": 0.0, "scl": Vector3(1.15, 1.15, 1.15)},
		{"pos": Vector3(-62.0, 0.0, 26.0), "rot_y": 180.0, "scl": Vector3(1.15, 1.15, 1.15)},
	], Vector3(8.0, 6.2, 6.8), false, false, 0.14, false, 86.0)
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuOuterHouses_East", "res://assets/models/wuxia_house_a.glb", [
		{"pos": Vector3(68.0, 0.0, -36.0), "rot_y": 0.0, "scl": Vector3(1.15, 1.15, 1.15)},
		{"pos": Vector3(68.0, 0.0, 34.0), "rot_y": 180.0, "scl": Vector3(1.15, 1.15, 1.15)},
	], Vector3(8.0, 6.2, 6.8), false, false, 0.14, false, 88.0)

	var pav_insts: Array = [
		{"pos": Vector3(-16.0, 0.10, -56.0), "rot_y": 30.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(16.0, 0.10, -56.0), "rot_y": -30.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-16.0, 0.10, 58.0), "rot_y": 15.0, "scl": Vector3(1.04, 1.04, 1.04)},
	]
	QingxiBuilder._spawn_glb_multimesh(props, "YanyuPavilions", "res://assets/models/wuxia_pavilion.glb", pav_insts, Vector3(4.5, 4.8, 4.5), false, false, 0.14, false, 86.0)

	# 6. East / North / South Chunk Edge Sculpted Lantern Mileposts (NO duplicate West brick pillars or overlapping gold text at X=-102!)
	var st_mp_b := SurfaceTool.new(); st_mp_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_mp_b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.20, 0.0)), Vector3(1.04, 0.40, 1.04))
	_append_box(st_mp_b, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.28, 0.0)), Vector3(0.62, 1.76, 0.62))
	st_mp_b.generate_tangents()
	var st_mp_c := SurfaceTool.new(); st_mp_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_mp_c, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.74, 0.0)), Vector3(1.16, 0.22, 1.16))
	_append_box(st_mp_c, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.94, 0.0)), Vector3(0.66, 0.20, 0.66))
	st_mp_c.generate_tangents()
	var st_mp_l := SurfaceTool.new(); st_mp_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_mp_l, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.38, 0.0)), Vector3(0.44, 0.42, 0.44))
	st_mp_l.generate_tangents()
	var mp_mesh := ArrayMesh.new()
	st_mp_b.commit(mp_mesh); mp_mesh.surface_set_material(0, mat_stone)
	st_mp_c.commit(mp_mesh); mp_mesh.surface_set_material(1, mat_slate)
	st_mp_l.commit(mp_mesh); mp_mesh.surface_set_material(2, mat_lantern_red)

	var mp_xfs: Array[Transform3D] = []
	var gateways: Array = [
		{"pos": Vector3(104.0, 0.0, 0.0), "rot": -90.0, "txt": "东往 · 沧州盐运古官道"},
		{"pos": Vector3(-20.0, 0.0, -104.0), "rot": 0.0, "txt": "北往 · 运河上游漕闸"},
		{"pos": Vector3(18.0, 0.0, 104.0), "rot": 180.0, "txt": "南往 · 沧州南埠大码头"},
	]
	for gw: Dictionary in gateways:
		var gp: Vector3 = gw["pos"] as Vector3
		var ry: float = float(gw["rot"])
		var b_gw := Basis(Vector3.UP, deg_to_rad(ry))
		for sx_g: float in [-4.8, 4.8]:
			var p_col: Vector3 = gp + b_gw * Vector3(sx_g, 0.0, 0.0)
			mp_xfs.append(Transform3D(b_gw, p_col))
			var sb_m := StaticBody3D.new(); sb_m.collision_layer = 1; sb_m.collision_mask = 0
			var cs_m := CollisionShape3D.new(); var bs_m := BoxShape3D.new(); bs_m.size = Vector3(0.85, 3.1, 0.85)
			cs_m.shape = bs_m; cs_m.position = p_col + Vector3(0.0, 1.55, 0.0); sb_m.add_child(cs_m); props.add_child(sb_m)
		var lbl := Label3D.new()
		lbl.text = str(gw["txt"])
		lbl.font_size = 34
		lbl.pixel_size = 0.0095
		lbl.modulate = Color(0.96, 0.86, 0.58)
		lbl.outline_size = 6
		lbl.outline_modulate = Color(0.05, 0.05, 0.06)
		if font_body != null:
			lbl.font = font_body
		lbl.position = gp + Vector3(0.0, 3.7, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		props.add_child(lbl)
	var mp_mmi := _add_single_mm(props, "YanyuMilepostPillars_MM", mp_mesh, mp_xfs, null, false)
	mp_mmi.visibility_range_end = 90.0
	mp_mmi.visibility_range_end_margin = 6.0
	var _unused_w := mat_walnut_st

	# 7. Lush MultiMesh Willows, Bamboo Groves, Taihu Pine Rocks, 3D Grass, Canal Reeds & Wildflowers
	_build_yanyu_foliage(props, batcher)

	# 8. East / North / South Song-Style Distant Ink Mountains (NEVER on West so Qingxi vista stays 100% open!)
	_build_yanyu_distant_mountains(props, connected_edges)


static func _build_canal_lotus_pond(parent: Node3D, batcher: Batcher) -> void:
	# Circular emerald lotus pads + soft pink-white lotus blossoms drifting on canal margins (clear of Flower Boat & bridges!)
	var st_pad := SurfaceTool.new()
	st_pad.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pad_segs: int = 8
	for i in range(pad_segs):
		var a0: float = float(i) * (TAU * 0.92 / float(pad_segs))
		var a1: float = float(i + 1) * (TAU * 0.92 / float(pad_segs))
		st_pad.set_normal(Vector3.UP)
		st_pad.set_uv(Vector2(0.5, 0.5)); st_pad.add_vertex(Vector3(0.0, 0.02, 0.0))
		st_pad.set_uv(Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)); st_pad.add_vertex(Vector3(cos(a1) * 0.34, 0.01, sin(a1) * 0.34))
		st_pad.set_uv(Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)); st_pad.add_vertex(Vector3(cos(a0) * 0.34, 0.01, sin(a0) * 0.34))
	var pad_mesh := st_pad.commit()

	var st_bl := SurfaceTool.new()
	st_bl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pi in range(6):
		var a: float = float(pi) * (TAU / 6.0)
		var ca := cos(a); var sa := sin(a)
		var tx := -sa * 0.07; var tz := ca * 0.07
		st_bl.set_normal(Vector3(ca * 0.4, 0.9, sa * 0.4).normalized())
		st_bl.add_vertex(Vector3(ca * 0.02 - tx, 0.02, sa * 0.02 - tz))
		st_bl.add_vertex(Vector3(ca * 0.02 + tx, 0.02, sa * 0.02 + tz))
		st_bl.add_vertex(Vector3(ca * 0.16, 0.15, sa * 0.16))
	var blossom_mesh := st_bl.commit()

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var pad_xfs: Array[Transform3D] = []
	var bl_xfs: Array[Transform3D] = []
	for _k in range(260):
		var side: float = -1.0 if (rng.randf() < 0.5) else 1.0
		var lx: float = side * rng.randf_range(8.4, 12.1)
		var lz: float = rng.randf_range(-98.0, 98.0)
		if absf(lz) < 16.0 or absf(lz + 44.0) < 5.5 or absf(lz - 44.0) < 5.5:
			continue
		if absf(lz - 22.0) < 4.5 or absf(lz + 22.0) < 4.5 or absf(lz - 26.0) < 4.5:
			continue
		var sc: float = rng.randf_range(0.75, 1.38)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, 1.0, sc)), Vector3(lx, Blueprint.WATER_Y + 0.025, lz))
		pad_xfs.append(xf)
		if rng.randf() < 0.30:
			bl_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(lx, Blueprint.WATER_Y + 0.04, lz)))
		if pad_xfs.size() >= 145:
			break

	var mat_pad := batcher.get_solid_mat(Color(0.20, 0.42, 0.24), 0.72)
	var mat_lotus := batcher.get_solid_mat(Color(0.95, 0.74, 0.78), 0.56, Color(0.94, 0.66, 0.72), 0.14)
	var pad_mmi := _add_single_mm(parent, "YanyuLotusPads_MM", pad_mesh, pad_xfs, mat_pad, false)
	pad_mmi.visibility_range_end = 78.0
	var bl_mmi := _add_single_mm(parent, "YanyuLotusBlooms_MM", blossom_mesh, bl_xfs, mat_lotus, false)
	bl_mmi.visibility_range_end = 72.0


static func _build_yanyu_foliage(parent: Node3D, batcher: Batcher) -> void:
	var willow_p: String = "res://assets/models/wuxia_willow_v2.glb"
	var bamboo_p: String = "res://assets/models/wuxia_bamboo_v2.glb"
	var pine_p: String = "res://assets/models/wuxia_pine_rock_v2.glb"

	# 1. Weeping Willows lining the 220m Yanyu Canal + West Arrival Road (kept strictly clear of Flower Boat ch1_02 front sightline!)
	var willow_zs: Array[float] = [-96.0, -80.0, -64.0, -34.0, -21.0, 22.0, 35.0, 56.0, 76.0, 94.0]
	var willow_cells: Dictionary = {}
	for idx in range(willow_zs.size()):
		var wz: float = willow_zs[idx]
		# Keep alpha-scissor foliage shadow OFF (matching pine rocks & bamboo) + distance-culled so Yanyu West Street stays 105+ FPS!
		var cast_s: bool = false
		var sh_tag: int = 0
		for side: float in [-1.0, 1.0]:
			var wp := Vector3(side * 14.8, 0.0, wz + (2.5 if side > 0.0 else 0.0))
			var sc: float = 0.94 + float((idx + (1 if side > 0.0 else 0)) % 3) * 0.09
			var wck := "%d_%d_%d" % [int(floor(wp.x / 48.0)), int(floor(wp.z / 48.0)), sh_tag]
			if not willow_cells.has(wck):
				willow_cells[wck] = {"shadow": cast_s, "items": []}
			(willow_cells[wck]["items"] as Array).append({"pos": wp, "rot_y": float(idx * 47 + (90 if side > 0.0 else 0)), "scl": Vector3(sc, sc, sc)})
	# Framing weeping willows along the West Arrival Avenue so ch1_00 East Boundary feels lush & organic!
	for w_arr_p: Vector3 in [
		Vector3(-100.0, 0.0, -10.5), Vector3(-100.0, 0.0, 10.5),
		Vector3(-76.0, 0.0, -11.5), Vector3(-76.0, 0.0, 11.5),
	]:
		var wck_a := "arr_0"
		if not willow_cells.has(wck_a):
			willow_cells[wck_a] = {"shadow": false, "items": []}
		(willow_cells[wck_a]["items"] as Array).append({"pos": w_arr_p, "rot_y": 35.0, "scl": Vector3(0.96, 0.96, 0.96)})
	for wck: String in willow_cells.keys():
		var wd: Dictionary = willow_cells[wck] as Dictionary
		QingxiBuilder._spawn_glb_multimesh(parent, "YanyuWillow_%s" % wck, willow_p, wd["items"] as Array, Vector3(1.1, 4.2, 1.1), bool(wd["shadow"]), true, 0.22, false, 86.0)

	# 2. Spatially Split Taihu Scholar Pine Rocks (Arr vs Town -> frustum-culled for 108+ FPS!)
	QingxiBuilder._spawn_glb_multimesh(parent, "YanyuPineRocks_Arr", pine_p, [
		{"pos": Vector3(-97.5, 0.0, -8.2), "rot_y": 18.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(-97.5, 0.0, 8.2), "rot_y": -54.0, "scl": Vector3(1.08, 1.08, 1.08)},
	], Vector3(2.2, 3.8, 2.0), false, true, 0.07, false, 76.0)
	QingxiBuilder._spawn_glb_multimesh(parent, "YanyuPineRocks_Town", pine_p, [
		{"pos": Vector3(-56.0, 0.0, -14.0), "rot_y": 28.0, "scl": Vector3(1.10, 1.10, 1.10)},
		{"pos": Vector3(-56.0, 0.0, 14.0), "rot_y": -42.0, "scl": Vector3(1.08, 1.08, 1.08)},
		{"pos": Vector3(-26.0, 0.0, -34.0), "rot_y": 75.0, "scl": Vector3(1.04, 1.04, 1.04)},
		{"pos": Vector3(-26.0, 0.0, 36.0), "rot_y": -110.0, "scl": Vector3(1.06, 1.06, 1.06)},
		{"pos": Vector3(24.0, 0.0, -34.0), "rot_y": 145.0, "scl": Vector3(1.05, 1.05, 1.05)},
		{"pos": Vector3(48.0, 0.0, -14.0), "rot_y": -60.0, "scl": Vector3(1.12, 1.12, 1.12)},
		{"pos": Vector3(48.0, 0.0, 14.0), "rot_y": 115.0, "scl": Vector3(1.10, 1.10, 1.10)},
	], Vector3(2.2, 3.8, 2.0), false, true, 0.07, false, 84.0)

	# 3. Perimeter & Courtyard Bamboo Groves (spatially bucketed into 48m cells!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203
	var bamboo_pts: Array[Vector3] = []
	for bz: float in [-96.0, -78.0, -56.0, -28.0, 28.0, 56.0, 78.0, 96.0]:
		bamboo_pts.append(Vector3(-90.0 + rng.randf_range(-4.0, 4.0), 0.0, bz))
		bamboo_pts.append(Vector3(90.0 + rng.randf_range(-4.0, 4.0), 0.0, bz))
	for bx: float in [-70.0, -48.0, 48.0, 70.0]:
		bamboo_pts.append(Vector3(bx, 0.0, -96.0 + rng.randf_range(-4.0, 4.0)))
		bamboo_pts.append(Vector3(bx, 0.0, 96.0 + rng.randf_range(-4.0, 4.0)))
	for mid_b: Vector3 in [
		Vector3(-54.0, 0.0, -28.0), Vector3(-54.0, 0.0, 32.0),
		Vector3(48.0, 0.0, -28.0), Vector3(48.0, 0.0, 26.0),
	]:
		bamboo_pts.append(mid_b)
	var b_cells: Dictionary = {}
	for bp: Vector3 in bamboo_pts:
		var sc_b: float = rng.randf_range(1.06, 1.32)
		var bck := Vector2i(int(floor(bp.x / 48.0)), int(floor(bp.z / 48.0)))
		if not b_cells.has(bck):
			b_cells[bck] = []
		(b_cells[bck] as Array).append({"pos": bp, "rot_y": rng.randf_range(0.0, 360.0), "scl": Vector3(sc_b, sc_b, sc_b)})
	for bck: Vector2i in b_cells.keys():
		QingxiBuilder._spawn_glb_multimesh(parent, "YanyuBamboo_%d_%d" % [bck.x, bck.y], bamboo_p, b_cells[bck] as Array, Vector3(1.5, 4.5, 1.5), false, true, 0.14, false, 98.0)

	# 4. MultiMesh 3D Grass, Canal Reeds & Wildflowers (reuses wuxia_grass_blades_3d.gdshader!)
	var grass_sh: Shader = load("res://shaders/r34_wuxia/wuxia_grass_blades_3d.gdshader") as Shader
	if grass_sh == null:
		return
	var gtex_path := "res://assets/textures/qingxi_pbr/jiangnan_moss_earth.png"
	var gtex: Texture2D = load(gtex_path) as Texture2D if ResourceLoader.exists(gtex_path) else null

	var bld_rects: Array[Rect2] = []
	for b: Dictionary in Blueprint.get_buildings():
		bld_rects.append(Blueprint.get_footprint_rect(b).grow(3.2))
	# Exclude pawnshop/teahouse forecourts & outer house lots
	bld_rects.append(Rect2(-46.0, -14.0, 20.0, 29.0))

	var st_g := SurfaceTool.new()
	st_g.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(5):
		var ang: float = float(bi) * (TAU / 5.0) + 0.25
		var ox := cos(ang) * 0.06; var oz := sin(ang) * 0.06
		var tx := -sin(ang) * 0.042; var tz := cos(ang) * 0.042
		var h := 0.24 + float(bi % 3) * 0.055
		st_g.set_normal(Vector3(cos(ang) * 0.3, 0.95, sin(ang) * 0.3).normalized())
		st_g.set_color(Color(0, 0, 0, 1)); st_g.set_uv(Vector2(0, 1)); st_g.add_vertex(Vector3(ox - tx, 0.0, oz - tz))
		st_g.set_color(Color(0, 0, 0, 1)); st_g.set_uv(Vector2(1, 1)); st_g.add_vertex(Vector3(ox + tx, 0.0, oz + tz))
		st_g.set_color(Color(1, 1, 1, 1)); st_g.set_uv(Vector2(0.5, 0)); st_g.add_vertex(Vector3(ox + cos(ang) * 0.075, h, oz + sin(ang) * 0.075))
	var tuft_mesh := st_g.commit()

	var grass_cells: Dictionary = {}
	for _k in range(6500):
		var gx: float = rng.randf_range(-104.0, 104.0)
		var gz: float = rng.randf_range(-104.0, 104.0)
		if gx > -28.5 and gx < 25.5:
			continue # keep canal & West/East Water Street promenades 100% stone-clean!
		if absf(gz) < 6.0 or absf(gz + 44.0) < 4.5 or absf(gz - 44.0) < 4.5:
			continue
		var p2 := Vector2(gx, gz)
		var blocked := false
		for r: Rect2 in bld_rects:
			if r.has_point(p2):
				blocked = true
				break
		if blocked:
			continue
		var sc_g: float = rng.randf_range(0.80, 1.32)
		var gck := Vector2i(int(floor(gx / 52.0)), int(floor(gz / 52.0)))
		if not grass_cells.has(gck):
			grass_cells[gck] = []
		(grass_cells[gck] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc_g, sc_g, sc_g)), Vector3(gx, 0.0, gz)))

	var gmat := ShaderMaterial.new()
	gmat.shader = grass_sh
	if gtex != null:
		gmat.set_shader_parameter("ground_grass_tex", gtex)
	gmat.set_shader_parameter("is_flower_mode", false)
	gmat.set_shader_parameter("ground_tile_m", 3.4)
	gmat.set_shader_parameter("tip_tint", Color(0.35, 0.45, 0.28))
	gmat.set_shader_parameter("wind_strength", 0.08)
	gmat.set_shader_parameter("wind_speed", 1.65)
	gmat.set_shader_parameter("fade_start", 34.0)
	gmat.set_shader_parameter("fade_end", 54.0)
	for gck: Vector2i in grass_cells.keys():
		var gmmi := _add_single_mm(parent, "YanyuGrass_%d_%d" % [gck.x, gck.y], tuft_mesh, grass_cells[gck] as Array, gmat, false)
		gmmi.visibility_range_end = 92.0
		gmmi.visibility_range_end_margin = 6.0

	# Tall Swaying Canal Reeds along outer canal embankments (Z outside core boat & bridges)
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(6):
		var ang := float(ri) * (TAU / 6.0) + 0.18
		var ox := cos(ang) * 0.11; var oz := sin(ang) * 0.11
		var tx := -sin(ang) * 0.048; var tz := cos(ang) * 0.048
		var h := 0.72 + float(ri % 3) * 0.16
		st_r.set_normal(Vector3(cos(ang) * 0.35, 0.92, sin(ang) * 0.35).normalized())
		st_r.set_color(Color(0, 0, 0, 1)); st_r.set_uv(Vector2(0, 1)); st_r.add_vertex(Vector3(ox - tx, 0.0, oz - tz))
		st_r.set_color(Color(0, 0, 0, 1)); st_r.set_uv(Vector2(1, 1)); st_r.add_vertex(Vector3(ox + tx, 0.0, oz + tz))
		st_r.set_color(Color(1, 1, 1, 1)); st_r.set_uv(Vector2(0.5, 0)); st_r.add_vertex(Vector3(ox + cos(ang) * 0.24, h, oz + sin(ang) * 0.24))
	var reed_mesh := st_r.commit()

	var reed_xfs: Array[Transform3D] = []
	for _rk in range(420):
		var side_r: float = -1.0 if (rng.randf() < 0.5) else 1.0
		var rx: float = side_r * rng.randf_range(12.2, 13.5)
		var rz: float = rng.randf_range(-102.0, 102.0)
		if absf(rz) < 16.0 or absf(rz + 44.0) < 5.5 or absf(rz - 44.0) < 5.5:
			continue
		if absf(rz - 22.0) < 4.5 or absf(rz + 22.0) < 4.5 or absf(rz - 26.0) < 4.5:
			continue
		var rs: float = rng.randf_range(0.80, 1.28)
		reed_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(rs, rs, rs)), Vector3(rx, -0.35, rz)))
	var rmat := ShaderMaterial.new()
	rmat.shader = grass_sh
	if gtex != null:
		rmat.set_shader_parameter("ground_grass_tex", gtex)
	rmat.set_shader_parameter("is_flower_mode", false)
	rmat.set_shader_parameter("ground_tile_m", 3.4)
	rmat.set_shader_parameter("tip_tint", Color(0.60, 0.58, 0.34))
	rmat.set_shader_parameter("wind_strength", 0.14)
	rmat.set_shader_parameter("wind_speed", 1.85)
	rmat.set_shader_parameter("fade_start", 36.0)
	rmat.set_shader_parameter("fade_end", 58.0)
	_add_single_mm(parent, "YanyuCanalReeds_MM", reed_mesh, reed_xfs, rmat, false)


static func _build_yanyu_distant_mountains(parent: Node3D, connected_edges: Array) -> void:
	# East / North / South Song-style ink mountains via MultiMesh (0 MeshInstance3Ds; NEVER place any on West!)
	var mroot := Node3D.new()
	mroot.name = "YanyuDistantInkMountains"
	parent.add_child(mroot)
	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://shaders/r34_wuxia/wuxia_mountain_ink.gdshader")

	var conn_east: bool = ("east" in connected_edges)
	var conn_north: bool = ("north" in connected_edges)
	var conn_south: bool = ("south" in connected_edges)

	var raw_specs: Array = [
		["res://assets/models/r27_kits/mountain_peak_a.glb", Vector3(0.0, -3.5, -126.0), -8.0, Vector3(3.4, 4.2, 1.7)],
		["res://assets/models/r27_kits/mountain_peak_b.glb", Vector3(-78.0, -3.5, -122.0), 16.0, Vector3(3.0, 3.8, 1.6)],
		["res://assets/models/r27_kits/mountain_peak_b.glb", Vector3(84.0, -3.5, -122.0), -20.0, Vector3(3.1, 3.9, 1.6)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(134.0, -3.5, -36.0), -88.0, Vector3(2.8, 3.5, 1.5)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(138.0, -4.0, 56.0), -94.0, Vector3(2.6, 2.7, 1.4)],
		["res://assets/models/r27_kits/mountain_ridge_c.glb", Vector3(0.0, -4.0, 142.0), 178.0, Vector3(3.0, 2.5, 1.5)],
	]
	var by_path: Dictionary = {}
	for sp: Array in raw_specs:
		var mpos: Vector3 = sp[1] as Vector3
		if mpos.x < -110.0:
			continue # Strictly NEVER block West toward Qingxi!
		if conn_east and mpos.x > 110.0:
			continue
		if conn_north and mpos.z < -110.0:
			continue
		if conn_south and mpos.z > 110.0:
			continue
		var p: String = str(sp[0])
		if not ResourceLoader.exists(p):
			continue
		if not by_path.has(p):
			by_path[p] = []
		(by_path[p] as Array).append({"pos": mpos, "rot_y": float(sp[2]), "scl": sp[3] as Vector3})

	for p: String in by_path.keys():
		var ps: PackedScene = QingxiBuilder._GLB_SCENE_CACHE.get(p, null) as PackedScene
		if ps == null:
			ps = load(p) as PackedScene
			QingxiBuilder._GLB_SCENE_CACHE[p] = ps
		if ps == null:
			continue
		var tmpl := ps.instantiate() as Node3D
		var mesh_entries: Array = []
		for ch in tmpl.get_children():
			QingxiBuilder._collect_glb_meshes(ch, Transform3D.IDENTITY, mesh_entries)
		if tmpl is MeshInstance3D:
			QingxiBuilder._collect_glb_meshes(tmpl, Transform3D.IDENTITY, mesh_entries)
		tmpl.free()
		var insts: Array = by_path[p] as Array
		for mi_idx in range(mesh_entries.size()):
			var me: Dictionary = mesh_entries[mi_idx] as Dictionary
			var sub_xf: Transform3D = me["xf"] as Transform3D
			var xfs: Array[Transform3D] = []
			for it: Dictionary in insts:
				var pos: Vector3 = it["pos"] as Vector3
				var ry: float = float(it["rot_y"])
				var scl: Vector3 = it["scl"] as Vector3
				xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(ry)).scaled(scl), pos) * sub_xf)
			_add_single_mm(mroot, "YanyuInkPeak_%d" % mi_idx, me["mesh"] as Mesh, xfs, mmat, false)


static func _spawn_living_water_street_npcs(
	chunk_root: Node3D,
	unit_script: GDScript,
	font_body: Font,
	units_out: Array
) -> void:
	# Place inside WorldSpaceUnits (position = -CHUNK_ORIGIN) so u.position == u.global_position == true world coordinate,
	# while automatically inheriting chunk_root.visible hibernation when player walks >150m away!
	var wsu := Node3D.new()
	wsu.name = "WorldSpaceUnits"
	wsu.position = -Blueprint.CHUNK_ORIGIN
	chunk_root.add_child(wsu)

	for spec: Dictionary in Blueprint.get_living_npc_specs():
		var u = unit_script.new()
		u.setup_from_dict(spec, false, font_body, true)
		u.set_meta("npc_role", String(spec.get("npc_role", "civilian")))
		u.set_meta("vigilant", bool(spec.get("vigilant", false)))
		var bark_s := String(spec.get("bark", ""))
		if not bark_s.is_empty():
			u.set_meta("dialogue_barks", [bark_s])
		wsu.add_child(u)
		units_out.append(u)


static func build_yanyu_chunk(
	chunk_root: Node3D,
	_coord: Vector2i,
	batcher: Batcher,
	unit_script: GDScript,
	font_body: Font,
	connected_edges: Array = []
) -> Dictionary:
	var overlap_errs: int = Blueprint.audit_zero_overlaps()
	var cutaway_buildings: Array[Dictionary] = []
	var canopy_roofs: Array[Dictionary] = []
	var pois: Array[Dictionary] = []
	var units: Array = []
	var alt_labels: Array[Dictionary] = []
	var boats: Array[Dictionary] = []
	var wheels: Array[Node3D] = []
	var lantern_lights: Array[Light3D] = []

	batcher.begin_batch(chunk_root, 36.0)
	_build_ground_and_canal(chunk_root, batcher)
	_build_bridges_and_gangways(chunk_root, batcher)
	_build_lantern_corridors_and_props(chunk_root, batcher, boats, lantern_lights, alt_labels, font_body, connected_edges)

	var bld_root := Node3D.new()
	bld_root.name = "YanyuSeamlessCutawayBuildings"
	chunk_root.add_child(bld_root)
	for bspec: Dictionary in Blueprint.get_buildings():
		var cb: Dictionary = BuildingKit.build_building(
			bld_root, bspec, batcher, unit_script, font_body, pois, units, alt_labels, wheels, Blueprint.CHUNK_ORIGIN
		)
		cutaway_buildings.append(cb)

	var batch_stats: Dictionary = batcher.end_batch()
	_spawn_living_water_street_npcs(chunk_root, unit_script, font_body, units)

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
		"water_zones": Blueprint.get_water_zones(),
		"wine_jars": [],
		"containers": [],
	}
