extends Control
class_name CRPGDialogueUI

## HD-2D CRPG 右侧宣纸卷轴检定对话栏 + 左下全 18 位角色高清工笔水墨立绘 + 序章 16:9 水墨剧情 CG 展演器
## 自动加载全部主角与序章 NPC 半身立绘（黑面曹、盐帮刀手、暗卫弩手、钱算盘、周镇山、孙掌柜、店小二、陈老掌柜、老船夫等）

signal dialogue_action(action: String, flag: String)
signal dialogue_closed()

const SKILL_NAMES := {
	"jianshi": "见识",
	"qiaoshou": "巧手",
	"jibian": "机变",
	"neicha": "内察",
	"weishi": "威势",
}

const SPEAKER_TITLES := {
	"shenjuan": "沈倦 · 青溪渡灰道仵作",
	"subanxia": "苏半夏 · 药王谷叛出毒医",
	"luqingshuang": "陆青霜 · 断剑庄弃徒女剑客",
	"huasanye": "花三爷 · 江南神偷百晓生",
	"tiewujiu": "铁无咎 · 沈家断臂旧部",
	"boss_cao": "黑面曹 · 九幽盐帮头目",
	"cellar_overseer": "疤面洪 · 地下盐窖管事",
	"salt_bandit": "盐帮刀手 · 九幽帮众",
	"spy_archer": "提刑司暗卫 · 锦衣密探",
	"qian_suanpan": "钱算盘 · 盐帮账房先生",
	"master_zhou": "周镇山 · 清风武馆馆主",
	"innkeeper_sun": "孙掌柜 · 醉月客栈东家",
	"waiter_xiaoer": "客栈店小二 · 跑堂伙计",
	"apothecary_chen": "陈老掌柜 · 青溪药铺掌柜",
	"boatman_wu": "老渡夫 · 青溪乌篷船夫",
}

var _font_brush: Font
var _font_body: Font
var _portraits: Dictionary = {}

var _portrait_card: PanelContainer
var _portrait_rect: TextureRect
var _portrait_name: Label
var _scroll_wrap: VBoxContainer
var _scroll_panel: PanelContainer
var _speaker_lbl: Label
var _body_lbl: Label
var _assist_lbl: Label
var _options_box: VBoxContainer

# 16:9 Prologue Ink-Wash CG Story Overlay
var _cg_overlay: PanelContainer
var _cg_tex: TextureRect
var _cg_title: Label
var _cg_caption: Label
var _cg_active: bool = false

var _party_data: Array = []
var _party_units: Array = []
var _flags: Dictionary = {}
var _items_db = null
var _action_defs: Dictionary = {}
var _active: bool = false
var _cur_portrait_id: String = ""
var _current_options: Array = []
var _waiting_continue: bool = false
var _continue_callback: Callable


func setup(font_brush: Font, font_body: Font, party_data: Array, extra_portraits: Dictionary = {}) -> void:
	_font_brush = font_brush
	_font_body = font_body
	_party_data = party_data
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	# Auto-load EVERY *_bust.png portrait across party + all Prologue NPCs & bosses!
	var all_ids := [
		"shenjuan", "subanxia", "luqingshuang", "huasanye", "tiewujiu",
		"yinjiuniang", "xiaolinchuan", "kongwen", "baiya",
		"boss_cao", "cellar_overseer", "salt_bandit", "spy_archer", "qian_suanpan",
		"master_zhou", "innkeeper_sun", "waiter_xiaoer", "apothecary_chen", "boatman_wu",
	]
	for cid: String in all_ids:
		var bp := "res://assets/characters/portraits/%s_bust.png" % cid
		if ResourceLoader.exists(bp):
			_portraits[cid] = load(bp)
	for p: Dictionary in _party_data:
		var pp := String(p.get("portrait", ""))
		if pp != "" and ResourceLoader.exists(pp):
			_portraits[String(p["id"])] = load(pp)
	for k in extra_portraits.keys():
		var ep := String(extra_portraits[k])
		if ep != "" and ResourceLoader.exists(ep):
			_portraits[String(k)] = load(ep)

	_build_ui()


func get_loaded_portrait_ids() -> Array:
	return _portraits.keys()


