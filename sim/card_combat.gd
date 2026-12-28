extends RefCounted
## Pure M7 combat resolution: shot_mod, turret volleys, ECHO_SPLIT, ON_KILL_PULSE, STASIS_SHATTER.
const BossPhases := preload("res://sim/boss_phases.gd")
const MAX_KILL_PULSE_SHAVE := 750


static func shot_mod(cards: RefCounted, cell: int, targets: Array) -> Dictionary:
	var mod := {
		"d2": 0, "apex_d2": 0, "apex_cap": false, "haste": 0, "pen": 0, "armor_ignore": false,
		"splash": 0, "crit_rate": 0, "crit_all": false, "forced_crit": false, "mark_uid": 0,
		"echo_list": [], "kill_pulse_mult": 0, "kill_pulse_shave": 0, "kill_pulse_radius": 0, "kill_pulse_card_id": 0}
	if cards.active_fx.is_empty():
		return mod
	var mark_idx := -1
	for fx in cards.active_fx:
		if cell not in fx.cells:
			continue
		mod.d2 += fx.d2_bonus_milli
		mod.apex_d2 += fx.apex_d2_bonus_milli
		mod.apex_cap = mod.apex_cap or fx.apex_cap
		mod.haste += fx.haste_milli
		mod.pen += fx.armor_pen_milli
		mod.armor_ignore = mod.armor_ignore or fx.armor_ignore
		mod.splash += fx.splash_add
		mod.crit_rate += fx.crit_rate_milli
		mod.crit_all = mod.crit_all or fx.crit_all
		if fx.echo_count > 0:
			mod.echo_list.append({"mult": fx.echo_mult_milli, "count": fx.echo_count})
		if fx.kill_pulse_mult > 0:
			mod.kill_pulse_mult += fx.kill_pulse_mult
			mod.kill_pulse_shave = mini(MAX_KILL_PULSE_SHAVE, mod.kill_pulse_shave + fx.kill_pulse_shave)
			mod.kill_pulse_radius = maxi(mod.kill_pulse_radius, fx.kill_pulse_radius)
			mod.kill_pulse_card_id = fx.card_id
		if fx.mark_enemy_uid > 0:
			mod.mark_uid = fx.mark_enemy_uid
			for i in targets.size():
				if targets[i].enemy_uid == fx.mark_enemy_uid:
					mark_idx = i
					break
		if not mod.crit_all and not mod.forced_crit and fx.crit_cells.get(cell, 0) > 0:
			mod.forced_crit = true
			var left: int = fx.crit_cells[cell] - 1
			if left <= 0:
				fx.crit_cells.erase(cell)
			else:
				fx.crit_cells[cell] = left
	mod.splash = mini(cards._rules.get("max_splash_bonus", 3), mod.splash)
	if mark_idx > 0:
		targets.push_front(targets.pop_at(mark_idx))
	return mod


