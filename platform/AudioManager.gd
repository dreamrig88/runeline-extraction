extends Node
## Physical-modeling foley & dual-scene winter ambient audio manager.
## - Seamless crossfade between polar snowfield ambient ("snow") and concrete fortress ambient ("battle").
## - Dedicated stereo channel for the 2.85s snow-submersion transition so rapid clicks never clip it.
## - Organic pitch micro-variation & hover throttling for physical mechanical UI cues (zero electronic beeps).

var muted: bool = false
var _ambient_mode: String = "snow"
var _snow_mix: float = 1.0

var _bgm_snow: AudioStreamPlayer
var _bgm_battle: AudioStreamPlayer
var _transition_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _sfx_cursor: int = 0
var _last_hover_ms: int = 0

const SNOW_VOL_DB := -11.5
const BATTLE_VOL_DB := -13.0
const SILENT_DB := -54.0

const SFX_NAMES := [
	"sfx_snow_transition",
	"sfx_ui_hover",
	"sfx_ui_click",
	"sfx_ui_modal_open",
	"sfx_ui_modal_close",
	"sfx_ui_launch",
	"sfx_pick",
	"sfx_place",
	"sfx_invalid",
	"sfx_insure",
	"sfx_fire_ballista",
	"sfx_fire_obelisk",
	"sfx_crit",
	"sfx_kill",
	"sfx_wall_hit",
	"sfx_refine",
	"sfx_extract",
	"sfx_fail",
	"sfx_upgrade",
]

func _ready() -> void:
	_bgm_snow = _make_ambient_player("res://assets/audio/bgm_snow_ambient.wav", SNOW_VOL_DB)
	_bgm_battle = _make_ambient_player("res://assets/audio/bgm_workshop.wav", SILENT_DB)

	_transition_player = AudioStreamPlayer.new()
	_transition_player.volume_db = -2.0
	add_child(_transition_player)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.5
		add_child(p)
		_sfx_players.append(p)

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)

	if not _is_headless():
		_ensure_ambient_playing()
	else:
		set_process(false)

func _is_headless() -> bool:
	return OS.has_feature("headless") or DisplayServer.get_name() == "headless"

func _make_ambient_player(res_path: String, initial_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = initial_db
	add_child(p)
	if ResourceLoader.exists(res_path):
		var stream: AudioStream = load(res_path)
		if stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		p.stream = stream
	return p

func _ensure_ambient_playing() -> void:
	if muted or _is_headless():
		return
	if _bgm_snow and _bgm_snow.stream and not _bgm_snow.playing:
		_bgm_snow.play()
	if _bgm_battle and _bgm_battle.stream and not _bgm_battle.playing:
		_bgm_battle.play()

func set_ambient(mode: String) -> void:
	if mode != "snow" and mode != "battle":
		return
	_ambient_mode = mode
	_ensure_ambient_playing()

func _process(delta: float) -> void:
	if muted or _is_headless():
		return
	var target: float = 1.0 if _ambient_mode == "snow" else 0.0
	if not is_equal_approx(_snow_mix, target):
		_snow_mix = move_toward(_snow_mix, target, delta * 0.90)
	_apply_ambient_volumes()

func _apply_ambient_volumes() -> void:
	if _bgm_snow:
		_bgm_snow.volume_db = lerpf(SILENT_DB, SNOW_VOL_DB, _snow_mix) if _snow_mix > 0.01 else SILENT_DB
	if _bgm_battle:
		var b_mix := 1.0 - _snow_mix
		_bgm_battle.volume_db = lerpf(SILENT_DB, BATTLE_VOL_DB, b_mix) if b_mix > 0.01 else SILENT_DB

func play_snow_transition() -> void:
	if muted or _is_headless():
		return
	_ensure_ambient_playing()
	if not _streams.has("sfx_snow_transition"):
		return
	_transition_player.stream = _streams["sfx_snow_transition"]
	_transition_player.pitch_scale = randf_range(0.985, 1.015)
	_transition_player.volume_db = -1.8
	_transition_player.play()

func play_ui_hover() -> void:
	if muted or _is_headless():
		return
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < 65:
		return
	_last_hover_ms = now
	play_sfx("sfx_ui_hover", randf_range(0.95, 1.06), -11.0)

func play_ui_click() -> void:
	play_sfx("sfx_ui_click", randf_range(0.96, 1.04), -2.5)

func play_ui_open() -> void:
	play_sfx("sfx_ui_modal_open", randf_range(0.98, 1.03), -2.5)

func play_ui_close() -> void:
	play_sfx("sfx_ui_modal_close", randf_range(0.98, 1.03), -3.5)

func play_ui_launch() -> void:
	play_sfx("sfx_ui_launch", randf_range(0.99, 1.02), -0.5)

func play_sfx(sfx_name: String, pitch_scale: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if muted or _is_headless():
		return
	_ensure_ambient_playing()
	if not _streams.has(sfx_name):
		return
	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = _streams[sfx_name]
	player.pitch_scale = pitch_scale
	player.volume_db = -5.5 + volume_offset_db
	player.play()

func set_muted(value: bool) -> void:
	muted = value
	if _bgm_snow:
		_bgm_snow.stream_paused = muted
	if _bgm_battle:
		_bgm_battle.stream_paused = muted
	if _transition_player and muted:
		_transition_player.stop()
	if not muted:
		_ensure_ambient_playing()
		_apply_ambient_volumes()
