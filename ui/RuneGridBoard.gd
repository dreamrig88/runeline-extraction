class_name RuneGridBoard
extends Control
## Interactive 3x3 Golden Core framed by sealed obsidian outer rune sockets.
## Supports both single-thumb drag-and-drop AND tap-select + live 0-latency hover preview.

signal preview_requested(source_kind: String, instance_id: int, from_cell: int, to_cell: int)
signal preview_cleared()
signal move_requested(from_cell: int, to_cell: int)
signal place_requested(instance_id: int, target_cell: int)
signal remove_requested(from_cell: int)
signal cell_selected(cell: int)

const UNLOCKED_3X3 := [10, 11, 12, 18, 19, 20, 26, 27, 28]
const DRAG_THRESHOLD := 14.0

var _grid_map: Dictionary = {} # cell -> snapshot item dict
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

func configure(modules_data: Dictionary, relics_data: Dictionary) -> void:
	_module_defs.clear()
	for m in modules_data.get("modules", []):
		_module_defs[int(m["id"])] = m
		var ipath := "res://assets/icons/mod_%d.svg" % int(m["id"])
		if ResourceLoader.exists(ipath):
			_icons[int(m["id"])] = load(ipath)
	_relic_defs.clear()
	for r in relics_data.get("relics", []):
		_relic_defs[int(r["id"])] = r
		var rpath := "res://assets/icons/relic_%d.svg" % int(r["id"])
		if ResourceLoader.exists(rpath):
			_icons[int(r["id"])] = load(rpath)
	if ResourceLoader.exists("res://assets/icons/vault_lock.svg"):
		_vault_lock_tex = load("res://assets/icons/vault_lock.svg")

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
	queue_redraw()

func clear_selection() -> void:
	_selected_cell = -1
	_selected_bench_id = -1
	_preview_links.clear()
	_last_hover_cell = -1
	queue_redraw()

func update_from_snapshot(snapshot: Dictionary, links: Array) -> void:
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
	var pad_x := 16.0
	var pad_y := 10.0
	var avail_w := maxf(240.0, size.x - pad_x * 2.0)
	var avail_h := maxf(240.0, size.y - pad_y * 2.0)
	var cell_sz := floorf(minf(avail_w / 3.45, avail_h / 3.25))
	var gap := 10.0
	var core_w := cell_sz * 3.0 + gap * 2.0
	var core_h := cell_sz * 3.0 + gap * 2.0
	var origin := Vector2((size.x - core_w) * 0.5, (size.y - core_h) * 0.5)
	return {"cell": cell_sz, "gap": gap, "origin": origin}

func _cell_rect(cell: int) -> Rect2:
	var idx := UNLOCKED_3X3.find(cell)
	if idx < 0:
		return Rect2()
	var lx := idx % 3
	var ly := idx / 3
	var m := _board_metrics()
	var cs: float = m["cell"]
	var gap: float = m["gap"]
	var org: Vector2 = m["origin"]
	return Rect2(org + Vector2(float(lx) * (cs + gap), float(ly) * (cs + gap)), Vector2(cs, cs))

func _hit_cell(local_pos: Vector2) -> int:
	for c in UNLOCKED_3X3:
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
						if hit >= 0 and hit != from_c:
							move_requested.emit(from_c, hit)
							_selected_cell = hit
						elif hit < 0 and mb.position.y > _board_metrics()["origin"].y + _board_metrics()["cell"] * 3.0 + 18.0:
							remove_requested.emit(from_c)
							_selected_cell = -1
					else:
						# Quick tap behavior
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
	var font := get_theme_default_font()

	# Outer sealed obsidian frame hints (Phase 2 8x6 expansion aura)
	var frame_rect := Rect2(org - Vector2(18, 14), Vector2(cs * 3.0 + gap * 2.0 + 36.0, cs * 3.0 + gap * 2.0 + 28.0))
	draw_rect(frame_rect, Color(0.08, 0.06, 0.11, 0.88), true)
	draw_rect(frame_rect, Color("d4a24c") * Color(1, 1, 1, 0.55), false, 2.0)

	# Draw sealed neighbor slots subtly on left/right edges
	for row in range(3):
		var sy := org.y + float(row) * (cs + gap) + cs * 0.18
		var sh := cs * 0.64
		draw_rect(Rect2(Vector2(org.x - 42.0, sy), Vector2(20.0, sh)), Color(0.11, 0.09, 0.14, 0.45), true)
		draw_rect(Rect2(Vector2(frame_rect.end.x + 4.0, sy), Vector2(20.0, sh)), Color(0.11, 0.09, 0.14, 0.45), true)

	# Draw the 9 golden core cells
	for cell in UNLOCKED_3X3:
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
				bg = Color(0.08, 0.16, 0.14, 0.98)
				border = Color("54e39f") if not bool(item.get("insured", false)) else Color("ffd86b")
				bw = 3.0 if bool(item.get("insured", false)) else 2.4
			elif is_active:
				bg = Color(0.16, 0.12, 0.20, 0.98)
				border = Color("e8ba60")
				bw = 2.6
			else:
				bg = Color(0.10, 0.08, 0.12, 0.95)
				border = Color("5c4f69")
				bw = 1.8

		if cell == 19 and not occupied:
			border = Color("d4a24c") * Color(1, 1, 1, 0.7)
		if is_sel:
			border = Color("fff0b3")
			bw = 3.5
		if is_hover:
			bg = bg.lightened(0.14)
			border = Color("76e5ff")
			bw = 3.5

		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, bw)

		if occupied and not (_dragging and cell == _drag_from_cell):
			_draw_item_in_rect(rect, item, font)
		elif not occupied and font:
			draw_string(font, rect.position + Vector2(8, rect.size.y * 0.54), "黄金格 %d" % cell, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16, 13, Color(0.62, 0.55, 0.70, 0.55))

	# Draw active energy links on top with animated pulses
	_draw_link_list(_links, false)
	if _preview_links.size() > 0:
		_draw_link_list(_preview_links, true)

	# Draw floating drag ghost
	if _dragging and _drag_from_cell >= 0 and _grid_map.has(_drag_from_cell):
		var ghost_rect := Rect2(_drag_cur_pos - Vector2(cs * 0.45, cs * 0.45), Vector2(cs * 0.9, cs * 0.9))
		draw_rect(ghost_rect, Color(0.18, 0.13, 0.24, 0.88), true)
		draw_rect(ghost_rect, Color("ffe594"), false, 3.0)
		_draw_item_in_rect(ghost_rect, _grid_map[_drag_from_cell], font)

