class_name TitleIntroOverlay
extends Control

signal progress_changed(progress: float, preview: bool)
signal home_lock_changed

const LOGO := preload("res://assets/art/title_runeline_italic.png")
const SNOW := preload("res://assets/shaders/snow_submersion.gdshader")
const SNOW_FLOW := preload("res://assets/textures/snow_flow_tile.png")
const SNOW_DISSOLVE := preload("res://assets/textures/snow_dissolve_mask.png")
const GRAIN := preload("res://assets/shaders/film_grain_overlay.gdshader")
const PAPER := Color("f8f9fc")
const BLUE := Color("437ad9")
const BURIAL_SECONDS := 0.92
const REVEAL_SECONDS := 1.58
const DURATION := BURIAL_SECONDS + REVEAL_SECONDS
const HOME_READY := 1.84
const DUST := 90
const NEEDLES := 130
const FLAKES := 24
const GLINTS := 28
const PEELED := 54
const TOTAL := DUST + NEEDLES + FLAKES

var _diamond := PackedVector2Array([Vector2.UP, Vector2(0.14, -0.14), Vector2.RIGHT,
	Vector2(0.14, 0.14), Vector2.DOWN, Vector2(-0.14, 0.14), Vector2.LEFT, Vector2(-0.14, -0.14)])

var _material := ShaderMaterial.new()
var _grain := ShaderMaterial.new()
var _veil := ColorRect.new()
var _film := ColorRect.new()
var _storm := Control.new()
var _prompt := Label.new()
var _progress := 0.0
var _elapsed := 0.0
var _time := 0.0
var _velocity := 0.0
var reduced_motion := false
var _entering := false
var _preview := false
var _returning := false
var _stars := PackedVector2Array()
var _seeds := PackedVector2Array()
var _wind := PackedVector2Array()
var _depth := PackedFloat32Array()
var _bokeh := GradientTexture2D.new()
var _safe_bottom := 0
var _film_player: IntroFilm

func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_material.shader = SNOW
	_seed_storm()
	_prompt.text = "CLICK ANYWHERE  //  轻触画面，步入雪原"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color("425782"))
	_prompt.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = GROW_DIRECTION_BOTH
	_prompt.offset_top = -85
	_prompt.offset_bottom = -59
	_veil.material = _material
	_grain.shader = GRAIN
	_grain.set_shader_parameter("strength", 0.022)
	_film.material = _grain
	for layer in [_veil, _storm, _film]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.mouse_filter = MOUSE_FILTER_IGNORE
	_storm.draw.connect(_draw_storm)
	hide()
	set_process(false)

func _seed_storm() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 915
	var ink := LOGO.get_image()
	_stars.resize(GLINTS + PEELED)
	for i in _stars.size():
		# Sample the script only, keeping the small subtitle and rule intact.
		var left := 0.66 if i >= GLINTS and i % 3 == 0 else 0.235
		_stars[i] = _stars[0]
		for attempt in 256:
			var point := Vector2(rng.randf_range(left, 0.786), rng.randf_range(0.22, 0.635))
			if ink.get_pixelv(Vector2i(point * LOGO.get_size())).a > 0.38:
				_stars[i] = point - Vector2(0.5, 0.5)
				break
	_seeds.resize(TOTAL)
	_wind.resize(TOTAL)
	_depth.resize(TOTAL)
	for i in TOTAL:
		_seeds[i] = Vector2(rng.randf(), rng.randf())
		_depth[i] = rng.randf()
		_wind[i] = Vector2(1.0, rng.randf_range(-0.36, -0.09)) * (0.6 + 0.74 * _depth[i])

	# Bind ComfyUI seamless 512x512 organic snow-flow and Risograph halftone dissolve maps.
	_material.set_shader_parameter(&"flow_tex", SNOW_FLOW)
	_material.set_shader_parameter(&"dissolve_tex", SNOW_DISSOLVE)
	_bokeh.width = 48
	_bokeh.height = 48
	_bokeh.fill = GradientTexture2D.FILL_RADIAL
	_bokeh.fill_from = Vector2(0.5, 0.5)
	_bokeh.fill_to = Vector2(1.0, 0.5)
	_bokeh.gradient = Gradient.new()
	_bokeh.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.0)])

static func progress_at(seconds: float) -> float:
	if seconds < BURIAL_SECONDS:
		var u := maxf(0.0, seconds / BURIAL_SECONDS)
		return 0.15 * u + 0.85 * pow(u, 2.35)
	var u := clampf((seconds - BURIAL_SECONDS) / REVEAL_SECONDS, 0.0, 1.0)
	return 1.0 + u

