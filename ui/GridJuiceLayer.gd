class_name GridJuiceLayer
extends Control
## Tactile grid feedback overlay (M2): placement/swap spring bounce, DAG power-wave ripples,
## magnetic hover brackets, invalid-cell micro-shake, and relic refine/crack pulses.

const MAX_FX := 64

var _board: RuneGridBoard
var _springs: Dictionary = {}
var _shakes: Dictionary = {}
var _pulses: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _prev_link_sig: String = ""
var _active_link_set: Dictionary = {}
var _prev_active: Dictionary = {}
var _initialized: bool = false
var _pending_blueprint_snap: bool = false
var _last_action_cell: int = -1
var _resonance := {}
var _charge_started := 0.0
var _charges := []
var _charge_set: Dictionary = {}
var _offline := -1
var _ascending := false

func is_charged(cell: int) -> bool:
	return _charge_set.has(cell)

func sync_battle(snapshot: Dictionary) -> void:
	var next_charges: Array = snapshot.get("overload_cells", [])
	if _charges.is_empty() and not next_charges.is_empty() and _board != null:
		_charge_started = _board._link_time
	_charges = next_charges
	_charge_set.clear()
	for c in _charges:
		_charge_set[int(c)] = true
	_offline = int(snapshot.get("overload_offline_cell", -1))
	_ascending = bool(snapshot.get("extraction_active", false))

func bind_board(board: RuneGridBoard) -> void:
	_board = board
	name = "GridJuiceLayer"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)

func reset() -> void:
	_springs.clear(); _shakes.clear(); _pulses.clear(); _waves.clear()
	_prev_link_sig = ""; _active_link_set.clear(); _prev_active.clear(); _resonance.clear()
	_charges = []; _charge_set.clear(); _offline = -1; _ascending = false; _charge_started = 0.0
	_initialized = false; _pending_blueprint_snap = false; _last_action_cell = -1
	set_process(false)
	queue_redraw()

func _push_pulse(item: Dictionary) -> void:
	if _pulses.size() >= MAX_FX:
		_pulses.pop_front()
	_pulses.append(item)

func _ensure_active() -> void:
	if DisplayServer.get_name() == "headless":
		return
	set_process(true)
	queue_redraw()

func trigger_snap(cell: int, col := ThemeFactory.COL_KLEIN) -> void:
	if cell < 0:
		return
	_last_action_cell = cell
	if DisplayServer.get_name() == "headless":
		return
	_springs[cell] = {"t": 0.0, "dur": 0.22, "col": col}
	_push_pulse({"cell": cell, "t": 0.0, "dur": 0.28, "col": col, "kind": "snap"})
	_ensure_active()

func trigger_invalid(cell: int) -> void:
	if cell < 0 or DisplayServer.get_name() == "headless":
		return
	_shakes[cell] = {"t": 0.0, "dur": 0.20}
	_push_pulse({"cell": cell, "t": 0.0, "dur": 0.26, "col": ThemeFactory.COL_CRIMSON, "kind": "invalid"})
	_ensure_active()

