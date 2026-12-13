class_name CombatStage
extends Control
## Phase 2A Abyss Corridor Auto-Combat Stage.
## Features ComfyUI painterly layered backdrops (corridor/furnace/vault), multi-archetype weapon FX
## (lightning chain, glacial frost aura, railgun laser, soul nova), wall heal/crack FX, and kill bursts.

var _enemy_defs: Dictionary = {}
var _bg_textures: Dictionary = {}
var _current_bg_theme: String = "corridor"

var _enemies: Dictionary = {}
var _beams: Array[Dictionary] = []
var _chains: Array[Dictionary] = [] # jagged lightning chain paths
var _popups: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _sparks: Array[Dictionary] = [] # hit/kill micro-particles

var _wall_hp: int = 100
var _wall_max_hp: int = 100
var _wall_flash: float = 0.0
var _wall_heal_flash: float = 0.0
var _shake_timer: float = 0.0
var _wave_banner: String = ""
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
	_popups.clear()
	_rings.clear()
	_sparks.clear()
	_wall_flash = 0.0
	_wall_heal_flash = 0.0
	_shake_timer = 0.0
	queue_redraw()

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
			var y_lane: float = 0.54 if bool(def.get("is_elite", false)) else (0.31 + float(uid % 5) * 0.11)
			_enemies[uid] = {
				"enemy_id": eid,
				"hp": int(se.get("hp", 1)),
				"max_hp": maxi(1, int(se.get("max_hp", int(def.get("max_hp", 1))))),
				"lane_pos_milli": int(se.get("lane_pos_milli", 0)),
				"speed": int(def.get("speed_milli_per_tick", 40)),
				"is_elite": bool(def.get("is_elite", false)),
				"slow_milli": int(se.get("slow_milli", 0)),
				"hit_flash": 0.0,
				"y_lane": y_lane,
			}
	for uid in _enemies.keys():
		if not alive_uids.has(uid):
			_enemies.erase(uid)
	queue_redraw()

func _spawn_sparks(origin: Vector2, col: Color, count: int) -> void:
	for _i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(35.0, 125.0)
		_sparks.append({
			"pos": origin,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"color": col,
			"ttl": randf_range(0.18, 0.36),
			"max_ttl": 0.36,
		})

