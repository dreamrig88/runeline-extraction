class_name CombatStage
extends Control
## Four-colour Risograph battlefield. CombatPlates owns the enemy ink and foreground HUD.
## Decomposed in M1-5: delegates VFX to CombatVfxSystem and static stage/gate/turret drawing to CombatStageRenderer.

var _enemy_defs: Dictionary = {}
var _enemy_textures: Dictionary = {}
var _bg_textures: Dictionary = {}
var _current_bg_theme: String = "corridor"

var _enemies: Dictionary = {}
const Plates := preload("res://ui/CombatPlates.gd")
var _plates := Plates.new()
var _shot_layer := Control.new()
var ascent := preload("res://ui/Ascent.gd").new()
var _boosts := {}
var _boss_id := 400010
var _signal := 0.0
var _vfx := CombatVfxSystem.new()
var _card_vfx := CardVfxLayer.new()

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
var _active_card_fx: Array = []
var _aim_enemy_uid: int = 0; var _aim_lane_milli: int = -1; var _aim_band_milli: int = 0
var _aim_gate_band: bool = false; var _aim_redline: bool = false; var _aim_stasis: bool = false

const SPAWN_X_RATIO := 0.91
const GATE_FACE_RATIO := 0.155
var _twin_bore := 1
const SKY_FRACTIONS := {
	"corridor": 572.0 / 720.0,
	"furnace": 559.0 / 720.0,
	"vault": 559.0 / 720.0,
}

func _ready() -> void:
	clip_contents = true
	add_child(_plates)
	_plates.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plates.draw.connect(_draw_foreground)
	# Beam textures reset their local draw transform. Apply shake to the whole
	# effects canvas instead, between the pooled actors and the foreground HUD.
	_shot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shot_layer.show_behind_parent = true
	_plates.add_child(_shot_layer)
	_shot_layer.draw.connect(_draw_shots)
	_vfx.init_ambient_motes()

func configure(waves_data: Dictionary, rules_data: Dictionary) -> void:
	ascent.configure(rules_data)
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
	_enemies.clear(); _vfx.clear(); _card_vfx.clear(); _plates.clear_alerts()
	_twin_bore = 1
	ascent.preview_branch([]); _signal = 0.0
	_muzzle_recoil = PackedFloat32Array([0.0, 0.0, 0.0]); _muzzle_angle = PackedFloat32Array([0.0, 0.0, 0.0])
	_muzzle_charge = PackedFloat32Array([0.85, 1.0, 0.85]); _wall_trail = _wall_ratio(); _wall_hold = 0.0
	_wall_flash = 0.0; _wall_heal_flash = 0.0; _hitstop_timer = 0.0; _hitstop_cooldown = 0.0
	_hitstop_peak = 0.0; _current_shake = Vector2.ZERO; _active_card_fx.clear()
	_aim_enemy_uid = 0; _aim_lane_milli = -1; _aim_band_milli = 0; _aim_stasis = false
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

func sync_links(links: Array, snapshot: Dictionary) -> void:
	ascent.sync(snapshot)
	_active_card_fx = snapshot.get("cards_active_fx", []) as Array
	_card_vfx.sync_snapshot(snapshot)
	_boosts.clear()
	for link in links:
		if link.kind == "BUFF_TURRET":
			_boosts[link.to_cell] = _boosts.get(link.to_cell, 0) + 1

func set_card_aim(enemy_uid: int, lane_milli: int, band_milli := 0, gate_band := false, redline := false, stasis := false) -> void:
	_aim_enemy_uid = enemy_uid; _aim_lane_milli = lane_milli; _aim_band_milli = band_milli
	_aim_gate_band = gate_band; _aim_redline = redline; _aim_stasis = stasis
	queue_redraw()

func pick_enemy_at(global_pos: Vector2) -> Dictionary:
	if _enemies.is_empty(): return {}
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * global_pos
	if not Rect2(Vector2.ZERO, size).grow(36.0).has_point(local): return {}
	var best_uid := 0; var best_d2 := INF
	for uid_v in _enemies:
		var uid := int(uid_v); var d2 := _enemy_screen_pos(_enemies[uid]).distance_squared_to(local)
		if d2 < best_d2 or (is_equal_approx(d2, best_d2) and uid < best_uid): best_d2 = d2; best_uid = uid
	return {} if best_uid <= 0 else {"enemy_uid": best_uid, "lane_pos_milli": int(_enemies[best_uid]["lane_pos_milli"])}

