extends Control
class_name WuxiaCrpgMenusUI

## 《青溪寒刃》武侠 CRPG 深度交互 UI 覆层 — 方案 B2「玄铁冰裂玉匣」实体器物风
## - 无弹窗时全程 mouse_filter = MOUSE_FILTER_IGNORE，绝不阻挡场景左/右/中键与滚轮
## - 包含 7 大完整 CRPG 交互面板：
##   1. DOS2 式右键多动作菜单 (open_context_menu)
##   2. 队伍行囊与四栏位装备界面 (open_inventory / toggle_inventory)
##   3. 妙手探囊实时窃取界面 (open_pickpocket)
##   4. 人物属性与内察持有物查探面板 (open_inspect)
##   5. 商铺买卖双栏交易面板 (open_trade)
##   6. 箱匣撬锁与摸尸搜刮面板 (open_loot_container)
##   7. 行窃败露四向 CRPG 处置弹窗 (open_caught_modal) + 线索典籍研读弹窗 (open_book_reader)

signal context_action_chosen(action_id: String, target_data: Dictionary)
signal inventory_use_in_battle(unit, item_id: String)
signal steal_caught_resolved(resolution: String, victim, stolen_item: Dictionary)
signal ui_state_changed(any_modal_open: bool)
signal log_message(msg: String)
signal out_of_battle_stealth_granted(unit)
signal quest_track_requested(quest_id: String)
signal party_roster_action(action_id: String, unit_id: String, swap_out_id: String)
signal save_load_action(action_id: String, slot_id: String)
signal audio_setting_changed(setting_key: String, value: Variant)

const FONT_BRUSH_PATH: String = "res://assets/fonts/MaShanZheng-Regular.ttf"
const FONT_BODY_PATH: String = "res://assets/fonts/LXGWWenKaiGB-Medium.ttf"
const FONT_NUM_PATH: String = "res://assets/fonts/Bitter-Bold.ttf"

const COL_BG_MAIN: Color = Color(0.043, 0.075, 0.094, 0.96)
const COL_BG_INNER: Color = Color(0.027, 0.055, 0.071, 0.96)
const COL_BORDER_IRON: Color = Color(0.56, 0.70, 0.71, 0.94)
const COL_BORDER_SUBTLE: Color = Color(0.30, 0.43, 0.46, 0.90)
const COL_BORDER_GOLD: Color = Color(0.88, 0.78, 0.54, 0.96)
const COL_BORDER_CRIMSON: Color = Color(0.86, 0.30, 0.26, 0.96)
const COL_BORDER_JADE: Color = Color(0.26, 0.81, 0.66, 0.94)

const COL_TXT_MAIN: Color = Color(0.93, 0.96, 0.96)
const COL_TXT_GOLD: Color = Color(0.96, 0.85, 0.56)
const COL_TXT_JADE: Color = Color(0.42, 0.92, 0.78)
const COL_TXT_MUTED: Color = Color(0.64, 0.74, 0.76)
const COL_TXT_DANGER: Color = Color(0.98, 0.38, 0.34)
const COL_TXT_WARN: Color = Color(0.98, 0.76, 0.34)

var _font_brush: Font = null
var _font_body: Font = null
var _font_num: Font = null
var _portraits: Dictionary = {}
var _item_icons: Dictionary = {}
var _ui_built: bool = false

# Root interactive holders
var _backdrop: ColorRect = null
var _context_panel: PanelContainer = null
var _modal_center: CenterContainer = null
var _modal_panel: PanelContainer = null
var _active_mode: String = "" # "", "context", "inventory", "pickpocket", "inspect", "trade", "loot", "caught", "book"

# Live session references
var _cached_party: Array = []
var _inv_party: Array = []
var _inv_hero_idx: int = 0
var _inv_items_db = null
var _inv_in_battle: bool = false
var _inv_filter: String = "all"
var _inv_selected_id: String = ""
var _inv_selected_stolen: bool = false
var _inv_status_msg: String = ""

var _pp_thief = null
var _pp_target = null
var _pp_items_db = null
var _pp_stealth = null
var _pp_watchers: Array = []
var _pp_space: PhysicsDirectSpaceState3D = null
var _pp_used_alert: int = 0
var _pp_status_msg: String = ""
var _pp_status_col: Color = COL_TXT_JADE

var _trade_name: String = ""
var _trade_inv: Dictionary = {}
var _trade_items_db = null
var _trade_selected_id: String = ""
var _trade_status_msg: String = ""
var _trade_status_col: Color = COL_TXT_JADE

var _loot_container: Dictionary = {}
var _loot_items_db = null
var _loot_party: Array = []
var _loot_active_idx: int = 0
var _loot_stealth = null
var _loot_status_msg: String = ""
var _loot_status_col: Color = COL_TXT_JADE

var _book_return_inv: bool = false
var _book_return_mode: String = ""

var _ql_ref = null
var _ql_items_db = null
var _ql_flags: Dictionary = {}
var _ql_filter: String = "all"
var _ql_selected_id: String = "mq_qingxi_corpse"
var _ql_active_tab: String = "quests" # "quests" | "factions"
var _ql_factions: Array = []
var _ql_faction_history: Array = []

var _pr_active_party: Array = []
var _pr_reserve_party: Array = []
var _pr_items_db = null
var _pr_moves_db: Dictionary = {}
var _pr_flags: Dictionary = {}
var _pr_in_battle: bool = false
var _pr_leader_idx: int = 0
var _pr_status_msg: String = ""
var _pr_status_col: Color = COL_TXT_JADE

var _sl_slots: Array[Dictionary] = []
var _sl_in_battle: bool = false
var _sl_blocked_hdr: String = ""
var _sl_audio_state: Dictionary = {}
var _sl_status_msg: String = ""
var _sl_status_col: Color = COL_TXT_JADE


func _ready() -> void:
	_ensure_built()


func setup(font_brush: Font = null, font_body: Font = null, font_num: Font = null, party_ref: Array = []) -> void:
	if font_brush != null:
		_font_brush = font_brush
	if font_body != null:
		_font_body = font_body
	if font_num != null:
		_font_num = font_num
	if not party_ref.is_empty():
		_cached_party = party_ref
	_ensure_built()


func set_party_ref(party: Array) -> void:
	_cached_party = party


func _ensure_built() -> void:
	if _font_brush == null and ResourceLoader.exists(FONT_BRUSH_PATH):
		_font_brush = load(FONT_BRUSH_PATH) as Font
	if _font_body == null and ResourceLoader.exists(FONT_BODY_PATH):
		_font_body = load(FONT_BODY_PATH) as Font
	if _font_num == null and ResourceLoader.exists(FONT_NUM_PATH):
		_font_num = load(FONT_NUM_PATH) as Font

	if _ui_built:
		return
	_ui_built = true

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true

	# Click-catcher backdrop (only visible & MOUSE_FILTER_STOP while a popup/modal is open!)
	_backdrop = ColorRect.new()
	_backdrop.name = "CRPGModalBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.012, 0.024, 0.032, 0.56)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	# Centered modal host
	_modal_center = CenterContainer.new()
	_modal_center.name = "CRPGModalCenter"
	_modal_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_center.visible = false
	add_child(_modal_center)

	# Context menu host (positioned manually & clamped to viewport)
	_context_panel = PanelContainer.new()
	_context_panel.name = "CRPGContextMenu"
	_context_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_context_panel.visible = false
	_context_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(COL_BG_MAIN, COL_BORDER_GOLD, 2, 5, 10, 8))
	add_child(_context_panel)


func _input(event: InputEvent) -> void:
	if _active_mode.is_empty():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			if _active_mode == "caught":
				# Caught stealing requires choosing a resolution!
				get_viewport().set_input_as_handled()
				return
			if _active_mode == "book":
				_close_book_reader()
			else:
				close_all_modals()
			get_viewport().set_input_as_handled()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			if _active_mode == "context":
				close_all_modals()
			elif _active_mode == "book":
				_close_book_reader()
			elif _active_mode != "caught":
				close_all_modals()
			accept_event()


func is_any_modal_open() -> bool:
	return not _active_mode.is_empty()


func close_all_modals() -> void:
	_ensure_built()
	var was_open: bool = not _active_mode.is_empty()
	_active_mode = ""
	_backdrop.visible = false
	_context_panel.visible = false
	_modal_center.visible = false
	_clear_children(_context_panel)
	_clear_children(_modal_center)
	_modal_panel = null
	if was_open:
		ui_state_changed.emit(false)


func _set_modal_active(mode: String, dim_alpha: float = 0.56) -> void:
	_ensure_built()
	var was_open: bool = not _active_mode.is_empty()
	_active_mode = mode
	_backdrop.color = Color(0.012, 0.024, 0.032, dim_alpha)
	_backdrop.visible = true
	if mode == "context":
		_modal_center.visible = false
		_clear_children(_modal_center)
		_modal_panel = null
		_context_panel.visible = true
	else:
		_context_panel.visible = false
		_clear_children(_context_panel)
		_modal_center.visible = true
	if not was_open:
		ui_state_changed.emit(true)


