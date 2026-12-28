extends "res://tests/sim_case.gd"


func test_offer_does_not_grant_until_picked() -> bool:
	easy_waves()
	setup()
	var rng := SimRng.new(world.loot_rng.state)
	var weights: Array = data.modules.modules.map(func(m): return m.offer_weight)
	var offers := []
	for i in data.rules.reward_offer_count:
		var index := rng.weighted_pick_index(weights)
		offers.append(data.modules.modules[index].id)
		weights[index] = 0
	var drops := []
	var spec: Dictionary = data.waves.waves[0]
	for i in spec.drop_relic_count:
		drops.append(spec.drop_relic_pool[rng.next_range_int(0, spec.drop_relic_pool.size() - 1)])
	var offer: Dictionary = only(fight(), "REWARD_OFFERED")[0].payload
	if world.completed_waves != 1 or world.bench.size() != 1 or offer.module_offers != offers or offer.dropped_relic_templates != drops or world.loot_rng.state != rng.state:
		return false
	if not rejected("PICK_REWARD", {"offer_index": offers.size()}, "INVALID_OFFER_INDEX"):
		return false
	send("PICK_REWARD", {"offer_index": 2})
	return world.bench.map(func(i): return i.template_id) == [200103, offer.module_offers[2]] + drops and (
		world.bench.map(func(i): return i.instance_id) == [9, 10, 11, 12] and world.pending_offers.is_empty()
		and world.pending_relic_templates.is_empty() and world.wave == 2 and world.completed_waves == 1
		and rejected("PICK_REWARD", {"offer_index": 2}, "INVALID_PHASE"))


func test_extraction_multipliers_and_confirmation() -> bool:
	easy_waves()
	for w in range(1, data.rules.campaign_waves + 1):
		setup()
		for i in w:
			advance()
		var id: int = world.bench.back().template_id
		place(world.bench.back().instance_id, 26)
		var mult: int = data.rules.extract_multipliers_milli[str(w)]
		if world.get_snapshot().extract_multiplier_milli != mult:
			return false
		if w % 2:
			if not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
				return false
			continue
		var receipts := only(extract_and_defend(), "RUN_ENDED")
		if receipts.size() != 1:
			return false
		var result: Dictionary = receipts[0].payload
		if world.phase != "RUN_SUMMARY" or result.completed_waves != w or result.multiplier_milli != mult:
			return false
		if result.earned_currency != value_of(id) or result.state_hash != world.compute_state_hash() or world.currency_essence != 0:
			return false
		if (result.outcome == "EXTRACTED_FULL") != (w == data.rules.campaign_waves):
			return false
		send("CONFIRM_SUMMARY")
		if world.phase != "HUB" or world.currency_essence != result.earned_currency or world.stats.highest_wave_cleared != w:
			return false
		if world.stats.runs_extracted != 1 or world.stats.relics_extracted_total != 1 or not rejected("CONFIRM_SUMMARY", {}, "INVALID_PHASE"):
			return false
	return true


func test_bench_only_zero() -> bool:
	easy_waves()
	setup()
	advance()
	advance()
	extract_and_defend()
	return world.summary.outcome == "EXTRACTED_EARLY" and world.summary.earned_currency == 0 and world.summary.relics_lost == [11, 12, 14, 15]


func test_insurance_unload_and_swap() -> bool:
	easy_waves()
	setup()
	advance()
	place(11, 26)
	place(9, 18)
	send("TOGGLE_INSURE", {"cell": 26})
	advance()
	send("MOVE_ITEM", {"from_cell": 26, "to_cell": 28})
	if not world.grid[28].insured or world.grid[28].refine_stacks != module(200103).refine_stacks_per_wave:
		return false
	send("REMOVE_ITEM", {"from_cell": 28})
	if world.bench.back().insured or world.bench.back().refine_stacks != module(200103).refine_stacks_per_wave:
		return false
	place(11, 28)
	send("TOGGLE_INSURE", {"cell": 28})
	place(12, 28)
	return world.grid[28].instance_id == 12 and not world.bench.back().insured and world.bench.back().refine_stacks == module(200103).refine_stacks_per_wave


