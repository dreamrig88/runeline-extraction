class_name CombatStage
extends Control
## Bluepoch Editorial × Risograph Klein-Blue Battlefield Stage.
## Features:
## - Concrete arch / halftone dot / Klein-Blue collage backdrops
## - 10 distinct carbon-ink mechanical enemy models popping sharply over light concrete deck
## - Brutalist concrete Fortress Gate mounted with 3 LARGE Sci-Fi Electromagnetic Rail-Laser Turrets
##   (1 colossal central heavy rail-laser cannon + 2 flanking pulse-laser pods with dynamic aiming,
##    Klein-Blue magnetic induction coils, capacitor bars, recoil slides & focusing aperture rings)
## - Triple-layer Klein-Blue sci-fi laser beams + lingering post-attack trajectory particle dissipation.

var _enemy_defs: Dictionary = {}
var _enemy_textures: Dictionary = {}
var _bg_textures: Dictionary = {}
var _current_bg_theme: String = "corridor"

var _enemies: Dictionary = {}
var _beams: Array[Dictionary] = []
var _chains: Array[Dictionary] = []
var _flares: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _aperture_rings: Array[Dictionary] = []
var _dissipate_particles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _ambient_motes: Array[Dictionary] = []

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
var _shake_timer: float = 0.0
var _current_shake: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _wave_banner: String = ""
var _in_combat: bool = false
var _lane_length_milli: int = 10000

const SPAWN_X_RATIO := 0.06
const GATE_FACE_RATIO := 0.845
const MUZZLE_Y_RATIOS: PackedFloat32Array = [0.33, 0.56, 0.79]
const TURRET_LENGTHS: PackedFloat32Array = [86.0, 124.0, 86.0] # Large central heavy railgun + big flanking laser pods!
const MAX_PARTICLES := 380

func _ready() -> void:
	clip_contents = true
	_init_ambient_motes()

func _init_ambient_motes() -> void:
	_ambient_motes.clear()
	for _i in range(28):
		_ambient_motes.append({
			"u": randf(),
			"v": randf(),
			"vx": randf_range(0.010, 0.026),
			"vy": randf_range(-0.014, -0.003),
			"r": randf_range(1.2, 2.6),
			"blue": randf() < 0.35,
			"alpha": randf_range(0.22, 0.55),
		})

func configure(waves_data: Dictionary, rules_data: Dictionary) -> void:
	_enemy_defs.clear()
	_enemy_textures.clear()
	for e in waves_data.get("enemies", []):
		var eid := int(e["id"])
		_enemy_defs[eid] = e
		var ep := "res://assets/enemies/enemy_%d.svg" % eid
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
	_wave_banner = wave_name
	_current_bg_theme = bg_theme if _bg_textures.has(bg_theme) else ("vault" if wave_index >= 8 else ("furnace" if wave_index >= 4 else "corridor"))
	if not in_combat:
		_enemies.clear()
	queue_redraw()

func reset_stage() -> void:
	_enemies.clear()
	_beams.clear()
	_chains.clear()
	_flares.clear()
	_slashes.clear()
	_rings.clear()
	_aperture_rings.clear()
	_dissipate_particles.clear()
	_popups.clear()
	_muzzle_recoil = PackedFloat32Array([0.0, 0.0, 0.0])
	_muzzle_angle = PackedFloat32Array([0.0, 0.0, 0.0])
	_muzzle_charge = PackedFloat32Array([0.85, 1.0, 0.85])
	_wall_trail = _wall_ratio()
	_wall_hold = 0.0
	_wall_flash = 0.0
	_wall_heal_flash = 0.0
	_shake_timer = 0.0
	queue_redraw()

func _pick_lane_y(eid: int, uid: int, is_elite: bool) -> float:
	if eid == 400010:
		return 0.44
	if eid == 400006:
		return 0.42 + float(uid % 3) * 0.07
	if is_elite:
		return 0.80
	return 0.77 + float(uid % 4) * 0.036

func _track_enemy(state: Dictionary) -> void:
	var uid := int(state.enemy_uid)
	var eid := int(state.enemy_id)
	var spec: Dictionary = _enemy_defs.get(eid, {})
	var elite := bool(spec.get("is_elite", false))
	var hp := int(state.hp)
	_enemies[uid] = {
		"enemy_id": eid, "hp": hp, "prev_hp_visual": float(hp), "trail_hold": 0.0,
		"max_hp": maxi(1, int(state.get("max_hp", spec.get("max_hp", 1)))),
		"lane_pos_milli": int(state.get("lane_pos_milli", 0)),
		"speed": int(spec.get("speed_milli_per_tick", 40)), "is_elite": elite,
		"defense": int(state.get("defense", spec.get("defense", 0))),
		"slow_milli": int(state.get("slow_milli", 0)), "hit_flash": 0.0,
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

# =========================== POST-ATTACK PARTICLE DISSIPATION ===========================

func _push_particle(p: Dictionary) -> void:
	if _dissipate_particles.size() >= MAX_PARTICLES:
		_dissipate_particles.pop_front()
	_dissipate_particles.append(p)

func _spawn_line_dissipation(p0: Vector2, p1: Vector2, col: Color, count: int, shape: String = "square") -> void:
	## Lingering Risograph Klein-Blue / Carbon-Ink / White particles drifting & dissolving after laser strike!
	var seg_dir := (p1 - p0).normalized()
	var perp := Vector2(-seg_dir.y, seg_dir.x)
	for i in range(count):
		var frac := (float(i) + randf_range(0.0, 0.9)) / float(maxi(1, count))
		var base_pos := p0.lerp(p1, frac) + perp * randf_range(-7.0, 7.0)
		var drift := Vector2(randf_range(-24.0, 20.0), randf_range(-44.0, -8.0)) + perp * randf_range(-24.0, 24.0)
		var life := randf_range(0.58, 1.12)
		var pcol := col if randf() < 0.65 else (ThemeFactory.COL_INK if randf() < 0.55 else Color.WHITE)
		_push_particle({
			"pos": base_pos,
			"vel": drift,
			"drag": randf_range(1.6, 2.7),
			"color": pcol,
			"size": randf_range(2.2, 4.6),
			"shape": shape,
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-5.0, 5.0),
			"ttl": life,
			"max_ttl": life,
		})

func _spawn_burst_dissipation(origin: Vector2, col: Color, count: int, speed_max: float = 145.0, shape: String = "shard") -> void:
	for _i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(24.0, speed_max)
		var life := randf_range(0.48, 1.02)
		var pcol := col if randf() < 0.68 else ThemeFactory.COL_INK
		_push_particle({
			"pos": origin + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(-18.0, -24.0),
			"drag": randf_range(1.8, 3.1),
			"color": pcol,
			"size": randf_range(2.2, 5.4),
			"shape": shape,
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-7.0, 7.0),
			"ttl": life,
			"max_ttl": life,
		})

func _spawn_flare(pos: Vector2, col: Color, rx: float, ry: float, ttl: float = 0.24) -> void:
	_flares.append({"pos": pos, "color": col, "rx": rx, "ry": ry, "ttl": ttl, "max_ttl": ttl})

# =========================== TURRET GEOMETRY & EVENTS ===========================

func _turret_pivot(slot: int) -> Vector2:
	var gx := floorf(size.x * GATE_FACE_RATIO)
	var gy: float = size.y * MUZZLE_Y_RATIOS[slot]
	return Vector2(gx - 8.0, gy)

