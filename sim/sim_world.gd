class_name SimWorld
extends RefCounted
## The host owns persistence and the clock. Only successful writes advance last_seq.
const VERSION := "2.2.0"
const M4_DATA := "2.1.0"
const Finale := preload("res://sim/extraction_finale.gd")
const SaveValidation := preload("res://sim/save_validation.gd")
const OVERLOAD := "CMD_TRIGGER_OVERLOAD"
const V2_DATA := "2.0.0"
const CORE := 500001
const GRID := 500002
const SCALE := 1000
const PREVIEW := "CMD_PREVIEW_PLACEMENT"
const PHASES := {
	"CMD_SAVE_BLUEPRINT": "PREP", "CMD_APPLY_BLUEPRINT": "PREP",
	"CMD_START_RUN": "HUB", "CMD_BUY_META_UPGRADE": "HUB",
	"CMD_PLACE_ITEM": "PREP", "CMD_MOVE_ITEM": "PREP", "CMD_REMOVE_ITEM": "PREP",
	"CMD_TOGGLE_INSURE": "PREP", PREVIEW: "PREP", "CMD_START_WAVE": "PREP",
	"CMD_EXTRACT": "PREP", "CMD_STEP_TICKS": "COMBAT", OVERLOAD: "COMBAT",
	"CMD_PICK_REWARD": "REWARD_PICK", "CMD_CONFIRM_SUMMARY": "RUN_SUMMARY",
}
const FIELDS := {
	"CMD_SAVE_BLUEPRINT": ["slot"], "CMD_APPLY_BLUEPRINT": ["slot"],
	"CMD_START_RUN": ["run_seed"], "CMD_BUY_META_UPGRADE": ["upgrade_id"],
	"CMD_PLACE_ITEM": ["instance_id", "target_cell"], "CMD_MOVE_ITEM": ["from_cell", "to_cell"],
	"CMD_REMOVE_ITEM": ["from_cell"], "CMD_TOGGLE_INSURE": ["cell"],
	PREVIEW: ["source_kind", "instance_id", "from_cell", "to_cell"],
	OVERLOAD: ["cell"], "CMD_STEP_TICKS": ["ticks"], "CMD_PICK_REWARD": ["offer_index"],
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
var meta_grid_level := 0
var blueprints := []
var unlocked_cells: Array:
	get:
		return _rules.unlocked_cells if meta_grid_level == 0 else _upgrades[GRID].levels[meta_grid_level - 1].unlocked_cells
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
var _upgrades := {}
var _relics := {}
var _initial_blueprints := []
var _speed_bonus := 0
var _hp_bonus := 0
var _groups := []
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
var _legacy_commands := 0
var _instant_receipt := false
var overload := preload("res://sim/overload_valve.gd").new()
var extraction_active := false
var extraction_load := 0
var extraction_ticks_left := 0
var _damage_by_module := {}
var _breach_defense := 0
var _breach_max_hp := 0


## Godot's JSON parser can return integral tokens as doubles. Normalize exclusively
## at the file boundary. Large signed seeds/seqs in saves use decimal strings.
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
	_upgrades.clear()
	_relics.clear()
	for spec in _data.meta_upgrades.upgrades:
		_upgrades[spec.id] = spec
	for spec in _data.relics.relics:
		_relics[spec.id] = spec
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
	_dag = GridDag.new(_rules, _modules, _relics)
	meta_level = 0
	meta_grid_level = 0
	blueprints = _empty_blueprints()
	currency_essence = 0
	last_seq = 0
	stats = EMPTY_STATS.duplicate()
	phase = "HUB"
	_clear_run()


func _empty_blueprints() -> Array:
	var slots := []
	for slot in _rules.blueprint_slots:
		slots.append([])
	return slots


func _clear_run() -> void:
	_damage_by_module.clear()
	_initial_blueprints = []
	_groups = []
	_speed_bonus = 0
	_hp_bonus = 0
	grid.resize(GridDag.SIZE)
	grid.fill(null)
	bench.clear()
	enemies.clear()
	pending_offers.clear()
	pending_relic_templates.clear()
	_journal.clear()
	_legacy_commands = 0
	_instant_receipt = false
	overload.reset()
	extraction_active = false
	extraction_load = 0
	extraction_ticks_left = 0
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


func can_extract() -> bool:
	return phase == "PREP" and completed_waves > 0 and Finale.next_window(_rules, completed_waves - 1) == completed_waves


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
			if cell not in unlocked_cells:
				return "CELL_LOCKED"
	match kind:
		"CMD_START_RUN":
			if p.run_seed < 1:
				return "INVALID_PAYLOAD"
		"CMD_BUY_META_UPGRADE":
			if not _upgrades.has(p.upgrade_id):
				return "UNKNOWN_UPGRADE_ID"
			var level := meta_level if p.upgrade_id == CORE else meta_grid_level
			var upgrade: Dictionary = _upgrades[p.upgrade_id]
			if level >= upgrade.max_level:
				return "MAX_UPGRADE_REACHED"
			if currency_essence < upgrade.levels[level].cost:
				return "INSUFFICIENT_CURRENCY"
		"CMD_SAVE_BLUEPRINT", "CMD_APPLY_BLUEPRINT":
			if p.slot < 0 or p.slot >= blueprints.size():
				return "INVALID_BLUEPRINT_SLOT"
			if kind == "CMD_APPLY_BLUEPRINT" and blueprints[p.slot].is_empty():
				return "BLUEPRINT_EMPTY"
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
			if not _relics[item.template_id].insurable:
				return "RELIC_NOT_INSURABLE"
			if not item.insured and _insured_ids().size() >= _rules.safe_vault_slots:
				return "VAULT_FULL"
		"CMD_EXTRACT":
			if not can_extract() and not (_instant_receipt and completed_waves > 0):
				return "EXTRACT_NOT_AVAILABLE"
		OVERLOAD:
			return overload.validate(self, p.cell)
		"CMD_STEP_TICKS":
			if p.ticks < 1 or p.ticks > 1200:
				return "INVALID_PAYLOAD"
		"CMD_PICK_REWARD":
			if p.offer_index < 0 or p.offer_index >= pending_offers.size():
				return "INVALID_OFFER_INDEX"
	return ""


func dispatch(cmd: Dictionary) -> Array[Dictionary]:
	var kind: String = cmd.type if cmd.get("type") is String else ""
	var seq: int = cmd.seq if cmd.get("seq") is int else -1
	var p: Dictionary = cmd.payload if cmd.get("payload") is Dictionary else {}
	if kind == OVERLOAD and p.has("source_cell"):
		p = {} if p.has("cell") else {"cell": p.source_cell}
	var code := _validate(kind, seq, p) if cmd.get("payload") is Dictionary else "INVALID_PAYLOAD"
	if not code.is_empty():
		return [_event("EVT_COMMAND_REJECTED", {
			"seq": seq, "cmd_type": kind, "code": code, "detail": "%s / %s / %s" % [phase, kind, code]})]
	if kind == PREVIEW:
		return [_event("EVT_PREVIEW_RESULT", _preview(p))]
	last_seq = seq
	var events: Array[Dictionary] = []
	match kind:
		"CMD_START_RUN":
			_start_run(p.run_seed, events)
		"CMD_BUY_META_UPGRADE":
			var level := meta_level if p.upgrade_id == CORE else meta_grid_level
			var cost: int = _upgrades[p.upgrade_id].levels[level].cost
			currency_essence -= cost
			if p.upgrade_id == CORE:
				meta_level += 1
			else:
				meta_grid_level += 1
			events.append(_event("EVT_META_UPGRADED", {"upgrade_id": p.upgrade_id, "new_level": level + 1,
				"cost_paid": cost, "remaining_currency": currency_essence}))
		"CMD_SAVE_BLUEPRINT":
			var layout := []
			for cell in grid.size():
				if grid[cell] != null and grid[cell].kind == "MODULE":
					layout.append({"cell": cell, "template_id": grid[cell].template_id})
			blueprints[p.slot] = layout
			events.append(_event("EVT_BLUEPRINT_SAVED", {"slot": p.slot, "module_count": layout.size()}))
		"CMD_APPLY_BLUEPRINT":
			_apply_blueprint(p.slot, events)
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
		OVERLOAD:
			overload.trigger(self, p.cell, events)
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
			if _instant_receipt:
				_finish("EXTRACTED_FULL" if completed_waves >= _rules.campaign_waves else "EXTRACTED_EARLY", events)
			else:
				Finale.start(self, events)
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
		"refine_stacks": 0, "insured": false, "cooldown": 0, "prd_miss_count": 0,
		"cracked": false, "wave_kill_stacks": 0})
	if kind == "RELIC":
		bench.back().merge({"acquired_wave": completed_waves, "escort_waves": 0, "peak_refine": 0})
	_next_instance_id += 1


