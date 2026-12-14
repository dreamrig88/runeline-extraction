class_name TitleIntroOverlay
extends Control

signal progress_changed(progress: float, preview: bool)

const LOGO := preload("res://assets/art/title_runeline_italic.png")
const SNOW := preload("res://assets/shaders/snow_submersion.gdshader")
const PAPER := Color("f9fafd")
const BLUE := Color("437ad9")
const REVEAL_SECONDS := 1.15

var _material := ShaderMaterial.new()
var _storm := Control.new()
var _prompt := Label.new()
var _progress := 0.0
var _elapsed := 0.0
var _time := 0.0
var _entering := false
var _preview := false
var _returning := false
var _stars := PackedVector2Array()

func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	# Anchor the glints to the ink strokes, not to the transparent PNG margins.
	var ink := LOGO.get_image()
	var rng := RandomNumberGenerator.new()
	rng.seed = 915
	for i in 26:
		var point := Vector2.ZERO
		for attempt in 50:
			point = Vector2(rng.randf_range(0.23, 0.78), rng.randf_range(0.27, 0.62))
			if ink.get_pixelv(Vector2i(point * LOGO.get_size())).a > 0.55:
				break
		_stars.append(point - Vector2(0.5, 0.5))
	_prompt.text = "CLICK ANYWHERE  //  轻触画面，步入雪原"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color("425782"))
	add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = GROW_DIRECTION_BOTH
	_prompt.offset_top = -85
	_prompt.offset_bottom = -59
	var veil := ColorRect.new()
	_material.shader = SNOW
	veil.material = _material
	for layer in [veil, _storm]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.mouse_filter = MOUSE_FILTER_IGNORE
	_storm.draw.connect(_draw_storm)
	hide()
	set_process(false)

func show_title(fade_in := false) -> void:
	_preview = false
	_entering = false
	_elapsed = 0.0
	_time = 0.0
	var skip := DisplayServer.get_name() == "headless"
	_returning = fade_in and not skip
	modulate.a = 0.0 if _returning else 1.0
	_seek(2.0 if skip else 0.0)

func set_preview_state(progress_val: float) -> void:
	_preview = true
	_entering = false
	_returning = false
	modulate.a = 1.0
	_time = 1.25
	_seek(clampf(progress_val, 0.0, 2.0))

func _input(event: InputEvent) -> void:
	if not visible or _preview:
		return
	if not _entering and event.is_pressed():
		if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) \
				or event is InputEventScreenTouch \
				or (event is InputEventKey and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
			_entering = true
			AudioManager.play_sfx("sfx_refine", 1.28, -4.0)
	# Swallow emulated touch/mouse pairs and keyboard focus traversal during whiteout.
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_time += delta
	if _returning:
		# Keep Home intact behind the paper until it becomes fully opaque.
		modulate.a = smoothstep(0.0, 0.32, _time)
		if _time >= 0.32:
			_returning = false
			_seek(0.0)
		return
	if _entering:
		_elapsed += delta
		_seek(_elapsed if _elapsed < 1.0 else minf(2.0, 1.0 + (_elapsed - 1.0) / REVEAL_SECONDS))
	else:
		_update_paper()

func _seek(value: float) -> void:
	_progress = value
	visible = value < 2.0
	set_process(visible and not _preview)
	_material.set_shader_parameter("progress", value)
	_update_paper()
	_storm.queue_redraw()
	if not _returning:
		progress_changed.emit(value, _preview)

func _update_paper() -> void:
	_prompt.modulate.a = (0.60 + 0.16 * sin(_time * 1.7)) * (1.0 - smoothstep(0.0, 0.29, _progress))
	queue_redraw()

func _draw() -> void:
	if _progress >= 1.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for i in 35:
		var pos := Vector2(fposmod(i * 0.618 + sin(_time * 0.3 + i) * 0.02, 1.0),
			fposmod(i * 0.413 + _time * (0.012 + i % 5 * 0.003), 1.0)) * size
		draw_circle(pos, 0.85 + i % 4 * 0.42, Color(BLUE, 0.08 + 0.06 * sin(i + _time)), true, -1, true)

	var pull := smoothstep(0.0, 1.0, _progress)
	var center := size * 0.5 + Vector2(13, -9) * pull
	var extent := LOGO.get_size() * minf(size.x / 1280.0, size.y / 720.0) * 0.83 * (1.0 + 0.18 * pull)
	draw_texture_rect(LOGO, Rect2(center - extent * 0.5, extent), false)
	for i in _stars.size():
		var point := center + _stars[i] * extent
		var phase := i * 2.4 + _time * (1.2 + i % 5 * 0.29)
		var pulse := pow(maxf(0.0, sin(phase)), 6.0)
		draw_circle(point + Vector2(cos(phase * 0.4) * 11.0, sin(phase * 0.32) * 23.0),
			0.9, Color(BLUE, 0.16 + 0.38 * pulse), true, -1, true)
		if pulse < 0.02:
			continue
		var r := (4.0 + i % 4) * sqrt(pulse)
		draw_circle(point, r, Color(BLUE, 0.09 * pulse), true, -1, true)
		draw_set_transform(point, 0.12, Vector2(r * 0.74, r))
		draw_colored_polygon(PackedVector2Array([Vector2.UP, Vector2(0.16, -0.16), Vector2.RIGHT,
			Vector2(0.16, 0.16), Vector2.DOWN, Vector2(-0.16, 0.16), Vector2.LEFT, Vector2(-0.16, -0.16)]),
			Color(Color.WHITE, pulse))
		draw_set_transform(Vector2.ZERO)

func _draw_storm() -> void:
	var gust := sin(PI * _progress)
	var strength := gust * gust
	if strength < 0.001:
		return
	for i in 215:
		var angle := i * 2.4 + _progress * (0.6 + (i % 7) * 0.12)
		var uv: Vector2
		if _progress > 1.0:
			var radius := 0.72 * (_progress - 1.0) + fposmod(i * 0.343, 1.0) * 0.48 - 0.24
			uv = Vector2(0.5, 0.5) + Vector2.from_angle(angle) * radius
		else:
			var travel := _progress * (0.55 + i % 8 * 0.085)
			uv = Vector2(fposmod(i * 0.618 + travel, 1.2), fposmod(i * 0.343 - travel * 0.5, 1.2)) - Vector2(0.1, 0.1)
		var pos := size * uv + Vector2.from_angle(angle * 2.0) * 66.0
		var r := 0.7 + (i % 9) * 0.34
		_storm.draw_circle(pos, r * 1.7, Color(0.64, 0.8, 1.0, 0.16 * strength), true, -1, true)
		_storm.draw_circle(pos, r, Color(Color.WHITE, strength * 0.95), true, -1, true)
