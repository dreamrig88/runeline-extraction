class_name IntroFilm
extends VideoStreamPlayer

## AE 2024 pre-rendered Cover -> Home cinema transition with seamless alpha dissolve onto live HomeScreen.

signal world_ready
signal finished_film

const FILM := "res://assets/dive/intro_reveal.ogv"
const FOLEY := "res://assets/dive/intro_reveal.wav"
const SHADER_REVEAL := preload("res://ui/IntroReveal.gdshader")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const CORE := Vector2(0.500, 0.4854)
const REVEAL_HOME_AT := 2.58
const BGM_HOME_AT := 0.90
const FADE_START := 2.70
const FADE_END := 3.16
const STALL_LIMIT := 0.75

var _audio: Node
var _sound := AudioStreamPlayer.new()
var _mat := ShaderMaterial.new()
var _last_vp := Vector2.ZERO
var _elapsed := 0.0
var _last_stream_pos := 0.0
var _stall_time := 0.0
var _stalled := false
var _bgm_switched := false
var _world_fired := false
var _released := false
var _first_frame := false


static func supported(view: Vector2) -> bool:
	if view.y <= 0.0:
		return false
	if OS.get_name() == "Web":
		var r := view.aspect()
		return r >= 1.25 and r <= 2.40 and ResourceLoader.exists(FILM)
	return OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" \
		and absf(view.aspect() - 16.0 / 9.0) < 0.12 \
		and ResourceLoader.exists(FILM)


func prepare() -> bool:
	add_child(_sound)
	stream = load(FILM) as VideoStream
	if ResourceLoader.exists(FOLEY):
		_sound.stream = load(FOLEY) as AudioStream
	else:
		_sound.stream = null
	return stream != null


func was_stalled() -> bool:
	return _stalled


func _ready() -> void:
	name = "IntroFilm"
	expand = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_layout_to_stage()
	_mat.shader = SHADER_REVEAL
	_mat.set_shader_parameter(&"fade_start", FADE_START)
	_mat.set_shader_parameter(&"fade_end", FADE_END)
	material = _mat
	_audio = get_node_or_null("/root/AudioManager")
	_sound.volume_db = -5.0
	finished.connect(_release)
	play()
	if _audio != null and not bool(_audio.get(&"muted")) and _sound.stream != null:
		_sound.play()


func _layout_to_stage() -> void:
	var parent := get_parent_control()
	var vp := parent.size if parent != null else get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0 or vp == _last_vp:
		return
	_last_vp = vp
	# Match HomeParallaxStage._cover_metrics() pixel-for-pixel so non-16:9 Web/desktop
	# viewports never stretch the 1280x720 film out of registration with the live stage.
	var bg_scale := maxf(vp.x / DESIGN_SIZE.x, vp.y / DESIGN_SIZE.y)
	var cover_size := DESIGN_SIZE * bg_scale
	var bg_pivot := Vector2(vp.x * 0.5, HomeParallaxStage.paper_center_y(vp, bg_scale))
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = bg_pivot - cover_size * CORE
	size = cover_size


func has_first_frame() -> bool:
	return _first_frame


func _process(delta: float) -> void:
	_elapsed += delta
	_layout_to_stage()
	if _audio != null and bool(_audio.get(&"muted")) and _sound.playing:
		_sound.stop()
	if _released:
		if not is_instance_valid(_sound) or not _sound.playing or _elapsed > 3.8:
			queue_free()
		return
	var t := stream_position
	if t > _last_stream_pos + 0.001:
		_last_stream_pos = t
		_stall_time = 0.0
	else:
		_stall_time += delta
	if OS.get_name() == "Web" and _last_stream_pos <= 0.01 and _stall_time > STALL_LIMIT:
		_stalled = true
		_release()
		return
	if t > 0.01:
		_first_frame = true
	_mat.set_shader_parameter(&"elapsed", t)
	if t >= BGM_HOME_AT and not _bgm_switched:
		_bgm_switched = true
		if _audio != null:
			_audio.call("set_bgm", "home")
	if t >= REVEAL_HOME_AT and not _world_fired:
		_world_fired = true
		world_ready.emit()
	var max_wait := 5.5 if OS.get_name() == "Web" else 4.2
	if t >= FADE_END or _elapsed > max_wait or not is_playing():
		_release()


func skip() -> void:
	if _elapsed < 0.20:
		return
	_release()


func _release() -> void:
	if _released:
		return
	_released = true
	if not _bgm_switched:
		_bgm_switched = true
		if _audio != null:
			_audio.call("set_bgm", "home")
	if not _world_fired:
		_world_fired = true
		world_ready.emit()
	if _stalled or stream_position < FADE_START:
		if is_instance_valid(_sound):
			_sound.stop()
	hide()
	stop()
	finished_film.emit()


func _exit_tree() -> void:
	if is_instance_valid(_sound):
		_sound.stop()
		_sound.stream = null
	stream = null
