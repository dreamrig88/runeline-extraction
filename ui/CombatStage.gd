class_name CombatStage
extends Control
## Point · Line · Plane (点·线·面) Monumental Battlefield Stage.
## Features:
## - 16:9 dark monochrome megastructure backdrops + drifting ambient ash motes
## - 10 distinct mechanical-ink SVG enemy models with depth sorting, stride/hover animation & frost cages
## - Multi-layered architectural Fortress Bulkhead Gate flush against the Behind-Gate Blueprint Sanctum,
##   complete with mounted turret muzzles, recoil, fractures, emergency slits & repair sweep FX
## - Post-attack trajectory particle dissipation ("攻击结束后留下一段粒子消散"), 4-point cross star-flares,
##   and enemy shatter ink-shards.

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
var _dissipate_particles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _ambient_motes: Array[Dictionary] = []

var _muzzle_recoil: Array[float] = [0.0, 0.0, 0.0]
var _wall_hp: int = 100
var _wall_max_hp: int = 100
var _wall_flash: float = 0.0
var _wall_heal_flash: float = 0.0
var _shake_timer: float = 0.0
var _current_shake: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _wave_banner: String = ""
var _in_combat: bool = false
var _lane_length_milli: int = 10000

const SPAWN_X_RATIO := 0.06
const GATE_FACE_RATIO := 0.855
const MUZZLE_Y_RATIOS: PackedFloat32Array = [0.42, 0.62, 0.80]
const MAX_PARTICLES := 360

func _ready() -> void:
	_init_ambient_motes()

func _init_ambient_motes() -> void:
	_ambient_motes.clear()
	for _i in range(34):
		_ambient_motes.append({
			"u": randf(),
			"v": randf(),
			"vx": randf_range(0.012, 0.032),
			"vy": randf_range(-0.018, -0.004),
			"r": randf_range(1.0, 2.4),
			"alpha": randf_range(0.18, 0.55),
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
	_wall_hp = wall_hp
	_wall_max_hp = maxi(1, wall_max_hp)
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
	_dissipate_particles.clear()
	_popups.clear()
	_muzzle_recoil = [0.0, 0.0, 0.0]
	_wall_flash = 0.0
	_wall_heal_flash = 0.0
	_shake_timer = 0.0
	queue_redraw()

func _pick_lane_y(eid: int, uid: int, is_elite: bool) -> float:
	# Airborne enemies hover dramatically in the mid-sky above the megastructure bridge
	if eid == 400010:
		return 0.44 # Boss Abyss Dragon looms grandly mid-air
	if eid == 400006:
		return 0.40 + float(uid % 3) * 0.07 # Floating Geometric Seraph
	if is_elite:
		return 0.72 # Heavy elites dominate the center causeway deck
	return 0.61 + float(uid % 4) * 0.075

func sync_enemies_from_snapshot(snap_enemies: Array) -> void:
	var alive_uids := {}
	for se in snap_enemies:
		var uid := int(se.get("enemy_uid", 0))
		alive_uids[uid] = true
		if _enemies.has(uid):
			_enemies[uid]["hp"] = int(se.get("hp", _enemies[uid]["hp"]))
			_enemies[uid]["lane_pos_milli"] = int(se.get("lane_pos_milli", _enemies[uid]["lane_pos_milli"]))
			_enemies[uid]["slow_milli"] = int(se.get("slow_milli", 0))
		else:
			var eid := int(se.get("enemy_id", 0))
			var def: Dictionary = _enemy_defs.get(eid, {})
			var is_el := bool(def.get("is_elite", false))
			_enemies[uid] = {
				"enemy_id": eid,
				"hp": int(se.get("hp", 1)),
				"max_hp": maxi(1, int(se.get("max_hp", int(def.get("max_hp", 1))))),
				"lane_pos_milli": int(se.get("lane_pos_milli", 0)),
				"speed": int(def.get("speed_milli_per_tick", 40)),
				"is_elite": is_el,
				"slow_milli": int(se.get("slow_milli", 0)),
				"hit_flash": 0.0,
				"y_lane": _pick_lane_y(eid, uid, is_el),
				"phase": randf_range(0.0, TAU),
			}
	for uid in _enemies.keys():
		if not alive_uids.has(uid):
			_enemies.erase(uid)
	queue_redraw()

# =========================== POST-ATTACK PARTICLE DISSIPATION ===========================

func _push_particle(p: Dictionary) -> void:
	if _dissipate_particles.size() >= MAX_PARTICLES:
		_dissipate_particles.pop_front()
	_dissipate_particles.append(p)

func _spawn_line_dissipation(p0: Vector2, p1: Vector2, col: Color, count: int, shape: String = "dot") -> void:
	## Spawns lingering particles along the attack path that drift & dissolve after the strike ends!
	var seg_dir := (p1 - p0).normalized()
	var perp := Vector2(-seg_dir.y, seg_dir.x)
	for i in range(count):
		var frac := (float(i) + randf_range(0.0, 0.9)) / float(maxi(1, count))
		var base_pos := p0.lerp(p1, frac) + perp * randf_range(-5.5, 5.5)
		var drift := Vector2(randf_range(-24.0, 18.0), randf_range(-42.0, -8.0)) + perp * randf_range(-22.0, 22.0)
		var life := randf_range(0.55, 1.05)
		_push_particle({
			"pos": base_pos,
			"vel": drift,
			"drag": randf_range(1.6, 2.8),
			"color": col.lerp(Color.WHITE, randf_range(0.15, 0.65)),
			"size": randf_range(1.6, 3.8),
			"shape": shape,
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-4.5, 4.5),
			"ttl": life,
			"max_ttl": life,
		})

func _spawn_burst_dissipation(origin: Vector2, col: Color, count: int, speed_max: float = 135.0, shape: String = "shard") -> void:
	for _i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(22.0, speed_max)
		var life := randf_range(0.45, 0.98)
		_push_particle({
			"pos": origin + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(-18.0, -24.0),
			"drag": randf_range(1.9, 3.2),
			"color": col.lerp(Color.WHITE, randf_range(0.0, 0.5)),
			"size": randf_range(2.0, 5.2),
			"shape": shape,
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-7.0, 7.0),
			"ttl": life,
			"max_ttl": life,
		})

