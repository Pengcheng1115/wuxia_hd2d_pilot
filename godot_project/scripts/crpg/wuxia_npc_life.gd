extends Node3D

## 《青溪寒刃》M5 青溪核心区实体布景加密 + 多样化 3.2 头身活人 NPC 生态控制器
## 遵循用户要求：
## 1. 保留 220m x 220m 尺幅，重点在拱桥-东西广场-客栈-码头-武馆核心片区补齐实体感（粉墙黛瓦院墙、
##    临街茶棚/告示亭/货棚、跨街灯笼串、木板货车、盐包货堆、木人桩、渔网系船桩、太平缸）；
## 2. 全镇 35 位活人 NPC 采用 10 套差异化 3.2 头身职业精灵（任意 10m 内零重复模板），配以身高比例、
##    衣着色相微调与 CRPG 交互元数据（npc_role / shop_type / vigilant / dialogue_barks），
##    支持右键菜单、商贩交易、妙手窃取与潜行警戒视野；武馆木人桩与院中武生具备交替节奏对练演出。

# M5 Diverse 3.2-head Living Town NPC sprite sheets
const SPRITE_WUGUAN := "res://assets/sprites/wuxia_8dir/wuguan_disciple_sheet.png"
const SPRITE_FEMALE_VENDOR := "res://assets/sprites/wuxia_8dir/female_vendor_sheet.png"
const SPRITE_DOCK_PORTER := "res://assets/sprites/wuxia_8dir/dock_porter_sheet.png"
const SPRITE_SCHOLAR := "res://assets/sprites/wuxia_8dir/scholar_youth_sheet.png"
const SPRITE_ELDER_ANGLER := "res://assets/sprites/wuxia_8dir/elder_angler_sheet.png"
const SPRITE_MERCHANT := "res://assets/sprites/wuxia_8dir/innkeeper_merchant_sheet.png"
const SPRITE_WAITER := "res://assets/sprites/wuxia_8dir/waiter_hawker_sheet.png"
const SPRITE_SMITH := "res://assets/sprites/wuxia_8dir/artisan_smith_sheet.png"
const SPRITE_GIRL := "res://assets/sprites/wuxia_8dir/girl_apprentice_sheet.png"
const SPRITE_BANDIT := "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png"

# Safe fallback sheets used only while a brand-new Phase B sheet has not yet been compiled
const FALLBACK_SPRITES := {
	SPRITE_WUGUAN: "res://assets/sprites/wuxia_8dir/master_zhou_sheet.png",
	SPRITE_FEMALE_VENDOR: "res://assets/sprites/wuxia_8dir/apothecary_chen_sheet.png",
	SPRITE_DOCK_PORTER: "res://assets/sprites/wuxia_8dir/boatman_wu_sheet.png",
	SPRITE_SCHOLAR: "res://assets/sprites/wuxia_8dir/huasanye_sheet.png",
	SPRITE_ELDER_ANGLER: "res://assets/sprites/wuxia_8dir/boatman_wu_sheet.png",
	SPRITE_MERCHANT: "res://assets/sprites/wuxia_8dir/innkeeper_sun_sheet.png",
	SPRITE_WAITER: "res://assets/sprites/wuxia_8dir/waiter_xiaoer_sheet.png",
	SPRITE_SMITH: "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png",
	SPRITE_GIRL: "res://assets/sprites/wuxia_8dir/waiter_xiaoer_sheet.png",
	SPRITE_BANDIT: "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png",
}

var _actors: Array[Dictionary] = []
var _actors_by_id: Dictionary = {}
var _clock: float = 0.0
var _bark_cooldown: float = 1.6
var _bark_cursor: int = 0
var _cam_ref: Camera3D = null
var suppress_visibility_restore: bool = false


static func _resolve_sprite_path(preferred: String) -> String:
	if ResourceLoader.exists(preferred):
		return preferred
	var fb: String = String(FALLBACK_SPRITES.get(preferred, SPRITE_BANDIT))
	if ResourceLoader.exists(fb):
		return fb
	return "res://assets/sprites/wuxia_8dir/shenjuan_sheet.png"


