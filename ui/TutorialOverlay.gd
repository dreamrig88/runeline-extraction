class_name TutorialOverlay
extends Control

signal advance
signal skip

const PREFS := "user://ui_prefs.json"
const PREFS_TMP := "user://ui_prefs.tmp"
const TITLES := ["给蚀炎阵塔接通双路", "让两路增益汇入炮台", "首波自动交火"]
const TAGS := ["PLACEMENT", "SYNERGY", "FIRST CONTACT"]
const PAPER := ThemeFactory.COL_PAPER_CARD
const INK := ThemeFactory.COL_INK
const BLUE := ThemeFactory.COL_KLEIN

var _card := PanelContainer.new()
var _tag := Label.new()
var _title := Label.new()
var _body := Label.new()
var _strip := Control.new()
var _next := Button.new()
var _skip := Button.new()
var _step := 1
var _targets: Array[Control] = []
var _anchor: Control
var _board: RuneGridBoard
var _interactive := false
var _holes: Array[Rect2] = []
var _gain := 0

static func _preferences() -> Dictionary:
	if FileAccess.file_exists(PREFS):
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(PREFS)) == OK and parser.data is Dictionary:
			return parser.data
	return {}

static func seen() -> bool:
	return bool(_preferences().get("tutorial_seen", false))

static func mark_seen() -> void:
	merge_preferences({"tutorial_seen": true, "tutorial_swap_hash": ""})

static func reset_tutorial_seen() -> void:
	merge_preferences({"tutorial_seen": false, "tutorial_swap_hash": ""})

static func merge_preferences(changes: Dictionary) -> void:
	var prefs := _preferences()
	prefs.merge(changes, true)
	var text := JSON.stringify(prefs)
	var tmp := FileAccess.open(PREFS_TMP, FileAccess.WRITE)
	if tmp == null:
		push_warning("无法保存界面偏好")
		return
	tmp.store_string(text)
	tmp.flush()
	var write_err := tmp.get_error()
	tmp.close()
	if write_err != OK:
		if FileAccess.file_exists(PREFS_TMP):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS_TMP))
		push_warning("界面偏好写入失败")
		return
	var ren_err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(PREFS_TMP),
		ProjectSettings.globalize_path(PREFS)
	)
	if ren_err != OK:
		if FileAccess.file_exists(PREFS_TMP):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS_TMP))
		push_warning("界面偏好替换失败")

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	add_child(_card)
	_card.custom_minimum_size.x = 444
	_card.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(PAPER, INK, 2, 21, 6))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_card.add_child(column)
	column.add_child(_tag)
	ThemeFactory.heading(_tag, 11, 2)
	_tag.add_theme_color_override("font_color", BLUE)
	column.add_child(_title)
	ThemeFactory.heading(_title, 25)
	column.add_child(_strip)
	_strip.custom_minimum_size.y = 52
	_strip.draw.connect(_draw_strip)
	column.add_child(_body)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 16)
	_body.add_theme_constant_override("line_spacing", 5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_skip.text = "跳过教学"
	_skip.custom_minimum_size = Vector2(114, 40)
	_skip.pressed.connect(func() -> void:
		AudioManager.play_ui_close()
		skip.emit()
	)
	row.add_child(_skip)
	_next.size_flags_horizontal = SIZE_EXPAND_FILL
	_next.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		advance.emit()
	)
	ThemeFactory.style_klein_cta(_next)
	row.add_child(_next)
	_skip.focus_neighbor_left = _skip.get_path_to(_next)
	_skip.focus_neighbor_right = _skip.focus_neighbor_left
	_next.focus_neighbor_left = _next.get_path_to(_skip)
	_next.focus_neighbor_right = _next.focus_neighbor_left

