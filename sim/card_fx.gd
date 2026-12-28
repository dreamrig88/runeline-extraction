extends RefCounted
## Pure M7 directive effect engine: validation, scopes, play execution, and |M7: hash tail.
const VALID_TARGETS := ["TURRET", "CELL", "GRID_ANY", "ENEMY", "GLOBAL", "SOURCE", "RECYCLE"]
const MAX_KILL_PULSE_SHAVE := 750


static func is_turret(world: RefCounted, cell: int) -> bool:
	var item = world.grid[cell]
	return item != null and item.kind == "MODULE" and world._modules[item.template_id].dag_tier == 2


static func is_offline(world: RefCounted, cell: int) -> bool:
	return cell == world.overload.offline or cell not in world.metrics.active_cells


static func has_effect(spec: Dictionary, kind: String, redline: bool) -> bool:
	var list: Array = spec.redline_effects if redline else spec.effects
	for eff in list:
		if eff.kind == kind:
			return true
	return false


static func resolve_enemy(world: RefCounted, uid: int, lane_milli: int) -> Dictionary:
	for enemy in world.enemies:
		if enemy.enemy_uid == uid:
			return enemy
	var best: Dictionary = world.enemies[0]
	var best_dist := absi(best.lane_pos_milli - lane_milli)
	for i in range(1, world.enemies.size()):
		var enemy: Dictionary = world.enemies[i]
		var dist := absi(enemy.lane_pos_milli - lane_milli)
		if dist < best_dist or (dist == best_dist and enemy.enemy_uid < best.enemy_uid):
			best = enemy
			best_dist = dist
	return best


static func validate_play(cards: RefCounted, world: RefCounted, p: Dictionary) -> String:
	if not p.get("card_uid") is int or p.card_uid < 1 or not p.get("target_type") is String or p.target_type not in VALID_TARGETS:
		return "INVALID_PAYLOAD"
	if p.has("target_cell") and (not p.target_cell is int or p.target_cell < -1 or p.target_cell >= GridDag.SIZE):
		return "INVALID_PAYLOAD"
	if p.has("target_enemy_uid") and (not p.target_enemy_uid is int or p.target_enemy_uid < 0):
		return "INVALID_PAYLOAD"
	if p.has("target_lane_milli") and (not p.target_lane_milli is int or p.target_lane_milli < 0 or p.target_lane_milli > world._rules.lane_length_milli):
		return "INVALID_PAYLOAD"
	if cards.is_draft_open():
		return "DRAFT_ACTIVE"
	if not cards.unlocked:
		return "CARD_LOCKED"
	var idx: int = cards.hand_index(p.card_uid)
	if idx < 0:
		return "CARD_NOT_IN_HAND"
	var locked: bool = cards.is_heat_locked()
	if cards.gcd > 0 and not locked:
		return "CARD_GCD"
	var spec: Dictionary = cards._specs[cards.hand[idx].card_id]
	if p.target_type != spec.target_type:
		return "CARD_TARGET_MISMATCH"
	if spec.max_plays_per_wave > 0 and cards.wave_plays.get(spec.id, 0) >= spec.max_plays_per_wave:
		return "CARD_WAVE_LIMIT"
	var cell: int = p.get("target_cell", -1)
	match spec.target_type:
		"TURRET":
			if cell < 0 or cell not in world.unlocked_cells or not is_turret(world, cell):
				return "CARD_BAD_TARGET"
			if is_offline(world, cell):
				return "CARD_SOURCE_OFFLINE"
		"CELL":
			if cell < 0 or cell not in world.unlocked_cells or world.grid[cell] == null:
				return "CARD_BAD_TARGET"
			if spec.scope == "ADJ":
				if world.grid[cell].kind == "MODULE" and is_offline(world, cell):
					return "CARD_SOURCE_OFFLINE"
			elif is_offline(world, cell):
				return "CARD_SOURCE_OFFLINE"
		"GRID_ANY":
			if cell < 0 or cell not in world.unlocked_cells:
				return "CARD_BAD_TARGET"
		"ENEMY":
			if world.enemies.is_empty():
				return "CARD_NO_TARGET"
	var redline: bool = world.overload.heat >= cards._rules.redline_heat_milli or cards.keep_redline_charges > 0 or locked
	var raw_delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
	var is_lock_card := has_effect(spec, "HEAT_LOCK", redline)
	var zero_cost: bool = cards.double_cast_charges > 0 and not is_lock_card
	if not locked and not is_lock_card:
		if raw_delta < 0 and world.overload.heat < cards._rules.vent_min_heat_milli:
			return "CARD_NOTHING_TO_VENT"
		if raw_delta > 0 and not zero_cost and world.overload.heat + raw_delta >= GridDag.SCALE:
			return "CARD_OVERHEAT"
	if spec.wall_cost > 0 and world.wall_hp - spec.wall_cost < 1:
		return "CARD_WALL_TOO_LOW"
	return ""