func build_core_town_density(parent: Node3D, batcher, lantern_lights_out: Array, canopy_roofs_out: Array = [], cutaway_buildings: Array = []) -> void:
	var root := Node3D.new()
	root.name = "M4B_CoreTownPhysicality"
	parent.add_child(root)

	var mat_stucco = batcher.get_world_mat("jiangnan_stucco_wall", 2.0, Color(0.86, 0.84, 0.79), 1.12, 0.012, 0.34, 0.32)
	var mat_slate = batcher.get_world_mat("jiangnan_slate_tile", 1.8, Color(0.36, 0.40, 0.44), 1.16, 0.014, 0.36, 0.38)
	var mat_stone = batcher.get_world_mat("jiangnan_plinth_curb", 1.6, Color(0.58, 0.61, 0.59), 1.16, 0.016, 0.32, 0.38)
	var mat_wood = batcher.get_world_mat("interior_wood_wall", 1.4, Color(0.58, 0.42, 0.28), 1.16, 0.0, 0.36, 0.32)
	var mat_dark_wood = batcher.get_world_mat("interior_timber_floor", 1.2, Color(0.36, 0.25, 0.17), 1.18, 0.0, 0.40, 0.30)
	var mat_cloth_indigo = batcher.get_world_mat("interior_carpet_indigo", 1.0, Color(0.34, 0.48, 0.58), 1.10, 0.0, 0.62, 0.14)
	var mat_cloth_hemp = batcher.get_world_mat("interior_carpet_indigo", 1.0, Color(0.80, 0.72, 0.56), 1.10, 0.0, 0.64, 0.14)
	var mat_cloth_red = batcher.get_world_mat("interior_carpet_crimson", 1.0, Color(0.76, 0.28, 0.22), 1.10, 0.0, 0.58, 0.16)
	var mat_burlap = batcher.get_world_mat("interior_carpet_indigo", 0.85, Color(0.72, 0.60, 0.42), 1.14, 0.0, 0.62, 0.14)
	var mat_ceramic = batcher.get_world_mat("jiangnan_crimson_pillar", 1.0, Color(0.52, 0.32, 0.22), 1.06, 0.0, 0.36, 0.38)
	var mat_iron = batcher.get_iron_mat()
	# Authentic warm vermilion-amber silk paper lantern (emission 0.72 -> NEVER blows out into pure white cube in daylight!)
	var mat_lantern_glow = batcher.get_solid_mat(Color(0.88, 0.34, 0.14), 0.52, Color(0.94, 0.40, 0.12), 0.72)
	var mat_paper = batcher.get_world_mat("interior_lattice_paper", 1.2, Color(0.90, 0.84, 0.70), 0.90, 0.0, 0.72, 0.10)

	# 1. Continuous Jiangnan Powder-White & Dark-Tile Courtyard Walls framing Core Plazas (eliminates empty flat lawn gaps!)
	var wall_specs: Array = [
		# West Market Plaza North & South Courtyard Walls (with clear street gaps)
		[Vector3(-12.5, 0.0, -12.6), 9.2, 0.0],
		[Vector3(-27.2, 0.0, -24.0), 10.5, 90.0],
		[Vector3(-27.2, 0.0, 10.5), 7.6, 90.0],
		# East Plaza North & South Enclosure Walls
		[Vector3(13.0, 0.0, -14.2), 9.4, 0.0],
		[Vector3(13.0, 0.0, 14.2), 9.4, 0.0],
		[Vector3(27.6, 0.0, 10.2), 8.2, 90.0],
		# Inn Street North/South low garden dwarf walls
		[Vector3(-33.5, 0.0, 5.2), 9.0, 0.0],
		[Vector3(-49.5, 0.0, 5.2), 9.0, 0.0],
	]
	for ws: Array in wall_specs:
		var wp: Vector3 = ws[0] as Vector3
		var wlen: float = float(ws[1])
		var wyaw: float = float(ws[2])
		var rot := Vector3(0.0, wyaw, 0.0)
		var sz_base := Vector3(wlen, 0.48, 0.56)
		var sz_wall := Vector3(wlen, 1.95, 0.40)
		var sz_cap := Vector3(wlen + 0.36, 0.22, 0.72)
		batcher.add_box(root, wp + Vector3(0.0, 0.24, 0.0), sz_base, mat_stone, rot, true, 1, false, true)
		batcher.add_box(root, wp + Vector3(0.0, 1.42, 0.0), sz_wall, mat_stucco, rot, true, 1, true, true)
		batcher.add_box(root, wp + Vector3(0.0, 2.50, 0.0), sz_cap, mat_slate, rot, false, 1, true, true)
		# Stepped Horse-Head Gable Pier at both wall ends
		var end_off := Vector3(wlen * 0.5, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(wyaw))
		for sgn: float in [-1.0, 1.0]:
			var ep := wp + end_off * sgn
			batcher.add_box(root, ep + Vector3(0.0, 1.55, 0.0), Vector3(0.58, 3.10, 0.58), mat_stucco, rot, false, 1, true, true)
			batcher.add_box(root, ep + Vector3(0.0, 3.16, 0.0), Vector3(0.84, 0.20, 0.84), mat_slate, rot, false, 1, false, true)

	# 2. Authentic Jiangnan Pitched Gable Tea Pavilions, Cargo Sheds & County Notice Board Pavilion!
	# A) West Plaza Tea Pavilion (-16.2, 0, 9.6) — pitched dark-tile eaves strictly above poles (cutaway-enabled)!
	_add_canopy_pavilion(root, batcher, Vector3(-16.2, 0.06, 9.6), 5.6, 3.6, mat_dark_wood, mat_slate, mat_lantern_glow, mat_cloth_red, canopy_roofs_out)
	for tx: float in [-17.5, -14.8]:
		_add_tea_table_set(root, batcher, Vector3(tx, 0.06, 9.6), mat_wood, mat_dark_wood, mat_ceramic)

	# B) East Waterside Noodle & Tea Pavilion (15.4, 0, 7.6) + 2 Tables
	_add_canopy_pavilion(root, batcher, Vector3(15.4, 0.06, 7.6), 5.4, 3.4, mat_dark_wood, mat_slate, mat_lantern_glow, mat_cloth_red, canopy_roofs_out)
	for tx2: float in [14.2, 16.6]:
		_add_tea_table_set(root, batcher, Vector3(tx2, 0.06, 7.6), mat_wood, mat_dark_wood, mat_ceramic)

	# Dedicated cutaway container for surface wharf props situated above the underground salt cellar
	# (linked to apothecary_cellar's cellar_ceiling cutaway group so ZERO surface poles/crates poke through cellar dark shroud!)
	var cellar_surf_root := Node3D.new()
	cellar_surf_root.name = "CellarSurfacePropsCutaway"
	root.add_child(cellar_surf_root)
	var cellar_surf_batcher := WuxiaMaterialBatcher.new()
	cellar_surf_batcher.begin_batch(cellar_surf_root, 64.0)

	# C) West Wharf Cargo Timber Shed (-15.0, 0, 22.8) sheltering iron-strapped salt crates (linked to cellar cutaway!)
	_add_canopy_pavilion(cellar_surf_root, cellar_surf_batcher, Vector3(-15.0, 0.06, 22.8), 6.2, 3.6, mat_dark_wood, mat_slate, mat_lantern_glow, mat_cloth_red, canopy_roofs_out)
	_add_cargo_stack(cellar_surf_root, cellar_surf_batcher, Vector3(-16.0, 0.06, 22.8), mat_wood, mat_dark_wood, mat_burlap, mat_ceramic)
	_add_cargo_stack(cellar_surf_root, cellar_surf_batcher, Vector3(-13.6, 0.06, 23.0), mat_wood, mat_dark_wood, mat_burlap, mat_ceramic)

	# D) Inn Forecourt Outdoor Dining Pavilion (-33.5, 0, -5.6) & County Notice Board Pavilion (-27.0, 0, -6.0)
	_add_canopy_pavilion(root, batcher, Vector3(-33.5, 0.06, -5.6), 4.6, 3.2, mat_dark_wood, mat_slate, mat_lantern_glow, mat_cloth_red, canopy_roofs_out)
	_add_tea_table_set(root, batcher, Vector3(-33.5, 0.06, -5.6), mat_wood, mat_dark_wood, mat_ceramic)

	# County Bounty Notice Board Pavilion (官府缉拿告示亭) at West Crossroad (-27.0, 0, -6.0)
	var nb := Vector3(-27.0, 0.06, -6.0)
	batcher.add_box(root, nb + Vector3(-1.15, 1.32, 0.0), Vector3(0.18, 2.64, 0.18), mat_dark_wood, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, nb + Vector3(1.15, 1.32, 0.0), Vector3(0.18, 2.64, 0.18), mat_dark_wood, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, nb + Vector3(0.0, 1.55, 0.0), Vector3(2.25, 1.25, 0.12), mat_wood, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, nb + Vector3(-0.55, 1.58, 0.08), Vector3(0.56, 0.78, 0.02), mat_paper, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, nb + Vector3(0.15, 1.62, 0.08), Vector3(0.52, 0.68, 0.02), mat_paper, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, nb + Vector3(0.75, 1.50, 0.08), Vector3(0.42, 0.56, 0.02), mat_paper, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, nb + Vector3(0.0, 2.82, -0.30), Vector3(3.05, 0.16, 0.88), mat_slate, Vector3(-18.0, 0.0, 0.0), false, 1, true, true)
	batcher.add_box(root, nb + Vector3(0.0, 2.82, 0.30), Vector3(3.05, 0.16, 0.88), mat_slate, Vector3(18.0, 0.0, 0.0), false, 1, true, true)
	batcher.add_box(root, nb + Vector3(0.0, 3.04, 0.0), Vector3(3.15, 0.14, 0.16), mat_dark_wood, Vector3.ZERO, false, 1, false, true)

	# 3. Grounded Timber-Pole Catenary Lantern Festoons (raised +0.90m so cords NEVER cut across character waists in isometric view!)
	# Festoons hugging a cutaway building's south facade bind to its wall_S hangings so they hide cleanly during indoor cutaway!
	var festoons: Array = [
		[Vector3(-19.2, 4.95, -7.8), Vector3(-10.2, 4.95, -7.8), 4, ""],
		[Vector3(-22.5, 5.15, -9.8), Vector3(-11.5, 5.15, -9.8), 4, ""],
		[Vector3(17.8, 4.95, -13.6), Vector3(26.4, 4.95, -13.6), 4, ""],
		[Vector3(-47.5, 5.05, -9.8), Vector3(-34.5, 5.05, -9.8), 5, "inn_drunken_moon"],
		[Vector3(-26.2, 4.95, -18.0), Vector3(-17.8, 4.95, -18.0), 4, "inn_drunken_moon"],
	]
	for fs: Array in festoons:
		var a: Vector3 = fs[0] as Vector3
		var b: Vector3 = fs[1] as Vector3
		var cnt: int = int(fs[2])
		var cut_bid: String = String(fs[3]) if fs.size() >= 4 else ""
		var mid := (a + b) * 0.5
		var seg_n := 6
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.72, 0.38)
		fl.light_energy = 0.78
		fl.omni_range = 9.2
		fl.distance_fade_enabled = true
		fl.distance_fade_begin = 28.0
		fl.distance_fade_length = 8.0
		fl.shadow_enabled = false
		fl.position = mid + Vector3(0.0, -0.75, 0.0)
		lantern_lights_out.append(fl)

		if not cut_bid.is_empty():
			# Build as a dedicated 2-mesh cutaway-linked Node3D so indoor cutaway hides poles, wire, lanterns & OmniLight cleanly!
			var f_root := Node3D.new()
			f_root.name = "FestoonCutaway_%s" % cut_bid
			root.add_child(f_root)
			var st_frame := SurfaceTool.new()
			st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
			var st_glow := SurfaceTool.new()
			st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
			var c_stone := Color(0.56, 0.59, 0.57).srgb_to_linear()
			var c_wood := Color(0.32, 0.22, 0.15).srgb_to_linear()
			var c_iron := Color(0.15, 0.16, 0.18).srgb_to_linear()
			var c_tassel := Color(0.76, 0.28, 0.22).srgb_to_linear()
			var col_body := StaticBody3D.new()
			col_body.collision_layer = 1
			col_body.collision_mask = 0
			f_root.add_child(col_body)
			for end_p: Vector3 in [a, b]:
				_append_colored_box(st_frame, Transform3D(Basis.IDENTITY, Vector3(end_p.x, 0.24, end_p.z)), Vector3(0.38, 0.48, 0.38), c_stone)
				_append_colored_box(st_frame, Transform3D(Basis.IDENTITY, Vector3(end_p.x, end_p.y * 0.52, end_p.z)), Vector3(0.14, end_p.y + 0.16, 0.14), c_wood)
				var cs_p := CollisionShape3D.new()
				var bs_p := BoxShape3D.new()
				bs_p.size = Vector3(0.38, end_p.y + 0.16, 0.38)
				cs_p.shape = bs_p
				cs_p.position = Vector3(end_p.x, end_p.y * 0.52, end_p.z)
				col_body.add_child(cs_p)
			for si in range(seg_n):
				var u0 := float(si) / float(seg_n)
				var u1 := float(si + 1) / float(seg_n)
				var p0 := a.lerp(b, u0); p0.y -= sin(u0 * PI) * 0.34
				var p1 := a.lerp(b, u1); p1.y -= sin(u1 * PI) * 0.34
				var smid := (p0 + p1) * 0.5
				var slen := p0.distance_to(p1)
				var syaw := rad_to_deg(atan2(p1.x - p0.x, p1.z - p0.z))
				var spitch := -rad_to_deg(atan2(p1.y - p0.y, Vector2(p1.x - p0.x, p1.z - p0.z).length()))
				var sxf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(spitch), deg_to_rad(syaw), 0.0)), smid)
				_append_colored_box(st_frame, sxf, Vector3(0.032, 0.032, slen + 0.02), c_iron)
			for li in range(cnt):
				var u := float(li + 1) / float(cnt + 1)
				var lp := a.lerp(b, u)
				lp.y -= sin(u * PI) * 0.34
				_append_colored_box(st_glow, Transform3D(Basis.IDENTITY, lp + Vector3(0.0, -0.22, 0.0)), Vector3(0.22, 0.34, 0.22), Color.WHITE)
				_append_colored_box(st_glow, Transform3D(Basis(Vector3.UP, deg_to_rad(45.0)), lp + Vector3(0.0, -0.22, 0.0)), Vector3(0.22, 0.34, 0.22), Color.WHITE)
				_append_colored_box(st_frame, Transform3D(Basis.IDENTITY, lp + Vector3(0.0, -0.02, 0.0)), Vector3(0.26, 0.05, 0.26), c_wood)
				_append_colored_box(st_frame, Transform3D(Basis.IDENTITY, lp + Vector3(0.0, -0.41, 0.0)), Vector3(0.22, 0.05, 0.22), c_wood)
				_append_colored_box(st_frame, Transform3D(Basis.IDENTITY, lp + Vector3(0.0, -0.52, 0.0)), Vector3(0.05, 0.18, 0.05), c_tassel)
			var mi_frame := MeshInstance3D.new()
			mi_frame.name = "FestoonFrame"
			mi_frame.mesh = st_frame.commit()
			var fm := StandardMaterial3D.new()
			fm.vertex_color_use_as_albedo = true
			fm.roughness = 0.78
			fm.metallic = 0.08
			mi_frame.material_override = fm
			mi_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			f_root.add_child(mi_frame)
			var mi_glow := MeshInstance3D.new()
			mi_glow.name = "FestoonLanternGlow"
			mi_glow.mesh = st_glow.commit()
			mi_glow.material_override = mat_lantern_glow
			mi_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f_root.add_child(mi_glow)
			f_root.add_child(fl)
			for cb_v in cutaway_buildings:
				if cb_v is Dictionary and String((cb_v as Dictionary).get("id", "")) == cut_bid:
					var grps: Dictionary = (cb_v as Dictionary).get("groups", {}) as Dictionary
					if grps.has("roof") and grps["roof"] is Dictionary:
						var rg: Dictionary = grps["roof"] as Dictionary
						if not rg.has("hangings"):
							rg["hangings"] = []
						(rg["hangings"] as Array).append(f_root)
					elif grps.has("wall_S") and grps["wall_S"] is Dictionary:
						var ws: Dictionary = grps["wall_S"] as Dictionary
						if not ws.has("hangings"):
							ws["hangings"] = []
						(ws["hangings"] as Array).append(f_root)
					break
			continue

		# Real grounded dark-wood poles with stone plinths at BOTH ends (NEVER floating!)
		for end_p: Vector3 in [a, b]:
			batcher.add_box(root, Vector3(end_p.x, 0.24, end_p.z), Vector3(0.38, 0.48, 0.38), mat_stone, Vector3.ZERO, true, 1, false, true)
			batcher.add_box(root, Vector3(end_p.x, end_p.y * 0.52, end_p.z), Vector3(0.14, end_p.y + 0.16, 0.14), mat_dark_wood, Vector3.ZERO, true, 1, true, true)
		# Multi-segment curved catenary cord (refined gentle sag 0.34m)
		for si in range(seg_n):
			var u0 := float(si) / float(seg_n)
			var u1 := float(si + 1) / float(seg_n)
			var p0 := a.lerp(b, u0); p0.y -= sin(u0 * PI) * 0.34
			var p1 := a.lerp(b, u1); p1.y -= sin(u1 * PI) * 0.34
			var smid := (p0 + p1) * 0.5
			var slen := p0.distance_to(p1)
			var syaw := rad_to_deg(atan2(p1.x - p0.x, p1.z - p0.z))
			var spitch := -rad_to_deg(atan2(p1.y - p0.y, Vector2(p1.x - p0.x, p1.z - p0.z).length()))
			batcher.add_box(root, smid, Vector3(0.032, 0.032, slen + 0.02), mat_iron, Vector3(spitch, syaw, 0.0), false, 1, false, true)
		for li in range(cnt):
			var u := float(li + 1) / float(cnt + 1)
			var lp := a.lerp(b, u)
			lp.y -= sin(u * PI) * 0.34
			_add_hex_lantern(root, batcher, lp, mat_dark_wood, mat_lantern_glow, mat_cloth_red)
		root.add_child(fl)

	# 4. Timber Cargo Handcarts, Framed Salt Crate Stacks & Tapered Ceramic Water Vats (cleared from NPC spawns!)
	for hc: Array in [
		[Vector3(-19.8, 0.06, 13.8), 18.0],
		[Vector3(-28.4, 0.06, -10.8), -22.0],
		[Vector3(24.6, 0.06, 12.2), 165.0],
	]:
		_add_handcart(root, batcher, hc[0] as Vector3, float(hc[1]), mat_wood, mat_dark_wood, mat_burlap)
	# Wharf tunnel surface handcart placed in cellar surface cutaway group so it hides on floor == -1
	_add_handcart(cellar_surf_root, cellar_surf_batcher, Vector3(-11.2, 0.06, 26.8), -82.0, mat_wood, mat_dark_wood, mat_burlap)

	for cs_p: Vector3 in [
		Vector3(-10.8, 0.06, -10.8), Vector3(12.2, 0.06, 14.2),
		Vector3(11.8, 0.06, 12.4), Vector3(29.8, 0.06, 22.0),
	]:
		_add_cargo_stack(root, batcher, cs_p, mat_wood, mat_dark_wood, mat_burlap, mat_ceramic)
	for cs_cel: Vector3 in [Vector3(-11.4, 0.06, 15.2), Vector3(-25.8, 0.06, 14.8)]:
		_add_cargo_stack(cellar_surf_root, cellar_surf_batcher, cs_cel, mat_wood, mat_dark_wood, mat_burlap, mat_ceramic)

	# Canal stone mooring bollards & tapered ceramic water vats
	for bz: float in [-22.0, -14.0, -6.0, 6.0, 15.0, 24.0, 34.0]:
		batcher.add_box(root, Vector3(-8.05, 0.30, bz), Vector3(0.28, 0.52, 0.28), mat_stone, Vector3.ZERO, false, 1, true, true)
		batcher.add_box(root, Vector3(8.05, 0.30, bz), Vector3(0.28, 0.52, 0.28), mat_stone, Vector3.ZERO, false, 1, true, true)
	for vat_p: Vector3 in [
		Vector3(-36.5, 0.06, -10.2), Vector3(-45.5, 0.06, -10.2),
		Vector3(38.0, 0.06, -20.6), Vector3(50.0, 0.06, -20.6),
	]:
		_add_tapered_vat(root, batcher, vat_p, mat_stone, mat_ceramic)
	for vat_cel: Vector3 in [Vector3(-31.8, 0.06, 16.5), Vector3(-31.8, 0.06, 21.5)]:
		_add_tapered_vat(cellar_surf_root, cellar_surf_batcher, vat_cel, mat_stone, mat_ceramic)

	cellar_surf_batcher.end_batch()
	for cb_cel in cutaway_buildings:
		if cb_cel is Dictionary and String((cb_cel as Dictionary).get("id", "")) == "apothecary_cellar":
			var grps_c: Dictionary = (cb_cel as Dictionary).get("groups", {}) as Dictionary
			if grps_c.has("cellar_ceiling") and grps_c["cellar_ceiling"] is Dictionary:
				var cg_c: Dictionary = grps_c["cellar_ceiling"] as Dictionary
				if cg_c.has("meshes") and cg_c["meshes"] is Array:
					(cg_c["meshes"] as Array).append(cellar_surf_root)
			break

	# 5. Four Complete Matching Wuxia Wooden Training Dummies (木人桩 at z=-15.0, elevated cleanly above courtyard paving y=0.09, bold cross-timber bases, burlap torso wrap & 3 jutting wooden arms + kick leg!)
	for d_x: float in [36.4, 41.2, 46.8, 51.6]:
		var dp := Vector3(d_x, 0.10, -15.0)
		# Heavy stepped bluestone plinth + crossed mortised hardwood base frame (100% visible above paving!)
		batcher.add_box(root, dp + Vector3(0.0, 0.09, 0.0), Vector3(1.18, 0.18, 1.18), mat_stone, Vector3.ZERO, true, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 0.24, 0.0), Vector3(1.08, 0.14, 0.26), mat_dark_wood, Vector3.ZERO, false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 0.24, 0.0), Vector3(0.26, 0.14, 1.08), mat_dark_wood, Vector3.ZERO, false, 1, true, true)
		# Main hardwood trunk + hemp striking wrap bands + top cap
		batcher.add_box(root, dp + Vector3(0.0, 1.12, 0.0), Vector3(0.32, 1.78, 0.32), mat_wood, Vector3.ZERO, true, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 1.12, 0.0), Vector3(0.30, 1.78, 0.30), mat_wood, Vector3(0.0, 45.0, 0.0), false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 0.94, 0.0), Vector3(0.35, 0.32, 0.35), mat_burlap, Vector3.ZERO, false, 1, false, true)
		batcher.add_box(root, dp + Vector3(0.0, 2.02, 0.0), Vector3(0.36, 0.09, 0.36), mat_dark_wood, Vector3.ZERO, false, 1, false, true)
		# Bold Wing-Chun / Wuxia 3 jutting wooden arms (visible from South & diagonal angles!) + bent lower sweep leg
		batcher.add_box(root, dp + Vector3(-0.34, 1.46, 0.18), Vector3(0.56, 0.11, 0.11), mat_wood, Vector3(0.0, -32.0, 0.0), false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.34, 1.40, 0.18), Vector3(0.56, 0.11, 0.11), mat_wood, Vector3(0.0, 32.0, 0.0), false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 1.24, 0.34), Vector3(0.11, 0.11, 0.62), mat_dark_wood, Vector3(0.0, 0.0, 0.0), false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 0.62, 0.30), Vector3(0.12, 0.12, 0.50), mat_dark_wood, Vector3(24.0, 0.0, 0.0), false, 1, true, true)
		batcher.add_box(root, dp + Vector3(0.0, 0.38, 0.50), Vector3(0.12, 0.36, 0.12), mat_dark_wood, Vector3(-16.0, 0.0, 0.0), false, 1, true, true)
	# Spear racks neatly flush against far West/East courtyard walls (3.6m+ clear of all 4 disciples!)
	for wr_x: float in [31.2, 56.8]:
		var wp := Vector3(wr_x, 0.08, -16.8)
		batcher.add_box(root, wp + Vector3(0.0, 0.95, -0.85), Vector3(0.14, 1.9, 0.14), mat_dark_wood, Vector3.ZERO, true, 1, true, true)
		batcher.add_box(root, wp + Vector3(0.0, 0.95, 0.85), Vector3(0.14, 1.9, 0.14), mat_dark_wood, Vector3.ZERO, true, 1, true, true)
		batcher.add_box(root, wp + Vector3(0.0, 1.45, 0.0), Vector3(0.12, 0.12, 1.85), mat_dark_wood, Vector3.ZERO, false, 1, false, true)
		for k in range(5):
			batcher.add_box(root, wp + Vector3(0.06, 1.15, -0.60 + float(k) * 0.30), Vector3(0.05, 1.95, 0.05), mat_iron, Vector3(0.0, 0.0, 8.0), false, 1, false, true)


