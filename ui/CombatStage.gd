class_name CombatStage
extends Control
## Bluepoch Editorial × Risograph Klein-Blue Battlefield Stage.
## Decomposed in M1-5: delegates VFX to CombatVfxSystem and static stage/gate/turret drawing to CombatStageRenderer.

var _enemy_defs: Dictionary = {}
var _enemy_textures: Dictionary = {}
var _bg_textures: Dictionary = {}
var _current_bg_theme: String = "corridor"

var _enemies: Dictionary = {}
const Plates := preload("res://ui/CombatPlates.gd")
var _plates := Plates.new()
var _boosts := {}
var _boss_id := 400010
var _signal := 0.0
var _vfx := CombatVfxSystem.new()

var _muzzle_recoil: PackedFloat32Array = [0.0, 0.0, 0.0]
var _muzzle_angle: PackedFloat32Array = [0.0, 0.0, 0.0]
var _muzzle_charge: PackedFloat32Array = [0.85, 1.0, 0.85]
var _wall_hp: int = 100
var _wall_max_hp: int = 100
var _wall_trail := 1.0
var _wall_hold := 0.0
var _hud_gauge: Control
var _wall_flash: float = 0.0
var _wall_heal_flash: float = 0.0
var _hitstop_timer: float = 0.0
var _hitstop_cooldown: float = 0.0
var _hitstop_peak: float = 0.0
var _current_shake: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _wave_banner: String = ""
var _in_combat: bool = false
var _lane_length_milli: int = 10000

const SPAWN_X_RATIO := 0.91
const GATE_FACE_RATIO := 0.155
const MUZZLE_Y_RATIOS: PackedFloat32Array = [0.33, 0.56, 0.79]
const TURRET_LENGTHS: PackedFloat32Array = [86.0, 124.0, 86.0]
const SKY_FRACTIONS := {
	"corridor": 572.0 / 720.0,
	"furnace": 559.0 / 720.0,
	"vault": 559.0 / 720.0,
}

func _ready() -> void:
	clip_contents = true
	_vfx.init_ambient_motes()

func configure(waves_data: Dictionary, rules_data: Dictionary) -> void:
	_enemy_defs.clear()
	_enemy_textures.clear()
	for e in waves_data.get("enemies", []):
		var eid := int(e["id"])
		_enemy_defs[eid] = e
		var ep := "res://assets/art/combat/enemy_%d.png" % eid
		if not ResourceLoader.exists(ep):
			ep = "res://assets/enemies/enemy_%d.svg" % eid
		if ResourceLoader.exists(ep):
			_enemy_textures[eid] = load(ep)
	_lane_length_milli = int(rules_data.get("lane_length_milli", 10000))
	_wall_max_hp = int(rules_data.get("wall_max_hp", 100))
	_wall_hp = _wall_max_hp
	_load_backdrops()

func _load_backdrops() -> void:
	_bg_textures.clear()
	for key in ["corridor", "furnace", "vault"]:
		var p := "res://assets/art/bg_%s.png" % key
		if ResourceLoader.exists(p):
			_bg_textures[key] = load(p)

func sync_header(wave_index: int, wall_hp: int, wall_max_hp: int, in_combat: bool, wave_name: String, bg_theme: String = "corridor") -> void:
	_set_wall(wall_hp, wall_max_hp)
	_in_combat = in_combat
	_boss_id = 400008 if wave_index == 5 else 400010
	_wave_banner = wave_name
	_current_bg_theme = bg_theme if _bg_textures.has(bg_theme) else ("vault" if wave_index >= 8 else ("furnace" if wave_index >= 4 else "corridor"))
	if not in_combat:
		_enemies.clear()
	queue_redraw()

func reset_stage() -> void:
	_enemies.clear()
	_vfx.clear()
	_signal = 0.0
	_muzzle_recoil = PackedFloat32Array([0.0, 0.0, 0.0])
	_muzzle_angle = PackedFloat32Array([0.0, 0.0, 0.0])
	_muzzle_charge = PackedFloat32Array([0.85, 1.0, 0.85])
	_wall_trail = _wall_ratio()
	_wall_hold = 0.0
	_wall_flash = 0.0
	_wall_heal_flash = 0.0
	_hitstop_timer = 0.0
	_hitstop_cooldown = 0.0
	_hitstop_peak = 0.0
	_current_shake = Vector2.ZERO
	queue_redraw()

