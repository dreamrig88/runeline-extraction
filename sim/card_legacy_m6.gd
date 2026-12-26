extends RefCounted
## Frozen M6 (v2.3.0) Pure-8 directive engine for bit-for-bit SaveV3 backward compatibility.
const CARD_SEED_MASK := 0x434152445F333033
const MAX_SPLASH_BONUS := 2
const M6_RULES := {
	"unlock_wave": 2, "hand_max": 3, "preview_slots": 1, "opening_hand": 3,
	"draw_cool_milli": 300, "draw_cool_milli_extraction": 150, "idle_cool_per_tick": 1,
	"max_copies_per_card": 2, "recycle_heat_milli": 150, "recycle_cooldown_ticks": 60,
	"card_gcd_ticks": 20, "surge_cap_milli": 2250, "redline_heat_milli": 550, "vent_min_heat_milli": 150,
}
const M6_CARDS := [
	{"id": 700001, "deprecated": false, "source_template_ids": [200001, 200103], "target_type": "SOURCE", "scope": "LANE_WINDOW",
		"heat_delta_milli": -280, "redline_heat_delta_milli": -360, "wall_cost": 0, "duration_ticks": 50, "redline_duration_ticks": 60,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "SLOW_ZONE", "value_milli": 300, "param": 2500}],
		"redline_effects": [{"kind": "SLOW_ZONE", "value_milli": 450, "param": 2500}]},
	{"id": 700002, "deprecated": false, "source_template_ids": [200002, 200203], "target_type": "SOURCE", "scope": "BRANCH",
		"heat_delta_milli": 220, "redline_heat_delta_milli": 220, "wall_cost": 0, "duration_ticks": 75, "redline_duration_ticks": 75,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}, {"kind": "HASTE", "value_milli": 250, "param": 0}],
		"redline_effects": [{"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}, {"kind": "HASTE", "value_milli": 350, "param": 0}]},
	{"id": 700003, "deprecated": false, "source_template_ids": [200102], "target_type": "SOURCE", "scope": "ADJ",
		"heat_delta_milli": 260, "redline_heat_delta_milli": 260, "wall_cost": 0, "duration_ticks": 60, "redline_duration_ticks": 60,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}, {"kind": "HASTE", "value_milli": 350, "param": 0}],
		"redline_effects": [{"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}, {"kind": "HASTE", "value_milli": 350, "param": 0}, {"kind": "D2_MULT", "value_milli": 200, "param": 0}]},
	{"id": 700101, "deprecated": false, "source_template_ids": [200201, 200205], "target_type": "ENEMY", "scope": "BRANCH",
		"heat_delta_milli": 180, "redline_heat_delta_milli": 180, "wall_cost": 0, "duration_ticks": 80, "redline_duration_ticks": 80,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "RETARGET_MARK", "value_milli": 0, "param": 0}, {"kind": "D2_MULT", "value_milli": 150, "param": 0}],
		"redline_effects": [{"kind": "RETARGET_MARK", "value_milli": 0, "param": 0}, {"kind": "D2_MULT", "value_milli": 150, "param": 0}, {"kind": "CRIT_FORCE_NEXT", "value_milli": 0, "param": 0}]},
	{"id": 700102, "deprecated": false, "source_template_ids": [200104, 200105], "target_type": "SOURCE", "scope": "ADJ",
		"heat_delta_milli": 220, "redline_heat_delta_milli": 220, "wall_cost": 0, "duration_ticks": 70, "redline_duration_ticks": 70,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "ARMOR_PEN_ADD", "value_milli": 350, "param": 0}, {"kind": "CRIT_FORCE_NEXT", "value_milli": 0, "param": 0}],
		"redline_effects": [{"kind": "ARMOR_PEN_ADD", "value_milli": 450, "param": 0}, {"kind": "CRIT_FORCE_NEXT", "value_milli": 0, "param": 0}, {"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}]},
	{"id": 700103, "deprecated": false, "source_template_ids": [200101, 200202, 200206], "target_type": "SOURCE", "scope": "ADJ",
		"heat_delta_milli": 220, "redline_heat_delta_milli": 220, "wall_cost": 0, "duration_ticks": 60, "redline_duration_ticks": 60,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "SPLASH_ADD", "value_milli": 0, "param": 1}],
		"redline_effects": [{"kind": "SPLASH_ADD", "value_milli": 0, "param": 2}, {"kind": "RELOAD_NOW", "value_milli": 0, "param": 0}]},
	{"id": 700201, "deprecated": false, "source_template_ids": [200106, 200204], "target_type": "ENEMY", "scope": "LANE_WINDOW",
		"heat_delta_milli": -200, "redline_heat_delta_milli": -200, "wall_cost": 0, "duration_ticks": 70, "redline_duration_ticks": 80,
		"max_plays_per_wave": 0, "finale_allowed": true,
		"effects": [{"kind": "SLOW_ZONE", "value_milli": 500, "param": 3500}],
		"redline_effects": [{"kind": "SLOW_ZONE", "value_milli": 600, "param": 4000}]},
	{"id": 700302, "deprecated": false, "source_template_ids": [200003, 200107], "target_type": "SOURCE", "scope": "BRANCH",
		"heat_delta_milli": 150, "redline_heat_delta_milli": 150, "wall_cost": 10, "duration_ticks": 80, "redline_duration_ticks": 80,
		"max_plays_per_wave": 2, "finale_allowed": true,
		"effects": [{"kind": "WALL_COST", "value_milli": 0, "param": 10}, {"kind": "D2_MULT", "value_milli": 400, "param": 0}],
		"redline_effects": [{"kind": "WALL_COST", "value_milli": 0, "param": 10}, {"kind": "D2_MULT", "value_milli": 400, "param": 0}, {"kind": "CRIT_FORCE_NEXT", "value_milli": 0, "param": 0}]},
]

