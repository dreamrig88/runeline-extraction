extends "res://tests/sim_case.gd"


func _give(card_id: int) -> Dictionary:
	var card := {"card_uid": world.cards.next_uid, "card_id": card_id}
	world.cards.next_uid += 1
	world.cards.hand.clear()
	world.cards.hand.append(card)
	return card


func test_m7_15_cards_roster_covers_16_modules_and_rarity_split() -> bool:
	setup()
	var seen_modules := {}
	var counts := {"WHITE": 0, "PURPLE": 0, "GOLD": 0}
	for spec in data.cards.cards:
		if spec.deprecated:
			continue
		counts[spec.rarity] += 1
		for mid in spec.source_template_ids:
			if seen_modules.has(mid):
				return false
			seen_modules[mid] = spec.id
	for m in data.modules.modules:
		if not m.deprecated and not seen_modules.has(m.id):
			return false
	return seen_modules.size() == 16 and counts == {"WHITE": 6, "PURPLE": 5, "GOLD": 4}


func test_play_reject_codes_gcd_and_redline_550() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201, 20: 200102})
	data.waves.waves[0].spawns = [group(400010, 50, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 7})
	if not rejected("PLAY_CARD", {"card_uid": 1, "target_type": "GLOBAL"}, "INVALID_PHASE"):
		return false
	send("START_WAVE")
	for bad in [{}, {"card_uid": 0, "target_type": "GLOBAL"}, {"card_uid": 1, "target_type": "NOPE"},
			{"card_uid": 1, "target_type": "TURRET", "target_cell": 48},
			{"card_uid": 1, "target_type": "ENEMY", "target_lane_milli": 10001}]:
		if not rejected("PLAY_CARD", bad, "INVALID_PAYLOAD"):
			return false
	if not rejected("PLAY_CARD", {"card_uid": 9999, "target_type": "GLOBAL"}, "CARD_NOT_IN_HAND"):
		return false
	# Target mismatch & bad targets & no enemy.
	var mark := _give(700101)
	if not rejected("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "GLOBAL"}, "CARD_TARGET_MISMATCH"):
		return false
	if not rejected("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "ENEMY"}, "CARD_NO_TARGET"):
		return false
	var oc := _give(700003)
	if not rejected("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "TURRET", "target_cell": 26}, "CARD_BAD_TARGET"):
		return false
	if not rejected("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "TURRET", "target_cell": 11}, "CARD_BAD_TARGET"):
		return false
	if not rejected("PLAY_CARD", {"card_uid": oc.card_uid, "target_type": "TURRET", "target_cell": 0}, "CARD_BAD_TARGET"):
		return false
	var relay := _give(700002)
	if not rejected("PLAY_CARD", {"card_uid": relay.card_uid, "target_type": "CELL", "target_cell": 26}, "CARD_BAD_TARGET"):
		return false
	var bridge := _give(700203)
	if not rejected("PLAY_CARD", {"card_uid": bridge.card_uid, "target_type": "GRID_ANY", "target_cell": 0}, "CARD_BAD_TARGET"):
		return false
	# Vent < 150 rejects; Overheat rejects!
	var vent := _give(700001)
	world.overload.heat = 149
	if not rejected("PLAY_CARD", {"card_uid": vent.card_uid, "target_type": "GLOBAL"}, "CARD_NOTHING_TO_VENT"):
		return false
	var oc2 := _give(700003)
	world.overload.heat = 760
	if not rejected("PLAY_CARD", {"card_uid": oc2.card_uid, "target_type": "TURRET", "target_cell": 12}, "CARD_OVERHEAT"):
		return false
	# Redline boundary 549 vs 550 on VENT_PURGE + GCD 16 + vent never charges resonance!
	world.overload.heat = 549
	var v1 := _give(700001)
	var pre_res := world.cards.resonance_milli
	var ev_norm := send("PLAY_CARD", {"card_uid": v1.card_uid, "target_type": "GLOBAL"})
	if ev_norm[0].payload.redline or ev_norm[0].payload.heat_delta_milli != -280 or ev_norm[0].payload.duration_ticks != 50 or world.cards.resonance_milli != pre_res:
		return false
	if world.cards.gcd != 16:
		return false
	var v2 := _give(700001)
	if not rejected("PLAY_CARD", {"card_uid": v2.card_uid, "target_type": "GLOBAL"}, "CARD_GCD"):
		return false
	step(16)
	world.overload.heat = 550
	var ev_rl := send("PLAY_CARD", {"card_uid": v2.card_uid, "target_type": "GLOBAL"})
	if not ev_rl[0].payload.redline or ev_rl[0].payload.heat_delta_milli != -360 or ev_rl[0].payload.duration_ticks != 65:
		return false
	# Burnout -> CARD_SOURCE_OFFLINE!
	world.cards.gcd = 0
	world.overload.heat = 600
	var burn := send("TRIGGER_OVERLOAD", {"cell": 12})
	if burn[0].type != "EVT_OVERLOAD_BURNOUT":
		return false
	var off_cell: int = world.overload.offline
	var rc := _give(700002)
	return rejected("PLAY_CARD", {"card_uid": rc.card_uid, "target_type": "CELL", "target_cell": off_cell}, "CARD_SOURCE_OFFLINE")


func test_white_cards_and_unified_2250_cap() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201, 20: 200102})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 99999
	data.waves.enemies[0].defense = 100
	data.waves.waves[0].spawns = [group(400001, 1, 3, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 21})
	send("START_WAVE")
	step(3)
	world.enemies[0].lane_pos_milli = 5000
	world.enemies[1].lane_pos_milli = 3000
	world.enemies[2].lane_pos_milli = 3000
	# FOCUS_MARK dead-uid tie-break + redline forced crit PRD isolation!
	world.overload.heat = 550
	world.grid[12].prd_miss_count = 3
	world.grid[12].cooldown = 1
	world.grid[12].cooldown_milli = 1000
	var rng_probe := SimRng.new(world.combat_rng.state)
	rng_probe.next_milli()
	rng_probe.next_range_int(1000, 1000)
	var mark := _give(700101)
	var ev := send("PLAY_CARD", {"card_uid": mark.card_uid, "target_type": "ENEMY", "target_enemy_uid": 999, "target_lane_milli": 3000})
	if ev[0].payload.target_enemy_uid != 2 or not ev[0].payload.redline:
		return false
	var shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	if shot.target_uids != [2] or not shot.is_crit or world.grid[12].prd_miss_count != 3 or world.combat_rng.state != rng_probe.state:
		return false
	# PRISM_REFRACT RL: splash +2 & RELOAD_NOW!
	world.cards.gcd = 0
	world.overload.heat = 550
	world.grid[12].cooldown = 9
	world.grid[12].cooldown_milli = 9000
	var prism := _give(700102)
	send("PLAY_CARD", {"card_uid": prism.card_uid, "target_type": "TURRET", "target_cell": 12})
	if world.grid[12].cooldown != 0:
		return false
	var splash_shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	if splash_shot.target_uids.size() != 3:
		return false
	# ARMOR_BREACH: +350 pen on branch!
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 0
	var breach := _give(700103)
	send("PLAY_CARD", {"card_uid": breach.card_uid, "target_type": "CELL", "target_cell": 11})
	world.grid[12].cooldown = 1
	world.grid[12].cooldown_milli = 1000
	var gun: Dictionary = world._turrets[0]
	var b_shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	var ratio: int = 1000 * data.rules.defense_k / (100 * (1000 - 350) / 1000 + data.rules.defense_k)
	var d3: int = gun.d2 * (1000 + (gun.crit_damage if b_shot.is_crit else 0)) / 1000
	if b_shot.damages != [maxi(1, d3 * ratio / 1000)]:
		return false
	# RELAY_PULSE (+380 RL haste + reload) & OVERCLOCK_BURST (+350 haste + 220 RL d2) & VENT_PURGE slow zone!
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 550
	world.grid[12].cooldown = 8
	world.grid[12].cooldown_milli = 8000
	var rp := _give(700002)
	send("PLAY_CARD", {"card_uid": rp.card_uid, "target_type": "CELL", "target_cell": 19})
	if world.grid[12].cooldown != 0:
		return false
	step(1)
	var want_iv_milli := maxi(data.rules.min_attack_interval_ticks * 1000, gun.interval_milli * 1000 / 1380)
	if world.grid[12].cooldown_milli != want_iv_milli:
		return false
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 550
	var ocb := _give(700003)
	send("PLAY_CARD", {"card_uid": ocb.card_uid, "target_type": "TURRET", "target_cell": 12})
	if world.cards.active_fx[0].haste_milli != 350 or world.cards.active_fx[0].d2_bonus_milli != 220:
		return false
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 550
	world.enemies[0].lane_pos_milli = 7500
	world.enemies[0].slow_milli = 0
	world.enemies[0].slow_ticks = 0
	var vp := _give(700001)
	send("PLAY_CARD", {"card_uid": vp.card_uid, "target_type": "GLOBAL"})
	if world.enemies[0].slow_milli != 500 or world.enemies[0].slow_ticks != 65:
		return false
	# UNIFIED_2250 cap: overload (+850) + RESONANCE_SIGIL RL (+350) + FOCUS_MARK RL (+220) -> 2250 (NOT 2420)!
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 0
	world.overload.cooldown = 0
	send("TRIGGER_OVERLOAD", {"cell": 12})
	world.overload.heat = 550
	var sigil := _give(700204)
	send("PLAY_CARD", {"card_uid": sigil.card_uid, "target_type": "TURRET", "target_cell": 12})
	world.cards.gcd = 0
	var fm := _give(700101)
	send("PLAY_CARD", {"card_uid": fm.card_uid, "target_type": "ENEMY", "target_enemy_uid": 1, "target_lane_milli": 5000})
	world.grid[12].cooldown = 1
	world.grid[12].cooldown_milli = 1000
	var cap_shot: Dictionary = only(step(1), "TURRET_FIRED")[0].payload
	var d2_cap: int = gun.d2 * 2250 / 1000
	var d3_cap: int = d2_cap * (1000 + (gun.crit_damage if cap_shot.is_crit else 0)) / 1000
	var ratio0: int = 1000 * data.rules.defense_k / (100 + data.rules.defense_k)
	return cap_shot.damages == [maxi(1, d3_cap * ratio0 / 1000)]


func test_purple_echo_volley_and_thermal_conduit() -> bool:
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 5000
	data.waves.enemies[0].defense = 0
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 31})
	send("START_WAVE")
	step(2)
	world.enemies[0].lane_pos_milli = 5000
	world.enemies[1].lane_pos_milli = 3000
	world.enemies[0].hp = 10
	world.grid[12].cooldown = 8
	world.grid[12].cooldown_milli = 8000
	var echo_card := _give(700201)
	send("PLAY_CARD", {"card_uid": echo_card.card_uid, "target_type": "TURRET", "target_cell": 12})
	if world.grid[12].cooldown != 0:
		return false
	var rng_probe := SimRng.new(world.combat_rng.state)
	rng_probe.next_milli()
	rng_probe.next_range_int(1000, 1000)
	var shots := only(step(1), "TURRET_FIRED")
	if shots.size() != 2 or world.combat_rng.state != rng_probe.state:
		return false
	var main_p: Dictionary = shots[0].payload
	var echo_p: Dictionary = shots[1].payload
	if main_p.has("echo") or not echo_p.get("echo", false):
		return false
	# Main killed enemy 1, echo overflowed to surviving enemy 2 with 60% damage!
	if main_p.target_uids != [1] or echo_p.target_uids != [2]:
		return false
	if echo_p.damages[0] != maxi(1, main_p.damages[0] * 600 / 1000):
		return false
	# THERMAL_CONDUIT at heat=600 (redline): converts 600*750/1000=+450 d2, vents -180 -> 420, keeps redline for next card!
	world.cards.active_fx.clear()
	world.cards.gcd = 0
	world.overload.heat = 600
	var pre_res := world.cards.resonance_milli
	var tc := _give(700202)
	var tc_ev := send("PLAY_CARD", {"card_uid": tc.card_uid, "target_type": "CELL", "target_cell": 11})
	if not tc_ev[0].payload.redline or world.overload.heat != 420 or world.cards.resonance_milli != pre_res:
		return false
	if world.cards.keep_redline_charges != 1 or world.cards.active_fx[0].d2_bonus_milli != 450:
		return false
	# Next card at heat=420 (<550) MUST still get redline via KEEP_REDLINE_NEXT!
	world.cards.gcd = 0
	var prism := _give(700102)
	var p_ev := send("PLAY_CARD", {"card_uid": prism.card_uid, "target_type": "TURRET", "target_cell": 12})
	return p_ev[0].payload.redline and world.cards.keep_redline_charges == 0 and world.cards.active_fx.back().splash_add == 2


