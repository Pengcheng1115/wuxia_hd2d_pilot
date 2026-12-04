extends Control
class_name CRPGWorldMapUI

## 《沧州九渡》交互式水墨世界大地图 (M 键一键开关)
## 支持缩放、拖拽平移、8 箱庭地标悬停详情、驿道高亮、点击沿驿道赶路并推进时辰！

signal travel_completed(node_id: String, node_name: String, advance_to_dusk: bool)
signal closed()

var _font_brush: Font
var _font_body: Font
var _map_data: Dictionary = {}
var _nodes_by_id: Dictionary = {}
var _current_node_id: String = "qingxi_town"
var _hovered_node_id: String = ""
var _unlocked_nodes: Array[String] = ["qingxi_town", "yanyu_boat"]
var _completed_nodes: Dictionary = {}
var _factions_summary: Array = []

var _map_tex: Texture2D
var _canvas_rect: Control
var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO

var _traveling: bool = false
var _travel_from: Vector2 = Vector2.ZERO
var _travel_to: Vector2 = Vector2.ZERO
var _travel_target_id: String = ""
var _travel_t: float = 0.0
var _cloud_t: float = 0.0

var _tooltip_panel: PanelContainer
var _tooltip_title: Label
var _tooltip_body: Label
var _toast_lbl: Label
var _faction_panel: PanelContainer
var _faction_rows_box: VBoxContainer
var _pin_buttons: Dictionary = {}


const DEFAULT_FACTION_STUBS: Array[Dictionary] = [
	{"id": "qingya", "name": "青崖剑派", "color_hex": "#3b8a78", "rep": 5, "standing_cn": "中立"},
	{"id": "jiuyou", "name": "九幽盐帮", "color_hex": "#4a648a", "rep": -10, "standing_cn": "戒备"},
	{"id": "xueyilou", "name": "血衣楼", "color_hex": "#a83644", "rep": -5, "standing_cn": "戒备"},
	{"id": "tixingsi", "name": "提刑司", "color_hex": "#9c4832", "rep": -5, "standing_cn": "戒备"},
	{"id": "chengshi", "name": "程氏盐号", "color_hex": "#b88a38", "rep": 0, "standing_cn": "中立"},
	{"id": "yaowang", "name": "药王幽谷", "color_hex": "#588246", "rep": 0, "standing_cn": "中立"},
	{"id": "moying", "name": "墨影机巧坊", "color_hex": "#725ea3", "rep": 5, "standing_cn": "中立"},
]


func setup(font_brush: Font, font_body: Font) -> void:
	_font_brush = font_brush
	_font_body = font_body
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_load_map_data()
	_build_ui()