func _turret_tip(slot: int) -> Vector2:
	var piv := _turret_pivot(slot)
	var ang: float = _muzzle_angle[slot]
	var recoil: float = _muzzle_recoil[slot] * (16.0 if slot == 1 else 10.0)
	var length: float = TURRET_LENGTHS[slot] - recoil
	var dir := Vector2(-cos(ang), -sin(ang))
	return piv + dir * length

func apply_events(events: Array) -> void:
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_ENEMY_SPAWNED":
				_track_enemy(p)
			"EVT_TURRET_FIRED":
				var cell: int = int(p.get("cell", 19))
				var mid: int = int(p.get("module_id", 200201))
				var targets: Array = p.get("target_uids", [])
				var dmgs: Array = p.get("damages", [])
				var is_crit: bool = bool(p.get("is_crit", false))
				var row := int(cell / 8)
				# Heavy cannons (sniper/mortar/obelisk) prefer the colossal central laser turret!
				var slot := 1 if (mid in [200205, 200206, 200202] or row in [2, 3]) else (0 if row <= 1 else 2)

				# Aim the big sci-fi laser turret toward the primary target!
				if targets.size() > 0 and _enemies.has(int(targets[0])):
					var first_pos := _enemy_screen_pos(_enemies[int(targets[0])])
					var dvec := _turret_pivot(slot) - first_pos
					_muzzle_angle[slot] = clampf(atan2(dvec.y, dvec.x), -0.46, 0.46)

				var src := _turret_tip(slot)
				_muzzle_recoil[slot] = 1.0
				_muzzle_charge[slot] = 0.15
				var chain_pts: Array[Vector2] = [src]

				var bcol := ThemeFactory.COL_KLEIN
				var width := 3.2
				var shape := "square"
				match mid:
					200202:
						bcol = ThemeFactory.COL_CRIMSON; width = 4.6; shape = "diamond"
					200203:
						bcol = ThemeFactory.COL_KLEIN; width = 3.2; shape = "spark"
					200204:
						bcol = Color("1f68ff"); width = 3.6; shape = "diamond"
					200205:
						bcol = ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_KLEIN; width = 5.4; shape = "shard"
					200206:
						bcol = ThemeFactory.COL_CRIMSON; width = 5.6; shape = "shard"
					_:
						bcol = ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_KLEIN
						width = 4.0 if is_crit else 3.0

				# Sci-Fi Muzzle Focusing Aperture Rings + Cross Flare!
				var aim_dir := Vector2(-cos(_muzzle_angle[slot]), -sin(_muzzle_angle[slot]))
				for r_i in range(3):
					_aperture_rings.append({
						"pos": src + aim_dir * (8.0 + float(r_i) * 14.0),
						"dir": aim_dir,
						"radius": 10.0 + float(r_i) * 6.0,
						"color": bcol,
						"ttl": 0.22,
						"max_ttl": 0.22,
					})
				_spawn_flare(src, bcol, 32.0 if slot == 1 else 22.0, 22.0, 0.20)
				# Venting recoil steam/spark particles off the heavy barrel!
				_spawn_burst_dissipation(src - aim_dir * 26.0, bcol, 5, 65.0, "square")

				for i in range(targets.size()):
					var tuid: int = int(targets[i])
					var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
					if not _enemies.has(tuid):
						continue
					var e: Dictionary = _enemies[tuid]
					_set_enemy_hp(e, maxi(0, int(e["hp"]) - dmg))
					e["hit_flash"] = 0.14
					var tpos := _enemy_screen_pos(e)
					chain_pts.append(tpos)

					if mid != 200203:
						_beams.append({
							"from_pos": src,
							"to_pos": tpos,
							"color": bcol,
							"ttl": 0.20,
							"max_ttl": 0.20,
							"width": width,
							"shape": shape,
							"dissipated": false,
						})
					_spawn_flare(tpos, ThemeFactory.COL_CRIMSON if is_crit else bcol, 36.0 if is_crit else 24.0, 28.0 if is_crit else 18.0, 0.26 if is_crit else 0.19)
					if mid in [200202, 200204, 200205, 200206]:
						_rings.append({"pos": tpos, "color": bcol, "radius": 8.0, "max_radius": 52.0, "ttl": 0.28, "max_ttl": 0.28})
					_spawn_burst_dissipation(tpos, ThemeFactory.COL_CRIMSON if is_crit else bcol, 11 if is_crit else 6, 125.0 if is_crit else 80.0, shape)
					_popups.append({
						"pos": tpos + Vector2(randf_range(-14.0, 14.0), -30.0),
						"text": ("%d!" % dmg) if is_crit else str(dmg),
						"color": ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_INK,
						"ttl": 0.62,
						"max_ttl": 0.62,
						"scale": 1.32 if is_crit else 1.0,
					})
				if mid == 200203 and chain_pts.size() >= 2:
					_chains.append({"pts": chain_pts, "color": bcol, "ttl": 0.20, "max_ttl": 0.20, "dissipated": false})
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					var elite_kill := bool(_enemies[kuid]["is_elite"])
					var kcol := ThemeFactory.COL_CRIMSON if elite_kill else ThemeFactory.COL_KLEIN
					_slashes.append({"pos": kpos, "len": 106.0 if elite_kill else 62.0, "ang": randf_range(-0.28, 0.28), "color": kcol, "ttl": 0.26, "max_ttl": 0.26})
					_spawn_flare(kpos, kcol, 50.0 if elite_kill else 30.0, 38.0 if elite_kill else 22.0, 0.30)
					_rings.append({"pos": kpos, "color": kcol, "radius": 8.0, "max_radius": 68.0 if elite_kill else 36.0, "ttl": 0.32, "max_ttl": 0.32})
					_spawn_burst_dissipation(kpos, ThemeFactory.COL_INK, 18 if elite_kill else 10, 165.0 if elite_kill else 115.0, "shard")
					_spawn_burst_dissipation(kpos, kcol, 12 if elite_kill else 6, 145.0, "square")
					if elite_kill:
						_shake_timer = 0.20
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), int(p.get("wall_max_hp", _wall_max_hp)))
				_enemies.erase(wuid)
				_wall_flash = 0.32
				_shake_timer = 0.26
				var ghit := Vector2(size.x * GATE_FACE_RATIO - 16.0, size.y * randf_range(0.56, 0.80))
				_rings.append({"pos": ghit, "color": ThemeFactory.COL_CRIMSON, "radius": 10.0, "max_radius": 78.0, "ttl": 0.32, "max_ttl": 0.32})
				_spawn_flare(ghit, ThemeFactory.COL_CRIMSON, 46.0, 58.0, 0.26)
				_spawn_burst_dissipation(ghit, ThemeFactory.COL_CRIMSON, 18, 175.0, "shard")
				_popups.append({
					"pos": Vector2(size.x * GATE_FACE_RATIO - 92.0, size.y * 0.44),
					"text": "-%d 城门受损" % wdmg,
					"color": ThemeFactory.COL_CRIMSON,
					"ttl": 0.92,
					"max_ttl": 0.92,
					"scale": 1.25,
				})
			"EVT_WALL_HEALED":
				var amt: int = int(p.get("amount", 0))
				_set_wall(int(p.get("wall_hp", _wall_hp)), _wall_max_hp)
				_wall_heal_flash = 0.55
				var gpos := Vector2(size.x * GATE_FACE_RATIO, size.y * 0.56)
				_spawn_burst_dissipation(gpos, ThemeFactory.COL_TEAL, 14, 95.0, "diamond")
				_popups.append({
					"pos": Vector2(size.x * GATE_FACE_RATIO - 92.0, size.y * 0.36),
					"text": "+%d 镇魂修复" % amt,
					"color": ThemeFactory.COL_TEAL,
					"ttl": 1.05,
					"max_ttl": 1.05,
					"scale": 1.2,
				})
			"EVT_RELIC_CRACKED":
				_popups.append({
					"pos": Vector2(size.x * 0.36, size.y * 0.24),
					"text": "⚠ 易碎琉璃盏碎裂 · 估值折半",
					"color": ThemeFactory.COL_CRIMSON,
					"ttl": 1.5,
					"max_ttl": 1.5,
					"scale": 1.3,
				})
			"EVT_RELIC_REFINED":
				var new_val: int = int(p.get("new_base_value", 0))
				var new_st: int = int(p.get("new_stacks", 1))
				_popups.append({
					"pos": Vector2(size.x * 0.38, size.y * 0.32),
					"text": "精炼完成 ★%d (估 %d)" % [new_st, new_val],
					"color": ThemeFactory.COL_KLEIN,
					"ttl": 1.3,
					"max_ttl": 1.3,
					"scale": 1.25,
				})
	queue_redraw()

