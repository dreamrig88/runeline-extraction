class_name ResponsiveLayout
extends RefCounted
## Dual-orientation responsive layout manager for Desktop 16:9, Mobile Landscape, and Mobile Portrait.
## Re-flows Battle HUD, Stage/Grid split, Bottom Command Dock, and modal bounds without bloating Main.gd.

var _refs: Dictionary = {}
var _portrait := false
var _compact_land := false
var _initialized := false
var _combat := false
var _cards_unlocked := false

func configure(refs: Dictionary) -> void:
	_refs = refs
	_initialized = false

func is_portrait() -> bool:
	return _portrait

func apply(insets: Dictionary, viewport_size: Vector2) -> void:
	if _refs.is_empty():
		return
	var portrait := bool(insets.get("portrait", viewport_size.y > viewport_size.x * 1.05))
	var compact_land := (not portrait) and viewport_size.x < 1060.0
	var mode_changed := (not _initialized) or (portrait != _portrait) or (compact_land != _compact_land)
	_portrait = portrait
	_compact_land = compact_land
	_initialized = true

	var safe_margin: MarginContainer = _refs["safe_margin"]
	var min_x := 6 if portrait else 8
	var min_y := 4 if portrait else 6
	safe_margin.add_theme_constant_override("margin_top", maxi(min_y, int(insets.get("top", 0))))
	safe_margin.add_theme_constant_override("margin_bottom", maxi(min_y, int(insets.get("bottom", 0))))
	safe_margin.add_theme_constant_override("margin_left", maxi(min_x, int(insets.get("left", 0))))
	safe_margin.add_theme_constant_override("margin_right", maxi(min_x, int(insets.get("right", 0))))

	var hub_view: HomeScreen = _refs["hub_view"]
	hub_view.set_insets(insets)
	var title_intro: TitleIntroOverlay = _refs["title_intro"]
	title_intro.set_insets(insets)
	var overlays: BattleOverlays = _refs["overlays"]
	overlays.set_viewport_metrics(viewport_size, insets)
	for panel in _refs.get("home_panels", []):
		if is_instance_valid(panel) and panel.has_method("set_viewport_metrics"):
			panel.set_viewport_metrics(viewport_size, insets)

	var toast_lbl: Label = _refs["toast_lbl"]
	toast_lbl.anchor_left = 0.05 if portrait else 0.25
	toast_lbl.anchor_right = 0.95 if portrait else 0.75
	toast_lbl.anchor_top = 0.145 if portrait else 0.08
	toast_lbl.anchor_bottom = toast_lbl.anchor_top

	var grid_board: RuneGridBoard = _refs["grid_board"]
	grid_board.set_compact_layout(portrait)

	if mode_changed:
		_apply_battle_mode(portrait)
	_tune_battle_proportions(portrait, viewport_size, insets)

