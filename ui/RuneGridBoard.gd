class_name RuneGridBoard
extends Control
## Point · Line · Plane (点·线·面) Behind-Gate Tactical Blueprint Matrix (3x3 -> 5x3 -> 7x4 -> 8x6).
## Spatially anchored behind the Fortress Gate: power conduits feed leftward directly into the bulkhead turrets.

signal preview_requested(source_kind: String, instance_id: int, from_cell: int, to_cell: int)
signal preview_cleared()
signal move_requested(from_cell: int, to_cell: int)
signal place_requested(instance_id: int, target_cell: int)
signal remove_requested(from_cell: int)
signal cell_selected(cell: int)

const DRAG_THRESHOLD := 12.0

var _unlocked_cells: Array[int] = [10, 11, 12, 18, 19, 20, 26, 27, 28]
var _unlocked_set: Dictionary = {}
var _min_col: int = 2
var _max_col: int = 4
var _min_row: int = 1
var _max_row: int = 3

var _grid_map: Dictionary = {}
var _links: Array = []
var _preview_links: Array = []
var _module_defs: Dictionary = {}
var _relic_defs: Dictionary = {}
var _icons: Dictionary = {}
var _vault_lock_tex: Texture2D

var _editable: bool = true
var _selected_cell: int = -1
var _selected_bench_id: int = -1
var _selected_bench_template: int = 0
var _selected_bench_kind: String = ""

var _dragging: bool = false
var _drag_from_cell: int = -1
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_cur_pos: Vector2 = Vector2.ZERO
var _last_hover_cell: int = -1
var _link_time: float = 0.0

func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited)

func _on_mouse_exited() -> void:
	if _last_hover_cell >= 0 or not _preview_links.is_empty():
		_last_hover_cell = -1
		_preview_links.clear()
		preview_cleared.emit()
		queue_redraw()

func configure(modules_data: Dictionary, relics_data: Dictionary) -> void:
	_module_defs.clear()
	_relic_defs.clear()
	_icons.clear()
	for m in modules_data.get("modules", []):
		var mid := int(m["id"])
		_module_defs[mid] = m
		var p := "res://assets/icons/mod_%d.svg" % mid
		if ResourceLoader.exists(p):
			_icons[mid] = load(p)
	for r in relics_data.get("relics", []):
		var rid := int(r["id"])
		_relic_defs[rid] = r
		var p := "res://assets/icons/relic_%d.svg" % rid
		if ResourceLoader.exists(p):
			_icons[rid] = load(p)
	if ResourceLoader.exists("res://assets/icons/vault_lock.svg"):
		_vault_lock_tex = load("res://assets/icons/vault_lock.svg")
	_rebuild_bounds()
	queue_redraw()

func _rebuild_bounds() -> void:
	_unlocked_set.clear()
	if _unlocked_cells.is_empty():
		_unlocked_cells = [10, 11, 12, 18, 19, 20, 26, 27, 28]
	_min_col = 7
	_max_col = 0
	_min_row = 5
	_max_row = 0
	for c in _unlocked_cells:
		_unlocked_set[c] = true
		var cx := c % 8
		var cy := int(c / 8)
		_min_col = mini(_min_col, cx)
		_max_col = maxi(_max_col, cx)
		_min_row = mini(_min_row, cy)
		_max_row = maxi(_max_row, cy)

func set_editable(can_edit: bool) -> void:
	_editable = can_edit
	if not can_edit:
		_dragging = false
		_drag_from_cell = -1
		_preview_links.clear()
		_last_hover_cell = -1
	queue_redraw()

func set_bench_selection(instance_id: int, template_id: int, kind: String) -> void:
	_selected_bench_id = instance_id
	_selected_bench_template = template_id
	_selected_bench_kind = kind
	if instance_id > 0:
		_selected_cell = -1
	_last_hover_cell = -1
	_preview_links.clear()
	preview_cleared.emit()
	queue_redraw()

func clear_selection() -> void:
	_selected_cell = -1
	_selected_bench_id = -1
	_preview_links.clear()
	_last_hover_cell = -1
	preview_cleared.emit()
	queue_redraw()

func update_from_snapshot(snapshot: Dictionary, links: Array) -> void:
	var raw_unlocked: Array = snapshot.get("unlocked_cells", [])
	if not raw_unlocked.is_empty():
		var next_cells: Array[int] = []
		for v in raw_unlocked:
			next_cells.append(int(v))
		if next_cells != _unlocked_cells:
			_unlocked_cells = next_cells
			_rebuild_bounds()

	_grid_map.clear()
	for item in snapshot.get("grid", []):
		_grid_map[int(item["cell"])] = item
	_links = links.duplicate(true)
	if _selected_cell >= 0 and not _grid_map.has(_selected_cell):
		_selected_cell = -1
	queue_redraw()