func _draw_item_in_rect(rect: Rect2, item: Dictionary, font: Font) -> void:
	var tid: int = int(item.get("template_id", 0))
	var kind: String = str(item.get("kind", "MODULE"))
	var active: bool = bool(item.get("active", false))
	var tex: Texture2D = _icons.get(tid, null)
	if tex:
		var pad := rect.size.x * 0.14
		var icon_rect := Rect2(rect.position + Vector2(pad, 6.0), Vector2(rect.size.x - pad * 2.0, rect.size.y - 34.0))
		var mod_col := Color.WHITE if (active or kind == "RELIC") else Color(0.55, 0.52, 0.62, 0.85)
		draw_texture_rect(tex, icon_rect, false, mod_col)

	if font:
		var title := ""
		var badge_col := Color("f5cf78")
		if kind == "RELIC":
			var rdef: Dictionary = _relic_defs.get(tid, {})
			var stacks: int = int(item.get("refine_stacks", 0))
			title = "%s ★%d" % [str(rdef.get("name", "古玉")).left(4), stacks]
			badge_col = Color("64f2ab")
		else:
			var mdef: Dictionary = _module_defs.get(tid, {})
			title = str(mdef.get("name", "模块"))
			if not active:
				badge_col = Color("8c809c")
		draw_string(font, Vector2(rect.position.x + 4, rect.end.y - 8), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 8, 14, badge_col)

	# Insured gold padlock badge
	if bool(item.get("insured", false)) and _vault_lock_tex:
		var lk_rect := Rect2(Vector2(rect.end.x - 32.0, rect.position.y + 4.0), Vector2(28.0, 28.0))
		draw_texture_rect(_vault_lock_tex, lk_rect, false)
	elif kind == "MODULE" and not active and font:
		draw_string(font, Vector2(rect.position.x + 6, rect.position.y + 18), "未通电", HORIZONTAL_ALIGNMENT_LEFT, 60, 12, Color("ff7888"))

func _draw_link_list(links: Array, is_preview: bool) -> void:
	for lk in links:
		var fc := int(lk.get("from_cell", -1))
		var tc := int(lk.get("to_cell", -1))
		if not (fc in UNLOCKED_3X3 and tc in UNLOCKED_3X3):
			continue
		var p1 := _cell_rect(fc).get_center()
		var p2 := _cell_rect(tc).get_center()
		var dir := (p2 - p1).normalized()
		var start := p1 + dir * 24.0
		var stop := p2 - dir * 24.0
		var kind := str(lk.get("kind", ""))
		var col := Color("f5c962")
		if kind == "BUFF_TURRET":
			col = Color("61d4ff")
		elif kind == "REFINE_RELIC":
			col = Color("5ef2a8")
		if is_preview:
			col = Color("76e5ff") * Color(1, 1, 1, 0.85)
			draw_dashed_line(start, stop, col, 3.0, 6.0)
		else:
			col.a = 0.72
			draw_line(start, stop, col, 4.0)
			# Animated traveling rune spark
			var t := fposmod(_link_time * 1.15 + float(fc + tc) * 0.17, 1.0)
			var spark := start.lerp(stop, t)
			draw_circle(spark, 4.5, Color.WHITE)
			draw_circle(spark, 7.5, col * Color(1, 1, 1, 0.45))
