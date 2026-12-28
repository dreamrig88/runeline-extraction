extends RefCounted
## Pure fixed-point M9 Pre-Dive Armory & Extraction Loadout engine.
const ARMORY_SEED := 0x41524D4F52595F39
const BUY := "CMD_LOADOUT_BUY"
const REROLL := "CMD_LOADOUT_REROLL"
const EQUIP := "CMD_LOADOUT_EQUIP"
const UNEQUIP := "CMD_LOADOUT_UNEQUIP"
const INSURE := "CMD_LOADOUT_INSURE"
const SELL := "CMD_LOADOUT_SELL"

var rng := SimRng.new()
var next_stash_uid := 1
var shelf_cycle := 1
var rerolls_this_cycle := 0
var shelf := []
var stash := []
var carried := []
var initial_loadout := []

var _rules := {}
var _catalog := {}
var _sorted_ids := []
var _has_replay_override := false
var _replay_override := []


func init_data(loadout_table: Dictionary) -> void:
	_rules = loadout_table.get("loadout_rules", {})
	_catalog.clear()
	_sorted_ids.clear()
	for spec in loadout_table.get("catalog", []):
		_catalog[spec.id] = spec
		if not spec.get("deprecated", false):
			_sorted_ids.append(spec.id)
	_sorted_ids.sort()
	reset_default()


func reset_default() -> void:
	rng.state = SimRng.splitmix64(ARMORY_SEED)
	next_stash_uid = 1
	shelf_cycle = 1
	rerolls_this_cycle = 0
	stash.clear()
	clear_run()
	shelf.clear()
	if not _rules.is_empty():
		_roll_shelf()


func clear_run() -> void:
	carried.clear()
	initial_loadout.clear()
	_has_replay_override = false
	_replay_override.clear()


func set_replay_loadout(entries: Array) -> void:
	_has_replay_override = true
	_replay_override = entries.duplicate(true)


func has_carried_cards() -> bool:
	for entry in carried:
		if entry.item_kind == "CARD":
			return true
	return false


func _stash_stats() -> Dictionary:
	var budget := 0
	var cards_cnt := 0
	var ins_cnt := 0
	var ins_uid := 0
	for item in stash:
		if item.insured:
			ins_cnt += 1
			if ins_uid == 0:
				ins_uid = item.stash_uid
		if item.equipped:
			var spec: Dictionary = _catalog[item.catalog_id]
			budget += spec.budget_cost
			if spec.item_kind == "CARD":
				cards_cnt += 1
	return {"budget": budget, "cards": cards_cnt, "insured": ins_cnt, "insured_uid": ins_uid}


func _sorted_stash() -> Array:
	var out := stash.duplicate()
	out.sort_custom(func(a, b): return a.stash_uid < b.stash_uid)
	return out


func budget_max(world: RefCounted) -> int:
	return 0 if _rules.is_empty() else _rules.budget_by_grid_level.get(str(world.meta_grid_level), 3)


func _milli(price: int, key: String) -> int:
	return price * _rules[key] / GridDag.SCALE


func _maint_of(spec: Dictionary) -> int:
	return _milli(spec.price, "maintenance_fee_milli") if spec.item_kind == "MODULE" else 0


func _stash_index(uid: int) -> int:
	for i in stash.size():
		if stash[i].stash_uid == uid:
			return i
	return -1


func _can_equip(world: RefCounted, spec: Dictionary) -> bool:
	var st := _stash_stats()
	if st.budget + spec.budget_cost > budget_max(world):
		return false
	return spec.item_kind != "CARD" or st.cards + 1 <= _rules.max_equipped_cards


