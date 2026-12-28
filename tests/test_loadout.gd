extends "res://tests/sim_case.gd"


func _sign_save(save: Dictionary) -> void:
	save.erase("checksum")
	save.checksum = SimWorld._fnv1a64(JSON.stringify(save, "", true))


func _put_stash(catalog_id: int, equipped := false, insured := false) -> int:
	var uid: int = world.armory.next_stash_uid
	world.armory.next_stash_uid += 1
	world.armory.stash.append({"stash_uid": uid, "catalog_id": catalog_id, "equipped": equipped, "insured": insured})
	return uid


func _shelf_valid(shelf: Array) -> bool:
	var cfg: Array = data.loadout.loadout_rules.shelf_slots
	if shelf.size() != cfg.size():
		return false
	var seen := {}
	for i in cfg.size():
		var s: Dictionary = shelf[i]
		if s.slot_index != i or seen.has(s.catalog_id) or s.rarity != cfg[i].rarity:
			return false
		if cfg[i].kind_filter != "ANY" and s.item_kind != cfg[i].kind_filter:
			return false
		seen[s.catalog_id] = true
	return true


func test_shelf_composition_no_dup_and_progression_locks() -> bool:
	setup(false)
	var arm: Dictionary = world.get_snapshot().armory
	if arm.shelf_cycle != 1 or arm.rerolls_left != 5 or arm.max_rerolls_per_cycle != 5 or arm.reroll_cost != 60:
		return false
	if not _shelf_valid(arm.shelf) or arm.tier_unlocked != {"WHITE": true, "PURPLE": false, "GOLD": false}:
		return false
	if arm.shelf[0].locked or arm.shelf[1].locked or arm.shelf[2].locked or not arm.shelf[3].locked or not arm.shelf[4].locked or not arm.shelf[5].locked:
		return false
	world.currency_essence = 10000
	for slot_idx in [3, 4, 5]:
		if not rejected("LOADOUT_BUY", {"slot_index": slot_idx}, "LOADOUT_TIER_LOCKED"):
			return false
	world.stats.highest_wave_cleared = 2
	arm = world.get_snapshot().armory
	if arm.tier_unlocked != {"WHITE": true, "PURPLE": true, "GOLD": false} or arm.shelf[3].locked or arm.shelf[4].locked or not arm.shelf[5].locked:
		return false
	if not rejected("LOADOUT_BUY", {"slot_index": 5}, "LOADOUT_TIER_LOCKED"):
		return false
	var buy_p := send("LOADOUT_BUY", {"slot_index": 3})
	if buy_p[0].type != "EVT_LOADOUT_BOUGHT" or buy_p[0].payload.rarity != "PURPLE":
		return false
	world.stats.highest_wave_cleared = 5
	arm = world.get_snapshot().armory
	if not arm.tier_unlocked.GOLD or arm.shelf[5].locked:
		return false
	var buy_g := send("LOADOUT_BUY", {"slot_index": 5, "auto_equip": false})
	if buy_g[0].type != "EVT_LOADOUT_BOUGHT" or buy_g[0].payload.rarity != "GOLD" or buy_g[0].payload.auto_equipped:
		return false
	var c_rng := world.combat_rng.state
	var l_rng := world.loot_rng.state
	var d_rng := world.cards.card_rng.state
	for _i in 50:
		world.armory.rerolls_this_cycle = 0
		world.currency_essence = 1000
		var ev := send("LOADOUT_REROLL")
		if ev[0].type != "EVT_LOADOUT_REROLLED" or not _shelf_valid(ev[0].payload.shelf):
			return false
	return world.combat_rng.state == c_rng and world.loot_rng.state == l_rng and world.cards.card_rng.state == d_rng