func _pick_lane_y(eid: int, uid: int, is_elite: bool) -> float:
	if eid == _boss_id:
		return 0.41
	if eid == 400008:
		return 0.655 + float(uid % 2) * 0.11
	if eid in [400003, 400004, 400006]:
		return 0.34 + float(uid % 3) * 0.12
	if is_elite:
		return 0.57
	return 0.70 + float(uid % 3) * 0.075

func sync_links(links: Array) -> void:
	_boosts.clear()
	for link in links:
		if link.kind == "BUFF_TURRET":
			_boosts[link.to_cell] = _boosts.get(link.to_cell, 0) + 1

func _track_enemy(state: Dictionary) -> void:
	var uid := int(state.enemy_uid)
	var eid := int(state.enemy_id)
	var spec: Dictionary = _enemy_defs.get(eid, {})
	var elite := bool(spec.get("is_elite", false))
	var hp := int(state.hp)
	if eid == _boss_id:
		_signal = 1.7
	_enemies[uid] = {
		"enemy_id": eid, "boss": eid == _boss_id, "hp": hp, "prev_hp_visual": float(hp), "trail_hold": 0.0,
		"max_hp": maxi(1, int(state.get("max_hp", spec.get("max_hp", 1)))),
		"lane_pos_milli": int(state.get("lane_pos_milli", 0)),
		"speed": int(spec.get("speed_milli_per_tick", 40)), "is_elite": elite,
		"defense": int(state.get("defense", spec.get("defense", 0))),
		"slow_milli": int(state.get("slow_milli", 0)), "hit_flash": 0.0, "hit_push": 0.0,
		"y_lane": _pick_lane_y(eid, uid, elite), "phase": randf_range(0.0, TAU),
	}

func _set_enemy_hp(enemy: Dictionary, hp: int) -> void:
	if hp < int(enemy.hp):
		if float(enemy.prev_hp_visual) <= float(enemy.hp):
			enemy.trail_hold = 0.13
	elif hp > int(enemy.hp):
		enemy.prev_hp_visual = float(hp)
	enemy.hp = hp

func sync_enemies_from_snapshot(snap_enemies: Array) -> void:
	var alive_uids := {}
	for se in snap_enemies:
		var uid := int(se.enemy_uid)
		alive_uids[uid] = true
		if not _enemies.has(uid):
			_track_enemy(se)
			continue
		var enemy: Dictionary = _enemies[uid]
		_set_enemy_hp(enemy, int(se.hp))
		enemy.lane_pos_milli = int(se.get("lane_pos_milli", enemy.lane_pos_milli))
		enemy.slow_milli = int(se.get("slow_milli", 0))
		enemy.defense = int(se.get("defense", enemy.defense))
	for uid in _enemies.keys():
		if not alive_uids.has(uid):
			_enemies.erase(uid)
	queue_redraw()

func _turret_pivot(slot: int) -> Vector2:
	return Vector2(ceilf(size.x * GATE_FACE_RATIO) + 8.0 * CombatStageRenderer.stage_scale(size), size.y * MUZZLE_Y_RATIOS[slot])

func _turret_tip(slot: int) -> Vector2:
	var sc := CombatStageRenderer.stage_scale(size)
	var piv := _turret_pivot(slot)
	var ang: float = _muzzle_angle[slot]
	var recoil: float = _muzzle_recoil[slot] * (16.0 if slot == 1 else 10.0) * sc
	var length: float = TURRET_LENGTHS[slot] * sc - recoil
	return piv + Vector2.from_angle(ang) * length

