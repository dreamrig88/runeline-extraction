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
const FROST_TINT := Color("dce8ff")
const SILK_SHADOW := Color("8fb2e8")
const BURIAL_SECONDS := 0.92
const REVEAL_SECONDS := 1.58
const DURATION := BURIAL_SECONDS + REVEAL_SECONDS
const HOME_READY := 1.84
const MIST_MOTES := 46
const RIBBONS := 78
const PEELED := 32
const FLAKES := 26
const GLINTS := 24
const TOTAL := MIST_MOTES + RIBBONS + FLAKES
const RIBBON_VERTS := 15
const PREBAKED_STARS := [
	Vector2(-0.1481, -0.0590), Vector2(-0.0328, 0.1105), Vector2(0.0778, -0.1769), Vector2(-0.0168, 0.0250), Vector2(-0.1717, -0.0129), Vector2(-0.1562, 0.0618), Vector2(-0.2328, 0.1126), Vector2(0.1652, 0.0404),
	Vector2(-0.2421, -0.0719), Vector2(0.0667, 0.1064), Vector2(-0.1217, 0.0581), Vector2(-0.2258, -0.0265), Vector2(-0.1594, 0.0773), Vector2(0.2048, 0.0672), Vector2(0.2517, 0.1119), Vector2(-0.0047, 0.0750),
	Vector2(-0.0535, 0.0804), Vector2(0.2348, 0.0971), Vector2(0.1642, 0.1051), Vector2(-0.0518, 0.0085), Vector2(0.1136, 0.0367), Vector2(-0.1176, 0.0533), Vector2(-0.0881, 0.0395), Vector2(0.1460, -0.1197),
	Vector2(0.2248, 0.0172), Vector2(0.1496, -0.1250), Vector2(-0.1530, -0.0684), Vector2(0.2310, 0.0458), Vector2(0.1875, 0.0482), Vector2(0.1499, -0.1183), Vector2(0.2118, 0.0126), Vector2(0.2135, -0.1907),
	Vector2(0.0789, -0.1902), Vector2(0.2076, 0.0363), Vector2(0.1918, -0.2456), Vector2(0.2492, 0.0635), Vector2(0.2337, 0.0363), Vector2(0.2216, 0.1145), Vector2(-0.2426, -0.1084), Vector2(0.1358, -0.0355),
	Vector2(0.1909, -0.1350), Vector2(0.2453, 0.0718), Vector2(0.1558, 0.0768), Vector2(0.2594, 0.1048), Vector2(-0.1063, 0.0076), Vector2(0.2568, 0.0513), Vector2(0.1419, -0.0768), Vector2(0.2514, 0.0676),
	Vector2(0.2132, 0.0434), Vector2(0.1269, 0.1058), Vector2(0.0945, 0.0852), Vector2(0.1414, -0.2715), Vector2(0.1530, -0.1351), Vector2(0.1241, -0.0489), Vector2(0.1466, -0.1177), Vector2(0.1494, -0.1090)]
const PREBAKED_GLINT_META := [
	Vector3(-0.3428, 0.7828, 4.1489), Vector3(-0.2748, 1.2619, 2.8806), Vector3(0.1526, 0.9732, 2.5732), Vector3(-0.0458, 1.0548, 3.7731), Vector3(-0.3536, 1.3187, 2.9547), Vector3(0.3622, 1.0451, 3.4000),
	Vector3(0.2122, 0.6529, 2.9598), Vector3(-0.1045, 1.3599, 2.5038), Vector3(-0.2237, 0.8672, 4.3736), Vector3(0.6613, 1.0242, 2.9689), Vector3(0.2227, 0.8008, 2.2146), Vector3(0.1056, 1.3695, 2.7911),
	Vector3(-0.3852, 0.9480, 3.0349), Vector3(0.2543, 1.1480, 2.9993), Vector3(-0.1977, 1.2629, 2.6243), Vector3(0.0029, 0.7785, 4.0753), Vector3(-0.2477, 1.0762, 2.7220), Vector3(-0.0651, 0.9389, 4.0327),
	Vector3(-0.0403, 1.2785, 3.5590), Vector3(-0.1988, 1.0865, 4.3682), Vector3(0.5213, 1.2852, 2.1759), Vector3(-0.2165, 1.3553, 3.5224), Vector3(0.2280, 1.1567, 3.0363), Vector3(0.3124, 1.0916, 3.6378)]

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
var _glint_meta := PackedVector3Array()
var _seeds := PackedVector2Array()
var _wind := PackedVector2Array()
var _swirl := PackedVector2Array()
var _depth := PackedFloat32Array()
var _bokeh := GradientTexture2D.new()
var _safe_bottom := 0
var _film_player: IntroFilm