func _roll_shelf() -> void:
	shelf.clear()
	var chosen := {}
	for slot_cfg in _rules.shelf_slots:
		var pool := []
		for cid in _sorted_ids:
			if chosen.has(cid):
				continue
			var spec: Dictionary = _catalog[cid]
			if spec.rarity == slot_cfg.rarity and (slot_cfg.kind_filter == "ANY" or spec.item_kind == slot_cfg.kind_filter):
				pool.append(cid)
		var picked: int = pool[rng.next_range_int(0, pool.size() - 1)]
		chosen[picked] = true
		shelf.append({"slot_index": slot_cfg.slot_index, "catalog_id": picked, "sold": false})


func _shelf_view(world: RefCounted) -> Array:
	var best: int = world.stats.highest_wave_cleared
	var out := []
	for slot in shelf:
		var spec: Dictionary = _catalog[slot.catalog_id]
		out.append({"slot_index": slot.slot_index, "catalog_id": spec.id, "item_kind": spec.item_kind,
			"template_id": spec.template_id, "rarity": spec.rarity, "price": spec.price,
			"budget_cost": spec.budget_cost, "unlock_best_wave": spec.unlock_best_wave,
			"locked": best < spec.unlock_best_wave, "sold": slot.sold})
	return out


func validate(world: RefCounted, kind: String, p: Dictionary) -> String:
	if _rules.is_empty():
		return "INVALID_PAYLOAD"
	match kind:
		BUY:
			if not p.get("slot_index") is int or p.slot_index < 0 or p.slot_index >= shelf.size():
				return "INVALID_PAYLOAD"
			if p.has("auto_equip") and not p.get("auto_equip") is bool:
				return "INVALID_PAYLOAD"
			var slot: Dictionary = shelf[p.slot_index]
			var spec: Dictionary = _catalog[slot.catalog_id]
			if world.stats.highest_wave_cleared < spec.unlock_best_wave:
				return "LOADOUT_TIER_LOCKED"
			if slot.sold:
				return "LOADOUT_SOLD_OUT"
			if stash.size() >= _rules.stash_max:
				return "LOADOUT_STASH_FULL"
			if world.currency_essence < spec.price:
				return "LOADOUT_NO_FUNDS"
		REROLL:
			if rerolls_this_cycle >= _rules.max_rerolls_per_cycle:
				return "LOADOUT_REROLL_UNAVAILABLE"
			if world.currency_essence < _rules.reroll_cost:
				return "LOADOUT_NO_FUNDS"
		EQUIP, UNEQUIP, SELL:
			if not p.get("stash_uid") is int or p.stash_uid < 1:
				return "INVALID_PAYLOAD"
			var idx := _stash_index(p.stash_uid)
			if idx < 0:
				return "LOADOUT_BAD_ITEM"
			var item: Dictionary = stash[idx]
			if kind == EQUIP:
				if item.equipped:
					return "LOADOUT_ALREADY_EQUIPPED"
				if not _can_equip(world, _catalog[item.catalog_id]):
					return "LOADOUT_BUDGET_EXCEEDED"
			elif kind == UNEQUIP and not item.equipped:
				return "LOADOUT_NOT_EQUIPPED"
		INSURE:
			if not p.get("stash_uid") is int or p.stash_uid < 1 or not p.get("insured") is bool:
				return "INVALID_PAYLOAD"
			var idx := _stash_index(p.stash_uid)
			if idx < 0:
				return "LOADOUT_BAD_ITEM"
			var item: Dictionary = stash[idx]
			if not item.equipped:
				return "LOADOUT_NOT_EQUIPPED"
			if p.insured:
				if _stash_stats().insured >= _rules.max_insured:
					return "LOADOUT_INSURE_LIMIT"
				if world.currency_essence < _milli(_catalog[item.catalog_id].price, "insurance_premium_milli"):
					return "LOADOUT_NO_FUNDS"
		_:
			return "INVALID_PAYLOAD"
	return ""