static func _trigger_kill_pulse(world: RefCounted, gun: Dictionary, item: Dictionary, mod: Dictionary, shot_d2: int, killed: Dictionary, events: Array) -> void:
	item.cooldown_milli = item.cooldown_milli * (GridDag.SCALE - mod.kill_pulse_shave) / GridDag.SCALE
	item.cooldown = maxi(0, (item.cooldown_milli + GridDag.SCALE - 1) / GridDag.SCALE)
	var center: int = killed.lane_pos_milli
	var cands := []
	for enemy in world.enemies:
		if absi(enemy.lane_pos_milli - center) <= mod.kill_pulse_radius:
			cands.append(enemy)
	if cands.size() > 1:
		cands.sort_custom(func(a, b):
			var da := absi(a.lane_pos_milli - center)
			var db := absi(b.lane_pos_milli - center)
			return a.enemy_uid < b.enemy_uid if da == db else da < db)
	var count := mini(3, cands.size())
	var dmg := maxi(1, shot_d2 * mod.kill_pulse_mult / GridDag.SCALE)
	var ids := []
	var dmgs := []
	for i in count:
		var enemy: Dictionary = cands[i]
		var dealt := mini(enemy.hp, dmg)
		world._damage_by_module[gun.module_id] = world._damage_by_module.get(gun.module_id, 0) + dealt
		world.cards.record_stasis_damage(enemy, dealt)
		enemy.hp -= dmg
		ids.append(enemy.enemy_uid)
		dmgs.append(dmg)
	events.append(world._event("EVT_CARD_KILL_PULSE", {
		"cell": gun.cell, "card_id": mod.kill_pulse_card_id,
		"killed_enemy_uid": killed.enemy_uid, "target_uids": ids, "damages": dmgs}))
	for i in count:
		var enemy: Dictionary = cands[i]
		if enemy.hp <= 0:
			world.enemies.erase(enemy)
			item.wave_kill_stacks = mini(gun.stack_cap, item.wave_kill_stacks + 1)
			events.append(world._event("EVT_ENEMY_KILLED", {"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id}))
		else:
			BossPhases.check_enemy(world, enemy, events)


static func _apply_volley(world: RefCounted, gun: Dictionary, item: Dictionary, mod: Dictionary,
		targets: Array, count: int, d4: int, shot_d2: int, pen: int, crit: bool, overloaded: bool,
		is_echo: bool, events: Array) -> void:
	var ids := []
	var damages := []
	var k: int = world._rules.defense_k
	for i in count:
		var enemy: Dictionary = targets[i]
		var ratio: int = GridDag.SCALE * k / (enemy.defense * (GridDag.SCALE - pen) / GridDag.SCALE + k)
		var damage := maxi(1, d4 * ratio / GridDag.SCALE)
		enemy.slow_milli = maxi(enemy.slow_milli, gun.slow_milli)
		enemy.slow_ticks = maxi(enemy.slow_ticks, gun.slow_ticks)
		var dealt := mini(enemy.hp, damage)
		world._damage_by_module[gun.module_id] = world._damage_by_module.get(gun.module_id, 0) + dealt
		world.cards.record_stasis_damage(enemy, dealt)
		enemy.hp -= damage
		ids.append(enemy.enemy_uid)
		damages.append(damage)
	var payload := {"cell": gun.cell, "module_id": gun.module_id,
		"target_uids": ids, "damages": damages, "is_crit": crit, "overloaded": overloaded}
	if is_echo:
		payload.echo = true
	events.append(world._event("EVT_TURRET_FIRED", payload))
	var killed := []
	for i in count:
		var enemy: Dictionary = targets[i]
		if enemy.hp <= 0 and enemy in world.enemies:
			world.enemies.erase(enemy)
			item.wave_kill_stacks = mini(gun.stack_cap, item.wave_kill_stacks + 1)
			events.append(world._event("EVT_ENEMY_KILLED", {"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id}))
			killed.append(enemy)
		elif enemy.hp > 0 and enemy in world.enemies:
			BossPhases.check_enemy(world, enemy, events)
	if not is_echo and mod.get("kill_pulse_mult", 0) > 0:
		for enemy in killed:
			_trigger_kill_pulse(world, gun, item, mod, shot_d2, enemy, events)


static func fire_turret(world: RefCounted, gun: Dictionary, item: Dictionary, events: Array) -> void:
	var targets: Array = world.enemies.duplicate()
	if targets.size() > 1:
		targets.sort_custom(SimWorld._highest_hp if gun.target_mode == "HIGHEST_HP" else SimWorld._ahead)
	var mod: Dictionary = world.cards.shot_mod(gun.cell, targets)
	var roll: int = world.combat_rng.next_milli()
	var guaranteed: bool = mod.get("crit_all", false) or mod.forced_crit
	var crit_rate_add: int = mod.get("crit_rate", 0)
	var prd_c: int = gun.prd_c if crit_rate_add == 0 else world._dag.prd_coefficient(mini(GridDag.SCALE, gun.crit_rate + crit_rate_add))
	var crit := true if guaranteed else roll < mini(GridDag.SCALE, prd_c * (item.prd_miss_count + 1))
	if not guaranteed:
		item.prd_miss_count = 0 if crit else item.prd_miss_count + 1
	var shot_iv := maxi(world._rules.min_attack_interval_ticks * GridDag.SCALE,
		gun.interval_milli * GridDag.SCALE / (GridDag.SCALE + mod.haste))
	item.cooldown_milli += shot_iv
	item.cooldown = maxi(0, (item.cooldown_milli + GridDag.SCALE - 1) / GridDag.SCALE)
	var jitter: int = world.combat_rng.next_range_int(world._rules.damage_jitter_min_milli, world._rules.damage_jitter_max_milli)
	var d2: int = gun.d2
	if item.wave_kill_stacks > 0:
		d2 = gun.d1 * maxi(world._rules.min_dmg_mult_milli, gun.mult + gun.ramp * item.wave_kill_stacks) / GridDag.SCALE
	var overloaded: bool = world.overload.remaining > 0 and gun.cell in world.overload.cells
	var surge: int = (world._rules.overload_dmg_mult_milli - GridDag.SCALE if overloaded else 0) + mod.d2 + mod.get("apex_d2", 0)
	if surge != 0:
		var cap: int = world.cards.apex_surge_cap() if mod.get("apex_cap", false) else world.cards.surge_cap()
		d2 = d2 * clampi(GridDag.SCALE + surge, world._rules.min_dmg_mult_milli, cap) / GridDag.SCALE
	var d4: int = (d2 * (GridDag.SCALE + (gun.crit_damage if crit else 0)) / GridDag.SCALE) * jitter / GridDag.SCALE
	var count := mini(gun.splash + mod.splash, targets.size())
	var pen: int = GridDag.SCALE if mod.get("armor_ignore", false) else mini(world._rules.max_armor_pen_milli, gun.armor_pen_milli + mod.pen)
	_apply_volley(world, gun, item, mod, targets, count, d4, d2, pen, crit, overloaded, false, events)
	for echo in mod.get("echo_list", []):
		for _e in echo.count:
			if world.enemies.is_empty():
				return
			var echo_targets: Array = world.enemies.duplicate()
			if echo_targets.size() > 1:
				echo_targets.sort_custom(SimWorld._highest_hp if gun.target_mode == "HIGHEST_HP" else SimWorld._ahead)
			var mark_uid: int = mod.get("mark_uid", 0)
			if mark_uid > 0:
				for idx in echo_targets.size():
					if echo_targets[idx].enemy_uid == mark_uid:
						if idx > 0:
							echo_targets.push_front(echo_targets.pop_at(idx))
						break
			var echo_d4 := maxi(1, d4 * echo.mult / GridDag.SCALE)
			var echo_count := mini(gun.splash + mod.splash, echo_targets.size())
			_apply_volley(world, gun, item, mod, echo_targets, echo_count, echo_d4, d2, pen, crit, overloaded, true, events)


static func detonate_stasis(world: RefCounted, fx: Dictionary, events: Array) -> void:
	var ids := []
	var dmgs := []
	var hit := []
	for enemy in world.enemies:
		var rec: int = fx.stasis_recorded.get(enemy.enemy_uid, 0)
		if rec <= 0:
			continue
		var dmg := maxi(1, rec * fx.stasis_mult_milli / GridDag.SCALE)
		enemy.hp -= dmg
		ids.append(enemy.enemy_uid)
		dmgs.append(dmg)
		hit.append(enemy)
	events.append(world._event("EVT_CARD_SHATTER", {
		"fx_uid": fx.fx_uid, "card_id": fx.card_id,
		"lane_min_milli": fx.lane_min_milli, "lane_max_milli": fx.lane_max_milli,
		"target_uids": ids, "damages": dmgs}))
	for enemy in hit:
		if enemy.hp <= 0:
			world.enemies.erase(enemy)
			events.append(world._event("EVT_ENEMY_KILLED", {"enemy_uid": enemy.enemy_uid, "enemy_id": enemy.enemy_id}))
		else:
			BossPhases.check_enemy(world, enemy, events)