func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	_material.shader = SNOW
	_seed_storm()
	_prompt.text = "轻触画面，步入雪原" if DisplayServer.is_touchscreen_available() else "CLICK ANYWHERE  //  轻触画面，步入雪原"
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
	_stars = PackedVector2Array(PREBAKED_STARS)
	_glint_meta = PackedVector3Array(PREBAKED_GLINT_META)
	_seeds.resize(TOTAL)
	_wind.resize(TOTAL)
	_swirl.resize(TOTAL)
	_depth.resize(TOTAL)
	for i in TOTAL:
		_seeds[i] = Vector2(rng.randf(), rng.randf())
		_depth[i] = pow(rng.randf(), 1.12)
		_wind[i] = Vector2(1.0, rng.randf_range(-0.34, -0.07)).normalized() * (0.58 + 0.80 * _depth[i])
		_swirl[i] = Vector2(rng.randf_range(0.75, 1.48), rng.randf_range(0.0, TAU))
	_material.set_shader_parameter(&"flow_tex", SNOW_FLOW)
	_material.set_shader_parameter(&"dissolve_tex", SNOW_DISSOLVE)
	_bokeh.width = 64
	_bokeh.height = 64
	_bokeh.fill = GradientTexture2D.FILL_RADIAL
	_bokeh.fill_from = Vector2(0.5, 0.5)
	_bokeh.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.64, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.56), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
	_bokeh.gradient = grad

static func progress_at(seconds: float) -> float:
	if seconds < BURIAL_SECONDS:
		var u := clampf(seconds / BURIAL_SECONDS, 0.0, 1.0)
		# Silken ease-in -> mid-gust whip -> cushioned whiteout S-curve.
		var w := pow(u, 1.18)
		var s := w * w * (3.0 - 2.0 * w)
		return 0.05 * u + 0.95 * s
	var u := clampf((seconds - BURIAL_SECONDS) / REVEAL_SECONDS, 0.0, 1.0)
	var smooth := u * u * (3.0 - 2.0 * u)
	var decel := 1.0 - pow(1.0 - u, 2.2)
	return 1.0 + lerpf(smooth, decel, 0.58)

static func _seconds_at(p: float) -> float:
	var target := clampf(p, 0.0, 2.0)
	if target <= 0.0:
		return 0.0
	if target >= 2.0:
		return DURATION
	var lo := 0.0 if target < 1.0 else BURIAL_SECONDS
	var hi := BURIAL_SECONDS if target < 1.0 else DURATION
	for i in 26:
		var mid := (lo + hi) * 0.5
		if progress_at(mid) < target:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5

static func _speed_at(seconds: float) -> float:
	if seconds <= 0.0 or seconds >= DURATION:
		return 0.0
	var a := maxf(0.0, seconds - 0.012)
	var b := minf(DURATION, seconds + 0.012)
	return clampf(((progress_at(b) - progress_at(a)) / maxf(b - a, 0.001)) / 1.72, 0.0, 1.15)

func _cleanup_film() -> void:
	if _film_player != null and is_instance_valid(_film_player):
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
	_grain.set_shader_parameter(&"preview_frame", floorf(_time * 8.0))
	_seek(p)

func blocks_home() -> bool:
	return visible and _progress < HOME_READY

func is_film_active() -> bool:
	return _film_player != null and is_instance_valid(_film_player)

func hub_bgm() -> String:
	return "title" if blocks_home() and not _entering else "home"