func execute(world: RefCounted, kind: String, p: Dictionary, events: Array) -> void:
	match kind:
		BUY:
			var slot: Dictionary = shelf[p.slot_index]
			var spec: Dictionary = _catalog[slot.catalog_id]
			world.currency_essence -= spec.price
			slot.sold = true
			var did_equip: bool = p.get("auto_equip", true) and _can_equip(world, spec)
			var uid := next_stash_uid
			next_stash_uid += 1
			stash.append({"stash_uid": uid, "catalog_id": spec.id, "equipped": did_equip, "insured": false})
			events.append(world._event("EVT_LOADOUT_BOUGHT", {
				"slot_index": p.slot_index, "stash_uid": uid, "catalog_id": spec.id,
				"item_kind": spec.item_kind, "template_id": spec.template_id, "rarity": spec.rarity,
				"price_paid": spec.price, "budget_cost": spec.budget_cost,
				"auto_equipped": did_equip, "remaining_currency": world.currency_essence}))
		REROLL:
			world.currency_essence -= _rules.reroll_cost
			rerolls_this_cycle += 1
			_roll_shelf()
			events.append(world._event("EVT_LOADOUT_REROLLED", {
				"cost_paid": _rules.reroll_cost,
				"rerolls_left": _rules.max_rerolls_per_cycle - rerolls_this_cycle,
				"shelf_cycle": shelf_cycle, "shelf": _shelf_view(world),
				"remaining_currency": world.currency_essence}))
		EQUIP:
			var item: Dictionary = stash[_stash_index(p.stash_uid)]
			var spec: Dictionary = _catalog[item.catalog_id]
			item.equipped = true
			events.append(world._event("EVT_LOADOUT_EQUIPPED", {
				"stash_uid": item.stash_uid, "catalog_id": spec.id, "item_kind": spec.item_kind,
				"template_id": spec.template_id, "budget_used": _stash_stats().budget, "budget_max": budget_max(world)}))
		UNEQUIP:
			var item: Dictionary = stash[_stash_index(p.stash_uid)]
			var cleared_ins: bool = item.insured
			item.equipped = false
			item.insured = false
			events.append(world._event("EVT_LOADOUT_UNEQUIPPED", {
				"stash_uid": item.stash_uid, "catalog_id": item.catalog_id,
				"cleared_insurance": cleared_ins, "budget_used": _stash_stats().budget, "budget_max": budget_max(world)}))
		INSURE:
			var item: Dictionary = stash[_stash_index(p.stash_uid)]
			var spec: Dictionary = _catalog[item.catalog_id]
			var want: bool = p.insured
			var prem := _milli(spec.price, "insurance_premium_milli") if want else 0
			var refund := _milli(spec.price, "insurance_refund_milli") if want else 0
			if want:
				world.currency_essence -= prem
			item.insured = want
			events.append(world._event("EVT_LOADOUT_INSURED", {
				"stash_uid": item.stash_uid, "catalog_id": spec.id, "insured": want,
				"premium_paid": prem, "refund_value": refund, "remaining_currency": world.currency_essence}))
		SELL:
			var item: Dictionary = stash.pop_at(_stash_index(p.stash_uid))
			var spec: Dictionary = _catalog[item.catalog_id]
			var refund := _milli(spec.price, "sellback_milli")
			world.currency_essence = mini(world._currency.max_cap, world.currency_essence + refund)
			events.append(world._event("EVT_LOADOUT_SOLD", {
				"stash_uid": item.stash_uid, "catalog_id": spec.id, "was_equipped": item.equipped,
				"refund_earned": refund, "remaining_currency": world.currency_essence}))