func preview_branch(cells: Array) -> void:
	ascent.preview_branch(cells)
	queue_redraw()

func set_presentation(speed: int, reduced_motion: bool) -> void:
	_vfx.set_presentation(speed, reduced_motion)
	_plates.reduced_motion = reduced_motion
	ascent.reduced_motion = reduced_motion
	if reduced_motion:
		_current_shake = Vector2.ZERO
		_hitstop_timer = 0.0

func _track_enemy(state: Dictionary) -> void:
	var uid := int(state.enemy_uid)
	var eid := int(state.enemy_id)
	var spec: Dictionary = _enemy_defs.get(eid, {})
	var elite := bool(spec.get("is_elite", false))
	var hp := int(state.hp)
	if eid == _boss_id:
		_signal = 1.7
	_plates.reserve(_enemies.size() + 1)
	_plates.move_child(_shot_layer, -1)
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
	return FortressGateCView.pivot(size, slot)

func _turret_tip(slot: int) -> Vector2:
	return FortressGateCView.tip(size, slot, _muzzle_angle[slot], _muzzle_recoil[slot], _twin_bore)

func _trigger_hitstop(dur: float, min_cd: float) -> void:
	if _vfx.reduced_motion or DisplayServer.get_name() == "headless":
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
			"EVT_OVERLOAD_TRIGGERED":
				_trigger_hitstop(0.054, 0.14)
				_vfx.add_kick(Vector2(-47, -8), 3.4, 0.18)
			"EVT_ENEMY_SPAWNED":
				_track_enemy(p)
			"EVT_TURRET_FIRED":
				_handle_turret_fired(p)
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					_card_vfx.remember_enemy_pos(kuid, kpos)
					var boss_kill := bool(_enemies[kuid].boss)
					_vfx.shatter(kpos, _enemy_textures[_enemies[kuid].enemy_id], Plates.extent(_enemies[kuid]) * CombatStageRenderer.stage_scale(size))
					var elite_kill := bool(_enemies[kuid]["is_elite"]) or boss_kill
					var kcol := CombatVfxSystem.THREAT
					if elite_kill:
						_vfx.add_slash(kpos, 128.0 if boss_kill else 106.0, kcol, 0.28)
						_vfx.spawn_flare(kpos, kcol, 62.0 if boss_kill else 50.0, 42.0, 0.32)
						_vfx.add_ring(kpos, kcol, 98.0 if boss_kill else 68.0, 0.34, 2.8, true)
						_vfx.add_kick(Vector2(65.0 if boss_kill else 38.0, -14.0), 8.2 if boss_kill else 4.2, 0.34 if boss_kill else 0.20)
						_trigger_hitstop(0.072 if boss_kill else 0.035, 0.12)
					if boss_kill:
						_vfx.add_ring(kpos, CombatVfxSystem.EMBER, 146.0, 0.44, 2.2, true)
					_vfx.spawn_burst_dissipation(kpos, ThemeFactory.COL_INK, 24 if boss_kill else (18 if elite_kill else 10), 180.0 if elite_kill else 115.0, "shard")
					_vfx.spawn_burst_dissipation(kpos, kcol, 16 if boss_kill else (12 if elite_kill else 6), 155.0, "square")
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), int(p.get("wall_max_hp", _wall_max_hp)))
				var hit_lane := float(_enemies.get(wuid, {}).get("y_lane", 0.56))
				_enemies.erase(wuid)
				_wall_flash = 0.32
				_vfx.add_kick(Vector2(-82.0, 16.0), 6.5, 0.26)
				_trigger_hitstop(0.046, 0.15)
				var ghit := Vector2(size.x * GATE_FACE_RATIO + 16.0, size.y * hit_lane)
				_vfx.add_ring(ghit, CombatVfxSystem.THREAT, 84.0, 0.34, 2.8, true)
				_vfx.spawn_flare(ghit, CombatVfxSystem.EMBER, 46.0, 58.0, 0.26)
				_vfx.spawn_burst_dissipation(ghit, CombatVfxSystem.THREAT, 18, 175.0, "shard")
				_plates.wall_hit(wdmg)
			"EVT_WALL_HEALED":
				var amt: int = int(p.get("amount", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), _wall_max_hp)
				if amt <= 0:
					continue
				_wall_heal_flash = 0.55
				_vfx.spawn_burst_dissipation(Vector2(size.x * GATE_FACE_RATIO, size.y * 0.56), CombatVfxSystem.FROST, 14, 95.0, "diamond")
				_vfx.add_popup(Vector2(size.x * GATE_FACE_RATIO + 16.0, size.y * 0.36), "+%d 镇魂修复" % amt, CombatVfxSystem.FROST, 1.05, 1.2)
			"EVT_RELIC_CRACKED":
				_plates.relic_cracked()
			"EVT_RELIC_REFINED":
				var new_val: int = int(p.get("new_base_value", 0))
				var new_st: int = int(p.get("new_stacks", 1))
				_vfx.add_popup(Vector2(size.x * 0.38, size.y * 0.32), "精炼完成 ★%d (估 %d)" % [new_st, new_val], CombatVfxSystem.RELIC, 1.3, 1.25, true)
			"EVT_CARD_PLAYED", "EVT_CARD_SHATTER", "EVT_CARD_KILL_PULSE":
				_card_vfx.handle_stage_event(etype, p, self, _vfx, _enemies, _lane_x, _enemy_screen_pos, _turret_pivot, _trigger_hitstop)
	queue_redraw()

