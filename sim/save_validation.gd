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


static func valid_armory(world: RefCounted, save: Dictionary) -> bool:
	var rules: Dictionary = world.armory._rules
	if rules.is_empty():
		return true
	var armory = save.get("armory")
	if not armory is Dictionary or not _signed_decimal(armory.get("armory_rng_state")):
		return false
	if not _valid_number(armory.get("next_stash_uid")) or armory.next_stash_uid < 1:
		return false
	if not _valid_number(armory.get("shelf_cycle")) or armory.shelf_cycle < 1:
		return false
	if not _valid_number(armory.get("rerolls_this_cycle"), rules.max_rerolls_per_cycle):
		return false
	var shelf = armory.get("shelf")
	var slots_cfg: Array = rules.shelf_slots
	if not shelf is Array or shelf.size() != slots_cfg.size():
		return false
	var catalog: Dictionary = world.armory._catalog
	var seen_cids := {}
	for idx in shelf.size():
		var slot = shelf[idx]
		var cfg: Dictionary = slots_cfg[idx]
		if not slot is Dictionary or not slot.get("slot_index") is int or slot.slot_index != idx:
			return false
		if not slot.get("sold") is bool or not slot.get("catalog_id") is int or not catalog.has(slot.catalog_id):
			return false
		var spec: Dictionary = catalog[slot.catalog_id]
		if spec.get("deprecated", false) or seen_cids.has(spec.id):
			return false
		if spec.rarity != cfg.rarity or (cfg.kind_filter != "ANY" and spec.item_kind != cfg.kind_filter):
			return false
		seen_cids[spec.id] = true
	var stash = armory.get("stash")
	if not stash is Array or stash.size() > rules.stash_max:
		return false
	var grid_lv: int = save.meta.upgrades[str(world.GRID)]
	var budget_cap: int = rules.budget_by_grid_level.get(str(grid_lv), 3)
	var seen_uids := {}
	var budget_used := 0
	var insured_cnt := 0
	var card_cnt := 0
	for item in stash:
		if not item is Dictionary or not item.get("stash_uid") is int:
			return false
		var uid: int = item.stash_uid
		if uid < 1 or uid >= armory.next_stash_uid or seen_uids.has(uid):
			return false
		if not item.get("catalog_id") is int or not catalog.has(item.catalog_id):
			return false
		if not item.get("equipped") is bool or not item.get("insured") is bool:
			return false
		if item.insured and not item.equipped:
			return false
		seen_uids[uid] = true
		var spec: Dictionary = catalog[item.catalog_id]
		if item.insured:
			insured_cnt += 1
		if item.equipped:
			budget_used += spec.budget_cost
			if spec.item_kind == "CARD":
				card_cnt += 1
	return insured_cnt <= rules.max_insured and budget_used <= budget_cap and card_cnt <= rules.max_equipped_cards


static func valid_initial_loadout(world: RefCounted, save: Dictionary, active: Dictionary) -> bool:
	if active.has("initial_loadout") and save.data_version != world.VERSION:
		return false
	if save.data_version != world.VERSION or world.armory._rules.is_empty():
		return true
	var equipped_map := {}
	for item in save.armory.stash:
		if item.equipped:
			equipped_map[item.stash_uid] = item
	var loadout = active.get("initial_loadout", [])
	if not loadout is Array or loadout.size() != equipped_map.size():
		return false
	var seen := {}
	for entry in loadout:
		if not entry is Dictionary or not entry.get("stash_uid") is int or not entry.get("catalog_id") is int or not entry.get("insured") is bool:
			return false
		var uid: int = entry.stash_uid
		if seen.has(uid) or not equipped_map.has(uid):
			return false
		var st: Dictionary = equipped_map[uid]
		if st.catalog_id != entry.catalog_id or st.insured != entry.insured:
			return false
		seen[uid] = true
	return true


static func valid_campaign_dict(world: RefCounted, camp: Variant) -> bool:
	if not camp is Dictionary:
		return false
	var endless = camp.get("endless_unlocked")
	var sel = camp.get("selected_stage")
	var best_w = camp.get("endless_best_wave")
	var cleared = camp.get("cleared_stages")
	var stars = camp.get("stage_stars")
	var unlocked = camp.get("unlocked_modules")
	if not endless is bool or not _valid_number(best_w) or not sel is int:
		return false
	if not ((sel >= 1 and sel <= 10) or (sel == 99 and endless)):
		return false
	if not cleared is Array or not stars is Dictionary or not unlocked is Array:
		return false
	var prev_sid := 0
	var cleared_set := {}
	for sid in cleared:
		if not sid is int or sid < 1 or sid > 10 or sid <= prev_sid:
			return false
		prev_sid = sid
		cleared_set[sid] = true
	if stars.size() != cleared_set.size():
		return false
	for k in stars:
		if not k is String or not k.is_valid_int() or str(int(k)) != k:
			return false
		if not cleared_set.has(int(k)) or not stars[k] is int or stars[k] < 1 or stars[k] > 3:
			return false
	var u_set := {}
	for mid in unlocked:
		if not mid is int or not world.campaign._valid_modules.has(mid) or u_set.has(mid):
			return false
		u_set[mid] = true
	for starter in world.campaign._starter_modules:
		if not u_set.has(starter):
			return false
	if endless and u_set.size() < world.campaign.total_module_count:
		return false
	return true