static func _area_3x3(world: RefCounted, center: int) -> Array:
	var cols: int = world._rules.grid_cols
	var rows: int = world._rules.grid_rows
	var r0: int = center / cols
	var c0: int = center % cols
	var cells := []
	for dr in [-1, 0, 1]:
		var r: int = r0 + dr
		if r < 0 or r >= rows:
			continue
		for dc in [-1, 0, 1]:
			var c: int = c0 + dc
			if c < 0 or c >= cols:
				continue
			var idx: int = r * cols + c
			if idx in world.unlocked_cells:
				cells.append(idx)
	cells.sort()
	return cells


static func _nearest_furnace(world: RefCounted, center: int) -> Array:
	var cols: int = world._rules.grid_cols
	var r0: int = center / cols
	var c0: int = center % cols
	var best_cell := -1
	var best_dist := 999
	for cell in GridDag.SIZE:
		var item = world.grid[cell]
		if item == null or item.kind != "MODULE" or world._modules[item.template_id].dag_tier != 0:
			continue
		var dist := absi(cell / cols - r0) + absi(cell % cols - c0)
		if dist < best_dist or (dist == best_dist and cell < best_cell):
			best_dist = dist
			best_cell = cell
	return [best_cell] if best_cell >= 0 else []


static func _scope_cells(world: RefCounted, scope: String, cell: int) -> Array:
	match scope:
		"SINGLE": return [cell]
		"BRANCH":
			var route: Dictionary = world.overload.branch(world, cell)
			return route.cells.duplicate() if not route.is_empty() else [cell]
		"ADJ":
			var cells := [cell]
			for n in world._dag._neighbors[cell]:
				if n in world.metrics.active_cells:
					cells.append(n)
			cells.sort()
			return cells
		"AREA_3X3": return _area_3x3(world, cell)
		"ALL_ACTIVE": return world.metrics.active_cells.duplicate()
	return []


static func apply_slow_zone(world: RefCounted, fx: Dictionary) -> void:
	var slow := mini(world._rules.max_slow_milli, fx.slow_milli)
	for enemy in world.enemies:
		if enemy.lane_pos_milli >= fx.lane_min_milli and enemy.lane_pos_milli <= fx.lane_max_milli:
			enemy.slow_milli = maxi(enemy.slow_milli, slow)
			enemy.slow_ticks = maxi(enemy.slow_ticks, fx.ticks_left)


static func _try_refine_boost(world: RefCounted, center: int, amount: int, events: Array) -> bool:
	if world.extraction_active:
		return false
	var scope := [center]
	for n in world._dag._neighbors[center]:
		scope.append(n)
	scope.sort()
	for c in scope:
		var item = world.grid[c]
		if item == null or item.kind != "RELIC":
			continue
		var max_stacks: int = world._relics[item.template_id].max_refine_stacks
		if item.refine_stacks >= max_stacks:
			continue
		var old: int = item.refine_stacks
		item.refine_stacks = mini(max_stacks, old + amount)
		item.peak_refine = maxi(item.peak_refine, item.refine_stacks)
		events.append(world._event("EVT_RELIC_REFINED", {
			"cell": c, "instance_id": item.instance_id, "old_stacks": old,
			"new_stacks": item.refine_stacks, "new_base_value": world._dag.relic_value(world.grid, c, item.refine_stacks)}))
		return true
	return false