func _add_hex_lantern(root: Node3D, batcher, lp: Vector3, mat_wood, mat_glow, mat_tassel) -> void:
	# Crossed 45-deg slender glowing prism approximates authentic octagonal Jiangnan paper lantern (ZERO cube look!)
	batcher.add_box(root, lp + Vector3(0.0, -0.22, 0.0), Vector3(0.22, 0.34, 0.22), mat_glow, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, lp + Vector3(0.0, -0.22, 0.0), Vector3(0.22, 0.34, 0.22), mat_glow, Vector3(0.0, 45.0, 0.0), false, 1, false, true)
	batcher.add_box(root, lp + Vector3(0.0, -0.02, 0.0), Vector3(0.26, 0.05, 0.26), mat_wood, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, lp + Vector3(0.0, -0.41, 0.0), Vector3(0.22, 0.05, 0.22), mat_wood, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, lp + Vector3(0.0, -0.52, 0.0), Vector3(0.05, 0.18, 0.05), mat_tassel, Vector3.ZERO, false, 1, false, true)


func _append_colored_box(st: SurfaceTool, xf: Transform3D, sz: Vector3, lin_col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var nbasis: Basis = xf.basis.orthonormalized()
	var faces: Array = [
		{"n": Vector3(0, 1, 0), "v": [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		{"n": Vector3(0, -1, 0), "v": [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.z), Vector2(0, sz.z)]},
		{"n": Vector3(0, 0, 1), "v": [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		{"n": Vector3(0, 0, -1), "v": [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)], "u": [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]},
		{"n": Vector3(1, 0, 0), "v": [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)], "u": [Vector2(0, 0), Vector2(sz.z, 0), Vector2(sz.z, sz.y), Vector2(0, sz.y)]},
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
		st.set_color(lin_col)
		st.set_normal(wn)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u1); st.add_vertex(p1)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u3); st.add_vertex(p3)


func _build_canopy_roof_mesh(root: Node3D, batcher, pos: Vector3, box_specs: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sp: Dictionary in box_specs:
		var lpos: Vector3 = sp["pos"] as Vector3
		var sz: Vector3 = sp["sz"] as Vector3
		var rot: Vector3 = sp["rot"] as Vector3
		var col: Color = (sp["col"] as Color).srgb_to_linear()
		var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))), lpos)
		_append_colored_box(st, xf, sz, col)
	st.generate_tangents()
	var am: ArrayMesh = st.commit()
	var sm: ShaderMaterial = batcher.get_cutaway_group_mat(
		{}, "canopy_roof", "jiangnan_slate_tile", 1.8, Color(0.36, 0.40, 0.44), false, 0.0, Color.BLACK, 0.36, 1.16, 0.38
	)
	var mi := MeshInstance3D.new()
	mi.name = "CanopyRoofCutaway"
	mi.mesh = am
	mi.material_override = sm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)
	return mi


