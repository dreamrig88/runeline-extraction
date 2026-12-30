class_name IntroFilm
extends VideoStreamPlayer

## AE 2024 pre-rendered Cover -> Home cinema transition with seamless alpha dissolve onto live HomeScreen.

signal world_ready
signal finished_film

const FILM := "res://assets/dive/tide.ogv"
const TALL := "res://assets/dive/tide_tall.ogv"
const FOLEY := "res://assets/dive/tide.wav"
const SHADER_REVEAL := preload("res://ui/IntroReveal.gdshader")
const REVEAL_HOME_AT := 2.72
const BGM_HOME_AT := 1.45
const FADE_START := 2.80
const FADE_END := 3.32
const STALL_LIMIT := 0.8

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
	return view.y > 0.0 and OS.get_name() == "Windows" \
		and DisplayServer.get_name() != "headless" and ResourceLoader.exists(FILM)


var _vertical := false

func prepare(vp: Vector2) -> bool:
	_vertical = TitlePosterChrome.vertical(vp)
	add_child(_sound)
	stream = load(TALL if _vertical else FILM) as VideoStream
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
	_sound.bus = "SFX"
	_sound.volume_db = -0.8
	hide()
	finished.connect(_release)
	play()
	if _audio != null and not bool(_audio.get(&"muted")) and _sound.stream != null:
		_sound.play()


func _layout_to_stage() -> void:
	var parent := get_parent_control()
	var vp := parent.size if parent != null else get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0 or vp == _last_vp:
		return
	if _vertical != TitlePosterChrome.vertical(vp):
		_release()
		return
	_last_vp = vp
	var box := TitlePosterChrome.aperture(vp)
	position = box.position
	size = box.size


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
	if _stall_time > STALL_LIMIT:
		_stalled = true
		_release()
		return
	if t > 0.01:
		_first_frame = true
		show()
	_mat.set_shader_parameter(&"elapsed", t)
	if t >= BGM_HOME_AT and not _bgm_switched:
		_bgm_switched = true
		if _audio != null:
			_audio.call("set_bgm", "home")
	if t >= REVEAL_HOME_AT and not _world_fired:
		_world_fired = true
		world_ready.emit()
	var max_wait := 4.2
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
