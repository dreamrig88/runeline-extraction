class_name CardVfxLayer
extends RefCounted
## M7 AE 2024 Card VFX & Mechanics Visualizer for CombatStage and RuneGridBoard.
## Handles AE cast bursts, looping buff auras, ASTRAL_BUS conduits, PHANTOM_BRIDGE links,
## STASIS_SHATTER crystal bands/detonations, KILL_PULSE rings, and ASH_PROTOCOL ember rims.

const AE_CAST_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_cast_burst.png")
const AE_AURA_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_buff_aura.png")

const CAST_COLS := 6
const CAST_FRAMES := 18
const CAST_CELL := 320
const CAST_STRIDE := 324
const CAST_PAD := 2
const CAST_FPS := 30.0

const AURA_COLS := 6
const AURA_FRAMES := 24
const AURA_CELL := 192
const AURA_STRIDE := 196
const AURA_PAD := 2
const AURA_FPS := 30.0

const COL_WHITE := Color("6cb8ff")
const COL_PURPLE := Color("b896ff")
const COL_GOLD := Color("f5c451")
const COL_GOLD_CORE := Color("fff4c8")
const COL_KLEIN := Color("0e2eff")
const COL_REDLINE := Color("d12638")
const COL_CRYSTAL := Color("7be8ff")

var bursts: Array[Dictionary] = []
var kill_pulses: Array[Dictionary] = []
var turret_slot_by_cell := {}
var last_enemy_pos := {}
var heat_locked := false
var reduced_motion := false


func has_active_fx() -> bool:
	return not bursts.is_empty() or not kill_pulses.is_empty()


static func rarity_tint(rarity: String, redline := false, is_vent := false) -> Color:
	if rarity == "GOLD":
		return COL_GOLD
	if rarity == "PURPLE":
		return COL_PURPLE
	if redline:
		return COL_REDLINE
	return COL_CRYSTAL if is_vent else COL_WHITE


func clear() -> void:
	bursts.clear()
	kill_pulses.clear()
	turret_slot_by_cell.clear()
	last_enemy_pos.clear()
	heat_locked = false


func sync_snapshot(snapshot: Dictionary) -> void:
	heat_locked = bool(snapshot.get("cards_heat_locked", false))
	turret_slot_by_cell.clear()
	for item in snapshot.get("grid", []):
		if str(item.get("kind", "")) == "MODULE":
			var cell := int(item.get("cell", -1))
			var tid := int(item.get("template_id", 0))
			if tid >= 200201 and tid <= 200299:
				turret_slot_by_cell[cell] = CombatStageRenderer.turret_slot(cell, tid)


func remember_enemy_pos(uid: int, pos: Vector2) -> void:
	last_enemy_pos[uid] = pos
	prune_enemy_positions(64)


func prune_enemy_positions(max_keep: int = 48) -> void:
	while last_enemy_pos.size() > max_keep:
		var oldest: Variant = last_enemy_pos.keys()[0]
		last_enemy_pos.erase(oldest)


func spawn_cast_burst(pos: Vector2, rarity: String, redline := false, is_vent := false, scale_px := 170.0) -> void:
	if reduced_motion or DisplayServer.get_name() == "headless":
		return
	if bursts.size() >= 18:
		bursts.pop_front()
	var sz := scale_px * (1.35 if rarity == "GOLD" else (1.12 if rarity == "PURPLE" else 0.96))
	bursts.append({
		"pos": pos, "color": rarity_tint(rarity, redline, is_vent),
		"size": sz, "age": 0.0, "dur": float(CAST_FRAMES) / CAST_FPS,
		"rot": randf_range(-0.22, 0.22),
	})


func spawn_kill_pulse(origin: Vector2, targets: Array[Vector2]) -> void:
	if reduced_motion or DisplayServer.get_name() == "headless":
		return
	if kill_pulses.size() >= 12:
		kill_pulses.pop_front()
	kill_pulses.append({"origin": origin, "targets": targets, "age": 0.0, "dur": 0.34})


func step(dt: float) -> void:
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i]["age"] = float(bursts[i]["age"]) + dt
		if float(bursts[i]["age"]) >= float(bursts[i]["dur"]):
			bursts.remove_at(i)
	for i in range(kill_pulses.size() - 1, -1, -1):
		kill_pulses[i]["age"] = float(kill_pulses[i]["age"]) + dt
		if float(kill_pulses[i]["age"]) >= float(kill_pulses[i]["dur"]):
			kill_pulses.remove_at(i)


