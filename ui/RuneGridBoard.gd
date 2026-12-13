class_name RuneGridBoard
extends Control
## Phase 2A Adaptive Tactical Grid (3x3 -> 5x3 -> 7x4 -> 8x6).
## Supports single-thumb drag-and-drop, tap-select, 0-latency hover preview,
## power_reach=2 jump beams, cracked/uninsurable relic indicators, and twin synergy visual cues.

signal preview_requested(source_kind: String, instance_id: int, from_cell: int, to_cell: int)
signal preview_cleared()
signal move_requested(from_cell: int, to_cell: int)
signal place_requested(instance_id: int, target_cell: int)
signal remove_requested(from_cell: int)
signal cell_selected(cell: int)

const DRAG_THRESHOLD := 14.0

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
	for m in modules_data.get("modules", []):
		var mid := int(m["id"])
		_module_defs[mid] = m
		var ipath := "res://assets/icons/mod_%d.svg" % mid
		if ResourceLoader.exists(ipath):
			_icons[mid] = load(ipath)
	_relic_defs.clear()
	for r in relics_data.get("relics", []):
		var rid := int(r["id"])
		_relic_defs[rid] = r
		var rpath := "res://assets/icons/relic_%d.svg" % rid
		if ResourceLoader.exists(rpath):
			_icons[rid] = load(rpath)
	if ResourceLoader.exists("res://assets/icons/vault_lock.svg"):
		_vault_lock_tex = load("res://assets/icons/vault_lock.svg")
	_rebuild_bounds()

func _rebuild_bounds() -> void:
	_unlocked_set.clear()
	_min_col = 7
	_max_col = 0
	_min_row = 5
	_max_row = 0
	for c in _unlocked_cells:
		_unlocked_set[c] = true
		var cx := c % 8
		var cy := c / 8
		_min_col = mini(_min_col, cx)
		_max_col = maxi(_max_col, cx)
		_min_row = mini(_min_row, cy)
		_max_row = maxi(_max_row, cy)
	if _unlocked_cells.is_empty():
		_min_col = 2; _max_col = 4; _min_row = 1; _max_row = 3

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
	_link_time += delta
	if _links.size() > 0 or _preview_links.size() > 0 or _dragging:
		queue_redraw()

func _board_metrics() -> Dictionary:
	var cols := maxi(1, _max_col - _min_col + 1)
	var rows := maxi(1, _max_row - _min_row + 1)
	var pad_x := 14.0
	var pad_y := 8.0
	var gap := 8.0 if cols <= 5 else 5.0
	var avail_w := maxf(240.0, size.x - pad_x * 2.0 - gap * float(cols - 1))
	var avail_h := maxf(220.0, size.y - pad_y * 2.0 - gap * float(rows - 1))
	var cell_sz := clampf(floorf(minf(avail_w / float(cols), avail_h / float(rows))), 52.0, 128.0)
	var core_w := cell_sz * float(cols) + gap * float(cols - 1)
	var core_h := cell_sz * float(rows) + gap * float(rows - 1)
	var origin := Vector2((size.x - core_w) * 0.5, (size.y - core_h) * 0.5)
	return {"cell": cell_sz, "gap": gap, "origin": origin, "cols": cols, "rows": rows}

func _cell_rect(cell: int) -> Rect2:
	if not _unlocked_set.has(cell):
		return Rect2()
	var lx := (cell % 8) - _min_col
	var ly := (cell / 8) - _min_row
	var m := _board_metrics()
	var cs: float = m["cell"]
	var gap: float = m["gap"]
	var org: Vector2 = m["origin"]
	return Rect2(org + Vector2(float(lx) * (cs + gap), float(ly) * (cs + gap)), Vector2(cs, cs))

func _hit_cell(local_pos: Vector2) -> int:
	for c in _unlocked_cells:
		if _cell_rect(c).has_point(local_pos):
			return c
	return -1

