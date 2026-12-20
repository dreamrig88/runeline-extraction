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
var tutorial := Button.new()
var manual := Button.new()
var launch := HomeLandmark.new(1, "INITIATE DIVE", "接入深渊", "开始游戏 · LAUNCH EXPEDITION")
var workshop := HomeLandmark.new(2, "CORE WORKSHOP", "核心改装", "")
var archive := HomeLandmark.new(3, "ARCHIVE LOG", "档案", "档案回溯 · 战绩与蓝图")
var settings := HomeLandmark.new(4, "SYSTEM CONFIG", "设置", "终端校准 · 音频与显示")
var leave := HomeLandmark.new(5, "SAVE & EXIT", "保存并返回封面" if OS.has_feature("web") else "保存并退出", "")
var _air := Control.new()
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
	launch.size = Vector2(276, 84)
	workshop.size = Vector2(224, 78)
	archive.size = Vector2(218, 74)
	settings.size = Vector2(218, 74)
	leave.size = Vector2(192, 48)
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
	button.add_theme_stylebox_override("hover", ThemeFactory.make_box(BLUE, BLUE, 0, 0, 0))
	button.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_KLEIN_DEEP, BLUE, 0, 0, 0))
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
	_utility(left, replay, "‹  封面", 76)
	_divider(left)
	left.add_child(currency)
	currency.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	currency.custom_minimum_size.x = 126
	currency.add_theme_font_size_override("font_size", 13)
	currency.add_theme_color_override("font_color", Color("d9eaff"))
	var right := _strip(_right)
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
	_signature.draw.connect(func() -> void:
		var width := size.x - _safe_start.x - _safe_end.x - 24 if _portrait else 348.0
		var rect := Rect2(-5, -4, width + 10, 154 if _portrait else 177)
		_signature.draw_rect(rect, Color("fbfbf6dc"))
		_signature.draw_line(rect.position, rect.position + Vector2(40, 0), BLUE, 2)
	)
	var crop := AtlasTexture.new()
	crop.atlas = EMBLEM
	crop.region = Rect2(126, 8, 528, 224)
	_emblem.texture = crop
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.size = Vector2(334, 142)
	_emblem.mouse_filter = MOUSE_FILTER_IGNORE
	_signature.add_child(_emblem)
	_signature.add_child(stats)
	stats.position = Vector2(4, 148)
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
	_signature.queue_redraw()
	if _portrait:
		replay.custom_minimum_size = Vector2(68, 36)
		currency.custom_minimum_size.x = 112
		tutorial.custom_minimum_size = Vector2(72, 36)
		manual.custom_minimum_size = Vector2(72, 36)
		mute.custom_minimum_size = Vector2(64, 36)
		var pad := 12.0
		var gap := 10.0
		var card_w := floorf((area.x - pad * 2.0 - gap) * 0.5)
		var card_h := 72.0
		var hero_w := area.x - pad * 2.0
		var hero_h := 80.0
		var hero_y := _safe_start.y + area.y - hero_h - 14.0
		var row2_y := hero_y - card_h - 14.0
		var row1_y := row2_y - card_h - gap
		workshop.size = Vector2(card_w, card_h)
		archive.size = Vector2(card_w, card_h)
		settings.size = Vector2(card_w, card_h)
		leave.size = Vector2(card_w, card_h)
		launch.size = Vector2(hero_w, hero_h)
		workshop.origin = Vector2(_safe_start.x + pad, row1_y)
		archive.origin = Vector2(_safe_start.x + pad + card_w + gap, row1_y)
		settings.origin = Vector2(_safe_start.x + pad, row2_y)
		leave.origin = Vector2(_safe_start.x + pad + card_w + gap, row2_y)
		launch.origin = Vector2(_safe_start.x + pad, hero_y)
		_emblem.size = Vector2(280, 119)
		stats.position = Vector2(0, 124)
		stats.size.x = area.x - pad * 2.0
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		replay.custom_minimum_size = Vector2(76, 34)
		currency.custom_minimum_size.x = 126
		tutorial.custom_minimum_size = Vector2(86, 34)
		manual.custom_minimum_size = Vector2(86, 34)
		mute.custom_minimum_size = Vector2(76, 34)
		launch.size = Vector2(276, 84)
		workshop.size = Vector2(224, 78)
		archive.size = Vector2(218, 74)
		settings.size = Vector2(218, 74)
		leave.size = Vector2(192, 48)
		launch.origin = _safe_start + Vector2(area.x * 0.5 - 138, area.y - 134)
		workshop.origin = _safe_start + Vector2(34, 126)
		archive.origin = _safe_start + Vector2(area.x - 434, 146)
		settings.origin = _safe_start + Vector2(area.x - 264, area.y * 0.3722)
		leave.origin = size - _safe_end - Vector2(226, 86)
		_emblem.size = Vector2(334, 142)
		stats.position = Vector2(4, 148)
		stats.size.x = 0.0
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place_controls()

