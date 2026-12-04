extends RefCounted
class_name WuxiaYanyuBlueprint

## 《青溪寒刃》第一章 Chunk(1,0)「烟雨画舫渡 · 运河水街」(220m x 220m) 空间蓝图
## - 世界中心 (220, 0, 0)，覆盖世界坐标 X∈[110, 330], Z∈[-110, 110]，西界 X=110 与 Chunk(0,0) 青溪渡零缝隙直连。
## - 中央 26m 宽烟雨大运河 (world X∈[207.0, 233.0])，三座可通行跨河通道：
##     1) 北石拱桥 (Z=-44)
##     2) 中央听月花魁大画舫 + 东西双登船栈桥 (Z=0)
##     3) 南九渡水闸铁桥 (Z=+44)
## - 7 栋 0 重叠 360° 原地无缝剖切建筑，全部坐标与第一章 NPC / 箱匣 / 酒坛 / 遭遇战精确对齐。

const CHUNK_COORD: Vector2i = Vector2i(1, 0)
const CHUNK_ORIGIN: Vector3 = Vector3(220.0, 0.0, 0.0)
const CHUNK_HALF: float = 110.0

const CANAL_CENTER_X: float = 220.0
const CANAL_HALF_W: float = 13.0
const WATER_Y: float = -0.55
const RIVERBED_Y: float = -2.35

const WEST_STREET_X: float = -20.0
const EAST_STREET_X: float = 17.5
const CENTER_ROAD_Z: float = 0.0
const NORTH_CROSS_Z: float = -44.0
const SOUTH_CROSS_Z: float = 44.0

const ENTRY_SPAWN: Vector3 = Vector3(138.0, 0.14, 0.0)
const BOAT_DECK_SPAWN: Vector3 = Vector3(212.5, 0.32, 0.0)
const WATERGATE_SPAWN: Vector3 = Vector3(243.5, 0.14, 42.0)


static func get_edge_connectors() -> Dictionary:
	return {
		"west":  {"target": Vector2i(0, 0), "label": "青溪渡镇街", "road_z": CENTER_ROAD_Z},
		"east":  {"target": Vector2i(2, 0), "label": "沧州盐运古官道", "road_z": CENTER_ROAD_Z},
		"north": {"target": Vector2i(1, -1), "label": "运河上游漕闸", "canal_x": CANAL_CENTER_X, "roads_x": [CANAL_CENTER_X + WEST_STREET_X, CANAL_CENTER_X + EAST_STREET_X]},
		"south": {"target": Vector2i(1, 1), "label": "沧州南埠大码头", "canal_x": CANAL_CENTER_X, "roads_x": [CANAL_CENTER_X + WEST_STREET_X, CANAL_CENTER_X + EAST_STREET_X]},
	}


static func get_bridges() -> Array[Dictionary]:
	# Local X/Z coordinates relative to CHUNK_ORIGIN (220, 0, 0)
	return [
		{
			"id": "bridge_yanyu_north",
			"name_cn": "烟雨北石拱桥",
			"z": NORTH_CROSS_Z,
			"x_start": -14.5,
			"x_end": 14.5,
			"width": 4.6,
			"arch_h": 0.85,
			"kind": "stone_arch",
		},
		{
			"id": "bridge_yanyu_boat_west",
			"name_cn": "听月画舫西登船栈桥",
			"z": CENTER_ROAD_Z,
			"x_start": -13.9,
			"x_end": -6.5,
			"width": 4.8,
			"arch_h": 0.0,
			"y_start": 0.06,
			"y_end": 0.32,
			"kind": "gangway",
		},
		{
			"id": "bridge_yanyu_boat_east",
			"name_cn": "听月画舫东登船栈桥",
			"z": CENTER_ROAD_Z,
			"x_start": 6.5,
			"x_end": 13.9,
			"width": 4.8,
			"arch_h": 0.0,
			"y_start": 0.32,
			"y_end": 0.06,
			"kind": "gangway",
		},
		{
			"id": "bridge_yanyu_south",
			"name_cn": "九渡水闸铁桥",
			"z": SOUTH_CROSS_Z,
			"x_start": -14.5,
			"x_end": 14.5,
			"width": 4.6,
			"arch_h": 0.52,
			"kind": "iron_sluice",
		},
	]