func _spawn_flare(pos: Vector2, col: Color, rx: float, ry: float, ttl: float = 0.24) -> void:
	_flares.append({"pos": pos, "color": col, "rx": rx, "ry": ry, "ttl": ttl, "max_ttl": ttl})

# =========================== SIM EVENT APPLICATION ===========================

func _muzzle_pos_for_cell(cell: int) -> Dictionary:
	var row := int(cell / 8)
	var slot := 0 if row <= 1 else (1 if row <= 3 else 2)
	var gx := size.x * (GATE_FACE_RATIO - 0.012)
	var gy: float = size.y * MUZZLE_Y_RATIOS[slot]
	return {"slot": slot, "pos": Vector2(gx, gy)}

func apply_events(events: Array) -> void:
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_ENEMY_SPAWNED":
				var uid: int = int(p.get("enemy_uid", 0))
				var eid: int = int(p.get("enemy_id", 0))
				var def: Dictionary = _enemy_defs.get(eid, {})
				var is_el := bool(def.get("is_elite", false))
				_enemies[uid] = {
					"enemy_id": eid,
					"hp": int(p.get("hp", 1)),
					"max_hp": maxi(1, int(p.get("max_hp", 1))),
					"lane_pos_milli": int(p.get("lane_pos_milli", 0)),
					"speed": int(def.get("speed_milli_per_tick", 40)),
					"is_elite": is_el,
					"slow_milli": 0,
					"hit_flash": 0.0,
					"y_lane": _pick_lane_y(eid, uid, is_el),
					"phase": randf_range(0.0, TAU),
				}
			"EVT_TURRET_FIRED":
				var cell: int = int(p.get("cell", 19))
				var mid: int = int(p.get("module_id", 200201))
				var targets: Array = p.get("target_uids", [])
				var dmgs: Array = p.get("damages", [])
				var is_crit: bool = bool(p.get("is_crit", false))
				var mz := _muzzle_pos_for_cell(cell)
				var slot: int = mz["slot"]
				var src: Vector2 = mz["pos"]
				_muzzle_recoil[slot] = 1.0
				var chain_pts: Array[Vector2] = [src]

				var bcol := Color("eef3f9")
				var width := 2.0
				var shape := "dot"
				match mid:
					200202:
						bcol = Color("ffffff"); width = 3.2; shape = "diamond"
					200203:
						bcol = Color("a6d8f8"); width = 2.4; shape = "spark"
					200204:
						bcol = Color("94cef5"); width = 2.6; shape = "diamond"
					200205:
						bcol = Color("ff4757"); width = 3.6; shape = "shard"
					200206:
						bcol = Color("e03e4d"); width = 4.0; shape = "shard"
					_:
						bcol = Color("ff5866") if is_crit else Color("e8eef7")
						width = 2.6 if is_crit else 1.8

				_spawn_flare(src, bcol, 24.0 if is_crit else 16.0, 14.0, 0.16)

				for i in range(targets.size()):
					var tuid: int = int(targets[i])
					var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
					if not _enemies.has(tuid):
						continue
					var e: Dictionary = _enemies[tuid]
					e["hp"] = maxi(0, int(e["hp"]) - dmg)
					e["hit_flash"] = 0.14
					var tpos := _enemy_screen_pos(e)
					chain_pts.append(tpos)

					if mid != 200203:
						_beams.append({
							"from_pos": src,
							"to_pos": tpos,
							"color": bcol,
							"ttl": 0.16,
							"max_ttl": 0.16,
							"width": width,
							"shape": shape,
							"dissipated": false,
						})
					# Iconic Point-Line-Plane impact cross flare + immediate impact dust
					_spawn_flare(tpos, Color("ff4d5e") if is_crit else bcol, 32.0 if is_crit else 20.0, 26.0 if is_crit else 16.0, 0.24 if is_crit else 0.18)
					if mid in [200202, 200204, 200206]:
						_rings.append({"pos": tpos, "color": bcol, "radius": 6.0, "max_radius": 48.0, "ttl": 0.26, "max_ttl": 0.26})
					_spawn_burst_dissipation(tpos, Color("ff4d5e") if is_crit else bcol, 10 if is_crit else 5, 115.0 if is_crit else 75.0, shape)
					_popups.append({
						"pos": tpos + Vector2(randf_range(-14.0, 14.0), -28.0),
						"text": ("%d!" % dmg) if is_crit else str(dmg),
						"color": ThemeFactory.COL_CRIMSON if is_crit else ThemeFactory.COL_WHITE,
						"ttl": 0.58,
						"max_ttl": 0.58,
						"scale": 1.32 if is_crit else 1.0,
					})
				if mid == 200203 and chain_pts.size() >= 2:
					_chains.append({"pts": chain_pts, "color": bcol, "ttl": 0.18, "max_ttl": 0.18, "dissipated": false})
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					var elite_kill := bool(_enemies[kuid]["is_elite"])
					var kcol := ThemeFactory.COL_CRIMSON if elite_kill else ThemeFactory.COL_WHITE
					_slashes.append({"pos": kpos, "len": 96.0 if elite_kill else 54.0, "ang": randf_range(-0.28, 0.28), "color": kcol, "ttl": 0.24, "max_ttl": 0.24})
					_spawn_flare(kpos, kcol, 48.0 if elite_kill else 28.0, 38.0 if elite_kill else 22.0, 0.30)
					_rings.append({"pos": kpos, "color": kcol, "radius": 6.0, "max_radius": 64.0 if elite_kill else 34.0, "ttl": 0.32, "max_ttl": 0.32})
					# Dramatic ink-shard & ash dissipation cloud on enemy death!
					_spawn_burst_dissipation(kpos, Color("dce4ef"), 22 if elite_kill else 12, 165.0 if elite_kill else 110.0, "shard")
					if elite_kill:
						_spawn_burst_dissipation(kpos, ThemeFactory.COL_CRIMSON, 10, 140.0, "dot")
						_shake_timer = 0.20
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_wall_hp = int(p.get("wall_hp", _wall_hp))
				_wall_max_hp = maxi(1, int(p.get("wall_max_hp", _wall_max_hp)))
				_enemies.erase(wuid)
				_wall_flash = 0.32
				_shake_timer = 0.26
				var ghit := Vector2(size.x * GATE_FACE_RATIO, size.y * randf_range(0.54, 0.78))
				_rings.append({"pos": ghit, "color": ThemeFactory.COL_CRIMSON, "radius": 8.0, "max_radius": 72.0, "ttl": 0.30, "max_ttl": 0.30})
				_spawn_flare(ghit, ThemeFactory.COL_CRIMSON, 42.0, 56.0, 0.26)
				_spawn_burst_dissipation(ghit, ThemeFactory.COL_CRIMSON, 18, 175.0, "shard")
				_spawn_burst_dissipation(ghit, Color.WHITE, 10, 140.0, "dot")
				_popups.append({
					"pos": Vector2(size.x * GATE_FACE_RATIO - 54.0, size.y * 0.44),
					"text": "-%d 城门受损" % wdmg,
					"color": ThemeFactory.COL_CRIMSON,
					"ttl": 0.90,
					"max_ttl": 0.90,
					"scale": 1.25,
				})
			"EVT_WALL_HEALED":
				var amt: int = int(p.get("amount", 0))
				_wall_hp = int(p.get("wall_hp", _wall_hp))
				_wall_heal_flash = 0.55
				var gpos := Vector2(size.x * GATE_FACE_RATIO, size.y * 0.58)
				_spawn_burst_dissipation(gpos, ThemeFactory.COL_JADE, 14, 95.0, "diamond")
				_popups.append({
					"pos": Vector2(size.x * GATE_FACE_RATIO - 62.0, size.y * 0.36),
					"text": "+%d 镇魂修复" % amt,
					"color": ThemeFactory.COL_JADE,
					"ttl": 1.05,
					"max_ttl": 1.05,
					"scale": 1.2,
				})
			"EVT_RELIC_CRACKED":
				_popups.append({
					"pos": Vector2(size.x * 0.44, size.y * 0.28),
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
					"pos": Vector2(size.x * 0.46, size.y * 0.36),
					"text": "精炼完成 ★%d (估 %d)" % [new_st, new_val],
					"color": ThemeFactory.COL_GOLD_BRIGHT,
					"ttl": 1.3,
					"max_ttl": 1.3,
					"scale": 1.25,
				})
	queue_redraw()