# ======================== 1. RIGHT-CLICK CONTEXT ACTION MENU ========================
func open_context_menu(screen_pos: Vector2, title: String, subtitle: String, actions: Array[Dictionary], target_data: Dictionary = {}) -> void:
	_set_modal_active("context", 0.01)
	_clear_children(_context_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.custom_minimum_size = Vector2(228, 0)
	_context_panel.add_child(vbox)

	var title_lbl := _make_label(title, 15, COL_TXT_GOLD, _font_body)
	vbox.add_child(title_lbl)
	if not subtitle.is_empty():
		var sub_lbl := _make_label(subtitle, 11, COL_TXT_MUTED, _font_body)
		vbox.add_child(sub_lbl)

	var sep := _make_hsep(COL_BORDER_SUBTLE)
	vbox.add_child(sep)

	for act: Dictionary in actions:
		var aid: String = String(act.get("id", ""))
		var label: String = String(act.get("label", aid))
		var variant: String = String(act.get("variant", "ink"))
		var disabled: bool = bool(act.get("disabled", false))
		var hint: String = String(act.get("hint", ""))
		var payload: Dictionary = act.get("target_data", target_data) as Dictionary

		var btn := Button.new()
		btn.text = label
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = disabled
		btn.tooltip_text = hint
		btn.custom_minimum_size = Vector2(216, 30)
		CRPGWuxiaTheme.style_button(btn, variant, _font_body, 13)
		btn.pressed.connect(func() -> void:
			close_all_modals()
			context_action_chosen.emit(aid, payload)
		)
		vbox.add_child(btn)

	# Offset gently down-right away from clicked unit's face & flip cleanly away from viewport borders
	var est_h: float = 68.0 + float(actions.size()) * 36.0
	var est_w: float = 256.0
	var vp_sz: Vector2 = _get_safe_viewport_size()
	var px: float = screen_pos.x + 26.0
	if px + est_w + 14.0 > vp_sz.x:
		px = screen_pos.x - est_w - 22.0
	px = clampf(px, 14.0, maxf(14.0, vp_sz.x - est_w - 14.0))
	var py: float = screen_pos.y + 18.0
	if py + est_h + 14.0 > vp_sz.y:
		py = screen_pos.y - est_h - 14.0
	py = clampf(py, 14.0, maxf(14.0, vp_sz.y - est_h - 14.0))
	_context_panel.position = Vector2(px, py)


# ======================== 2. INVENTORY & EQUIPMENT MODAL [I] ========================
func toggle_inventory(party: Array, active_idx: int, items_db, in_battle: bool = false) -> void:
	if _active_mode == "inventory":
		close_all_modals()
	else:
		open_inventory(party, active_idx, items_db, in_battle)


func open_inventory(party: Array, active_idx: int, items_db, in_battle: bool = false) -> void:
	if not party.is_empty():
		_cached_party = party
	_inv_party = party
	_inv_hero_idx = clampi(active_idx, 0, maxi(0, party.size() - 1))
	_inv_items_db = items_db
	_inv_in_battle = in_battle
	_inv_status_msg = ""
	_rebuild_inventory_modal()


func _rebuild_inventory_modal() -> void:
	_set_modal_active("inventory", 0.60)
	var panel := _create_modal_shell(Vector2(880, 580), COL_BORDER_IRON)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	# Header bar
	var hdr := _make_modal_header(
		"行囊器匣 · 装备整备" + ("（战中）" if _inv_in_battle else ""),
		"现银：%d 两" % (int(_inv_items_db.silver) if _inv_items_db != null else 0),
		func() -> void: close_all_modals()
	)
	root_v.add_child(hdr)
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	# Two-column body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(body)

	# ---- LEFT COLUMN: HERO SELECTOR + PORTRAIT + 4 EQUIP SLOTS + LIVE STATS ----
	var left_box := VBoxContainer.new()
	left_box.custom_minimum_size = Vector2(335, 0)
	left_box.add_theme_constant_override("separation", 7)
	body.add_child(left_box)

	# Hero selector tabs
	var hero_tabs := HBoxContainer.new()
	hero_tabs.add_theme_constant_override("separation", 6)
	left_box.add_child(hero_tabs)
	for i in range(_inv_party.size()):
		var hu = _inv_party[i]
		if hu == null:
			continue
		var hbtn := Button.new()
		hbtn.text = String(hu.display_name)
		hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(hbtn, "gold" if i == _inv_hero_idx else "ink", _font_body, 13)
		var cap_i: int = i
		hbtn.pressed.connect(func() -> void:
			_inv_hero_idx = cap_i
			_inv_status_msg = ""
			_rebuild_inventory_modal()
		)
		hero_tabs.add_child(hbtn)

	var hero = _inv_party[_inv_hero_idx] if (_inv_hero_idx >= 0 and _inv_hero_idx < _inv_party.size()) else null
	if hero != null and _inv_items_db != null:
		_inv_items_db.ensure_unit_base_cached(hero)

		# Portrait + Vitals card
		var bio_panel := PanelContainer.new()
		bio_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
		left_box.add_child(bio_panel)
		var bio_h := HBoxContainer.new()
		bio_h.add_theme_constant_override("separation", 10)
		bio_panel.add_child(bio_h)

		bio_h.add_child(_make_portrait_box(String(hero.unit_id), String(hero.display_name), Vector2(68, 78)))

		var vit_v := VBoxContainer.new()
		vit_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vit_v.add_theme_constant_override("separation", 3)
		bio_h.add_child(vit_v)
		vit_v.add_child(_make_label("%s · %s" % [String(hero.display_name), String(hero.title)], 13, COL_TXT_GOLD, _font_body))
		vit_v.add_child(_make_label("气血 %d / %d   架势 %d / %d" % [int(hero.hp), int(hero.max_hp), int(hero.poise), int(hero.max_poise)], 12, COL_TXT_MAIN, _font_body))
		vit_v.add_child(_make_label("真气 %d / %d   基础攻 %d   移速 %.2fm" % [int(hero.qi), int(hero.max_qi), int(hero.base_dmg), float(hero.move_per_ap)], 11, COL_TXT_JADE, _font_body))

		# 4 Equipment Slots with 36x36 Antique Wuxia Item Icons
		left_box.add_child(_make_label("随身披挂（四栏位）", 13, COL_TXT_GOLD, _font_body))
		var eq: Dictionary = _inv_items_db.get_unit_equipped(hero)
		for slot: String in WuxiaCrpgItems.EQUIP_SLOTS:
			var iid: String = String(eq.get(slot, ""))
			var idef: Dictionary = _inv_items_db.get_item_def(iid) if not iid.is_empty() else {}
			var rcol: Color = (WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color) if not iid.is_empty() else COL_BORDER_SUBTLE
			var slot_row := PanelContainer.new()
			slot_row.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_GOLD if not iid.is_empty() else COL_BORDER_SUBTLE, false))
			left_box.add_child(slot_row)

			var sh := HBoxContainer.new()
			sh.add_theme_constant_override("separation", 8)
			sh.alignment = BoxContainer.ALIGNMENT_CENTER
			slot_row.add_child(sh)

			if iid.is_empty():
				sh.add_child(_make_item_icon_box({"category": slot, "slot": slot}, 36, COL_BORDER_SUBTLE, _inv_items_db, 0.28))
				var ev := VBoxContainer.new()
				ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ev.add_theme_constant_override("separation", 1)
				sh.add_child(ev)
				ev.add_child(_make_label("[%s]" % String(WuxiaCrpgItems.SLOT_NAMES.get(slot, slot)), 12, Color(0.62, 0.72, 0.75), _font_body))
				ev.add_child(_make_label("尚未佩戴", 12, Color(0.46, 0.56, 0.59), _font_body))
			else:
				sh.add_child(_make_item_icon_box(idef, 36, _get_item_border_color(idef), _inv_items_db))
				var iv := VBoxContainer.new()
				iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				iv.add_theme_constant_override("separation", 2)
				sh.add_child(iv)
				iv.add_child(_make_label("%s  · %s" % [String(idef.get("name", iid)), String(WuxiaCrpgItems.SLOT_NAMES.get(slot, slot))], 13, rcol, _font_body))
				var sum_eq: String = _inv_items_db.format_item_stats_summary(iid)
				if not sum_eq.is_empty():
					iv.add_child(_make_label(sum_eq, 12, Color(0.76, 0.90, 0.86), _font_body))

				var ubtn := Button.new()
				ubtn.text = "卸下"
				ubtn.custom_minimum_size = Vector2(54, 28)
				CRPGWuxiaTheme.style_button(ubtn, "ink", _font_body, 12)
				var cap_slot: String = slot
				ubtn.pressed.connect(func() -> void:
					var res: Dictionary = _inv_items_db.unequip_slot(hero, cap_slot)
					_inv_status_msg = String(res.get("msg", ""))
					if bool(res.get("ok", false)):
						log_message.emit(_inv_status_msg)
					_rebuild_inventory_modal()
				)
				sh.add_child(ubtn)

		# Concise 5-Skill Jianghu Mastery Strip (removed duplicated HP/Poise/Atk/Move already shown next to portrait!)
		left_box.add_child(_make_label("江湖五艺", 12, COL_TXT_GOLD, _font_body))
		var stat_panel := PanelContainer.new()
		stat_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
		left_box.add_child(stat_panel)
		var sk_row := HBoxContainer.new()
		sk_row.add_theme_constant_override("separation", 6)
		stat_panel.add_child(sk_row)

		var skills_d: Dictionary = hero.skills_crpg if hero.skills_crpg is Dictionary else {}
		var skill_pairs: Array[Array] = [
			["巧手", int(skills_d.get("qiaoshou", 4))],
			["鉴识", int(skills_d.get("jianshi", 4))],
			["内察", int(skills_d.get("neicha", 4))],
			["机变", int(skills_d.get("jibian", 4))],
			["威势", int(skills_d.get("weishi", 4))],
		]
		for sp: Array in skill_pairs:
			var cell := VBoxContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 1)
			var nm := _make_label(String(sp[0]), 11, Color(0.74, 0.84, 0.86), _font_body)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var val_l := _make_label("%d" % int(sp[1]), 15, COL_TXT_GOLD, _font_num if _font_num != null else _font_body)
			val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(nm)
			cell.add_child(val_l)
			sk_row.add_child(cell)

	# ---- RIGHT COLUMN: CATEGORY FILTER + BAG LIST + ITEM DETAIL & ACTIONS ----
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_theme_constant_override("separation", 7)
	body.add_child(right_box)

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 5)
	right_box.add_child(filter_bar)
	var filters: Array[Array] = [
		["all", "全部"],
		["equip", "装备"],
		["use", "丹药暗器"],
		["clue", "线索钥匙"],
		["misc", "杂物"],
	]
	for fl: Array in filters:
		var fk: String = String(fl[0])
		var fbtn := Button.new()
		fbtn.text = String(fl[1])
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(fbtn, "jade" if _inv_filter == fk else "ink", _font_body, 12)
		fbtn.pressed.connect(func() -> void:
			_inv_filter = fk
			_rebuild_inventory_modal()
		)
		filter_bar.add_child(fbtn)

	# Bag ScrollContainer
	var scroll_panel := PanelContainer.new()
	scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	right_box.add_child(scroll_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_panel.add_child(sc)

	var bag_list := VBoxContainer.new()
	bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_list.add_theme_constant_override("separation", 4)
	sc.add_child(bag_list)

	var visible_entries: Array[Dictionary] = []
	if _inv_items_db != null:
		for raw_e in _inv_items_db.party_bag:
			var e: Dictionary = raw_e as Dictionary
			var iid: String = String(e.get("id", ""))
			var idef: Dictionary = _inv_items_db.get_item_def(iid)
			if idef.is_empty():
				continue
			if not _matches_inv_filter(String(idef.get("category", "")), _inv_filter):
				continue
			visible_entries.append(e)

	if visible_entries.is_empty():
		bag_list.add_child(_make_label("此分类下暂无物品。", 13, COL_TXT_MUTED, _font_body))
		_inv_selected_id = ""
	else:
		# Ensure valid selection
		var still_valid: bool = false
		for ve: Dictionary in visible_entries:
			if String(ve.get("id", "")) == _inv_selected_id and bool(ve.get("stolen", false)) == _inv_selected_stolen:
				still_valid = true
				break
		if not still_valid:
			_inv_selected_id = String(visible_entries[0].get("id", ""))
			_inv_selected_stolen = bool(visible_entries[0].get("stolen", false))

		for ve: Dictionary in visible_entries:
			var iid: String = String(ve.get("id", ""))
			var qty: int = int(ve.get("qty", 1))
			var stolen: bool = bool(ve.get("stolen", false))
			var idef: Dictionary = _inv_items_db.get_item_def(iid)
			var is_sel: bool = (iid == _inv_selected_id and stolen == _inv_selected_stolen)
			var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
			var cat_cn: String = String(WuxiaCrpgItems.CATEGORY_NAMES.get(String(idef.get("category", "")), "杂物"))
			var val: int = int(idef.get("value", 0))

			var row_p := PanelContainer.new()
			row_p.custom_minimum_size = Vector2(0, 40)
			row_p.mouse_filter = Control.MOUSE_FILTER_STOP
			row_p.add_theme_stylebox_override(
				"panel",
				CRPGWuxiaTheme.make_panel(
					Color(0.088, 0.145, 0.168, 0.98) if is_sel else Color(0.036, 0.064, 0.082, 0.94),
					COL_BORDER_GOLD if is_sel else COL_BORDER_SUBTLE,
					2 if is_sel else 1, 4, 6, 4
				)
			)
			var cap_iid_row: String = iid
			var cap_stolen_row: bool = stolen
			row_p.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_inv_selected_id = cap_iid_row
					_inv_selected_stolen = cap_stolen_row
					_rebuild_inventory_modal()
			)

			var rh := HBoxContainer.new()
			rh.add_theme_constant_override("separation", 8)
			rh.alignment = BoxContainer.ALIGNMENT_CENTER
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_p.add_child(rh)

			rh.add_child(_make_item_icon_box(idef, 32, _get_item_border_color(idef), _inv_items_db))

			var name_lbl := _make_label("[%s] %s  x%d" % [cat_cn, String(idef.get("name", iid)), qty], 13, rcol, _font_body)
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(name_lbl)

			if stolen:
				var st_lbl := _make_label("[赃物]", 12, COL_TXT_DANGER, _font_body)
				st_lbl.custom_minimum_size = Vector2(46, 0)
				st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rh.add_child(st_lbl)

			var price_lbl := _make_label("%d两" % val if val > 0 else "秘物", 12, COL_TXT_GOLD if val > 0 else COL_TXT_JADE, _font_body)
			price_lbl.custom_minimum_size = Vector2(54, 0)
			price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(price_lbl)

			bag_list.add_child(row_p)

	# Item Detail & Prominent Action Footer
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(0, 158)
	detail_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_GOLD, false))
	right_box.add_child(detail_panel)

	var det_v := VBoxContainer.new()
	det_v.add_theme_constant_override("separation", 6)
	detail_panel.add_child(det_v)

	if not _inv_selected_id.is_empty() and _inv_items_db != null:
		var sd: Dictionary = _inv_items_db.get_item_def(_inv_selected_id)
		var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(sd.get("rarity", "common")), COL_TXT_MAIN) as Color
		var rname: String = String(WuxiaCrpgItems.RARITY_NAMES.get(String(sd.get("rarity", "common")), "凡品"))

		var det_top := HBoxContainer.new()
		det_top.add_theme_constant_override("separation", 10)
		det_v.add_child(det_top)
		det_top.add_child(_make_item_icon_box(sd, 40, _get_item_border_color(sd), _inv_items_db))

		var det_meta := VBoxContainer.new()
		det_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		det_meta.add_theme_constant_override("separation", 2)
		det_top.add_child(det_meta)
		det_meta.add_child(_make_label("%s  [%s]%s" % [String(sd.get("name", _inv_selected_id)), rname, " · 赃物" if _inv_selected_stolen else ""], 15, rcol, _font_body))
		var sum_txt: String = _inv_items_db.format_item_stats_summary(_inv_selected_id)
		if not sum_txt.is_empty():
			det_meta.add_child(_make_label(sum_txt, 13, Color(0.52, 0.96, 0.84), _font_body))

		var desc_lbl := _make_label(String(sd.get("desc", "")), 13, Color(0.86, 0.92, 0.93), _font_body)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det_v.add_child(desc_lbl)

		var act_h := HBoxContainer.new()
		act_h.add_theme_constant_override("separation", 10)
		act_h.alignment = BoxContainer.ALIGNMENT_END
		det_v.add_child(act_h)

		var cat: String = String(sd.get("category", ""))
		if _inv_items_db.is_equippable(_inv_selected_id) and hero != null:
			var eq_btn := Button.new()
			eq_btn.text = "装备给 %s" % String(hero.display_name)
			eq_btn.custom_minimum_size = Vector2(168, 36)
			CRPGWuxiaTheme.style_button(eq_btn, "gold", _font_body, 14)
			eq_btn.pressed.connect(func() -> void:
				var r: Dictionary = _inv_items_db.equip_item(hero, _inv_selected_id)
				_inv_status_msg = String(r.get("msg", ""))
				if bool(r.get("ok", false)):
					log_message.emit(_inv_status_msg)
				_rebuild_inventory_modal()
			)
			act_h.add_child(eq_btn)

		if (cat == "consumable" or cat == "throwable") and hero != null:
			var use_btn := Button.new()
			if _inv_in_battle:
				use_btn.text = "战中投掷 / 施用" if cat == "throwable" else "战中服用"
				use_btn.custom_minimum_size = Vector2(168, 36)
				CRPGWuxiaTheme.style_button(use_btn, "jade", _font_body, 14)
				var cap_iid: String = _inv_selected_id
				use_btn.pressed.connect(func() -> void:
					close_all_modals()
					inventory_use_in_battle.emit(hero, cap_iid)
				)
				act_h.add_child(use_btn)
			elif cat == "consumable" or bool((sd.get("combat_effect", {}) as Dictionary).get("stealth_grant", false)):
				use_btn.text = "给 %s 使用" % String(hero.display_name)
				use_btn.custom_minimum_size = Vector2(168, 36)
				CRPGWuxiaTheme.style_button(use_btn, "jade", _font_body, 14)
				use_btn.pressed.connect(func() -> void:
					var r: Dictionary = _inv_items_db.use_consumable_out_of_battle(hero, _inv_selected_id)
					_inv_status_msg = String(r.get("msg", ""))
					if bool(r.get("ok", false)):
						log_message.emit(_inv_status_msg)
						if bool(r.get("stealth_grant", false)):
							close_all_modals()
							out_of_battle_stealth_granted.emit(hero)
							return
					_rebuild_inventory_modal()
				)
				act_h.add_child(use_btn)
			else:
				var tip_lbl := _make_label("此暗器需于回合战斗中投掷", 12, Color(0.76, 0.84, 0.86), _font_body)
				act_h.add_child(tip_lbl)

		if _inv_items_db.is_readable(_inv_selected_id):
			var read_btn := Button.new()
			read_btn.text = "研读内容"
			read_btn.custom_minimum_size = Vector2(138, 36)
			CRPGWuxiaTheme.style_button(read_btn, "gold", _font_body, 14)
			var cap_t: String = String(sd.get("name", ""))
			var cap_b: String = String(sd.get("book_text", ""))
			read_btn.pressed.connect(func() -> void:
				open_book_reader(cap_t, cap_b, true)
			)
			act_h.add_child(read_btn)
	else:
		det_v.add_child(_make_label("点击行囊中的器物查看详情与操作。", 13, COL_TXT_MUTED, _font_body))

	if not _inv_status_msg.is_empty():
		root_v.add_child(_make_label(_inv_status_msg, 12, COL_TXT_JADE, _font_body))


func _matches_inv_filter(cat: String, flt: String) -> bool:
	match flt:
		"equip":
			return cat in WuxiaCrpgItems.EQUIP_SLOTS
		"use":
			return cat == "consumable" or cat == "throwable"
		"clue":
			return cat == "clue" or cat == "tool"
		"misc":
			return cat == "misc"
		_:
			return true


# ======================== 3. PICKPOCKET MODAL (妙手探囊) ========================
func open_pickpocket(thief, target_unit, items_db, stealth_sys, watchers: Array = [], space: PhysicsDirectSpaceState3D = null, party: Array = []) -> void:
	if not party.is_empty():
		_cached_party = party
	_pp_thief = thief
	_pp_target = target_unit
	_pp_items_db = items_db
	_pp_stealth = stealth_sys
	_pp_watchers = watchers
	_pp_space = space
	# BUG-3 Fix: Persist per-target pickpocket alertness across close/reopen instead of resetting to 0!
	_pp_used_alert = _pp_stealth.get_pickpocket_used_alert(_pp_target) if (_pp_stealth != null and _pp_stealth.has_method("get_pickpocket_used_alert")) else 0
	if _pp_used_alert > 0:
		_pp_status_msg = "此人已有戒心（累计警觉 %d），切莫贪心！" % _pp_used_alert
		_pp_status_col = COL_TXT_WARN
	else:
		_pp_status_msg = "留意警觉上限，勿贪心过量！"
		_pp_status_col = Color(0.78, 0.86, 0.88)
	_rebuild_pickpocket_modal()


func _rebuild_pickpocket_modal() -> void:
	if _pp_thief == null or _pp_target == null or _pp_items_db == null or _pp_stealth == null:
		close_all_modals()
		return
	# Deepen backdrop dim to 0.64 to suppress noisy world speech bubbles behind the modal
	_set_modal_active("pickpocket", 0.64)

	var cap: int = _pp_stealth.get_thief_capacity(_pp_thief)
	var inv: Dictionary = _pp_items_db.get_or_init_unit_inventory(_pp_target)
	var silver_amt: int = int(inv.get("silver", 0))
	var silver_alert: int = int(inv.get("silver_alert", 2))
	var held_list: Array = inv.get("items", []) as Array

	var visible_rows: int = 1 if silver_amt > 0 else 0
	for raw_h in held_list:
		var h_chk: Dictionary = raw_h as Dictionary
		if not bool(h_chk.get("loot_only", false)) and int(h_chk.get("qty", 0)) > 0:
			visible_rows += 1
	# Adaptive tight height so 3-4 items NEVER leave dead black void at bottom!
	var list_target_h: float = clampf(float(maxi(1, visible_rows)) * 46.0 + 10.0, 82.0, 290.0)
	var modal_h: float = clampf(164.0 + list_target_h, 250.0, 456.0)

	var panel := _create_modal_shell(Vector2(600, modal_h), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	# Compact top-right "× [ESC]" header with high-contrast thief readout
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var t_lbl := _make_label("妙手探囊 · %s" % String(_pp_target.display_name), 20, COL_TXT_GOLD, _font_brush if _font_brush != null else _font_body)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t_lbl)
	hdr.add_child(_make_label("行窃者：%s（巧手上限 %d）" % [String(_pp_thief.display_name), cap], 13, Color(0.96, 0.90, 0.72), _font_body))
	var xbtn := Button.new()
	xbtn.text = "× [ESC]"
	xbtn.custom_minimum_size = Vector2(74, 28)
	CRPGWuxiaTheme.style_button(xbtn, "ink", _font_body, 12)
	xbtn.pressed.connect(func() -> void: close_all_modals())
	hdr.add_child(xbtn)
	root_v.add_child(hdr)
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	# Target portrait + Bold Alertness Progress Bar
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	root_v.add_child(top_h)
	top_h.add_child(_make_portrait_box(String(_pp_target.unit_id), String(_pp_target.display_name), Vector2(64, 72)))

	var bar_v := VBoxContainer.new()
	bar_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_v.add_theme_constant_override("separation", 5)
	top_h.add_child(bar_v)

	var ratio: float = float(_pp_used_alert) / maxf(1.0, float(cap))
	var bar_lbl_col: Color = COL_TXT_JADE if ratio < 0.65 else (COL_TXT_WARN if ratio < 0.90 else COL_TXT_DANGER)
	bar_v.add_child(_make_label("已探警觉：%d / %d（超过上限将当场惊动失主！）" % [_pp_used_alert, cap], 13, bar_lbl_col, _font_body))

	var pbar := ProgressBar.new()
	pbar.min_value = 0.0
	pbar.max_value = float(maxi(1, cap))
	pbar.value = float(mini(_pp_used_alert, cap))
	pbar.show_percentage = false
	pbar.custom_minimum_size = Vector2(0, 16)
	CRPGWuxiaTheme.style_qi_bar(pbar, _font_body)
	var bg_st := StyleBoxFlat.new()
	bg_st.bg_color = Color(0.036, 0.064, 0.082, 0.98)
	bg_st.border_color = Color(0.54, 0.70, 0.74, 0.94)
	bg_st.set_border_width_all(1)
	bg_st.set_corner_radius_all(3)
	pbar.add_theme_stylebox_override("background", bg_st)
	var fill_st := StyleBoxFlat.new()
	fill_st.bg_color = Color(0.24, 0.78, 0.62) if ratio < 0.65 else (Color(0.92, 0.66, 0.20) if ratio < 0.90 else Color(0.88, 0.24, 0.20))
	fill_st.set_corner_radius_all(2)
	pbar.add_theme_stylebox_override("fill", fill_st)
	bar_v.add_child(pbar)
	bar_v.add_child(_make_label(_pp_status_msg, 12, _pp_status_col, _font_body))

	# Target pocket list (sized cleanly to content)
	var scroll_panel := PanelContainer.new()
	scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	root_v.add_child(scroll_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_panel.add_child(sc)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 6)
	sc.add_child(list_v)

	var any_entry: bool = false
	if silver_amt > 0:
		any_entry = true
		list_v.add_child(_make_pickpocket_row(
			{"id": "_silver", "is_silver": true, "rarity": "rare"},
			"随身碎银钱袋（%d 两）" % silver_amt,
			COL_TXT_GOLD,
			silver_alert,
			_pp_used_alert + silver_alert,
			cap,
			func() -> void:
				_execute_pickpocket_entry({"is_silver": true, "amount": silver_amt, "alert": silver_alert, "name": "%d两碎银" % silver_amt})
		))

	for raw_h in held_list:
		var h: Dictionary = raw_h as Dictionary
		if bool(h.get("loot_only", false)) or int(h.get("qty", 0)) <= 0:
			continue
		any_entry = true
		var iid: String = String(h.get("id", ""))
		var qty: int = int(h.get("qty", 1))
		var alert_cost: int = int(h.get("alert", _pp_items_db.get_item_alert(iid)))
		var idef: Dictionary = _pp_items_db.get_item_def(iid)
		var raw_rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
		var rcol: Color = raw_rcol.lightened(0.32)
		var iname: String = String(idef.get("name", iid))
		var entry_copy: Dictionary = {"id": iid, "qty": 1, "alert": alert_cost, "name": iname}
		list_v.add_child(_make_pickpocket_row(
			idef,
			"%s  x%d" % [iname, qty],
			rcol,
			alert_cost,
			_pp_used_alert + alert_cost,
			cap,
			func() -> void:
				_execute_pickpocket_entry(entry_copy)
		))

	if not any_entry:
		list_v.add_child(_make_label("此人身上已被摸得一干二净。", 13, COL_TXT_MUTED, _font_body))

	# Clean single-close bottom safety-budget readout (only top-right × [ESC] closes modal — ZERO redundant double close!)
	var rem_alert: int = maxi(0, cap - _pp_used_alert)
	var tip_txt: String = ("剩余安全额度：%d 点（单品警觉超出上限将当场捉贼 · 按 ESC 退出）" % rem_alert) if rem_alert > 0 else "警觉已满！再下手必惊动失主，请按右上角或 ESC 立即收手！"
	var foot_lbl := _make_label(tip_txt, 13, Color(0.76, 0.94, 0.88) if rem_alert > 2 else Color(1.0, 0.74, 0.42), _font_body)
	root_v.add_child(foot_lbl)