func _load_map_data() -> void:
	if ResourceLoader.exists("res://assets/world_map/world_map_cangzhou_raw.png"):
		_map_tex = load("res://assets/world_map/world_map_cangzhou_raw.png")
	var f := FileAccess.open("res://data/world_map_nodes.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_map_data = parsed
			for n: Dictionary in _map_data.get("nodes", []):
				_nodes_by_id[String(n["id"])] = n
		f.close()


func _build_ui() -> void:
	# Dark antique frame backdrop
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.055, 0.05, 1.0)
	add_child(bg)

	# Custom-drawn interactive map surface
	_canvas_rect = Control.new()
	_canvas_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas_rect.offset_left = 36
	_canvas_rect.offset_top = 74
	_canvas_rect.offset_right = -36
	_canvas_rect.offset_bottom = -64
	_canvas_rect.clip_contents = true
	_canvas_rect.draw.connect(_on_canvas_draw)
	_canvas_rect.gui_input.connect(_on_canvas_gui_input)
	add_child(_canvas_rect)

	# Top Header Bar
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 36
	top_bar.offset_right = -36
	top_bar.offset_top = 14
	top_bar.offset_bottom = 66
	add_child(top_bar)

	var title := Label.new()
	title.text = "沧州九渡 江湖舆图"
	if _font_brush:
		title.add_theme_font_override("font", _font_brush)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭地图 [M / Esc]"
	CRPGWuxiaTheme.style_button(close_btn, "gold", _font_body, 15)
	close_btn.pressed.connect(close_map)
	top_bar.add_child(close_btn)

	# Bottom legend & travel toast
	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_lbl.offset_left = 40
	_toast_lbl.offset_right = -40
	_toast_lbl.offset_top = -50
	_toast_lbl.offset_bottom = -14
	_toast_lbl.text = "左键点击相连或已开放箱庭（青溪渡 / 烟雨画舫渡）沿驿道直达 | 滚轮缩放 | 左键拖拽平移 | 悬停地标查看势力态势"
	if _font_body:
		_toast_lbl.add_theme_font_override("font", _font_body)
	_toast_lbl.add_theme_font_size_override("font_size", 15)
	_toast_lbl.add_theme_color_override("font_color", Color(0.86, 0.81, 0.70))
	add_child(_toast_lbl)

	# Compact Seven-Faction Standing Strip docked cleanly in top-right safe margin (ZERO pin overlap!)
	_faction_panel = PanelContainer.new()
	_faction_panel.name = "WorldMapFactionStrip"
	_faction_panel.anchor_left = 1.0
	_faction_panel.anchor_right = 1.0
	_faction_panel.anchor_top = 0.0
	_faction_panel.anchor_bottom = 0.0
	_faction_panel.offset_left = -282.0
	_faction_panel.offset_right = -44.0
	_faction_panel.offset_top = 82.0
	_faction_panel.offset_bottom = 300.0
	_faction_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faction_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
		Color(0.043, 0.075, 0.094, 0.92), Color(0.84, 0.72, 0.46, 0.92), 2, 5, 10, 8
	))
	add_child(_faction_panel)

	var f_root := VBoxContainer.new()
	f_root.add_theme_constant_override("separation", 4)
	f_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faction_panel.add_child(f_root)

	var f_hdr := Label.new()
	f_hdr.text = "沧州七方势力态势"
	if _font_brush:
		f_hdr.add_theme_font_override("font", _font_brush)
	elif _font_body:
		f_hdr.add_theme_font_override("font", _font_body)
	f_hdr.add_theme_font_size_override("font_size", 18)
	f_hdr.add_theme_color_override("font_color", Color(0.96, 0.86, 0.58))
	f_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_root.add_child(f_hdr)

	var f_sep := ColorRect.new()
	f_sep.custom_minimum_size = Vector2(0, 1)
	f_sep.color = Color(0.45, 0.58, 0.60, 0.75)
	f_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_root.add_child(f_sep)

	_faction_rows_box = VBoxContainer.new()
	_faction_rows_box.add_theme_constant_override("separation", 3)
	_faction_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_root.add_child(_faction_rows_box)
	_rebuild_faction_strip()

	# Hover Tooltip Card (strictly wrapped & viewport-clamped so long faction attitude lines NEVER overflow right edge!)
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.custom_minimum_size = Vector2(408, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.082, 0.098, 0.95)
	st.border_color = Color(0.84, 0.72, 0.46, 0.96)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	_tooltip_panel.add_theme_stylebox_override("panel", st)
	add_child(_tooltip_panel)

	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	_tooltip_panel.add_child(tvb)

	_tooltip_title = Label.new()
	_tooltip_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_title.custom_minimum_size = Vector2(380, 0)
	if _font_brush:
		_tooltip_title.add_theme_font_override("font", _font_brush)
	_tooltip_title.add_theme_font_size_override("font_size", 24)
	_tooltip_title.add_theme_color_override("font_color", Color(0.97, 0.88, 0.65))
	tvb.add_child(_tooltip_title)

	_tooltip_body = Label.new()
	_tooltip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_body.custom_minimum_size = Vector2(380, 0)
	if _font_body:
		_tooltip_body.add_theme_font_override("font", _font_body)
	_tooltip_body.add_theme_font_size_override("font_size", 14)
	_tooltip_body.add_theme_color_override("font_color", Color(0.90, 0.92, 0.88))
	tvb.add_child(_tooltip_body)


