extends RefCounted

var data: Dictionary

# Exercise real players on the headless dummy driver, isolated from the autoload.
class TestAudio extends "res://platform/AudioManager.gd":
	func _is_headless() -> bool:
		return false


func _exercise(check: Callable) -> bool:
	var audio := TestAudio.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(audio)
	if audio._bgm.title.playing:
		audio.free()
		return false
	audio.set_muted(false)
	var ok: bool = check.call(audio)
	audio.free()
	return ok


func test_music_and_foley_resources() -> bool:
	return _exercise(func(audio: TestAudio) -> bool:
		if audio._bgm.size() != 3 or audio._streams.size() != 29:
			return false
		for name in ["title_serene", "home_scifi", "battle_epic"]:
			var path := "res://assets/audio/bgm_%s.ogg" % name
			var stream := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
			if not stream or not stream.loop or stream.get_length() <= 0:
				return false
			var player := audio._bgm[name.get_slice("_", 0)]
			if player.stream.resource_path != path or not player.stream.loop:
				return false
		return audio._bgm.title.playing and not audio._bgm.home.playing and not audio._bgm.battle.playing
	)


func test_interrupted_fade_and_battle_restart() -> bool:
	return _exercise(func(audio: TestAudio) -> bool:
		var half := TestAudio.FADE_SECONDS * 0.5
		audio.set_ambient("snow")
		audio._process(half)
		if audio._bgm_mode != "home" or not is_equal_approx(audio._power.home, 0.5):
			return false
		audio.set_bgm("battle")
		audio._process(half)
		if not is_equal_approx(audio._power.title, 0.25) or not is_equal_approx(audio._power.home, 0.25):
			return false
		var battle := audio._bgm["battle"]
		var intro := battle.get_stream_playback()
		audio.set_ambient("battle")
		audio._process(half)
		if audio._bgm.title.playing or audio._bgm.home.playing or not battle.playing:
			return false
		if intro != battle.get_stream_playback() or not is_equal_approx(battle.volume_db, -8.5):
			return false
		audio.set_ambient("home")
		audio._process(TestAudio.FADE_SECONDS)
		if battle.playing or not audio._bgm.home.playing:
			return false
		audio.set_bgm("battle")
		return battle.playing and battle.get_stream_playback() != intro
	)


func test_mute_resume_and_change_while_muted() -> bool:
	return _exercise(func(audio: TestAudio) -> bool:
		var title := audio._bgm["title"]
		var original := title.get_stream_playback()
		audio.set_muted(true)
		if not audio.muted or not title.stream_paused:
			return false
		audio.set_muted(false)
		if not title.playing or title.stream_paused or title.get_stream_playback() != original:
			return false
		audio.set_muted(true)
		audio.set_bgm("battle")
		audio.play_ui_click()
		if audio._bgm.battle.playing or audio._ui_cursor != 0:
			return false
		audio.set_muted(false)
		if title.playing or not audio._bgm.battle.playing:
			return false
		audio.set_ambient("title")
		audio.set_bgm("unknown")
		audio._process(TestAudio.FADE_SECONDS)
		return title.playing and not audio._bgm.battle.playing and not audio.muted
	)


func test_input_and_cues_recover_target() -> bool:
	return _exercise(func(audio: TestAudio) -> bool:
		var title := audio._bgm["title"]
		title.stop()
		var key := InputEventKey.new()
		key.pressed = true
		audio._input(key)
		if not title.playing:
			return false
		title.stop()
		audio.play_ui_click()
		if not title.playing:
			return false
		title.stop()
		audio.play_snow_transition()
		audio.set_muted(true)
		return title.stream_paused and not audio._transition_player.playing and not audio._ui_players[0].playing
	)
