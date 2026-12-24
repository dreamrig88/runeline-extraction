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
	shader_material.set_shader_parameter("chamfer", 8.0)
	shader_material.set_shader_parameter("tex_grain", TechChrome.TEX_TITANIUM if dark else TechChrome.TEX_FIBER)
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
	accessibility_description = detail
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_heading_font.base_font = ThemeFactory.TYPEFACE
	_heading_font.variation_embolden = 0.65
	_heading_font.spacing_glyph = 2
	_tag_font.base_font = ThemeFactory.TYPEFACE
	_tag_font.variation_embolden = 0.4
	_tag_font.spacing_glyph = 1
	if index == 1:
		_metal = add_metal(self, true, true).material as ShaderMaterial
		_metal.set_shader_parameter(&"anodized_blue", 0.94)
		_metal.set_shader_parameter(&"chamfer", 11.0)
		TechChrome.attach_ae_beacon(self, Vector2(0.86, 0.50), 66.0, Color("dff8ff"), 3.6)
	elif index <= 4:
		TechChrome.attach_ae_beacon(self, Vector2(0.87, 0.52), 48.0, Color("1a66ff"), 0.0)
	mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	gui_input.connect(_on_pointer_motion)

func _on_pointer_motion(event: InputEvent) -> void:
	# A stationary cursor must not steal Tab focus. Resume the pointer route
	# only after actual motion over a plate, never when the menu slides in.
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		var previous := get_viewport().gui_get_focus_owner()
		if previous is HomeLandmark and previous.has_focus(true):
			previous.release_focus()

func set_light(value: float, seconds: float) -> void:
	if _metal:
		_metal.set_shader_parameter(&"sweep_time", seconds)
		_metal.set_shader_parameter(&"hover", value)
	if value != highlight:
		highlight = value
		queue_redraw()

func _draw() -> void:
	var focus := 1.0 if button_pressed else smoothstep(0, 1, highlight)
	var ink := INK.lerp(BLUE, focus)
	var mid := roundf(size.y * 0.5)
	if index == 1:
		_draw_launch(focus)
		return
	# Arknights / Endfield chamfered editorial plate with corner telemetry ticks
	var cut := minf(10.0, size.y * 0.22)
	var poly := PackedVector2Array([
		Vector2.ZERO,
		Vector2(size.x - cut, 0.0),
		Vector2(size.x, cut),
		size,
		Vector2(cut, size.y),
		Vector2(0.0, size.y - cut),
	])
	# Subtle graphic offset wireframe silhouette behind card (Arknights print callout feel)
	var wire := PackedVector2Array([
		Vector2(3.5, 3.5), Vector2(size.x - cut + 3.5, 3.5), Vector2(size.x + 3.5, cut + 3.5),
		size + Vector2(3.5, 3.5), Vector2(cut + 3.5, size.y + 3.5), Vector2(3.5, size.y - cut + 3.5), Vector2(3.5, 3.5)
	])
	draw_polyline(wire, Color(BLUE, 0.14 + 0.18 * focus), 1.0, true)
	var paper_col := Color("f6f7f2f2").lerp(Color("e9efff"), focus)
	draw_colored_polygon(poly, paper_col)
	var border_loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	draw_polyline(border_loop, Color(ink, 0.48 + 0.48 * focus), 1.15, true)
	draw_rect(Rect2(0.0, 2.0, 3.5 + 1.5 * focus, maxf(4.0, size.y - cut - 4.0)), BLUE if index != 5 else ink)
	for ti in 4:
		var tx := size.x - cut - 9.0 - float(ti) * 5.0
		if tx > 24.0:
			draw_line(Vector2(tx, 2.0), Vector2(tx, 5.5 if ti == 0 else 4.0), Color(ink, 0.40 + 0.45 * focus), 1.0)
	draw_line(Vector2(size.x - 8.0, size.y - 2.0), Vector2(size.x - 2.0, size.y - 2.0), Color(BLUE, 0.65), 1.2)
	draw_line(Vector2(size.x - 2.0, size.y - 8.0), Vector2(size.x - 2.0, size.y - 2.0), Color(BLUE, 0.65), 1.2)
	draw_line(Vector2(size.x - cut + 2.0, 2.0), Vector2(size.x - 2.0, cut - 2.0), Color(BLUE, 0.45 + 0.40 * focus), 1.5, true)
	if index == 5:
		draw_string(ThemeFactory.TYPEFACE, Vector2(14, mid + 6), heading,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14 if size.x < 165 else 16, ink)
		if size.x >= 150 or (size.x >= 124 and heading.length() <= 5):
			_draw_symbol(Vector2(size.x - 25 + focus * 3, mid), ink)
		return
	var pad := 16.0 + 4 * focus
	var label := tag.get_slice("//", 1).strip_edges()
	draw_string(_tag_font, Vector2(pad, mid - 10), "%02d   /   %s" % [index, label],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9 if size.x < 190 else 10, BLUE)
	draw_string(_heading_font, Vector2(pad - 1, mid + 19), heading,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
	if size.x > 346:
		draw_string(ThemeFactory.TYPEFACE, Vector2(138, mid + 16), caption,
			HORIZONTAL_ALIGNMENT_LEFT, int(size.x - 200), 14, Color("364568"))
	elif focus > 0.0:
		var pos := Vector2(3, size.y + 16)
		draw_string_outline(ThemeFactory.TYPEFACE, pos, caption, HORIZONTAL_ALIGNMENT_LEFT,
			int(size.x), 12, 4, Color(Color.WHITE, focus))
		draw_string(ThemeFactory.TYPEFACE, pos, caption, HORIZONTAL_ALIGNMENT_LEFT,
			int(size.x), 12, Color(INK, focus))
	if available:
		_diamond(Vector2(size.x - 50, mid + 3), 5, BLUE)
	if focus > 0:
		draw_rect(Rect2(0, size.y - 2, size.x * focus, 2), BLUE)
	_draw_symbol(Vector2(size.x - 29, mid + 2), BLUE)

func _draw_launch(focus: float) -> void:
	var w := size.x
	var y := floorf(size.y * 0.5)
	if button_pressed:
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.24))
	draw_string(_heading_font, Vector2(22, y + 1), heading,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 29, Color.WHITE)
	# The subtitle sits below the arrow. Fit the whole line, including resume waves.
	var subtitle_size := 11
	while subtitle_size > 9 and _tag_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x > w - 48:
		subtitle_size -= 1
	draw_string(_tag_font, Vector2(23, y + 25), caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size, Color("eef5ff"))
	var tip := Vector2(w - 28 + focus * 7, y)
	draw_line(Vector2(w - 74, y), tip, Color.WHITE, 2.0, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-14,-14), tip, tip + Vector2(-14,14)]), Color.WHITE, 2.0, true)
	draw_rect(Rect2(12, size.y - 3, maxf(0.0, (w - 14) * focus), 2.5), Color("94ecff"))
	draw_line(Vector2(14, 7), Vector2(w - 18, 7), Color(1.0, 1.0, 1.0, 0.24), 1.0)
	draw_string(_tag_font, Vector2(22, 16), "OP // SECTOR-01", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("a8ddff"))

func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)

func _draw_symbol(p: Vector2, color: Color) -> void:
	draw_set_transform(p)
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
	draw_set_transform(Vector2.ZERO)
