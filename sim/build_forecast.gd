extends RefCounted
## On-demand PREP and reward query. The journal, grid, RNGs and snapshots stay untouched.
## Rank a short list by topology first, then verify each suggestion through the real DAG.

var _dag: GridDag
var _grid: Array
var _metrics: Dictionary
var _cells: Array
var _bonus: int
var _memo := {}


func _init(dag: GridDag, grid: Array, metrics: Dictionary, cells: Array, bonus: int) -> void:
	_dag = dag
	_grid = grid
	_metrics = metrics
	_cells = cells
	_bonus = bonus


func read(bench: Array, offers: Array, rate: int, next_rate: int) -> Dictionary:
	var values := {}
	var insured := 0
	for cell in _cells:
		var item = _grid[cell]
		if item != null and item.kind == "RELIC":
			var value := _dag.relic_value(_grid, cell, item.refine_stacks)
			values[cell] = value
			if item.insured:
				# A breach requires a leak. The first leak cracks every fragile piece.
				if _dag._relics[item.template_id].fragile and not item.cracked:
					var breach := _grid.duplicate()
					breach[cell] = item.duplicate()
					breach[cell].cracked = true
					insured += _dag.relic_value(breach, cell, item.refine_stacks)
				else:
					insured += value
	var total: int = _metrics.total_board_relic_value
	var result := {
		"values": values, "bench": {}, "offers": {},
		"extract": total * rate / GridDag.SCALE,
		"next": (total + _metrics.expected_refine_gain_value) * next_rate / GridDag.SCALE,
		"vault": insured * _dag._rules.failed_vault_multiplier_milli / GridDag.SCALE,
	}
	for id in offers:
		result.offers[id] = _suggest({"template_id": id, "kind": "MODULE"})
	if offers.is_empty():
		for item in bench:
			result.bench[item.instance_id] = _suggest(item)
	return result


func _suggest(item: Dictionary) -> Dictionary:
	var key := Vector3i(item.template_id, item.get("refine_stacks", 0), int(item.get("cracked", false)))
	if _memo.has(key):
		return _memo[key]
	var best := {"template_id": item.template_id, "cell": -1}
	var rank := 0
	var candidates := []
	for cell in _cells:
		var old = _grid[cell]
		if old != null and (old.kind == "RELIC" or old.template_id == item.template_id):
			continue
		var score := _fit(cell, item)
		if score > 0:
			candidates.append(Vector2i(cell, score + (20 if old == null else 0)))
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y if a.y != b.y else a.x < b.x)
	for candidate in candidates.slice(0, 4):
		var cell: int = candidate.x
		var trial: Dictionary = _dag.preview(_grid, item, -1, cell, _bonus).metrics
		var dps: int = trial.total_dps_milli - _metrics.total_dps_milli
		var splash: int = trial.total_splash_dps_milli - _metrics.total_splash_dps_milli
		var gain: int = trial.expected_refine_gain_value - _metrics.expected_refine_gain_value
		var pair := 0
		if item.kind == "RELIC":
			var alone := []
			alone.resize(GridDag.SIZE)
			alone[cell] = item
			pair = trial.total_board_relic_value - _metrics.total_board_relic_value - _dag.relic_value(alone, cell, item.refine_stacks)
		var output := maxi(dps, splash)
		if output <= 0 and gain <= 0 and pair <= 0:
			continue
		if trial.total_dps_milli == 0 and _metrics.total_dps_milli > 0:
			continue
		var score := maxi(output, 0) + (maxi(gain, 0) + pair) * GridDag.SCALE
		if _grid[cell] == null:
			score += 100000000
		if score > rank:
			rank = score
			best = {"template_id": item.template_id, "cell": cell, "replace": _grid[cell] != null,
				"dps": dps, "splash": splash, "gain": gain, "pair": pair}
	_memo[key] = best
	return best


func _fit(cell: int, item: Dictionary) -> int:
	var spec: Dictionary = _dag._modules.get(item.template_id, {})
	var score := 0
	var reach: Array = _dag._reach_two[cell] if spec.get("power_reach", 1) == 2 else _dag._neighbors[cell]
	for dest in reach:
		var neighbor = _grid[dest]
		if neighbor == null:
			continue
		var peer: Dictionary = _dag._modules.get(neighbor.template_id, {})
		if item.kind == "RELIC":
			if peer.get("role") == "TIER_1_REFINER" and dest in _metrics.active_cells:
				score += 3
			if neighbor.kind == "RELIC" and (_dag._relics[item.template_id].pair_bonus_milli > 0 or _dag._relics[neighbor.template_id].pair_bonus_milli > 0):
				score += 2
		elif spec.dag_tier == 0:
			if peer.get("dag_tier") == 1 or (peer.get("dag_tier") == 2 and dest in _dag._neighbors[cell]):
				score += 1
		elif spec.dag_tier == 2:
			if peer.get("role") == "TIER_1_CATALYST" and dest in _metrics.active_cells:
				score += 2
		elif spec.role == "TIER_1_REFINER" and neighbor.kind == "RELIC":
			score += 2
		elif spec.role == "TIER_1_CATALYST" and peer.get("dag_tier") == 2:
			score += 2
	return score