func _make_pickpocket_row(item_def: Dictionary, label_txt: String, col: Color, alert_cost: int, projected_alert: int, cap: int, on_steal: Callable) -> PanelContainer:
	var risky: bool = projected_alert > cap
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_MAIN, COL_BORDER_CRIMSON if risky else COL_BORDER_SUBTLE, false))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(h)

	h.add_child(_make_item_icon_box(item_def, 30, _get_item_border_color(item_def), _pp_items_db))

	var lbl := _make_label(label_txt, 13, col, _font_body)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lbl)

	var badge_txt: String = "警觉 +%d → %d/%d%s" % [alert_cost, projected_alert, cap, " (必露!)" if risky else ""]
	var badge := _make_label(badge_txt, 12, COL_TXT_DANGER if risky else COL_TXT_WARN, _font_body)
	h.add_child(badge)

	var btn := Button.new()
	btn.text = "窃取"
	btn.custom_minimum_size = Vector2(68, 28)
	CRPGWuxiaTheme.style_button(btn, "crimson" if risky else "gold", _font_body, 12)
	btn.pressed.connect(on_steal)
	h.add_child(btn)
	return row


func _execute_pickpocket_entry(entry: Dictionary) -> void:
	var res: Dictionary = _pp_stealth.attempt_steal_item(_pp_thief, _pp_target, entry, _pp_used_alert, _pp_items_db, _pp_watchers, _pp_space)
	if bool(res.get("ok", false)):
		_pp_used_alert = int(res.get("used_alert", _pp_used_alert))
		if _pp_stealth != null and _pp_stealth.has_method("set_pickpocket_used_alert"):
			_pp_stealth.set_pickpocket_used_alert(_pp_target, _pp_used_alert)
		_pp_status_msg = String(res.get("msg", "窃取成功！"))
		_pp_status_col = COL_TXT_JADE
		log_message.emit(_pp_status_msg)
		_rebuild_pickpocket_modal()
	elif bool(res.get("caught", false)):
		var next_a: int = int(res.get("used_alert", _pp_used_alert))
		_pp_used_alert = next_a
		if _pp_stealth != null and _pp_stealth.has_method("set_pickpocket_used_alert"):
			_pp_stealth.set_pickpocket_used_alert(_pp_target, _pp_used_alert)
		var reason: String = String(res.get("reason", "行窃败露！"))
		log_message.emit(reason)
		var witness = res.get("witness", _pp_target)
		var victim = witness if witness != null else _pp_target
		var party_arr: Array = _cached_party if not _cached_party.is_empty() else [_pp_thief]
		var iname: String = String(entry.get("name", _pp_items_db.get_item_name(String(entry.get("id", "")))))
		var caught_entry: Dictionary = entry.duplicate()
		caught_entry["actually_stolen"] = false
		open_caught_modal(victim, iname, party_arr, caught_entry, _pp_items_db)
	else:
		_pp_status_msg = String(res.get("reason", "未能下手。"))
		_pp_status_col = COL_TXT_WARN
		_rebuild_pickpocket_modal()


# ======================== 4. INSPECT TARGET SHEET (人物查探) ========================
func open_inspect(viewer, target_unit, items_db, is_enemy: bool = false, in_combat: bool = false) -> void:
	if target_unit == null:
		return
	_set_modal_active("inspect", 0.56)
	var panel := _create_modal_shell(Vector2(630, 520), COL_BORDER_CRIMSON if is_enemy else COL_BORDER_IRON)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	var allegiance: String = "敌对目标" if is_enemy else ("江湖人物" if bool(target_unit.is_npc) else "同行侠侣")
	root_v.add_child(_make_modal_header(
		"人物查探 · %s" % String(target_unit.display_name),
		allegiance,
		func() -> void: close_all_modals()
	))
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	# Top profile block
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 12)
	root_v.add_child(top_h)
	top_h.add_child(_make_portrait_box(String(target_unit.unit_id), String(target_unit.display_name), Vector2(84, 98)))

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 4)
	top_h.add_child(info_v)

	var sub_title: String = String(target_unit.title)
	if sub_title.is_empty():
		sub_title = "九幽头目" if bool(target_unit.is_boss) else ("敌阵武人" if is_enemy else "青溪居民")
	info_v.add_child(_make_label("%s  ·  %s" % [String(target_unit.display_name), sub_title], 15, COL_TXT_GOLD, _font_body))
	info_v.add_child(_make_label("气血：%d / %d    护体架势：%d / %d" % [int(target_unit.hp), int(target_unit.max_hp), int(target_unit.poise), int(target_unit.max_poise)], 13, COL_TXT_MAIN, _font_body))
	info_v.add_child(_make_label("每回合气力：%d AP    基础攻击：%d    射程：%.1fm" % [int(target_unit.ap_per_turn), int(target_unit.base_dmg), float(target_unit.atk_range)], 12, COL_TXT_JADE, _font_body))
	var status_tags: String = target_unit.get_status_tags() if target_unit.has_method("get_status_tags") else ""
	info_v.add_child(_make_label("当前状态：%s" % (status_tags if not status_tags.is_empty() else "安稳无恙"), 12, COL_TXT_MUTED, _font_body))

	# Viewer insight check
	var viewer_insight: int = 4
	var viewer_name: String = "察看者"
	if viewer != null:
		viewer_name = String(viewer.display_name)
		if viewer.skills_crpg is Dictionary:
			var sd: Dictionary = viewer.skills_crpg as Dictionary
			viewer_insight = maxi(int(sd.get("neicha", 4)), int(sd.get("jianshi", 4)))

	root_v.add_child(_make_label("随身持有物查探（%s 内察/鉴识：%d）" % [viewer_name, viewer_insight], 13, COL_TXT_GOLD, _font_body))

	var scroll_panel := PanelContainer.new()
	scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	root_v.add_child(scroll_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_panel.add_child(sc)

	var items_v := VBoxContainer.new()
	items_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_v.add_theme_constant_override("separation", 5)
	sc.add_child(items_v)

	var is_merchant: bool = false
	if items_db != null:
		var inv: Dictionary = items_db.get_or_init_unit_inventory(target_unit)
		is_merchant = bool(inv.get("is_merchant", false))
		var silver_amt: int = int(inv.get("silver", 0))
		if silver_amt > 0:
			items_v.add_child(_make_label("· 随身钱袋：约 %d 两碎银" % silver_amt, 12, COL_TXT_GOLD, _font_body))

		var held_list: Array = inv.get("items", []) as Array
		var hidden_count: int = 0
		for raw_h in held_list:
			var h: Dictionary = raw_h as Dictionary
			if int(h.get("qty", 0)) <= 0:
				continue
			var iid: String = String(h.get("id", ""))
			var qty: int = int(h.get("qty", 1))
			var is_hidden: bool = bool(h.get("hidden", false))
			var dc: int = int(h.get("inspect_dc", 5))
			var loot_only: bool = bool(h.get("loot_only", false))
			var idef: Dictionary = items_db.get_item_def(iid)

			if is_hidden and viewer_insight < dc:
				hidden_count += 1
				items_v.add_child(_make_label("· ？？？暗藏秘物（需【内察】或【鉴识】≥ %d 方可识破）" % dc, 12, COL_TXT_MUTED, _font_body))
			else:
				var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
				var extra_tag: String = ""
				if is_hidden:
					extra_tag = " [内察识破]"
				if loot_only:
					extra_tag += " [佩身兵甲·仅击败掉落]"
				items_v.add_child(_make_label("· %s x%d%s" % [String(idef.get("name", iid)), qty, extra_tag], 12, rcol, _font_body))

		if held_list.is_empty() and silver_amt <= 0:
			items_v.add_child(_make_label("· 身上空空如也。", 12, COL_TXT_MUTED, _font_body))
		elif hidden_count > 0:
			items_v.add_child(_make_label("提示：换由苏半夏（鉴识 8）或佩【验尸铜暖灯】可看穿暗藏秘物。", 11, COL_TXT_JADE, _font_body))

	# Quick action footer
	var act_h := HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 8)
	root_v.add_child(act_h)

	if not bool(target_unit.is_player) and not in_combat:
		var atk_btn := Button.new()
		atk_btn.text = "直接偷袭"
		atk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(atk_btn, "crimson", _font_body, 13)
		atk_btn.pressed.connect(func() -> void:
			close_all_modals()
			context_action_chosen.emit("ambush", {"unit": target_unit})
		)
		act_h.add_child(atk_btn)

		var pp_btn := Button.new()
		pp_btn.text = "妙手窃取"
		pp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(pp_btn, "gold", _font_body, 13)
		pp_btn.pressed.connect(func() -> void:
			close_all_modals()
			context_action_chosen.emit("pickpocket", {"unit": target_unit})
		)
		act_h.add_child(pp_btn)

		var talk_btn := Button.new()
		talk_btn.text = "交谈"
		talk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(talk_btn, "jade", _font_body, 13)
		talk_btn.pressed.connect(func() -> void:
			close_all_modals()
			context_action_chosen.emit("talk", {"unit": target_unit})
		)
		act_h.add_child(talk_btn)

		if is_merchant:
			var tr_btn := Button.new()
			tr_btn.text = "交易"
			tr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			CRPGWuxiaTheme.style_button(tr_btn, "gold", _font_body, 13)
			tr_btn.pressed.connect(func() -> void:
				close_all_modals()
				context_action_chosen.emit("trade", {"unit": target_unit})
			)
			act_h.add_child(tr_btn)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	CRPGWuxiaTheme.style_button(close_btn, "ink", _font_body, 13)
	close_btn.pressed.connect(func() -> void: close_all_modals())
	act_h.add_child(close_btn)


# ======================== 5. TRADE SHOP MODAL (商铺交易) ========================
func open_trade(merchant_name: String, merchant_inv: Dictionary, items_db) -> void:
	_trade_name = merchant_name
	_trade_inv = merchant_inv
	_trade_items_db = items_db
	_trade_selected_id = ""
	_trade_status_msg = "货真价实，童叟无欺；赃物仅按四五折收兑。"
	_trade_status_col = COL_TXT_MUTED
	_rebuild_trade_modal()


func _rebuild_trade_modal() -> void:
	if _trade_items_db == null:
		close_all_modals()
		return
	_set_modal_active("trade", 0.58)
	var panel := _create_modal_shell(Vector2(880, 560), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	var store_title: String = String(_trade_inv.get("merchant_title", _trade_name))
	if store_title.is_empty():
		store_title = _trade_name
	root_v.add_child(_make_modal_header(
		"商铺交易 · %s" % store_title,
		"我方现银：%d 两   |   掌柜现银：%d 两" % [int(_trade_items_db.silver), int(_trade_inv.get("silver", 0))],
		func() -> void: close_all_modals()
	))
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(cols)

	# LEFT COLUMN: MERCHANT SHELF (BUY)
	var buy_col := VBoxContainer.new()
	buy_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_col.add_theme_constant_override("separation", 6)
	cols.add_child(buy_col)
	buy_col.add_child(_make_label("商铺货架（购入）", 13, COL_TXT_GOLD, _font_body))

	var buy_scroll_wrap := PanelContainer.new()
	buy_scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_scroll_wrap.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	buy_col.add_child(buy_scroll_wrap)

	var buy_sc := ScrollContainer.new()
	buy_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_scroll_wrap.add_child(buy_sc)

	var buy_list := VBoxContainer.new()
	buy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_list.add_theme_constant_override("separation", 5)
	buy_sc.add_child(buy_list)

	var shop_arr: Array = _trade_inv.get("shop", []) as Array
	if shop_arr.is_empty():
		buy_list.add_child(_make_label("货架已售罄。", 12, COL_TXT_MUTED, _font_body))
	else:
		for raw_s in shop_arr:
			var s: Dictionary = raw_s as Dictionary
			var iid: String = String(s.get("id", ""))
			var stock: int = int(s.get("stock", 0))
			if stock <= 0:
				continue
			var price: int = _trade_items_db.get_buy_price(iid, float(s.get("price_mult", 1.0)))
			var idef: Dictionary = _trade_items_db.get_item_def(iid)
			var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
			var can_afford: bool = int(_trade_items_db.silver) >= price
			buy_list.add_child(_make_trade_row(
				idef,
				"%s (存%d)" % [String(idef.get("name", iid)), stock],
				rcol,
				"买入 %d两" % price,
				"jade" if can_afford else "ink",
				not can_afford,
				func() -> void:
					_trade_selected_id = iid
					_rebuild_trade_modal(),
				func() -> void:
					var r: Dictionary = _trade_items_db.buy_from_merchant(_trade_inv, iid, 1)
					_trade_selected_id = iid
					_trade_status_msg = String(r.get("msg", ""))
					_trade_status_col = COL_TXT_JADE if bool(r.get("ok", false)) else COL_TXT_DANGER
					if bool(r.get("ok", false)):
						log_message.emit(_trade_status_msg)
					_rebuild_trade_modal()
			))

	# RIGHT COLUMN: PARTY BAG (SELL)
	var sell_col := VBoxContainer.new()
	sell_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_col.add_theme_constant_override("separation", 6)
	cols.add_child(sell_col)
	sell_col.add_child(_make_label("队伍行囊（售出）", 13, COL_TXT_JADE, _font_body))

	var sell_scroll_wrap := PanelContainer.new()
	sell_scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_scroll_wrap.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	sell_col.add_child(sell_scroll_wrap)

	var sell_sc := ScrollContainer.new()
	sell_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_scroll_wrap.add_child(sell_sc)

	var sell_list := VBoxContainer.new()
	sell_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_list.add_theme_constant_override("separation", 5)
	sell_sc.add_child(sell_list)

	if _trade_items_db.party_bag.is_empty():
		sell_list.add_child(_make_label("行囊空空如也。", 12, COL_TXT_MUTED, _font_body))
	else:
		for raw_e in _trade_items_db.party_bag:
			var e: Dictionary = raw_e as Dictionary
			var iid: String = String(e.get("id", ""))
			var qty: int = int(e.get("qty", 0))
			var stolen: bool = bool(e.get("stolen", false))
			if qty <= 0:
				continue
			var idef: Dictionary = _trade_items_db.get_item_def(iid)
			var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
			var sell_p: int = _trade_items_db.get_sell_price(iid, stolen)
			var is_quest: bool = (String(idef.get("rarity", "")) == "quest" or sell_p <= 0)
			var shop_can_pay: bool = int(_trade_inv.get("silver", 0)) >= sell_p
			var title_txt: String = "%s x%d%s" % [String(idef.get("name", iid)), qty, " [赃]" if stolen else ""]
			var btn_txt: String = "不可售" if is_quest else ("卖出 %d两" % sell_p)
			sell_list.add_child(_make_trade_row(
				idef,
				title_txt,
				rcol,
				btn_txt,
				"gold" if (not is_quest and shop_can_pay) else "ink",
				is_quest or not shop_can_pay,
				func() -> void:
					_trade_selected_id = iid
					_rebuild_trade_modal(),
				func() -> void:
					var r: Dictionary = _trade_items_db.sell_to_merchant(_trade_inv, iid, 1, stolen)
					_trade_selected_id = iid
					_trade_status_msg = String(r.get("msg", ""))
					_trade_status_col = COL_TXT_GOLD if bool(r.get("ok", false)) else COL_TXT_DANGER
					if bool(r.get("ok", false)):
						log_message.emit(_trade_status_msg)
					_rebuild_trade_modal()
			))

	# Tooltip & status bar
	var tip_panel := PanelContainer.new()
	tip_panel.custom_minimum_size = Vector2(0, 76)
	tip_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	root_v.add_child(tip_panel)
	var tip_v := VBoxContainer.new()
	tip_v.add_theme_constant_override("separation", 3)
	tip_panel.add_child(tip_v)

	if not _trade_selected_id.is_empty():
		var sd: Dictionary = _trade_items_db.get_item_def(_trade_selected_id)
		var sum_s: String = _trade_items_db.format_item_stats_summary(_trade_selected_id)
		tip_v.add_child(_make_label("【%s】%s" % [String(sd.get("name", "")), (" — " + sum_s) if not sum_s.is_empty() else ""], 13, COL_TXT_GOLD, _font_body))
		var d_lbl := _make_label(String(sd.get("desc", "")), 12, Color(0.86, 0.92, 0.93), _font_body)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_v.add_child(d_lbl)
	tip_v.add_child(_make_label(_trade_status_msg, 12, _trade_status_col, _font_body))


func _make_trade_row(
	item_def: Dictionary,
	title_txt: String,
	col: Color,
	action_txt: String,
	variant: String,
	disabled: bool,
	on_select: Callable,
	on_action: Callable
) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_MAIN, COL_BORDER_SUBTLE, false))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(h)

	h.add_child(_make_item_icon_box(item_def, 30, _get_item_border_color(item_def), _trade_items_db))

	var sel_btn := Button.new()
	sel_btn.text = title_txt
	sel_btn.flat = true
	sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _font_body != null:
		sel_btn.add_theme_font_override("font", _font_body)
	sel_btn.add_theme_font_size_override("font_size", 13)
	sel_btn.add_theme_color_override("font_color", col)
	sel_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	sel_btn.pressed.connect(on_select)
	h.add_child(sel_btn)

	var act_btn := Button.new()
	act_btn.text = action_txt
	act_btn.disabled = disabled
	act_btn.custom_minimum_size = Vector2(94, 28)
	CRPGWuxiaTheme.style_button(act_btn, variant, _font_body, 12)
	act_btn.pressed.connect(on_action)
	h.add_child(act_btn)
	return row