func on_start_run(world: RefCounted) -> void:
	initial_loadout.clear()
	carried.clear()
	var source := []
	if _has_replay_override:
		source = _replay_override.duplicate(true)
		_has_replay_override = false
		_replay_override.clear()
	else:
		for item in stash:
			if item.equipped:
				source.append({"stash_uid": item.stash_uid, "catalog_id": item.catalog_id, "insured": item.insured})
	source.sort_custom(func(a, b): return a.stash_uid < b.stash_uid)
	for entry in source:
		if not _catalog.has(entry.catalog_id):
			continue
		var spec: Dictionary = _catalog[entry.catalog_id]
		initial_loadout.append({"stash_uid": entry.stash_uid, "catalog_id": spec.id, "insured": entry.insured})
		carried.append({"stash_uid": entry.stash_uid, "catalog_id": spec.id, "item_kind": spec.item_kind,
			"template_id": spec.template_id, "rarity": spec.rarity, "price": spec.price,
			"budget_cost": spec.budget_cost, "insured": entry.insured, "consumed": false})
		if spec.item_kind == "MODULE":
			world._grant("MODULE", spec.template_id, entry.stash_uid, entry.insured)
		elif spec.item_kind == "CARD":
			world.cards.add_carried_card(spec.template_id, entry.stash_uid, entry.insured)


func mark_consumed(uid: int) -> void:
	for entry in carried:
		if entry.stash_uid == uid:
			entry.consumed = true
			return


func _settlement_base(c: Dictionary) -> Dictionary:
	return {"stash_uid": c.stash_uid, "catalog_id": c.catalog_id, "item_kind": c.item_kind,
		"template_id": c.template_id, "rarity": c.rarity, "price": c.price}


func settle_run(world: RefCounted, outcome: String, relic_payout: int, events: Array) -> Dictionary:
	var failed := outcome == "FAILED_VAULT_ONLY"
	var returned := []
	var consumed := []
	var lost := []
	var insured_refunds := []
	var raw_maint := 0
	var refund_total := 0
	for c in carried:
		var row := _settlement_base(c)
		if failed:
			row.insured = c.insured
			row.consumed = c.consumed
			lost.append(row)
			if c.insured and not c.consumed:
				var refund := _milli(c.price, "insurance_refund_milli")
				refund_total += refund
				var r_row := _settlement_base(c)
				r_row.refund = refund
				insured_refunds.append(r_row)
		elif c.item_kind == "CARD" and c.consumed:
			consumed.append(row)
		else:
			var fee := _maint_of(_catalog[c.catalog_id])
			raw_maint += fee
			row.maintenance_fee = fee
			returned.append(row)
	var maint := 0 if failed else mini(relic_payout, raw_maint)
	var settlement := {
		"outcome": outcome, "carried_count": carried.size(), "relic_payout": relic_payout,
		"returned": returned, "consumed": consumed, "lost": lost, "insured_refunds": insured_refunds,
		"raw_maintenance_fee": raw_maint, "maintenance_fee": maint,
		"insured_refund_total": refund_total, "net_essence_delta": refund_total if failed else -maint}
	events.append(world._event("EVT_LOADOUT_SETTLED", settlement.duplicate(true)))
	return settlement


func on_confirm_summary(settlement: Dictionary) -> void:
	var remove_uids := {}
	for entry in settlement.get("consumed", []):
		remove_uids[entry.stash_uid] = true
	for entry in settlement.get("lost", []):
		remove_uids[entry.stash_uid] = true
	var returned_uids := {}
	for entry in settlement.get("returned", []):
		returned_uids[entry.stash_uid] = true
	var kept := []
	for item in stash:
		if remove_uids.has(item.stash_uid):
			continue
		if returned_uids.has(item.stash_uid):
			item.insured = false
			item.equipped = true
		kept.append(item)
	stash = kept
	clear_run()
	if not _rules.is_empty():
		shelf_cycle += 1
		rerolls_this_cycle = 0
		_roll_shelf()


func serialize() -> Dictionary:
	var s_out := []
	for slot in shelf:
		s_out.append({"slot_index": slot.slot_index, "catalog_id": slot.catalog_id, "sold": slot.sold})
	var t_out := []
	for item in _sorted_stash():
		t_out.append({"stash_uid": item.stash_uid, "catalog_id": item.catalog_id,
			"equipped": item.equipped, "insured": item.insured})
	return {"armory_rng_state": str(rng.state), "next_stash_uid": next_stash_uid,
		"shelf_cycle": shelf_cycle, "rerolls_this_cycle": rerolls_this_cycle,
		"shelf": s_out, "stash": t_out}