func _trigger_hitstop(dur: float, min_cd: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Strictly stronger impacts override the active cooldown window; equal/weaker impacts wait out cooldown.
	if _hitstop_cooldown <= 0.0 or dur > _hitstop_peak:
		_hitstop_timer = maxf(_hitstop_timer, dur)
		_hitstop_peak = maxf(_hitstop_peak, dur)
		_hitstop_cooldown = maxf(_hitstop_cooldown, min_cd)

func apply_events(events: Array) -> void:
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_ENEMY_SPAWNED":
				_track_enemy(p)
			"EVT_TURRET_FIRED":
				_handle_turret_fired(p)
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					var boss_kill := bool(_enemies[kuid].boss)
					_vfx.shatter(kpos, _enemy_textures[_enemies[kuid].enemy_id], Plates.extent(_enemies[kuid]))
					var elite_kill := bool(_enemies[kuid]["is_elite"]) or boss_kill
					var kcol := ThemeFactory.COL_CRIMSON if elite_kill else ThemeFactory.COL_KLEIN
					_vfx.add_slash(kpos, 128.0 if boss_kill else (106.0 if elite_kill else 62.0), kcol, 0.28)
					_vfx.spawn_flare(kpos, kcol, 62.0 if boss_kill else (50.0 if elite_kill else 30.0), 42.0 if elite_kill else 22.0, 0.32)
					_vfx.add_ring(kpos, kcol, 98.0 if boss_kill else (68.0 if elite_kill else 38.0), 0.34, 2.8 if elite_kill else 2.2, true)
					if boss_kill:
						_vfx.add_ring(kpos, ThemeFactory.COL_KLEIN, 146.0, 0.44, 2.2, true)
					_vfx.spawn_burst_dissipation(kpos, ThemeFactory.COL_INK, 24 if boss_kill else (18 if elite_kill else 10), 180.0 if elite_kill else 115.0, "shard")
					_vfx.spawn_burst_dissipation(kpos, kcol, 16 if boss_kill else (12 if elite_kill else 6), 155.0, "square")
					_vfx.add_kick(Vector2(65.0 if boss_kill else (38.0 if elite_kill else 16.0), -14.0), 8.2 if boss_kill else (4.2 if elite_kill else 1.8), 0.34 if boss_kill else (0.20 if elite_kill else 0.11))
					_trigger_hitstop(0.072 if boss_kill else (0.048 if elite_kill else 0.026), 0.12)
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), int(p.get("wall_max_hp", _wall_max_hp)))
				_enemies.erase(wuid)
				_wall_flash = 0.32
				_vfx.add_kick(Vector2(-82.0, 16.0), 6.5, 0.26)
				_trigger_hitstop(0.046, 0.15)
				var ghit := Vector2(size.x * GATE_FACE_RATIO + 16.0, size.y * randf_range(0.56, 0.80))
				_vfx.add_ring(ghit, ThemeFactory.COL_CRIMSON, 84.0, 0.34, 2.8, true)
				_vfx.spawn_flare(ghit, ThemeFactory.COL_CRIMSON, 46.0, 58.0, 0.26)
				_vfx.spawn_burst_dissipation(ghit, ThemeFactory.COL_CRIMSON, 18, 175.0, "shard")
				_vfx.add_popup(Vector2(size.x * GATE_FACE_RATIO + 16.0, size.y * 0.44), "-%d 城门受损" % wdmg, ThemeFactory.COL_CRIMSON, 0.92, 1.25, true)
			"EVT_WALL_HEALED":
				var amt: int = int(p.get("amount", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), _wall_max_hp)
				if amt <= 0:
					continue
				_wall_heal_flash = 0.55
				_vfx.spawn_burst_dissipation(Vector2(size.x * GATE_FACE_RATIO, size.y * 0.56), ThemeFactory.COL_TEAL, 14, 95.0, "diamond")
				_vfx.add_popup(Vector2(size.x * GATE_FACE_RATIO + 16.0, size.y * 0.36), "+%d 镇魂修复" % amt, ThemeFactory.COL_TEAL, 1.05, 1.2)
			"EVT_RELIC_CRACKED":
				_vfx.add_popup(Vector2(size.x * 0.36, size.y * 0.24), "⚠ 易碎琉璃盏碎裂 · 估值折半", ThemeFactory.COL_CRIMSON, 1.5, 1.3)
			"EVT_RELIC_REFINED":
				var new_val: int = int(p.get("new_base_value", 0))
				var new_st: int = int(p.get("new_stacks", 1))
				_vfx.add_popup(Vector2(size.x * 0.38, size.y * 0.32), "精炼完成 ★%d (估 %d)" % [new_st, new_val], ThemeFactory.COL_KLEIN, 1.3, 1.25)
	queue_redraw()