# ======================== 6. CONTAINER / CORPSE LOOT MODAL ========================
func open_loot_container(container_dict: Dictionary, items_db, party: Array, active_idx: int = 0, stealth_sys = null) -> void:
	if not party.is_empty():
		_cached_party = party
	_loot_container = container_dict
	_loot_items_db = items_db
	_loot_party = party
	_loot_active_idx = clampi(active_idx, 0, maxi(0, party.size() - 1))
	_loot_stealth = stealth_sys
	_loot_status_msg = ""
	_loot_status_col = COL_TXT_JADE
	_rebuild_loot_modal()


func _rebuild_loot_modal() -> void:
	if _loot_container.is_empty() or _loot_items_db == null:
		close_all_modals()
		return
	var is_priv: bool = bool(_loot_container.get("is_private", false))
	var is_corpse: bool = (String(_loot_container.get("kind", "")) == "corpse")
	_set_modal_active("loot", 0.54)
	var border_col: Color = COL_BORDER_GOLD if is_corpse else (COL_BORDER_CRIMSON if is_priv else COL_BORDER_IRON)
	var panel := _create_modal_shell(Vector2(540, 460), border_col)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	var tag_sub: String = "战利遗物" if is_corpse else ("私产箱匣" if is_priv else "无主器物")
	root_v.add_child(_make_modal_header(
		String(_loot_container.get("name", "箱匣")),
		tag_sub,
		func() -> void: close_all_modals()
	))
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	# Red Private Property Warning Banner
	if is_priv:
		var warn_box := PanelContainer.new()
		warn_box.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.30, 0.07, 0.07, 0.94), COL_BORDER_CRIMSON, 1, 4, 10, 6))
		warn_box.add_child(_make_label("⚠ 私产（拿取视为盗窃） — 若落入旁人视线将触发当场捉贼！", 12, Color(1.0, 0.78, 0.72), _font_body))
		root_v.add_child(warn_box)

	var locked: bool = bool(_loot_container.get("locked", false))
	if locked:
		var lock_dc: int = int(_loot_container.get("lock_dc", 5))
		var key_id: String = String(_loot_container.get("key_id", ""))
		var has_key: bool = (not key_id.is_empty() and _loot_items_db.count_item(key_id) > 0)
		var lockpicks: int = _loot_items_db.count_item("tool_lockpick")

		# Automatically pick highest-qiaoshou party member (or active hero) for clarity!
		var best_hero = _loot_party[_loot_active_idx] if (_loot_active_idx >= 0 and _loot_active_idx < _loot_party.size()) else null
		var best_q: int = 4
		for hu in _loot_party:
			if hu != null and bool(hu.alive) and hu.skills_crpg is Dictionary:
				var qv: int = int((hu.skills_crpg as Dictionary).get("qiaoshou", 4))
				if best_hero == null or qv > best_q:
					best_q = qv
					best_hero = hu
		if best_hero != null and best_hero.skills_crpg is Dictionary:
			best_q = int((best_hero.skills_crpg as Dictionary).get("qiaoshou", 4))

		var lock_panel := PanelContainer.new()
		lock_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lock_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_GOLD, false))
		root_v.add_child(lock_panel)

		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", 10)
		lock_panel.add_child(lv)
		lv.add_child(_make_label("此箱匣铁锁紧扣，需启锁后方可查看内物。", 14, COL_TXT_GOLD, _font_body))
		lv.add_child(_make_label("撬锁难度：需【巧手】≥ %d   （队内最高：%s 巧手 %d）" % [
			lock_dc, String(best_hero.display_name) if best_hero != null else "无", best_q
		], 12, COL_TXT_JADE if best_q >= lock_dc else COL_TXT_WARN, _font_body))
		lv.add_child(_make_label("行囊剩余【万能铁丝撬锁器】：%d 枚" % lockpicks, 12, COL_TXT_MAIN, _font_body))
		if not key_id.is_empty():
			lv.add_child(_make_label("专属钥匙：【%s】%s" % [
				_loot_items_db.get_item_name(key_id),
				"（已持有！可无损开启）" if has_key else "（尚未寻得）",
			], 12, COL_TXT_GOLD if has_key else COL_TXT_MUTED, _font_body))

		var unlock_btn := Button.new()
		unlock_btn.text = ("以【%s】开锁" % _loot_items_db.get_item_name(key_id)) if has_key else ("消耗铁丝撬锁器开锁（巧手检定 %d/%d）" % [best_q, lock_dc])
		unlock_btn.custom_minimum_size = Vector2(0, 36)
		CRPGWuxiaTheme.style_button(unlock_btn, "gold" if (has_key or best_q >= lock_dc) else "crimson", _font_body, 13)
		unlock_btn.pressed.connect(func() -> void:
			var r: Dictionary
			if _loot_stealth != null and _loot_stealth.has_method("try_unlock_container"):
				r = _loot_stealth.try_unlock_container(_loot_container, best_hero, _loot_items_db)
			else:
				r = _fallback_unlock_container(_loot_container, best_hero, _loot_items_db)
			_loot_status_msg = String(r.get("msg", ""))
			_loot_status_col = COL_TXT_JADE if bool(r.get("ok", false)) else COL_TXT_DANGER
			log_message.emit(_loot_status_msg)
			if bool(r.get("ok", false)):
				context_action_chosen.emit("container_unlocked", {"container": _loot_container})
			_rebuild_loot_modal()
		)
		lv.add_child(unlock_btn)
	else:
		# Unlocked item list
		var scroll_wrap := PanelContainer.new()
		scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll_wrap.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
		root_v.add_child(scroll_wrap)

		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll_wrap.add_child(sc)

		var list_v := VBoxContainer.new()
		list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_v.add_theme_constant_override("separation", 5)
		sc.add_child(list_v)

		var silver_amt: int = int(_loot_container.get("silver", 0))
		var items_arr: Array = _loot_container.get("items", []) as Array

		if silver_amt > 0:
			var cap_s_amt: int = silver_amt
			var s_row := _make_loot_row({"id": "_silver", "is_silver": true, "rarity": "rare"}, "碎银 %d 两" % silver_amt, COL_TXT_GOLD, is_priv, func() -> void:
				var r: Dictionary = _do_loot_silver()
				_loot_status_msg = String(r.get("msg", ""))
				_loot_status_col = COL_TXT_GOLD
				log_message.emit(_loot_status_msg)
				if is_priv:
					context_action_chosen.emit("private_loot_taken", {
						"container": _loot_container,
						"owner_id": String(_loot_container.get("owner_id", "")),
						"stolen_item": {"is_silver": true, "amount": cap_s_amt, "actually_stolen": true, "name": "碎银 %d 两" % cap_s_amt},
					})
					if _active_mode == "caught":
						return
				_rebuild_loot_modal()
			)
			list_v.add_child(s_row)

		for idx in range(items_arr.size()):
			var entry: Dictionary = items_arr[idx] as Dictionary
			var iid: String = String(entry.get("id", ""))
			var qty: int = int(entry.get("qty", 1))
			var idef: Dictionary = _loot_items_db.get_item_def(iid)
			var rcol: Color = WuxiaCrpgItems.RARITY_COLORS.get(String(idef.get("rarity", "common")), COL_TXT_MAIN) as Color
			var cap_idx: int = idx
			var cap_iid: String = iid
			var cap_qty: int = qty
			var cap_iname: String = String(idef.get("name", iid))
			list_v.add_child(_make_loot_row(idef, "%s  x%d" % [cap_iname, qty], rcol, is_priv, func() -> void:
				var r: Dictionary = _do_loot_item(cap_idx)
				_loot_status_msg = String(r.get("msg", ""))
				_loot_status_col = COL_TXT_JADE
				log_message.emit(_loot_status_msg)
				if is_priv:
					context_action_chosen.emit("private_loot_taken", {
						"container": _loot_container,
						"owner_id": String(_loot_container.get("owner_id", "")),
						"stolen_item": {"id": cap_iid, "qty": cap_qty, "actually_stolen": true, "name": cap_iname},
					})
					if _active_mode == "caught":
						return
				_rebuild_loot_modal()
			))

		if silver_amt <= 0 and items_arr.is_empty():
			list_v.add_child(_make_label("此箱匣内已空空如也。", 13, COL_TXT_MUTED, _font_body))

		# Footer buttons
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 8)
		root_v.add_child(foot)

		var take_all_btn := Button.new()
		take_all_btn.text = "全部窃取" if is_priv else "全部拿取"
		take_all_btn.disabled = (silver_amt <= 0 and items_arr.is_empty())
		take_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(take_all_btn, "crimson" if is_priv else "gold", _font_body, 13)
		take_all_btn.pressed.connect(func() -> void:
			var snap_silver: int = int(_loot_container.get("silver", 0))
			var snap_items: Array = (_loot_container.get("items", []) as Array).duplicate(true)
			var r: Dictionary = _do_loot_all()
			log_message.emit(String(r.get("msg", "")))
			if is_priv:
				context_action_chosen.emit("private_loot_taken", {
					"container": _loot_container,
					"owner_id": String(_loot_container.get("owner_id", "")),
					"stolen_item": {"batch": snap_items, "silver": snap_silver, "actually_stolen": true, "name": String(_loot_container.get("name", "私产财物"))},
				})
				if _active_mode == "caught":
					return
			close_all_modals()
		)
		foot.add_child(take_all_btn)

		var close_btn := Button.new()
		close_btn.text = "关闭"
		CRPGWuxiaTheme.style_button(close_btn, "ink", _font_body, 13)
		close_btn.pressed.connect(func() -> void: close_all_modals())
		foot.add_child(close_btn)

	if not _loot_status_msg.is_empty():
		root_v.add_child(_make_label(_loot_status_msg, 12, _loot_status_col, _font_body))


func _make_loot_row(item_def: Dictionary, txt: String, col: Color, is_priv: bool, on_take: Callable) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_MAIN, COL_BORDER_SUBTLE, false))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(h)
	h.add_child(_make_item_icon_box(item_def, 30, _get_item_border_color(item_def), _loot_items_db))
	var lbl := _make_label(txt, 13, col, _font_body)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lbl)
	var btn := Button.new()
	btn.text = "窃取" if is_priv else "拿取"
	btn.custom_minimum_size = Vector2(68, 28)
	CRPGWuxiaTheme.style_button(btn, "crimson" if is_priv else "jade", _font_body, 12)
	btn.pressed.connect(on_take)
	h.add_child(btn)
	return row


func _fallback_unlock_container(c: Dictionary, hero, items_db) -> Dictionary:
	var key_id: String = String(c.get("key_id", ""))
	if not key_id.is_empty() and items_db.count_item(key_id) > 0:
		c["locked"] = false
		return {"ok": true, "msg": "以【%s】无声开锁！" % items_db.get_item_name(key_id)}
	if items_db.count_item("tool_lockpick") <= 0:
		return {"ok": false, "msg": "行囊中缺少【万能铁丝撬锁器】。"}
	var dc: int = int(c.get("lock_dc", 5))
	var qv: int = int((hero.skills_crpg as Dictionary).get("qiaoshou", 4)) if (hero != null and hero.skills_crpg is Dictionary) else 4
	items_db.remove_item("tool_lockpick", 1, false)
	if qv >= dc:
		c["locked"] = false
		return {"ok": true, "msg": "巧手启锁成功（%d ≥ %d）！" % [qv, dc]}
	return {"ok": false, "msg": "撬锁器折断了（巧手 %d < %d）！" % [qv, dc]}


func _do_loot_silver() -> Dictionary:
	if _loot_stealth != null and _loot_stealth.has_method("loot_silver_from_container"):
		return _loot_stealth.loot_silver_from_container(_loot_container, _loot_items_db)
	var amt: int = int(_loot_container.get("silver", 0))
	_loot_container["silver"] = 0
	_loot_items_db.silver += amt
	return {"ok": true, "msg": "收入碎银 %d 两。" % amt}


func _do_loot_item(idx: int) -> Dictionary:
	if _loot_stealth != null and _loot_stealth.has_method("loot_item_from_container"):
		return _loot_stealth.loot_item_from_container(_loot_container, idx, _loot_items_db)
	var items_arr: Array = _loot_container.get("items", []) as Array
	if idx < 0 or idx >= items_arr.size():
		return {"ok": false, "msg": "已取走。"}
	var e: Dictionary = items_arr[idx] as Dictionary
	var iid: String = String(e.get("id", ""))
	var qty: int = int(e.get("qty", 1))
	_loot_items_db.add_item(iid, qty, bool(_loot_container.get("is_private", false)))
	items_arr.remove_at(idx)
	return {"ok": true, "msg": "拾取【%s】x%d。" % [_loot_items_db.get_item_name(iid), qty]}


func _do_loot_all() -> Dictionary:
	if _loot_stealth != null and _loot_stealth.has_method("loot_all_from_container"):
		return _loot_stealth.loot_all_from_container(_loot_container, _loot_items_db)
	var stolen: bool = bool(_loot_container.get("is_private", false))
	var s_amt: int = int(_loot_container.get("silver", 0))
	_loot_items_db.silver += s_amt
	_loot_container["silver"] = 0
	var items_arr: Array = _loot_container.get("items", []) as Array
	for raw_e in items_arr:
		var e: Dictionary = raw_e as Dictionary
		_loot_items_db.add_item(String(e.get("id", "")), int(e.get("qty", 1)), stolen)
	items_arr.clear()
	_loot_container["opened"] = true
	return {"ok": true, "msg": "已收取全部物品。"}


