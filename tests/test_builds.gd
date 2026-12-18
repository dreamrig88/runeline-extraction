extends "res://tests/sim_case.gd"


func test_reward_query_is_read_only_and_matches_real_preview() -> bool:
	setup()
	fight()
	var before := world.get_snapshot()
	var loot := world.loot_rng.state
	var combat := world.combat_rng.state
	var forecast := world.build_forecast()
	if world.get_snapshot() != before or loot != world.loot_rng.state or combat != world.combat_rng.state:
		return false
	for mid in before.pending_offers:
		if not forecast.offers.has(mid):
			return false
	send("PICK_REWARD", {"offer_index": 0})
	world._grant("MODULE", 200203)
	var iid: int = world.bench.back().instance_id
	var hint: Dictionary = world.build_forecast().bench[iid]
	if hint.cell != 26 or hint.replace or hint.splash <= 0:
		return false
	var event: Dictionary = send("PREVIEW_PLACEMENT", {"source_kind": "BENCH", "instance_id": iid, "from_cell": -1, "to_cell": hint.cell})[0]
	return hint.splash == event.payload.delta_splash_dps_milli and hint.dps == event.payload.delta_dps_milli


func test_no_synergy_badge_for_disconnected_tower() -> bool:
	setup()
	send("REMOVE_ITEM", {"from_cell": 19})
	world._grant("MODULE", 200205)
	var iid: int = world.bench.back().instance_id
	return world.build_forecast().bench[iid].cell == -1


func test_forecast_tracks_refining_pairs_and_excludes_bench() -> bool:
	easy_waves()
	layout({19: 200001, 11: 200101, 12: 200201, 27: 200103})
	setup()
	add_relic(300007, 26)
	world._grant("RELIC", 300008)
	var hint: Dictionary = world.build_forecast().bench[world.bench.back().instance_id]
	if hint.pair <= 0 and hint.gain <= 0:
		return false
	add_relic(300005, 18)
	var forecast := world.build_forecast()
	if forecast.values[26] != 182 or forecast.values[18] != 90 or forecast.values.size() != 2:
		return false
	advance()
	if world.build_forecast().extract != forecast.next:
		return false
	forecast = world.build_forecast()
	advance()
	if world.build_forecast().extract != forecast.next:
		return false
	extract_and_defend()
	return world.summary.earned_currency == forecast.next


func test_vault_estimate_includes_breakage_without_cracking_live_relic() -> bool:
	setup()
	add_relic(300002, 26)
	add_relic(300008, 28)
	send("TOGGLE_INSURE", {"cell": 26})
	var forecast := world.build_forecast()
	if world.grid[26].cracked or forecast.values[26] != 240 or forecast.vault != 72:
		return false
	send("REMOVE_ITEM", {"from_cell": 19})
	world.wall_hp = 1
	fight()
	return world.summary.earned_currency == forecast.vault and world.summary.relics_secured.size() == 1


func test_tutorial_deployment_has_two_active_links_and_wins_first_wave() -> bool:
	setup()
	send("MOVE_ITEM", {"from_cell": 10, "to_cell": 11})
	var before: int = world.metrics.total_dps_milli
	if 11 in world.metrics.active_cells:
		return false
	send("MOVE_ITEM", {"from_cell": 11, "to_cell": 10})
	var after: int = world.metrics.total_dps_milli
	print("Guided DPS milli ", before, " -> ", after)
	if before <= 0 or after * 100 < before * 125:
		return false
	var buffs: Array = world.metrics.links.filter(func(link): return link.to_cell == 10 and link.kind == "BUFF_TURRET")
	fight()
	return buffs.size() == 2 and world.phase == "REWARD_PICK"


func test_weighted_offers_are_distinct_and_repeatable() -> bool:
	easy_waves()
	for seed_id in range(1, 513):
		setup(true, seed_id)
		fight()
		var offers := world.pending_offers.duplicate()
		var state := world.loot_rng.state
		if offers.size() != 3 or offers.any(func(mid): return offers.count(mid) != 1):
			printerr("duplicate seed=", seed_id, " offers=", offers)
			return false
		setup(true, seed_id)
		fight()
		if world.pending_offers != offers or world.loot_rng.state != state:
			return false
	return true
