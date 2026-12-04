extends RefCounted
class_name WuxiaQingxiBlueprint

## 《青溪寒刃》220m x 220m 江南泽国中心块 Chunk(0,0)「青溪渡大区」空间蓝图
## - All 12 large seamless 360-degree cutaway buildings strictly axis-aligned & verified 0-overlap.
## - Four straight arterial roads + central Qingxi canal connect cleanly to all 4 Chunk borders (+/-110m)
##   so future chunks ((1,0) Yanyu Canal, (-1,0) Bamboo Road, (0,-1) North Mill, (0,1) Wharf Approach)
##   plug in with ZERO rework and ZERO loading screens.

const CHUNK_HALF: float = 110.0
const CANAL_HALF_W: float = 7.5
const WATER_Y: float = -0.55
const RIVERBED_Y: float = -2.35

const WEST_MAIN_X: float = -22.0
const EAST_MAIN_X: float = 22.0
const CENTER_ROAD_Z: float = 0.0
const NORTH_CROSS_Z: float = -44.0
const SOUTH_CROSS_Z: float = 44.0

const PLAYER_SPAWN: Vector3 = Vector3(-16.5, 0.14, 7.8)

# Underground cellar & wharf tunnel world coverage (ground slab in this footprint belongs to cellar_ceiling!)
const CELLAR_CUTOUT_RECT: Rect2 = Rect2(-44.0, 17.0, 35.0, 18.0)


static func get_edge_connectors() -> Dictionary:
	return {
		"north": {"target": Vector2i(0, -1), "label": "北郊水车与上游水道", "canal_x": 0.0, "roads_x": [WEST_MAIN_X, EAST_MAIN_X]},
		"south": {"target": Vector2i(0, 1), "label": "沧州官道与南埠渡口", "canal_x": 0.0, "roads_x": [WEST_MAIN_X, EAST_MAIN_X]},
		"west":  {"target": Vector2i(-1, 0), "label": "翠微竹林古道", "road_z": CENTER_ROAD_Z},
		"east":  {"target": Vector2i(1, 0), "label": "烟雨画舫运河街", "road_z": CENTER_ROAD_Z},
	}


static func get_bridges() -> Array[Dictionary]:
	return [
		{
			"id": "bridge_center",
			"name_cn": "青溪大石拱桥",
			"z": 0.0,
			"x_start": -9.2,
			"x_end": 9.2,
			"width": 4.6,
			"arch_h": 1.55,
			"use_glb": true,
		},
		{
			"id": "bridge_north",
			"name_cn": "北渡青石平桥",
			"z": -44.0,
			"x_start": -9.2,
			"x_end": 9.2,
			"width": 4.4,
			"arch_h": 0.72,
			"use_glb": false,
		},
		{
			"id": "bridge_south",
			"name_cn": "南埠商运石桥",
			"z": 44.0,
			"x_start": -9.2,
			"x_end": 9.2,
			"width": 4.4,
			"arch_h": 0.72,
			"use_glb": false,
		},
	]