# =========================== FRAME UPDATE ===========================

func _process(delta: float) -> void:
	_anim_time += delta
	for m in _ambient_motes:
		m["u"] = fposmod(float(m["u"]) + float(m["vx"]) * delta, 1.0)
		m["v"] = fposmod(float(m["v"]) + float(m["vy"]) * delta, 1.0)

	for s in range(3):
		if _muzzle_recoil[s] > 0.0:
			_muzzle_recoil[s] = maxf(0.0, _muzzle_recoil[s] - delta * 5.8)

	if _wall_flash > 0.0: _wall_flash = maxf(0.0, _wall_flash - delta)
	if _wall_heal_flash > 0.0: _wall_heal_flash = maxf(0.0, _wall_heal_flash - delta)
	if _shake_timer > 0.0: _shake_timer = maxf(0.0, _shake_timer - delta)

	for uid in _enemies:
		var e: Dictionary = _enemies[uid]
		if float(e["hit_flash"]) > 0.0:
			e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - delta)

	# Beams: trigger lingering trajectory particle dissipation as each attack beam concludes!
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["ttl"] = float(b["ttl"]) - delta
		if not bool(b["dissipated"]) and float(b["ttl"]) <= float(b["max_ttl"]) * 0.45:
			b["dissipated"] = true
			_spawn_line_dissipation(b["from_pos"], b["to_pos"], b["color"], 16, str(b["shape"]))
		if float(b["ttl"]) <= 0.0:
			_beams.remove_at(i)

	# Lightning chains: dissolve into crackling floating micro-sparks along every chain segment!
	for i in range(_chains.size() - 1, -1, -1):
		var ch: Dictionary = _chains[i]
		ch["ttl"] = float(ch["ttl"]) - delta
		if not bool(ch["dissipated"]) and float(ch["ttl"]) <= float(ch["max_ttl"]) * 0.45:
			ch["dissipated"] = true
			var pts: Array = ch["pts"]
			for k in range(pts.size() - 1):
				_spawn_line_dissipation(pts[k], pts[k + 1], ch["color"], 10, "spark")
		if float(ch["ttl"]) <= 0.0:
			_chains.remove_at(i)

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
		rg["radius"] = lerpf(6.0, float(rg["max_radius"]), 1.0 - pow(1.0 - frac, 2.0))
		if float(rg["ttl"]) <= 0.0:
			_rings.remove_at(i)

	# Aerodynamic drift & dissolution of lingering attack/kill particles
	for i in range(_dissipate_particles.size() - 1, -1, -1):
		var pt: Dictionary = _dissipate_particles[i]
		pt["ttl"] = float(pt["ttl"]) - delta
		var vel: Vector2 = pt["vel"]
		var drag: float = float(pt["drag"])
		vel = vel * maxf(0.0, 1.0 - drag * delta)
		vel += Vector2(6.0 * sin(_anim_time * 3.0 + float(i)), -14.0) * delta # gentle rising ash breeze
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

	# Structural sparks when gate is heavily damaged
	var hp_ratio := float(_wall_hp) / float(maxi(1, _wall_max_hp))
	if hp_ratio < 0.68 and randf() < delta * (4.5 if hp_ratio < 0.35 else 1.8):
		var spos := Vector2(size.x * GATE_FACE_RATIO + randf_range(-6.0, 14.0), size.y * randf_range(0.32, 0.84))
		_spawn_burst_dissipation(spos, ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else Color("dce4ef"), 2, 55.0, "dot")

	queue_redraw()