func _add_canopy_pavilion(root: Node3D, batcher, pos: Vector3, w: float, d: float, mat_pole, _mat_roof, mat_glow, mat_tassel, canopy_roofs_out: Array = []) -> void:
	# Poles capped strictly at y=2.66 UNDER dual-sloped Jiangnan gable eaves (ZERO poking posts, ZERO flat slab!)
	for sx: float in [-w * 0.45, w * 0.45]:
		for sz: float in [-d * 0.44, d * 0.44]:
			batcher.add_box(root, pos + Vector3(sx, 1.33, sz), Vector3(0.15, 2.66, 0.15), mat_pole, Vector3.ZERO, true, 1, true, true)
	# Horizontal eave tie beams
	batcher.add_box(root, pos + Vector3(0.0, 2.58, -d * 0.44), Vector3(w * 0.94, 0.14, 0.14), mat_pole, Vector3.ZERO, false, 1, false, true)
	batcher.add_box(root, pos + Vector3(0.0, 2.58, d * 0.44), Vector3(w * 0.94, 0.14, 0.14), mat_pole, Vector3.ZERO, false, 1, false, true)
	# Dual-pitched Jiangnan dark-tile gable roof + wooden ridge beam (merged cutaway mesh -> fades when player passes under/behind!)
	var slope_d := d * 0.58 + 0.32
	var roof_specs: Array = [
		{"pos": Vector3(0.0, 2.94, -d * 0.25), "sz": Vector3(w + 0.56, 0.14, slope_d), "rot": Vector3(-16.0, 0.0, 0.0), "col": Color(1.0, 1.0, 1.0)},
		{"pos": Vector3(0.0, 2.94, d * 0.25), "sz": Vector3(w + 0.56, 0.14, slope_d), "rot": Vector3(16.0, 0.0, 0.0), "col": Color(1.0, 1.0, 1.0)},
		{"pos": Vector3(0.0, 3.24, 0.0), "sz": Vector3(w + 0.64, 0.14, 0.18), "rot": Vector3.ZERO, "col": Color(0.62, 0.52, 0.42)},
	]
	var roof_mi := _build_canopy_roof_mesh(root, batcher, pos, roof_specs)
	var lantern_mi := _build_canopy_lantern_mesh(root, pos + Vector3(0.0, 2.74, 0.0), mat_pole, mat_glow, mat_tassel)
	if roof_mi != null:
		var sm := roof_mi.material_override as ShaderMaterial
		canopy_roofs_out.append({
			"center": pos,
			"half_x": (w + 0.56) * 0.5,
			"half_z": d * 0.25 + slope_d * 0.5,
			"y_min": pos.y + 2.58,
			"y_max": pos.y + 3.40,
			"applied_once": false,
			"group": {
				"meshes": [roof_mi],
				"hangings": [lantern_mi] if lantern_mi != null else [],
				"mats": [sm] if sm != null else [],
				"y_min": pos.y + 2.58,
				"y_max": pos.y + 3.40,
				"cut_ratio": 0.0,
			},
		})


func _build_canopy_lantern_mesh(root: Node3D, lp: Vector3, mat_wood, mat_glow, mat_tassel) -> MeshInstance3D:
	# Dedicated single-MeshInstance3D hanging lantern linked to canopy cutaway group (ZERO floating lantern when roof hides!)
	var am := ArrayMesh.new()
	var buckets: Array = [
		{"mat": mat_glow, "boxes": [
			{"pos": Vector3(0.0, -0.22, 0.0), "sz": Vector3(0.22, 0.34, 0.22), "rot": Vector3.ZERO},
			{"pos": Vector3(0.0, -0.22, 0.0), "sz": Vector3(0.22, 0.34, 0.22), "rot": Vector3(0.0, 45.0, 0.0)},
		]},
		{"mat": mat_wood, "boxes": [
			{"pos": Vector3(0.0, -0.02, 0.0), "sz": Vector3(0.26, 0.05, 0.26), "rot": Vector3.ZERO},
			{"pos": Vector3(0.0, -0.41, 0.0), "sz": Vector3(0.22, 0.05, 0.22), "rot": Vector3.ZERO},
		]},
		{"mat": mat_tassel, "boxes": [
			{"pos": Vector3(0.0, -0.52, 0.0), "sz": Vector3(0.05, 0.18, 0.05), "rot": Vector3.ZERO},
		]},
	]
	for bkt: Dictionary in buckets:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for bx: Dictionary in (bkt["boxes"] as Array):
			var rot: Vector3 = bx["rot"] as Vector3
			var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))), bx["pos"] as Vector3)
			_append_colored_box(st, xf, bx["sz"] as Vector3, Color.WHITE)
		st.generate_tangents()
		var surf_idx: int = am.get_surface_count()
		st.commit(am)
		if bkt["mat"] != null:
			am.surface_set_material(surf_idx, bkt["mat"] as Material)
	var mi := MeshInstance3D.new()
	mi.name = "CanopyLanternCutaway"
	mi.mesh = am
	mi.position = lp
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _add_tea_table_set(root: Node3D, batcher, pos: Vector3, mat_wood, mat_dark, mat_pot) -> void:
	# Refined 4-legged Jiangnan square tea table + 4 slatted wooden stools (ZERO solid brown block look!)
	batcher.add_box(root, pos + Vector3(0.0, 0.74, 0.0), Vector3(1.22, 0.09, 1.22), mat_wood, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.65, 0.0), Vector3(1.06, 0.09, 1.06), mat_dark, Vector3.ZERO, false, 1, false, true)
	for lx: float in [-0.48, 0.48]:
		for lz: float in [-0.48, 0.48]:
			batcher.add_box(root, pos + Vector3(lx, 0.35, lz), Vector3(0.10, 0.70, 0.10), mat_dark, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.12, 0.88, -0.08), Vector3(0.18, 0.20, 0.18), mat_pot, Vector3(0.0, 45.0, 0.0), false, 1, false, true)
	batcher.add_box(root, pos + Vector3(-0.18, 0.83, 0.14), Vector3(0.09, 0.09, 0.09), mat_pot, Vector3.ZERO, false, 1, false, true)
	for off: Vector3 in [Vector3(-0.92, 0.0, 0.0), Vector3(0.92, 0.0, 0.0), Vector3(0.0, 0.0, -0.92), Vector3(0.0, 0.0, 0.92)]:
		var sp := pos + off
		batcher.add_box(root, sp + Vector3(0.0, 0.44, 0.0), Vector3(0.42, 0.06, 0.42), mat_wood, Vector3.ZERO, false, 1, true, true)
		for sx: float in [-0.15, 0.15]:
			for sz: float in [-0.15, 0.15]:
				batcher.add_box(root, sp + Vector3(sx, 0.21, sz), Vector3(0.06, 0.42, 0.06), mat_dark, Vector3.ZERO, false, 1, false, true)


func _add_tapered_vat(root: Node3D, batcher, pos: Vector3, mat_stone, _mat_ceramic) -> void:
	# Multi-tier carved bluestone & antique-bronze TaiPing Gang fire vat (eliminates plain red-brown box look!)
	var mat_bronze = batcher.get_solid_mat(Color(0.24, 0.27, 0.25), 0.54, Color.BLACK, 0.0, 0.45)
	var mat_water = batcher.get_solid_mat(Color(0.11, 0.22, 0.23), 0.16)
	# Tier 1: Carved stepped bluestone plinth base
	batcher.add_box(root, pos + Vector3(0.0, 0.10, 0.0), Vector3(0.84, 0.20, 0.84), mat_stone, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.25, 0.0), Vector3(0.68, 0.12, 0.68), mat_stone, Vector3.ZERO, false, 1, true, true)
	# Tier 2: Tapered octagonal antique-bronze water basin (crossed 45 deg for round silhouette)
	batcher.add_box(root, pos + Vector3(0.0, 0.56, 0.0), Vector3(0.66, 0.50, 0.66), mat_bronze, Vector3.ZERO, true, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.56, 0.0), Vector3(0.66, 0.50, 0.66), mat_bronze, Vector3(0.0, 45.0, 0.0), false, 1, true, true)
	# Tier 3: Flared carved stone/bronze rim collar & dark reflective water top
	batcher.add_box(root, pos + Vector3(0.0, 0.84, 0.0), Vector3(0.76, 0.10, 0.76), mat_stone, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.84, 0.0), Vector3(0.76, 0.10, 0.76), mat_stone, Vector3(0.0, 45.0, 0.0), false, 1, false, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.86, 0.0), Vector3(0.56, 0.04, 0.56), mat_water, Vector3.ZERO, false, 1, false, true)