static func play(cards: RefCounted, world: RefCounted, p: Dictionary, events: Array) -> void:
	var card: Dictionary = cards.hand.pop_at(cards.hand_index(p.card_uid))
	var luid: int = card.get("loadout_uid", 0)
	if luid > 0:
		world.armory.mark_consumed(luid)
	var spec: Dictionary = cards._specs[card.card_id]
	var locked_before: bool = cards.is_heat_locked()
	var natural_redline: bool = world.overload.heat >= cards._rules.redline_heat_milli or locked_before
	var used_keep: bool = not natural_redline and cards.keep_redline_charges > 0
	var redline: bool = natural_redline or used_keep
	if used_keep:
		cards.keep_redline_charges -= 1
	var is_lock_card: bool = has_effect(spec, "HEAT_LOCK", redline)
	var double_cast: bool = cards.double_cast_charges > 0 and not is_lock_card
	if double_cast:
		cards.double_cast_charges -= 1
	var casts := 2 if double_cast else 1
	var heat_before: int = world.overload.heat
	var raw_delta: int = spec.redline_heat_delta_milli if redline else spec.heat_delta_milli
	var applied_delta := 0
	if not locked_before and not is_lock_card:
		var eff_delta := 0 if (double_cast and raw_delta > 0) else raw_delta
		world.overload.heat = clampi(heat_before + eff_delta, 0, GridDag.SCALE - 1)
		applied_delta = world.overload.heat - heat_before
	if spec.wall_cost > 0:
		world.wall_hp -= spec.wall_cost
	cards.wave_plays[card.card_id] = cards.wave_plays.get(card.card_id, 0) + 1
	var target_cell: int = p.get("target_cell", -1) if spec.target_type in ["TURRET", "CELL", "GRID_ANY"] else -1
	var target_enemy_uid := 0
	var target_lane_milli := 0
	if spec.target_type == "ENEMY":
		var enemy := resolve_enemy(world, p.get("target_enemy_uid", 0), p.get("target_lane_milli", 0))
		target_enemy_uid = enemy.enemy_uid
		target_lane_milli = enemy.lane_pos_milli
	var affected := _scope_cells(world, spec.scope, target_cell)
	var linked := []
	var duration: int = spec.redline_duration_ticks if redline else spec.duration_ticks
	var fx := {
		"fx_uid": cards.next_fx, "card_id": card.card_id, "target_cell": target_cell,
		"scope": spec.scope, "cells": affected, "linked_cells": linked,
		"ticks_left": duration, "duration_ticks": duration, "redline": redline, "double_cast": double_cast,
		"d2_bonus_milli": 0, "apex_d2_bonus_milli": 0, "apex_cap": false,
		"haste_milli": 0, "armor_pen_milli": 0, "armor_ignore": false,
		"splash_add": 0, "crit_rate_milli": 0, "crit_all": false, "crit_cells": {},
		"mark_enemy_uid": 0, "slow_milli": 0, "lane_min_milli": 0, "lane_max_milli": 0,
		"echo_mult_milli": 0, "echo_count": 0,
		"kill_pulse_mult": 0, "kill_pulse_shave": 0, "kill_pulse_radius": 0,
		"phantom_link": false, "stasis_mult_milli": 0, "stasis_recorded": {},
		"heat_lock_milli": 0, "heat_unlock_milli": 0}
	cards.next_fx += 1
	var need_recompute := false
	var pending_refine := 0
	for eff in (spec.redline_effects if redline else spec.effects):
		match eff.kind:
			"D2_MULT": fx.d2_bonus_milli += eff.value_milli * casts
			"APEX_D2_MULT":
				fx.apex_cap = true
				fx.apex_d2_bonus_milli += eff.value_milli * casts
			"HASTE": fx.haste_milli += eff.value_milli * casts
			"ARMOR_PEN_ADD": fx.armor_pen_milli += eff.value_milli * casts
			"ARMOR_IGNORE": fx.armor_ignore = true
			"SPLASH_ADD": fx.splash_add += eff.param * casts
			"CRIT_RATE_ADD": fx.crit_rate_milli += eff.value_milli * casts
			"CRIT_ALL": fx.crit_all = true
			"RELOAD_NOW":
				for c in affected:
					if is_turret(world, c):
						world.grid[c].cooldown = 0
						world.grid[c].cooldown_milli = 0
			"CRIT_FORCE_NEXT":
				for c in affected:
					if is_turret(world, c):
						fx.crit_cells[c] = fx.crit_cells.get(c, 0) + casts
			"RETARGET_MARK": fx.mark_enemy_uid = target_enemy_uid
			"SLOW_ZONE":
				fx.slow_milli = maxi(fx.slow_milli, mini(world._rules.max_slow_milli, eff.value_milli * casts))
				if spec.target_type == "GLOBAL":
					fx.lane_max_milli = world._rules.lane_length_milli
					fx.lane_min_milli = maxi(0, fx.lane_max_milli - eff.param)
					target_lane_milli = fx.lane_max_milli
				else:
					var half: int = eff.param / 2
					fx.lane_min_milli = maxi(0, target_lane_milli - half)
					fx.lane_max_milli = mini(world._rules.lane_length_milli, target_lane_milli + half)
			"ECHO_SPLIT":
				fx.echo_mult_milli = eff.value_milli
				fx.echo_count += eff.param * casts
			"HEAT_CONVERT":
				var conv := mini(eff.param, heat_before * eff.value_milli / GridDag.SCALE)
				fx.d2_bonus_milli += conv * casts
			"KEEP_REDLINE_NEXT": cards.keep_redline_charges += eff.param * casts
			"PHANTOM_LINK":
				fx.phantom_link = true
				linked = _nearest_furnace(world, target_cell)
				fx.linked_cells = linked
				need_recompute = true
			"ON_KILL_PULSE":
				fx.kill_pulse_mult += eff.value_milli * casts
				fx.kill_pulse_shave = mini(MAX_KILL_PULSE_SHAVE, fx.kill_pulse_shave + eff.value_milli * casts)
				fx.kill_pulse_radius = maxi(fx.kill_pulse_radius, eff.param)
			"REFINE_BOOST": pending_refine = maxi(pending_refine, eff.param)
			"FUNNEL_ALL":
				fx.apex_cap = true
				for c in world.metrics.active_cells:
					if c != target_cell and world.grid[c] != null and world.grid[c].kind == "MODULE" and c != world.overload.offline:
						linked.append(c)
						if linked.size() >= eff.param:
							break
				fx.linked_cells = linked
				fx.apex_d2_bonus_milli += linked.size() * eff.value_milli * casts
			"STASIS_RECORD":
				var half_w: int = eff.param / 2
				fx.lane_min_milli = maxi(0, target_lane_milli - half_w)
				fx.lane_max_milli = mini(world._rules.lane_length_milli, target_lane_milli + half_w)
				fx.stasis_mult_milli = eff.value_milli * casts
			"HEAT_LOCK":
				fx.heat_lock_milli = eff.value_milli
				fx.heat_unlock_milli = eff.param
				world.overload.heat = eff.value_milli
				applied_delta = world.overload.heat - heat_before
			"DOUBLE_NEXT_CARD": cards.double_cast_charges += eff.param
	cards.gcd = 0 if (is_lock_card or locked_before) else cards._rules.card_gcd_ticks
	if fx.slow_milli > 0:
		apply_slow_zone(world, fx)
	if duration > 0:
		cards.active_fx.append(fx)
	events.append(world._event("EVT_CARD_PLAYED", {
		"card_uid": card.card_uid, "card_id": card.card_id, "rarity": spec.rarity,
		"target_cell": target_cell, "target_type": p.target_type, "redline": redline,
		"double_cast": double_cast, "heat_delta_milli": applied_delta,
		"heat_after_milli": world.overload.heat, "affected_cells": affected.duplicate(),
		"linked_cells": linked.duplicate(), "target_enemy_uid": target_enemy_uid,
		"target_lane_milli": target_lane_milli, "duration_ticks": duration}))
	if pending_refine > 0 and _try_refine_boost(world, target_cell, pending_refine, events):
		need_recompute = true
	if need_recompute:
		world._recompute(events)