func set_faction_summary(factions: Array) -> void:
	_factions_summary = []
	for f_v in factions:
		if f_v is Dictionary:
			_factions_summary.append((f_v as Dictionary).duplicate(true))
	_rebuild_faction_strip()
	if not _hovered_node_id.is_empty() and _tooltip_panel != null and _tooltip_panel.visible:
		var mrect := _get_map_rect()
		if _nodes_by_id.has(_hovered_node_id):
			var npos := _node_screen_pos(_nodes_by_id[_hovered_node_id], mrect)
			_refresh_tooltip(_hovered_node_id, _canvas_rect.global_position + npos)


func set_unlocked_nodes(node_ids: Array) -> void:
	var next_nodes: Array[String] = []
	for nid_v in node_ids:
		var nid := String(nid_v)
		if not nid.is_empty() and not (nid in next_nodes):
			next_nodes.append(nid)
	if next_nodes.is_empty():
		next_nodes = ["qingxi_town", "yanyu_boat"]
	_unlocked_nodes = next_nodes
	if _canvas_rect != null:
		_canvas_rect.queue_redraw()


func get_unlocked_nodes() -> Array[String]:
	return _unlocked_nodes.duplicate()


func unlock_node(node_id: String) -> void:
	var norm_id := "qingxi_town" if node_id == "qingxi" else node_id
	if not norm_id.is_empty() and not (norm_id in _unlocked_nodes):
		_unlocked_nodes.append(norm_id)
	if _canvas_rect != null:
		_canvas_rect.queue_redraw()


func mark_node_completed(node_id: String) -> void:
	var norm_id := "qingxi_town" if node_id == "qingxi" else node_id
	if not norm_id.is_empty():
		_completed_nodes[norm_id] = true
	if _canvas_rect != null:
		_canvas_rect.queue_redraw()


func set_completed_nodes(node_ids: Array) -> void:
	_completed_nodes.clear()
	for nid_v in node_ids:
		var raw_id := String(nid_v)
		var norm_id := "qingxi_town" if raw_id == "qingxi" else raw_id
		if not norm_id.is_empty():
			_completed_nodes[norm_id] = true
	if _canvas_rect != null:
		_canvas_rect.queue_redraw()


func get_completed_nodes() -> Array[String]:
	var out: Array[String] = []
	for k in _completed_nodes.keys():
		if bool(_completed_nodes[k]):
			out.append(String(k))
	return out


func is_node_completed(node_id: String) -> bool:
	var norm_id := "qingxi_town" if node_id == "qingxi" else node_id
	return bool(_completed_nodes.get(norm_id, false))


func set_current_node(node_id: String) -> void:
	var norm_id := "qingxi_town" if node_id == "qingxi" else node_id
	if _nodes_by_id.has(norm_id) or not norm_id.is_empty():
		_current_node_id = norm_id
	if _canvas_rect != null:
		_canvas_rect.queue_redraw()


func get_current_node() -> String:
	return _current_node_id


func _is_node_unlocked(nid: String) -> bool:
	return nid in _unlocked_nodes


static func _standing_color(rep: int) -> Color:
	if rep <= -50:
		return Color(0.98, 0.28, 0.26)
	if rep <= -20:
		return Color(0.96, 0.46, 0.34)
	if rep <= -5:
		return Color(0.96, 0.74, 0.34)
	if rep < 15:
		return Color(0.74, 0.82, 0.84)
	if rep < 45:
		return Color(0.42, 0.92, 0.78)
	return Color(0.98, 0.86, 0.48)


static func _short_faction_label(raw_name: String, fid: String) -> String:
	match fid:
		"qingya":
			return "青崖剑派"
		"jiuyou":
			return "九幽盐帮"
		"xueyilou":
			return "血衣楼"
		"tixingsi":
			return "提刑司"
		"chengshi":
			return "程氏盐号"
		"yaowang":
			return "药王幽谷"
		"moying":
			return "墨影机巧"
	var parts := raw_name.split(" · ")
	return parts[0] if not parts.is_empty() else raw_name


