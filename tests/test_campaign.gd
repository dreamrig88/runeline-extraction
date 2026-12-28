extends "res://tests/sim_case.gd"


func _sign_save(save: Dictionary) -> void:
	save.erase("checksum")
	save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))


func test_initial_campaign_state_and_locks() -> bool:
	setup(false)
	var snap := world.get_snapshot()
	var c: Dictionary = snap.campaign
	if c.active_stage_id != 0 or c.active_stage_wave_count != 0 or c.selected_stage != 1:
		return false
	if not c.cleared_stages.is_empty() or not c.stage_stars.is_empty() or c.total_stars != 0:
		return false
	if c.unlocked_module_count != 6 or c.total_module_count != 16 or c.endless_unlocked or c.endless_best_wave != 0:
		return false
	if not world.campaign.is_pristine() or world.campaign.hash_tail() != "":
		return false
	if not rejected("START_RUN", {"run_seed": 42, "stage_id": 2}, "STAGE_LOCKED"):
		return false
	if not rejected("START_RUN", {"run_seed": 42, "stage_id": 99}, "ENDLESS_LOCKED"):
		return false
	for bad_id in [-1, 11, 50, "1"]:
		if not rejected("START_RUN", {"run_seed": 42, "stage_id": bad_id}, "INVALID_STAGE"):
			return false
	var ev := send("START_RUN", {"run_seed": 42, "stage_id": 0})
	return ev[0].type == "EVT_PHASE_CHANGED" and world.campaign.active_stage_id == 0 and world.campaign.hash_tail() == ""


func test_enemy_scaling_and_offer_filtering() -> bool:
	setup(false)
	var spec := {"id": 400001, "max_hp": 1000, "defense": 20, "speed_milli_per_tick": 100}
	var base := world.campaign.scale_enemy(spec, 1, 10, data.rules, 0)
	if base.hp != 1000 or base.defense != 20 or base.speed != 100:
		return false
	var w_classic := world.campaign.filter_offer_weights(world._offer_ids, world._weights)
	if w_classic != world._weights:
		return false
	world.campaign.start_run(1)
	var s1 := world.campaign.scale_enemy(spec, 1, 10, data.rules, 0)
	if s1.hp != 780 or s1.defense != 20 or s1.speed != 95:
		return false
	var s1_base := world.campaign.scale_enemy(spec, 1, 10, data.rules, 500)
	if s1_base.hp != 390:
		return false
	var w_s1 := world.campaign.filter_offer_weights(world._offer_ids, world._weights)
	for i in world._offer_ids.size():
		var mid: int = world._offer_ids[i]
		if mid in world.campaign.unlocked_modules:
			if w_s1[i] != world._weights[i]:
				return false
		elif w_s1[i] != 0:
			return false
	# Unlock S01 reward (200104) and verify x2 boost weight applies.
	world.campaign._unlock_module(200104)
	var w_after := world.campaign.filter_offer_weights(world._offer_ids, world._weights)
	var idx_200104 := world._offer_ids.find(200104)
	if idx_200104 < 0 or w_after[idx_200104] != world._weights[idx_200104] * 2:
		return false
	# Endless scaling applies wave > campaign_waves steps once without doubling.
	world.campaign.start_run(99)
	var s_end := world.campaign.scale_enemy(spec, 11, 10, data.rules, 0)
	if s_end.hp != 1220 or s_end.defense != 28 or s_end.speed != 100:
		return false
	var s_end_base := world.campaign.scale_enemy(spec, 11, 10, data.rules, 1220)
	return s_end_base.hp == 1220 and s_end_base.defense == 28


func test_stage1_clear_stars_essence_and_repeat_clear() -> bool:
	easy_waves()
	setup(false)
	var before_essence := world.currency_essence
	var ev := send("START_RUN", {"run_seed": 77, "stage_id": 1})
	if ev[0].type != "EVT_PHASE_CHANGED" or world.get_snapshot().campaign.active_stage_wave_count != 3:
		return false
	# Wave 1 & 2 go to REWARD_PICK and never offer locked modules.
	for w in [1, 2]:
		fight()
		if world.phase != "REWARD_PICK":
			return false
		for offered in world.pending_offers:
			if offered not in world.campaign.unlocked_modules:
				return false
		send("PICK_REWARD", {"offer_index": 0})
	# Place a relic to guarantee 3rd star even if wall took hits.
	place(world.bench.filter(func(i): return i.kind == "RELIC")[0].instance_id, 26)
	# Lower wall to 80 (>= 70%) so 1+2+3 stars all trigger.
	world.wall_hp = 80
	var end_events := fight()
	if world.phase != "RUN_SUMMARY":
		return false
	var cr: Dictionary = world.summary.get("campaign_result", {})
	if not cr.get("stage_cleared", false) or not cr.get("first_clear", false):
		return false
	if cr.stars_earned != 3 or cr.best_stars != 3 or cr.unlocked_module_id != 200104 or cr.first_clear_essence != 300:
		return false
	if cr.endless_just_unlocked or world.campaign.selected_stage != 2:
		return false
	if 1 not in world.campaign.cleared_stages or 200104 not in world.campaign.unlocked_modules:
		return false
	var ended := only(end_events, "RUN_ENDED")
	if ended.size() != 1 or ended[0].payload.get("campaign_result", {}) != cr:
		return false
	# Confirm deposits relic payout + first_clear_essence.
	var expected_earned: int = world.summary.earned_currency
	send("CONFIRM_SUMMARY")
	if world.currency_essence != before_essence + expected_earned or world.phase != "HUB":
		return false
	if world.campaign.active_stage_id != 0 or world.campaign.is_pristine():
		return false
	# Repeat clear S01 gives 0 first_clear_essence and keeps best_stars == 3.
	send("START_RUN", {"run_seed": 88, "stage_id": 1})
	advance()
	advance()
	world.wall_hp = 40
	fight()
	var cr2: Dictionary = world.summary.campaign_result
	if not cr2.stage_cleared or cr2.first_clear or cr2.first_clear_essence != 0 or cr2.unlocked_module_id != 0:
		return false
	return cr2.stars_earned == 1 and cr2.best_stars == 3 and world.campaign.stage_stars["1"] == 3


