extends "res://tests/sim_case.gd"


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
	send("EXTRACT")
	return world.summary.earned_currency == now.extract and now.extract == 832


func test_legacy_empty_receipts_retain_their_issued_rates() -> bool:
	for failure in [false, true]:
		setup()
		world._legacy_commands = 20
		advance()
		if failure:
			send("REMOVE_ITEM", {"from_cell": 19})
			fight()
		else:
			send("EXTRACT")
		var save := world.export_save_v3(123)
		save.active_run.erase("legacy_commands")
		save.active_run.state_hash = world.compute_state_hash(true)
		save.save_version = 2
		save.data_version = "2.0.0"
		save.erase("checksum")
		save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))
		setup(false)
		if not world.import_save_v1(save).ok or not world.summary.legacy_receipt:
			return false
		if world.summary.earned_currency != 0 or world.summary.multiplier_milli != (1000 if failure else 700):
			return false
		var receipt := world.summary.duplicate(true)
		if not world.import_save_v1(world.export_save_v3(124)).ok or world.summary != receipt:
			return false
	return true
