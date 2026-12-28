class_name GridDag
extends RefCounted
## Evaluation owns all derived values. Item dictionaries are read-only even on previews.
const SIZE := 48
const SCALE := 1000

var _neighbors: Array[Array] = []
var _modules: Dictionary
var _rules: Dictionary
var _relics: Dictionary
var _reach_two: Array[Array] = []


func _init(rules: Dictionary, modules: Dictionary, relics: Dictionary) -> void:
	_rules = rules
	_modules = modules
	_relics = relics
	for cell in SIZE:
		var adjacent := _ring(cell, 1)
		_neighbors.append(adjacent)
		_reach_two.append(adjacent + _ring(cell, 2))


func _ring(cell: int, distance: int) -> Array:
	var cols: int = _rules.grid_cols
	var result := []
	if cell >= cols * distance:
		result.append(cell - cols * distance)
	if cell % cols + distance < cols:
		result.append(cell + distance)
	if cell + cols * distance < SIZE:
		result.append(cell + cols * distance)
	if cell % cols >= distance:
		result.append(cell - distance)
	return result


func relic_value(grid: Array, cell: int, stacks: int) -> int:
	var item: Dictionary = grid[cell]
	var spec: Dictionary = _relics[item.template_id]
	var value: int = spec.base_value * (SCALE + stacks * spec.refine_bonus_per_stack_milli) / SCALE
	if item.cracked:
		value /= 2
	if spec.pair_bonus_milli > 0:
		for dest in _neighbors[cell]:
			if grid[dest] != null and grid[dest].kind == "RELIC":
				return value * (SCALE + spec.pair_bonus_milli) / SCALE
	return value


func is_relic_escorted(grid: Array, cell: int, active_cells: Array) -> bool:
	if cell in active_cells:
		return true
	for dest in _neighbors[cell]:
		if dest not in active_cells:
			continue
		var peer = grid[dest]
		if peer != null and peer.kind == "MODULE" and _modules[peer.template_id].dag_tier in [0, 1]:
			return true
	return false


func prd_coefficient(rate: int) -> int:
	var table: Array = _rules.prd_crit_c_table_milli
	if rate <= 0:
		return 1
	var first: Dictionary = table[0]
	if rate <= first.nominal_milli:
		return maxi(1, rate * first.c_milli / first.nominal_milli)
	for i in range(1, table.size()):
		var hi: Dictionary = table[i]
		if rate <= hi.nominal_milli:
			var lo: Dictionary = table[i - 1]
			var span: int = hi.nominal_milli - lo.nominal_milli
			return maxi(1, lo.c_milli + (hi.c_milli - lo.c_milli) * (rate - lo.nominal_milli) / span)
	return table.back().c_milli


func _turret(grid: Array, cell: int, spec: Dictionary, meta_bonus: int, buffs: Array, preview_only: bool) -> Dictionary:
	var damage_bonus := 0
	var haste := 0
	var crit: int = spec.base_crit_rate_milli
	var crit_damage: int = _rules.base_crit_dmg_bonus_milli
	var pen: int = spec.base_armor_pen_milli
	var slow: int = spec.slow_milli
	var duration: int = spec.slow_ticks
	# Local modifiers never create a power edge or activate an unpowered turret.
	for dest in _neighbors[cell]:
		var item = grid[dest]
		if item == null:
			continue
		if item.kind == "RELIC":
			damage_bonus -= _relics[item.template_id].neighbor_turret_dmg_penalty_milli
		elif _modules[item.template_id].dag_tier == 0:
			damage_bonus += _modules[item.template_id].aura_dmg_bonus_milli
	for aura in buffs:
		damage_bonus += aura.aura_dmg_bonus_milli
		haste += aura.aura_haste_milli
		crit += aura.aura_crit_rate_milli
		crit_damage += aura.aura_crit_dmg_milli
		if preview_only:
			continue
		pen += aura.aura_armor_pen_milli
		slow = maxi(slow, aura.aura_slow_milli)
		duration = maxi(duration, aura.aura_slow_ticks)
	crit = mini(SCALE, crit)
	var d1: int = spec.base_damage * (SCALE + meta_bonus) / SCALE
	var mult := SCALE + damage_bonus
	var d2 := d1 * maxi(_rules.min_dmg_mult_milli, mult) / SCALE
	var interval_milli := maxi(_rules.min_attack_interval_ticks * SCALE,
		spec.base_interval_ticks * SCALE * SCALE / (SCALE + haste))
	var interval := (interval_milli + SCALE - 1) / SCALE
	var expected: int = d2 * (SCALE + crit * crit_damage / SCALE)
	var dps: int = expected * _rules.tick_hz * SCALE / interval_milli
	if preview_only:
		return {"dps": dps, "splash": spec.splash_targets}
	return {
		"cell": cell, "module_id": spec.id, "d2": d2, "interval": interval, "interval_milli": interval_milli,
		"d1": d1, "mult": mult, "crit_damage": crit_damage, "target_mode": spec.target_mode,
		"armor_pen_milli": mini(_rules.max_armor_pen_milli, pen),
		"slow_milli": mini(_rules.max_slow_milli, slow), "slow_ticks": duration,
		"ramp": spec.kill_ramp_dmg_milli, "stack_cap": spec.kill_ramp_max_stacks,
		"crit_rate": crit, "prd_c": prd_coefficient(crit), "splash": spec.splash_targets,
		"dps": dps,
	}