func _unload(cell: int) -> void:
	var item = grid[cell]
	if item != null:
		item.insured = false
		bench.append(item)
		grid[cell] = null


func _apply_blueprint(slot: int, events: Array) -> void:
	for cell in grid.size():
		if grid[cell] != null and grid[cell].kind == "MODULE":
			_unload(cell)
	var placed := 0
	for entry in blueprints[slot]:
		if entry.cell not in unlocked_cells or grid[entry.cell] != null:
			continue
		for i in bench.size():
			if bench[i].kind == "MODULE" and bench[i].template_id == entry.template_id:
				grid[entry.cell] = bench.pop_at(i)
				placed += 1
				break
	events.append(_event("EVT_BLUEPRINT_APPLIED", {"slot": slot, "placed_count": placed,
		"skipped_count": blueprints[slot].size() - placed}))
	_recompute(events)


func _start_run(seed_value: int, events: Array) -> void:
	_initial_blueprints = blueprints.duplicate(true)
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
		var id: int = _upgrades[CORE].levels[i].bonus_starter_module_id
		if id != 0:
			_grant("MODULE", id)
	_transition("PREP", events)
	_recompute(events)


func _meta_bonus() -> int:
	return 0 if meta_level == 0 else _upgrades[CORE].levels[meta_level - 1].global_dmg_bonus_milli