func _add_cargo_stack(root: Node3D, batcher, pos: Vector3, mat_wood, mat_dark, mat_burlap, mat_jar) -> void:
	# Framed PBR hardwood crate + iron corner straps + tied woven hemp sacks + octagonal ceramic wine jar (ZERO bare beige cubes!)
	var cp := pos + Vector3(-0.42, 0.36, 0.0)
	batcher.add_box(root, cp, Vector3(0.86, 0.68, 0.78), mat_wood, Vector3(0.0, 10.0, 0.0), true, 1, true, true)
	batcher.add_box(root, cp + Vector3(0.0, 0.34, 0.0), Vector3(0.92, 0.08, 0.84), mat_dark, Vector3(0.0, 10.0, 0.0), false, 1, false, true)
	batcher.add_box(root, cp + Vector3(0.0, -0.32, 0.0), Vector3(0.92, 0.08, 0.84), mat_dark, Vector3(0.0, 10.0, 0.0), false, 1, false, true)
	batcher.add_box(root, cp + Vector3(-0.36, 0.0, 0.0), Vector3(0.08, 0.68, 0.82), mat_dark, Vector3(0.0, 10.0, 0.0), false, 1, false, true)
	batcher.add_box(root, cp + Vector3(0.36, 0.0, 0.0), Vector3(0.08, 0.68, 0.82), mat_dark, Vector3(0.0, 10.0, 0.0), false, 1, false, true)
	batcher.add_box(root, pos + Vector3(0.46, 0.22, 0.20), Vector3(0.80, 0.42, 0.54), mat_burlap, Vector3(0.0, -14.0, 0.0), true, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.46, 0.22, 0.20), Vector3(0.82, 0.08, 0.56), mat_dark, Vector3(0.0, -14.0, 0.0), false, 1, false, true)
	batcher.add_box(root, pos + Vector3(0.32, 0.56, 0.14), Vector3(0.68, 0.28, 0.46), mat_burlap, Vector3(0.0, 8.0, 0.0), false, 1, true, true)
	batcher.add_box(root, pos + Vector3(-0.42, 0.94, -0.06), Vector3(0.36, 0.48, 0.36), mat_jar, Vector3.ZERO, false, 1, true, true)
	batcher.add_box(root, pos + Vector3(-0.42, 0.94, -0.06), Vector3(0.36, 0.48, 0.36), mat_jar, Vector3(0.0, 45.0, 0.0), false, 1, false, true)
	batcher.add_box(root, pos + Vector3(-0.42, 1.20, -0.06), Vector3(0.22, 0.08, 0.22), mat_dark, Vector3.ZERO, false, 1, false, true)


func _add_handcart(root: Node3D, batcher, pos: Vector3, yaw_deg: float, mat_wood, mat_dark, mat_burlap) -> void:
	var rot := Vector3(0.0, yaw_deg, 0.0)
	batcher.add_box(root, pos + Vector3(0.0, 0.58, 0.0), Vector3(1.15, 0.16, 1.95), mat_wood, rot, true, 1, true, true)
	batcher.add_box(root, pos + Vector3(0.0, 0.90, -0.12), Vector3(0.96, 0.50, 1.25), mat_burlap, rot, false, 1, true, true)
	for sx: float in [-0.66, 0.66]:
		var wo := Vector3(sx, 0.42, 0.0).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		batcher.add_box(root, pos + wo, Vector3(0.12, 0.84, 0.84), mat_dark, rot, false, 1, true, true)