var card_rng := SimRng.new()
var card_seed := 0
var unlocked := false
var cool_acc := 0
var next_uid := 1
var next_fx := 1
var gcd := 0
var recycle_cd := 0
var hand := []
var draw_pile := []
var discard_pile := []
var active_fx := []
var wave_plays := {}
var _specs := {}
var _by_module := {}


func _init() -> void:
	for spec in M6_CARDS:
		_specs[spec.id] = spec
		for mid in spec.source_template_ids:
			_by_module[mid] = spec.id


func reset_run() -> void:
	card_seed = 0
	card_rng.state = 0
	next_uid = 1
	next_fx = 1
	_reset_wave()


func _reset_wave() -> void:
	unlocked = false
	cool_acc = 0
	gcd = 0
	recycle_cd = 0
	hand.clear()
	draw_pile.clear()
	discard_pile.clear()
	active_fx.clear()
	wave_plays.clear()


func start_run(seed_value: int) -> void:
	card_seed = SimRng.splitmix64(seed_value ^ CARD_SEED_MASK)
	card_rng.state = card_seed


func is_unlocked(world: RefCounted) -> bool:
	return world.wave >= M6_RULES.unlock_wave or world.completed_waves >= 1 or world.stats.runs_started > 1


func draw_quantum(world: RefCounted) -> int:
	return M6_RULES.draw_cool_milli_extraction if world.extraction_active else M6_RULES.draw_cool_milli


func _shuffle(pile: Array) -> void:
	for i in range(pile.size() - 1, 0, -1):
		var j := card_rng.next_range_int(0, i)
		var tmp = pile[i]
		pile[i] = pile[j]
		pile[j] = tmp