func test_stage1_failure_does_not_unlock_or_clear() -> bool:
	for spec in data.waves.enemies:
		spec.max_hp = 999999
		spec.speed_milli_per_tick = data.rules.lane_length_milli
		spec.wall_damage = 100
	setup(false)
	send("START_RUN", {"run_seed": 19, "stage_id": 1})
	fight()
	if world.phase != "RUN_SUMMARY" or world.summary.outcome != "FAILED_VAULT_ONLY":
		return false
	var cr: Dictionary = world.summary.campaign_result
	if cr.stage_cleared or cr.first_clear or cr.stars_earned != 0 or cr.unlocked_module_id != 0 or cr.first_clear_essence != 0:
		return false
	return world.campaign.cleared_stages.is_empty() and world.campaign.unlocked_modules.size() == 6


func test_full_campaign_unlocks_endless_and_tracks_best_wave() -> bool:
	easy_waves()
	setup(false)
	var stages_doc := CampaignStages.load_default()
	for s in stages_doc.stages:
		var sid: int = int(s.stage_id)
		var wc: int = int(s.wave_count)
		var start_ev := send("START_RUN", {"run_seed": 100 + sid, "stage_id": sid})
		if start_ev[0].type != "EVT_PHASE_CHANGED":
			return false
		for _w in wc - 1:
			advance()
		fight()
		var cr: Dictionary = world.summary.campaign_result
		if not cr.stage_cleared or not cr.first_clear or cr.unlocked_module_id != int(s.unlock_module_id):
			return false
		if sid < 10 and cr.endless_just_unlocked:
			return false
		if sid == 10 and (not cr.endless_just_unlocked or not world.campaign.endless_unlocked):
			return false
		send("CONFIRM_SUMMARY")
	var snap: Dictionary = world.get_snapshot().campaign
	if snap.cleared_stages.size() != 10 or snap.unlocked_module_count != 16 or not snap.endless_unlocked or snap.selected_stage != 99:
		return false
	# Endless 99 is now playable and records endless_best_wave across runs.
	var ev := send("START_RUN", {"run_seed": 999, "stage_id": 99})
	if ev[0].type != "EVT_PHASE_CHANGED" or world.campaign.active_stage_id != 99:
		return false
	advance()
	advance()
	extract_and_defend()
	if world.summary.campaign_result.stage_id != 99 or world.summary.campaign_result.endless_best_wave != 2:
		return false
	send("CONFIRM_SUMMARY")
	return world.get_snapshot().campaign.endless_best_wave == 2 and world.campaign.active_stage_id == 0


func test_save_legacy_compatibility_midrun_summary_and_tamper_guards() -> bool:
	easy_waves()
	setup(false)
	# Pristine classic save omits campaign completely.
	var pristine := world.export_save_v3(100)
	if pristine.has("campaign"):
		return false
	# Stage 1 clear sitting in RUN_SUMMARY replays deterministically via initial_campaign.
	send("START_RUN", {"run_seed": 55, "stage_id": 1})
	advance()
	advance()
	fight()
	if world.phase != "RUN_SUMMARY":
		return false
	var summary_save := world.export_save_v3(200)
	if not summary_save.has("campaign") or not summary_save.active_run.has("initial_campaign"):
		return false
	if summary_save.meta.currencies["100001"] != 0:
		return false
	var resumed := SimWorld.new()
	resumed.init_from_data(data)
	if not resumed.import_save_v1(summary_save).ok:
		return false
	if resumed.get_snapshot() != world.get_snapshot() or resumed.summary.earned_currency != world.summary.earned_currency:
		return false
	resumed.dispatch({"type": "CMD_CONFIRM_SUMMARY", "seq": resumed.last_seq + 1, "payload": {}})
	var hub_save := resumed.export_save_v3(201)
	if not hub_save.has("campaign") or hub_save.active_run != null:
		return false
	var hub_load := SimWorld.new()
	hub_load.init_from_data(data)
	if not hub_load.import_save_v1(hub_save).ok or hub_load.campaign.cleared_stages != [1]:
		return false
	# Tampered campaign save (endless unlocked without 16 weapons) must be rejected.
	var forged: Dictionary = hub_save.duplicate(true)
	forged.campaign.endless_unlocked = true
	_sign_save(forged)
	var before := hub_load.get_snapshot()
	if hub_load.import_save_v1(forged).ok or hub_load.get_snapshot() != before:
		return false
	# Stripped campaign on a cleared RUN_SUMMARY save must be rejected.
	var stripped: Dictionary = summary_save.duplicate(true)
	stripped.erase("campaign")
	_sign_save(stripped)
	return not hub_load.import_save_v1(stripped).ok and hub_load.get_snapshot() == before