func on_snapshot_updated(grid_map: Dictionary, links: Array) -> void:
	var parts := PackedStringArray()
	_active_link_set.clear()
	for lk in links:
		var key := "%d>%d:%s" % [int(lk.get("from_cell", -1)), int(lk.get("to_cell", -1)), str(lk.get("kind", ""))]
		parts.append(key)
		_active_link_set[key] = true
	parts.sort()
	var sig := "|".join(parts)
	if sig != _prev_link_sig:
		# A downstream edge only exists once its intermediary is powered.
		_resonance.clear()
		for link in links:
			if link.kind in ["BUFF_TURRET", "REFINE_RELIC"]:
				_resonance[link.from_cell] = ThemeFactory.COL_KLEIN
				_resonance[link.to_cell] = Color("c59630") if link.kind == "REFINE_RELIC" else ThemeFactory.COL_KLEIN

	var next_active := {}
	for c in grid_map:
		if bool((grid_map[c] as Dictionary).get("active", false)):
			next_active[int(c)] = true

	var headless := DisplayServer.get_name() == "headless"
	if _pending_blueprint_snap:
		_pending_blueprint_snap = false
		if not headless:
			for c in grid_map:
				trigger_snap(int(c), ThemeFactory.COL_KLEIN)

	if not headless and _initialized and sig != _prev_link_sig and not links.is_empty():
		_spawn_power_wave(links, grid_map)
		for c in next_active:
			if not _prev_active.has(c):
				_push_pulse({"cell": c, "t": 0.0, "dur": 0.34, "col": ThemeFactory.COL_KLEIN, "kind": "power"})
		_ensure_active()

	_initialized = true
	_prev_link_sig = sig
	_prev_active = next_active

func _spawn_power_wave(links: Array, grid_map: Dictionary) -> void:
	_waves.clear()
	if grid_map.is_empty() or links.is_empty():
		return
	var incoming := {}
	for lk in links:
		incoming[int(lk.get("to_cell", -1))] = true
	var depth := {}
	var queue: Array[int] = []
	for lk in links:
		var fc := int(lk.get("from_cell", -1))
		if not incoming.has(fc) and not depth.has(fc):
			depth[fc] = 0
			queue.append(fc)
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var d: int = int(depth[cur])
		for lk in links:
			if int(lk.get("from_cell", -1)) == cur:
				var tc := int(lk.get("to_cell", -1))
				if not depth.has(tc):
					depth[tc] = d + 1
					queue.append(tc)
	for lk in links:
		if _waves.size() >= MAX_FX:
			break
		var fc := int(lk.get("from_cell", -1))
		var tc := int(lk.get("to_cell", -1))
		var hop := int(depth.get(fc, 0))
		var kind := str(lk.get("kind", ""))
		var col := ThemeFactory.COL_OCHRE if kind == "REFINE_RELIC" else (ThemeFactory.COL_CRIMSON if kind == "CURSE_TURRET" else ThemeFactory.COL_KLEIN)
		_waves.append({
			"from": fc, "to": tc, "delay": float(hop) * 0.075,
			"t": 0.0, "dur": 0.28, "col": col, "lit": false,
		})

func apply_events(events: Array) -> void:
	var headless := DisplayServer.get_name() == "headless"
	for evt in events:
		var etype := str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_OVERLOAD_BURNOUT":
				if not headless:
					_shakes[p.cell] = {"t": 0.0, "dur": 0.29}
					_push_pulse({"cell": p.cell, "t": 0.0, "dur": 0.72, "col": ThemeFactory.COL_CRIMSON, "kind": "vent"})
					_ensure_active()
			"EVT_BLUEPRINT_APPLIED":
				# Defer snapping until on_snapshot_updated() receives the new post-blueprint cells.
				if not headless:
					_pending_blueprint_snap = true
			"EVT_RELIC_REFINED":
				if not headless:
					var c := int(p.get("cell", -1))
					if c >= 0:
						_springs[c] = {"t": 0.0, "dur": 0.26, "col": ThemeFactory.COL_OCHRE}
						_push_pulse({"cell": c, "t": 0.0, "dur": 0.52, "col": ThemeFactory.COL_OCHRE, "kind": "refine"})
						_ensure_active()
			"EVT_RELIC_CRACKED":
				if not headless:
					var c := int(p.get("cell", -1))
					if c >= 0:
						_shakes[c] = {"t": 0.0, "dur": 0.28}
						_push_pulse({"cell": c, "t": 0.0, "dur": 0.56, "col": ThemeFactory.COL_CRIMSON, "kind": "crack"})
						_ensure_active()
			"EVT_COMMAND_REJECTED":
				if not headless:
					var code := str(p.get("code", ""))
					if code in ["CELL_LOCKED", "INVALID_CELL", "RELIC_NOT_INSURABLE", "VAULT_FULL"] and _board != null:
						var target := _board._selected_cell if _board._selected_cell >= 0 else (_board._last_hover_cell if _board._last_hover_cell >= 0 else _last_action_cell)
						if target >= 0:
							trigger_invalid(target)

