class_name TutorialController
extends RefCounted
## Three spotlights. Only the first-run actions issue real commands, replays are read-only.

var overlay: TutorialOverlay
var paused := false
var pending := false

var _step := 0
var _replay := false
var _first_combat_elapsed := 0.0
var _fresh_run := false
var _before_dps := 0
var _staged_here := false

var _ctx: Dictionary = {}
var _snapshot_getter: Callable = Callable()

func _init() -> void:
	overlay = TutorialOverlay.new()
	overlay.advance.connect(_advance)
	overlay.skip.connect(finish)
	pending = DisplayServer.get_name() != "headless" and not TutorialOverlay.seen()

func configure(ctx: Dictionary, snapshot_getter: Callable, _relic_card_getter: Callable) -> void:
	_ctx = ctx
	_snapshot_getter = snapshot_getter

func is_visible() -> bool:
	return overlay != null and overlay.visible

func make_button() -> Button:
	var btn := Button.new()
	btn.text = "玩法教学"
	btn.custom_minimum_size = Vector2(78, 30)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.style_primary_button(btn, ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, ThemeFactory.COL_KLEIN_DEEP)
	btn.pressed.connect(replay)
	return btn

func reset_run() -> void:
	_staged_here = false
	_fresh_run = pending
	_before_dps = 0
	_first_combat_elapsed = 0.0

func tick_combat(delta: float) -> void:
	if pending and not _replay and _step == 3:
		_first_combat_elapsed += delta
		if _first_combat_elapsed >= 4.0:
			finish()

func replay() -> void:
	_ctx.grid_board._pointer.cancel()
	var settings_overlay := _ctx.get("settings_overlay") as Control
	if settings_overlay != null:
		settings_overlay.hide()
	_replay = true
	show_step(1)

func _starter(snap: Dictionary, staged := false) -> bool:
	# On a resumed game never move a player's custom formation.
	var layout := {}
	for item in snap.grid:
		layout[item.cell] = item.template_id
	if staged:
		if layout.get(11) != 200202 or layout.get(10) != 200101:
			return false
		layout[10] = 200202
		layout[11] = 200101
	if layout.size() != _ctx.rules.starter_default_layout.size():
		return false
	for slot in _ctx.rules.starter_default_layout:
		if layout.get(int(slot.cell)) != int(_ctx.rules.starter_module_ids[int(slot.slot_index)]):
			return false
	return layout.get(10) == 200202 and not layout.has(26)

func check_phase(phase: String) -> void:
	if not pending or _replay or _ctx.help_overlay.visible or _ctx.transition.blocks_tutorial():
		return
	var snap: Dictionary = _snapshot_getter.call()
	if int(snap.wave) != 1 or phase not in ["PREP", "COMBAT"]:
		finish()
		return
	if phase == "COMBAT":
		if _step != 3:
			show_step(3)
		return
	# Stage a disconnected tower only on a fresh tutorial run. The normal move
	# dispatch refreshes the view synchronously and re-enters check_phase.
	if _step == 0 and _fresh_run and _starter(snap):
		_fresh_run = false
		_staged_here = true
		_ctx.move.call(10, 11)
		return
	if _step == 0:
		if _staged_here:
			TutorialOverlay.merge_preferences({"tutorial_swap_hash": snap.state_hash})
		else:
			var marker := str(TutorialOverlay._preferences().get("tutorial_swap_hash", ""))
			_staged_here = marker == snap.state_hash or (not marker.is_empty() and marker == _ctx.previous_hash.call())
		if _staged_here and _starter(snap, true):
			_before_dps = snap.total_dps_milli
			show_step(1)
		else:
			show_step(2)
	elif _step == 1 and _starter(snap):
		show_step(2)

func show_step(step: int) -> void:
	_step = step
	var stage: Control = _ctx.combat_stage
	paused = _replay and _snapshot_getter.call().phase == "COMBAT"
	stage.set_process(not paused)
	var board: RuneGridBoard = _ctx.grid_board
	board._pointer.guided = step == 1 and not _replay
	var targets: Array[Control] = []
	var anchor: Control = null
	if _ctx.battle_view.visible:
		anchor = board if step == 3 else stage
		if step == 1:
			targets = [board]
		elif step == 2:
			targets = [board, _ctx.telemetry_lbl, _ctx.start_btn]
		else:
			targets = [stage, _ctx.top_hp_lbl, _ctx.speed_btn]
	var action := ["帮我放", "开始第一波", "自由交火"][step - 1] as String
	if _replay:
		action = "下一步" if step < 3 else "完成教学"
	overlay.present(step, targets, anchor, board, _ctx.rules, action, not _replay)
	if not _replay and step == 2:
		var snap: Dictionary = _snapshot_getter.call()
		var links := 0
		for link in snap.links:
			if link.to_cell == 10 and link.kind == "BUFF_TURRET":
				links += 1
		overlay.show_link_result(links, _before_dps, snap.total_dps_milli)

func _advance() -> void:
	if _step == 3:
		finish()
	elif _replay:
		show_step(_step + 1)
	elif _step == 1 and _starter(_snapshot_getter.call(), true):
		_ctx.grid_board.clear_selection()
		_ctx.move.call(11, 10)
		_ctx.grid_board._juice.trigger_snap(10)
	elif _step == 2:
		_ctx.deploy.call()

func close() -> void:
	_ctx.grid_board._pointer.guided = false
	overlay.hide()
	paused = false
	_ctx.combat_stage.set_process(true)
	_replay = false
	_step = 0

func finish() -> void:
	var restore := _staged_here and pending and not _replay and _step == 1 and _starter(_snapshot_getter.call(), true)
	close()
	if pending:
		pending = false
		TutorialOverlay.mark_seen()
	if restore:
		_ctx.grid_board.clear_selection()
		_ctx.move.call(11, 10)