static func get_buildings() -> Array[Dictionary]:
	# yaw_deg convention:
	#   0   -> local +Z faces world +Z (South)
	#   90  -> local +Z faces world +X (East)
	#  -90  -> local +Z faces world -X (West)
	#  180  -> local +Z faces world -Z (North)
	# All front doors are on local +Z face (and optional side doors as specified).
	return [
		{
			"id": "inn_drunken_moon",
			"index": 1,
			"title_cn": "醉月大客栈 · 一楼大堂",
			"title_2f": "醉月大客栈 · 二楼东厢与回廊",
			"sign_text": "醉 月 客 栈",
			"pos": Vector3(-41.0, 0.0, -18.0),
			"size": Vector3(22.0, 7.6, 15.0),
			"yaw_deg": 0.0,
			"floors": 2,
			"wall_h": 7.4,
			"floor_2f_y": 3.65,
			"roof_h": 2.9,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "grand_inn_2f",
			"door_w": 3.2,
			"side_door": "east",
			"cam_dist": 23.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "wuguan_qingfeng",
			"index": 2,
			"title_cn": "清风大武馆 · 演武正堂",
			"sign_text": "清 风 武 馆",
			"pos": Vector3(44.0, 0.0, -27.0),
			"size": Vector3(24.0, 4.9, 13.0),
			"yaw_deg": 0.0,
			"floors": 1,
			"wall_h": 4.7,
			"roof_h": 2.7,
			"floor_tex": "interior_stone_tile",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "wuguan_hall",
			"door_w": 3.8,
			"has_courtyard": true,
			"courtyard_rect": Rect2(30.0, -20.5, 28.0, 13.5),
			"cam_dist": 23.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "apothecary_cellar",
			"index": 3,
			"title_cn": "青溪大药铺 · 前堂药房",
			"title_cellar": "青溪药铺 · 地下私盐暗窖",
			"sign_text": "济 世 药 铺",
			"pos": Vector3(-41.0, 0.0, 19.0),
			"size": Vector3(15.0, 4.6, 18.0),
			"yaw_deg": 90.0, # local +Z faces East (+X) toward West Main Street & Wharf!
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.3,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "apothecary_cellar",
			"door_w": 3.0,
			"has_cellar": true,
			"cellar_floor_y": -3.4,
			"cellar_world_rects": [
				Rect2(-43.0, 18.5, 23.5, 15.0),
				Rect2(-20.0, 23.0, 11.5, 6.2),
			],
			"cam_dist": 21.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "teahouse_tingyu",
			"index": 4,
			"title_cn": "听雨大茶肆 · 说书厅",
			"sign_text": "听 雨 茶 肆",
			"pos": Vector3(-41.0, 0.0, -58.0),
			"size": Vector3(16.0, 4.6, 12.0),
			"yaw_deg": 0.0,
			"floors": 1,
			"wall_h": 4.3,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "teahouse",
			"door_w": 3.0,
			"cam_dist": 19.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "pawnshop_jubao",
			"index": 5,
			"title_cn": "聚宝当铺与银号",
			"sign_text": "聚 宝 当 铺",
			"pos": Vector3(-41.0, 0.0, 58.0),
			"size": Vector3(16.0, 4.6, 12.0),
			"yaw_deg": 180.0,
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.2,
			"floor_tex": "interior_stone_tile",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "pawnshop",
			"door_w": 2.8,
			"cam_dist": 19.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "smithy_qingxi",
			"index": 6,
			"title_cn": "青溪铁匠兵器坊",
			"sign_text": "青 溪 铁 坊",
			"pos": Vector3(-68.0, 0.0, -17.0),
			"size": Vector3(16.0, 4.5, 12.0),
			"yaw_deg": 0.0,
			"floors": 1,
			"wall_h": 4.2,
			"roof_h": 2.1,
			"floor_tex": "interior_cellar_stone",
			"wall_tex": "jiangnan_embankment_stone",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "smithy",
			"door_w": 3.4,
			"cam_dist": 19.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "escort_agency_old",
			"index": 7,
			"title_cn": "沈记旧镖局车马栈",
			"sign_text": "沈 记 旧 栈",
			"pos": Vector3(-68.0, 0.0, 18.0),
			"size": Vector3(18.0, 4.6, 13.0),
			"yaw_deg": 180.0,
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.3,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "escort_old",
			"door_w": 3.4,
			"cam_dist": 20.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "salt_warehouse_east",
			"index": 8,
			"title_cn": "九幽漕运大盐栈",
			"sign_text": "漕 运 盐 栈",
			"pos": Vector3(44.0, 0.0, 19.0),
			"size": Vector3(14.0, 4.8, 20.0),
			"yaw_deg": -90.0, # local +Z faces West (-X) toward East Main Street!
			"floors": 1,
			"wall_h": 4.6,
			"roof_h": 2.4,
			"floor_tex": "interior_cellar_stone",
			"wall_tex": "interior_wood_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "salt_warehouse",
			"door_w": 3.6,
			"cam_dist": 22.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "silk_emporium",
			"index": 9,
			"title_cn": "锦绣绸缎杂货行",
			"sign_text": "锦 绣 绸 庄",
			"pos": Vector3(44.0, 0.0, 58.0),
			"size": Vector3(16.0, 4.6, 12.0),
			"yaw_deg": 180.0,
			"floors": 1,
			"wall_h": 4.3,
			"roof_h": 2.2,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "silk_shop",
			"door_w": 3.0,
			"cam_dist": 19.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "cheng_manor_hall",
			"index": 10,
			"title_cn": "徽州程氏别院正厅",
			"sign_text": "程 氏 别 院",
			"pos": Vector3(44.0, 0.0, -58.0),
			"size": Vector3(18.0, 4.8, 13.0),
			"yaw_deg": 0.0,
			"floors": 1,
			"wall_h": 4.6,
			"roof_h": 2.4,
			"floor_tex": "interior_stone_tile",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "manor_hall",
			"door_w": 3.2,
			"cam_dist": 21.0,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "river_shrine",
			"index": 11,
			"title_cn": "青溪河神古祠",
			"sign_text": "青 溪 河 祠",
			"pos": Vector3(-42.0, 0.0, -82.0),
			"size": Vector3(13.0, 4.8, 16.0),
			"yaw_deg": 90.0, # faces East (+X) toward North Main Road
			"floors": 1,
			"wall_h": 4.6,
			"roof_h": 2.5,
			"floor_tex": "interior_stone_tile",
			"wall_tex": "jiangnan_stucco_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "river_shrine",
			"door_w": 3.2,
			"cam_dist": 20.5,
			"compact_cutaway_meshes": true,
		},
		{
			"id": "watermill_workshop",
			"index": 12,
			"title_cn": "古溪水车磨坊",
			"sign_text": "古 溪 磨 坊",
			"pos": Vector3(12.8, 0.0, -76.0),
			"size": Vector3(9.6, 4.6, 15.0),
			"yaw_deg": 0.0, # West waterwheel sits at X=7.4 dipping directly into the Qingxi Canal!
			"floors": 1,
			"wall_h": 4.4,
			"roof_h": 2.3,
			"floor_tex": "interior_timber_floor",
			"wall_tex": "interior_wood_wall",
			"roof_tex": "jiangnan_slate_tile",
			"kind": "watermill",
			"door_w": 3.0,
			"cam_dist": 20.0,
			"compact_cutaway_meshes": true,
		},
	]


static func get_footprint_rect(b: Dictionary) -> Rect2:
	var pos: Vector3 = b["pos"] as Vector3
	var sz: Vector3 = b["size"] as Vector3
	var yaw: float = absf(wrapf(float(b.get("yaw_deg", 0.0)), -180.0, 180.0))
	var wx: float = sz.z if absf(yaw - 90.0) < 1.0 else sz.x
	var wz: float = sz.x if absf(yaw - 90.0) < 1.0 else sz.z
	return Rect2(pos.x - wx * 0.5, pos.z - wz * 0.5, wx, wz)


static func audit_zero_overlaps() -> int:
	var blds: Array[Dictionary] = get_buildings()
	var overlaps: int = 0
	for i in range(blds.size()):
		var r1: Rect2 = get_footprint_rect(blds[i])
		for j in range(i + 1, blds.size()):
			var r2: Rect2 = get_footprint_rect(blds[j])
			if r1.intersects(r2):
				overlaps += 1
				push_error("BLUEPRINT OVERLAP: %s vs %s" % [blds[i]["id"], blds[j]["id"]])
	return overlaps