# ======================== 7. CAUGHT STEALING CONSEQUENCE MODAL ========================
func open_caught_modal(victim_unit, item_name: String, party: Array, stolen_item: Dictionary = {}, items_db = null) -> void:
	if not party.is_empty():
		_cached_party = party
	var eff_db = items_db if items_db != null else (_loot_items_db if _loot_items_db != null else (_pp_items_db if _pp_items_db != null else _inv_items_db))
	var cur_silver: int = int(eff_db.silver) if eff_db != null else 0
	var can_bribe: bool = (eff_db == null) or (cur_silver >= 15)
	_set_modal_active("caught", 0.68)
	var panel := _create_modal_shell(Vector2(570, 415), COL_BORDER_CRIMSON)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var vname: String = String(victim_unit.display_name) if victim_unit != null else "失主"
	var vid: String = String(victim_unit.unit_id) if victim_unit != null else ""

	root_v.add_child(_make_label("行窃败露 · 当场捉贼！", 20, COL_TXT_DANGER, _font_brush if _font_brush != null else _font_body))
	root_v.add_child(_make_hsep(COL_BORDER_CRIMSON))

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 12)
	root_v.add_child(top_h)
	top_h.add_child(_make_portrait_box(vid, vname, Vector2(72, 82)))

	var speech_lbl := _make_label(
		"%s厉声喝道：\n「住手！好大胆的蟊贼，竟敢顺我的【%s】！今天不给个交代，休想走出青溪渡！」" % [vname, item_name if not item_name.is_empty() else "随身财物"],
		13, COL_TXT_MAIN, _font_body
	)
	speech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(speech_lbl)

	# Compute party-wide best jibian & weishi
	var max_jibian: int = 0
	var jibian_hero: String = ""
	var max_weishi: int = 0
	var weishi_hero: String = ""
	for hu in party:
		if hu == null or not bool(hu.alive):
			continue
		if hu.skills_crpg is Dictionary:
			var sd: Dictionary = hu.skills_crpg as Dictionary
			var jb: int = int(sd.get("jibian", 4))
			var ws: int = int(sd.get("weishi", 4))
			if jb > max_jibian:
				max_jibian = jb
				jibian_hero = String(hu.display_name)
			if ws > max_weishi:
				max_weishi = ws
				weishi_hero = String(hu.display_name)

	var choices_v := VBoxContainer.new()
	choices_v.add_theme_constant_override("separation", 7)
	root_v.add_child(choices_v)

	# Choice 1: [机变 >= 5] 巧言糊弄
	var btn_bluff := Button.new()
	btn_bluff.text = "[机变 ≥ 5] 巧言糊弄：「误会一场，方才见兄台衣袋松脱好心代拾！」（%s %d）" % [jibian_hero, max_jibian]
	btn_bluff.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_bluff.disabled = max_jibian < 5
	btn_bluff.custom_minimum_size = Vector2(0, 36)
	CRPGWuxiaTheme.style_button(btn_bluff, "jade" if max_jibian >= 5 else "ink", _font_body, 12)
	btn_bluff.pressed.connect(func() -> void:
		close_all_modals()
		steal_caught_resolved.emit("bluff", victim_unit, stolen_item)
	)
	choices_v.add_child(btn_bluff)

	# Choice 2: [威势 >= 5] 亮明身份压服
	var btn_intim := Button.new()
	btn_intim.text = "[威势 ≥ 5] 亮明身份压服：「灰道查案搜证，劝你莫自找不痛快！」（%s %d）" % [weishi_hero, max_weishi]
	btn_intim.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_intim.disabled = max_weishi < 5
	btn_intim.custom_minimum_size = Vector2(0, 36)
	CRPGWuxiaTheme.style_button(btn_intim, "gold" if max_weishi >= 5 else "ink", _font_body, 12)
	btn_intim.pressed.connect(func() -> void:
		close_all_modals()
		steal_caught_resolved.emit("intimidate", victim_unit, stolen_item)
	)
	choices_v.add_child(btn_intim)

	# Choice 3: 归还并赔礼 15两银子 (disabled when silver < 15!)
	var btn_bribe := Button.new()
	btn_bribe.text = "归还并赔礼 15两银子（息事宁人，立刻化解冲突）" if can_bribe else "归还并赔礼 15两银子（现银不足：仅有 %d 两）" % cur_silver
	btn_bribe.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_bribe.disabled = not can_bribe
	btn_bribe.custom_minimum_size = Vector2(0, 36)
	CRPGWuxiaTheme.style_button(btn_bribe, "gold" if can_bribe else "ink", _font_body, 12)
	btn_bribe.pressed.connect(func() -> void:
		close_all_modals()
		steal_caught_resolved.emit("bribe_return", victim_unit, stolen_item)
	)
	choices_v.add_child(btn_bribe)

	# Choice 4: 撕破脸直接开战！
	var btn_fight := Button.new()
	btn_fight.text = "撕破脸直接开战！（立刻拔刀进入回合制交锋）"
	btn_fight.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_fight.custom_minimum_size = Vector2(0, 36)
	CRPGWuxiaTheme.style_button(btn_fight, "crimson", _font_body, 12)
	btn_fight.pressed.connect(func() -> void:
		close_all_modals()
		steal_caught_resolved.emit("fight", victim_unit, stolen_item)
	)
	choices_v.add_child(btn_fight)


# ======================== 8. BOOK / CLUE LORE READER ========================
func _close_book_reader() -> void:
	if _book_return_mode == "quest_log" and _ql_ref != null:
		open_quest_log(_ql_ref, _ql_items_db, _ql_flags, _ql_factions, _ql_faction_history, _ql_active_tab)
	elif (_book_return_inv or _book_return_mode == "inventory") and _inv_items_db != null:
		open_inventory(_inv_party, _inv_hero_idx, _inv_items_db, _inv_in_battle)
	else:
		close_all_modals()


func open_book_reader(title: String, body_text: String, return_to_inventory: bool = false, return_mode: String = "") -> void:
	_book_return_inv = return_to_inventory
	_book_return_mode = return_mode if not return_mode.is_empty() else ("inventory" if return_to_inventory else "")
	_set_modal_active("book", 0.64)
	var panel := _create_modal_shell(Vector2(560, 440), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	root_v.add_child(_make_modal_header(title, "线索秘录研读", func() -> void:
		_close_book_reader()
	))
	root_v.add_child(_make_hsep(COL_BORDER_GOLD))

	var scroll_wrap := PanelContainer.new()
	scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_wrap.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.035, 0.062, 0.078, 0.98), COL_BORDER_SUBTLE, false))
	root_v.add_child(scroll_wrap)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_wrap.add_child(sc)

	var txt_lbl := _make_label(body_text, 14, Color(0.95, 0.93, 0.86), _font_body)
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(txt_lbl)

	var back_btn := Button.new()
	back_btn.text = "返回卷宗" if _book_return_mode == "quest_log" else ("返回行囊" if return_to_inventory else "收起秘卷")
	CRPGWuxiaTheme.style_button(back_btn, "gold", _font_body, 13)
	back_btn.pressed.connect(func() -> void:
		_close_book_reader()
	)
	root_v.add_child(back_btn)


# ======================== 9. M6/M7 DYNAMIC QUEST LOG & FACTIONS MODAL ([J]) ========================
func toggle_quest_log(quest_log, items_db, flags: Dictionary, factions_list: Array = [], faction_history: Array = [], initial_tab: String = "") -> void:
	if _active_mode == "quest_log":
		close_all_modals()
		return
	open_quest_log(quest_log, items_db, flags, factions_list, faction_history, initial_tab)


func toggle_quest_journal(quest_log, items_db, flags: Dictionary, factions_list: Array = [], faction_history: Array = [], initial_tab: String = "") -> void:
	toggle_quest_log(quest_log, items_db, flags, factions_list, faction_history, initial_tab)


func open_quest_journal(quest_log, items_db, flags: Dictionary, factions_list: Array = [], faction_history: Array = [], initial_tab: String = "") -> void:
	open_quest_log(quest_log, items_db, flags, factions_list, faction_history, initial_tab)


func open_quest_log(quest_log, items_db, flags: Dictionary, factions_list: Array = [], faction_history: Array = [], initial_tab: String = "") -> void:
	if quest_log == null:
		return
	_ql_ref = quest_log
	_ql_items_db = items_db
	_ql_flags = flags
	if not factions_list.is_empty():
		_ql_factions = factions_list.duplicate(true)
	if not faction_history.is_empty():
		_ql_faction_history = faction_history.duplicate(true)
	if initial_tab == "quests" or initial_tab == "factions":
		_ql_active_tab = initial_tab
	if _ql_selected_id.is_empty() or _ql_ref.get_quest(_ql_selected_id).is_empty():
		_ql_selected_id = String(_ql_ref.tracked_quest_id)
	_set_modal_active("quest_log", 0.62)
	_rebuild_quest_log_modal()


func set_factions_data(factions_list: Array, faction_history: Array = []) -> void:
	_ql_factions = factions_list.duplicate(true)
	_ql_faction_history = faction_history.duplicate(true)
	if _active_mode == "quest_log" and _ql_ref != null:
		_rebuild_quest_log_modal()


func set_quest_journal_tab(tab_id: String) -> void:
	if tab_id != "quests" and tab_id != "factions":
		return
	_ql_active_tab = tab_id
	if _active_mode == "quest_log" and _ql_ref != null:
		_rebuild_quest_log_modal()


static func _faction_standing_color(rep: int) -> Color:
	if rep <= -50:
		return Color(0.98, 0.30, 0.28)
	if rep <= -20:
		return Color(0.96, 0.48, 0.34)
	if rep <= -5:
		return Color(0.98, 0.76, 0.34)
	if rep < 15:
		return Color(0.72, 0.82, 0.84)
	if rep < 45:
		return Color(0.42, 0.92, 0.78)
	return Color(0.98, 0.86, 0.50)


func _rebuild_quest_log_modal() -> void:
	if _ql_ref == null:
		return
	var panel := _create_modal_shell(Vector2(1080, 736), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 7)
	panel.add_child(root_v)

	var counts: Dictionary = _ql_ref.get_counts()
	var clue_cnt := 0
	if _ql_items_db != null and _ql_items_db.has_method("get_item_def"):
		for entry_v in _ql_items_db.party_bag:
			if entry_v is Dictionary:
				var idef_c: Dictionary = _ql_items_db.get_item_def(String((entry_v as Dictionary).get("id", "")))
				if String(idef_c.get("category", "")) == "clue":
					clue_cnt += 1
	var right_hdr := "进行中 %d · 已结案 %d · 线索物证 %d" % [int(counts["active"]), int(counts["completed"]), clue_cnt]
	var modal_title := "江湖卷宗 · 案情录" if _ql_active_tab == "quests" else "沧州九渡 · 七方势力"
	root_v.add_child(_make_modal_header(modal_title, right_hdr, close_all_modals))
	root_v.add_child(_make_hsep(COL_BORDER_GOLD))

	# B2 玄铁玉匣 Top Tab Switcher: 「江湖卷宗」 vs 「七方势力」
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_bar)

	var tab_quests_btn := Button.new()
	tab_quests_btn.text = "江湖卷宗（进行中 %d · 结案 %d）" % [int(counts["active"]), int(counts["completed"])]
	tab_quests_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_quests_btn.custom_minimum_size = Vector2(0, 34)
	CRPGWuxiaTheme.style_button(tab_quests_btn, "gold" if _ql_active_tab == "quests" else "ink", _font_body, 14)
	tab_quests_btn.pressed.connect(func() -> void:
		if _ql_active_tab != "quests":
			_ql_active_tab = "quests"
			_rebuild_quest_log_modal()
	)
	tab_bar.add_child(tab_quests_btn)

	var tab_factions_btn := Button.new()
	var fac_cnt := _ql_factions.size() if not _ql_factions.is_empty() else 7
	tab_factions_btn.text = "七方势力（沧州九渡声望录 · %d 方）" % fac_cnt
	tab_factions_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_factions_btn.custom_minimum_size = Vector2(0, 34)
	CRPGWuxiaTheme.style_button(tab_factions_btn, "gold" if _ql_active_tab == "factions" else "ink", _font_body, 14)
	tab_factions_btn.pressed.connect(func() -> void:
		if _ql_active_tab != "factions":
			_ql_active_tab = "factions"
			_rebuild_quest_log_modal()
	)
	tab_bar.add_child(tab_factions_btn)

	if _ql_active_tab == "factions":
		_build_factions_tab_body(root_v)
		return

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(body)

	# ── LEFT COLUMN: Filters + Quest List ──
	var left_box := PanelContainer.new()
	left_box.custom_minimum_size = Vector2(332, 0)
	left_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_box.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	body.add_child(left_box)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 7)
	left_box.add_child(left_v)

	var flt_row := HBoxContainer.new()
	flt_row.add_theme_constant_override("separation", 5)
	left_v.add_child(flt_row)
	for pair in [["all", "全部"], ["main", "主线"], ["side", "支线"], ["completed", "已结案"]]:
		var fkey := String(pair[0])
		var flbl := String(pair[1])
		var fb := Button.new()
		fb.text = flbl
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CRPGWuxiaTheme.style_button(fb, "gold" if _ql_filter == fkey else "ink", _font_body, 12)
		var cap_fk := fkey
		fb.pressed.connect(func() -> void:
			_ql_filter = cap_fk
			_rebuild_quest_log_modal()
		)
		flt_row.add_child(fb)

	left_v.add_child(_make_hsep(COL_BORDER_SUBTLE))

	var list_sc := ScrollContainer.new()
	list_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_child(list_sc)

	var list_v := VBoxContainer.new()
	list_v.add_theme_constant_override("separation", 6)
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_sc.add_child(list_v)

	var qlist: Array[Dictionary] = _ql_ref.get_all_quests(_ql_filter)
	var sel_in_list := false
	for q_chk: Dictionary in qlist:
		if String(q_chk["id"]) == _ql_selected_id:
			sel_in_list = true
			break
	if not sel_in_list and not qlist.is_empty():
		_ql_selected_id = String(qlist[0]["id"])

	if qlist.is_empty():
		var emp := _make_label("此卷目下暂无案情记录。", 13, COL_TXT_MUTED, _font_body)
		emp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_v.add_child(emp)
	else:
		for q: Dictionary in qlist:
			var qid := String(q["id"])
			var is_sel := (qid == _ql_selected_id)
			var is_tracked := (qid == String(_ql_ref.tracked_quest_id))
			var is_done := (String(q.get("status", "active")) == "completed")
			var is_main := (String(q.get("kind", "side")) == "main")
			var objs_q: Array = q.get("objectives", []) as Array
			var done_o := 0
			for ob_v in objs_q:
				if ob_v is Dictionary and bool((ob_v as Dictionary).get("done", false)):
					done_o += 1

			var card := PanelContainer.new()
			var c_border := COL_BORDER_GOLD if is_sel else (COL_BORDER_JADE if is_done else COL_BORDER_SUBTLE)
			card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
				Color(0.082, 0.145, 0.168, 0.96) if is_sel else Color(0.036, 0.068, 0.086, 0.94),
				c_border, 2 if is_sel else 1, 4, 9, 7
			))
			var cap_qid := qid
			card.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					_ql_selected_id = cap_qid
					_rebuild_quest_log_modal()
			)
			list_v.add_child(card)

			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 3)
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(cv)

			var top_r := HBoxContainer.new()
			top_r.add_theme_constant_override("separation", 6)
			top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(top_r)

			var badge_txt := ("【主线】" if is_main else "【支线】")
			var badge_col := COL_TXT_GOLD if is_main else COL_TXT_JADE
			var b_lbl := _make_label(badge_txt, 12, badge_col, _font_body)
			b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_r.add_child(b_lbl)

			var t_lbl := _make_label(String(q.get("title", "")), 13, COL_TXT_MAIN, _font_body)
			t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_r.add_child(t_lbl)

			if is_tracked:
				var tr_lbl := _make_label("★ 追踪", 11, COL_TXT_GOLD, _font_body)
				tr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				top_r.add_child(tr_lbl)

			var sub_r := HBoxContainer.new()
			sub_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(sub_r)

			var st_txt := "已结案 · %s" % String(q.get("stage_title", "")) if is_done else "阶段 · %s" % String(q.get("stage_title", ""))
			var st_lbl := _make_label(st_txt, 11, COL_TXT_JADE if is_done else COL_TXT_MUTED, _font_body)
			st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub_r.add_child(st_lbl)

			var prog_lbl := _make_label("%d/%d" % [done_o, objs_q.size()], 11, COL_TXT_GOLD if is_done else COL_TXT_MUTED, _font_body)
			prog_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub_r.add_child(prog_lbl)

	# ── RIGHT COLUMN: Selected Quest Full Detail + Live Objectives + Item Linkage + Journal Notes ──
	var right_box := PanelContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	body.add_child(right_box)

	var detail_sc := ScrollContainer.new()
	detail_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_child(detail_sc)

	var det_v := VBoxContainer.new()
	det_v.add_theme_constant_override("separation", 6)
	det_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_sc.add_child(det_v)

	var cur_q: Dictionary = _ql_ref.get_quest(_ql_selected_id)
	if not cur_q.is_empty():
		var cur_qid := String(cur_q["id"])
		var is_cur_done := String(cur_q.get("status", "active")) == "completed"
		var is_cur_tracked := (cur_qid == String(_ql_ref.tracked_quest_id))

		var d_hdr := HBoxContainer.new()
		d_hdr.add_theme_constant_override("separation", 8)
		det_v.add_child(d_hdr)

		var d_title_v := VBoxContainer.new()
		d_title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_title_v.add_theme_constant_override("separation", 4)
		d_hdr.add_child(d_title_v)
		var q_title_lbl := _make_label(String(cur_q.get("title", "")), 20, COL_TXT_GOLD, _font_brush if _font_brush != null else _font_body)
		q_title_lbl.custom_minimum_size = Vector2(0, 32)
		q_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		d_title_v.add_child(q_title_lbl)
		var chap_txt := "%s  │  当前阶段：%s  │  %s" % [
			String(cur_q.get("chapter", "")),
			String(cur_q.get("stage_title", "")),
			"已结案" if is_cur_done else "追查中",
		]
		d_title_v.add_child(_make_label(chap_txt, 12, COL_TXT_JADE if is_cur_done else COL_TXT_MUTED, _font_body))

		var track_btn := Button.new()
		track_btn.text = "★ 右上追踪中" if is_cur_tracked else "设为右上追踪"
		track_btn.disabled = is_cur_tracked
		track_btn.custom_minimum_size = Vector2(126, 30)
		CRPGWuxiaTheme.style_button(track_btn, "jade" if is_cur_tracked else "gold", _font_body, 12)
		var cap_tr_id := cur_qid
		track_btn.pressed.connect(func() -> void:
			_ql_ref.set_tracked_quest(cap_tr_id)
			quest_track_requested.emit(cap_tr_id)
			_rebuild_quest_log_modal()
		)
		d_hdr.add_child(track_btn)

		var sum_panel := PanelContainer.new()
		sum_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.055, 0.095, 0.112, 0.92), COL_BORDER_SUBTLE, 1, 4, 10, 5))
		det_v.add_child(sum_panel)
		var sum_lbl := _make_label(String(cur_q.get("summary", "")), 12, Color(0.92, 0.94, 0.91), _font_body)
		sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sum_panel.add_child(sum_lbl)

		det_v.add_child(_make_label("阶段目标（随案情进展与行囊物证实时联动）", 13, COL_TXT_GOLD, _font_body))
		for ob_v in (cur_q.get("objectives", []) as Array):
			if not (ob_v is Dictionary):
				continue
			var ob: Dictionary = ob_v as Dictionary
			var odone := bool(ob.get("done", false))
			var row_p := PanelContainer.new()
			row_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
				Color(0.045, 0.115, 0.105, 0.90) if odone else Color(0.032, 0.058, 0.074, 0.90),
				COL_BORDER_JADE if odone else COL_BORDER_SUBTLE, 1, 4, 9, 4
			))
			det_v.add_child(row_p)
			var rv := VBoxContainer.new()
			rv.add_theme_constant_override("separation", 1)
			row_p.add_child(rv)
			var mark := "✓ " if odone else "○ "
			var ot := _make_label(mark + String(ob.get("text", "")), 12, COL_TXT_JADE if odone else COL_TXT_MAIN, _font_body)
			ot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rv.add_child(ot)
			var shint := String(ob.get("source_hint", ""))
			if not shint.is_empty():
				var sh_l := _make_label("    来源：%s" % shint, 11, COL_TXT_MUTED, _font_body)
				rv.add_child(sh_l)

		var rel_items: Array = cur_q.get("related_items", []) as Array
		if not rel_items.is_empty() and _ql_items_db != null:
			det_v.add_child(_make_hsep(COL_BORDER_SUBTLE))
			det_v.add_child(_make_label("关联物证与行囊实时状态（共 %d 件 · 滚轮翻阅）" % rel_items.size(), 13, COL_TXT_GOLD, _font_body))
			var rel_v := VBoxContainer.new()
			rel_v.add_theme_constant_override("separation", 4)
			det_v.add_child(rel_v)
			for iid_v in rel_items:
				var iid := String(iid_v)
				var idef: Dictionary = _ql_items_db.get_item_def(iid)
				var qty_now := int(_ql_items_db.count_item(iid))
				var owned := qty_now > 0
				var ip := PanelContainer.new()
				ip.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
					Color(0.052, 0.102, 0.108, 0.92) if owned else Color(0.028, 0.048, 0.062, 0.78),
					COL_BORDER_GOLD if owned else COL_BORDER_SUBTLE, 1, 4, 8, 3
				))
				rel_v.add_child(ip)
				var ih := HBoxContainer.new()
				ih.add_theme_constant_override("separation", 8)
				ip.add_child(ih)
				ih.add_child(_make_item_icon_box(idef, 24, COL_BORDER_GOLD if owned else COL_BORDER_SUBTLE, _ql_items_db, 1.0 if owned else 0.45))
				var inm := String(idef.get("name", iid))
				var is_txt := "%s   [%s]" % [inm, ("行囊已持有 ×%d" % qty_now) if owned else "尚未入手"]
				var ilbl := _make_label(is_txt, 12, COL_TXT_GOLD if owned else COL_TXT_MUTED, _font_body)
				ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ih.add_child(ilbl)
				if owned and not String(idef.get("book_text", "")).is_empty():
					var rbtn := Button.new()
					rbtn.text = "研读"
					rbtn.custom_minimum_size = Vector2(64, 26)
					CRPGWuxiaTheme.style_button(rbtn, "jade", _font_body, 11)
					var cap_t := inm
					var cap_b := String(idef.get("book_text", ""))
					rbtn.pressed.connect(func() -> void:
						open_book_reader(cap_t, cap_b, false, "quest_log")
					)
					ih.add_child(rbtn)

		var entries: Array = cur_q.get("entries", []) as Array
		if not entries.is_empty():
			det_v.add_child(_make_hsep(COL_BORDER_SUBTLE))
			det_v.add_child(_make_label("案情手记（最新进展置顶）", 13, COL_TXT_GOLD, _font_body))
			for ei in range(entries.size() - 1, -1, -1):
				var el := _make_label("· " + String(entries[ei]), 12, Color(0.84, 0.90, 0.90) if ei == entries.size() - 1 else COL_TXT_MUTED, _font_body)
				el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				det_v.add_child(el)


