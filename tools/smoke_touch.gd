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
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(2340, 1080), Vector2(1024, 768), Vector2(720, 1280), Vector2(390, 844), Vector2(844, 390)]:
		var safe := Rect2(54, 17, pixels.x - 90, pixels.y - 47) if pixels.x >= pixels.y else Rect2(0, 54, pixels.x, pixels.y - 88)
		var layout := adapter.safe_layout(pixels, safe)
		var scale: float = minf(pixels.x / 1280.0, pixels.y / 720.0) * layout.factor
		var usable := pixels / scale - Vector2(layout.left + layout.right, layout.top + layout.bottom)
		var design: Vector2 = layout.design
		if usable.x < design.x - 2.0 or usable.y < design.y - 2.0:
			return _fail("physical safe area must contain the logical playfield for %s" % pixels)
		if safe.position.x > 0.0 and layout.left * scale < safe.position.x - 0.05:
			return _fail("left safe inset undersized for %s" % pixels)
		if safe.position.y > 0.0 and layout.top * scale < safe.position.y - 0.05:
			return _fail("top safe inset undersized for %s" % pixels)
	var home: HomeScreen = main._hub_view
	home.set_insets({"left": 64, "top": 24, "right": 48, "bottom": 32})
	var visible := Rect2(64, 24, home.size.x - 112, home.size.y - 56)
	for widget in [home._left, home._right, home.launch, home.workshop, home.archive, home.settings, home.leave]:
		if not visible.encloses(widget.get_rect()):
			return _fail("home action outside the safe area")
	var orig_size := main.size
	main.size = Vector2(540, 1168)
	var p_insets := {"left": 0, "top": 62, "right": 0, "bottom": 42, "portrait": true}
	main._responsive.apply(p_insets, main.size)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var p_visible := Rect2(0, 62, 540, 1168 - 104)
	for widget in [home._left, home._right, home.launch, home.workshop, home.archive, home.settings, home.leave]:
		if not p_visible.encloses(widget.get_rect()):
			return _fail("portrait home widget %s outside safe area: %s" % [widget.name, widget.get_rect()])
	if not main._layout_refs["stage_split"].vertical or not main._layout_refs["dock_box"].vertical:
		return _fail("portrait battle view must switch to vertical stack")
	var cs_sz: Vector2 = main._combat_stage.size
	if cs_sz.y <= 1.0 or cs_sz.x / cs_sz.y < 1.35 or cs_sz.x / cs_sz.y > 2.45:
		return _fail("portrait combat stage aspect distorted: %s" % cs_sz)
	var p_cell: float = float(main._grid_board._board_metrics()["cell"])
	if p_cell < 44.0:
		return _fail("portrait grid cell too small: %s" % p_cell)
	main.size = orig_size
	main._apply_safe_area_margins()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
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


func _tap_overload(main: Control, mobile: bool) -> bool:
	var target := _cell(11)
	var before: int = main._sim.last_seq
	_touch(target, true)
	if main._combat_stage.ascent.preview_slots.is_empty() or not _board._feedback._highlight.has(19) or _board._feedback._routes[11].fuse != 11:
		return _fail("Held cell did not highlight the source or identify its fuse")
	_touch(target, false, 0, true)
	if not _board._feedback._highlight.is_empty() or not main._combat_stage.ascent.preview_slots.is_empty():
		return _fail("Canceled tap left a branch lit")
	_touch(target, true)
	_drag(_cell(19))
	_touch(_cell(19), false)
	if main._sim.last_seq != before:
		return _fail("Canceled gesture consumed a charge")
	if mobile:
		_tap(target)
	else:
		_mouse(target, true)
		_mouse(target, false)
	var snapshot: Dictionary = main._last_snapshot
	if main._sim.last_seq != before + 1 or snapshot.overload_source_cell != 19 or snapshot.overload_charges != 2:
		return _fail("Expected one tap on the powered intermediary to overload its source")
	return true


func _check_geometry(main: Control) -> bool:
	var stage: Control = main._combat_stage
	var ribbon: Control = main._overload
	var boxes := []
	if main._extract_btn.is_visible_in_tree() or main._start_wave_btn.is_visible_in_tree() or main._bench_scroll.is_visible_in_tree():
		return _fail("Locked PREP controls should give way to the combat dock")
	for control in [stage, _board, ribbon, main._layout_refs.hud_stack]:
		var box: Rect2 = control.get_global_rect()
		if not control.is_visible_in_tree() or not main.get_global_rect().encloses(box):
			return _fail("Hidden or clipped control %s at %s in %s" % [control.name, box, main.size])
		for other in boxes:
			if box.intersects(other):
				return _fail("Overlapping battle controls %s and %s" % [box, other])
		boxes.append(box)
	var banner: Rect2 = stage.ascent.banner_rect(stage.size)
	if not stage.ascent.active or not Rect2(Vector2.ZERO, stage.size).encloses(banner):
		return _fail("Countdown outside the combat stage")
	return true