func _build_ui() -> void:
	# Bottom-Left Antique Rosewood Framed Transparent Gongbi Bust Portrait
	_portrait_card = PanelContainer.new()
	_portrait_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_portrait_card.offset_left = 28
	_portrait_card.offset_top = -454
	_portrait_card.offset_right = 342
	_portrait_card.offset_bottom = -24
	var pst := CRPGWuxiaTheme.make_panel(Color(0.088, 0.080, 0.068, 0.96), Color(0.80, 0.66, 0.38, 0.96), 2, 6, 8, 8)
	_portrait_card.add_theme_stylebox_override("panel", pst)
	add_child(_portrait_card)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	_portrait_card.add_child(pvb)

	var p_frame := PanelContainer.new()
	p_frame.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.15, 0.135, 0.115, 0.96), Color(0.62, 0.50, 0.30, 0.90), 1, 4, 2, 2))
	pvb.add_child(p_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(290, 364)
	p_frame.add_child(_portrait_rect)

	_portrait_name = Label.new()
	_portrait_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_brush:
		_portrait_name.add_theme_font_override("font", _font_brush)
	_portrait_name.add_theme_font_size_override("font_size", 22)
	_portrait_name.add_theme_color_override("font_color", Color(0.96, 0.89, 0.70))
	pvb.add_child(_portrait_name)

	# Right-Side Compact Content-Fitted Warm Xuan-Paper Hanging Scroll (aligned with bottom-left portrait, ZERO 65% blank void!)
	_scroll_wrap = VBoxContainer.new()
	_scroll_wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_scroll_wrap.offset_left = -740
	_scroll_wrap.offset_right = -24
	_scroll_wrap.offset_top = -480
	_scroll_wrap.offset_bottom = -24
	_scroll_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_scroll_wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_scroll_wrap.custom_minimum_size = Vector2(716, 0)
	_scroll_wrap.add_theme_constant_override("separation", 0)
	_scroll_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scroll_wrap)

	var make_roller := func() -> PanelContainer:
		var r := PanelContainer.new()
		r.custom_minimum_size = Vector2(0, 16)
		var rst := StyleBoxFlat.new()
		rst.bg_color = Color(0.18, 0.11, 0.075, 0.98)
		rst.border_color = Color(0.84, 0.69, 0.36, 0.96)
		rst.set_border_width_all(2)
		rst.set_corner_radius_all(6)
		r.add_theme_stylebox_override("panel", rst)
		return r

	_scroll_wrap.add_child(make_roller.call())

	_scroll_panel = PanelContainer.new()
	_scroll_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_scroll_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/textures/ui/xuan_scroll_paper.png"):
		var t_st := StyleBoxTexture.new()
		t_st.texture = load("res://assets/textures/ui/xuan_scroll_paper.png")
		t_st.modulate_color = Color(0.98, 0.96, 0.92, 0.97)
		t_st.content_margin_left = 26
		t_st.content_margin_right = 26
		t_st.content_margin_top = 18
		t_st.content_margin_bottom = 18
		_scroll_panel.add_theme_stylebox_override("panel", t_st)
	else:
		var sst := CRPGWuxiaTheme.make_panel(Color(0.91, 0.87, 0.77, 0.96), Color(0.62, 0.48, 0.28, 0.92), 2, 2, 26, 18)
		_scroll_panel.add_theme_stylebox_override("panel", sst)
	_scroll_wrap.add_child(_scroll_panel)
	_scroll_wrap.add_child(make_roller.call())

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_scroll_panel.add_child(vb)

	var header := Label.new()
	header.text = "江湖查案 · 宣纸卷轴检定（按 1~6 选择 / Esc 退出）"
	if _font_body:
		header.add_theme_font_override("font", _font_body)
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", Color(0.46, 0.34, 0.20))
	vb.add_child(header)

	_speaker_lbl = Label.new()
	if _font_brush:
		_speaker_lbl.add_theme_font_override("font", _font_brush)
	_speaker_lbl.add_theme_font_size_override("font_size", 33)
	_speaker_lbl.add_theme_color_override("font_color", Color(0.54, 0.14, 0.10))
	vb.add_child(_speaker_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(0.58, 0.44, 0.26, 0.55)
	vb.add_child(sep)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		_body_lbl.add_theme_font_override("font", _font_body)
	_body_lbl.add_theme_font_size_override("font_size", 18)
	_body_lbl.add_theme_color_override("font_color", Color(0.11, 0.09, 0.07))
	_body_lbl.add_theme_constant_override("line_spacing", 8)
	_body_lbl.custom_minimum_size = Vector2(0, 64)
	vb.add_child(_body_lbl)

	# Compact Editorial Party Skill-Assist & Case Clue Strip (eliminates empty middle gap & shows live party assist stats!)
	var assist_box := PanelContainer.new()
	var ast := StyleBoxFlat.new()
	ast.bg_color = Color(0.84, 0.79, 0.68, 0.58)
	ast.border_color = Color(0.56, 0.43, 0.25, 0.55)
	ast.set_border_width_all(1)
	ast.set_corner_radius_all(3)
	ast.content_margin_left = 12
	ast.content_margin_right = 12
	ast.content_margin_top = 6
	ast.content_margin_bottom = 6
	assist_box.add_theme_stylebox_override("panel", ast)
	vb.add_child(assist_box)

	_assist_lbl = Label.new()
	_assist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		_assist_lbl.add_theme_font_override("font", _font_body)
	_assist_lbl.add_theme_font_size_override("font_size", 13)
	_assist_lbl.add_theme_color_override("font_color", Color(0.32, 0.23, 0.14))
	assist_box.add_child(_assist_lbl)

	var sep2 := ColorRect.new()
	sep2.custom_minimum_size = Vector2(0, 2)
	sep2.color = Color(0.58, 0.44, 0.26, 0.45)
	vb.add_child(sep2)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 10)
	vb.add_child(_options_box)

	# Fullscreen Ink-Wash Story CG Presentation Panel (for Prologue 3 Key Story CGs!)
	_cg_overlay = PanelContainer.new()
	_cg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_overlay.visible = false
	_cg_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_cg_overlay.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.04, 0.04, 0.045, 0.96), Color(0.74, 0.62, 0.36, 0.85), 2, 0, 56, 36))
	add_child(_cg_overlay)

	var cg_vb := VBoxContainer.new()
	cg_vb.add_theme_constant_override("separation", 14)
	_cg_overlay.add_child(cg_vb)

	_cg_title = Label.new()
	_cg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_brush:
		_cg_title.add_theme_font_override("font", _font_brush)
	_cg_title.add_theme_font_size_override("font_size", 38)
	_cg_title.add_theme_color_override("font_color", Color(0.96, 0.89, 0.72))
	cg_vb.add_child(_cg_title)

	var cg_frame := PanelContainer.new()
	cg_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cg_frame.clip_contents = true
	cg_frame.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.06, 0.06, 0.07, 1.0), Color(0.82, 0.68, 0.38, 0.92), 2, 4, 4, 4))
	cg_vb.add_child(cg_frame)

	_cg_tex = TextureRect.new()
	_cg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cg_frame.add_child(_cg_tex)

	var cg_bot := HBoxContainer.new()
	cg_bot.add_theme_constant_override("separation", 20)
	cg_vb.add_child(cg_bot)

	_cg_caption = Label.new()
	_cg_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cg_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font_body:
		_cg_caption.add_theme_font_override("font", _font_body)
	_cg_caption.add_theme_font_size_override("font_size", 19)
	_cg_caption.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	cg_bot.add_child(_cg_caption)

	var cg_close := Button.new()
	cg_close.text = "合上画卷 [E / Esc]"
	cg_close.custom_minimum_size = Vector2(180, 44)
	CRPGWuxiaTheme.style_button(cg_close, "gold", _font_body, 17)
	cg_close.pressed.connect(close_story_cg)
	cg_bot.add_child(cg_close)


