extends VideoStreamPlayer
## Local Windows showcase. Video carries the printed plate, the board underneath stays live.

signal cross_gate
signal stage_guide
signal released

const FILM := "res://assets/dive/descent.ogv"
const FOLEY := "res://assets/dive/dive.wav"
const REVEAL := preload("res://ui/DiveReveal.gdshader")
const PASS_AT := 1.42
const GUIDE_AT := 1.68
const CLEAR_AT := 2.50

var _audio: Node
var _sound := AudioStreamPlayer.new()
var _gate := ShaderMaterial.new()
var _elapsed := 0.0
var _crossed := false
var staging := false
var _released := false
var _waiting: Array[Control] = []

static func _aspect_ok(view: Vector2) -> bool:
	if view.y <= 0.0:
		return false
	if OS.get_name() == "Web":
		var r := view.aspect()
		return r >= 1.33 and r <= 2.35
	return absf(view.aspect() - 16.0 / 9.0) < 0.035

static func supported(view: Vector2) -> bool:
	return OS.get_name() in ["Windows", "Web"] and DisplayServer.get_name() != "headless" \
		and _aspect_ok(view) \
		and ResourceLoader.exists(FILM) and ResourceLoader.exists(FOLEY)

func prepare() -> bool:
	add_child(_sound)
	stream = load(FILM) as VideoStream
	_sound.stream = load(FOLEY) as AudioStream
	return stream != null and _sound.stream != null

# Lay out the battle, grid and dock on separate frames behind the opaque plate.
func defer_panels(panels: Array[Control]) -> void:
	for panel in panels:
		if panel.visible:
			_waiting.append(panel)
			panel.hide()

func _show_next() -> void:
	if not _waiting.is_empty():
		_waiting.pop_front().show()

func _ready() -> void:
	name = "DiveShot"
	expand = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_gate.shader = REVEAL
	material = _gate
	_audio = get_node("/root/AudioManager")
	_sound.volume_db = -6.0
	finished.connect(_release)
	play()
	if not bool(_audio.get(&"muted")):
		_sound.play()

func _process(delta: float) -> void:
	_elapsed += delta
	if bool(_audio.get(&"muted")) and _sound.playing:
		_sound.stop()
	if _released:
		if not _sound.playing or _elapsed > 3.2:
			queue_free()
		return
	var t := stream_position
	_gate.set_shader_parameter(&"elapsed", t)
	if t >= PASS_AT and not _crossed:
		_crossed = true
		cross_gate.emit()
	elif _crossed and not _waiting.is_empty() and t < GUIDE_AT:
		_show_next()
	elif t >= GUIDE_AT and not staging:
		while not _waiting.is_empty():
			_show_next()
		staging = true
		stage_guide.emit()
	# Bound input lock even if the decoder stalls or the window changes aspect.
	var max_wait := 4.5 if OS.get_name() == "Web" else 3.0
	if t >= CLEAR_AT or _elapsed > max_wait or not is_playing() or not _aspect_ok(size):
		_release()

func skip(event: InputEvent) -> void:
	if _elapsed < 0.18 or not event.is_pressed() or event.is_echo():
		return
	if (event is InputEventKey and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]) \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) \
			or event is InputEventScreenTouch or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		_release()

func _release() -> void:
	if _released:
		return
	_released = true
	while not _waiting.is_empty():
		_show_next()
	if stream_position < CLEAR_AT:
		_sound.stop()
	hide()
	stop()
	released.emit()