func set_preview_links(links: Array) -> void:
	_preview_links = links.duplicate(true)
	queue_redraw()

func get_icon_for_template(template_id: int) -> Texture2D:
	return _icons.get(template_id, null)

func _process(delta: float) -> void:
	if not _links.is_empty() or not _preview_links.is_empty():
		_link_time += delta
		queue_redraw()

func _board_metrics() -> Dictionary:
	var cols := maxi(1, _max_col - _min_col + 1)
	var rows := maxi(1, _max_row - _min_row + 1)
	var gap := 8.0 if cols <= 3 else (6.0 if cols <= 5 else 4.0)
	var pad_x := 22.0
	var pad_y := 16.0
	var avail_w := maxf(120.0, size.x - pad_x * 2.0)
	var avail_h := maxf(120.0, size.y - pad_y * 2.0)
	var cell_w := (avail_w - gap * float(cols - 1)) / float(cols)
	var cell_h := (avail_h - gap * float(rows - 1)) / float(rows)
	var cell_sz := floorf(clampf(minf(cell_w, cell_h), 38.0, 114.0))
	var total_w := cell_sz * float(cols) + gap * float(cols - 1)
	var total_h := cell_sz * float(rows) + gap * float(rows - 1)
	var origin := Vector2(floorf((size.x - total_w) * 0.5 + 4.0), floorf((size.y - total_h) * 0.5))
	return {"cols": cols, "rows": rows, "cell": cell_sz, "gap": gap, "origin": origin, "total_w": total_w, "total_h": total_h}

func _cell_rect(cell_idx: int) -> Rect2:
	var m := _board_metrics()
	var cx := (cell_idx % 8) - _min_col
	var cy := int(cell_idx / 8) - _min_row
	var cs: float = m["cell"]
	var gap: float = m["gap"]
	var org: Vector2 = m["origin"]
	return Rect2(org + Vector2(float(cx) * (cs + gap), float(cy) * (cs + gap)), Vector2(cs, cs))

func _hit_cell(pos: Vector2) -> int:
	for c in _unlocked_cells:
		if _cell_rect(c).has_point(pos):
			return c
	return -1

func _gui_input(event: InputEvent) -> void:
	if not _editable:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _hit_cell(mb.position)
				if hit < 0:
					return
				if _selected_bench_id > 0:
					place_requested.emit(_selected_bench_id, hit)
					_selected_bench_id = -1
					_preview_links.clear()
					preview_cleared.emit()
					queue_redraw()
					return
				if _grid_map.has(hit):
					_drag_from_cell = hit
					_drag_press_pos = mb.position
					_drag_cur_pos = mb.position
					_dragging = false
				elif _selected_cell >= 0 and _grid_map.has(_selected_cell):
					var from_c := _selected_cell
					_selected_cell = hit
					move_requested.emit(from_c, hit)
					_preview_links.clear()
					preview_cleared.emit()
					queue_redraw()
			else:
				if _drag_from_cell >= 0:
					var from_c := _drag_from_cell
					var was_dragging := _dragging
					_drag_from_cell = -1
					_dragging = false
					if was_dragging:
						var drop := _hit_cell(mb.position)
						if drop >= 0 and drop != from_c:
							_selected_cell = drop
							move_requested.emit(from_c, drop)
						_preview_links.clear()
						preview_cleared.emit()
					else:
						if _selected_cell >= 0 and _selected_cell != from_c and _grid_map.has(_selected_cell):
							var prev_sel := _selected_cell
							_selected_cell = from_c
							move_requested.emit(prev_sel, from_c)
							cell_selected.emit(from_c)
						else:
							_selected_cell = from_c
							cell_selected.emit(from_c)
						_preview_links.clear()
						preview_cleared.emit()
					_last_hover_cell = -1
					queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var rhit := _hit_cell(mb.position)
			if rhit >= 0 and _grid_map.has(rhit):
				remove_requested.emit(rhit)
				clear_selection()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_drag_cur_pos = mm.position
		if _drag_from_cell >= 0 and not _dragging and mm.position.distance_to(_drag_press_pos) >= DRAG_THRESHOLD:
			_dragging = true
			AudioManager.play_sfx("sfx_pick", 1.05)

		var hover := _hit_cell(mm.position)
		if _dragging and _drag_from_cell >= 0:
			if hover != _last_hover_cell:
				_last_hover_cell = hover
				if hover >= 0 and hover != _drag_from_cell:
					preview_requested.emit("GRID", -1, _drag_from_cell, hover)
				else:
					_preview_links.clear()
					preview_cleared.emit()
			queue_redraw()
		elif _selected_bench_id > 0:
			if hover != _last_hover_cell:
				_last_hover_cell = hover
				if hover >= 0:
					preview_requested.emit("BENCH", _selected_bench_id, -1, hover)
				else:
					_preview_links.clear()
					preview_cleared.emit()
			queue_redraw()
		elif _selected_cell >= 0 and _grid_map.has(_selected_cell):
			if hover != _last_hover_cell:
				_last_hover_cell = hover
				if hover >= 0 and hover != _selected_cell:
					preview_requested.emit("GRID", -1, _selected_cell, hover)
				else:
					_preview_links.clear()
					preview_cleared.emit()
			queue_redraw()

