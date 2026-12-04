extends Node3D
class_name WuxiaChunkManager

## Seamless Streaming Chunk Manager for 《青溪寒刃》
## - Organizes each climate region into an extensible 2D grid of seamless 220m x 220m chunks.
## - Adjacent chunks (e.g. (1,0) Yanyu Canal, (-1,0) Bamboo Road, (0,-1) North Mill) can be
##   registered and streamed automatically without loading screens or re-architecting core chunks.
## - Aggregates cutaway buildings, POIs, NPCs, bridges, and spatial bounds across all loaded chunks.

signal chunk_mounted(coord: Vector2i, chunk_data: Dictionary)

const CHUNK_SIZE_M: float = 220.0
const LOAD_RADIUS_CHUNKS: int = 1
const UNLOAD_RADIUS_CHUNKS: int = 2
const PRELOAD_BORDER_DIST_M: float = 90.0
const HIBERNATE_BORDER_DIST_M: float = 68.0
const WAKE_BORDER_DIST_M: float = 56.0

var _region_id: String = "jiangnan_qingxi"
var _region_name: String = "江南泽国 · 沧州青溪板块"
var _registered_builders: Dictionary = {} # Vector2i -> Dictionary{name, builder_callable, meta}
var _loaded_chunks: Dictionary = {}       # Vector2i -> Dictionary{root, data, coord}
var _active_chunk_coord: Vector2i = Vector2i(999, 999)

var all_cutaway_buildings: Array[Dictionary] = []
var all_canopy_roofs: Array[Dictionary] = []
var all_pois: Array[Dictionary] = []
var all_units: Array = []
var all_alt_labels: Array[Dictionary] = []
var all_anim_boats: Array[Dictionary] = []
var all_anim_wheels: Array[Node3D] = []
var all_lantern_lights: Array[Light3D] = []
var all_wine_jars: Array[Dictionary] = []
var all_containers: Array[Dictionary] = []
var all_water_zones: Array[Dictionary] = []
var active_world_rect: Rect2 = Rect2(-106.5, -106.5, 213.0, 213.0)


func configure_region(region_id: String, region_name: String) -> void:
	_region_id = region_id
	_region_name = region_name


func register_chunk(coord: Vector2i, chunk_name: String, builder_cb: Callable, edge_meta: Dictionary = {}) -> void:
	_registered_builders[coord] = {
		"coord": coord,
		"name": chunk_name,
		"builder": builder_cb,
		"edges": edge_meta,
	}


func world_pos_to_chunk(pos: Vector3) -> Vector2i:
	var half: float = CHUNK_SIZE_M * 0.5
	var cx: int = int(floor((pos.x + half) / CHUNK_SIZE_M))
	var cz: int = int(floor((pos.z + half) / CHUNK_SIZE_M))
	return Vector2i(cx, cz)


func chunk_to_world_origin(coord: Vector2i) -> Vector3:
	return Vector3(float(coord.x) * CHUNK_SIZE_M, 0.0, float(coord.y) * CHUNK_SIZE_M)


func has_registered_chunk(coord: Vector2i) -> bool:
	return _registered_builders.has(coord)


func is_chunk_loaded(coord: Vector2i) -> bool:
	return _loaded_chunks.has(coord)


func get_loaded_chunk_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key in _loaded_chunks.keys():
		if key is Vector2i:
			out.append(key as Vector2i)
	return out


