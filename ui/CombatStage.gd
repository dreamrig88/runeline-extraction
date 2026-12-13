class_name CombatStage
extends Control
## Upper-screen 2D Abyss Corridor auto-combat visualizer.
## Strictly Event-driven (zero direct coupling to sim/ internals).

var _enemy_defs: Dictionary = {}
var _enemies: Dictionary = {} # enemy_uid -> {enemy_id, hp, max_hp, lane_pos_milli, speed, is_elite, hit_flash, y_lane}
var _beams: Array[Dictionary] = [] # {from_pos, to_pos, color, ttl, max_ttl, is_splash}
var _popups: Array[Dictionary] = [] # {pos, text, color, ttl, max_ttl, scale}
var _rings: Array[Dictionary] = [] # {pos, color, radius, max_radius, ttl, max_ttl}

var _wall_hp: int = 100
var _wall_max_hp: int = 100
var _wall_flash: float = 0.0
var _shake_timer: float = 0.0
var _wave_banner: String = ""
var _wave_index: int = 1
var _in_combat: bool = false
var _lane_length_milli: int = 10000

const SPAWN_X_RATIO := 0.07
const WALL_X_RATIO := 0.89

func configure(waves_data: Dictionary, rules_data: Dictionary) -> void:
	_enemy_defs.clear()
	for e in waves_data.get("enemies", []):
		_enemy_defs[int(e["id"])] = e
	_lane_length_milli = int(rules_data.get("lane_length_milli", 10000))
	_wall_max_hp = int(rules_data.get("wall_max_hp", 100))
	_wall_hp = _wall_max_hp

func sync_header(wave_index: int, wall_hp: int, wall_max_hp: int, in_combat: bool, wave_name: String) -> void:
	_wave_index = wave_index
	_wall_hp = wall_hp
	_wall_max_hp = maxi(1, wall_max_hp)
	_in_combat = in_combat
	_wave_banner = wave_name
	if not in_combat:
		_enemies.clear()
	queue_redraw()

func reset_stage() -> void:
	_enemies.clear()
	_beams.clear()
	_popups.clear()
	_rings.clear()
	_wall_flash = 0.0
	_shake_timer = 0.0
	queue_redraw()

func advance_enemy_motion_one_tick() -> void:
	for uid in _enemies.keys():
		var e: Dictionary = _enemies[uid]
		e["lane_pos_milli"] = mini(_lane_length_milli, int(e["lane_pos_milli"]) + int(e["speed"]))

func sync_enemies_from_snapshot(snap_enemies: Array) -> void:
	var alive_uids := {}
	for se in snap_enemies:
		var uid := int(se.get("enemy_uid", 0))
		alive_uids[uid] = true
		if _enemies.has(uid):
			_enemies[uid]["hp"] = int(se.get("hp", _enemies[uid]["hp"]))
			_enemies[uid]["lane_pos_milli"] = int(se.get("lane_pos_milli", _enemies[uid]["lane_pos_milli"]))
		else:
			var eid := int(se.get("enemy_id", 0))
			var def: Dictionary = _enemy_defs.get(eid, {})
			var y_lane: float = 0.54 if bool(def.get("is_elite", false)) else (0.34 + float(uid % 5) * 0.105)
			_enemies[uid] = {
				"enemy_id": eid,
				"hp": int(se.get("hp", 1)),
				"max_hp": maxi(1, int(se.get("max_hp", int(def.get("max_hp", 1))))),
				"lane_pos_milli": int(se.get("lane_pos_milli", 0)),
				"speed": int(def.get("speed_milli_per_tick", 40)),
				"is_elite": bool(def.get("is_elite", false)),
				"hit_flash": 0.0,
				"y_lane": y_lane,
			}
	for uid in _enemies.keys():
		if not alive_uids.has(uid):
			_enemies.erase(uid)
	queue_redraw()