func preview(grid: Array, item: Dictionary, from_cell: int, to_cell: int, meta_bonus: int) -> Dictionary:
	var trial := grid.duplicate()
	if from_cell >= 0:
		trial[from_cell] = grid[to_cell]
	trial[to_cell] = item
	return evaluate(trial, meta_bonus, true)


func evaluate(grid: Array, meta_bonus: int, preview_only := false, phantom_cells: Dictionary = {}) -> Dictionary:
	var active := {}
	var links := []
	var buffs := {}
	var increments := {}
	var turrets := []
	var dps := 0
	var splash := 0
	var value := 0
	var gain := 0

	# 1. Only sources (and temporary phantom bridges) energize tier 1.
	for cell in SIZE:
		var item = grid[cell]
		if item == null or item.kind != "MODULE" or _modules[item.template_id].dag_tier != 0:
			continue
		active[cell] = true
		var reach := _reach_two if _modules[item.template_id].power_reach == 2 else _neighbors
		for dest in reach[cell]:
			var target = grid[dest]
			if target == null or target.kind != "MODULE":
				continue
			var spec: Dictionary = _modules[target.template_id]
			if spec.dag_tier == 1:
				active[dest] = true
				var kind := "POWER_CATALYST" if spec.role == "TIER_1_CATALYST" else "POWER_REFINER"
				links.append({"from_cell": cell, "to_cell": dest, "kind": kind})
	if not phantom_cells.is_empty():
		for cell in SIZE:
			if phantom_cells.has(cell) and not active.has(cell):
				var item = grid[cell]
				if item != null and item.kind == "MODULE" and _modules[item.template_id].dag_tier == 1:
					active[cell] = true

	# 2. A powered intermediary emits once even if powered by multiple sources.
	for cell in SIZE:
		if not active.has(cell):
			continue
		var spec: Dictionary = _modules[grid[cell].template_id]
		if spec.dag_tier != 1:
			continue
		for dest in _neighbors[cell]:
			var target = grid[dest]
			if target == null:
				continue
			var kind: String
			if spec.role == "TIER_1_REFINER" and target.kind == "RELIC":
				kind = "REFINE_RELIC"
				increments[dest] = increments.get(dest, 0) + spec.refine_stacks_per_wave
			elif spec.role == "TIER_1_CATALYST" and target.kind == "MODULE" and _modules[target.template_id].dag_tier == 2:
				kind = "BUFF_TURRET"
				if not buffs.has(dest):
					buffs[dest] = []
				buffs[dest].append(spec)
			else:
				continue
			links.append({"from_cell": cell, "to_cell": dest, "kind": kind})

	# 3. Resolve sinks in firing order. Cap the combined gain per relic.
	var cells := []
	for cell in SIZE:
		var item = grid[cell]
		if item == null:
			continue
		if item.kind == "RELIC":
			var current := relic_value(grid, cell, item.refine_stacks)
			value += current
			if increments.has(cell):
				active[cell] = true
				var stacks := mini(_relics[item.template_id].max_refine_stacks, item.refine_stacks + increments[cell])
				gain += relic_value(grid, cell, stacks) - current
		elif item.kind == "MODULE" and _modules[item.template_id].dag_tier == 2 and (buffs.has(cell) or phantom_cells.has(cell)):
			active[cell] = true
			var gun := _turret(grid, cell, _modules[item.template_id], meta_bonus, buffs.get(cell, []), preview_only)
			if not preview_only:
				turrets.append(gun)
			dps += gun.dps
			splash += gun.dps * gun.splash
		if active.has(cell):
			cells.append(cell)
	return {"turrets": turrets, "metrics": {
		"total_dps_milli": dps, "total_splash_dps_milli": splash,
		"expected_refine_gain_value": gain, "total_board_relic_value": value,
		"active_cells": cells, "links": links,
	}}