func _rebuild_faction_strip() -> void:
	if _faction_rows_box == null:
		return
	for ch in _faction_rows_box.get_children():
		_faction_rows_box.remove_child(ch)
		ch.queue_free()

	var list_src: Array = _factions_summary if not _factions_summary.is_empty() else DEFAULT_FACTION_STUBS
	for f_v in list_src:
		if not (f_v is Dictionary):
			continue
		var f: Dictionary = f_v as Dictionary
		var fid := String(f.get("id", ""))
		var fname := _short_faction_label(String(f.get("name", fid)), fid)
		var rep := int(f.get("rep", 0))
		var standing := String(f.get("standing_cn", "中立"))
		var dot_col := Color.html(String(f.get("color_hex", "#8fa8ab")))
		var st_col := _standing_color(rep)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_faction_rows_box.add_child(row)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = dot_col
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)

		var nl := Label.new()
		nl.text = fname
		nl.custom_minimum_size = Vector2(74, 0)
		if _font_body:
			nl.add_theme_font_override("font", _font_body)
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.94))
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nl)

		var bar := ProgressBar.new()
		bar.min_value = -100.0
		bar.max_value = 100.0
		bar.value = float(clampi(rep, -100, 100))
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(58, 9)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.025, 0.048, 0.062, 0.95)
		bg_sb.border_color = Color(0.28, 0.40, 0.44, 0.85)
		bg_sb.set_border_width_all(1)
		bg_sb.set_corner_radius_all(2)
		var fg_sb := StyleBoxFlat.new()
		fg_sb.bg_color = st_col
		fg_sb.set_corner_radius_all(2)
		bar.add_theme_stylebox_override("background", bg_sb)
		bar.add_theme_stylebox_override("fill", fg_sb)
		row.add_child(bar)

		var rl := Label.new()
		var sign_s := "+" if rep > 0 else ""
		rl.text = "%s%d %s" % [sign_s, rep, standing]
		rl.custom_minimum_size = Vector2(64, 0)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if _font_body:
			rl.add_theme_font_override("font", _font_body)
		rl.add_theme_font_size_override("font_size", 11)
		rl.add_theme_color_override("font_color", st_col)
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rl)


func _build_node_faction_attitude_line(nid: String, faction_txt: String) -> String:
	var list_src: Array = _factions_summary if not _factions_summary.is_empty() else DEFAULT_FACTION_STUBS
	var matched: Array[String] = []
	for f_v in list_src:
		if not (f_v is Dictionary):
			continue
		var f: Dictionary = f_v as Dictionary
		var fid := String(f.get("id", ""))
		var fname := _short_faction_label(String(f.get("name", fid)), fid)
		var rep := int(f.get("rep", 0))
		var standing := String(f.get("standing_cn", "中立"))
		var hit := false
		if nid == "qingxi_town":
			hit = fid in ["qingya", "jiuyou", "tixingsi"]
		elif nid == "yanyu_boat":
			hit = fid in ["xueyilou", "jiuyou", "tixingsi"]
		else:
			if fid == "qingya" and faction_txt.find("青崖") >= 0:
				hit = true
			elif fid == "jiuyou" and (faction_txt.find("盐帮") >= 0 or faction_txt.find("九幽") >= 0):
				hit = true
			elif fid == "xueyilou" and faction_txt.find("血衣") >= 0:
				hit = true
			elif fid == "tixingsi" and (faction_txt.find("提刑") >= 0 or faction_txt.find("锦衣") >= 0):
				hit = true
			elif fid == "chengshi" and faction_txt.find("程氏") >= 0:
				hit = true
			elif fid == "yaowang" and faction_txt.find("药王") >= 0:
				hit = true
			elif fid == "moying" and (faction_txt.find("墨影") >= 0 or faction_txt.find("天狼") >= 0):
				hit = true
		if hit:
			var sign_s := "+" if rep > 0 else ""
			matched.append("%s(%s %s%d)" % [fname, standing, sign_s, rep])
	if matched.is_empty():
		return "七方势力均在观望此地风声"
	return " · ".join(matched)


