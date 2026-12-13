extends "res://tests/sim_case.gd"


func test_offer_does_not_grant_until_picked() -> bool:
	easy_waves()
	setup()
	var offer: Dictionary = only(fight(), "REWARD_OFFERED")[0].payload
	if world.completed_waves != 1 or world.bench.size() != 1 or offer.module_offers.size() != 3 or offer.dropped_relic_templates != [300001, 300001]:
		return false
	if not rejected("PICK_REWARD", {"offer_index": 3}, "INVALID_OFFER_INDEX"):
		return false
	send("PICK_REWARD", {"offer_index": 2})
	return world.bench.map(func(i): return i.template_id) == [200103, offer.module_offers[2], 300001, 300001] and (
		world.bench.map(func(i): return i.instance_id) == [9, 10, 11, 12] and world.pending_offers.is_empty()
		and world.pending_relic_templates.is_empty() and world.wave == 2 and world.completed_waves == 1
		and rejected("PICK_REWARD", {"offer_index": 2}, "INVALID_PHASE"))


func test_extraction_multipliers_and_confirmation() -> bool:
	easy_waves()
	for w in [1, 2, 3]:
		setup()
		advance()
		place(11, 26)
		if w >= 2:
			advance()
		var events := fight() if w == 3 else send("EXTRACT")
		var result: Dictionary = only(events, "RUN_ENDED")[0].payload
		if world.phase != "RUN_SUMMARY" or result.completed_waves != w or result.multiplier_milli != [0, 1000, 1600, 2600][w]:
			return false
		if result.earned_currency != [0, 100, 160, 260][w] or result.state_hash != world.compute_state_hash() or world.currency_essence != 0:
			return false
		if w == 3 and (result.outcome != "EXTRACTED_FULL" or not only(events, "REWARD_OFFERED").is_empty()):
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
	send("EXTRACT")
	return world.summary.earned_currency == 0 and world.summary.relics_lost == [11, 12]


func test_insurance_unload_and_swap() -> bool:
	easy_waves()
	setup()
	advance()
	place(11, 26)
	place(9, 18)
	send("TOGGLE_INSURE", {"cell": 26})
	advance()
	send("MOVE_ITEM", {"from_cell": 26, "to_cell": 28})
	if not world.grid[28].insured or world.grid[28].refine_stacks != 1:
		return false
	send("REMOVE_ITEM", {"from_cell": 28})
	if world.bench.back().insured or world.bench.back().refine_stacks != 1:
		return false
	place(11, 28)
	send("TOGGLE_INSURE", {"cell": 28})
	place(12, 28)
	return world.grid[28].instance_id == 12 and not world.bench.back().insured and world.bench.back().refine_stacks == 1


func test_failure_two_insured_only() -> bool:
	easy_waves()
	data.waves.waves[2].spawns = [group(400002)]
	data.waves.enemies[1].wall_damage = 100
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
	if world.summary.relics_secured != [11, 12] or world.summary.relics_lost != [14, 15] or world.summary.earned_currency != 260:
		return false
	send("CONFIRM_SUMMARY")
	return world.stats.runs_failed == 1 and world.currency_essence == 260


func test_upgrade_inheritance_and_cap() -> bool:
	setup(false)
	world.currency_essence = 10550
	for i in 10:
		var event: Dictionary = send("BUY_META_UPGRADE", {"upgrade_id": 500001})[0]
		if event.type != "EVT_META_UPGRADED" or event.payload.new_level != i + 1:
			return false
	if world.currency_essence != 0 or not rejected("BUY_META_UPGRADE", {"upgrade_id": 500001}, "MAX_UPGRADE_REACHED"):
		return false
	send("START_RUN", {"run_seed": 2})
	return world.bench.map(func(i): return i.template_id) == [200103, 200101, 200103, 200001] and world._turrets[1].d2 == 68


func test_currency_cap() -> bool:
	easy_waves()
	setup()
	world.currency_essence = 999999990
	advance()
	place(11, 26)
	send("EXTRACT")
	send("CONFIRM_SUMMARY")
	return world.currency_essence == 999999999


func test_save_golden_and_json_roundtrip() -> bool:
	setup(false)
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://contracts/save_v1.schema.json")).example
	save.checksum = "fnv1a64:78097830c64679be"
	if not world.import_save_v1(save).ok or world.currency_essence != 240 or world.meta_level != 2:
		return false
	return world.export_save_v1(1797147600).checksum == save.checksum and world.stats.runs_started == 3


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
	var next := {"type": "CMD_STEP_TICKS", "seq": world.last_seq + 1, "payload": {"ticks": 900}}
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
	for invalid in [-1, 1000000000, "1", 1.5, true]:
		var trial := save.duplicate(true)
		trial.meta.currencies["100001"] = invalid
		if not _corrupt(trial):
			return false
	save.meta.upgrades["500001"] = 11
	if not _corrupt(save):
		return false
	save = world.export_save_v1(123)
	save.active_run.commands[0].payload.run_seed = "55"
	if not _corrupt(save):
		return false
	save = world.export_save_v1(123)
	save.meta.stats.erase("runs_failed")
	return _corrupt(save)
