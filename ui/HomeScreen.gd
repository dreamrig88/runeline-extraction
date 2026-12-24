class_name HomeScreen
extends Control

const BLUE := HomeLandmark.BLUE
const CORE := Vector2(0.500, 0.4854)
const GRAIN := preload("res://assets/shaders/film_grain_overlay.gdshader")
const WORLD := preload("res://assets/art/home_world.png")
const EMBLEM := preload("res://assets/art/home_title_emblem.png")

var cover := TextureRect.new()
var stage := HomeParallaxStage.new()
var currency := Label.new()
var stats := Label.new()
var mute := Button.new()
var replay := Button.new()
var encore := Button.new()
var reduced_motion := false
var tutorial := Button.new()
var manual := Button.new()
var launch := HomeLandmark.new(1, "INITIATE DIVE", "接入深渊", "开始游戏 · LAUNCH EXPEDITION")
var workshop := HomeLandmark.new(2, "CORE WORKSHOP", "核心改装", "")
var archive := HomeLandmark.new(3, "ARCHIVE LOG", "档案", "档案回溯 · 战绩与蓝图")
var settings := HomeLandmark.new(4, "SYSTEM CONFIG", "设置", "终端校准 · 音频与显示")
var leave := HomeLandmark.new(5, "SAVE & EXIT", "保存并返回封面" if OS.has_feature("web") else "保存并退出", "")
var _air := Control.new()
var _guide := preload("res://ui/HomeKineticGuide.gd").new()
var _print := ColorRect.new()
var _ink := ShaderMaterial.new()
var _left := PanelContainer.new()
var _right := PanelContainer.new()
var _status := Label.new()
var _signature := Control.new()
var _emblem := TextureRect.new()
var _landmarks: Array[HomeLandmark]
var _portrait := false
var _safe_start := Vector2.ZERO
var _safe_end := Vector2.ZERO
var _time := 0.0
var _entrance := 1.0
var _preview := false
var _grain := ShaderMaterial.new()
var _film := ColorRect.new()
var _strips: Array[ShaderMaterial] = []

func _ready() -> void:
	name = "HomeScreen"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cover)
	cover.texture = WORLD
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cover.mouse_filter = MOUSE_FILTER_IGNORE
	cover.hide()
	add_child(stage)
	_print.name = "Engraving"
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	_ink.shader = preload("res://assets/shaders/home_ink_reveal.gdshader")
	_ink.set_shader_parameter(&"wash", TitleIntroOverlay.SNOW_DISSOLVE)
	_print.material = _ink
	_print.hide()
	add_child(_print)
	_print.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_air)
	_air.name = "HomeAtmosphere"
	_air.mouse_filter = MOUSE_FILTER_IGNORE
	_air.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_air.draw.connect(_draw_air)
	_build_strips()
	_build_signature()
	_landmarks = [workshop, archive, settings, leave, launch]
	for mark in _landmarks:
		add_child(mark)
	_film.name = "PaperGrain"
	_film.mouse_filter = MOUSE_FILTER_IGNORE
	_grain.shader = GRAIN
	_film.material = _grain
	add_child(_film)
	_film.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()

func _strip(panel: PanelContainer) -> HBoxContainer:
	add_child(panel)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_strips.append(HomeLandmark.add_metal(panel, true).material as ShaderMaterial)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	panel.add_child(row)
	return row

func _utility(row: HBoxContainer, button: Button, title: String, width: int) -> void:
	if row.get_child_count():
		_divider(row)
	row.add_child(button)
	button.custom_minimum_size = Vector2(width, 34)
	button.text = title
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 13)
	for state in ["font_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", TechChrome.make_chamfer("klein", 4.0, Vector2(4, 2)))
	button.add_theme_stylebox_override("pressed", TechChrome.make_chamfer("dark_hover", 4.0, Vector2(4, 2)))
	button.add_theme_color_override("font_hover_color", Color("9cecff"))
	button.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	button.pressed.connect(func() -> void: AudioManager.play_ui_click())

func _divider(row: HBoxContainer) -> void:
	var line := ColorRect.new()
	line.color = Color("bbd3ff75")
	line.custom_minimum_size = Vector2(1, 16)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(line)

