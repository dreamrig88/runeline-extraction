extends "res://tests/sim_case.gd"


func test_beacon_windows_through_endless() -> bool:
	easy_waves()
	setup()
	for cleared in 15:
		var snap := world.get_snapshot()
		var available := cleared >= 2 and cleared % 2 == 0
		if snap.extract_available != available or snap.next_extract_wave != (cleared / 2 + 1) * 2:
			return false
		if not available and not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
			return false
		fight()
		if world.can_extract() or not rejected("EXTRACT", {}, "INVALID_PHASE"):
			return false
		send("PICK_REWARD", {"offer_index": 0})
	return true


func test_return_full_duration_and_late_overload_replay() -> bool:
	setup()
	advance()
	place(11, 26)
	advance()
	var loot := world.loot_rng.state
	var start := send("EXTRACT")
	if only(start, "EXTRACTION_STARTED")[0].payload != {"duration_ticks": 400, "load": 1}:
		return false
	if world.wave != 2 or world.can_extract() or not world.extraction_active or world.overload.charges != 3:
		return false
	if not rejected("EXTRACT", {}, "INVALID_PHASE") or not rejected("REMOVE_ITEM", {"from_cell": 19}, "INVALID_PHASE"):
		return false
	step(340)
	send("TRIGGER_OVERLOAD", {"cell": 12})
	step(59)
	var view := world.get_snapshot()
	if view.phase != "COMBAT" or view.extraction_ticks_left != 1 or view.overload_ticks_left != 1:
		return false
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(JSON.parse_string(JSON.stringify(world.export_save_v3(77)))).ok or copy.get_snapshot() != view:
		return false
	for field in ["extraction_active", "extraction_ticks_left", "extraction_load"]:
		copy.set(field, false if field == "extraction_active" else 0)
		if copy.compute_state_hash() == view.state_hash:
			return false
		copy.set(field, world.get(field))
	var final := {"type": "CMD_STEP_TICKS", "payload": {"ticks": 100}, "seq": world.last_seq + 1}
	var events := world.dispatch(final)
	if events != copy.dispatch(final) or world.compute_state_hash() != copy.compute_state_hash():
		return false
	if world.phase != "RUN_SUMMARY" or world.wave_tick != 400 or world.extraction_active or world.wall_hp <= 0:
		return false
	return (world.summary.outcome == "EXTRACTED_EARLY" and world.completed_waves == 2
		and world.summary.payouts[0].escort_waves == 1 and world.loot_rng.state == loot
		and only(events, "REWARD_OFFERED").is_empty() and only(events, "RUN_ENDED").size() == 1)


func test_no_guns_breach_at_every_window_without_scripted_kill() -> bool:
	for w in [2, 4, 6, 8, 10, 12, 14]:
		setup()
		world.completed_waves = w
		world.wave = w + 1
		for cell in [10, 12, 28]:
			send("REMOVE_ITEM", {"from_cell": cell})
		add_relic(300001, 10)
		add_relic(300005, 12)
		send("TOGGLE_INSURE", {"cell": 10})
		send("EXTRACT")
		var events := step()
		if world.wave_tick >= 400 or world.wall_hp > 0 or world.summary.outcome != "FAILED_VAULT_ONLY":
			return false
		if world.summary.relics_secured != [10] or world.summary.relics_lost != [11] or world.summary.earned_currency != 60:
			return false
		var hits := only(events, "WALL_DAMAGED")
		if hits.is_empty() or hits.back().payload.wall_hp != world.wall_hp:
			return false
	return true


func test_pressure_caps_and_return_never_repeats_wave_healing() -> bool:
	for count in 9:
		setup()
		world.completed_waves = 2
		world.wall_hp = 25
		for i in count:
			add_relic(300005, world.unlocked_cells[i])
		send("EXTRACT")
		if world.wall_hp != 25 or world.extraction_load != count or world._speed_bonus != 250 + mini(210, 35 * count):
			return false
		var first: Dictionary = only(step(1), "ENEMY_SPAWNED")[0].payload
		if first.enemy_id != 400003 or first.max_hp != 215:
			return false
	return true


func test_last_tick_breach_precedes_success() -> bool:
	setup()
	advance()
	advance()
	send("EXTRACT")
	step(250)
	world.wall_hp = 999
	world._turrets.clear()
	step(149)
	if world.enemies.is_empty():
		return false
	world.wall_hp = 1
	world.enemies.front().lane_pos_milli = data.rules.lane_length_milli - 1
	step(1)
	return world.summary.outcome == "FAILED_VAULT_ONLY" and world.extraction_ticks_left == 0
