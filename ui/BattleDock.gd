extends PanelContainer
## One command surface per phase. Undo replays ordinary validated commands,
## never rewinds the simulation, touches its journal or restores a save.
signal undo_requested(commands: Array)

const TEX_DOCK_TRAY: Texture2D = preload("res://assets/art/board_c/dock_tray_panel.png")

var prep := BoxContainer.new()
var actions := HBoxContainer.new()
var bench := HBoxContainer.new()
var scroll := ScrollContainer.new()
var hint := Label.new()
var extract := Button.new()
var launch := Button.new()
var undo := Button.new()
var live := BoxContainer.new()
var ribbon_ctrl: Control
var rail_ctrl: Control
var _inverse := []
var _undoing := false
var _portrait := false
var _compact_land := false
var _cards_unlocked := false


static func _make_dock_style(pad_x: float, pad_y: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_DOCK_TRAY
	sb.texture_margin_left = 40.0
	sb.texture_margin_right = 40.0
	sb.texture_margin_top = 18.0
	sb.texture_margin_bottom = 18.0
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.modulate_color = Color(0.56, 0.64, 0.78, 0.88)
	return sb


func _style_cta_buttons(compact_land: bool) -> void:
	var pad := Vector2(8, 4)
	extract.add_theme_stylebox_override("normal", TechChrome.make_chamfer("relic", 8.0, pad, ThemeFactory.COL_GOLD))
	extract.add_theme_stylebox_override("hover", TechChrome.make_chamfer("relic_hover", 8.0, pad, ThemeFactory.COL_KLEIN_BRIGHT))
	extract.add_theme_stylebox_override("pressed", TechChrome.make_chamfer("klein_hover", 8.0, pad, Color("99e6ff")))
	extract.add_theme_stylebox_override("focus", TechChrome.make_chamfer("relic_hover", 8.0, pad, ThemeFactory.COL_KLEIN_BRIGHT))
	extract.add_theme_stylebox_override("disabled", TechChrome.make_chamfer("dark", 8.0, pad, Color("4a5872")))
	extract.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	extract.add_theme_color_override("font_hover_color", ThemeFactory.COL_INK)
	extract.add_theme_color_override("font_pressed_color", ThemeFactory.COL_WHITE)
	extract.add_theme_color_override("font_focus_color", ThemeFactory.COL_INK)
	extract.add_theme_color_override("font_disabled_color", Color("c4d1e6"))
	TechChrome.style_button(launch, "klein", 9.0, pad)
	extract.add_theme_font_size_override("font_size", 14)
	launch.add_theme_font_size_override("font_size", 14 if compact_land else 15)


func _bind_ui_sfx(btn: Button, click_sfx := false) -> void:
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			AudioManager.play_ui_hover()
	)
	if click_sfx:
		btn.pressed.connect(func() -> void:
			if not btn.disabled:
				AudioManager.play_ui_click()
		)


func build(ribbon: Control, directive_rail: Control, speed: Button) -> void:
	ribbon_ctrl = ribbon
	rail_ctrl = directive_rail
	add_theme_stylebox_override("panel", _make_dock_style(8.0, 6.0))
	TechChrome.attach_grain_plate(self, 1, 8.0, true)
	add_child(prep)
	var tray := VBoxContainer.new()
	tray.size_flags_horizontal = SIZE_EXPAND_FILL
	tray.add_theme_constant_override("separation", 3)
	prep.add_child(tray)
	var line := HBoxContainer.new()
	tray.add_child(line)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("e6edf7"))
	hint.custom_minimum_size.y = 28
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(hint)
	undo.text = "撤销布阵"
	undo.custom_minimum_size = Vector2(90, 28)
	undo.add_theme_font_size_override("font_size", 13)
	ThemeFactory.style_primary_button(undo, ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, ThemeFactory.COL_KLEIN_DEEP)
	line.add_child(undo)
	undo.hide()
	_bind_ui_sfx(undo, true)
	undo.pressed.connect(_restore)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tray.add_child(scroll)
	bench.add_theme_constant_override("separation", 7)
	bench.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(bench)
	prep.add_child(actions)
	actions.add_theme_constant_override("separation", 8)
	for button in [extract, launch]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.clip_text = false
		actions.add_child(button)
	_style_cta_buttons(false)
	_bind_ui_sfx(extract, true)
	_bind_ui_sfx(launch, false)
	TechChrome.attach_ae_beacon(launch, Vector2(0.86, 0.5), 54.0, Color("dff8ff"), 3.8)
	add_child(live)
	live.add_theme_constant_override("separation", 6)
	ribbon.size_flags_horizontal = SIZE_EXPAND_FILL
	live.add_child(ribbon)
	directive_rail.hide()
	live.add_child(directive_rail)
	speed.add_theme_font_size_override("font_size", 20)
	speed.size_flags_vertical = SIZE_SHRINK_CENTER
	_bind_ui_sfx(speed, true)
	live.add_child(speed)
	live.hide()


