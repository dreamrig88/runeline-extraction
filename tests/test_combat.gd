extends "res://tests/sim_case.gd"


func test_clock_idle_and_cooldown() -> bool:
	setup()
	send("START_WAVE")
	var first: int = data.waves.waves[0].spawns[0].start_tick
	var gun := module(200201)
	var s: int = data.rules.fixed_scale
	var interval_milli: int = gun.base_interval_ticks * s * s / (s + module(200102).aura_haste_milli)
	var first_cd: int = (interval_milli + s - 1) / s
	var state := world.combat_rng.state
	if not step(first - 1).is_empty() or world.wave_tick != first - 1 or world.combat_rng.state != state:
		return false
	for cell in [10, 12, 28]:
		if world.grid[cell].cooldown != 0 or world.grid[cell].cooldown_milli != 0 or world.grid[cell].prd_miss_count != 0:
			return false
	var events := step(1)
	if events[0].type != "EVT_ENEMY_SPAWNED" or events[0].tick != first or events[0].payload.lane_pos_milli != 0:
		return false
	if world.enemies[0].lane_pos_milli != data.waves.enemies[0].speed_milli_per_tick or only(events, "TURRET_FIRED").map(func(e): return e.payload.cell) != [10, 12, 28]:
		return false
	if not step(first_cd - 1).is_empty() or world.grid[12].cooldown != 1:
		return false
	var second_rem: int = interval_milli - first_cd * s + interval_milli
	return only(step(1), "TURRET_FIRED").map(func(e): return e.payload.cell) == [12, 28] and world.grid[12].cooldown_milli == second_rem


func test_kill_precedes_movement_no_later_shots() -> bool:
	easy_waves()
	setup()
	var rng := SimRng.new(world.combat_rng.state)
	rng.next_milli()
	rng.next_range_int(data.rules.damage_jitter_min_milli, data.rules.damage_jitter_max_milli)
	var events := fight()
	return events.map(func(e): return e.type) == ["EVT_ENEMY_SPAWNED", "EVT_TURRET_FIRED", "EVT_ENEMY_KILLED",
		"EVT_PHASE_CHANGED", "EVT_REWARD_OFFERED"] and world.wall_hp == data.rules.wall_max_hp and world.wave_tick == 1 and (
		world.grid[12].cooldown == 0 and world.grid[12].prd_miss_count == 0 and world.combat_rng.state == rng.state)


func test_shared_splash_defense_and_minimum() -> bool:
	data.waves.waves[0].spawns = [group(400001), group(400003), group(400002)]
	data.waves.enemies[1].defense = 1000000
	module(200202).base_crit_rate_milli = data.rules.fixed_scale
	setup()
	send("REMOVE_ITEM", {"from_cell": 12})
	send("REMOVE_ITEM", {"from_cell": 28})
	send("START_WAVE")
	var rng := SimRng.new(world.combat_rng.state)
	rng.next_milli()
	var jitter := rng.next_range_int(data.rules.damage_jitter_min_milli, data.rules.damage_jitter_max_milli)
	var expected := []
	for i in [0, 2, 1]:
		expected.append(shot_damage(module(200202).base_damage, module(200101).aura_dmg_bonus_milli,
			data.rules.base_crit_dmg_bonus_milli, jitter, data.waves.enemies[i].defense, 0))
	var events := step(1)
	var shot: Dictionary = events[3].payload
	return shot.target_uids == [1, 2, 3] and shot.is_crit and shot.damages == expected and (
		world.combat_rng.state == rng.state and world.grid[10].prd_miss_count == 0)


func test_leading_target_and_uid_tie() -> bool:
	data.waves.waves[0].spawns = [group(400002), group(400003), group(400003), group(400001)]
	setup()
	send("START_WAVE")
	step(world._turrets[0].interval)
	return only(step(1), "TURRET_FIRED")[0].payload.target_uids == [2, 3, 4]


func test_haste_floor() -> bool:
	module(200101).aura_haste_milli = data.rules.fixed_scale * module(200202).base_interval_ticks
	setup()
	send("START_WAVE")
	var first: int = data.waves.waves[0].spawns[0].start_tick
	var second: int = first + data.rules.min_attack_interval_ticks
	return only(step(second), "TURRET_FIRED").map(func(e): return e.tick) == [first, first, first, second, second, second]


func test_prd_floor_and_cap() -> bool:
	setup()
	var table: Array = data.rules.prd_crit_c_table_milli
	for i in table.size():
		var row: Dictionary = table[i]
		if world._dag.prd_coefficient(row.nominal_milli) != row.c_milli:
			return false
		if i > 0:
			var lo: Dictionary = table[i - 1]
			var mid: int = (lo.nominal_milli + row.nominal_milli) / 2
			var want: int = lo.c_milli + (row.c_milli - lo.c_milli) * (mid - lo.nominal_milli) / (row.nominal_milli - lo.nominal_milli)
			if world._dag.prd_coefficient(mid) != want:
				return false
	return world._dag.prd_coefficient(0) == 1 and world._dag.prd_coefficient(data.rules.fixed_scale + 1) == table.back().c_milli


