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
	guide.check_phase("PREP")
	await view.get_tree().process_frame
	await view.get_tree().process_frame
	if guide._step != 1 or not guide.is_visible():
		return _fail("initial spotlight")
	var origin := board.get_global_transform_with_canvas() * board._cell_rect(10).get_center()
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
	for cell in [10, 26]:
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.pressed = pressed
			event.position = board.get_global_transform_with_canvas() * board._cell_rect(cell).get_center()
			view.push_input(event, true)
	if main._sim.last_seq != seq + 1 or guide._step != 2 or not guide.overlay._title.text.contains("双路"):
		return _fail("tap through tutorial did not activate both catalysts")
	guide.overlay._next.pressed.emit()
	if guide.paused or guide._step != 3 or main._sim.phase != "COMBAT":
		return _fail("first combat must play without pausing")
	guide.overlay._skip.pressed.emit()
	if guide.is_visible() or guide.pending or not TutorialOverlay.seen():
		return _fail("skipping must dismiss and persist")
	guide.replay()
	for i in 3:
		guide.overlay._next.pressed.emit()
	if guide.is_visible() or guide.paused or main._sim.last_seq != seq + 2:
		return _fail("replay mutated the run or left combat paused")
	print("[SMOKE_BUILDS PASS] Guided tap, two incoming links, combat, skip and replay.")
	return true
