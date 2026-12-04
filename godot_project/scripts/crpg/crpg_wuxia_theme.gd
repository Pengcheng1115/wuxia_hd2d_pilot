extends RefCounted
class_name CRPGWuxiaTheme

## 统一古风武侠 CRPG UI 主题工具库 — M4-B 正式实装方案 B2「玄铁冰裂玉匣」实体器物风
## 配色哲学：冷锻玄铁深墨青底(#0B1318) + 玄铁高光银青双边(#8FB2B5/#4E6E74) + 鎏银冷金点缀(#D4C295) + 翡翠玉菱(#42CFA8)

## Art polish ("less AI"): flat ink panels with one hairline border, no glow, no nested bevels.
## Muted slate-teal keeps the B2 palette; warm bronze marks only what is current or selected.
const FLAT_INK_BG := Color(0.047, 0.060, 0.066, 0.88)
const FLAT_LINE := Color(0.40, 0.47, 0.47, 0.50)
const FLAT_BRONZE := Color(0.80, 0.67, 0.43, 0.90)


static func make_flat_panel(variant: String, pad_h: int, pad_v: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = FLAT_INK_BG
	st.border_color = FLAT_LINE
	match variant:
		"gold":
			st.border_color = FLAT_BRONZE
		"crimson":
			st.bg_color = Color(0.34, 0.095, 0.085, 0.94)
			st.border_color = Color(0.66, 0.46, 0.34, 0.80)
		"socket":
			st.bg_color = Color(0.028, 0.036, 0.040, 0.82)
			st.border_color = Color(0.30, 0.35, 0.35, 0.45)
		"socket_sel":
			st.bg_color = Color(0.085, 0.080, 0.066, 0.92)
			st.border_color = FLAT_BRONZE
	st.set_border_width_all(1)
	st.set_corner_radius_all(2)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	st.shadow_size = 3 if not variant.begins_with("socket") else 0
	st.shadow_offset = Vector2(0, 2)
	return st


static func make_b2_artifact_panel(variant: String = "iron", pad_h: int = 12, pad_v: int = 7) -> StyleBox:
	if WuxiaChineseBuildingKit.ART_POLISH:
		return make_flat_panel(variant if variant in ["gold", "crimson", "socket", "socket_sel"] else "iron", maxi(pad_h, 8), maxi(pad_v, 6))
	var key := "panel_iron"
	match variant:
		"gold":
			key = "panel_gold"
		"crimson":
			key = "panel_crimson"
		"socket":
			key = "socket"
		"socket_sel":
			key = "socket_sel"
		_:
			key = "panel_iron"
	var tex := _load_png_direct("res://assets/ui/b2_icons/b2_%s_9p.png" % key)
	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		var mg: float = 10.0 if key.begins_with("socket") else 12.0
		st.texture_margin_left = mg
		st.texture_margin_right = mg
		st.texture_margin_top = mg
		st.texture_margin_bottom = mg
		st.content_margin_left = maxi(pad_h, 10)
		st.content_margin_right = maxi(pad_h, 10)
		st.content_margin_top = maxi(pad_v, 9)
		st.content_margin_bottom = maxi(pad_v, 8)
		st.draw_center = true
		return st
	return make_panel(Color(0.043, 0.075, 0.094, 0.94), Color(0.56, 0.70, 0.71, 0.92), 2, 4, pad_h, pad_v)


static func make_panel(bg: Color = Color(0.043, 0.075, 0.094, 0.94), border: Color = Color(0.56, 0.70, 0.71, 0.92), bw: int = 2, radius: int = 4, pad_h: int = 10, pad_v: int = 7) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.border_width_left = bw
	st.border_width_right = bw
	st.border_width_top = bw + 1
	st.border_width_bottom = bw
	st.set_corner_radius_all(radius)
	st.corner_detail = 2 # Crisp B2 octagonal chamfered artifact bevel!
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	st.shadow_color = Color(0.008, 0.02, 0.028, 0.56)
	st.shadow_size = 7
	st.shadow_offset = Vector2(0, 3)
	return st


static func make_recessed_socket(bg: Color = Color(0.027, 0.055, 0.071, 0.96), border: Color = Color(0.30, 0.43, 0.46, 0.92), selected: bool = false) -> StyleBox:
	if WuxiaChineseBuildingKit.ART_POLISH:
		return make_flat_panel("socket_sel" if selected else "socket", 4, 4)
	var tex := _load_png_direct("res://assets/ui/b2_icons/b2_%s_9p.png" % ("socket_sel" if selected else "socket"))
	if tex != null:
		var st_t := StyleBoxTexture.new()
		st_t.texture = tex
		st_t.texture_margin_left = 14.0
		st_t.texture_margin_right = 14.0
		st_t.texture_margin_top = 14.0
		st_t.texture_margin_bottom = 14.0
		st_t.content_margin_left = 5
		st_t.content_margin_right = 5
		st_t.content_margin_top = 5
		st_t.content_margin_bottom = 5
		return st_t
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(0.95, 0.84, 0.56, 0.98) if selected else border
	st.border_width_left = 2 if selected else 1
	st.border_width_right = 2 if selected else 1
	st.border_width_top = 2
	st.border_width_bottom = 2 if selected else 1
	st.set_corner_radius_all(4)
	st.corner_detail = 2
	st.content_margin_left = 4
	st.content_margin_right = 4
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.45) if not selected else Color(0.95, 0.72, 0.28, 0.25)
	st.shadow_size = 4 if selected else 2
	return st


