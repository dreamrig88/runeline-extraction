class_name TutorialController
extends RefCounted
## 5-step onboarding tutorial state machine extracted from scenes/Main.gd (M1-2).

var overlay: TutorialOverlay
var paused := false
var pending := false

var _step := 0
var _replay := false
var _first_combat_elapsed := 0.0
var _prep_explained := false
var _combat_explained := false

var _ctx: Dictionary = {}
var _snapshot_getter: Callable = Callable()
var _relic_card_getter: Callable = Callable()

func _init() -> void:
	overlay = TutorialOverlay.new()
	overlay.advance.connect(_advance)
	overlay.skip.connect(finish)
	pending = DisplayServer.get_name() != "headless" and not TutorialOverlay.seen()

func configure(ctx: Dictionary, snapshot_getter: Callable, relic_card_getter: Callable) -> void:
	_ctx = ctx
	_snapshot_getter = snapshot_getter
	_relic_card_getter = relic_card_getter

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
	_first_combat_elapsed = 0.0

func tick_combat(delta: float) -> void:
	if pending and not _combat_explained:
		_first_combat_elapsed += delta

func replay() -> void:
	var settings_overlay: Control = _ctx.get("settings_overlay") as Control
	if settings_overlay != null:
		settings_overlay.hide()
	_replay = true
	show_step(1)

func check_phase(phase: String) -> void:
	var help_overlay: Control = _ctx.get("help_overlay") as Control
	var transition: TransitionDirector = _ctx.get("transition") as TransitionDirector
	if not pending or overlay.visible:
		return
	if help_overlay != null and help_overlay.visible:
		return
	if transition != null and transition.is_busy():
		return
	var snap: Dictionary = _snapshot_getter.call() if _snapshot_getter.is_valid() else {}
	var wave := int(snap.get("wave", 0))
	if phase == "PREP" and wave == 1 and not _prep_explained:
		_prep_explained = true
		show_step(1)
	elif phase == "COMBAT" and wave == 1 and not _combat_explained:
		if _first_combat_elapsed >= 1.0 and not (snap.get("enemies", []) as Array).is_empty():
			_combat_explained = true
			show_step(4)
	elif phase == "PREP" and wave == 2:
		show_step(5)

func show_step(step: int) -> void:
	_step = step
	var snap: Dictionary = _snapshot_getter.call() if _snapshot_getter.is_valid() else {}
	var fighting := str(snap.get("phase", "")) == "COMBAT"
	paused = fighting and DisplayServer.get_name() != "headless"
	var combat_stage: Control = _ctx.get("combat_stage") as Control
	if combat_stage != null:
		combat_stage.set_process(not paused)

	var battle_view: Control = _ctx.get("battle_view") as Control
	var grid_board: RuneGridBoard = _ctx.get("grid_board") as RuneGridBoard
	var bench_scroll: ScrollContainer = _ctx.get("bench_scroll") as ScrollContainer
	var telemetry_lbl: Control = _ctx.get("telemetry_lbl") as Control
	var top_hp_lbl: Control = _ctx.get("top_hp_lbl") as Control
	var speed_btn: Control = _ctx.get("speed_btn") as Control
	var extract_btn: Control = _ctx.get("extract_btn") as Control

	var targets: Array[Control] = []
	var anchor: Control = null
	if battle_view != null and battle_view.visible:
		anchor = grid_board if step == 4 else combat_stage
		match step:
			1, 3: targets = [grid_board]
			2: targets = [bench_scroll, grid_board, telemetry_lbl]
			4: targets = [combat_stage, top_hp_lbl, speed_btn]
			5:
				targets = [grid_board, extract_btn]
				var relic_card: Variant = _relic_card_getter.call() if _relic_card_getter.is_valid() else null
				if relic_card is Control and is_instance_valid(relic_card):
					bench_scroll.scroll_horizontal = 0
					targets.append(relic_card as Control)
				else:
					targets.append(bench_scroll)
	var action := "下一步"
	if not _replay and step == 3:
		action = "开始整备"
	elif not _replay and step == 4:
		action = "继续交火"
	elif step == 5:
		action = "继续交火" if fighting else "完成教学"
	var rules: Dictionary = _ctx.get("rules", {})
	overlay.present(step, targets, anchor, grid_board, rules, action)

func _advance() -> void:
	if _step == 5:
		finish()
	elif _replay or _step < 3:
		show_step(_step + 1)
	else:
		close()

func close() -> void:
	overlay.hide()
	paused = false
	var combat_stage: Control = _ctx.get("combat_stage") as Control
	if combat_stage != null:
		combat_stage.set_process(true)
	_replay = false
	_step = 0

func finish() -> void:
	close()
	if pending:
		pending = false
		TutorialOverlay.mark_seen()
