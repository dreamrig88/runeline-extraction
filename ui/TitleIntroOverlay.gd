class_name TitleIntroOverlay
extends Control
## Native transition. The film owns the clock until the print and live plate coincide.

signal progress_changed(progress: float, preview: bool)
signal home_lock_changed

const HOME_READY := 2.0
const FALLBACK_TIME := 0.36
var _poster := TitlePosterChrome.new()
var _film_player: IntroFilm
var _preview := false
var _entering := false
var _returning := false
var _progress := 0.0
var _time := 0.0
var _elapsed := 0.0
var reduced_motion := false

func _ready() -> void:
	name = "TitleIntroOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	add_child(_poster)
	hide()
	set_process(false)

func _cleanup_film() -> void:
	if is_instance_valid(_film_player):
		_film_player.hide()
		_film_player.queue_free()
	_film_player = null

func _reset() -> void:
	_cleanup_film()
	_preview = false
	_entering = false
	_returning = false
	_time = 0.0
	_elapsed = 0.0
	modulate.a = 1.0
	_poster.modulate.a = 1.0
	_poster.show()

func show_title(fade_in := false) -> void:
	_reset()
	_returning = fade_in and not reduced_motion
	modulate.a = 0.0 if _returning else 1.0
	_seek(2.0 if DisplayServer.get_name() == "headless" else 0.0)

func set_preview_state(value: float) -> void:
	_reset()
	_preview = true
	_poster.modulate.a = 1.0 - smoothstep(0.6, 1.36, value)
	_seek(clampf(value, 0.0, 2.0))

func blocks_home() -> bool:
	return visible and _progress < HOME_READY

func is_film_active() -> bool:
	return is_instance_valid(_film_player)

func hub_bgm() -> String:
	return "title" if blocks_home() and not _entering else "home"

func replay_entrance() -> void:
	show_title()
	if visible:
		_begin()

func _begin() -> void:
	_returning = false
	_entering = true
	modulate.a = 1.0
	if reduced_motion:
		_finish()
		return
	if IntroFilm.supported(size):
		var player := IntroFilm.new()
		if player.prepare(size):
			_film_player = player
			player.finished_film.connect(_finish, CONNECT_ONE_SHOT)
			add_child(player)
			_seek(0.0)
			return
		player.free()
	AudioManager.set_bgm("home")

func _finish() -> void:
	# IntroFilm releases itself when the last fraction of the sound tail ends.
	_film_player = null
	_entering = false
	_seek(2.0)

func _input(event: InputEvent) -> void:
	if not visible or _preview:
		return
	if event.is_pressed():
		AudioManager.ensure_bgm_playing()
	var confirm: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) \
			or event is InputEventScreenTouch \
			or (event is InputEventKey and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])
	if confirm and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not _entering:
			_begin()
		elif is_film_active():
			_film_player.skip()
		elif _elapsed > 0.14:
			_finish()
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_time += delta
	if _returning:
		modulate.a = smoothstep(0.0, 0.32, _time)
		_returning = _time < 0.32
	if not _entering:
		_poster.set_state(_time, 0.0, reduced_motion)
		return
	_elapsed += delta
	if is_film_active():
		var t := _film_player.stream_position
		if _film_player.has_first_frame():
			_poster.film_matte(t)
		# Last 16 frames are stationary. Stagger live navigation while the ink clears.
		_seek(minf(1.999, 1.5 * clampf(t / 2.75, 0.0, 1.0) + 0.5 * smoothstep(2.75, 3.31, t)))
		return
	var p := smoothstep(0.0, FALLBACK_TIME, _elapsed)
	_poster.modulate.a = 1.0 - p
	_seek(2.0 * p)

func _seek(value: float) -> void:
	var was_blocked := blocks_home()
	_progress = value
	visible = value < HOME_READY
	mouse_filter = MOUSE_FILTER_STOP if visible else MOUSE_FILTER_IGNORE
	set_process(visible and not _preview)
	if _poster.visible and not (is_film_active() and _film_player.has_first_frame()):
		_poster.set_state(_time, value, reduced_motion or _preview)
	progress_changed.emit(value, _preview)
	if was_blocked != blocks_home():
		AudioManager.set_bgm(hub_bgm())
		home_lock_changed.emit()

func set_insets(insets: Dictionary) -> void:
	_poster.set_insets(insets)
