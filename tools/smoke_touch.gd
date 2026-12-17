extends RefCounted
## Use the same PREP scene, isolated user files and exit code as smoke_ui.
## Events enter the viewport to cover GUI capture and coordinate transforms.
var _view: Viewport
var _board: RuneGridBoard

func _touch(pos: Vector2, down: bool, index := 0, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = pos
	event.index = index
	event.pressed = down
	event.canceled = canceled
	_view.push_input(event, true)

func _drag(pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = pos
	_view.push_input(event, true)

func _mouse(pos: Vector2, down: bool, right := false, device := 0) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	event.device = device
	_view.push_input(event, true)

func _mouse_drag(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	_view.push_input(event, true)

func _cell(index: int) -> Vector2:
	return _board.get_global_transform_with_canvas() * _board._cell_rect(index).get_center()

func _tap(pos: Vector2) -> void:
	_touch(pos, true)
	_touch(pos, false)

func _fail(reason: String) -> bool:
	printerr("[SMOKE_TOUCH FAIL] " + reason)
	return false

func exercise(main: Control) -> bool:
	var adapter := preload("res://platform/PlatformAdapter.gd")
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(2340, 1080), Vector2(1024, 768), Vector2(720, 1280)]:
		var safe := Rect2(54, 17, pixels.x - 90, pixels.y - 47)
		var layout := adapter.safe_layout(pixels, safe)
		var scale: float = minf(pixels.x / 1280, pixels.y / 720) * layout.factor
		var usable := pixels / scale - Vector2(layout.left + layout.right, layout.top + layout.bottom)
		if usable.x < 1278 or usable.y < 718 or layout.left * scale < 53.99:
			return _fail("physical safe area must contain the logical playfield")
	var home: HomeScreen = main._hub_view
	home.set_insets({"left": 64, "top": 24, "right": 48, "bottom": 32})
	var visible := Rect2(64, 24, home.size.x - 112, home.size.y - 56)
	for widget in [home._left, home._right, home.launch, home.workshop, home.archive, home.settings, home.leave]:
		if not visible.encloses(widget.get_rect()):
			return _fail("home action outside the safe area")
	main._apply_safe_area_margins()
	_view = main.get_viewport()
	_board = main._grid_board
	var sim: SimWorld = main._sim
	var before := sim.last_seq
	var card: Button = main._bench_box.get_child(0)
	var start := card.get_global_rect().get_center()
	var item := int(sim.bench[0].instance_id)
	_touch(start, true)
	_mouse(start, true, false, InputEvent.DEVICE_ID_EMULATION)
	_mouse(start, false, false, InputEvent.DEVICE_ID_EMULATION)
	_touch(start, false)
	if _board._selected_bench_id != item:
		return _fail("tap should select bench card once")
	_touch(_cell(26), true)
	_touch(_cell(10), true, 1)
	_touch(_cell(10), false, 1)
	if sim.last_seq != before:
		return _fail("press or secondary finger wrote a command")
	_touch(_cell(26), false, 0, true)
	if sim.last_seq != before or _board._selected_bench_id != item:
		return _fail("canceled drop changed selection or state")
	_tap(_cell(26))
	if sim.last_seq != before + 1 or sim.grid[26].instance_id != item:
		return _fail("tap-to-place")
	_tap(_cell(26))
	if main._selected_grid_cell != 26 or not main._remove_btn.visible:
		return _fail("inspect and unload")
	_tap(_cell(19))
	if sim.grid[19].instance_id != item or sim.last_seq != before + 2:
		return _fail("tap-to-swap")
	_tap(_cell(26))
	for i in 8:
		await main.get_tree().process_frame
	if not _board._pointer._recommended.has(19) or sim.last_seq != before + 2:
		return _fail("real DAG recommendation or preview purity")
	_touch(_cell(26), true)
	_drag(_cell(19))
	if not _board._dragging or _board._preview_links.is_empty():
		return _fail("drag preview")
	_touch(_cell(19), false)
	if sim.grid[26].instance_id != item or sim.last_seq != before + 3:
		return _fail("touch drag swap")
	_mouse(_cell(26), true, true)
	_mouse(_cell(26), false, true)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	if sim.grid[26] != null or sim.last_seq != before + 4:
		return _fail("right click unload")
	card = main._bench_box.get_child(0)
	start = card.get_global_rect().get_center()
	_touch(start, true)
	_drag(start + Vector2(0, -42))
	_drag(_cell(26))
	if not _board._bench_drag or _board._last_hover_cell != 26:
		return _fail("bench drag capture or offset")
	_touch(_cell(26), false)
	if sim.grid[26].instance_id != item or sim.last_seq != before + 5:
		return _fail("bench drag placement")
	_mouse(_cell(26), true)
	_mouse(_cell(26), false)
	if not main._remove_btn.visible:
		return _fail("mouse inspect")
	main._remove_btn.pressed.emit()
	if sim.grid[26] != null or sim.last_seq != before + 6:
		return _fail("unload action")
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	card = main._bench_box.get_child(0)
	start = card.get_global_rect().get_center()
	_mouse(start, true)
	_mouse_drag(_cell(26))
	_mouse(_cell(26), false)
	if sim.grid[26] == null or sim.last_seq != before + 7:
		return _fail("mouse drag placement")
	_mouse(_cell(26), true)
	_mouse_drag(Vector2(10, 10))
	_mouse(Vector2(10, 10), false)
	if _board._dragging or sim.last_seq != before + 7:
		return _fail("releasing outside must cancel drag")
	_mouse(_cell(26), true, true)
	_mouse(_cell(26), false, true)
	var layout := {}
	for g in main._last_snapshot.grid:
		layout[g.cell] = g.instance_id
	for cell in layout:
		_mouse(_cell(cell), true, true)
		_mouse(_cell(cell), false, true)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	if not sim.metrics.links.is_empty() or not _board._juice._resonance.is_empty():
		return _fail("stale power links")
	card = main._bench_box.get_child(2)
	start = card.get_global_rect().get_center()
	var swipe := start - Vector2(120, 0)
	before = sim.last_seq
	_touch(start, true)
	_drag(swipe)
	_touch(swipe, false)
	var bar: HScrollBar = main._bench_scroll.get_h_scroll_bar()
	if (bar.max_value > bar.page and bar.value <= 0) or sim.last_seq != before or _board._selected_bench_id > 0:
		return _fail("swipe should only scroll the bench")
	main._bench_scroll.scroll_horizontal = 0
	await main.get_tree().process_frame
	start = card.get_global_rect().get_center()
	_touch(start, true)
	_drag(start + Vector2(16, -6))
	_drag(_cell(19))
	if not _board._bench_drag or _board._last_hover_cell != 19:
		return _fail("diagonal swipe should turn into a drag above the tray")
	_touch(_cell(19), false, 0, true)
	if sim.last_seq != before:
		return _fail("cancelled diagonal drag")
	for cell in layout:
		main._dispatch_write("CMD_PLACE_ITEM", {"instance_id": layout[cell], "target_cell": cell})
	if _board._juice._resonance.is_empty():
		return _fail("fully powered routes should resonate")
	print("[SMOKE_TOUCH PASS] Capture, cancellation, tap, swap, preview, drag, unload, swipe.")
	return true
