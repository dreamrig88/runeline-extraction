class_name SimWorld
extends RefCounted
## The host owns persistence and the clock. Only successful writes advance last_seq.
const VERSION := "1.0.0"
const SCALE := 1000
const PREVIEW := "CMD_PREVIEW_PLACEMENT"
const PHASES := {
	"CMD_START_RUN": "HUB", "CMD_BUY_META_UPGRADE": "HUB",
	"CMD_PLACE_ITEM": "PREP", "CMD_MOVE_ITEM": "PREP", "CMD_REMOVE_ITEM": "PREP",
	"CMD_TOGGLE_INSURE": "PREP", PREVIEW: "PREP", "CMD_START_WAVE": "PREP",
	"CMD_EXTRACT": "PREP", "CMD_STEP_TICKS": "COMBAT",
	"CMD_PICK_REWARD": "REWARD_PICK", "CMD_CONFIRM_SUMMARY": "RUN_SUMMARY",
}
const FIELDS := {
	"CMD_START_RUN": ["run_seed"], "CMD_BUY_META_UPGRADE": ["upgrade_id"],
	"CMD_PLACE_ITEM": ["instance_id", "target_cell"], "CMD_MOVE_ITEM": ["from_cell", "to_cell"],
	"CMD_REMOVE_ITEM": ["from_cell"], "CMD_TOGGLE_INSURE": ["cell"],
	PREVIEW: ["source_kind", "instance_id", "from_cell", "to_cell"],
	"CMD_STEP_TICKS": ["ticks"], "CMD_PICK_REWARD": ["offer_index"],
}
const EMPTY_STATS := {"runs_started": 0, "runs_extracted": 0, "runs_failed": 0,
	"relics_extracted_total": 0, "highest_wave_cleared": 0, "misplace_count": 0}

var phase := "HUB"
var wave := 0
var completed_waves := 0
var wave_tick := 0
var wall_hp := 0
var currency_essence := 0
var meta_level := 0
var last_seq := 0
var grid := []
var bench := []
var enemies := []
var pending_offers := []
var pending_relic_templates := []
var metrics := {}
var summary := {}
var stats := EMPTY_STATS.duplicate()
var combat_rng := SimRng.new()
var loot_rng := SimRng.new()

var _data: Dictionary
var _rules: Dictionary
var _currency: Dictionary
var _upgrade: Dictionary
var _relic: Dictionary
var _modules := {}
var _enemy_specs := {}
var _waves := {}
var _dag: GridDag
var _weights := []
var _offer_ids := []
var _turrets := []
var _next_instance_id := 1
var _next_enemy_uid := 1
var _spawned := []
var _remaining := 0
var _journal := []


## Godot's JSON parser can return integral tokens as doubles. Normalize exclusively
## at the file boundary. Large signed seeds/seqs in SaveV1 use decimal strings.
static func _normalize_json(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var result := {}
			for key in value:
				result[key] = _normalize_json(value[key])
			return result
		TYPE_ARRAY:
			return value.map(_normalize_json)
		TYPE_FLOAT:
			if is_finite(value) and absf(value) <= 9007199254740991 and value == int(value):
				return int(value)
	return value


static func load_default_data() -> Dictionary:
	var bundle := {}
	for table in ["rules", "modules", "relics", "currencies", "meta_upgrades", "waves"]:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % table))
		if not parsed is Dictionary:
			return {}
		bundle[table] = _normalize_json(parsed)
	return bundle


func init_from_data(data_bundle: Dictionary) -> void:
	_data = _normalize_json(data_bundle)
	_rules = _data.rules
	_currency = _data.currencies.currencies[0]
	_upgrade = _data.meta_upgrades.upgrades[0]
	_relic = _data.relics.relics[0]
	_modules.clear()
	_enemy_specs.clear()
	_waves.clear()
	_weights.clear()
	_offer_ids.clear()
	for spec in _data.modules.modules:
		_modules[spec.id] = spec
		if not spec.deprecated:
			_weights.append(spec.offer_weight)
			_offer_ids.append(spec.id)
	for spec in _data.waves.enemies:
		_enemy_specs[spec.id] = spec
	for spec in _data.waves.waves:
		_waves[spec.wave_index] = spec
	_dag = GridDag.new(_rules, _modules, _relic)
	meta_level = 0
	currency_essence = 0
	last_seq = 0
	stats = EMPTY_STATS.duplicate()
	phase = "HUB"
	_clear_run()