func _recompute(events: Variant = null) -> void:
	var live := grid
	if overload.offline >= 0:
		live = grid.duplicate()
		live[overload.offline] = null
	var result := _dag.evaluate(live, _meta_bonus())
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
	overload.reset(_rules.overload_max_charges_per_wave)
	_breach_defense = 0
	_breach_max_hp = 0
	wave_tick = 0
	_speed_bonus = 0
	_hp_bonus = 0
	_transition("COMBAT", events)
	for item in bench:
		item.wave_kill_stacks = 0
	for cell in grid.size():
		var item = grid[cell]
		if item == null:
			continue
		item.cooldown = 0
		item.prd_miss_count = 0
		item.wave_kill_stacks = 0
		if item.kind == "RELIC":
			var relic: Dictionary = _relics[item.template_id]
			_hp_bonus += relic.enemy_hp_bonus_milli
			if not extraction_active and relic.start_wave_wall_heal > 0:
				var heal := mini(_rules.wall_max_hp - wall_hp, relic.start_wave_wall_heal)
				wall_hp += heal
				events.append(_event("EVT_WALL_HEALED", {"amount": heal, "wall_hp": wall_hp,
					"wall_max_hp": _rules.wall_max_hp}))
		elif cell in metrics.active_cells:
			var spec: Dictionary = _modules[item.template_id]
			if not extraction_active:
				wall_hp = maxi(1, wall_hp - spec.start_wave_wall_cost)
			_speed_bonus = mini(_rules.max_enemy_speed_bonus_milli, _speed_bonus + spec.enemy_speed_bonus_milli)
	_spawned.clear()
	_remaining = 0
	_groups = _waves[mini(wave, _rules.campaign_waves)].spawns
	if extraction_active:
		_groups = Finale.groups(self, _groups)
	for group in _groups:
		_spawned.append(0)
		_remaining += group.count