static func get_water_zones() -> Array[Dictionary]:
	# World-space canal water volume with safe walkable rects excluded (North bridge, Flower Boat deck, E/W gangways, South bridge)
	return [
		{
			"id": "yanyu_canal",
			"x_min": CANAL_CENTER_X - CANAL_HALF_W,
			"x_max": CANAL_CENTER_X + CANAL_HALF_W,
			"z_min": -CHUNK_HALF,
			"z_max": CHUNK_HALF,
			"water_y": WATER_Y,
			"safe_rects": [
				Rect2(205.5, -46.8, 29.0, 5.6),   # North Stone Arch Bridge (Z=-44)
				Rect2(212.8, -13.4, 14.4, 26.8),  # Flower Boat 1F Deck & Cabin (X[213.2..226.8], Z[-13..13])
				Rect2(205.5, -2.8, 29.0, 5.6),    # West & East Boarding Gangways (Z=0)
				Rect2(205.5, 41.2, 29.0, 5.6),    # South Watergate Iron Bridge (Z=+44)
			],
		},
	]


static func get_buildings() -> Array[Dictionary]:
	# Local pos relative to CHUNK_ORIGIN (220, 0, 0); pass CHUNK_ORIGIN as world_offset to WuxiaChineseBuildingKit.build_building!
	# yaw_deg convention: 0 -> local +Z faces South (+Z), 90 -> +X (East), -90 -> -X (West), 180 -> -Z (North).
	return [
		{
			"id": "yanyu_flower_boat",
			"index": 1,
			"title_cn": "听月花魁大画舫 · 一楼歌舞厅",
			"title_2f": "听月花魁大画舫 · 二楼绣阁暗室",
			"sign_text": "听 月 画 舫",
			"pos": Vector3(0.0, 0.25, 0.0),
			"size": Vector3(13.6, 7.6, 26.0),
			"yaw_deg": 0.0,
			"floors": 2,
			"wall_h": 7.4,
			"floor_2f_y": 3.65,
			"roof_h": 2.8,
			"plinth_h": 0.07,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "interior_wood_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "flower_boat",
			"door_mode": "east_west",
			"door_w": 3.4,
			"cam_dist": 24.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_black_pawnshop",
			"index": 2,
			"title_cn": "无影当行 · 暗桩古玩当铺",
			"sign_text": "无 影 当 行",
			"pos": Vector3(-36.0, 0.0, -20.0),
			"size": Vector3(18.0, 4.8, 14.0),
			"yaw_deg": 0.0,
			"floors": 1,
			"wall_h": 4.6,
			"roof_h": 2.4,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "black_pawnshop",
			"door_w": 3.2,
			"cam_dist": 21.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_watergate_hall",
			"index": 3,
			"title_cn": "九渡总闸房 · 机括水闸暗室",
			"sign_text": "九 渡 总 闸",
			"pos": Vector3(30.0, 0.0, 42.0),
			"size": Vector3(18.0, 4.8, 14.0),
			"yaw_deg": -90.0, # local +Z faces West (-X) directly toward South Iron Bridge & WATERGATE_SPAWN (243.5, 42)!
			"floors": 1,
			"wall_h": 4.6,
			"roof_h": 2.5,
			"floor_tex": "interior_cellar_stone",
			"wall_tex": "jiangnan_embankment_stone",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "watergate_house",
			"door_mode": "open_archway",
			"door_w": 3.6,
			"cam_dist": 22.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_rain_teahouse",
			"index": 4,
			"title_cn": "烟雨听曲茶楼",
			"sign_text": "烟 雨 茶 楼",
			"pos": Vector3(-36.0, 0.0, 22.0),
			"size": Vector3(16.0, 4.6, 13.0),
			"yaw_deg": 180.0, # faces North (-Z) toward West Main Avenue
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "yanyu_teahouse",
			"door_mode": "open_archway",
			"door_w": 3.4,
			"cam_dist": 20.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_boatyard",
			"index": 5,
			"title_cn": "运河修船坊",
			"sign_text": "漕 运 船 坊",
			"pos": Vector3(-35.0, 0.0, -60.0),
			"size": Vector3(14.0, 4.6, 16.0),
			"yaw_deg": 90.0, # faces East (+X) toward West Water Street & North Bridge
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "interior_wood_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "yanyu_boatyard",
			"door_mode": "open_archway",
			"door_w": 3.6,
			"cam_dist": 20.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_silk_pavilion",
			"index": 6,
			"title_cn": "红袖坊 · 江南绣庄",
			"sign_text": "红 袖 绣 庄",
			"pos": Vector3(31.0, 0.0, -20.0),
			"size": Vector3(16.0, 4.6, 14.0),
			"yaw_deg": -90.0, # faces West (-X) toward East Water Street & Flower Boat; encloses ch1_silk_coffer (246, -18)!
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "yanyu_silk_pavilion",
			"door_mode": "open_archway",
			"door_w": 3.2,
			"cam_dist": 20.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "yanyu_east_inn",
			"index": 7,
			"title_cn": "东岸临江驿舍",
			"sign_text": "临 江 驿 舍",
			"pos": Vector3(31.0, 0.0, 17.0),
			"size": Vector3(14.0, 4.6, 14.0),
			"yaw_deg": -90.0, # faces West (-X) toward East Water Street
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "yanyu_east_inn",
			"door_mode": "open_archway",
			"door_w": 3.2,
			"cam_dist": 20.0,
			"compact_cutaway_meshes": true,
		},
	]