static func style_button(btn: Button, variant: String = "ink", font: Font = null, font_size: int = 13) -> void:
	if font:
		btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", font_size)

	var bg_n: Color
	var br_n: Color
	var fg_n: Color = Color(0.93, 0.96, 0.96)
	match variant:
		"gold":
			bg_n = Color(0.095, 0.175, 0.195, 0.96)
			br_n = Color(0.95, 0.84, 0.56, 0.98)
			fg_n = Color(1.0, 0.96, 0.82)
		"jade":
			bg_n = Color(0.055, 0.135, 0.145, 0.94)
			br_n = Color(0.26, 0.81, 0.66, 0.92)
			fg_n = Color(0.76, 0.98, 0.92)
		"crimson":
			bg_n = Color(0.46, 0.14, 0.13, 0.96)
			br_n = Color(0.83, 0.76, 0.58, 0.96)
			fg_n = Color(1.0, 0.96, 0.90)
		_:
			bg_n = Color(0.035, 0.068, 0.086, 0.95)
			br_n = Color(0.31, 0.44, 0.47, 0.90)

	var st_n := make_panel(bg_n, br_n, 1, 4, 8, 5)
	st_n.shadow_size = 2
	var st_h := make_panel(bg_n.lightened(0.14), Color(0.83, 0.76, 0.58, 0.98), 2, 4, 8, 5)
	var st_p := make_panel(bg_n.darkened(0.14), br_n, 2, 4, 8, 5)
	if WuxiaChineseBuildingKit.ART_POLISH:
		# Flat hairline buttons: muted fill, 1px line, bronze line on hover; no glow or thick bevel.
		var flat_bg: Color = FLAT_INK_BG
		var flat_br: Color = FLAT_LINE
		if variant == "crimson":
			flat_bg = Color(0.34, 0.095, 0.085, 0.94)
			flat_br = Color(0.66, 0.46, 0.34, 0.80)
		elif variant == "gold" or variant == "jade":
			flat_br = Color(0.52, 0.56, 0.54, 0.65)
		st_n = make_panel(flat_bg, flat_br, 1, 2, 8, 5)
		st_n.border_width_top = 1
		st_n.shadow_size = 0
		st_h = make_panel(flat_bg.lightened(0.08), FLAT_BRONZE, 1, 2, 8, 5)
		st_h.border_width_top = 1
		st_h.shadow_size = 0
		st_p = make_panel(flat_bg.darkened(0.12), FLAT_BRONZE, 1, 2, 8, 5)
		st_p.border_width_top = 1
		st_p.shadow_size = 0
		fg_n = Color(0.90, 0.90, 0.86)
	var st_d := make_panel(Color(0.03, 0.05, 0.06, 0.68), Color(0.18, 0.26, 0.28, 0.50), 1, 4, 8, 5)
	st_d.shadow_size = 0

	btn.add_theme_stylebox_override("normal", st_n)
	btn.add_theme_stylebox_override("hover", st_h)
	btn.add_theme_stylebox_override("pressed", st_p)
	btn.add_theme_stylebox_override("disabled", st_d)
	btn.add_theme_stylebox_override("focus", st_h)

	btn.add_theme_color_override("font_color", fg_n)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.88, 0.68))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.50, 0.52))


static func style_qi_bar(bar: ProgressBar, font: Font = null) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.052, 0.072, 0.98)
	bg.border_color = Color(0.36, 0.52, 0.56, 0.94)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.09, 0.34, 0.44, 0.96)
	fg.border_color = Color(0.52, 0.88, 0.94, 0.94)
	fg.set_border_width_all(1)
	fg.set_corner_radius_all(2)
	if WuxiaChineseBuildingKit.ART_POLISH:
		bg.border_color = Color(0.30, 0.35, 0.35, 0.55)
		bg.set_corner_radius_all(1)
		fg.bg_color = Color(0.20, 0.42, 0.46, 0.95)
		fg.border_width_left = 0
		fg.border_width_right = 0
		fg.border_width_top = 0
		fg.border_width_bottom = 0
		fg.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	if font:
		bar.add_theme_font_override("font", font)
	bar.add_theme_font_size_override("font_size", 12)
	bar.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	bar.add_theme_color_override("font_outline_color", Color(0.01, 0.025, 0.04, 1.0))
	bar.add_theme_constant_override("outline_size", 4)


static var _b2_tex_cache: Dictionary = {}


static func _load_png_direct(res_path: String) -> Texture2D:
	if _b2_tex_cache.has(res_path):
		return _b2_tex_cache[res_path] as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var im := Image.load_from_file(abs_p)
		if im != null and not im.is_empty():
			var tex := ImageTexture.create_from_image(im)
			_b2_tex_cache[res_path] = tex
			return tex
	if ResourceLoader.exists(res_path):
		var t := load(res_path) as Texture2D
		if t != null:
			_b2_tex_cache[res_path] = t
			return t
	return null