func _gui_input(event: InputEvent) -> void:
	if not _editable:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _hit_cell(mb.position)
			if mb.pressed:
				_drag_press_pos = mb.position
				_drag_cur_pos = mb.position
				if _selected_bench_id > 0:
					if hit >= 0:
						_selected_cell = hit
						place_requested.emit(_selected_bench_id, hit)
						_selected_bench_id = -1
						_preview_links.clear()
						preview_cleared.emit()
						queue_redraw()
					return
				if hit >= 0 and _grid_map.has(hit):
					_drag_from_cell = hit
					_dragging = false
				elif hit >= 0 and _selected_cell >= 0 and _grid_map.has(_selected_cell):
					var from_sel := _selected_cell
					_selected_cell = hit
					move_requested.emit(from_sel, hit)
					_preview_links.clear()
					preview_cleared.emit()
					queue_redraw()
			else:
				if _drag_from_cell >= 0:
					var from_c := _drag_from_cell
					_drag_from_cell = -1
					if _dragging:
						_dragging = false
						_preview_links.clear()
						preview_cleared.emit()
						var m := _board_metrics()
						var board_bottom: float = (m["origin"] as Vector2).y + float(m["cell"]) * float(m["rows"]) + float(m["gap"]) * float(int(m["rows"]) - 1)
						if hit >= 0 and hit != from_c:
							_selected_cell = hit
							move_requested.emit(from_c, hit)
						elif hit < 0 and mb.position.y > board_bottom + 10.0:
							remove_requested.emit(from_c)
							_selected_cell = -1
					else:
						if _selected_cell >= 0 and _selected_cell != from_c:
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
				preview_cleared.emit()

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
	var gap: float = m["gap"]
	var org: Vector2 = m["origin"]
	var cols: int = m["cols"]
	var rows: int = m["rows"]
	var font := get_theme_default_font()

	var core_w := cs * float(cols) + gap * float(cols - 1)
	var core_h := cs * float(rows) + gap * float(rows - 1)
	var frame_rect := Rect2(org - Vector2(10, 8), Vector2(core_w + 20.0, core_h + 16.0))
	draw_rect(frame_rect, Color(0.08, 0.06, 0.11, 0.88), true)
	draw_rect(frame_rect, Color("d4a24c") * Color(1, 1, 1, 0.55), false, 2.0)

	# Draw unlocked cells
	for cell in _unlocked_cells:
		var rect := _cell_rect(cell)
		var item: Dictionary = _grid_map.get(cell, {})
		var occupied := not item.is_empty()
		var is_active: bool = bool(item.get("active", false)) if occupied else false
		var is_sel: bool = (cell == _selected_cell)
		var is_hover: bool = (cell == _last_hover_cell and (_dragging or _selected_bench_id > 0 or _selected_cell >= 0))

		var bg := Color(0.11, 0.09, 0.15, 0.96)
		var border := Color(0.38, 0.31, 0.46, 0.85)
		var bw := 2.0

		if occupied:
			if str(item.get("kind", "")) == "RELIC":
				var rdef: Dictionary = _relic_defs.get(int(item.get("template_id", 0)), {})
				bg = Color(0.14, 0.08, 0.14, 0.98) if not bool(rdef.get("insurable", true)) else Color(0.08, 0.16, 0.14, 0.98)
				border = Color("ff5c72") if bool(item.get("cracked", false)) else (Color("ffd86b") if bool(item.get("insured", false)) else Color("54e39f"))
				bw = 2.8 if bool(item.get("insured", false)) else 2.2
			elif is_active:
				bg = Color(0.16, 0.12, 0.20, 0.98)
				border = Color("e8ba60")
				bw = 2.4
			else:
				bg = Color(0.10, 0.08, 0.12, 0.95)
				border = Color("5c4f69")
				bw = 1.6

		if cell == 19 and not occupied:
			border = Color("d4a24c") * Color(1, 1, 1, 0.7)
		if is_sel:
			border = Color("fff0b3")
			bw = 3.2
		if is_hover:
			bg = bg.lightened(0.14)
			border = Color("76e5ff")
			bw = 3.2

		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, bw)

		if occupied and not (_dragging and cell == _drag_from_cell):
			_draw_item_in_rect(rect, item, font, cs)
		elif not occupied and font and cs >= 68.0:
			draw_string(font, rect.position + Vector2(4, rect.size.y * 0.55), "%d" % cell, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 8, 12, Color(0.62, 0.55, 0.70, 0.45))

	_draw_link_list(_links, false)
	if _preview_links.size() > 0:
		_draw_link_list(_preview_links, true)

	if _dragging and _drag_from_cell >= 0 and _grid_map.has(_drag_from_cell):
		var ghost_rect := Rect2(_drag_cur_pos - Vector2(cs * 0.45, cs * 0.45), Vector2(cs * 0.9, cs * 0.9))
		draw_rect(ghost_rect, Color(0.18, 0.13, 0.24, 0.88), true)
		draw_rect(ghost_rect, Color("ffe594"), false, 3.0)
		_draw_item_in_rect(ghost_rect, _grid_map[_drag_from_cell], font, cs * 0.9)

