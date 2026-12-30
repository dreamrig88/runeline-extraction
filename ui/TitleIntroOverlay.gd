class_name TitleIntroOverlay
extends Control
## M19 Pure-DCC 《众生行记》 Title Poster (Blender 5.3 Cycles OPTIX + AE 2024 16bpc + GLSL Shader)
## + AE/Blender intro_reveal.ogv seamless match-cut onto live 4-layer Whale Home.
## Zero procedural draw_arc/draw_line/polygon hero art!

signal progress_changed(progress: float, preview: bool)
signal home_lock_changed

const SNOW_FLOW := preload("res://assets/textures/snow_flow_tile.png")
const SNOW_DISSOLVE := preload("res://assets/textures/snow_dissolve_mask.png")
const POSTER_TEX := preload("res://assets/art/title_m19/title_poster_m19.png")
const POSTER_SHADER := preload("res://assets/shaders/title_zs_live.gdshader")
const GLASS_SHADER := preload("res://assets/shaders/home_glass_plaque.gdshader")
const LAUNCH_PLATE := preload("res://assets/art/home_ui/plate_launch_klein.png")

const BURIAL_SECONDS := 0.60
const REVEAL_SECONDS := 0.85
const DURATION := BURIAL_SECONDS + REVEAL_SECONDS
const HOME_READY := 1.84

var _poster := TextureRect.new()
var _poster_mat := ShaderMaterial.new()
var _cta_wrap := Control.new()
var _cta_plate := TextureRect.new()
var _cta_mat := ShaderMaterial.new()
var _cta_lbl := Label.new()
var _hint := Label.new()
var _wash := ColorRect.new()
var _progress := 0.0
var _elapsed := 0.0
var _time := 0.0
var _pointer := Vector2.ZERO
var reduced_motion := false
var _entering := false
var _preview := false
var _returning := false
var _safe_bottom := 0.0
var _film_player: IntroFilm


func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP

	_poster_mat.shader = POSTER_SHADER
	_poster.name = "CyclesAETitlePoster"
	_poster.texture = POSTER_TEX
	_poster.material = _poster_mat
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_poster.mouse_filter = MOUSE_FILTER_IGNORE
	_poster.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_poster)

	# Real Blender 5.3 Cycles anodized Klein-blue CTA plate + optical sheen shader
	_cta_wrap.name = "TitleCTA"
	_cta_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_cta_wrap)
	_cta_mat.shader = GLASS_SHADER
	_cta_mat.set_shader_parameter(&"blue_rim", 0.40)
	_cta_mat.set_shader_parameter(&"sheen_power", 0.62)
	_cta_plate.texture = LAUNCH_PLATE
	_cta_plate.material = _cta_mat
	_cta_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cta_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_cta_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_cta_plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cta_wrap.add_child(_cta_plate)

	var bold := FontVariation.new()
	bold.base_font = ThemeFactory.TYPEFACE
	bold.variation_embolden = 0.55
	bold.spacing_glyph = 3
	_cta_lbl.text = "接入雪原终端   →"
	_cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cta_lbl.add_theme_font_override("font", bold)
	_cta_lbl.add_theme_font_size_override("font_size", 15)
	_cta_lbl.add_theme_color_override("font_color", Color("f7f9fc"))
	_cta_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	_cta_lbl.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cta_wrap.add_child(_cta_lbl)

	_hint.text = "轻触任意处进入" if DisplayServer.is_touchscreen_available() else "CLICK ANYWHERE  ·  PRESS ENTER"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color("1f325c", 0.78))
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hint)

	# High-key sunlit porcelain dissolve wash (fallback path when Web video stalls or portrait)
	_wash.name = "SunlitWashFallback"
	_wash.color = Color("f6f8fc")
	_wash.mouse_filter = MOUSE_FILTER_IGNORE
	_wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wash.hide()
	add_child(_wash)

	resized.connect(_layout_cta)
	_layout_cta()
	hide()
	set_process(false)


func _layout_cta() -> void:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	var portrait := h > w * 1.05
	var cw := clampf(w * (0.64 if portrait else 0.22), 236.0, 296.0)
	var ch := 54.0 if portrait else 52.0
	_cta_wrap.position = Vector2(roundf((w - cw) * 0.5), roundf(h - (108.0 if portrait else 96.0) - ch - _safe_bottom))
	_cta_wrap.size = Vector2(cw, ch)
	_hint.position = Vector2(0.0, _cta_wrap.position.y + ch + 10.0)
	_hint.size = Vector2(w, 20.0)