func handle_stage_event(etype: String, p: Dictionary, stage: Control, vfx: CombatVfxSystem,
		enemies: Dictionary, lane_x_fn: Callable, enemy_pos_fn: Callable, turret_piv_fn: Callable,
		hitstop_fn: Callable) -> void:
	match etype:
		"EVT_CARD_PLAYED":
			var rarity := str(p.get("rarity", "WHITE"))
			var rl := bool(p.get("redline", false))
			var is_vent := int(p.get("heat_delta_milli", 0)) < 0
			var col := rarity_tint(rarity, rl, is_vent)
			var pt := Vector2(stage.size.x * 0.42, stage.size.y * 0.56)
			var tuid := int(p.get("target_enemy_uid", 0))
			var tcell := int(p.get("target_cell", -1))
			if tuid > 0 and enemies.has(tuid):
				pt = enemy_pos_fn.call(enemies[tuid])
			elif str(p.get("target_type", "")) == "GLOBAL" and is_vent:
				pt = Vector2(lane_x_fn.call(int(p.get("target_lane_milli", 10000))), stage.size.y * 0.56)
			elif tcell >= 0 and turret_slot_by_cell.has(tcell):
				pt = turret_piv_fn.call(int(turret_slot_by_cell[tcell]))
			spawn_cast_burst(pt, rarity, rl, is_vent, 184.0)
			vfx.add_ring(pt, col, 134.0 if rarity == "GOLD" else (104.0 if rl else 78.0), 0.36, 3.0 if rarity == "GOLD" else 2.2, rarity == "GOLD" or rl)
			vfx.spawn_burst_dissipation(pt, col, 22 if rarity == "GOLD" else (15 if rl else 10), 150.0, "diamond")
			if rarity == "GOLD":
				hitstop_fn.call(0.048, 0.14)
				vfx.add_ring(pt, COL_KLEIN, 162.0, 0.44, 2.2, true)
				vfx.add_kick(Vector2(-42.0, -10.0), 4.6, 0.22)
		"EVT_CARD_SHATTER":
			var lo := int(p.get("lane_min_milli", 0))
			var hi := int(p.get("lane_max_milli", 10000))
			var mid_pt := Vector2((lane_x_fn.call(lo) + lane_x_fn.call(hi)) * 0.5, stage.size.y * 0.56)
			spawn_cast_burst(mid_pt, "GOLD", false, false, 230.0)
			vfx.add_ring(mid_pt, COL_CRYSTAL, 160.0, 0.42, 3.2, true)
			vfx.add_ring(mid_pt, COL_GOLD, 128.0, 0.36, 2.4, true)
			vfx.spawn_burst_dissipation(mid_pt, COL_CRYSTAL, 26, 200.0, "shard")
			vfx.add_kick(Vector2(54.0, -14.0), 5.8, 0.26)
			hitstop_fn.call(0.056, 0.14)
			var tuids: Array = p.get("target_uids", [])
			var dmgs: Array = p.get("damages", [])
			for i in tuids.size():
				var uid := int(tuids[i])
				var epos: Vector2 = enemy_pos_fn.call(enemies[uid]) if enemies.has(uid) else last_enemy_pos.get(uid, mid_pt)
				var dmg := int(dmgs[i]) if i < dmgs.size() else 0
				spawn_cast_burst(epos, "GOLD", false, false, 130.0)
				vfx.spawn_burst_dissipation(epos, COL_GOLD, 12, 165.0, "shard")
				if dmg > 0:
					vfx.add_popup(epos + Vector2(0, -18), "碎裂 %d" % dmg, COL_GOLD, 0.92, 1.18, true)
		"EVT_CARD_KILL_PULSE":
			var kuid := int(p.get("killed_enemy_uid", 0))
			var origin: Vector2 = last_enemy_pos.get(kuid, Vector2(stage.size.x * 0.55, stage.size.y * 0.60))
			var tpts: Array[Vector2] = []
			var tuids: Array = p.get("target_uids", [])
			var dmgs: Array = p.get("damages", [])
			for i in tuids.size():
				var uid := int(tuids[i])
				var tp: Vector2 = enemy_pos_fn.call(enemies[uid]) if enemies.has(uid) else last_enemy_pos.get(uid, origin)
				tpts.append(tp)
				vfx.spawn_burst_dissipation(tp, COL_PURPLE, 8, 120.0, "spark")
				if i < dmgs.size() and int(dmgs[i]) > 0:
					vfx.add_popup(tp + Vector2(0, -10), "共鸣 %d" % int(dmgs[i]), COL_PURPLE, 0.64, 1.0, false)
			spawn_kill_pulse(origin, tpts)
			vfx.add_ring(origin, COL_PURPLE, 118.0, 0.34, 2.6, true)
			vfx.spawn_burst_dissipation(origin, COL_PURPLE, 14, 150.0, "diamond")