func _enemy_screen_pos(e: Dictionary) -> Vector2:
	var progress := clampf(float(int(e["lane_pos_milli"])) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	var x := lerpf(size.x * SPAWN_X_RATIO, size.x * (GATE_FACE_RATIO - 0.045), progress)
	var y := size.y * float(e["y_lane"])
	return Vector2(x, y)

# =========================== RENDERING ===========================

func _draw() -> void:
	_current_shake = Vector2.ZERO
	if _shake_timer > 0.0:
		_current_shake = Vector2(randf_range(-4.5, 4.5), randf_range(-3.0, 3.0)) * (_shake_timer / 0.26)
	draw_set_transform(_current_shake, 0.0, Vector2.ONE)

	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("07080b"), true)

	# 1. Monumental Point-Line-Plane Architectural Scene Backdrop
	var bg_tex: Texture2D = _bg_textures.get(_current_bg_theme, null)
	if bg_tex != null:
		draw_texture_rect(bg_tex, rect, false, Color(0.92, 0.94, 0.97, 0.94))

	# 2. Ambient Drifting Silver Ash Motes ("点")
	for m in _ambient_motes:
		var pos := Vector2(float(m["u"]) * size.x * GATE_FACE_RATIO, float(m["v"]) * size.y)
		draw_circle(pos, float(m["r"]), Color(0.92, 0.95, 0.99, float(m["alpha"])))

	# 3. Left Abyss Rift Portal Marker (Enemy Entry)
	_draw_rift_portal()

	# 4. Real Multi-Layered Architectural Fortress Bulkhead Gate (Right Edge!)
	_draw_fortress_gate()

	# 5. Depth-Sorted Mechanical-Ink Enemy Models
	_draw_enemies()

	# 6. Attack Beams, Lightning Chains, Kill Slashes, Rings, Cross Star-Flares & Lingering Particle Dissipation!
	_draw_fx_layers()

	# 7. Crisp Floating Damage / Status Popups & Subtle Top-Left Stage Tag
	_draw_overlay_hud()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_rift_portal() -> void:
	var px := size.x * SPAWN_X_RATIO
	var py := size.y * 0.66
	var pulse := 0.72 + 0.28 * sin(_anim_time * 2.2)
	# Vertical monochrome rift hairline + concentric fracture arcs
	draw_line(Vector2(px, size.y * 0.14), Vector2(px, size.y * 0.92), Color(0.92, 0.95, 1.0, 0.22 * pulse), 1.0)
	draw_arc(Vector2(px, py), 44.0, -PI * 0.45, PI * 0.45, 24, Color(0.88, 0.92, 0.98, 0.35 * pulse), 1.5)
	draw_arc(Vector2(px, py), 28.0, -PI * 0.42, PI * 0.42, 20, Color(0.95, 0.97, 1.0, 0.50 * pulse), 1.2)
	_draw_cross_flare(Vector2(px, py), 18.0 * pulse, 24.0 * pulse, Color(0.95, 0.97, 1.0, 0.65))