static func get_living_npc_specs() -> Array[Dictionary]:
	# 12 diverse water-street living NPCs in world coordinates (all verified clear of buildings, canal & story NPCs)
	return [
		{
			"id": "yanyu_npc_hawker_w1", "name": "糖画小贩", "title": "西巷商贩",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/waiter_hawker_sheet.png",
			"spawn": [191.2, 0.14, -7.2], "facing_deg": 18.0, "scale": 1.03, "hue_shift_deg": -8.0,
			"npc_role": "vendor", "bark": "热糖画嘞，进听月画舫听曲先买一串！",
		},
		{
			"id": "yanyu_npc_vendor_w2", "name": "绣帕娘子", "title": "水街摊主",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/female_vendor_sheet.png",
			"spawn": [196.2, 0.14, 4.8], "facing_deg": -125.0, "scale": 1.02, "hue_shift_deg": 12.0,
			"npc_role": "vendor", "bark": "红袖坊新织的苏绣香帕，客官瞧瞧？",
		},
		{
			"id": "yanyu_npc_porter_w3", "name": "漕运脚夫", "title": "西岸码头",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/dock_porter_sheet.png",
			"spawn": [202.2, 0.14, 5.2], "facing_deg": -65.0, "scale": 1.07, "hue_shift_deg": 4.0,
			"npc_role": "civilian", "bark": "今夜九渡闸口封得严实，货船半步过不去。",
		},
		{
			"id": "yanyu_npc_scholar_w4", "name": "吟诗书生", "title": "画舫看客",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/scholar_youth_sheet.png",
			"spawn": [196.4, 0.14, -8.8], "facing_deg": 125.0, "scale": 1.04, "hue_shift_deg": -10.0,
			"npc_role": "civilian", "bark": "柳大家今夜琴声微颤，莫非船上来了恶客？",
		},
		{
			"id": "yanyu_npc_angler_n1", "name": "运河垂钓翁", "title": "北桥钓客",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/elder_angler_sheet.png",
			"spawn": [205.2, 0.14, -36.0], "facing_deg": 92.0, "scale": 1.04, "hue_shift_deg": 6.0,
			"npc_role": "civilian", "bark": "上游水势沉闷，怕是南头总闸落了铁栓。",
		},
		{
			"id": "yanyu_npc_girl_w5", "name": "茶楼小丫鬟", "title": "烟雨茶楼",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/girl_apprentice_sheet.png",
			"spawn": [191.8, 0.14, 6.2], "facing_deg": -28.0, "scale": 0.98, "hue_shift_deg": -6.0,
			"npc_role": "civilian", "bark": "楼上刚沏好雨前龙井，客官里边请！",
		},
		{
			"id": "yanyu_npc_merchant_e1", "name": "丝绸客商", "title": "东水街商客",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/innkeeper_merchant_sheet.png",
			"spawn": [239.0, 0.14, -15.0], "facing_deg": -82.0, "scale": 1.06, "hue_shift_deg": 10.0,
			"npc_role": "merchant", "bark": "无影当行收货从不问来历，程家票子都敢压。",
		},
		{
			"id": "yanyu_npc_vendor_e2", "name": "卖花姑娘", "title": "画舫东岸",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/female_vendor_sheet.png",
			"spawn": [237.8, 0.14, -10.5], "facing_deg": -96.0, "scale": 1.00, "hue_shift_deg": -14.0,
			"npc_role": "vendor", "bark": "新鲜茉莉与莲蓬，给画舫赏曲添一缕清香。",
		},
		{
			"id": "yanyu_npc_waiter_e3", "name": "驿舍跑堂", "title": "临江驿舍",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/waiter_hawker_sheet.png",
			"spawn": [240.5, 0.14, 16.5], "facing_deg": -85.0, "scale": 1.03, "hue_shift_deg": 8.0,
			"npc_role": "civilian", "bark": "南边总闸房外头都是黑衣刀手，少往那儿凑。",
		},
		{
			"id": "yanyu_npc_porter_e4", "name": "船埠纤夫", "title": "东岸船埠",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/dock_porter_sheet.png",
			"spawn": [236.0, 0.14, 29.0], "facing_deg": -72.0, "scale": 1.06, "hue_shift_deg": -5.0,
			"npc_role": "civilian", "bark": "这九渡水闸是前朝墨家巧匠留下的活机关。",
		},
		{
			"id": "yanyu_npc_guard_s1", "name": "水闸巡丁", "title": "九渡闸口",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/salt_bandit_sheet.png",
			"spawn": [238.5, 0.14, 48.0], "facing_deg": -65.0, "scale": 1.06, "hue_shift_deg": 0.0,
			"npc_role": "guard", "vigilant": true, "bark": "总闸重地，闲杂人等速速退散！",
		},
		{
			"id": "yanyu_npc_scholar_n2", "name": "游方画师", "title": "北桥东岸",
			"sprite_8dir": "res://assets/sprites/wuxia_8dir/scholar_youth_sheet.png",
			"spawn": [235.0, 0.14, -49.0], "facing_deg": -120.0, "scale": 1.03, "hue_shift_deg": 16.0,
			"npc_role": "civilian", "bark": "红灯映翠水，这一片烟雨画舫真是绝景。",
		},
	]


