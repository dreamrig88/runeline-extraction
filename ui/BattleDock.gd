extends PanelContainer
## One command surface per phase. Undo replays ordinary validated commands,
## never rewinds the simulation, touches its journal or restores a save.
signal undo_requested(commands: Array)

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


func build(ribbon: Control, directive_rail: Control, speed: Button) -> void:
	ribbon_ctrl = ribbon
	rail_ctrl = directive_rail
	TechChrome.style_panel(self, "light", 8.0, Vector2(8, 6))
	add_child(prep)
	var tray := VBoxContainer.new()
	tray.size_flags_horizontal = SIZE_EXPAND_FILL
	tray.add_theme_constant_override("separation", 3)
	prep.add_child(tray)
	var line := HBoxContainer.new()
	tray.add_child(line)
	hint.add_theme_font_size_override("font_size", 14)
	hint.custom_minimum_size.y = 29
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(hint)
	undo.text = "撤销布阵"
	undo.custom_minimum_size = Vector2(90, 30)
	undo.add_theme_font_size_override("font_size", 14)
	ThemeFactory.style_primary_button(undo, ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, ThemeFactory.COL_KLEIN_DEEP)
	line.add_child(undo)
	undo.hide()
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
		actions.add_child(button)
	ThemeFactory.style_primary_button(extract, ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_GOLD_BRIGHT, ThemeFactory.COL_INK)
	ThemeFactory.style_klein_cta(launch)
	TechChrome.attach_ae_beacon(launch, Vector2(0.86, 0.5), 54.0, Color("dff8ff"), 3.8)
	add_child(live)
	live.add_theme_constant_override("separation", 6)
	ribbon.size_flags_horizontal = SIZE_EXPAND_FILL
	live.add_child(ribbon)
	directive_rail.hide()
	live.add_child(directive_rail)
	speed.add_theme_font_size_override("font_size", 20)
	speed.size_flags_vertical = SIZE_SHRINK_CENTER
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
		TechChrome.style_panel(self, "light", 6.0, Vector2(4, 4))
	elif compact_land and cards_unlocked:
		TechChrome.style_panel(self, "light", 6.0, Vector2(5, 4))
	elif cards_unlocked:
		TechChrome.style_panel(self, "light", 8.0, Vector2(8, 5))
	else:
		TechChrome.style_panel(self, "light", 8.0, Vector2(8, 6))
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