func cell_visual(cell: int) -> Dictionary:
	if _board == null or _board.reduced_motion:
		return {"scale": 1.0, "offset": Vector2.ZERO}
	var sc := 1.0
	var off := Vector2.ZERO
	if _springs.has(cell):
		var sp: Dictionary = _springs[cell]
		var u := clampf(float(sp["t"]) / float(sp["dur"]), 0.0, 1.0)
		sc = 1.0 - 0.15 * exp(-10.5 * u) * cos(u * PI * 2.5)
	if _charge_set.has(cell):
		off = Vector2(sin(_board._link_time * 56.0 + cell), cos(_board._link_time * 43.0)) * 0.78
	if _shakes.has(cell):
		var sh: Dictionary = _shakes[cell]
		var u := clampf(float(sh["t"]) / float(sh["dur"]), 0.0, 1.0)
		off.x = sin(u * TAU * 3.5) * 5.2 * (1.0 - u)
	return {"scale": sc, "offset": off}

func _process(delta: float) -> void:
	var changed_cell := false
	for c in _springs.keys():
		var sp: Dictionary = _springs[c]
		sp["t"] = float(sp["t"]) + delta
		changed_cell = true
		if float(sp["t"]) >= float(sp["dur"]):
			_springs.erase(c)
	for c in _shakes.keys():
		var sh: Dictionary = _shakes[c]
		sh["t"] = float(sh["t"]) + delta
		changed_cell = true
		if float(sh["t"]) >= float(sh["dur"]):
			_shakes.erase(c)
	for i in range(_pulses.size() - 1, -1, -1):
		var pl: Dictionary = _pulses[i]
		pl["t"] = float(pl["t"]) + delta
		if float(pl["t"]) >= float(pl["dur"]):
			_pulses.remove_at(i)
	for i in range(_waves.size() - 1, -1, -1):
		var wv: Dictionary = _waves[i]
		if float(wv["delay"]) > 0.0:
			wv["delay"] = float(wv["delay"]) - delta
			continue
		wv["t"] = float(wv["t"]) + delta
		if not bool(wv["lit"]) and float(wv["t"]) >= float(wv["dur"]) * 0.85:
			wv["lit"] = true
			_push_pulse({"cell": int(wv["to"]), "t": 0.0, "dur": 0.24, "col": wv["col"], "kind": "power"})
		if float(wv["t"]) >= float(wv["dur"]):
			_waves.remove_at(i)

	if changed_cell and _board != null:
		_board.queue_redraw()
	queue_redraw()
	if _springs.is_empty() and _shakes.is_empty() and _pulses.is_empty() and _waves.is_empty():
		set_process(false)

