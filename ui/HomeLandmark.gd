class_name HomeLandmark
extends Button
## Editorial Home entry. Index 1 is the single flat Klein-blue pigment plate;
## indices 2-5 are open architectural hairline entries printed on snow margins.

const BLUE := Color("0e2eff")
const INK := Color("10182c")
const SLATE := Color("3d4966")
const FROST := Color("f7f8f5")
const METAL := preload("res://assets/shaders/metallic_plaque.gdshader")

static var _mist: GradientTexture2D

var index: int
var heading: String
var tag: String
var caption: String
var available := false
var highlight := 0.0
var origin: Vector2
## Rest frost breath: near-zero on clean snow, lifted softly over dark strokes.
var veil := 0.12
var _heading_font := FontVariation.new()
var _tag_font := FontVariation.new()
var _metal: ShaderMaterial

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
	if index == 1:
		_metal = add_metal(self, true, true).material as ShaderMaterial
		_metal.set_shader_parameter(&"anodized_blue", 1.0)
		_metal.set_shader_parameter(&"chamfer", 0.0)
		_metal.set_shader_parameter(&"tex_grain", TechChrome.TEX_FIBER)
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

func set_veil(value: float) -> void:
	if not is_equal_approx(value, veil):
		veil = value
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
	var below := not wide and not exit and focus > 0.01 and not caption.is_empty()
	if wide:
		# Portrait full-width rows cross both halftones and the matte-black block:
		# use a crisp borderless frosted vellum strip instead of radial ovals.
		draw_rect(Rect2(Vector2.ZERO, size), Color(FROST, 0.93 + 0.05 * focus))
		if focus > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size), Color("e6ecff", 0.22 * focus))
	else:
		# Edge-free layered snow mist: snow stays open, dark strokes & splatters
		# soften cleanly behind glyphs while staying razor-crisp around the edges.
		var base := clampf(veil + 0.14 * focus, 0.0, 0.97)
		draw_mist(self, Rect2(-34.0, -18.0, w + 72.0, h + 38.0), base * 0.96)
		draw_mist(self, Rect2(-14.0, 2.0, w + 32.0, h - 2.0), clampf(base * 0.98, 0.0, 0.96))
		draw_mist(self, Rect2(-16.0, 6.0, w * 0.86, h - 8.0), clampf(base * 0.94, 0.0, 0.94))
		if index in [3, 4]:
			draw_mist(self, Rect2(w * 0.34, -6.0, w * 0.72 + 26.0, h + 14.0), clampf(base * 0.88, 0.0, 0.92))
		if exit:
			draw_mist(self, Rect2(w - 64.0, 0.0, 92.0, h + 4.0), 0.90)
			draw_mist(self, Rect2(w - 44.0, 8.0, 62.0, h - 10.0), 0.86)
		if focus > 0.01:
			draw_mist(self, Rect2(-10.0, -4.0, w + 20.0, h + 8.0), 0.12 * focus, Color("e6ecff"))
		if below:
			draw_mist(self, Rect2(-16.0, h - 2.0, w + 42.0, 24.0), 0.95 * focus)
			draw_mist(self, Rect2(-6.0, h + 1.0, w + 24.0, 18.0), 0.92 * focus)
	# Architectural 1px hairline datum + subtle left registration tick.
	var rule_y := (h - 0.5) if exit else 0.5
	draw_line(Vector2(0.0, rule_y), Vector2(w, rule_y), Color(INK, 0.24 + 0.14 * focus), 1.0)
	if not exit:
		draw_line(Vector2(0.5, 0.0), Vector2(0.5, 8.0), Color(INK, 0.30 + 0.22 * focus), 1.0)
		if focus > 0.01:
			var tx := w - 4.5
			draw_line(Vector2(tx - 2.5, rule_y + 6.0), Vector2(tx + 2.5, rule_y + 6.0), Color(BLUE, 0.56 * focus), 1.0)
			draw_line(Vector2(tx, rule_y + 3.5), Vector2(tx, rule_y + 8.5), Color(BLUE, 0.56 * focus), 1.0)
	# Tactile hover: 2px left Klein-blue accent bar + sweeping hairline rule.
	if focus > 0.01:
		var bar_h := roundf((h - 4.0) * ease)
		var bar_top := (h - bar_h) if exit else 0.0
		draw_rect(Rect2(0.0, bar_top, 2.0, bar_h), BLUE)
		var sweep_y := (h - 1.5) if exit else 0.0
		draw_rect(Rect2(0.0, sweep_y, roundf(w * ease), 1.5), BLUE)
	var mid := roundf(h * 0.5)
	var pad := (10.0 if wide else (4.0 if exit else 6.0)) + roundf(5.0 * ease)
	var tag_y := mid - (6.0 if exit else 8.0)
	var head_y := mid + (13.0 if exit else 15.0)
	var tag_size := 9
	var numeral := "%02d" % index
	draw_string(_tag_font, Vector2(pad, tag_y), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size,
		Color(BLUE, 0.90 + 0.10 * focus))
	var label := tag.get_slice("//", 1).strip_edges()
	var after := _tag_font.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size).x + pad
	draw_string(_tag_font, Vector2(after, tag_y), "  /  " + label, HORIZONTAL_ALIGNMENT_LEFT,
		maxf(10.0, w - after - 18.0), tag_size, Color(SLATE, 0.78 + 0.18 * focus))
	var head_size := (15 if w < 156.0 else 16) if exit else (18 if h < 54.0 else 20)
	var ink := INK.lerp(BLUE, focus * 0.88)
	draw_string(_heading_font, Vector2(pad - 1.0, head_y), heading, HORIZONTAL_ALIGNMENT_LEFT,
		maxf(20.0, w - pad - 24.0), head_size, ink)
	if available:
		var tail := _heading_font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, head_size).x
		_diamond(Vector2(minf(pad + tail + 8.0, w - 30.0), head_y - head_size * 0.34), 3.0, BLUE)
	if wide and not caption.is_empty():
		draw_string(ThemeFactory.TYPEFACE, Vector2(w * 0.38, head_y - 1.0), caption,
			HORIZONTAL_ALIGNMENT_RIGHT, w * 0.62 - 36.0, 12, Color(SLATE, 0.90))
	elif below:
		draw_string(ThemeFactory.TYPEFACE, Vector2(pad, h + 12.0), caption, HORIZONTAL_ALIGNMENT_LEFT,
			w + 18.0, 10, Color(INK, focus * 0.92))
	_draw_arrow(Vector2(w - (10.0 if wide else 4.0) + 3.0 * ease, head_y - head_size * 0.34), ease, exit)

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

