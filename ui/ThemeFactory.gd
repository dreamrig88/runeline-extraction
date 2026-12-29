class_name ThemeFactory
extends RefCounted
## Editorial-Industrial Gallery Paper UI Theme.
## Snow-Paper (#eeede8/#f6f5f1) + Stone (#e1e0d9) + Carbon Ink (#121722/#1d2536)
## + Museum Klein (#0e2eff) + Archival Brass (#c99a45) + Signal Vermilion (#cf2e3b).

const TYPEFACE := preload("res://assets/fonts/DeskSansSC.ttf")

const COL_PAPER := Color("eeede8")       # Gallery snow-paper shell
const COL_PAPER_CARD := Color("f6f5f1")  # Lifted editorial paper surface
const COL_STONE := Color("e1e0d9")       # Stone concrete secondary surface
const COL_INK := Color("121722")         # Carbon print ink (text & hairlines)
const COL_INK_SOFT := Color("1d2536")    # Soft carbon secondary ink
const COL_MUTED := Color("616b7d")       # Muted slate archival caption gray
const COL_LINE := Color("1d2536")        # Crisp 1px architectural carbon rule
const COL_LINE_SUBTLE := Color("c5c7cd") # Restrained stone grid hairline

# Hero & Surgical Accents
const COL_KLEIN := Color("0e2eff")       # Museum Klein Blue (single hero accent)
const COL_KLEIN_BRIGHT := Color("2040ff")# Hover / active Klein
const COL_KLEIN_DEEP := Color("0920b5")  # Deep ultramarine pressed state
const COL_KLEIN_TINT := Color("e7ebfb")  # Subtle cool Klein tint wash
const COL_OCHRE := Color("c99a45")       # Antique archival brass (rare / relic accent)
const COL_OCHRE_BG := Color("f3ead4")    # Warm relic brass card tint
const COL_CRIMSON := Color("cf2e3b")     # Signal vermilion (boss / danger / breach)
const COL_CRIMSON_BG := Color("f5e0e2")  # Cracked crimson alert card wash
const COL_TEAL := Color("1b6e61")        # Archival cyan-emerald (refining / repair)

# Legacy-compatible aliases so existing scripts compile seamlessly while taking new palette!
const COL_VOID := COL_PAPER
const COL_PANEL := COL_PAPER_CARD
const COL_PANEL_ALT := COL_STONE
const COL_SURFACE := COL_KLEIN_TINT
const COL_LINE_BRIGHT := COL_INK
const COL_WHITE := Color("ffffff")
const COL_GOLD := COL_OCHRE
const COL_GOLD_BRIGHT := Color("7d5916")
const COL_JADE := COL_TEAL
const COL_CYAN := COL_KLEIN
const COL_TEXT := COL_INK

static func heading(label: Label, pixels: int, tracking: int = 0) -> void:
	var face := FontVariation.new()
	face.base_font = TYPEFACE
	face.variation_embolden = 0.55
	face.spacing_glyph = tracking
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", pixels)

static func registration(canvas: Control, center: Vector2, col: Color, arm: float = 4.0) -> void:
	canvas.draw_line(center - Vector2.RIGHT * arm, center + Vector2.RIGHT * arm, col)
	canvas.draw_line(center - Vector2.DOWN * arm, center + Vector2.DOWN * arm, col)

static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = TYPEFACE
	theme.default_font_size = 15

	theme.set_color("font_color", "Label", COL_INK)
	theme.set_color("font_color", "Button", COL_INK)
	theme.set_color("font_hover_color", "Button", COL_WHITE)
	theme.set_color("font_pressed_color", "Button", COL_WHITE)
	theme.set_color("font_disabled_color", "Button", COL_MUTED)
	theme.set_color("default_color", "RichTextLabel", COL_INK)
	theme.set_color("font_focus_color", "Button", COL_INK)
	theme.set_stylebox("focus", "Button", make_box(Color.TRANSPARENT, COL_KLEIN, 0, 2, 0))

	theme.set_stylebox("panel", "PanelContainer", make_box(COL_PAPER_CARD, Color(COL_INK, 0.24), 0, 1, 8))
	theme.set_stylebox("normal", "Button", make_print_box(COL_PAPER_CARD, Color(COL_INK, 0.30), 1, 8, 2))
	theme.set_stylebox("hover", "Button", make_print_box(COL_KLEIN, Color(1.0, 1.0, 1.0, 0.38), 1, 8, 2))
	theme.set_stylebox("pressed", "Button", make_print_box(COL_KLEIN_DEEP, Color(1.0, 1.0, 1.0, 0.32), 1, 8, 0))
	theme.set_stylebox("disabled", "Button", make_box(COL_STONE, COL_LINE_SUBTLE, 0, 1, 8))
	return theme

static func make_box(bg: Color, border: Color, _radius: int = 0, border_w: int = 1, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_print_box(bg: Color, border: Color, border_w: int = 1, pad: int = 8, shadow_px: int = 3) -> StyleBox:
	var box := TechChrome.ChamferBox.new()
	var is_light := bg.get_luminance() > 0.4
	box.fill_color = bg
	box.border_color = border
	box.border_width = maxf(1.0, float(border_w))
	box.chamfer_tr = 7.0 if pad >= 4 else 5.0
	box.chamfer_bl = 7.0 if pad >= 4 else 5.0
	box.accent_color = COL_KLEIN if bg != COL_KLEIN else Color(1.0, 1.0, 1.0, 0.90)
	box.accent_width = 2.0 if shadow_px > 0 else 1.5
	box.highlight_color = Color(1.0, 1.0, 1.0, 0.40 if is_light else 0.14)
	box.tick_color = Color(0.07, 0.09, 0.13, 0.28) if is_light else Color(0.95, 0.94, 0.91, 0.28)
	box.show_ticks = shadow_px > 0
	box.pad_l = float(pad) + 2.0
	box.pad_r = float(pad) + 2.0
	box.pad_t = minf(5.0, float(pad))
	box.pad_b = minf(5.0, float(pad))
	box._sync_margins()
	return box

static func style_primary_button(btn: Button, bg: Color, border: Color, text_col: Color = COL_INK) -> void:
	btn.add_theme_stylebox_override("normal", make_print_box(bg, border, 1, 7, 2))
	btn.add_theme_stylebox_override("hover", make_print_box(COL_KLEIN_BRIGHT, Color(1.0, 1.0, 1.0, 0.54), 1, 7, 3))
	btn.add_theme_stylebox_override("pressed", make_print_box(COL_KLEIN_DEEP, Color(1.0, 1.0, 1.0, 0.36), 1, 7, 0))
	btn.add_theme_stylebox_override("disabled", TechChrome.make_chamfer("disabled", 6.0, Vector2(8, 6)))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_hover_color", COL_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_WHITE)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)

static func style_klein_cta(btn: Button) -> void:
	TechChrome.style_button(btn, "klein", 10.0, Vector2(12, 8))

static func style_stark_cta(btn: Button) -> void:
	style_klein_cta(btn)

static func style_ink_pill(btn: Button) -> void:
	TechChrome.style_button(btn, "dark", 6.0, Vector2(8, 4))
	btn.add_theme_color_override("font_color", Color("f3f1eb"))
	btn.add_theme_color_override("font_focus_color", Color("f3f1eb"))
	btn.add_theme_color_override("font_hover_color", COL_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_WHITE)
