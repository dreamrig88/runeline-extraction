class_name EditorialShutter
extends Control
## M17 Full-Resolution 1280x720 Hypergryph / Arknights Transition Suite:
##   Beat 1 (0.00-0.28s): Live outgoing screen fractures into 5 staggered -18deg parallax blades
##                        with RGB chromatic aberration, halftone burn & wet-ink tear (GLSL 60fps).
##   Beat 2 (0.20-0.88s): Real AE 2024 16bpc full 1280x720 optical intertitle (.ogv: Deep Glow/Glo2,
##                        StudioKit fluid vortex/gold stardust, rotating astrolabe, calligraphic ribbons).
##   Beat 3 (0.82-1.12s): Incoming live screen snaps out behind 5 counter-sliding obsidian blades.

signal shutter_finished

const WIPE_SHADER := preload("res://assets/shaders/editorial_cut_wipe.gdshader")
const INK_TEX := preload("res://assets/textures/snow_dissolve_mask.png")
const FILM_CAMPAIGN := "res://assets/dive/shutter_campaign.ogv"
const FILM_ARMORY := "res://assets/dive/shutter_armory.ogv"

const OUT_END := 0.28
const MID_SWAP := 0.36
const FILM_START := 0.00
const FILM_END := 0.80
const IN_START := 0.68
const TOTAL_DUR := 0.96
const WEB_STALL_LIMIT := 0.55

var _busy := false
var _elapsed := 0.0
var _mid_fired := false
var _on_mid := Callable()
var _accent := Color("0e2eff")
var _reduced := false
var _wipe_rect := ColorRect.new()
var _wipe_mat := ShaderMaterial.new()
var _film := VideoStreamPlayer.new()
var _film_started := false
var _last_film_pos := 0.0
var _film_stall := 0.0
var _prev_tex: ImageTexture
var _fade_tw: Tween
var _fade_alpha := 0.0


func _ready() -> void:
	name = "EditorialShutter"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 40

	_film.name = "IntertitleFilm"
	_film.expand = true
	_film.mouse_filter = MOUSE_FILTER_IGNORE
	_film.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_film.hide()
	add_child(_film)

	_wipe_mat.shader = WIPE_SHADER
	_wipe_mat.set_shader_parameter(&"ink_tex", INK_TEX)
	_wipe_rect.name = "FractureWipe"
	_wipe_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_wipe_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wipe_rect.material = _wipe_mat
	_wipe_rect.hide()
	add_child(_wipe_rect)

	hide()
	set_process(false)


func is_busy() -> bool:
	return _busy


func play_shutter(on_midpoint: Callable, label_code := "", accent := Color("0e2eff"), reduced := false) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	if _busy:
		if on_midpoint.is_valid():
			on_midpoint.call()
		return

	_busy = true
	_elapsed = 0.0
	_mid_fired = false
	_film_started = false
	_on_mid = on_midpoint
	_accent = accent
	_reduced = reduced
	_fade_alpha = 0.0
	mouse_filter = MOUSE_FILTER_STOP

	if reduced:
		_film.hide()
		_wipe_rect.hide()
		show()
		if _fade_tw != null and _fade_tw.is_valid():
			_fade_tw.kill()
		_fade_tw = create_tween()
		_fade_tw.tween_method(_set_fade, 0.0, 0.90, 0.06)
		_fade_tw.tween_callback(_fire_mid)
		_fade_tw.tween_method(_set_fade, 0.90, 0.0, 0.06)
		_fade_tw.tween_callback(_finish)
		return

	# Capture pixel-exact outgoing frame before covering!
	var vp_tex := get_viewport().get_texture()
	if vp_tex != null:
		var img := vp_tex.get_image()
		if img != null and not img.is_empty():
			_prev_tex = ImageTexture.create_from_image(img)
			_wipe_mat.set_shader_parameter(&"prev_tex", _prev_tex)

	var vp_sz := size if size.x > 10.0 else get_viewport_rect().size
	_wipe_mat.set_shader_parameter(&"vp_size", vp_sz)
	_wipe_mat.set_shader_parameter(&"accent_col", accent)
	_wipe_mat.set_shader_parameter(&"mode", 0.0)
	_wipe_mat.set_shader_parameter(&"progress", 0.0)
	_wipe_rect.show()

	var is_armory := label_code.contains("ARMORY") or accent.r > accent.b
	var film_path := FILM_ARMORY if is_armory else FILM_CAMPAIGN
	_last_film_pos = 0.0
	_film_stall = 0.0
	if ResourceLoader.exists(film_path):
		_film.stream = load(film_path) as VideoStream
	else:
		_film.stream = null
	_film.hide()
	_film.modulate.a = 1.0

	show()
	set_process(true)


