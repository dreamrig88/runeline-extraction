extends "res://tests/sim_case.gd"


func _give(card_id: int) -> Dictionary:
	var card := {"card_uid": world.cards.next_uid, "card_id": card_id}
	world.cards.next_uid += 1
	world.cards.hand.clear()
	world.cards.hand.append(card)
	return card


func _sign_save(save: Dictionary) -> void:
	save.erase("checksum")
	save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))


func test_gold_apex_orbital_and_apex_3200_cap() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 99999
	data.waves.enemies[0].defense = 1000
	data.waves.waves[0].spawns = [group(400001, 1, 5, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 61})
	send("START_WAVE")
	step(5)
	# Trigger overload (+850) + APEX_ORBITAL redline (+1500) -> 3350 clamped to APEX_3200 (3200)!
	send("TRIGGER_OVERLOAD", {"cell": 12})
	world.overload.heat = 550
	world.grid[12].prd_miss_count = 4
	world.grid[12].cooldown = 9
	var apex := _give(700301)
	var ev := send("PLAY_CARD", {"card_uid": apex.card_uid, "target_type": "TURRET", "target_cell": 12})
	if not ev[0].payload.redline or ev[0].payload.rarity != "GOLD" or world.grid[12].cooldown != 0:
		return false
	var rng_probe := SimRng.new(world.combat_rng.state)
	rng_probe.next_milli()
	rng_probe.next_range_int(1000, 1000)
	var shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	var gun: Dictionary = world._turrets[0]
	var expected_d2: int = gun.d2 * 3200 / 1000
	var expected_dmg: int = expected_d2 * (1000 + gun.crit_damage) / 1000
	# CRIT_ALL (prd_miss_count untouched), ARMOR_IGNORE (100% pen vs defense=1000), SPLASH_ADD +3 (1+3=4)!
	if not shot.is_crit or world.grid[12].prd_miss_count != 4 or world.combat_rng.state != rng_probe.state:
		return false
	return shot.target_uids.size() == 4 and shot.damages[0] == expected_dmg


func test_gold_astral_bus_funnel_and_linked_cells() -> bool:
	# Starter layout has 8 active modules (cells 10,11,12,18,19,20,27,28).
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 99999
	data.waves.enemies[0].defense = 0
	data.waves.waves[0].spawns = [group(400001, 1, 1, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 62})
	send("START_WAVE")
	step(1)
	world.grid[12].cooldown = 9
	var bus := _give(700302)
	var ev := send("PLAY_CARD", {"card_uid": bus.card_uid, "target_type": "TURRET", "target_cell": 12})
	var p: Dictionary = ev[0].payload
	if p.linked_cells != [10, 11, 18, 19, 20, 27, 28] or world.grid[12].cooldown != 0:
		return false
	# 7 funneled modules * 180 = +1260 -> 2260 (> UNIFIED_2250, allowed by APEX_3200)!
	var gun: Dictionary = world._turrets[1]
	var shots := only(step(1), "TURRET_FIRED").filter(func(e): return e.payload.cell == 12)
	if shots.is_empty():
		return false
	var s: Dictionary = shots[0].payload
	var d2: int = gun.d2 * 2260 / 1000
	var expected: int = d2 * (1000 + (gun.crit_damage if s.is_crit else 0)) / 1000
	var expected_cd := maxi(data.rules.min_attack_interval_ticks, gun.interval * 1000 / 1450)
	return s.damages == [expected] and world.grid[12].cooldown == expected_cd


func test_gold_stasis_shatter_stop_true_damage_and_diag_exclusion() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 5000
	data.waves.enemies[0].defense = 10000
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 63})
	send("START_WAVE")
	step(2)
	# Enemy 1 inside stasis window [2250, 7750]; Enemy 2 outside at 500.
	world.enemies[0].lane_pos_milli = 5000
	world.enemies[1].lane_pos_milli = 500
	world.enemies[0].hp = 5000
	world.enemies[1].hp = 5000
	var st := _give(700303)
	send("PLAY_CARD", {"card_uid": st.card_uid, "target_type": "ENEMY", "target_enemy_uid": 1, "target_lane_milli": 5000})
	step(20)
	# Enemy 1 MUST have moved 0 units; Enemy 2 moved normally!
	if world.enemies[0].lane_pos_milli != 5000 or world.enemies[1].lane_pos_milli <= 500:
		return false
	var recorded_before: int = world.cards.active_fx[0].stasis_recorded.get(1, 0)
	if recorded_before <= 0:
		return false
	# Stop turret firing for the rest of stasis so we can verify exact shatter damage, hash sensitivity, lethal kill & damage_by_module exclusion!
	world.grid[12].cooldown = 999
	world.grid[12].cooldown_milli = 999000
	var h_before := world.compute_state_hash()
	world.cards.active_fx[0].stasis_recorded[1] = recorded_before + 1
	if world.compute_state_hash() == h_before:
		return false
	world.cards.active_fx[0].stasis_recorded[1] = recorded_before
	var diag_before: int = world._damage_by_module.get(200201, 0)
	var expected_shatter := maxi(1, recorded_before * 1400 / 1000)
	world.enemies[0].hp = expected_shatter
	var exp_ev := step(30)
	var shatters := only(exp_ev, "CARD_SHATTER")
	if shatters.size() != 1:
		return false
	var sp: Dictionary = shatters[0].payload
	# True damage ignores defense=10000, kills enemy cleanly, and is NEVER added to _damage_by_module!
	return sp.target_uids == [1] and sp.damages == [expected_shatter] and only(exp_ev, "ENEMY_KILLED").size() == 1 and world._damage_by_module.get(200201, 0) == diag_before