func _build_strips() -> void:
	var left := _strip(_left)
	_strips[0].set_shader_parameter(&"chamfer", 7.0)
	_utility(left, replay, "‹  封面", 76)
	TechChrome.attach_ae_beacon(replay, Vector2(0.22, 0.5), 32.0, Color("5cd6ff"), 0.0)
	_utility(left, encore, "重播", 54)
	encore.accessibility_description = "重播主页入场"
	_divider(left)
	left.add_child(currency)
	currency.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	currency.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	currency.custom_minimum_size.x = 126
	currency.add_theme_font_size_override("font_size", 13)
	currency.add_theme_color_override("font_color", Color("d9eaff"))
	var right := _strip(_right)
	_strips[1].set_shader_parameter(&"chamfer", 7.0)
	_utility(right, tutorial, "玩法教学", 86)
	_utility(right, manual, "档案手册", 86)
	_utility(right, mute, "音效开", 76)
	add_child(_status)
	_status.text = "TERMINAL // RUNELINE-09 · BUILD v" + SimWorld.VERSION
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ThemeFactory.heading(_status, 10, 1)
	_status.add_theme_color_override("font_color", Color("273452"))
	_status.add_theme_color_override("font_outline_color", Color("f9faffe0"))
	_status.add_theme_constant_override("outline_size", 3)

func _build_signature() -> void:
	add_child(_signature)
	_signature.mouse_filter = MOUSE_FILTER_IGNORE
	var crop := AtlasTexture.new()
	crop.atlas = EMBLEM
	crop.region = Rect2(126, 8, 528, 224)
	var lettering := ShaderMaterial.new()
	lettering.shader = preload("res://assets/shaders/home_signature.gdshader")
	_emblem.material = lettering
	_emblem.texture = crop
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.size = Vector2(334, 142)
	_emblem.mouse_filter = MOUSE_FILTER_IGNORE
	_signature.add_child(_emblem)
	_signature.add_child(stats)
	stats.position = Vector2(4, 148)
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", Color("33405d"))
	stats.add_theme_color_override("font_outline_color", Color("f9fafdce"))
	stats.add_theme_constant_override("outline_size", 3)

func set_insets(insets: Dictionary) -> void:
	_safe_start = Vector2(float(insets.get("left", 0)), float(insets.get("top", 0)))
	_safe_end = Vector2(float(insets.get("right", 0)), float(insets.get("bottom", 0)))
	_layout()

func _layout() -> void:
	cover.pivot_offset = size * CORE
	var area := Vector2(maxf(300.0, size.x - _safe_start.x - _safe_end.x), maxf(300.0, size.y - _safe_start.y - _safe_end.y))
	_portrait = size.y > size.x * 1.05

	if _portrait:
		replay.custom_minimum_size = Vector2(56, 36)
		encore.custom_minimum_size = Vector2(45, 36)
		currency.custom_minimum_size.x = clampf(area.x - 346, 80, 106)
		tutorial.custom_minimum_size = Vector2(72, 36)
		manual.custom_minimum_size = Vector2(72, 36)
		mute.custom_minimum_size = Vector2(64, 36)
		# On a phone the whale spans the viewport. Keep the index intact below it.
		var left := _safe_start.x + 22.0
		var width := area.x - 40.0
		var bottom := size.y - _safe_end.y - 20.0
		var h := clampf((area.y - 108.0 - size.y * 0.59) / 3.0 - 10, 54, 82)
		launch.size = Vector2(width * 0.63, 78)
		leave.size = Vector2(width * 0.34, 54)
		launch.origin = Vector2(left, bottom - 78)
		leave.origin = Vector2(left + width - leave.size.x, bottom - 66)
		for i in 3:
			var item := _landmarks[i]
			item.size = Vector2(width, h)
			item.origin = Vector2(left, bottom - 103.0 - h - (2 - i) * (h + 10))
		_emblem.size = Vector2(295, 125)
		stats.position = Vector2(0, 128)
		stats.size.x = area.x - 24
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		replay.custom_minimum_size = Vector2(76, 34)
		encore.custom_minimum_size = Vector2(54, 34)
		currency.custom_minimum_size.x = 126
		tutorial.custom_minimum_size = Vector2(86, 34)
		manual.custom_minimum_size = Vector2(86, 34)
		mute.custom_minimum_size = Vector2(76, 34)
		launch.size = Vector2(276, 84)
		leave.size = Vector2(192, 48)
		launch.origin = _safe_start + Vector2(area.x * 0.5 - 138, area.y - 134)
		leave.origin = size - _safe_end - Vector2(226, 86)
		# Match the optical centre of the A03 blue aperture, not the viewport.
		var spacing := clampf(area.y * 0.145, 99, 126)
		var width := clampf(size.x * 0.157 - _safe_end.x, 174, 236)
		for i in 3:
			var item := _landmarks[i]
			item.size = Vector2(width, 76)
			item.origin = Vector2(size.x - _safe_end.x - 27 - width, _safe_start.y + area.y * 0.508 - 38 + (i - 1) * spacing).round()
		# Leave the last sphere clear even when a wide screen crops the paper.
		var scale_bg := maxf(size.x / 1280.0, size.y / 720.0)
		var orbit_bottom := HomeParallaxStage.paper_center_y(size, scale_bg) + scale_bg * 172.0
		var height := clampf(size.y - _safe_end.y - orbit_bottom - 50, 98, 142)
		_emblem.size = Vector2(roundf(334 * height / 142), height)
		stats.position = Vector2(4, height + 6)
		stats.size.x = 348.0
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place_controls()
	_air.queue_redraw()