func _set_fade(v: float) -> void:
	_fade_alpha = v
	queue_redraw()


func _fire_mid() -> void:
	if _mid_fired:
		return
	_mid_fired = true
	if _on_mid.is_valid():
		_on_mid.call()


func _finish() -> void:
	_busy = false
	_on_mid = Callable()
	_film.stop()
	_film.stream = null
	_film.hide()
	_wipe_rect.hide()
	_prev_tex = null
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	hide()
	shutter_finished.emit()


func _process(delta: float) -> void:
	if not _busy or _reduced:
		return
	_elapsed += delta
	var has_film := _film.stream != null

	if not _mid_fired and _elapsed >= (MID_SWAP if has_film else OUT_END):
		_fire_mid()

	if has_film:
		if not _film_started and _elapsed >= FILM_START:
			_film_started = true
			_film.show()
			_film.play()
		var pos := _film.stream_position
		if pos > _last_film_pos + 0.001:
			_last_film_pos = pos
			_film_stall = 0.0
		else:
			_film_stall += delta
		if _elapsed > OUT_END and _last_film_pos <= 0.01 and _film_stall > WEB_STALL_LIMIT:
			# Video decoder stalled on Web/low-end device -> seamlessly finish via shader wipe
			_film.stop()
			_film.stream = null
			_film.hide()
			_wipe_rect.show()
			_wipe_mat.set_shader_parameter(&"mode", 1.0)
			_wipe_mat.set_shader_parameter(&"progress", clampf((_elapsed - OUT_END) / 0.32, 0.0, 1.0))
			return
		if _elapsed < OUT_END:
			_wipe_rect.show()
			_wipe_mat.set_shader_parameter(&"mode", 0.0)
			_wipe_mat.set_shader_parameter(&"progress", clampf(_elapsed / OUT_END, 0.0, 1.0))
		elif _elapsed < IN_START:
			_wipe_rect.hide()
			_film.modulate.a = 1.0
		elif _elapsed < TOTAL_DUR:
			_film.hide()
			_wipe_rect.show()
			_wipe_mat.set_shader_parameter(&"mode", 1.0)
			_wipe_mat.set_shader_parameter(&"progress", clampf((_elapsed - IN_START) / (TOTAL_DUR - IN_START), 0.0, 1.0))
		else:
			_finish()
	else:
		# Web / fallback: ultra-crisp 60fps shader fracture OUT (0..0.28s) + IN (0.28..0.60s)
		if _elapsed < OUT_END:
			_wipe_rect.show()
			_wipe_mat.set_shader_parameter(&"mode", 0.0)
			_wipe_mat.set_shader_parameter(&"progress", clampf(_elapsed / OUT_END, 0.0, 1.0))
		elif _elapsed < 0.60:
			_wipe_rect.show()
			_wipe_mat.set_shader_parameter(&"mode", 1.0)
			_wipe_mat.set_shader_parameter(&"progress", clampf((_elapsed - OUT_END) / 0.32, 0.0, 1.0))
		else:
			_finish()


func _draw() -> void:
	if _reduced and _fade_alpha > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.028, 0.039, 0.068, _fade_alpha))
