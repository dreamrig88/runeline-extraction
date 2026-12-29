extends Node
## Streaming music and priority-pooled physical-modeling foley.
## Buses: Master (limiter) -> BGM (LPF ducking), SFX, UI, Ambient.

var muted: bool = false
var _bgm_mode := "title"
var _bgm: Dictionary[String, AudioStreamPlayer] = {}
var _power: Dictionary[String, float] = {}
var _from_power: Dictionary[String, float] = {}
var _fade_time := 0.0

var _transition_player: AudioStreamPlayer
var _ui_players: Array[AudioStreamPlayer] = []
var _combat_players: Array[AudioStreamPlayer] = []
var _hero_players: Array[AudioStreamPlayer] = []
var _ui_cursor: int = 0
var _combat_cursor: int = 0
var _hero_cursor: int = 0
var _streams: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _bore_toggle: Dictionary = {}

var _bgm_lpf: AudioEffectLowPassFilter
var _duck_db: float = 0.0
var _duck_tween: Tween

const FADE_SECONDS := 1.35
const BOSS_ENEMY_IDS := [400008, 400010]
const MUSIC := {
	"title": {"path": "res://assets/audio/bgm_title_serene.ogg", "db": -10.5},
	"home": {"path": "res://assets/audio/bgm_home_scifi.ogg", "db": -9.5},
	"battle": {"path": "res://assets/audio/bgm_battle_epic.ogg", "db": -8.5},
}

const SFX_NAMES := [
	"sfx_snow_transition", "sfx_ui_hover", "sfx_ui_click", "sfx_ui_modal_open", "sfx_ui_modal_close",
	"sfx_ui_launch", "sfx_pick", "sfx_place", "sfx_invalid", "sfx_insure", "sfx_fire_ballista",
	"sfx_fire_obelisk", "sfx_crit", "sfx_kill", "sfx_wall_hit", "sfx_refine", "sfx_extract",
	"sfx_fail", "sfx_upgrade", "sfx_boss_horn", "sfx_wave_clear", "sfx_hp_alarm", "sfx_extract_tick",
	"sfx_railgun_heavy", "sfx_arc_zap", "sfx_ice_shatter", "sfx_socket_snap",
	"sfx_shutter_transit", "sfx_op_stamp",
]

const UI_SFX := {
	"sfx_ui_hover": true, "sfx_ui_click": true, "sfx_ui_modal_open": true, "sfx_ui_modal_close": true,
	"sfx_pick": true, "sfx_place": true, "sfx_invalid": true, "sfx_insure": true,
	"sfx_socket_snap": true, "sfx_upgrade": true,
}
const HERO_SFX := {
	"sfx_extract": true, "sfx_fail": true, "sfx_boss_horn": true, "sfx_wave_clear": true,
	"sfx_ui_launch": true, "sfx_shutter_transit": true, "sfx_op_stamp": true,
}
const SFX_COOLDOWN_MS := {
	"sfx_ui_hover": 65, "sfx_socket_snap": 45, "sfx_fire_ballista": 70, "sfx_fire_obelisk": 90,
	"sfx_railgun_heavy": 95, "sfx_arc_zap": 85, "sfx_ice_shatter": 90, "sfx_crit": 80,
	"sfx_kill": 70, "sfx_wall_hit": 110, "card_kill_pulse": 120, "sfx_hp_alarm": 900,
	"sfx_extract_tick": 250, "boss_horn": 2500,
}
const SFX_JITTER := {
	"sfx_ui_hover": 0.05, "sfx_ui_click": 0.035, "sfx_ui_modal_open": 0.025, "sfx_ui_modal_close": 0.025,
	"sfx_ui_launch": 0.015, "sfx_pick": 0.04, "sfx_place": 0.04, "sfx_invalid": 0.04,
	"sfx_insure": 0.03, "sfx_socket_snap": 0.04, "sfx_fire_ballista": 0.05, "sfx_fire_obelisk": 0.04,
	"sfx_railgun_heavy": 0.03, "sfx_arc_zap": 0.06, "sfx_ice_shatter": 0.05, "sfx_crit": 0.04,
	"sfx_kill": 0.06, "sfx_wall_hit": 0.04,
}


func _safe_bus(bus_name: String) -> String:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "Master"


