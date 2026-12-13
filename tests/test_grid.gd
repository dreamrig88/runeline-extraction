extends "res://tests/sim_case.gd"


func test_starter_indices_and_metrics() -> bool:
	setup()
	for slot in data.rules.starter_default_layout:
		var item: Dictionary = world.grid[slot.cell]
		if item.instance_id != slot.slot_index + 1 or item.template_id != data.rules.starter_module_ids[slot.slot_index]:
			return false
	var single := 2 * (37000 * 1125 / 1000 * 20 / 7) + 29000 * 1100 / 1000 * 20 / 12
	return world.grid.size() == 48 and world.bench.size() == 1 and world.bench[0].instance_id == 9 and (
		world.metrics.total_dps_milli == single and world.metrics.total_splash_dps_milli == single + 106332
		and world.metrics.active_cells == [10, 11, 12, 18, 19, 20, 27, 28])


func test_unlock_mask() -> bool:
	setup()
	for i in 48:
		if i in [10, 11, 12, 18, 19, 20, 26, 27, 28]:
			if send("MOVE_ITEM", {"from_cell": 19, "to_cell": i})[0].type != "EVT_GRID_RECOMPUTED":
				return false
			send("MOVE_ITEM", {"from_cell": i, "to_cell": 19})
		elif not rejected("PLACE_ITEM", {"instance_id": 9, "target_cell": i}, "CELL_LOCKED"):
			return false
	return true


func test_column_edges_and_order() -> bool:
	setup()
	var dag := world._dag
	for cell in 48:
		var neighbors: Array = dag._neighbors[cell]
		for other in neighbors:
			if other < 0 or other >= 48 or absi(cell / 8 - other / 8) + absi(cell % 8 - other % 8) != 1:
				return false
		if neighbors.size() != 4 - int(cell < 8 or cell >= 40) - int(cell % 8 in [0, 7]):
			return false
	return dag._neighbors[19] == [11, 20, 27, 18] and dag._neighbors[7] == [15, 6] and dag._neighbors[8] == [0, 9, 16]


func test_one_way_activation() -> bool:
	setup()
	if world.metrics.links.size() != 10 or world.metrics.links.slice(0, 4).map(func(x): return x.to_cell) != [11, 20, 27, 18]:
		return false
	send("REMOVE_ITEM", {"from_cell": 19})
	if not world.metrics.active_cells.is_empty() or not world.metrics.links.is_empty():
		return false
	place(1, 11)
	return world.metrics.active_cells == [11] and world.metrics.total_dps_milli == 0


func test_no_double_emission_from_two_sources() -> bool:
	setup()
	var grid := world.grid.duplicate()
	grid[10] = grid[19]
	var result := world._dag.evaluate(grid, 0)
	return result.turrets[0].d2 == 37 and result.turrets[0].interval == 7 and result.metrics.links.size() == 10


func test_cross_zone_beats_additive() -> bool:
	setup()
	var cross: Dictionary = world._turrets[1]
	send("MOVE_ITEM", {"from_cell": 27, "to_cell": 20})
	var same: Dictionary = world._turrets[1]
	return cross.cell == 12 and cross.d2 == 37 and cross.interval == 7 and same.d2 == 47 and same.interval == 10 and cross.dps > same.dps


func test_preview_pure_and_matches_commit() -> bool:
	setup()
	var before := world.get_snapshot()
	var cmd := {"source_kind": "BENCH", "instance_id": 9, "from_cell": -1, "to_cell": 18}
	var result: Dictionary = send("PREVIEW_PLACEMENT", cmd)[0].payload
	var times := []
	for i in 500:
		var start := Time.get_ticks_usec()
		send("PREVIEW_PLACEMENT", cmd, 20)
		times.append(Time.get_ticks_usec() - start)
	times.sort()
	print("Preview us (500 samples) p50=%d p99=%d max=%d" % [times[249], times[494], times.back()])
	if before != world.get_snapshot() or times[494] >= 1000:
		return false
	place(9, 18)
	return result.valid and result.preview_links == world.metrics.links and result.delta_dps_milli < 0 and (
		result.preview_dps_milli == world.metrics.total_dps_milli and result.preview_splash_dps_milli == world.metrics.total_splash_dps_milli
		and result.delta_splash_dps_milli == world.metrics.total_splash_dps_milli - before.total_splash_dps_milli)


func test_grid_swap_preview_and_refine_delta() -> bool:
	easy_waves()
	setup()
	advance()
	place(11, 26)
	place(9, 10)
	var cmd := {"source_kind": "GRID", "instance_id": -1, "from_cell": 10, "to_cell": 18}
	var before := world.compute_state_hash()
	var result: Dictionary = send("PREVIEW_PLACEMENT", cmd)[0].payload
	if before != world.compute_state_hash() or result.delta_refine_gain != 60:
		return false
	send("MOVE_ITEM", {"from_cell": 10, "to_cell": 18})
	return world.grid[10].instance_id == 5 and result.preview_refine_gain == world.metrics.expected_refine_gain_value and world.metrics.total_board_relic_value == 100