func test_buy_reroll_caps_funds_and_stash_full() -> bool:
	setup(false)
	for bad in [{}, {"slot_index": -1}, {"slot_index": 6}, {"slot_index": "0"}, {"slot_index": 0, "auto_equip": "no"}]:
		if not rejected("LOADOUT_BUY", bad, "INVALID_PAYLOAD"):
			return false
	world.currency_essence = 59
	if not rejected("LOADOUT_BUY", {"slot_index": 0}, "LOADOUT_NO_FUNDS") or not rejected("LOADOUT_REROLL", {}, "LOADOUT_NO_FUNDS"):
		return false
	var price0: int = world.get_snapshot().armory.shelf[0].price
	world.currency_essence = price0 + 500
	var b0 := send("LOADOUT_BUY", {"slot_index": 0})
	if b0[0].type != "EVT_LOADOUT_BOUGHT" or not b0[0].payload.auto_equipped or world.currency_essence != 500:
		return false
	if not rejected("LOADOUT_BUY", {"slot_index": 0}, "LOADOUT_SOLD_OUT"):
		return false
	for i in 5:
		var rr := send("LOADOUT_REROLL")
		if rr[0].type != "EVT_LOADOUT_REROLLED" or rr[0].payload.rerolls_left != 4 - i or rr[0].payload.shelf_cycle != 1:
			return false
	if world.currency_essence != 200 or not rejected("LOADOUT_REROLL", {}, "LOADOUT_REROLL_UNAVAILABLE"):
		return false
	while world.armory.stash.size() < 16:
		_put_stash(800101, false, false)
	world.currency_essence = 1000
	if not rejected("LOADOUT_BUY", {"slot_index": 0}, "LOADOUT_STASH_FULL"):
		return false
	send("START_RUN", {"run_seed": 7})
	for cmd in ["LOADOUT_BUY", "LOADOUT_REROLL", "LOADOUT_EQUIP", "LOADOUT_UNEQUIP", "LOADOUT_INSURE", "LOADOUT_SELL"]:
		if not rejected(cmd, {"slot_index": 0, "stash_uid": 1, "insured": true}, "INVALID_PHASE"):
			return false
	return true


func test_budget_points_grid_scaling_and_max_equipped_cards() -> bool:
	setup(false)
	for lv in [0, 1, 2, 3]:
		world.meta_grid_level = lv
		if world.get_snapshot().armory.budget_max != [3, 4, 5, 6][lv]:
			return false
	world.meta_grid_level = 3
	var g1 := _put_stash(800113)
	var g2 := _put_stash(800114)
	var p1 := _put_stash(800107)
	if not rejected("LOADOUT_EQUIP", {"stash_uid": 999}, "LOADOUT_BAD_ITEM"):
		return false
	var eq1 := send("LOADOUT_EQUIP", {"stash_uid": g1})
	if eq1[0].type != "EVT_LOADOUT_EQUIPPED" or eq1[0].payload.budget_used != 3 or eq1[0].payload.budget_max != 6:
		return false
	if not rejected("LOADOUT_EQUIP", {"stash_uid": g1}, "LOADOUT_ALREADY_EQUIPPED"):
		return false
	if send("LOADOUT_EQUIP", {"stash_uid": g2})[0].payload.budget_used != 6:
		return false
	if not rejected("LOADOUT_EQUIP", {"stash_uid": p1}, "LOADOUT_BUDGET_EXCEEDED"):
		return false
	world.currency_essence = 1000
	var b_full := send("LOADOUT_BUY", {"slot_index": 0, "auto_equip": true})
	if b_full[0].type != "EVT_LOADOUT_BOUGHT" or b_full[0].payload.auto_equipped:
		return false
	send("LOADOUT_UNEQUIP", {"stash_uid": g1})
	send("LOADOUT_UNEQUIP", {"stash_uid": g2})
	var c_uids := []
	for cid in [800201, 800202, 800203, 800204, 800205]:
		c_uids.append(_put_stash(cid))
	for i in 4:
		if send("LOADOUT_EQUIP", {"stash_uid": c_uids[i]})[0].type != "EVT_LOADOUT_EQUIPPED":
			return false
	if world.get_snapshot().armory.equipped_cards != 4 or not rejected("LOADOUT_EQUIP", {"stash_uid": c_uids[4]}, "LOADOUT_BUDGET_EXCEEDED"):
		return false
	var w_mod := _put_stash(800101)
	return send("LOADOUT_EQUIP", {"stash_uid": w_mod})[0].payload.budget_used == 5


