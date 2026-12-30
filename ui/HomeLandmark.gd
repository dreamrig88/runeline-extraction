class_name HomeLandmark
extends Button
## M19 Museum-Grade Home entry powered by real Blender 5.3 Cycles OPTIX hardware plates
## (plate_launch_klein.png & plate_nav_ceramic.png) + WebGL-2-safe home_glass_plaque.gdshader.
## Zero muddy draw_mist() radial ovals!

const BLUE := Color("0e2eff")
const INK := Color("10182c")
const SLATE := Color("3d4966")
const FROST := Color("f7f8f5")
const GLASS_SHADER := preload("res://assets/shaders/home_glass_plaque.gdshader")
const PLATE_LAUNCH := preload("res://assets/art/home_ui/plate_launch_klein.png")
const PLATE_NAV := preload("res://assets/art/home_ui/plate_nav_ceramic.png")
const PLATE_RAIL := preload("res://assets/art/home_ui/plate_rail_glass.png")

static var _mist: GradientTexture2D

var index: int
var heading: String
var tag: String
var caption: String
var available := false
var highlight := 0.0
var origin: Vector2
var veil := 0.12
var _heading_font := FontVariation.new()
var _tag_font := FontVariation.new()
var _plate := TextureRect.new()
var _plate_mat := ShaderMaterial.new()

# Retained compatibility helper for modal panels
static func add_metal(host: Control, dark: bool, behind := false) -> ColorRect:
	var plate := ColorRect.new()
	plate.name = "BrushedMetal"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.show_behind_parent = behind
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://assets/shaders/metallic_plaque.gdshader")
	shader_material.set_shader_parameter("is_hero", 1.0 if dark else 0.0)
	shader_material.set_shader_parameter("chamfer", 8.0)
	shader_material.set_shader_parameter("tex_grain", TechChrome.TEX_TITANIUM if dark else TechChrome.TEX_FIBER)
	plate.material = shader_material
	host.add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	plate.resized.connect(func() -> void: shader_material.set_shader_parameter("rect_size", plate.size))
	shader_material.set_shader_parameter("rect_size", plate.size)
	return plate

static func add_glass_plate(host: Control, tex: Texture2D, tint := Color.WHITE, blue_rim := 0.0) -> ShaderMaterial:
	var rect := TextureRect.new()
	rect.name = "CyclesGlassPlate"
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	rect.show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	mat.set_shader_parameter(&"tint_col", tint)
	mat.set_shader_parameter(&"blue_rim", blue_rim)
	rect.material = mat
	host.add_child(rect)
	host.move_child(rect, 0)
	rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return mat

# Retained API compatibility: renders clean frosted plate tint instead of muddy ovals
static func draw_mist(canvas: CanvasItem, rect: Rect2, alpha: float, tint := FROST) -> void:
	if alpha > 0.003:
		canvas.draw_rect(rect, Color(tint, clampf(alpha * 0.85, 0.0, 0.94)))

func _init(number: int, code: String, title: String, detail: String) -> void:
	index = number
	name = "Landmark%d" % number
	tag = "%02d  //  %s" % [number, code]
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

	_plate.name = "CyclesHardwarePlate"
	_plate.texture = PLATE_LAUNCH if index == 1 else PLATE_NAV
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.show_behind_parent = true
	_plate_mat.shader = GLASS_SHADER
	_plate_mat.set_shader_parameter(&"blue_rim", 0.35 if index == 1 else 0.0)
	_plate_mat.set_shader_parameter(&"sheen_power", 0.58 if index == 1 else 0.36)
	_plate_mat.set_shader_parameter(&"tint_col", Color.WHITE if index == 1 else Color(1.0, 1.0, 1.0, 0.93))
	_plate.material = _plate_mat
	add_child(_plate)
	_plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	gui_input.connect(_on_pointer_motion)