func _handle_turret_fired(p: Dictionary) -> void:
	var cell: int = int(p.get("cell", 19))
	var mid: int = int(p.get("module_id", 200201))
	var targets: Array = p.get("target_uids", [])
	var dmgs: Array = p.get("damages", [])
	var is_crit: bool = bool(p.get("is_crit", false))
	var slot := CombatStageRenderer.turret_slot(cell, mid)

	if targets.size() > 0 and _enemies.has(int(targets[0])):
		var first_pos := _enemy_screen_pos(_enemies[int(targets[0])])
		var dvec := first_pos - _turret_pivot(slot)
		_muzzle_angle[slot] = FortressGateCView.pitch(atan2(dvec.y, dvec.x))

	var is_echo: bool = bool(p.get("echo", false))
	_muzzle_recoil[slot] = 0.32 if _vfx.reduced_motion else (0.55 if is_echo else 1.0)
	if slot == 0:
		_twin_bore = 1 - _twin_bore
	var src := _turret_tip(slot)
	_muzzle_charge[slot] = 0.15
	var chain_pts: Array[Vector2] = [src]

	var bcol := CardVfxLayer.COL_PURPLE if is_echo else (CombatVfxSystem.FROST if mid == 200204 else CombatVfxSystem.ALLY)
	var width := 4.0 if is_crit else 3.0
	var shape := "square"
	match mid:
		200202: width = 4.6; shape = "diamond"
		200203: width = 3.2; shape = "spark"
		200204: width = 3.6; shape = "diamond"
		200205: width = 5.4; shape = "shard"
		200206: width = 5.6; shape = "shard"

	if p.get("overloaded", false) and not is_echo:
		bcol = CombatVfxSystem.RELIC
		width += 3.4
	var boosted := int(_boosts.get(cell, 0))
	width += minf(boosted * 1.25, 3.5)
	var aim_dir := Vector2.from_angle(_muzzle_angle[slot])
	_vfx.spawn_aperture_rings(src, aim_dir, bcol, slot)
	_vfx.spawn_flare(src, bcol, 32.0 if slot == 1 else 22.0, 22.0, 0.20)
	_vfx.spawn_burst_dissipation(src - aim_dir * 26.0, bcol, 6, 72.0, "tech_ion")

	for i in range(targets.size()):
		var tuid: int = int(targets[i])
		var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
		if not _enemies.has(tuid):
			continue
		var e: Dictionary = _enemies[tuid]
		_set_enemy_hp(e, maxi(0, int(e["hp"]) - dmg))
		e["hit_flash"] = 0.16 if is_crit else 0.13
		e["hit_push"] = 0.0 if _vfx.reduced_motion else (8.5 if is_crit else 4.0)
		var tpos := _enemy_screen_pos(e)
		chain_pts.append(tpos)
		if mid != 200203:
			_vfx.add_beam(src, tpos, bcol, width, shape, mid)
			_vfx.beams.back().merge({"mount": slot, "bore": _twin_bore})
		else:
			_vfx.add_ring(tpos, bcol, 24.0 + boosted * 6.0, 0.16)
		_vfx.spawn_flare(tpos, bcol, 36.0 if is_crit else 24.0, 28.0 if is_crit else 18.0, 0.26 if is_crit else 0.19)
		if is_crit or mid in [200202, 200204, 200205, 200206]:
			_vfx.add_ring(tpos, bcol, 58.0 if is_crit else 48.0, 0.30, 2.5 if is_crit else 2.0, is_crit)
		_vfx.spawn_burst_dissipation(tpos, bcol, 11 if is_crit else 6, 125.0 if is_crit else 80.0, shape)
		var is_heavy: bool = bool(is_crit) or str(shape) in ["obelisk", "laser", "shard"]
		_vfx.spawn_ae_hit(tpos, Color("d84a2a") if is_crit else Color("59dcff"), 68.0 if is_heavy else 46.0)
		_vfx.sparks_burst(tpos, Color("49d6ff") if not is_crit else Color("ffd26a"), 7 if is_heavy else 4, 95.0)
	if mid == 200203 and chain_pts.size() >= 2:
		_vfx.add_chain(chain_pts, bcol, 0.20)
		_vfx.chains.back().merge({"mount": slot, "bore": _twin_bore})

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
	if _in_combat:
		_plates.step_alerts(delta)
	else:
		_plates.clear_alerts()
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
	_card_vfx.step(eff_delta)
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
		if _vfx.reduced_motion:
			return CombatVfxSystem.THREAT
		return CombatVfxSystem.THREAT.lerp(Color("ff6351"), 0.32 + 0.32 * sin(_anim_time * 7.0))
	return CombatVfxSystem.ALLY

