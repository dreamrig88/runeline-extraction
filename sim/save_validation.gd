extends RefCounted
## Validate the normalized copy before any live state is restored.

static func _valid_number(value: Variant, cap: int = 0x7fffffffffffffff) -> bool:
	return value is int and value >= 0 and value <= cap


static func valid_blueprints(world: RefCounted, slots: Variant) -> bool:
	if not slots is Array or slots.size() != world._rules.blueprint_slots:
		return false
	for layout in slots:
		if not layout is Array or layout.size() > GridDag.SIZE:
			return false
		var seen := {}
		for entry in layout:
			if not entry is Dictionary or not _valid_number(entry.get("cell"), GridDag.SIZE - 1):
				return false
			if seen.has(entry.cell) or not entry.get("template_id") is int or not world._modules.has(entry.template_id):
				return false
			seen[entry.cell] = true
	return true


static func valid_save(world: RefCounted, save: Dictionary) -> bool:
	if not save.get("checksum") is String or not save.get("save_version") is int or save.save_version not in [1, 2, 3]:
		return false
	if not save.get("data_version") is String or save.data_version.is_empty():
		return false
	if save.save_version == 2 and save.data_version != world.V2_DATA:
		return false
	if save.save_version == 3 and save.data_version not in [world.M4_DATA, world.M5_DATA, world.M6_DATA, world._rules.data_version]:
		return false
	if save.has("last_seq") and not _positive_decimal(save.last_seq):
		return false
	if not _valid_number(save.get("updated_unix")) or not save.has("active_run") or not save.get("meta") is Dictionary:
		return false
	var meta: Dictionary = save.meta
	for key in ["currencies", "upgrades", "stats"]:
		if not meta.get(key) is Dictionary:
			return false
	if not _valid_number(meta.currencies.get(str(world._currency.id)), world._currency.max_cap):
		return false
	if not _valid_number(meta.upgrades.get(str(world.CORE)), world._upgrades[world.CORE].max_level):
		return false
	for key in world.EMPTY_STATS:
		if not _valid_number(meta.stats.get(key)):
			return false
	if save.active_run != null and not save.active_run is Dictionary:
		return false
	if save.save_version >= 2:
		if not _valid_number(meta.upgrades.get(str(world.GRID)), world._upgrades[world.GRID].max_level):
			return false
		if not valid_blueprints(world, meta.get("blueprints")):
			return false
	var checksum: String = save.checksum
	save.erase("checksum")
	return checksum == world._fnv1a64(JSON.stringify(save, "", true))


static func parse_active_commands(world: RefCounted, save: Dictionary) -> Dictionary:
	var active = save.active_run
	if active == null:
		return {"ok": true, "commands": []}
	if not active is Dictionary or not active.get("commands") is Array or active.commands.is_empty():
		return {"ok": false}
	if not _valid_number(active.get("legacy_commands", 0), active.commands.size()):
		return {"ok": false}
	if not active.get("state_hash") is String or save.meta.stats.runs_started < 1:
		return {"ok": false}
	if not valid_blueprints(world, active.get("initial_blueprints", save.meta.blueprints)):
		return {"ok": false}
	var commands := []
	for cmd in active.commands:
		if not cmd is Dictionary or not cmd.get("type") is String or not cmd.get("payload") is Dictionary:
			return {"ok": false}
		if not _positive_decimal(cmd.get("seq")):
			return {"ok": false}
		cmd.seq = int(cmd.seq)
		if commands.is_empty():
			if cmd.type != "CMD_START_RUN" or not _positive_decimal(cmd.payload.get("run_seed")):
				return {"ok": false}
			cmd.payload.run_seed = int(cmd.payload.run_seed)
		elif not world.PHASES.has(cmd.type) or world.PHASES[cmd.type] == "HUB" or cmd.type in [world.PREVIEW, "CMD_CONFIRM_SUMMARY"]:
			return {"ok": false}
		if cmd.type == world.OVERLOAD and save.data_version not in [world.M5_DATA, world.M6_DATA, world.VERSION]:
			return {"ok": false}
		if cmd.type == world.PLAY_CARD and save.data_version not in [world.M6_DATA, world.VERSION]:
			return {"ok": false}
		if cmd.type in [world.DRAFT_OPEN, world.DRAFT_PICK, world.DRAFT_SKIP] and save.data_version != world.VERSION:
			return {"ok": false}
		commands.append(cmd)
	if not active.get("instant_receipt", false) is bool:
		return {"ok": false}
	if active.get("instant_receipt", false) and commands.back().type != "CMD_EXTRACT":
		return {"ok": false}
	return {"ok": true, "commands": commands}


static func _positive_decimal(value: Variant) -> bool:
	return value is String and value.is_valid_int() and int(value) > 0 and str(int(value)) == value
