class_name HomePanel
extends ColorRect

const INK := Color("111c33")
const SLATE := Color("415472")
const BLUE := HomeLandmark.BLUE
const RULE := Color("b3c2da")

var body := VBoxContainer.new()
var _paper := PanelContainer.new()
var _scroll := ScrollContainer.new()
var _content_margin := MarginContainer.new()
var _heading_lbl: Label
var _tag_lbl: Label
var _design_width := 640
var _max_body_h := 220.0
var _close: Button
var _blur_mat: ShaderMaterial

func _init(title: String, code: String, width: int) -> void:
	_design_width = width
	name = code.replace(" ", "")
	hide()
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color("0b183a88"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_PASS
	_paper.custom_minimum_size.x = width
	var face := ThemeFactory.make_box(Color("eef3fa"), Color("2a426e"), 0, 1, 0)
	face.border_width_top = 2
	face.border_color = BLUE
	face.shadow_color = Color("060e2148")
	face.shadow_size = 4
	face.shadow_offset = Vector2(0, 3)
	_paper.add_theme_stylebox_override("panel", face)
	center.add_child(_paper)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	_paper.add_child(layout)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	layout.add_child(band)
	HomeLandmark.add_metal(band, true)
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_left", 16)
	inset.add_theme_constant_override("margin_right", 16)
	inset.add_theme_constant_override("margin_top", 12)
	inset.add_theme_constant_override("margin_bottom", 12)
	band.add_child(inset)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	inset.add_child(header)
	label(header, "+", 18, Color("b6d1ff"))
	_heading_lbl = label(header, title, 24, Color.WHITE)
	ThemeFactory.heading(_heading_lbl, 24, 2)
	_tag_lbl = label(header, "//   " + code, 11, Color("b6d1ff"))
	_tag_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	_tag_lbl.clip_text = true
	ThemeFactory.heading(_tag_lbl, 11, 1)
	_close = action(header, "关闭   ×", false, true)
	_close.custom_minimum_size = Vector2(82, 34)
	_close.pressed.connect(dismiss)
	label(header, "+", 18, Color("b6d1ff"))
	var line := ColorRect.new()
	line.color = Color("bfd3ef")
	line.custom_minimum_size.y = 1
	layout.add_child(line)
	for side in ["left", "right", "top", "bottom"]:
		_content_margin.add_theme_constant_override("margin_" + side, 22)
	layout.add_child(_content_margin)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_content_margin.add_child(_scroll)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 15)
	_scroll.add_child(body)
	body.minimum_size_changed.connect(_fit_body, CONNECT_DEFERRED)

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var avail_h := maxf(360.0, viewport_size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)) - 24.0)
	var narrow := avail_w < 600.0
	_paper.custom_minimum_size.x = minf(float(_design_width), avail_w)
	var pad := 14 if narrow else 22
	for side in ["left", "right", "top", "bottom"]:
		_content_margin.add_theme_constant_override("margin_" + side, pad)
	ThemeFactory.heading(_heading_lbl, 20 if narrow else 24, 1 if narrow else 2)
	_heading_lbl.size_flags_horizontal = SIZE_EXPAND_FILL if narrow else SIZE_SHRINK_BEGIN
	_tag_lbl.visible = not narrow
	_max_body_h = maxf(220.0, avail_h - 110.0)
	_fit_body()
	_paper.reset_size()

func _fit_body() -> void:
	# Wrapped labels only know their real height after the container has a width.
	var height := minf(body.get_combined_minimum_size().y, _max_body_h)
	if not is_equal_approx(height, _scroll.custom_minimum_size.y):
		_scroll.custom_minimum_size.y = height
		_paper.reset_size()

func present() -> void:
	set_viewport_metrics(get_viewport_rect().size, PlatformAdapter.get_safe_area_insets())
	TransitionDirector.set_modal_open(self, true, _paper, _blur_mat, false, true)
	_close.grab_focus()

func dismiss() -> void:
	TransitionDirector.set_modal_open(self, false, _paper, _blur_mat, false, true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		set_meta(&"_td_open", false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _paper.get_global_rect().has_point(get_global_mouse_position()):
			dismiss()
			accept_event()

func label(parent: Control, text: String, pixels := 14, tint := SLATE) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_color_override("font_color", tint)
	item.add_theme_font_size_override("font_size", pixels)
	parent.add_child(item)
	return item

func action(parent: Control, title: String, primary := false, silent_click := false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(180, 40)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var base := Color("e5edf8")
	var over := BLUE
	if primary:
		var plate := HomeLandmark.add_metal(button, true, true)
		plate.material.set_shader_parameter("anodized_blue", 1.0)
		base = Color.TRANSPARENT
		over = Color("789eff4a")
	button.add_theme_stylebox_override("normal", ThemeFactory.make_box(base, BLUE if primary else RULE, 0, 1, 6))
	button.add_theme_stylebox_override("hover", ThemeFactory.make_box(over, BLUE, 0, 1, 6))
	button.add_theme_stylebox_override("pressed", ThemeFactory.make_box(INK, BLUE, 0, 1, 6))
	button.add_theme_stylebox_override("disabled", ThemeFactory.make_box(Color("e9edf5"), RULE, 0, 1, 6))
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color.WHITE if primary else INK)
	button.add_theme_color_override("font_focus_color", Color.WHITE if primary else INK)
	button.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	if not silent_click:
		button.pressed.connect(func() -> void: AudioManager.play_ui_click())
	parent.add_child(button)
	return button

func card(parent: Control, padding := 14) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var face := ThemeFactory.make_box(Color("fcfdff"), RULE, 0, 1, padding)
	face.shadow_size = 2
	face.shadow_offset = Vector2(0, 1)
	face.shadow_color = Color("6682b429")
	panel.add_theme_stylebox_override("panel", face)
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	return content

func option(title: String) -> Button:
	var row := HBoxContainer.new()
	body.add_child(row)
	label(row, title, 16, INK).size_flags_horizontal = SIZE_EXPAND_FILL
	return action(row, "")
