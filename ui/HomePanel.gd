class_name HomePanel
extends ColorRect

const INK := Color("111c33")
const SLATE := Color("415472")
const BLUE := Color("1430ff")
const RULE := Color("b0c0da")

var body := VBoxContainer.new()
var _paper := PanelContainer.new()
var _close: Button

func _init(title: String, code: String, width: int) -> void:
	name = code.replace(" ", "")
	hide()
	color = Color("0b183a80")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_PASS
	_paper.custom_minimum_size.x = width
	var face := ThemeFactory.make_box(Color("f6f9ff"), RULE, 0, 1, 26)
	face.border_width_top = 4
	face.border_color = BLUE
	face.shadow_color = Color("08162b35")
	face.shadow_size = 18
	_paper.add_theme_stylebox_override("panel", face)
	center.add_child(_paper)
	body.add_theme_constant_override("separation", 15)
	_paper.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	body.add_child(header)
	var heading := label(header, title, 24, INK)
	ThemeFactory.heading(heading, 24, 2)
	var tag := label(header, "//   " + code, 11, BLUE)
	tag.size_flags_horizontal = SIZE_EXPAND_FILL
	ThemeFactory.heading(tag, 11, 1)
	_close = action(header, "关闭   ×")
	_close.custom_minimum_size = Vector2(82, 34)
	_close.pressed.connect(hide)
	var line := ColorRect.new()
	line.color = RULE
	line.custom_minimum_size.y = 1
	body.add_child(line)

func present() -> void:
	show()
	_close.grab_focus()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _paper.get_global_rect().has_point(get_global_mouse_position()):
			hide()
			accept_event()

func label(parent: Control, text: String, pixels := 14, tint := SLATE) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_color_override("font_color", tint)
	item.add_theme_font_size_override("font_size", pixels)
	parent.add_child(item)
	return item

func action(parent: Control, title: String, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(180, 40)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var base := BLUE if primary else Color("e8efff")
	button.add_theme_stylebox_override("normal", ThemeFactory.make_box(base, BLUE if primary else RULE, 0, 1, 6))
	button.add_theme_stylebox_override("hover", ThemeFactory.make_box(INK if primary else BLUE, BLUE, 0, 1, 6))
	button.add_theme_stylebox_override("pressed", ThemeFactory.make_box(INK, BLUE, 0, 1, 6))
	button.add_theme_stylebox_override("disabled", ThemeFactory.make_box(Color("e9edf5"), RULE, 0, 1, 6))
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color.WHITE if primary else INK)
	button.add_theme_color_override("font_focus_color", Color.WHITE if primary else INK)
	parent.add_child(button)
	return button

func card(parent: Control, padding := 14) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color.WHITE, RULE, 0, 1, padding))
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
