extends RefCounted
## All policies use public state, shared seed schedules and ordinary commands.
const CONSERVATIVE := "CONSERVATIVE"
const GREEDY_REFINE := "GREEDY_REFINE"
const DPS_GREEDY := "DPS_GREEDY"
const INSURANCE_FRAUD := "INSURANCE_FRAUD"
const LAST_MINUTE := "LAST_MINUTE"
const POLICIES := [CONSERVATIVE, GREEDY_REFINE, DPS_GREEDY, INSURANCE_FRAUD, LAST_MINUTE]
const GUNS := [200206, 200203, 200202, 200204, 200205, 200201]
const CATALYSTS := [200102, 200104, 200101, 200105, 200106]
const SOURCES := [200002, 200001, 200003]
const REFINERS := [200107, 200103]

var world := SimWorld.new()
var policy: String
var error := ""
var rules: Dictionary
var relics := {}
var upgrades := {}
var _overloads := 0
var _stripped := 0


func _init(name: String, data: Dictionary) -> void:
	policy = name
	world.init_from_data(data)
	rules = data.rules
	for spec in data.relics.relics:
		relics[spec.id] = spec
	for spec in data.meta_upgrades.upgrades:
		upgrades[spec.id] = spec


func _send(kind: String, payload: Dictionary = {}) -> void:
	if not error.is_empty():
		return
	var events := world.dispatch({"type": "CMD_" + kind, "seq": world.last_seq + 1, "payload": payload})
	if (events.is_empty() and kind != "STEP_TICKS") or (not events.is_empty() and events[0].type == "EVT_COMMAND_REJECTED"):
		error = "%s %s" % [kind, events]
	elif kind == "TRIGGER_OVERLOAD":
		if events[0].type != "EVT_OVERLOAD_TRIGGERED":
			error = "Overload failed: %s" % [events]
		_overloads += 1


func _pick() -> void:
	var order := GUNS + CATALYSTS + SOURCES + REFINERS
	if world.meta_grid_level > 0 and world.grid[21] == null:
		order = SOURCES + order
	elif policy == GREEDY_REFINE and world.meta_grid_level >= 2 and world.grid[22] == null:
		order = REFINERS + order
	elif world.grid[26] != null and world.grid[21] != null and world.grid[13] == null:
		order = CATALYSTS + order
	var choice := 0
	for id in order:
		var index := world.pending_offers.find(id)
		if index >= 0:
			choice = index
			break
	_send("PICK_REWARD", {"offer_index": choice})


func _place(item: Dictionary, cell: int) -> void:
	_send("PLACE_ITEM", {"instance_id": item.instance_id, "target_cell": cell})


func _fill(cells: Array, ids: Array) -> void:
	for cell in cells:
		if cell not in world.unlocked_cells or world.grid[cell] != null:
			continue
		for id in ids:
			var found := false
			for item in world.bench:
				if item.template_id == id:
					_place(item, cell)
					found = true
					break
			if found:
				break


func _arm() -> void:
	# Extend the starter cross symmetrically. Only deploy guns with a live link.
	_fill([21, 17], SOURCES)
	if world.grid[21] != null and world.grid[21].kind == "MODULE":
		_fill([13, 29], CATALYSTS)
		if policy == GREEDY_REFINE:
			_fill([22], REFINERS)
	if world.grid[17] != null and world.grid[17].kind == "MODULE":
		_fill([9, 25], CATALYSTS)
		if policy == GREEDY_REFINE:
			_fill([16], REFINERS)
	_fill([26, 3, 35], GUNS)
	for pair in [[13, 14, 5], [29, 30, 37], [9, 8, 1], [25, 24, 33]]:
		var item = world.grid[pair[0]]
		if item != null and item.template_id in CATALYSTS:
			var refiner_cell := 22 if pair[0] in [13, 29] else 16
			if policy == GREEDY_REFINE and world.grid[refiner_cell] != null:
				_fill([pair[2]], GUNS)
			else:
				_fill([pair[1], pair[2]], GUNS)


func _cargo(final: bool) -> void:
	var cargo := world.bench.filter(func(item): return item.kind == "RELIC")
	cargo.sort_custom(func(a, b): return relics[a.template_id].base_value > relics[b.template_id].base_value)
	var slots := []
	if policy in [CONSERVATIVE, INSURANCE_FRAUD]:
		# Match both W1 relics, adjacency and locks even after board upgrades diverge.
		slots = [26, 27]
	elif policy == LAST_MINUTE:
		slots = world.unlocked_cells.duplicate()
	elif final:
		# Keep the defense intact during ascent. Only fill unused cells.
		for cell in world.unlocked_cells:
			if world.grid[cell] == null:
				slots.append(cell)
	elif world.meta_grid_level == 0:
		slots = [26, 27] if policy == GREEDY_REFINE else [26]
	elif world.meta_grid_level == 1:
		slots = [25, 9]
	else:
		slots = [23, 15, 31, 8, 24, 32, 36, 34, 38, 0, 2, 4, 6, 7, 39]
		if policy == GREEDY_REFINE and world.grid[22] != null:
			slots.push_front(30)
			slots.push_front(14)
	var insured := 0
	for item in world.grid:
		if item != null and item.insured:
			insured += 1
	for cell in slots:
		if cargo.is_empty():
			break
		if cell not in world.unlocked_cells:
			continue
		if world.grid[cell] != null and world.grid[cell].kind == "RELIC":
			continue
		if not final and world.grid[cell] != null and world.meta_grid_level > 0:
			continue
		var item: Dictionary = cargo.pop_front()
		_place(item, cell)
		if insured < rules.safe_vault_slots and relics[item.template_id].insurable:
			_send("TOGGLE_INSURE", {"cell": cell})
			insured += 1