func replay_entrance() -> void:
	_cleanup_film(); _preview = false; _entering = false; _returning = false
	_elapsed = 0.0; _time = 0.0; modulate.a = 1.0
	_grain.set_shader_parameter(&"preview_frame", -1.0)
	if DisplayServer.get_name() == "headless":
		_seek(2.0); return
	_progress = 0.0; mouse_filter = MOUSE_FILTER_STOP; visible = true; set_process(true); _begin()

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
			film.world_ready.connect(func() -> void: progress_changed.emit(2.0, false))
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
	_storm.visible = value < 1.36
	_material.set_shader_parameter(&"progress", value)
	_film.visible = value < 1.0
	_update_paper()
	if not _returning:
		progress_changed.emit(value, _preview)
	if locked != blocks_home():
		AudioManager.set_bgm(hub_bgm())
		home_lock_changed.emit()

func _update_paper() -> void:
	_prompt.modulate.a = (0.58 + 0.15 * sin(_time * 1.55)) * (1.0 - smoothstep(0.0, 0.27, _progress))
	queue_redraw()
	_storm.queue_redraw()

func set_insets(insets: Dictionary) -> void:
	_safe_bottom = maxi(0, int(insets.get("bottom", 0)))
	_prompt.offset_top = -(85 + _safe_bottom)
	_prompt.offset_bottom = -(59 + _safe_bottom)

func _extent() -> Vector2:
	var portrait := size.y > size.x * 1.05
	var fit := minf(size.x / 1280.0, size.y / 720.0) * (0.92 if portrait else 0.83)
	var swell := smoothstep(0.0, 1.0, minf(_progress, 1.0))
	return LOGO.get_size() * fit * (1.0 + 0.20 * swell)

func _draw() -> void:
	if _progress >= 1.0 or (_film_player != null and _film_player.has_first_frame()):
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for m in 3:
		var drift_x := fposmod(0.24 + m * 0.31 + _time * (0.011 + m * 0.004), 1.4) - 0.2
		var drift_y := 0.34 + m * 0.16 + 0.04 * sin(_time * 0.42 + m * 1.9)
		var mist_pos := Vector2(drift_x * size.x, drift_y * size.y)
		var tilt := -0.21 + 0.07 * sin(_time * 0.35 + m * 2.1)
		draw_set_transform(mist_pos, tilt, Vector2(size.x * (0.30 + m * 0.06) / 32.0, size.y * (0.11 + m * 0.025) / 32.0))
		draw_texture_rect(_bokeh, Rect2(-32.0, -32.0, 64.0, 64.0), false, Color(0.80, 0.88, 0.99, 0.042 - m * 0.008))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var lift := smoothstep(0.0, 1.0, _progress)
	var center := size * 0.5 + Vector2(18.0 * lift, -11.0 * lift + 2.2 * sin(_time * 0.85) * (1.0 - lift))
	var extent := _extent()
	var rect := Rect2(center - extent * 0.5, extent)
	var dispersion := smoothstep(0.22, 0.94, _progress)
	if dispersion > 0.0:
		var gust_off := Vector2(6.5, -2.4) * dispersion
		draw_texture_rect(LOGO, Rect2(rect.position + gust_off, extent), false, Color(FROST_TINT, 0.24 * dispersion))
		draw_texture_rect(LOGO, Rect2(rect.position - gust_off * 0.42, extent), false, Color(BLUE, 0.12 * dispersion))
	draw_texture_rect(LOGO, rect, false, Color(Color.WHITE, 1.0 - 0.46 * dispersion))
	var calm_fade := 1.0 - smoothstep(0.45, 0.92, _progress)
	for i in GLINTS:
		var meta := _glint_meta[i]
		var wave := 0.5 + 0.5 * sin(i * 2.37 + _time * (0.86 + (i % 5) * 0.19))
		var pulse := pow(wave, 3.6) * calm_fade
		if pulse < 0.03:
			continue
		var sublimate := Vector2(1.0, -0.42) * ((1.0 - wave) * 4.5 * meta.y)
		var point := center + _stars[i] * extent + sublimate
		var r := (7.5 + (i % 4) * 2.4) * meta.y * (0.74 + 0.40 * pulse)
		var angle := meta.x + 0.14 * sin(_time * 0.65 + i)
		draw_texture_rect(_bokeh, Rect2(point - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.52, 0.72, 0.98, 0.25 * pulse))
		draw_set_transform(point, angle, Vector2(r * meta.z / 32.0, r * 0.32 / 32.0))
		draw_texture_rect(_bokeh, Rect2(-32.0, -32.0, 64.0, 64.0), false, Color(0.96, 0.99, 1.0, 0.84 * pulse))
		draw_set_transform(point, angle + 1.18, Vector2(r * 1.05 / 32.0, r * 0.25 / 32.0))
		draw_texture_rect(_bokeh, Rect2(-32.0, -32.0, 64.0, 64.0), false, Color(0.86, 0.94, 1.0, 0.42 * pulse))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _flow_dir(uv: Vector2, depth: float, swirl_cfg: Vector2) -> Vector2:
	var s1 := sin(uv.x * 3.1 + uv.y * 2.3 - _time * 0.92 + swirl_cfg.y)
	var s2 := cos(uv.x * 1.85 - uv.y * 3.4 + _time * 0.58 - swirl_cfg.y * 0.65)
	var slope := -0.20 + (0.17 * s1 + 0.11 * s2) * swirl_cfg.x - 0.09 * smoothstep(0.15, 0.95, uv.x)
	return Vector2(1.0, slope).normalized() * (0.62 + 0.74 * depth)