func test_purple_phantom_bridge_resonance_sigil_and_forge_amplify() -> bool:
	# 1. PHANTOM_BRIDGE energizes isolated catalyst + turret in 3x3 and de-energizes on expiry!
	layout({10: 200001, 27: 200101, 28: 200201})
	data.waves.waves[0].spawns = [group(400010, 500, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 41})
	send("START_WAVE")
	if 28 in world.metrics.active_cells or not world._turrets.is_empty():
		return false
	var pb := _give(700203)
	var pb_ev := send("PLAY_CARD", {"card_uid": pb.card_uid, "target_type": "GRID_ANY", "target_cell": 27})
	if pb_ev[0].payload.linked_cells != [10] or only(pb_ev, "GRID_RECOMPUTED").size() != 1:
		return false
	if 27 not in world.metrics.active_cells or 28 not in world.metrics.active_cells or world._turrets.size() != 1:
		return false
	# Catalyst 27 buffed turret 28!
	if world._turrets[0].d2 <= module(200201).base_damage:
		return false
	var exp_ev := step(120)
	if only(exp_ev, "CARD_EFFECT_ENDED").size() != 1 or only(exp_ev, "GRID_RECOMPUTED").size() != 1 or not world._turrets.is_empty():
		return false
	# PHANTOM_BRIDGE active at WAVE_END must cleanly de-energize on clear_wave!
	var pb2 := _give(700203)
	send("PLAY_CARD", {"card_uid": pb2.card_uid, "target_type": "GRID_ANY", "target_cell": 27})
	if world._turrets.size() != 1:
		return false
	world._remaining = 0
	world.enemies.clear()
	step(1)
	if world.phase != "REWARD_PICK" or not world._turrets.is_empty() or 28 in world.metrics.active_cells:
		return false
	# 2. RESONANCE_SIGIL: on-kill reload shave + arc splash + non-recursive!
	layout({19: 200001, 11: 200101, 12: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 10
	data.waves.enemies[0].defense = 0
	data.waves.waves[0].spawns = [group(400001, 1, 4, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 42})
	send("START_WAVE")
	step(4)
	world.enemies.clear()
	for uid in range(10, 14):
		world.enemies.append({"enemy_uid": uid, "enemy_id": 400001, "hp": 10, "max_hp": 10,
			"lane_pos_milli": 5000 - (uid - 10) * 100, "speed": 10, "wall_damage": 1, "defense": 0, "slow_milli": 0, "slow_ticks": 0})
	world.grid[12].cooldown = 1
	world.grid[12].cooldown_milli = 1000
	var rs := _give(700204)
	send("PLAY_CARD", {"card_uid": rs.card_uid, "target_type": "TURRET", "target_cell": 12})
	var kp_ev := step(1)
	var pulses := only(kp_ev, "CARD_KILL_PULSE")
	# Only 1 kill pulse (pulse kills of 11, 12, 13 must NOT recursively trigger more pulses!)
	if pulses.size() != 1 or pulses[0].payload.killed_enemy_uid != 10 or pulses[0].payload.target_uids != [11, 12, 13]:
		return false
	if world.grid[12].cooldown_milli != world._turrets[0].interval_milli * 500 / 1000:
		return false
	# 3. FORGE_AMPLIFY: refines 1 relic + wave_cap=1 + skipped in extraction!
	easy_waves()
	setup()
	advance()
	add_relic(300001, 26)
	send("START_WAVE")
	var fa1 := _give(700205)
	var fa_ev := send("PLAY_CARD", {"card_uid": fa1.card_uid, "target_type": "CELL", "target_cell": 26})
	if only(fa_ev, "RELIC_REFINED").size() != 1 or world.grid[26].refine_stacks != 1:
		return false
	if world.cards.active_fx.back().crit_rate_milli != 300 or world.cards.active_fx.back().d2_bonus_milli != 300:
		return false
	world.cards.gcd = 0
	var fa2 := _give(700205)
	if not rejected("PLAY_CARD", {"card_uid": fa2.card_uid, "target_type": "CELL", "target_cell": 26}, "CARD_WAVE_LIMIT"):
		return false
	step()
	send("PICK_REWARD", {"offer_index": 0})
	send("EXTRACT")
	var before_stacks: int = world.grid[26].refine_stacks
	var fa3 := _give(700205)
	var ext_ev := send("PLAY_CARD", {"card_uid": fa3.card_uid, "target_type": "CELL", "target_cell": 26})
	return only(ext_ev, "RELIC_REFINED").is_empty() and world.grid[26].refine_stacks == before_stacks