func _goal() -> int:
	if policy in [CONSERVATIVE, INSURANCE_FRAUD]:
		return 2
	# Round the previous exposure limit down to a real campaign window.
	if world.meta_level >= upgrades[SimWorld.CORE].max_level:
		return rules.campaign_waves
	var goal: int = rules.extract_window_waves[0]
	for window in rules.extract_window_waves:
		if window <= 2 + world.meta_level / 2:
			goal = maxi(goal, window)
	return goal


func _sabotage() -> void:
	# Fraud disconnects the sources before W2. Late loading dismantles all
	# guns immediately before extracting, even on a board with spare slots.
	for cell in world.unlocked_cells:
		var item = world.grid[cell]
		if item == null:
			continue
		if item.template_id in (GUNS if policy == LAST_MINUTE else SOURCES):
			_send("REMOVE_ITEM", {"from_cell": cell})
			_stripped += 1
	if _stripped == 0 or world.metrics.total_dps_milli != 0:
		error = "Sabotage did not disconnect the turrets"


func _fight() -> int:
	# Three safe taps on the starter furnace, including a final five-second push.
	if world.metrics.total_dps_milli > 0:
		for tick in [120, 220, 320]:
			_send("STEP_TICKS", {"ticks": tick - world.wave_tick})
			if world.phase != "COMBAT" or not error.is_empty():
				return world.wave_tick
			_send("TRIGGER_OVERLOAD", {"cell": 19})
	_send("STEP_TICKS", {"ticks": rules.max_wave_ticks})
	return world.wave_tick


func _buy() -> void:
	# Buy the cheaper next step, including all affordable upgrades after a windfall.
	while error.is_empty():
		var best := 0
		var cost := world.currency_essence
		for id in [SimWorld.CORE, SimWorld.GRID]:
			var level := world.meta_level if id == SimWorld.CORE else world.meta_grid_level
			if level < upgrades[id].max_level and upgrades[id].levels[level].cost <= cost:
				best = id
				cost = upgrades[id].levels[level].cost
		if best == 0:
			break
		_send("BUY_META_UPGRADE", {"upgrade_id": best})


func play(seed_value: int) -> Dictionary:
	var ticks := 0
	var finale_ticks := 0
	_overloads = 0
	_stripped = 0
	var start_level := world.meta_level
	var start_grid := world.meta_grid_level
	var goal := _goal()
	_send("START_RUN", {"run_seed": seed_value})
	for i in goal:
		if not error.is_empty():
			return {}
		if policy != INSURANCE_FRAUD or i == 0:
			_arm()
		_send("START_WAVE")
		ticks += _fight()
		if world.phase == "RUN_SUMMARY":
			break
		if world.phase != "REWARD_PICK":
			return {}
		if policy == INSURANCE_FRAUD and i == 1:
			error = "The unpowered gate survived W2"
			return {}
		_pick()
		if policy in [CONSERVATIVE, INSURANCE_FRAUD] and i == 0:
			_cargo(true)
			if policy == INSURANCE_FRAUD:
				_sabotage()
			continue
		var final := world.completed_waves == goal
		if not final and policy == GREEDY_REFINE and world.meta_grid_level < 2:
			if world.grid[18].template_id == 200102:
				_send("REMOVE_ITEM", {"from_cell": 18})
				_fill([18], REFINERS)
		if policy == LAST_MINUTE and final:
			_sabotage()
		if policy != CONSERVATIVE and (policy != LAST_MINUTE or final):
			_cargo(final)
		if final:
			_send("EXTRACT")
			if not world.extraction_active or world.phase != "COMBAT":
				error = "Extraction did not enter combat"
				return {}
			finale_ticks = _fight()
			ticks += finale_ticks
	if world.phase != "RUN_SUMMARY" or not error.is_empty():
		return {}
	var result := world.summary.duplicate()
	# Freeze the actual board basis before confirmation clears it. Includes
	# resonance, refinement and fractures but no escort premium.
	result.board_base = world.metrics.total_board_relic_value
	result.locked = []
	for item in world.grid:
		if item != null and item.kind == "RELIC" and item.insured:
			result.locked.append(item.instance_id)
	result.ticks = ticks
	result.finale_ticks = finale_ticks
	result.overloads = _overloads
	result.stripped = _stripped
	result.start_level = start_level
	result.start_grid = start_grid
	var before := world.currency_essence
	_send("CONFIRM_SUMMARY")
	_buy()
	result.end_level = world.meta_level
	result.end_grid = world.meta_grid_level
	result.net = world.currency_essence - before
	return result if error.is_empty() else {}