func present(step: int, targets: Array[Control], anchor: Control, board: RuneGridBoard,
		_rules: Dictionary, action: String, interactive := false) -> void:
	_step = step
	_targets = targets
	_anchor = anchor
	_board = board
	_interactive = interactive
	_gain = 0
	var live_tip := interactive and step == 3
	mouse_filter = MOUSE_FILTER_IGNORE if live_tip else MOUSE_FILTER_STOP
	_skip.visible = not live_tip
	_strip.visible = not live_tip
	_tag.text = "LIVE TIP    /    03 OF 03    +    " + TAGS[2] if live_tip else "FIELD GUIDE    /    0%d   OF   03    +    %s" % [step, TAGS[step - 1]]
	if interactive and step == 1:
		ThemeFactory.style_primary_button(_next, ThemeFactory.COL_KLEIN_TINT, BLUE, BLUE)
	else:
		ThemeFactory.style_klein_cta(_next)
	_title.text = TITLES[step - 1]
	_next.text = action
	match step:
		1:
			_body.text = "点「1 拿起」的炮台，再点左边「2 换位」的棱镜。也可以向左拖一格。" if interactive else "点选暂存卡或阵眼组件，再点目标格。也可以拖放，金色框推荐连携位置。"
			if not interactive:
				_title.text = "点选或拖放组件"
		2:
			_body.text = "灵石炉给相邻催化器供能。炮台同时连上棱镜和调谐器，增伤与急速一起生效。"
		3:
			_body.text = "轻点通电格让炮台过载，高热再按会熔断；奇物随阵赢一波享护航倍率，过 W2 坚守 20 秒可归航。" if live_tip else "进入自由交火后，轻点通电格让炮台过载。高热时再按会熔断。奇物随阵赢一波可享护航倍率，过 W2 后坚守 20 秒即可归航。"
	ThemeFactory.heading(_title, 18 if live_tip else 25)
	_body.add_theme_font_size_override("font_size", 13 if live_tip else 16)
	show()
	_card.reset_size()
	_strip.queue_redraw()
	_layout()
	if not live_tip:
		_next.grab_focus()

func show_link_result(count: int, before: int, dps: int) -> void:
	if count == 2 and before > 0 and dps > before:
		_gain = roundi(100.0 * (dps - before) / before)
		queue_redraw()
		_title.text = "双路连携已激活"
		_body.text = "全阵 DPS  %.1f → %.1f（+%d%%）\n棱镜增伤，调谐器加速。蚀炎阵塔已通电！" % [
			before / 1000.0, dps / 1000.0, roundi(100.0 * (dps - before) / before)]
	elif dps == 0:
		_title.text = "炮台尚未通电"
		_body.text = "先跳过教学调整阵型。接通产源、催化器和炮台后再出战。"
	else:
		_title.text = "检查阵型供能"
		_body.text = "当前全阵 DPS %.1f。蓝色导管显示已接通的线路，跳过可继续布阵。" % (dps / 1000.0)

func _has_point(point: Vector2) -> bool:
	if _interactive and _step == 3:
		return false
	if _interactive and _step == 1 and _board:
		var local := point + global_position - _board.global_position
		if _board._hit_cell(local) in [11, 10]:
			return false
	if _interactive and _step == 2 and not _holes.is_empty() and _holes.back().has_point(point):
		return false
	return Rect2(Vector2.ZERO, size).has_point(point)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.is_pressed():
		return
	var live_tip := _interactive and _step == 3
	if event.is_action("ui_cancel"):
		# A held Escape may already have dismissed the dive in the previous frame.
		if not event.is_echo():
			skip.emit()
	elif not live_tip and (event.is_action("ui_focus_next") or event.is_action("ui_focus_prev") or event.is_action("ui_up") or event.is_action("ui_down")):
		if _next.has_focus():
			_skip.grab_focus()
		else:
			_next.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if visible:
		_layout()

func _layout() -> void:
	# Containers can settle several frames after a phase change or window resize.
	var insets := PlatformAdapter.get_safe_area_insets()
	var pad_l := 12.0 + float(insets.get("left", 0))
	var pad_r := 12.0 + float(insets.get("right", 0))
	var pad_t := 12.0 + float(insets.get("top", 0))
	var pad_b := 12.0 + float(insets.get("bottom", 0))
	var avail_w := maxf(240.0, size.x - pad_l - pad_r)
	var live_tip := _interactive and _step == 3
	_card.custom_minimum_size.x = minf(336.0 if live_tip else 444.0, avail_w)
	_card.size = _card.get_combined_minimum_size()
	var pos := Vector2.ZERO
	if live_tip:
		pos = Vector2(size.x - pad_r - _card.size.x, pad_t + 44.0)
	else:
		var center := size * 0.5
		if _anchor:
			center = _anchor.get_global_rect().get_center() - global_position
		pos = (center - _card.size * 0.5).round()
	pos.x = clampf(pos.x, pad_l, maxf(pad_l, size.x - pad_r - _card.size.x))
	pos.y = clampf(pos.y, pad_t, maxf(pad_t, size.y - pad_b - _card.size.y))
	_card.position = pos
	var holes: Array[Rect2] = []
	if not live_tip:
		for target in _targets:
			if not is_instance_valid(target) or not target.is_visible_in_tree():
				continue
			if _interactive and _step == 1 and target == _board:
				for cell in [11, 10]:
					var slot := _board._cell_rect(cell)
					slot.position += _board.global_position - global_position
					holes.append(slot.grow(2))
				continue
			var rect := target.get_global_rect()
			rect.position -= global_position
			rect = rect.grow(3).intersection(Rect2(Vector2.ZERO, size).grow(-2))
			if rect.has_area():
				holes.append(rect)
	if holes != _holes:
		_holes = holes
		queue_redraw()