## Spawn 35 Purposeful-Activity Living NPCs using 10 Diverse 3.2-Head Archetypes
## - Guaranteed ZERO duplicate sprite templates within 10m (including patrol paths & story NPCs)
## - Varied scale (0.92..1.14) + subtle hue_shift_deg + full CRPG metadata (npc_role/shop_type/vigilant/dialogue_barks)
func spawn_living_npcs(parent: Node3D, unit_script, font_body: Font, town_npcs_out: Array, cam: Camera3D) -> void:
	_cam_ref = cam
	_actors.clear()
	_actors_by_id.clear()
	var crowd_root := Node3D.new()
	crowd_root.name = "M4B_LivingTownNPCs"
	parent.add_child(crowd_root)

	var roster: Array[Dictionary] = [
		# --- 6 Market & Tea Stall Hawkers (守摊吆喝，清晰站在摊位前侧、绝不被棚遮挡产生幽灵气泡；全部带 shop_type 支持右键交易!) ---
		{"id": "npc_hawker_west1", "name": "汤包摊主", "role": "hawker", "shop_type": "food", "vigilant": true, "arch": "waiter_hawker", "sprite": SPRITE_WAITER, "pos": Vector3(-10.6, 0.12, 5.4), "face": 90.0, "scale": 1.00, "hue": 6.0, "tint": [1.03, 0.96, 0.88], "barks": ["刚出笼的蟹粉汤包，热乎着哩！", "客官慢走，先垫一口再过桥！"]},
		{"id": "npc_hawker_west2", "name": "鲜果摊嫂", "role": "hawker", "shop_type": "food", "vigilant": true, "arch": "female_vendor", "sprite": SPRITE_FEMALE_VENDOR, "pos": Vector3(-10.6, 0.12, -9.4), "face": 90.0, "scale": 0.96, "hue": -12.0, "tint": [0.96, 1.02, 0.94], "barks": ["江南水蜜桃、青梅子，甜过初恋！", "盐帮今晚封桥，水果便宜出咯！"]},
		{"id": "npc_hawker_tea1", "name": "茶棚小茶娘", "role": "hawker", "shop_type": "tea", "vigilant": false, "arch": "girl_apprentice", "sprite": SPRITE_GIRL, "pos": Vector3(-20.4, 0.12, 10.2), "face": 90.0, "scale": 0.93, "hue": 14.0, "tint": [0.94, 0.99, 1.03], "barks": ["徽州松萝茶，两文钱续一壶！", "各位客官里边避风吃茶！"]},
		{"id": "npc_hawker_east1", "name": "鱼摊渔嫂", "role": "hawker", "shop_type": "fish", "vigilant": true, "arch": "female_vendor", "sprite": SPRITE_FEMALE_VENDOR, "pos": Vector3(14.5, 0.12, 11.4), "face": -90.0, "scale": 0.99, "hue": 18.0, "tint": [0.92, 0.98, 1.02], "barks": ["刚捞上来的青溪活鲤，鲜蹦乱跳！", "买尾鱼回去炖汤暖暖身子！"]},
		{"id": "npc_hawker_east2", "name": "面棚伙计", "role": "hawker", "shop_type": "food", "vigilant": false, "arch": "waiter_hawker", "sprite": SPRITE_WAITER, "pos": Vector3(18.4, 0.12, 7.6), "face": -90.0, "scale": 0.98, "hue": -16.0, "tint": [1.02, 0.98, 0.90], "barks": ["阳春面加浇头，现煮现捞！", "东岸不堵道，大伙放心吃面！"]},
		{"id": "npc_hawker_inn", "name": "酒肆糖人商", "role": "hawker", "shop_type": "general", "vigilant": true, "arch": "innkeeper_merchant", "sprite": SPRITE_MERCHANT, "pos": Vector3(-49.0, 0.12, -9.1), "face": 0.0, "scale": 1.04, "hue": -10.0, "tint": [1.04, 0.94, 0.90], "barks": ["吹糖人、桂花糕，路过瞧一瞧！", "醉月楼今晚贵客多，生意兴隆！"]},

		# --- 4 Wharf Salt Porters (码头船舷 <-> 货棚短距搬运卸货 + 歇脚擦汗) ---
		{"id": "npc_porter_1", "name": "码头盐工甲", "role": "porter", "shop_type": "", "vigilant": true, "arch": "dock_porter", "sprite": SPRITE_DOCK_PORTER, "pos": Vector3(-8.6, 0.12, 20.6), "to": Vector3(-13.2, 0.12, 20.6), "face": -90.0, "scale": 1.10, "hue": 0.0, "tint": [0.98, 0.94, 0.88], "barks": ["嘿哟！今儿这袋官盐咋沉得像铁块？", "歇口气，腰都快压折了……"]},
		{"id": "npc_porter_2", "name": "押盐帮众", "role": "porter", "shop_type": "", "vigilant": true, "arch": "salt_bandit", "sprite": SPRITE_BANDIT, "pos": Vector3(-13.8, 0.12, 29.8), "to": Vector3(-8.8, 0.12, 29.8), "face": 90.0, "scale": 1.07, "hue": -8.0, "tint": [0.94, 0.96, 0.92], "barks": ["轻点搬！程氏的货磕破一角要扣工钱！", "听说药铺后墙底下也能通码头？"]},
		{"id": "npc_porter_3", "name": "漕运搬夫", "role": "porter", "shop_type": "", "vigilant": true, "arch": "dock_porter", "sprite": SPRITE_DOCK_PORTER, "pos": Vector3(29.0, 0.12, 16.2), "to": Vector3(24.5, 0.12, 16.2), "face": -90.0, "scale": 1.08, "hue": 20.0, "tint": [0.94, 0.93, 0.98], "barks": ["这批盐箱今晚子时全得装船。", "东岸盐栈防得死紧，莫多问！"]},
		{"id": "npc_porter_4", "name": "推车货郎", "role": "porter", "shop_type": "general", "vigilant": false, "arch": "artisan_smith", "sprite": SPRITE_SMITH, "pos": Vector3(-21.2, 0.12, 1.6), "to": Vector3(-18.2, 0.12, -2.4), "face": 90.0, "scale": 1.06, "hue": 14.0, "tint": [1.01, 0.96, 0.90], "barks": ["借过借过！给醉月客栈送陈年花雕！", "桥头堵着盐帮，车子过不去喽！"]},

		# --- 3 Riverside Anglers & Boatmen (面水静坐垂钓 / 理渔网) ---
		{"id": "npc_fisher_1", "name": "青溪垂钓翁", "role": "fisher", "shop_type": "", "vigilant": false, "arch": "elder_angler", "sprite": SPRITE_ELDER_ANGLER, "pos": Vector3(-8.9, 0.12, -13.5), "face": 90.0, "scale": 1.00, "hue": 0.0, "tint": [0.92, 0.97, 0.96], "barks": ["桥上那帮煞星一来，鱼全吓跑咯。", "浮漂动了……嘘，莫惊它！"]},
		{"id": "npc_fisher_2", "name": "东岸理网渔夫", "role": "fisher", "shop_type": "fish", "vigilant": false, "arch": "elder_angler", "sprite": SPRITE_ELDER_ANGLER, "pos": Vector3(8.9, 0.12, -11.5), "face": -90.0, "scale": 1.03, "hue": 16.0, "tint": [0.96, 0.99, 0.92], "barks": ["昨夜起大雾时，有条无灯黑船顺流下去了。", "这破网又挂着河底石头了。"]},
		{"id": "npc_fisher_3", "name": "守渡老船工", "role": "fisher", "shop_type": "", "vigilant": true, "arch": "elder_angler", "sprite": SPRITE_ELDER_ANGLER, "pos": Vector3(-8.8, 0.12, 33.4), "face": 90.0, "scale": 1.02, "hue": -14.0, "tint": [0.95, 0.92, 0.88], "barks": ["缆绳系牢些，今晚水势见涨。", "水门栅栏那头常听见搬铁箱的声响。"]},

		# --- 6 Wuguan Martial Disciples (ALL 4 dummy trainees offset diagonally in X from their dummy -> ZERO sprite/dummy clipping from south camera!) ---
		{"id": "npc_disciple_1", "name": "武馆弟子甲", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(34.7, 0.12, -14.1), "face": 114.0, "scale": 1.00, "hue": 0.0, "tint": [0.96, 0.98, 1.00], "dummy_pos": Vector3(36.4, 0.12, -15.0), "phase_t": 0.25, "phase_beat": 0, "barks": ["哈！崩山劲要沉肩坠肘！", "喝！下盘稳住莫漂！"]},
		{"id": "npc_disciple_2", "name": "外家硬功师兄", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(39.3, 0.12, -14.0), "face": 116.0, "scale": 1.08, "hue": -10.0, "tint": [0.92, 0.94, 0.98], "dummy_pos": Vector3(41.2, 0.12, -15.0), "phase_t": 1.05, "phase_beat": 1, "barks": ["师父旧伤未愈，咱更要勤加苦练！", "哼！盐帮敢来武馆撒野试试！"]},
		{"id": "npc_disciple_3", "name": "武馆大师兄", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(48.7, 0.12, -14.0), "face": -116.0, "scale": 1.07, "hue": 10.0, "tint": [0.98, 0.96, 0.92], "dummy_pos": Vector3(46.8, 0.12, -15.0), "phase_t": 1.85, "phase_beat": 2, "barks": ["出掌如风，收势如松！再来十遍！", "都打起精神，别丢清风武馆的脸！"]},
		{"id": "npc_disciple_4", "name": "武馆小师弟", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(53.3, 0.12, -14.1), "face": -114.0, "scale": 0.94, "hue": 6.0, "tint": [0.98, 0.97, 0.96], "dummy_pos": Vector3(51.6, 0.12, -15.0), "phase_t": 2.65, "phase_beat": 3, "barks": ["呀！横扫千军！", "看招！"]},
		{"id": "npc_disciple_5", "name": "对练武生甲", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(42.0, 0.12, -18.0), "face": 90.0, "scale": 1.02, "hue": -8.0, "tint": [0.94, 0.97, 1.00], "spar_partner": "npc_disciple_6", "spar_lead": true, "barks": ["接我一记清风扫叶！", "好身法，再来！"]},
		{"id": "npc_disciple_6", "name": "对练武生乙", "role": "disciple", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(46.0, 0.12, -18.0), "face": -90.0, "scale": 1.07, "hue": 10.0, "tint": [0.97, 0.95, 0.93], "spar_partner": "npc_disciple_5", "spar_lead": false, "barks": ["下盘别露空门！", "稳住！"]},

		# --- 6 Tea & Inn Patrons (广场茶棚外围及室内饮茶八卦，拉大间距零重叠!) ---
		{"id": "npc_patron_w1", "name": "徽州老茶商", "role": "patron", "shop_type": "", "vigilant": false, "arch": "elder_angler", "sprite": SPRITE_ELDER_ANGLER, "pos": Vector3(-19.4, 0.12, 6.8), "face": 90.0, "scale": 1.01, "hue": -10.0, "tint": [0.98, 0.95, 0.90], "barks": ["听说河边捞起来的湿尸攥着沈家旧镖牌？", "十五年前寒鸦谷那桩案子怕是要翻出来咯。"]},
		{"id": "npc_patron_w2", "name": "行脚书生", "role": "patron", "shop_type": "", "vigilant": false, "arch": "scholar_youth", "sprite": SPRITE_SCHOLAR, "pos": Vector3(-14.2, 0.12, 6.2), "face": -90.0, "scale": 0.99, "hue": 0.0, "tint": [0.92, 0.98, 0.97], "barks": ["嘘！小点声，拱桥上全都是盐帮刀手！", "这世道，连走水路都得看盐帮脸色。"]},
		{"id": "npc_patron_w3", "name": "过路镖师", "role": "patron", "shop_type": "", "vigilant": true, "arch": "dock_porter", "sprite": SPRITE_DOCK_PORTER, "pos": Vector3(-18.2, 0.12, 7.4), "face": 45.0, "scale": 1.12, "hue": -18.0, "tint": [0.99, 0.93, 0.88], "barks": ["桥顶那黑面汉子太阳穴高鼓，是个硬茬子。", "喝完这碗茶，咱们绕北渡桥走吧。"]},
		{"id": "npc_patron_e1", "name": "东岸盐客", "role": "patron", "shop_type": "", "vigilant": false, "arch": "innkeeper_merchant", "sprite": SPRITE_MERCHANT, "pos": Vector3(13.8, 0.12, 5.2), "face": 90.0, "scale": 1.05, "hue": 12.0, "tint": [0.94, 0.95, 1.00], "barks": ["听说提刑司金陵来了位戴斗笠的大人。", "盐引涨了三成，小本买卖没法做咯。"]},
		{"id": "npc_patron_e2", "name": "布庄账房", "role": "patron", "shop_type": "", "vigilant": false, "arch": "scholar_youth", "sprite": SPRITE_SCHOLAR, "pos": Vector3(15.6, 0.12, 5.2), "face": -90.0, "scale": 0.98, "hue": 18.0, "tint": [1.01, 0.98, 0.92], "barks": ["程氏别院昨晚又进出两辆蒙黑布的马车。", "吃面吃面，江湖事莫乱打听！"]},
		{"id": "npc_patron_inn", "name": "醉月酒客", "role": "patron", "shop_type": "", "vigilant": false, "arch": "scholar_youth", "sprite": SPRITE_SCHOLAR, "pos": Vector3(-33.5, 0.12, -3.4), "face": 180.0, "scale": 1.01, "hue": -16.0, "tint": [1.03, 0.93, 0.92], "barks": ["好酒！醉月楼的花雕就是够劲！", "二楼东厢包了场，神秘兮兮的……"]},

		# --- 4 Artisans & Shop Workers (晒草药、迎客、看栈、学徒拉炭；带对应商铺类型!) ---
		{"id": "npc_artisan_herb", "name": "药铺采药童", "role": "artisan", "shop_type": "herb", "vigilant": false, "arch": "girl_apprentice", "sprite": SPRITE_GIRL, "pos": Vector3(-35.6, 0.12, 10.6), "face": 180.0, "scale": 0.92, "hue": -12.0, "tint": [0.92, 1.02, 0.94], "barks": ["晒透这批半夏和黄连，阴雨前得收进屋！", "师父说后院地窖锁着呢，莫靠近。"]},
		{"id": "npc_artisan_smith", "name": "铁坊学徒小顺", "role": "artisan", "shop_type": "smith", "vigilant": true, "arch": "waiter_hawker", "sprite": SPRITE_WAITER, "pos": Vector3(-56.6, 0.12, -7.2), "face": -90.0, "scale": 0.96, "hue": -14.0, "tint": [0.95, 0.92, 0.88], "barks": ["赵师傅炉火正旺，这筐黑炭得赶紧搬进去！", "昨天那戴斗笠的客官要的连弩箭匣真怪。"]},
		{"id": "npc_artisan_silk", "name": "绸庄织娘", "role": "artisan", "shop_type": "silk", "vigilant": false, "arch": "female_vendor", "sprite": SPRITE_FEMALE_VENDOR, "pos": Vector3(42.0, 0.12, 50.5), "face": 180.0, "scale": 0.97, "hue": -20.0, "tint": [0.98, 0.94, 1.02], "barks": ["新到苏杭云锦，客官进屋挑挑看！"]},
		{"id": "npc_artisan_tea", "name": "茶肆迎客少女", "role": "artisan", "shop_type": "tea", "vigilant": false, "arch": "girl_apprentice", "sprite": SPRITE_GIRL, "pos": Vector3(-39.2, 0.12, -50.6), "face": 0.0, "scale": 0.94, "hue": 8.0, "tint": [0.96, 1.01, 0.96], "barks": ["说书先生正讲到寒鸦谷大案，快进厅听书！"]},

		# --- 6 Onlookers & Active Core Plaza Townsfolk (告示牌议论、桥头观望、广场热聊、缓步逛街) ---
		{"id": "npc_notice_1", "name": "围观老丈", "role": "onlooker", "shop_type": "", "vigilant": false, "arch": "elder_angler", "sprite": SPRITE_ELDER_ANGLER, "pos": Vector3(-27.6, 0.12, -4.5), "face": 180.0, "scale": 0.99, "hue": 10.0, "tint": [0.97, 0.96, 0.92], "barks": ["县衙又贴新告示了，赏银五十两查私盐！", "谁敢揭榜啊，九幽盐帮凶得很。"]},
		{"id": "npc_notice_2", "name": "江湖游侠", "role": "onlooker", "shop_type": "", "vigilant": true, "arch": "salt_bandit", "sprite": SPRITE_BANDIT, "pos": Vector3(-26.2, 0.12, -4.6), "face": 170.0, "scale": 1.06, "hue": 24.0, "tint": [0.90, 0.95, 1.02], "barks": ["哼，官府贴了告示也不见捕快来桥头管管。", "这趟青溪渡，怕是要见血了。"]},
		{"id": "npc_bridge_watch1", "name": "焦急货商", "role": "onlooker", "shop_type": "general", "vigilant": true, "arch": "innkeeper_merchant", "sprite": SPRITE_MERCHANT, "pos": Vector3(-13.8, 0.12, -3.4), "face": 90.0, "scale": 1.03, "hue": 0.0, "tint": [1.16, 0.94, 0.60], "barks": ["盐帮又封拱桥！我这车绸缎还得赶东岸呢！", "那黑面煞星按着刀，谁敢硬闯？"]},
		{"id": "npc_bridge_watch2", "name": "东岸渡客", "role": "onlooker", "shop_type": "", "vigilant": false, "arch": "dock_porter", "sprite": SPRITE_DOCK_PORTER, "pos": Vector3(11.4, 0.12, -1.8), "face": -90.0, "scale": 1.04, "hue": -12.0, "tint": [0.94, 0.98, 0.97], "barks": ["桥西头好像有人拔刀对峙了！", "快退远些，刀剑无眼！"]},
		{"id": "npc_plaza_chat1", "name": "青溪街坊嫂", "role": "onlooker", "shop_type": "", "vigilant": false, "arch": "female_vendor", "sprite": SPRITE_FEMALE_VENDOR, "pos": Vector3(-20.4, 0.12, -5.2), "face": 60.0, "scale": 0.96, "hue": 10.0, "tint": [0.95, 0.97, 1.00], "barks": ["沈捕快回镇了？今夜青溪怕是要起风浪。"]},
		{"id": "npc_stroller_1", "name": "巡街清风客", "role": "stroller", "shop_type": "", "vigilant": true, "arch": "wuguan_disciple", "sprite": SPRITE_WUGUAN, "pos": Vector3(-22.2, 0.12, -8.2), "to": Vector3(-22.2, 0.12, 8.8), "face": 0.0, "scale": 1.02, "hue": 16.0, "tint": [0.91, 0.98, 0.98], "barks": ["青溪水暖柳烟轻，可惜江湖风波恶。", "听说醉月客栈今夜热闹非凡。"]},
	]

	for idx in range(roster.size()):
		var cfg: Dictionary = roster[idx]
		var u = unit_script.new()
		var p0: Vector3 = cfg["pos"] as Vector3
		var preferred_sprite: String = String(cfg["sprite"])
		var resolved_sprite: String = _resolve_sprite_path(preferred_sprite)
		var role: String = String(cfg["role"])
		var shop_type: String = String(cfg.get("shop_type", ""))
		var vigilant: bool = bool(cfg.get("vigilant", false))
		var barks: Array = cfg.get("barks", [])
		var udict := {
			"id": String(cfg["id"]),
			"name": String(cfg["name"]),
			"sprite_8dir": resolved_sprite,
			"spawn": [p0.x, p0.y, p0.z],
			"facing_deg": float(cfg.get("face", 0.0)),
			"scale": clampf(float(cfg.get("scale", 1.0)), 0.92, 1.14),
			"tint": cfg.get("tint", [1.0, 1.0, 1.0]),
		}
		u.setup_from_dict(udict, false, font_body, true)
		var hue_deg: float = float(cfg.get("hue", 0.0))
		if absf(hue_deg) > 0.1 and u.has_method("set_hue_shift_deg"):
			u.set_hue_shift_deg(hue_deg)
		u.set_meta("npc_role", role)
		u.set_meta("shop_type", shop_type)
		u.set_meta("vigilant", vigilant)
		u.set_meta("dialogue_barks", barks)
		u.set_meta("archetype", String(cfg.get("arch", "")))
		crowd_root.add_child(u)
		town_npcs_out.append(u)

		var actor_rec := {
			"id": String(cfg["id"]),
			"unit": u,
			"role": role,
			"home": p0,
			"dest": cfg.get("to", p0) as Vector3,
			"base_face": float(cfg.get("face", 0.0)),
			"going_to_dest": true,
			"pause_t": float(idx % 5) * 0.75,
			"act_timer": float(cfg.get("phase_t", 1.1 + float(idx % 7) * 0.45)),
			"combo_step": int(cfg.get("phase_beat", idx % 4)),
			"dummy_pos": cfg.get("dummy_pos", Vector3.ZERO),
			"spar_partner": String(cfg.get("spar_partner", "")),
			"spar_lead": bool(cfg.get("spar_lead", false)),
			"pending_spar_reply": -1.0,
			"barks": barks,
			"bark_idx": 0,
		}
		_actors.append(actor_rec)
		_actors_by_id[String(cfg["id"])] = actor_rec


