extends RefCounted
## Deterministic fixed-point M7 directive & draft coordinator (with M6 compat delegate).
const CARD_SEED_MASK := 0x434152445F333033
const CardDraft := preload("res://sim/card_draft.gd")
const CardFx := preload("res://sim/card_fx.gd")
const CardCombat := preload("res://sim/card_combat.gd")
const CardLegacyM6 := preload("res://sim/card_legacy_m6.gd")

var m6_mode := false
var _m6 := CardLegacyM6.new()
var card_rng := SimRng.new()
var card_seed := 0
var unlocked := false
var next_uid := 1
var next_fx := 1
var gcd := 0
var draft_charges_left := 0
var draft_pulls_this_wave := 0
var pity_counter := 0
var resonance_milli := 0
var double_cast_charges := 0
var keep_redline_charges := 0
var hand := []
var draft_offer := []
var active_fx := []
var wave_plays := {}
var _rules := {}
var _specs := {}
var _pools := {}


func init_data(cards_table: Dictionary) -> void:
	_rules = cards_table.get("card_rules", {})
	_specs.clear()
	for spec in cards_table.get("cards", []):
		_specs[spec.id] = spec
	_pools = CardDraft.build_pools(cards_table.get("cards", []))
	m6_mode = cards_table.get("data_version", "") == "2.3.0"


func set_m6_mode(enabled: bool) -> void:
	m6_mode = enabled


func has_m6_activity() -> bool:
	return _m6.unlocked or _m6.next_uid > 1 or _m6.next_fx > 1


func reset_run() -> void:
	_m6.reset_run()
	card_seed = 0
	card_rng.state = 0
	next_uid = 1
	next_fx = 1
	pity_counter = 0
	resonance_milli = 0
	hand.clear()
	_reset_wave_fields()


func _reset_wave_fields() -> void:
	unlocked = false
	gcd = 0
	draft_charges_left = 0
	draft_pulls_this_wave = 0
	double_cast_charges = 0
	keep_redline_charges = 0
	draft_offer.clear()
	active_fx.clear()
	wave_plays.clear()


func start_run(seed_value: int) -> void:
	_m6.start_run(seed_value)
	card_seed = SimRng.splitmix64(seed_value ^ CARD_SEED_MASK)
	card_rng.state = card_seed


func add_carried_card(card_id: int, stash_uid: int, insured: bool) -> void:
	if m6_mode or _rules.is_empty() or hand.size() >= _rules.hand_max:
		return
	hand.append({"card_uid": next_uid, "card_id": card_id, "loadout_uid": stash_uid, "loadout_insured": insured})
	next_uid += 1


func is_unlocked(world: RefCounted) -> bool:
	if m6_mode:
		return _m6.is_unlocked(world)
	return not _rules.is_empty() and (world.wave >= _rules.unlock_wave or world.completed_waves >= 1
		or world.stats.runs_started > 1 or world.armory.has_carried_cards())


func is_draft_open() -> bool:
	return not m6_mode and not draft_offer.is_empty()


func is_heat_locked() -> bool:
	return heat_lock_milli() > 0


func heat_lock_milli() -> int:
	if m6_mode:
		return 0
	for fx in active_fx:
		if fx.heat_lock_milli > 0:
			return fx.heat_lock_milli
	return 0


func heat_lock_ticks() -> int:
	if m6_mode:
		return 0
	var best := 0
	for fx in active_fx:
		if fx.heat_lock_milli > 0:
			best = maxi(best, fx.ticks_left)
	return best


func surge_cap() -> int:
	return 2250 if m6_mode else _rules.get("surge_cap_milli", 2250)


func apex_surge_cap() -> int:
	return 2250 if m6_mode else _rules.get("apex_surge_cap_milli", 3200)


func hand_index(uid: int) -> int:
	for i in hand.size():
		if hand[i].card_uid == uid:
			return i
	return -1


func on_wave_start(world: RefCounted, events: Array) -> void:
	if m6_mode:
		_m6.build_deck(world, events)
		return
	_reset_wave_fields()
	if _rules.is_empty() or world._journal.size() < world._legacy_commands or not is_unlocked(world):
		return
	unlocked = true
	draft_charges_left = _rules.draft_charges_per_wave


func validate_draft(kind: String, p: Dictionary) -> String:
	if m6_mode:
		return "INVALID_PHASE"
	match kind:
		SimWorld.DRAFT_OPEN: return CardDraft.validate_open(self)
		SimWorld.DRAFT_PICK: return CardDraft.validate_pick(self, p)
		SimWorld.DRAFT_SKIP: return CardDraft.validate_skip(self)
	return "INVALID_PAYLOAD"


func draft_open(world: RefCounted, events: Array) -> void:
	CardDraft.open(self, world, events)