func _make_pool(count: int, bus_name: String, base_db: float) -> Array[AudioStreamPlayer]:
	var pool: Array[AudioStreamPlayer] = []
	var target_bus := _safe_bus(bus_name)
	for _i in range(count):
		var p := AudioStreamPlayer.new()
		p.bus = target_bus
		p.volume_db = base_db
		add_child(p)
		pool.append(p)
	return pool


func _find_bgm_lpf() -> AudioEffectLowPassFilter:
	var idx := AudioServer.get_bus_index("BGM")
	if idx < 0:
		return null
	for i in range(AudioServer.get_bus_effect_count(idx)):
		var fx := AudioServer.get_bus_effect(idx, i)
		if fx is AudioEffectLowPassFilter:
			return fx as AudioEffectLowPassFilter
	return null


func _ready() -> void:
	_bgm_lpf = _find_bgm_lpf()
	var bgm_bus := _safe_bus("BGM")
	for mode: String in MUSIC:
		var stream := load(MUSIC[mode].path) as AudioStream
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		var player := AudioStreamPlayer.new()
		# Keep streaming music compressed on Web rather than decoding minutes into PCM.
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.bus = bgm_bus
		player.stream = stream
		add_child(player)
		_bgm[mode] = player
		_power[mode] = 1.0 if mode == _bgm_mode else 0.0
		_apply_power(mode)

	_transition_player = AudioStreamPlayer.new()
	_transition_player.bus = _safe_bus("Ambient")
	_transition_player.volume_db = -2.0
	add_child(_transition_player)

	_ui_players = _make_pool(4, "UI", -4.5)
	_combat_players = _make_pool(10, "SFX", -5.5)
	_hero_players = _make_pool(2, "SFX", -3.5)

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)
	set_process(false)


func _exit_tree() -> void:
	stop_all(true)
	_streams.clear()
	_bgm_lpf = null


func stop_all(clear_streams: bool = false) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null
	for player in _bgm.values():
		if is_instance_valid(player):
			player.stop()
			if clear_streams:
				player.stream = null
	if is_instance_valid(_transition_player):
		_transition_player.stop()
		if clear_streams:
			_transition_player.stream = null
	for pool in [_ui_players, _combat_players, _hero_players]:
		for player in pool:
			if is_instance_valid(player):
				player.stop()
				if clear_streams:
					player.stream = null


func _is_headless() -> bool:
	return OS.has_feature("headless") or DisplayServer.get_name() == "headless"


func _input(event: InputEvent) -> void:
	if event.is_pressed():
		ensure_bgm_playing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		ensure_bgm_playing()


func ensure_bgm_playing() -> void:
	if muted or _is_headless() or not _bgm.has(_bgm_mode):
		return
	var player := _bgm[_bgm_mode]
	if is_instance_valid(player) and player.stream != null and not player.playing:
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
	var blend := 0.5 - 0.5 * cos(PI * progress)
	for mode in _bgm:
		var target := 1.0 if mode == _bgm_mode else 0.0
		_power[mode] = target if progress >= 1.0 else lerpf(_from_power[mode], target, blend)
		_apply_power(mode)
	if progress >= 1.0:
		set_process(false)


func _apply_power(mode: String) -> void:
	var player := _bgm[mode]
	if not is_instance_valid(player):
		return
	if _power[mode] > 0.0:
		player.volume_db = MUSIC[mode].db + _duck_db + linear_to_db(sqrt(_power[mode]))
	else:
		player.volume_db = -80.0
		if player.has_stream_playback():
			player.stop()


func _set_duck_db(v: float) -> void:
	_duck_db = v
	for mode in _bgm:
		if _power.get(mode, 0.0) > 0.0:
			_apply_power(mode)


func set_bgm_duck(duck_db: float, lpf_hz: float = 20000.0, dur: float = 0.18) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null
	var target_hz := clampf(lpf_hz, 220.0, 20000.0)
	if dur <= 0.0 or _is_headless() or not is_inside_tree():
		_set_duck_db(duck_db)
		if _bgm_lpf != null:
			_bgm_lpf.cutoff_hz = target_hz
		return
	_duck_tween = create_tween().set_parallel(true)
	_duck_tween.tween_method(_set_duck_db, _duck_db, duck_db, dur)
	if _bgm_lpf != null:
		_duck_tween.tween_property(_bgm_lpf, "cutoff_hz", target_hz, dur).from(_bgm_lpf.cutoff_hz)


func set_bus_volume_db(bus_name: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, clampf(db, -80.0, 6.0))
		AudioServer.set_bus_mute(idx, db <= -79.5)