func test_independent_misses_and_wave_reset() -> bool:
	setup()
	send("START_WAVE")
	var rng := SimRng.new(world.combat_rng.state)
	var misses := {10: 0, 12: 0, 28: 0}
	var diverged := false
	for shot in only(step(), "TURRET_FIRED"):
		var cell: int = shot.payload.cell
		var rate: int = module(shot.payload.module_id).base_crit_rate_milli + module(200102).aura_crit_rate_milli
		var c := world._dag.prd_coefficient(rate)
		var crit: bool = rng.next_milli() < c * (misses[cell] + 1)
		rng.next_range_int(data.rules.damage_jitter_min_milli, data.rules.damage_jitter_max_milli)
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
	var t: int = data.rules.max_wave_ticks
	var damage: int = data.waves.enemies[0].wall_damage
	data.rules.wall_max_hp = damage
	data.waves.enemies[0].speed_milli_per_tick = data.rules.lane_length_milli
	data.waves.waves[0].spawns = [group(400001, t), group(400001, t), group(400002, t + 1)]
	setup()
	send("REMOVE_ITEM", {"from_cell": 19})
	var events := fight()
	return only(events, "WALL_DAMAGED").map(func(e): return e.payload.enemy_uid) == [1, 2] and world.wall_hp == -damage and (
		world.summary.outcome == "FAILED_VAULT_ONLY" and world.completed_waves == 0 and world.wave_tick == t)


func test_timeout_live_then_unspawned() -> bool:
	var t: int = data.rules.max_wave_ticks
	data.waves.waves[0].spawns = [group(400001, t + 1), group(400002, t - 1), group(400006, t + 2)]
	setup()
	send("REMOVE_ITEM", {"from_cell": 19})
	var leaks := only(fight(), "WALL_DAMAGED")
	var damages := [1, 0, 5].map(func(i): return data.waves.enemies[i].wall_damage)
	return leaks.map(func(e): return e.payload.damage) == damages and leaks.map(func(e): return e.payload.enemy_uid) == [1, 2, 3] and (
		world.wave_tick == t and world.wall_hp == data.rules.wall_max_hp - damages.reduce(func(a,b): return a+b) and world.phase == "REWARD_PICK")


func test_timeout_fatal_no_reward() -> bool:
	var t: int = data.rules.max_wave_ticks
	var damage: int = data.waves.enemies[5].wall_damage
	var count: int = data.rules.wall_max_hp / damage + 1
	data.waves.waves[0].spawns = [group(400006, t + 1, count)]
	setup()
	var events := fight()
	return world.wall_hp == data.rules.wall_max_hp - count * damage and world.wave_tick == t and (
		world.phase == "RUN_SUMMARY" and only(events, "REWARD_OFFERED").is_empty())


func test_multi_refiner_cap_and_speed() -> bool:
	easy_waves()
	layout({19: 200001, 18: 200103, 27: 200107})
	setup()
	add_relic(300006, 26)
	var cap: int = relic(300006).max_refine_stacks
	var stacks := 0
	for i in data.rules.campaign_waves:
		var expected := []
		var old := stacks
		for id in [200103, 200107]:
			if stacks < cap:
				stacks = mini(cap, stacks + module(id).refine_stacks_per_wave)
				expected.append(stacks)
		if world.metrics.expected_refine_gain_value != value_of(300006, stacks) - value_of(300006, old):
			return false
		var events := only(fight(), "RELIC_REFINED")
		if events.map(func(e): return e.payload.new_stacks) != expected or world.grid[26].refine_stacks != stacks:
			return false
		send("PICK_REWARD", {"offer_index": 0})
		if old == cap:
			return world.metrics.expected_refine_gain_value == 0
	return false


func test_highest_hp_ties_penetration_and_crit_damage() -> bool:
	layout({19: 200205, 18: 200104, 10: 200001, 11: 200105, 27: 200104, 26: 200001})
	var s: int = data.rules.fixed_scale
	module(200205).base_crit_rate_milli = s
	data.waves.waves[0].spawns = [group(400001), group(400002), group(400002), group(400002)]
	setup()
	send("START_WAVE")
	world.grid[19].cooldown = 2
	world.grid[19].cooldown_milli = 2000
	step(1)
	world.enemies[2].lane_pos_milli += 1
	world.enemies[3].lane_pos_milli += 1
	var rng := SimRng.new(world.combat_rng.state)
	rng.next_milli()
	var jitter := rng.next_range_int(data.rules.damage_jitter_min_milli, data.rules.damage_jitter_max_milli)
	var pen := mini(data.rules.max_armor_pen_milli, module(200205).base_armor_pen_milli + 2 * module(200104).aura_armor_pen_milli)
	var damage := shot_damage(module(200205).base_damage, 2 * module(200104).aura_dmg_bonus_milli,
		data.rules.base_crit_dmg_bonus_milli + module(200105).aura_crit_dmg_milli, jitter, data.waves.enemies[1].defense, pen)
	var shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	return shot.target_uids == [3] and shot.is_crit and shot.damages == [damage]