func _apply_battle_mode(portrait: bool) -> void:
	var battle_view: VBoxContainer = _refs["battle_view"]
	battle_view.add_theme_constant_override("separation", 4 if portrait else 6)

	var hud_stack: VBoxContainer = _refs["hud_stack"]
	var hud_row1: HBoxContainer = _refs["hud_row1"]
	var hud_row2: HBoxContainer = _refs["hud_row2"]
	var hud_row3: HBoxContainer = _refs["hud_row3"]
	var top_wave: Label = _refs["top_wave"]
	var top_hp: Label = _refs["top_hp"]
	var top_mult: Label = _refs["top_mult"]
	var telemetry: RichTextLabel = _refs["telemetry"]
	var speed_btn: Button = _refs["speed_btn"]
	var mute_btn: Button = _refs["mute_btn"]
	var tut_btn: Button = _refs["tut_btn"]
	var help_btn: Button = _refs["help_btn"]
	var dock: Control = _refs.get("dock", null)
	var portrait_cards := portrait and _combat and _cards_unlocked

	hud_stack.add_theme_constant_override("separation", 3 if portrait else 0)
	hud_row1.add_theme_constant_override("separation", 4 if (portrait or _compact_land) else 9)
	hud_row2.add_theme_constant_override("separation", 6 if portrait_cards else 8)
	hud_row2.visible = portrait
	hud_row3.visible = portrait

	if portrait:
		_place_children(hud_row1, [top_wave, mute_btn, tut_btn, help_btn])
		if portrait_cards:
			_place_children(hud_row2, [top_hp, top_mult, speed_btn])
			speed_btn.custom_minimum_size = Vector2(58, 40)
			speed_btn.add_theme_font_size_override("font_size", 14)
		else:
			_place_children(hud_row2, [top_hp, top_mult])
			if dock != null and speed_btn.get_parent() != dock.live:
				_move_to_dock_live(dock, speed_btn)
			speed_btn.custom_minimum_size = Vector2(62, 54)
			speed_btn.add_theme_font_size_override("font_size", 20)
		_place_children(hud_row3, [telemetry])
		top_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_wave.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top_wave.clip_text = true
		top_wave.add_theme_font_size_override("font_size", 13)
		top_hp.custom_minimum_size = Vector2(118, 32)
		top_hp.add_theme_font_size_override("font_size", 13)
		top_mult.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_mult.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top_mult.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top_mult.clip_text = portrait_cards
		top_mult.add_theme_font_size_override("font_size", 13)
		telemetry.custom_minimum_size = Vector2(0, 20)
		telemetry.add_theme_font_size_override("normal_font_size", 12)
		mute_btn.custom_minimum_size = Vector2(54, 40)
		tut_btn.custom_minimum_size = Vector2(60, 40)
		help_btn.custom_minimum_size = Vector2(54, 42)
	else:
		_place_children(hud_row1, [top_wave, top_hp, top_mult, telemetry, mute_btn, tut_btn, help_btn])
		if dock != null and speed_btn.get_parent() != dock.live:
			_move_to_dock_live(dock, speed_btn)
		top_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact_land else Control.SIZE_SHRINK_BEGIN
		top_wave.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if _compact_land else TextServer.OVERRUN_NO_TRIMMING
		top_wave.clip_text = _compact_land
		top_wave.add_theme_font_size_override("font_size", 12 if _compact_land else 14)
		top_hp.custom_minimum_size = Vector2(104 if _compact_land else 128, 30 if _compact_land else 34)
		top_hp.add_theme_font_size_override("font_size", 12 if _compact_land else 14)
		top_mult.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact_land else Control.SIZE_SHRINK_BEGIN
		top_mult.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		top_mult.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if _compact_land else TextServer.OVERRUN_NO_TRIMMING
		top_mult.clip_text = _compact_land
		top_mult.add_theme_font_size_override("font_size", 12 if _compact_land else 14)
		telemetry.custom_minimum_size = Vector2(108 if _compact_land else 280, 0)
		telemetry.add_theme_font_size_override("normal_font_size", 11 if _compact_land else 14)
		speed_btn.custom_minimum_size = Vector2(54 if _compact_land else 88, 50 if _compact_land else 54)
		speed_btn.add_theme_font_size_override("font_size", 16 if _compact_land else 20)
		mute_btn.custom_minimum_size = Vector2(48 if _compact_land else 62, 32 if _compact_land else 42)
		tut_btn.custom_minimum_size = Vector2(52 if _compact_land else 68, 32 if _compact_land else 42)
		help_btn.custom_minimum_size = Vector2(44 if _compact_land else 56, 32 if _compact_land else 42)

	var stage_split: BoxContainer = _refs["stage_split"]
	var combat_frame: PanelContainer = _refs["combat_frame"]
	var grid_panel: PanelContainer = _refs["grid_panel"]
	stage_split.vertical = portrait
	stage_split.add_theme_constant_override("separation", 6)
	combat_frame.size_flags_stretch_ratio = (0.60 if _combat else 0.56) if portrait else (1.52 if _combat else 1.35)
	grid_panel.size_flags_stretch_ratio = 1.0
	if not grid_panel.has_node("_tech_plate"):
		var plate := TechChrome.attach_grain_plate(grid_panel, 1, 8.0, true)
		plate.modulate.a = 0.22
		if plate.material is ShaderMaterial:
			(plate.material as ShaderMaterial).set_shader_parameter("rect_size", grid_panel.size)
	_refs.inspector.visible = not _combat
	hud_row3.visible = portrait and not _combat
	telemetry.visible = not (_combat and portrait)
	help_btn.text = "帮助"
	for button in [mute_btn, tut_btn, help_btn]:
		button.add_theme_font_size_override("font_size", 13 if _compact_land else 15)
		button.custom_minimum_size.y = 32 if _compact_land else (40 if portrait and button != help_btn else 42)
		ThemeFactory.style_primary_button(button, ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_LINE_SUBTLE)
	if portrait:
		top_wave.add_theme_font_size_override("font_size", 15)
		top_mult.add_theme_font_size_override("font_size", 13 if portrait_cards else 15)
		telemetry.add_theme_font_size_override("normal_font_size", 14)

	var bp_tag: Label = _refs["bp_tag"]
	var bp_row := bp_tag.get_parent() as HBoxContainer
	if bp_row != null:
		bp_row.visible = not _combat
		bp_row.add_theme_constant_override("separation", 3 if (_compact_land or portrait) else 4)
	if _compact_land:
		bp_tag.text = "蓝图"
		bp_tag.add_theme_font_size_override("font_size", 11)
		bp_tag.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 5.0, Vector2(5, 2), Color("38b6ff")))
		for btn: Button in _refs["bp_save_btns"]:
			btn.custom_minimum_size = Vector2(28, 26)
			btn.add_theme_font_size_override("font_size", 11)
			TechChrome.style_button(btn, "light", 4.0, Vector2(2, 2))
		for btn: Button in _refs["bp_load_btns"]:
			btn.custom_minimum_size = Vector2(36, 26)
			btn.add_theme_font_size_override("font_size", 11)
			btn.clip_text = true
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			TechChrome.style_button(btn, "light", 4.0, Vector2(2, 2))
	elif portrait:
		bp_tag.text = " + 蓝图 "
		bp_tag.add_theme_font_size_override("font_size", 11)
		bp_tag.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 6.0, Vector2(6, 3), Color("38b6ff")))
		for btn: Button in _refs["bp_save_btns"]:
			btn.custom_minimum_size = Vector2(34, 40)
			btn.add_theme_font_size_override("font_size", 11)
			TechChrome.style_button(btn, "light", 5.0, Vector2(3, 3))
		for btn: Button in _refs["bp_load_btns"]:
			btn.custom_minimum_size = Vector2(44, 40)
			btn.add_theme_font_size_override("font_size", 11)
			btn.clip_text = false
			TechChrome.style_button(btn, "light", 5.0, Vector2(3, 3))
	else:
		bp_tag.text = " + 城后蓝图 "
		bp_tag.add_theme_font_size_override("font_size", 12)
		bp_tag.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 6.0, Vector2(8, 3), Color("38b6ff")))
		for btn: Button in _refs["bp_save_btns"]:
			btn.custom_minimum_size = Vector2(38, 28)
			btn.add_theme_font_size_override("font_size", 12)
			TechChrome.style_button(btn, "light", 5.0, Vector2(5, 3))
		for btn: Button in _refs["bp_load_btns"]:
			btn.custom_minimum_size = Vector2(52, 28)
			btn.add_theme_font_size_override("font_size", 12)
			btn.clip_text = false
			TechChrome.style_button(btn, "light", 5.0, Vector2(5, 3))

	var inspector_lbl: Label = _refs["inspector_lbl"]
	inspector_lbl.custom_minimum_size = Vector2(0, 56 if _compact_land else 62)
	inspector_lbl.add_theme_font_size_override("font_size", 12 if _compact_land else 14)
	var insure_btn: Button = _refs["insure_btn"]
	var remove_btn: Button = _refs["remove_btn"]
	insure_btn.custom_minimum_size = Vector2(70 if _compact_land else 76, 40 if portrait else 32)
	remove_btn.custom_minimum_size = Vector2(48 if _compact_land else 54, 40 if portrait else 32)

	var dock_box: BoxContainer = _refs["dock_box"]
	var act_row: HBoxContainer = _refs["act_row"]
	var bench_scroll: ScrollContainer = _refs["bench_scroll"]
	var extract_btn: Button = _refs["extract_btn"]
	var start_btn: Button = _refs["start_wave_btn"]
	dock_box.vertical = portrait
	dock_box.add_theme_constant_override("separation", 4 if _compact_land else (6 if portrait else 10))
	bench_scroll.custom_minimum_size = Vector2(0, 74 if portrait else 78)
	if portrait:
		act_row.custom_minimum_size = Vector2(0, 82)
		extract_btn.custom_minimum_size = Vector2(0, 80)
		start_btn.custom_minimum_size = Vector2(0, 80)
	elif _compact_land:
		act_row.custom_minimum_size = Vector2(276, 0)
		extract_btn.custom_minimum_size = Vector2(134, 80)
		start_btn.custom_minimum_size = Vector2(134, 80)
	else:
		act_row.custom_minimum_size = Vector2(440, 0)
		extract_btn.custom_minimum_size = Vector2(212, 80)
		start_btn.custom_minimum_size = Vector2(212, 80)
	var cta_fsz := 14 if (_compact_land or portrait) else 15
	extract_btn.add_theme_font_size_override("font_size", cta_fsz)
	start_btn.add_theme_font_size_override("font_size", cta_fsz)
	if _compact_land:
		extract_btn.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_GOLD_BRIGHT, 1, 4, 2))
		extract_btn.add_theme_stylebox_override("hover", ThemeFactory.make_print_box(ThemeFactory.COL_KLEIN, Color("8ae6ff"), 1, 4, 3))
		extract_btn.add_theme_stylebox_override("pressed", ThemeFactory.make_print_box(ThemeFactory.COL_KLEIN_DEEP, Color("8ae6ff"), 1, 4, 0))
		extract_btn.add_theme_stylebox_override("disabled", TechChrome.make_chamfer("disabled", 6.0, Vector2(4, 4)))
		TechChrome.style_button(start_btn, "klein", 8.0, Vector2(4, 4))
	else:
		ThemeFactory.style_primary_button(extract_btn, ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_GOLD_BRIGHT, ThemeFactory.COL_INK)
		ThemeFactory.style_klein_cta(start_btn)
	if dock != null and dock.has_method("apply_layout"):
		dock.apply_layout(portrait, _combat and _cards_unlocked, _compact_land)