func apply_events(events: Array) -> void:
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_ENEMY_SPAWNED":
				var uid: int = int(p.get("enemy_uid", 0))
				var eid: int = int(p.get("enemy_id", 0))
				var def: Dictionary = _enemy_defs.get(eid, {})
				var y_lane: float = 0.34 + float(uid % 5) * 0.105
				if bool(def.get("is_elite", false)):
					y_lane = 0.54
				_enemies[uid] = {
					"enemy_id": eid,
					"hp": int(p.get("hp", 1)),
					"max_hp": maxi(1, int(p.get("max_hp", 1))),
					"lane_pos_milli": int(p.get("lane_pos_milli", 0)),
					"speed": int(def.get("speed_milli_per_tick", 40)),
					"is_elite": bool(def.get("is_elite", false)),
					"hit_flash": 0.0,
					"y_lane": y_lane,
				}
			"EVT_TURRET_FIRED":
				var cell: int = int(p.get("cell", 19))
				var mid: int = int(p.get("module_id", 200201))
				var targets: Array = p.get("target_uids", [])
				var dmgs: Array = p.get("damages", [])
				var is_crit: bool = bool(p.get("is_crit", false))
				var is_obelisk: bool = (mid == 200202)
				var col_idx: int = cell % 8
				var src := Vector2(size.x * clampf(0.18 + float(col_idx - 2) * 0.30, 0.14, 0.86), size.y - 6.0)
				for i in range(targets.size()):
					var tuid: int = int(targets[i])
					var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
					if _enemies.has(tuid):
						var e: Dictionary = _enemies[tuid]
						e["hp"] = maxi(0, int(e["hp"]) - dmg)
						e["hit_flash"] = 0.14
						var tpos := _enemy_screen_pos(e)
						var beam_col := Color("ff5874") if is_obelisk else (Color("ffe788") if is_crit else Color("f0be5e"))
						_beams.append({
							"from_pos": src,
							"to_pos": tpos,
							"color": beam_col,
							"ttl": 0.16,
							"max_ttl": 0.16,
							"is_splash": is_obelisk,
						})
						if is_obelisk:
							_rings.append({
								"pos": tpos,
								"color": Color("ff4d6d"),
								"radius": 6.0,
								"max_radius": 38.0,
								"ttl": 0.22,
								"max_ttl": 0.22,
							})
						_popups.append({
							"pos": tpos + Vector2(randf_range(-10.0, 10.0), -18.0),
							"text": ("%d!" % dmg) if is_crit else str(dmg),
							"color": Color("ffe37a") if is_crit else Color("f4ede0"),
							"ttl": 0.55,
							"max_ttl": 0.55,
							"scale": 1.32 if is_crit else 1.0,
						})
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					_rings.append({
						"pos": kpos,
						"color": Color("67e0a3"),
						"radius": 4.0,
						"max_radius": 28.0,
						"ttl": 0.26,
						"max_ttl": 0.26,
					})
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_wall_hp = int(p.get("wall_hp", _wall_hp))
				_wall_max_hp = maxi(1, int(p.get("wall_max_hp", _wall_max_hp)))
				_enemies.erase(wuid)
				_wall_flash = 0.28
				_shake_timer = 0.22
				_popups.append({
					"pos": Vector2(size.x * WALL_X_RATIO - 16.0, size.y * 0.45),
					"text": "-%d 城墙" % wdmg,
					"color": Color("ff5c72"),
					"ttl": 0.85,
					"max_ttl": 0.85,
					"scale": 1.25,
				})
			"EVT_RELIC_REFINED":
				var new_val: int = int(p.get("new_base_value", 0))
				var new_st: int = int(p.get("new_stacks", 1))
				_popups.append({
					"pos": Vector2(size.x * 0.5, size.y * 0.52),
					"text": "古玉精炼 ★%d (估值 %d)" % [new_st, new_val],
					"color": Color("58f2a8"),
					"ttl": 1.25,
					"max_ttl": 1.25,
					"scale": 1.35,
				})
	queue_redraw()