func bind_hud_gauge(gauge: Control) -> void:
	_hud_gauge = gauge
	gauge.draw.connect(func() -> void:
		CombatStageRenderer.draw_meter(gauge, Rect2(Vector2.ZERO, gauge.size), _wall_ratio(), _wall_trail, _gate_color())
	)

func _lane_x(lane_milli: int) -> float:
	var progress := clampf(float(lane_milli) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	return lerpf(size.x * SPAWN_X_RATIO, size.x * (GATE_FACE_RATIO + 0.15), progress)

func _enemy_screen_pos(e: Dictionary) -> Vector2:
	var progress := clampf(float(int(e["lane_pos_milli"])) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	var radius := Plates.extent(e) * CombatStageRenderer.stage_scale(size) * 0.48
	var start := minf(size.x * SPAWN_X_RATIO, size.x - radius)
	var lane := size.y * float(e.y_lane)
	if e.boss:
		lane = maxf(lane, 78 + radius)
	return Vector2(lerpf(start, size.x * (GATE_FACE_RATIO + 0.15), progress), lane)

func _draw_frost_band(lo_m: int, hi_m: int, preview: bool, rl: bool) -> void:
	var xa := _lane_x(hi_m); var xb := _lane_x(lo_m)
	var rect := Rect2(minf(xa, xb), size.y * 0.28, maxf(16.0, absf(xb - xa)), size.y * 0.62)
	var col := Color("ff6556") if (preview and rl) else CombatVfxSystem.FROST
	draw_rect(rect, Color(col, 0.14 if preview else 0.19))
	draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(col, 0.85), 1.6)
	draw_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(col, 0.85), 1.6)
	var step := maxf(18.0, rect.size.x * 0.14); var x := rect.position.x + fposmod(_anim_time * 22.0, step)
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(maxf(rect.position.x, x - 14.0), rect.end.y), Color(col, 0.22), 1.0); x += step