func open_map(highlight_node_id: String = "") -> void:
	visible = true
	if highlight_node_id != "" and _nodes_by_id.has(highlight_node_id):
		_hovered_node_id = highlight_node_id
		var mrect := _get_map_rect()
		var npos := _node_screen_pos(_nodes_by_id[highlight_node_id], mrect)
		_refresh_tooltip(highlight_node_id, _canvas_rect.global_position + npos)
	_canvas_rect.queue_redraw()


func close_map() -> void:
	visible = false
	_tooltip_panel.visible = false
	closed.emit()


func _get_map_rect() -> Rect2:
	var csz := _canvas_rect.size
	var aspect := 16.0 / 9.0
	var base_w := csz.x
	var base_h := base_w / aspect
	if base_h > csz.y:
		base_h = csz.y
		base_w = base_h * aspect
	var w := base_w * _zoom
	var h := base_h * _zoom
	var origin := (csz - Vector2(w, h)) * 0.5 + _pan
	return Rect2(origin, Vector2(w, h))


func _node_screen_pos(node: Dictionary, mrect: Rect2) -> Vector2:
	return mrect.position + Vector2(float(node["norm_x"]) * mrect.size.x, float(node["norm_y"]) * mrect.size.y)


func _process(delta: float) -> void:
	if not visible:
		return
	_cloud_t += delta
	if _traveling:
		_travel_t = minf(1.0, _travel_t + delta * 1.1)
		if _travel_t >= 1.0:
			_traveling = false
			_current_node_id = _travel_target_id
			var n: Dictionary = _nodes_by_id.get(_current_node_id, {})
			var nm := String(n.get("name", _current_node_id))
			var is_playable := _is_node_unlocked(_current_node_id)
			if is_playable:
				_toast_lbl.text = "已抵【%s】实机箱庭！路途耗费半个时辰，场景与昼夜光影已无缝切换。" % nm
			else:
				_toast_lbl.text = "已沿驿道抵近【%s】外围（后续章节开放；当前可直达实机箱庭：青溪渡、烟雨画舫渡）。" % nm
			travel_completed.emit(_current_node_id, nm, true)
			if is_playable:
				close_map()
				return
	_canvas_rect.queue_redraw()