func _check_manual(main: Control) -> bool:
	var before: int = main._sim.last_seq
	var speed: int = main._combat_speed
	var left: int = main._sim.extraction_ticks_left
	main._layout_refs.help_btn.pressed.emit()
	main._process(1.4)
	if not main._help_overlay.visible or main._sim.last_seq != before or main._sim.extraction_ticks_left != left:
		return _fail("Opening the field manual must freeze combat and extraction")
	if not main._overlays._help_title.text.contains("暂停") or not main._overlays._help_close.text.contains("1×" if left else "3×"):
		return _fail("Manual must identify the effective speed, even during extraction")
	if main._battle_view.can_process():
		return _fail("Manual left battlefield effects or input active")
	main._on_android_back()
	if main._help_overlay.visible or not main._battle_view.can_process() or main._combat_speed != speed:
		return _fail("Manual lost combat speed or left the battlefield disabled")
	return true


func defend_return(main: Control, mobile: bool) -> bool:
	_view = main.get_viewport()
	_board = main._grid_board
	var sim: SimWorld = main._sim
	if not main._extract_btn.disabled or not main._extract_btn.text.contains("过 W2"):
		return _fail("W1 must advertise the closed W2 beacon")
	if mobile:
		main._dispatch_write("CMD_TOGGLE_INSURE", {"cell": 26})
		main._dispatch_write("CMD_PLACE_ITEM", {"instance_id": 12, "target_cell": 26})
		main._dock.undo.pressed.emit()
		if sim.grid[26].instance_id != 11 or not sim.grid[26].insured or main._dock.undo.visible:
			return _fail("Undo must restore the displaced relic and its insurance")
	else:
		var digest: String = sim.compute_state_hash()
		var free := sim.preview_cargo(11, -1, 26)
		var hazard := sim.preview_cargo(11, -1, 19)
		if free.count != 1 or free.delta != 0 or hazard.dps != 0 or hazard.delta >= 0 or sim.compute_state_hash() != digest:
			return _fail("Incorrect or mutating placement preview")
	for i in 3:
		await main.get_tree().process_frame
	for button in [main._extract_btn, main._start_wave_btn]:
		if not button.is_visible_in_tree() or not main.get_global_rect().encloses(button.get_global_rect()):
			return _fail("Clipped PREP action")
	main._start_wave_btn.pressed.emit()
	for i in 3:
		await main.get_tree().process_frame
	var old_speed: int = main._combat_speed
	main._combat_speed = 3
	if not _check_manual(main):
		return false
	main._combat_speed = old_speed
	if not _tap_overload(main, mobile):
		return false
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 80})
	_tap(_cell(19))
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 79})
	if main._overload.wait_ticks() != 17:
		return _fail("Heat warning should anticipate the end of cooldown")
	var before: int = sim.last_seq
	_tap(_cell(19))
	if sim.last_seq != before:
		return _fail("Premature tap bypassed the cooldown")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
	if not main._last_snapshot.overload_risky or main._overload._remaining > 0:
		return _fail("Stale denial obscures the third-tap burnout warning")
	main._overload.sync(main._last_snapshot, 3)
	if main._overload.wait_ticks() != 16 or not main._overload.readout()[1].contains("0.3"):
		return _fail("Speed-aware warning did not round to the next safe tick")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 15})
	if main._overload.wait_ticks() != 1 or not main._overload.readout()[0].contains("熔断"):
		return _fail("55.0% is risky")
	if mobile:
		main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
		if main._overload.wait_ticks() != 0 or not main._overload.readout()[0].contains("安全"):
			return _fail("54.8% must be visibly safe")
	_tap(_cell(19))
	if mobile:
		if main._last_snapshot.overload_ticks_left <= 0 or _board._juice._offline != -1:
			return _fail("First safe tick burned out")
	elif main._last_snapshot.overload_offline_cell != 11 or _board._juice._offline != 11:
		return _fail("No visible burnout on the lowest-tier cell")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	main._dispatch_write("CMD_PICK_REWARD", {"offer_index": 0})
	if main._extract_btn.disabled or not main._extract_btn.text.contains("启动归航"):
		return _fail("Missing W2 beacon")
	if not main._start_wave_btn.text.contains("过 W4") or not main._start_wave_btn.text.contains("2 波"):
		return _fail("W2 must show the next extraction window before accepting W3")
	var saved := FileAccess.get_file_as_string("user://save_v1.json")
	main._extract_btn.pressed.emit()
	for i in 3:
		await main.get_tree().process_frame
	if not sim.extraction_active or sim.extraction_ticks_left != 400 or not _check_geometry(main):
		return _fail("W2 extraction launch")
	if main._speed_btn.visible or main.get_node("/root/AudioManager")._bgm_mode != "battle":
		return _fail("Finale requires 1x combat music and clock")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 300})
	if not _tap_overload(main, mobile):
		return false
	if saved != FileAccess.get_file_as_string("user://save_v1.json"):
		return _fail("Combat overwrote the PREP save")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 99})
	if sim.extraction_ticks_left != 1 or not sim.summary.is_empty():
		return _fail("Premature settlement")
	if not _check_manual(main):
		return false
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
	if sim.phase != "RUN_SUMMARY" or sim.summary.outcome != "EXTRACTED_EARLY" or not main._summary_overlay.visible:
		return _fail("Return failed to reach settlement")
	print("[SMOKE_M5 PASS] W2 beacon, tap, 400 ticks, receipt. portrait=", mobile)
	return true
