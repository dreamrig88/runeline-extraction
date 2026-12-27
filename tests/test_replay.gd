extends "res://tests/sim_case.gd"


func test_splitmix_signed_vectors() -> bool:
	var rng := SimRng.new()
	if rng.next_u64() != -2152535657050944081 or rng.next_u64() != 7960286522194355700:
		return false
	var saved := rng.get_state()
	if rng.next_u64() != 487617019471545679:
		return false
	rng.set_state(saved)
	return rng.next_u64() == 487617019471545679 and rng.next_range_int(-7, -7) == -7


func test_rng_ranges_and_weights() -> bool:
	var rng := SimRng.new(-1)
	if rng.weighted_pick_index([]) != -1 or rng.weighted_pick_index([0, 0]) != -1 or rng.get_state() != -1:
		return false
	var seen := {}
	for i in 5000:
		var roll := rng.next_milli()
		if roll < 0 or roll > 999 or rng.weighted_pick_index([0, 5, 0]) != 1:
			return false
		seen[rng.next_range_int(-2, 2)] = true
	return seen.size() == 5


func test_fnv_and_canonical_board() -> bool:
	setup(false)
	if SimWorld._fnv1a64("hello") != "fnv1a64:a430d84680aabd0b":
		return false
	var cells := PackedStringArray()
	for i in GridDag.SIZE:
		cells.append("0:EMPTY:0:0:0:0:0:0:0:0")
	var header := "v3|%s|%s|0|HUB|0|0|0|%d|0|0|0|1|0|0|0|" % [SimWorld.VERSION, data.rules.data_version, data.rules.wall_max_hp]
	var shelf_parts := PackedStringArray()
	for s in world.armory.shelf:
		shelf_parts.append("%d.%d.%d" % [s.slot_index, s.catalog_id, int(s.sold)])
	var tail := "|B:|E:|O:|R:|M5:0:0:0:0:0:0:0:0:-1:-1:|M7:0:1:1:0:0:0:0:0:0:0:H::O::F::W:|M9:%d:1:1:0:S:%s:T::C:" % [world.armory.rng.state, ",".join(shelf_parts)]
	if world.compute_state_hash() != SimWorld._fnv1a64(header + "G:" + ",".join(cells) + tail):
		return false
	send("START_RUN", {"run_seed": 42})
	send("REMOVE_ITEM", {"from_cell": 19})
	var hash_before := world.compute_state_hash()
	world.bench.reverse()
	return hash_before == world.compute_state_hash()


