extends RefCounted
## The beacon opens after rewards. Returning is a timed COMBAT substate.

static func next_window(rules: Dictionary, cleared: int) -> int:
	for window in rules.extract_window_waves:
		if window > cleared:
			return window
	var period: int = rules.endless_extract_interval
	return cleared + period - (cleared - rules.campaign_waves) % period


static func start(world: RefCounted, events: Array) -> void:
	var rules: Dictionary = world._rules
	world.wave = world.completed_waves
	world.extraction_active = true
	world.extraction_ticks_left = rules.extraction_duration_ticks
	world.extraction_load = 0
	for item in world.grid:
		if item != null and item.kind == "RELIC":
			world.extraction_load += 1
	world._start_wave(events)
	world._speed_bonus = mini(rules.max_enemy_speed_bonus_milli, world._speed_bonus + rules.extraction_speed_bonus_milli + mini(
		rules.extraction_load_cap_milli, world.extraction_load * rules.extraction_load_step_milli))
	events.append(world._event("EVT_EXTRACTION_STARTED", {
		"duration_ticks": rules.extraction_duration_ticks, "load": world.extraction_load}))


# Reuse the cleared wave's regular enemies, cycling cohorts every five seconds.
# Bosses stay defeated. A full-strength gate cannot tank even the first 13 hits.
static func groups(world: RefCounted, spawns: Array) -> Array:
	var pool := []
	for spawn in spawns:
		if not world._enemy_specs[spawn.enemy_id].is_elite:
			pool.append(spawn.enemy_id)
	if pool.is_empty():
		pool.append(spawns[0].enemy_id)
	var schedule := []
	var intervals: Array = world._rules.extraction_interval_ticks
	var window := mini(260, world._rules.extraction_duration_ticks)
	var segment: int = window / intervals.size()
	for i in intervals.size():
		var interval: int = intervals[i]
		schedule.append({"start_tick": 1 + i * segment, "enemy_id": pool[i % pool.size()],
			"interval_ticks": interval, "count": 1 + (segment - 1) / interval})
	return schedule


static func health(world: RefCounted, hp: int) -> int:
	var rules: Dictionary = world._rules
	var depth := mini(world.wave, rules.campaign_waves) / 2 - 1
	return maxi(1, hp * (rules.extraction_hp_milli + depth * rules.extraction_hp_step_milli) / GridDag.SCALE)


static func resolve(world: RefCounted, events: Array) -> void:
	world.extraction_ticks_left -= 1
	if world.wall_hp <= 0:
		world._finish("FAILED_VAULT_ONLY", events)
	elif world.extraction_ticks_left == 0:
		world.enemies.clear()
		world._finish("EXTRACTED_FULL" if world.wave >= world._rules.campaign_waves else "EXTRACTED_EARLY", events)
