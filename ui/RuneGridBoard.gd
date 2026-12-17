class_name RuneGridBoard
extends Control
## Bluepoch (深蓝互动) Archival Editorial × Klein-Blue Behind-Gate Blueprint Sheet (3x3 -> 5x3 -> 7x4 -> 8x6).
## Rendered as a crisp technical print folio right behind the Fortress Gate;
## Klein-Blue circuit conduits feed leftward directly into the gate's heavy sci-fi laser turrets.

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

var _bench_drag := false
var _dragging: bool = false
var _drag_from_cell: int = -1
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_cur_pos: Vector2 = Vector2.ZERO
var _last_hover_cell: int = -1
var _link_time: float = 0.0
var _juice: GridJuiceLayer

func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited)
	_juice = GridJuiceLayer.new()
	_juice.bind_board(self)
	add_child(_juice)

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
	if _juice != null:
		_juice.on_snapshot_updated(_grid_map, _links)
	queue_redraw()

func notify_sim_events(events: Array) -> void:
	if _juice != null:
		_juice.apply_events(events)

func set_preview_links(links: Array) -> void:
	_preview_links = links.duplicate(true)
	queue_redraw()

func get_icon_for_template(template_id: int) -> Texture2D:
	return _icons.get(template_id, null)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _links.is_empty() or not _preview_links.is_empty() or _last_hover_cell >= 0:
		_link_time += delta
		queue_redraw()