static func _draw_aura_sprite(canvas: CanvasItem, center: Vector2, sz: float, col: Color, anim_time: float, fast := false) -> void:
	var spd := AURA_FPS * (1.6 if fast else 1.0)
	var frame := int(floor(fposmod(anim_time * spd, float(AURA_FRAMES))))
	var c := frame % AURA_COLS
	var r := int(floor(float(frame) / float(AURA_COLS)))
	var src := Rect2(float(c * AURA_STRIDE + AURA_PAD), float(r * AURA_STRIDE + AURA_PAD), float(AURA_CELL), float(AURA_CELL))
	canvas.draw_texture_rect_region(AE_AURA_TEX, Rect2(center - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), src, col)


func draw_stage_back(canvas: Control, active_fx: Array, lane_x_fn: Callable, anim_time: float,
		aim_band := 0, aim_lane := -1, aim_stasis := false, aim_rl := false, reduced := false) -> void:
	var t := 0.0 if (reduced or reduced_motion) else anim_time
	for fx in active_fx:
		if int(fx.get("stasis_mult_milli", 0)) > 0:
			_draw_stasis_band(canvas, int(fx.get("lane_min_milli", 0)), int(fx.get("lane_max_milli", 10000)),
				lane_x_fn, t, false, int(fx.get("stasis_mult_milli", 1400)), int(fx.get("ticks_left", 0)))
	if aim_stasis and aim_band > 0 and aim_lane >= 0:
		var lo := maxi(0, aim_lane - int(aim_band / 2))
		var hi := mini(10000, aim_lane + int(aim_band / 2))
		_draw_stasis_band(canvas, lo, hi, lane_x_fn, t, true, 1700 if aim_rl else 1400, 0)


