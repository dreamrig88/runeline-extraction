class_name TitleIntroOverlay
extends Control
## M18 Obsidian Editorial Title Poster + AE 2024 intro_reveal.ogv / 60fps GLSL 5-blade fracture.
## Preserves public contract used by Main.gd, HomeScreen.gd, and tools/smoke_ui.gd.

signal progress_changed(progress: float, preview: bool)
signal home_lock_changed

const SNOW_FLOW := preload("res://assets/textures/snow_flow_tile.png")
const SNOW_DISSOLVE := preload("res://assets/textures/snow_dissolve_mask.png")
const WIPE_SHADER := preload("res://assets/shaders/editorial_cut_wipe.gdshader")
const GRAIN := preload("res://assets/shaders/film_grain_overlay.gdshader")

const BURIAL_SECONDS := 0.50
const REVEAL_SECONDS := 0.62
const DURATION := BURIAL_SECONDS + REVEAL_SECONDS
const HOME_READY := 1.84

var _poster := TitlePosterChrome.new()
var _wipe_rect := ColorRect.new()
var _wipe_mat := ShaderMaterial.new()
var _cut_fx := Control.new()
var _grain := ShaderMaterial.new()
var _film := ColorRect.new()
var _prev_tex: ImageTexture
var _mono := FontVariation.new()
var _progress := 0.0
var _elapsed := 0.0
var _time := 0.0
var reduced_motion := false
var _entering := false
var _preview := false
var _returning := false
var _film_player: IntroFilm


func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP

	add_child(_poster)

	_wipe_mat.shader = WIPE_SHADER
	_wipe_mat.set_shader_parameter(&"ink_tex", SNOW_DISSOLVE)
	_wipe_mat.set_shader_parameter(&"accent_col", Color("0e2eff"))
	_wipe_rect.name = "TitleFractureWipe"
	_wipe_rect.material = _wipe_mat
	_wipe_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_wipe_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wipe_rect.hide()
	add_child(_wipe_rect)

	_mono.base_font = ThemeFactory.TYPEFACE
	_mono.spacing_glyph = 4
	_cut_fx.name = "TitleCutFx"
	_cut_fx.mouse_filter = MOUSE_FILTER_IGNORE
	_cut_fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cut_fx.draw.connect(_draw_cut_fx)
	_cut_fx.hide()
	add_child(_cut_fx)

	_grain.shader = GRAIN
	_grain.set_shader_parameter(&"strength", 0.020)
	_film.name = "PosterGrain"
	_film.material = _grain
	_film.mouse_filter = MOUSE_FILTER_IGNORE
	_film.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_film)

	hide()
	set_process(false)


static func progress_at(seconds: float) -> float:
	if seconds < BURIAL_SECONDS:
		var u := clampf(seconds / BURIAL_SECONDS, 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)
	var v := clampf((seconds - BURIAL_SECONDS) / REVEAL_SECONDS, 0.0, 1.0)
	return 1.0 + (1.0 - pow(1.0 - v, 2.6))


static func _seconds_at(p: float) -> float:
	var target := clampf(p, 0.0, 2.0)
	if target <= 0.0:
		return 0.0
	if target >= 2.0:
		return DURATION
	var lo := 0.0 if target < 1.0 else BURIAL_SECONDS
	var hi := BURIAL_SECONDS if target < 1.0 else DURATION
	for _i in 24:
		var mid := (lo + hi) * 0.5
		if progress_at(mid) < target:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


func _cleanup_film() -> void:
	if _film_player != null and is_instance_valid(_film_player):
		_film_player.queue_free()
	_film_player = null


func show_title(fade_in := false) -> void:
	_cleanup_film()
	_prev_tex = null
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
	_cleanup_film()
	_prev_tex = null
	_preview = false
	_entering = false
	_returning = false
	_elapsed = 0.0
	_time = 0.0
	modulate.a = 1.0
	_grain.set_shader_parameter(&"preview_frame", -1.0)
	if DisplayServer.get_name() == "headless":
		_seek(2.0)
		return
	_progress = 0.0
	mouse_filter = MOUSE_FILTER_STOP
	visible = true
	set_process(true)
	_begin()


func _capture_poster_snapshot() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp_tex := get_viewport().get_texture()
	if vp_tex == null:
		return
	var img := vp_tex.get_image()
	if img != null and not img.is_empty():
		_prev_tex = ImageTexture.create_from_image(img)
		_wipe_mat.set_shader_parameter(&"prev_tex", _prev_tex)
		_wipe_mat.set_shader_parameter(&"vp_size", size if size.x > 10.0 else get_viewport_rect().size)


func _begin() -> void:
	_returning = false
	modulate.a = 1.0
	_entering = true
	if reduced_motion:
		AudioManager.set_bgm("home")
		_elapsed = DURATION
		_seek(2.0)
		return
	# Use the razor-sharp 60fps native GLSL 5-blade obsidian fracture + ignition slit on BOTH
	# Desktop & Web so Frame 0 matches our new TitlePosterChrome pixel-exact and Frame N lands
	# pixel-exact on live HomeParallaxStage (zero white-snow mismatch, zero video stall).
	_capture_poster_snapshot()
	AudioManager.set_bgm("home")


