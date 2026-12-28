extends RefCounted
## Pure M7 3-of-1 directive draft engine (odds, pull #2 shift, resonance, gold pity).


static func build_pools(cards_list: Array) -> Dictionary:
	var pools := {"WHITE": [], "PURPLE": [], "GOLD": []}
	for spec in cards_list:
		if not spec.get("deprecated", false) and pools.has(spec.rarity):
			pools[spec.rarity].append(spec.id)
	for tier in pools:
		pools[tier].sort()
	return pools


static func base_odds(rules: Dictionary, wave: int, extraction: bool) -> Dictionary:
	if rules.is_empty():
		return {"WHITE": 1000, "PURPLE": 0, "GOLD": 0}
	if extraction:
		var ex: Dictionary = rules.extraction_rarity_odds
		return {"WHITE": ex.white_milli, "PURPLE": ex.purple_milli, "GOLD": ex.gold_milli}
	var bands: Array = rules.rarity_odds_by_wave
	var picked: Dictionary = bands[0] if wave < bands[0].min_wave else bands.back()
	for band in bands:
		if wave >= band.min_wave and wave <= band.max_wave:
			picked = band
			break
	return {"WHITE": picked.white_milli, "PURPLE": picked.purple_milli, "GOLD": picked.gold_milli}


static func compute_odds(rules: Dictionary, wave: int, extraction: bool, pulls_done: int, resonance: int) -> Dictionary:
	var o := base_odds(rules, wave, extraction)
	var w: int = o.WHITE
	var p: int = o.PURPLE
	var g: int = o.GOLD
	if pulls_done >= 1:
		var dg := mini(w, rules.pull2_gold_shift_milli)
		w -= dg
		g += dg
		var dp := mini(w, rules.pull2_purple_shift_milli)
		w -= dp
		p += dp
	var step: int = rules.get("resonance_step_milli", 100)
	var steps: int = resonance / step if step > 0 else 0
	for _i in steps:
		var rg := mini(w, rules.resonance_gold_shift_milli)
		w -= rg
		g += rg
		var rp := mini(w, rules.resonance_purple_shift_milli)
		w -= rp
		p += rp
	return {"odds": {"WHITE": w, "PURPLE": p, "GOLD": g}, "spent": steps * step}


static func validate_open(cards: RefCounted) -> String:
	if not cards.unlocked:
		return "CARD_LOCKED"
	if cards.is_draft_open():
		return "DRAFT_ACTIVE"
	if cards.draft_charges_left <= 0:
		return "DRAFT_NO_CHARGES"
	return ""


static func validate_pick(cards: RefCounted, p: Dictionary) -> String:
	if not p.get("slot") is int:
		return "INVALID_PAYLOAD"
	if p.has("replace_hand_slot") and not p.get("replace_hand_slot") is int:
		return "INVALID_PAYLOAD"
	if not cards.is_draft_open():
		return "DRAFT_NOT_OPEN"
	var slot: int = p.slot
	if slot < 0 or slot >= cards.draft_offer.size():
		return "DRAFT_BAD_SLOT"
	var rep: int = p.get("replace_hand_slot", -1)
	var cap: int = cards._rules.hand_max
	if cards.hand.size() >= cap:
		if rep == -1:
			return "DRAFT_HAND_FULL"
		if rep < 0 or rep >= cards.hand.size():
			return "DRAFT_BAD_REPLACE_SLOT"
	elif rep != -1 and (rep < 0 or rep >= cards.hand.size()):
		return "DRAFT_BAD_REPLACE_SLOT"
	return ""


static func validate_skip(cards: RefCounted) -> String:
	if not cards.is_draft_open():
		return "DRAFT_NOT_OPEN"
	return ""


static func _eligible_pool(cards: RefCounted, tier: String, extraction: bool, chosen: Array) -> Array:
	var out := []
	for cid in cards._pools.get(tier, []):
		if cid in chosen:
			continue
		if extraction and not cards._specs[cid].finale_allowed:
			continue
		out.append(cid)
	if not out.is_empty():
		return out
	for fallback_tier in cards._rules.rarity_tiers:
		for cid in cards._pools.get(fallback_tier, []):
			if cid not in chosen and (not extraction or cards._specs[cid].finale_allowed):
				out.append(cid)
	return out if not out.is_empty() else cards._pools.get(tier, []).duplicate()