# =========================== FRAME UPDATE ===========================

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_time += delta
	if _wall_hold > 0:
		_wall_hold -= delta
	else:
		_wall_trail = _drain(_wall_trail, _wall_ratio(), 1.0, delta)
	if _hud_gauge:
		_hud_gauge.queue_redraw()
	for m in _ambient_motes:
		m["u"] = fposmod(float(m["u"]) + float(m["vx"]) * delta, 1.0)
		m["v"] = fposmod(float(m["v"]) + float(m["vy"]) * delta, 1.0)

	for s in range(3):
		if _muzzle_recoil[s] > 0.0:
			_muzzle_recoil[s] = maxf(0.0, _muzzle_recoil[s] - delta * 4.8)
		_muzzle_charge[s] = minf(1.0, _muzzle_charge[s] + delta * 1.45)

	if _wall_flash > 0.0: _wall_flash = maxf(0.0, _wall_flash - delta)
	if _wall_heal_flash > 0.0: _wall_heal_flash = maxf(0.0, _wall_heal_flash - delta)
	if _shake_timer > 0.0: _shake_timer = maxf(0.0, _shake_timer - delta)

	for uid in _enemies:
		var e: Dictionary = _enemies[uid]
		if float(e.trail_hold) > 0.0:
			e.trail_hold -= delta
		else:
			e.prev_hp_visual = _drain(float(e.prev_hp_visual), float(e.hp), float(e.max_hp), delta)
		if float(e["hit_flash"]) > 0.0:
			e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - delta)

	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["ttl"] = float(b["ttl"]) - delta
		if not bool(b["dissipated"]) and float(b["ttl"]) <= float(b["max_ttl"]) * 0.45:
			b["dissipated"] = true
			_spawn_line_dissipation(b["from_pos"], b["to_pos"], b["color"], 20, str(b["shape"]))
		if float(b["ttl"]) <= 0.0:
			_beams.remove_at(i)

	for i in range(_chains.size() - 1, -1, -1):
		var ch: Dictionary = _chains[i]
		ch["ttl"] = float(ch["ttl"]) - delta
		if not bool(ch["dissipated"]) and float(ch["ttl"]) <= float(ch["max_ttl"]) * 0.45:
			ch["dissipated"] = true
			var pts: Array = ch["pts"]
			for k in range(pts.size() - 1):
				_spawn_line_dissipation(pts[k], pts[k + 1], ch["color"], 12, "spark")
		if float(ch["ttl"]) <= 0.0:
			_chains.remove_at(i)

	for i in range(_aperture_rings.size() - 1, -1, -1):
		var ap: Dictionary = _aperture_rings[i]
		ap["ttl"] = float(ap["ttl"]) - delta
		ap["pos"] = Vector2(ap["pos"]) + Vector2(ap["dir"]) * 48.0 * delta
		ap["radius"] = float(ap["radius"]) + 24.0 * delta
		if float(ap["ttl"]) <= 0.0:
			_aperture_rings.remove_at(i)

	for i in range(_flares.size() - 1, -1, -1):
		_flares[i]["ttl"] = float(_flares[i]["ttl"]) - delta
		if float(_flares[i]["ttl"]) <= 0.0:
			_flares.remove_at(i)

	for i in range(_slashes.size() - 1, -1, -1):
		_slashes[i]["ttl"] = float(_slashes[i]["ttl"]) - delta
		if float(_slashes[i]["ttl"]) <= 0.0:
			_slashes.remove_at(i)

	for i in range(_rings.size() - 1, -1, -1):
		var rg: Dictionary = _rings[i]
		rg["ttl"] = float(rg["ttl"]) - delta
		var frac := 1.0 - clampf(float(rg["ttl"]) / float(rg["max_ttl"]), 0.0, 1.0)
		rg["radius"] = lerpf(8.0, float(rg["max_radius"]), 1.0 - pow(1.0 - frac, 2.0))
		if float(rg["ttl"]) <= 0.0:
			_rings.remove_at(i)

	for i in range(_dissipate_particles.size() - 1, -1, -1):
		var pt: Dictionary = _dissipate_particles[i]
		pt["ttl"] = float(pt["ttl"]) - delta
		var vel: Vector2 = pt["vel"]
		var drag: float = float(pt["drag"])
		vel = vel * maxf(0.0, 1.0 - drag * delta)
		vel += Vector2(6.0 * sin(_anim_time * 3.0 + float(i)), -16.0) * delta
		pt["vel"] = vel
		pt["pos"] = Vector2(pt["pos"]) + vel * delta
		pt["rot"] = float(pt["rot"]) + float(pt["vrot"]) * delta
		if float(pt["ttl"]) <= 0.0:
			_dissipate_particles.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["ttl"] = float(_popups[i]["ttl"]) - delta
		_popups[i]["pos"] = Vector2(_popups[i]["pos"]) + Vector2(0.0, -34.0 * delta)
		if float(_popups[i]["ttl"]) <= 0.0:
			_popups.remove_at(i)

	var hp_ratio := float(_wall_hp) / float(maxi(1, _wall_max_hp))
	if hp_ratio < 0.68 and randf() < delta * (4.5 if hp_ratio < 0.35 else 1.8):
		var spos := Vector2(size.x * GATE_FACE_RATIO + randf_range(-10.0, 12.0), size.y * randf_range(0.32, 0.84))
		_spawn_burst_dissipation(spos, ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else ThemeFactory.COL_KLEIN, 2, 55.0, "square")

	queue_redraw()

func _drain(previous: float, current: float, capacity: float, delta: float) -> float:
	return maxf(current, current + (previous - current) * exp(-6.0 * delta) - capacity * delta * 0.045)

func _wall_ratio() -> float:
	return float(_wall_hp) / _wall_max_hp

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
		_draw_meter(gauge, Rect2(Vector2.ZERO, gauge.size), _wall_ratio(), _wall_trail, _gate_color())
	)

