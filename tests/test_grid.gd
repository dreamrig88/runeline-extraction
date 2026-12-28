extends "res://tests/sim_case.gd"


func test_starter_indices_and_metrics() -> bool:
	setup()
	for slot in data.rules.starter_default_layout:
		var item: Dictionary = world.grid[slot.cell]
		if item.instance_id != slot.slot_index + 1 or item.template_id != data.rules.starter_module_ids[slot.slot_index]:
			return false
	var single := 0
	var splash := 0
	var scale: int = data.rules.fixed_scale
	var prism := module(200101)
	var gale := module(200102)
	for cell in [10, 12, 28]:
		var gun := module(world.grid[cell].template_id)
		var damage: int = gun.base_damage * (scale + prism.aura_dmg_bonus_milli) / scale
		var interval_milli: int = gun.base_interval_ticks * scale * scale / (scale + gale.aura_haste_milli)
		var rate: int = gun.base_crit_rate_milli + gale.aura_crit_rate_milli
		var dps: int = damage * (scale + rate * data.rules.base_crit_dmg_bonus_milli / scale) * data.rules.tick_hz * scale / interval_milli
		single += dps
		splash += dps * gun.splash_targets
	return world.grid.size() == GridDag.SIZE and world.bench.size() == 1 and (
		world.metrics.total_dps_milli == single and world.metrics.total_splash_dps_milli == splash
		and world.metrics.active_cells == [10, 11, 12, 18, 19, 20, 27, 28])


func test_unlock_mask() -> bool:
	setup()
	for i in 48:
		if i in data.rules.unlocked_cells:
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
	send("REMOVE_ITEM", {"from_cell": 20})
	send("REMOVE_ITEM", {"from_cell": 27})
	place(1, 11)
	return world.metrics.active_cells == [11] and world.metrics.total_dps_milli == 0


func test_no_double_emission_from_two_sources() -> bool:
	setup()
	var grid := world.grid.duplicate()
	grid[10] = grid[19]
	var result := world._dag.evaluate(grid, 0)
	return result.turrets[0] == world._turrets[1] and result.metrics.links.size() == 10


func test_cross_zone_beats_additive() -> bool:
	setup()
	var cross: Dictionary = world._turrets[1]
	send("MOVE_ITEM", {"from_cell": 27, "to_cell": 20})
	var same: Dictionary = world._turrets[1]
	var scale: int = data.rules.fixed_scale
	var gun := module(cross.module_id)
	var bonus: int = module(200101).aura_dmg_bonus_milli
	return cross.d2 == gun.base_damage * (scale + bonus) / scale and same.d2 == gun.base_damage * (scale + 2 * bonus) / scale and (
		cross.interval < same.interval and same.interval == gun.base_interval_ticks and cross.dps > same.dps)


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
	var id: int = world.grid[26].template_id
	if before != world.compute_state_hash() or result.delta_refine_gain != value_of(id, module(200103).refine_stacks_per_wave) - value_of(id):
		return false
	send("MOVE_ITEM", {"from_cell": 10, "to_cell": 18})
	return world.grid[10].instance_id == 5 and result.preview_refine_gain == world.metrics.expected_refine_gain_value and world.metrics.total_board_relic_value == value_of(id)


func test_star_all_edges_and_gaps() -> bool:
	setup()
	var cols: int = data.rules.grid_cols
	var reach: int = module(200002).power_reach
	for origin in GridDag.SIZE:
		var board := []
		board.resize(GridDag.SIZE)
		board.fill({"kind": "MODULE", "template_id": 200101})
		board[origin] = {"kind": "MODULE", "template_id": 200002}
		var expected := []
		for dest in GridDag.SIZE:
			var dx := absi(origin % cols - dest % cols)
			var dy := absi(origin / cols - dest / cols)
			if dx * dy == 0 and dx + dy <= reach:
				expected.append(dest)
		if world._dag.evaluate(board, 0).metrics.active_cells != expected:
			return false
	layout({18: 200002, 20: 200104, 12: 200205})
	setup()
	return world.metrics.active_cells == [12, 18, 20] and world._turrets[0].armor_pen_milli == mini(
		data.rules.max_armor_pen_milli, module(200104).aura_armor_pen_milli + module(200205).base_armor_pen_milli)


func test_source_aura_curse_and_floor() -> bool:
	for id in [200001, 200002, 200003]:
		layout({10: id, 11: 200201, 19: 200101, 18: 200001})
		setup()
		add_relic(300003, 12)
		var scale: int = data.rules.fixed_scale
		var bonus: int = module(id).aura_dmg_bonus_milli + module(200101).aura_dmg_bonus_milli
		var expected: int = module(200201).base_damage * (scale + bonus - relic(300003).neighbor_turret_dmg_penalty_milli) / scale
		if world._turrets[0].d2 != expected:
			return false
	relic(300003).neighbor_turret_dmg_penalty_milli = data.rules.fixed_scale * 2
	setup()
	add_relic(300003, 12)
	return world._turrets[0].d2 == module(200201).base_damage * data.rules.min_dmg_mult_milli / data.rules.fixed_scale


func test_full_board_preview() -> bool:
	setup(false)
	world.meta_grid_level = data.meta_upgrades.upgrades[1].max_level
	send("START_RUN", {"run_seed": 1})
	for cell in world.unlocked_cells:
		var id: int = [200002, 200104, 200205, 200106][(cell + cell / data.rules.grid_cols) % 4]
		world._grant("MODULE", id)
		place(world.bench.back().instance_id, cell)
	var before := world.get_snapshot()
	var cmd := {"source_kind": "GRID", "instance_id": -1, "from_cell": 0, "to_cell": 1}
	var times := []
	for i in 500:
		var start := Time.get_ticks_usec()
		send("PREVIEW_PLACEMENT", cmd)
		times.append(Time.get_ticks_usec() - start)
	times.sort()
	print("48 cells preview us p50=%d p99=%d max=%d" % [times[249], times[494], times.back()])
	return before == world.get_snapshot() and times[494] < 1000


func test_cargo_projection_isolated_and_invalidated() -> bool:
	setup()
	advance()
	var saved := world.export_save_v3(5)
	var cmd := {"source_kind":"BENCH", "instance_id":11, "from_cell":-1, "to_cell":26}
	var result: Dictionary = send("PREVIEW_PLACEMENT", cmd)[0].payload
	if result.preview_links.is_empty():
		return false
	result.preview_links[0].to_cell = -1
	var again: Dictionary = send("PREVIEW_PLACEMENT", cmd)[0].payload
	if again.preview_links[0].to_cell == -1:
		return false
	var first := world.preview_cargo(11, -1, 26)
	send("REMOVE_ITEM", {"from_cell":19})
	if first.dps <= 0 or world.preview_cargo(11, -1, 26).dps != 0:
		return false
	if not world.import_save_v1(saved).ok or world.preview_cargo(11, -1, 26) != first:
		return false
	place(11, 26)
	var actual := world.build_forecast()
	return first.extract == actual.extract and first.next == actual.next and first.dps == world.metrics.total_dps_milli
