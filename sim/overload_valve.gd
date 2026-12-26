extends RefCounted
## One shared reservoir. Branches follow directed, powered DAG edges only.
var heat := 0
var charges := 0
var cooldown := 0
var remaining := 0
var source := -1
var cells := []
var offline := -1


func reset(count := 0) -> void:
	heat = 0
	charges = count
	cooldown = 0
	remaining = 0
	source = -1
	cells = []
	offline = -1


func snapshot(rules: Dictionary, heat_locked := false) -> Dictionary:
	return {"overload_heat_milli": heat, "overload_charges": charges,
		"overload_cooldown_left": cooldown, "overload_ticks_left": remaining,
		"overload_source_cell": source, "overload_cells": cells.duplicate(),
		"overload_offline_cell": offline,
		"overload_risky": not heat_locked and charges > 0 and heat + rules.overload_heat_gain_milli >= GridDag.SCALE}


# Active cells are in board order. Pick the lowest source reaching both the
# touched cell and at least one gun. Do not backtrack through a shared sink.
func branch(world: RefCounted, cell: int) -> Dictionary:
	for root in world.metrics.active_cells:
		var item: Dictionary = world.grid[root]
		if item.kind != "MODULE" or world._modules[item.template_id].dag_tier != 0:
			continue
		var path := [root]
		var armed := false
		for link in world.metrics.links:
			if link.from_cell in path:
				if link.to_cell not in path:
					path.append(link.to_cell)
				if link.kind == "BUFF_TURRET":
					armed = true
		if armed and cell in path:
			path.sort()
			# Preview and actual burnout must choose the same intermediary.
			for candidate in path:
				var component: Dictionary = world.grid[candidate]
				if component.kind == "MODULE" and world._modules[component.template_id].dag_tier == 1:
					return {"root": root, "cells": path, "fuse": candidate}
	return {}


func validate(world: RefCounted, cell: int) -> String:
	if charges == 0:
		return "OVERLOAD_EMPTY"
	if cooldown > 0:
		return "OVERLOAD_COOLDOWN"
	if branch(world, cell).is_empty():
		return "OVERLOAD_UNPOWERED"
	return ""


func trigger(world: RefCounted, cell: int, events: Array) -> void:
	var route := branch(world, cell)
	charges -= 1
	cooldown = world._rules.overload_cooldown_ticks
	if world.cards.is_heat_locked():
		heat = world.cards.heat_lock_milli()
	else:
		heat = mini(GridDag.SCALE, heat + world._rules.overload_heat_gain_milli)
		if heat == GridDag.SCALE:
			offline = route.fuse
			events.append(world._event("EVT_OVERLOAD_BURNOUT", {"source_cell": route.root, "cell": offline}))
			world._recompute(events)
			return
	source = route.root
	cells = route.cells
	remaining = world._rules.overload_duration_ticks
	events.append(world._event("EVT_OVERLOAD_TRIGGERED", {"source_cell": source, "cells": cells.duplicate()}))


func tick(world: RefCounted, events: Array) -> void:
	if world.cards.is_heat_locked():
		heat = world.cards.heat_lock_milli()
	else:
		heat = maxi(0, heat - world._rules.overload_heat_decay_milli)
	cooldown = maxi(0, cooldown - 1)
	if remaining > 0:
		remaining -= 1
		if remaining == 0:
			end(world, events)


func end(world: RefCounted, events: Array) -> void:
	if source >= 0:
		events.append(world._event("EVT_OVERLOAD_ENDED", {"source_cell": source}))
		source = -1
		cells = []
		remaining = 0


func recover(world: RefCounted, events: Array) -> void:
	end(world, events)
	var reconnect := offline >= 0
	reset()
	if reconnect:
		world._recompute(events)