func set_reveal(progress: float, preview: bool) -> void:
	_preview = preview
	# Never sample the snow or UI when printing the four parallax layers.
	_print.visible = progress >= 1.0 and progress < _guide.FINISH
	_air.visible = progress > _guide.START
	_air.modulate.a = smoothstep(_guide.START, _guide.START + 0.05, progress)
	_film.visible = progress >= _guide.FINISH
	var zoom := 2.0 - 0.45 * pow(2.0 - progress, 3.2) if progress >= 1.0 else progress
	stage.set_reveal(zoom, preview)
	_guide.layout(stage, workshop, _portrait)
	_guide.seek(progress, _ink, size.max(Vector2.ONE))
	_grain.set_shader_parameter(&"preview_frame", 0.0 if preview else -1.0)
	if preview or progress == 0.0:
		_time = 0.0
		for mark in _landmarks:
			mark.set_light(0.0, _time)
		for strip in _strips:
			strip.set_shader_parameter("sweep_time", _time)
	cover.scale = Vector2.ONE * stage.get_core_scale()
	_entrance = clampf((progress - 1.49) / (TitleIntroOverlay.HOME_READY - 1.49), 0.0, 1.0)
	_place_controls()
	_air.queue_redraw()

func _place_controls() -> void:
	var bars := smoothstep(0.19, 0.66, _entrance)
	_left.modulate.a = bars
	_right.modulate.a = bars
	_status.modulate.a = bars
	var margin_x := 12.0 if _portrait else 16.0
	var top_y := 10.0 if _portrait else 14.0
	_left.position = _safe_start + Vector2(margin_x, top_y - (1.0 - bars) * 10)
	_left.size = _left.get_combined_minimum_size()
	_right.size = _right.get_combined_minimum_size()
	_right.position = Vector2(size.x - _safe_end.x - margin_x - _right.size.x, _left.position.y)
	_status.size.x = maxf(_right.size.x, 220.0)
	_status.position = Vector2(size.x - _safe_end.x - margin_x - _status.size.x, _right.position.y + (42.0 if _portrait else 71.0))
	var seal := smoothstep(0.08, 0.75, _entrance)
	_signature.modulate.a = seal
	if _portrait:
		var sig_y := _safe_start.y + 88.0
		_signature.position = Vector2(_safe_start.x + 12.0, sig_y + (1.0 - seal) * 14)
		_emblem.position.x = floorf((size.x - _safe_start.x - _safe_end.x - 24.0 - _emblem.size.x) * 0.5)
	else:
		_emblem.position.x = 0.0
		_signature.position = Vector2(_safe_start.x + 28, size.y - _safe_end.y - _emblem.size.y - 44 + (1.0 - seal) * 14)
	for i in _landmarks.size():
		var mark := _landmarks[i]
		var fade := smoothstep(0.32 + i * 0.07, 0.72 + i * 0.07, _entrance)
		mark.modulate.a = fade
		mark.position = mark.origin + Vector2(0, (1.0 - fade) * 16)

