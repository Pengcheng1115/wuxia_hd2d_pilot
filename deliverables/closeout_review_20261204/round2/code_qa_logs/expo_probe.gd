extends SceneTree
# 只读探针：记录地窖 <-> 地面切换时相机 exposure_multiplier 的逐帧值（非 capture 模式 = 正常游玩路径）
func _initialize() -> void:
	call_deferred("_run")

func _rec(s, tag: String, n: int) -> void:
	var line := tag + ":"
	for i in n:
		await process_frame
		line += " %.2f" % s._cam_attrs.exposure_multiplier
	print(line, " | floor=", s._active_cutaway_floor, " cellar_light=", s._cellar_lighting_active, " cut=", s._active_cutaway_id, " sun=", snappedf(s._sun.light_energy, 0.01))

func _run() -> void:
	var s = (load("res://scenes/qingxi_crpg_m0.tscn") as PackedScene).instantiate()
	root.add_child(s)
	for i in 10:
		await process_frame
	print("capture_mode=", s._capture_mode, " start_mult=", s._cam_attrs.exposure_multiplier)
	s._snap_seamless_at(Vector3(-28.4, -3.36, 25.0), -22.0, -34.0, 15.0)
	await _rec(s, "ENTER_CELLAR(frames@60fps)", 40)
	for i in 120:
		await process_frame
	print("settled_in_cellar mult=", s._cam_attrs.exposure_multiplier)
	s._snap_seamless_at(Vector3(-14.5, 0.15, 1.8), -22.0, -34.0, 21.5)
	await _rec(s, "EXIT_TO_PLAZA(frames@60fps)", 40)
	s.queue_free()
	await process_frame
	quit(0)