func build_deck(world: RefCounted, events: Array) -> void:
	_reset_wave()
	if world._journal.size() < world._legacy_commands or not is_unlocked(world):
		return
	unlocked = true
	card_rng.state = SimRng.splitmix64(card_seed ^ ((world.wave << 1) | int(world.extraction_active)))
	var counts := {}
	for cell in GridDag.SIZE:
		var item = world.grid[cell]
		if item == null or item.kind != "MODULE" or cell not in world.metrics.active_cells or cell == world.overload.offline:
			continue
		var cid: int = _by_module.get(item.template_id, 0)
		if cid == 0 or (world.extraction_active and not _specs[cid].finale_allowed):
			continue
		var seen: int = counts.get(cid, 0)
		if seen >= M6_RULES.max_copies_per_card:
			continue
		counts[cid] = seen + 1
		draw_pile.append({"card_uid": next_uid, "card_id": cid, "source_cell": cell})
		next_uid += 1
	_shuffle(draw_pile)
	var total := draw_pile.size()
	var hand_uids := []
	for _i in mini(M6_RULES.opening_hand, draw_pile.size()):
		var card: Dictionary = draw_pile.pop_front()
		hand.append(card)
		hand_uids.append(card.card_uid)
	events.append(world._event("EVT_CARD_DECK_BUILT", {
		"wave": world.wave, "extraction": world.extraction_active,
		"deck_size": total, "hand_uids": hand_uids}))


func _draw_one(world: RefCounted, events: Array) -> bool:
	if hand.size() >= M6_RULES.hand_max:
		return false
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return false
		draw_pile = discard_pile.duplicate()
		discard_pile.clear()
		_shuffle(draw_pile)
		events.append(world._event("EVT_CARD_DECK_RESHUFFLED", {"count": draw_pile.size()}))
	var card: Dictionary = draw_pile.pop_front()
	hand.append(card)
	events.append(world._event("EVT_CARD_DRAWN", {
		"card_uid": card.card_uid, "card_id": card.card_id,
		"source_cell": card.source_cell, "hand_size": hand.size()}))
	return true


func _hand_index(uid: int) -> int:
	for i in hand.size():
		if hand[i].card_uid == uid:
			return i
	return -1


func _is_offline(world: RefCounted, cell: int) -> bool:
	return cell == world.overload.offline or cell not in world.metrics.active_cells


func _is_turret(world: RefCounted, cell: int) -> bool:
	var item = world.grid[cell]
	return item != null and item.kind == "MODULE" and world._modules[item.template_id].dag_tier == 2


func validate(world: RefCounted, p: Dictionary) -> String:
	if not p.get("card_uid") is int or p.card_uid < 1 or not p.get("target_type") is String or p.target_type not in ["SOURCE", "ENEMY", "RECYCLE"]:
		return "INVALID_PAYLOAD"
	if p.has("target_cell") and (not p.target_cell is int or p.target_cell < -1 or p.target_cell >= GridDag.SIZE):
		return "INVALID_PAYLOAD"
	if p.has("target_enemy_uid") and (not p.target_enemy_uid is int or p.target_enemy_uid < 0):
		return "INVALID_PAYLOAD"
	if p.has("target_lane_milli") and (not p.target_lane_milli is int or p.target_lane_milli < 0 or p.target_lane_milli > world._rules.lane_length_milli):
		return "INVALID_PAYLOAD"
	if not unlocked:
		return "CARD_LOCKED"
	var idx := _hand_index(p.card_uid)
	if idx < 0:
		return "CARD_NOT_IN_HAND"
	if gcd > 0:
		return "CARD_GCD"
	var card: Dictionary = hand[idx]
	if p.target_type == "RECYCLE":
		return "CARD_RECYCLE_COOLDOWN" if recycle_cd > 0 else ("CARD_OVERHEAT" if world.overload.heat + M6_RULES.recycle_heat_milli >= GridDag.SCALE else "")
	var spec: Dictionary = _specs[card.card_id]
	if p.target_type != spec.target_type:
		return "CARD_TARGET_MISMATCH"
	if p.target_type == "SOURCE" and p.get("target_cell", -1) != -1 and p.target_cell != card.source_cell:
		return "CARD_BAD_TARGET"
	if _is_offline(world, card.source_cell):
		return "CARD_SOURCE_OFFLINE"
	if spec.max_plays_per_wave > 0 and wave_plays.get(card.card_id, 0) >= spec.max_plays_per_wave:
		return "CARD_WAVE_LIMIT"
	var redline: bool = world.overload.heat >= M6_RULES.redline_heat_milli
	var delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
	if delta < 0 and world.overload.heat < M6_RULES.vent_min_heat_milli:
		return "CARD_NOTHING_TO_VENT"
	if delta >= 0 and world.overload.heat + delta >= GridDag.SCALE:
		return "CARD_OVERHEAT"
	if spec.wall_cost > 0 and world.wall_hp - spec.wall_cost < 1:
		return "CARD_WALL_TOO_LOW"
	return "CARD_NO_TARGET" if p.target_type == "ENEMY" and world.enemies.is_empty() else ""