func is_open() -> bool:
	return _active or _cg_active


func open_story_cg(cg_path: String, title_txt: String, caption_txt: String) -> void:
	if not ResourceLoader.exists(cg_path):
		return
	_cg_tex.texture = load(cg_path)
	_cg_title.text = title_txt
	_cg_caption.text = caption_txt
	_cg_active = true
	_cg_overlay.visible = true
	_portrait_card.visible = false
	_scroll_wrap.visible = false
	visible = true


func close_story_cg() -> void:
	_cg_active = false
	_cg_overlay.visible = false
	if not _active:
		visible = false
		dialogue_closed.emit()
	else:
		_portrait_card.visible = true
		_scroll_wrap.visible = true


func set_party_units(units: Array) -> void:
	_party_units = units


func set_items_db(items_db) -> void:
	_items_db = items_db


func set_action_defs(defs: Dictionary) -> void:
	_action_defs = defs


func _is_combat_action_name(act_s: String) -> bool:
	if (
		act_s.begins_with("start_battle")
		or act_s.begins_with("start_inn_")
		or act_s.begins_with("start_cellar_")
		or act_s.begins_with("start_yanyu_")
		or act_s.begins_with("start_ch")
	):
		return true
	if _action_defs.has(act_s):
		var steps_v = _action_defs[act_s]
		if steps_v is Array:
			for st_v in (steps_v as Array):
				if st_v is Dictionary and String((st_v as Dictionary).get("op", "")) == "start_encounter":
					return true
	return false