func test_replay_every_command_and_event_schema() -> bool:
	setup(false)
	var other := SimWorld.new()
	other.init_from_data(data)
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://contracts/events.schema.json")).events
	world.currency_essence = data.meta_upgrades.upgrades[0].levels[0].cost + 500
	other.currency_essence = world.currency_essence
	var cmds := [
		["START_RUN", {"run_seed": 2026121301}],
		["SAVE_BLUEPRINT", {"slot": 1}], ["APPLY_BLUEPRINT", {"slot": 1}],
		["PREVIEW_PLACEMENT", {"source_kind": "BENCH", "instance_id": 9, "from_cell": -1, "to_cell": 18}],
		["PLACE_ITEM", {"instance_id": 9, "target_cell": 26}],
		["MOVE_ITEM", {"from_cell": 26, "to_cell": 18}],
		["MOVE_ITEM", {"from_cell": 18, "to_cell": 26}],
		["REMOVE_ITEM", {"from_cell": 26}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": 123}], ["STEP_TICKS", {"ticks": data.rules.max_wave_ticks}],
		["PICK_REWARD", {"offer_index": 1}], ["PLACE_ITEM", {"instance_id": 11, "target_cell": 26}],
		["TOGGLE_INSURE", {"cell": 26}], ["START_WAVE", {}], ["STEP_TICKS", {"ticks": 20}],
		["TRIGGER_OVERLOAD", {"cell": 19}], ["DRAFT_OPEN", {}], ["DRAFT_PICK", {"slot": 0}],
		["DRAFT_OPEN", {}], ["DRAFT_SKIP", {}], ["PLAY_CARD", {"card_uid": -1}],
		["STEP_TICKS", {"ticks": data.rules.max_wave_ticks}],
		["PICK_REWARD", {"offer_index": 0}], ["EXTRACT", {}], ["TRIGGER_OVERLOAD", {"cell": 19}],
		["STEP_TICKS", {"ticks": 400}], ["CONFIRM_SUMMARY", {}],
		["LOADOUT_REROLL", {}], ["LOADOUT_BUY", {"slot_index": 0, "auto_equip": true}],
		["LOADOUT_INSURE", {"stash_uid": 1, "insured": true}], ["LOADOUT_UNEQUIP", {"stash_uid": 1}],
		["LOADOUT_EQUIP", {"stash_uid": 1}], ["LOADOUT_SELL", {"stash_uid": 1}],
		["BUY_META_UPGRADE", {"upgrade_id": 500001}], ["START_RUN", {"run_seed": 333}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": data.rules.max_wave_ticks}], ["PICK_REWARD", {"offer_index": 2}],
		["PLACE_ITEM", {"instance_id": 11, "target_cell": 26}], ["PLACE_ITEM", {"instance_id": 9, "target_cell": 18}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": data.rules.max_wave_ticks}],
	]
	var kinds := {}
	for pair in cmds:
		var payload: Dictionary = pair[1].duplicate()
		if pair[0] == "PLAY_CARD" and payload.card_uid == -1:
			var card: Dictionary = world.cards.hand[0]
			var spec: Dictionary = world.cards._specs[card.card_id]
			payload = {"card_uid": card.card_uid, "target_type": spec.target_type}
			match spec.target_type:
				"TURRET": payload.target_cell = world._turrets[0].cell
				"CELL": payload.target_cell = 19
				"GRID_ANY": payload.target_cell = 26
				"ENEMY":
					payload.target_enemy_uid = world.enemies[0].enemy_uid
					payload.target_lane_milli = world.enemies[0].lane_pos_milli
		var cmd := {"type": "CMD_" + pair[0], "seq": 0 if pair[0] == "PREVIEW_PLACEMENT" else world.last_seq + 1, "payload": payload}
		kinds[cmd.type] = true
		var first := world.dispatch(cmd)
		var second := other.dispatch(cmd.duplicate(true))
		if first != second or world.compute_state_hash() != other.compute_state_hash():
			return false
		for event in first:
			if event.type == "EVT_COMMAND_REJECTED" or event.tick < 0 or not schema.has(event.type):
				return false
			if not event.payload.has_all(schema[event.type].required_fields):
				return false
	return kinds.size() == SimWorld.PHASES.size() and world.meta_level == 1


func test_seq_rejections_and_reuse_after_failure() -> bool:
	setup(false)
	for kind in SimWorld.PHASES:
		if kind != "CMD_PREVIEW_PLACEMENT" and not rejected(kind.trim_prefix("CMD_"), {}, "INVALID_PAYLOAD", 0):
			return false
	if not rejected("START_RUN", {"run_seed": 1}, "INVALID_PAYLOAD", -1) or not rejected("START_WAVE", {}, "INVALID_PHASE", 1):
		return false
	send("START_RUN", {"run_seed": 1}, 5)
	return world.last_seq == 5 and rejected("START_WAVE", {}, "DUPLICATE_SEQ", 5) and rejected("START_WAVE", {}, "DUPLICATE_SEQ", 1) and (
		rejected("PREVIEW_PLACEMENT", {}, "INVALID_PAYLOAD", -1) and rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE", 6))


func test_invalid_commands_are_atomic() -> bool:
	setup(false)
	for cmd in [{}, {"type": "CMD_START_RUN", "seq": "1", "payload": {"run_seed": 1}},
			{"type": [], "seq": 1, "payload": {}}, {"type": "CMD_START_RUN", "seq": 1, "payload": null}]:
		if world.dispatch(cmd)[0].payload.code != "INVALID_PAYLOAD":
			return false
	if not rejected("BUY_META_UPGRADE", {"upgrade_id": 500001}, "INSUFFICIENT_CURRENCY"):
		return false
	for seed_value in [0, "7", 1.5, false, null]:
		if not rejected("START_RUN", {"run_seed": seed_value}, "INVALID_PAYLOAD"):
			return false
	setup()
	for pair in [["MOVE_ITEM", {"from_cell": 19, "to_cell": 48}, "INVALID_CELL"],
			["REMOVE_ITEM", {"from_cell": -1}, "INVALID_CELL"], ["TOGGLE_INSURE", {"cell": 0}, "CELL_LOCKED"],
			["MOVE_ITEM", {"from_cell": 26, "to_cell": 19}, "CELL_EMPTY"],
			["PLACE_ITEM", {"instance_id": 1, "target_cell": 26}, "ITEM_NOT_FOUND"],
			["TOGGLE_INSURE", {"cell": 11}, "NOT_A_RELIC"],
			["PREVIEW_PLACEMENT", {"source_kind": "GRID", "instance_id": 1, "from_cell": 26, "to_cell": 19}, "CELL_EMPTY"]]:
		if not rejected(pair[0], pair[1], pair[2]):
			return false
	send("START_WAVE")
	return rejected("STEP_TICKS", {"ticks": data.rules.max_wave_ticks + 1}, "INVALID_PAYLOAD") and rejected("STEP_TICKS", {"ticks": 0}, "INVALID_PAYLOAD")


func test_snapshot_and_events_no_alias() -> bool:
	setup(false)
	var events := send("START_RUN", {"run_seed": 33})
	var before := world.compute_state_hash()
	events[1].payload.active_cells.clear()
	var snapshot := world.get_snapshot()
	snapshot.bench.clear()
	snapshot.grid[0].insured = true
	snapshot.links.clear()
	snapshot.unlocked_cells.clear()
	snapshot.stats.clear()
	snapshot.blueprints[0].append({})
	if world.stats.is_empty() or not world.blueprints[0].is_empty():
		return false
	return world.compute_state_hash() == before and world.metrics.links.size() == 10 and world.get_snapshot().unlocked_cells == data.rules.unlocked_cells


func _sign_save(save: Dictionary) -> void:
	save.erase("checksum")
	save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))


func test_v1_checksum_migration_discards_active() -> bool:
	setup()
	var old := world.export_save_v1(7)
	old.save_version = 1
	old.data_version = "1.0.0"
	old.meta.upgrades.erase("500002")
	old.meta.upgrades["500001"] = 1
	old.meta.currencies["100001"] = data.meta_upgrades.upgrades[0].levels[0].cost
	old.meta.erase("blueprints")
	old.erase("armory")
	old.active_run = {"commands": [], "state_hash": "v1"}
	var before := world.get_snapshot()
	if world.import_save_v1(old).ok or world.get_snapshot() != before:
		return false
	_sign_save(old)
	if not world.import_save_v1(JSON.parse_string(JSON.stringify(old))).ok:
		return false
	var migrated := world.export_save_v1(7)
	return world.phase == "HUB" and world.last_seq == 0 and world.meta_grid_level == 0 and world.meta_level == 1 and (
		migrated.meta.currencies == old.meta.currencies and migrated.meta.stats == old.meta.stats and
		migrated.save_version == 3 and migrated.active_run == null and migrated.meta.blueprints == [[], [], []])


func test_v2_replay_blueprint_overwrite_and_hub_seq() -> bool:
	easy_waves()
	setup(false)
	world.currency_essence = data.meta_upgrades.upgrades[1].levels[0].cost
	send("BUY_META_UPGRADE", {"upgrade_id": 500002})
	send("START_RUN", {"run_seed": 11})
	send("MOVE_ITEM", {"from_cell": 19, "to_cell": 9})
	send("SAVE_BLUEPRINT", {"slot": 0})
	advance()
	advance()
	extract_and_defend()
	send("CONFIRM_SUMMARY")
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(world.export_save_v2(3)).ok or copy.get_snapshot() != world.get_snapshot():
		return false
	send("START_RUN", {"run_seed": 19})
	send("APPLY_BLUEPRINT", {"slot": 0})
	send("REMOVE_ITEM", {"from_cell": 9})
	send("SAVE_BLUEPRINT", {"slot": 0})
	# Restore power after overwriting the slot, without changing the saved blueprint.
	place(1, 19)
	for phase in ["PREP", "REWARD_PICK", "RUN_SUMMARY"]:
		if phase == "REWARD_PICK":
			fight()
		elif phase == "RUN_SUMMARY":
			send("PICK_REWARD", {"offer_index": 0})
			advance()
			extract_and_defend()
		var saved = JSON.parse_string(JSON.stringify(world.export_save_v1(3)))
		if world.phase != phase or not copy.import_save_v1(saved).ok or copy.get_snapshot() != world.get_snapshot():
			return false
	return true


func test_v2_corruption_atomic() -> bool:
	setup()
	send("SAVE_BLUEPRINT", {"slot": 0})
	var before := world.get_snapshot()
	for i in 7:
		var save := world.export_save_v2(1)
		match i:
			0: save.meta.upgrades["500002"] = data.meta_upgrades.upgrades[1].max_level + 1
			1: save.meta.blueprints.pop_back()
			2: save.meta.blueprints[0][0].template_id = 300001
			3: save.meta.blueprints[0].append(save.meta.blueprints[0][0])
			4: save.active_run.initial_blueprints[0].append({"cell": GridDag.SIZE, "template_id": 200001})
			5: save.meta.blueprints[0].clear()
			6: save.active_run.state_hash = "invalid"
		_sign_save(save)
		if world.import_save_v1(save).ok or world.get_snapshot() != before:
			return false
	return true


func test_hash_v2_live_fields() -> bool:
	layout({10: 200002, 11: 200106, 12: 200206})
	setup(false)
	world.meta_grid_level = 1
	send("START_RUN", {"run_seed": 3})
	add_relic(300002, 18)
	send("START_WAVE")
	step(data.waves.waves[0].spawns[0].start_tick)
	var before := world.compute_state_hash()
	for pair in [[world.grid[18], "cracked"], [world.grid[12], "wave_kill_stacks"],
			[world.enemies[0], "slow_milli"], [world.enemies[0], "slow_ticks"]]:
		var old = pair[0][pair[1]]
		pair[0][pair[1]] = true if old is bool else old + 1
		if world.compute_state_hash() == before:
			return false
		pair[0][pair[1]] = old
	world.meta_grid_level = 0
	return world.compute_state_hash() != before


func test_live_replay_hash_field_order() -> bool:
	layout({10: 200001, 11: 200106, 12: 200206})
	setup(false)
	world.meta_grid_level = 1
	send("START_RUN", {"run_seed": 3})
	add_relic(300002, 18)
	send("START_WAVE")
	step(data.waves.waves[0].spawns[0].start_tick)
	var cells := PackedStringArray()
	for cell in GridDag.SIZE:
		cells.append("0:EMPTY:0:0:0:0:0:0:0:0")
	cells[10] = "1:MODULE:200001:1:0:0:0:0:0:0"
	cells[11] = "2:MODULE:200106:1:0:0:0:0:0:0"
	cells[12] = "3:MODULE:200206:1:0:0:%d:%d:0:0" % [module(200206).base_interval_ticks, world.grid[12].prd_miss_count]
	cells[18] = "4:RELIC:300002:0:0:0:0:0:0:0:0:0:0"
	var enemy: Dictionary = world.enemies[0]
	var header := "v3|%s|%s|0|COMBAT|1|0|%d|%d|0|0|4|5|%d|%d|1|" % [
		SimWorld.VERSION, data.rules.data_version, world.wave_tick, data.rules.wall_max_hp, world.combat_rng.state, world.loot_rng.state]
	var tail := "|B:|E:1:%d:%d:%d:%d:%d|O:|R:" % [
		enemy.enemy_id, enemy.hp, enemy.lane_pos_milli, module(200106).aura_slow_milli, module(200106).aura_slow_ticks - 1]
	tail += "|M5:0:0:0:0:0:3:0:0:-1:-1:|M7:%d:1:1:0:0:0:0:0:0:0:H::O::F::W:" % SimRng.splitmix64(3 ^ 0x434152445F333033)
	var m9_shelf := PackedStringArray()
	for s in world.armory.shelf:
		m9_shelf.append("%d.%d.%d" % [s.slot_index, s.catalog_id, int(s.sold)])
	tail += "|M9:%d:1:1:0:S:%s:T::C:" % [world.armory.rng.state, ",".join(m9_shelf)]
	return world.compute_state_hash() == SimWorld._fnv1a64(header + "G:" + ",".join(cells) + tail)


func test_endless_save_resume_replay() -> bool:
	easy_waves()
	setup()
	for i in data.rules.campaign_waves + 1:
		advance()
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(JSON.parse_string(JSON.stringify(world.export_save_v1(0)))).ok:
		return false
	if copy.get_snapshot() != world.get_snapshot() or not copy.get_snapshot().endless_active:
		return false
	if not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
		return false
	advance()
	extract_and_defend()
	send("CONFIRM_SUMMARY")
	return copy.import_save_v1(world.export_save_v1(0)).ok and copy.stats.highest_wave_cleared == data.rules.campaign_waves + 2
