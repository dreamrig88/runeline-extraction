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
	if save.save_version == 3 and save.data_version not in [world.M4_DATA, world._rules.data_version]:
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


static func _positive_decimal(value: Variant) -> bool:
	return value is String and value.is_valid_int() and int(value) > 0 and str(int(value)) == value
