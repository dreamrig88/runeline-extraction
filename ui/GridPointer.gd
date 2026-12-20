extends Control
## One captured pointer for both sources. The committed cell always follows the
## fingertip, the lifted ghost is purely visual. Nothing is written on press.
const IDLE := -2
const MOUSE := -1
const DRAG_THRESHOLD := 12.0
const GOLD := Color("bc8d27")
var guided := false
var _board: RuneGridBoard
var _pointer := IDLE
var _origin := Vector2.ZERO
var _position := Vector2.ZERO
var _card: Button
var _item := {}
var _pressed_cell := -1
var _scroll: ScrollContainer
var _scroll_start := 0
var _scrolling := false
var _moved := false
var _scan_cell := -1
var _remaining: Array[int] = []
var _recommended := {}

func bind_board(board: RuneGridBoard) -> void:
	_board = board
	name = "GridPointer"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 1
	set_process(false)
	board.visibility_changed.connect(cancel)
	board.resized.connect(cancel)

func bind_card(button: Button, item: Dictionary) -> void:
	# The button retains keyboard activation. Its pointer surface captures a
	# swipe before ScrollContainer or Button can turn it into a click.
	var surface := Control.new()
	button.add_child(surface)
	surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	surface.mouse_filter = MOUSE_FILTER_STOP
	surface.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	surface.tooltip_text = button.tooltip_text
	surface.gui_input.connect(route.bind(surface, button, item))
	surface.tree_exiting.connect(func() -> void:
		if _card == button:
			cancel()
	)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and _board:
		cancel()

func route(event: InputEvent, surface: Control, button: Button = null, item := {}) -> void:
	# Godot can synthesize touch from mouse AND mouse from touch. Only consume
	# the original stream; secondary fingers cannot release another drag.
	if event.device == InputEvent.DEVICE_ID_EMULATION or (not _board._editable and (button or not _board._combat)):
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var id: int = event.index if touch else MOUSE
	if _pointer != IDLE and _pointer != id:
		return
	var pos: Vector2 = _board.get_global_transform_with_canvas().affine_inverse() * (surface.get_global_transform_with_canvas() * event.position)
	if _board._combat:
		_route_overload(event, id, pos)
		return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _pointer == IDLE and not button and not guided:
			var hit := _board._hit_cell(pos)
			if _board._grid_map.has(hit):
				_board.remove_requested.emit(hit)
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _pointer != IDLE:
			_motion(pos)
		elif not touch and not button:
			_hover(pos)
		return
	surface.accept_event()
	if event.is_canceled():
		cancel()
	elif event.is_pressed() and _pointer == IDLE:
		_pressed_cell = _board._hit_cell(pos)
		if not button and _pressed_cell < 0:
			return
		_origin = pos
		_position = pos
		_pointer = id
		_card = button
		_item = item if button else _board._grid_map.get(_pressed_cell, {})
		if button:
			_scroll = button.get_parent().get_parent() as ScrollContainer
			_scroll_start = _scroll.scroll_horizontal if _scroll else 0
		else:
			_hover(pos)
			queue_redraw()
	elif _pointer == id:
		_release(pos)

func _route_overload(event: InputEvent, id: int, pos: Vector2) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _pointer == id and pos.distance_to(_origin) > DRAG_THRESHOLD:
			_moved = true
			_board._feedback.press(-1)
		return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	_board.accept_event()
	if event.is_canceled():
		cancel()
	elif event.is_pressed() and _pointer == IDLE:
		_pointer = id
		_origin = pos
		_pressed_cell = _board._hit_cell(pos)
		_board._feedback.press(_pressed_cell)
	elif not event.is_pressed() and _pointer == id:
		var hit := _board._hit_cell(pos)
		var tap := not _moved and hit == _pressed_cell and pos.distance_to(_origin) <= DRAG_THRESHOLD
		cancel()
		if tap and _board._grid_map.has(hit):
			_board.overload_requested.emit(hit)

func _motion(pos: Vector2) -> void:
	var travel := pos - _origin
	# A diagonal drag can initially look horizontal on a wide bench.
	if _scrolling and travel.y < -42.0:
		_scroll.scroll_horizontal = _scroll_start
		_scrolling = false
		_moved = false
	if not _moved and travel.length() >= DRAG_THRESHOLD:
		_moved = true
		if _is_swipe(travel):
			_scrolling = true
		elif not _item.is_empty():
			_board._bench_drag = _card != null
			_board._dragging = not _board._bench_drag
			_board._drag_from_cell = _pressed_cell if _board._dragging else -1
			_board._on_mouse_exited()
			AudioManager.play_sfx("sfx_pick", 1.05)
	if _scrolling:
		_scroll.scroll_horizontal = _scroll_start - roundi(travel.x)
	elif _board._dragging or _board._bench_drag:
		_position = pos
		_hover(pos)
		queue_redraw()
		_board.queue_redraw()

func _is_swipe(travel: Vector2) -> bool:
	if _pointer == MOUSE or not _scroll or absf(travel.y) > 28.0:
		return false
	var bar := _scroll.get_h_scroll_bar()
	return bar.max_value > bar.page and absf(travel.x) > absf(travel.y) * 1.3

func _source() -> int:
	if _board._bench_drag:
		return -1
	return _board._drag_from_cell if _board._dragging else _board._selected_cell

func _bench_id() -> int:
	if _board._dragging:
		return -1
	return int(_item.instance_id) if _board._bench_drag else _board._selected_bench_id