func test_failure_two_insured_only() -> bool:
	easy_waves()
	data.waves.waves[2].spawns = [group(400002)]
	data.waves.enemies[1].wall_damage = data.rules.wall_max_hp
	data.waves.waves[0].drop_relic_pool = []
	setup()
	advance()
	place(11, 26)
	place(9, 18)
	advance()
	place(12, 28)
	place(14, 12)
	send("TOGGLE_INSURE", {"cell": 26})
	send("TOGGLE_INSURE", {"cell": 28})
	if not rejected("TOGGLE_INSURE", {"cell": 12}, "VAULT_FULL"):
		return false
	send("REMOVE_ITEM", {"from_cell": 19})
	fight()
	var id: int = data.waves.waves[0].drop_relic_id
	var expected: int = value_of(id, module(200103).refine_stacks_per_wave) + value_of(id) * data.rules.failed_vault_multiplier_milli / data.rules.fixed_scale
	if world.summary.relics_secured != [11, 12] or world.summary.relics_lost != [14, 15] or world.summary.earned_currency != expected:
		return false
	send("CONFIRM_SUMMARY")
	return world.stats.runs_failed == 1 and world.currency_essence == expected


func test_upgrade_inheritance_and_cap() -> bool:
	setup(false)
	var core: Dictionary = data.meta_upgrades.upgrades[0]
	var inherited := [200103]
	for row in core.levels:
		world.currency_essence += row.cost
		if row.bonus_starter_module_id:
			inherited.append(row.bonus_starter_module_id)
		var event: Dictionary = send("BUY_META_UPGRADE", {"upgrade_id": core.id})[0]
		if event.type != "EVT_META_UPGRADED" or event.payload.new_level != row.level or event.payload.cost_paid != row.cost:
			return false
	if world.currency_essence != 0 or not rejected("BUY_META_UPGRADE", {"upgrade_id": core.id}, "MAX_UPGRADE_REACHED"):
		return false
	send("START_RUN", {"run_seed": 2})
	var scale: int = data.rules.fixed_scale
	var damage: int = module(200201).base_damage * (scale + core.levels.back().global_dmg_bonus_milli) / scale
	return world.bench.map(func(i): return i.template_id) == inherited and (
		world._turrets[1].d2 == damage * (scale + module(200101).aura_dmg_bonus_milli) / scale)


func test_grid_expansion_all_levels() -> bool:
	easy_waves()
	setup(false)
	if not rejected("BUY_META_UPGRADE", {"upgrade_id": 509999}, "UNKNOWN_UPGRADE_ID"):
		return false
	var upgrade: Dictionary = data.meta_upgrades.upgrades[1]
	var cmd := {"upgrade_id": upgrade.id}
	if not rejected("BUY_META_UPGRADE", cmd, "INSUFFICIENT_CURRENCY"):
		return false
	var previous: Array = data.rules.unlocked_cells
	for row in upgrade.levels:
		if world.get_snapshot().unlocked_cells != previous:
			return false
		world.currency_essence = row.cost
		var buy := send("BUY_META_UPGRADE", cmd)
		if buy[0].payload.new_level != row.level or world.currency_essence != 0 or world.meta_level != 0:
			return false
		send("START_RUN", {"run_seed": row.level})
		var snapshot := world.get_snapshot()
		if snapshot.meta_grid_level != row.level or snapshot.unlocked_cells != row.unlocked_cells:
			return false
		for cell in row.unlocked_cells:
			if cell not in previous:
				if send("MOVE_ITEM", {"from_cell": 19, "to_cell": cell})[0].type != "EVT_GRID_RECOMPUTED":
					return false
				send("MOVE_ITEM", {"from_cell": cell, "to_cell": 19})
		advance()
		advance()
		extract_and_defend()
		send("CONFIRM_SUMMARY")
		previous = row.unlocked_cells
	return previous.size() == GridDag.SIZE and rejected("BUY_META_UPGRADE", cmd, "MAX_UPGRADE_REACHED")


func test_currency_cap() -> bool:
	easy_waves()
	setup()
	world.currency_essence = data.currencies.currencies[0].max_cap - 1
	advance()
	place(11, 26)
	advance()
	extract_and_defend()
	send("CONFIRM_SUMMARY")
	return world.currency_essence == data.currencies.currencies[0].max_cap