func apply_layout(portrait: bool, cards_unlocked: bool, compact_land := false) -> void:
	_portrait = portrait
	_compact_land = compact_land
	_cards_unlocked = cards_unlocked
	var two_tier := portrait and cards_unlocked
	live.vertical = two_tier
	live.add_theme_constant_override("separation", 4 if two_tier else (4 if compact_land else 6))
	if two_tier:
		add_theme_stylebox_override("panel", _make_dock_style(5.0, 5.0))
	elif compact_land and cards_unlocked:
		add_theme_stylebox_override("panel", _make_dock_style(6.0, 5.0))
	elif cards_unlocked:
		add_theme_stylebox_override("panel", _make_dock_style(8.0, 5.0))
	else:
		add_theme_stylebox_override("panel", _make_dock_style(8.0, 6.0))
	_style_cta_buttons(compact_land)
	if ribbon_ctrl != null and ribbon_ctrl.has_method("set_layout_mode"):
		ribbon_ctrl.set_layout_mode(portrait, cards_unlocked, compact_land)
	if rail_ctrl != null:
		rail_ctrl.visible = live.visible and cards_unlocked
		if rail_ctrl.has_method("set_portrait_mode"):
			rail_ctrl.set_portrait_mode(portrait, compact_land)


func sync(snapshot: Dictionary) -> void:
	var in_combat: bool = snapshot.phase == "COMBAT"
	var unlocked: bool = in_combat and bool(snapshot.get("cards_unlocked", false))
	if snapshot.phase != "PREP":
		_inverse.clear()
		undo.hide()
	prep.visible = not in_combat
	live.visible = in_combat
	if rail_ctrl != null:
		rail_ctrl.visible = unlocked
	if unlocked != _cards_unlocked:
		apply_layout(_portrait, unlocked, _compact_land)


func remember(kind: String, args: Dictionary, grid: Array, events: Array) -> void:
	if _undoing or events.is_empty() or events[0].type == "EVT_COMMAND_REJECTED":
		return
	_inverse.clear()
	if kind == "CMD_MOVE_ITEM" and args.from_cell != args.to_cell:
		_inverse.append(["CMD_MOVE_ITEM", {"from_cell": args.to_cell, "to_cell": args.from_cell}])
	elif kind in ["CMD_PLACE_ITEM", "CMD_REMOVE_ITEM"]:
		var cell := int(args.get("target_cell", args.get("from_cell", -1)))
		for item in grid:
			if item.cell == cell:
				_inverse.append(["CMD_PLACE_ITEM", {"instance_id": item.instance_id, "target_cell": cell}])
				# Moving an insured relic to the bench unlocks it.
				if item.insured:
					_inverse.append(["CMD_TOGGLE_INSURE", {"cell": cell}])
				break
		if _inverse.is_empty() and kind == "CMD_PLACE_ITEM":
			_inverse.append(["CMD_REMOVE_ITEM", {"from_cell": cell}])
	undo.visible = not _inverse.is_empty()


func _restore() -> void:
	if _inverse.is_empty() or not is_visible_in_tree() or not prep.visible:
		return
	_undoing = true
	undo.hide()
	undo_requested.emit(_inverse.duplicate(true))
	_inverse.clear()
	_undoing = false
