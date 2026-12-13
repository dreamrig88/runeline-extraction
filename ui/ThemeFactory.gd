class_name ThemeFactory
extends RefCounted
## Dark Gilded Neo-Chinese Cyberpunk UI Theme builder.

const COL_VOID := Color("0e0b11")
const COL_PANEL := Color("17121e")
const COL_PANEL_ALT := Color("201829")
const COL_GOLD := Color("d4a24c")
const COL_GOLD_BRIGHT := Color("f5cf78")
const COL_CRIMSON := Color("c9384a")
const COL_CRIMSON_DARK := Color("4a1622")
const COL_JADE := Color("46d893")
const COL_CYAN := Color("61c6ff")
const COL_TEXT := Color("f2ead8")
const COL_MUTED := Color("9c90ab")

static func build_theme() -> Theme:
	var theme := Theme.new()
	var font_path := "res://assets/fonts/DeskSansSC.ttf"
	if ResourceLoader.exists(font_path):
		var font: Font = load(font_path)
		theme.default_font = font
	theme.default_font_size = 20

	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color("665c72"))

	theme.set_stylebox("panel", "PanelContainer", make_box(COL_PANEL, COL_GOLD * Color(1, 1, 1, 0.45), 10, 1))
	theme.set_stylebox("normal", "Button", make_box(COL_PANEL_ALT, COL_GOLD * Color(1, 1, 1, 0.72), 10, 2))
	theme.set_stylebox("hover", "Button", make_box(Color("2b2036"), COL_GOLD_BRIGHT, 10, 2))
	theme.set_stylebox("pressed", "Button", make_box(Color("3a2433"), COL_GOLD_BRIGHT, 10, 2))
	theme.set_stylebox("disabled", "Button", make_box(Color("15111a"), Color("3a3145"), 10, 1))
	return theme

static func make_box(bg: Color, border: Color, radius: int = 10, border_w: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func style_primary_button(btn: Button, bg: Color, border: Color) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, border, 12, 2, 10))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.14), border.lightened(0.18), 12, 2, 10))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.12), Color.WHITE, 12, 2, 10))
	btn.add_theme_stylebox_override("disabled", make_box(Color("18131f"), Color("3c3348"), 12, 1, 10))