static func valid_save(world: RefCounted, save: Dictionary) -> bool:
	if not save.get("checksum") is String or not save.get("save_version") is int or save.save_version not in [1, 2, 3]:
		return false
	if not save.get("data_version") is String or save.data_version.is_empty():
		return false
	if save.save_version == 2 and save.data_version != world.V2_DATA:
		return false
	if save.save_version == 3 and save.data_version not in [world.M4_DATA, world.M5_DATA, world.M6_DATA, world.M7_DATA, world._rules.data_version]:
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
	if save.save_version == 3 and save.data_version == world.VERSION and not valid_armory(world, save):
		return false
	if save.has("campaign") and not valid_campaign_dict(world, save.campaign):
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
	if not valid_initial_loadout(world, save, active):
		return {"ok": false}
	if active.has("initial_campaign") and not valid_campaign_dict(world, active.initial_campaign):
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
			if cmd.payload.has("stage_id"):
				var st_id = cmd.payload.stage_id
				if not st_id is int or not (st_id in [0, 99] or (st_id >= 1 and st_id <= 10)):
					return {"ok": false}
		elif not world.PHASES.has(cmd.type) or world.PHASES[cmd.type] == "HUB" or cmd.type in [world.PREVIEW, "CMD_CONFIRM_SUMMARY"]:
			return {"ok": false}
		if cmd.type == world.OVERLOAD and save.data_version not in [world.M5_DATA, world.M6_DATA, world.M7_DATA, world.VERSION]:
			return {"ok": false}
		if cmd.type == world.PLAY_CARD and save.data_version not in [world.M6_DATA, world.M7_DATA, world.VERSION]:
			return {"ok": false}
		if cmd.type in [world.DRAFT_OPEN, world.DRAFT_PICK, world.DRAFT_SKIP] and save.data_version not in [world.M7_DATA, world.VERSION]:
			return {"ok": false}
		commands.append(cmd)
	if not active.get("instant_receipt", false) is bool:
		return {"ok": false}
	if active.get("instant_receipt", false) and commands.back().type != "CMD_EXTRACT":
		return {"ok": false}
	return {"ok": true, "commands": commands}


static func export_save_v3(world: RefCounted, updated_unix: int) -> Dictionary:
	var use_m6: bool = world._m6_compat and world.phase != "HUB"
	var ver: String = world.M6_DATA if use_m6 else world._rules.data_version
	var save := {"save_version": 3, "data_version": ver, "updated_unix": updated_unix,
		"meta": {"currencies": {str(world._currency.id): world.currency_essence},
			"upgrades": {str(world.CORE): world.meta_level, str(world.GRID): world.meta_grid_level},
			"blueprints": world.blueprints.duplicate(true), "stats": world.stats.duplicate()}, "active_run": null}
	if not use_m6 and ver == world.VERSION and not world.armory._rules.is_empty():
		save.armory = world.armory.serialize()
	if not world.campaign.is_pristine():
		save.campaign = world.campaign.serialize()
	if world.phase == "HUB" and world.last_seq > 0:
		save.last_seq = str(world.last_seq)
	if world.phase != "HUB":
		save.active_run = {"legacy_commands": world._legacy_commands, "commands": world._journal.duplicate(true),
			"state_hash": world.compute_state_hash(false, false, false, use_m6),
			"initial_blueprints": world._initial_blueprints.duplicate(true)}
		if not world.armory.initial_loadout.is_empty():
			save.active_run.initial_loadout = world.armory.initial_loadout.duplicate(true)
		if world.campaign.active_stage_id > 0 and world.campaign.has_initial_snapshot():
			save.active_run.initial_campaign = world.campaign.initial_snapshot()
		if world._instant_receipt:
			save.active_run.instant_receipt = true
	save.checksum = world._fnv1a64(JSON.stringify(save, "", true))
	return save


static func _positive_decimal(value: Variant) -> bool:
	return value is String and value.is_valid_int() and int(value) > 0 and str(int(value)) == value


static func _signed_decimal(value: Variant) -> bool:
	return value is String and value.is_valid_int() and str(int(value)) == value