func _handle_turret_fired(p: Dictionary) -> void:
	var cell: int = int(p.get("cell", 19))
	var mid: int = int(p.get("module_id", 200201))
	var targets: Array = p.get("target_uids", [])
	var dmgs: Array = p.get("damages", [])
	var is_crit: bool = bool(p.get("is_crit", false))
	var row := int(cell / 8)
	var slot := 1 if (mid in [200205, 200206, 200202] or row in [2, 3]) else (0 if row <= 1 else 2)

	if targets.size() > 0 and _enemies.has(int(targets[0])):
		var first_pos := _enemy_screen_pos(_enemies[int(targets[0])])
		var dvec := first_pos - _turret_pivot(slot)
		_muzzle_angle[slot] = clampf(atan2(dvec.y, dvec.x), -0.46, 0.46)

	_muzzle_recoil[slot] = 1.0
	var src := _turret_tip(slot)
	_muzzle_charge[slot] = 0.15
	var chain_pts: Array[Vector2] = [src]

	var bcol := ThemeFactory.COL_KLEIN
	var width := 3.2
	var shape := "square"
	match mid:
		200202: bcol = ThemeFactory.COL_CRIMSON; width = 4.6; shape = "diamond"
		200203: bcol = ThemeFactory.COL_KLEIN; width = 3.2; shape = "spark"
		200204: bcol = Color("1f68ff"); width = 3.6; shape = "diamond"
		200205: bcol = ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_KLEIN; width = 5.4; shape = "shard"
		200206: bcol = ThemeFactory.COL_CRIMSON; width = 5.6; shape = "shard"
		_:
			bcol = ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_KLEIN
			width = 4.0 if is_crit else 3.0

	var boosted := int(_boosts.get(cell, 0))
	width += minf(boosted * 1.25, 3.5)
	if mid in [200201, 200205, 200206] and (is_crit or boosted >= 2):
		bcol = Color("ffa923")
	_plates.prepare_hit(self, _enemies.size() if not targets.is_empty() else 0)
	var aim_dir := Vector2.from_angle(_muzzle_angle[slot])
	_vfx.spawn_aperture_rings(src, aim_dir, bcol)
	_vfx.spawn_flare(src, bcol, 32.0 if slot == 1 else 22.0, 22.0, 0.20)
	_vfx.spawn_burst_dissipation(src - aim_dir * 26.0, bcol, 5, 65.0, "square")
	if slot == 1 or is_crit:
		_vfx.add_kick(Vector2(-28.0 if is_crit else -16.0, randf_range(-5.0, 5.0)), 2.8 if is_crit else 1.0, 0.14)
	if is_crit:
		_trigger_hitstop(0.022, 0.14)

	for i in range(targets.size()):
		var tuid: int = int(targets[i])
		var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
		if not _enemies.has(tuid):
			continue
		var e: Dictionary = _enemies[tuid]
		_set_enemy_hp(e, maxi(0, int(e["hp"]) - dmg))
		e["hit_flash"] = 0.16 if is_crit else 0.13
		e["hit_push"] = 8.5 if is_crit else 4.0
		var tpos := _enemy_screen_pos(e)
		chain_pts.append(tpos)
		if mid != 200203:
			_vfx.add_beam(src, tpos, bcol, width, shape, mid)
		else:
			_vfx.add_ring(tpos, bcol, 24.0 + boosted * 6.0, 0.16)
		_vfx.spawn_flare(tpos, ThemeFactory.COL_CRIMSON if is_crit else bcol, 36.0 if is_crit else 24.0, 28.0 if is_crit else 18.0, 0.26 if is_crit else 0.19)
		if is_crit or mid in [200202, 200204, 200205, 200206]:
			_vfx.add_ring(tpos, ThemeFactory.COL_CRIMSON if is_crit else bcol, 58.0 if is_crit else 48.0, 0.30, 2.5 if is_crit else 2.0, is_crit)
		_vfx.spawn_burst_dissipation(tpos, ThemeFactory.COL_CRIMSON if is_crit else bcol, 11 if is_crit else 6, 125.0 if is_crit else 80.0, shape)
		var stamp_pos := tpos + Vector2(-44, -Plates.extent(e) * 0.54 - 14)
		_vfx.add_damage(tuid, stamp_pos, dmg, is_crit)
	if mid == 200203 and chain_pts.size() >= 2:
		_vfx.add_chain(chain_pts, bcol, 0.20)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _hitstop_cooldown > 0.0:
		_hitstop_cooldown = maxf(0.0, _hitstop_cooldown - delta)
		if _hitstop_cooldown <= 0.0:
			_hitstop_peak = 0.0
	var eff_delta := delta
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		eff_delta = delta * 0.08
	_current_shake = _vfx.step_shake(delta)
	_anim_time += eff_delta
	_signal = maxf(0.0, _signal - eff_delta)
	if _wall_hold > 0:
		_wall_hold -= eff_delta
	else:
		_wall_trail = _drain(_wall_trail, _wall_ratio(), 1.0, eff_delta)
	if _hud_gauge:
		_hud_gauge.queue_redraw()

	for s in range(3):
		if _muzzle_recoil[s] > 0.0:
			_muzzle_recoil[s] = maxf(0.0, _muzzle_recoil[s] - eff_delta * 4.8)
		_muzzle_charge[s] = minf(1.0, _muzzle_charge[s] + eff_delta * 1.45)

	if _wall_flash > 0.0: _wall_flash = maxf(0.0, _wall_flash - delta)
	if _wall_heal_flash > 0.0: _wall_heal_flash = maxf(0.0, _wall_heal_flash - eff_delta)

	for uid in _enemies:
		var e: Dictionary = _enemies[uid]
		if float(e.trail_hold) > 0.0:
			e.trail_hold -= eff_delta
		else:
			e.prev_hp_visual = _drain(float(e.prev_hp_visual), float(e.hp), float(e.max_hp), eff_delta)
		if float(e["hit_flash"]) > 0.0:
			e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - delta)
		if absf(float(e.get("hit_push", 0.0))) > 0.05:
			e["hit_push"] = lerpf(float(e["hit_push"]), 0.0, 1.0 - exp(-eff_delta * 18.0))

	_vfx.step(eff_delta, _anim_time, size, GATE_FACE_RATIO, _wall_ratio())
	queue_redraw()

