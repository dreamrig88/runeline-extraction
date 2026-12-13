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


func step(ticks := 900) -> Array[Dictionary]:
	return send("STEP_TICKS", {"ticks": ticks})


func fight() -> Array[Dictionary]:
	send("START_WAVE")
	return step()


func advance() -> void:
	fight()
	send("PICK_REWARD", {"offer_index": 0})


func easy_waves() -> void:
	for spec in data.waves.enemies:
		spec.max_hp = 1
		spec.speed_milli_per_tick = 10000
		spec.wall_damage = 1
	for spec in data.waves.waves:
		spec.spawns = [group(400001)]


func group(id: int, tick := 1, count := 1, interval := 1) -> Dictionary:
	return {"enemy_id": id, "start_tick": tick, "count": count, "interval_ticks": interval}


func only(events: Array, kind: String) -> Array:
	return events.filter(func(e): return e.type == "EVT_" + kind)