func _draw_meter(canvas: Control, track: Rect2, ratio: float, trail: float, color: Color) -> void:
	canvas.draw_rect(track.grow(1), ThemeFactory.COL_INK)
	canvas.draw_rect(track, Color("434956"))
	if trail > ratio:
		canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * trail, track.size.y)), Color.WHITE)
	canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * ratio, track.size.y)), color)
	for i in range(1, 4):
		var x := roundf(track.position.x + track.size.x * i * 0.25)
		canvas.draw_rect(Rect2(x, track.position.y, 1, track.size.y), Color(ThemeFactory.COL_INK, 0.7))
		canvas.draw_rect(Rect2(x + 1, track.position.y, 1, 2), Color.WHITE)

func _enemy_screen_pos(e: Dictionary) -> Vector2:
	var progress := clampf(float(int(e["lane_pos_milli"])) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	var x := lerpf(size.x * SPAWN_X_RATIO, size.x * (GATE_FACE_RATIO - 0.14), progress)
	var y := size.y * float(e["y_lane"])
	return Vector2(x, y)

# =========================== RENDERING ===========================

func _draw() -> void:
	_current_shake = Vector2.ZERO
	if _shake_timer > 0.0:
		_current_shake = Vector2(randf_range(-4.5, 4.5), randf_range(-3.0, 3.0)) * (_shake_timer / 0.26)
	draw_set_transform(_current_shake, 0.0, Vector2.ONE)

	var plate: Texture2D = _bg_textures.get(_current_bg_theme)
	var sky_frac: float = float(SKY_FRACTIONS.get(_current_bg_theme, 0.785))
	var horizon := roundf(size.y * sky_frac)
	_draw_sky(plate, horizon, sky_frac)
	_draw_engraving(horizon)
	_draw_causeway(plate, horizon, sky_frac)
	_draw_ground_shadows()
	_draw_rift_portal()
	_draw_fortress_gate()
	_draw_enemies()
	_draw_fx_layers()
	_draw_dust()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay_hud()

# Exact pixel-measured concrete causeway horizon per art plate so parallax never cuts across arches!
const SKY_FRACTIONS := {
	"corridor": 572.0 / 720.0,
	"furnace": 559.0 / 720.0,
	"vault": 559.0 / 720.0,
}

func _draw_sky(plate: Texture2D, horizon: float, sky_frac: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(6), ThemeFactory.COL_PAPER)
	if plate:
		var x := -14.0 + 7.0 * sin(_anim_time * 0.23)
		var y := -10.0 + 3.0 * cos(_anim_time * 0.31)
		var src := Rect2(0, 0, plate.get_width(), plate.get_height() * sky_frac)
		draw_texture_rect_region(plate, Rect2(x, y, size.x + 28, horizon - y), src)

func _draw_engraving(horizon: float) -> void:
	var center := Vector2(size.x * 0.44 + cos(_anim_time * 0.16) * 18, horizon * 0.54 + sin(_anim_time * 0.23) * 6)
	var radius := minf(horizon * 0.39, size.x * 0.20)
	var angle := _anim_time * 0.085
	var copper := Color("ceaf75", 0.40)
	var blue := Color(ThemeFactory.COL_KLEIN, 0.66)
	for scale_factor: float in [0.68, 0.95, 1.0]:
		draw_arc(center, radius * scale_factor, 0, TAU, 96, copper, 1, true)
	for orbit in 3:
		var start := angle + orbit * TAU / 3
		draw_arc(center, radius * 1.04, start, start + 0.79, 28, blue, 2, true)
		ThemeFactory.registration(self, center + Vector2.from_angle(start) * radius * 1.04, blue, 4)
	for i in 48:
		var radial := Vector2.from_angle(i * TAU / 48 - angle * 0.5)
		var tip := center + radial * radius
		draw_line(tip, tip - radial * (9 if i % 4 == 0 else 3), copper, 1)
	# Staggered halftone screens, drifting counter to the plate.
	for band in 2:
		var drift := sin(_anim_time * 0.28 + band * PI) * 24
		var origin := Vector2(size.x * (0.10 + 0.45 * band) + drift, horizon * (0.74 - 0.48 * band))
		for row in 5:
			for column in 24:
				var coverage := sin(PI * (column + 1) / 25.0) * sin(PI * (row + 1) / 6.0)
				var dot := origin + Vector2(column * 7 + row % 2 * 3, row * 7 - column * 0.7)
				draw_circle(dot, 0.55 + coverage, Color(ThemeFactory.COL_INK if band == 0 else Color.WHITE, 0.32 * coverage))

func _draw_causeway(plate: Texture2D, horizon: float, sky_frac: float) -> void:
	var floor_rect := Rect2(-6, horizon, size.x + 12, size.y - horizon + 6)
	if plate:
		var seam := plate.get_height() * sky_frac
		draw_texture_rect_region(plate, floor_rect, Rect2(0, seam, plate.get_width(), plate.get_height() - seam))
	else:
		draw_rect(floor_rect, ThemeFactory.COL_STONE)
	var mist := Color(ThemeFactory.COL_PAPER_CARD, 0.48)
	var clear := Color(mist, 0)
	draw_polygon(PackedVector2Array([Vector2(-6, horizon - 44), Vector2(size.x, horizon - 44),
		Vector2(size.x, horizon), Vector2(-6, horizon)]), PackedColorArray([clear, clear, mist, mist]))
	var limit := size.x * GATE_FACE_RATIO
	for i in range(1, 6):
		var depth := pow(i / 5.0, 1.65)
		var y := lerpf(horizon + 4, size.y - 12, depth)
		var tick := 4.0 + depth * 12.0
		draw_line(Vector2(10, y), Vector2(10 + tick, y), ThemeFactory.COL_INK)
		draw_line(Vector2(limit - tick - 32, y), Vector2(limit - 32, y), ThemeFactory.COL_INK)
	var baseline := size.y - 12
	for i in range(25):
		var x := lerpf(42, limit - 72, i / 24.0)
		draw_line(Vector2(x, baseline), Vector2(x, baseline - (7 if i % 6 == 0 else 3)), Color(ThemeFactory.COL_INK, 0.5))

func _draw_dust() -> void:
	for m in _ambient_motes:
		var pos := Vector2(float(m.u) * size.x * (GATE_FACE_RATIO - 0.04), float(m.v) * size.y)
		var col := ThemeFactory.COL_KLEIN if bool(m.blue) else ThemeFactory.COL_INK
		var opacity := float(m.alpha) * sin(float(m.v) * PI)
		draw_circle(pos, float(m.r) * 0.75, Color(col, opacity))
		if float(m.r) > 2.0:
			draw_circle(pos + Vector2(4, -4), 0.9, Color(col, opacity * 0.6))

func _draw_rift_portal() -> void:
	var px := size.x * SPAWN_X_RATIO
	var py := size.y * 0.65
	var pulse := 0.78 + 0.22 * sin(_anim_time * 2.4)
	draw_line(Vector2(px, size.y * 0.10), Vector2(px, size.y * 0.94), ThemeFactory.COL_KLEIN * Color(1, 1, 1, 0.45), 1.5)
	draw_arc(Vector2(px, py), 46.0, -PI * 0.45, PI * 0.45, 24, ThemeFactory.COL_KLEIN * Color(1, 1, 1, 0.72 * pulse), 2.0)
	draw_arc(Vector2(px, py), 30.0, -PI * 0.42, PI * 0.42, 20, ThemeFactory.COL_INK * Color(1, 1, 1, 0.78), 1.5)
	_draw_cross_flare(Vector2(px, py), 18.0 * pulse, 24.0 * pulse, ThemeFactory.COL_KLEIN)

func _draw_fortress_gate() -> void:
	var gx := floorf(size.x * GATE_FACE_RATIO)
	var gw := size.x - gx
	var h := size.y
	var hp_ratio := clampf(float(_wall_hp) / float(maxi(1, _wall_max_hp)), 0.0, 1.0)

	# Hard architectural cast shadow on the light concrete causeway deck
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 42.0, h * 0.64), Vector2(gx, h * 0.64),
		Vector2(gx, h), Vector2(gx - 72.0, h),
	]), Color(0.05, 0.06, 0.08, 0.22))

	# Main Brutalist Concrete & Steel Bulkhead Cross-Section
	draw_rect(Rect2(gx, 0.0, gw, h), Color("d6d5ce"), true)
	draw_rect(Rect2(gx, 0.0, gw * 0.35, h), Color("e6e5df"), true)

	# Slanted Raw-Concrete Top & Bottom Bastion Towers
	var top_poly := PackedVector2Array([
		Vector2(gx - 26.0, 0.0), Vector2(gx + gw, 0.0),
		Vector2(gx + gw, h * 0.22), Vector2(gx - 6.0, h * 0.19),
	])
	draw_colored_polygon(top_poly, Color("151820"))
	draw_polyline(top_poly, ThemeFactory.COL_INK, 2.0)
	# Diagonal structural steel brace on upper bastion
	draw_line(Vector2(gx - 4.0, h * 0.18), Vector2(gx + gw - 6.0, h * 0.04), ThemeFactory.COL_KLEIN, 2.0)

	var bot_poly := PackedVector2Array([
		Vector2(gx - 6.0, h * 0.87), Vector2(gx + gw, h * 0.85),
		Vector2(gx + gw, h), Vector2(gx - 30.0, h),
	])
	draw_colored_polygon(bot_poly, Color("1a1e28"))
	draw_polyline(bot_poly, ThemeFactory.COL_INK, 2.0)

	# Deep Armored Steel Blast-Door Bay (center vertical fortress seal)
	var bay_rect := Rect2(gx + 4.0, h * 0.21, maxf(30.0, gw - 10.0), h * 0.65)
	draw_rect(bay_rect, Color("12151c"), true)
	var door_rect := Rect2(gx + 9.0, h * 0.23, maxf(24.0, gw - 18.0), h * 0.61)
	draw_rect(door_rect, Color("252a36"), true)
	draw_rect(Rect2(door_rect.position.x, door_rect.position.y, door_rect.size.x * 0.24, door_rect.size.y), Color("363d4d"), true)
	draw_rect(door_rect, ThemeFactory.COL_INK, false, 2.0)

	# Interlocking horizontal armored blast-door plates + rivets
	for frac: float in [0.20, 0.40, 0.60, 0.80]:
		var sy: float = door_rect.position.y + door_rect.size.y * frac
		draw_line(Vector2(door_rect.position.x, sy), Vector2(door_rect.end.x, sy), ThemeFactory.COL_INK, 3.0)
		draw_line(Vector2(door_rect.position.x + 2.0, sy + 2.0), Vector2(door_rect.end.x - 2.0, sy + 2.0), Color("d8dce4", 0.55), 1.0)

	# Central Vertical Klein-Blue Plasma Lock Slit (shifts to Ochre <70%, pulsing Crimson <35%)
	var mid_x := door_rect.position.x + door_rect.size.x * 0.54
	var slit_col := _gate_color()
	var slit_pulse := 0.72 + 0.28 * sin(_anim_time * (8.0 if hp_ratio < 0.35 else 2.5))
	draw_rect(Rect2(mid_x - 4.0, door_rect.position.y + 6.0, 8.0, door_rect.size.y - 12.0), ThemeFactory.COL_INK, true)
	draw_line(Vector2(mid_x, door_rect.position.y + 10.0), Vector2(mid_x, door_rect.end.y - 10.0), slit_col * Color(1, 1, 1, slit_pulse), 3.0)

	# Crisp 2px Carbon-Ink Leading Armor Edge
	draw_line(Vector2(gx - 26.0, 0.0), Vector2(gx - 6.0, h * 0.19), ThemeFactory.COL_INK, 2.2)
	draw_line(Vector2(gx - 6.0, h * 0.19), Vector2(gx - 6.0, h * 0.87), ThemeFactory.COL_INK, 2.4)
	draw_line(Vector2(gx - 6.0, h * 0.87), Vector2(gx - 30.0, h), ThemeFactory.COL_INK, 2.2)

	# Dynamic Structural Damage Fractures (< 70% & < 35% HP)
	if hp_ratio < 0.70:
		var fpts1 := PackedVector2Array([
			Vector2(gx - 4.0, h * 0.45), Vector2(gx + 16.0, h * 0.49),
			Vector2(gx + 30.0, h * 0.44), Vector2(gx + 46.0, h * 0.51),
		])
		draw_polyline(fpts1, ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else ThemeFactory.COL_INK, 2.6)
	if hp_ratio < 0.35:
		var fpts2 := PackedVector2Array([
			Vector2(gx - 4.0, h * 0.67), Vector2(gx + 18.0, h * 0.63),
			Vector2(gx + 36.0, h * 0.72), Vector2(gx + 52.0, h * 0.68),
		])
		draw_polyline(fpts2, ThemeFactory.COL_CRIMSON, 3.0)

	# Rear Klein-Blue Power Conduits connecting Gate -> Right-side Blueprint Matrix
	for s in range(3):
		var my: float = h * MUZZLE_Y_RATIOS[s]
		draw_line(Vector2(gx + 8.0, my), Vector2(size.x, my), ThemeFactory.COL_KLEIN, 2.4)
		draw_rect(Rect2(size.x - 6.0, my - 4.0, 6.0, 8.0), ThemeFactory.COL_KLEIN, true)

	# ==================== 3 LARGE SCI-FI ELECTROMAGNETIC RAIL-LASER CANNONS ====================
	_draw_scifi_laser_turret(0, false)
	_draw_scifi_laser_turret(2, false)
	_draw_scifi_laser_turret(1, true) # Colossal Center Heavy Rail-Laser Cannon drawn on top!

	# Hit Flash / Repair Sweep Feedback
	if _wall_flash > 0.0:
		draw_rect(Rect2(gx - 12.0, 0.0, gw + 12.0, h), ThemeFactory.COL_CRIMSON * Color(1, 1, 1, _wall_flash * 0.85), true)
	if _wall_heal_flash > 0.0:
		var sweep_y := lerpf(h, 0.0, 1.0 - _wall_heal_flash / 0.55)
		draw_rect(Rect2(gx - 8.0, sweep_y - 24.0, gw + 8.0, 48.0), ThemeFactory.COL_TEAL * Color(1, 1, 1, _wall_heal_flash * 0.65), true)

	# Bastion faceplate, aligned with the HUD's shared damage trail.
	var plate := Rect2(gx - 9, 9, gw + 1, 60)
	draw_rect(plate, ThemeFactory.COL_PAPER_CARD)
	draw_rect(plate, ThemeFactory.COL_INK, false, 2)
	draw_rect(Rect2(plate.position, Vector2(4, 60)), slit_col)
	var font := get_theme_default_font()
	var origin := plate.position + Vector2(10, 14)
	draw_string(font, origin, "G A T E   /   01", HORIZONTAL_ALIGNMENT_LEFT, int(gw - 14), 10, ThemeFactory.COL_INK_SOFT)
	draw_string(font, origin + Vector2(0, 20), "%d / %d" % [_wall_hp, _wall_max_hp], HORIZONTAL_ALIGNMENT_LEFT, int(gw - 14), 16, ThemeFactory.COL_INK)
	_draw_meter(self, Rect2(origin + Vector2(0, 27), Vector2(gw - 18, 10)), hp_ratio, _wall_trail, slit_col)

