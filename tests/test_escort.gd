extends "res://tests/sim_case.gd"


# Shared prefix captured from 0c3be36 and c9dab67 with seed 42.
func _legacy_w1_pick() -> Dictionary:
	var commands := [
		{"type": "CMD_START_RUN", "seq": "1", "payload": {"run_seed": "42"}},
		{"type": "CMD_START_WAVE", "seq": "2", "payload": {}},
		{"type": "CMD_STEP_TICKS", "seq": "3", "payload": {"ticks": 1200}},
		{"type": "CMD_PICK_REWARD", "seq": "4", "payload": {"offer_index": 0}},
	]
	return {"updated_unix": 123,
		"meta": {"blueprints": [[], [], []], "currencies": {"100001": 0}, "upgrades": {"500001": 0, "500002": 0},
			"stats": {"highest_wave_cleared": 0, "misplace_count": 0, "relics_extracted_total": 0,
				"runs_extracted": 0, "runs_failed": 0, "runs_started": 1}},
		"active_run": {"commands": commands, "initial_blueprints": [[], [], []]}}


# V3 checksums and hashes re-baselined for M12 W1/W2 balance, PRD, and cooldown_milli.
func _m4_save(receipt: bool) -> Dictionary:
	var save := _legacy_w1_pick()
	save.save_version = 3
	save.data_version = "2.1.0"
	save.active_run.legacy_commands = 0
	save.active_run.commands.append_array([
		{"type": "CMD_PLACE_ITEM", "seq": "5", "payload": {"instance_id": 11, "target_cell": 26}},
		{"type": "CMD_TOGGLE_INSURE", "seq": "6", "payload": {"cell": 26}},
	])
	if receipt:
		save.active_run.commands.append({"type": "CMD_EXTRACT", "seq": "7", "payload": {}})
	save.active_run.state_hash = "fnv1a64:a48ac0d1ce357dd1" if receipt else "fnv1a64:d696abd0deb4b62f"
	save.checksum = "fnv1a64:2f41ed4b644c8fb8" if receipt else "fnv1a64:1f724a247cb19ea1"
	return save


func test_m4_v3_prep_and_issued_receipt_migrate_losslessly() -> bool:
	for receipt in [false, true]:
		setup(false)
		var old := _m4_save(receipt)
		if not world.import_save_v1(old).ok or world.compute_state_hash(false, true) != old.active_run.state_hash:
			return false
		if world.grid[26].template_id != 300007 or not world.grid[26].insured or world.grid[26].escort_waves != 0:
			return false
		var migrated := world.export_save_v3(123)
		if migrated.data_version != SimWorld.VERSION or migrated.meta != old.meta or migrated.active_run.commands != old.active_run.commands:
			return false
		var before := world.get_snapshot()
		setup(false)
		if not world.import_save_v1(migrated).ok or world.get_snapshot() != before:
			return false
		if receipt:
			if world.phase != "RUN_SUMMARY" or world.summary.earned_currency != 130 or world.summary.legacy_receipt:
				return false
			send("CONFIRM_SUMMARY")
			if world.currency_essence != 130 or not rejected("CONFIRM_SUMMARY", {}, "INVALID_PHASE"):
				return false
		else:
			if world.phase != "PREP" or not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
				return false
			advance()
			send("EXTRACT")
			if not world.extraction_active or world.grid[26].escort_waves != 1:
				return false
		var bad := _m4_save(receipt)
		bad.active_run.state_hash = "fnv1a64:0000000000000000"
		bad.erase("checksum")
		bad.checksum = SimWorld._fnv1a64(JSON.stringify(bad, "", true))
		before = world.get_snapshot()
		if world.import_save_v1(bad).ok or world.get_snapshot() != before:
			return false
	return true


