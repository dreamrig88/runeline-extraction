extends "res://tests/sim_case.gd"


func _find_hand_card(card_id: int) -> Dictionary:
	for card in world.cards.hand:
		if card.card_id == card_id:
			return card
	return {}


func _give_hand_card(card_id: int, source_cell: int) -> Dictionary:
	var card := {"card_uid": world.cards.next_uid, "card_id": card_id, "source_cell": source_cell}
	world.cards.next_uid += 1
	world.cards.hand.clear()
	world.cards.hand.append(card)
	return card


func _sign_save(save: Dictionary) -> void:
	save.erase("checksum")
	save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))


func test_pure_8_covers_all_16_modules_and_deck_cap() -> bool:
	setup()
	var seen_modules := {}
	for spec in data.cards.cards:
		if spec.deprecated:
			continue
		for mid in spec.source_template_ids:
			if seen_modules.has(mid):
				return false
			seen_modules[mid] = spec.id
	for m in data.modules.modules:
		if not m.deprecated and not seen_modules.has(m.id):
			return false
	if seen_modules.size() != 16:
		return false
	# 3 prisms on cells 11, 20, 27 -> cap 2 copies keeping lowest cells 11 & 20.
	layout({19: 200001, 11: 200101, 20: 200101, 27: 200101, 12: 200201})
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 77})
	var events := send("START_WAVE")
	var built := only(events, "CARD_DECK_BUILT")
	if built.size() != 1 or built[0].payload.deck_size != 4:
		return false
	var all_cards: Array = world.cards.hand + world.cards.draw_pile
	var prism_cells := []
	for c in all_cards:
		if c.card_id == 700103:
			prism_cells.append(c.source_cell)
	prism_cells.sort()
	return prism_cells == [11, 20]


func test_unlock_rules_w1_w2_and_veteran() -> bool:
	easy_waves()
	setup()
	if world.get_snapshot().cards_unlocked:
		return false
	var w1_events := send("START_WAVE")
	if not only(w1_events, "CARD_DECK_BUILT").is_empty():
		return false
	if world.get_snapshot().cards_unlocked or not world.cards.hand.is_empty():
		return false
	if not rejected("PLAY_CARD", {"card_uid": 1, "target_type": "SOURCE"}, "CARD_LOCKED"):
		return false
	step()
	send("PICK_REWARD", {"offer_index": 0})
	if not world.get_snapshot().cards_unlocked:
		return false
	var combat_before := world.combat_rng.state
	var loot_before := world.loot_rng.state
	var w2_events := send("START_WAVE")
	var built := only(w2_events, "CARD_DECK_BUILT")
	var snap := world.get_snapshot()
	if world.combat_rng.state != combat_before or world.loot_rng.state != loot_before:
		return false
	if built.size() != 1 or built[0].payload.deck_size != 7 or snap.cards_hand.size() != 3 or snap.cards_next.is_empty():
		return false
	# Run 2 veteran gets W1 unlocked immediately.
	step()
	send("PICK_REWARD", {"offer_index": 0})
	extract_and_defend()
	send("CONFIRM_SUMMARY")
	send("START_RUN", {"run_seed": 99})
	if not world.get_snapshot().cards_unlocked:
		return false
	send("START_WAVE")
	return world.cards.unlocked and world.cards.hand.size() == 3