func test_save_golden_and_json_roundtrip() -> bool:
	setup(false)
	var save: Dictionary = SimWorld._normalize_json(JSON.parse_string(FileAccess.get_file_as_string("res://contracts/save_v1.schema.json")).example)
	if not world.import_save_v1(save).ok or world.meta_grid_level != save.meta.upgrades["500002"]:
		return false
	return world.export_save_v1(save.updated_unix) == save


func test_mid_combat_save_resume() -> bool:
	setup(false)
	send("START_RUN", {"run_seed": 9223372036854775807}, 9007199254740993)
	send("START_WAVE")
	step(2)
	step(133)
	var saved = JSON.parse_string(JSON.stringify(world.export_save_v1(123)))
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(saved).ok or copy.get_snapshot() != world.get_snapshot():
		return false
	var next := {"type": "CMD_STEP_TICKS", "seq": world.last_seq + 1, "payload": {"ticks": data.rules.max_wave_ticks}}
	return world.dispatch(next) == copy.dispatch(next) and world.compute_state_hash() == copy.compute_state_hash()


func _corrupt(save: Dictionary, sign_again := true) -> bool:
	if sign_again:
		save.erase("checksum")
		save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))
	var before := world.export_save_v1(0)
	var result := world.import_save_v1(save)
	return not result.ok and result.code == "SAVE_CORRUPTED" and before == world.export_save_v1(0)


func test_corrupt_stays_atomic() -> bool:
	setup()
	var save := world.export_save_v1(123)
	save.meta.currencies["100001"] = 1
	if not _corrupt(save, false):
		return false
	for key in save.keys():
		var trial := save.duplicate(true)
		trial.erase(key)
		if not _corrupt(trial, key != "checksum"):
			return false
	for invalid in [-1, data.currencies.currencies[0].max_cap + 1, "1", 1.5, true]:
		var trial := save.duplicate(true)
		trial.meta.currencies["100001"] = invalid
		if not _corrupt(trial):
			return false
	save.meta.upgrades["500001"] = data.meta_upgrades.upgrades[0].max_level + 1
	if not _corrupt(save):
		return false
	save = world.export_save_v1(123)
	save.active_run.commands[0].payload.run_seed = "55"
	if not _corrupt(save):
		return false
	save = world.export_save_v1(123)
	save.meta.stats.erase("runs_failed")
	return _corrupt(save)


func test_start_order_sacrifice_heal_and_fragile() -> bool:
	layout({11: 200003})
	setup()
	add_relic(300005, 10)
	add_relic(300005, 12)
	add_relic(300002, 18)
	add_relic(300002, 20)
	var heal: int = relic(300005).start_wave_wall_heal
	var cost: int = module(200003).start_wave_wall_cost
	world.wall_hp = 1
	var events := send("START_WAVE")
	var healed := only(events, "WALL_HEALED")
	var after_cost := maxi(1, 1 - cost)
	if healed.size() != 2 or healed[0].payload.wall_hp != after_cost + heal or world.wall_hp != after_cost + 2 * heal:
		return false
	if not only(events, "WALL_DAMAGED").is_empty() or not only(events, "RELIC_CRACKED").is_empty() or world.grid[18].cracked:
		return false
	var leaks := step()
	return only(leaks, "RELIC_CRACKED").map(func(e): return e.payload.cell) == [18, 20] and world.grid[20].cracked


func test_cracked_only_once_and_vault_value() -> bool:
	easy_waves()
	layout({})
	data.waves.waves[0].spawns = [group(400001, 1, 2)]
	setup()
	add_relic(300002, 10)
	add_relic(300006, 11)
	send("TOGGLE_INSURE", {"cell": 10})
	if not rejected("TOGGLE_INSURE", {"cell": 11}, "RELIC_NOT_INSURABLE"):
		return false
	world.wall_hp = 2
	var events := fight()
	return only(events, "WALL_DAMAGED").size() == 2 and only(events, "RELIC_CRACKED").size() == 1 and (
		world.summary.earned_currency == (value_of(300002) / 2) * data.rules.failed_vault_multiplier_milli / data.rules.fixed_scale)


