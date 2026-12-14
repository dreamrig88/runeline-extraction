class_name TutorialOverlay
extends Control

signal advance
signal skip

const PREFS := "user://ui_prefs.json"
const TITLES := ["先给阵眼通电", "落子前，先看收益", "开局就用这套阵型", "守住城门", "现在撤，还是再守一波？"]
const TAGS := ["POWER", "PLACEMENT", "FORMATION", "GATE", "EXTRACTION"]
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
var _rules: Dictionary
var _holes: Array[Rect2] = []

static func _preferences() -> Dictionary:
	if FileAccess.file_exists(PREFS):
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(PREFS)) == OK and parser.data is Dictionary:
			return parser.data
	return {}

static func seen() -> bool:
	return bool(_preferences().get("tutorial_seen", false))

static func mark_seen() -> void:
	merge_preferences({"tutorial_seen": true})

static func merge_preferences(changes: Dictionary) -> void:
	var prefs := _preferences()
	prefs.merge(changes, true)
	var file := FileAccess.open(PREFS, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(prefs))
	else:
		push_warning("无法保存界面偏好")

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
		rules: Dictionary, action: String) -> void:
	_step = step
	_targets = targets
	_anchor = anchor
	_board = board
	_rules = rules
	_tag.text = "FIELD GUIDE    /    0%d   OF   05    +    %s" % [step, TAGS[step - 1]]
	_title.text = TITLES[step - 1]
	_next.text = action
	match step:
		1:
			_body.text = "灵石炉是产源，电力只沿上下左右传递，斜角不通。接上聚灵棱镜或疾风调谐器，给炮台供能。\n炼金坩埚负责精炼奇物。红色「断电」表示未供能。"
		2:
			_body.text = "点选暂存卡再点阵眼，或直接拖入。右键阵眼可卸回。\n悬停目标格，顶部立即预览 DPS 升降（▲ / ▼）和精炼收益差。看好再放手。"
		3:
			_body.text = "灵石炉居中，上接聚灵棱镜，右接疾风调谐器。炮台放右上角，增伤与急速相乘。\n首波可直接出战。拿到奇物后，让炼金坩埚紧贴炉子，再把奇物放在坩埚旁。"
		4:
			_body.text = "敌人从左向右推进。漏过的敌人会扣除城门耐久，归零即失守。\n城后炮台通电后，城门轨道激光炮会自动开火。点顶部倍速键切换战斗速度。"
		5:
			_body.text = "先把暂存栏里的奇物放上阵眼，才能精炼和带出。选中奇物，点「上保险锁」。\n保险箱有 %d 格，失守时按 %.1f× 抢救已保险的奇物。继续守关可提高撤离倍率。" % [
				int(rules.safe_vault_slots), float(rules.failed_vault_multiplier_milli) / float(rules.fixed_scale)]
	show()
	_card.reset_size()
	_strip.queue_redraw()
	_layout()
	_next.grab_focus()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.is_pressed():
		return
	if event.is_action("ui_cancel"):
		skip.emit()
	elif event.is_action("ui_focus_next") or event.is_action("ui_focus_prev") or event.is_action("ui_up") or event.is_action("ui_down"):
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
	var center := size * 0.5
	if _anchor:
		center = _anchor.get_global_rect().get_center() - global_position
	_card.size = _card.get_combined_minimum_size()
	_card.position = (center - _card.size * 0.5).round()
	var holes: Array[Rect2] = []
	for target in _targets:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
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
			draw_rect(piece, Color(INK, 0.68))
	for hole in _holes:
		draw_rect(hole, PAPER, false, 1)
		for u in [0, 1]:
			for v in [0, 1]:
				var p := hole.position + hole.size * Vector2(u, v)
				var x := Vector2(1 - 2 * u, 0) * minf(21, hole.size.x * 0.3)
				var y := Vector2(0, 1 - 2 * v) * minf(21, hole.size.y * 0.3)
				draw_polyline(PackedVector2Array([p + x, p, p + y]), BLUE, 4)

func _draw_strip() -> void:
	var font := get_theme_default_font()
	var width := _strip.size.x
	_strip.draw_rect(Rect2(Vector2.ZERO, _strip.size), ThemeFactory.COL_KLEIN_TINT)
	var captions: Array
	match _step:
		1: captions = ["产源", "催化 / 精炼", "炮台 / 奇物"]
		2: captions = ["选取", "悬停预览", "放置"]
		3: captions = ["居中", "上方", "右侧", "右上"]
		4: captions = ["1×", "2×", "3×"]
		5:
			captions = []
			for wave in range(1, 4):
				captions.append("W%d   %.1f×" % [wave, float(_rules.extract_multipliers_milli[str(wave)]) / float(_rules.fixed_scale)])
	var span := width / captions.size()
	for i in captions.size():
		var x := span * i
		if _step == 3:
			var icon := _board.get_icon_for_template([200001, 200101, 200102, 200201][i])
			if icon:
				_strip.draw_texture_rect(icon, Rect2(x + 6, 7, 38, 38), false)
			_strip.draw_string(font, Vector2(x + 48, 31), captions[i], HORIZONTAL_ALIGNMENT_LEFT, 48, 14, INK)
		else:
			if i > 0:
				_strip.draw_string(font, Vector2(x - 10, 31), "→", HORIZONTAL_ALIGNMENT_CENTER, 20, 15, BLUE)
			_strip.draw_string(font, Vector2(x, 31), captions[i], HORIZONTAL_ALIGNMENT_CENTER, int(span), 16, BLUE)
	for i in 5:
		_strip.draw_rect(Rect2(width * i / 5, 49, width / 5 - 2, 3), BLUE if i < _step else ThemeFactory.COL_LINE_SUBTLE)