func _clear_run() -> void:
	grid.resize(GridDag.SIZE)
	grid.fill(null)
	bench.clear()
	enemies.clear()
	pending_offers.clear()
	pending_relic_templates.clear()
	_journal.clear()
	_spawned.clear()
	_remaining = 0
	_next_instance_id = 1
	_next_enemy_uid = 1
	combat_rng.state = 0
	loot_rng.state = 0
	wall_hp = _rules.wall_max_hp
	wave = 0
	completed_waves = 0
	wave_tick = 0
	summary = {}
	_recompute()


func _event(kind: String, payload: Dictionary) -> Dictionary:
	return {"type": kind, "tick": wave_tick, "payload": payload}


func _transition(target: String, events: Array) -> void:
	events.append(_event("EVT_PHASE_CHANGED", {"from_phase": phase, "to_phase": target, "wave": wave}))
	phase = target


func _bench_index(id: int) -> int:
	for i in bench.size():
		if bench[i].instance_id == id:
			return i
	return -1


func _insured_ids() -> Array:
	var ids := []
	for item in grid:
		if item != null and item.insured:
			ids.append(item.instance_id)
	return ids


func _validate(kind: String, seq: int, p: Dictionary) -> String:
	if not PHASES.has(kind) or seq < 0 or (kind != PREVIEW and seq == 0):
		return "INVALID_PAYLOAD"
	if kind != PREVIEW and seq <= last_seq:
		return "DUPLICATE_SEQ"
	if phase != PHASES[kind]:
		return "INVALID_PHASE"
	for field in FIELDS.get(kind, []):
		if field == "source_kind":
			if not p.get(field) is String or p[field] not in ["BENCH", "GRID"]:
				return "INVALID_PAYLOAD"
			continue
		if not p.get(field) is int:
			return "INVALID_PAYLOAD"
		if field.ends_with("cell"):
			var cell: int = p[field]
			if field == "from_cell" and kind == PREVIEW and p.source_kind == "BENCH" and cell == -1:
				continue
			if cell < 0 or cell >= GridDag.SIZE:
				return "INVALID_CELL"
			if cell not in _rules.unlocked_cells:
				return "CELL_LOCKED"
	match kind:
		"CMD_START_RUN":
			if p.run_seed < 1:
				return "INVALID_PAYLOAD"
		"CMD_BUY_META_UPGRADE":
			if p.upgrade_id != _upgrade.id:
				return "INVALID_PAYLOAD"
			if meta_level >= _upgrade.max_level:
				return "MAX_UPGRADE_REACHED"
			if currency_essence < _upgrade.levels[meta_level].cost:
				return "INSUFFICIENT_CURRENCY"
		"CMD_PLACE_ITEM", PREVIEW:
			if kind == PREVIEW and p.source_kind == "GRID":
				if p.instance_id < -1:
					return "INVALID_PAYLOAD"
				if grid[p.from_cell] == null:
					return "CELL_EMPTY"
				if p.instance_id != -1 and p.instance_id != grid[p.from_cell].instance_id:
					return "ITEM_NOT_FOUND"
			else:
				if p.instance_id < 1 or (kind == PREVIEW and p.from_cell != -1):
					return "INVALID_PAYLOAD"
				if _bench_index(p.instance_id) < 0:
					return "ITEM_NOT_FOUND"
		"CMD_MOVE_ITEM", "CMD_REMOVE_ITEM":
			if grid[p.from_cell] == null:
				return "CELL_EMPTY"
		"CMD_TOGGLE_INSURE":
			var item = grid[p.cell]
			if item == null:
				return "CELL_EMPTY"
			if item.kind != "RELIC":
				return "NOT_A_RELIC"
			if not item.insured and _insured_ids().size() >= _rules.safe_vault_slots:
				return "VAULT_FULL"
		"CMD_EXTRACT":
			if completed_waves < 1:
				return "EXTRACT_NOT_AVAILABLE"
		"CMD_STEP_TICKS":
			if p.ticks < 1 or p.ticks > 900:
				return "INVALID_PAYLOAD"
		"CMD_PICK_REWARD":
			if p.offer_index < 0 or p.offer_index >= pending_offers.size():
				return "INVALID_OFFER_INDEX"
	return ""


