class_name ThemeFactory
extends RefCounted
## Bluepoch (深蓝互动) Editorial × Risograph Klein-Blue Printmaking UI Theme.
## Archival warm paper (#eeede8) + Raw concrete stone (#dfdfd9) + Carbon ink (#0d0f14)
## + International Klein Blue (#1430ff) hero punch + hard-edge offset print shadows (zero blur, 0px radius).

const TYPEFACE := preload("res://assets/fonts/DeskSansSC.ttf")

const COL_PAPER := Color("eeede8")       # Warm archival uncoated paper
const COL_PAPER_CARD := Color("f5f4ef")  # Bright editorial folio card
const COL_STONE := Color("deded7")       # Concrete stone surface
const COL_INK := Color("0d0f14")         # Deep carbon print ink (text & borders)
const COL_INK_SOFT := Color("242833")    # Dark graphite secondary ink
const COL_MUTED := Color("626773")       # Editorial archival caption gray
const COL_LINE := Color("161922")        # Crisp 1-1.5px structural ink rule
const COL_LINE_SUBTLE := Color("b4b6b0") # Light concrete grid line

# Hero & Surgical Accents (Matched directly to user's 6 Klein-Blue Risograph collage artworks!)
const COL_KLEIN := Color("1430ff")       # International Klein Blue (hero accent!)
const COL_KLEIN_DEEP := Color("0c20b8")  # Deep ultramarine pressed state
const COL_KLEIN_TINT := Color("e4e8ff")  # Subtle Klein paper wash
const COL_OCHRE := Color("9a863a")       # Archival antique stamp gold (relic value)
const COL_OCHRE_BG := Color("efe9d2")    # Warm relic archival card tint
const COL_CRIMSON := Color("d12638")     # Print vermilion (danger / breach / crit)
const COL_CRIMSON_BG := Color("f7e2e4")  # Alert paper wash
const COL_TEAL := Color("147a6a")        # Archival cyan-emerald (refining / wall repair)

# Legacy-compatible aliases so existing scripts compile seamlessly while taking new palette!
const COL_VOID := COL_PAPER
const COL_PANEL := COL_PAPER_CARD
const COL_PANEL_ALT := COL_STONE
const COL_SURFACE := COL_KLEIN_TINT
const COL_LINE_BRIGHT := COL_INK
const COL_WHITE := Color("ffffff")
const COL_GOLD := COL_OCHRE
const COL_GOLD_BRIGHT := Color("7d6822")
const COL_JADE := COL_TEAL
const COL_CYAN := COL_KLEIN
const COL_TEXT := COL_INK

# StyleBoxFlat skips its shadow pass when shadow_size is zero. Print a second
# solid rectangle so small offsets stay sharp at every canvas scale.
class PrintBox extends StyleBox:
	var face: StyleBoxFlat
	var offset: Vector2

	func _draw(canvas: RID, rect: Rect2) -> void:
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position + offset, rect.size), COL_INK)
		face.draw(canvas, rect)

	func _get_draw_rect(rect: Rect2) -> Rect2:
		return Rect2(rect.position, rect.size + offset)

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

	theme.set_stylebox("panel", "PanelContainer", make_box(COL_PAPER_CARD, COL_INK, 0, 1, 8))
	theme.set_stylebox("normal", "Button", make_print_box(COL_PAPER_CARD, COL_INK, 1, 8, 2))
	theme.set_stylebox("hover", "Button", make_print_box(COL_KLEIN, COL_INK, 1, 8, 2))
	theme.set_stylebox("pressed", "Button", make_print_box(COL_KLEIN_DEEP, COL_INK, 1, 8, 0))
	theme.set_stylebox("disabled", "Button", make_box(COL_STONE, COL_LINE_SUBTLE, 0, 1, 8))
	return theme

static func make_box(bg: Color, border: Color, _radius: int = 0, border_w: int = 1, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0) # Strict 90-degree Swiss/Risograph editorial corners
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_print_box(bg: Color, border: Color, border_w: int = 1, pad: int = 8, shadow_px: int = 3) -> StyleBox:
	var face := make_box(bg, border, 0, border_w, pad)
	if shadow_px <= 0:
		return face
	var box := PrintBox.new()
	box.face = face
	box.offset = Vector2.ONE * shadow_px
	box.set_content_margin_all(pad)
	return box

static func style_primary_button(btn: Button, bg: Color, border: Color, text_col: Color = COL_INK) -> void:
	btn.add_theme_stylebox_override("normal", make_print_box(bg, border, 1, 8, 2))
	btn.add_theme_stylebox_override("hover", make_print_box(COL_KLEIN, COL_INK, 1, 8, 3))
	btn.add_theme_stylebox_override("pressed", make_print_box(COL_KLEIN_DEEP, COL_INK, 1, 8, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_STONE, COL_LINE_SUBTLE, 0, 1, 8))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_hover_color", COL_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_WHITE)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)

static func style_klein_cta(btn: Button) -> void:
	## Iconic International Klein Blue editorial CTA with solid carbon-ink offset print shadow!
	btn.add_theme_stylebox_override("normal", make_print_box(COL_KLEIN, COL_INK, 2, 10, 4))
	btn.add_theme_stylebox_override("hover", make_print_box(COL_INK, COL_INK, 2, 10, 4))
	btn.add_theme_stylebox_override("pressed", make_print_box(COL_KLEIN_DEEP, COL_INK, 2, 10, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_STONE, COL_LINE_SUBTLE, 0, 1, 10))
	btn.add_theme_color_override("font_color", COL_WHITE)
	btn.add_theme_color_override("font_focus_color", COL_WHITE)
	btn.add_theme_color_override("font_hover_color", COL_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_WHITE)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)

static func style_stark_cta(btn: Button) -> void:
	style_klein_cta(btn)

static func style_ink_pill(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_box(COL_INK, COL_INK, 0, 1, 6))
	btn.add_theme_stylebox_override("hover", make_box(COL_KLEIN, COL_INK, 0, 1, 6))
	btn.add_theme_stylebox_override("pressed", make_box(COL_KLEIN_DEEP, COL_INK, 0, 1, 6))
	btn.add_theme_color_override("font_color", COL_PAPER_CARD)
	btn.add_theme_color_override("font_focus_color", COL_PAPER_CARD)
	btn.add_theme_color_override("font_hover_color", COL_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_WHITE)