func _draw() -> void:
	if _board == null:
		return
	for wv in _waves:
		if float(wv["delay"]) > 0.0:
			continue
		var fc := int(wv["from"])
		var tc := int(wv["to"])
		if not (_board._unlocked_set.has(fc) and _board._unlocked_set.has(tc)):
			continue
		var u := clampf(float(wv["t"]) / float(wv["dur"]), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.2)
		var p1 := _board._cell_rect(fc).get_center()
		var p2 := _board._cell_rect(tc).get_center()
		var col: Color = wv["col"]
		var head_pt := p1.lerp(p2, ease_u)
		var tail_pt := p1.lerp(p2, maxf(0.0, ease_u - 0.35))
		var alpha := sin(u * PI)
		draw_line(tail_pt, head_pt, Color(col, alpha * 0.85), 4.2, true)
		draw_line(tail_pt, head_pt, Color(Color.WHITE, alpha * 0.95), 1.8, true)
		draw_circle(head_pt, 4.2 * alpha, Color(Color.WHITE, alpha))

	for pl in _pulses:
		var c := int(pl["cell"])
		if not _board._unlocked_set.has(c):
			continue
		var u := clampf(float(pl["t"]) / float(pl["dur"]), 0.0, 1.0)
		var a := 1.0 - u
		var col: Color = pl["col"]
		var kind := str(pl["kind"])
		var rect := _board._cell_rect(c)
		if kind == "vent":
			var center := rect.get_center()
			for i in 22:
				var dir := Vector2.from_angle(TAU * i / 22.0)
				var pos := center + dir * rect.size.x * (0.25 + (1.0 - a * a) * (0.35 + i % 3 * 0.1))
				draw_line(pos, pos + dir * 13 * a, Color(col, a), 4.5)
				draw_line(pos, pos + dir * 9 * a, Color(Color.WHITE, a), 2.0)
		elif kind == "crack":
			draw_rect(rect, Color(col, a * 0.30), true)
			draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), Color(col, a), 2.5)
			draw_line(Vector2(rect.end.x - 6, rect.position.y + 6), Vector2(rect.position.x + 6, rect.end.y - 6), Color(col, a * 0.8), 1.8)
		elif kind == "refine":
			draw_rect(rect.grow(u * 12.0), Color(col, a * 0.85), false, 2.2)
			draw_arc(rect.get_center(), rect.size.x * (0.28 + 0.38 * u), 0.0, TAU, 28, Color(ThemeFactory.COL_KLEIN, a * 0.8), 1.8)
		else:
			draw_rect(rect.grow(u * (7.0 if kind == "snap" else 5.0)), Color(col, a * 0.78), false, 2.0)
			draw_rect(rect, Color(col, a * (0.22 if kind == "invalid" else 0.14)), true)

## Called from the board's draw pass so a dragged icon stays above the circuits.
func draw_conduits(links: Array, preview: Array, clock: float) -> void:
	if _board == null:
		return
	var predicting := _board._last_hover_cell >= 0 and (_board._dragging or _board._bench_drag or \
		_board._selected_bench_id > 0 or (_board._selected_cell >= 0 and _board._selected_cell != _board._last_hover_cell))
	var strength := 0.45 + 0.20 * sin(clock * 4.5)
	for cell in _resonance:
		if _charge_set.has(cell):
			continue
		var frame := _board._cell_rect(cell)
		var ink: Color = _resonance[cell]
		var item: Dictionary = _board._grid_map.get(cell, {})
		if item.get("refine_stacks", 0) >= 2 or item.get("template_id") == 300008:
			var center := frame.get_center()
			for i in 4:
				var p := center + Vector2.from_angle(clock * 1.5 + i * PI / 2) * frame.size.x * 0.38
				_board.draw_circle(p, 3.5, Color("ffd266", strength))
				_board.draw_circle(p, 1.6, Color.WHITE)
		_board.draw_rect(frame.grow(-2), Color(ink, strength * 0.25), false, 7)
		_board.draw_rect(frame.grow(-2), Color(ink, strength), false, 1.6)
	if predicting:
		for link in preview:
			var lkey := "%d>%d:%s" % [int(link.from_cell), int(link.to_cell), str(link.kind)]
			var changed: bool = (not _active_link_set.has(lkey)) or (_board._last_hover_cell == int(link.from_cell) or _board._last_hover_cell == int(link.to_cell))
			_draw_conduit(link, clock, changed)
	else:
		for link in links:
			_draw_conduit(link, clock, false)