## Art polish: one calligraphy glyph per move, drawn as a seal, in place of the glossy badge icons.
const SKILL_GLYPHS := {
	"bengshan_palm": "掌", "caltrop_snare": "蒺", "counter_stance": "撩", "duanmai_slash": "斩",
	"fan_dart": "扇", "hanya_execute": "决", "ice_needle": "冰", "iron_fan_break": "镖",
	"poison_mist": "毒", "qinggong_leap": "跃", "shove_strike": "推", "silver_needle_ap": "针",
	"smoke_vanish": "遁", "sneak_backstab": "刺", "throw_wine": "泼", "willow_gust": "柳",
	"wind_thrust": "风", "yang_flame_sword": "炎", "yin_cold_venom_dagger": "匕",
	"yin_phantom_step": "步", "yin_shadow_slash": "影", "yin_throat_execute": "喉",
	"parry_wait": "守", "tactical_guard_qi": "凝", "tactical_heal_salve": "药", "tactical_wine_flask": "酒",
}


static func skill_glyph(move_id: String, move_name: String) -> String:
	if SKILL_GLYPHS.has(move_id):
		return String(SKILL_GLYPHS[move_id])
	return move_name.substr(0, 1) if move_name != "" else "招"


static var _flat_diamond_cache: Dictionary = {}


static func make_flat_diamond_texture(state: String, size_px: int = 20) -> ImageTexture:
	# Flat lozenge: solid muted fill when lit, hairline outline when empty, bronze when previewed. No gloss.
	var key := "%s_%d" % [state, size_px]
	if _flat_diamond_cache.has(key):
		return _flat_diamond_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(size_px - 1) * 0.5
	var r_out := c * 0.82
	var fill := Color(0.42, 0.70, 0.60, 1.0)
	if state == "preview":
		fill = Color(0.82, 0.68, 0.42, 1.0)
	var line := Color(0.46, 0.52, 0.50, 0.85)
	for y in range(size_px):
		for x in range(size_px):
			var d := absf(float(x) - c) + absf(float(y) - c)
			if state == "empty":
				var a := clampf(1.0 - absf(d - (r_out - 0.6)) / 0.9, 0.0, 1.0)
				if a > 0.0:
					img.set_pixel(x, y, Color(line.r, line.g, line.b, line.a * a))
			else:
				var a2 := clampf(r_out - d + 0.5, 0.0, 1.0)
				if a2 > 0.0:
					img.set_pixel(x, y, Color(fill.r, fill.g, fill.b, a2))
	var tex := ImageTexture.create_from_image(img)
	_flat_diamond_cache[key] = tex
	return tex


static func load_b2_ap_orb(state: String) -> Texture2D:
	if WuxiaChineseBuildingKit.ART_POLISH:
		return make_flat_diamond_texture(state, 20)
	var p := "res://assets/ui/b2_icons/ap_diamond_%s.png" % state
	var t := _load_png_direct(p)
	if t != null:
		return t
	if state == "preview":
		return make_jade_orb_preview_texture(24)
	return make_jade_orb_texture(state == "lit", 24)


static func load_b2_skill_icon(move_id: String) -> Texture2D:
	var p := "res://assets/ui/b2_icons/%s.png" % move_id
	return _load_png_direct(p)


static func make_jade_orb_texture(lit: bool, size_px: int = 24) -> ImageTexture:
	var im := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half := float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			if d > 0.96:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var rim := smoothstep(0.76, 0.94, d)
			var spec := maxf(0.0, 1.0 - sqrt((dx + 0.28) * (dx + 0.28) + (dy + 0.32) * (dy + 0.32)) * 1.9)
			var c: Color
			if lit:
				c = Color(0.22, 0.78, 0.58).lerp(Color(0.86, 1.0, 0.92), spec * 0.72)
				c = c.lerp(Color(0.86, 0.72, 0.42), rim * 0.85)
			else:
				c = Color(0.14, 0.16, 0.16).lerp(Color(0.28, 0.30, 0.28), spec * 0.35)
				c = c.lerp(Color(0.42, 0.36, 0.26), rim * 0.70)
			c.a = clampf((0.96 - d) * 14.0, 0.0, 1.0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


static func make_jade_orb_preview_texture(size_px: int = 24) -> ImageTexture:
	var im := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half := float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			if d > 0.96:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var rim := smoothstep(0.72, 0.94, d)
			var spec := maxf(0.0, 1.0 - sqrt((dx + 0.28) * (dx + 0.28) + (dy + 0.32) * (dy + 0.32)) * 1.9)
			var c := Color(0.92, 0.58, 0.18).lerp(Color(1.0, 0.94, 0.72), spec * 0.76)
			c = c.lerp(Color(1.0, 0.86, 0.44), rim * 0.88)
			c.a = clampf((0.96 - d) * 14.0, 0.0, 1.0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)
