extends SceneTree

const SUITES := ["test_grid", "test_combat", "test_economy", "test_replay", "test_audio", "test_builds", "test_escort", "test_adversarial", "test_diagnosis", "test_overload", "test_extraction_finale", "test_card_draft", "test_cards", "test_cards_gold", "test_loadout", "test_sim_fixes", "test_campaign"]
const Balance := preload("res://tools/balance/monte_carlo.gd")


func _initialize() -> void:
	# Start after the autoloads so headless runs can release their audio streams.
	_run_headless.call_deferred()


func _run_headless() -> void:
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	# Default to failure even if a test aborts. Give the dummy audio driver
	# several mix cycles to retire the stopped players before shutdown.
	var cleanup := create_timer(0.6)
	cleanup.timeout.connect(quit.bind(1))
	if _run():
		cleanup.timeout.disconnect(quit.bind(1))
		cleanup.timeout.connect(quit.bind(0))


func _run() -> bool:
	var runs := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--runs="):
			var count := arg.trim_prefix("--runs=")
			if not count.is_valid_int() or int(count) < 0:
				printerr("Invalid --runs=N")
				return false
			runs = int(count)
	var data := SimWorld.load_default_data()
	if data.size() != 8:
		return false
	var passed := 0
	for name in SUITES:
		var script: Script = load("res://tests/%s.gd" % name)
		if script == null or not script.can_instantiate():
			return false
		var previous := passed
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			var suite = script.new()
			suite.data = data.duplicate(true)
			if suite.call(method.name) != true:
				printerr("FAIL %s.%s" % [name, method.name])
				return false
			passed += 1
		if passed == previous:
			return false
		print("PASS %s: %d" % [name, passed - previous])
	print("PASS unit tests: ", passed)
	if runs > 0 and not Balance.new().run(data, runs):
		return false
	print("PASS all")
	return true