func _build_factions_tab_body(root_v: VBoxContainer) -> void:
	# Upper 3-column grid displays ALL 7 Jianghu factions cleanly on a single screen (0 clipped cards, 0 hidden 7th faction!)
	var fac_sc := ScrollContainer.new()
	fac_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fac_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fac_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(fac_sc)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fac_sc.add_child(grid)

	if _ql_factions.is_empty():
		var emp_p := PanelContainer.new()
		emp_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		emp_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
		grid.add_child(emp_p)
		emp_p.add_child(_make_label("暂未载入七方势力档案。", 13, COL_TXT_MUTED, _font_body))
	else:
		for f_v in _ql_factions:
			if not (f_v is Dictionary):
				continue
			var f: Dictionary = f_v as Dictionary
			var fname := String(f.get("name", String(f.get("id", "未知势力"))))
			var leader := String(f.get("leader", "未详"))
			var hub := String(f.get("hub", "沧州九渡"))
			var rep := int(f.get("rep", 0))
			var standing := String(f.get("standing_cn", "中立"))
			var desc := String(f.get("desc", ""))
			var recent_ev := String(f.get("recent_event", ""))
			var accent_col := Color.html(String(f.get("color_hex", "#8fa8ab")))
			var st_col := _faction_standing_color(rep)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(328, 112)
			card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
				Color(0.036, 0.068, 0.086, 0.96),
				st_col.darkened(0.20) if abs(rep) >= 20 else COL_BORDER_IRON,
				1, 5, 8, 6
			))
			grid.add_child(card)

			var ch := HBoxContainer.new()
			ch.add_theme_constant_override("separation", 7)
			card.add_child(ch)

			var stripe := ColorRect.new()
			stripe.custom_minimum_size = Vector2(4, 0)
			stripe.size_flags_vertical = Control.SIZE_EXPAND_FILL
			stripe.color = accent_col
			ch.add_child(stripe)

			var cv := VBoxContainer.new()
			cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cv.add_theme_constant_override("separation", 3)
			ch.add_child(cv)

			var top_r := HBoxContainer.new()
			top_r.add_theme_constant_override("separation", 6)
			cv.add_child(top_r)

			var nm_lbl := _make_label(fname, 13, COL_TXT_GOLD, _font_body)
			nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top_r.add_child(nm_lbl)

			var badge := PanelContainer.new()
			badge.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
				Color(st_col.r * 0.18, st_col.g * 0.18, st_col.b * 0.18, 0.95),
				st_col, 1, 3, 6, 1
			))
			top_r.add_child(badge)
			badge.add_child(_make_label(standing, 11, st_col, _font_body))

			cv.add_child(_make_label("领袖：%s · %s" % [leader, hub], 11, Color(0.76, 0.86, 0.88), _font_body))

			# Reputation bar (-100 .. +100) + numeric readout
			var bar_r := HBoxContainer.new()
			bar_r.add_theme_constant_override("separation", 6)
			bar_r.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_child(bar_r)

			var bar := ProgressBar.new()
			bar.min_value = -100.0
			bar.max_value = 100.0
			bar.value = float(clampi(rep, -100, 100))
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size = Vector2(0, 9)
			var bg_sb := StyleBoxFlat.new()
			bg_sb.bg_color = Color(0.022, 0.044, 0.058, 0.96)
			bg_sb.border_color = COL_BORDER_SUBTLE
			bg_sb.set_border_width_all(1)
			bg_sb.set_corner_radius_all(3)
			var fg_sb := StyleBoxFlat.new()
			fg_sb.bg_color = st_col
			fg_sb.set_corner_radius_all(2)
			bar.add_theme_stylebox_override("background", bg_sb)
			bar.add_theme_stylebox_override("fill", fg_sb)
			bar_r.add_child(bar)

			var sign_s := "+" if rep > 0 else ""
			var rep_lbl := _make_label("声望 %s%d" % [sign_s, rep], 11, st_col, _font_num if _font_num != null else _font_body)
			rep_lbl.custom_minimum_size = Vector2(64, 0)
			rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			bar_r.add_child(rep_lbl)

			if not desc.is_empty():
				var dl := _make_label(desc, 10, COL_TXT_MUTED, _font_body)
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cv.add_child(dl)

			if not recent_ev.is_empty():
				var rl := _make_label("近因：%s" % recent_ev, 10, COL_TXT_JADE if rep >= 0 else COL_TXT_WARN, _font_body)
				rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cv.add_child(rl)

		# Fill remaining 3x3 cells cleanly with compact Standing Legend & Jianghu Causal Tip cards
		var legend_card := PanelContainer.new()
		legend_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		legend_card.custom_minimum_size = Vector2(328, 112)
		legend_card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
			Color(0.028, 0.054, 0.068, 0.92), COL_BORDER_SUBTLE, 1, 5, 10, 7
		))
		grid.add_child(legend_card)
		var leg_v := VBoxContainer.new()
		leg_v.add_theme_constant_override("separation", 4)
		legend_card.add_child(leg_v)
		leg_v.add_child(_make_label("六阶江湖声望档位", 12, COL_TXT_GOLD, _font_body))
		var leg_txt := _make_label(
			"结盟（≥+45）· 友善（+15~+44）· 中立（-4~+14）\n戒备（-19~-5）· 敌视（-49~-20）· 死敌（≤-50）\n高阶友善可解锁暗线密报与放行密约；敌视以上将引发刺杀与封锁。",
			11, COL_TXT_MUTED, _font_body
		)
		leg_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		leg_v.add_child(leg_txt)

		var tip_card := PanelContainer.new()
		tip_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_card.custom_minimum_size = Vector2(328, 112)
		tip_card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
			Color(0.028, 0.054, 0.068, 0.92), COL_BORDER_SUBTLE, 1, 5, 10, 7
		))
		grid.add_child(tip_card)
		var tip_v := VBoxContainer.new()
		tip_v.add_theme_constant_override("separation", 4)
		tip_card.add_child(tip_v)
		tip_v.add_child(_make_label("沧州九渡实时局势", 12, COL_TXT_GOLD, _font_body))
		var tip_txt := _make_label(
			"七方势力声望与 [M] 江湖舆图实时联动。\n当众焚毁生死契、曝光当铺黑票、泄洪总闸或放行密约，均将永久牵动各方阵营态度。",
			11, COL_TXT_MUTED, _font_body
		)
		tip_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_v.add_child(tip_txt)

	# Bottom section: Recent Jianghu Causal Reputation History Log (STRICTLY newest-first 0..23, exact 7-row viewport height -> ZERO half-clipped bottom row!)
	root_v.add_child(_make_hsep(COL_BORDER_SUBTLE))
	var hist_panel := PanelContainer.new()
	hist_panel.custom_minimum_size = Vector2(0, 174)
	hist_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_INNER, COL_BORDER_SUBTLE, false))
	root_v.add_child(hist_panel)

	var hist_root := VBoxContainer.new()
	hist_root.add_theme_constant_override("separation", 4)
	hist_panel.add_child(hist_root)
	var hist_hdr_row := HBoxContainer.new()
	hist_root.add_child(hist_hdr_row)
	var hist_hdr_lbl := _make_label("最近江湖因果变动日志（最新置顶）", 12, COL_TXT_GOLD, _font_body)
	hist_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hist_hdr_row.add_child(hist_hdr_lbl)
	hist_hdr_row.add_child(_make_label("共 %d 条记录 · 滚轮翻阅" % _ql_faction_history.size(), 11, COL_TXT_MUTED, _font_body))

	var h_sc := ScrollContainer.new()
	h_sc.custom_minimum_size = Vector2(0, 132)
	h_sc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hist_root.add_child(h_sc)

	var h_v := VBoxContainer.new()
	h_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_v.add_theme_constant_override("separation", 2)
	h_sc.add_child(h_v)

	if _ql_faction_history.is_empty():
		var hl0 := _make_label("· 初入沧州九渡，诸方势力尚在暗中观望，尚未留存重大因果记录。", 12, COL_TXT_MUTED, _font_body)
		hl0.custom_minimum_size = Vector2(0, 17)
		h_v.add_child(hl0)
	else:
		# WuxiaFactionSystem uses push_front (index 0 = newest!), so iterate forward 0 .. mini(23, size - 1)
		var show_cnt: int = mini(24, _ql_faction_history.size())
		for hi in range(show_cnt):
			var hv = _ql_faction_history[hi]
			if hv is Dictionary:
				var hd: Dictionary = hv as Dictionary
				var dlt := int(hd.get("delta", 0))
				var line := ""
				if not String(hd.get("msg", "")).is_empty():
					line = "· " + String(hd["msg"])
				else:
					var f_nm := String(hd.get("faction_name", hd.get("name", hd.get("faction_id", "未知势力"))))
					var st_cn := String(hd.get("standing_cn", ""))
					var reason := String(hd.get("reason", hd.get("text", "")))
					var sgn := "+" if dlt > 0 else ""
					var st_part := ""
					if hd.has("new_rep") or hd.has("rep"):
						var nrep := int(hd.get("new_rep", hd.get("rep", 0)))
						st_part = ("（%s %d）" % [st_cn, nrep]) if not st_cn.is_empty() else ("（当前 %d）" % nrep)
					elif not st_cn.is_empty():
						st_part = "（%s）" % st_cn
					line = "· 【%s】%s%d%s — %s" % [f_nm, sgn, dlt, st_part, reason]
				var col_h := COL_TXT_JADE if dlt > 0 else (COL_TXT_DANGER if dlt < 0 else COL_TXT_MAIN)
				var hl := _make_label(line, 12, col_h, _font_body)
				hl.custom_minimum_size = Vector2(0, 17)
				hl.clip_text = true
				hl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				h_v.add_child(hl)
			else:
				var hl2 := _make_label("· " + String(hv), 12, COL_TXT_MAIN, _font_body)
				hl2.custom_minimum_size = Vector2(0, 17)
				hl2.clip_text = true
				hl2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				h_v.add_child(hl2)


# ======================== 10. M6 4-HERO PARTY & RESERVE ROSTER MODAL ([P]) ========================
func toggle_party_roster(active_party: Array, reserve_party: Array, items_db, moves_db: Dictionary, flags: Dictionary, in_battle: bool = false, active_leader_idx: int = 0) -> void:
	if _active_mode == "party_roster":
		close_all_modals()
		return
	open_party_roster(active_party, reserve_party, items_db, moves_db, flags, in_battle, active_leader_idx)


func open_party_roster(active_party: Array, reserve_party: Array, items_db, moves_db: Dictionary, flags: Dictionary, in_battle: bool = false, active_leader_idx: int = 0, status_msg: String = "", status_col: Color = COL_TXT_JADE) -> void:
	_pr_active_party = active_party
	_pr_reserve_party = reserve_party
	_pr_items_db = items_db
	_pr_moves_db = moves_db
	_pr_flags = flags
	_pr_in_battle = in_battle
	_pr_leader_idx = clampi(active_leader_idx, 0, maxi(0, active_party.size() - 1))
	_pr_status_msg = status_msg
	_pr_status_col = status_col
	_set_modal_active("party_roster", 0.62)
	_rebuild_party_roster_modal()


func _best_skill_in_party(party_arr: Array, sk: String) -> Dictionary:
	var best := {"val": 0, "name": "无"}
	for u in party_arr:
		if u == null or not is_instance_valid(u):
			continue
		var skd: Dictionary = u.skills_crpg if (u.skills_crpg is Dictionary) else {}
		var v := int(skd.get(sk, 0))
		if v > int(best["val"]):
			best = {"val": v, "name": String(u.display_name).split(" · ")[0]}
	return best


func _is_unit_in_party_or_reserve(uid: String) -> bool:
	for u in _pr_active_party:
		if u != null and is_instance_valid(u) and String(u.unit_id) == uid:
			return true
	for ru in _pr_reserve_party:
		if ru != null and is_instance_valid(ru) and String(ru.unit_id) == uid:
			return true
	return false