func test_slow_speed_and_expiration() -> bool:
	layout({10: 200001, 11: 200106, 12: 200204, 18: 200107, 28: 200107})
	data.waves.waves[0].spawns = [group(400010)]
	setup()
	send("START_WAVE")
	step(1)
	world.grid[12].cooldown = data.rules.max_wave_ticks
	world.grid[12].cooldown_milli = data.rules.max_wave_ticks * 1000
	var enemy: Dictionary = world.enemies[0]
	var s: int = data.rules.fixed_scale
	var slow := mini(data.rules.max_slow_milli, maxi(module(200204).slow_milli, module(200106).aura_slow_milli))
	var duration := maxi(module(200204).slow_ticks, module(200106).aura_slow_ticks)
	var speed: int = data.waves.enemies.back().speed_milli_per_tick
	var bonus: int = module(200107).enemy_speed_bonus_milli
	var distance := maxi(1, speed * (s + bonus - slow) / s)
	if enemy.slow_ticks != duration - 1 or enemy.slow_milli != slow or enemy.lane_pos_milli != distance:
		return false
	step(duration - 1)
	if enemy.slow_ticks != 0 or enemy.slow_milli != 0 or enemy.lane_pos_milli != distance * duration:
		return false
	step(1)
	return enemy.lane_pos_milli == distance * duration + speed * (s + bonus) / s


func test_speed_and_slow_caps() -> bool:
	layout({10: 200001, 11: 200106, 12: 200201, 18: 200107, 19: 200001, 20: 200107})
	module(200107).enemy_speed_bonus_milli = data.rules.max_enemy_speed_bonus_milli
	module(200106).aura_slow_milli = data.rules.fixed_scale
	setup()
	send("START_WAVE")
	return world._speed_bonus == data.rules.max_enemy_speed_bonus_milli and world._turrets[0].slow_milli == data.rules.max_slow_milli


func test_kill_ramp_damage_cap_reset() -> bool:
	easy_waves()
	layout({10: 200001, 11: 200101, 12: 200206})
	var spec := module(200206)
	var count: int = spec.kill_ramp_max_stacks + 2
	data.waves.waves[0].spawns = [group(400001, 1, count, spec.base_interval_ticks)]
	setup()
	var rng := SimRng.new(world.combat_rng.state)
	var shots := only(fight(), "TURRET_FIRED")
	if shots.size() != count or world.grid[12].wave_kill_stacks != spec.kill_ramp_max_stacks:
		return false
	for i in count:
		rng.next_milli()
		var jitter := rng.next_range_int(data.rules.damage_jitter_min_milli, data.rules.damage_jitter_max_milli)
		var bonus: int = module(200101).aura_dmg_bonus_milli + mini(i, spec.kill_ramp_max_stacks) * spec.kill_ramp_dmg_milli
		var expected := shot_damage(spec.base_damage, bonus, data.rules.base_crit_dmg_bonus_milli if shots[i].payload.is_crit else 0,
			jitter, data.waves.enemies[0].defense, spec.base_armor_pen_milli)
		if shots[i].payload.damages != [expected]:
			return false
	send("PICK_REWARD", {"offer_index": 0})
	send("START_WAVE")
	return world.grid[12].wave_kill_stacks == 0


func test_slow_refresh_independent_maxima() -> bool:
	layout({19: 200001, 11: 200106, 10: 200201, 12: 200204})
	data.waves.waves[0].spawns = [group(400010)]
	module(200106).aura_slow_ticks = module(200204).slow_ticks + 1
	setup()
	send("START_WAVE")
	step(1)
	var enemy: Dictionary = world.enemies[0]
	var strongest := maxi(module(200204).slow_milli, module(200106).aura_slow_milli)
	if enemy.slow_milli != strongest or enemy.slow_ticks != module(200106).aura_slow_ticks - 1:
		return false
	world.grid[10].cooldown = 0
	world.grid[10].cooldown_milli = 0
	step(1)
	return enemy.slow_milli == strongest and enemy.slow_ticks == module(200106).aura_slow_ticks - 1


func test_sacrifice_after_heal_clamps_and_never_cracks() -> bool:
	layout({11: 200003})
	setup()
	add_relic(300005, 10)
	add_relic(300002, 12)
	var events := send("START_WAVE")
	var cost: int = module(200003).start_wave_wall_cost
	var heal: Dictionary = only(events, "WALL_HEALED")[0].payload
	return heal.amount == mini(cost, relic(300005).start_wave_wall_heal) and heal.wall_hp == data.rules.wall_max_hp and (
		world.wall_hp == data.rules.wall_max_hp
		and only(events, "WALL_DAMAGED").is_empty() and not world.grid[12].cracked)