func _spawn_due(events: Array) -> void:
	for i in _groups.size():
		var group: Dictionary = _groups[i]
		if _spawned[i] >= group.count or wave_tick < group.start_tick:
			continue
		if (wave_tick - group.start_tick) % group.interval_ticks != 0:
			continue
		_spawned[i] += 1
		_remaining -= 1
		var spec: Dictionary = _enemy_specs[group.enemy_id]
		var extra := maxi(0, wave - _rules.campaign_waves)
		var hp: int = spec.max_hp * (SCALE + extra * _rules.endless_hp_step_milli) / SCALE
		hp = hp * (SCALE + _hp_bonus) / SCALE
		if extraction_active:
			hp = Finale.health(self, hp)
		var enemy := {"enemy_uid": _next_enemy_uid, "enemy_id": spec.id, "hp": hp,
			"max_hp": hp, "lane_pos_milli": 0}
		_next_enemy_uid += 1
		events.append(_event("EVT_ENEMY_SPAWNED", enemy.duplicate()))
		enemy.speed = spec.speed_milli_per_tick
		enemy.wall_damage = spec.wall_damage
		enemy.defense = spec.defense + extra * _rules.endless_def_step
		enemy.slow_milli = 0
		enemy.slow_ticks = 0
		enemies.append(enemy)


static func _ahead(a: Dictionary, b: Dictionary) -> bool:
	if a.lane_pos_milli == b.lane_pos_milli:
		return a.enemy_uid < b.enemy_uid
	return a.lane_pos_milli > b.lane_pos_milli


static func _highest_hp(a: Dictionary, b: Dictionary) -> bool:
	return a.hp > b.hp if a.hp != b.hp else _ahead(a, b)