func set_combat(enabled: bool, cards_unlocked := false) -> void:
	var unlocked := enabled and cards_unlocked
	if _combat == enabled and _cards_unlocked == unlocked:
		return
	_combat = enabled
	_cards_unlocked = unlocked
	_apply_battle_mode(_portrait)

static func _move_to_dock_live(dock: Control, speed_btn: Button) -> void:
	if speed_btn.get_parent() != null:
		speed_btn.get_parent().remove_child(speed_btn)
	dock.live.add_child(speed_btn)
	dock.live.move_child(speed_btn, dock.live.get_child_count() - 1)


func _tune_battle_proportions(portrait: bool, viewport_size: Vector2, insets: Dictionary) -> void:
	var combat_frame: PanelContainer = _refs["combat_frame"]
	if not portrait:
		combat_frame.custom_minimum_size = Vector2.ZERO
		return
	var safe_w := maxf(320.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 12.0)
	var safe_h := maxf(640.0, viewport_size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)) - 8.0)
	# Keep the combat lane naturally widescreen (around 1.75:1 - 2.05:1) so it never stretches vertically.
	var target_h := clampf(safe_w / 1.88, 220.0, safe_h * 0.31)
	combat_frame.custom_minimum_size = Vector2(0, roundf(target_h))

static func _place_children(container: Control, nodes: Array) -> void:
	for node in nodes:
		var ctrl := node as Control
		if ctrl == null:
			continue
		if ctrl.get_parent() != container:
			if ctrl.get_parent() != null:
				ctrl.get_parent().remove_child(ctrl)
			container.add_child(ctrl)
	for i in nodes.size():
		var ctrl := nodes[i] as Control
		if ctrl != null and ctrl.get_parent() == container:
			container.move_child(ctrl, i)