func _draw_reticle(pos: Vector2, tag: String, col: Color, r: float) -> void:
	var box := Rect2(pos - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	GridJuiceLayer.draw_corner_brackets(_plates, box, maxf(7.0, r * 0.34), col, 2.2)
	_plates.draw_arc(pos, r * 0.72, _anim_time * 1.6, _anim_time * 1.6 + TAU * 0.75, 24, Color(col, 0.78), 1.4, true)
	var stamp := Rect2(pos.x - 11.0, box.end.y + 3.0, 22.0, 16.0)
	_plates.draw_rect(stamp, col); _plates.draw_string(get_theme_default_font(), stamp.position + Vector2(0.0, 12.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, Color.WHITE)

func _draw() -> void:
	draw_set_transform(_current_shake + Vector2(size.x, 0), 0.0, Vector2(-1, 1))

	var plate: Texture2D = _bg_textures.get(_current_bg_theme)
	var sky_frac: float = float(SKY_FRACTIONS.get(_current_bg_theme, 0.785))
	var horizon := roundf(size.y * sky_frac)
	CombatStageRenderer.draw_sky(self, plate, horizon, sky_frac, _anim_time)
	CombatStageRenderer.draw_engraving(self, horizon, _anim_time)
	CombatStageRenderer.draw_causeway(self, plate, horizon, sky_frac, 1.0 - GATE_FACE_RATIO)
	draw_set_transform(_current_shake, 0, Vector2.ONE)
	ascent.draw_light(self, _anim_time)
	for fx in _active_card_fx:
		if int(fx.get("slow_milli", 0)) > 0:
			_draw_frost_band(int(fx.get("lane_min_milli", 0)), int(fx.get("lane_max_milli", _lane_length_milli)), false, bool(fx.get("redline", false)))
	if _aim_band_milli > 0 and _aim_lane_milli >= 0 and not _aim_stasis:
		var lo := maxi(0, _lane_length_milli - _aim_band_milli) if _aim_gate_band else maxi(0, _aim_lane_milli - int(_aim_band_milli / 2))
		var hi := _lane_length_milli if _aim_gate_band else mini(_lane_length_milli, _aim_lane_milli + int(_aim_band_milli / 2))
		_draw_frost_band(lo, hi, true, _aim_redline)
	_card_vfx.draw_stage_back(self, _active_card_fx, _lane_x, _anim_time, _aim_band_milli, _aim_lane_milli, _aim_stasis, _aim_redline)
	Plates.draw_ground_shadows(self, _enemies, _current_shake)
	CombatStageRenderer.draw_rift_portal(self, SPAWN_X_RATIO, _anim_time)
	CombatStageRenderer.draw_fortress_gate(self, {
		"muzzle_angle": _muzzle_angle, "muzzle_recoil": _muzzle_recoil, "muzzle_charge": _muzzle_charge,
		"wall_hp": _wall_hp, "wall_max_hp": _wall_max_hp, "reduced_motion": _vfx.reduced_motion,
		"wall_flash": _wall_flash, "wall_heal_flash": _wall_heal_flash,
		"current_shake": _current_shake, "anim_time": _anim_time, "charged_slots": ascent.charged_slots,
		"preview_slots": ascent.preview_slots, "preview_risky": ascent.preview_risky,
	})
	var ordered := _enemies.values()
	ordered.sort_custom(func(a, b): return a.y_lane < b.y_lane)
	_plates.begin_frame()
	for e in ordered:
		_plates.place(self, _enemy_textures[e.enemy_id], e, _enemy_screen_pos(e), _current_shake, _anim_time)
	_plates.end_frame()
	_shot_layer.position = _current_shake
	_shot_layer.queue_redraw()

func _draw_shots() -> void:
	FortressGateCView.follow_shots(_vfx, size, _muzzle_angle, _muzzle_recoil)
	_vfx.draw_fx(_shot_layer)

func _draw_foreground() -> void:
	_plates.draw_set_transform(_current_shake, 0, Vector2.ONE)
	_card_vfx.draw_stage_front(_plates, _active_card_fx, _turret_pivot, _anim_time, _vfx.reduced_motion, _current_shake)
	for fx in _active_card_fx:
		var muid := int(fx.get("mark_enemy_uid", 0))
		if muid > 0 and _enemies.has(muid):
			_draw_reticle(_enemy_screen_pos(_enemies[muid]), "焦", CombatVfxSystem.THREAT, Plates.extent(_enemies[muid]) * CombatStageRenderer.stage_scale(size) * 0.42)
	if _aim_enemy_uid > 0 and _enemies.has(_aim_enemy_uid):
		var col := CombatVfxSystem.THREAT if _aim_redline else ThemeFactory.COL_KLEIN
		_draw_reticle(_enemy_screen_pos(_enemies[_aim_enemy_uid]), "锁", col, Plates.extent(_enemies[_aim_enemy_uid]) * CombatStageRenderer.stage_scale(size) * 0.48)
	_vfx.draw_dust(_plates, size, GATE_FACE_RATIO)
	_plates.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	_plates.draw_hud(_enemy_defs, _vfx, _in_combat, _signal, GATE_FACE_RATIO, ascent, _anim_time, _wall_ratio())
