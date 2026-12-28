extends "res://tests/sim_case.gd"


func test_unlock_no_silent_auto_draw_and_rng_isolation() -> bool:
	easy_waves()
	setup()
	if world.get_snapshot().cards_unlocked:
		return false
	send("START_WAVE")
	if world.cards.unlocked or world.cards.draft_charges_left != 0 or not world.cards.hand.is_empty():
		return false
	if not rejected("DRAFT_OPEN", {}, "CARD_LOCKED") or not rejected("PLAY_CARD", {"card_uid": 1, "target_type": "GLOBAL"}, "CARD_LOCKED"):
		return false
	step()
	send("PICK_REWARD", {"offer_index": 0})
	if not world.get_snapshot().cards_unlocked:
		return false
	var combat_before := world.combat_rng.state
	var loot_before := world.loot_rng.state
	var card_before := world.cards.card_rng.state
	var w2_events := send("START_WAVE")
	var snap := world.get_snapshot()
	if world.combat_rng.state != combat_before or world.loot_rng.state != loot_before or world.cards.card_rng.state != card_before:
		return false
	if not only(w2_events, "DRAFT_OFFERED").is_empty() or not only(w2_events, "CARD_DRAWN").is_empty():
		return false
	if not snap.cards_unlocked or not snap.cards_hand.is_empty() or snap.cards_hand_max != 4:
		return false
	if snap.draft_open or snap.draft_charges_left != 2 or snap.draft_charges_max != 2:
		return false
	# Stepping at high heat NEVER auto-draws in M7; it only charges thermal resonance!
	data.waves.waves[0].spawns = [group(400010, 600, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 99})
	if not world.get_snapshot().cards_unlocked:
		return false
	send("START_WAVE")
	if not world.cards.unlocked or world.cards.draft_charges_left != 2:
		return false
	world.overload.heat = 400
	var tick_ev := step(120)
	return only(tick_ev, "CARD_DRAWN").is_empty() and world.cards.hand.is_empty() and world.cards.resonance_milli == 240


func test_draft_locks_rejects_pick_and_skip() -> bool:
	data.waves.waves[0].spawns = [group(400010, 600, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 55})
	if not rejected("DRAFT_OPEN", {}, "INVALID_PHASE") or not rejected("DRAFT_PICK", {"slot": 0}, "INVALID_PHASE") or not rejected("DRAFT_SKIP", {}, "INVALID_PHASE"):
		return false
	send("START_WAVE")
	if not rejected("DRAFT_PICK", {"slot": 0}, "DRAFT_NOT_OPEN") or not rejected("DRAFT_SKIP", {}, "DRAFT_NOT_OPEN"):
		return false
	var combat_before := world.combat_rng.state
	var open1 := send("DRAFT_OPEN")
	if world.combat_rng.state != combat_before or only(open1, "DRAFT_OFFERED").size() != 1:
		return false
	var offer_p: Dictionary = open1[0].payload
	if offer_p.pull_index != 1 or offer_p.charges_left != 1 or offer_p.offers.size() != 3:
		return false
	var ids: Array = offer_p.offers.map(func(o): return o.card_id)
	if ids[0] == ids[1] or ids[0] == ids[2] or ids[1] == ids[2]:
		return false
	# DRAFT_ACTIVE locks ticks, play, overload, and double-open!
	if not rejected("STEP_TICKS", {"ticks": 1}, "DRAFT_ACTIVE"):
		return false
	if not rejected("TRIGGER_OVERLOAD", {"cell": 19}, "DRAFT_ACTIVE"):
		return false
	if not rejected("PLAY_CARD", {"card_uid": 1, "target_type": "GLOBAL"}, "DRAFT_ACTIVE"):
		return false
	if not rejected("DRAFT_OPEN", {}, "DRAFT_ACTIVE"):
		return false
	# Bad draft pick payloads and slots.
	for bad in [{}, {"slot": "0"}, {"slot": 0, "replace_hand_slot": "0"}]:
		if not rejected("DRAFT_PICK", bad, "INVALID_PAYLOAD"):
			return false
	if not rejected("DRAFT_PICK", {"slot": -1}, "DRAFT_BAD_SLOT") or not rejected("DRAFT_PICK", {"slot": 3}, "DRAFT_BAD_SLOT"):
		return false
	if not rejected("DRAFT_PICK", {"slot": 0, "replace_hand_slot": 0}, "DRAFT_BAD_REPLACE_SLOT"):
		return false
	var pick1 := send("DRAFT_PICK", {"slot": 1})
	if only(pick1, "DRAFT_PICKED").size() != 1 or world.cards.is_draft_open():
		return false
	var pp: Dictionary = pick1[0].payload
	if pp.slot != 1 or pp.card_id != offer_p.offers[1].card_id or pp.hand_index != 0 or pp.replaced_card_uid != 0 or pp.hand_size != 1:
		return false
	# Pull #2 + Skip vents <= 150 heat and adds +100 resonance!
	world.overload.heat = 220
	var open2 := send("DRAFT_OPEN")
	if open2[0].payload.pull_index != 2 or open2[0].payload.charges_left != 0:
		return false
	if open2[0].payload.odds_milli != {"WHITE": 500, "PURPLE": 380, "GOLD": 120}:
		return false
	var skip_ev := send("DRAFT_SKIP")
	if only(skip_ev, "DRAFT_SKIPPED").size() != 1 or world.cards.is_draft_open():
		return false
	var sp: Dictionary = skip_ev[0].payload
	if sp.vented_milli != 150 or sp.heat_after_milli != 70 or sp.resonance_gain_milli != 100 or sp.resonance_after_milli != 100:
		return false
	return rejected("DRAFT_OPEN", {}, "DRAFT_NO_CHARGES")