func _drain(previous: float, current: float, capacity: float, delta: float) -> float:
	return maxf(current, current + (previous - current) * exp(-6.0 * delta) - capacity * delta * 0.045)

func _wall_ratio() -> float:
	return float(_wall_hp) / float(maxi(1, _wall_max_hp))

func _set_wall(hp: int, capacity: int) -> void:
	if hp < _wall_hp and _wall_hold <= 0.0 and _wall_trail <= _wall_ratio():
		_wall_hold = 0.19
	var healing := hp > _wall_hp or capacity != _wall_max_hp
	_wall_max_hp = maxi(1, capacity)
	_wall_hp = clampi(hp, 0, _wall_max_hp)
	if healing:
		_wall_trail = _wall_ratio()
		_wall_hold = 0.0

func _gate_color() -> Color:
	if _wall_ratio() < 0.35:
		return ThemeFactory.COL_CRIMSON.lerp(Color("ff6351"), 0.32 + 0.32 * sin(_anim_time * 7.0))
	return ThemeFactory.COL_OCHRE if _wall_ratio() < 0.70 else ThemeFactory.COL_KLEIN

func bind_hud_gauge(gauge: Control) -> void:
	_hud_gauge = gauge
	gauge.draw.connect(func() -> void:
		CombatStageRenderer.draw_meter(gauge, Rect2(Vector2.ZERO, gauge.size), _wall_ratio(), _wall_trail, _gate_color())
	)

