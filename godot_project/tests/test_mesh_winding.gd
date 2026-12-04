extends SceneTree

## 程序化网格朝向回归：每个三角形的绕序必须是 Godot 正面（顺时针），即 cross(p1-p0, p2-p0) 与法线反向。
## 绕序反了的网格会被背面剔除"翻里朝外"：酒桶只剩内壁，俯视看到朝下的底盖 = 地窖黑色"罐口"椭圆。

const KitScript = preload("res://scripts/crpg/wuxia_chinese_building_kit.gd")
const ChunkScript = preload("res://scripts/crpg/wuxia_yanyu_chunk_builder.gd")

var _passed: int = 0
var _failed: int = 0


func _record(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[PASS] %s%s" % [name, (" — " + detail) if detail != "" else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [name, (" — " + detail) if detail != "" else ""])


func _count_bad(st: SurfaceTool) -> Array:
	var arr: Array = st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bad: int = 0
	var tris: int = verts.size() / 3
	for t in range(tris):
		var p0: Vector3 = verts[t * 3]
		var p1: Vector3 = verts[t * 3 + 1]
		var p2: Vector3 = verts[t * 3 + 2]
		var face_n: Vector3 = (p1 - p0).cross(p2 - p0)
		if face_n.length_squared() < 1e-12:
			continue
		var avg_n: Vector3 = norms[t * 3] + norms[t * 3 + 1] + norms[t * 3 + 2]
		if face_n.dot(avg_n) >= 0.0:
			bad += 1
	return [bad, tris]


func _check(name: String, st: SurfaceTool) -> void:
	var r: Array = _count_bad(st)
	_record(name, int(r[0]) == 0 and int(r[1]) > 0, "%d/%d 个三角形朝向反了" % [r[0], r[1]])


func _initialize() -> void:
	var xf := Transform3D(Basis.from_euler(Vector3(0.3, 1.1, -0.2)), Vector3(3.0, -2.0, 5.0))

	var st_box := SurfaceTool.new(); st_box.begin(Mesh.PRIMITIVE_TRIANGLES)
	KitScript._append_box_to_st(st_box, xf, Vector3(1.2, 0.7, 2.3))
	_check("W1 建筑套件方块（基准）", st_box)

	var st_cyl := SurfaceTool.new(); st_cyl.begin(Mesh.PRIMITIVE_TRIANGLES)
	KitScript._append_cyl_to_st(st_cyl, xf, 0.33, 0.31, 0.88, 10)
	_check("W2 合批圆柱（酒桶/铁箍/火把杆）含上下盖", st_cyl)

	var st_cone := SurfaceTool.new(); st_cone.begin(Mesh.PRIMITIVE_TRIANGLES)
	KitScript._append_cyl_to_st(st_cone, Transform3D.IDENTITY, 0.0, 0.11, 0.32, 8)
	_check("W3 合批圆锥（火焰）", st_cone)

	var st_lan := SurfaceTool.new(); st_lan.begin(Mesh.PRIMITIVE_TRIANGLES)
	ChunkScript._append_lantern_spindle(st_lan, Vector3(0.88, 3.92, 0.0), 0.21, 0.56, 8)
	_check("W4 烟雨街灯笼球", st_lan)

	var st_cbox := SurfaceTool.new(); st_cbox.begin(Mesh.PRIMITIVE_TRIANGLES)
	ChunkScript._append_box(st_cbox, xf, Vector3(0.56, 0.36, 0.56))
	_check("W5 烟雨街方块", st_cbox)

	print("RESULT passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
