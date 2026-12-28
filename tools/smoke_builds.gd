extends RefCounted
## Exercise first-run placement through the same viewport as the production board.
## The calling smoke_ui harness isolates user preferences and save data.

func _fail(reason: String) -> bool:
	printerr("[SMOKE_BUILDS FAIL] " + reason)
	return false


func exercise(main: Control) -> bool:
	var guide: TutorialController = main._tutorial_ctrl
	var board: RuneGridBoard = main._grid_board
	var view := main.get_viewport()
	var seq: int = main._sim.last_seq
	guide.pending = true
	guide.reset_run()
	guide.check_phase("PREP")
	# A controller recreated on resume has lost all in-memory tutorial flags.
	guide.close()
	guide._staged_here = false
	guide.check_phase("PREP")
	guide.overlay._skip.pressed.emit()
	if main._sim.grid[10].template_id != 200202 or main._sim.grid[11].template_id != 200101:
		return _fail("skipping the staged swap must restore the starter")
	if main._dock.undo.visible or not main._dock._inverse.is_empty():
		return _fail("skipping a tutorial must not offer to undo the automatic restore")
	seq = main._sim.last_seq
	TutorialOverlay.reset_tutorial_seen()
	guide.pending = true
	guide.reset_run()
	guide.check_phase("PREP")
	await view.get_tree().process_frame
	await view.get_tree().process_frame
	if guide._step != 1 or not guide.is_visible():
		return _fail("initial spotlight")
	if main._sim.last_seq != seq + 1 or main._sim.grid[11].template_id != 200202:
		return _fail("tutorial starter must disconnect the obelisk")
	seq = main._sim.last_seq
	var before: int = main._sim.metrics.total_dps_milli
	var origin := board.get_global_transform_with_canvas() * board._cell_rect(11).get_center()
	var outside := board.get_global_transform_with_canvas() * board._cell_rect(19).get_center()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = origin
	view.push_input(touch, true)
	var motion := InputEventScreenDrag.new()
	motion.position = outside
	view.push_input(motion, true)
	touch.pressed = false
	touch.position = outside
	view.push_input(touch, true)
	if main._sim.last_seq != seq or guide._step != 1:
		return _fail("off-target drop during guided deployment")
	for cell in [11, 10]:
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.pressed = pressed
			event.position = board.get_global_transform_with_canvas() * board._cell_rect(cell).get_center()
			view.push_input(event, true)
	if main._sim.last_seq != seq + 1 or guide._step != 2 or not guide.overlay._title.text.contains("双路"):
		return _fail("tap through tutorial did not activate both catalysts")
	var after: int = main._sim.metrics.total_dps_milli
	var gain := "DPS  %.1f → %.1f（+%d%%）" % [before / 1000.0, after / 1000.0, roundi(100.0 * (after - before) / before)]
	if after * 100 < before * 125 or not guide.overlay._body.text.contains(gain):
		return _fail("missing measured DPS gain: " + gain)
	print(gain)
	guide.overlay._next.pressed.emit()
	if guide.paused or guide._step != 3 or main._sim.phase != "COMBAT":
		return _fail("first combat must play without pausing")
	if not guide.is_visible() or not guide.overlay._card.visible or guide.overlay._skip.visible:
		return _fail("step 3 must show non-blocking live tip card without skip")
	if guide.overlay.mouse_filter != Control.MOUSE_FILTER_IGNORE or guide.overlay._has_point(board.get_global_transform_with_canvas() * board._cell_rect(19).get_center()):
		return _fail("step 3 live tip must leave overload controls exposed")
	guide.tick_combat(4.01)
	if not guide.is_visible() or TutorialOverlay.seen():
		return _fail("step 3 must not silently auto-dismiss or mark seen after 4s")
	guide.overlay._next.pressed.emit()
	if guide.is_visible() or guide.pending or not TutorialOverlay.seen():
		return _fail("dismissing step 3 live tip must retire and persist the guide")
	touch.position = board.get_global_transform_with_canvas() * board._cell_rect(19).get_center()
	touch.pressed = true
	view.push_input(touch, true)
	guide.replay()
	touch.pressed = false
	view.push_input(touch, true)
	if not guide.paused or main._sim.last_seq != seq + 2:
		return _fail("opening replay must cancel a held overload")
	for i in 3:
		guide.overlay._next.pressed.emit()
	if guide.is_visible() or guide.paused or main._sim.last_seq != seq + 2:
		return _fail("replay mutated the run or left combat paused")
	print("[SMOKE_BUILDS PASS] Guided tap, two incoming links, combat, skip and replay.")
	return true