func apply_events(events: Array) -> void:
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_ENEMY_SPAWNED":
				var uid: int = int(p.get("enemy_uid", 0))
				var eid: int = int(p.get("enemy_id", 0))
				var def: Dictionary = _enemy_defs.get(eid, {})
				var y_lane: float = 0.54 if bool(def.get("is_elite", false)) else (0.31 + float(uid % 5) * 0.11)
				_enemies[uid] = {
					"enemy_id": eid,
					"hp": int(p.get("hp", 1)),
					"max_hp": maxi(1, int(p.get("max_hp", 1))),
					"lane_pos_milli": int(p.get("lane_pos_milli", 0)),
					"speed": int(def.get("speed_milli_per_tick", 40)),
					"is_elite": bool(def.get("is_elite", false)),
					"slow_milli": 0,
					"hit_flash": 0.0,
					"y_lane": y_lane,
				}
			"EVT_TURRET_FIRED":
				var cell: int = int(p.get("cell", 19))
				var mid: int = int(p.get("module_id", 200201))
				var targets: Array = p.get("target_uids", [])
				var dmgs: Array = p.get("damages", [])
				var is_crit: bool = bool(p.get("is_crit", false))
				var col_idx: int = cell % 8
				var src := Vector2(size.x * clampf(0.12 + float(col_idx) * 0.11, 0.12, 0.86), size.y - 6.0)
				var chain_pts: Array[Vector2] = [src]
				for i in range(targets.size()):
					var tuid: int = int(targets[i])
					var dmg: int = int(dmgs[i]) if i < dmgs.size() else 1
					if not _enemies.has(tuid):
						continue
					var e: Dictionary = _enemies[tuid]
					e["hp"] = maxi(0, int(e["hp"]) - dmg)
					e["hit_flash"] = 0.13
					var tpos := _enemy_screen_pos(e)
					chain_pts.append(tpos)

					var bcol := Color("f0be5e")
					var width := 2.6
					match mid:
						200202: bcol = Color("ff5874"); width = 4.2
						200203: bcol = Color("7de2ff"); width = 3.0
						200204: bcol = Color("54d8ff"); width = 3.2
						200205: bcol = Color("ff6952"); width = 5.5
						200206: bcol = Color("c96bff"); width = 4.6
						_: bcol = Color("ffe788") if is_crit else Color("f0be5e")

					if mid != 200203:
						_beams.append({"from_pos": src, "to_pos": tpos, "color": bcol, "ttl": 0.18, "max_ttl": 0.18, "width": width})
					if mid in [200202, 200204, 200206]:
						_rings.append({"pos": tpos, "color": bcol, "radius": 6.0, "max_radius": 40.0, "ttl": 0.24, "max_ttl": 0.24})
					if is_crit:
						_spawn_sparks(tpos, Color("ffe37a"), 5)
					_popups.append({
						"pos": tpos + Vector2(randf_range(-12.0, 12.0), -18.0),
						"text": ("%d!" % dmg) if is_crit else str(dmg),
						"color": Color("ffe37a") if is_crit else Color("f4ede0"),
						"ttl": 0.56,
						"max_ttl": 0.56,
						"scale": 1.35 if is_crit else 1.0,
					})
				if mid == 200203 and chain_pts.size() >= 2:
					_chains.append({"pts": chain_pts, "ttl": 0.20, "max_ttl": 0.20})
			"EVT_ENEMY_KILLED":
				var kuid: int = int(p.get("enemy_uid", 0))
				if _enemies.has(kuid):
					var kpos := _enemy_screen_pos(_enemies[kuid])
					var elite_kill := bool(_enemies[kuid]["is_elite"])
					_rings.append({"pos": kpos, "color": Color("ffe07a") if elite_kill else Color("67e0a3"), "radius": 5.0, "max_radius": 48.0 if elite_kill else 28.0, "ttl": 0.30, "max_ttl": 0.30})
					_spawn_sparks(kpos, Color("ffe07a") if elite_kill else Color("67e0a3"), 10 if elite_kill else 5)
					if elite_kill:
						_shake_timer = 0.16
					_enemies.erase(kuid)
			"EVT_WALL_DAMAGED":
				var wuid: int = int(p.get("enemy_uid", 0))
				var wdmg: int = int(p.get("damage", 0))
				_wall_hp = int(p.get("wall_hp", _wall_hp))
				_wall_max_hp = maxi(1, int(p.get("wall_max_hp", _wall_max_hp)))
				_enemies.erase(wuid)
				_wall_flash = 0.28
				_shake_timer = 0.24
				_popups.append({
					"pos": Vector2(size.x * WALL_X_RATIO - 28.0, size.y * 0.45),
					"text": "-%d 城墙" % wdmg,
					"color": Color("ff5c72"),
					"ttl": 0.85,
					"max_ttl": 0.85,
					"scale": 1.25,
				})
			"EVT_WALL_HEALED":
				var amt: int = int(p.get("amount", 0))
				_wall_hp = int(p.get("wall_hp", _wall_hp))
				_wall_heal_flash = 0.40
				_popups.append({
					"pos": Vector2(size.x * WALL_X_RATIO - 34.0, size.y * 0.38),
					"text": "+%d 镇魂护墙" % amt,
					"color": Color("58f2a8"),
					"ttl": 1.0,
					"max_ttl": 1.0,
					"scale": 1.2,
				})
			"EVT_RELIC_CRACKED":
				_popups.append({
					"pos": Vector2(size.x * 0.42, size.y * 0.44),
					"text": "⚠ 易碎琉璃盏碎裂（估值折半）",
					"color": Color("ff5c72"),
					"ttl": 1.4,
					"max_ttl": 1.4,
					"scale": 1.3,
				})
			"EVT_RELIC_REFINED":
				var new_val: int = int(p.get("new_base_value", 0))
				var new_st: int = int(p.get("new_stacks", 1))
				_popups.append({
					"pos": Vector2(size.x * 0.44, size.y * 0.56),
					"text": "精炼成功 ★%d (估 %d)" % [new_st, new_val],
					"color": Color("58f2a8"),
					"ttl": 1.2,
					"max_ttl": 1.2,
					"scale": 1.3,
				})
	queue_redraw()