func test_hand_max_4_replace_cross_wave_persist_and_run_end_clear() -> bool:
	easy_waves()
	setup()
	advance()
	# W2: pick 2 cards -> hand size 2.
	send("START_WAVE")
	for _i in 2:
		send("DRAFT_OPEN")
		send("DRAFT_PICK", {"slot": 0})
	var win2 := step()
	if not only(win2, "CARD_HAND_CLEARED").is_empty() or world.cards.hand.size() != 2:
		return false
	send("PICK_REWARD", {"offer_index": 0})
	# W3: hand still 2, pick 2 more -> hand size 4!
	send("START_WAVE")
	if world.cards.hand.size() != 2 or world.cards.draft_charges_left != 2:
		return false
	for _i in 2:
		send("DRAFT_OPEN")
		send("DRAFT_PICK", {"slot": 0})
	if world.cards.hand.size() != 4:
		return false
	step()
	send("PICK_REWARD", {"offer_index": 0})
	# W4: hand full (4/4), must pass replace_hand_slot!
	send("START_WAVE")
	var old_card: Dictionary = world.cards.hand[2].duplicate()
	var offer: Dictionary = send("DRAFT_OPEN")[0].payload.offers[0]
	if not rejected("DRAFT_PICK", {"slot": 0}, "DRAFT_HAND_FULL"):
		return false
	if not rejected("DRAFT_PICK", {"slot": 0, "replace_hand_slot": -2}, "DRAFT_BAD_REPLACE_SLOT"):
		return false
	if not rejected("DRAFT_PICK", {"slot": 0, "replace_hand_slot": 4}, "DRAFT_BAD_REPLACE_SLOT"):
		return false
	var rep_ev := send("DRAFT_PICK", {"slot": 0, "replace_hand_slot": 2})
	var rp: Dictionary = rep_ev[0].payload
	if rp.hand_index != 2 or rp.replaced_card_uid != old_card.card_uid or rp.replaced_card_id != old_card.card_id or rp.hand_size != 4:
		return false
	if world.cards.hand[2].card_id != offer.card_id:
		return false
	step()
	send("PICK_REWARD", {"offer_index": 0})
	# Extraction resets draft charges to 2, and RUN_END emits EVT_CARD_HAND_CLEARED and clears hand/pity/resonance!
	world.cards.pity_counter = 2
	world.cards.resonance_milli = 150
	send("EXTRACT")
	if world.cards.draft_charges_left != 2 or world.cards.hand.size() != 4:
		return false
	var end_ev := step(400)
	var cleared := only(end_ev, "CARD_HAND_CLEARED")
	return cleared.size() == 1 and cleared[0].payload.reason == "RUN_END" and world.cards.hand.is_empty() and world.cards.pity_counter == 0 and world.cards.resonance_milli == 0