func draft_pick(world: RefCounted, p: Dictionary, events: Array) -> void:
	CardDraft.pick(self, world, p, events)


func draft_skip(world: RefCounted, events: Array) -> void:
	CardDraft.skip(self, world, events)


func journal_payload(kind: String, p: Dictionary) -> Dictionary:
	if kind == SimWorld.DRAFT_PICK:
		return {"slot": p.slot, "replace_hand_slot": p.get("replace_hand_slot", -1)}
	if kind == SimWorld.DRAFT_OPEN or kind == SimWorld.DRAFT_SKIP:
		return {}
	return {"card_uid": p.card_uid, "target_type": p.target_type,
		"target_cell": p.get("target_cell", -1),
		"target_enemy_uid": p.get("target_enemy_uid", 0),
		"target_lane_milli": p.get("target_lane_milli", 0)}


func validate(world: RefCounted, p: Dictionary) -> String:
	return _m6.validate(world, p) if m6_mode else CardFx.validate_play(self, world, p)


func play(world: RefCounted, p: Dictionary, events: Array) -> void:
	if m6_mode:
		_m6.play(world, p, events)
	else:
		CardFx.play(self, world, p, events)


func phantom_cells() -> Dictionary:
	var out := {}
	if m6_mode or active_fx.is_empty():
		return out
	for fx in active_fx:
		if fx.phantom_link:
			for c in fx.cells:
				out[c] = true
	return out


func is_in_stasis(enemy: Dictionary) -> bool:
	if m6_mode or active_fx.is_empty():
		return false
	for fx in active_fx:
		if fx.stasis_mult_milli > 0 and enemy.lane_pos_milli >= fx.lane_min_milli and enemy.lane_pos_milli <= fx.lane_max_milli:
			return true
	return false


func record_stasis_damage(enemy: Dictionary, dealt: int) -> void:
	if m6_mode or dealt <= 0 or active_fx.is_empty():
		return
	var best_fx := {}
	for fx in active_fx:
		if fx.stasis_mult_milli > 0 and enemy.lane_pos_milli >= fx.lane_min_milli and enemy.lane_pos_milli <= fx.lane_max_milli:
			if best_fx.is_empty() or fx.stasis_mult_milli > best_fx.stasis_mult_milli or (
					fx.stasis_mult_milli == best_fx.stasis_mult_milli and fx.fx_uid < best_fx.fx_uid):
				best_fx = fx
	if not best_fx.is_empty():
		best_fx.stasis_recorded[enemy.enemy_uid] = best_fx.stasis_recorded.get(enemy.enemy_uid, 0) + dealt


func apply_zones(world: RefCounted) -> void:
	if m6_mode:
		_m6.apply_zones(world)
		return
	if active_fx.is_empty() or world.enemies.is_empty():
		return
	for fx in active_fx:
		if fx.slow_milli > 0:
			CardFx.apply_slow_zone(world, fx)


func shot_mod(cell: int, targets: Array) -> Dictionary:
	return _m6.shot_mod(cell, targets) if m6_mode else CardCombat.shot_mod(self, cell, targets)


func tick(world: RefCounted, heat_before: int, events: Array) -> void:
	if m6_mode:
		_m6.tick(world, heat_before, events)
		return
	if not unlocked:
		return
	gcd = 0 if is_heat_locked() else maxi(0, gcd - 1)
	var need_recompute := false
	var unlock_heat := -1
	var i := 0
	while i < active_fx.size():
		var fx: Dictionary = active_fx[i]
		fx.ticks_left -= 1
		if fx.ticks_left <= 0:
			active_fx.remove_at(i)
			if fx.phantom_link:
				need_recompute = true
			if fx.heat_lock_milli > 0:
				unlock_heat = fx.heat_unlock_milli
			if fx.stasis_mult_milli > 0:
				CardCombat.detonate_stasis(world, fx, events)
			events.append(world._event("EVT_CARD_EFFECT_ENDED", {
				"fx_uid": fx.fx_uid, "card_id": fx.card_id, "target_cell": fx.target_cell}))
		else:
			i += 1
	if unlock_heat >= 0 and not is_heat_locked():
		world.overload.heat = mini(world.overload.heat, unlock_heat)
	if need_recompute:
		world._recompute(events)
	if heat_before > 0:
		var decay: int = world._rules.overload_heat_decay_milli
		resonance_milli = mini(_rules.resonance_cap_milli, resonance_milli + mini(heat_before, decay))