func _draw_fortress_gate() -> void:
	var gx := floorf(size.x * GATE_FACE_RATIO)
	var gw := size.x - gx
	var h := size.y
	var hp_ratio := clampf(float(_wall_hp) / float(maxi(1, _wall_max_hp)), 0.0, 1.0)

	# Heavy ground contact shadow cast leftward onto the causeway bridge
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 38.0, h * 0.64),
		Vector2(gx, h * 0.62),
		Vector2(gx, h),
		Vector2(gx - 58.0, h),
	]), Color(0.02, 0.024, 0.032, 0.68))

	# Main Brutalist Megastructure Bulkhead Body (3D architectural cross-section!)
	draw_rect(Rect2(gx, 0.0, gw, h), Color("0d1016"), true)
	# Subtle brushed metallic vertical armor plate gradient strip
	draw_rect(Rect2(gx, 0.0, gw * 0.45, h), Color("141923"), true)
	# Slanted front upper/lower monolithic bastion overhangs with top-left light bevels
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 22.0, 0.0), Vector2(gx + gw, 0.0),
		Vector2(gx + gw, h * 0.27), Vector2(gx - 5.0, h * 0.23),
	]), Color("1d2330"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 22.0, 0.0), Vector2(gx - 8.0, 0.0),
		Vector2(gx + 5.0, h * 0.23), Vector2(gx - 5.0, h * 0.23),
	]), Color("353f52"))
	# Diagonal structural truss braces inside top bastion
	draw_line(Vector2(gx + 6.0, h * 0.09), Vector2(gx + gw - 8.0, h * 0.22), Color("0a0d12"), 3.0)
	draw_line(Vector2(gx + 6.0, h * 0.22), Vector2(gx + gw - 8.0, h * 0.09), Color("4f5b70", 0.55), 1.2)

	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 5.0, h * 0.85), Vector2(gx + gw, h * 0.83),
		Vector2(gx + gw, h), Vector2(gx - 26.0, h),
	]), Color("171c26"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 5.0, h * 0.85), Vector2(gx + 5.0, h * 0.85),
		Vector2(gx - 12.0, h), Vector2(gx - 26.0, h),
	]), Color("2d3646"))

	# Deeply Recessed Blast-Door Bay (inner shadow frame creates realistic architectural depth!)
	var bay_rect := Rect2(gx + 3.0, h * 0.24, maxf(30.0, gw - 10.0), h * 0.60)
	draw_rect(bay_rect, Color("07090d"), true)
	var door_rect := Rect2(gx + 8.0, h * 0.26, maxf(24.0, gw - 18.0), h * 0.56)
	draw_rect(door_rect, Color("181e2a"), true)
	# Directional lit left-bevel face on blast door panels
	draw_rect(Rect2(door_rect.position.x, door_rect.position.y, door_rect.size.x * 0.22, door_rect.size.y), Color("262f40"), true)
	draw_rect(door_rect, Color("7f8ba1"), false, 1.5)
	# Horizontal interlocking armored blast-door seams + structural bolt rivets
	for frac: float in [0.20, 0.40, 0.60, 0.80]:
		var sy: float = door_rect.position.y + door_rect.size.y * frac
		draw_line(Vector2(door_rect.position.x, sy), Vector2(door_rect.end.x, sy), Color("090b0f"), 3.0)
		draw_line(Vector2(door_rect.position.x + 2.0, sy + 2.0), Vector2(door_rect.end.x - 2.0, sy + 2.0), Color("b8c5da", 0.45), 1.0)
		draw_circle(Vector2(door_rect.position.x + 6.0, sy - 6.0), 1.6, Color("8d9ab0"))
		draw_circle(Vector2(door_rect.end.x - 6.0, sy - 6.0), 1.6, Color("8d9ab0"))
	# Center vertical hydraulic lock shaft + ambient light spill onto adjacent armor plates
	var mid_x := door_rect.position.x + door_rect.size.x * 0.52
	var slit_col := ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else (ThemeFactory.COL_GOLD_BRIGHT if hp_ratio < 0.70 else Color("eef4fc"))
	var slit_pulse := 0.68 + 0.32 * sin(_anim_time * (7.5 if hp_ratio < 0.35 else 2.2))
	draw_rect(Rect2(mid_x - 10.0, door_rect.position.y + 4.0, 20.0, door_rect.size.y - 8.0), slit_col * Color(1, 1, 1, 0.08 * slit_pulse), true)
	draw_rect(Rect2(mid_x - 3.5, door_rect.position.y + 4.0, 7.0, door_rect.size.y - 8.0), Color("07090d"), true)
	draw_line(Vector2(mid_x, door_rect.position.y + 10.0), Vector2(mid_x, door_rect.end.y - 10.0), slit_col * Color(1, 1, 1, 0.90 * slit_pulse), 2.2)

	# Leading front titanium edge bevel highlight ("线" architectural crispness!)
	draw_line(Vector2(gx - 22.0, 0.0), Vector2(gx - 5.0, h * 0.23), Color("dce5f2", 0.85), 2.0)
	draw_line(Vector2(gx - 5.0, h * 0.23), Vector2(gx - 5.0, h * 0.85), Color("f2f6fc", 0.92), 2.2)
	draw_line(Vector2(gx - 5.0, h * 0.85), Vector2(gx - 26.0, h), Color("dce5f2", 0.85), 2.0)

	# 3 Mounted Turret Muzzle Hardpoints (where every shot physically emerges!)
	for s in range(3):
		var my: float = h * MUZZLE_Y_RATIOS[s]
		var kick := _muzzle_recoil[s] * 7.5
		var housing := Rect2(gx - 12.0 + kick * 0.4, my - 13.0, 22.0, 26.0)
		draw_rect(housing, Color("202633"), true)
		draw_rect(housing, Color("9ba7bc"), false, 1.2)
		# Twin barrel prongs pointing LEFT toward oncoming enemies
		draw_rect(Rect2(gx - 22.0 + kick, my - 6.0, 14.0, 4.0), Color("d8e1ee"), true)
		draw_rect(Rect2(gx - 22.0 + kick, my + 2.0, 14.0, 4.0), Color("909cb0"), true)
		# Power conduit socket linking RIGHTWARD into the Behind-Gate Blueprint Sanctum
		draw_line(Vector2(housing.end.x, my), Vector2(size.x, my), Color("dce6f5", 0.48), 1.5)
		draw_circle(Vector2(size.x - 3.0, my), 2.5, Color("dce6f5", 0.75))

	# Dynamic Structural Damage Fractures (< 70% & < 35% HP)
	if hp_ratio < 0.70:
		var ccol := ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else Color("06070a")
		var fpts1 := PackedVector2Array([
			Vector2(gx - 2.0, h * 0.48), Vector2(gx + 14.0, h * 0.51),
			Vector2(gx + 26.0, h * 0.47), Vector2(gx + 40.0, h * 0.53),
		])
		draw_polyline(fpts1, ccol, 2.2)
		draw_polyline(fpts1, Color("e6edf7", 0.45), 1.0)
	if hp_ratio < 0.35:
		var fpts2 := PackedVector2Array([
			Vector2(gx - 2.0, h * 0.68), Vector2(gx + 18.0, h * 0.64),
			Vector2(gx + 34.0, h * 0.72), Vector2(gx + 48.0, h * 0.69),
		])
		draw_polyline(fpts2, ThemeFactory.COL_CRIMSON, 2.5)

	# Hit Flash / Repair Sweep Feedback
	if _wall_flash > 0.0:
		draw_rect(Rect2(gx - 10.0, 0.0, gw + 10.0, h), ThemeFactory.COL_CRIMSON * Color(1, 1, 1, _wall_flash * 1.1), true)
	if _wall_heal_flash > 0.0:
		var sweep_y := lerpf(h, 0.0, 1.0 - _wall_heal_flash / 0.55)
		draw_rect(Rect2(gx - 6.0, sweep_y - 24.0, gw + 6.0, 48.0), ThemeFactory.COL_JADE * Color(1, 1, 1, _wall_heal_flash * 0.75), true)
		draw_line(Vector2(gx - 10.0, sweep_y), Vector2(size.x, sweep_y), Color.WHITE * Color(1, 1, 1, _wall_heal_flash * 1.4), 2.0)

	# Integrated Architectural Gate Integrity Strip at Top of Bastion
	var bar_w := maxf(46.0, gw - 16.0)
	var bar_x := gx + 8.0
	var bar_y := 18.0
	draw_rect(Rect2(bar_x, bar_y, bar_w, 7.0), Color("07080b"), true)
	draw_rect(Rect2(bar_x, bar_y, bar_w * hp_ratio, 7.0), slit_col, true)
	draw_rect(Rect2(bar_x, bar_y, bar_w, 7.0), Color("8b96a8"), false, 1.0)
	var font := get_theme_default_font()
	if font:
		draw_string(font, Vector2(bar_x, bar_y + 22.0), "GATE %d%%" % int(round(hp_ratio * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, int(bar_w + 16), 11, ThemeFactory.COL_TEXT)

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

		# Distinct model sizing per archetype (Boss monumental, Elite imposing, Regular razor-clear!)
		var model_sz := 148.0 if is_boss else (94.0 if is_elite else 68.0)
		var speed_fac := clampf(float(int(e.get("speed", 40))) / 36.0, 0.7, 2.2)
		var bob := sin(_anim_time * 5.2 * speed_fac + float(e.get("phase", 0.0))) * (6.5 if is_flying else 2.8)
		var pos := base_pos + Vector2(0.0, bob)

		# Subtle rim-light mist halo behind dark silhouette so every enemy reads unmistakably on dark steel!
		var rim_col := ThemeFactory.COL_CRIMSON if (is_boss or is_elite) else Color("dce6f5")
		draw_circle(pos, model_sz * 0.36, rim_col * Color(1, 1, 1, 0.10 if is_boss else 0.07))

		# Grounded shadow cast on causeway deck
		var shadow_y := (size.y * 0.70) if is_flying else (base_pos.y + model_sz * 0.40)
		var shadow_rx := model_sz * (0.36 if is_flying else 0.42)
		var shadow_ry := model_sz * 0.11
		draw_set_transform(_current_shake + Vector2(base_pos.x, shadow_y), 0.0, Vector2(1.0, shadow_ry / maxf(1.0, shadow_rx)))
		draw_circle(Vector2.ZERO, shadow_rx, Color(0.01, 0.012, 0.018, 0.48 if is_flying else 0.65))
		draw_set_transform(_current_shake, 0.0, Vector2.ONE)

		# Draw bespoke mechanical-ink SVG enemy model!
		var tex: Texture2D = _enemy_textures.get(eid, null)
		var dst := Rect2(pos - Vector2(model_sz * 0.5, model_sz * 0.54), Vector2(model_sz, model_sz))
		if tex != null:
			var tint := Color(1.0, 1.0, 1.0, 1.0)
			if flash > 0.0:
				tint = Color(2.4, 2.4, 2.6, 1.0) # crisp white hit flash!
			elif slow > 0:
				tint = Color(0.76, 0.90, 1.05, 1.0)
			draw_texture_rect(tex, dst, false, tint)
		else:
			draw_circle(pos, model_sz * 0.3, Color.WHITE)

		# Geometric Frost Cage when slowed ("线" crystal aura)
		if slow > 0:
			var r_ice := model_sz * 0.46
			var hex := PackedVector2Array()
			for k in range(7):
				var ang := float(k) * (TAU / 6.0) + _anim_time * 0.9
				hex.append(pos + Vector2(cos(ang), sin(ang)) * r_ice)
			draw_polyline(hex, ThemeFactory.COL_CYAN * Color(1, 1, 1, 0.75), 1.4)

		# Razor-crisp Architectural Tactical HP Bar above enemy
		var hp_ratio := clampf(float(int(e["hp"])) / float(maxi(1, int(e["max_hp"]))), 0.0, 1.0)
		var bw := 78.0 if is_boss else (48.0 if is_elite else 34.0)
		var bh := 5.0 if is_boss else 3.5
		var bx := pos.x - bw * 0.5
		var by := dst.position.y - 8.0
		draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, bh + 2.0), Color("07080b", 0.90), true)
		var hp_col := ThemeFactory.COL_CRIMSON if (is_boss or is_elite) else Color("eef3f9")
		draw_rect(Rect2(bx, by, bw * hp_ratio, bh), hp_col, true)
		if font and (is_boss or is_elite):
			var def: Dictionary = _enemy_defs.get(eid, {})
			var nm := str(def.get("name", "精英"))
			draw_string(font, Vector2(bx - 16.0, by - 4.0), nm, HORIZONTAL_ALIGNMENT_CENTER, int(bw + 32.0), 11, ThemeFactory.COL_CRIMSON if is_boss else ThemeFactory.COL_GOLD_BRIGHT)

