extends Node
## Lightweight procedural WAV audio manager with mute toggle and polyphonic SFX pool.

var muted: bool = false
var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _sfx_cursor: int = 0

const SFX_NAMES := [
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
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_sfx_players.append(p)

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)

	var bgm_path := "res://assets/audio/bgm_workshop.wav"
	if ResourceLoader.exists(bgm_path):
		var bgm: AudioStream = load(bgm_path)
		if bgm is AudioStreamWAV:
			(bgm as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		_bgm_player.stream = bgm
		if not OS.has_feature("headless"):
			_bgm_player.play()

func play_sfx(sfx_name: String, pitch_scale: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if muted or OS.has_feature("headless"):
		return
	if not _streams.has(sfx_name):
		return
	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = _streams[sfx_name]
	player.pitch_scale = pitch_scale
	player.volume_db = -6.0 + volume_offset_db
	player.play()

func set_muted(value: bool) -> void:
	muted = value
	if _bgm_player:
		_bgm_player.stream_paused = muted