func test_pair_only_once_extraction_and_failure() -> bool:
	easy_waves()
	layout({27: 200001, 28: 200101, 20: 200201})
	for failed in [false, true]:
		setup()
		add_relic(300007, 19)
		add_relic(300001, 11)
		add_relic(300001, 18)
		send("TOGGLE_INSURE", {"cell": 19})
		var s: int = data.rules.fixed_scale
		var value: int = value_of(300007) * (s + relic(300007).pair_bonus_milli) / s
		var mult: int = data.rules.failed_vault_multiplier_milli
		if failed:
			send("REMOVE_ITEM", {"from_cell": 27})
			world.wall_hp = 1
			fight()
			if world.summary.earned_currency != value * mult / s:
				return false
		else:
			advance()
			advance()
			extract_and_defend()
			# Cells 11 and 18 lack active T0/T1 neighbors, so only 19 receives escort multiplier (G-P0-4).
			mult = data.rules.extract_multipliers_milli["2"]
			var expected := value * mult / s + 2 * value_of(300001)
			if world.summary.earned_currency != expected:
				return false
	return true


func test_campaign_endless_bells_and_loot() -> bool:
	for enemy in data.waves.enemies:
		enemy.wall_damage = 0
	layout({})
	setup()
	var n: int = data.rules.campaign_waves
	for i in n:
		var offer: Dictionary = only(fight(), "REWARD_OFFERED")[0].payload
		var wave: Dictionary = data.waves.waves[i]
		if offer.dropped_relic_templates.size() != wave.drop_relic_count:
			return false
		for id in offer.dropped_relic_templates:
			if id not in wave.drop_relic_pool:
				return false
		send("PICK_REWARD", {"offer_index": 0})
	var snapshot := world.get_snapshot()
	var last: int = data.rules.extract_multipliers_milli[str(n)]
	if world.wave != n + 1 or not snapshot.endless_active or snapshot.extract_multiplier_milli != last:
		return false
	add_relic(300004, 10)
	add_relic(300004, 11)
	var s: int = data.rules.fixed_scale
	for extra in [1, 2]:
		send("START_WAVE")
		var group_spec: Dictionary = data.waves.waves.back().spawns[0]
		step(group_spec.start_tick)
		var enemy: Dictionary = world.enemies[0]
		var spec: Dictionary = world._enemy_specs[group_spec.enemy_id]
		var hp: int = spec.max_hp * (s + extra * data.rules.endless_hp_step_milli) / s
		if enemy.max_hp != hp * (s + 2 * relic(300004).enemy_hp_bonus_milli) / s or enemy.defense != spec.defense + extra * data.rules.endless_def_step:
			return false
		step()
		if world.pending_relic_templates.size() != 1 or world.pending_relic_templates[0] not in data.rules.endless_drop_relic_pool:
			return false
		send("PICK_REWARD", {"offer_index": 0})
	extract_and_defend()
	return world.summary.multiplier_milli == mini(data.rules.endless_mult_cap_milli, last + 2 * data.rules.endless_mult_step_milli) and (
		world._multiplier(n + data.rules.endless_mult_cap_milli) == data.rules.endless_mult_cap_milli)


func test_blueprint_relic_lock_skips_and_errors() -> bool:
	setup()
	if not rejected("SAVE_BLUEPRINT", {"slot": -1}, "INVALID_BLUEPRINT_SLOT") or not rejected(
			"APPLY_BLUEPRINT", {"slot": data.rules.blueprint_slots}, "INVALID_BLUEPRINT_SLOT"):
		return false
	for slot in data.rules.blueprint_slots:
		if not rejected("APPLY_BLUEPRINT", {"slot": slot}, "BLUEPRINT_EMPTY"):
			return false
		var saved := send("SAVE_BLUEPRINT", {"slot": slot})
		if saved[0].payload.module_count != data.rules.starter_default_layout.size():
			return false
	add_relic(300007, 10)
	send("TOGGLE_INSURE", {"cell": 10})
	var before: Dictionary = world.grid[10].duplicate()
	send("MOVE_ITEM", {"from_cell": 19, "to_cell": 26})
	world.blueprints[0].append({"cell": 26, "template_id": 200206})
	world.blueprints[0].append({"cell": 0, "template_id": 200103})
	var events := send("APPLY_BLUEPRINT", {"slot": 0})
	return events.map(func(e): return e.type) == ["EVT_BLUEPRINT_APPLIED", "EVT_GRID_RECOMPUTED"] and (
		events[0].payload.skipped_count == 3 and events[0].payload.placed_count == data.rules.starter_default_layout.size() - 1 and
		world.grid[10] == before and world.grid[19].template_id == 200001 and world.grid[26] == null)
