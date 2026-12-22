class_name FortressTurretMapper
extends RefCounted
## Pure presentation helper mapping the 8x6 grid (6 rows) onto the 3 physical left-wall turret mounts.
## Reuses CombatStageRenderer.turret_slot() so conduits, barrels and projectile origins stay synchronized.
## Reads only snapshot/links dictionaries — zero coupling to sim/ internals.

const TURRET_IDS: Array[int] = [200201, 200202, 200203, 200204, 200205, 200206]

const ARCHETYPES := {
	200201: "ballista_bolt",
	200202: "blight_pulse",
	200203: "arc_chain",
	200204: "glacial_shard",
	200205: "siege_rail",
	200206: "soul_cannon",
}

const WEIGHT_PRIORITY := {
	200205: 6,
	200206: 5,
	200202: 4,
	200203: 3,
	200204: 2,
	200201: 1,
}

static func archetype_for(module_id: int) -> String:
	return str(ARCHETYPES.get(module_id, "ballista_bolt"))

static func derive_slots(snapshot: Dictionary, links: Array) -> Array[Dictionary]:
	var link_counts: Dictionary = {}
	for link in links:
		if str(link.get("kind", "")) == "BUFF_TURRET":
			var to_c := int(link.get("to_cell", -1))
			link_counts[to_c] = int(link_counts.get(to_c, 0)) + 1

	var best_per_slot: Array[Dictionary] = [
		{"slot": 0, "module_id": 0, "archetype": "none", "active": false, "powered_count": 0, "cell": -1, "score": -1},
		{"slot": 1, "module_id": 0, "archetype": "none", "active": false, "powered_count": 0, "cell": -1, "score": -1},
		{"slot": 2, "module_id": 0, "archetype": "none", "active": false, "powered_count": 0, "cell": -1, "score": -1},
	]

	for item in snapshot.get("grid", []):
		if str(item.get("kind", "")) != "MODULE":
			continue
		var mid := int(item.get("template_id", 0))
		if mid not in TURRET_IDS:
			continue
		var cell := int(item.get("cell", -1))
		var active := bool(item.get("active", false))
		var slot := CombatStageRenderer.turret_slot(cell, mid)
		var boosts := int(link_counts.get(cell, 0))
		var score := (1000 if active else 0) + boosts * 10 + int(WEIGHT_PRIORITY.get(mid, 0))
		var cur: Dictionary = best_per_slot[slot]
		if score > int(cur["score"]):
			best_per_slot[slot] = {
				"slot": slot,
				"module_id": mid,
				"archetype": archetype_for(mid),
				"active": active,
				"powered_count": boosts,
				"cell": cell,
				"score": score,
			}

	for entry in best_per_slot:
		entry.erase("score")
	return best_per_slot