static func open(cards: RefCounted, world: RefCounted, events: Array) -> void:
	var rules: Dictionary = cards._rules
	var calc := compute_odds(rules, world.wave, world.extraction_active, cards.draft_pulls_this_wave, cards.resonance_milli)
	var odds: Dictionary = calc.odds
	var spent: int = calc.spent
	cards.resonance_milli -= spent
	cards.draft_charges_left -= 1
	cards.draft_pulls_this_wave += 1
	var count: int = rules.draft_offers_count
	var chosen := []
	var offers := []
	var has_gold := false
	var pity_triggered := false
	for slot in count:
		var tier: String
		if slot == count - 1 and not has_gold and cards.pity_counter >= rules.gold_pity_threshold:
			tier = "GOLD"
			pity_triggered = true
		else:
			var roll: int = cards.card_rng.next_milli()
			if roll < odds.WHITE:
				tier = "WHITE"
			elif roll < odds.WHITE + odds.PURPLE:
				tier = "PURPLE"
			else:
				tier = "GOLD"
		var pool := _eligible_pool(cards, tier, world.extraction_active, chosen)
		var cid: int = pool[cards.card_rng.next_range_int(0, pool.size() - 1)]
		var actual_rarity: String = cards._specs[cid].rarity
		if actual_rarity == "GOLD":
			has_gold = true
		chosen.append(cid)
		offers.append({"slot": slot, "card_id": cid, "rarity": actual_rarity})
	cards.draft_offer = offers
	events.append(world._event("EVT_DRAFT_OFFERED", {
		"wave": world.wave, "extraction": world.extraction_active,
		"pull_index": cards.draft_pulls_this_wave, "charges_left": cards.draft_charges_left,
		"pity_triggered": pity_triggered, "resonance_spent": spent,
		"odds_milli": odds.duplicate(), "offers": offers.duplicate(true)}))


static func pick(cards: RefCounted, world: RefCounted, p: Dictionary, events: Array) -> void:
	var slot: int = p.slot
	var offer: Dictionary = cards.draft_offer[slot]
	var card := {"card_uid": cards.next_uid, "card_id": offer.card_id, "loadout_uid": 0, "loadout_insured": false}
	cards.next_uid += 1
	var rep: int = p.get("replace_hand_slot", -1)
	var hand_index: int
	var replaced_uid := 0
	var replaced_id := 0
	if rep >= 0:
		var old: Dictionary = cards.hand[rep]
		replaced_uid = old.card_uid
		replaced_id = old.card_id
		var luid: int = old.get("loadout_uid", 0)
		if luid > 0:
			world.armory.mark_consumed(luid)
		cards.hand[rep] = card
		hand_index = rep
	else:
		hand_index = cards.hand.size()
		cards.hand.append(card)
	var had_gold: bool = cards.draft_offer.any(func(o): return o.rarity == "GOLD")
	cards.pity_counter = 0 if had_gold else cards.pity_counter + 1
	cards.draft_offer.clear()
	events.append(world._event("EVT_DRAFT_PICKED", {
		"slot": slot, "card_uid": card.card_uid, "card_id": card.card_id,
		"rarity": offer.rarity, "hand_index": hand_index,
		"replaced_card_uid": replaced_uid, "replaced_card_id": replaced_id,
		"hand_size": cards.hand.size()}))


static func skip(cards: RefCounted, world: RefCounted, events: Array) -> void:
	var rules: Dictionary = cards._rules
	var vented := 0
	if not cards.is_heat_locked() and world.overload.heat >= 100:
		vented = mini(world.overload.heat, rules.skip_vent_milli)
		world.overload.heat -= vented
	var had_gold: bool = cards.draft_offer.any(func(o): return o.rarity == "GOLD")
	if had_gold:
		cards.pity_counter = 0
	var before_res: int = cards.resonance_milli
	cards.resonance_milli = mini(rules.resonance_cap_milli, before_res + rules.skip_resonance_milli)
	var gain: int = cards.resonance_milli - before_res
	cards.draft_offer.clear()
	events.append(world._event("EVT_DRAFT_SKIPPED", {
		"vented_milli": vented, "heat_after_milli": world.overload.heat,
		"resonance_gain_milli": gain, "resonance_after_milli": cards.resonance_milli}))