func set_reveal(progress: float, preview: bool) -> void:
	_preview = preview
	# Skip the second full-screen grain pass while opaque title paper covers Home.
	_film.visible = progress >= 1.0
	_air.visible = progress >= 1.0
	stage.set_reveal(progress, preview)
	_grain.set_shader_parameter(&"preview_frame", 0.0 if preview else -1.0)
	if preview or progress == 0.0:
		_time = 0.0
		for mark in _landmarks:
			mark.set_light(0.0, _time)
		for strip in _strips:
			strip.set_shader_parameter("sweep_time", _time)
	# The reveal clock already eases out. Keep the artwork and optical reticle in phase.
	cover.scale = Vector2.ONE * stage.get_core_scale()
	_entrance = clampf((progress - 1.34) / (TitleIntroOverlay.HOME_READY - 1.34), 0.0, 1.0)
	_place_controls()
	_air.queue_redraw()

func _place_controls() -> void:
	var bars := smoothstep(0.0, 0.57, _entrance)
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
		var sig_y := _safe_start.y + 72.0
		_signature.position = Vector2(_safe_start.x + 12.0, sig_y + (1.0 - seal) * 14)
		_emblem.position.x = floorf((size.x - _safe_start.x - _safe_end.x - 24.0 - _emblem.size.x) * 0.5)
	else:
		_emblem.position.x = 0.0
		_signature.position = Vector2(_safe_start.x + 28, size.y - _safe_end.y - 186 + (1.0 - seal) * 14)
	for i in _landmarks.size():
		var mark := _landmarks[i]
		var fade := smoothstep(0.09 + i * 0.09, 0.64 + i * 0.09, _entrance)
		mark.modulate.a = fade
		mark.position = mark.origin + Vector2(0, (1.0 - fade) * 16)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _preview or _entrance == 0.0:
		return
	_time += delta
	stage.step_motion(delta, _entrance == 1.0 and mouse_behavior_recursive != MOUSE_BEHAVIOR_DISABLED)
	cover.scale = Vector2.ONE * stage.get_core_scale()
	for strip in _strips:
		strip.set_shader_parameter(&"sweep_time", _time)
	for mark in _landmarks:
		var active := _entrance == 1.0 and (mark.is_hovered() or mark.has_focus(true))
		var value := move_toward(mark.highlight, 1.0 if active else 0.0, delta * 6.0)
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
	for mark in _landmarks:
		if mark.highlight > 0.0:
			var target := mark.position + mark.size * 0.5 + mark.lift()
			var direction := (target - center).normalized()
			var half := mark.size * 0.5 + Vector2(14, 14)
			if mark == launch:
				half.y += 19.0
			var distance := 1.0 / maxf(absf(direction.x) / half.x, absf(direction.y) / half.y)
			var node := center.lerp(target - direction * distance, smoothstep(0.0, 1.0, mark.highlight))
			var ink := Color(BLUE, mark.highlight * 0.86)
			var normal := direction.orthogonal()
			_air.draw_line(center, node, Color(Color.WHITE, ink.a * 0.69), 2.8, true)
			_air.draw_line(center, node, ink, 1.1, true)
			_air.draw_circle(node, 9.0, ink, false, 1.0, true)
			_air.draw_circle(node, 5.0, ink, false, 1.0, true)
			_air.draw_circle(node, 1.9, ink, true, -1, true)
			_air.draw_line(node + normal * 7.0, node + normal * 14.0, ink, 1.0, true)
			_air.draw_line(node - normal * 7.0, node - normal * 14.0, ink, 1.0, true)
