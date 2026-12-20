class_name HomeLandmark
extends Button

const BLUE := Color("0e2eff")
const INK := Color("10182c")
const METAL := preload("res://assets/shaders/metallic_plaque.gdshader")

var index: int
var heading: String
var tag: String
var caption: String
var available := false
var highlight := 0.0
var origin: Vector2
var _heading_font := FontVariation.new()
var _tag_font := FontVariation.new()
var _surface: ColorRect
var _metal: ShaderMaterial

# Shared by the navigation plates, utility bars and dialog headers.
static func add_metal(host: Control, dark: bool, behind := false) -> ColorRect:
	var plate := ColorRect.new()
	plate.name = "BrushedMetal"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.show_behind_parent = behind
	var shader_material := ShaderMaterial.new()
	shader_material.shader = METAL
	shader_material.set_shader_parameter("is_hero", 1.0 if dark else 0.0)
	plate.material = shader_material
	host.add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	plate.resized.connect(func() -> void: shader_material.set_shader_parameter("rect_size", plate.size))
	shader_material.set_shader_parameter("rect_size", plate.size)
	return plate

func _init(number: int, code: String, title: String, detail: String) -> void:
	index = number
	name = "Landmark%d" % number
	tag = "%02d  //  %s" % [number, code]
	heading = title
	caption = detail
	accessibility_name = title
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_heading_font.base_font = ThemeFactory.TYPEFACE
	_heading_font.variation_embolden = 0.65
	_heading_font.spacing_glyph = 2
	_tag_font.base_font = ThemeFactory.TYPEFACE
	_tag_font.variation_embolden = 0.4
	_tag_font.spacing_glyph = 1
	_surface = add_metal(self, index == 1, true)
	_metal = _surface.material as ShaderMaterial
	mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())

func set_light(value: float, seconds: float) -> void:
	_metal.set_shader_parameter(&"sweep_time", seconds)
	if value != highlight:
		highlight = value
		_surface.position = lift()
		_metal.set_shader_parameter(&"hover", highlight)
		queue_redraw()

func lift() -> Vector2:
	return Vector2.UP * (4.0 * smoothstep(0.0, 1.0, highlight))

func _draw() -> void:
	# Lift the ink while the button's hit area stays still.
	draw_set_transform(lift())
	var hero := index == 1
	var edge := Color("62789e80").lerp(BLUE, highlight)
	var accent := Color("a6caff") if hero else BLUE
	var x := 25.0 if hero else 17.0
	var rect := Rect2(Vector2.ZERO, size)
	if button_pressed:
		draw_rect(rect, Color(INK, 0.14))
	draw_rect(rect.grow(0.5), edge, false, 1.0)
	if index == 5:
		var ink := Color("394763").lerp(BLUE, highlight)
		draw_string(ThemeFactory.TYPEFACE, Vector2(16, size.y * 0.5 + 6), heading,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
		_draw_symbol(Vector2(size.x - 27, size.y * 0.5), ink)
		return
	draw_rect(Rect2(0, 0, 5 if hero else 3, size.y), BLUE)
	var rule := lerpf(0.42 if hero else 0.13, 1.0, smoothstep(0.0, 1.0, highlight))
	draw_rect(Rect2(0, size.y - 3, roundf(size.x * rule), 3), BLUE)
	var register := Color(accent, 0.68)
	draw_rect(Rect2(7, 4, 7, 1), register)
	draw_rect(Rect2(7, 4, 1, 7), register)
	draw_rect(Rect2(size.x - 11, 4, 7, 1), register)
	draw_rect(Rect2(size.x - 5, 4, 1, 7), register)
	draw_rect(Rect2(size.x - 11, size.y - 6, 7, 1), register)
	draw_rect(Rect2(size.x - 5, size.y - 12, 1, 7), register)
	for i in 4:
		draw_rect(Rect2(size.x - 8, size.y - 16 - 4 * i, 6 if i == 0 else 3, 1), accent)
	draw_string(_tag_font, Vector2(x, 16), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, accent)
	if hero:
		var stamp := "47°N·128°E"
		draw_string(_tag_font, Vector2(size.x - 82, 16), stamp, HORIZONTAL_ALIGNMENT_RIGHT,
			66, 9, Color("bfd8ff") if hero else Color("455878"))
	draw_string(_heading_font, Vector2(x - 1, 48 if hero else 44), heading,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 28 if hero else 22, Color.WHITE if hero else INK)
	draw_string(ThemeFactory.TYPEFACE, Vector2(x, size.y - 11), caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e4ebff") if hero else Color("334463"))
	if hero:
		var tip := Vector2(size.x * 0.5, -14.0 - 4 * highlight)
		draw_line(tip, tip + Vector2(0, 14), BLUE)
		_diamond(tip, 5, BLUE)
		_diamond(tip, 2, Color.WHITE)
		for i in 3:
			var point := Vector2(size.x - 53 + 9 * i + 4 * highlight, 41)
			draw_polyline(PackedVector2Array([point + Vector2(-6, -10), point, point + Vector2(-6, 10)]),
				Color(accent, 0.35 + 0.31 * i), 2.0, true)
	else:
		_draw_symbol(Vector2(size.x - 30, 37), accent)
	if available:
		draw_rect(Rect2(size.x - 54, -6, 54, 19), BLUE)
		draw_rect(Rect2(size.x - 54, -6, 54, 1), Color("a0d2ff"))
		draw_rect(Rect2(size.x - 54, 12, 54, 1), Color("081589"))
		draw_string(_tag_font, Vector2(size.x - 45, 8), "可校准", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)

func _draw_symbol(p: Vector2, color: Color) -> void:
	draw_set_transform(p + lift())
	match index:
		2:
			for i in 3:
				var axis := Vector2.DOWN.rotated(TAU * i / 3.0)
				draw_line(Vector2.ZERO, axis * 11.0, color, 1.3, true)
				draw_polyline(PackedVector2Array([axis.rotated(-PI / 3.0) * 11.0, axis * 11.0,
					axis.rotated(PI / 3.0) * 11.0]), color, 1.3, true)
		3:
			for i in 3:
				var at := Vector2(0, 5 * i - 5)
				draw_polyline(PackedVector2Array([at + Vector2(-10, 0), at + Vector2(0, 5),
					at + Vector2(10, 0)]), color, 1.4, true)
			draw_polyline(PackedVector2Array([Vector2(-10, -5), Vector2(0, -10), Vector2(10, -5)]), color, 1.4, true)
		4:
			for i in 3:
				var y := i * 7 - 7
				draw_line(Vector2(-10, y), Vector2(10, y), color, 1.3, true)
				_diamond(Vector2(4 if i == 1 else -4, y), 3, color)
		5:
			draw_polyline(PackedVector2Array([Vector2(1, -9), Vector2(-9, -9), Vector2(-9, 9),
				Vector2(1, 9)]), color, 1.4, true)
			draw_line(Vector2(-3, 0), Vector2(10, 0), color, 1.4, true)
			draw_polyline(PackedVector2Array([Vector2(5, -5), Vector2(10, 0), Vector2(5, 5)]), color, 1.4, true)
	draw_set_transform(lift())