func _draw_conduit(link: Dictionary, clock: float, preview: bool) -> void:
	var fc := int(link.from_cell)
	var tc := int(link.to_cell)
	if not (_board._unlocked_set.has(fc) and _board._unlocked_set.has(tc)):
		return
	var source := _board._cell_rect(fc)
	var a := source.get_center()
	var b := _board._cell_rect(tc).get_center()
	var forward := a.direction_to(b)
	var long_reach := a.distance_to(b) > source.size.x * 1.5
	var inset := forward * (source.size.x * 0.38)
	# Run a distance-two relay beside the skipped icon, never through its centre.
	var side := forward.orthogonal() * (source.size.x * 0.49) if long_reach else Vector2.ZERO
	# Keep the bottom label legible on vertical links.
	var start := a + inset + side
	if forward.y > 0:
		start.y = source.end.y - 1
	var end := b - inset + side
	if forward.y < 0:
		end.y = b.y + source.size.y * 0.5 - 1
	if _charge_set.has(fc) and _charge_set.has(tc):
		var travel := 1.0 if _board.reduced_motion else clampf((clock - _charge_started) / 0.08 - (1 if link.kind == "BUFF_TURRET" else 0), 0.0, 1.0)
		_board.draw_line(start, end, ThemeFactory.COL_KLEIN, 3.0)
		if travel > 0.0:
			draw_current(start, start.lerp(end, travel), clock)
		return
	var gold: bool = link.kind == "REFINE_RELIC"
	var accent := Color("b68522") if gold else ThemeFactory.COL_KLEIN
	var light := Color("ffdf83") if link.kind in ["BUFF_TURRET", "REFINE_RELIC"] else Color.WHITE
	if preview:
		_board.draw_line(start, end, Color.WHITE, 5.0, true)
		_board.draw_dashed_line(start, end, accent, 2.6, 4.0)
		_board.draw_circle(end, 3.5, accent)
		return
	_board.draw_line(start, end, Color("141923"), 10.0, true)
	_board.draw_line(start, end, Color("596578", 0.72), 8.0, true)
	_board.draw_line(start, end, Color("141923"), 6.2, true)
	_board.draw_line(start, end, Color(accent, 0.24), 7.5, true)
	_board.draw_line(start, end, accent, 3.8, true)
	_board.draw_line(start, end, Color(light, 0.78), 1.3, true)
	for pin in [start, end]:
		_board.draw_circle(pin, 4.4, Color("141923"))
		_board.draw_circle(pin, 3.4, accent)
		_board.draw_circle(pin, 1.7, light)
	var t := fposmod(clock * (0.95 if long_reach else 1.35) + (fc + tc) * 0.13, 1.0)
	var pulse := start.lerp(end, t)
	_board.draw_circle(pulse, 6.0, Color(light, 0.27))
	_board.draw_line(start.lerp(end, maxf(0, t - 0.22)), pulse, light, 2.4, true)
	_board.draw_circle(pulse, 3.0, Color.WHITE)

func draw_current(a: Vector2, b: Vector2, clock: float) -> void:
	var factor := minf(1.0, float(_board._board_metrics().cell) / 72.0)
	var pulse := 0.4 if _board.reduced_motion else 0.5 + 0.5 * sin(clock * 10)
	var ball := a.lerp(b, fposmod(clock * 2.4 + a.x * 0.01 + a.y * 0.003, 1))
	_board.draw_line(a, b, Color("ffc032", 0.36), (17 + pulse * 5) * factor, true)
	_board.draw_line(a, b, Color("a4731b"), 8 * factor, true)
	_board.draw_line(a, b, Color("ffda70"), 6 * factor, true)
	_board.draw_line(a, b, Color.WHITE, 3 * factor, true)
	if _board.reduced_motion:
		return
	_board.draw_circle(ball, (8.5 + pulse * 3) * factor, Color("ffcb59", 0.60))
	_board.draw_circle(ball, 5.5 * factor, Color.WHITE)
	CombatVfxSystem.draw_cross_flare(_board, ball, 10 * factor, 10 * factor, Color("fff1b0"))

func draw_overload_overlay(clock: float) -> void:
	_draw_overload(clock)