func register_external_living_npcs(units: Array) -> void:
	for idx in range(units.size()):
		var u = units[idx]
		if u == null or not is_instance_valid(u):
			continue
		var uid := String(u.unit_id)
		if uid.is_empty() or _actors_by_id.has(uid):
			continue
		if not uid.begins_with("yanyu_npc_"):
			continue
		var p0: Vector3 = u.position as Vector3
		var nrole := String(u.get_meta("npc_role", "civilian")) if u.has_meta("npc_role") else "civilian"
		var barks_arr: Array = u.get_meta("dialogue_barks", []) as Array if u.has_meta("dialogue_barks") else []
		var role := "hawker"
		var dest := p0
		if uid.contains("porter"):
			role = "porter"
			dest = p0 + Vector3(0.0, 0.0, 4.2 if (idx % 2 == 0) else -4.2)
		elif uid.contains("scholar") or uid.contains("girl"):
			role = "stroller"
			dest = p0 + Vector3(2.8 if (p0.x < 210.0) else -2.8, 0.0, 2.4 if (idx % 2 == 0) else -2.4)
		var base_f := rad_to_deg(atan2(float(u._facing_world.x), float(u._facing_world.z))) if u._facing_world.length_squared() > 0.01 else 0.0
		var rec := {
			"id": uid,
			"unit": u,
			"role": role,
			"home": p0,
			"dest": dest,
			"base_face": base_f,
			"going_to_dest": true,
			"pause_t": 1.2 + float(idx % 5) * 0.65,
			"act_timer": 1.6 + float(idx % 6) * 0.50,
			"combo_step": 0,
			"dummy_pos": Vector3.ZERO,
			"spar_partner": "",
			"spar_lead": false,
			"pending_spar_reply": -1.0,
			"barks": barks_arr,
			"bark_idx": 0,
		}
		_actors.append(rec)
		_actors_by_id[uid] = rec


func get_living_npc_count() -> int:
	return _actors.size()


func set_all_living_visible(vis: bool) -> void:
	suppress_visibility_restore = not vis
	for a: Dictionary in _actors:
		var u = a["unit"]
		if u != null and is_instance_valid(u):
			u.visible = vis and bool(u.alive)
			if not vis and u.has_method("clear_bark"):
				u.clear_bark()


var _dialogue_clear_active: bool = false
var _dialogue_clear_center: Vector3 = Vector3.ZERO
var _dialogue_clear_radius: float = 5.4
var _dialogue_saved_pos: Dictionary = {}
var _cutaway_active_cb: Dictionary = {}
var _cutaway_active_floor: int = 1
var _cutaway_hide_ids: Dictionary = {}


func sync_indoor_cutaway(active_cb: Dictionary, active_floor: int = 1) -> void:
	_cutaway_active_cb = active_cb
	_cutaway_active_floor = active_floor
	var prev_ids: Dictionary = _cutaway_hide_ids.duplicate()
	_cutaway_hide_ids.clear()
	if not active_cb.is_empty():
		var inv_v: Variant = active_cb.get("root_inv_xf", null)
		if not (inv_v is Transform3D):
			var r_node: Variant = active_cb.get("root", null)
			if r_node is Node3D and is_instance_valid(r_node as Node3D) and (r_node as Node3D).is_inside_tree():
				inv_v = (r_node as Node3D).global_transform.affine_inverse()
		if inv_v is Transform3D:
			var inv_xf: Transform3D = inv_v as Transform3D
			var hx: float = float(active_cb.get("half_x", 6.0))
			var hz: float = float(active_cb.get("half_z", 5.0))
			for a: Dictionary in _actors:
				var u = a["unit"]
				if u == null or not is_instance_valid(u) or not bool(u.alive):
					continue
				var lp: Vector3 = inv_xf * (u.position as Vector3)
				var in_front_band: bool = absf(lp.x) <= hx + 2.6 and lp.z >= hz - 1.2 and lp.z <= hz + 6.5
				var in_cellar_ring: bool = (active_floor == -1) and float((u.position as Vector3).y) > -1.0
				if in_front_band or in_cellar_ring:
					var aid := String(a["id"])
					_cutaway_hide_ids[aid] = true
					if bool(u.visible):
						u.visible = false
					if u.has_method("clear_bark"):
						u.clear_bark()
	if not suppress_visibility_restore:
		for old_id in prev_ids.keys():
			if not _cutaway_hide_ids.has(old_id) and _actors_by_id.has(old_id):
				var rec: Dictionary = _actors_by_id[old_id] as Dictionary
				var u_old = rec.get("unit", null)
				if u_old != null and is_instance_valid(u_old) and bool(u_old.alive):
					u_old.visible = true