func _on_canvas_draw() -> void:
	var mrect := _get_map_rect()
	if _map_tex:
		_canvas_rect.draw_texture_rect(_map_tex, mrect, false)
		# Crisp antique rosewood & bronze-gold map frame (zero stray white margins!)
		_canvas_rect.draw_rect(mrect, Color(0.18, 0.13, 0.08, 0.95), false, 6.0)
		_canvas_rect.draw_rect(mrect.grow(-4.0), Color(0.76, 0.62, 0.36, 0.90), false, 2.0)
	else:
		_canvas_rect.draw_rect(mrect, Color(0.82, 0.77, 0.65))

	# Draw road connections
	var drawn := {}
	var cur_roads: Array = _nodes_by_id.get(_current_node_id, {}).get("roads", [])
	for n: Dictionary in _map_data.get("nodes", []):
		var nid := String(n["id"])
		var p0 := _node_screen_pos(n, mrect)
		for nb_id in n.get("roads", []):
			var nb_s := String(nb_id)
			var key := (nid + "|" + nb_s) if nid < nb_s else (nb_s + "|" + nid)
			if drawn.has(key) or not _nodes_by_id.has(nb_s):
				continue
			drawn[key] = true
			var p1 := _node_screen_pos(_nodes_by_id[nb_s], mrect)
			var both_unlocked := _is_node_unlocked(nid) and _is_node_unlocked(nb_s)
			var is_hl := both_unlocked or (nid == _current_node_id and nb_s in cur_roads) or (nb_s == _current_node_id and nid in cur_roads) or (nid == _hovered_node_id) or (nb_s == _hovered_node_id)
			var col := Color(0.32, 0.90, 0.74, 0.96) if both_unlocked else (Color(0.88, 0.30, 0.20, 0.95) if is_hl else Color(0.92, 0.85, 0.70, 0.72))
			var w := 4.0 if both_unlocked else (3.4 if is_hl else 2.0)
			_canvas_rect.draw_dashed_line(p0, p1, Color(0.10, 0.08, 0.06, 0.76), w + 2.8, 10.0)
			_canvas_rect.draw_dashed_line(p0, p1, col, w, 10.0)

	# Draw 8 scene nodes + clean CJK seals
	for n: Dictionary in _map_data.get("nodes", []):
		var nid := String(n["id"])
		var pos := _node_screen_pos(n, mrect)
		var col := Color.html(String(n.get("color", "#8b3a3a")))
		var is_cur := (nid == _current_node_id)
		var is_hov := (nid == _hovered_node_id)
		var is_open := _is_node_unlocked(nid)
		var r := 15.5 if (is_cur or is_hov) else (13.0 if is_open else 11.2)

		if is_cur:
			var pulse := 1.0 + 0.22 * sin(_cloud_t * 4.5)
			_canvas_rect.draw_arc(pos, (r + 7.5) * pulse, 0.0, TAU, 24, Color(0.95, 0.32, 0.22, 0.88), 2.8)
		elif is_open:
			_canvas_rect.draw_arc(pos, r + 6.0, 0.0, TAU, 24, Color(0.34, 0.90, 0.74, 0.92), 2.4)
		_canvas_rect.draw_circle(pos, r + 3.0, Color(0.98, 0.90, 0.64, 0.98) if is_open else Color(0.96, 0.92, 0.83, 0.95))
		_canvas_rect.draw_circle(pos, r, col)

		if _font_body:
			var idx_txt := str(int(n["index"]))
			_canvas_rect.draw_string(_font_body, pos + Vector2(-5.5 if idx_txt.length() == 1 else -9.5, 5.5), idx_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.99, 0.97, 0.92))
			var lbl := ("★ " if is_open else "") + String(n["name"])
			var lsz := _font_body.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
			var lpos := pos + Vector2(-lsz.x * 0.5, r + 20.0)
			var box := Rect2(lpos + Vector2(-7, -16), lsz + Vector2(14, 7))
			_canvas_rect.draw_rect(box, Color(0.98, 0.94, 0.82, 0.97) if is_open else Color(0.96, 0.93, 0.86, 0.94))
			_canvas_rect.draw_rect(box, Color(0.14, 0.52, 0.42, 0.95) if is_open else Color(0.16, 0.12, 0.09, 0.88), false, 2.2 if is_open else 2.0)
			_canvas_rect.draw_string(_font_body, lpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.16, 0.14) if is_open else Color(0.10, 0.08, 0.06))

	# Draw moving party ink token during travel
	if _traveling:
		var tpos := _travel_from.lerp(_travel_to, _travel_t)
		_canvas_rect.draw_circle(tpos, 11.0, Color(0.98, 0.84, 0.38, 0.95))
		_canvas_rect.draw_circle(tpos, 7.0, Color(0.78, 0.18, 0.14, 1.0))