static func progress_at(seconds: float) -> float:
	if seconds < BURIAL_SECONDS:
		var u := clampf(seconds / BURIAL_SECONDS, 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)
	var v := clampf((seconds - BURIAL_SECONDS) / REVEAL_SECONDS, 0.0, 1.0)
	return 1.0 + (1.0 - pow(1.0 - v, 2.4))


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
	_preview = false
	_entering = false
	_elapsed = 0.0
	_time = 0.0
	var skip := DisplayServer.get_name() == "headless"
	_returning = fade_in and not skip
	modulate.a = 0.0 if _returning else 1.0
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
	_seek(p)


func blocks_home() -> bool:
	return visible and _progress < HOME_READY


func is_film_active() -> bool:
	return _film_player != null and is_instance_valid(_film_player)


func hub_bgm() -> String:
	return "title" if blocks_home() and not _entering else "home"


func replay_entrance() -> void:
	_cleanup_film()
	_preview = false
	_entering = false
	_returning = false
	_elapsed = 0.0
	_time = 0.0
	modulate.a = 1.0
	if DisplayServer.get_name() == "headless":
		_seek(2.0)
		return
	_progress = 0.0
	mouse_filter = MOUSE_FILTER_STOP
	visible = true
	set_process(true)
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
			_cta_wrap.hide()
			_hint.hide()
			_wash.hide()
			film.world_ready.connect(func() -> void: progress_changed.emit(2.0, false))
			film.finished_film.connect(func() -> void:
				var stalled := film.was_stalled()
				_film_player = null
				if stalled:
					AudioManager.set_bgm("home")
					_elapsed = 0.0
					_seek(0.02)
				else:
					_seek(2.0)
			)
			add_child(film)
			return
		film.free()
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
			_update_poster_uniforms()
		else:
			_poster.hide()
		return
	if _entering:
		_elapsed = minf(_elapsed + delta, DURATION)
		_seek(progress_at(_elapsed))
	else:
		_update_poster_uniforms()


func _update_poster_uniforms() -> void:
	if size.x > 1.0 and size.y > 1.0 and DisplayServer.get_name() != "headless":
		var mp := get_local_mouse_position()
		var target := Vector2(clampf((mp.x / size.x - 0.5) * 2.0, -1.0, 1.0), clampf((mp.y / size.y - 0.5) * 2.0, -1.0, 1.0))
		_pointer = _pointer.lerp(target, 0.08)
	_poster_mat.set_shader_parameter(&"pointer_uv", _pointer)
	_poster_mat.set_shader_parameter(&"time_sec", _time)
	_cta_mat.set_shader_parameter(&"time_sec", _time)
	var hov := 1.0 if Rect2(_cta_wrap.position, _cta_wrap.size).has_point(get_local_mouse_position()) else 0.0
	_cta_mat.set_shader_parameter(&"hover", 0.35 + 0.65 * hov)
	_hint.modulate.a = (0.65 + 0.25 * sin(_time * 1.8)) * (1.0 - smoothstep(0.0, 0.22, _progress))


func _seek(value: float) -> void:
	var locked := blocks_home()
	_progress = value
	mouse_filter = MOUSE_FILTER_STOP if value < HOME_READY else MOUSE_FILTER_IGNORE
	visible = value < 2.0
	set_process(visible and not _preview)
	_poster.visible = value < 1.0
	_cta_wrap.visible = value < 0.30
	_hint.visible = value < 0.30
	_poster.modulate.a = 1.0 - smoothstep(0.35, 0.98, value)
	_cta_wrap.modulate.a = 1.0 - smoothstep(0.0, 0.26, value)
	_hint.modulate.a = _cta_wrap.modulate.a
	if value > 0.0 and value < 1.96:
		_wash.show()
		var w_in := smoothstep(0.18, 0.92, value)
		var w_out := 1.0 - smoothstep(1.05, 1.94, value)
		_wash.modulate.a = w_in * w_out
	else:
		_wash.hide()
	_update_poster_uniforms()
	if not _returning:
		var home_p := 2.0 if (not _preview and value >= 0.95) else value
		progress_changed.emit(home_p, _preview)
	if locked != blocks_home():
		AudioManager.set_bgm(hub_bgm())
		home_lock_changed.emit()


func set_insets(insets: Dictionary) -> void:
	_safe_bottom = float(maxi(0, int(insets.get("bottom", 0))))
	_layout_cta()