func _draw_stasis_band(canvas: Control, lo_m: int, hi_m: int, lane_x_fn: Callable, anim_time: float,
		preview: bool, mult_milli: int, ticks_left: int) -> void:
	var xa: float = lane_x_fn.call(hi_m)
	var xb: float = lane_x_fn.call(lo_m)
	var rect := Rect2(minf(xa, xb), canvas.size.y * 0.24, maxf(24.0, absf(xb - xa)), canvas.size.y * 0.68)
	var pulse := 0.72 + 0.28 * sin(anim_time * 6.0)
	canvas.draw_rect(rect, Color(COL_CRYSTAL, 0.14 if preview else 0.22))
	canvas.draw_rect(rect, Color(COL_GOLD, (0.55 if preview else 0.88) * pulse), false, 2.0)
	canvas.draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(COL_GOLD_CORE, 0.92), 2.4)
	canvas.draw_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(COL_GOLD_CORE, 0.92), 2.4)
	var step := maxf(28.0, rect.size.x * 0.18)
	var x := rect.position.x + step * 0.5
	while x < rect.end.x - 8.0:
		var cy := rect.position.y + rect.size.y * 0.5
		canvas.draw_line(Vector2(x, rect.position.y + 4.0), Vector2(x - 10.0, cy), Color(COL_CRYSTAL, 0.42), 1.3)
		canvas.draw_line(Vector2(x - 10.0, cy), Vector2(x, rect.end.y - 4.0), Color(COL_GOLD, 0.42), 1.3)
		x += step
	var tag := ("时滞预览 ×%d%%" % int(mult_milli / 10)) if preview else ("时滞冻结 %.1fs · ×%d%%引爆" % [float(ticks_left) / 20.0, int(mult_milli / 10)])
	var font := canvas.get_theme_default_font()
	var pill := Rect2(rect.get_center().x - 74.0, rect.position.y - 18.0, 148.0, 18.0)
	canvas.draw_rect(pill, Color("0a0e17", 0.90))
	canvas.draw_rect(pill, COL_GOLD, false, 1.2)
	canvas.draw_string(font, Vector2(pill.position.x, pill.end.y - 4.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 148.0, 10, COL_GOLD_CORE)


func draw_stage_front(canvas: Control, active_fx: Array, turret_piv_fn: Callable, anim_time: float, reduced: bool, base_offset := Vector2.ZERO) -> void:
	# 1. Looping AE buff auras anchored on buffed turret slots
	var slot_best := {}
	for fx in active_fx:
		var is_gold := bool(fx.get("apex_cap", false)) or int(fx.get("heat_lock_milli", 0)) > 0
		var is_purple := int(fx.get("echo_count", 0)) > 0 or int(fx.get("kill_pulse_mult", 0)) > 0 or int(fx.get("crit_rate_milli", 0)) > 0
		var tier := 2 if is_gold else (1 if is_purple else 0)
		var fast := int(fx.get("ticks_left", 99)) <= 20
		for c in fx.get("cells", []):
			var cell := int(c)
			if turret_slot_by_cell.has(cell):
				var sl := int(turret_slot_by_cell[cell])
				var prev: Dictionary = slot_best.get(sl, {"tier": -1, "fast": false})
				if tier >= int(prev["tier"]):
					slot_best[sl] = {"tier": tier, "fast": fast}
	var sc := CombatStageRenderer.stage_scale(canvas.size)
	for sl in slot_best:
		var info: Dictionary = slot_best[sl]
		var col := COL_GOLD if int(info["tier"]) == 2 else (COL_PURPLE if int(info["tier"]) == 1 else COL_WHITE)
		var piv: Vector2 = turret_piv_fn.call(int(sl))
		var sz := (128.0 if int(sl) == 1 else 96.0) * sc
		_draw_aura_sprite(canvas, piv, sz, Color(col, 0.92), 0.0 if reduced else anim_time, bool(info["fast"]))

	# 2. AE card cast bursts
	for b in bursts:
		var p := clampf(float(b["age"]) / maxf(0.01, float(b["dur"])), 0.0, 0.999)
		var frame := mini(int(floor(p * float(CAST_FRAMES))), CAST_FRAMES - 1)
		var c := frame % CAST_COLS
		var r := int(floor(float(frame) / float(CAST_COLS)))
		var src := Rect2(float(c * CAST_STRIDE + CAST_PAD), float(r * CAST_STRIDE + CAST_PAD), float(CAST_CELL), float(CAST_CELL))
		var sz := float(b["size"])
		canvas.draw_set_transform(base_offset + Vector2(b["pos"]), float(b["rot"]), Vector2.ONE)
		canvas.draw_texture_rect_region(AE_CAST_TEX, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), src, Color(b["color"], 0.96))
		canvas.draw_set_transform(base_offset, 0.0, Vector2.ONE)

	# 3. RESONANCE_SIGIL kill pulse rings & amethyst lightning arcs
	for kp in kill_pulses:
		var a := 1.0 - clampf(float(kp["age"]) / maxf(0.01, float(kp["dur"])), 0.0, 1.0)
		var org: Vector2 = kp["origin"]
		var rad := lerpf(16.0, 112.0, 1.0 - a * a)
		canvas.draw_arc(org, rad, 0.0, TAU, 36, Color(COL_PURPLE, a * 0.92), 3.0, true)
		canvas.draw_arc(org, rad * 0.72, 0.0, TAU, 28, Color(Color.WHITE, a * 0.78), 1.4, true)
		for tp in kp["targets"]:
			var p1: Vector2 = tp
			var wobble := 0.0 if (reduced or reduced_motion) else (14.0 * sin(anim_time * 32.0))
			var mid := org.lerp(p1, 0.5) + (p1 - org).orthogonal().normalized() * wobble
			canvas.draw_polyline(PackedVector2Array([org, mid, p1]), Color(COL_PURPLE, a * 0.94), 3.4, true)
			canvas.draw_polyline(PackedVector2Array([org, mid, p1]), Color(Color.WHITE, a), 1.4, true)

	# 4. ASH_PROTOCOL golden-vermilion ember rim around combat stage
	if heat_locked:
		var pulse := 0.65 if (reduced or reduced_motion) else (0.55 + 0.45 * sin(anim_time * 7.5))
		var r := Rect2(Vector2(2.0, 2.0), canvas.size - Vector2(4.0, 4.0))
		canvas.draw_rect(r, Color(COL_REDLINE, 0.14 * pulse), false, 14.0)
		canvas.draw_rect(r, Color(COL_GOLD, 0.85 * pulse), false, 3.0)
		canvas.draw_rect(r.grow(-4.0), Color(COL_REDLINE, 0.72 * pulse), false, 1.6)