func test_v2_real_reward_journal_and_v3_resume() -> bool:
	setup(false)
	# 0c3be36: an actual save with a blueprint, an insured seal and a benched disc.
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save_v2_reward.json"))
	if not world.import_save_v1(raw).ok or world.phase != "REWARD_PICK":
		return false
	if world.pending_offers != [200107, 200202, 200101] or world.bench[1].template_id != 200101:
		return false
	var seal: Dictionary = world.grid[26]
	if not seal.insured or seal.acquired_wave != 1 or seal.escort_waves != 1 or seal.peak_refine != 0:
		return false
	if world.bench.back().escort_waves != 0 or world.meta_level != 2 or world.meta_grid_level != 1:
		return false
	var save := world.export_save_v1(42)
	if save.save_version != 3 or save.meta != SimWorld._normalize_json(raw.meta):
		return false
	var resumed := SimWorld.new()
	resumed.init_from_data(data)
	if not resumed.import_save_v1(save).ok or resumed.get_snapshot() != world.get_snapshot():
		return false
	send("PICK_REWARD", {"offer_index": 1})
	if world.bench.back().acquired_wave != 2 or world.bench.back().escort_waves != 0:
		return false
	fight()
	if not resumed.import_save_v1(world.export_save_v1(43)).ok or resumed.get_snapshot() != world.get_snapshot():
		return false
	var bad: Dictionary = SimWorld._normalize_json(raw)
	bad.active_run.state_hash = "fnv1a64:0000000000000000"
	bad.erase("checksum")
	bad.checksum = SimWorld._fnv1a64(JSON.stringify(bad, "", true))
	var before := world.get_snapshot()
	return not world.import_save_v1(bad).ok and world.get_snapshot() == before


func test_mixed_cargo_escort_forecast_and_hash() -> bool:
	easy_waves()
	data.waves.waves[0].drop_relic_pool = [300001]
	setup()
	advance()
	place(11, 26)
	place(9, 18)
	send("TOGGLE_INSURE", {"cell": 26})
	var first := world.build_forecast()
	if first.extract != 100 or first.vault != 60 or first.next != 272:
		return false
	advance()
	var jade: Dictionary = world.grid[26]
	if jade.escort_waves != 1 or jade.peak_refine != 1 or world.bench.filter(func(i): return i.instance_id == 12)[0].escort_waves != 0:
		return false
	place(12, 12)
	var estimate := world.build_forecast()
	if estimate.extract != 372 or estimate.vault != 160 or estimate.next != 1024:
		return false
	var before := world.compute_state_hash()
	jade.escort_waves += 1
	if before == world.compute_state_hash():
		return false
	jade.escort_waves -= 1
	send("REMOVE_ITEM", {"from_cell": 26})
	advance()
	if jade.escort_waves != 1 or jade.peak_refine != 1 or jade.insured:
		return false
	place(11, 26)
	var now := world.build_forecast()
	if now.extract != 832 or not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
		return false
	advance()
	extract_and_defend()
	return world.summary.earned_currency == now.next and jade.escort_waves == 2


func test_legacy_empty_receipts_retain_their_issued_rates() -> bool:
	# Actual V2 receipts, including the old 0.7x W1 rate.
	for failure in [false, true]:
		var save := _legacy_w1_pick()
		save.save_version = 2
		save.data_version = "2.0.0"
		if failure:
			save.active_run.commands.append_array([
				{"type": "CMD_REMOVE_ITEM", "seq": "5", "payload": {"from_cell": 19}},
				{"type": "CMD_START_WAVE", "seq": "6", "payload": {}},
				{"type": "CMD_STEP_TICKS", "seq": "7", "payload": {"ticks": 1200}},
			])
			save.active_run.state_hash = "fnv1a64:f05989bc7071e566"
			save.checksum = "fnv1a64:e8caeb507788822e"
		else:
			save.active_run.commands.append({"type": "CMD_EXTRACT", "seq": "5", "payload": {}})
			save.active_run.state_hash = "fnv1a64:1de664777c1e0c50"
			save.checksum = "fnv1a64:ab2ab12f7e5bc7ce"
		setup(false)
		if not world.import_save_v1(save).ok or not world.summary.legacy_receipt:
			return false
		if world.summary.earned_currency != 0 or world.summary.multiplier_milli != (1000 if failure else 700):
			return false
		var receipt := world.summary.duplicate(true)
		if not world.import_save_v1(world.export_save_v3(124)).ok or world.summary != receipt:
			return false
	return true