func _scope_cells(world: RefCounted, scope: String, src: int) -> Array:
	if scope == "BRANCH":
		var route: Dictionary = world.overload.branch(world, src)
		return route.cells.duplicate() if not route.is_empty() else [src]
	if scope == "ADJ":
		var cells := [src]
		for n in world._dag._neighbors[src]:
			if n in world.metrics.active_cells:
				cells.append(n)
		cells.sort()
		return cells
	return [src]


func _apply_slow_zone(world: RefCounted, fx: Dictionary) -> void:
	var slow := mini(world._rules.max_slow_milli, fx.slow_milli)
	for enemy in world.enemies:
		if enemy.lane_pos_milli >= fx.lane_min_milli and enemy.lane_pos_milli <= fx.lane_max_milli:
			enemy.slow_milli = maxi(enemy.slow_milli, slow)
			enemy.slow_ticks = maxi(enemy.slow_ticks, fx.ticks_left)


func play(world: RefCounted, p: Dictionary, events: Array) -> void:
	var card: Dictionary = hand.pop_at(_hand_index(p.card_uid))
	if p.target_type == "RECYCLE":
		var delta: int = M6_RULES.recycle_heat_milli
		world.overload.heat = mini(GridDag.SCALE - 1, world.overload.heat + delta)
		recycle_cd = M6_RULES.recycle_cooldown_ticks
		gcd = M6_RULES.card_gcd_ticks
		events.append(world._event("EVT_CARD_RECYCLED", {
			"card_uid": card.card_uid, "card_id": card.card_id, "heat_delta_milli": delta,
			"heat_after_milli": world.overload.heat, "recycle_cd_ticks": recycle_cd}))
		discard_pile.append(card)
		_draw_one(world, events)
		return
	discard_pile.append(card)
	var spec: Dictionary = _specs[card.card_id]
	var redline: bool = world.overload.heat >= M6_RULES.redline_heat_milli
	var heat_before: int = world.overload.heat
	var raw_delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
	world.overload.heat = clampi(heat_before + raw_delta, 0, GridDag.SCALE - 1)
	var applied_delta: int = world.overload.heat - heat_before
	if spec.wall_cost > 0:
		world.wall_hp -= spec.wall_cost
	gcd = M6_RULES.card_gcd_ticks
	wave_plays[card.card_id] = wave_plays.get(card.card_id, 0) + 1
	var target_enemy_uid := 0
	var target_lane_milli := 0
	if p.target_type == "ENEMY":
		var enemy := preload("res://sim/card_fx.gd").resolve_enemy(world, p.get("target_enemy_uid", 0), p.get("target_lane_milli", 0))
		target_enemy_uid = enemy.enemy_uid
		target_lane_milli = enemy.lane_pos_milli
	var affected := _scope_cells(world, spec.scope, card.source_cell)
	var duration: int = spec.redline_duration_ticks if redline else spec.duration_ticks
	var fx := {
		"fx_uid": next_fx, "card_id": card.card_id, "source_cell": card.source_cell,
		"scope": spec.scope, "cells": affected, "ticks_left": duration, "duration_ticks": duration,
		"redline": redline, "d2_bonus_milli": 0, "haste_milli": 0, "armor_pen_milli": 0,
		"splash_add": 0, "crit_cells": {}, "mark_enemy_uid": 0, "slow_milli": 0,
		"lane_min_milli": 0, "lane_max_milli": 0}
	next_fx += 1
	for eff in (spec.redline_effects if redline else spec.effects):
		match eff.kind:
			"D2_MULT": fx.d2_bonus_milli += eff.value_milli
			"HASTE": fx.haste_milli += eff.value_milli
			"ARMOR_PEN_ADD": fx.armor_pen_milli += eff.value_milli
			"SPLASH_ADD": fx.splash_add += eff.param
			"RELOAD_NOW":
				for c in affected:
					if _is_turret(world, c):
						world.grid[c].cooldown = 0
			"CRIT_FORCE_NEXT":
				for c in affected:
					if _is_turret(world, c):
						fx.crit_cells[c] = fx.crit_cells.get(c, 0) + 1
			"RETARGET_MARK": fx.mark_enemy_uid = target_enemy_uid
			"SLOW_ZONE":
				fx.slow_milli = maxi(fx.slow_milli, eff.value_milli)
				if spec.target_type == "SOURCE":
					fx.lane_max_milli = world._rules.lane_length_milli
					fx.lane_min_milli = maxi(0, fx.lane_max_milli - eff.param)
					target_lane_milli = fx.lane_max_milli
				else:
					var half: int = eff.param / 2
					fx.lane_min_milli = maxi(0, target_lane_milli - half)
					fx.lane_max_milli = mini(world._rules.lane_length_milli, target_lane_milli + half)
	if fx.slow_milli > 0:
		_apply_slow_zone(world, fx)
	if duration > 0:
		active_fx.append(fx)
	events.append(world._event("EVT_CARD_PLAYED", {
		"card_uid": card.card_uid, "card_id": card.card_id, "source_cell": card.source_cell,
		"target_type": p.target_type, "redline": redline, "heat_delta_milli": applied_delta,
		"heat_after_milli": world.overload.heat, "affected_cells": affected.duplicate(),
		"target_enemy_uid": target_enemy_uid, "target_lane_milli": target_lane_milli,
		"duration_ticks": duration}))