func _drift(i: int, distance: float) -> Vector2:
	var base := _seeds[i] + _wind[i] * (distance + _time * 0.016)
	var sway := sin(_time * 1.15 + _swirl[i].y + base.x * 4.2) * (0.010 + 0.014 * _depth[i])
	return Vector2(fposmod(base.x, 1.24) - 0.12, fposmod(base.y + sway, 1.24) - 0.12) * size

func _draw_curved_ribbon(head: Vector2, span: float, depth: float, swirl_cfg: Vector2, shade: Color, highlight: Color, alpha: float) -> void:
	if alpha <= 0.008 or span < 4.0:
		return
	var pts := PackedVector2Array()
	var mist_cols := PackedColorArray()
	var body_cols := PackedColorArray()
	var core_cols := PackedColorArray()
	pts.resize(RIBBON_VERTS)
	mist_cols.resize(RIBBON_VERTS)
	body_cols.resize(RIBBON_VERTS)
	core_cols.resize(RIBBON_VERTS)
	var cursor := head
	var step_len := span / float(RIBBON_VERTS - 1)
	var inv_size := Vector2(1.0 / maxf(size.x, 1.0), 1.0 / maxf(size.y, 1.0))
	var bend_sign := 1.0 if fposmod(swirl_cfg.y, 2.0) < 1.0 else -1.0
	for k in RIBBON_VERTS:
		var idx := RIBBON_VERTS - 1 - k
		var u := float(idx) / float(RIBBON_VERTS - 1)
		var env := sin(u * PI)
		var dir := _flow_dir(cursor * inv_size, depth, swirl_cfg)
		var normal := Vector2(-dir.y, dir.x).normalized()
		# Smooth aerodynamic vortex arc (long sweeping curvature, zero polygonal kinks).
		var arc := sin(u * 2.05 - _time * 1.55 + swirl_cfg.y) * span * 0.042 * swirl_cfg.x * env * bend_sign
		pts[idx] = cursor + normal * arc
		var col := shade.lerp(highlight, smoothstep(0.18, 0.86, u))
		mist_cols[idx] = Color(shade, alpha * 0.18 * env)
		body_cols[idx] = Color(col, alpha * 0.56 * pow(env, 1.65))
		core_cols[idx] = Color(highlight, alpha * 0.78 * pow(env, 2.8))
		cursor -= dir * step_len

	var peak_w := 1.0 + 1.45 * depth
	_storm.draw_polyline_colors(pts, mist_cols, peak_w * 2.75, true)
	_storm.draw_polyline_colors(pts, body_cols, peak_w * 1.25, true)
	_storm.draw_polyline_colors(pts, core_cols, maxf(0.65, peak_w * 0.62), true)