func get_connected_edges(coord: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var dirs := [
		["north", Vector2i(0, -1)],
		["south", Vector2i(0, 1)],
		["west", Vector2i(-1, 0)],
		["east", Vector2i(1, 0)],
	]
	for item in dirs:
		var dname: String = str(item[0])
		var off: Vector2i = item[1] as Vector2i
		if _registered_builders.has(coord + off):
			out.append(dname)
	return out


func get_chunk_data(coord: Vector2i) -> Dictionary:
	if not _loaded_chunks.has(coord):
		return {}
	var entry: Dictionary = _loaded_chunks[coord] as Dictionary
	return entry.get("data", {}) as Dictionary


func _distance_to_chunk_bounds_xz(pos: Vector3, coord: Vector2i) -> float:
	var org: Vector3 = chunk_to_world_origin(coord)
	var half: float = CHUNK_SIZE_M * 0.5
	var dx: float = maxf(0.0, maxf((org.x - half) - pos.x, pos.x - (org.x + half)))
	var dz: float = maxf(0.0, maxf((org.z - half) - pos.z, pos.z - (org.z + half)))
	return sqrt(dx * dx + dz * dz)


func ensure_chunk_loaded_at(pos: Vector3) -> bool:
	var target_c: Vector2i = world_pos_to_chunk(pos)
	if not _registered_builders.has(target_c):
		return false
	var newly_mounted: Array[Vector2i] = []
	if not _loaded_chunks.has(target_c):
		_mount_chunk(target_c)
		newly_mounted.append(target_c)
	_active_chunk_coord = target_c
	# Also ensure focus chunk is visible immediately
	var entry: Dictionary = _loaded_chunks[target_c] as Dictionary
	var holder: Node3D = entry.get("root", null) as Node3D
	if holder != null and is_instance_valid(holder) and not holder.visible:
		holder.visible = true

	if not newly_mounted.is_empty():
		_rebuild_aggregates()
		for mc: Vector2i in newly_mounted:
			var m_entry: Dictionary = _loaded_chunks[mc] as Dictionary
			chunk_mounted.emit(mc, m_entry.get("data", {}) as Dictionary)

	# Sync adjacent pre-streaming and hibernation around target position
	update_streaming(pos)
	return _loaded_chunks.has(target_c)


func update_streaming(focus_pos: Vector3) -> bool:
	var center_c: Vector2i = world_pos_to_chunk(focus_pos)
	_active_chunk_coord = center_c
	var newly_mounted: Array[Vector2i] = []

	# 1. Focus chunk ALWAYS mounts if registered
	if _registered_builders.has(center_c) and not _loaded_chunks.has(center_c):
		_mount_chunk(center_c)
		newly_mounted.append(center_c)

	# 2. Adjacent registered chunks mount ONLY when focus_pos is within PRELOAD_BORDER_DIST_M (90m) of their border!
	for key in _registered_builders.keys():
		var c: Vector2i = key as Vector2i
		if _loaded_chunks.has(c):
			continue
		var cheb: int = maxi(absi(c.x - center_c.x), absi(c.y - center_c.y))
		if cheb <= LOAD_RADIUS_CHUNKS and _distance_to_chunk_bounds_xz(focus_pos, c) <= PRELOAD_BORDER_DIST_M:
			_mount_chunk(c)
			newly_mounted.append(c)

	# 3. Persistent town chunks NEVER queue_free() (preserves living NPCs, loot bags, wine jars & reserve camp);
	#    hibernate holder.visible = false past 68m from border and wake instantly within 56m (seamless across boundary!)
	for key in _loaded_chunks.keys():
		var c: Vector2i = key as Vector2i
		var entry: Dictionary = _loaded_chunks[c] as Dictionary
		var holder: Node3D = entry.get("root", null) as Node3D
		if holder == null or not is_instance_valid(holder):
			continue
		var dist_b: float = _distance_to_chunk_bounds_xz(focus_pos, c)
		if c == center_c or dist_b <= WAKE_BORDER_DIST_M:
			if not holder.visible:
				holder.visible = true
		elif dist_b > HIBERNATE_BORDER_DIST_M:
			if holder.visible:
				holder.visible = false

	if not newly_mounted.is_empty():
		_rebuild_aggregates()
		for mc: Vector2i in newly_mounted:
			var m_entry: Dictionary = _loaded_chunks[mc] as Dictionary
			chunk_mounted.emit(mc, m_entry.get("data", {}) as Dictionary)
		return true
	return false


func _mount_chunk(coord: Vector2i) -> void:
	var reg: Dictionary = _registered_builders[coord] as Dictionary
	var cb: Callable = reg["builder"] as Callable
	var holder := Node3D.new()
	holder.name = "Chunk_%d_%d" % [coord.x, coord.y]
	holder.position = chunk_to_world_origin(coord)
	add_child(holder)

	var chunk_data: Dictionary = cb.call(holder, coord) as Dictionary
	_loaded_chunks[coord] = {
		"coord": coord,
		"name": str(reg.get("name", holder.name)),
		"root": holder,
		"data": chunk_data,
	}


func _unmount_chunk(coord: Vector2i) -> void:
	# Kept for explicit manual teardown only; streaming uses non-destructive visibility hibernation!
	if not _loaded_chunks.has(coord):
		return
	var entry: Dictionary = _loaded_chunks[coord] as Dictionary
	var holder: Node3D = entry.get("root", null) as Node3D
	if holder != null and is_instance_valid(holder):
		holder.queue_free()
	_loaded_chunks.erase(coord)


func _rebuild_aggregates() -> void:
	all_cutaway_buildings.clear()
	all_canopy_roofs.clear()
	all_pois.clear()
	all_units.clear()
	all_alt_labels.clear()
	all_anim_boats.clear()
	all_anim_wheels.clear()
	all_lantern_lights.clear()
	all_wine_jars.clear()
	all_containers.clear()
	all_water_zones.clear()

	var min_x: float = 99999.0
	var max_x: float = -99999.0
	var min_z: float = 99999.0
	var max_z: float = -99999.0
	var half_pad: float = CHUNK_SIZE_M * 0.5 - 3.5

	for key in _loaded_chunks.keys():
		var c: Vector2i = key as Vector2i
		var entry: Dictionary = _loaded_chunks[c] as Dictionary
		var data: Dictionary = entry.get("data", {}) as Dictionary
		var org: Vector3 = chunk_to_world_origin(c)

		min_x = minf(min_x, org.x - half_pad)
		max_x = maxf(max_x, org.x + half_pad)
		min_z = minf(min_z, org.z - half_pad)
		max_z = maxf(max_z, org.z + half_pad)

		for cb_item in (data.get("cutaway_buildings", []) as Array):
			if cb_item is Dictionary:
				all_cutaway_buildings.append(cb_item as Dictionary)
		for cp_item in (data.get("canopy_roofs", []) as Array):
			if cp_item is Dictionary:
				all_canopy_roofs.append(cp_item as Dictionary)
		for poi_item in (data.get("pois", []) as Array):
			if poi_item is Dictionary:
				all_pois.append(poi_item as Dictionary)
		for u_item in (data.get("units", []) as Array):
			all_units.append(u_item)
		for alt_item in (data.get("alt_labels", []) as Array):
			if alt_item is Dictionary:
				all_alt_labels.append(alt_item as Dictionary)
		for b_item in (data.get("boats", []) as Array):
			if b_item is Dictionary:
				all_anim_boats.append(b_item as Dictionary)
		for w_item in (data.get("wheels", []) as Array):
			if w_item is Node3D:
				all_anim_wheels.append(w_item as Node3D)
		for l_item in (data.get("lantern_lights", []) as Array):
			if l_item is Light3D:
				all_lantern_lights.append(l_item as Light3D)
		for j_item in (data.get("wine_jars", []) as Array):
			if j_item is Dictionary:
				all_wine_jars.append(j_item as Dictionary)
		for cnt_item in (data.get("containers", []) as Array):
			if cnt_item is Dictionary:
				all_containers.append(cnt_item as Dictionary)
		for wz_item in (data.get("water_zones", []) as Array):
			if wz_item is Dictionary:
				all_water_zones.append(wz_item as Dictionary)

	if max_x > min_x and max_z > min_z:
		active_world_rect = Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


func get_current_chunk_title(pos: Vector3) -> String:
	var c: Vector2i = world_pos_to_chunk(pos)
	if _loaded_chunks.has(c):
		var entry: Dictionary = _loaded_chunks[c] as Dictionary
		var nm: String = str(entry.get("name", "青溪渡")).replace("大区", "")
		return nm if not nm.is_empty() else "青溪渡"
	if _registered_builders.has(c):
		var reg: Dictionary = _registered_builders[c] as Dictionary
		var rnm: String = str(reg.get("name", "青溪渡")).replace("大区", "")
		return rnm if not rnm.is_empty() else "青溪渡"
	return _region_name.replace("大区", "")


func get_loaded_chunk_count() -> int:
	return _loaded_chunks.size()


func get_registered_edge_info() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in _registered_builders.keys():
		var reg: Dictionary = _registered_builders[key] as Dictionary
		out.append({
			"coord": reg["coord"],
			"name": reg["name"],
			"edges": reg["edges"],
		})
	return out