static func hash_tail_m7(cards: RefCounted) -> String:
	var h_parts := PackedStringArray()
	for card in cards.hand:
		h_parts.append("%d.%d" % [card.card_uid, card.card_id])
	var o_parts := PackedStringArray()
	for o in cards.draft_offer:
		o_parts.append("%d.%d.%s" % [o.slot, o.card_id, o.rarity])
	var fx_parts := PackedStringArray()
	for fx in cards.active_fx:
		var ck: Array = fx.crit_cells.keys()
		ck.sort()
		var crits := PackedStringArray()
		for c in ck:
			crits.append("%d=%d" % [c, fx.crit_cells[c]])
		var sk: Array = fx.stasis_recorded.keys()
		sk.sort()
		var stasis := PackedStringArray()
		for uid in sk:
			stasis.append("%d=%d" % [uid, fx.stasis_recorded[uid]])
		var cp := PackedStringArray()
		for c in fx.cells:
			cp.append(str(c))
		var lp := PackedStringArray()
		for c in fx.linked_cells:
			lp.append(str(c))
		fx_parts.append("%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%s.%s.%s.%s" % [
			fx.fx_uid, fx.card_id, fx.target_cell, fx.ticks_left, int(fx.redline), int(fx.double_cast),
			fx.d2_bonus_milli, fx.apex_d2_bonus_milli, int(fx.apex_cap), fx.haste_milli,
			fx.armor_pen_milli, int(fx.armor_ignore), fx.splash_add, fx.crit_rate_milli, int(fx.crit_all),
			fx.mark_enemy_uid, fx.slow_milli, fx.lane_min_milli, fx.lane_max_milli,
			fx.echo_mult_milli, fx.echo_count, fx.kill_pulse_mult, fx.kill_pulse_shave, fx.kill_pulse_radius,
			int(fx.phantom_link), fx.stasis_mult_milli, fx.heat_lock_milli, fx.heat_unlock_milli,
			";".join(crits), ";".join(cp), ";".join(lp), ";".join(stasis)])
	var wk: Array = cards.wave_plays.keys()
	wk.sort()
	var w_parts := PackedStringArray()
	for cid in wk:
		w_parts.append("%d=%d" % [cid, cards.wave_plays[cid]])
	return "|M7:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:H:%s:O:%s:F:%s:W:%s" % [
		cards.card_rng.state, cards.next_uid, cards.next_fx, cards.gcd,
		cards.draft_charges_left, cards.draft_pulls_this_wave, cards.pity_counter,
		cards.resonance_milli, cards.double_cast_charges, cards.keep_redline_charges,
		",".join(h_parts), ",".join(o_parts), ",".join(fx_parts), ",".join(w_parts)]
