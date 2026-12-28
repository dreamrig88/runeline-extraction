class_name BossPhases
extends RefCounted
## Pure fixed-point W5/W10 boss 66%/33% phase triggers (zero floats, deterministic).
const W5_BOSS_ID := 400008
const W10_BOSS_ID := 400010
const PHASE_THRESHOLDS_MILLI := [660, 330]


static func check_enemy(world: RefCounted, enemy: Dictionary, events: Array) -> void:
	if world.extraction_active or enemy.hp <= 0:
		return
	var is_w5: bool = world.wave == 5 and enemy.enemy_id == W5_BOSS_ID
	var is_w10: bool = world.wave == 10 and enemy.enemy_id == W10_BOSS_ID
	if not is_w5 and not is_w10:
		return
	var cur: int = enemy.get("boss_phase", 0)
	while cur < 2 and enemy.hp * GridDag.SCALE <= enemy.max_hp * PHASE_THRESHOLDS_MILLI[cur]:
		cur += 1
		enemy.boss_phase = cur
		var heat_delta := 0
		var def_add := 0
		var spd_add := 0
		var dur := 60
		if is_w5:
			def_add = 25 if cur == 1 else 30
			dur = 60
			if not world.cards.is_heat_locked():
				var before: int = world.overload.heat
				world.overload.heat = mini(GridDag.SCALE - 1, before + 150)
				heat_delta = world.overload.heat - before
		else:
			def_add = 35 if cur == 1 else 45
			spd_add = 8 if cur == 1 else 12
			dur = 80
		enemy.defense += def_add
		enemy.speed += spd_add
		enemy.surge_def_add = enemy.get("surge_def_add", 0) + def_add
		enemy.surge_spd_add = enemy.get("surge_spd_add", 0) + spd_add
		enemy.surge_ticks = maxi(enemy.get("surge_ticks", 0), dur)
		events.append(world._event("EVT_BOSS_PHASE", {
			"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id, "phase": cur,
			"heat_delta_milli": heat_delta, "defense_bonus": def_add,
			"speed_bonus": spd_add, "duration_ticks": dur}))


static func tick_enemies(world: RefCounted) -> void:
	for enemy in world.enemies:
		var left: int = enemy.get("surge_ticks", 0)
		if left <= 0:
			continue
		left -= 1
		enemy.surge_ticks = left
		if left == 0:
			enemy.defense -= enemy.get("surge_def_add", 0)
			enemy.speed -= enemy.get("surge_spd_add", 0)
			enemy.surge_def_add = 0
			enemy.surge_spd_add = 0


static func hash_tail_ext(world: RefCounted) -> String:
	var cm := PackedStringArray()
	for c in world.grid.size():
		var item = world.grid[c]
		if item != null and item.cooldown_milli != item.cooldown * GridDag.SCALE:
			cm.append("%d.%d" % [c, item.cooldown_milli])
	var bp := PackedStringArray()
	for e in world.enemies:
		if e.get("boss_phase", 0) > 0 or e.get("surge_ticks", 0) > 0:
			bp.append("%d.%d.%d.%d.%d" % [e.enemy_uid, e.get("boss_phase", 0), e.get("surge_ticks", 0), e.get("surge_def_add", 0), e.get("surge_spd_add", 0)])
	return ("" if cm.is_empty() else "|CM:" + ",".join(cm)) + ("" if bp.is_empty() else "|BP:" + ",".join(bp))