func _hover(pos: Vector2) -> void:
	_position = pos
	var cell := _board._hit_cell(pos)
	if guided and (_source() != 11 or cell != 10):
		_board._on_mouse_exited()
		return
	if cell == _board._last_hover_cell:
		return
	var source := _source()
	var bench := _bench_id()
	if cell < 0 or cell == source or (source < 0 and bench < 1):
		_board._on_mouse_exited()
		return
	_board._last_hover_cell = cell
	_board._feedback.preview(bench, source, cell)
	_board.preview_requested.emit("BENCH" if bench > 0 else "GRID", bench, source, cell)
	_board.queue_redraw()
	queue_redraw()

func _release(pos: Vector2) -> void:
	var target := _board._hit_cell(pos)
	var source := _source()
	var bench := _bench_id()
	var drag := _board._dragging or _board._bench_drag
	var tap := not _moved and pos.distance_to(_origin) < DRAG_THRESHOLD
	var card := _card
	var same_cell := target == _pressed_cell
	cancel()
	if guided:
		if bench > 0 or target not in [10, 11]:
			return
		if (source < 0 and target != 11) or source == 10:
			return
	if tap and card and target < 0:
		card.pressed.emit()
		return
	if target < 0 or not (drag or (tap and same_cell)):
		return
	if bench > 0 or (source >= 0 and source != target):
		_board.clear_selection()
		_board._juice.trigger_snap(target)
		if bench > 0:
			_board.place_requested.emit(bench, target)
		else:
			if _board._grid_map.has(target):
				_board._juice.trigger_snap(source)
			_board.move_requested.emit(source, target)
	elif tap and _board._grid_map.has(target):
		_board._selected_cell = -1 if target == source else target
		_board.cell_selected.emit(_board._selected_cell)
		_board.queue_redraw()

func cancel() -> void:
	_board._feedback.press(-1)
	_pointer = IDLE
	_card = null
	_scroll = null
	_item = {}
	_scrolling = false
	_moved = false
	_pressed_cell = -1
	_board._dragging = false
	_board._bench_drag = false
	_board._drag_from_cell = -1
	_board._on_mouse_exited()
	_board.queue_redraw()
	queue_redraw()

func _scan(source: int) -> void:
	if source == _scan_cell:
		return
	_scan_cell = source
	_recommended.clear()
	_remaining.clear()
	if source >= 0 and _board.preview_query.is_valid():
		_remaining.assign(_board._unlocked_cells)
	set_process(not _remaining.is_empty())

func _process(_delta: float) -> void:
	# Spread read-only swap previews over several frames on large boards.
	var start := Time.get_ticks_usec()
	while not _remaining.is_empty() and Time.get_ticks_usec() - start < 1300:
		var cell: int = _remaining.pop_back()
		if cell == _scan_cell:
			continue
		var p: Dictionary = _board.preview_query.call("GRID", -1, _scan_cell, cell)
		if not p.get("valid", false) or (p.current_dps_milli > 0 and p.preview_dps_milli == 0):
			continue
		if p.delta_dps_milli > 0 or p.delta_splash_dps_milli > 0 or p.delta_refine_gain > 0:
			_recommended[cell] = true
			_board.queue_redraw()
	set_process(not _remaining.is_empty())

func draw_targets() -> void:
	if _board._combat:
		_board._feedback.draw_branches()
		return
	var source := _source()
	_scan(-1 if guided else source)
	var bench := _bench_id()
	if not _board._editable or (source < 0 and bench < 1):
		return
	var best := int(_board.build_hints.get(bench, {}).get("cell", -1))
	for cell in _board._unlocked_cells:
		if cell == source or (guided and (source != 11 or cell != 10)):
			continue
		var rect := _board._cell_rect(cell)
		var hot := cell == _board._last_hover_cell
		var recommended := cell == best if bench > 0 else _recommended.has(cell)
		var ink := GOLD if recommended else ThemeFactory.COL_KLEIN
		if hot:
			ink = _board._feedback.ink()
		_board.draw_rect(rect.grow(-2), Color(ink, 0.95 if hot or recommended else 0.48), false, 2.5 if hot else 1.5)
		if recommended:
			var pin := rect.position + Vector2(9, 9)
			_board.draw_circle(pin, 7.0, GOLD)
			ThemeFactory.registration(_board, pin, Color.WHITE, 3)
		if hot:
			GridJuiceLayer.draw_corner_brackets(_board, rect.grow(2), 11, ink, 3)
			_board._feedback.draw_target(rect)

func _draw() -> void:
	if _board._combat:
		_board._feedback.draw_press(self)
		return
	if _board._last_hover_cell >= 0 and not _board._feedback.placement.is_empty():
		var carried: Dictionary = _item if _board._bench_drag or _board._dragging else _board._grid_map.get(_source(), {})
		var tid := int(carried.get("template_id", _board._selected_bench_template))
		_board._feedback.draw_placement(self, tid)
		return
	if _pointer != IDLE and not _moved and _card == null and not _item.is_empty() and not guided:
		_board._feedback.draw_inspection(self, _pressed_cell)
		return
	if not (_board._dragging or _board._bench_drag):
		return
	var side := clampf(float(_board._board_metrics().cell) * 0.76, 38.0, 68.0)
	var lift := side * 0.5 + 24.0 if _pointer != MOUSE else 12.0
	var center := _position + Vector2(0, -lift)
	var rect := Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size), Color(ThemeFactory.COL_INK, 0.56))
	draw_rect(rect, Color(Color.WHITE, 0.92))
	draw_rect(rect, ThemeFactory.COL_KLEIN, false, 2)
	var icon := _board.get_icon_for_template(int(_item.template_id))
	if icon:
		draw_texture_rect(icon, rect.grow(-4), false)