func get_current_options() -> Array:
	return _current_options


func _best_party_for_skill(skill_id: String) -> Dictionary:
	var best := {"name": "沈倦", "val": 0, "id": "shenjuan"}
	if not _party_units.is_empty():
		var checked_live := false
		for u in _party_units:
			if u == null or not is_instance_valid(u):
				continue
			if not bool(u.alive):
				continue
			checked_live = true
			var sk: Dictionary = u.skills_crpg if (u.skills_crpg is Dictionary) else {}
			var v := int(sk.get(skill_id, 0))
			if v > int(best["val"]):
				var uname := String(u.display_name).split(" · ")[0]
				best = {"name": uname, "val": v, "id": String(u.unit_id)}
		if checked_live:
			return best
		for u2 in _party_units:
			if u2 == null or not is_instance_valid(u2):
				continue
			var sk2: Dictionary = u2.skills_crpg if (u2.skills_crpg is Dictionary) else {}
			var v2 := int(sk2.get(skill_id, 0))
			if v2 > int(best["val"]):
				var uname2 := String(u2.display_name).split(" · ")[0]
				best = {"name": uname2, "val": v2, "id": String(u2.unit_id)}
		return best
	for p: Dictionary in _party_data:
		var sk: Dictionary = p.get("skills_crpg", {})
		var v := int(sk.get(skill_id, 0))
		if v > int(best["val"]):
			best = {"name": String(p["name"]), "val": v, "id": String(p["id"])}
	return best


func _refresh_assist_strip() -> void:
	if _assist_lbl == null:
		return
	var b_js := _best_party_for_skill("jianshi")
	var b_qs := _best_party_for_skill("qiaoshou")
	var b_jb := _best_party_for_skill("jibian")
	var b_nc := _best_party_for_skill("neicha")
	var b_ws := _best_party_for_skill("weishi")
	var clues := 0
	for k in _flags.keys():
		if bool(_flags[k]) and (String(k).begins_with("clue_") or String(k) == "token_taken"):
			clues += 1
	_assist_lbl.text = "协检：见识%d(%s) · 巧手%d(%s) · 机变%d(%s) · 内察%d(%s) · 威势%d(%s) │ 线索 %d" % [
		int(b_js["val"]), String(b_js["name"]),
		int(b_qs["val"]), String(b_qs["name"]),
		int(b_jb["val"]), String(b_jb["name"]),
		int(b_nc["val"]), String(b_nc["name"]),
		int(b_ws["val"]), String(b_ws["name"]),
		clues,
	]


func _fit_scroll_height() -> void:
	if _scroll_wrap == null:
		return
	var vp := get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(1920.0, 1080.0)
	var scroll_w := minf(716.0, maxf(460.0, vp.x - 392.0))
	_scroll_wrap.custom_minimum_size = Vector2(scroll_w, 0.0)
	# Set width first without pushing offset_bottom past screen bottom, then compute exact wrapped minimum height!
	_scroll_wrap.offset_left = -(scroll_w + 24.0)
	_scroll_wrap.offset_right = -24.0
	_scroll_wrap.offset_bottom = -24.0
	_scroll_wrap.size = Vector2(scroll_w, _scroll_wrap.size.y)
	var min_h: float = _scroll_wrap.get_combined_minimum_size().y
	if _scroll_panel != null:
		min_h = maxf(min_h, _scroll_panel.get_combined_minimum_size().y + 32.0)
	var max_h := maxf(300.0, vp.y - 72.0)
	var target_h := clampf(maxf(min_h, 300.0), 300.0, max_h)
	_scroll_wrap.offset_bottom = -24.0
	_scroll_wrap.offset_top = -(24.0 + target_h)
	_scroll_wrap.size = Vector2(scroll_w, target_h)