func _draw() -> void:
	if _interactive and _step == 3:
		return
	# Subtract each spotlight from the remaining paper. No stacked alpha seams.
	var pieces: Array[Rect2] = [Rect2(Vector2.ZERO, size)]
	for hole in _holes:
		var rest: Array[Rect2] = []
		for piece in pieces:
			var cut := piece.intersection(hole)
			if not cut.has_area():
				rest.append(piece)
				continue
			rest.append(Rect2(piece.position.x, piece.position.y, piece.size.x, cut.position.y - piece.position.y))
			rest.append(Rect2(piece.position.x, cut.end.y, piece.size.x, piece.end.y - cut.end.y))
			rest.append(Rect2(piece.position.x, cut.position.y, cut.position.x - piece.position.x, cut.size.y))
			rest.append(Rect2(cut.end.x, cut.position.y, piece.end.x - cut.end.x, cut.size.y))
		pieces = rest
	for piece in pieces:
		if piece.has_area():
			draw_rect(piece, Color(INK, 0.34 if _interactive else 0.68))
	for hole in _holes:
		draw_rect(hole, PAPER, false, 1)
		for u in [0, 1]:
			for v in [0, 1]:
				var p := hole.position + hole.size * Vector2(u, v)
				var x := Vector2(1 - 2 * u, 0) * minf(21, hole.size.x * 0.3)
				var y := Vector2(0, 1 - 2 * v) * minf(21, hole.size.y * 0.3)
				draw_polyline(PackedVector2Array([p + x, p, p + y]), BLUE, 4)

	if _interactive and _step == 1 and _holes.size() == 2:
		var right := _holes[0].get_center().x
		var left := _holes[1].get_center().x
		var y := _holes[0].position.y - 14
		var half := minf(38, (right - left) * 0.39)
		var end := Vector2(left + half, y)
		draw_dashed_line(Vector2(right - half, y), end, PAPER, 2, 4)
		draw_polyline(PackedVector2Array([end + Vector2(6, -5), end, end + Vector2(6, 5)]), PAPER, 2)
		_badge(Vector2(right, y), half, "1 拿起", BLUE)
		_badge(Vector2(left, y), half, "2 换位", INK)
	if _interactive and _step == 2 and _gain > 0:
		var tile := _board._cell_rect(10)
		var at := tile.position + _board.global_position - global_position + Vector2(tile.size.x * 0.5, -15)
		_badge(at, 53, "双路 +%d%%" % _gain, BLUE)

func _badge(center: Vector2, half: float, caption: String, ink: Color) -> void:
	var box := Rect2((center - Vector2(half, 12)).round(), Vector2(half * 2, 24))
	draw_rect(box, ink)
	draw_string(get_theme_default_font(), box.position + Vector2(0, 17), caption, HORIZONTAL_ALIGNMENT_CENTER,
		int(box.size.x), mini(15, int(half * 0.53)), PAPER)

func _draw_strip() -> void:
	var font := get_theme_default_font()
	var width := _strip.size.x
	_strip.draw_rect(Rect2(Vector2.ZERO, _strip.size), ThemeFactory.COL_KLEIN_TINT)
	var captions: Array = [
		["点选组件", "查看连携", "落格"],
		["灵石炉", "增伤 + 急速", "炮台"],
		["点按过载", "护航奇物", "偶数波归航"],
	][_step - 1]
	var span := width / captions.size()
	for i in captions.size():
		var x := span * i
		if i > 0:
			_strip.draw_string(font, Vector2(x - 10, 31), "→", HORIZONTAL_ALIGNMENT_CENTER, 20, 15, BLUE)
		_strip.draw_string(font, Vector2(x, 31), captions[i], HORIZONTAL_ALIGNMENT_CENTER, int(span), 16, BLUE)
		_strip.draw_rect(Rect2(x, 49, span - 2, 3), BLUE if i < _step else ThemeFactory.COL_LINE_SUBTLE)
