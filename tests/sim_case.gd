extends RefCounted

var data: Dictionary
var world := SimWorld.new()


func setup(start := true, seed_value := 42) -> void:
	world.init_from_data(data)
	if start:
		send("START_RUN", {"run_seed": seed_value})


func send(kind: String, payload: Dictionary = {}, seq := -999) -> Array[Dictionary]:
	if seq == -999:
		seq = 0 if kind == "PREVIEW_PLACEMENT" else world.last_seq + 1
	return world.dispatch({"type": "CMD_" + kind, "seq": seq, "payload": payload})


func rejected(kind: String, payload: Dictionary, code: String, seq := -999) -> bool:
	var before := world.get_snapshot()
	var events := send(kind, payload, seq)
	return events.size() == 1 and events[0].type == "EVT_COMMAND_REJECTED" and events[0].payload.code == code and world.get_snapshot() == before


func place(id: int, cell: int) -> void:
	send("PLACE_ITEM", {"instance_id": id, "target_cell": cell})


func step(ticks := -1) -> Array[Dictionary]:
	return send("STEP_TICKS", {"ticks": data.rules.max_wave_ticks if ticks < 0 else ticks})


func fight() -> Array[Dictionary]:
	send("START_WAVE")
	return step()


func advance() -> void:
	fight()
	send("PICK_REWARD", {"offer_index": 0})


func extract_and_defend() -> Array[Dictionary]:
	var events := send("EXTRACT")
	if world.phase == "COMBAT" and world.extraction_active:
		events.append_array(step(400))
	return events


func easy_waves() -> void:
	for spec in data.waves.enemies:
		spec.max_hp = 1
		spec.speed_milli_per_tick = data.rules.lane_length_milli
		spec.wall_damage = 1
	for spec in data.waves.waves:
		spec.spawns = [group(400001)]


func group(id: int, tick := 1, count := 1, interval := 1) -> Dictionary:
	return {"enemy_id": id, "start_tick": tick, "count": count, "interval_ticks": interval}


func only(events: Array, kind: String) -> Array:
	return events.filter(func(e): return e.type == "EVT_" + kind)


func module(id: int) -> Dictionary:
	for spec in data.modules.modules:
		if spec.id == id:
			return spec
	return {}


func relic(id: int) -> Dictionary:
	for spec in data.relics.relics:
		if spec.id == id:
			return spec
	return {}


func value_of(id: int, stacks := 0) -> int:
	var spec := relic(id)
	var scale: int = data.rules.fixed_scale
	return spec.base_value * (scale + stacks * spec.refine_bonus_per_stack_milli) / scale


func layout(cells: Dictionary) -> void:
	data.rules.starter_default_layout = []
	data.rules.starter_module_ids = []
	for cell in cells:
		data.rules.starter_default_layout.append({"cell": cell, "slot_index": data.rules.starter_module_ids.size()})
		data.rules.starter_module_ids.append(cells[cell])


func add_relic(id: int, cell: int) -> void:
	world._grant("RELIC", id)
	place(world.bench.back().instance_id, cell)


func shot_damage(base: int, bonus: int, crit_damage: int, jitter: int, defense: int, pen: int) -> int:
	var s: int = data.rules.fixed_scale
	var k: int = data.rules.defense_k
	var d2: int = base * maxi(data.rules.min_dmg_mult_milli, s + bonus) / s
	var d4 := (d2 * (s + crit_damage) / s) * jitter / s
	var ratio := s * k / (k + defense * (s - pen) / s)
	return maxi(1, d4 * ratio / s)