func clear_wave(world: RefCounted, reason: String, events: Array) -> void:
	if m6_mode:
		_m6.clear_wave(world, reason, events)
		return
	var had_phantom := not phantom_cells().is_empty()
	var was_unlocked := unlocked
	var had_hand := not hand.is_empty()
	_reset_wave_fields()
	if reason == "RUN_END":
		hand.clear()
		pity_counter = 0
		resonance_milli = 0
		if was_unlocked or had_hand:
			events.append(world._event("EVT_CARD_HAND_CLEARED", {"reason": reason}))
	if had_phantom:
		world._recompute(events)


func _has_cell_target(world: RefCounted, scope: String) -> bool:
	if scope == "ADJ":
		for c in world.unlocked_cells:
			var item = world.grid[c]
			if item == null:
				continue
			if item.kind == "RELIC" or not CardFx.is_offline(world, c):
				return true
		return false
	return not world.metrics.active_cells.is_empty()


func snapshot(world: RefCounted) -> Dictionary:
	if m6_mode:
		return _m6.snapshot(world)
	var heat_locked := is_heat_locked()
	var redline: bool = not _rules.is_empty() and (world.overload.heat >= _rules.redline_heat_milli or keep_redline_charges > 0 or heat_locked)
	var hand_view := []
	for card in hand:
		var spec: Dictionary = _specs[card.card_id]
		var played: int = wave_plays.get(card.card_id, 0)
		var plays_left := -1 if spec.max_plays_per_wave == 0 else maxi(0, spec.max_plays_per_wave - played)
		var raw_delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
		var is_lock := CardFx.has_effect(spec, "HEAT_LOCK", redline)
		var zero_cost := double_cast_charges > 0 and not is_lock
		var will_overheat: bool = not heat_locked and not is_lock and raw_delta > 0 and not zero_cost and world.overload.heat + raw_delta >= GridDag.SCALE
		var vent_ok: bool = raw_delta >= 0 or heat_locked or is_lock or world.overload.heat >= _rules.vent_min_heat_milli
		var wall_ok: bool = spec.wall_cost <= 0 or world.wall_hp - spec.wall_cost >= 1
		var limit_ok: bool = spec.max_plays_per_wave <= 0 or played < spec.max_plays_per_wave
		var target_ok := true
		match spec.target_type:
			"ENEMY": target_ok = not world.enemies.is_empty()
			"TURRET": target_ok = not world._turrets.is_empty()
			"CELL": target_ok = _has_cell_target(world, spec.scope)
			"GRID_ANY": target_ok = not world.unlocked_cells.is_empty()
		hand_view.append({
			"card_uid": card.card_uid, "card_id": card.card_id, "rarity": spec.rarity,
			"loadout_uid": card.get("loadout_uid", 0), "loadout_insured": card.get("loadout_insured", false),
			"plays_left": plays_left, "heat_delta": spec.heat_delta_milli,
			"redline_heat_delta": spec.redline_heat_delta_milli,
			"affordable": unlocked and not is_draft_open() and (gcd == 0 or heat_locked) and not will_overheat and vent_ok and wall_ok and limit_ok and target_ok,
			"will_overheat": will_overheat, "redline_active": redline})
	var fx_view := []
	for fx in active_fx:
		fx_view.append(fx.duplicate(true))
	var shown_unlocked: bool = unlocked if world.phase == "COMBAT" else (world.phase != "HUB" and is_unlocked(world))
	var odds: Dictionary = CardDraft.compute_odds(_rules, world.wave, world.extraction_active, draft_pulls_this_wave, resonance_milli).odds
	return {
		"cards_unlocked": shown_unlocked, "cards_hand_max": _rules.get("hand_max", 4),
		"cards_hand": hand_view, "draft_open": is_draft_open(),
		"draft_offer": draft_offer.duplicate(true), "draft_charges_left": draft_charges_left,
		"draft_charges_max": _rules.get("draft_charges_per_wave", 2),
		"draft_pulls_this_wave": draft_pulls_this_wave,
		"draft_pity_counter": pity_counter, "draft_pity_threshold": _rules.get("gold_pity_threshold", 3),
		"draft_resonance_milli": resonance_milli, "draft_resonance_cap_milli": _rules.get("resonance_cap_milli", 300),
		"draft_preview_odds": odds, "cards_gcd_left": 0 if heat_locked else gcd,
		"cards_heat_locked": heat_locked, "cards_heat_lock_ticks": heat_lock_ticks(),
		"cards_double_cast_charges": double_cast_charges, "cards_keep_redline_charges": keep_redline_charges,
		"cards_active_fx": fx_view}


func hash_tail(m6 := false) -> String:
	if m6_mode:
		return _m6.hash_tail()
	if m6:
		return "|M6:%d:0:%d:%d:%d:0:H::D::X::F::W:" % [card_rng.state, next_uid, next_fx, gcd]
	return CardFx.hash_tail_m7(self)