func _draw_launch(focus: float) -> void:
	var w := size.x
	var h := size.y
	var ease := 1.0 - pow(1.0 - focus, 3.0)
	var paper := FROST
	if button_pressed:
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.22))
	# Crisp architectural 1px perimeter hairline + corner '+' registration crosshairs.
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(paper, 0.28 + 0.26 * ease), false, 1.0)
	draw_line(Vector2(1.0, 1.5), Vector2(w - 1.0, 1.5), Color(paper, 0.16 + 0.14 * ease), 1.0)
	var tick_col := Color(paper, 0.44 + 0.36 * ease)
	for cp: Vector2 in [Vector2(6.5, 6.5), Vector2(w - 6.5, 6.5), Vector2(6.5, h - 6.5), Vector2(w - 6.5, h - 6.5)]:
		draw_line(cp + Vector2(-2.5, 0.0), cp + Vector2(2.5, 0.0), tick_col, 1.0)
		draw_line(cp + Vector2(0.0, -2.5), cp + Vector2(0.0, 2.5), tick_col, 1.0)
	# Fine architectural hairlines engraved directly into flat Klein-blue pigment.
	var tag_y := roundf(h * 0.24)
	draw_string(_tag_font, Vector2(18.0, tag_y), "01  /  INITIATE DIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
		Color(paper, 0.78 + 0.20 * ease))
	var rule_x := 18.0 + _tag_font.get_string_size("01  /  INITIATE DIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0
	if w - 16.0 > rule_x + 8.0:
		draw_line(Vector2(rule_x, tag_y - 3.0), Vector2(w - 16.0, tag_y - 3.0), Color(paper, 0.28 + 0.30 * ease), 1.0)
	var head_size := 24 if h >= 58.0 else 21
	var head_y := roundf(h * 0.63)
	draw_string(_heading_font, Vector2(17.0 + roundf(4.0 * ease), head_y), heading,
		HORIZONTAL_ALIGNMENT_LEFT, -1, head_size, paper)
	var subtitle_size := 9
	while subtitle_size > 8 and _tag_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x > w - 58.0:
		subtitle_size -= 1
	draw_string(_tag_font, Vector2(18.0, roundf(h * 0.86)), caption, HORIZONTAL_ALIGNMENT_LEFT,
		w - 50.0, subtitle_size, Color(paper, 0.80 + 0.16 * ease))
	var arrow_y := roundf(head_y - head_size * 0.34) + 0.5
	var tip := Vector2(roundf(w - 20.0 + 6.0 * ease), arrow_y)
	draw_line(Vector2(tip.x - 24.0 - 12.0 * ease, arrow_y), tip, paper, 1.5, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-6.0, -6.0), tip, tip + Vector2(-6.0, 6.0)]), paper, 1.5, true)
	draw_line(Vector2(tip.x - 24.0 - 12.0 * ease, arrow_y - 3.0), Vector2(tip.x - 24.0 - 12.0 * ease, arrow_y + 3.0), Color(paper, 0.58 + 0.30 * ease), 1.0)
	if ease > 0.02:
		draw_line(Vector2(tip.x + 2.5, arrow_y - 4.0), Vector2(tip.x + 2.5, arrow_y + 4.0), Color(paper, 0.65 * ease), 1.0)
	# Bottom edge subtle coordinate ticks (clear of subtitle copy).
	for i in 4:
		var bx := w - 16.0 - float(i) * 7.0
		var bh := 4.5 if i == 0 else 2.5
		draw_line(Vector2(bx, h - 1.0), Vector2(bx, h - 1.0 - bh), Color(paper, 0.36 + 0.32 * ease), 1.0)
	draw_line(Vector2(0.0, h - 0.5), Vector2(w, h - 0.5), Color(INK, 0.28), 1.0)
	if focus > 0.01:
		draw_rect(Rect2(0.0, h - 2.0, roundf(w * ease), 2.0), paper)
		draw_rect(Rect2(0.0, 0.0, 2.0, roundf(h * ease)), Color(paper, 0.88))

func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)