func test_dissipation_draw_reshuffle_and_vent_no_cool_acc() -> bool:
	data.waves.waves[0].spawns = [group(400010, 600, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 42})
	send("START_WAVE")
	# Play 1 card to open a hand slot, then test idle cooling vs heat cooling.
	var first_card := _give_hand_card(700003, 20)
	world.cards.draw_pile = [{"card_uid": 90, "card_id": 700001, "source_cell": 19}]
	world.cards.discard_pile.clear()
	send("PLAY_CARD", {"card_uid": first_card.card_uid, "target_type": "SOURCE", "target_cell": 20})
	if world.overload.heat != 260 or world.cards.cool_acc != 0:
		return false
	# Vent card must NOT feed cool_acc!
	world.cards.gcd = 0
	var vent := _give_hand_card(700001, 19)
	var pre_cool := world.cards.cool_acc
	var vent_ev := send("PLAY_CARD", {"card_uid": vent.card_uid, "target_type": "SOURCE"})
	if only(vent_ev, "CARD_PLAYED").size() != 1 or world.overload.heat != 0 or world.cards.cool_acc != pre_cool:
		return false
	# Cold idle: +1/tick; 10 ticks -> cool_acc == 10.
	step(10)
	if world.cards.cool_acc != 10:
		return false
	# With heat > 0: +2/tick until draw_quantum (300) triggers draw + reshuffle.
	world.overload.heat = 400
	var ev := step(145)
	if only(ev, "CARD_DRAWN").size() != 1 or world.cards.hand.size() != 1 or world.cards.cool_acc != 0:
		return false
	if only(ev, "CARD_EFFECT_ENDED").size() != 2:
		return false
	# Next draw must reshuffle discard_pile.
	world.overload.heat = 400
	var ev2 := step(150)
	if only(ev2, "CARD_DECK_RESHUFFLED").size() != 1 or only(ev2, "CARD_DRAWN").size() != 1:
		return false
	# Cap cool_acc at draw_quantum when hand full.
	world.cards.hand.append({"card_uid": 91, "card_id": 700001, "source_cell": 19})
	world.overload.heat = 800
	step(200)
	return world.cards.cool_acc == data.cards.card_rules.draw_cool_milli