func deserialize(saved: Dictionary) -> void:
	rng.state = int(saved.armory_rng_state)
	next_stash_uid = saved.next_stash_uid
	shelf_cycle = saved.shelf_cycle
	rerolls_this_cycle = saved.rerolls_this_cycle
	shelf.clear()
	for slot in saved.shelf:
		shelf.append({"slot_index": slot.slot_index, "catalog_id": slot.catalog_id, "sold": slot.sold})
	stash.clear()
	for item in saved.stash:
		stash.append({"stash_uid": item.stash_uid, "catalog_id": item.catalog_id,
			"equipped": item.equipped, "insured": item.insured})
	stash.sort_custom(func(a, b): return a.stash_uid < b.stash_uid)
	clear_run()


func hash_tail() -> String:
	var s_sorted := shelf.duplicate()
	s_sorted.sort_custom(func(a, b): return a.slot_index < b.slot_index)
	var s_parts := PackedStringArray()
	for slot in s_sorted:
		s_parts.append("%d.%d.%d" % [slot.slot_index, slot.catalog_id, int(slot.sold)])
	var t_parts := PackedStringArray()
	for item in _sorted_stash():
		t_parts.append("%d.%d.%d.%d" % [item.stash_uid, item.catalog_id, int(item.equipped), int(item.insured)])
	var c_sorted := carried.duplicate()
	c_sorted.sort_custom(func(a, b): return a.stash_uid < b.stash_uid)
	var c_parts := PackedStringArray()
	for entry in c_sorted:
		c_parts.append("%d.%d.%d.%d" % [entry.stash_uid, entry.catalog_id, int(entry.insured), int(entry.consumed)])
	return "|M9:%d:%d:%d:%d:S:%s:T:%s:C:%s" % [rng.state, next_stash_uid, shelf_cycle, rerolls_this_cycle,
		",".join(s_parts), ",".join(t_parts), ",".join(c_parts)]


func snapshot_fields(world: RefCounted) -> Dictionary:
	if _rules.is_empty():
		return {}
	var best: int = world.stats.highest_wave_cleared
	var unlock_map: Dictionary = _rules.unlock_best_wave_by_rarity.duplicate()
	var tier_unlocked := {}
	for tier in unlock_map:
		tier_unlocked[tier] = best >= unlock_map[tier]
	var st := _stash_stats()
	var stash_view := []
	for item in _sorted_stash():
		var spec: Dictionary = _catalog[item.catalog_id]
		stash_view.append({"stash_uid": item.stash_uid, "catalog_id": spec.id, "item_kind": spec.item_kind,
			"template_id": spec.template_id, "rarity": spec.rarity, "price": spec.price,
			"budget_cost": spec.budget_cost, "equipped": item.equipped, "insured": item.insured,
			"insurance_premium": _milli(spec.price, "insurance_premium_milli"),
			"insurance_refund": _milli(spec.price, "insurance_refund_milli"),
			"maintenance_fee": _maint_of(spec), "sell_value": _milli(spec.price, "sellback_milli")})
	var carried_view := []
	for entry in carried:
		carried_view.append(entry.duplicate())
	return {"budget_used": st.budget, "budget_max": budget_max(world),
		"equipped_cards": st.cards, "max_equipped_cards": _rules.max_equipped_cards,
		"stash_max": _rules.stash_max, "insured_uid": st.insured_uid, "max_insured": _rules.max_insured,
		"reroll_cost": _rules.reroll_cost, "rerolls_left": _rules.max_rerolls_per_cycle - rerolls_this_cycle,
		"max_rerolls_per_cycle": _rules.max_rerolls_per_cycle, "shelf_cycle": shelf_cycle,
		"unlock_best_wave": unlock_map, "tier_unlocked": tier_unlocked,
		"shelf": _shelf_view(world), "stash": stash_view, "carried": carried_view}