func _draw_storm() -> void:
	var clear_fade := 1.0 - smoothstep(0.92, 1.40, _progress)
	if clear_fade <= 0.004:
		return
	var gust := smoothstep(0.0, 0.72, _progress) * (1.0 - smoothstep(1.02, 1.40, _progress))
	var over_home := smoothstep(0.86, 1.12, _progress)
	for i in MIST_MOTES:
		var pos := _drift(i, _progress * 0.24)
		var breath := 0.65 + 0.35 * sin(_time * 1.9 + _swirl[i].y)
		var r := (2.4 + _depth[i] * 5.2) * (0.85 + 0.35 * gust)
		var mote_col := SILK_SHADOW.lerp(Color.WHITE, 0.45 + 0.45 * over_home)
		var mote_a := (0.07 + 0.19 * gust) * clear_fade * breath * (1.0 - 0.55 * over_home)
		_storm.draw_texture_rect(_bokeh, Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(mote_col, mote_a))
	var extent := _extent()
	var lift := smoothstep(0.0, 1.0, minf(_progress, 1.0))
	var center := size * 0.5 + Vector2(18.0 * lift, -11.0 * lift)
	var shade_col := SILK_SHADOW.lerp(FROST_TINT, 0.35 + 0.55 * over_home)
	var light_col := FROST_TINT.lerp(Color.WHITE, 0.65 + 0.30 * gust)
	var speed_boost := 1.0 + 1.85 * _velocity
	for j in RIBBONS:
		var i := MIST_MOTES + j
		var depth := _depth[i]
		var pos: Vector2
		var alpha := (0.20 + 0.34 * depth) * clear_fade
		var span := (22.0 + 42.0 * depth) * (0.45 + 0.95 * gust) * speed_boost

		if j < PEELED:
			if _progress >= 1.05 or (_progress <= 0.001 and j >= 14):
				continue
			var cycle := fposmod(_seeds[i].x + _time * (0.18 + 0.16 * gust), 1.0)
			var launch := maxf(0.0, minf(_progress, 1.0) - 0.24 * _seeds[i].y)
			pos = center + _stars[GLINTS + j] * extent
			var dir := _flow_dir(pos / size.max(Vector2.ONE), depth, _swirl[i])
			pos += dir * (cycle * (34.0 + 46.0 * gust) + launch * size.x * 0.44)
			pos.y -= cycle * cycle * (6.0 + depth * 22.0)
			var rest_scale := 0.38 if _progress <= 0.001 else lerpf(0.45, 1.0, smoothstep(0.0, 0.35, _progress))
			alpha *= sin(cycle * PI) * rest_scale * (1.0 - smoothstep(0.82, 1.04, _progress))
			span = lerpf(16.0 + 18.0 * depth, span * 1.08, gust)
		else:
			if _progress <= 0.001:
				continue
			pos = _drift(i, _progress * 0.66)
			alpha *= smoothstep(0.02, 0.36, _progress) * (1.0 - 0.35 * over_home)
			span *= 1.18
		_draw_curved_ribbon(pos, span, depth, _swirl[i], shade_col, light_col, alpha)
	if _progress > 0.005:
		var inv_size := Vector2(1.0 / maxf(size.x, 1.0), 1.0 / maxf(size.y, 1.0))
		for i in range(MIST_MOTES + RIBBONS, TOTAL):
			var pos := _drift(i, _progress * 1.08)
			var dir := _flow_dir(pos * inv_size, _depth[i], _swirl[i])
			var r := (7.0 + _depth[i] * 17.0) * (0.78 + 0.52 * _velocity)
			var stretch := 1.0 + 0.95 * _velocity * smoothstep(0.05, 0.75, _progress)
			var flake_a := clear_fade * gust * (0.14 + 0.20 * _velocity) * (0.55 + 0.45 * _depth[i])
			_storm.draw_set_transform(pos, dir.angle(), Vector2(r * stretch / 32.0, r / 32.0))
			_storm.draw_texture_rect(_bokeh, Rect2(-32.0, -32.0, 64.0, 64.0), false, Color(0.90, 0.95, 1.0, flake_a))
		_storm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