func _input(event: InputEvent) -> void:
	if not visible or _preview or mouse_filter == MOUSE_FILTER_IGNORE:
		return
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
		elif _elapsed > 0.14:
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
			_poster.set_state(_time, 0.0)
		else:
			_poster.hide()
		return
	if _entering:
		_elapsed = minf(_elapsed + delta, DURATION)
		_seek(progress_at(_elapsed))
	else:
		_poster.set_state(_time, 0.0)


func _seek(value: float) -> void:
	var locked := blocks_home()
	_progress = value
	mouse_filter = MOUSE_FILTER_STOP if value < HOME_READY else MOUSE_FILTER_IGNORE
	visible = value < 2.0
	set_process(visible and not _preview)

	var use_wipe := _prev_tex != null and value > 0.0 and value < HOME_READY
	_poster.visible = value < 1.0 and not use_wipe
	_poster.set_state(_time, value if not use_wipe else 0.0)
	_film.visible = value < 1.0

	if use_wipe:
		# One unbroken 5-blade obsidian fracture directly unveiling the live full-color Whale Home!
		_wipe_rect.show()
		_cut_fx.show()
		_wipe_mat.set_shader_parameter(&"mode", 0.0)
		_wipe_mat.set_shader_parameter(&"progress", clampf(value / 1.55, 0.0, 1.0))
		_cut_fx.queue_redraw()
	else:
		_wipe_rect.hide()
		_cut_fx.hide()
		if value >= 2.0:
			_prev_tex = null

	if not _returning:
		# Keep Home already colored/crisp directly behind shattering blades in live fallback mode.
		var home_p := 2.0 if (use_wipe and not _preview) else value
		progress_changed.emit(home_p, _preview)
	if locked != blocks_home():
		AudioManager.set_bgm(hub_bgm())
		home_lock_changed.emit()


func _draw_cut_fx() -> void:
	if size.x <= 10.0 or size.y <= 10.0:
		return
	var u := clampf(_progress / 1.55, 0.0, 1.0)
	var c := size * 0.5
	var sc := minf(size.x / 1280.0, size.y / 720.0)
	# 1. Surgical -19deg diagonal ignition laser slit across the shattering poster
	if u < 0.42:
		var flash := sin(clampf(u / 0.42, 0.0, 1.0) * PI)
		var dir := Vector2(cos(-0.332), sin(-0.332))
		var half := maxf(size.x, size.y) * 0.78
		_cut_fx.draw_line(c - dir * half, c + dir * half, Color(0.055, 0.180, 1.0, 0.65 * flash), 8.0 * sc * flash)
		_cut_fx.draw_line(c - dir * half, c + dir * half, Color(0.96, 0.95, 0.92, 0.95 * flash), 2.2 * sc)
	# 2. Expanding precision astrolabe shockwave ring + brass tick
	if u > 0.06 and u < 0.92:
		var rt := clampf((u - 0.06) / 0.86, 0.0, 1.0)
		var ease_r := 1.0 - pow(1.0 - rt, 3.0)
		var rad := lerpf(90.0, maxf(size.x, size.y) * 0.62, ease_r)
		var alpha := (1.0 - rt) * 0.72
		_cut_fx.draw_arc(c, rad, 0.0, TAU, 72, Color(0.055, 0.180, 1.0, alpha), 2.2 * sc, true)
		_cut_fx.draw_arc(c, rad * 0.92, -0.6 + rt * 1.4, 1.3 + rt * 1.4, 36, Color(0.96, 0.95, 0.92, alpha * 0.85), 1.4 * sc, true)
		var node := c + Vector2(cos(-0.6 + rt * 1.4), sin(-0.6 + rt * 1.4)) * (rad * 0.92)
		_cut_fx.draw_circle(node, 4.0 * sc, Color(0.81, 0.64, 0.33, alpha))
	# 3. Fleeting editorial link pill in lower-left corner (opaque strip so it never collides with corner coords)
	if u > 0.04 and u < 0.72:
		var ba := sin(clampf((u - 0.04) / 0.68, 0.0, 1.0) * PI)
		var pill_r := Rect2(24.0 * sc, size.y - 68.0 * sc, 376.0 * sc, 24.0 * sc)
		_cut_fx.draw_rect(pill_r, Color(0.031, 0.047, 0.078, 0.90 * ba))
		_cut_fx.draw_rect(Rect2(pill_r.position, Vector2(3.0 * sc, pill_r.size.y)), Color(0.055, 0.180, 1.0, ba))
		_cut_fx.draw_string(_mono, pill_r.position + Vector2(12.0 * sc, 16.5 * sc), "00 // LINK ESTABLISHED → WHALE CITADEL", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(10.5 * sc, 9.0, 12.0)), Color(0.957, 0.945, 0.918, ba))


func set_insets(insets: Dictionary) -> void:
	_poster.set_insets(insets)