func _draw_scifi_laser_turret(slot: int, is_heavy: bool) -> void:
	## Monumental Side-Profile Electromagnetic Rail-Laser Cannon mounted on the Fortress Gate!
	## Local coordinates: +X points RIGHT (into gate), -X points LEFT (toward oncoming enemies).
	var piv := _turret_pivot(slot)
	var ang: float = _muzzle_angle[slot]
	var recoil: float = _muzzle_recoil[slot] * (16.0 if is_heavy else 10.0)
	var pulse := 0.92 + 0.08 * sin(_anim_time * 2.1 + slot * 1.7)
	var charge: float = _muzzle_charge[slot] * pulse
	var len_tot: float = TURRET_LENGTHS[slot]
	var sc := 1.0 if is_heavy else 0.72

	# 1. Bolted Octagonal Gimbal Anchor Ring fixed on the Fortress Wall
	var base_r := 26.0 * sc
	draw_circle(piv + Vector2(6.0, 0.0), base_r + 3.0, ThemeFactory.COL_INK)
	draw_circle(piv + Vector2(6.0, 0.0), base_r, Color("d8d7d0"))
	draw_arc(piv + Vector2(6.0, 0.0), base_r * 0.62, 0.0, TAU, 20, ThemeFactory.COL_INK, 2.0)
	draw_circle(piv + Vector2(6.0, 0.0), base_r * 0.28, ThemeFactory.COL_KLEIN)

	# 2. Rotating Articulated Rail-Laser Cannon Assembly (with live hydraulic recoil slide!)
	draw_set_transform(_current_shake + piv, ang, Vector2.ONE)
	var rx := recoil # positive shifts barrel rightward (recoil kickback!)

	# Heavy Rear Armored Breech & Wedge Shroud (Paper-white ceramic plate + carbon-ink chassis)
	var shroud := PackedVector2Array([
		Vector2(20.0 * sc + rx * 0.4, -22.0 * sc),
		Vector2(-30.0 * sc + rx * 0.4, -20.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, -12.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, 14.0 * sc),
		Vector2(-28.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 22.0 * sc),
	])
	# Hard offset ink shadow behind cannon
	var shroud_sh := PackedVector2Array()
	for pt in shroud:
		shroud_sh.append(pt + Vector2(3.0, 4.0))
	draw_colored_polygon(shroud_sh, Color(0.05, 0.06, 0.08, 0.45))
	draw_colored_polygon(shroud, Color("f3f2ed"))
	# Lower dark mechanical under-chassis
	draw_colored_polygon(PackedVector2Array([
		Vector2(-46.0 * sc + rx * 0.4, 4.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 4.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(-28.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, 14.0 * sc),
	]), Color("181c24"))
	draw_polyline(shroud, ThemeFactory.COL_INK, 2.0)
	draw_line(shroud[shroud.size() - 1], shroud[0], ThemeFactory.COL_INK, 2.0)

	# Top Optical Targeting Sensor Dome (Heavy Cannon!)
	if is_heavy:
		var dome := Rect2(-22.0 + rx * 0.4, -30.0, 26.0, 10.0)
		draw_rect(dome, Color("161922"), true)
		draw_rect(Rect2(-24.0 + rx * 0.4, -28.0, 7.0, 6.0), ThemeFactory.COL_KLEIN, true)
		draw_rect(dome, ThemeFactory.COL_INK, false, 1.5)

	# Segmented Capacitor Charge Bar glowing Klein-Blue on the armored breech!
	var cap_w := 34.0 * sc
	var cap_x := -22.0 * sc + rx * 0.4
	var cap_y := -11.0 * sc
	draw_rect(Rect2(cap_x, cap_y, cap_w, 6.5 * sc), Color("161922"), true)
	draw_rect(Rect2(cap_x + 1.5, cap_y + 1.5, (cap_w - 3.0) * charge, 3.5 * sc), ThemeFactory.COL_KLEIN, true)

	for division in range(1, 5):
		var index_x := cap_x + cap_w * division / 5.0
		draw_line(Vector2(index_x, cap_y), Vector2(index_x, cap_y + 6.5 * sc), ThemeFactory.COL_INK)
	for bolt in [-1, 1]:
		draw_circle(Vector2(15 * sc + rx * 0.4, bolt * 16 * sc), 2 * sc, ThemeFactory.COL_MUTED)
	for rib in 4:
		var start := Vector2((-16 + rib * 6) * sc + rx * 0.4, 9 * sc)
		draw_line(start, start + Vector2(-3, 7) * sc, Color("87909e"), 1.5)

	# Extended Twin Parallel Electromagnetic Accelerator Rails projecting leftward!
	var rail_x0 := -34.0 * sc + rx
	var rail_x1 := -len_tot + rx
	var rail_h := 7.0 * sc
	var gap_y := 5.5 * sc

	# Glowing Klein-Blue Plasma Induction Core Channel between the twin rails!
	var core_glow := 0.55 + 0.45 * charge
	draw_rect(Rect2(rail_x1 + 6.0, -gap_y + 1.0, (rail_x0 - rail_x1) - 6.0, (gap_y - 1.0) * 2.0), Color("0d1222"), true)
	draw_line(Vector2(rail_x0, 0.0), Vector2(rail_x1 + 2.0, 0.0), ThemeFactory.COL_KLEIN * Color(1, 1, 1, core_glow), 4.2 * sc)
	draw_line(Vector2(rail_x0, 0.0), Vector2(rail_x1 + 2.0, 0.0), Color.WHITE * Color(1, 1, 1, core_glow * 0.85), 1.4 * sc)

	# Upper & Lower Heavy Accelerator Rails (Brushed off-white ceramic + carbon-ink trim)
	var upper_rail := Rect2(rail_x1, -gap_y - rail_h, rail_x0 - rail_x1, rail_h)
	var lower_rail := Rect2(rail_x1, gap_y, rail_x0 - rail_x1, rail_h)
	draw_rect(upper_rail, Color("f4f3ee"), true)
	draw_rect(upper_rail, ThemeFactory.COL_INK, false, 1.8)
	draw_rect(lower_rail, Color("d4d4ce"), true)
	draw_rect(lower_rail, ThemeFactory.COL_INK, false, 1.8)

	# 4 Electric Klein-Blue Magnetic Induction Coil Rings & Cooling Fins along the twin rails!
	var coils := 4 if is_heavy else 3
	for ci in range(coils):
		var frac := (float(ci) + 0.5) / float(coils)
		var cx := lerpf(rail_x0 - 8.0 * sc, rail_x1 + 12.0 * sc, frac)
		var cw := 6.0 * sc
		draw_rect(Rect2(cx - cw * 0.5, -gap_y - rail_h - 3.0 * sc, cw, (gap_y + rail_h + 3.0 * sc) * 2.0), Color("161922"), true)
		draw_rect(Rect2(cx - cw * 0.3, -gap_y - rail_h - 1.0 * sc, cw * 0.6, (gap_y + rail_h + 1.0 * sc) * 2.0), ThemeFactory.COL_KLEIN, true)

	# Tungsten Plasma Choke Emitter Tip (sharp beveled sci-fi muzzle prongs!)
	draw_colored_polygon(PackedVector2Array([
		Vector2(rail_x1, -gap_y - rail_h - 2.0),
		Vector2(rail_x1 - 10.0 * sc, -gap_y - 1.0),
		Vector2(rail_x1 - 4.0 * sc, -gap_y + 1.0),
		Vector2(rail_x1, -gap_y),
	]), ThemeFactory.COL_INK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(rail_x1, gap_y + rail_h + 2.0),
		Vector2(rail_x1 - 10.0 * sc, gap_y + 1.0),
		Vector2(rail_x1 - 4.0 * sc, gap_y - 1.0),
		Vector2(rail_x1, gap_y),
	]), ThemeFactory.COL_INK)
	draw_circle(Vector2(rail_x1 - 2.0, 0.0), 4.0 * sc, ThemeFactory.COL_KLEIN)
	draw_circle(Vector2(rail_x1 - 2.0, 0.0), 2.0 * sc, Color.WHITE)

	draw_set_transform(_current_shake, 0.0, Vector2.ONE)

