extends Node
## Streaming music and physical-modeling foley.
## - Dedicated stereo channel for the 2.85s snow-submersion transition so rapid clicks never clip it.
## - Organic pitch micro-variation & hover throttling for physical mechanical UI cues (zero electronic beeps).

var muted: bool = false
var _bgm_mode := "title"
var _bgm: Dictionary[String, AudioStreamPlayer] = {}
var _power: Dictionary[String, float] = {}
var _from_power: Dictionary[String, float] = {}
var _fade_time := 0.0

var _transition_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _sfx_cursor: int = 0
var _last_hover_ms: int = 0

const FADE_SECONDS := 1.35
const MUSIC := {
	"title": {"path": "res://assets/audio/bgm_title_serene.mp3", "db": -10.0},
	"home": {"path": "res://assets/audio/bgm_home_scifi.mp3", "db": -9.0},
	"battle": {"path": "res://assets/audio/bgm_battle_epic.mp3", "db": -8.0},
}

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
	for mode: String in MUSIC:
		var stream := load(MUSIC[mode].path) as AudioStreamMP3
		stream.loop = true
		var player := AudioStreamPlayer.new()
		# Avoid expanding minutes of music into full PCM samples on Web.
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.stream = stream
		add_child(player)
		_bgm[mode] = player
		_power[mode] = 1.0 if mode == _bgm_mode else 0.0
		_apply_power(mode)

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

	# Main applies the saved mute preference before the first note.
	set_process(false)

func _is_headless() -> bool:
	return OS.has_feature("headless") or DisplayServer.get_name() == "headless"

func _input(event: InputEvent) -> void:
	if event.is_pressed():
		ensure_bgm_playing()

func ensure_bgm_playing() -> void:
	if muted or _is_headless():
		return
	var player := _bgm[_bgm_mode]
	if not player.playing:
		player.play(0.0)

func set_ambient(mode: String) -> void:
	set_bgm("home" if mode == "snow" else mode)

func set_bgm(mode: String) -> void:
	if not _bgm.has(mode):
		return
	if mode != _bgm_mode:
		_bgm_mode = mode
		_from_power = _power.duplicate()
		_fade_time = 0.0
		# While muted, retire the previous scene without replaying it on unmute.
		if muted:
			_mix_bgm(1.0)
		else:
			set_process(true)
	ensure_bgm_playing()

func _process(delta: float) -> void:
	if muted:
		return
	_fade_time = minf(_fade_time + delta, FADE_SECONDS)
	_mix_bgm(_fade_time / FADE_SECONDS)

func _mix_bgm(progress: float) -> void:
	# Interpolate power, preserving the current mix even if a third scene interrupts.
	var blend := 0.5 - 0.5 * cos(PI * progress)
	for mode in _bgm:
		var target := 1.0 if mode == _bgm_mode else 0.0
		_power[mode] = target if progress >= 1.0 else lerpf(_from_power[mode], target, blend)
		_apply_power(mode)
	if progress >= 1.0:
		set_process(false)

func _apply_power(mode: String) -> void:
	var player := _bgm[mode]
	if _power[mode] > 0.0:
		player.volume_db = MUSIC[mode].db + linear_to_db(sqrt(_power[mode]))
	else:
		player.volume_db = -80.0
		if player.has_stream_playback():
			player.stop()

func play_snow_transition() -> void:
	if muted or _is_headless():
		return
	ensure_bgm_playing()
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
	ensure_bgm_playing()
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
	for player in _bgm.values():
		player.stream_paused = muted
	if muted:
		_transition_player.stop()
		for player in _sfx_players:
			player.stop()
	else:
		ensure_bgm_playing()

func play_battle_event(etype: String, p: Dictionary) -> void:
	match etype:
		"EVT_OVERLOAD_TRIGGERED":
			play_sfx("sfx_refine", 1.36, 1.0)
			play_sfx("sfx_fire_obelisk", 0.72, -3.0)
		"EVT_OVERLOAD_BURNOUT":
			play_sfx("sfx_wall_hit", 0.64)
			play_sfx("sfx_invalid", 0.75)
		"EVT_EXTRACTION_STARTED":
			play_sfx("sfx_ui_launch", 0.78, 1.0)
		"EVT_RUN_ENDED":
			if p.outcome == "FAILED_VAULT_ONLY":
				play_sfx("sfx_fail", 1.0, 1.0)
			else:
				play_sfx("sfx_extract", 1.0, 1.0)
		"EVT_TURRET_FIRED":
			var mid := int(p.get("module_id", 200201))
			if bool(p.get("is_crit", false)):
				play_sfx("sfx_crit", randf_range(0.95, 1.08), -5.0)
			elif mid in [200202, 200205, 200206]:
				play_sfx("sfx_fire_obelisk", randf_range(0.88, 1.08), -7.0)
			else:
				play_sfx("sfx_fire_ballista", randf_range(0.92, 1.15), -9.0)
		"EVT_ENEMY_KILLED":
			play_sfx("sfx_kill", randf_range(0.9, 1.15), -10.0)
		"EVT_WALL_DAMAGED":
			play_sfx("sfx_wall_hit", 1.0, 0.0)
		"EVT_WALL_HEALED":
			play_sfx("sfx_insure", 1.2, -3.0)
		"EVT_RELIC_CRACKED":
			play_sfx("sfx_invalid", 0.8, 1.0)
		"EVT_RELIC_REFINED":
			play_sfx("sfx_refine", 1.05, 0.5)