func _draw() -> void:
	var m := _board_metrics()
	var cs: float = m["cell"]
	var org: Vector2 = m["origin"]
	var total_w: float = m["total_w"]
	var total_h: float = m["total_h"]
	var font := get_theme_default_font()

	# 1. Architectural Matte Sanctum Surface (behind-gate interior)
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a0c10"), true)
	# Subtle coordinate hairlines framing the active blueprint matrix
	var frame := Rect2(org - Vector2(8, 8), Vector2(total_w + 16, total_h + 16))
	draw_rect(frame, Color("0f1218"), true)
	draw_rect(frame, Color("2a313e"), false, 1.0)
	_draw_corner_brackets(frame, 10.0, Color("c8d3e3", 0.72), 1.5)

	# 2. Power Bus Conduits feeding LEFTWARD directly into the Fortress Gate rear bulkhead!
	var powered_turrets := 0
	for c in _unlocked_cells:
		if _grid_map.has(c):
			var it: Dictionary = _grid_map[c]
			if str(it.get("kind", "")) == "MODULE" and bool(it.get("active", false)):
				var mdef: Dictionary = _module_defs.get(int(it.get("template_id", 0)), {})
				if int(mdef.get("dag_tier", -1)) == 2:
					powered_turrets += 1
	var rows: int = m["rows"]
	for r_idx in range(rows):
		var cy := org.y + (float(r_idx) + 0.5) * (cs + float(m["gap"]))
		var line_col := Color("dce6f5", 0.55) if powered_turrets > 0 else Color("343c4a", 0.55)
		draw_line(Vector2(0.0, cy), Vector2(frame.position.x, cy), line_col, 1.5)
		draw_circle(Vector2(3.0, cy), 2.5, line_col)
		if powered_turrets > 0:
			# Energy pulse gliding LEFT toward the gate turrets!
			var t := fposmod(_link_time * 0.9 + float(r_idx) * 0.27, 1.0)
			var px := lerpf(frame.position.x, 2.0, t)
			draw_circle(Vector2(px, cy), 2.8, Color.WHITE)

	# 3. Draw every unlocked cell in crisp Point-Line-Plane blueprint style
	for c in _unlocked_cells:
		var rect := _cell_rect(c)
		var is_sel := (c == _selected_cell)
		var is_hover := (c == _last_hover_cell and (_dragging or _selected_bench_id > 0 or _selected_cell >= 0))
		var item: Variant = _grid_map.get(c, null)

		var bg := Color("11151d")
		var bd := Color("28303e")
		var bw := 1.0
		if item != null:
			var kind := str(item.get("kind", ""))
			var active := bool(item.get("active", false))
			if kind == "RELIC":
				var cracked := bool(item.get("cracked", false))
				bg = Color("1f1115") if cracked else Color("171614")
				bd = ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_GOLD
				bw = 1.5
			elif active:
				bg = Color("161c26")
				bd = Color("8694aa")
			else:
				bg = Color("101319")
				bd = Color("2b313d")
		if is_hover:
			bg = Color("1d2636")
			bd = ThemeFactory.COL_CYAN
			bw = 1.5
		if is_sel:
			bd = ThemeFactory.COL_WHITE
			bw = 2.0

		draw_rect(rect, bg, true)
		draw_rect(rect, bd, false, bw)

		# Pinpoint architectural center cross when empty
		if item == null:
			var ctr := rect.get_center()
			draw_line(ctr + Vector2(-4, 0), ctr + Vector2(4, 0), Color("333b4a"), 1.0)
			draw_line(ctr + Vector2(0, -4), ctr + Vector2(0, 4), Color("333b4a"), 1.0)
			if font and cs >= 66.0:
				var coord := "%s%d" % [char(65 + (c % 8)), int(c / 8) + 1]
				draw_string(font, rect.position + Vector2(5, 13), coord, HORIZONTAL_ALIGNMENT_LEFT, 28, 10, Color("3c4556"))
		else:
			if not (_dragging and c == _drag_from_cell):
				_draw_cell_item(rect, item, cs, font)

		if is_sel:
			_draw_corner_brackets(rect.grow(1.0), 8.0, Color.WHITE, 2.0)
		elif is_hover:
			_draw_corner_brackets(rect, 7.0, ThemeFactory.COL_CYAN, 1.5)

	# 4. Crisp Point-Line-Plane Energy Links & Preview Links
	_draw_link_list(_links, false)
	if not _preview_links.is_empty():
		_draw_link_list(_preview_links, true)

	# 5. Drag Ghost
	if _dragging and _drag_from_cell >= 0 and _grid_map.has(_drag_from_cell):
		var ghost := Rect2(_drag_cur_pos - Vector2(cs * 0.5, cs * 0.5), Vector2(cs, cs))
		draw_rect(ghost, Color("141a24", 0.90), true)
		draw_rect(ghost, ThemeFactory.COL_WHITE, false, 1.5)
		_draw_cell_item(ghost, _grid_map[_drag_from_cell], cs, font)

	# 6. Dim subtle indicator when locked in COMBAT
	if not _editable:
		draw_rect(frame, Color("07080b", 0.16), true)
		if font:
			draw_string(font, Vector2(frame.position.x + 6, frame.end.y - 6), "COMBAT LOCK // 阵型实时供能中", HORIZONTAL_ALIGNMENT_LEFT, int(frame.size.x), 11, Color("9ba6b8", 0.72))