func _process(delta: float) -> void:
	var dirty := false
	if _wall_flash > 0.0: _wall_flash = maxf(0.0, _wall_flash - delta); dirty = true
	if _wall_heal_flash > 0.0: _wall_heal_flash = maxf(0.0, _wall_heal_flash - delta); dirty = true
	if _shake_timer > 0.0: _shake_timer = maxf(0.0, _shake_timer - delta); dirty = true
	for uid in _enemies.keys():
		var hf: float = float(_enemies[uid]["hit_flash"])
		if hf > 0.0:
			_enemies[uid]["hit_flash"] = maxf(0.0, hf - delta)
			dirty = true

	for arr in [_beams, _chains, _rings]:
		var idx := (arr as Array).size() - 1
		while idx >= 0:
			arr[idx]["ttl"] = float(arr[idx]["ttl"]) - delta
			if float(arr[idx]["ttl"]) <= 0.0:
				arr.remove_at(idx)
			dirty = true
			idx -= 1

	var si := _sparks.size() - 1
	while si >= 0:
		_sparks[si]["ttl"] = float(_sparks[si]["ttl"]) - delta
		_sparks[si]["pos"] = (_sparks[si]["pos"] as Vector2) + (_sparks[si]["vel"] as Vector2) * delta
		if float(_sparks[si]["ttl"]) <= 0.0:
			_sparks.remove_at(si)
		dirty = true
		si -= 1

	var pi := _popups.size() - 1
	while pi >= 0:
		_popups[pi]["ttl"] = float(_popups[pi]["ttl"]) - delta
		_popups[pi]["pos"] = (_popups[pi]["pos"] as Vector2) + Vector2(0.0, -34.0 * delta)
		if float(_popups[pi]["ttl"]) <= 0.0:
			_popups.remove_at(pi)
		dirty = true
		pi -= 1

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

	# ComfyUI painterly backdrop (if rendered) + dark gilded atmospheric glaze
	var bg_tex: Texture2D = _bg_textures.get(_current_bg_theme, null)
	if bg_tex:
		draw_texture_rect(bg_tex, Rect2(Vector2.ZERO, size), false, Color(0.72, 0.68, 0.78, 0.88))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.07, 0.48), true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.08, 0.82), true)
	draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("d4a24c") * Color(1, 1, 1, 0.55), false, 2.0)

	# Abyss corridor lane lines
	var lane_top := size.y * 0.24
	var lane_bot := size.y * 0.86
	draw_rect(Rect2(Vector2(size.x * 0.04, lane_top), Vector2(size.x * 0.88, lane_bot - lane_top)), Color(0.06, 0.04, 0.09, 0.42), true)
	for k in range(1, 4):
		var ly := lerpf(lane_top, lane_bot, float(k) / 4.0)
		draw_line(Vector2(size.x * 0.05, ly), Vector2(size.x * WALL_X_RATIO, ly), Color(0.83, 0.63, 0.30, 0.18), 1.0)

	# Spawn rift portal
	var portal_c := Vector2(size.x * SPAWN_X_RATIO, (lane_top + lane_bot) * 0.5) + shake
	draw_circle(portal_c, 22.0, Color(0.75, 0.16, 0.28, 0.40))
	draw_arc(portal_c, 22.0, 0.0, TAU, 28, Color("e65570"), 2.5)
	draw_circle(portal_c, 10.0, Color("ff8aa0") * Color(1, 1, 1, 0.62))

	# Defense rune barrier wall
	var wall_x := size.x * WALL_X_RATIO + shake.x
	var wall_col := Color("ff5c72") if _wall_flash > 0.0 else (Color("58f2a8") if _wall_heal_flash > 0.0 else Color("d4a24c"))
	var wall_rect := Rect2(Vector2(wall_x, lane_top - 4.0), Vector2(18.0, lane_bot - lane_top + 8.0))
	draw_rect(wall_rect, Color(0.14, 0.09, 0.16, 0.95), true)
	draw_rect(wall_rect, wall_col, false, 3.0)
	var hp_ratio := clampf(float(_wall_hp) / float(maxi(1, _wall_max_hp)), 0.0, 1.0)
	var fill_h := wall_rect.size.y * hp_ratio
	draw_rect(Rect2(Vector2(wall_x + 3.0, wall_rect.end.y - fill_h), Vector2(12.0, fill_h)), wall_col * Color(1, 1, 1, 0.78), true)

	# Weapon beams
	for b in _beams:
		var a := clampf(float(b["ttl"]) / float(b["max_ttl"]), 0.0, 1.0)
		var c: Color = b["color"]
		c.a = a * 0.95
		draw_line((b["from_pos"] as Vector2) + shake, (b["to_pos"] as Vector2) + shake, c, float(b["width"]))
		draw_line((b["from_pos"] as Vector2) + shake, (b["to_pos"] as Vector2) + shake, Color(1, 1, 1, a * 0.7), 1.3)

	# Lightning chain arcs
	for ch in _chains:
		var a := clampf(float(ch["ttl"]) / float(ch["max_ttl"]), 0.0, 1.0)
		var pts: Array = ch["pts"]
		for j in range(pts.size() - 1):
			var p1: Vector2 = (pts[j] as Vector2) + shake
			var p2: Vector2 = (pts[j + 1] as Vector2) + shake
			var mid := (p1 + p2) * 0.5 + Vector2(randf_range(-8, 8), randf_range(-8, 8))
			draw_polyline(PackedVector2Array([p1, mid, p2]), Color(0.48, 0.88, 1.0, a * 0.95), 3.2)
			draw_polyline(PackedVector2Array([p1, mid, p2]), Color(1, 1, 1, a * 0.75), 1.4)

	# Rings & sparks
	for r in _rings:
		var progress := 1.0 - clampf(float(r["ttl"]) / float(r["max_ttl"]), 0.0, 1.0)
		var rad := lerpf(float(r["radius"]), float(r["max_radius"]), progress)
		var c: Color = r["color"]
		c.a = (1.0 - progress) * 0.88
		draw_arc((r["pos"] as Vector2) + shake, rad, 0.0, TAU, 24, c, 2.5)

	for sp in _sparks:
		var sa := clampf(float(sp["ttl"]) / float(sp["max_ttl"]), 0.0, 1.0)
		var sc: Color = sp["color"]
		sc.a = sa
		draw_circle((sp["pos"] as Vector2) + shake, 2.6, sc)

	# Enemies
	for uid in _enemies.keys():
		var e: Dictionary = _enemies[uid]
		var pos := _enemy_screen_pos(e) + shake
		var is_elite: bool = bool(e["is_elite"])
		var slowed: bool = int(e.get("slow_milli", 0)) > 0
		var rad := 18.0 if is_elite else 11.5
		var base_col := Color("e6a945") if is_elite else Color("c9425a")
		if slowed:
			base_col = base_col.lerp(Color("45c8ff"), 0.52)
		if float(e["hit_flash"]) > 0.0:
			base_col = Color.WHITE
		if is_elite:
			draw_arc(pos, rad + 5.0, 0.0, TAU, 24, Color("f5cf78") * Color(1, 1, 1, 0.82), 2.2)
		if slowed:
			draw_arc(pos, rad + 2.5, 0.0, TAU, 16, Color("6ae6ff"), 2.0)

		var pts := PackedVector2Array([
			pos + Vector2(0, -rad),
			pos + Vector2(rad * 1.15, 0),
			pos + Vector2(0, rad),
			pos + Vector2(-rad * 1.15, 0),
		])
		draw_colored_polygon(pts, base_col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("ffe6a8"), 1.6)

		var bw := 40.0 if is_elite else 24.0
		var bh := 4.5
		var br := clampf(float(e["hp"]) / float(maxi(1, int(e["max_hp"]))), 0.0, 1.0)
		var bar_pos := pos + Vector2(-bw * 0.5, -rad - 9.0)
		draw_rect(Rect2(bar_pos, Vector2(bw, bh)), Color(0.08, 0.06, 0.10, 0.92), true)
		draw_rect(Rect2(bar_pos, Vector2(bw * br, bh)), Color("ff5c72") if not is_elite else Color("f5cf78"), true)

	# Header & Popups
	var font := get_theme_default_font()
	if font:
		var state_txt := ("%s  |  深渊接战" % _wave_banner) if _in_combat else ("%s  |  整备中：调整阵眼或撤离" % _wave_banner)
		draw_string(font, Vector2(14, 24), state_txt, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 16, Color("f5cf78"))
		draw_string(font, Vector2(wall_x - 42.0, lane_top - 8.0), "城墙 %d" % _wall_hp, HORIZONTAL_ALIGNMENT_LEFT, 96, 14, wall_col)

		for pop in _popups:
			var pa := clampf(float(pop["ttl"]) / float(pop["max_ttl"]), 0.0, 1.0)
			var pc: Color = pop["color"]
			pc.a = pa
			var fs := int(round(16.0 * float(pop["scale"])))
			draw_string(font, (pop["pos"] as Vector2) + shake, str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, pc)
