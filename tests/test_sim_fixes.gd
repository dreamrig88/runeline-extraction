extends "res://tests/sim_case.gd"
const BlueprintCodec := preload("res://sim/blueprint_codec.gd")


func test_unpowered_relic_no_escort_and_powered_escorts() -> bool:
	easy_waves()
	setup(false)
	world.meta_grid_level = 2
	send("START_RUN", {"run_seed": 701})
	add_relic(300001, 26) # adjacent to active T1 (18, 27)
	add_relic(300001, 25) # unpowered corner, no active T0/T1 neighbor
	var fc := world.build_forecast()
	advance()
	if world.grid[26].escort_waves != 1 or world.grid[25].escort_waves != 0:
		return false
	var fc2 := world.build_forecast()
	# W1 next_rate is 1000 (200 total); W2 next_rate is 1700 (escorted 26 -> 170, unescorted 25 -> 100 = 270).
	return fc.next == 200 and fc2.next == 170 + 100


func test_kill_pulse_shave_cap_750_echo_skip_and_stasis_dedup() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 5000
	data.waves.enemies[0].defense = 0
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 702})
	send("START_WAVE")
	step(2)
	world.enemies[0].hp = 1
	world.enemies[1].hp = 10
	world.cards.double_cast_charges = 1
	world.overload.heat = 550
	var card := {"card_uid": world.cards.next_uid, "card_id": 700204}
	world.cards.next_uid += 1
	world.cards.hand = [card]
	send("PLAY_CARD", {"card_uid": card.card_uid, "target_type": "TURRET", "target_cell": 12})
	if world.cards.active_fx[0].kill_pulse_shave != 750:
		return false
	# Add ECHO_SPLIT effect; echo kill of enemy 2 must NOT emit a second CARD_KILL_PULSE.
	world.cards.gcd = 0
	var echo := {"card_uid": world.cards.next_uid, "card_id": 700201}
	world.cards.next_uid += 1
	world.cards.hand = [echo]
	send("PLAY_CARD", {"card_uid": echo.card_uid, "target_type": "TURRET", "target_cell": 12})
	world.grid[12].cooldown = 1
	world.grid[12].cooldown_milli = 1000
	var ev := step(1)
	if only(ev, "CARD_KILL_PULSE").size() != 1:
		return false
	# Overlapping stasis zones record each damage event ONLY into the highest-mult zone.
	world.cards.active_fx = [
		{"fx_uid": 1, "card_id": 700303, "stasis_mult_milli": 1400, "lane_min_milli": 0, "lane_max_milli": 10000, "stasis_recorded": {}, "ticks_left": 10, "slow_milli": 0, "phantom_link": false, "heat_lock_milli": 0, "cells": []},
		{"fx_uid": 2, "card_id": 700303, "stasis_mult_milli": 1700, "lane_min_milli": 0, "lane_max_milli": 10000, "stasis_recorded": {}, "ticks_left": 10, "slow_milli": 0, "phantom_link": false, "heat_lock_milli": 0, "cells": []},
	]
	world.cards.record_stasis_damage({"enemy_uid": 99, "lane_pos_milli": 5000}, 100)
	return world.cards.active_fx[0].stasis_recorded.is_empty() and world.cards.active_fx[1].stasis_recorded.get(99, 0) == 100


func test_fractional_accumulator_rate_and_extraction_window() -> bool:
	setup()
	for w in [2, 4, 6, 8, 10]:
		var sched := SimWorld.Finale.groups(world, data.waves.waves[w - 1].spawns)
		for g in sched:
			var last_tick: int = g.start_tick + (g.count - 1) * g.interval_ticks
			if last_tick > 260:
				return false
	# RIFT_BALLISTA (10t) + GALE_TUNER (+240 haste) => interval_milli = 8064 => ~12.4 shots in 100 ticks (not floored 8t=12.5 or 7t=14.3!)
	layout({19: 200001, 18: 200102, 10: 200201})
	data.waves.enemies[0].max_hp = 999999
	data.waves.enemies[0].speed_milli_per_tick = 1
	data.waves.waves[0].spawns = [group(400001, 1, 1, 1)]
	setup()
	send("START_WAVE")
	var shots := only(step(100), "TURRET_FIRED")
	return shots.size() == 13 and world._turrets[0].interval_milli == 8064


func test_w5_and_w10_boss_phases_and_expiry() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	setup()
	world.wave = 5
	world.phase = "COMBAT"
	world.overload.heat = 200
	var boss5 := {"enemy_uid": 50, "enemy_id": 400008, "hp": 3100, "max_hp": 4800, "lane_pos_milli": 1000, "speed": 22, "wall_damage": 40, "defense": 95, "slow_milli": 0, "slow_ticks": 0}
	world.enemies = [boss5]
	var ev5: Array = []
	SimWorld.BossPhases.check_enemy(world, boss5, ev5)
	if only(ev5, "BOSS_PHASE").size() != 1 or boss5.boss_phase != 1 or world.overload.heat != 350 or boss5.defense != 120:
		return false
	for _t in 60:
		SimWorld.BossPhases.tick_enemies(world)
	if boss5.defense != 95:
		return false
	world.wave = 10
	var boss10 := {"enemy_uid": 60, "enemy_id": 400010, "hp": 3000, "max_hp": 11500, "lane_pos_milli": 1000, "speed": 20, "wall_damage": 55, "defense": 135, "slow_milli": 0, "slow_ticks": 0}
	world.enemies = [boss10]
	var ev10: Array = []
	SimWorld.BossPhases.check_enemy(world, boss10, ev10)
	if only(ev10, "BOSS_PHASE").size() != 2 or boss10.boss_phase != 2 or boss10.defense != 215 or boss10.speed != 40:
		return false
	for _t in 80:
		SimWorld.BossPhases.tick_enemies(world)
	return boss10.defense == 135 and boss10.speed == 20


func test_blueprint_codec_weekly_helpers_and_relic_short_names() -> bool:
	setup()
	for r in data.relics.relics:
		if not r.get("short_name") is String or str(r.short_name).is_empty():
			return false
	var sample := [{"cell": 28, "template_id": 200201}, {"cell": 19, "template_id": 200001}, {"cell": 11, "template_id": 200101}]
	var code := BlueprintCodec.encode(sample, world._modules)
	if not code.begins_with("RLBP1:"):
		return false
	var dec := BlueprintCodec.decode(code, world._modules)
	if not dec.ok or dec.layout != [{"cell": 11, "template_id": 200101}, {"cell": 19, "template_id": 200001}, {"cell": 28, "template_id": 200201}]:
		return false
	var bad := code.left(code.length() - 1) + ("A" if code.right(1) != "A" else "B")
	if BlueprintCodec.decode(bad, world._modules).ok or BlueprintCodec.decode("BAD:123").ok:
		return false
	var s1 := BlueprintCodec.weekly_seed(2026, 52)
	var s2 := BlueprintCodec.weekly_seed(2026, 52)
	var s3 := BlueprintCodec.weekly_seed(2026, 53)
	var wb := BlueprintCodec.weekly_best_entry({}, 4, 1200, 2026, 52)
	wb = BlueprintCodec.weekly_best_entry(wb, 3, 2000, 2026, 52)
	var wb_next := BlueprintCodec.weekly_best_entry(wb, 2, 500, 2026, 53)
	return s1 > 0 and s1 == s2 and s1 != s3 and wb.best_wave == 4 and wb.best_score == 2000 and wb_next.best_wave == 2 and wb_next.best_score == 500
