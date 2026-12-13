class_name GridDag
extends RefCounted
## Evaluation owns all derived values. Item dictionaries are read-only even on previews.
const SIZE := 48
const SCALE := 1000

var _neighbors: Array[Array] = []
var _modules: Dictionary
var _rules: Dictionary
var _relic: Dictionary


func _init(rules: Dictionary, modules: Dictionary, relic: Dictionary) -> void:
	_rules = rules
	_modules = modules
	_relic = relic
	for cell in SIZE:
		var adjacent := []
		if cell >= 8:
			adjacent.append(cell - 8)
		if cell % 8 < 7:
			adjacent.append(cell + 1)
		if cell < SIZE - 8:
			adjacent.append(cell + 8)
		if cell % 8 > 0:
			adjacent.append(cell - 1)
		_neighbors.append(adjacent)


func relic_value(stacks: int) -> int:
	return _relic.base_value * (SCALE + stacks * _relic.refine_bonus_per_stack_milli) / SCALE


func prd_coefficient(rate: int) -> int:
	var coefficient := maxi(1, rate * 4 / 50)
	for row in _rules.prd_crit_c_table_milli:
		if rate < row.nominal_milli:
			break
		coefficient = row.c_milli
	return coefficient


func _turret(cell: int, spec: Dictionary, meta_bonus: int, buffs: Array) -> Dictionary:
	var damage_bonus := 0
	var haste := 0
	var crit: int = spec.base_crit_rate_milli
	for aura in buffs:
		damage_bonus += aura.aura_dmg_bonus_milli
		haste += aura.aura_haste_milli
		crit += aura.aura_crit_rate_milli
	crit = mini(SCALE, crit)
	var d1: int = spec.base_damage * (SCALE + meta_bonus) / SCALE
	var d2 := d1 * (SCALE + damage_bonus) / SCALE
	var interval := maxi(_rules.min_attack_interval_ticks,
		spec.base_interval_ticks * SCALE / (SCALE + haste))
	var expected: int = d2 * (SCALE + crit * _rules.base_crit_dmg_bonus_milli / SCALE)
	return {
		"cell": cell, "module_id": spec.id, "d2": d2, "interval": interval,
		"prd_c": prd_coefficient(crit), "splash": spec.splash_targets,
		"dps": expected * _rules.tick_hz / interval,
	}


func preview(grid: Array, item: Dictionary, from_cell: int, to_cell: int, meta_bonus: int) -> Dictionary:
	var trial := grid.duplicate()
	if from_cell >= 0:
		trial[from_cell] = grid[to_cell]
	trial[to_cell] = item
	return evaluate(trial, meta_bonus)


func evaluate(grid: Array, meta_bonus: int) -> Dictionary:
	var active := {}
	var links := []
	var buffs := {}
	var increments := {}
	var turrets := []
	var dps := 0
	var splash := 0
	var value := 0
	var gain := 0

	# 1. Only sources energize tier 1.
	for cell in SIZE:
		var item = grid[cell]
		if item == null or item.kind != "MODULE" or _modules[item.template_id].dag_tier != 0:
			continue
		active[cell] = true
		for dest in _neighbors[cell]:
			var target = grid[dest]
			if target == null or target.kind != "MODULE":
				continue
			var spec: Dictionary = _modules[target.template_id]
			if spec.dag_tier == 1:
				active[dest] = true
				var kind := "POWER_CATALYST" if spec.role == "TIER_1_CATALYST" else "POWER_REFINER"
				links.append({"from_cell": cell, "to_cell": dest, "kind": kind})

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
			var current := relic_value(item.refine_stacks)
			value += current
			if increments.has(cell):
				active[cell] = true
				var stacks := mini(_relic.max_refine_stacks, item.refine_stacks + increments[cell])
				gain += relic_value(stacks) - current
		elif buffs.has(cell):
			active[cell] = true
			var gun := _turret(cell, _modules[item.template_id], meta_bonus, buffs[cell])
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