func _draw_overload(clock: float) -> void:
	if _board == null:
		return
	for cell in _board._grid_map:
		var item: Dictionary = _board._grid_map[cell]
		var rect := _board._cell_rect(cell)
		if cell == _offline:
			var width := minf(rect.size.x - 6.0, 34.0)
			var stamp := Rect2(rect.end.x - width - 3.0, rect.position.y + 3.0, width, 16.0) if rect.size.x >= 52.0 else Rect2(rect.position.x + 2.0, rect.end.y - 16.0, rect.size.x - 4.0, 15.0)
			_board.draw_rect(rect, Color(ThemeFactory.COL_CRIMSON, 0.16))
			_board.draw_rect(rect.grow(-1.0), ThemeFactory.COL_CRIMSON, false, 2.0)
			_board.draw_rect(stamp.grow(1.0), Color.WHITE)
			_board.draw_rect(stamp, ThemeFactory.COL_CRIMSON)
			_board.draw_string(_board.get_theme_default_font(), stamp.position + Vector2(0, 12.0), "过热", HORIZONTAL_ALIGNMENT_CENTER, int(stamp.size.x), 11, Color.WHITE)
		elif _ascending and item.kind == "RELIC":
			var labeled := rect.size.x >= 58
			var center := rect.get_center() - Vector2(0, 7 if labeled else 0)
			var r := rect.size.x * (0.32 if labeled else 0.40)
			var glow := 0.65 + 0.35 * sin(clock * 7.0)
			_board.draw_circle(center, r, Color("ffd467", glow * 0.22))
			_board.draw_arc(center, r, 0, TAU, 42, Color("ffc042", glow), 5, true)
			_board.draw_arc(center, r, 0, TAU, 42, Color(Color.WHITE, glow), 2, true)
			var pt := center + Vector2.from_angle(clock * 3.0) * r
			CombatVfxSystem.draw_cross_flare(_board, pt, 8, 10, Color("ffe79f"))
		if _charge_set.has(cell):
			var delay := int(_board._module_defs.get(item.template_id, {}).get("dag_tier", 0)) * 0.075
			if not _board.reduced_motion and clock - _charge_started < delay:
				continue
			var power := 0.56 if _board.reduced_motion else 0.55 + 0.15 * sin(clock * 9.0 + cell)
			_board.draw_rect(rect.grow(-2), Color("ffc23f", power * 0.64), false, 10)
			_board.draw_rect(rect.grow(-2), Color("aa721a"), false, 4)
			_board.draw_rect(rect.grow(-2), Color.WHITE, false, 2)
			draw_corner_brackets(_board, rect.grow(-4), 10, Color("ffca5e"), 3)
			if _board.reduced_motion:
				continue
			var tip := rect.position + Vector2(rect.size.x * fposmod(clock * 1.35 + cell * 0.1, 1), 2)
			CombatVfxSystem.draw_cross_flare(_board, tip, 10, 7, Color("ffd973"))

static func draw_corner_brackets(canvas: Control, r: Rect2, arm: float, col: Color, w: float) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	canvas.draw_line(Vector2(x0, y0), Vector2(x0 + arm, y0), col, w)
	canvas.draw_line(Vector2(x0, y0), Vector2(x0, y0 + arm), col, w)
	canvas.draw_line(Vector2(x1, y0), Vector2(x1 - arm, y0), col, w)
	canvas.draw_line(Vector2(x1, y0), Vector2(x1, y0 + arm), col, w)
	canvas.draw_line(Vector2(x0, y1), Vector2(x0 + arm, y1), col, w)
	canvas.draw_line(Vector2(x0, y1), Vector2(x0, y1 - arm), col, w)
	canvas.draw_line(Vector2(x1, y1), Vector2(x1 - arm, y1), col, w)
	canvas.draw_line(Vector2(x1, y1), Vector2(x1, y1 - arm), col, w)