func _draw_fx_layers() -> void:
	# 1. Lingering Post-Attack & Kill Particle Dissipation ("攻击结束后留下一段粒子消散")
	for pt in _dissipate_particles:
		var a := clampf(float(pt["ttl"]) / float(pt["max_ttl"]), 0.0, 1.0)
		var col: Color = pt["color"]
		var sz: float = float(pt["size"]) * (0.35 + 0.65 * a)
		var p: Vector2 = pt["pos"]
		var shape := str(pt["shape"])
		var c := col * Color(1, 1, 1, a * 0.92)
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
				p + Vector2(0, -sz), p + Vector2(sz * 0.8, 0),
				p + Vector2(0, sz), p + Vector2(-sz * 0.8, 0),
			])
			draw_colored_polygon(pts, c)
		elif shape == "spark":
			var v: Vector2 = Vector2(pt["vel"]).normalized() * (sz * 2.2)
			draw_line(p - v, p + v, c, 1.4)
		else:
			draw_circle(p, sz * 0.72, c)

	# 2. Expanding Geometric Shockwave Rings
	for rg in _rings:
		var a := clampf(float(rg["ttl"]) / float(rg["max_ttl"]), 0.0, 1.0)
		var col: Color = rg["color"]
		draw_arc(rg["pos"], float(rg["radius"]), 0.0, TAU, 36, col * Color(1, 1, 1, a * 0.85), 1.8)

	# 3. Razor-Sharp Attack Beams (Outer halo + Stark White Core Line)
	for b in _beams:
		var a := clampf(float(b["ttl"]) / float(b["max_ttl"]), 0.0, 1.0)
		var col: Color = b["color"]
		var w: float = float(b["width"])
		draw_line(b["from_pos"], b["to_pos"], col * Color(1, 1, 1, a * 0.38), w * 2.4)
		draw_line(b["from_pos"], b["to_pos"], Color.WHITE * Color(1, 1, 1, a), maxf(1.2, w * 0.65))

	# 4. Jagged Lightning Arc Chains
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
				var mid := p0.lerp(p1, t) + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
				seg.append(mid)
			seg.append(p1)
			draw_polyline(seg, col * Color(1, 1, 1, a * 0.55), 3.6)
			draw_polyline(seg, Color.WHITE * Color(1, 1, 1, a), 1.4)

	# 5. Crisp Horizontal Kill Ink-Slashes
	for sl in _slashes:
		var a := clampf(float(sl["ttl"]) / float(sl["max_ttl"]), 0.0, 1.0)
		var p: Vector2 = sl["pos"]
		var dir := Vector2(cos(float(sl["ang"])), sin(float(sl["ang"])))
		var half := float(sl["len"]) * (0.65 + 0.55 * (1.0 - a))
		draw_line(p - dir * half, p + dir * half, Color(sl["color"]) * Color(1, 1, 1, a * 0.5), 4.0 * a)
		draw_line(p - dir * half, p + dir * half, Color.WHITE * Color(1, 1, 1, a), 1.6)

	# 6. Signature 4-Point Cross Star-Flares ("点" + "线")
	for fl in _flares:
		var a := clampf(float(fl["ttl"]) / float(fl["max_ttl"]), 0.0, 1.0)
		var s := 0.5 + 0.5 * a
		_draw_cross_flare(fl["pos"], float(fl["rx"]) * s, float(fl["ry"]) * s, Color(fl["color"]) * Color(1, 1, 1, a))