func dispatch(cmd: Dictionary) -> Array[Dictionary]:
	var kind: String = cmd.type if cmd.get("type") is String else ""
	var seq: int = cmd.seq if cmd.get("seq") is int else -1
	var code := _validate(kind, seq, cmd.payload) if cmd.get("payload") is Dictionary else "INVALID_PAYLOAD"
	if not code.is_empty():
		return [_event("EVT_COMMAND_REJECTED", {
			"seq": seq, "cmd_type": kind, "code": code, "detail": "%s / %s / %s" % [phase, kind, code]})]
	var p: Dictionary = cmd.payload
	if kind == PREVIEW:
		return [_event("EVT_PREVIEW_RESULT", _preview(p))]
	last_seq = seq
	var events: Array[Dictionary] = []
	match kind:
		"CMD_START_RUN":
			_start_run(p.run_seed, events)
		"CMD_BUY_META_UPGRADE":
			var cost: int = _upgrade.levels[meta_level].cost
			currency_essence -= cost
			meta_level += 1
			events.append(_event("EVT_META_UPGRADED", {"upgrade_id": _upgrade.id, "new_level": meta_level,
				"cost_paid": cost, "remaining_currency": currency_essence}))
		"CMD_PLACE_ITEM":
			var item: Dictionary = bench.pop_at(_bench_index(p.instance_id))
			_unload(p.target_cell)
			grid[p.target_cell] = item
			_recompute(events)
		"CMD_MOVE_ITEM":
			var source = grid[p.from_cell]
			grid[p.from_cell] = grid[p.to_cell]
			grid[p.to_cell] = source
			_recompute(events)
		"CMD_REMOVE_ITEM":
			_unload(p.from_cell)
			_recompute(events)
		"CMD_TOGGLE_INSURE":
			grid[p.cell].insured = not grid[p.cell].insured
			events.append(_event("EVT_GRID_RECOMPUTED", metrics.duplicate(true)))
		"CMD_START_WAVE":
			_start_wave(events)
		"CMD_STEP_TICKS":
			for i in p.ticks:
				_tick(events)
				if phase != "COMBAT":
					break
		"CMD_PICK_REWARD":
			_grant("MODULE", pending_offers[p.offer_index])
			for id in pending_relic_templates:
				_grant("RELIC", id)
			pending_offers.clear()
			pending_relic_templates.clear()
			wave += 1
			wave_tick = 0
			_transition("PREP", events)
		"CMD_EXTRACT":
			_finish("EXTRACTED_EARLY", events)
		"CMD_CONFIRM_SUMMARY":
			currency_essence = mini(_currency.max_cap, currency_essence + summary.earned_currency)
			if summary.outcome == "FAILED_VAULT_ONLY":
				stats.runs_failed += 1
			else:
				stats.runs_extracted += 1
			stats.relics_extracted_total += summary.relics_secured.size()
			stats.highest_wave_cleared = maxi(stats.highest_wave_cleared, completed_waves)
			_clear_run()
			_transition("HUB", events)
	if phase != "HUB":
		var args := {}
		for field in FIELDS.get(kind, []):
			args[field] = str(p[field]) if field == "run_seed" else p[field]
		_journal.append({"type": kind, "seq": str(seq), "payload": args})
	return events


func _grant(kind: String, id: int) -> void:
	bench.append({"instance_id": _next_instance_id, "kind": kind, "template_id": id,
		"refine_stacks": 0, "insured": false, "cooldown": 0, "prd_miss_count": 0})
	_next_instance_id += 1


func _unload(cell: int) -> void:
	var item = grid[cell]
	if item != null:
		item.insured = false
		bench.append(item)
		grid[cell] = null