func retract_controls() -> void:
	var departure := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for element: Control in [_left, _right, _status, _signature, workshop, archive, settings, launch, leave]:
		var slide := Vector2(42, 0)
		if element in [_left, _right, _status]:
			slide = Vector2(0, -21)
		elif element == _signature:
			slide = Vector2(-28, 0)
		elif element == launch:
			slide = Vector2(0, -23)
		departure.tween_property(element, "position", element.position + slide, 0.16)
		departure.tween_property(element, "modulate:a", 0.0, 0.14)
	departure.chain().tween_interval(0.12)
	departure.chain().tween_callback(_place_controls)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _preview or _entrance == 0.0:
		return
	if not reduced_motion:
		_time += delta
		stage.step_motion(delta, _entrance == 1.0 and mouse_behavior_recursive != MOUSE_BEHAVIOR_DISABLED)
	cover.scale = Vector2.ONE * stage.get_core_scale()
	for strip in _strips:
		strip.set_shader_parameter(&"sweep_time", _time)
	# An unmoved pointer must not light a second route during keyboard navigation.
	var owner_control := get_viewport().gui_get_focus_owner()
	var navigating := owner_control is HomeLandmark and owner_control.has_focus(true)
	for mark in _landmarks:
		var active := _entrance == 1.0 and (mark == owner_control if navigating else mark.is_hovered())
		var value := move_toward(mark.highlight, 1.0 if active else 0.0, 1.0 if reduced_motion else delta * 6.0)
		mark.set_light(value, _time)
	_air.queue_redraw()

func _draw_air() -> void:
	var center := stage.get_core_center()
	var radius := 158.0 * stage.get_hero_scale() * stage.get_core_scale()
	for i in 42:
		var depth := float(i % 3 + 1) / 3.0
		var uv := Vector2(fposmod(0.618 * i + _time * depth * 0.015 + 0.02 * sin(i + _time * 0.5), 1.0),
			fposmod(i * 0.411 + _time * (0.006 + depth * 0.023), 1.0))
		var r := 0.42 + depth * 1.33
		var pulse := 0.75 + 0.25 * sin(_time * 1.8 + i)
		_air.draw_circle(uv * size, r * 1.5, Color(0.26, 0.44, 0.81, 0.28 * pulse), true, -1, true)
		_air.draw_circle(uv * size, r, Color(Color.WHITE, pulse), true, -1, true)
	var orbit := radius * 1.12
	for i in 2:
		var angle := 0.72 + PI * i - _time * 0.095
		var node := center + Vector2.from_angle(angle) * orbit
		_air.draw_arc(center, orbit, angle, angle + 2.69, 96, Color("35477861"), 1.0, true)
		_air.draw_arc(center, orbit - 1.0, angle, angle + 0.72, 32, Color("e1efffc9"), 1.0, true)
		_air.draw_circle(node, 4.0, Color("344d95"), true, -1, true)
		_air.draw_circle(node, 3.1, Color("98b9ef"), true, -1, true)
		_air.draw_circle(node - Vector2(0.8, 1.0), 1.7, Color.WHITE, true, -1, true)
	for i in 4:
		var start := _time * 0.045 + i * PI * 0.5
		_air.draw_arc(center, radius, start, start + 1.34, 54, Color(BLUE, 0.26), 1.0, true)
		for j in 6:
			var axis := Vector2.from_angle(start + j * 0.042)
			var pulse := 0.51 + 0.27 * sin(_time * 1.8 - j * 0.42)
			_air.draw_line(center + axis * (radius + 2), center + axis * (radius + (10 if j == 0 else 5)),
				Color(BLUE, pulse), 1.0, true)
	_guide.layout(stage, workshop, _portrait)
	var seal := _signature.position + _emblem.size * Vector2(1, 0.585)
	if _portrait:
		seal = _signature.position + _emblem.position + Vector2(3, 73)
	_guide.draw(_air, _landmarks, seal, _time)