func _on_canvas_gui_input(event: InputEvent) -> void:
	var mrect := _get_map_rect()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom = clampf(_zoom * 1.12, 0.85, 2.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom = clampf(_zoom / 1.12, 0.85, 2.2)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _hit_test_node(mb.position, mrect)
				if hit != "":
					_try_travel_to(hit, mrect)
				else:
					_dragging = true
					_last_mouse = mb.position
			else:
				_dragging = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_pan += mm.position - _last_mouse
			_last_mouse = mm.position
		else:
			var hit := _hit_test_node(mm.position, mrect)
			_hovered_node_id = hit
			if hit != "":
				_refresh_tooltip(hit, mm.global_position + Vector2(22, -24))
			else:
				_tooltip_panel.visible = false


func _hit_test_node(local_pos: Vector2, mrect: Rect2) -> String:
	for n: Dictionary in _map_data.get("nodes", []):
		var p := _node_screen_pos(n, mrect)
		if p.distance_to(local_pos) <= 24.0:
			return String(n["id"])
	return ""


func _refresh_tooltip(nid: String, _gpos: Vector2) -> void:
	var n: Dictionary = _nodes_by_id.get(nid, {})
	if n.is_empty():
		return
	var cur_roads: Array = _nodes_by_id.get(_current_node_id, {}).get("roads", [])
	var is_open := _is_node_unlocked(nid)
	var status := "【当前所在】" if nid == _current_node_id else (
		"【驿道直达 · 点击赶路】" if (nid in cur_roads or is_open) else "【未直连 · 需经相邻驿站】"
	)
	var open_tag := "【当前可踏足实机箱庭】" if is_open else "（随后续章节陆续踏足）"
	var fac_txt := String(n.get("faction", ""))
	var att_line := _build_node_faction_attitude_line(nid, fac_txt)
	_tooltip_title.text = "%d. %s" % [int(n["index"]), String(n["name"])]
	_tooltip_body.text = "%s  |  %s\n盘踞势力：%s\n实时态势：%s\n可探索独立室内：%d 处\n%s" % [
		String(n.get("tag", "")),
		status,
		fac_txt,
		att_line,
		int(n.get("interiors", 1)),
		open_tag,
	]
	_tooltip_panel.visible = true
	_clamp_tooltip_pos()
	call_deferred("_clamp_tooltip_pos")


func _clamp_tooltip_pos() -> void:
	if _tooltip_panel == null or not _tooltip_panel.visible:
		return
	var vp := get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(1920.0, 1080.0)
	var card_w := minf(482.0, maxf(320.0, vp.x - 48.0))
	var inner_w := maxf(280.0, card_w - 28.0)
	if _tooltip_title != null:
		_tooltip_title.custom_minimum_size = Vector2(inner_w, 0.0)
	if _tooltip_body != null:
		_tooltip_body.custom_minimum_size = Vector2(inner_w, 0.0)
	_tooltip_panel.custom_minimum_size = Vector2(card_w, 0.0)
	_tooltip_panel.size = Vector2(card_w, 0.0)
	var min_sz := _tooltip_panel.get_combined_minimum_size()
	var eff_w := minf(maxf(card_w, min_sz.x), vp.x - 40.0)
	var eff_h := minf(maxf(140.0, min_sz.y), vp.y - 140.0)
	_tooltip_panel.size = Vector2(eff_w, eff_h)
	# Dock info card cleanly in the bottom-right margin strictly inside viewport (0px right/bottom overflow!)
	var px := clampf(vp.x - eff_w - 24.0, 24.0, maxf(24.0, vp.x - eff_w - 24.0))
	var py := clampf(vp.y - eff_h - 28.0, 96.0, maxf(96.0, vp.y - eff_h - 24.0))
	_tooltip_panel.position = Vector2(px, py)


func _try_travel_to(target_id: String, mrect: Rect2) -> void:
	if _traveling or target_id == _current_node_id:
		return
	var cur_n: Dictionary = _nodes_by_id.get(_current_node_id, {})
	var target_n: Dictionary = _nodes_by_id.get(target_id, {})
	if target_n.is_empty():
		return
	if (target_id in cur_n.get("roads", [])) or _is_node_unlocked(target_id):
		_travel_from = _node_screen_pos(cur_n, mrect) if not cur_n.is_empty() else _node_screen_pos(target_n, mrect)
		_travel_to = _node_screen_pos(target_n, mrect)
		_travel_target_id = target_id
		_travel_t = 0.0
		_traveling = true
		_toast_lbl.text = "车马启程，正沿驿道前往【%s】..." % String(target_n["name"])
	else:
		_toast_lbl.text = "【%s】与当前据点无直连驿道，请先沿高亮驿道逐站前往！" % String(target_n["name"])
