class_name HomeLandmark
extends Button
## Expedition navigation. The primary action follows campaign selection.
const BLUE := Color("0e2eff")
const INK := Color("10182c")
const SLATE := Color("3d4966")
const FROST := Color("f7f8f5")
const METAL := preload("res://assets/shaders/metallic_plaque.gdshader")

static var _mist: GradientTexture2D

var index: int
var heading: String
var caption: String
var available := false
var highlight := 0.0
var origin: Vector2
var _heading_font := FontVariation.new()
var _tag_font := FontVariation.new()

# Shared by the launch plate, modal headers and modal primary buttons.
static func add_metal(host: Control, dark: bool, behind := false) -> ColorRect:
	var plate := ColorRect.new()
	plate.name = "BrushedMetal"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.show_behind_parent = behind
	var shader_material := ShaderMaterial.new()
	shader_material.shader = METAL
	shader_material.set_shader_parameter("is_hero", 1.0 if dark else 0.0)
	shader_material.set_shader_parameter("chamfer", 8.0)
	shader_material.set_shader_parameter("tex_grain", TechChrome.TEX_TITANIUM if dark else TechChrome.TEX_FIBER)
	plate.material = shader_material
	host.add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	plate.resized.connect(func() -> void: shader_material.set_shader_parameter("rect_size", plate.size))
	shader_material.set_shader_parameter("rect_size", plate.size)
	return plate

## Edge-free radial snow paper wash for legibility over dark ink strokes.
static func mist() -> GradientTexture2D:
	if _mist == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.46, 0.76, 1.0])
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.90), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.0)])
		_mist = GradientTexture2D.new()
		_mist.gradient = ramp
		_mist.fill = GradientTexture2D.FILL_RADIAL
		_mist.fill_from = Vector2(0.5, 0.5)
		_mist.fill_to = Vector2(1.0, 0.5)
		_mist.width = 128
		_mist.height = 128
	return _mist

static func draw_mist(canvas: CanvasItem, rect: Rect2, alpha: float, tint := FROST) -> void:
	if alpha > 0.003:
		canvas.draw_texture_rect(mist(), rect, false, Color(tint, clampf(alpha, 0.0, 1.0)))

func _init(number: int, title: String, detail: String) -> void:
	index = number
	name = "Landmark%d" % number
	heading = title
	caption = detail
	accessibility_name = title
	accessibility_description = detail
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_heading_font.base_font = ThemeFactory.TYPEFACE
	_heading_font.variation_embolden = 0.65 if index == 1 else 0.52
	_heading_font.spacing_glyph = 3 if index == 1 else 2
	_tag_font.base_font = ThemeFactory.TYPEFACE
	_tag_font.variation_embolden = 0.24
	_tag_font.spacing_glyph = 2
	mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	gui_input.connect(_on_pointer_motion)

func _on_pointer_motion(event: InputEvent) -> void:
	# A stationary cursor must not steal Tab focus. Resume the pointer route
	# only after actual motion over a plate, never when the menu slides in.
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		var previous := get_viewport().gui_get_focus_owner()
		if previous is HomeLandmark and previous.has_focus(true):
			previous.release_focus()

func set_light(value: float, _seconds: float) -> void:
	if value != highlight:
		highlight = value
		queue_redraw()

func _draw() -> void:
	var focus := 1.0 if button_pressed else smoothstep(0.0, 1.0, highlight)
	if index == 1:
		_draw_launch(focus)
	else:
		_draw_entry(focus)

func _draw_entry(focus: float) -> void:
	var w := size.x
	var h := size.y
	var exit := index == 5
	var accent := Color("976726")
	var shade := Color("132d4f").lerp(Color("1846a4"), focus)
	if focus > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.50 * focus))
		draw_rect(Rect2(0, 0, 2.0, h * focus), accent)
	var pad := 17.0 + focus * 6.0
	var type_size := clampi(roundi(h * 0.34), 17, 23)
	if exit:
		type_size = 15
	var x := pad if exit else pad + 42
	var base := floorf(h * 0.5 + type_size * 0.35)
	if not exit:
		draw_string(_tag_font, Vector2(pad, floorf(h * 0.5) + 4), "%02d" % (index - 1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent)
		draw_line(Vector2(0, h - 0.5), Vector2(w, h - 0.5), Color(INK, 0.20))
	draw_string(_heading_font, Vector2(x, base), heading, HORIZONTAL_ALIGNMENT_LEFT, w - x - 40, type_size, shade)
	if index == 2 and available:
		_diamond(Vector2(x + 4 * (type_size + 2) + 13, h * 0.48), 3.4, accent)
	_draw_arrow(Vector2(w - 24 + focus * 6, h * 0.5), focus, exit)

func _draw_launch(focus: float) -> void:
	var w := size.x
	var h := size.y
	var paper := Color("fffaf0")
	var gold := Color("efd6a6")
	var face := Color("0a2548").lerp(Color("154684"), focus)
	draw_rect(Rect2(Vector2.ZERO, size), face.darkened(0.18) if button_pressed else face)
	draw_rect(Rect2(0, 0, 4, h), Color("c89c56"))
	var text_x := 20.0 + 5.0 * focus
	var fs := clampi(roundi(h * 0.32), 21, 30)
	var desc_size := 13 if w > 245 else 11
	var label := heading.replace("接入 S", "出战  S")
	draw_string(_heading_font, Vector2(text_x, floorf(h * 0.50)), label,
			HORIZONTAL_ALIGNMENT_LEFT, w - text_x - 50.0, fs, paper)
	draw_string(ThemeFactory.TYPEFACE, Vector2(text_x + 1.0, floorf(h * 0.77)), caption,
			HORIZONTAL_ALIGNMENT_LEFT, w - text_x - 15, desc_size, gold)
	var tip := Vector2(w - 25 + focus * 6, floorf(h * 0.42))
	draw_line(tip - Vector2(32 + focus * 5, 0), tip, gold, 1.5)
	draw_polyline(PackedVector2Array([tip + Vector2(-8,-7), tip, tip + Vector2(-8,7)]), gold, 1.5, true)
	if focus > 0.0:
		draw_rect(Rect2(0, h - 2, w * focus, 2), gold)


func _draw_arrow(tip: Vector2, focus: float, exit: bool) -> void:
	var color := Color(INK, 0.58 if exit else 0.48).lerp(BLUE, focus)
	var reach := 10.0 + 8.0 * focus
	tip = tip.round() + Vector2(0.0, 0.5)
	if exit:
		var jamb := tip.x - reach - 4.0
		draw_polyline(PackedVector2Array([Vector2(jamb + 4.5, tip.y - 5.5), Vector2(jamb, tip.y - 5.5),
			Vector2(jamb, tip.y + 5.5), Vector2(jamb + 4.5, tip.y + 5.5)]), color, 1.0)
	draw_line(Vector2(tip.x - reach, tip.y), tip, color, 1.0, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-4.0, -4.0), tip, tip + Vector2(-4.0, 4.0)]), color, 1.0, true)

func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)