## Draws M7 card mechanics directly on RuneGridBoard: ASTRAL_BUS golden conduits,
## PHANTOM_BRIDGE 3x3 amethyst links, buffed turret AE auras, and ASH_PROTOCOL rim.
static func draw_board_fx(board: RuneGridBoard, active_fx: Array, clock: float, reduced: bool, heat_locked := false) -> void:
	for fx in active_fx:
		var tcell := int(fx.get("target_cell", -1))
		var linked: Array = fx.get("linked_cells", [])
		var cells: Array = fx.get("cells", [])
		var fast := int(fx.get("ticks_left", 99)) <= 20
		# PHANTOM_BRIDGE amethyst 3x3 field + furnace tether
		if bool(fx.get("phantom_link", false)):
			var p_alpha := 0.20 + (0.0 if reduced else 0.07 * sin(clock * 6.0))
			for c in cells:
				if board._unlocked_set.has(int(c)):
					var cr := board._cell_rect(int(c))
					board.draw_rect(cr.grow(-1.0), Color(COL_PURPLE, p_alpha), true)
					GridJuiceLayer.draw_corner_brackets(board, cr.grow(-1.0), 8.0, COL_PURPLE, 2.0)
			if tcell >= 0 and board._unlocked_set.has(tcell):
				var dst := board._cell_rect(tcell).get_center()
				for lc in linked:
					if board._unlocked_set.has(int(lc)):
						var src := board._cell_rect(int(lc)).get_center()
						_draw_energy_arc(board, src, dst, COL_PURPLE, Color("f0e4ff"), clock, reduced)
		# ASTRAL_BUS golden energy conduits converging into main turret
		elif bool(fx.get("apex_cap", false)) and not linked.is_empty() and tcell >= 0 and board._unlocked_set.has(tcell):
			var dst := board._cell_rect(tcell).get_center()
			for lc in linked:
				if board._unlocked_set.has(int(lc)):
					var lrect := board._cell_rect(int(lc))
					GridJuiceLayer.draw_corner_brackets(board, lrect.grow(-2.0), 7.0, COL_GOLD, 2.0)
					_draw_energy_arc(board, lrect.get_center(), dst, COL_GOLD, COL_GOLD_CORE, clock, reduced)
		# Single-unit turret looping AE buff aura on the board cell itself
		if tcell >= 0 and str(fx.get("scope", "")) == "SINGLE" and board._unlocked_set.has(tcell):
			var tr := board._cell_rect(tcell)
			var is_gold := bool(fx.get("apex_cap", false))
			var is_purple := int(fx.get("echo_count", 0)) > 0 or int(fx.get("kill_pulse_mult", 0)) > 0
			var col := COL_GOLD if is_gold else (COL_PURPLE if is_purple else COL_WHITE)
			_draw_aura_sprite(board, tr.get_center(), tr.size.x * 1.18, Color(col, 0.90), 0.0 if reduced else clock, fast)
	if heat_locked:
		var pulse := 0.7 if reduced else (0.55 + 0.45 * sin(clock * 7.5))
		var r := Rect2(Vector2(2.0, 2.0), board.size - Vector2(4.0, 4.0))
		board.draw_rect(r, Color(COL_GOLD, 0.75 * pulse), false, 3.0)
		board.draw_rect(r.grow(-3.0), Color(COL_REDLINE, 0.65 * pulse), false, 1.5)


static func _draw_energy_arc(board: Control, p0: Vector2, p2: Vector2, col: Color, core: Color, clock: float, reduced: bool) -> void:
	var mid := (p0 + p2) * 0.5
	var perp := (p2 - p0).orthogonal().normalized()
	var ctrl := mid + perp * minf(26.0, p0.distance_to(p2) * 0.16)
	var pts := PackedVector2Array()
	for s in 13:
		var t := float(s) / 12.0
		var u := 1.0 - t
		pts.append(u * u * p0 + 2.0 * u * t * ctrl + t * t * p2)
	board.draw_polyline(pts, Color(col, 0.34), 7.5, true)
	board.draw_polyline(pts, Color(col, 0.92), 3.0, true)
	board.draw_polyline(pts, Color(core, 0.95), 1.2, true)
	if not reduced:
		var pt := fposmod(clock * 1.85 + p0.x * 0.005, 1.0)
		var u := 1.0 - pt
		var orb := u * u * p0 + 2.0 * u * pt * ctrl + pt * pt * p2
		board.draw_circle(orb, 5.2, Color(col, 0.65))
		board.draw_circle(orb, 2.6, Color.WHITE)