func _draw_item_in_rect(rect: Rect2, item: Dictionary, font: Font, cs: float) -> void:
	var tid: int = int(item.get("template_id", 0))
	var kind: String = str(item.get("kind", "MODULE"))
	var active: bool = bool(item.get("active", false))
	var tex: Texture2D = _icons.get(tid, null)
	var label_h := 20.0 if cs >= 82.0 else 15.0
	if tex:
		var pad := maxf(4.0, rect.size.x * 0.11)
		var icon_h := maxf(24.0, rect.size.y - label_h - 8.0)
		var icon_w := minf(rect.size.x - pad * 2.0, icon_h)
		var icon_rect := Rect2(Vector2(rect.position.x + (rect.size.x - icon_w) * 0.5, rect.position.y + 4.0), Vector2(icon_w, icon_h))
		var mod_col := Color.WHITE if (active or kind == "RELIC") else Color(0.55, 0.52, 0.62, 0.85)
		draw_texture_rect(tex, icon_rect, false, mod_col)

	if font:
		var title := ""
		var badge_col := Color("f5cf78")
		var fs := 13 if cs >= 90.0 else (11 if cs >= 68.0 else 9)
		if kind == "RELIC":
			var rdef: Dictionary = _relic_defs.get(tid, {})
			var stacks: int = int(item.get("refine_stacks", 0))
			title = "%s★%d" % [str(rdef.get("name", "古玉")).left(3 if cs < 82.0 else 4), stacks]
			badge_col = Color("ff758a") if bool(item.get("cracked", false)) else Color("64f2ab")
		else:
			var mdef: Dictionary = _module_defs.get(tid, {})
			var nm := str(mdef.get("name", "模块"))
			title = nm.left(3) if cs < 72.0 else nm
			if not active:
				badge_col = Color("8c809c")
		draw_string(font, Vector2(rect.position.x + 2, rect.end.y - 5), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4, fs, badge_col)

	# Cracked visual slash
	if bool(item.get("cracked", false)):
		draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), Color("ff4766"), 2.4)
		if font:
			draw_string(font, rect.position + Vector2(4, 15), "碎", HORIZONTAL_ALIGNMENT_LEFT, 24, 12, Color("ff5c72"))

	# Insured gold padlock badge / Uninsurable badge / Unpowered tag
	if bool(item.get("insured", false)) and _vault_lock_tex:
		var lsz := clampf(cs * 0.24, 16.0, 26.0)
		draw_texture_rect(_vault_lock_tex, Rect2(Vector2(rect.end.x - lsz - 3.0, rect.position.y + 3.0), Vector2(lsz, lsz)), false)
	elif kind == "RELIC":
		var rdef: Dictionary = _relic_defs.get(tid, {})
		if not bool(rdef.get("insurable", true)) and font:
			draw_string(font, Vector2(rect.end.x - 28.0, rect.position.y + 15.0), "禁保", HORIZONTAL_ALIGNMENT_RIGHT, 26, 10, Color("d28fff"))
	elif kind == "MODULE" and not active and font and cs >= 76.0:
		draw_string(font, Vector2(rect.position.x + 4, rect.position.y + 15), "断电", HORIZONTAL_ALIGNMENT_LEFT, 42, 10, Color("ff7888"))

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
		var inset := minf(22.0, p1.distance_to(p2) * 0.24)
		var start := p1 + dir * inset
		var stop := p2 - dir * inset
		var kind := str(lk.get("kind", ""))
		var col := Color("f5c962")
		if kind == "BUFF_TURRET":
			col = Color("61d4ff")
		elif kind == "REFINE_RELIC":
			col = Color("5ef2a8")
		elif kind == "CURSE_TURRET":
			col = Color("ff4766")

		if dist_cells >= 2:
			# Curved arc for Star Relay Core (power_reach=2) jump connections
			var perp := Vector2(-dir.y, dir.x) * 14.0
			var mid := (start + stop) * 0.5 + perp
			col = Color("76e5ff") if not is_preview else Color("b8f4ff")
			draw_polyline(PackedVector2Array([start, mid, stop]), col * Color(1, 1, 1, 0.78), 2.8)
			if not is_preview:
				var t := fposmod(_link_time * 1.2 + float(fc + tc) * 0.13, 1.0)
				var q := start.lerp(mid, t).lerp(mid.lerp(stop, t), t)
				draw_circle(q, 4.0, Color.WHITE)
		elif is_preview:
			draw_dashed_line(start, stop, Color("76e5ff") * Color(1, 1, 1, 0.85), 2.8, 5.0)
		else:
			col.a = 0.70
			draw_line(start, stop, col, 3.4)
			var t := fposmod(_link_time * 1.15 + float(fc + tc) * 0.17, 1.0)
			var spark := start.lerp(stop, t)
			draw_circle(spark, 3.8, Color.WHITE)
			draw_circle(spark, 6.2, col * Color(1, 1, 1, 0.42))