func test_gold_ash_protocol_lock_burnout_immune_double_cast_and_autovent() -> bool:
	easy_waves()
	data.waves.waves[0].spawns = [group(400010, 600, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 64})
	add_relic(300001, 26)
	send("START_WAVE")
	# Playable even at heat == 1000!
	world.overload.heat = 1000
	var ash := _give(700304)
	var ev := send("PLAY_CARD", {"card_uid": ash.card_uid, "target_type": "GLOBAL"})
	if not ev[0].payload.redline or world.overload.heat != 950 or world.cards.gcd != 0:
		return false
	var snap := world.get_snapshot()
	if not snap.cards_heat_locked or snap.cards_heat_lock_ticks != 100 or snap.overload_risky or snap.cards_double_cast_charges != 1:
		return false
	# Wave cap = 1!
	var ash2 := _give(700304)
	if not rejected("PLAY_CARD", {"card_uid": ash2.card_uid, "target_type": "GLOBAL"}, "CARD_WAVE_LIMIT"):
		return false
	# Immune to overload burnout while heat-locked!
	var ov := send("TRIGGER_OVERLOAD", {"cell": 19})
	if ov[0].type != "EVT_OVERLOAD_TRIGGERED" or world.overload.heat != 950:
		return false
	# Double cast on FORGE_AMPLIFY: 0 GCD, 0 heat delta, doubles D2 (+900), REFINE_BOOST still caps at 1!
	var fa := _give(700205)
	var fa_ev := send("PLAY_CARD", {"card_uid": fa.card_uid, "target_type": "CELL", "target_cell": 26})
	if not fa_ev[0].payload.double_cast or fa_ev[0].payload.heat_delta_milli != 0 or world.cards.gcd != 0:
		return false
	if world.grid[26].refine_stacks != 1 or world.cards.active_fx.back().d2_bonus_milli != 900:
		return false
	# Heat-lock still radiates natural thermal resonance (+2/tick) and auto-vents to 200 (RL) on expiry!
	var res_before := world.cards.resonance_milli
	step(50)
	if world.overload.heat != 950 or world.cards.resonance_milli != res_before + 100:
		return false
	step(50)
	return not world.cards.is_heat_locked() and world.overload.heat == 200


func test_m7_save_v3_roundtrip_no_alias_and_hash_sensitivity() -> bool:
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	data.waves.enemies[0].max_hp = 5000
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 77})
	send("START_WAVE")
	step(3)
	send("DRAFT_OPEN")
	send("DRAFT_PICK", {"slot": 0})
	send("DRAFT_OPEN")
	var snap := world.get_snapshot()
	var alias := world.get_snapshot()
	alias.cards_hand.clear()
	alias.draft_offer.clear()
	alias.draft_preview_odds.clear()
	alias.cards_active_fx.clear()
	if world.get_snapshot() != snap:
		return false
	# Roundtrip mid-draft!
	var saved = JSON.parse_string(JSON.stringify(world.export_save_v3(500)))
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(saved).ok or copy.get_snapshot() != snap:
		return false
	var base_hash := copy.compute_state_hash()
	for field in ["next_uid", "next_fx", "gcd", "draft_charges_left", "draft_pulls_this_wave",
			"pity_counter", "resonance_milli", "double_cast_charges", "keep_redline_charges"]:
		copy.cards.set(field, copy.cards.get(field) + 1)
		if copy.compute_state_hash() == base_hash:
			return false
		copy.cards.set(field, world.cards.get(field))
	copy.cards.card_rng.state += 1
	if copy.compute_state_hash() == base_hash:
		return false
	copy.cards.card_rng.state = world.cards.card_rng.state
	var skip_cmd := {"type": "CMD_DRAFT_SKIP", "seq": world.last_seq + 1, "payload": {}}
	return world.dispatch(skip_cmd) == copy.dispatch(skip_cmd) and world.compute_state_hash() == copy.compute_state_hash()