static func get_footprint_rect(b: Dictionary) -> Rect2:
	var pos: Vector3 = b["pos"] as Vector3
	var sz: Vector3 = b["size"] as Vector3
	var yaw: float = absf(wrapf(float(b.get("yaw_deg", 0.0)), -180.0, 180.0))
	var wx: float = sz.z if absf(yaw - 90.0) < 1.0 else sz.x
	var wz: float = sz.x if absf(yaw - 90.0) < 1.0 else sz.z
	return Rect2(pos.x - wx * 0.5, pos.z - wz * 0.5, wx, wz)


static func get_world_footprint_rect(b: Dictionary) -> Rect2:
	var r: Rect2 = get_footprint_rect(b)
	return Rect2(r.position + Vector2(CHUNK_ORIGIN.x, CHUNK_ORIGIN.z), r.size)


static func audit_zero_overlaps() -> int:
	var blds: Array[Dictionary] = get_buildings()
	var overlaps: int = 0
	for i in range(blds.size()):
		var r1: Rect2 = get_footprint_rect(blds[i])
		for j in range(i + 1, blds.size()):
			var r2: Rect2 = get_footprint_rect(blds[j])
			if r1.intersects(r2):
				overlaps += 1
				push_error("YANYU BLUEPRINT OVERLAP: %s vs %s" % [blds[i]["id"], blds[j]["id"]])
	return overlaps