func _start_run(seed_value: int, events: Array) -> void:
	stats.runs_started += 1
	combat_rng.state = SimRng.splitmix64(seed_value ^ 0x434F4D4241545F31)
	loot_rng.state = SimRng.splitmix64(seed_value ^ 0x4C4F4F545F323032)
	wave = 1
	for id in _rules.starter_module_ids:
		_grant("MODULE", id)
	for slot in _rules.starter_default_layout:
		grid[slot.cell] = bench[slot.slot_index]
		bench[slot.slot_index] = null
	bench = bench.filter(func(item): return item != null)
	for i in meta_level:
		var id: int = _upgrade.levels[i].bonus_starter_module_id
		if id != 0:
			_grant("MODULE", id)
	_transition("PREP", events)
	_recompute(events)


func _meta_bonus() -> int:
	return 0 if meta_level == 0 else _upgrade.levels[meta_level - 1].global_dmg_bonus_milli


func _recompute(events: Variant = null) -> void:
	var result := _dag.evaluate(grid, _meta_bonus())
	metrics = result.metrics
	_turrets = result.turrets
	if events != null:
		events.append(_event("EVT_GRID_RECOMPUTED", metrics.duplicate(true)))


func _preview(p: Dictionary) -> Dictionary:
	var item: Dictionary = grid[p.from_cell] if p.source_kind == "GRID" else bench[_bench_index(p.instance_id)]
	var trial: Dictionary = _dag.preview(grid, item, p.from_cell, p.to_cell, _meta_bonus()).metrics
	var result := {"valid": true, "preview_links": trial.links}
	var keys := {"dps_milli": "total_dps_milli", "splash_dps_milli": "total_splash_dps_milli",
		"refine_gain": "expected_refine_gain_value"}
	for name in keys:
		var field: String = keys[name]
		result["current_" + name] = metrics[field]
		result["preview_" + name] = trial[field]
		result["delta_" + name] = trial[field] - metrics[field]
	return result


func _start_wave(events: Array) -> void:
	wave_tick = 0
	for item in grid:
		if item != null:
			item.cooldown = 0
			item.prd_miss_count = 0
	_spawned.clear()
	_remaining = 0
	for group in _waves[wave].spawns:
		_spawned.append(0)
		_remaining += group.count
	_transition("COMBAT", events)


func _spawn_due(events: Array) -> void:
	var groups: Array = _waves[wave].spawns
	for i in groups.size():
		var group: Dictionary = groups[i]
		if _spawned[i] >= group.count or wave_tick < group.start_tick:
			continue
		if (wave_tick - group.start_tick) % group.interval_ticks != 0:
			continue
		_spawned[i] += 1
		_remaining -= 1
		var spec: Dictionary = _enemy_specs[group.enemy_id]
		var enemy := {"enemy_uid": _next_enemy_uid, "enemy_id": spec.id, "hp": spec.max_hp,
			"max_hp": spec.max_hp, "lane_pos_milli": 0}
		_next_enemy_uid += 1
		events.append(_event("EVT_ENEMY_SPAWNED", enemy.duplicate()))
		enemy.speed = spec.speed_milli_per_tick
		enemy.wall_damage = spec.wall_damage
		enemy.def_ratio = SCALE * _rules.defense_k / (spec.defense + _rules.defense_k)
		enemies.append(enemy)


static func _ahead(a: Dictionary, b: Dictionary) -> bool:
	if a.lane_pos_milli == b.lane_pos_milli:
		return a.enemy_uid < b.enemy_uid
	return a.lane_pos_milli > b.lane_pos_milli