func test_insure_unequip_sellback_and_limits() -> bool:
	setup(false)
	world.meta_grid_level = 2
	var u1 := _put_stash(800107, false, false) # price=600 -> prem=72, refund=420, sell=300
	var u2 := _put_stash(800201, true, false)  # price=70 -> prem=8, refund=49, sell=35
	if not rejected("LOADOUT_UNEQUIP", {"stash_uid": u1}, "LOADOUT_NOT_EQUIPPED") or not rejected("LOADOUT_INSURE", {"stash_uid": u1, "insured": true}, "LOADOUT_NOT_EQUIPPED"):
		return false
	if not rejected("LOADOUT_INSURE", {"stash_uid": 999, "insured": true}, "LOADOUT_BAD_ITEM"):
		return false
	send("LOADOUT_EQUIP", {"stash_uid": u1})
	world.currency_essence = 71
	if not rejected("LOADOUT_INSURE", {"stash_uid": u1, "insured": true}, "LOADOUT_NO_FUNDS"):
		return false
	world.currency_essence = 200
	var ins1 := send("LOADOUT_INSURE", {"stash_uid": u1, "insured": true})
	if ins1[0].type != "EVT_LOADOUT_INSURED" or ins1[0].payload.premium_paid != 72 or ins1[0].payload.refund_value != 420 or world.currency_essence != 128:
		return false
	if not rejected("LOADOUT_INSURE", {"stash_uid": u2, "insured": true}, "LOADOUT_INSURE_LIMIT") or not rejected("LOADOUT_INSURE", {"stash_uid": u1, "insured": true}, "LOADOUT_INSURE_LIMIT"):
		return false
	var unins := send("LOADOUT_INSURE", {"stash_uid": u1, "insured": false})
	if unins[0].payload.insured or unins[0].payload.premium_paid != 0 or world.currency_essence != 128:
		return false
	send("LOADOUT_INSURE", {"stash_uid": u2, "insured": true})
	if world.currency_essence != 120 or world.get_snapshot().armory.insured_uid != u2:
		return false
	var uneq := send("LOADOUT_UNEQUIP", {"stash_uid": u2})
	if not uneq[0].payload.cleared_insurance or world.currency_essence != 120 or world.get_snapshot().armory.insured_uid != 0:
		return false
	world.currency_essence = 72
	send("LOADOUT_INSURE", {"stash_uid": u1, "insured": true})
	var sold := send("LOADOUT_SELL", {"stash_uid": u1})
	if sold[0].type != "EVT_LOADOUT_SOLD" or not sold[0].payload.was_equipped or sold[0].payload.refund_earned != 300 or world.currency_essence != 300:
		return false
	return world.get_snapshot().armory.budget_used == 0 and world.get_snapshot().armory.insured_uid == 0 and rejected("LOADOUT_SELL", {"stash_uid": u1}, "LOADOUT_BAD_ITEM")