func _process(delta: float) -> void:
	var dirty := false
	if _wall_flash > 0.0:
		_wall_flash = maxf(0.0, _wall_flash - delta)
		dirty = true
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		dirty = true
	for uid in _enemies.keys():
		var hf: float = float(_enemies[uid]["hit_flash"])
		if hf > 0.0:
			_enemies[uid]["hit_flash"] = maxf(0.0, hf - delta)
			dirty = true

	var i := _beams.size() - 1
	while i >= 0:
		_beams[i]["ttl"] = float(_beams[i]["ttl"]) - delta
		if float(_beams[i]["ttl"]) <= 0.0:
			_beams.remove_at(i)
		dirty = true
		i -= 1

	i = _rings.size() - 1
	while i >= 0:
		_rings[i]["ttl"] = float(_rings[i]["ttl"]) - delta
		if float(_rings[i]["ttl"]) <= 0.0:
			_rings.remove_at(i)
		dirty = true
		i -= 1

	i = _popups.size() - 1
	while i >= 0:
		_popups[i]["ttl"] = float(_popups[i]["ttl"]) - delta
		_popups[i]["pos"] = (_popups[i]["pos"] as Vector2) + Vector2(0.0, -34.0 * delta)
		if float(_popups[i]["ttl"]) <= 0.0:
			_popups.remove_at(i)
		dirty = true
		i -= 1

	if dirty or _in_combat:
		queue_redraw()

func _enemy_screen_pos(e: Dictionary) -> Vector2:
	var ratio := clampf(float(e["lane_pos_milli"]) / float(maxi(1, _lane_length_milli)), 0.0, 1.0)
	var x := lerpf(size.x * SPAWN_X_RATIO, size.x * WALL_X_RATIO - 16.0, ratio)
	var y := size.y * float(e["y_lane"])
	return Vector2(x, y)