func test_backward_compat_2_3_0_and_2_2_0_save_v3() -> bool:
	# 1. Genuine 2.3.0 SaveV3: W1 seamless upgrade to 2.4.0, W2 with M6 CMD_PLAY_CARD bit-for-bit compat!
	for with_m6_card in [false, true]:
		var m6_world := SimWorld.new()
		m6_world.init_from_data(data)
		m6_world._m6_compat = true
		m6_world.cards.set_m6_mode(true)
		m6_world.dispatch({"type": "CMD_START_RUN", "seq": 1, "payload": {"run_seed": 42}})
		if with_m6_card:
			m6_world.dispatch({"type": "CMD_START_WAVE", "seq": 2, "payload": {}})
			m6_world.dispatch({"type": "CMD_STEP_TICKS", "seq": 3, "payload": {"ticks": 1200}})
			m6_world.dispatch({"type": "CMD_PICK_REWARD", "seq": 4, "payload": {"offer_index": 0}})
			m6_world.dispatch({"type": "CMD_START_WAVE", "seq": 5, "payload": {}})
			var uid: int = m6_world.cards._m6.hand[0].card_uid
			m6_world.dispatch({"type": "CMD_PLAY_CARD", "seq": 6, "payload": {"card_uid": uid, "target_type": "RECYCLE"}})
			m6_world.dispatch({"type": "CMD_STEP_TICKS", "seq": 7, "payload": {"ticks": 30}})
		else:
			m6_world.dispatch({"type": "CMD_START_WAVE", "seq": 2, "payload": {}})
			m6_world.dispatch({"type": "CMD_STEP_TICKS", "seq": 3, "payload": {"ticks": 25}})
		var old_230 := m6_world.export_save_v3(1797147600)
		if old_230.data_version != "2.3.0":
			return false
		var loaded := SimWorld.new()
		loaded.init_from_data(data)
		if not loaded.import_save_v1(JSON.parse_string(JSON.stringify(old_230))).ok:
			return false
		if loaded.compute_state_hash(false, false, false, true) != old_230.active_run.state_hash:
			return false
		var reexported := loaded.export_save_v3(1797147601)
		if with_m6_card and reexported.data_version != "2.3.0":
			return false
		if not with_m6_card and reexported.data_version != SimWorld.VERSION:
			return false
		var again := SimWorld.new()
		again.init_from_data(data)
		if not again.import_save_v1(JSON.parse_string(JSON.stringify(reexported))).ok or again.get_snapshot() != loaded.get_snapshot():
			return false
		# 2.3.0 save with injected CMD_DRAFT_OPEN MUST be rejected!
		var bad_230 := old_230.duplicate(true)
		bad_230.active_run.commands.append({"type": "CMD_DRAFT_OPEN", "seq": str(m6_world.last_seq + 1), "payload": {}})
		_sign_save(bad_230)
		if again.import_save_v1(bad_230).ok:
			return false
	# 2. Genuine 2.2.0 SaveV3 (M5 hash) upgrades cleanly to 2.4.0 and rejects CMD_PLAY_CARD / CMD_DRAFT_OPEN!
	for target_wave in [1, 2]:
		setup(false)
		send("START_RUN", {"run_seed": 42})
		if target_wave == 2:
			advance()
		send("START_WAVE")
		step(25)
		send("TRIGGER_OVERLOAD", {"cell": 19})
		step(30)
		var m5_hash := world.compute_state_hash(false, false, true)
		var old_220 := world.export_save_v3(1797147600)
		old_220.data_version = "2.2.0"
		old_220.erase("armory")
		old_220.active_run.state_hash = m5_hash
		_sign_save(old_220)
		var loaded := SimWorld.new()
		loaded.init_from_data(data)
		if not loaded.import_save_v1(JSON.parse_string(JSON.stringify(old_220))).ok:
			return false
		if loaded.compute_state_hash(false, false, true) != m5_hash:
			return false
		var upgraded := loaded.export_save_v3(1797147601)
		if upgraded.data_version != SimWorld.VERSION:
			return false
		var again := SimWorld.new()
		again.init_from_data(data)
		if not again.import_save_v1(JSON.parse_string(JSON.stringify(upgraded))).ok or again.get_snapshot() != loaded.get_snapshot():
			return false
		for bad_cmd in [{"type": "CMD_PLAY_CARD", "seq": str(world.last_seq + 1), "payload": {"card_uid": 1, "target_type": "GLOBAL"}},
				{"type": "CMD_DRAFT_OPEN", "seq": str(world.last_seq + 1), "payload": {}}]:
			var bad_220 := old_220.duplicate(true)
			bad_220.active_run.commands.append(bad_cmd)
			_sign_save(bad_220)
			if again.import_save_v1(bad_220).ok:
				return false
	return true