static func _seconds_at(p: float) -> float:
	if p >= 1.0:
		return BURIAL_SECONDS + REVEAL_SECONDS * (p - 1.0)
	# The mixed power curve only needs inversion on explicit preview seeks.
	var lo := 0.0
	var hi := BURIAL_SECONDS
	for i in 24:
		var mid := (lo + hi) * 0.5
		if progress_at(mid) < p:
			lo = mid
		else:
			hi = mid
	return lo

static func _speed_at(seconds: float) -> float:
	# Derivative in progress units per second, normalized to the incoming peak.
	const PEAK := (0.15 + 0.85 * 2.35) / BURIAL_SECONDS
	if seconds <= BURIAL_SECONDS:
		return (0.15 + 0.85 * 2.35 * pow(seconds / BURIAL_SECONDS, 1.35)) / (BURIAL_SECONDS * PEAK)
	return 0.0

func _cleanup_film() -> void:
	if _film_player != null:
		if is_instance_valid(_film_player):
			_film_player.queue_free()
		_film_player = null

func show_title(fade_in := false) -> void:
	_cleanup_film()
	_preview = false
	_entering = false
	_elapsed = 0.0
	_time = 0.0
	var skip := DisplayServer.get_name() == "headless"
	_returning = fade_in and not skip
	modulate.a = 0.0 if _returning else 1.0
	_grain.set_shader_parameter(&"preview_frame", -1.0)
	_seek(2.0 if skip else 0.0)

func set_preview_state(progress_val: float) -> void:
	_cleanup_film()
	_preview = true
	_entering = false
	_returning = false
	modulate.a = 1.0
	var p := clampf(progress_val, 0.0, 2.0)
	_elapsed = _seconds_at(p)
	_time = 1.25 + _elapsed
	_grain.set_shader_parameter(&"preview_frame", floorf(_time * 10.0))
	_seek(p)

func blocks_home() -> bool:
	return visible and _progress < HOME_READY

func hub_bgm() -> String:
	return "title" if blocks_home() and not _entering else "home"

func replay_entrance() -> void:
	show_title()
	if visible:
		_begin()

func _begin() -> void:
	_returning = false
	modulate.a = 1.0
	_entering = true
	if reduced_motion:
		AudioManager.set_bgm("home")
		_elapsed = DURATION
		_seek(2.0)
		return
	if not _preview and IntroFilm.supported(size):
		var film := IntroFilm.new()
		if film.prepare():
			_film_player = film
			_prompt.visible = false
			_veil.visible = false
			_storm.visible = false
			_film.visible = false
			film.world_ready.connect(func() -> void:
				progress_changed.emit(2.0, false)
			)
			film.finished_film.connect(func() -> void:
				_film_player = null
				_seek(2.0)
			)
			add_child(film)
			return
		film.free()
	AudioManager.set_bgm("home")
	AudioManager.play_snow_transition()

func _input(event: InputEvent) -> void:
	if not visible or _preview or mouse_filter == MOUSE_FILTER_IGNORE:
		return
	# This overlay consumes input before it reaches the autoload.
	if event.is_pressed():
		AudioManager.ensure_bgm_playing()
	var confirm: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) \
			or event is InputEventScreenTouch \
			or (event is InputEventKey and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])
	if confirm and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not _entering:
			_begin()
		elif _film_player != null:
			_film_player.skip()
		elif _elapsed > 0.12:
			_elapsed = DURATION
			_seek(2.0)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_time += delta
	if _returning:
		modulate.a = smoothstep(0.0, 0.32, _time)
		if _time >= 0.32:
			_returning = false
			_seek(0.0)
		return
	if _film_player != null:
		if not _film_player.has_first_frame():
			queue_redraw()
		return
	if _entering:
		_elapsed = minf(_elapsed + delta, DURATION)
		_seek(progress_at(_elapsed))
	else:
		_update_paper()

func _seek(value: float) -> void:
	var locked := blocks_home()
	_progress = value
	_velocity = _speed_at(_elapsed) if value > 0.0 and value < 2.0 else 0.0
	mouse_filter = MOUSE_FILTER_STOP if value < HOME_READY else MOUSE_FILTER_IGNORE
	visible = value < 2.0
	set_process(visible and not _preview)
	_veil.visible = value > 0.0 and value < 1.0
	_storm.visible = value < 1.0
	_material.set_shader_parameter(&"progress", value)
	_film.visible = value < 1.0
	_update_paper()
	if not _returning:
		progress_changed.emit(value, _preview)
	if locked != blocks_home():
		AudioManager.set_bgm(hub_bgm())
		home_lock_changed.emit()

func _update_paper() -> void:
	_prompt.modulate.a = (0.60 + 0.16 * sin(_time * 1.7)) * (1.0 - smoothstep(0.0, 0.29, _progress))
	queue_redraw()
	_storm.queue_redraw()

func set_insets(insets: Dictionary) -> void:
	_safe_bottom = maxi(0, int(insets.get("bottom", 0)))
	_prompt.offset_top = -(85 + _safe_bottom)
	_prompt.offset_bottom = -(59 + _safe_bottom)

