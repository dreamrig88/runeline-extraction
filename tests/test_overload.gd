extends "res://tests/sim_case.gd"

const TRIGGER := "TRIGGER_OVERLOAD"


func test_phase_payload_no_charge_on_rejection() -> bool:
	setup()
	if not rejected(TRIGGER, {"cell": 11}, "INVALID_PHASE"):
		return false
	send("START_WAVE")
	for p in [{}, {"cell": "19"}, {"cell": 19, "source_cell": 19}, {"source_cell": true}]:
		if not rejected(TRIGGER, p, "INVALID_PAYLOAD"):
			return false
	if not rejected(TRIGGER, {"cell": 0}, "CELL_LOCKED") or not rejected(TRIGGER, {"cell": 48}, "INVALID_CELL"):
		return false
	if not rejected(TRIGGER, {"cell": 26}, "OVERLOAD_UNPOWERED"):
		return false
	var event: Dictionary = send(TRIGGER, {"source_cell": 10})[0]
	if event.type != "EVT_OVERLOAD_TRIGGERED" or event.payload.source_cell != 19:
		return false
	event.payload.cells.clear()
	var view := world.get_snapshot()
	view.overload_cells.clear()
	return (world.overload.cells == [10, 11, 12, 18, 19, 20, 27, 28]
		and rejected(TRIGGER, {"cell": 12}, "DUPLICATE_SEQ", world.last_seq)
		and rejected(TRIGGER, {"cell": 12}, "OVERLOAD_COOLDOWN"))


func test_branch_damage_rounding_and_isolation() -> bool:
	layout({10: 200001, 11: 200101, 12: 200201, 26: 200001, 27: 200101, 28: 200201})
	data.rules.damage_jitter_min_milli = 1000
	data.rules.damage_jitter_max_milli = 1000
	data.waves.enemies[0].max_hp = 99999
	setup()
	send("START_WAVE")
	var activated: Dictionary = send(TRIGGER, {"cell": 12})[0].payload
	if activated.cells != [10, 11, 12]:
		return false
	var shots := only(step(10), "TURRET_FIRED")
	if shots.size() != 2:
		return false
	for i in 2:
		var shot: Dictionary = shots[i].payload
		var gun: Dictionary = world._turrets[i]
		var damage: int = gun.d2
		if i == 0:
			damage = damage * 1850 / 1000
		if shot.is_crit:
			damage = damage * (1000 + gun.crit_damage) / 1000
		if shot.overloaded != (i == 0) or shot.damages != [damage]:
			return false
	return true


func test_shared_sink_uses_lowest_connected_source() -> bool:
	layout({10: 200001, 11: 200101, 12: 200001, 18: 200101, 19: 200201, 20: 200101, 28: 200201})
	for cell in [19, 11, 20, 28]:
		setup()
		send("START_WAVE")
		var p: Dictionary = send(TRIGGER, {"cell": cell})[0].payload
		if cell in [19, 11]:
			if p.source_cell != 10 or p.cells != [10, 11, 18, 19]:
				return false
		elif p.source_cell != 12 or p.cells != [11, 12, 19, 20, 28]:
			return false
	return true


func test_heat_burnout_offline_until_wave_end_only() -> bool:
	setup()
	place(9, 18)
	add_relic(300001, 26)
	var original := world.metrics.duplicate(true)
	var relic_id: int = world.grid[26].instance_id
	send("START_WAVE")
	send(TRIGGER, {"cell": 26})
	if world.overload.heat != 450 or world.overload.charges != 2:
		return false
	if not only(step(59), "OVERLOAD_ENDED").is_empty() or world.overload.remaining != 1:
		return false
	if only(step(1), "OVERLOAD_ENDED").size() != 1 or world.overload.heat != 330:
		return false
	step(19)
	if not rejected(TRIGGER, {"cell": 19}, "OVERLOAD_COOLDOWN"):
		return false
	step(1)
	send(TRIGGER, {"cell": 19})
	step(80)
	if world.overload.heat != 580 or not world.get_snapshot().overload_risky:
		return false
	var excess := send(TRIGGER, {"cell": 27})
	if excess[0].type != "EVT_OVERLOAD_BURNOUT" or excess[0].payload.cell != 11:
		return false
	if world.overload.remaining != 0 or world.overload.heat != 1000 or world.overload.charges != 0:
		return false
	if 11 in world.metrics.active_cells or world.metrics.total_dps_milli >= original.total_dps_milli:
		return false
	if world.grid[11] == null or world.grid[26].instance_id != relic_id or world.grid[19].template_id != 200001:
		return false
	if not rejected(TRIGGER, {"cell": 19}, "OVERLOAD_EMPTY"):
		return false
	step()
	if world.phase != "REWARD_PICK" or world.overload.offline != -1 or world.metrics.links != original.links:
		return false
	send("PICK_REWARD", {"offer_index": 0})
	send("START_WAVE")
	return world.overload.charges == 3 and world.overload.heat == 0 and world.overload.cooldown == 0


func test_heat_threshold_and_burnout_journal() -> bool:
	for delay in [95, 96]:
		setup()
		send("START_WAVE")
		send(TRIGGER, {"source_cell": 19})
		step(80)
		send(TRIGGER, {"cell": 18})
		step(delay)
		var p := send(TRIGGER, {"cell": 20})
		if (p[0].type == "EVT_OVERLOAD_BURNOUT") != (delay == 95):
			return false
		var saved := world.export_save_v3(1)
		var copy := SimWorld.new()
		copy.init_from_data(data)
		if not copy.import_save_v1(saved).ok or copy.get_snapshot() != world.get_snapshot():
			return false
		for field in ["heat", "charges", "remaining", "cooldown", "source", "offline"]:
			copy.overload.set(field, copy.overload.get(field) + 1)
			if copy.compute_state_hash() == world.compute_state_hash():
				return false
			copy.overload.set(field, world.overload.get(field))
		copy.overload.cells.append(0)
		if copy.compute_state_hash() == world.compute_state_hash():
			return false
	return true
