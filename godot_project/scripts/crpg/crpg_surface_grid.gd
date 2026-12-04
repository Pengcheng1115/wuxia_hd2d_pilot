extends Node3D
class_name CRPGSurfaceGrid

## 6 大武侠地表介质交互系统（白名单规则集，稳定零穿模）
## 烈酒(alcohol) + 火 -> 烈火海(fire) | 毒瘴(poison) + 火 -> 剧烈毒爆 | 河水/湿身 + 冰 -> 冰面滑倒破势
## 河水 + 火 -> 浓雾(mist) | 毒瘴 + 风 -> 顺风推移毒雾 | 宫灯熄灭 -> 暗影区(shadow)

signal reaction_triggered(title: String, world_pos: Vector3, kind: String, radius: float, burst_dmg: int, burst_poise: int)

const SCORCH_TEX_PATH: String = "res://assets/textures/qingxi_pbr/vfx_scorch_ground.png"
const SCORCH_ROUGH_PATH: String = "res://assets/textures/qingxi_pbr/vfx_scorch_ground_rough.png"

var _patches: Array[Dictionary] = []
var _jars: Array[Dictionary] = []
var _canal_zones: Array[Dictionary] = []
var _shard_nodes: Array[Node3D] = []
var _t: float = 0.0
var _scorch_tex: Texture2D = null
var _scorch_rough_tex: Texture2D = null
var _scorch_checked: bool = false


func register_canal_zone(
	zone_id: String,
	x_min: float,
	x_max: float,
	z_min: float,
	z_max: float,
	safe_rects: Array = []
) -> void:
	var rec := {
		"id": zone_id,
		"x_min": minf(x_min, x_max),
		"x_max": maxf(x_min, x_max),
		"z_min": minf(z_min, z_max),
		"z_max": maxf(z_min, z_max),
		"safe_rects": safe_rects.duplicate(),
	}
	for i in range(_canal_zones.size()):
		if String(_canal_zones[i].get("id", "")) == zone_id:
			_canal_zones[i] = rec
			return
	_canal_zones.append(rec)


func _ensure_scorch_textures() -> void:
	if _scorch_checked:
		return
	_scorch_checked = true
	if ResourceLoader.exists(SCORCH_TEX_PATH):
		_scorch_tex = load(SCORCH_TEX_PATH) as Texture2D
	if ResourceLoader.exists(SCORCH_ROUGH_PATH):
		_scorch_rough_tex = load(SCORCH_ROUGH_PATH) as Texture2D


func spawn_wine_jars(jar_list: Array) -> void:
	add_wine_jars(jar_list)


