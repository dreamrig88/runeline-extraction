class_name ThemeFactory
extends RefCounted
## Point · Line · Plane (点·线·面) Brutalist Architectural Monochrome UI Theme.
## High-clarity obsidian planes, 1px brushed-silver hairlines, stark chalk-white highlights,
## with disciplined surgical crimson (danger/crit) and restrained champagne-gold (relic value).

const COL_VOID := Color("07080b")
const COL_PANEL := Color("0e1015")
const COL_PANEL_ALT := Color("151921")
const COL_SURFACE := Color("1c212c")
const COL_LINE := Color("343b49")
const COL_LINE_BRIGHT := Color("dce4ef")
const COL_WHITE := Color("f2f5f9")
const COL_GOLD := Color("cbb991")        # Restrained champagne-silver gold (relics/value)
const COL_GOLD_BRIGHT := Color("ece0c2") # Stark pale champagne highlight
const COL_CRIMSON := Color("e03e4d")     # Surgical crimson (alert / boss / crit)
const COL_CRIMSON_DARK := Color("3b1218")
const COL_JADE := Color("7ec8b0")        # Desaturated celadon-silver (refining / heal)
const COL_CYAN := Color("9dc4e0")        # Cold platinum-ice (relay / frost / preview)
const COL_TEXT := Color("ebeff5")
const COL_MUTED := Color("848d9e")

static func build_theme() -> Theme:
	var theme := Theme.new()
	var font_path := "res://assets/fonts/DeskSansSC.ttf"
	if ResourceLoader.exists(font_path):
		var font: Font = load(font_path)
		theme.default_font = font
	theme.default_font_size = 15

	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_WHITE)
	theme.set_color("font_pressed_color", "Button", COL_WHITE)
	theme.set_color("font_disabled_color", "Button", Color("4e5563"))

	theme.set_stylebox("panel", "PanelContainer", make_box(COL_PANEL, COL_LINE, 2, 1, 8))
	theme.set_stylebox("normal", "Button", make_box(COL_PANEL_ALT, COL_LINE, 2, 1, 8))
	theme.set_stylebox("hover", "Button", make_box(COL_SURFACE, COL_LINE_BRIGHT, 2, 1, 8))
	theme.set_stylebox("pressed", "Button", make_box(Color("262d3b"), COL_WHITE, 2, 1, 8))
	theme.set_stylebox("disabled", "Button", make_box(Color("0c0e12"), Color("222730"), 2, 1, 8))
	return theme

static func make_box(bg: Color, border: Color, radius: int = 2, border_w: int = 1, pad: int = 8) -> StyleBoxFlat:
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

static func make_hairline_card(bg: Color, left_accent: Color = COL_LINE_BRIGHT, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = COL_LINE
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad + 2
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	# Note: Godot StyleBoxFlat shares one border_color; use subtle bright hairline for uniform architectural crispness
	sb.border_color = left_accent
	return sb

static func style_primary_button(btn: Button, bg: Color, border: Color, text_col: Color = COL_WHITE) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, border, 2, 1, 8))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.10), COL_WHITE, 2, 1, 8))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.10), COL_WHITE, 2, 1, 8))
	btn.add_theme_stylebox_override("disabled", make_box(Color("0d0f14"), Color("262b36"), 2, 1, 8))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)

static func style_stark_cta(btn: Button) -> void:
	## Iconic stark white-on-obsidian high-contrast primary action button (Arknights/NieR style)
	btn.add_theme_stylebox_override("normal", make_box(COL_WHITE, COL_WHITE, 2, 1, 8))
	btn.add_theme_stylebox_override("hover", make_box(Color("ffffff"), Color("ffffff"), 2, 1, 8))
	btn.add_theme_stylebox_override("pressed", make_box(Color("cfd7e2"), COL_WHITE, 2, 1, 8))
	btn.add_theme_stylebox_override("disabled", make_box(Color("161920"), Color("2c323f"), 2, 1, 8))
	btn.add_theme_color_override("font_color", COL_VOID)
	btn.add_theme_color_override("font_hover_color", COL_VOID)
	btn.add_theme_color_override("font_pressed_color", COL_VOID)
	btn.add_theme_color_override("font_disabled_color", Color("505868"))