func apply_zones(world: RefCounted) -> void:
	for fx in active_fx:
		if fx.slow_milli > 0:
			_apply_slow_zone(world, fx)


func shot_mod(cell: int, targets: Array) -> Dictionary:
	var mod := {"d2": 0, "haste": 0, "pen": 0, "splash": 0, "forced_crit": false}
	if active_fx.is_empty():
		return mod
	var mark_idx := -1
	for fx in active_fx:
		if cell not in fx.cells:
			continue
		mod.d2 += fx.d2_bonus_milli
		mod.haste += fx.haste_milli
		mod.pen += fx.armor_pen_milli
		mod.splash += fx.splash_add
		if fx.mark_enemy_uid > 0:
			for i in targets.size():
				if targets[i].enemy_uid == fx.mark_enemy_uid:
					mark_idx = i
					break
		if not mod.forced_crit and fx.crit_cells.get(cell, 0) > 0:
			mod.forced_crit = true
			var left: int = fx.crit_cells[cell] - 1
			if left <= 0:
				fx.crit_cells.erase(cell)
			else:
				fx.crit_cells[cell] = left
	mod.splash = mini(MAX_SPLASH_BONUS, mod.splash)
	if mark_idx > 0:
		targets.push_front(targets.pop_at(mark_idx))
	return mod


func tick(world: RefCounted, heat_before: int, events: Array) -> void:
	if not unlocked:
		return
	gcd = maxi(0, gcd - 1)
	recycle_cd = maxi(0, recycle_cd - 1)
	var i := 0
	while i < active_fx.size():
		var fx: Dictionary = active_fx[i]
		fx.ticks_left -= 1
		if fx.ticks_left <= 0:
			active_fx.remove_at(i)
			events.append(world._event("EVT_CARD_EFFECT_ENDED", {
				"fx_uid": fx.fx_uid, "card_id": fx.card_id, "source_cell": fx.source_cell}))
		else:
			i += 1
	var decay: int = world._rules.overload_heat_decay_milli
	cool_acc += mini(heat_before, decay) if heat_before > 0 else M6_RULES.idle_cool_per_tick
	var quantum := draw_quantum(world)
	while hand.size() < M6_RULES.hand_max and (not draw_pile.is_empty() or not discard_pile.is_empty()) and cool_acc >= quantum:
		cool_acc -= quantum
		_draw_one(world, events)
	if hand.size() >= M6_RULES.hand_max or (draw_pile.is_empty() and discard_pile.is_empty()):
		cool_acc = mini(cool_acc, quantum)


