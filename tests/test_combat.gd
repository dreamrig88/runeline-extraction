extends "res://tests/sim_case.gd"


func test_clock_idle_and_cooldown() -> bool:
	setup()
	send("START_WAVE")
	var state := world.combat_rng.state
	if not step(9).is_empty() or world.wave_tick != 9 or world.combat_rng.state != state:
		return false
	for cell in [10, 12, 28]:
		if world.grid[cell].cooldown != 0 or world.grid[cell].prd_miss_count != 0:
			return false
	var events := step(1)
	if events[0].type != "EVT_ENEMY_SPAWNED" or events[0].tick != 10 or events[0].payload.lane_pos_milli != 0:
		return false
	if world.enemies[0].lane_pos_milli != 42 or only(events, "TURRET_FIRED").map(func(e): return e.payload.cell) != [10, 12, 28]:
		return false
	if not step(6).is_empty() or world.grid[12].cooldown != 1:
		return false
	return only(step(1), "TURRET_FIRED").map(func(e): return e.payload.cell) == [12, 28] and world.grid[12].cooldown == 7


func test_kill_precedes_movement_no_later_shots() -> bool:
	easy_waves()
	setup()
	var rng := SimRng.new(world.combat_rng.state)
	rng.next_milli()
	rng.next_range_int(950, 1050)
	var events := fight()
	return events.map(func(e): return e.type) == ["EVT_ENEMY_SPAWNED", "EVT_TURRET_FIRED", "EVT_ENEMY_KILLED",
		"EVT_PHASE_CHANGED", "EVT_REWARD_OFFERED"] and world.wall_hp == 100 and world.wave_tick == 1 and (
		world.grid[12].cooldown == 0 and world.grid[12].prd_miss_count == 0 and world.combat_rng.state == rng.state)


func test_shared_splash_defense_and_minimum() -> bool:
	data.waves.waves[0].spawns = [group(400001), group(400003), group(400002)]
	data.waves.enemies[1].defense = 1000000
	data.modules.modules[5].base_crit_rate_milli = 1000
	setup()
	send("REMOVE_ITEM", {"from_cell": 12})
	send("REMOVE_ITEM", {"from_cell": 28})
	send("START_WAVE")
	var rng := SimRng.new(world.combat_rng.state)
	rng.next_milli()
	var expected := (29 * 1500 / 1000) * rng.next_range_int(950, 1050) / 1000
	var events := step(1)
	var shot: Dictionary = events[3].payload
	return shot.target_uids == [1, 2, 3] and shot.is_crit and shot.damages == [expected, expected * 800 / 1000, 1] and (
		world.combat_rng.state == rng.state and world.grid[10].prd_miss_count == 0)


func test_leading_target_and_uid_tie() -> bool:
	data.waves.waves[0].spawns = [group(400002), group(400003), group(400003), group(400001)]
	setup()
	send("START_WAVE")
	step(12)
	return only(step(1), "TURRET_FIRED")[0].payload.target_uids == [2, 3, 4]


func test_haste_floor() -> bool:
	data.modules.modules[2].aura_haste_milli = 99999
	setup()
	send("START_WAVE")
	return only(step(12), "TURRET_FIRED").map(func(e): return e.tick) == [10, 10, 10, 12, 12, 12]


func test_prd_floor_and_cap() -> bool:
	setup()
	var rates := [-1, 0, 49, 50, 99, 249, 250, 999, 1001]
	return rates.map(world._dag.prd_coefficient) == [1, 1, 3, 4, 4, 56, 85, 640, 1000]


func test_independent_misses_and_wave_reset() -> bool:
	setup()
	send("START_WAVE")
	var rng := SimRng.new(world.combat_rng.state)
	var misses := {10: 0, 12: 0, 28: 0}
	var diverged := false
	for shot in only(step(), "TURRET_FIRED"):
		var cell: int = shot.payload.cell
		var c := 56 if cell == 10 else 85
		var crit: bool = rng.next_milli() < c * (misses[cell] + 1)
		rng.next_range_int(950, 1050)
		if crit != shot.payload.is_crit:
			return false
		misses[cell] = 0 if crit else misses[cell] + 1
		diverged = diverged or (cell == 28 and misses[12] != misses[28])
	for cell in misses:
		if world.grid[cell].prd_miss_count != misses[cell]:
			return false
	send("PICK_REWARD", {"offer_index": 0})
	send("START_WAVE")
	for cell in misses:
		if world.grid[cell].prd_miss_count != 0 or world.grid[cell].cooldown != 0:
			return false
	return diverged and world.wave_tick == 0 and world.combat_rng.state == rng.state


func test_leaks_in_uid_order_and_death_before_timeout() -> bool:
	data.rules.wall_max_hp = 8
	data.waves.enemies[0].speed_milli_per_tick = 10000
	data.waves.waves[0].spawns = [group(400001, 900), group(400001, 900), group(400002, 901)]
	setup()
	send("REMOVE_ITEM", {"from_cell": 19})
	var events := fight()
	return only(events, "WALL_DAMAGED").map(func(e): return e.payload.enemy_uid) == [1, 2] and world.wall_hp == -8 and (
		world.summary.outcome == "FAILED_VAULT_ONLY" and world.completed_waves == 0 and world.wave_tick == 900)


func test_timeout_live_then_unspawned() -> bool:
	data.waves.waves[0].spawns = [group(400001, 901), group(400002, 899), group(400006, 902)]
	setup()
	send("REMOVE_ITEM", {"from_cell": 19})
	var events := fight()
	var leaks := only(events, "WALL_DAMAGED")
	return leaks.map(func(e): return e.payload.damage) == [25, 8, 40] and leaks.map(func(e): return e.payload.enemy_uid) == [1, 2, 3] and (
		world.wave_tick == 900 and world.wall_hp == 27 and world.completed_waves == 1 and world.phase == "REWARD_PICK")


func test_timeout_fatal_no_reward() -> bool:
	data.waves.waves[0].spawns = [group(400006, 901, 3)]
	setup()
	var events := fight()
	return world.wall_hp == -20 and world.wave_tick == 900 and world.completed_waves == 0 and (
		world.phase == "RUN_SUMMARY" and only(events, "REWARD_OFFERED").is_empty())


func test_multi_refiner_cap_and_final_win() -> bool:
	easy_waves()
	data.rules.starter_module_ids.append(200103)
	setup()
	advance()
	place(9, 18)
	place(10, 27)
	place(12, 26)
	if world.metrics.expected_refine_gain_value != 120:
		return false
	var second := only(fight(), "RELIC_REFINED")
	if second.map(func(e): return e.payload.new_stacks) != [1, 2] or world.metrics.expected_refine_gain_value != 60:
		return false
	send("PICK_REWARD", {"offer_index": 0})
	var third := only(fight(), "RELIC_REFINED")
	return third.size() == 1 and third[0].payload.new_base_value == 280 and world.grid[26].refine_stacks == 3 and (
		world.metrics.expected_refine_gain_value == 0 and world.summary.earned_currency == 728 and world.completed_waves == 3)