func _model_size(e: Dictionary) -> float:
	if int(e.enemy_id) == 400010:
		return 148.0
	return 94.0 if e.is_elite else 68.0

func _draw_ground_shadows() -> void:
	for uid in _enemies:
		var enemy: Dictionary = _enemies[uid]
		var airborne := int(enemy.enemy_id) in [400006, 400010]
		var ground := _enemy_screen_pos(enemy)
		var extent := _model_size(enemy)
		ground.y = size.y * 0.72 if airborne else ground.y + extent * 0.40
		draw_set_transform(_current_shake + ground, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, extent * (0.36 if airborne else 0.42), Color(ThemeFactory.COL_INK, 0.21))
		if not airborne:
			draw_circle(Vector2.ZERO, extent * 0.28, Color(ThemeFactory.COL_INK, 0.30))
	draw_set_transform(_current_shake, 0.0, Vector2.ONE)

func _draw_enemies() -> void:
	var font := get_theme_default_font()
	var sorted_uids := _enemies.keys()
	sorted_uids.sort_custom(func(a, b) -> bool:
		return float(_enemies[a]["y_lane"]) < float(_enemies[b]["y_lane"])
	)
	for uid in sorted_uids:
		var e: Dictionary = _enemies[uid]
		var eid := int(e["enemy_id"])
		var base_pos := _enemy_screen_pos(e)
		var is_elite := bool(e["is_elite"])
		var is_boss := (eid == 400010)
		var is_flying := (eid in [400006, 400010])
		var slow := int(e.get("slow_milli", 0))
		var flash := float(e.get("hit_flash", 0.0))

		var model_sz := _model_size(e)
		var speed_fac := clampf(float(int(e.get("speed", 40))) / 36.0, 0.7, 2.2)
		var bob := sin(_anim_time * 5.2 * speed_fac + float(e.get("phase", 0.0))) * (6.5 if is_flying else 2.8)
		var pos := base_pos + Vector2(0.0, bob)

		var tex: Texture2D = _enemy_textures.get(eid, null)
		var dst := Rect2(pos - Vector2(model_sz * 0.5, model_sz * 0.54), Vector2(model_sz, model_sz))
		if tex != null:
			var tint := Color.WHITE
			if flash > 0.0:
				tint = Color(0.25, 0.48, 2.6, 1.0) # crisp electric Klein-Blue laser hit flash!
			elif slow > 0:
				tint = Color(0.62, 0.78, 1.15, 1.0)
			draw_texture_rect(tex, dst, false, tint)
		else:
			draw_circle(pos, model_sz * 0.3, ThemeFactory.COL_INK)

		# Geometric Klein-Blue Frost Hex Cage when slowed
		if slow > 0:
			var r_ice := model_sz * 0.46
			var hex := PackedVector2Array()
			for k in range(7):
				var ang := float(k) * (TAU / 6.0) + _anim_time * 0.9
				hex.append(pos + Vector2(cos(ang), sin(ang)) * r_ice)
			draw_polyline(hex, ThemeFactory.COL_KLEIN * Color(1, 1, 1, 0.85), 1.8)

		_draw_enemy_meter(e, dst, is_boss, is_elite, font)