func _board_metrics() -> Dictionary:
	var cols := maxi(1, _max_col - _min_col + 1)
	var rows := maxi(1, _max_row - _min_row + 1)
	var gap := 7.0 if cols <= 3 else (5.0 if cols <= 5 else 4.0)
	var pad_x := 22.0
	var pad_y := 18.0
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

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not _editable or not data is Dictionary or not data.has("bench_id"):
		return false
	_bench_drag = true
	var hover := _hit_cell(at_position)
	if hover != _last_hover_cell:
		_last_hover_cell = hover
		if hover >= 0:
			preview_requested.emit("BENCH", int(data.bench_id), -1, hover)
		else:
			_preview_links.clear()
			preview_cleared.emit()
		queue_redraw()
	return hover >= 0

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(at_position, data):
		var tc := _hit_cell(at_position)
		clear_selection()
		_juice.trigger_snap(tc)
		place_requested.emit(int(data.bench_id), tc)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _bench_drag:
		_bench_drag = false
		_on_mouse_exited()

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
					_juice.trigger_snap(hit)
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
					_juice.trigger_snap(hit)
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
							_juice.trigger_snap(drop)
							move_requested.emit(from_c, drop)
						_preview_links.clear()
						preview_cleared.emit()
					else:
						if _selected_cell >= 0 and _selected_cell != from_c and _grid_map.has(_selected_cell):
							var prev_sel := _selected_cell
							_selected_cell = from_c
							_juice.trigger_snap(from_c)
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
		if get_viewport().gui_is_dragging():
			return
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

	# 1. Archival Drafting Sheet Surface (Warm Paper + Subtle Swiss Halftone Dots)
	draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_PAPER, true)
	# Subtle print-grid cross dots across margins
	for gx in range(16, int(size.x), 24):
		for gy in range(16, int(size.y), 24):
			draw_rect(Rect2(gx, gy, 1.5, 1.5), Color("0d0f14", 0.08), true)

	# Blueprint Plate Frame with Solid Carbon-Ink Offset Print Shadow!
	var frame := Rect2(org - Vector2(9, 9), Vector2(total_w + 18, total_h + 18))
	for edge in [frame.position.y, frame.end.y]:
		for x in [frame.position.x - 8, frame.end.x + 8]:
			ThemeFactory.registration(self, Vector2(x, edge), ThemeFactory.COL_MUTED, 3.0)
	draw_rect(Rect2(frame.position + Vector2(4, 4), frame.size), ThemeFactory.COL_INK, true)
	draw_rect(frame, Color("f6f5f0"), true)
	draw_rect(frame, ThemeFactory.COL_INK, false, 1.5)
	# Subtle Klein Blue architectural index strip along top edge of matrix plate
	draw_rect(Rect2(frame.position.x, frame.position.y, 44, 3), ThemeFactory.COL_KLEIN, true)

	# 2. Klein-Blue Power Conduits feeding LEFTWARD directly into the Fortress Gate's Heavy Laser Turrets!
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
		var cy := org.y + (float(r_idx) + 0.5) * (cs + float(m["gap"])) - float(m["gap"]) * 0.5
		var line_col := ThemeFactory.COL_KLEIN if powered_turrets > 0 else Color("9ea2ab")
		draw_line(Vector2(0.0, cy), Vector2(frame.position.x, cy), line_col, 2.0)
		draw_rect(Rect2(0.0, cy - 3.0, 5.0, 6.0), line_col, true)
		if powered_turrets > 0:
			var t := fposmod(_link_time * 0.95 + float(r_idx) * 0.27, 1.0)
			var px := lerpf(frame.position.x, 4.0, t)
			draw_rect(Rect2(px - 3.0, cy - 3.0, 6.0, 6.0), ThemeFactory.COL_KLEIN, true)
			draw_rect(Rect2(px - 1.5, cy - 1.5, 3.0, 3.0), Color.WHITE, true)

	# 3. Draw every unlocked cell as an Archival Editorial Folio Slot
	for c in _unlocked_cells:
		var rect := _cell_rect(c)
		var is_sel := (c == _selected_cell)
		var is_hover := (c == _last_hover_cell and (_dragging or _bench_drag or _selected_bench_id > 0 or _selected_cell >= 0))
		var item: Variant = _grid_map.get(c, null)

		var bg := Color("ecebe5")
		var bd := Color("8d919b")
		var bw := 1.0
		if item != null:
			var kind := str(item.get("kind", ""))
			var active := bool(item.get("active", false))
			if kind == "RELIC":
				var cracked := bool(item.get("cracked", false))
				bg = ThemeFactory.COL_CRIMSON_BG if cracked else ThemeFactory.COL_OCHRE_BG
				bd = ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_OCHRE
				bw = 1.5
			elif active:
				bg = Color("fbfaf6")
				bd = ThemeFactory.COL_INK
				bw = 1.5
			else:
				bg = Color("e3e2dc")
				bd = Color("868a94")
		if is_hover:
			bg = ThemeFactory.COL_KLEIN_TINT
			bd = ThemeFactory.COL_KLEIN
			bw = 2.0
		if is_sel:
			bd = ThemeFactory.COL_KLEIN
			bw = 2.5

		draw_rect(rect, bg, true)
		# Empty cell: subtle editorial diagonal print hatching (Risograph aesthetic!)
		if item == null:
			var step := maxf(10.0, cs * 0.22)
			var x_off := step
			while x_off < cs * 1.6:
				var p0 := Vector2(rect.position.x + maxf(0.0, x_off - cs), rect.position.y + minf(cs, x_off))
				var p1 := Vector2(rect.position.x + minf(cs, x_off), rect.position.y + maxf(0.0, x_off - cs))
				draw_line(p0, p1, Color("0d0f14", 0.065), 1.0)
				x_off += step
			ThemeFactory.registration(self, rect.get_center(), bd if is_hover else ThemeFactory.COL_LINE_SUBTLE, cs * 0.065)
			if font and cs >= 60.0:
				var coord := "%s%d" % [char(65 + (c % 8)), int(c / 8) + 1]
				draw_string(font, rect.position + Vector2(5, 14), coord, HORIZONTAL_ALIGNMENT_LEFT, 28, 10, Color("8a8e98"))
		draw_rect(rect, bd, false, bw)

		if item != null and not (_dragging and c == _drag_from_cell):
			var jv := _juice.cell_visual(c) if _juice != null else {"scale": 1.0, "offset": Vector2.ZERO}
			var sc: float = float(jv["scale"])
			var off: Vector2 = jv["offset"]
			if not is_equal_approx(sc, 1.0) or off != Vector2.ZERO:
				var ctr := rect.get_center()
				draw_set_transform(ctr + off, 0.0, Vector2(sc, sc))
				_draw_cell_item(Rect2(-rect.size * 0.5, rect.size), item, cs, font)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				_draw_cell_item(rect, item, cs, font)

		if is_sel or is_hover:
			var pulse_grow := 1.0 + (1.4 * sin(_link_time * 7.5) if is_hover else 0.0)
			GridJuiceLayer.draw_corner_brackets(self, rect.grow(pulse_grow), 8.5, ThemeFactory.COL_KLEIN, 2.0)

	# 4. Crisp Klein-Blue & Archival Ink Circuit Links
	_draw_link_list(_links, false)
	if not _preview_links.is_empty():
		_draw_link_list(_preview_links, true)

	# 5. Drag Ghost with Hard Ink Shadow
	if _dragging and _drag_from_cell >= 0 and _grid_map.has(_drag_from_cell):
		var ghost := Rect2(_drag_cur_pos - Vector2(cs * 0.5, cs * 0.5), Vector2(cs, cs))
		draw_rect(Rect2(ghost.position + Vector2(4, 4), ghost.size), ThemeFactory.COL_INK, true)
		draw_rect(ghost, Color("ffffff", 0.96), true)
		draw_rect(ghost, ThemeFactory.COL_KLEIN, false, 2.0)
		_draw_cell_item(ghost, _grid_map[_drag_from_cell], cs, font)

	# 6. Combat Lock Archival Stamp
	if not _editable and font:
		var stamp := Rect2(frame.end.x - 154, frame.position.y - 13, 154, 16)
		draw_rect(stamp, ThemeFactory.COL_INK, true)
		draw_string(font, Vector2(stamp.position.x + 6, stamp.end.y - 4), "L O C K   /   阵型实时供能", HORIZONTAL_ALIGNMENT_LEFT, 144, 10, ThemeFactory.COL_PAPER_CARD)