func _fire(gun: Dictionary, item: Dictionary, events: Array) -> void:
	var targets := enemies.duplicate()
	targets.sort_custom(_ahead)
	var crit := combat_rng.next_milli() < mini(SCALE, gun.prd_c * (item.prd_miss_count + 1))
	item.prd_miss_count = 0 if crit else item.prd_miss_count + 1
	item.cooldown = gun.interval
	var jitter := combat_rng.next_range_int(_rules.damage_jitter_min_milli, _rules.damage_jitter_max_milli)
	var d3: int = gun.d2 * (SCALE + (_rules.base_crit_dmg_bonus_milli if crit else 0)) / SCALE
	var d4 := d3 * jitter / SCALE
	var ids := []
	var damages := []
	var count := mini(gun.splash, targets.size())
	for i in count:
		var enemy: Dictionary = targets[i]
		var damage := maxi(1, d4 * enemy.def_ratio / SCALE)
		enemy.hp -= damage
		ids.append(enemy.enemy_uid)
		damages.append(damage)
	events.append(_event("EVT_TURRET_FIRED", {"cell": gun.cell, "module_id": gun.module_id,
		"target_uids": ids, "damages": damages, "is_crit": crit}))
	for i in count:
		var enemy: Dictionary = targets[i]
		if enemy.hp <= 0:
			enemies.erase(enemy)
			events.append(_event("EVT_ENEMY_KILLED", {"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id}))


func _leak(uid: int, damage: int, events: Array) -> void:
	wall_hp -= damage
	events.append(_event("EVT_WALL_DAMAGED", {"enemy_uid": uid, "damage": damage,
		"wall_hp": wall_hp, "wall_max_hp": _rules.wall_max_hp}))


func _timeout(events: Array) -> void:
	for enemy in enemies:
		_leak(enemy.enemy_uid, enemy.wall_damage, events)
	enemies.clear()
	var groups: Array = _waves[wave].spawns
	for i in groups.size():
		var group: Dictionary = groups[i]
		while _spawned[i] < group.count:
			_leak(_next_enemy_uid, _enemy_specs[group.enemy_id].wall_damage, events)
			_next_enemy_uid += 1
			_spawned[i] += 1
	_remaining = 0


func _tick(events: Array) -> void:
	wave_tick += 1
	if _remaining > 0:
		_spawn_due(events)
	for gun in _turrets:
		var item: Dictionary = grid[gun.cell]
		if item.cooldown > 0:
			item.cooldown -= 1
		if item.cooldown == 0 and not enemies.is_empty():
			_fire(gun, item, events)
	# Maintain uid order independently of temporary target selection.
	var leaked := false
	for enemy in enemies:
		enemy.lane_pos_milli += enemy.speed
		if enemy.lane_pos_milli >= _rules.lane_length_milli:
			leaked = true
	if leaked:
		var i := 0
		while i < enemies.size():
			var enemy: Dictionary = enemies[i]
			if enemy.lane_pos_milli >= _rules.lane_length_milli:
				_leak(enemy.enemy_uid, enemy.wall_damage, events)
				enemies.remove_at(i)
			else:
				i += 1
	if wall_hp > 0 and wave_tick >= _rules.max_wave_ticks and (_remaining > 0 or not enemies.is_empty()):
		_timeout(events)
	if wall_hp <= 0:
		_finish("FAILED_VAULT_ONLY", events)
	elif _remaining == 0 and enemies.is_empty():
		_win_wave(events)


func _win_wave(events: Array) -> void:
	completed_waves += 1
	# Pass 2 emitted these links in refiner cell order, then U/R/D/L.
	var changed := false
	for link in metrics.links:
		if link.kind != "REFINE_RELIC":
			continue
		var item: Dictionary = grid[link.to_cell]
		var old: int = item.refine_stacks
		if old >= _relic.max_refine_stacks:
			continue
		var spec: Dictionary = _modules[grid[link.from_cell].template_id]
		item.refine_stacks = mini(_relic.max_refine_stacks, old + spec.refine_stacks_per_wave)
		changed = true
		events.append(_event("EVT_RELIC_REFINED", {"cell": link.to_cell, "instance_id": item.instance_id,
			"old_stacks": old, "new_stacks": item.refine_stacks, "new_base_value": _dag.relic_value(item.refine_stacks)}))
	if changed:
		_recompute(events)
	if wave == _rules.max_waves:
		_finish("EXTRACTED_FULL", events)
		return
	_transition("REWARD_PICK", events)
	for i in _rules.reward_offer_count:
		pending_offers.append(_offer_ids[loot_rng.weighted_pick_index(_weights)])
	for i in _waves[wave].drop_relic_count:
		pending_relic_templates.append(_waves[wave].drop_relic_id)
	events.append(_event("EVT_REWARD_OFFERED", {"wave": wave, "module_offers": pending_offers.duplicate(),
		"dropped_relic_templates": pending_relic_templates.duplicate()}))


func _multiplier(cleared: int) -> int:
	return _rules.extract_multipliers_milli.get(str(cleared), 0)


func _finish(outcome: String, events: Array) -> void:
	var failed := outcome == "FAILED_VAULT_ONLY"
	var multiplier: int = _rules.failed_vault_multiplier_milli if failed else _multiplier(completed_waves)
	var secured := []
	var lost := []
	var value := 0
	for item in grid:
		if item == null or item.kind != "RELIC":
			continue
		if failed and not item.insured:
			lost.append(item.instance_id)
		else:
			secured.append(item.instance_id)
			value += _dag.relic_value(item.refine_stacks)
	for item in bench:
		if item.kind == "RELIC":
			lost.append(item.instance_id)
	_transition("RUN_SUMMARY", events)
	summary = {"outcome": outcome, "completed_waves": completed_waves, "multiplier_milli": multiplier,
		"relics_secured": secured, "relics_lost": lost, "earned_currency": value * multiplier / SCALE,
		"state_hash": compute_state_hash()}
	events.append(_event("EVT_RUN_ENDED", summary.duplicate(true)))


func get_snapshot() -> Dictionary:
	var cells := []
	for cell in grid.size():
		if grid[cell] != null:
			var item: Dictionary = grid[cell].duplicate()
			item.cell = cell
			item.active = cell in metrics.active_cells
			cells.append(item)
	var snapshot := {"contract_version": VERSION, "data_version": _rules.data_version,
		"phase": phase, "wave": wave, "completed_waves": completed_waves,
		"wave_tick": wave_tick, "wall_hp": wall_hp, "wall_max_hp": _rules.wall_max_hp,
		"currency_essence": currency_essence, "meta_level": meta_level, "last_seq": last_seq,
		"safe_vault_slots": _rules.safe_vault_slots, "unlocked_cells": _rules.unlocked_cells.duplicate(),
		"insured_instance_ids": _insured_ids(), "extract_multiplier_milli": _multiplier(completed_waves),
		"next_wave_multiplier_milli": _multiplier(completed_waves + 1), "grid": cells,
		"bench": bench.duplicate(true), "enemies": enemies.duplicate(true), "summary": summary.duplicate(true),
		"pending_offers": pending_offers.duplicate(), "pending_relic_templates": pending_relic_templates.duplicate(),
		"state_hash": compute_state_hash()}
	snapshot.merge(metrics.duplicate(true))
	return snapshot


static func _fnv1a64(input: String) -> String:
	var h := -3750763034362895579 # 0xcbf29ce484222325
	for byte in input.to_utf8_buffer():
		h = (h ^ byte) * 0x100000001b3
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_s64(0, h)
	bytes.reverse()
	return "fnv1a64:" + bytes.hex_encode()


func compute_state_hash() -> String:
	var cells := PackedStringArray()
	for cell in grid.size():
		var item = grid[cell]
		if item == null:
			cells.append("0:EMPTY:0:0:0:0:0:0")
		else:
			cells.append("%d:%s:%d:%d:%d:%d:%d:%d" % [item.instance_id, item.kind, item.template_id,
				int(cell in metrics.active_cells), item.refine_stacks, int(item.insured), item.cooldown, item.prd_miss_count])
	var sorted := bench.duplicate()
	sorted.sort_custom(func(a, b): return a.instance_id < b.instance_id)
	var items := PackedStringArray()
	for item in sorted:
		items.append("%d:%s:%d:%d" % [item.instance_id, item.kind, item.template_id, item.refine_stacks])
	var live := PackedStringArray()
	for enemy in enemies:
		live.append("%d:%d:%d:%d" % [enemy.enemy_uid, enemy.enemy_id, enemy.hp, enemy.lane_pos_milli])
	return _fnv1a64("|".join(["v1", VERSION, _rules.data_version, phase, wave, completed_waves,
		wave_tick, wall_hp, currency_essence, meta_level, last_seq, _next_instance_id,
		combat_rng.state, loot_rng.state, "G:" + ",".join(cells), "B:" + ",".join(items),
		"E:" + ",".join(live), "O:" + ",".join(pending_offers), "R:" + ",".join(pending_relic_templates)]))


func export_save_v1(updated_unix: int) -> Dictionary:
	var save := {"save_version": 1, "data_version": _rules.data_version, "updated_unix": updated_unix,
		"meta": {"currencies": {str(_currency.id): currency_essence},
			"upgrades": {str(_upgrade.id): meta_level}, "stats": stats.duplicate()}, "active_run": null}
	if phase != "HUB":
		save.active_run = {"commands": _journal.duplicate(true), "state_hash": compute_state_hash()}
	save.checksum = _fnv1a64(JSON.stringify(save, "", true))
	return save


static func _valid_number(value: Variant, cap: int = 0x7fffffffffffffff) -> bool:
	return value is int and value >= 0 and value <= cap


func _valid_save(save: Dictionary) -> bool:
	if not save.get("checksum") is String or not save.get("save_version") is int or save.save_version != 1:
		return false
	if not save.get("data_version") is String or save.data_version != _rules.data_version:
		return false
	if not _valid_number(save.get("updated_unix")) or not save.has("active_run") or not save.get("meta") is Dictionary:
		return false
	var meta: Dictionary = save.meta
	for key in ["currencies", "upgrades", "stats"]:
		if not meta.get(key) is Dictionary:
			return false
	if not _valid_number(meta.currencies.get(str(_currency.id)), _currency.max_cap):
		return false
	if not _valid_number(meta.upgrades.get(str(_upgrade.id)), _upgrade.max_level):
		return false
	for key in EMPTY_STATS:
		if not _valid_number(meta.stats.get(key)):
			return false
	if meta.stats.highest_wave_cleared > _rules.max_waves:
		return false
	var checksum: String = save.checksum
	save.erase("checksum")
	return checksum == _fnv1a64(JSON.stringify(save, "", true))


static func _positive_decimal(value: Variant) -> bool:
	return value is String and value.is_valid_int() and int(value) > 0 and str(int(value)) == value


func _restore(meta: Dictionary, commands: Array) -> void:
	_clear_run()
	phase = "HUB"
	currency_essence = meta.currencies[str(_currency.id)]
	meta_level = meta.upgrades[str(_upgrade.id)]
	stats = meta.stats.duplicate()
	if not commands.is_empty():
		stats.runs_started -= 1
		last_seq = 0
		for cmd in commands:
			var events := dispatch(cmd)
			if not events.is_empty() and events[0].type == "EVT_COMMAND_REJECTED":
				return


func import_save_v1(save_dict: Dictionary) -> Dictionary:
	var save: Dictionary = _normalize_json(save_dict)
	var corrupt := {"ok": false, "code": "SAVE_CORRUPTED"}
	if not _valid_save(save):
		return corrupt
	var active = save.active_run
	var commands := []
	if active != null:
		if not active is Dictionary or not active.get("commands") is Array or active.commands.is_empty():
			return corrupt
		if not active.get("state_hash") is String or save.meta.stats.runs_started < 1:
			return corrupt
		for cmd in active.commands:
			if not cmd is Dictionary or not cmd.get("type") is String or not cmd.get("payload") is Dictionary:
				return corrupt
			if not _positive_decimal(cmd.get("seq")):
				return corrupt
			cmd.seq = int(cmd.seq)
			if commands.is_empty():
				if cmd.type != "CMD_START_RUN" or not _positive_decimal(cmd.payload.get("run_seed")):
					return corrupt
				cmd.payload.run_seed = int(cmd.payload.run_seed)
			elif not PHASES.has(cmd.type) or PHASES[cmd.type] == "HUB" or cmd.type in [PREVIEW, "CMD_CONFIRM_SUMMARY"]:
				return corrupt
			commands.append(cmd)
		# Reject even correctly checksummed journals that cannot reproduce their state.
		var trial := SimWorld.new()
		trial.init_from_data(_data)
		trial._restore(save.meta, commands)
		if trial._journal.size() != commands.size() or trial.compute_state_hash() != active.state_hash:
			return corrupt
	_restore(save.meta, commands)
	return {"ok": true}