func add_wine_jars(jar_list: Array) -> void:
	var existing_ids: Dictionary = {}
	for ex: Dictionary in _jars:
		existing_ids[String(ex.get("id", ""))] = true
	var jar_packed: PackedScene = load("res://assets/models/props/wuxia_wine_jar.glb") if ResourceLoader.exists("res://assets/models/props/wuxia_wine_jar.glb") else null
	for j_raw in jar_list:
		if not (j_raw is Dictionary):
			continue
		var j: Dictionary = j_raw as Dictionary
		var jid := String(j.get("id", ""))
		if jid.is_empty() or existing_ids.has(jid):
			continue
		existing_ids[jid] = true
		var p_arr: Array = j["pos"]
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		var holder := Node3D.new()
		holder.name = jid
		holder.position = pos
		holder.rotation_degrees.y = randf_range(-40.0, 40.0)
		add_child(holder)

		var jstyle := String(j.get("style", "wine_jar"))
		if jstyle == "oil_cask":
			# Upright Mohist iron-hooped oak machine-oil cask (true outward-facing barrel + dark forged-iron hoops + bronze bung -> ZERO buried domes!)
			var cask_mi := MeshInstance3D.new()
			cask_mi.name = "MohistOilCask"
			var am_c := ArrayMesh.new()
			var st_wood := SurfaceTool.new()
			st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
			var st_iron := SurfaceTool.new()
			st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
			var segs_c := 14
			var rings_c := [[0.0, 0.27], [0.22, 0.33], [0.56, 0.33], [0.78, 0.27]]
			for ri in range(rings_c.size() - 1):
				var y0: float = float((rings_c[ri] as Array)[0]); var r0: float = float((rings_c[ri] as Array)[1])
				var y1: float = float((rings_c[ri + 1] as Array)[0]); var r1: float = float((rings_c[ri + 1] as Array)[1])
				for si in range(segs_c):
					var a0 := float(si) / float(segs_c) * TAU; var a1 := float(si + 1) / float(segs_c) * TAU
					var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0); var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
					var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1); var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
					var n0 := Vector3(cos(a0), 0.0, sin(a0)); var n1 := Vector3(cos(a1), 0.0, sin(a1))
					# Clockwise outward winding in Godot 4 right-handed space!
					st_wood.set_normal(n0); st_wood.add_vertex(p01); st_wood.set_normal(n1); st_wood.add_vertex(p10); st_wood.set_normal(n1); st_wood.add_vertex(p11)
					st_wood.set_normal(n0); st_wood.add_vertex(p01); st_wood.set_normal(n0); st_wood.add_vertex(p00); st_wood.set_normal(n1); st_wood.add_vertex(p10)
			# Top wooden barrel head + recessed chime rim
			for si in range(segs_c):
				var a0 := float(si) / float(segs_c) * TAU; var a1 := float(si + 1) / float(segs_c) * TAU
				st_wood.set_normal(Vector3.UP)
				st_wood.add_vertex(Vector3(0.0, 0.77, 0.0))
				st_wood.add_vertex(Vector3(cos(a0) * 0.27, 0.77, sin(a0) * 0.27))
				st_wood.add_vertex(Vector3(cos(a1) * 0.27, 0.77, sin(a1) * 0.27))
			# Three bold forged-iron barrel hoops + top rim collar + bronze oil bung plug
			for h_spec in [[0.11, 0.315, 0.036], [0.39, 0.348, 0.038], [0.67, 0.315, 0.036], [0.76, 0.285, 0.025]]:
				var hy: float = float((h_spec as Array)[0]); var hr: float = float((h_spec as Array)[1]); var hh: float = float((h_spec as Array)[2])
				for si in range(segs_c):
					var a0 := float(si) / float(segs_c) * TAU; var a1 := float(si + 1) / float(segs_c) * TAU
					var p00 := Vector3(cos(a0) * hr, hy - hh, sin(a0) * hr); var p10 := Vector3(cos(a1) * hr, hy - hh, sin(a1) * hr)
					var p01 := Vector3(cos(a0) * hr, hy + hh, sin(a0) * hr); var p11 := Vector3(cos(a1) * hr, hy + hh, sin(a1) * hr)
					var n0 := Vector3(cos(a0), 0.0, sin(a0)); var n1 := Vector3(cos(a1), 0.0, sin(a1))
					st_iron.set_normal(n0); st_iron.add_vertex(p01); st_iron.set_normal(n1); st_iron.add_vertex(p10); st_iron.set_normal(n1); st_iron.add_vertex(p11)
					st_iron.set_normal(n0); st_iron.add_vertex(p01); st_iron.set_normal(n0); st_iron.add_vertex(p00); st_iron.set_normal(n1); st_iron.add_vertex(p10)
			# Small raised bronze oil-bung plug on top head
			for si in range(8):
				var a0 := float(si) / 8.0 * TAU; var a1 := float(si + 1) / 8.0 * TAU
				var br := 0.055
				var p00 := Vector3(0.08 + cos(a0) * br, 0.77, 0.04 + sin(a0) * br); var p10 := Vector3(0.08 + cos(a1) * br, 0.77, 0.04 + sin(a1) * br)
				var p01 := Vector3(0.08 + cos(a0) * br, 0.83, 0.04 + sin(a0) * br); var p11 := Vector3(0.08 + cos(a1) * br, 0.83, 0.04 + sin(a1) * br)
				var n0 := Vector3(cos(a0), 0.0, sin(a0)); var n1 := Vector3(cos(a1), 0.0, sin(a1))
				st_iron.set_normal(n0); st_iron.add_vertex(p01); st_iron.set_normal(n1); st_iron.add_vertex(p10); st_iron.set_normal(n1); st_iron.add_vertex(p11)
				st_iron.set_normal(n0); st_iron.add_vertex(p01); st_iron.set_normal(n0); st_iron.add_vertex(p00); st_iron.set_normal(n1); st_iron.add_vertex(p10)
				st_iron.set_normal(Vector3.UP)
				st_iron.add_vertex(Vector3(0.08, 0.83, 0.04)); st_iron.add_vertex(p01); st_iron.add_vertex(p11)
			st_wood.commit(am_c)
			var mat_oak := StandardMaterial3D.new()
			mat_oak.albedo_color = Color(0.32, 0.22, 0.14)
			mat_oak.roughness = 0.64
			mat_oak.cull_mode = BaseMaterial3D.CULL_DISABLED
			am_c.surface_set_material(0, mat_oak)
			st_iron.commit(am_c)
			var mat_band := StandardMaterial3D.new()
			mat_band.albedo_color = Color(0.46, 0.48, 0.52)
			mat_band.metallic = 0.42
			mat_band.roughness = 0.30
			mat_band.cull_mode = BaseMaterial3D.CULL_DISABLED
			am_c.surface_set_material(1, mat_band)
			cask_mi.mesh = am_c
			cask_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(cask_mi)
		elif jar_packed != null:
			var inst := jar_packed.instantiate() as Node3D
			inst.scale = Vector3(1.12, 1.12, 1.12)
			holder.add_child(inst)
		else:
			var body := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.34
			sm.height = 0.72
			body.mesh = sm
			body.position = Vector3(0.0, 0.36, 0.0)
			holder.add_child(body)

		_jars.append({"id": jid, "pos": pos, "node": holder, "broken": false, "style": jstyle})