func _draw_corner_brackets(r: Rect2, arm: float, col: Color, w: float) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	draw_line(Vector2(x0, y0), Vector2(x0 + arm, y0), col, w)
	draw_line(Vector2(x0, y0), Vector2(x0, y0 + arm), col, w)
	draw_line(Vector2(x1, y0), Vector2(x1 - arm, y0), col, w)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + arm), col, w)
	draw_line(Vector2(x0, y1), Vector2(x0 + arm, y1), col, w)
	draw_line(Vector2(x0, y1), Vector2(x0, y1 - arm), col, w)
	draw_line(Vector2(x1, y1), Vector2(x1 - arm, y1), col, w)
	draw_line(Vector2(x1, y1), Vector2(x1, y1 - arm), col, w)

func _draw_cell_item(rect: Rect2, item: Dictionary, cs: float, font: Font) -> void:
	var kind := str(item.get("kind", "MODULE"))
	var tid := int(item.get("template_id", 0))
	var active := bool(item.get("active", false))
	var insured := bool(item.get("insured", false))
	var cracked := bool(item.get("cracked", false))
	var stacks := int(item.get("refine_stacks", 0))

	# Powered corner indicator bar (minimal point-line-plane)
	if kind == "MODULE" and active:
		draw_rect(Rect2(rect.position.x + 2, rect.position.y + 2, 3, cs - 4), Color("dce6f5", 0.85), true)
	elif kind == "RELIC":
		draw_rect(Rect2(rect.position.x + 2, rect.position.y + 2, 3, cs - 4), ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_GOLD, true)

	var tex: Texture2D = _icons.get(tid, null)
	if tex != null:
		var pad := maxf(4.0, cs * 0.11)
		var bottom_reserve := 15.0 if cs >= 60.0 else 4.0
		var icon_sz := minf(cs - pad * 2.0, cs - pad - bottom_reserve)
		var icon_pos := Vector2(rect.position.x + (cs - icon_sz) * 0.5, rect.position.y + maxf(3.0, (cs - bottom_reserve - icon_sz) * 0.5))
		var tint := Color.WHITE if (active or kind == "RELIC") else Color(0.55, 0.58, 0.65, 0.72)
		if cracked:
			tint = Color(1.0, 0.52, 0.56, 0.90)
		draw_texture_rect(tex, Rect2(icon_pos, Vector2(icon_sz, icon_sz)), false, tint)

	if font and cs >= 60.0:
		var label_txt := ""
		var label_col := ThemeFactory.COL_TEXT if active else ThemeFactory.COL_MUTED
		if kind == "RELIC":
			var rdef: Dictionary = _relic_defs.get(tid, {})
			var nm := str(rdef.get("name", "奇物")).left(4)
			label_txt = ("%s★%d" % [nm, stacks]) if stacks > 0 else nm
			label_col = ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_GOLD_BRIGHT
		else:
			var mdef: Dictionary = _module_defs.get(tid, {})
			label_txt = str(mdef.get("name", "模块")).left(4)
		var fsz := 11 if cs >= 76.0 else 10
		draw_string(font, Vector2(rect.position.x + 2, rect.end.y - 4), label_txt, HORIZONTAL_ALIGNMENT_CENTER, int(cs - 4), fsz, label_col)
	elif font and kind == "RELIC" and stacks > 0:
		draw_string(font, Vector2(rect.position.x + 4, rect.end.y - 3), "★%d" % stacks, HORIZONTAL_ALIGNMENT_LEFT, int(cs - 6), 10, ThemeFactory.COL_GOLD_BRIGHT)

	# Status micro-badges
	if kind == "RELIC" and cracked and font:
		draw_string(font, Vector2(rect.position.x + 6, rect.position.y + 13), "裂", HORIZONTAL_ALIGNMENT_LEFT, 18, 10, ThemeFactory.COL_CRIMSON)
	if insured and _vault_lock_tex != null:
		var lsz := clampf(cs * 0.24, 13.0, 20.0)
		draw_texture_rect(_vault_lock_tex, Rect2(Vector2(rect.end.x - lsz - 3.0, rect.position.y + 3.0), Vector2(lsz, lsz)), false)
	elif kind == "RELIC":
		var rdef: Dictionary = _relic_defs.get(tid, {})
		if not bool(rdef.get("insurable", true)) and font:
			draw_string(font, Vector2(rect.end.x - 24.0, rect.position.y + 13.0), "禁保", HORIZONTAL_ALIGNMENT_RIGHT, 22, 9, ThemeFactory.COL_CRIMSON)
	elif kind == "MODULE" and not active and font and cs >= 64.0:
		draw_string(font, Vector2(rect.end.x - 24.0, rect.position.y + 13.0), "断电", HORIZONTAL_ALIGNMENT_RIGHT, 22, 9, Color("a66c74"))