func set_bus_volume_linear(bus_name: String, linear_01: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var v := clampf(linear_01, 0.0, 1.5)
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, -80.0 if v <= 0.001 else linear_to_db(v))


func get_bus_volume_linear(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	return 0.0 if (idx < 0 or AudioServer.is_bus_mute(idx)) else db_to_linear(AudioServer.get_bus_volume_db(idx))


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


func _pass_cooldown(key: String) -> bool:
	var cd := int(SFX_COOLDOWN_MS.get(key, 0))
	if cd <= 0:
		return true
	var now := Time.get_ticks_msec()
	if now - int(_last_play_ms.get(key, -100000)) < cd:
		return false
	_last_play_ms[key] = now
	return true


func _next_player(sfx_name: String, pool_hint: String) -> AudioStreamPlayer:
	if pool_hint == "hero" or HERO_SFX.has(sfx_name):
		var hp := _hero_players[_hero_cursor]
		_hero_cursor = (_hero_cursor + 1) % _hero_players.size()
		return hp
	if pool_hint == "ui" or UI_SFX.has(sfx_name):
		var up := _ui_players[_ui_cursor]
		_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
		return up
	var cp := _combat_players[_combat_cursor]
	_combat_cursor = (_combat_cursor + 1) % _combat_players.size()
	return cp


func play_ui_hover() -> void: play_sfx("sfx_ui_hover", 1.0, -10.5)
func play_ui_click() -> void: play_sfx("sfx_ui_click", 1.0, -2.5)
func play_ui_open() -> void: play_sfx("sfx_ui_modal_open", 1.0, -2.5)
func play_ui_close() -> void: play_sfx("sfx_ui_modal_close", 1.0, -3.5)
func play_ui_launch() -> void: play_sfx("sfx_ui_launch", 1.0, -0.5)


func play_twin_bore(slot: int, bore: int, pitch_mult: float = 1.0, volume_offset_db: float = -7.5) -> void:
	var alt := 0.97 if (bore & 1) == 0 else 1.03
	var slot_tilt := clampf(float(slot % 3 - 1) * 0.012, -0.02, 0.02)
	play_sfx("sfx_fire_ballista", (alt + slot_tilt) * pitch_mult, volume_offset_db, "combat", 0.02)


func play_sfx(sfx_name: String, pitch_scale: float = 1.0, volume_offset_db: float = 0.0,
		pool_hint: String = "", jitter: float = -1.0) -> void:
	if muted or _is_headless():
		return
	ensure_bgm_playing()
	if not _streams.has(sfx_name) or not _pass_cooldown(sfx_name):
		return
	var j := float(SFX_JITTER.get(sfx_name, 0.0)) if jitter < 0.0 else jitter
	var final_pitch := pitch_scale * (1.0 + randf_range(-j, j) if j > 0.0 else 1.0)
	var is_hero := pool_hint == "hero" or HERO_SFX.has(sfx_name)
	var is_ui := not is_hero and (pool_hint == "ui" or UI_SFX.has(sfx_name))
	var player := _next_player(sfx_name, pool_hint)
	player.stream = _streams[sfx_name]
	player.pitch_scale = clampf(final_pitch, 0.4, 2.5)
	player.volume_db = (-3.5 if is_hero else (-4.5 if is_ui else -5.5)) + volume_offset_db
	player.play()


func set_muted(value: bool) -> void:
	muted = value
	for player in _bgm.values():
		player.stream_paused = muted
	if muted:
		_transition_player.stop()
		for pool in [_ui_players, _combat_players, _hero_players]:
			for player in pool:
				player.stop()
	else:
		ensure_bgm_playing()


func play_battle_event(etype: String, p: Dictionary) -> void:
	match etype:
		"EVT_OVERLOAD_TRIGGERED":
			play_sfx("sfx_refine", 1.36, 1.0, "hero")
			play_sfx("sfx_fire_obelisk", 0.72, -3.0, "hero")
		"EVT_OVERLOAD_BURNOUT":
			play_sfx("sfx_wall_hit", 0.64, 0.5, "hero")
			play_sfx("sfx_invalid", 0.75, 0.0, "hero")
		"EVT_EXTRACTION_STARTED":
			play_sfx("sfx_boss_horn", 0.86, -3.5, "hero")
			play_sfx("sfx_ui_launch", 0.78, 0.5, "hero")
		"EVT_RUN_ENDED":
			if str(p.get("outcome", "")) == "FAILED_VAULT_ONLY":
				play_sfx("sfx_fail", 1.0, 1.0, "hero")
			else:
				play_sfx("sfx_extract", 1.06 if str(p.get("outcome", "")) == "EXTRACTED_FULL" else 1.0, 1.0, "hero")
		"EVT_PHASE_CHANGED":
			if str(p.get("from_phase", "")) == "COMBAT" and str(p.get("to_phase", "")) == "REWARD_PICK":
				play_sfx("sfx_wave_clear", 1.0, 0.5, "hero")
		"EVT_ENEMY_SPAWNED":
			var eid := int(p.get("enemy_id", 0))
			if (bool(p.get("is_boss", false)) or eid in BOSS_ENEMY_IDS) and _pass_cooldown("boss_horn"):
				play_sfx("sfx_boss_horn", 0.88 if eid == 400010 else 1.0, -3.5, "hero")
		"EVT_BOSS_PHASE":
			play_sfx("sfx_boss_horn", 0.84 if int(p.get("phase", 1)) >= 2 else 1.04, -2.0, "hero")
			play_sfx("sfx_wall_hit", 0.72, -1.5, "hero")
		"EVT_TURRET_FIRED":
			var mid := int(p.get("module_id", 200201))
			var cell := int(p.get("cell", 0))
			var is_echo := bool(p.get("echo", false))
			var ep := 1.12 if is_echo else 1.0
			var edb := -2.5 if is_echo else 0.0
			if bool(p.get("is_crit", false)):
				play_sfx("sfx_crit", ep, -4.5 + edb, "combat")
			match mid:
				200203: play_sfx("sfx_arc_zap", ep, -5.5 + edb, "combat")
				200204: play_sfx("sfx_ice_shatter", ep, -3.5 + edb, "combat")
				200205: play_sfx("sfx_railgun_heavy", ep, -4.0 + edb, "combat")
				200206: play_sfx("sfx_fire_obelisk", 0.78 * ep, -5.0 + edb, "combat")
				200202: play_sfx("sfx_fire_obelisk", ep, -6.5 + edb, "combat")
				_:
					var bore := int(_bore_toggle.get(cell, 0))
					_bore_toggle[cell] = bore ^ 1
					play_twin_bore(cell, bore, ep, -7.5 + edb)
		"EVT_ENEMY_KILLED": play_sfx("sfx_kill", 1.0, -12.5, "combat")
		"EVT_WALL_DAMAGED":
			play_sfx("sfx_wall_hit", 1.0, 0.0, "combat")
			var max_hp := maxi(1, int(p.get("wall_max_hp", 100)))
			var cur_hp := int(p.get("wall_hp", max_hp))
			if cur_hp > 0 and float(cur_hp) / float(max_hp) <= 0.35:
				play_sfx("sfx_hp_alarm", 1.0, -1.5, "combat")
		"EVT_WALL_HEALED": play_sfx("sfx_insure", 1.2, -3.0, "ui")
		"EVT_RELIC_CRACKED": play_sfx("sfx_invalid", 0.8, 1.0, "hero")
		"EVT_RELIC_REFINED": play_sfx("sfx_refine", 1.05, 0.5, "combat")
		"EVT_CARD_SHATTER":
			play_sfx("sfx_ice_shatter", 0.82, 1.0, "hero")
			play_sfx("sfx_crit", 0.88, -2.5, "hero")
		"EVT_CARD_KILL_PULSE":
			if _pass_cooldown("card_kill_pulse"):
				play_sfx("sfx_arc_zap", 1.24, -4.5, "combat")
		"EVT_DRAFT_OFFERED": play_sfx("sfx_ui_modal_open", 1.06, -1.5, "ui")
		"EVT_DRAFT_PICKED":
			play_sfx("sfx_socket_snap", 1.08, -1.0, "ui")
			if str(p.get("rarity", "")) == "GOLD":
				play_sfx("sfx_refine", 1.18, -3.5, "ui")
		"EVT_DRAFT_SKIPPED": play_sfx("sfx_ui_modal_close", 0.96, -2.5, "ui")
		"EVT_LOADOUT_SETTLED":
			if str(p.get("outcome", "")) == "FAILED_VAULT_ONLY":
				play_sfx("sfx_invalid", 0.78, -1.5, "ui")
			else:
				play_sfx("sfx_socket_snap", 1.02, -2.0, "ui")