func test_odds_bands_resonance_spending_and_clamping() -> bool:
	easy_waves()
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 123})
	# Verify base wave bands W1-3, W4-6, W7+, and Extraction.
	var expected := {
		1: {"WHITE": 620, "PURPLE": 300, "GOLD": 80},
		4: {"WHITE": 420, "PURPLE": 400, "GOLD": 180},
		7: {"WHITE": 260, "PURPLE": 440, "GOLD": 300},
	}
	for w in expected:
		world.wave = w
		world.extraction_active = false
		if world.get_snapshot().draft_preview_odds != expected[w]:
			return false
	world.extraction_active = true
	if world.get_snapshot().draft_preview_odds != {"WHITE": 220, "PURPLE": 460, "GOLD": 320}:
		return false
	# Verify extraction Pull #2 + 300 resonance clamps WHITE at 0 and keeps sum == 1000!
	world.cards.draft_pulls_this_wave = 1
	world.cards.resonance_milli = 300
	var clamp_odds: Dictionary = world.get_snapshot().draft_preview_odds
	if clamp_odds.WHITE != 0 or clamp_odds.WHITE + clamp_odds.PURPLE + clamp_odds.GOLD != 1000 or clamp_odds.GOLD != 420 or clamp_odds.PURPLE != 580:
		return false
	# Verify partial resonance consumption (240 spends 200, leaves 40, shifts +60G/+80P from WHITE).
	world.extraction_active = false
	world.wave = 1
	send("START_WAVE")
	world.cards.resonance_milli = 240
	var ev: Dictionary = send("DRAFT_OPEN")[0].payload
	if ev.resonance_spent != 200 or world.cards.resonance_milli != 40:
		return false
	if ev.odds_milli != {"WHITE": 480, "PURPLE": 380, "GOLD": 140}:
		return false
	send("DRAFT_SKIP")
	# Resonance persists across waves & heat==0 does NOT charge resonance.
	if world.cards.resonance_milli != 140:
		return false
	world.overload.heat = 0
	step(10)
	return world.cards.resonance_milli == 140


func test_gold_pity_threshold_3_reset_and_100_drafts_unique() -> bool:
	data.waves.waves[0].spawns = [group(400010, 1000, 1)]
	# Force 0% natural Gold on W1 to test pity deterministically!
	data.cards.card_rules.rarity_odds_by_wave[0] = {"min_wave": 1, "max_wave": 3, "white_milli": 700, "purple_milli": 300, "gold_milli": 0}
	data.cards.card_rules.pull2_gold_shift_milli = 0
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 777})
	send("START_WAVE")
	# P1-7: Skipping a non-gold offer must NOT increment pity_counter or vent when heat < 100!
	world.overload.heat = 90
	var skip_only_ev: Dictionary = send("DRAFT_OPEN")[0].payload
	if skip_only_ev.pity_triggered or world.cards.pity_counter != 0:
		return false
	var no_vent: Dictionary = send("DRAFT_SKIP")[0].payload
	if no_vent.vented_milli != 0 or world.overload.heat != 90 or world.cards.pity_counter != 0:
		return false
	world.cards.resonance_milli = 0
	for i in 3:
		world.cards.draft_charges_left = 2
		world.cards.draft_pulls_this_wave = 0
		var ev: Dictionary = send("DRAFT_OPEN")[0].payload
		if ev.pity_triggered or ev.offers.any(func(o): return o.rarity == "GOLD"):
			return false
		send("DRAFT_PICK", {"slot": 0, "replace_hand_slot": -1 if world.cards.hand.size() < 4 else 0})
		if world.cards.pity_counter != i + 1:
			return false
		world.cards.resonance_milli = 0
	# 4th draft (pity_counter == 3): slot 2 MUST be GOLD, pity_triggered == true, counter resets to 0 on pick or skip!
	world.cards.draft_charges_left = 2
	world.cards.draft_pulls_this_wave = 0
	var pity_ev: Dictionary = send("DRAFT_OPEN")[0].payload
	if not pity_ev.pity_triggered or pity_ev.offers[2].rarity != "GOLD":
		return false
	send("DRAFT_SKIP")
	if world.cards.pity_counter != 0:
		return false
	# Natural Gold resets pity without pity_triggered!
	data.cards.card_rules.rarity_odds_by_wave[0] = {"min_wave": 1, "max_wave": 3, "white_milli": 0, "purple_milli": 0, "gold_milli": 1000}
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 778})
	send("START_WAVE")
	world.cards.pity_counter = 3
	var nat_ev: Dictionary = send("DRAFT_OPEN")[0].payload
	if nat_ev.pity_triggered:
		return false
	send("DRAFT_PICK", {"slot": 0})
	if world.cards.pity_counter != 0:
		return false
	# 100 random drafts with normal odds: every draft has 3 strictly unique card_ids!
	data = SimWorld.load_default_data()
	data.waves.waves[0].spawns = [group(400010, 1000, 1)]
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 9001})
	send("START_WAVE")
	for _k in 100:
		world.cards.draft_charges_left = 2
		var offers: Array = send("DRAFT_OPEN")[0].payload.offers
		var seen := {}
		for o in offers:
			if seen.has(o.card_id):
				return false
			seen[o.card_id] = true
		send("DRAFT_SKIP")
	return true