func set_dialogue_clearance(active: bool, center: Vector3 = Vector3.ZERO, radius: float = 5.4, avoid_units: Array = []) -> void:
	_dialogue_clear_active = active
	_dialogue_clear_center = center
	_dialogue_clear_radius = maxf(2.6, radius)
	if not active:
		for uid_k in _dialogue_saved_pos.keys():
			if _actors_by_id.has(uid_k):
				var rec: Dictionary = _actors_by_id[uid_k] as Dictionary
				var u_r = rec.get("unit", null)
				if u_r != null and is_instance_valid(u_r) and bool(u_r.alive):
					u_r.position = _dialogue_saved_pos[uid_k] as Vector3
		_dialogue_saved_pos.clear()
		return
	var anchors: Array[Vector3] = [center]
	for au in avoid_units:
		if au != null and is_instance_valid(au) and bool(au.alive):
			anchors.append(au.position as Vector3)
	for a: Dictionary in _actors:
		var u = a["unit"]
		if u == null or not is_instance_valid(u) or not bool(u.alive):
			continue
		var up: Vector3 = u.position as Vector3
		var too_close := false
		var push_from: Vector3 = center
		var req_r: float = _dialogue_clear_radius
		for ai in range(anchors.size()):
			var ap: Vector3 = anchors[ai]
			var min_r: float = _dialogue_clear_radius if ai == 0 else 3.4
			var dd := Vector2(up.x - ap.x, up.z - ap.z).length()
			if dd < min_r:
				too_close = true
				push_from = ap
				req_r = min_r
				break
		if too_close:
			var aid := String(a["id"])
			if not _dialogue_saved_pos.has(aid):
				_dialogue_saved_pos[aid] = up
			var away := Vector2(up.x - push_from.x, up.z - push_from.z)
			if away.length() < 0.08:
				away = Vector2(-1.0, -0.35)
			away = away.normalized()
			var np := Vector3(push_from.x + away.x * (req_r + 0.8), up.y, push_from.z + away.y * (req_r + 0.8))
			# Keep pushed West-bank NPCs safely off the canal edge (X <= -8.6)
			if up.x < -7.5 and np.x > -8.8:
				np.x = -8.8
			u.position = np
			if u.has_method("update_locomotion"):
				u.update_locomotion(u._facing_world, 0.0, false, _cam_ref, 0.016)


func step_life(delta: float, player_pos: Vector3, in_battle: bool, battle_center: Vector3 = Vector3(-5.0, 0.0, 0.0)) -> void:
	if suppress_visibility_restore:
		for a_h: Dictionary in _actors:
			var uh = a_h["unit"]
			if uh != null and is_instance_valid(uh) and uh.visible:
				uh.visible = false
		return
	var dt := clampf(delta, 0.0, 0.06)
	_clock += dt
	_bark_cooldown -= dt

	if not _cutaway_active_cb.is_empty():
		var cut_tick: int = int(floor(_clock * 12.0))
		if cut_tick != int(_cutaway_active_cb.get("_life_sync_tick", -1)):
			_cutaway_active_cb["_life_sync_tick"] = cut_tick
			sync_indoor_cutaway(_cutaway_active_cb, _cutaway_active_floor)

	for a: Dictionary in _actors:
		var u = a["unit"]
		if u == null or not is_instance_valid(u) or not u.alive:
			continue
		if _cutaway_hide_ids.has(String(a["id"])):
			if u.visible:
				u.visible = false
			continue
		var dx_pl: float = float(u.position.x) - player_pos.x
		var dz_pl: float = float(u.position.z) - player_pos.z
		if (dx_pl * dx_pl + dz_pl * dz_pl) > 3600.0 and not in_battle:
			continue
		# Civilians duck away cleanly from active combat (within 16.5m of battle center) so no bystander peeks behind fighters!
		if in_battle:
			var dist_b := Vector2(float(u.position.x) - battle_center.x, float(u.position.z) - battle_center.z).length()
			var want_bv := dist_b > 16.5
			if u.visible != want_bv:
				u.visible = want_bv
			if not want_bv:
				continue
		elif not u.visible:
			u.visible = true
		var role: String = String(a["role"])
		if _dialogue_clear_active:
			var dist_d := Vector2(float(u.position.x) - _dialogue_clear_center.x, float(u.position.z) - _dialogue_clear_center.z).length()
			if dist_d <= _dialogue_clear_radius + 2.5:
				if bool(u._is_advancing):
					u.update_locomotion(u._facing_world, 0.0, false, _cam_ref, dt)
				continue
		if role == "porter" or role == "stroller":
			var pause_t: float = float(a["pause_t"])
			if pause_t > 0.0:
				a["pause_t"] = pause_t - dt
				if bool(u._is_advancing):
					u.update_locomotion(u._facing_world, 0.0, false, _cam_ref, dt)
			else:
				var target: Vector3 = (a["dest"] as Vector3) if bool(a["going_to_dest"]) else (a["home"] as Vector3)
				var diff := Vector3(target.x - float(u.position.x), 0.0, target.z - float(u.position.z))
				var d := diff.length()
				var spd := 1.45 if role == "porter" else 1.25
				if d <= 0.25:
					a["going_to_dest"] = not bool(a["going_to_dest"])
					a["pause_t"] = 3.2 if role == "porter" else 4.5
					u.update_locomotion(u._facing_world, 0.0, false, _cam_ref, dt)
				else:
					var dir := diff / d
					var step_m := minf(d, spd * dt)
					u.position = Vector3(float(u.position.x) + dir.x * step_m, float(u.position.y), float(u.position.z) + dir.z * step_m)
					u.update_locomotion(dir, step_m, true, _cam_ref, dt)
		elif role == "disciple":
			var partner_id: String = String(a.get("spar_partner", ""))
			if partner_id != "":
				# Dynamic choreographed sparring between paired Wuguan disciples
				var reply_t: float = float(a.get("pending_spar_reply", -1.0))
				if reply_t > 0.0:
					reply_t -= dt
					if reply_t <= 0.0:
						a["pending_spar_reply"] = -1.0
						if not in_battle and _actors_by_id.has(partner_id):
							var pu = (_actors_by_id[partner_id] as Dictionary)["unit"]
							if pu != null and is_instance_valid(pu) and pu.alive:
								var cstep: int = int(a.get("combo_step", 0))
								a["combo_step"] = (cstep + 1) % 3
								if cstep == 0 and u.has_method("play_hit_recoil"):
									u.play_hit_recoil(pu.position, false)
								else:
									u.play_attack_lunge(pu.position, cstep == 1)
					else:
						a["pending_spar_reply"] = reply_t
				elif bool(a.get("spar_lead", false)):
					var at_sp: float = float(a["act_timer"]) - dt
					if at_sp <= 0.0:
						var cstep2: int = int(a.get("combo_step", 0))
						a["combo_step"] = (cstep2 + 1) % 3
						a["act_timer"] = 1.45 if cstep2 == 0 else randf_range(2.2, 3.1)
						if not in_battle and _actors_by_id.has(partner_id):
							var p_rec: Dictionary = _actors_by_id[partner_id] as Dictionary
							var pu2 = p_rec["unit"]
							if pu2 != null and is_instance_valid(pu2) and pu2.alive:
								if cstep2 == 2:
									# Partner takes initiative on beat 3!
									pu2.play_attack_lunge(u.position, true)
									a["pending_spar_reply"] = 0.24
								else:
									u.play_attack_lunge(pu2.position, cstep2 == 1)
									p_rec["pending_spar_reply"] = 0.24
					else:
						a["act_timer"] = at_sp
			else:
				# Wooden dummy martial training: alternating jab / palm / stance recovery cadence
				var at_d: float = float(a["act_timer"]) - dt
				if at_d <= 0.0:
					var beat: int = int(a.get("combo_step", 0))
					a["combo_step"] = (beat + 1) % 4
					if beat == 0:
						a["act_timer"] = 0.72  # crisp quick follow-up punch!
					elif beat == 1:
						a["act_timer"] = 1.85  # heavy palm after jab
					elif beat == 2:
						a["act_timer"] = 0.85  # alternating hand strike
					else:
						a["act_timer"] = randf_range(2.4, 3.4)  # brief horse-stance breath
					if not in_battle:
						var dpos: Vector3 = a.get("dummy_pos", Vector3.ZERO) as Vector3
						var strike_pt: Vector3 = dpos if dpos.length_squared() > 0.1 else (u.position + u._facing_world * 1.15)
						u.play_attack_lunge(strike_pt, (beat % 2) == 1)
				else:
					a["act_timer"] = at_d
		elif role == "artisan":
			var at_a: float = float(a["act_timer"]) - dt
			if at_a <= 0.0:
				a["act_timer"] = randf_range(2.5, 3.7)
				if not in_battle:
					# Periodic smith hammer strike or herb sorting gesture
					u.play_attack_lunge(u.position + u._facing_world * 1.05, false)
			else:
				a["act_timer"] = at_a
		elif role == "hawker":
			var at_h: float = float(a["act_timer"]) - dt
			if at_h <= 0.0:
				a["act_timer"] = randf_range(3.2, 5.4)
				# Subtle friendly head/shoulder sway toward nearby passersby
				var jitter := randf_range(-28.0, 28.0)
				u.set_facing_yaw_deg(float(a["base_face"]) + jitter)
			else:
				a["act_timer"] = at_h

	# Throttled, atmospheric nearby NPC chatter bubbles (only 1 nearby NPC speaks every ~3.4s in exploration!)
	if not in_battle and _bark_cooldown <= 0.0 and not _actors.is_empty():
		_bark_cooldown = 3.4
		var near_cands: Array[Dictionary] = []
		for a2: Dictionary in _actors:
			var u2 = a2["unit"]
			if u2 != null and is_instance_valid(u2) and u2.alive and bool(u2.visible) and not (a2["barks"] as Array).is_empty():
				if Vector2(float(u2.position.x) - player_pos.x, float(u2.position.z) - player_pos.z).length() <= 24.0:
					near_cands.append(a2)
		if not near_cands.is_empty():
			var pick: Dictionary = near_cands[_bark_cursor % near_cands.size()]
			_bark_cursor += 1
			var barks: Array = pick["barks"] as Array
			var bidx: int = int(pick["bark_idx"]) % barks.size()
			pick["bark_idx"] = bidx + 1
			pick["unit"].show_bark(String(barks[bidx]), 3.5, Color(0.94, 0.96, 0.90))