func test_redline_550_and_all_reject_codes() -> bool:
	layout({19: 200003, 11: 200101, 12: 200201, 20: 200102})
	data.waves.waves[0].spawns = [group(400010, 50, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 7})
	add_relic(300002, 26)
	if not rejected("PLAY_CARD", {"card_uid": 1, "target_type": "SOURCE"}, "INVALID_PHASE"):
		return false
	send("START_WAVE")
	# Payload errors
	for bad in [{}, {"card_uid": 0, "target_type": "SOURCE"}, {"card_uid": 1, "target_type": "NOPE"},
			{"card_uid": 1, "target_type": "SOURCE", "target_cell": 48},
			{"card_uid": 1, "target_type": "ENEMY", "target_lane_milli": 10001}]:
		if not rejected("PLAY_CARD", bad, "INVALID_PAYLOAD"):
			return false
	if not rejected("PLAY_CARD", {"card_uid": 9999, "target_type": "SOURCE"}, "CARD_NOT_IN_HAND"):
		return false
	# Target mismatch & bad target cell & no enemy
	var mark := _give_hand_card(700101, 12)
	if not rejected("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "SOURCE"}, "CARD_TARGET_MISMATCH"):
		return false
	if not rejected("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "ENEMY"}, "CARD_NO_TARGET"):
		return false
	var vent := _give_hand_card(700001, 19)
	if not rejected("PLAY_CARD", {"card_uid": vent.card_uid, "target_type": "SOURCE", "target_cell": 11}, "CARD_BAD_TARGET"):
		return false
	# Nothing to vent (< 150)
	world.overload.heat = 149
	if not rejected("PLAY_CARD", {"card_uid": vent.card_uid, "target_type": "SOURCE"}, "CARD_NOTHING_TO_VENT"):
		return false
	# Overheat check (card never burns out!)
	var oc := _give_hand_card(700003, 20)
	world.overload.heat = 740
	if not rejected("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "SOURCE"}, "CARD_OVERHEAT"):
		return false
	# Recycle overheat & recycle cooldown & GCD
	world.overload.heat = 850
	if not rejected("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "RECYCLE"}, "CARD_OVERHEAT"):
		return false
	world.overload.heat = 500
	var rec_ev := send("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "RECYCLE"})
	if only(rec_ev, "CARD_RECYCLED").size() != 1 or world.overload.heat != 650 or world.cards.gcd != 20 or world.cards.recycle_cd != 60:
		return false
	var next_c: Dictionary = world.cards.hand[0]
	if not rejected("PLAY_CARD", {"card_uid": next_c.card_uid, "target_type": "RECYCLE"}, "CARD_GCD"):
		return false
	step(20)
	if not rejected("PLAY_CARD", {"card_uid": next_c.card_uid, "target_type": "RECYCLE"}, "CARD_RECYCLE_COOLDOWN"):
		return false
	step(40)
	# Redline check: 549 vs 550 on 700001
	var v1 := _give_hand_card(700001, 19)
	world.overload.heat = 549
	var ev_norm := send("PLAY_CARD", {"card_uid": v1.card_uid, "target_type": "SOURCE"})
	if ev_norm[0].payload.redline or ev_norm[0].payload.heat_delta_milli != -280 or ev_norm[0].payload.duration_ticks != 50:
		return false
	world.cards.gcd = 0
	var v2 := _give_hand_card(700001, 19)
	world.overload.heat = 550
	var ev_rl := send("PLAY_CARD", {"card_uid": v2.card_uid, "target_type": "SOURCE"})
	if not ev_rl[0].payload.redline or ev_rl[0].payload.heat_delta_milli != -360 or ev_rl[0].payload.duration_ticks != 60:
		return false
	# Wall cost (700302): wall=10 rejects, wall=11 succeeds, NEVER cracks chalice, wave limit = 2!
	world.cards.gcd = 0
	world.overload.heat = 0
	world.wall_hp = 10
	var blood := _give_hand_card(700302, 19)
	if not rejected("PLAY_CARD", {"card_uid": blood.card_uid, "target_type": "SOURCE"}, "CARD_WALL_TOO_LOW"):
		return false
	world.wall_hp = 11
	var b1 := send("PLAY_CARD", {"card_uid": blood.card_uid, "target_type": "SOURCE"})
	if world.wall_hp != 1 or not only(b1, "WALL_DAMAGED").is_empty() or world.grid[26].cracked:
		return false
	world.cards.gcd = 0
	world.wall_hp = 50
	var blood2 := _give_hand_card(700302, 19)
	send("PLAY_CARD", {"card_uid": blood2.card_uid, "target_type": "SOURCE"})
	world.cards.gcd = 0
	var blood3 := _give_hand_card(700302, 19)
	if not rejected("PLAY_CARD", {"card_uid": blood3.card_uid, "target_type": "SOURCE"}, "CARD_WAVE_LIMIT"):
		return false
	# Burnout -> CARD_SOURCE_OFFLINE
	world.overload.heat = 600
	var burn := send("TRIGGER_OVERLOAD", {"cell": 12})
	if burn[0].type != "EVT_OVERLOAD_BURNOUT":
		return false
	var off_cell: int = world.overload.offline
	var off_card := _give_hand_card(700103, off_cell)
	if not world.get_snapshot().cards_hand[0].offline:
		return false
	return rejected("PLAY_CARD", {"card_uid": off_card.card_uid, "target_type": "SOURCE"}, "CARD_SOURCE_OFFLINE")


func test_unified_2250_cap_and_crit_prd_isolation() -> bool:
	layout({19: 200003, 11: 200104, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 99999
	data.waves.enemies[0].defense = 100
	data.waves.waves[0].spawns = [group(400001, 1, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 11})
	send("START_WAVE")
	step(1)
	# Record miss count & RNG advance with forced crit (700102 +350 pen + forced crit).
	world.grid[12].prd_miss_count = 3
	world.grid[12].cooldown = 1
	var rng_probe := SimRng.new(world.combat_rng.state)
	rng_probe.next_milli()
	rng_probe.next_range_int(1000, 1000)
	var pierce := _give_hand_card(700102, 11)
	send("PLAY_CARD", {"card_uid": pierce.card_uid, "target_type": "SOURCE"})
	var shots := only(step(1), "TURRET_FIRED")
	if shots.size() != 1 or not shots[0].payload.is_crit:
		return false
	if world.grid[12].prd_miss_count != 3 or world.combat_rng.state != rng_probe.state:
		return false
	var gun: Dictionary = world._turrets[0]
	var expected_pen := mini(data.rules.max_armor_pen_milli, gun.armor_pen_milli + 350)
	var ratio: int = 1000 * data.rules.defense_k / (100 * (1000 - expected_pen) / 1000 + data.rules.defense_k)
	var expected_dmg := maxi(1, (gun.d2 * (1000 + gun.crit_damage) / 1000) * ratio / 1000)
	if shots[0].payload.damages != [expected_dmg]:
		return false
	# UNIFIED_2250 cap: overload (+850) + blood (+400) + focus (+150) -> capped at 2250 (NOT 2400).
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 0
	world.overload.cooldown = 0
	send("TRIGGER_OVERLOAD", {"cell": 12})
	var blood := _give_hand_card(700302, 19)
	send("PLAY_CARD", {"card_uid": blood.card_uid, "target_type": "SOURCE"})
	world.cards.gcd = 0
	var focus := _give_hand_card(700101, 12)
	send("PLAY_CARD", {"card_uid": focus.card_uid, "target_type": "ENEMY", "target_enemy_uid": 1, "target_lane_milli": 0})
	world.grid[12].cooldown = 1
	world.grid[12].prd_miss_count = 0
	var s2: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	var d2_cap: int = gun.d2 * 2250 / 1000
	var d3_cap: int = d2_cap * (1000 + (gun.crit_damage if s2.is_crit else 0)) / 1000
	var ratio_base: int = 1000 * data.rules.defense_k / (100 * (1000 - gun.armor_pen_milli) / 1000 + data.rules.defense_k)
	return s2.damages == [maxi(1, d3_cap * ratio_base / 1000)]


func test_enemy_fallback_retarget_haste_splash_and_slow_zone() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201, 20: 200102, 18: 200106})
	data.waves.enemies[0].max_hp = 99999
	data.waves.waves[0].spawns = [group(400001, 1, 3, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 21})
	send("START_WAVE")
	step(3)
	# Enemies 1 (furthest), 2 (middle), 3 (rear). Force specific lanes to test dead-uid tie-break.
	world.enemies[0].lane_pos_milli = 5000
	world.enemies[1].lane_pos_milli = 3000
	world.enemies[2].lane_pos_milli = 3000
	# Dead uid 999 at lane 3000 -> tie-breaks to lowest enemy_uid == 2!
	var mark := _give_hand_card(700101, 12)
	var ev := send("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "ENEMY", "target_enemy_uid": 999, "target_lane_milli": 3000})
	if ev[0].payload.target_enemy_uid != 2:
		return false
	# Retarget mark makes turret at 12 fire at enemy 2 instead of front enemy 1!
	world.grid[12].cooldown = 1
	var shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	if shot.target_uids != [2]:
		return false
	# PRISM_REFRACT at REDLINE: splash +2 & RELOAD_NOW!
	world.cards.gcd = 0
	world.overload.heat = 550
	world.grid[12].cooldown = 9
	var refract := _give_hand_card(700103, 11)
	send("PLAY_CARD", {"card_uid": refract.card_uid, "target_type": "SOURCE"})
	if world.grid[12].cooldown != 0:
		return false
	var splash_shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	if splash_shot.target_uids.size() != 3:
		return false
	# OVERCLOCK_BURST haste shortens interval!
	world.cards.gcd = 0
	world.overload.heat = 100
	var oc := _give_hand_card(700003, 20)
	send("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "SOURCE"})
	step(1)
	var base_interval: int = world._turrets[0].interval
	if world.grid[12].cooldown != maxi(data.rules.min_attack_interval_ticks, base_interval * 1000 / 1350):
		return false
	# CRYO_SURGE slows enemies in lane window around target enemy; VENT_PURGE slows gate front (7500..10000).
	world.cards.gcd = 0
	world.overload.heat = 300
	var cryo := _give_hand_card(700201, 18)
	send("PLAY_CARD", {"card_uid": cryo.card_uid, "target_type": "ENEMY", "target_enemy_uid": 2, "target_lane_milli": world.enemies[1].lane_pos_milli})
	if world.enemies[1].slow_milli != 500 or world.enemies[1].slow_ticks != 70:
		return false
	world.cards.gcd = 0
	world.overload.heat = 550
	world.enemies[0].lane_pos_milli = 8000
	world.enemies[0].slow_milli = 0
	world.enemies[0].slow_ticks = 0
	var vent := _give_hand_card(700001, 19)
	send("PLAY_CARD", {"card_uid": vent.card_uid, "target_type": "SOURCE"})
	return world.enemies[0].slow_milli == 450 and world.enemies[0].slow_ticks == 60


func test_extraction_double_draw_cadence_and_replay_hash() -> bool:
	setup()
	advance()
	advance()
	var start_ev := send("EXTRACT")
	if only(start_ev, "CARD_DECK_BUILT").size() != 1:
		return false
	var snap := world.get_snapshot()
	if snap.cards_draw_quantum != 150 or snap.cards_hand.size() != 3:
		return false
	# Play a card during extraction, step 75 ticks at heat > 0 -> 150 cool -> draws 1 card!
	var c0 := _find_hand_card(700003)
	if c0.is_empty():
		c0 = world.cards.hand[0]
		send("PLAY_CARD", {"card_uid": c0.card_uid, "target_type": "RECYCLE"})
		step(20)
	else:
		send("PLAY_CARD", {"card_uid": c0.card_uid, "target_type": "SOURCE"})
		var draw_ev := step(75)
		if only(draw_ev, "CARD_DRAWN").size() != 1:
			return false
	# Snapshot non-aliasing + full SaveV3 roundtrip mid-combat + hash sensitivity!
	var before_snap := world.get_snapshot()
	var alias_test := world.get_snapshot()
	alias_test.cards_hand.clear()
	alias_test.cards_next.clear()
	alias_test.cards_active_fx.clear()
	if world.get_snapshot() != before_snap:
		return false
	var saved = JSON.parse_string(JSON.stringify(world.export_save_v3(500)))
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(saved).ok or copy.get_snapshot() != before_snap:
		return false
	var base_hash := copy.compute_state_hash()
	for field in ["cool_acc", "next_uid", "next_fx", "gcd", "recycle_cd"]:
		copy.cards.set(field, copy.cards.get(field) + 1)
		if copy.compute_state_hash() == base_hash:
			return false
		copy.cards.set(field, world.cards.get(field))
	copy.cards.card_rng.state += 1
	if copy.compute_state_hash() == base_hash:
		return false
	copy.cards.card_rng.state = world.cards.card_rng.state
	var finish := {"type": "CMD_STEP_TICKS", "seq": world.last_seq + 1, "payload": {"ticks": 400}}
	return world.dispatch(finish) == copy.dispatch(finish) and world.compute_state_hash() == copy.compute_state_hash()


func test_real_2_2_0_save_v3_with_overload_backward_compat() -> bool:
	# Build genuine 2.2.0 SaveV3 JSONs (W1 + W2 with CMD_TRIGGER_OVERLOAD) using M5 hash (no |M6:).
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
		var m6_hash := world.compute_state_hash()
		if m5_hash == m6_hash:
			return false
		var old_save := world.export_save_v3(1797147600)
		old_save.data_version = "2.2.0"
		old_save.active_run.state_hash = m5_hash
		_sign_save(old_save)
		var loaded := SimWorld.new()
		loaded.init_from_data(data)
		if not loaded.import_save_v1(JSON.parse_string(JSON.stringify(old_save))).ok:
			return false
		if loaded.overload.heat != world.overload.heat or loaded.overload.remaining != world.overload.remaining:
			return false
		if loaded.compute_state_hash(false, false, true) != m5_hash:
			return false
		# Exported as 2.3.0 must re-import cleanly with identical snapshot.
		var upgraded := loaded.export_save_v3(1797147601)
		var again := SimWorld.new()
		again.init_from_data(data)
		if not again.import_save_v1(JSON.parse_string(JSON.stringify(upgraded))).ok:
			return false
		if again.get_snapshot() != loaded.get_snapshot():
			return false
		# 2.2.0 save with injected CMD_PLAY_CARD must be rejected!
		var bad_220 := old_save.duplicate(true)
		bad_220.active_run.commands.append({"type": "CMD_PLAY_CARD", "seq": str(world.last_seq + 1),
			"payload": {"card_uid": 1, "target_type": "RECYCLE"}})
		_sign_save(bad_220)
		if again.import_save_v1(bad_220).ok:
			return false
		# 2.1.0 save with CMD_TRIGGER_OVERLOAD must still be rejected!
		var bad_210 := old_save.duplicate(true)
		bad_210.data_version = "2.1.0"
		_sign_save(bad_210)
		if again.import_save_v1(bad_210).ok:
			return false
	return true