func clear_wave(world: RefCounted, reason: String, events: Array) -> void:
	var was_unlocked := unlocked
	_reset_wave()
	if was_unlocked:
		events.append(world._event("EVT_CARD_HAND_CLEARED", {"reason": reason}))


func snapshot(world: RefCounted) -> Dictionary:
	var redline: bool = world.overload.heat >= M6_RULES.redline_heat_milli
	var hand_view := []
	for card in hand:
		var spec: Dictionary = _specs[card.card_id]
		var offline := _is_offline(world, card.source_cell)
		var played: int = wave_plays.get(card.card_id, 0)
		var eff_delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
		var will_overheat: bool = eff_delta >= 0 and world.overload.heat + eff_delta >= GridDag.SCALE
		hand_view.append({
			"card_uid": card.card_uid, "card_id": card.card_id, "source_cell": card.source_cell,
			"offline": offline, "plays_left": -1 if spec.max_plays_per_wave == 0 else maxi(0, spec.max_plays_per_wave - played),
			"heat_delta": spec.heat_delta_milli, "redline_heat_delta": spec.redline_heat_delta_milli,
			"affordable": unlocked and not offline and not will_overheat and (eff_delta >= 0 or world.overload.heat >= M6_RULES.vent_min_heat_milli) and (spec.wall_cost <= 0 or world.wall_hp - spec.wall_cost >= 1) and (spec.max_plays_per_wave <= 0 or played < spec.max_plays_per_wave) and (spec.target_type != "ENEMY" or not world.enemies.is_empty()) and gcd == 0,
			"will_overheat": will_overheat, "redline_active": redline})
	var fx_view := []
	for fx in active_fx:
		fx_view.append(fx.duplicate(true))
	return {
		"cards_unlocked": unlocked if world.phase == "COMBAT" else (world.phase != "HUB" and is_unlocked(world)),
		"cards_hand": hand_view, "cards_next": {} if draw_pile.is_empty() else draw_pile[0].duplicate(),
		"cards_draw_count": draw_pile.size(), "cards_discard_count": discard_pile.size(),
		"cards_cool_acc": cool_acc, "cards_draw_quantum": draw_quantum(world),
		"cards_gcd_left": gcd, "cards_recycle_cd_left": recycle_cd, "cards_active_fx": fx_view}


static func _pack(pile: Array) -> String:
	var parts := PackedStringArray()
	for card in pile:
		parts.append("%d.%d.%d" % [card.card_uid, card.card_id, card.source_cell])
	return ",".join(parts)


func hash_tail() -> String:
	var fx_parts := PackedStringArray()
	for fx in active_fx:
		var ck: Array = fx.crit_cells.keys()
		ck.sort()
		var crits := PackedStringArray()
		for c in ck:
			crits.append("%d=%d" % [c, fx.crit_cells[c]])
		var cp := PackedStringArray()
		for c in fx.cells:
			cp.append(str(c))
		fx_parts.append("%d.%d.%d.%d.%d.%d.%d.%d.%d.%s.%s" % [
			fx.fx_uid, fx.card_id, fx.source_cell, fx.ticks_left, int(fx.redline),
			fx.mark_enemy_uid, fx.slow_milli, fx.lane_min_milli, fx.lane_max_milli,
			";".join(crits), ";".join(cp)])
	var wk: Array = wave_plays.keys()
	wk.sort()
	var w_parts := PackedStringArray()
	for cid in wk:
		w_parts.append("%d=%d" % [cid, wave_plays[cid]])
	return "|M6:%d:%d:%d:%d:%d:%d:H:%s:D:%s:X:%s:F:%s:W:%s" % [
		card_rng.state, cool_acc, next_uid, next_fx, gcd, recycle_cd,
		_pack(hand), _pack(draw_pile), _pack(discard_pile), ",".join(fx_parts), ",".join(w_parts)]