func _draw_cross_flare(pos: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), col * Color(1, 1, 1, 0.45), 3.2)
	draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), col * Color(1, 1, 1, 0.45), 3.2)
	draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), Color.WHITE * Color(1, 1, 1, col.a), 1.2)
	draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), Color.WHITE * Color(1, 1, 1, col.a), 1.2)
	draw_circle(pos, 2.8, Color.WHITE * Color(1, 1, 1, col.a))

func _draw_overlay_hud() -> void:
	var font := get_theme_default_font()
	if not font:
		return
	for pop in _popups:
		var a := clampf(float(pop["ttl"]) / float(pop["max_ttl"]), 0.0, 1.0)
		var col: Color = pop["color"]
		var fsz := int(round(14.0 * float(pop["scale"])))
		draw_string(font, Vector2(pop["pos"]) + Vector2(1.0, 1.0), str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, 240, fsz, Color(0, 0, 0, a * 0.85))
		draw_string(font, pop["pos"], str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, 240, fsz, col * Color(1, 1, 1, a))

	# Clean minimal architectural tag in upper-left corner of battlefield
	var state_tag := "ENGAGING // 交战中" if _in_combat else "STANDBY // 整备待命（右侧城后排阵）"
	draw_rect(Rect2(12, 12, 260, 26), Color("07080b", 0.72), true)
	draw_rect(Rect2(12, 12, 260, 26), Color("343b49", 0.85), false, 1.0)
	draw_rect(Rect2(12, 12, 3, 26), ThemeFactory.COL_CRIMSON if _in_combat else ThemeFactory.COL_WHITE, true)
	draw_string(font, Vector2(22, 30), state_tag, HORIZONTAL_ALIGNMENT_LEFT, 246, 12, ThemeFactory.COL_WHITE if _in_combat else ThemeFactory.COL_MUTED)
