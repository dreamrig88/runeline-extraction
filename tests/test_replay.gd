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
	if SimWorld._fnv1a64("hello") != "fnv1a64:a430d84680aabd0b" or world.compute_state_hash() != "fnv1a64:36bd46aa1b3a1ed4":
		return false
	send("START_RUN", {"run_seed": 42})
	if world.compute_state_hash() != "fnv1a64:aed21e85bd01dfa7":
		return false
	send("REMOVE_ITEM", {"from_cell": 19})
	var hash_before := world.compute_state_hash()
	world.bench.reverse()
	return hash_before == world.compute_state_hash()


func test_replay_every_command_and_event_schema() -> bool:
	setup(false)
	var other := SimWorld.new()
	other.init_from_data(data)
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://contracts/events.schema.json")).events
	var cmds := [
		["START_RUN", {"run_seed": 2026121301}],
		["PREVIEW_PLACEMENT", {"source_kind": "BENCH", "instance_id": 9, "from_cell": -1, "to_cell": 18}],
		["PLACE_ITEM", {"instance_id": 9, "target_cell": 26}],
		["MOVE_ITEM", {"from_cell": 26, "to_cell": 18}],
		["MOVE_ITEM", {"from_cell": 18, "to_cell": 26}],
		["REMOVE_ITEM", {"from_cell": 26}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": 123}], ["STEP_TICKS", {"ticks": 900}],
		["PICK_REWARD", {"offer_index": 1}], ["PLACE_ITEM", {"instance_id": 11, "target_cell": 26}],
		["TOGGLE_INSURE", {"cell": 26}], ["EXTRACT", {}], ["CONFIRM_SUMMARY", {}],
		["BUY_META_UPGRADE", {"upgrade_id": 500001}], ["START_RUN", {"run_seed": 333}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": 900}], ["PICK_REWARD", {"offer_index": 2}],
		["PLACE_ITEM", {"instance_id": 11, "target_cell": 26}], ["PLACE_ITEM", {"instance_id": 9, "target_cell": 18}],
		["START_WAVE", {}], ["STEP_TICKS", {"ticks": 900}],
	]
	var kinds := {}
	for pair in cmds:
		var cmd := {"type": "CMD_" + pair[0], "seq": 0 if pair[0] == "PREVIEW_PLACEMENT" else world.last_seq + 1, "payload": pair[1]}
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
	return kinds.size() == 12 and world.meta_level == 1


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
	return rejected("STEP_TICKS", {"ticks": 901}, "INVALID_PAYLOAD") and rejected("STEP_TICKS", {"ticks": 0}, "INVALID_PAYLOAD")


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
	return world.compute_state_hash() == before and world.metrics.links.size() == 10 and world.get_snapshot().unlocked_cells.size() == 9