func test_carried_module_orthogonal_to_relic_vault_and_upkeep_cap() -> bool:
	easy_waves()
	setup(false)
	world.meta_grid_level = 2
	var u_purp := _put_stash(800107, true, true)   # 200002, price 600, maint 90
	var u_gold := _put_stash(800115, true, false)  # 200205, price 3800, maint 570
	send("START_RUN", {"run_seed": 101})
	if world.bench.size() != 3:
		return false
	var m_purp: Dictionary = world.bench[1]
	var m_gold: Dictionary = world.bench[2]
	if m_purp.template_id != 200002 or m_purp.loadout_uid != u_purp or not m_purp.loadout_insured or m_purp.insured:
		return false
	if m_gold.template_id != 200205 or m_gold.loadout_uid != u_gold or m_gold.loadout_insured:
		return false
	place(m_purp.instance_id, 9)
	if not rejected("TOGGLE_INSURE", {"cell": 9}, "NOT_A_RELIC"):
		return false
	add_relic(300001, 26)
	add_relic(300001, 25)
	send("TOGGLE_INSURE", {"cell": 26})
	send("TOGGLE_INSURE", {"cell": 25})
	if world._insured_ids().size() != 2:
		return false
	send("SAVE_BLUEPRINT", {"slot": 0})
	send("REMOVE_ITEM", {"from_cell": 9})
	if world.bench.back().loadout_uid != u_purp or not world.bench.back().loadout_insured:
		return false
	send("APPLY_BLUEPRINT", {"slot": 0})
	if world.grid[9].loadout_uid != u_purp or not world.grid[9].loadout_insured:
		return false
	send("REMOVE_ITEM", {"from_cell": 26})
	send("REMOVE_ITEM", {"from_cell": 25})
	advance()
	advance()
	var ls_events := only(extract_and_defend(), "LOADOUT_SETTLED")
	if ls_events.size() != 1:
		return false
	var ls: Dictionary = ls_events[0].payload
	if ls.raw_maintenance_fee != 660 or ls.maintenance_fee != 0 or ls.net_essence_delta != 0 or world.summary.earned_currency != 0 or ls.returned.size() != 2:
		return false
	send("CONFIRM_SUMMARY")
	if world.armory.shelf_cycle != 2 or world.armory.stash.size() != 2 or not world.armory.stash[0].equipped or world.armory.stash[0].insured:
		return false
	send("START_RUN", {"run_seed": 102})
	add_relic(300008, 26) # base 380 -> escorted at W2 (1.7x) = 646 < 660 (partial cap!)
	advance()
	advance()
	extract_and_defend()
	var ls2: Dictionary = world.summary.loadout_settlement
	if ls2.relic_payout != 646 or ls2.raw_maintenance_fee != 660 or ls2.maintenance_fee != 646 or world.summary.earned_currency != 0:
		return false
	send("CONFIRM_SUMMARY")
	send("START_RUN", {"run_seed": 103})
	add_relic(300008, 26)
	add_relic(300008, 25) # 646 (escorted) + 380 (unpowered corner 25, G-P0-4) = 1026 > 660
	advance()
	advance()
	extract_and_defend()
	var ls3: Dictionary = world.summary.loadout_settlement
	return ls3.relic_payout == 1026 and ls3.raw_maintenance_fee == 660 and ls3.maintenance_fee == 660 and ls3.net_essence_delta == -660 and world.summary.earned_currency == 366


func test_carried_cards_w1_unlock_cast_draft_replace_and_uncast_return() -> bool:
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	data.waves.waves[1].spawns = [group(400001, 1, 1, 1)]
	data.waves.enemies[0].max_hp = 5000
	data.waves.enemies[0].speed_milli_per_tick = 1
	data.waves.enemies[0].wall_damage = 1
	setup(false)
	world.meta_grid_level = 1
	var c1 := _put_stash(800201, true, true)
	var c2 := _put_stash(800203, true, false)
	var c3 := _put_stash(800204, true, false)
	var c4 := _put_stash(800205, true, false)
	send("START_RUN", {"run_seed": 201})
	var snap := world.get_snapshot()
	if not snap.cards_unlocked or snap.cards_hand.size() != 4 or snap.cards_hand[0].loadout_uid != c1 or not snap.cards_hand[0].loadout_insured:
		return false
	send("START_WAVE")
	if not world.cards.unlocked or world.cards.draft_charges_left != 2:
		return false
	step(2)
	send("DRAFT_OPEN")
	if not rejected("DRAFT_PICK", {"slot": 0}, "DRAFT_HAND_FULL"):
		return false
	send("DRAFT_PICK", {"slot": 0, "replace_hand_slot": 0})
	if world.cards.hand[0].loadout_uid != 0 or world.cards.hand[0].loadout_insured:
		return false
	send("PLAY_CARD", {"card_uid": world.cards.hand[1].card_uid, "target_type": "TURRET", "target_cell": 12})
	for e in world.enemies:
		e.hp = 1
	step()
	send("PICK_REWARD", {"offer_index": 0})
	advance()
	extract_and_defend()
	var ls: Dictionary = world.summary.loadout_settlement
	if ls.consumed.map(func(x): return x.stash_uid) != [c1, c2] or ls.returned.map(func(x): return x.stash_uid) != [c3, c4]:
		return false
	if ls.raw_maintenance_fee != 0 or ls.maintenance_fee != 0:
		return false
	send("CONFIRM_SUMMARY")
	return world.armory.stash.map(func(x): return x.stash_uid) == [c3, c4] and world.armory.stash.all(func(x): return x.equipped and not x.insured)