func _rebuild_party_roster_modal() -> void:
	var panel := _create_modal_shell(Vector2(1000, 648), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	var total_recruited := _pr_active_party.size() + _pr_reserve_party.size()
	var hdr_info := "出战小队 %d / 4 人  ·  客栈替补 %d 人  ·  全队名册 %d / 5 侠" % [_pr_active_party.size(), _pr_reserve_party.size(), total_recruited]
	root_v.add_child(_make_modal_header("江湖编队 · 侠客名册", hdr_info, close_all_modals))
	root_v.add_child(_make_hsep(COL_BORDER_GOLD))

	# Live Party Skill Coverage Ribbon (immediately reflects Huasanye / Reserve swaps!)
	var cov_panel := PanelContainer.new()
	cov_panel.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.036, 0.082, 0.098, 0.95), COL_BORDER_JADE, 1, 4, 12, 6))
	root_v.add_child(cov_panel)
	var cov_parts: Array[String] = []
	for sk_pair in [["jianshi", "见识"], ["qiaoshou", "巧手"], ["jibian", "机变"], ["neicha", "内察"], ["weishi", "威势"]]:
		var bs := _best_skill_in_party(_pr_active_party, String(sk_pair[0]))
		cov_parts.append("%s %d(%s)" % [String(sk_pair[1]), int(bs["val"]), String(bs["name"])])
	var cov_lbl := _make_label("当前出战小队最高协检：  " + "  ·  ".join(cov_parts), 12, COL_TXT_JADE, _font_body)
	cov_panel.add_child(cov_lbl)

	if _pr_in_battle:
		var warn_l := _make_label("交战正酣：当前仅可阅览小队阵容与招式，脱战后方可调配出战与替补席位。", 12, COL_TXT_WARN, _font_body)
		root_v.add_child(warn_l)
	elif not _pr_status_msg.is_empty():
		root_v.add_child(_make_label(_pr_status_msg, 12, _pr_status_col, _font_body))

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_child(sc)

	var body_v := VBoxContainer.new()
	body_v.add_theme_constant_override("separation", 10)
	body_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body_v)

	# ── SECTION 1: Active 4-Hero Formation (2x2 Grid) ──
	body_v.add_child(_make_label("出战小队（最多 4 席 · 探索按 1-4 切人 · 参与战斗与对话代检）", 13, COL_TXT_GOLD, _font_body))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_v.add_child(grid)

	for slot_i in range(4):
		if slot_i < _pr_active_party.size():
			var u = _pr_active_party[slot_i]
			var uid := String(u.unit_id)
			var is_mc := (uid == "shenjuan")
			var is_leader := (slot_i == _pr_leader_idx)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(440, 146)
			card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
				Color(0.060, 0.110, 0.128, 0.96) if is_leader else Color(0.036, 0.070, 0.088, 0.95),
				COL_BORDER_GOLD if is_leader else COL_BORDER_IRON, 2 if is_leader else 1, 5, 10, 8
			))
			grid.add_child(card)

			var ch := HBoxContainer.new()
			ch.add_theme_constant_override("separation", 10)
			card.add_child(ch)

			var av_col := VBoxContainer.new()
			av_col.add_theme_constant_override("separation", 4)
			ch.add_child(av_col)
			av_col.add_child(_make_portrait_box(uid, String(u.display_name), Vector2(68, 68), true))
			var slot_tag := _make_label("[%d] %s" % [slot_i + 1, "当前领队" if is_leader else "出战中"], 11, COL_TXT_GOLD if is_leader else COL_TXT_JADE, _font_body)
			slot_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			av_col.add_child(slot_tag)

			var info_v := VBoxContainer.new()
			info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_v.add_theme_constant_override("separation", 3)
			ch.add_child(info_v)

			var role_s := String(u.title) if not String(u.title).is_empty() else "江湖侠客"
			info_v.add_child(_make_label("%s  ·  %s" % [String(u.display_name), role_s], 14, COL_TXT_GOLD if is_mc else COL_TXT_MAIN, _font_body))
			info_v.add_child(_make_label("气血 %d/%d  ·  架势 %d/%d  ·  真气 %d  ·  轻功 %.1fm" % [
				int(u.hp), int(u.max_hp), int(u.poise), int(u.max_poise), int(u.qi), float(u.move_per_ap)
			], 11, COL_TXT_JADE, _font_body))

			var mnames: Array[String] = []
			for mid_v in u.move_ids:
				var mdict: Dictionary = _pr_moves_db.get(String(mid_v), {}) as Dictionary
				mnames.append(String(mdict.get("name", String(mid_v))))
			info_v.add_child(_make_label("武学：%s" % " / ".join(mnames), 11, Color(0.84, 0.90, 0.92), _font_body))

			var p_nm := String(u.passive_name) if not String(u.passive_name).is_empty() else "江湖身手"
			var skd: Dictionary = u.skills_crpg if (u.skills_crpg is Dictionary) else {}
			info_v.add_child(_make_label("被动【%s】 · 见%d 巧%d 机%d 察%d 威%d" % [
				p_nm,
				int(skd.get("jianshi", 0)), int(skd.get("qiaoshou", 0)),
				int(skd.get("jibian", 0)), int(skd.get("neicha", 0)), int(skd.get("weishi", 0)),
			], 11, COL_TXT_MUTED, _font_body))

			var btn_r := HBoxContainer.new()
			btn_r.add_theme_constant_override("separation", 6)
			info_v.add_child(btn_r)

			var cap_uid := uid
			if not is_leader:
				var lead_b := Button.new()
				lead_b.text = "设为领队"
				lead_b.disabled = _pr_in_battle
				CRPGWuxiaTheme.style_button(lead_b, "gold", _font_body, 11)
				lead_b.pressed.connect(func() -> void:
					party_roster_action.emit("set_leader", cap_uid, "")
				)
				btn_r.add_child(lead_b)

			var inv_b := Button.new()
			inv_b.text = "装备行囊"
			CRPGWuxiaTheme.style_button(inv_b, "ink", _font_body, 11)
			inv_b.pressed.connect(func() -> void:
				party_roster_action.emit("open_inv", cap_uid, "")
			)
			btn_r.add_child(inv_b)

			if is_mc:
				var mc_l := _make_label("主角 · 恒定领衔", 11, COL_TXT_GOLD, _font_body)
				btn_r.add_child(mc_l)
			else:
				var res_b := Button.new()
				res_b.text = "暂赴客栈替补"
				res_b.disabled = _pr_in_battle
				CRPGWuxiaTheme.style_button(res_b, "crimson", _font_body, 11)
				res_b.pressed.connect(func() -> void:
					party_roster_action.emit("to_reserve", cap_uid, "")
				)
				btn_r.add_child(res_b)
		else:
			var empty_c := PanelContainer.new()
			empty_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty_c.custom_minimum_size = Vector2(440, 146)
			empty_c.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.024, 0.045, 0.058, 0.80), COL_BORDER_SUBTLE, false))
			grid.add_child(empty_c)
			var ev := VBoxContainer.new()
			ev.alignment = BoxContainer.ALIGNMENT_CENTER
			ev.add_theme_constant_override("separation", 4)
			empty_c.add_child(ev)
			var et := _make_label("[%d] 空缺出战席" % (slot_i + 1), 14, COL_TXT_MUTED, _font_body)
			et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ev.add_child(et)
			var hua_dead_e: bool = bool(_pr_flags.get("npc_dead_huasanye", false))
			var hua_hostile_e: bool = bool(_pr_flags.get("npc_hostile_huasanye", false))
			var hua_in_e: bool = bool(_pr_flags.get("huasanye_recruited", false)) or _is_unit_in_party_or_reserve("huasanye")
			var yin_dead_e: bool = bool(_pr_flags.get("npc_dead_yinjiuniang_npc", false)) or bool(_pr_flags.get("npc_dead_yinjiuniang", false))
			var yin_hostile_e: bool = bool(_pr_flags.get("npc_hostile_yinjiuniang_npc", false)) or bool(_pr_flags.get("npc_hostile_yinjiuniang", false))
			var yin_in_e: bool = bool(_pr_flags.get("yinjiuniang_recruited", false)) or _is_unit_in_party_or_reserve("yinjiuniang")
			var hint_s := ""
			if not hua_in_e and not hua_dead_e and not hua_hostile_e:
				if not yin_in_e and not yin_dead_e and not yin_hostile_e:
					hint_s = "可从下方替补席一键编入，或赴青溪渡醉月客栈结交「花三爷」、烟雨画舫渡招揽「殷九娘」。"
				else:
					hint_s = "可从下方替补席一键编入，或前往青溪渡醉月客栈一楼窗角结交「花三爷」。"
			elif not yin_in_e and not yin_dead_e and not yin_hostile_e:
				hint_s = "可从下方替补席一键调回出战，或前往烟雨画舫渡西水街结交「殷九娘」入队。"
			else:
				hint_s = "可从下方替补席一键调回出战，或保持精简人数独行江湖。"
			var es := _make_label(hint_s, 11, Color(0.52, 0.64, 0.66), _font_body)
			es.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			es.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ev.add_child(es)

	# ── SECTION 2: Reserve Bench (Resting in Zuiyue Inn 1F) ──
	body_v.add_child(_make_hsep(COL_BORDER_SUBTLE))
	body_v.add_child(_make_label("替补休整席（醉月客栈一楼饮茶候命 · 5 人满编时可与 4 席出战自由轮换）", 13, COL_TXT_GOLD, _font_body))

	if _pr_reserve_party.is_empty():
		var none_p := PanelContainer.new()
		none_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(Color(0.025, 0.048, 0.060, 0.78), COL_BORDER_SUBTLE, false))
		body_v.add_child(none_p)
		var nt := "当前无替补休整同伴。将任意非主角同伴移入替补，或招募第 5 位侠客后，替补侠客会现身醉月客栈一楼饮茶候命。"
		none_p.add_child(_make_label(nt, 12, COL_TXT_MUTED, _font_body))
	else:
		var res_v := VBoxContainer.new()
		res_v.add_theme_constant_override("separation", 6)
		body_v.add_child(res_v)
		for ru in _pr_reserve_party:
			if ru == null or not is_instance_valid(ru):
				continue
			var ruid := String(ru.unit_id)
			var rcard := PanelContainer.new()
			rcard.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(Color(0.032, 0.062, 0.078, 0.94), COL_BORDER_SUBTLE, 1, 4, 10, 7))
			res_v.add_child(rcard)
			var rh := HBoxContainer.new()
			rh.add_theme_constant_override("separation", 10)
			rcard.add_child(rh)
			rh.add_child(_make_portrait_box(ruid, String(ru.display_name), Vector2(48, 48), true))

			var ri_v := VBoxContainer.new()
			ri_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ri_v.add_theme_constant_override("separation", 2)
			rh.add_child(ri_v)
			ri_v.add_child(_make_label("%s  ·  %s（醉月客栈候命）" % [String(ru.display_name), String(ru.title) if not String(ru.title).is_empty() else "江湖侠客"], 13, COL_TXT_MAIN, _font_body))
			var rsk: Dictionary = ru.skills_crpg if (ru.skills_crpg is Dictionary) else {}
			ri_v.add_child(_make_label("气血 %d/%d · 被动【%s】 · 见%d 巧%d 机%d 察%d 威%d" % [
				int(ru.hp), int(ru.max_hp), String(ru.passive_name),
				int(rsk.get("jianshi", 0)), int(rsk.get("qiaoshou", 0)),
				int(rsk.get("jibian", 0)), int(rsk.get("neicha", 0)), int(rsk.get("weishi", 0)),
			], 11, COL_TXT_MUTED, _font_body))

			var cap_ruid := ruid
			if _pr_active_party.size() < 4:
				var join_b := Button.new()
				join_b.text = "编入出战"
				join_b.disabled = _pr_in_battle
				join_b.custom_minimum_size = Vector2(96, 30)
				CRPGWuxiaTheme.style_button(join_b, "jade", _font_body, 12)
				join_b.pressed.connect(func() -> void:
					party_roster_action.emit("to_active", cap_ruid, "")
				)
				rh.add_child(join_b)
			else:
				# Full 4-hero party: offer direct 1-click swap with any non-MC active companion!
				var sw_row := HBoxContainer.new()
				sw_row.add_theme_constant_override("separation", 5)
				rh.add_child(sw_row)
				for au in _pr_active_party:
					if au != null and is_instance_valid(au) and String(au.unit_id) != "shenjuan":
						var sw_b := Button.new()
						sw_b.text = "替换%s" % String(au.display_name).split(" · ")[0]
						sw_b.disabled = _pr_in_battle
						CRPGWuxiaTheme.style_button(sw_b, "gold", _font_body, 11)
						var cap_out := String(au.unit_id)
						sw_b.pressed.connect(func() -> void:
							party_roster_action.emit("swap_in", cap_ruid, cap_out)
						)
						sw_row.add_child(sw_b)

	# ── SECTION 3: Unrecruited Companion Dossiers (Huasanye + Yinjiuniang) ──
	var hua_in_roster: bool = bool(_pr_flags.get("huasanye_recruited", false)) or _is_unit_in_party_or_reserve("huasanye")
	var yin_in_roster: bool = bool(_pr_flags.get("yinjiuniang_recruited", false)) or _is_unit_in_party_or_reserve("yinjiuniang")
	if (not hua_in_roster) or (not yin_in_roster):
		body_v.add_child(_make_hsep(COL_BORDER_SUBTLE))
		body_v.add_child(_make_label("未入伙江湖同伴线索（全章共 5 位可编队侠客）", 13, COL_TXT_GOLD, _font_body))

	if not hua_in_roster:
		var hua_dead_r: bool = bool(_pr_flags.get("npc_dead_huasanye", false))
		var hua_hostile_r: bool = bool(_pr_flags.get("npc_hostile_huasanye", false))
		var clue_p := PanelContainer.new()
		var h_bg := Color(0.036, 0.056, 0.066, 0.88) if hua_dead_r else (
			Color(0.165, 0.048, 0.052, 0.94) if hua_hostile_r else Color(0.050, 0.088, 0.098, 0.90)
		)
		var h_br := COL_BORDER_SUBTLE if hua_dead_r else (COL_BORDER_CRIMSON if hua_hostile_r else COL_BORDER_GOLD)
		clue_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(h_bg, h_br, 2 if hua_hostile_r else 1, 4, 10, 7))
		body_v.add_child(clue_p)
		var ch_h := HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 10)
		clue_p.add_child(ch_h)
		ch_h.add_child(_make_portrait_box("huasanye", "花三爷", Vector2(46, 46), true))
		var cl_v := VBoxContainer.new()
		cl_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch_h.add_child(cl_v)
		if hua_dead_r:
			cl_v.add_child(_make_label("故人已陨：花三爷 · 江南神偷百晓生（已身亡）", 13, COL_TXT_MUTED, _font_body))
			cl_v.add_child(_make_label("花三爷已于青溪渡陨落，无法再入伙；搜刮其遗留的《花三爷江湖袖珍密录》仍可延续暗流线索。", 11, COL_TXT_MUTED, _font_body))
		elif hua_hostile_r:
			cl_v.add_child(_make_label("反目警示：花三爷 · 江南神偷百晓生（已反目 · 不可常规招募）", 13, COL_TXT_DANGER, _font_body))
			var hw_lbl := _make_label("警示：花三爷已因正面冲突与你彻底反目，不再接受常规银两或话术招揽！须先平息宿怨，或在交锋中击败夺取其袖珍密录续查暗线。", 11, COL_TXT_WARN, _font_body)
			hw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl_v.add_child(hw_lbl)
		else:
			cl_v.add_child(_make_label("可招募同伴线索：花三爷 · 江南神偷百晓生（未入伙）", 13, COL_TXT_GOLD, _font_body))
			var hn_lbl := _make_label("去向：青溪渡 · 醉月客栈一楼窗角喝茶观风。携带【机变 5】话术或 25 两碎银即可邀其入伙（基础巧手 9 / 机变 8，佩初始奇物实机 13 / 13 · 千机暗器）。", 11, COL_TXT_MUTED, _font_body)
			hn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl_v.add_child(hn_lbl)

	if not yin_in_roster:
		var yin_dead_r: bool = bool(_pr_flags.get("npc_dead_yinjiuniang_npc", false)) or bool(_pr_flags.get("npc_dead_yinjiuniang", false))
		var yin_hostile_r: bool = bool(_pr_flags.get("npc_hostile_yinjiuniang_npc", false)) or bool(_pr_flags.get("npc_hostile_yinjiuniang", false))
		var yin_p := PanelContainer.new()
		var y_bg := Color(0.036, 0.056, 0.066, 0.88) if yin_dead_r else (
			Color(0.165, 0.048, 0.052, 0.94) if yin_hostile_r else Color(0.044, 0.088, 0.102, 0.92)
		)
		var y_br := COL_BORDER_SUBTLE if yin_dead_r else (COL_BORDER_CRIMSON if yin_hostile_r else COL_BORDER_JADE)
		yin_p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(y_bg, y_br, 2 if yin_hostile_r else 1, 4, 10, 7))
		body_v.add_child(yin_p)
		var yh_h := HBoxContainer.new()
		yh_h.add_theme_constant_override("separation", 10)
		yin_p.add_child(yh_h)
		yh_h.add_child(_make_portrait_box("yinjiuniang", "殷九娘", Vector2(46, 46), true))
		var yl_v := VBoxContainer.new()
		yl_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		yh_h.add_child(yl_v)
		if yin_dead_r:
			yl_v.add_child(_make_label("故人已陨：殷九娘 · 血衣楼叛出暗影刺客（已身亡）", 13, COL_TXT_MUTED, _font_body))
			yl_v.add_child(_make_label("殷九娘已于烟雨画舫渡陨落，无法再入伙；搜刮其遗留的暗刺手记仍可补全血衣楼情报。", 11, COL_TXT_MUTED, _font_body))
		elif yin_hostile_r:
			yl_v.add_child(_make_label("反目警示：殷九娘 · 血衣楼叛出暗影刺客（已反目 · 戒备敌对）", 13, COL_TXT_DANGER, _font_body))
			var yw_lbl := _make_label("警示：殷九娘已因冲突转为敌对戒备，须化解敌意或先查清血衣楼生死契因果。", 11, COL_TXT_WARN, _font_body)
			yw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			yl_v.add_child(yw_lbl)
		else:
			yl_v.add_child(_make_label("可招募同伴线索：殷九娘 · 血衣楼叛出暗影刺客（未入伙）", 13, COL_TXT_JADE, _font_body))
			var yn_lbl := _make_label("去向：烟雨画舫渡西水街（[M] 直达）。焚毁生死契、【威势 7 / 机变 6】或斩血刃厉七皆可收编（巧手 7 / 内察 7 · 影刃追魂）。", 11, COL_TXT_MUTED, _font_body)
			yn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			yl_v.add_child(yn_lbl)


# ======================== INTERNAL UI BUILDER HELPERS ========================
func _create_modal_shell(min_sz: Vector2, border_col: Color) -> PanelContainer:
	_clear_children(_modal_center)
	var vp_sz: Vector2 = _get_safe_viewport_size()
	var clamped_sz := Vector2(minf(min_sz.x, vp_sz.x - 40.0), minf(min_sz.y, vp_sz.y - 40.0))

	var p := PanelContainer.new()
	p.custom_minimum_size = clamped_sz
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(COL_BG_MAIN, border_col, 2, 6, 14, 12))
	_modal_center.add_child(p)
	_modal_panel = p
	return p


func _make_modal_header(title: String, right_info: String, on_close: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var t_lbl := _make_label(title, 20, COL_TXT_GOLD, _font_brush if _font_brush != null else _font_body)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t_lbl)
	if not right_info.is_empty():
		h.add_child(_make_label(right_info, 13, COL_TXT_JADE, _font_body))
	var xbtn := Button.new()
	xbtn.text = "关闭 [Esc]"
	xbtn.custom_minimum_size = Vector2(88, 28)
	CRPGWuxiaTheme.style_button(xbtn, "ink", _font_body, 12)
	xbtn.pressed.connect(on_close)
	h.add_child(xbtn)
	return h