func _enemy_screen_pos(e: Dictionary) -> Vector2:
	var progress := clampf(float(int(e["lane_pos_milli"])) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	var start := minf(size.x * SPAWN_X_RATIO, size.x - Plates.extent(e) * CombatStageRenderer.stage_scale(size) * 0.48)
	return Vector2(lerpf(start, size.x * (GATE_FACE_RATIO + 0.15), progress), size.y * float(e.y_lane))

func _draw() -> void:
	draw_set_transform(_current_shake + Vector2(size.x, 0), 0.0, Vector2(-1, 1))

	var plate: Texture2D = _bg_textures.get(_current_bg_theme)
	var sky_frac: float = float(SKY_FRACTIONS.get(_current_bg_theme, 0.785))
	var horizon := roundf(size.y * sky_frac)
	CombatStageRenderer.draw_sky(self, plate, horizon, sky_frac, _anim_time)
	CombatStageRenderer.draw_engraving(self, horizon, _anim_time)
	CombatStageRenderer.draw_causeway(self, plate, horizon, sky_frac, 1.0 - GATE_FACE_RATIO)
	draw_set_transform(_current_shake, 0, Vector2.ONE)
	_draw_ground_shadows()
	CombatStageRenderer.draw_rift_portal(self, SPAWN_X_RATIO, _anim_time)
	CombatStageRenderer.draw_fortress_gate(self, {
		"gate_face_ratio": 1.0 - GATE_FACE_RATIO, "muzzle_y_ratios": MUZZLE_Y_RATIOS, "turret_lengths": TURRET_LENGTHS,
		"muzzle_angle": _muzzle_angle, "muzzle_recoil": _muzzle_recoil, "muzzle_charge": _muzzle_charge,
		"wall_hp": _wall_hp, "wall_max_hp": _wall_max_hp, "wall_trail": _wall_trail,
		"wall_flash": _wall_flash, "wall_heal_flash": _wall_heal_flash, "gate_color": _gate_color(),
		"current_shake": _current_shake, "anim_time": _anim_time,
	})
	_draw_enemies()
	_vfx.draw_fx(self)
	_vfx.draw_dust(self, size, GATE_FACE_RATIO)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay_hud()

func _draw_ground_shadows() -> void:
	for uid in _enemies:
		var enemy: Dictionary = _enemies[uid]
		var airborne := int(enemy.enemy_id) in [400003, 400004, 400006, 400008, 400010]
		var ground := _enemy_screen_pos(enemy)
		var extent := Plates.extent(enemy) * CombatStageRenderer.stage_scale(size)
		ground.y = size.y * 0.72 if airborne else ground.y + extent * 0.40
		draw_set_transform(_current_shake + ground, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, extent * (0.36 if airborne else 0.42), Color(ThemeFactory.COL_INK, 0.21))
		if not airborne:
			draw_circle(Vector2.ZERO, extent * 0.28, Color(ThemeFactory.COL_INK, 0.30))
	draw_set_transform(_current_shake, 0.0, Vector2.ONE)

func _draw_enemies() -> void:
	var font := get_theme_default_font()
	_plates.begin_frame()
	var sorted_uids := _enemies.keys()
	sorted_uids.sort_custom(func(a, b) -> bool:
		return float(_enemies[a]["y_lane"]) < float(_enemies[b]["y_lane"])
	)
	for uid in sorted_uids:
		var e: Dictionary = _enemies[uid]
		var eid := int(e["enemy_id"])
		var dst := _plates.draw(self, _enemy_textures[eid], e, _enemy_screen_pos(e), _current_shake, _anim_time, CombatStageRenderer.stage_scale(size))
		if eid != _boss_id:
			_draw_enemy_meter(e, dst, bool(e.is_elite), font)

func _draw_enemy_meter(e: Dictionary, model: Rect2, elite: bool, font: Font) -> void:
	var width := 58.0 if elite else 40.0
	var height := 6.0 if elite else 4.0
	var x := clampf(roundf(model.get_center().x - width * 0.5), 17, size.x - width - 20)
	var y := roundf(model.position.y) - 11.0
	var ratio := float(e.hp) / float(e.max_hp)
	var trail := float(e.prev_hp_visual) / float(e.max_hp)
	var origin := Vector2(x, y)
	var ink := ThemeFactory.COL_INK
	var paper := ThemeFactory.COL_PAPER_CARD
	var fill := ThemeFactory.COL_CRIMSON if elite else ThemeFactory.COL_KLEIN
	var frame := PackedVector2Array([
		origin + Vector2(-1, -2), origin + Vector2(width + 5, -2),
		origin + Vector2(width + 1, height + 2), origin + Vector2(-5, height + 2),
		origin + Vector2(-1, -2)])
	draw_colored_polygon(frame, ink)
	draw_polyline(frame, paper, 1)
	draw_rect(Rect2(x, y, width, height), Color("555967"))
	if trail > ratio:
		draw_rect(Rect2(x, y, width * trail, height), Color.WHITE)
	draw_rect(Rect2(x, y, width * ratio, height), fill)
	if int(e.defense) >= 15:
		var shield := origin + Vector2(-10, height * 0.5)
		var pip := PackedVector2Array()
		for p in [Vector2(-5, -6), Vector2(5, -6), Vector2(4, 2), Vector2(0, 6), Vector2(-4, 2), Vector2(-5, -6)]:
			pip.append(shield + p)
		draw_colored_polygon(pip, Color("e7c766"))
		draw_polyline(pip, ink, 1.5)
		draw_line(shield + Vector2(0, -4), shield + Vector2(0, 2), ink, 1.5)
	if int(e.slow_milli) > 0:
		var frost := origin + Vector2(width + 11, height * 0.5)
		draw_circle(frost, 7, ThemeFactory.COL_KLEIN)
		for i in 3:
			var ray := Vector2.from_angle(i * PI / 3) * 5.0
			draw_line(frost - ray, frost + ray, Color.WHITE, 1.5)
	if elite and int(e.enemy_id) != 400008:
		var tag := Rect2(x - 9, y - 20, width + 18, 16)
		draw_rect(tag, ink)
		draw_string(font, tag.position + Vector2(0, 12), _enemy_defs[int(e.enemy_id)].name, HORIZONTAL_ALIGNMENT_CENTER, int(tag.size.x), 11, paper)

func _draw_boss_banner(boss: Dictionary, font: Font) -> void:
	var w := minf(448.0, size.x * (0.70 if CombatStageRenderer.stage_scale(size) < 0.85 else 0.72))
	var origin := Vector2(roundf(maxf(size.x * GATE_FACE_RATIO + 14.0, (size.x * (1.0 + GATE_FACE_RATIO) - w) * 0.5)), 8 if CombatStageRenderer.stage_scale(size) < 0.85 else 12)
	var box := Rect2(origin, Vector2(w, 60))
	draw_rect(Rect2(origin + Vector2(3, 3), box.size), ThemeFactory.COL_KLEIN)
	draw_rect(box, ThemeFactory.COL_INK)
	var accent := Color("ffcd78")
	var title := _enemy_defs[int(boss.enemy_id)].name as String
	draw_string(font, origin + Vector2(12, 22), title, HORIZONTAL_ALIGNMENT_LEFT, 155, 17, Color.WHITE)
	draw_string(font, origin + Vector2(10, 22), "%d / %d" % [boss.hp, boss.max_hp], HORIZONTAL_ALIGNMENT_RIGHT, int(w - 22), 14, accent)
	var track := Rect2(origin + Vector2(12, 30), Vector2(w - 24, 8))
	CombatStageRenderer.draw_meter(self, track, float(boss.hp) / boss.max_hp, float(boss.prev_hp_visual) / boss.max_hp, accent)
	for n in range(1, 12):
		draw_rect(Rect2(track.position + Vector2(n * track.size.x / 12, 0), Vector2(2, 8)), ThemeFactory.COL_INK)
	var warning_text := "DEEP SIGNAL // ABYSSAL BOSS"
	if _signal > 0:
		draw_rect(Rect2(origin.x, origin.y + 41, w, 19), ThemeFactory.COL_KLEIN)
		var sweep := (1.0 - _signal / 1.7) * w
		draw_rect(Rect2(origin.x + sweep, origin.y + 41, 3, 19), Color.WHITE)
	draw_string(font, origin + Vector2(12, 55), warning_text, HORIZONTAL_ALIGNMENT_LEFT, int(w - 24), 12, Color.WHITE)

func _draw_overlay_hud() -> void:
	var font := get_theme_default_font()
	if not font:
		return
	_vfx.draw_popups(self, font)
	for uid in _enemies:
		var enemy: Dictionary = _enemies[uid]
		if int(enemy.enemy_id) == _boss_id and int(enemy.hp) > 0:
			_draw_boss_banner(enemy, font)
			return
	draw_set_transform(Vector2(ceilf(size.x * GATE_FACE_RATIO), 0), 0, Vector2.ONE)
	var state_tag := "L I V E    /    轨道激光阵列交火中" if _in_combat else "S T A N D B Y    /    城门整备中"
	var tag_bg := ThemeFactory.COL_CRIMSON if _in_combat else ThemeFactory.COL_PAPER_CARD
	var tag_fg := ThemeFactory.COL_WHITE if _in_combat else ThemeFactory.COL_INK
	var bw := minf(244.0, maxf(188.0, size.x * (1.0 - GATE_FACE_RATIO) - 24.0))
	draw_rect(Rect2(14, 14, bw, 24), ThemeFactory.COL_INK, true)
	draw_rect(Rect2(11, 11, bw, 24), tag_bg, true)
	draw_rect(Rect2(11, 11, bw, 24), ThemeFactory.COL_INK, false, 1.5)
	draw_rect(Rect2(11, 11, 5, 24), ThemeFactory.COL_INK if _in_combat else ThemeFactory.COL_KLEIN, true)
	draw_string(font, Vector2(22, 27), state_tag, HORIZONTAL_ALIGNMENT_LEFT, int(bw - 28.0), 11 if bw < 220.0 else 12, tag_fg)
	ThemeFactory.registration(self, Vector2(bw - 3.0, 23), tag_fg)