func test_breach_loses_all_and_insured_50pct_refund_not_lossless() -> bool:
	easy_waves()
	data.waves.waves[0].drop_relic_pool = [300001]
	data.waves.waves[1].spawns = [group(400002)]
	data.waves.enemies[1].wall_damage = data.rules.wall_max_hp
	setup(false)
	world.meta_grid_level = 2
	var u_gold := _put_stash(800115, true, true)   # price 3800 -> 70% refund 2660, STILL LOST
	var u_card := _put_stash(800207, true, false)  # uninsured -> LOST
	var u_spare := _put_stash(800101, false, false) # uncarried -> kept in HUB stash
	send("START_RUN", {"run_seed": 301})
	advance()
	place(world.bench.back().instance_id, 26) # unescorted 300001 -> vault rescue = 60
	send("TOGGLE_INSURE", {"cell": 26})
	send("REMOVE_ITEM", {"from_cell": 19})
	var ev := fight()
	if only(ev, "LOADOUT_SETTLED").size() != 1 or world.phase != "RUN_SUMMARY" or world.summary.outcome != "FAILED_VAULT_ONLY":
		return false
	var ls: Dictionary = world.summary.loadout_settlement
	if ls.relic_payout != 60 or not ls.returned.is_empty() or ls.lost.size() != 2 or ls.lost.map(func(x): return x.stash_uid) != [u_gold, u_card]:
		return false
	if ls.insured_refunds.size() != 1 or ls.insured_refunds[0].stash_uid != u_gold or ls.insured_refunds[0].refund != 2660:
		return false
	if ls.insured_refund_total != 2660 or ls.maintenance_fee != 0 or ls.net_essence_delta != 2660 or world.summary.earned_currency != 2720:
		return false
	if world.armory.stash.size() != 3:
		return false
	var saved = JSON.parse_string(JSON.stringify(world.export_save_v3(555)))
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(saved).ok or copy.get_snapshot() != world.get_snapshot() or copy.summary != world.summary:
		return false
	send("CONFIRM_SUMMARY")
	return (world.currency_essence == 2720 and world.armory.stash.map(func(x): return x.stash_uid) == [u_spare]
		and world.armory.shelf_cycle == 2 and world.armory.rerolls_this_cycle == 0)


func test_zero_essence_bankruptcy_safety_and_snapshot_no_alias() -> bool:
	easy_waves()
	setup(false)
	var snap := world.get_snapshot()
	var h := world.compute_state_hash()
	snap.armory.shelf.clear()
	snap.armory.tier_unlocked.clear()
	snap.armory.unlock_best_wave.clear()
	if world.compute_state_hash() != h or world.get_snapshot().armory.shelf.size() != 6:
		return false
	send("START_RUN", {"run_seed": 401})
	if world.bench.size() != 1 or world.metrics.total_dps_milli <= 0:
		return false
	advance()
	place(11, 26)
	advance()
	extract_and_defend()
	send("CONFIRM_SUMMARY")
	return world.currency_essence > 0 and world.armory.shelf_cycle == 2