func _fire(gun: Dictionary, item: Dictionary, events: Array) -> void:
	var targets := enemies.duplicate()
	if targets.size() > 1:
		targets.sort_custom(_highest_hp if gun.target_mode == "HIGHEST_HP" else _ahead)
	var crit := combat_rng.next_milli() < mini(SCALE, gun.prd_c * (item.prd_miss_count + 1))
	item.prd_miss_count = 0 if crit else item.prd_miss_count + 1
	item.cooldown = gun.interval
	var jitter := combat_rng.next_range_int(_rules.damage_jitter_min_milli, _rules.damage_jitter_max_milli)
	var d2: int = gun.d2
	if item.wave_kill_stacks > 0:
		var mult: int = gun.mult + gun.ramp * item.wave_kill_stacks
		d2 = gun.d1 * maxi(_rules.min_dmg_mult_milli, mult) / SCALE
	var overloaded: bool = overload.remaining > 0 and gun.cell in overload.cells
	if overloaded:
		d2 = d2 * _rules.overload_dmg_mult_milli / SCALE
	var d3: int = d2 * (SCALE + (gun.crit_damage if crit else 0)) / SCALE
	var d4 := d3 * jitter / SCALE
	var ids := []
	var damages := []
	var count := mini(gun.splash, targets.size())
	for i in count:
		var enemy: Dictionary = targets[i]
		var defense: int = enemy.defense * (SCALE - gun.armor_pen_milli) / SCALE
		var ratio: int = SCALE * _rules.defense_k / (defense + _rules.defense_k)
		var damage := maxi(1, d4 * ratio / SCALE)
		enemy.slow_milli = maxi(enemy.slow_milli, gun.slow_milli)
		enemy.slow_ticks = maxi(enemy.slow_ticks, gun.slow_ticks)
		_damage_by_module[gun.module_id] = _damage_by_module.get(gun.module_id, 0) + mini(enemy.hp, damage)
		enemy.hp -= damage
		ids.append(enemy.enemy_uid)
		damages.append(damage)
	events.append(_event("EVT_TURRET_FIRED", {"cell": gun.cell, "module_id": gun.module_id,
		"target_uids": ids, "damages": damages, "is_crit": crit, "overloaded": overloaded}))
	for i in count:
		var enemy: Dictionary = targets[i]
		if enemy.hp <= 0:
			enemies.erase(enemy)
			item.wave_kill_stacks = mini(gun.stack_cap, item.wave_kill_stacks + 1)
			events.append(_event("EVT_ENEMY_KILLED", {"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id}))


func _leak(uid: int, enemy: Dictionary, events: Array) -> void:
	var damage: int = enemy.wall_damage
	_breach_defense = maxi(_breach_defense, enemy.defense)
	_breach_max_hp = maxi(_breach_max_hp, enemy.max_hp)
	wall_hp -= damage
	events.append(_event("EVT_WALL_DAMAGED", {"enemy_uid": uid, "damage": damage,
		"wall_hp": wall_hp, "wall_max_hp": _rules.wall_max_hp}))
	var cracked := false
	for cell in grid.size():
		var item = grid[cell]
		if item != null and item.kind == "RELIC" and not item.cracked and _relics[item.template_id].fragile:
			item.cracked = true
			cracked = true
			events.append(_event("EVT_RELIC_CRACKED", {"cell": cell, "instance_id": item.instance_id}))
	if cracked:
		_recompute(events)


func _timeout(events: Array) -> void:
	for enemy in enemies:
		_leak(enemy.enemy_uid, enemy, events)
	enemies.clear()
	for i in _groups.size():
		var group: Dictionary = _groups[i]
		while _spawned[i] < group.count:
			_leak(_next_enemy_uid, _enemy_specs[group.enemy_id], events)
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
		enemy.lane_pos_milli += maxi(1, enemy.speed * (SCALE + _speed_bonus - enemy.slow_milli) / SCALE)
		if enemy.slow_ticks > 0:
			enemy.slow_ticks -= 1
			if enemy.slow_ticks == 0:
				enemy.slow_milli = 0
		if enemy.lane_pos_milli >= _rules.lane_length_milli:
			leaked = true
	if leaked:
		var i := 0
		while i < enemies.size():
			var enemy: Dictionary = enemies[i]
			if enemy.lane_pos_milli >= _rules.lane_length_milli:
				_leak(enemy.enemy_uid, enemy, events)
				enemies.remove_at(i)
			else:
				i += 1
	if overload.heat > 0 or overload.cooldown > 0:
		overload.tick(self, events)
	if extraction_active:
		Finale.resolve(self, events)
		return
	if wall_hp > 0 and wave_tick >= _rules.max_wave_ticks and (_remaining > 0 or not enemies.is_empty()):
		_timeout(events)
	if wall_hp <= 0:
		_finish("FAILED_VAULT_ONLY", events)
	elif _remaining == 0 and enemies.is_empty():
		_win_wave(events)


func _win_wave(events: Array) -> void:
	completed_waves += 1
	for item in grid:
		if item != null and item.kind == "RELIC":
			item.escort_waves += 1
	# Pass 2 emitted these links in refiner cell order, then U/R/D/L.
	var changed := false
	for link in metrics.links:
		if link.kind != "REFINE_RELIC":
			continue
		var item: Dictionary = grid[link.to_cell]
		var old: int = item.refine_stacks
		if old >= _relics[item.template_id].max_refine_stacks:
			continue
		var spec: Dictionary = _modules[grid[link.from_cell].template_id]
		item.refine_stacks = mini(_relics[item.template_id].max_refine_stacks, old + spec.refine_stacks_per_wave)
		item.peak_refine = maxi(item.peak_refine, item.refine_stacks)
		changed = true
		events.append(_event("EVT_RELIC_REFINED", {"cell": link.to_cell, "instance_id": item.instance_id,
			"old_stacks": old, "new_stacks": item.refine_stacks, "new_base_value": _dag.relic_value(grid, link.to_cell, item.refine_stacks)}))
	if changed:
		_recompute(events)
	overload.recover(self, events)
	_transition("REWARD_PICK", events)
	# Only the V2 prefix replays with replacement, preserving earlier choices.
	var weights := _weights.duplicate()
	for i in _rules.reward_offer_count:
		var index := loot_rng.weighted_pick_index(weights)
		if index < 0:
			break
		pending_offers.append(_offer_ids[index])
		if _journal.size() >= _legacy_commands:
			weights[index] = 0
	var endless: bool = wave > _rules.campaign_waves
	var spec: Dictionary = _waves[mini(wave, _rules.campaign_waves)]
	var pool: Array = _rules.endless_drop_relic_pool if endless else spec.drop_relic_pool
	var count: int = 1 if endless else spec.drop_relic_count
	for i in count:
		var id: int = spec.drop_relic_id if pool.is_empty() else pool[loot_rng.next_range_int(0, pool.size() - 1)]
		pending_relic_templates.append(id)
	events.append(_event("EVT_REWARD_OFFERED", {"wave": wave, "module_offers": pending_offers.duplicate(),
		"dropped_relic_templates": pending_relic_templates.duplicate()}))


func _multiplier(cleared: int) -> int:
	var last: int = _rules.campaign_waves
	if cleared <= last:
		return _rules.extract_multipliers_milli.get(str(cleared), 0)
	return mini(_rules.endless_mult_cap_milli,
		_rules.extract_multipliers_milli[str(last)] + (cleared - last) * _rules.endless_mult_step_milli)


func _finish(outcome: String, events: Array) -> void:
	var failed := outcome == "FAILED_VAULT_ONLY"
	overload.recover(self, events)
	summary = preload("res://sim/relic_economy.gd").settle(_dag, grid, bench, failed,
		_multiplier(completed_waves), _journal.size() < _legacy_commands)
	summary.combat = {"extraction": extraction_active, "damage_by_module": _damage_by_module.duplicate(),
		"breach_defense": _breach_defense, "breach_max_hp": _breach_max_hp}
	extraction_active = false
	_transition("RUN_SUMMARY", events)
	summary.merge({"outcome": outcome, "completed_waves": completed_waves, "state_hash": compute_state_hash()})
	events.append(_event("EVT_RUN_ENDED", summary.duplicate(true)))


func build_forecast() -> Dictionary:
	var query := preload("res://sim/build_forecast.gd").new(_dag, grid, metrics, unlocked_cells, _meta_bonus())
	return query.read(bench, pending_offers, _multiplier(completed_waves), _multiplier(completed_waves + 1))


## Compare a hypothetical placement with the existing receipt without touching the
## journal, bench, or item dictionaries. Reuse the same pairing and escort rules.
func preview_cargo(instance_id: int, from_cell: int, to_cell: int) -> Dictionary:
	var args := {"source_kind": "GRID" if from_cell >= 0 else "BENCH",
		"instance_id": instance_id, "from_cell": from_cell, "to_cell": to_cell}
	if _validate(PREVIEW, 0, args) != "":
		return {}
	var trial := grid.duplicate()
	if from_cell >= 0:
		trial[from_cell] = grid[to_cell]
		trial[to_cell] = grid[from_cell]
	else:
		trial[to_cell] = bench[_bench_index(instance_id)]
	var projected: Dictionary = _dag.evaluate(trial, _meta_bonus(), true).metrics
	var query := preload("res://sim/build_forecast.gd").new(_dag, trial, projected, unlocked_cells, _meta_bonus())
	var result := query.read([], [], _multiplier(completed_waves), _multiplier(completed_waves + 1))
	return {"extract": result.extract, "next": result.next, "count": result.values.size(),
		"dps": projected.total_dps_milli, "delta": projected.total_dps_milli - metrics.total_dps_milli}


## The active graph is fixed during combat except for a possible burnout.
func preview_branches() -> Dictionary:
	var routes := {}
	if phase == "COMBAT":
		for cell in metrics.active_cells:
			var route := overload.branch(self, cell)
			if not route.is_empty():
				routes[cell] = route
	return routes


func get_snapshot() -> Dictionary:
	var cells := []
	for cell in grid.size():
		if grid[cell] != null:
			var item: Dictionary = grid[cell].duplicate()
			item.cell = cell
			item.active = cell in metrics.active_cells
			cells.append(item)
	var snapshot := {"extract_available": can_extract(), "next_extract_wave": Finale.next_window(_rules, completed_waves),
		"extraction_active": extraction_active, "extraction_load": extraction_load,
		"extraction_duration_ticks": _rules.extraction_duration_ticks, "extraction_ticks_left": extraction_ticks_left,
		"contract_version": VERSION, "data_version": _rules.data_version,
		"phase": phase, "wave": wave, "completed_waves": completed_waves,
		"wave_tick": wave_tick, "wall_hp": wall_hp, "wall_max_hp": _rules.wall_max_hp,
		"currency_essence": currency_essence, "meta_level": meta_level, "last_seq": last_seq,
		"safe_vault_slots": _rules.safe_vault_slots, "unlocked_cells": unlocked_cells.duplicate(),
		"meta_grid_level": meta_grid_level, "blueprints": blueprints.duplicate(true),
		"stats": stats.duplicate(), "endless_active": wave > _rules.campaign_waves,
		"insured_instance_ids": _insured_ids(), "extract_multiplier_milli": _multiplier(completed_waves),
		"next_wave_multiplier_milli": _multiplier(completed_waves + 1), "grid": cells,
		"bench": bench.duplicate(true), "enemies": enemies.duplicate(true), "summary": summary.duplicate(true),
		"pending_offers": pending_offers.duplicate(), "pending_relic_templates": pending_relic_templates.duplicate(),
		"state_hash": compute_state_hash()}
	snapshot.merge(metrics.duplicate(true))
	snapshot.merge(overload.snapshot(_rules))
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


func compute_state_hash(legacy := false, m4 := false) -> String:
	var cells := PackedStringArray()
	for cell in grid.size():
		var item = grid[cell]
		if item == null:
			cells.append("0:EMPTY:0:0:0:0:0:0:0:0")
		else:
			cells.append("%d:%s:%d:%d:%d:%d:%d:%d:%d:%d" % [item.instance_id, item.kind, item.template_id,
				int(cell in metrics.active_cells), item.refine_stacks, int(item.insured), item.cooldown, item.prd_miss_count,
				int(item.cracked), item.wave_kill_stacks])
			if not legacy and item.kind == "RELIC":
				cells[-1] += ":%d:%d:%d" % [item.acquired_wave, item.escort_waves, item.peak_refine]
	var sorted := bench.duplicate()
	sorted.sort_custom(func(a, b): return a.instance_id < b.instance_id)
	var items := PackedStringArray()
	for item in sorted:
		items.append("%d:%s:%d:%d" % [item.instance_id, item.kind, item.template_id, item.refine_stacks])
		if not legacy and item.kind == "RELIC":
			items[-1] += ":%d:%d:%d:%d" % [int(item.cracked), item.acquired_wave, item.escort_waves, item.peak_refine]
	var live := PackedStringArray()
	for enemy in enemies:
		live.append("%d:%d:%d:%d:%d:%d" % [enemy.enemy_uid, enemy.enemy_id, enemy.hp, enemy.lane_pos_milli,
			enemy.slow_milli, enemy.slow_ticks])
	var header := ["v2", V2_DATA, V2_DATA] if legacy else ["v3", VERSION, _rules.data_version, _legacy_commands]
	if m4:
		header = ["v3", M4_DATA, M4_DATA, _legacy_commands]
	var canonical := "|".join(header + [phase, wave, completed_waves,
		wave_tick, wall_hp, currency_essence, meta_level, last_seq, _next_instance_id,
		combat_rng.state, loot_rng.state, meta_grid_level, "G:" + ",".join(cells), "B:" + ",".join(items),
		"E:" + ",".join(live), "O:" + ",".join(pending_offers), "R:" + ",".join(pending_relic_templates)])
	if not legacy and not m4:
		canonical += "|M5:" + ":".join([int(_instant_receipt), int(extraction_active), extraction_load,
			extraction_ticks_left, overload.heat, overload.charges, overload.cooldown, overload.remaining,
			overload.source, overload.offline, ",".join(overload.cells)])
	return _fnv1a64(canonical)


func export_save_v1(updated_unix: int) -> Dictionary:
	return export_save_v3(updated_unix)


func export_save_v2(updated_unix: int) -> Dictionary:
	return export_save_v3(updated_unix)


func export_save_v3(updated_unix: int) -> Dictionary:
	var save := {"save_version": 3, "data_version": _rules.data_version, "updated_unix": updated_unix,
		"meta": {"currencies": {str(_currency.id): currency_essence},
			"upgrades": {str(CORE): meta_level, str(GRID): meta_grid_level},
			"blueprints": blueprints.duplicate(true), "stats": stats.duplicate()}, "active_run": null}
	if phase == "HUB" and last_seq > 0:
		save.last_seq = str(last_seq)
	if phase != "HUB":
		save.active_run = {"legacy_commands": _legacy_commands, "commands": _journal.duplicate(true), "state_hash": compute_state_hash(),
			"initial_blueprints": _initial_blueprints.duplicate(true)}
		if _instant_receipt:
			save.active_run.instant_receipt = true
	save.checksum = _fnv1a64(JSON.stringify(save, "", true))
	return save


func _restore(save: Dictionary, commands: Array) -> void:
	var meta: Dictionary = save.meta
	phase = "HUB"
	currency_essence = meta.currencies[str(_currency.id)]
	meta_level = meta.upgrades[str(CORE)]
	meta_grid_level = meta.upgrades[str(GRID)]
	blueprints = meta.blueprints.duplicate(true)
	last_seq = int(save.get("last_seq", "0"))
	_clear_run()
	stats = meta.stats.duplicate()
	if not commands.is_empty():
		_legacy_commands = commands.size() if save.save_version == 2 else save.active_run.get("legacy_commands", 0)
		_instant_receipt = commands.back().type == "CMD_EXTRACT" and (
			save.data_version in [V2_DATA, M4_DATA] or save.active_run.get("instant_receipt", false))
		# Replay from the slots as they existed before any in-run overwrite.
		blueprints = save.active_run.get("initial_blueprints", meta.blueprints).duplicate(true)
		stats.runs_started -= 1
		last_seq = 0
		for cmd in commands:
			var events := dispatch(cmd)
			if not events.is_empty() and events[0].type == "EVT_COMMAND_REJECTED":
				return


func import_save_v1(save_dict: Dictionary) -> Dictionary:
	var save: Dictionary = _normalize_json(save_dict)
	var corrupt := {"ok": false, "code": "SAVE_CORRUPTED"}
	if not SaveValidation.valid_save(self, save):
		return corrupt
	if save.save_version == 1:
		save.meta.upgrades[str(GRID)] = 0
		save.meta.blueprints = _empty_blueprints()
		save.active_run = null
	var active = save.active_run
	var commands := []
	if active != null:
		if not active is Dictionary or not active.get("commands") is Array or active.commands.is_empty():
			return corrupt
		if not SaveValidation._valid_number(active.get("legacy_commands", 0), active.commands.size()):
			return corrupt
		if not active.get("state_hash") is String or save.meta.stats.runs_started < 1:
			return corrupt
		if not SaveValidation.valid_blueprints(self, active.get("initial_blueprints", save.meta.blueprints)):
			return corrupt
		for cmd in active.commands:
			if not cmd is Dictionary or not cmd.get("type") is String or not cmd.get("payload") is Dictionary:
				return corrupt
			if not SaveValidation._positive_decimal(cmd.get("seq")):
				return corrupt
			cmd.seq = int(cmd.seq)
			if commands.is_empty():
				if cmd.type != "CMD_START_RUN" or not SaveValidation._positive_decimal(cmd.payload.get("run_seed")):
					return corrupt
				cmd.payload.run_seed = int(cmd.payload.run_seed)
			elif not PHASES.has(cmd.type) or PHASES[cmd.type] == "HUB" or cmd.type in [PREVIEW, "CMD_CONFIRM_SUMMARY"]:
				return corrupt
			if cmd.type == OVERLOAD and save.data_version != VERSION:
				return corrupt
			commands.append(cmd)
		if not active.get("instant_receipt", false) is bool:
			return corrupt
		if active.get("instant_receipt", false) and commands.back().type != "CMD_EXTRACT":
			return corrupt
		# Reject even correctly checksummed journals that cannot reproduce their state.
		var trial := SimWorld.new()
		trial.init_from_data(_data)
		trial._restore(save, commands)
		if trial.blueprints != save.meta.blueprints:
			return corrupt
		if trial._journal.size() != commands.size() or trial.compute_state_hash(save.save_version == 2, save.data_version == M4_DATA) != active.state_hash:
			return corrupt
	_restore(save, commands)
	return {"ok": true}
