class_name HomePanel
extends ColorRect

const INK := Color("111c33")
const SLATE := Color("415472")
const BLUE := HomeLandmark.BLUE
const RULE := Color("b3c2da")

var body := VBoxContainer.new()
var _paper := PanelContainer.new()
var _close: Button
var _blur_mat: ShaderMaterial

func _init(title: String, code: String, width: int) -> void:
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
	var face := ThemeFactory.make_box(Color("f1f5fb"), Color("d7e3f5"), 0, 1, 1)
	face.shadow_color = Color("08162b35")
	face.shadow_size = 18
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
	inset.add_theme_constant_override("margin_left", 20)
	inset.add_theme_constant_override("margin_right", 20)
	inset.add_theme_constant_override("margin_top", 14)
	inset.add_theme_constant_override("margin_bottom", 14)
	band.add_child(inset)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	inset.add_child(header)
	label(header, "+", 18, Color("b6d1ff"))
	var heading := label(header, title, 24, Color.WHITE)
	ThemeFactory.heading(heading, 24, 2)
	var tag := label(header, "//   " + code, 11, Color("b6d1ff"))
	tag.size_flags_horizontal = SIZE_EXPAND_FILL
	ThemeFactory.heading(tag, 11, 1)
	_close = action(header, "关闭   ×", false, true)
	_close.custom_minimum_size = Vector2(82, 34)
	_close.pressed.connect(dismiss)
	label(header, "+", 18, Color("b6d1ff"))
	var line := ColorRect.new()
	line.color = Color("bfd3ef")
	line.custom_minimum_size.y = 1
	layout.add_child(line)
	var content := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		content.add_theme_constant_override("margin_" + side, 22)
	layout.add_child(content)
	body.add_theme_constant_override("separation", 15)
	content.add_child(body)

func present() -> void:
	var is_open := bool(get_meta(&"_td_open")) if has_meta(&"_td_open") else visible
	if not is_open:
		AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(self, true, _paper, _blur_mat)
	_close.grab_focus()

func dismiss() -> void:
	var is_open := bool(get_meta(&"_td_open")) if has_meta(&"_td_open") else visible
	if visible and is_open:
		AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(self, false, _paper, _blur_mat)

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