func _spawn_jar_shards(pos: Vector3) -> void:
	var shard_root := Node3D.new()
	shard_root.name = "ShatteredJarShards"
	shard_root.position = Vector3(pos.x, pos.y + 0.03, pos.z)
	add_child(shard_root)
	_shard_nodes.append(shard_root)

	var clay_mat := StandardMaterial3D.new()
	clay_mat.albedo_color = Color(0.38, 0.21, 0.13)
	clay_mat.roughness = 0.76
	clay_mat.metallic = 0.02

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.50, 0.28, 0.16)
	rim_mat.roughness = 0.68

	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos.x * 71.0 + pos.z * 37.0)) + 9

	# 5 overturned jagged pottery shards scattered realistically around shattered jar base
	for i in range(5):
		var a := float(i) * (TAU / 5.0) + rng.randf_range(-0.35, 0.35)
		var r := rng.randf_range(0.24, 0.72)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(0.16, 0.28), rng.randf_range(0.035, 0.055), rng.randf_range(0.14, 0.24))
		mi.mesh = bm
		mi.material_override = clay_mat if i % 2 == 0 else rim_mat
		mi.position = Vector3(cos(a) * r, 0.035 + rng.randf_range(0.0, 0.03), sin(a) * r)
		mi.rotation_degrees = Vector3(rng.randf_range(-24.0, 24.0), rad_to_deg(a) + rng.randf_range(-30.0, 30.0), rng.randf_range(-28.0, 28.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		shard_root.add_child(mi)

	# 1 broken ceramic jar mouth piece tilted on its side
	var neck := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.18
	cm.height = 0.16
	cm.radial_segments = 10
	cm.cap_top = false
	cm.cap_bottom = false
	neck.mesh = cm
	neck.material_override = rim_mat
	neck.position = Vector3(rng.randf_range(-0.28, 0.28), 0.09, rng.randf_range(-0.28, 0.28))
	neck.rotation_degrees = Vector3(72.0, rng.randf_range(0.0, 180.0), 18.0)
	neck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	neck.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shard_root.add_child(neck)


func get_intact_jars() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for j in _jars:
		if not bool(j["broken"]):
			out.append(j)
	return out


func is_in_creek(pos: Vector3) -> bool:
	# Canals lie at water elevation (Y in [-2.1, +1.6]); NEVER match underground cellar or 2F decks!
	if pos.y < -2.1 or pos.y > 1.6:
		return false
	# 1. Default Chunk(0,0) Qingxi Canal (X in [-7.45, +7.45], Z in [-115, +115]) — 100% preserved!
	if absf(pos.x) < 7.45 and absf(pos.z) <= 115.0:
		var on_bridge := (absf(pos.z) <= 2.75 or absf(pos.z + 44.0) <= 2.55 or absf(pos.z - 44.0) <= 2.55) and pos.y >= -0.05
		if not on_bridge:
			return true
	# 2. Additional registered canal zones (e.g. Chunk(1,0) Yanyu Grand Canal)
	var p2 := Vector2(pos.x, pos.z)
	for zdef: Dictionary in _canal_zones:
		var x0: float = float(zdef.get("x_min", 0.0))
		var x1: float = float(zdef.get("x_max", 0.0))
		var z0: float = float(zdef.get("z_min", -110.0))
		var z1: float = float(zdef.get("z_max", 110.0))
		if pos.x > x0 and pos.x < x1 and pos.z >= z0 and pos.z <= z1:
			var on_safe := false
			if pos.y >= -0.05:
				for sr in (zdef.get("safe_rects", []) as Array):
					if sr is Rect2:
						if (sr as Rect2).has_point(p2):
							on_safe = true
							break
					elif sr is Array and (sr as Array).size() >= 4:
						var sa := sr as Array
						var r2 := Rect2(float(sa[0]), float(sa[1]), float(sa[2]), float(sa[3]))
						if r2.has_point(p2):
							on_safe = true
							break
			if not on_safe:
				return true
	return false


func check_and_shatter_jars(world_pos: Vector3, radius: float) -> bool:
	var broke_any := false
	for j in _jars:
		if bool(j["broken"]):
			continue
		var jp: Vector3 = j["pos"]
		if absf(jp.y - world_pos.y) <= 1.80 and Vector2(jp.x - world_pos.x, jp.z - world_pos.z).length() <= radius + 0.65:
			j["broken"] = true
			var nd: Node3D = j["node"]
			if is_instance_valid(nd):
				nd.visible = false
			_spawn_jar_shards(jp)
			add_surface("alcohol", jp, 2.9, 4)
			reaction_triggered.emit("碎坛泼酒!", jp, "alcohol_spill", 2.9, 0, 0)
			broke_any = true
	return broke_any


func add_surface(kind: String, pos: Vector3, radius: float, turns: int = 3) -> void:
	# First check chain reactions with existing overlapping surfaces on the SAME floor/elevation!
	if kind == "fire":
		check_and_shatter_jars(pos, radius)
		for p in _patches.duplicate():
			var pp: Vector3 = p["pos"]
			if absf(pp.y - pos.y) > 1.65:
				continue
			var dist := Vector2(pp.x - pos.x, pp.z - pos.z).length()
			if dist <= float(p["radius"]) + radius:
				if String(p["kind"]) == "alcohol":
					_remove_patch(p)
					var big_r := maxf(float(p["radius"]), radius) * 1.28
					_spawn_patch("fire", pp.lerp(pos, 0.35), big_r, 4)
					reaction_triggered.emit("烈酒燃火海!", pp, "fire_sea", big_r, 24, 16)
					return
				elif String(p["kind"]) == "poison":
					_remove_patch(p)
					var blast_r := maxf(float(p["radius"]), radius) * 1.35
					_spawn_patch("fire", pp, blast_r * 0.85, 2)
					reaction_triggered.emit("毒瘴引爆!", pp, "poison_blast", blast_r, 38, 26)
					return
				elif String(p["kind"]) == "water":
					_remove_patch(p)
					var mist_r := maxf(float(p["radius"]), radius) * 1.15
					_spawn_patch("mist", pp.lerp(pos, 0.35), mist_r, 3)
					reaction_triggered.emit("蒸水成浓雾!", pp, "mist", mist_r, 0, 0)
					return
		if is_in_creek(pos):
			_spawn_patch("mist", pos, radius * 1.2, 3)
			reaction_triggered.emit("蒸水成浓雾!", pos, "mist", radius * 1.2, 0, 0)
			return
	elif kind == "ice":
		for p in _patches.duplicate():
			if String(p["kind"]) != "water":
				continue
			var pp: Vector3 = p["pos"]
			if absf(pp.y - pos.y) > 1.65:
				continue
			if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= float(p["radius"]) + radius:
				_remove_patch(p)
				var ice_r := maxf(float(p["radius"]), radius) * 1.15
				_spawn_patch("ice", Vector3(pp.x, pp.y, pp.z), ice_r, 3)
				reaction_triggered.emit("泄洪凝冰!", pp, "ice_freeze", ice_r, 10, 32)
				return
		if is_in_creek(pos):
			_spawn_patch("ice", Vector3(pos.x, -0.44, pos.z), radius * 1.25, 3)
			reaction_triggered.emit("清溪凝冰!", pos, "ice_freeze", radius * 1.25, 10, 32)
			return
	elif kind == "water":
		for p in _patches.duplicate():
			if String(p["kind"]) != "fire":
				continue
			var pp: Vector3 = p["pos"]
			if absf(pp.y - pos.y) > 1.65:
				continue
			if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= float(p["radius"]) + radius:
				_remove_patch(p)
				var ext_r := maxf(float(p["radius"]), radius) * 1.15
				_spawn_patch("mist", pp.lerp(pos, 0.35), ext_r, 3)
				reaction_triggered.emit("泼水灭焰成雾!", pp, "mist", ext_r, 0, 0)
				return
	elif kind == "wind":
		# Wind pushes existing poison or mist patches forward on the same elevation!
		for p in _patches:
			if String(p["kind"]) in ["poison", "mist"]:
				var pp: Vector3 = p["pos"]
				if absf(pp.y - pos.y) > 1.65:
					continue
				if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= radius + float(p["radius"]):
					var dir := (pp - pos)
					dir.y = 0.0
					if dir.length() < 0.1:
						dir = Vector3(1, 0, 0)
					p["pos"] = pp + dir.normalized() * 3.2
					(p["node"] as Node3D).position = Vector3((p["pos"] as Vector3).x, (p["pos"] as Vector3).y + 0.055, (p["pos"] as Vector3).z)
					reaction_triggered.emit("风推毒瘴!", p["pos"], "wind_push", float(p["radius"]), 0, 0)
		return

	_spawn_patch(kind, pos, radius, turns)


func _make_radial_tex(inner_a: float = 1.0, soft_edge: float = 0.04) -> GradientTexture2D:
	var rg := GradientTexture2D.new()
	rg.width = 64
	rg.height = 64
	rg.fill = GradientTexture2D.FILL_RADIAL
	rg.fill_from = Vector2(0.5, 0.5)
	rg.fill_to = Vector2(0.5, soft_edge)
	var rgrad := Gradient.new()
	rgrad.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	rgrad.colors = PackedColorArray([
		Color(1, 1, 1, inner_a),
		Color(1, 1, 1, inner_a * 0.72),
		Color(1, 1, 1, inner_a * 0.18),
		Color(1, 1, 1, 0.0),
	])
	rg.gradient = rgrad
	return rg


func _spawn_patch(kind: String, pos: Vector3, radius: float, turns: int) -> void:
	_ensure_scorch_textures()

	# Prevent stacking duplicate fire/water puddles on top of each other on the same floor
	if kind == "fire" or kind == "water":
		for p_ex: Dictionary in _patches:
			if String(p_ex.get("kind", "")) == kind:
				var pe_pos: Vector3 = p_ex["pos"] as Vector3
				if absf(pe_pos.y - pos.y) <= 1.65 and Vector2(pe_pos.x - pos.x, pe_pos.z - pos.z).length() <= 2.35:
					p_ex["turns"] = maxi(int(p_ex.get("turns", 1)), turns)
					p_ex["radius"] = minf(4.6 if kind == "water" else 3.05, maxf(float(p_ex.get("radius", radius)), radius))
					return

	var holder := Node3D.new()
	var y_base := -0.45 if kind == "water_ripple" else (maxf(pos.y + 0.055, -0.42) if is_in_creek(pos) else (pos.y + 0.055))
	holder.position = Vector3(pos.x, y_base, pos.z)
	add_child(holder)

	# Layer 1: Ground Elemental Decal (charred cracked earth + molten embers for fire!)
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var decal_scale := 1.85 if kind == "fire" else 2.0
	pm.size = Vector2(radius * decal_scale, radius * decal_scale)
	disc.mesh = pm

	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/wuxia_surface_patch.gdshader")
	match kind:
		"alcohol":
			smat.set_shader_parameter("surface_mode", 2)
			smat.set_shader_parameter("inner_color", Color(0.58, 0.34, 0.10, 0.52))
			smat.set_shader_parameter("rim_color", Color(0.88, 0.62, 0.24, 0.78))
			smat.set_shader_parameter("pulse_speed", 1.2)
		"fire":
			smat.set_shader_parameter("surface_mode", 1)
			smat.set_shader_parameter("inner_color", Color(0.14, 0.06, 0.03, 0.84))
			smat.set_shader_parameter("rim_color", Color(1.0, 0.38, 0.08, 0.90))
			smat.set_shader_parameter("pulse_speed", 4.6)
			if _scorch_tex != null:
				smat.set_shader_parameter("scorch_tex", _scorch_tex)
				smat.set_shader_parameter("use_scorch_tex", true)
				if _scorch_rough_tex != null:
					smat.set_shader_parameter("scorch_rough_tex", _scorch_rough_tex)
			else:
				smat.set_shader_parameter("use_scorch_tex", false)
		"poison":
			smat.set_shader_parameter("surface_mode", 3)
			smat.set_shader_parameter("inner_color", Color(0.14, 0.48, 0.16, 0.42))
			smat.set_shader_parameter("rim_color", Color(0.32, 0.88, 0.30, 0.78))
			smat.set_shader_parameter("pulse_speed", 2.4)
		"ice":
			smat.set_shader_parameter("surface_mode", 4)
			smat.set_shader_parameter("inner_color", Color(0.56, 0.84, 0.96, 0.58))
			smat.set_shader_parameter("rim_color", Color(0.90, 0.98, 1.0, 0.88))
			smat.set_shader_parameter("pulse_speed", 0.9)
		"mist":
			smat.set_shader_parameter("surface_mode", 5)
			smat.set_shader_parameter("inner_color", Color(0.90, 0.95, 0.96, 0.44))
			smat.set_shader_parameter("rim_color", Color(0.96, 0.99, 1.0, 0.72))
			smat.set_shader_parameter("pulse_speed", 1.1)
		"water_ripple":
			smat.set_shader_parameter("surface_mode", 6)
			smat.set_shader_parameter("inner_color", Color(0.70, 0.90, 0.88, 0.0))
			smat.set_shader_parameter("rim_color", Color(0.76, 0.92, 0.90, 0.42))
			smat.set_shader_parameter("ring_mode", 1.0)
			smat.set_shader_parameter("pulse_speed", 2.2)
		"water":
			smat.set_shader_parameter("surface_mode", 7)
			smat.set_shader_parameter("inner_color", Color(0.14, 0.44, 0.48, 0.48))
			smat.set_shader_parameter("rim_color", Color(0.68, 0.90, 0.92, 0.78))
			smat.set_shader_parameter("pulse_speed", 2.0)
		_:
			smat.set_shader_parameter("surface_mode", 0)
			smat.set_shader_parameter("inner_color", Color(0.08, 0.10, 0.18, 0.38))
			smat.set_shader_parameter("rim_color", Color(0.16, 0.20, 0.34, 0.65))
	disc.material_override = smat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	holder.add_child(disc)

	var fire_light: OmniLight3D = null

	if kind == "fire":
		# Layer 2: 9 Crisp Slender Perimeter Flame Tongues batched into ONE MultiMeshInstance3D (0 extra MeshInstance3Ds & 1 draw call!)
		var flame_shader := load("res://shaders/wuxia_ink_flame.gdshader")
		var fmat := ShaderMaterial.new()
		fmat.shader = flame_shader
		fmat.render_priority = 2
		fmat.set_shader_parameter("heat_boost", 0.96)
		var fqm := QuadMesh.new()
		fqm.size = Vector2(1.0, 1.0)
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_custom_data = true
		fmm.mesh = fqm
		fmm.instance_count = 18
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(pos.x * 97.0 + pos.z * 53.0)) + 23
		var inst_idx := 0
		for fi in range(9):
			var ang := float(fi) * 2.39996 + rng.randf_range(-0.30, 0.30)
			var norm_r := sqrt((float(fi) + 0.55) / 9.5)
			var rr := clampf(norm_r * radius * rng.randf_range(0.54, 0.80), 0.34, radius * 0.80)
			var is_core := (norm_r < 0.48)
			var fw := rng.randf_range(0.36, 0.54) if is_core else rng.randf_range(0.28, 0.44)
			var fh := rng.randf_range(0.46, 0.76) if is_core else rng.randf_range(0.32, 0.54)
			var ph_v := float(fi) * 1.73 + rng.randf_range(0.0, 2.5)
			var spd_v := rng.randf_range(3.8, 5.6)
			var w_sc_v := rng.randf_range(0.72, 1.12)
			var skew_v := rng.randf_range(-0.28, 0.28)
			var cross_ang := rng.randf_range(58.0, 78.0)
			var base_p := Vector3(cos(ang) * rr, fh * 0.44, sin(ang) * rr)
			for rot_deg: float in [0.0, cross_ang]:
				var eul := Vector3(deg_to_rad(rng.randf_range(-5.0, 5.0)), ang + deg_to_rad(rot_deg), deg_to_rad(rng.randf_range(-6.0, 6.0)))
				var xfm := Transform3D(Basis.from_euler(eul).scaled(Vector3(fw, fh, 1.0)), base_p)
				fmm.set_instance_transform(inst_idx, xfm)
				fmm.set_instance_custom_data(inst_idx, Color(ph_v, spd_v, w_sc_v, skew_v))
				inst_idx += 1
		var fmmi := MultiMeshInstance3D.new()
		fmmi.name = "FireFlameTongues_MM"
		fmmi.multimesh = fmm
		fmmi.material_override = fmat
		fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		holder.add_child(fmmi)

		# Layer 3A: Restrained Charcoal Smoke Wisps (never turns into opaque fog veil over fighters!)
		var smoke_gp := GPUParticles3D.new()
		smoke_gp.name = "FireBlackSmoke"
		smoke_gp.amount = 14
		smoke_gp.lifetime = 2.1
		smoke_gp.preprocess = 0.55
		smoke_gp.position = Vector3(0.0, 0.52, 0.0)
		var spmat := ParticleProcessMaterial.new()
		spmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		spmat.emission_box_extents = Vector3(radius * 0.58, 0.14, radius * 0.58)
		spmat.direction = Vector3(0.26, 1.0, -0.14)
		spmat.spread = 22.0
		spmat.initial_velocity_min = 0.85
		spmat.initial_velocity_max = 1.65
		spmat.gravity = Vector3(0.16, 0.22, -0.06)
		spmat.damping_min = 0.2
		spmat.damping_max = 0.5
		spmat.scale_min = 0.42
		spmat.scale_max = 0.80
		var smoke_ramp := GradientTexture1D.new()
		var sgrad := Gradient.new()
		sgrad.offsets = PackedFloat32Array([0.0, 0.22, 0.68, 1.0])
		sgrad.colors = PackedColorArray([
			Color(0.08, 0.065, 0.06, 0.0),
			Color(0.09, 0.08, 0.075, 0.28),
			Color(0.12, 0.11, 0.105, 0.15),
			Color(0.15, 0.14, 0.14, 0.0),
		])
		smoke_ramp.gradient = sgrad
		spmat.color_ramp = smoke_ramp
		smoke_gp.process_material = spmat

		var smoke_qm := QuadMesh.new()
		smoke_qm.size = Vector2(1.18, 1.18)
		var smoke_qmat := StandardMaterial3D.new()
		smoke_qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke_qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke_qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		smoke_qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smoke_qmat.vertex_color_use_as_albedo = true
		smoke_qmat.albedo_texture = _make_radial_tex(0.88, 0.06)
		smoke_qm.material = smoke_qmat
		smoke_gp.draw_pass_1 = smoke_qm
		smoke_gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke_gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		holder.add_child(smoke_gp)

		# Layer 3B: Swirling Golden-Orange Flying Sparks & Embers (BLEND_MODE_MIX avoids #FFFFFF additive blowout!)
		var ember_gp := GPUParticles3D.new()
		ember_gp.name = "FireEmberSparks"
		ember_gp.amount = 34
		ember_gp.lifetime = 1.45
		ember_gp.preprocess = 0.40
		ember_gp.position = Vector3(0.0, 0.25, 0.0)
		var epmat := ParticleProcessMaterial.new()
		epmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		epmat.emission_box_extents = Vector3(radius * 0.68, 0.20, radius * 0.68)
		epmat.direction = Vector3(0.18, 1.0, -0.10)
		epmat.spread = 38.0
		epmat.initial_velocity_min = 1.65
		epmat.initial_velocity_max = 3.45
		epmat.gravity = Vector3(0.22, -0.45, -0.12)
		epmat.scale_min = 0.36
		epmat.scale_max = 0.92
		var ember_ramp := GradientTexture1D.new()
		var egrad := Gradient.new()
		egrad.offsets = PackedFloat32Array([0.0, 0.35, 0.80, 1.0])
		egrad.colors = PackedColorArray([
			Color(1.0, 0.82, 0.36, 0.90),
			Color(0.98, 0.46, 0.08, 0.86),
			Color(0.90, 0.20, 0.04, 0.64),
			Color(0.70, 0.08, 0.02, 0.0),
		])
		ember_ramp.gradient = egrad
		epmat.color_ramp = ember_ramp
		ember_gp.process_material = epmat

		var ember_qm := QuadMesh.new()
		ember_qm.size = Vector2(0.085, 0.085)
		var ember_qmat := StandardMaterial3D.new()
		ember_qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ember_qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ember_qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		ember_qmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		ember_qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		ember_qmat.vertex_color_use_as_albedo = true
		ember_qmat.albedo_texture = _make_radial_tex(0.94, 0.03)
		ember_qm.material = ember_qmat
		ember_gp.draw_pass_1 = ember_qm
		ember_gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ember_gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		holder.add_child(ember_gp)

		# Layer 4: True Dynamic Flickering Fire OmniLight3D illuminating stone bridge, water & hero robes!
		fire_light = OmniLight3D.new()
		fire_light.name = "FireSeaLight"
		fire_light.light_color = Color(1.0, 0.40, 0.09)
		fire_light.light_energy = 0.92
		fire_light.omni_range = 7.4
		fire_light.omni_attenuation = 1.45
		fire_light.shadow_enabled = false
		fire_light.position = Vector3(0.0, 1.08, 0.0)
		holder.add_child(fire_light)

	elif kind in ["poison", "mist"]:
		var gp := GPUParticles3D.new()
		gp.amount = 28 if kind == "mist" else 18
		gp.lifetime = 2.4
		gp.preprocess = 0.55 if kind == "mist" else 0.45
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = radius * 0.86
		pmat.emission_ring_inner_radius = radius * 0.20
		pmat.emission_ring_height = 0.24 if kind == "mist" else 0.18
		pmat.direction = Vector3(0, 1, 0)
		pmat.spread = 26.0
		pmat.initial_velocity_min = 0.28
		pmat.initial_velocity_max = 0.72
		pmat.gravity = Vector3.ZERO
		pmat.scale_min = 0.58 if kind == "mist" else 0.35
		pmat.scale_max = 1.05 if kind == "mist" else 0.65
		pmat.color = Color(0.32, 0.82, 0.28, 0.46) if kind == "poison" else Color(0.94, 0.98, 0.99, 0.54)
		gp.process_material = pmat
		var qm := QuadMesh.new()
		qm.size = Vector2(0.76, 0.76) if kind == "mist" else Vector2(0.58, 0.58)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.vertex_color_use_as_albedo = true
		qmat.albedo_texture = _make_radial_tex(0.95, 0.05)
		qm.material = qmat
		gp.draw_pass_1 = qm
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		holder.add_child(gp)

	_patches.append({
		"kind": kind,
		"pos": pos,
		"radius": radius,
		"turns": turns,
		"node": holder,
		"fire_light": fire_light,
		"seed": absf(pos.x * 1.7 + pos.z * 2.3),
	})


func spawn_water_ripple(pos: Vector3) -> void:
	_spawn_patch("water_ripple", Vector3(pos.x, -0.46, pos.z), 1.35, 3)
	var splash := Node3D.new()
	splash.position = Vector3(pos.x, -0.44, pos.z)
	add_child(splash)

	var foam_mat := StandardMaterial3D.new()
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	foam_mat.albedo_color = Color(0.84, 0.96, 0.94, 0.72)
	if ResourceLoader.exists("res://assets/textures/props/water_foam_soft.png"):
		foam_mat.albedo_texture = load("res://assets/textures/props/water_foam_soft.png")
	var foam_mi := MeshInstance3D.new()
	var fpm := PlaneMesh.new()
	fpm.size = Vector2(2.8, 2.8)
	foam_mi.mesh = fpm
	foam_mi.material_override = foam_mat
	foam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.add_child(foam_mi)

	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.albedo_color = Color(0.76, 0.92, 0.90, 0.42)
	for j in range(10):
		var a2 := float(j) * (TAU / 10.0) + 0.25
		var drop := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.032 + float(j % 2) * 0.018
		sm.height = sm.radius * 2.0
		drop.mesh = sm
		drop.material_override = sp_mat
		drop.position = Vector3(cos(a2) * (0.48 + float(j % 3) * 0.16), 0.28 + float(j % 3) * 0.16, sin(a2) * (0.48 + float(j % 3) * 0.16))
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		splash.add_child(drop)

	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(splash, "scale", Vector3(1.24, 1.08, 1.24), 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(foam_mat, "albedo_color:a", 0.0, 0.65).set_delay(0.75)
	tw.tween_property(sp_mat, "albedo_color:a", 0.0, 0.65).set_delay(0.75)
	tw.chain().tween_callback(splash.queue_free)


func _remove_patch(p: Dictionary) -> void:
	var nd: Node3D = p.get("node")
	if is_instance_valid(nd):
		nd.queue_free()
	_patches.erase(p)


func get_surface_at(pos: Vector3) -> String:
	for i in range(_patches.size() - 1, -1, -1):
		var p: Dictionary = _patches[i]
		var pp: Vector3 = p["pos"]
		if absf(pp.y - pos.y) > 1.65:
			continue
		if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= float(p["radius"]):
			return String(p["kind"])
	if is_in_creek(pos):
		return "water"
	return ""


func advance_round() -> void:
	for p in _patches.duplicate():
		p["turns"] = int(p["turns"]) - 1
		if int(p["turns"]) <= 0:
			_remove_patch(p)


func clear_all() -> void:
	for p in _patches.duplicate():
		_remove_patch(p)
	_patches.clear()
	for sn: Node3D in _shard_nodes:
		if is_instance_valid(sn):
			sn.queue_free()
	_shard_nodes.clear()


func reset_jars() -> void:
	for sn: Node3D in _shard_nodes:
		if is_instance_valid(sn):
			sn.queue_free()
	_shard_nodes.clear()
	for j: Dictionary in _jars:
		j["broken"] = false
		var nd: Node3D = j.get("node", null) as Node3D
		if nd != null and is_instance_valid(nd):
			nd.visible = true


func _process(delta: float) -> void:
	_t += delta
	for p in _patches:
		if String(p["kind"]) == "fire" and is_instance_valid(p["node"]):
			var fl: OmniLight3D = p.get("fire_light", null)
			if fl != null and is_instance_valid(fl):
				var sd := float(p.get("seed", 0.0))
				var flicker := 0.88 + 0.14 * sin(_t * 11.4 + sd) + 0.08 * sin(_t * 23.1 + sd * 1.9) + 0.05 * cos(_t * 37.0)
				fl.light_energy = 2.65 * clampf(flicker, 0.72, 1.22)
				fl.position = Vector3(sin(_t * 9.2 + sd) * 0.09, 1.18 + sin(_t * 14.5 + sd) * 0.07, cos(_t * 8.1 + sd) * 0.09)