func test_save_v3_roundtrip_corruption_hash_sensitivity_and_240_compat() -> bool:
	data.waves.waves[0].spawns = [group(400001, 1, 2, 1)]
	data.waves.enemies[0].max_hp = 5000
	setup(false)
	world.meta_grid_level = 1
	world.stats.highest_wave_cleared = 5
	_put_stash(800107, true, true)
	_put_stash(800203, true, false)
	send("START_RUN", {"run_seed": 501})
	send("START_WAVE")
	step(2)
	send("PLAY_CARD", {"card_uid": world.cards.hand[0].card_uid, "target_type": "TURRET", "target_cell": 12})
	var save := world.export_save_v3(777)
	if save.active_run.initial_loadout.size() != 2:
		return false
	var copy := SimWorld.new()
	copy.init_from_data(data)
	if not copy.import_save_v1(JSON.parse_string(JSON.stringify(save))).ok or copy.get_snapshot() != world.get_snapshot():
		return false
	var base_h := copy.compute_state_hash()
	for pair in [[copy.armory.rng, "state"], [copy.armory, "next_stash_uid"],
			[copy.armory, "shelf_cycle"], [copy.armory, "rerolls_this_cycle"]]:
		var old: int = pair[0].get(pair[1])
		pair[0].set(pair[1], old + 1)
		if copy.compute_state_hash() == base_h:
			return false
		pair[0].set(pair[1], old)
	for flip in [[copy.armory.shelf[0], "sold"], [copy.armory.stash[0], "insured"], [copy.armory.carried[1], "consumed"]]:
		flip[0][flip[1]] = not flip[0][flip[1]]
		if copy.compute_state_hash() == base_h:
			return false
		flip[0][flip[1]] = not flip[0][flip[1]]
	var before := copy.get_snapshot()
	for i in 10:
		var bad := save.duplicate(true)
		match i:
			0: bad.erase("armory")
			1: bad.armory.armory_rng_state = "-0"
			2: bad.armory.shelf[0].catalog_id = bad.armory.shelf[2].catalog_id
			3: bad.armory.shelf[0].catalog_id = 800201
			4: bad.armory.stash[0].stash_uid = bad.armory.next_stash_uid
			5: bad.armory.stash[0].equipped = false
			6: bad.armory.stash[1].insured = true
			7:
				bad.armory.stash.append({"stash_uid": 99, "catalog_id": 800115, "equipped": true, "insured": false})
				bad.armory.next_stash_uid = 100
			8: bad.active_run.erase("initial_loadout")
			9: bad.active_run.initial_loadout[0].insured = false
		_sign_save(bad)
		if copy.import_save_v1(bad).ok or copy.get_snapshot() != before:
			return false
	# Genuine 2.4.0 SaveV3 (M7 draft, NO armory, NO initial_loadout, M7 hash without |M9:)!
	setup(false)
	world.stats.runs_started = 1
	send("START_RUN", {"run_seed": 601})
	send("START_WAVE")
	step(2)
	send("DRAFT_OPEN")
	send("DRAFT_PICK", {"slot": 0})
	var m7_hash := world.compute_state_hash(false, false, false, false, true)
	var old_240 := world.export_save_v3(1797147600)
	old_240.data_version = "2.4.0"
	old_240.erase("armory")
	old_240.active_run.state_hash = m7_hash
	_sign_save(old_240)
	var loaded := SimWorld.new()
	loaded.init_from_data(data)
	if not loaded.import_save_v1(JSON.parse_string(JSON.stringify(old_240))).ok or loaded.compute_state_hash(false, false, false, false, true) != m7_hash:
		return false
	var upgraded := loaded.export_save_v3(1797147601)
	if upgraded.data_version != SimWorld.VERSION or upgraded.meta != old_240.meta or not upgraded.has("armory"):
		return false
	var again := SimWorld.new()
	again.init_from_data(data)
	if not again.import_save_v1(JSON.parse_string(JSON.stringify(upgraded))).ok or again.get_snapshot() != loaded.get_snapshot():
		return false
	var bad_240 := old_240.duplicate(true)
	bad_240.active_run.initial_loadout = []
	_sign_save(bad_240)
	return not again.import_save_v1(bad_240).ok


func test_consumed_insured_card_no_breach_refund() -> bool:
	easy_waves()
	data.waves.enemies[0].max_hp = 5000
	data.waves.enemies[0].speed_milli_per_tick = 1
	data.waves.waves[0].spawns = [group(400001, 2, 1, 1)]
	data.waves.waves[1].spawns = [group(400002)]
	data.waves.enemies[1].wall_damage = data.rules.wall_max_hp
	setup(false)
	_put_stash(800212, true, true) # APEX_ORBITAL price=2400 insured
	send("START_RUN", {"run_seed": 302})
	send("START_WAVE")
	step(1)
	send("PLAY_CARD", {"card_uid": world.cards.hand[0].card_uid, "target_type": "TURRET", "target_cell": 12})
	step(1)
	world.enemies[0].hp = 1
	step()
	send("PICK_REWARD", {"offer_index": 0})
	add_relic(300001, 26)
	send("TOGGLE_INSURE", {"cell": 26})
	send("REMOVE_ITEM", {"from_cell": 19})
	fight()
	var ls: Dictionary = world.summary.loadout_settlement
	return (ls.lost.size() == 1 and ls.lost[0].consumed and ls.insured_refunds.is_empty()
		and ls.insured_refund_total == 0 and world.summary.earned_currency == 60)
