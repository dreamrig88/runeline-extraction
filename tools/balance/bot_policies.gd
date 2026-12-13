extends RefCounted
## All three policies see only public state. No seed lookahead or combat shortcuts.
const CONSERVATIVE := "CONSERVATIVE"
const GREEDY_REFINE := "GREEDY_REFINE"
const DPS_GREEDY := "DPS_GREEDY"
const POLICIES := [CONSERVATIVE, GREEDY_REFINE, DPS_GREEDY]
const BALLISTA := 200201
const SPLASH := 200202
const REFINER := 200103

var world := SimWorld.new()
var policy: String
var error := ""


func _init(name: String, data: Dictionary) -> void:
	policy = name
	world.init_from_data(data)


func _send(kind: String, payload: Dictionary = {}) -> void:
	if not error.is_empty():
		return
	var events := world.dispatch({"type": "CMD_" + kind, "seq": world.last_seq + 1, "payload": payload})
	if events.is_empty() or events[0].type == "EVT_COMMAND_REJECTED":
		error = "%s %s" % [kind, events]


func _pick() -> void:
	var order := [BALLISTA, SPLASH]
	if policy == GREEDY_REFINE:
		order.push_front(REFINER)
	var choice := 0
	for id in order:
		var index := world.pending_offers.find(id)
		if index >= 0:
			choice = index
			break
	_send("PICK_REWARD", {"offer_index": choice})


func _place(id: int, cell: int, insure := false) -> bool:
	for item in world.bench:
		if item.template_id == id:
			_send("PLACE_ITEM", {"instance_id": item.instance_id, "target_cell": cell})
			if insure:
				_send("TOGGLE_INSURE", {"cell": cell})
			return true
	return false


func _prepare(jade: int) -> void:
	if policy == CONSERVATIVE:
		_place(jade, 26)
		_place(jade, 28)
		_send("EXTRACT")
	elif policy == GREEDY_REFINE:
		# Trade one prism and one corner gun for two insured, refinable jades.
		if world.wave == 2:
			_place(REFINER, 27)
			_place(jade, 26, true)
			_place(jade, 28, true)
		else:
			_place(REFINER, 18)
	else:
		# Keep all four cross-zone buff pairs. Fill the fourth corner in W2.
		# Reserve one insured cargo slot for W3 (otherwise full DPS earns zero).
		if world.wave == 2:
			if not _place(BALLISTA, 26) and not _place(SPLASH, 26):
				_place(jade, 26, true)
		else:
			if world.grid[26].kind == "MODULE":
				_place(jade, 26, true)
			_place(BALLISTA, 10)


func play(seed_value: int, data: Dictionary) -> Dictionary:
	var ticks := 0
	var start_level := world.meta_level
	_send("START_RUN", {"run_seed": seed_value})
	for i in data.rules.max_waves:
		if not error.is_empty():
			return {}
		_send("START_WAVE")
		_send("STEP_TICKS", {"ticks": data.rules.max_wave_ticks})
		ticks += world.wave_tick
		if world.phase == "REWARD_PICK":
			_pick()
			_prepare(data.relics.relics[0].id)
		if world.phase == "RUN_SUMMARY":
			break
	if world.phase != "RUN_SUMMARY" or not error.is_empty():
		return {}
	var result := world.summary.duplicate()
	result.ticks = ticks
	result.start_level = start_level
	var before := world.currency_essence
	_send("CONFIRM_SUMMARY")
	var upgrade: Dictionary = data.meta_upgrades.upgrades[0]
	while world.meta_level < upgrade.max_level and error.is_empty():
		if world.currency_essence < upgrade.levels[world.meta_level].cost:
			break
		_send("BUY_META_UPGRADE", {"upgrade_id": upgrade.id})
	result.end_level = world.meta_level
	result.net = world.currency_essence - before
	return result if error.is_empty() else {}