func _draw() -> void:
	var shake := Vector2.ZERO
	if _shake_timer > 0.0:
		shake = Vector2(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0))

	# Dark corridor frame
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.08, 0.80), true)
	draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("d4a24c") * Color(1, 1, 1, 0.45), false, 2.0)

	# Abyss corridor lane lines
	var lane_top := size.y * 0.24
	var lane_bot := size.y * 0.86
	draw_rect(Rect2(Vector2(size.x * 0.04, lane_top), Vector2(size.x * 0.88, lane_bot - lane_top)), Color(0.09, 0.06, 0.12, 0.55), true)
	for k in range(1, 4):
		var ly := lerpf(lane_top, lane_bot, float(k) / 4.0)
		draw_line(Vector2(size.x * 0.05, ly), Vector2(size.x * WALL_X_RATIO, ly), Color(0.83, 0.63, 0.30, 0.14), 1.0)

	# Spawn rift portal on left
	var portal_c := Vector2(size.x * SPAWN_X_RATIO, (lane_top + lane_bot) * 0.5) + shake
	draw_circle(portal_c, 22.0, Color(0.75, 0.16, 0.28, 0.35))
	draw_arc(portal_c, 22.0, 0.0, TAU, 28, Color("e65570"), 2.5)
	draw_circle(portal_c, 10.0, Color("ff8aa0") * Color(1, 1, 1, 0.55))

	# Defense rune barrier wall on right
	var wall_x := size.x * WALL_X_RATIO + shake.x
	var wall_col := Color("ff5c72") if _wall_flash > 0.0 else Color("d4a24c")
	var wall_rect := Rect2(Vector2(wall_x, lane_top - 4.0), Vector2(18.0, lane_bot - lane_top + 8.0))
	draw_rect(wall_rect, Color(0.16, 0.11, 0.18, 0.95), true)
	draw_rect(wall_rect, wall_col, false, 3.0)
	var hp_ratio := clampf(float(_wall_hp) / float(maxi(1, _wall_max_hp)), 0.0, 1.0)
	var fill_h := wall_rect.size.y * hp_ratio
	draw_rect(Rect2(Vector2(wall_x + 3.0, wall_rect.end.y - fill_h), Vector2(12.0, fill_h)), wall_col * Color(1, 1, 1, 0.72), true)

	# Beams
	for b in _beams:
		var a := clampf(float(b["ttl"]) / float(b["max_ttl"]), 0.0, 1.0)
		var c: Color = b["color"]
		c.a = a * 0.95
		var w := 4.5 if bool(b["is_splash"]) else 2.8
		draw_line((b["from_pos"] as Vector2) + shake, (b["to_pos"] as Vector2) + shake, c, w)
		draw_line((b["from_pos"] as Vector2) + shake, (b["to_pos"] as Vector2) + shake, Color(1, 1, 1, a * 0.65), 1.2)

	# Shockwave rings
	for r in _rings:
		var progress := 1.0 - clampf(float(r["ttl"]) / float(r["max_ttl"]), 0.0, 1.0)
		var rad := lerpf(float(r["radius"]), float(r["max_radius"]), progress)
		var c: Color = r["color"]
		c.a = (1.0 - progress) * 0.85
		draw_arc((r["pos"] as Vector2) + shake, rad, 0.0, TAU, 24, c, 2.5)

	# Enemies
	for uid in _enemies.keys():
		var e: Dictionary = _enemies[uid]
		var pos := _enemy_screen_pos(e) + shake
		var is_elite: bool = bool(e["is_elite"])
		var rad := 18.0 if is_elite else 11.5
		var base_col := Color("e6a945") if is_elite else Color("c9425a")
		if float(e["hit_flash"]) > 0.0:
			base_col = Color.WHITE
		if is_elite:
			draw_arc(pos, rad + 5.0, 0.0, TAU, 24, Color("f5cf78") * Color(1, 1, 1, 0.7), 2.0)
		# Diamond obsidian silhouette
		var pts := PackedVector2Array([
			pos + Vector2(0, -rad),
			pos + Vector2(rad * 1.15, 0),
			pos + Vector2(0, rad),
			pos + Vector2(-rad * 1.15, 0),
		])
		draw_colored_polygon(pts, base_col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("ffe6a8"), 1.6)

		# Enemy HP bar
		var bw := 38.0 if is_elite else 24.0
		var bh := 4.5
		var br := clampf(float(e["hp"]) / float(maxi(1, int(e["max_hp"]))), 0.0, 1.0)
		var bar_pos := pos + Vector2(-bw * 0.5, -rad - 9.0)
		draw_rect(Rect2(bar_pos, Vector2(bw, bh)), Color(0.08, 0.06, 0.10, 0.9), true)
		draw_rect(Rect2(bar_pos, Vector2(bw * br, bh)), Color("ff5c72") if not is_elite else Color("f5cf78"), true)

	# Header status text
	var font := get_theme_default_font()
	if font:
		var state_txt := ("%s  |  敌军逼近中" % _wave_banner) if _in_combat else ("%s  |  整备阶段：调整 3×3 黄金阵眼或撤离" % _wave_banner)
		draw_string(font, Vector2(16, 26), state_txt, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 16, Color("f5cf78"))
		draw_string(font, Vector2(wall_x - 38.0, lane_top - 8.0), "城墙 %d" % _wall_hp, HORIZONTAL_ALIGNMENT_LEFT, 90, 14, wall_col)

		for pop in _popups:
			var pa := clampf(float(pop["ttl"]) / float(pop["max_ttl"]), 0.0, 1.0)
			var pc: Color = pop["color"]
			pc.a = pa
			var fs := int(round(16.0 * float(pop["scale"])))
			draw_string(font, (pop["pos"] as Vector2) + shake, str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, pc)