func _draw_enemy_meter(e: Dictionary, model: Rect2, boss: bool, elite: bool, font: Font) -> void:
	var width := 82.0 if boss else (58.0 if elite else 40.0)
	var height := 6.0 if elite else 4.0
	var x := maxf(17.0, roundf(model.get_center().x - width * 0.5))
	var y := roundf(model.position.y) - 11.0
	var ratio := float(e.hp) / float(e.max_hp)
	var trail := float(e.prev_hp_visual) / float(e.max_hp)
	var origin := Vector2(x, y)
	var ink := ThemeFactory.COL_INK
	var paper := ThemeFactory.COL_PAPER_CARD
	var fill := ThemeFactory.COL_CRIMSON if elite else ThemeFactory.COL_KLEIN
	# Sloped endcaps carry the outline outside the actual hit-point scale.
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
	if elite and not boss:
		var tag := Rect2(x - 9, y - 20, width + 18, 16)
		draw_rect(tag, ink)
		draw_string(font, tag.position + Vector2(0, 12), _enemy_defs[int(e.enemy_id)].name, HORIZONTAL_ALIGNMENT_CENTER, int(tag.size.x), 11, paper)

func _draw_boss_banner(boss: Dictionary, font: Font) -> void:
	var w := minf(448, size.x * 0.64)
	var banner := Rect2(roundf((size.x * GATE_FACE_RATIO - w) * 0.5), 13, w, 58)
	var origin := banner.position
	var ink := ThemeFactory.COL_INK
	var red := ThemeFactory.COL_CRIMSON
	draw_rect(Rect2(origin + Vector2(4, 4), banner.size), ink)
	draw_rect(banner, ThemeFactory.COL_PAPER_CARD)
	draw_rect(banner, ink, false, 2)
	draw_rect(Rect2(origin, Vector2(76, 58)), red)
	draw_string(font, origin + Vector2(10, 24), "B O S S", HORIZONTAL_ALIGNMENT_LEFT, 62, 14, Color.WHITE)
	draw_string(font, origin + Vector2(10, 43), "400010", HORIZONTAL_ALIGNMENT_LEFT, 60, 12, Color.WHITE)
	draw_string(font, origin + Vector2(88, 25), _enemy_defs[400010].name, HORIZONTAL_ALIGNMENT_LEFT, 144, 17, ink)
	draw_string(font, origin + Vector2(88, 25), "%d / %d" % [boss.hp, boss.max_hp], HORIZONTAL_ALIGNMENT_RIGHT, int(w - 102), 14, red)
	_draw_meter(self, Rect2(origin + Vector2(89, 35), Vector2(w - 103, 11)),
		float(boss.hp) / float(boss.max_hp), float(boss.prev_hp_visual) / float(boss.max_hp), red)