func open_dialogue(dlg: Dictionary, flags: Dictionary) -> void:
	_flags = flags
	_active = true
	_cg_active = false
	_cg_overlay.visible = false
	_scroll_wrap.visible = true
	_waiting_continue = false
	_continue_callback = Callable()
	visible = true
	_cur_portrait_id = String(dlg.get("portrait_id", "shenjuan"))
	_set_portrait(_cur_portrait_id, String(dlg.get("speaker", "")))
	_speaker_lbl.text = String(dlg.get("speaker", ""))
	_body_lbl.text = String(dlg.get("body", ""))
	_refresh_assist_strip()
	_rebuild_options(dlg.get("options", []))
	_fit_scroll_height()
	call_deferred("_fit_scroll_height")


func _finish_pending_continue() -> bool:
	if not _waiting_continue:
		return false
	var cb: Callable = _continue_callback
	_waiting_continue = false
	_continue_callback = Callable()
	if cb.is_valid():
		cb.call()
		return true
	return false


func handle_shortcut_key(keycode: Key) -> bool:
	if _cg_active:
		if keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER]:
			close_story_cg()
			return true
		return false
	if not _active:
		return false
	if keycode == KEY_ESCAPE:
		if _waiting_continue:
			_finish_pending_continue()
		else:
			close_dialogue()
		return true
	if _waiting_continue and keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
		_finish_pending_continue()
		return true
	var idx := -1
	match keycode:
		KEY_1: idx = 0
		KEY_2: idx = 1
		KEY_3: idx = 2
		KEY_4: idx = 3
		KEY_5: idx = 4
		KEY_6: idx = 5
	if idx >= 0 and idx < _current_options.size():
		var item: Dictionary = _current_options[idx]
		if bool(item.get("passed", true)):
			_choose_option(item["opt"])
			return true
	return false


func _set_portrait(pid: String, caption: String) -> void:
	if _portraits.has(pid):
		_portrait_rect.texture = _portraits[pid]
		_portrait_card.visible = true
	else:
		_portrait_card.visible = false
	if SPEAKER_TITLES.has(pid):
		_portrait_name.text = String(SPEAKER_TITLES[pid])
		return
	for p: Dictionary in _party_data:
		if String(p["id"]) == pid:
			_portrait_name.text = "%s · %s" % [String(p["name"]), String(p["title"])]
			return
	_portrait_name.text = caption