func _make_label(txt: String, sz: int, col: Color, font: Font) -> Label:
	var lb := Label.new()
	lb.text = txt
	if font != null:
		lb.add_theme_font_override("font", font)
	lb.add_theme_font_size_override("font_size", sz)
	lb.add_theme_color_override("font_color", col)
	return lb


func _make_hsep(col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = col
	return r


func _make_portrait_box(unit_id: String, fallback_name: String, sz: Vector2, prefer_avatar: bool = false) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = sz
	box.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_recessed_socket(COL_BG_MAIN, COL_BORDER_GOLD, false))
	var tex: Texture2D = _load_portrait(unit_id, prefer_avatar)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(tr)
	else:
		var ch: String = fallback_name.substr(0, 1) if not fallback_name.is_empty() else "侠"
		var fb := _make_label(ch, 26, COL_TXT_GOLD, _font_brush if _font_brush != null else _font_body)
		fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(fb)
	return box


func _load_portrait(unit_id: String, prefer_avatar: bool = false) -> Texture2D:
	if unit_id.is_empty():
		return null
	var cache_key := ("av:" if prefer_avatar else "bs:") + unit_id
	if _portraits.has(cache_key):
		return _portraits[cache_key] as Texture2D
	var candidates: Array[String] = []
	if prefer_avatar:
		candidates = [
			"res://assets/characters/portraits/%s_avatar.png" % unit_id,
			"res://assets/characters/portraits/%s_bust.png" % unit_id,
		]
	else:
		candidates = [
			"res://assets/characters/portraits/%s_bust.png" % unit_id,
			"res://assets/characters/portraits/%s_avatar.png" % unit_id,
		]
	if unit_id.begins_with("guard_") or unit_id in ["inn2f_bodyguard", "cellar_alchemist", "yanyu_salt_enforcer", "watergate_guard"]:
		candidates.append("res://assets/characters/portraits/salt_bandit_%s.png" % ("avatar" if prefer_avatar else "bust"))
		candidates.append("res://assets/characters/portraits/salt_bandit_%s.png" % ("bust" if prefer_avatar else "avatar"))
	elif unit_id in ["inn2f_spy", "cellar_crossbow", "xueyi_blade", "yanyu_boat_archer"]:
		candidates.append("res://assets/characters/portraits/spy_archer_%s.png" % ("avatar" if prefer_avatar else "bust"))
		candidates.append("res://assets/characters/portraits/spy_archer_%s.png" % ("bust" if prefer_avatar else "avatar"))
	elif unit_id == "watergate_alchemist":
		candidates.append("res://assets/characters/portraits/qian_suanpan_%s.png" % ("avatar" if prefer_avatar else "bust"))
		candidates.append("res://assets/characters/portraits/qian_suanpan_%s.png" % ("bust" if prefer_avatar else "avatar"))
	elif unit_id == "street_waiter":
		candidates.append("res://assets/characters/portraits/waiter_xiaoer_%s.png" % ("avatar" if prefer_avatar else "bust"))
		candidates.append("res://assets/characters/portraits/waiter_xiaoer_%s.png" % ("bust" if prefer_avatar else "avatar"))
	elif unit_id.ends_with("_npc"):
		var base_uid := unit_id.substr(0, unit_id.length() - 4)
		candidates.append("res://assets/characters/portraits/%s_%s.png" % [base_uid, "avatar" if prefer_avatar else "bust"])
		candidates.append("res://assets/characters/portraits/%s_%s.png" % [base_uid, "bust" if prefer_avatar else "avatar"])
	for p: String in candidates:
		if ResourceLoader.exists(p):
			var tex := load(p) as Texture2D
			if tex != null:
				_portraits[cache_key] = tex
				return tex
	_portraits[cache_key] = null
	return null


func _get_item_border_color(item: Dictionary) -> Color:
	var rarity: String = String(item.get("rarity", "common"))
	match rarity:
		"quest":
			return COL_BORDER_CRIMSON
		"rare":
			return COL_BORDER_GOLD
		"uncommon":
			return COL_BORDER_JADE
		_:
			return COL_BORDER_SUBTLE


func _resolve_item_icon_key(item: Dictionary) -> String:
	if bool(item.get("is_silver", false)):
		return "silver"
	var iid: String = String(item.get("id", "")).to_lower()
	var cat: String = String(item.get("category", item.get("slot", ""))).to_lower()
	if iid == "_silver" or iid.find("silver") >= 0 and cat != "weapon" and cat != "trinket":
		return "silver"
	match iid:
		"wpn_coroner_blade", "wpn_willow_blade":
			return "blade"
		"wpn_broken_greatsword", "wpn_ghost_saber":
			return "heavy_blade"
		"wpn_silver_needle_case", "wpn_fish_fillet_knife", "wpn_iron_crossbow", "wpn_iron_fan":
			return "dagger"
		"wpn_bamboo_staff":
			return "sword"
		"trk_hanya_scroll", "trk_herb_tome":
			return "manual"
		"con_jinchuang", "con_antidote_powder":
			return "medicine"
		"con_yulu_pill":
			return "pill"
		"con_aged_wine", "con_huadiao":
			return "wine"
		"con_songluo_tea", "misc_tea_brick":
			return "tea"
		"con_soup_bun", "con_osmanthus_cake", "con_qingxi_noodle", "misc_fresh_carp":
			return "food"
		"con_thunder_bomb":
			return "bomb"
		"con_poison_dart":
			return "caltrops"
		"con_smoke_bomb":
			return "smoke"
		"tool_lockpick":
			return "lockpick"
		"key_salt_cellar", "key_herb_cellar":
			return "key"
		"clue_shen_token":
			return "token"
		"clue_salt_permit":
			return "clue"
		"clue_sleep_herb":
			return "herb"
		"misc_silver_ingot":
			return "silver"
		"misc_silk_bolt":
			return "fabric"
		"misc_jade_hairpin":
			return "trinket"

	if iid.begins_with("key_"):
		return "key"
	if iid.find("token") >= 0:
		return "token"
	if iid.find("herb") >= 0:
		return "herb"
	if iid.find("wine") >= 0:
		return "wine"
	if iid.find("tea") >= 0:
		return "tea"
	if iid.find("pill") >= 0:
		return "pill"
	if iid.find("bomb") >= 0:
		return "bomb"
	if iid.find("smoke") >= 0:
		return "smoke"
	if iid.find("sword") >= 0:
		return "sword"
	if iid.find("blade") >= 0 or iid.find("saber") >= 0:
		return "blade"
	if iid.find("dagger") >= 0 or iid.find("knife") >= 0:
		return "dagger"
	if iid.find("lockpick") >= 0:
		return "lockpick"
	if iid.find("silk") >= 0 or iid.find("fabric") >= 0:
		return "fabric"

	match cat:
		"weapon":
			return "blade"
		"armor":
			return "armor"
		"boots":
			return "boots"
		"trinket":
			return "manual" if not String(item.get("book_text", "")).is_empty() else "trinket"
		"consumable":
			return "medicine"
		"throwable":
			return "caltrops"
		"tool":
			return "lockpick"
		"clue":
			return "clue"
		_:
			return "misc"


func _get_item_icon(item: Dictionary, items_db = null) -> Texture2D:
	var iid: String = String(item.get("id", ""))
	var path: String = ""
	if items_db != null and not iid.is_empty() and items_db.has_method("get_item_icon_path"):
		path = String(items_db.get_item_icon_path(iid))
	if path.is_empty() or not ResourceLoader.exists(path):
		var key: String = _resolve_item_icon_key(item)
		path = "res://assets/ui/item_icons/%s.png" % key
	if _item_icons.has(path):
		return _item_icons[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_item_icons[path] = tex
		return tex
	var fb_path: String = "res://assets/ui/item_icons/misc.png"
	if _item_icons.has(fb_path):
		return _item_icons[fb_path] as Texture2D
	if ResourceLoader.exists(fb_path):
		var fb_tex := load(fb_path) as Texture2D
		_item_icons[fb_path] = fb_tex
		return fb_tex
	_item_icons[path] = null
	return null


func _make_item_icon_box(item: Dictionary, px: int, border_col: Color, items_db = null, alpha_tint: float = 1.0) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(px, px)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.018, 0.038, 0.052, 0.98)
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.content_margin_left = 2
	st.content_margin_right = 2
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", st)
	var tex: Texture2D = _get_item_icon(item, items_db)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if alpha_tint < 0.99:
			tr.modulate = Color(0.85, 0.92, 0.94, alpha_tint)
		box.add_child(tr)
	return box


func _get_safe_viewport_size() -> Vector2:
	if is_inside_tree():
		var vr: Rect2 = get_viewport_rect()
		if vr.size.x > 100.0 and vr.size.y > 100.0:
			return vr.size
	return Vector2(1280.0, 720.0)


func _clear_children(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


# ======================== 11. M6-5 SAVE / LOAD & AUDIO PANEL ([K]) ========================
func toggle_save_load(slots: Array[Dictionary], in_battle: bool = false, audio_state: Dictionary = {}, blocked_hdr: String = "") -> void:
	if _active_mode == "save_load":
		close_all_modals()
		return
	open_save_load(slots, in_battle, audio_state, "", COL_TXT_JADE, blocked_hdr)


func open_save_load(slots: Array[Dictionary], in_battle: bool = false, audio_state: Dictionary = {}, status_msg: String = "", status_col: Color = COL_TXT_JADE, blocked_hdr: String = "") -> void:
	_sl_slots = slots
	_sl_in_battle = in_battle
	_sl_blocked_hdr = blocked_hdr
	_sl_audio_state = audio_state.duplicate(true)
	if not status_msg.is_empty():
		_sl_status_msg = status_msg
		_sl_status_col = status_col
	elif _active_mode != "save_load":
		_sl_status_msg = ""
	_set_modal_active("save_load", 0.64)
	_rebuild_save_load_modal()


func _rebuild_save_load_modal() -> void:
	var panel := _create_modal_shell(Vector2(860, 464), COL_BORDER_GOLD)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	var sub_hdr := (_sl_blocked_hdr if not _sl_blocked_hdr.is_empty() else "交战中仅支持读档 · 脱战后可存入") if _sl_in_battle else "双份护档防损 · [F5] 速记 / [F9] 回溯"
	root_v.add_child(_make_modal_header("江湖纪档 · 存读与丝竹", sub_hdr, close_all_modals))
	root_v.add_child(_make_hsep(COL_BORDER_GOLD))

	# ── Audio Director quick controls bar (M6-6) ──
	var audio_bar := PanelContainer.new()
	audio_bar.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(COL_BG_INNER, COL_BORDER_SUBTLE, 1, 4, 14, 8))
	root_v.add_child(audio_bar)
	var ahb := HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 10)
	ahb.alignment = BoxContainer.ALIGNMENT_CENTER
	audio_bar.add_child(ahb)

	var bgm_title := String(_sl_audio_state.get("bgm_title", "青溪晨雾 · 江南丝竹"))
	var bgm_muted := bool(_sl_audio_state.get("bgm_muted", false))
	var amb_muted := bool(_sl_audio_state.get("ambience_muted", false))
	var vol_pct := int(round(float(_sl_audio_state.get("master_volume", 0.85)) * 100.0))
	var track_lbl := _make_label("当前曲目：%s   |   主音量 %d%%" % [bgm_title, vol_pct], 13, COL_TXT_GOLD, _font_body)
	track_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ahb.add_child(track_lbl)

	var bgm_btn := Button.new()
	bgm_btn.text = "丝竹 BGM：已静音" if bgm_muted else "丝竹 BGM：开启"
	CRPGWuxiaTheme.style_button(bgm_btn, "ink" if bgm_muted else "jade", _font_body, 12)
	bgm_btn.pressed.connect(func() -> void:
		audio_setting_changed.emit("bgm_muted", not bgm_muted)
	)
	ahb.add_child(bgm_btn)

	var amb_btn := Button.new()
	amb_btn.text = "空间环境音：已静音" if amb_muted else "空间环境音：开启"
	CRPGWuxiaTheme.style_button(amb_btn, "ink" if amb_muted else "jade", _font_body, 12)
	amb_btn.pressed.connect(func() -> void:
		audio_setting_changed.emit("ambience_muted", not amb_muted)
	)
	ahb.add_child(amb_btn)

	var vol_dn := Button.new()
	vol_dn.text = "音量 -"
	CRPGWuxiaTheme.style_button(vol_dn, "ink", _font_body, 12)
	vol_dn.pressed.connect(func() -> void:
		audio_setting_changed.emit("master_volume", clampf(float(_sl_audio_state.get("master_volume", 0.85)) - 0.15, 0.0, 1.0))
	)
	ahb.add_child(vol_dn)

	var vol_up := Button.new()
	vol_up.text = "音量 +"
	CRPGWuxiaTheme.style_button(vol_up, "gold", _font_body, 12)
	vol_up.pressed.connect(func() -> void:
		audio_setting_changed.emit("master_volume", clampf(float(_sl_audio_state.get("master_volume", 0.85)) + 0.15, 0.0, 1.0))
	)
	ahb.add_child(vol_up)

	# ── 5 Save Slots List ──
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_child(sc)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 7)
	sc.add_child(list_v)

	for s_v in _sl_slots:
		var s: Dictionary = s_v as Dictionary
		var sid := String(s.get("slot_id", "slot_1"))
		var exists := bool(s.get("exists", false))
		var is_auto := (sid == "autosave")
		var err_s := String(s.get("error", ""))

		var card := PanelContainer.new()
		var br_c := COL_BORDER_GOLD if (exists and not is_auto) else (COL_BORDER_JADE if (exists and is_auto) else COL_BORDER_SUBTLE)
		card.add_theme_stylebox_override("panel", CRPGWuxiaTheme.make_panel(
			Color(0.056, 0.098, 0.118, 0.96) if exists else Color(0.032, 0.056, 0.070, 0.92),
			br_c, 1, 4, 12, 9
		))
		list_v.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(row)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		row.add_child(info_v)

		var hdr_line := HBoxContainer.new()
		hdr_line.add_theme_constant_override("separation", 8)
		info_v.add_child(hdr_line)
		hdr_line.add_child(_make_label(String(s.get("title", sid)), 14, COL_TXT_GOLD if exists else COL_TXT_MUTED, _font_body))
		if exists:
			var time_s := String(s.get("saved_at", ""))
			if bool(s.get("used_backup", false)):
				time_s += "（自 .bak 容灾恢复）"
			hdr_line.add_child(_make_label(time_s, 11, COL_TXT_JADE, _font_body))
		elif not err_s.is_empty():
			hdr_line.add_child(_make_label("损坏：%s" % err_s, 11, COL_TXT_DANGER, _font_body))
		else:
			hdr_line.add_child(_make_label("尚未写入纪档", 11, COL_TXT_MUTED, _font_body))

		if exists:
			var time_tag := "暮夜" if bool(s.get("dusk", false)) else "昼间"
			var detail_txt := "%s（%s） · 主线【%s】 · 出战 %d 人 / 替补 %d 人 · 碎银 %d 两" % [
				String(s.get("location", "青溪渡")),
				time_tag,
				String(s.get("quest_stage", "浮尸惊渡")),
				int(s.get("party_count", 3)),
				int(s.get("reserve_count", 0)),
				int(s.get("silver", 0)),
			]
			info_v.add_child(_make_label(detail_txt, 12, COL_TXT_MAIN, _font_body))
		else:
			info_v.add_child(_make_label("保存当前剧情进度、行囊装备、4人/替补编队、任务卷宗、敌我生死与箱匣状态。", 11, COL_TXT_MUTED, _font_body))

		var cap_sid := sid
		if not is_auto:
			var save_btn := Button.new()
			save_btn.text = "覆盖存档" if exists else "存入此槽"
			save_btn.custom_minimum_size = Vector2(92, 34)
			save_btn.disabled = _sl_in_battle
			CRPGWuxiaTheme.style_button(save_btn, "gold", _font_body, 12)
			save_btn.pressed.connect(func() -> void:
				save_load_action.emit("save", cap_sid)
			)
			row.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.text = "读取纪档"
		load_btn.custom_minimum_size = Vector2(92, 34)
		load_btn.disabled = not exists
		CRPGWuxiaTheme.style_button(load_btn, "jade" if exists else "ink", _font_body, 12)
		load_btn.pressed.connect(func() -> void:
			save_load_action.emit("load", cap_sid)
		)
		row.add_child(load_btn)

		if exists and not is_auto:
			var del_btn := Button.new()
			del_btn.text = "删除"
			del_btn.custom_minimum_size = Vector2(60, 34)
			CRPGWuxiaTheme.style_button(del_btn, "crimson", _font_body, 12)
			del_btn.pressed.connect(func() -> void:
				save_load_action.emit("delete", cap_sid)
			)
			row.add_child(del_btn)

	if not _sl_status_msg.is_empty():
		root_v.add_child(_make_label(_sl_status_msg, 12, _sl_status_col, _font_body))

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	root_v.add_child(foot)

	var qsave_btn := Button.new()
	qsave_btn.text = "快速存档 [F5]"
	qsave_btn.disabled = _sl_in_battle
	CRPGWuxiaTheme.style_button(qsave_btn, "gold", _font_body, 12)
	qsave_btn.pressed.connect(func() -> void:
		save_load_action.emit("save", "quicksave")
	)
	foot.add_child(qsave_btn)

	var close_btn := Button.new()
	close_btn.text = "返回江湖 [Esc]"
	CRPGWuxiaTheme.style_button(close_btn, "ink", _font_body, 12)
	close_btn.pressed.connect(close_all_modals)
	foot.add_child(close_btn)