func _draw_link_list(links: Array, is_preview: bool) -> void:
	for lk in links:
		var fc := int(lk.get("from_cell", -1))
		var tc := int(lk.get("to_cell", -1))
		if not (_unlocked_set.has(fc) and _unlocked_set.has(tc)):
			continue
		var p1 := _cell_rect(fc).get_center()
		var p2 := _cell_rect(tc).get_center()
		var dist_cells: int = absi((fc % 8) - (tc % 8)) + absi(int(fc / 8) - int(tc / 8))
		var dir := (p2 - p1).normalized()
		var inset := minf(18.0, p1.distance_to(p2) * 0.24)
		var start := p1 + dir * inset
		var stop := p2 - dir * inset
		var kind := str(lk.get("kind", ""))
		var col := Color("eef3f9")
		if kind == "BUFF_TURRET":
			col = ThemeFactory.COL_CYAN
		elif kind == "REFINE_RELIC":
			col = ThemeFactory.COL_GOLD_BRIGHT
		elif kind == "CURSE_TURRET":
			col = ThemeFactory.COL_CRIMSON

		if dist_cells >= 2:
			var perp := Vector2(-dir.y, dir.x) * 12.0
			var mid := (start + stop) * 0.5 + perp
			col = ThemeFactory.COL_CYAN if not is_preview else Color.WHITE
			draw_polyline(PackedVector2Array([start, mid, stop]), col * Color(1, 1, 1, 0.78), 1.8)
			if not is_preview:
				var t := fposmod(_link_time * 1.1 + float(fc + tc) * 0.13, 1.0)
				var q := start.lerp(mid, t).lerp(mid.lerp(stop, t), t)
				draw_circle(q, 3.0, Color.WHITE)
		elif is_preview:
			draw_dashed_line(start, stop, Color.WHITE, 1.8, 5.0)
			draw_circle(stop, 3.2, Color.WHITE)
		else:
			draw_line(start, stop, col * Color(1, 1, 1, 0.55), 1.6)
			# Pinpoint sliding star-node along link
			var t := fposmod(_link_time * 1.2 + float(fc + tc) * 0.17, 1.0)
			var pt := start.lerp(stop, t)
			draw_circle(pt, 2.6, Color.WHITE)
			draw_circle(stop, 2.2, col)