func _draw_fx_layers() -> void:
	# 1. Lingering Post-Attack & Kill Particle Dissipation ("攻击结束后留下一段粒子消散")
	for pt in _dissipate_particles:
		var a := clampf(float(pt["ttl"]) / float(pt["max_ttl"]), 0.0, 1.0)
		var col: Color = pt["color"]
		var sz: float = float(pt["size"]) * (0.35 + 0.65 * a)
		var p: Vector2 = pt["pos"]
		var shape := str(pt["shape"])
		var c := col * Color(1, 1, 1, a * 0.94)
		if shape == "shard":
			var r: float = float(pt["rot"])
			var pts := PackedVector2Array([
				p + Vector2(cos(r), sin(r)) * sz * 1.5,
				p + Vector2(cos(r + 2.2), sin(r + 2.2)) * sz * 0.7,
				p + Vector2(cos(r + 4.3), sin(r + 4.3)) * sz * 1.1,
			])
			draw_colored_polygon(pts, c)
		elif shape == "diamond":
			var pts := PackedVector2Array([
				p + Vector2(0, -sz), p + Vector2(sz * 0.85, 0),
				p + Vector2(0, sz), p + Vector2(-sz * 0.85, 0),
			])
			draw_colored_polygon(pts, c)
		elif shape == "spark":
			var v: Vector2 = Vector2(pt["vel"]).normalized() * (sz * 2.4)
			draw_line(p - v, p + v, c, 1.8)
		elif shape == "square":
			draw_rect(Rect2(p - Vector2(sz * 0.6, sz * 0.6), Vector2(sz * 1.2, sz * 1.2)), c, true)
		else:
			draw_circle(p, sz * 0.72, c)

	# 2. Sci-Fi Muzzle Focusing Aperture Rings expanding along the laser firing axis!
	for ap in _aperture_rings:
		var a := clampf(float(ap["ttl"]) / float(ap["max_ttl"]), 0.0, 1.0)
		var p: Vector2 = ap["pos"]
		var dir: Vector2 = ap["dir"]
		var perp := Vector2(-dir.y, dir.x)
		var r: float = float(ap["radius"])
		var col: Color = ap["color"]
		# Elliptical focusing ring perpendicular to laser axis
		var pts := PackedVector2Array()
		for k in range(17):
			var ang := float(k) * (TAU / 16.0)
			pts.append(p + perp * (cos(ang) * r) + dir * (sin(ang) * r * 0.28))
		draw_polyline(pts, col * Color(1, 1, 1, a * 0.9), 2.0)

	# 3. Expanding Geometric Impact Rings
	for rg in _rings:
		var a := clampf(float(rg["ttl"]) / float(rg["max_ttl"]), 0.0, 1.0)
		var col: Color = rg["color"]
		draw_arc(rg["pos"], float(rg["radius"]), 0.0, TAU, 36, col * Color(1, 1, 1, a * 0.9), 2.2)

	# 4. Commanding Triple-Layer Sci-Fi Laser Beams (Klein-Blue sheath + crisp core + dark rim!)
	for b in _beams:
		var a := clampf(float(b["ttl"]) / float(b["max_ttl"]), 0.0, 1.0)
		var col: Color = b["color"]
		var w: float = float(b["width"])
		draw_line(b["from_pos"], b["to_pos"], col * Color(1, 1, 1, a * 0.34), w * 3.6)
		draw_line(b["from_pos"], b["to_pos"], col * Color(1, 1, 1, a * 0.92), w * 1.55)
		draw_line(b["from_pos"], b["to_pos"], Color.WHITE * Color(1, 1, 1, a), maxf(1.5, w * 0.65))

	# 5. High-Voltage Electric Klein-Blue Lightning Chains
	for ch in _chains:
		var a := clampf(float(ch["ttl"]) / float(ch["max_ttl"]), 0.0, 1.0)
		var pts: Array = ch["pts"]
		var col: Color = ch["color"]
		for k in range(pts.size() - 1):
			var p0: Vector2 = pts[k]
			var p1: Vector2 = pts[k + 1]
			var seg := PackedVector2Array([p0])
			for s in range(1, 5):
				var t := float(s) / 5.0
				var mid := p0.lerp(p1, t) + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
				seg.append(mid)
			seg.append(p1)
			draw_polyline(seg, col * Color(1, 1, 1, a * 0.85), 4.2)
			draw_polyline(seg, Color.WHITE * Color(1, 1, 1, a), 1.6)

	# 6. Crisp Kill Slashes
	for sl in _slashes:
		var a := clampf(float(sl["ttl"]) / float(sl["max_ttl"]), 0.0, 1.0)
		var p: Vector2 = sl["pos"]
		var dir := Vector2(cos(float(sl["ang"])), sin(float(sl["ang"])))
		var half := float(sl["len"]) * (0.65 + 0.55 * (1.0 - a))
		draw_line(p - dir * half, p + dir * half, Color(sl["color"]) * Color(1, 1, 1, a * 0.78), 4.6 * a)
		draw_line(p - dir * half, p + dir * half, Color.WHITE * Color(1, 1, 1, a), 1.8)

	# 7. Crisp 4-Point Cross Star-Flares
	for fl in _flares:
		var a := clampf(float(fl["ttl"]) / float(fl["max_ttl"]), 0.0, 1.0)
		var s := 0.5 + 0.5 * a
		_draw_cross_flare(fl["pos"], float(fl["rx"]) * s, float(fl["ry"]) * s, Color(fl["color"]) * Color(1, 1, 1, a))

func _draw_cross_flare(pos: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), col * Color(1, 1, 1, 0.72), 3.6)
	draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), col * Color(1, 1, 1, 0.72), 3.6)
	draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), Color.WHITE * Color(1, 1, 1, col.a), 1.4)
	draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), Color.WHITE * Color(1, 1, 1, col.a), 1.4)
	draw_circle(pos, 3.0, Color.WHITE * Color(1, 1, 1, col.a))

func _draw_overlay_hud() -> void:
	var font := get_theme_default_font()
	if not font:
		return
	for pop in _popups:
		var a := clampf(float(pop["ttl"]) / float(pop["max_ttl"]), 0.0, 1.0)
		var col: Color = pop["color"]
		var fsz := int(round(15.0 * float(pop["scale"])))
		# Crisp paper outline halo so numbers pop cleanly over BOTH dark concrete arches & light paper!
		for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_string(font, Vector2(pop["pos"]) + off, str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, 260, fsz, Color(0.96, 0.96, 0.94, a * 0.92))
		draw_string(font, pop["pos"], str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, 260, fsz, col * Color(1, 1, 1, a))

	for uid in _enemies:
		var enemy: Dictionary = _enemies[uid]
		if int(enemy.enemy_id) == 400010 and int(enemy.hp) > 0:
			_draw_boss_banner(enemy, font)
			return

	# Reserve the upper margin for the boss banner during a boss encounter.
	var state_tag := "L I V E    /    轨道激光阵列交火中" if _in_combat else "S T A N D B Y    /    城门整备中"
	var tag_bg := ThemeFactory.COL_CRIMSON if _in_combat else ThemeFactory.COL_PAPER_CARD
	var tag_fg := ThemeFactory.COL_WHITE if _in_combat else ThemeFactory.COL_INK
	draw_rect(Rect2(14, 14, 244, 24), ThemeFactory.COL_INK, true) # hard offset print shadow
	draw_rect(Rect2(11, 11, 244, 24), tag_bg, true)
	draw_rect(Rect2(11, 11, 244, 24), ThemeFactory.COL_INK, false, 1.5)
	draw_rect(Rect2(11, 11, 5, 24), ThemeFactory.COL_INK if _in_combat else ThemeFactory.COL_KLEIN, true)
	draw_string(font, Vector2(22, 27), state_tag, HORIZONTAL_ALIGNMENT_LEFT, 216, 12, tag_fg)
	ThemeFactory.registration(self, Vector2(241, 23), tag_fg)