func _extent() -> Vector2:
	var portrait := size.y > size.x * 1.05
	var fit := minf(size.x / 1280.0, size.y / 720.0) * (0.92 if portrait else 0.83)
	return LOGO.get_size() * fit * (1.0 + 0.24 * minf(_progress, 1.0))

func _draw() -> void:
	if _progress >= 1.0 or (_film_player != null and _film_player.has_first_frame()):
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var center := size * 0.5 + Vector2(13, -9) * _progress
	var extent := _extent()
	var rect := Rect2(center - extent * 0.5, extent)
	var dispersion := smoothstep(0.33, 0.95, _progress)
	if dispersion > 0.0:
		var offset := Vector2(8, -2) * dispersion
		draw_texture_rect(LOGO, Rect2(rect.position + offset, extent), false, Color(Color.WHITE, 0.22 * dispersion))
		draw_texture_rect(LOGO, Rect2(rect.position - offset * 0.42, extent), false, Color(BLUE, 0.12 * dispersion))
	draw_texture_rect(LOGO, rect, false, Color(Color.WHITE, 1.0 - 0.48 * dispersion))
	for i in GLINTS:
		var phase := i * 2.4 + _time * (1.2 + i % 5 * 0.29)
		var pulse := pow(maxf(0.0, sin(phase)), 9.0)
		if pulse < 0.035:
			continue
		var point := center + _stars[i] * extent
		var r := (5.0 + i % 5) * sqrt(pulse)
		draw_circle(point, r * 0.7, Color(BLUE, 0.13 * pulse))
		draw_set_transform(point, 0.16, Vector2(r * 0.74, r))
		draw_colored_polygon(_diamond, Color(0.94, 0.98, 1.0, pulse))
		draw_set_transform(Vector2.ZERO)

func _drift(i: int, distance: float) -> Vector2:
	var uv := _seeds[i] + _wind[i] * (distance + _time * 0.013)
	return Vector2(fposmod(uv.x, 1.2) - 0.1, fposmod(uv.y, 1.2) - 0.1) * size

func _draw_storm() -> void:
	# Clear the remaining ice trails before the blank sheet takes over.
	var fade := 1.0 - smoothstep(0.68, 1.0, _progress)
	var gust := smoothstep(0.0, 0.78, _progress)
	var tint := BLUE.lerp(Color("bdd8fb"), gust)
	var exposure := (1.0 + 78.0 * _velocity * smoothstep(0.0, 0.58, _progress))
	for i in DUST:
		var pos := _drift(i, _progress * 0.22)
		var twinkle := 0.72 + 0.28 * sin(_time * 2.8 + i)
		_storm.draw_circle(pos, 0.6 + _depth[i] * 0.6, Color(tint, (0.28 + gust * 0.38) * fade * twinkle))

	var extent := _extent()
	var center := size * 0.5 + Vector2(13, -9) * minf(_progress, 1.0)
	for j in NEEDLES:
		var i := DUST + j
		var pos: Vector2
		var alpha := (0.48 + 0.45 * _depth[i]) * fade
		if j < PEELED:
			var age := fposmod(_seeds[i].x + _time * 0.31, 1.0)
			var launch := maxf(0.0, _progress - 0.28 * _seeds[i].y)
			pos = center + _stars[GLINTS + j] * extent
			pos += _wind[i] * (age * 56.0 + launch * size.x * 0.48)
			pos.y -= age * age * (8.0 + _depth[i] * 27.0)
			alpha *= sin(age * PI) * (0.48 + 0.52 * gust)
		else:
			if _progress == 0.0:
				continue
			pos = _drift(i, _progress * 0.69)
			alpha *= smoothstep(0.0, 0.48, _progress)
		var tail := _wind[i] * exposure
		var joint := pos - tail * 0.32
		var width := 0.78 + 0.68 * _depth[i]
		_storm.draw_line(pos - tail, joint, Color(tint, alpha * 0.27), width, true)
		_storm.draw_line(joint, pos, Color(tint, alpha * 0.67), width, true)
		_storm.draw_circle(pos, width, Color(Color.WHITE, alpha * (0.7 + 0.3 * sin(i + _time * 5.0))))
	if _progress > 0.0:
		for i in range(DUST + NEEDLES, TOTAL):
			var pos := _drift(i, _progress * 1.13)
			var r := (5.0 + _depth[i] * 12.0) * (0.76 + _velocity)
			var half := Vector2(r * (1.0 + 1.4 * _velocity), r)
			_storm.draw_texture_rect(_bokeh, Rect2(pos - half, half * 2.0), false,
				Color(0.83, 0.92, 1.0, fade * gust * (0.28 + 0.26 * _velocity)))