func _rebuild_options(opts: Array) -> void:
	for c in _options_box.get_children():
		c.queue_free()
	_current_options.clear()

	var disp_idx := 0
	for idx in range(opts.size()):
		var opt: Dictionary = opts[idx]
		var req_flag := String(opt.get("requires_flag", ""))
		if req_flag != "" and not bool(_flags.get(req_flag, false)):
			continue
		var req_flag_2 := String(opt.get("requires_flag_2", ""))
		if req_flag_2 != "" and not bool(_flags.get(req_flag_2, false)):
			continue
		var req_not_flag := String(opt.get("requires_not_flag", ""))
		if req_not_flag != "" and bool(_flags.get(req_not_flag, false)):
			continue
		disp_idx += 1

		var skill := String(opt.get("skill", ""))
		var thresh := int(opt.get("threshold", 0))
		# Corpse poison / lockpick clues lower Boss Cao & high-bar interrogation checks (e.g. Boss Cao jibian 5 -> 4), while preserving Huasanye's exact 【机变 5】 recruit gate!
		if skill == "jibian" and (
			(thresh >= 6 and (bool(_flags.get("clue_poison_found", false)) or bool(_flags.get("has_lockpick", false))))
			or (thresh == 5 and _cur_portrait_id == "boss_cao" and bool(_flags.get("clue_poison_found", false)))
		):
			thresh = maxi(1, thresh - 1)

		var passed := true
		var badge := ""
		var cost_silver := int(opt.get("cost_silver", 0))
		if cost_silver > 0:
			var cur_silver := int(_items_db.silver) if _items_db != null else 0
			if cur_silver >= cost_silver:
				badge = "[碎银 %d 两 · 现存 %d 两 ✓] " % [cost_silver, cur_silver]
			else:
				passed = false
				badge = "[需碎银 %d 两 · 现存 %d 两 ✗] " % [cost_silver, cur_silver]
		if skill != "" and thresh > 0:
			var best := _best_party_for_skill(skill)
			var sk_cn := String(SKILL_NAMES.get(skill, skill))
			var sk_ok := int(best["val"]) >= thresh
			passed = passed and sk_ok
			if sk_ok:
				var sub_tag := "代检" if String(best["id"]) != "shenjuan" else "检定"
				badge += "[%s %d · %s%s(%d) ✓] " % [sk_cn, thresh, String(best["name"]), sub_tag, int(best["val"])]
			else:
				badge += "[%s %d · 全队最高 %d ✗] " % [sk_cn, thresh, int(best["val"])]

		var btn := Button.new()
		btn.text = "%d. %s%s" % [disp_idx, badge, String(opt.get("text", ""))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 44)
		btn.disabled = not passed
		var act_s := String(opt.get("action", ""))
		var is_combat := _is_combat_action_name(act_s)
		var variant := "crimson" if is_combat else ("jade" if (skill != "" and passed) else "ink")
		CRPGWuxiaTheme.style_button(btn, variant, _font_body, 16)
		for st_k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb_u := btn.get_theme_stylebox(st_k)
			if sb_u is StyleBoxFlat:
				var sb_dup := (sb_u as StyleBoxFlat).duplicate() as StyleBoxFlat
				sb_dup.content_margin_left = 14
				sb_dup.content_margin_right = 14
				sb_dup.content_margin_top = 10
				sb_dup.content_margin_bottom = 10
				btn.add_theme_stylebox_override(st_k, sb_dup)
		btn.pressed.connect(func() -> void: _choose_option(opt))
		_options_box.add_child(btn)
		_current_options.append({"opt": opt, "passed": passed})


func _choose_option(opt: Dictionary) -> void:
	var flag := String(opt.get("flag", ""))
	var action := String(opt.get("action", ""))
	if flag != "":
		_flags[flag] = true

	_speaker_lbl.text = String(opt.get("result_speaker", _speaker_lbl.text))
	_body_lbl.text = String(opt.get("result_text", ""))
	var rpid := String(opt.get("result_portrait", ""))
	if rpid != "":
		_set_portrait(rpid, _speaker_lbl.text)

	for c in _options_box.get_children():
		c.queue_free()
	_current_options.clear()
	_waiting_continue = true

	var fired: Array[bool] = [false]
	var finish_fn := func() -> void:
		if fired[0]:
			return
		fired[0] = true
		_waiting_continue = false
		_continue_callback = Callable()
		close_dialogue()
		if action != "" or flag != "":
			dialogue_action.emit(action, flag)
	_continue_callback = finish_fn

	var is_comb_act := _is_combat_action_name(action)
	var cont := Button.new()
	cont.text = "拔剑迎战" if is_comb_act else "继续 [E / 点击]"
	cont.custom_minimum_size = Vector2(0, 44)
	CRPGWuxiaTheme.style_button(cont, "crimson" if is_comb_act else "gold", _font_body, 17)
	cont.pressed.connect(finish_fn)
	_options_box.add_child(cont)
	_refresh_assist_strip()
	_fit_scroll_height()
	call_deferred("_fit_scroll_height")


func close_dialogue() -> void:
	if _waiting_continue and _continue_callback.is_valid():
		_finish_pending_continue()
		return
	_active = false
	_waiting_continue = false
	_continue_callback = Callable()
	visible = _cg_active
	dialogue_closed.emit()


func force_reset_for_load() -> void:
	# Cleanly abort any open dialogue or CG overlay during save/load WITHOUT firing stale pending dialogue actions!
	_active = false
	_cg_active = false
	_waiting_continue = false
	_continue_callback = Callable()
	if _cg_overlay != null:
		_cg_overlay.visible = false
	visible = false