func _on_pointer_motion(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		var previous := get_viewport().gui_get_focus_owner()
		if previous is HomeLandmark and previous.has_focus(true):
			previous.release_focus()

func set_light(value: float, seconds: float) -> void:
	_plate_mat.set_shader_parameter(&"time_sec", seconds)
	_plate_mat.set_shader_parameter(&"hover", value)
	_plate_mat.set_shader_parameter(&"pressed", 1.0 if button_pressed else 0.0)
	if value != highlight:
		highlight = value
		queue_redraw()

func set_veil(value: float) -> void:
	if not is_equal_approx(value, veil):
		veil = value
		if index != 1:
			_plate_mat.set_shader_parameter(&"tint_col", Color(1.0, 1.0, 1.0, clampf(maxf(0.88, value), 0.0, 0.98)))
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
	var ease := 1.0 - pow(1.0 - focus, 3.0)
	var wide := w > 340.0
	var exit := index == 5
	var mid := roundf(h * 0.5)
	var pad := (16.0 if wide else 13.0) + roundf(4.0 * ease)
	var tag_y := mid - (6.0 if exit else 8.0)
	var head_y := mid + (13.0 if exit else 15.0)
	var numeral := "%02d" % index
	draw_string(_tag_font, Vector2(pad, tag_y), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
		Color(BLUE, 0.94 + 0.06 * focus))
	var label := tag.get_slice("//", 1).strip_edges()
	var after := _tag_font.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + pad
	draw_string(_tag_font, Vector2(after, tag_y), "  /  " + label, HORIZONTAL_ALIGNMENT_LEFT,
		maxf(10.0, w - after - 24.0), 9, Color(SLATE, 0.88 + 0.12 * focus))
	var head_size := (15 if w < 156.0 else 16) if exit else (18 if h < 54.0 else 19)
	var ink := INK.lerp(BLUE, focus * 0.88)
	draw_string(_heading_font, Vector2(pad - 1.0, head_y), heading, HORIZONTAL_ALIGNMENT_LEFT,
		maxf(20.0, w - pad - 30.0), head_size, ink)
	if available:
		var tail := _heading_font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, head_size).x
		draw_rect(Rect2(minf(pad + tail + 8.0, w - 34.0), head_y - head_size * 0.34 - 2.5, 5.0, 5.0), BLUE)
	if wide and not caption.is_empty():
		draw_string(ThemeFactory.TYPEFACE, Vector2(w * 0.38, head_y - 1.0), caption,
			HORIZONTAL_ALIGNMENT_RIGHT, w * 0.62 - 42.0, 12, Color(SLATE, 0.92))
	elif not wide and not exit and focus > 0.05 and not caption.is_empty():
		draw_rect(Rect2(0.0, h + 1.0, w + 10.0, 18.0), Color(FROST, 0.94 * focus))
		draw_string(ThemeFactory.TYPEFACE, Vector2(pad, h + 14.0), caption, HORIZONTAL_ALIGNMENT_LEFT,
			w + 6.0, 10, Color(INK, focus * 0.92))
	_draw_arrow(Vector2(w - (14.0 if wide else 12.0) + 3.0 * ease, head_y - head_size * 0.34), ease, exit)

func _draw_arrow(tip: Vector2, focus: float, exit: bool) -> void:
	var color := Color(INK, 0.62 if exit else 0.56).lerp(BLUE, focus)
	var reach := 10.0 + 7.0 * focus
	tip = tip.round() + Vector2(0.0, 0.5)
	if exit:
		var jamb := tip.x - reach - 4.0
		draw_polyline(PackedVector2Array([Vector2(jamb + 4.5, tip.y - 5.5), Vector2(jamb, tip.y - 5.5),
			Vector2(jamb, tip.y + 5.5), Vector2(jamb + 4.5, tip.y + 5.5)]), color, 1.0)
	draw_line(Vector2(tip.x - reach, tip.y), tip, color, 1.0, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-4.0, -4.0), tip, tip + Vector2(-4.0, 4.0)]), color, 1.0, true)

func _draw_launch(focus: float) -> void:
	var w := size.x
	var h := size.y
	var ease := 1.0 - pow(1.0 - focus, 3.0)
	var paper := FROST
	var tag_y := roundf(h * 0.27)
	draw_string(_tag_font, Vector2(20.0, tag_y), "01  /  INITIATE DIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
		Color(paper, 0.86 + 0.14 * ease))
	var head_size := 23 if h >= 58.0 else 20
	var head_y := roundf(h * 0.64)
	draw_string(_heading_font, Vector2(19.0 + roundf(4.0 * ease), head_y), heading,
		HORIZONTAL_ALIGNMENT_LEFT, -1, head_size, paper)
	var subtitle_size := 9
	while subtitle_size > 8 and _tag_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x > w - 62.0:
		subtitle_size -= 1
	draw_string(_tag_font, Vector2(20.0, roundf(h * 0.86)), caption, HORIZONTAL_ALIGNMENT_LEFT,
		w - 54.0, subtitle_size, Color(paper, 0.84 + 0.14 * ease))
	var arrow_y := roundf(head_y - head_size * 0.34) + 0.5
	var tip := Vector2(roundf(w - 22.0 + 5.0 * ease), arrow_y)
	draw_line(Vector2(tip.x - 22.0 - 10.0 * ease, arrow_y), tip, paper, 1.5, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-6.0, -6.0), tip, tip + Vector2(-6.0, 6.0)]), paper, 1.5, true)