func _draw_cell_item(rect: Rect2, item: Dictionary, cs: float, font: Font) -> void:
	var kind := str(item.get("kind", "MODULE"))
	var tid := int(item.get("template_id", 0))
	var active := bool(item.get("active", false))
	var insured := bool(item.get("insured", false))
	var cracked := bool(item.get("cracked", false))
	var stacks := int(item.get("refine_stacks", 0))

	# Editorial Left Status Stripe (Klein Blue when active, Ochre for relic, Crimson if cracked!)
	if kind == "MODULE" and active:
		draw_rect(Rect2(rect.position.x + 1.5, rect.position.y + 1.5, 3.5, cs - 3.0), ThemeFactory.COL_KLEIN, true)
	elif kind == "RELIC":
		draw_rect(Rect2(rect.position.x + 1.5, rect.position.y + 1.5, 3.5, cs - 3.0), ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_OCHRE, true)

	var tex: Texture2D = _icons.get(tid, null)
	if tex != null:
		var pad := maxf(4.0, cs * 0.09)
		var bottom_reserve := 15.0 if cs >= 58.0 else 4.0
		var icon_sz := minf(cs - pad * 2.0, cs - pad - bottom_reserve)
		var icon_pos := Vector2(rect.position.x + (cs - icon_sz) * 0.5, rect.position.y + maxf(2.0, (cs - bottom_reserve - icon_sz) * 0.5))
		var tint := Color.WHITE if (active or kind == "RELIC") else Color(0.75, 0.75, 0.78, 0.62)
		if cracked:
			tint = Color(1.0, 0.72, 0.74, 0.92)
		draw_texture_rect(tex, Rect2(icon_pos, Vector2(icon_sz, icon_sz)), false, tint)

	if font and cs >= 58.0:
		var label_txt := ""
		var label_col := ThemeFactory.COL_INK if active else ThemeFactory.COL_MUTED
		if kind == "RELIC":
			var rdef: Dictionary = _relic_defs.get(tid, {})
			var nm := str(rdef.get("name", "奇物")).left(4)
			label_txt = ("%s★%d" % [nm, stacks]) if stacks > 0 else nm
			label_col = ThemeFactory.COL_CRIMSON if cracked else Color("5c4b14")
		else:
			var mdef: Dictionary = _module_defs.get(tid, {})
			label_txt = str(mdef.get("name", "模块"))
		var fsz := 13 if cs >= 90.0 else (11 if cs >= 76.0 else 10)
		draw_string(font, Vector2(rect.position.x + 2, rect.end.y - 4), label_txt, HORIZONTAL_ALIGNMENT_CENTER, int(cs - 4), fsz, label_col)
	elif font and kind == "RELIC" and stacks > 0:
		draw_string(font, Vector2(rect.position.x + 5, rect.end.y - 3), "★%d" % stacks, HORIZONTAL_ALIGNMENT_LEFT, int(cs - 6), 10, Color("5c4b14"))

	if kind == "RELIC" and cracked and font:
		draw_string(font, Vector2(rect.position.x + 6, rect.position.y + 13), "裂", HORIZONTAL_ALIGNMENT_LEFT, 18, 10, ThemeFactory.COL_CRIMSON)
	if insured and _vault_lock_tex != null:
		var lsz := clampf(cs * 0.24, 13.0, 20.0)
		draw_texture_rect(_vault_lock_tex, Rect2(Vector2(rect.end.x - lsz - 3.0, rect.position.y + 3.0), Vector2(lsz, lsz)), false)
	elif kind == "RELIC":
		var rdef: Dictionary = _relic_defs.get(tid, {})
		if not bool(rdef.get("insurable", true)) and font:
			draw_string(font, Vector2(rect.end.x - 24.0, rect.position.y + 13.0), "禁保", HORIZONTAL_ALIGNMENT_RIGHT, 22, 9, ThemeFactory.COL_CRIMSON)
	elif kind == "MODULE" and not active and font:
		var tag := Rect2(rect.end.x - 29, rect.position.y + 1, 28, 15)
		draw_rect(tag, ThemeFactory.COL_CRIMSON)
		draw_string(font, tag.position + Vector2(0, 11), "断电", HORIZONTAL_ALIGNMENT_CENTER, 28, 10, Color.WHITE)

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
		var inset := _cell_rect(fc).size.x * 0.44
		var start := p1 + dir * inset
		var stop := p2 - dir * inset
		var kind := str(lk.get("kind", ""))
		var col := ThemeFactory.COL_KLEIN
		if kind == "REFINE_RELIC":
			col = ThemeFactory.COL_OCHRE
		elif kind == "CURSE_TURRET":
			col = ThemeFactory.COL_CRIMSON
		elif kind == "POWER_SOURCE":
			col = ThemeFactory.COL_INK

		if dist_cells >= 2:
			var perp := Vector2(-dir.y, dir.x) * 12.0
			var mid := (start + stop) * 0.5 + perp
			draw_polyline(PackedVector2Array([start, mid, stop]), ThemeFactory.COL_KLEIN, 2.2)
			if not is_preview:
				var t := fposmod(_link_time * 1.1 + float(fc + tc) * 0.13, 1.0)
				var q := start.lerp(mid, t).lerp(mid.lerp(stop, t), t)
				draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), ThemeFactory.COL_KLEIN, true)
				draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE, true)
		elif is_preview:
			draw_dashed_line(start, stop, ThemeFactory.COL_KLEIN, 2.2, 5.0)
			draw_rect(Rect2(stop - Vector2(3, 3), Vector2(6, 6)), ThemeFactory.COL_KLEIN, true)
		else:
			draw_line(start, stop, col * Color(1, 1, 1, 0.82), 1.8)
			var t := fposmod(_link_time * 1.2 + float(fc + tc) * 0.17, 1.0)
			var pt := start.lerp(stop, t)
			draw_rect(Rect2(pt - Vector2(2.5, 2.5), Vector2(5, 5)), col, true)
			draw_circle(stop, 2.5, col)
