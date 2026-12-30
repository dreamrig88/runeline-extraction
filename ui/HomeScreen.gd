class_name HomeScreen
extends Control

const BLUE := HomeLandmark.BLUE
const INK := HomeLandmark.INK
const SLATE := HomeLandmark.SLATE
var cover := TextureRect.new()
var stage := HomeParallaxStage.new()
var currency := Label.new()
var stats := Label.new()
var mute := Button.new()
var replay := Button.new()
var encore := Button.new()
var reduced_motion := false:
	set(value):
		reduced_motion = value
		stage_hub.reduced_motion = value
var stage_frozen := false
var tutorial := Button.new()
var manual := Button.new()
var armory := Button.new()
var stages_btn := Button.new()
var endless_btn := Button.new()
var stage_hub := StageHubWidget.new()
var launch := HomeLandmark.new(1, "接入深渊", "整备军械库 · ARMORY")
var workshop := HomeLandmark.new(2, "核心改装", "")
var archive := HomeLandmark.new(3, "航行档案", "档案回溯 · 战绩与蓝图")
var settings := HomeLandmark.new(4, "系统设置", "终端校准 · 音频与显示")
var leave := HomeLandmark.new(5, "保存并返回封面" if OS.has_feature("web") else "保存并退出", "")
const RETURN_FILM := "res://assets/dive/tide_return.ogv"
var _idle: VideoStreamPlayer
var _light := ShaderMaterial.new()
var _left := PanelContainer.new()
var _right := PanelContainer.new()
var _status := Label.new()
var _signature := Control.new()
var _emblem := TextureRect.new()
var _landmarks: Array[HomeLandmark]
var _portrait := false
var _density := 1.0
var _stacked := false
var _safe_start := Vector2.ZERO
var _safe_end := Vector2.ZERO
var _time := 0.0
var _entrance := 1.0
var _preview := false
var _rail_hover := StyleBoxFlat.new()
var _rail_press := StyleBoxFlat.new()
var _meta_font := FontVariation.new()

func _ready() -> void:
	name = "HomeScreen"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stock := ColorRect.new()
	stock.mouse_filter = MOUSE_FILTER_IGNORE
	stock.color = TitlePosterChrome.PAPER
	add_child(stock)
	stock.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(stage)
	stage.hide()
	add_child(cover)
	_light = TitlePosterChrome.glaze(cover, true)
	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" and ResourceLoader.exists(RETURN_FILM):
		_idle = VideoStreamPlayer.new()
		_idle.expand = true
		_idle.loop = true
		_idle.stream = load(RETURN_FILM)
		_idle.mouse_filter = MOUSE_FILTER_IGNORE
		_idle.material = _light
		_idle.hide()
		add_child(_idle)
	_init_rail_styles()
	_build_strips()
	_build_signature()
	_landmarks = [launch, workshop, archive, settings, leave]
	for mark in _landmarks:
		add_child(mark)
	resized.connect(_layout)
	_layout()

func _init_rail_styles() -> void:
	_meta_font.base_font = ThemeFactory.TYPEFACE
	_meta_font.variation_embolden = 0.22
	_meta_font.spacing_glyph = 1
	_rail_hover.bg_color = Color(BLUE, 0.065)
	_rail_hover.border_width_bottom = 2
	_rail_hover.border_color = BLUE
	_rail_press.bg_color = Color(BLUE, 0.14)
	_rail_press.border_width_bottom = 2
	_rail_press.border_color = BLUE

func _strip(panel: PanelContainer, veil_alpha: float) -> HBoxContainer:
	add_child(panel)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.draw.connect(_draw_rail.bind(panel, veil_alpha))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	panel.add_child(row)
	return row

func _draw_rail(panel: PanelContainer, veil_alpha: float) -> void:
	var w := panel.size.x
	var h := panel.size.y
	if w <= 2.0 or h <= 2.0:
		return
	if _portrait and panel == _left:
		panel.draw_rect(Rect2(Vector2.ZERO, panel.size), Color(HomeLandmark.FROST, 0.90))
	else:
		var mist_alpha := maxf(veil_alpha, 0.56 if _portrait else veil_alpha)
		HomeLandmark.draw_mist(panel, Rect2(-32.0, -8.0, w + 64.0, h + 16.0), mist_alpha)
		if mist_alpha >= 0.70:
			HomeLandmark.draw_mist(panel, Rect2(-12.0, -2.0, w + 24.0, h + 4.0), mist_alpha * 0.85)
	panel.draw_line(Vector2(0.0, h - 0.5), Vector2(w, h - 0.5), Color(INK, 0.24), 1.0)
	panel.draw_line(Vector2(0.5, h - 4.0), Vector2(0.5, h), Color(INK, 0.36), 1.0)
	panel.draw_line(Vector2(w - 0.5, h - 4.0), Vector2(w - 0.5, h), Color(INK, 0.36), 1.0)

func _utility(row: HBoxContainer, button: Button, title: String, width: int) -> void:
	if row.get_child_count():
		_divider(row)
	row.add_child(button)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(width, 32)
	button.text = title
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 12)
	for state in ["font_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_hover_color", BLUE)
	button.add_theme_color_override("font_pressed_color", BLUE)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", _rail_hover)
	button.add_theme_stylebox_override("hover", _rail_hover)
	button.add_theme_stylebox_override("pressed", _rail_press)
	button.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	button.pressed.connect(func() -> void: AudioManager.play_ui_click())

func _divider(row: HBoxContainer) -> void:
	var line := ColorRect.new()
	line.color = Color(INK, 0.22)
	line.custom_minimum_size = Vector2(1, 12)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(line)

func _build_strips() -> void:
	var left := _strip(_left, 0.24)
	_utility(left, replay, "‹  封面", 72)
	_utility(left, encore, "重播", 52)
	encore.accessibility_description = "重播主页入场"
	_divider(left)
	left.add_child(currency)
	currency.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	currency.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	currency.size_flags_horizontal = SIZE_EXPAND_FILL
	currency.add_theme_color_override("font_color", BLUE)
	var right := _strip(_right, 0.88)
	_utility(right, armory, "军械库", 74)
	_utility(right, tutorial, "玩法教学", 82)
	_utility(right, manual, "档案手册", 82)
	_utility(right, mute, "音效开", 72)
	add_child(stage_hub); stage_hub.bind_buttons(stages_btn, endless_btn)
	add_child(_status)
	_status.text = "v" + SimWorld.VERSION
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_font_override("font", _meta_font)
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(SLATE, 0.82))

func _build_signature() -> void:
	add_child(_signature)
	_signature.mouse_filter = MOUSE_FILTER_IGNORE
	_signature.add_child(_emblem)
	_signature.add_child(stats)
	_emblem.texture = preload("res://assets/art/tide_seal.png")
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.mouse_filter = MOUSE_FILTER_IGNORE
	stats.add_theme_color_override("font_color", INK)
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats.mouse_filter = MOUSE_FILTER_IGNORE

func set_insets(insets: Dictionary) -> void:
	_safe_start = Vector2(float(insets.get("left", 0)), float(insets.get("top", 0)))
	_safe_end = Vector2(float(insets.get("right", 0)), float(insets.get("bottom", 0)))
	_layout()

func _layout() -> void:
	if _landmarks.is_empty() or size.x <= 0.0:
		return
	var area := size - _safe_start - _safe_end
	_portrait = area.x < area.y * 1.23
	_density = clampf(get_viewport_rect().size.x / maxf(1.0, get_window().size.x), 1.0, 2.1)
	_density = minf(_density, area.x / (392.0 if _portrait else 808.0))
	var compact := not _portrait and area.y / _density < 520.0
	_stacked = _portrait and area.x / _density < 560
	var tight := compact or _portrait
	for rail in [_left, _right, stage_hub]:
		rail.scale = Vector2.ONE * _density
	replay.custom_minimum_size = Vector2(52 if tight else 72, 42)
	encore.custom_minimum_size = Vector2(42 if tight else 52, 42)
	currency.custom_minimum_size.x = 114 if tight else 134
	currency.add_theme_font_size_override("font_size", 11 if tight else 13)
	armory.custom_minimum_size = Vector2(52 if tight else 74, 42)
	tutorial.custom_minimum_size = Vector2(64 if tight else 82, 42)
	manual.custom_minimum_size = Vector2(64 if tight else 82, 42)
	mute.custom_minimum_size = Vector2(54 if tight else 72, 42)
	var box := TitlePosterChrome.aperture(size, true)
	cover.position = box.position
	cover.size = box.size
	_light.set_shader_parameter(&"edge", 1.0 if box.size.y < size.y - 1.0 else 0.0)
	if _idle:
		_idle.position = box.position
		_idle.size = box.size
	_status.visible = not tight
	var nav_scale := minf(_density, 1.56)
	var margin := minf(area.x * 0.052, 100.0) if not tight else 28.0
	var width := clampf(area.x * 0.257, 304.0, 376.0) if not compact else area.x * 0.276
	if _portrait:
		width = minf(area.x - margin * 2.0, 650.0)
	var x := _safe_start.x + ((area.x - width) * 0.5 if _portrait else area.x - margin - width)
	var row_h := clampf(area.y * 0.095, 57.0, 84.0)
	if tight:
		row_h = maxf(row_h, 43.0 * _density)
	var hero_h := row_h * (1.28 if tight else 1.45)
	var gap := row_h * 0.21
	var span := hero_h + row_h * 4 + gap * 2
	var start := maxf(0.0, area.y - span)
	var y := _safe_start.y + (start - 28.0 if _portrait else start * 0.575)
	launch.origin = Vector2(x, y).round()
	launch.size = Vector2(width, hero_h) / nav_scale
	for i in 4:
		var entry := _landmarks[i + 1]
		entry.origin = Vector2(x, y + hero_h + gap + i * row_h + (gap if i == 3 else 0.0)).round()
		entry.size = Vector2(width, row_h) / nav_scale
	for mark in _landmarks:
		mark.scale = Vector2.ONE * nav_scale
	var signature_w := 365.0 if not tight else 430.0
	_signature.size = Vector2(signature_w, 108.0 if not tight else 92.0)
	stats.position = Vector2(1, _signature.size.y - 24)
	stats.size.x = signature_w
	stats.add_theme_font_size_override("font_size", 14 if tight else 12)
	_emblem.size = Vector2(247, 62) if tight else Vector2(286, 72)
	_signature.visible = not _portrait
	_emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_status.size = Vector2(128, 22)
	_status.position = Vector2(x + width - 128, size.y - _safe_end.y - 45)
	_place_controls()

func set_reveal(progress: float, preview: bool) -> void:
	_preview = preview
	_entrance = clampf((progress - 1.5) * 2.0, 0.0, 1.0)
	if progress == 0.0 or preview:
		_time = 0.0
		for mark in _landmarks:
			mark.set_light(0.0, 0.0)
	_light.set_shader_parameter(&"strength", 0.0)
	_place_controls()


func _place_controls() -> void:
	if _landmarks.is_empty():
		return
	var bars := smoothstep(0.19, 0.66, _entrance)
	_light.set_shader_parameter(&"rail", bars)
	_left.modulate.a = bars
	_right.modulate.a = bars
	_status.modulate.a = bars
	var area := Vector2(maxf(300.0, size.x - _safe_start.x - _safe_end.x), maxf(300.0, size.y - _safe_start.y - _safe_end.y))
	var compact := not _portrait and area.y / _density < 520.0
	var margin_l := 12.0 if _portrait else (16.0 if (compact or _safe_start.x > 1.0) else 32.0)
	var margin_r := 12.0 if _portrait else (14.0 if (compact or _safe_end.x > 1.0) else 32.0)
	var top_y := 8.0 if (_portrait or compact) else (12.0 if _safe_start.y > 1.0 else 18.0)
	var rise := (1.0 - bars) * 10.0
	_left.size = _left.get_combined_minimum_size()
	_right.size = _right.get_combined_minimum_size()
	_left.position = _safe_start + Vector2(margin_l, top_y - rise)
	if _stacked:
		var rail_w := (area.x - margin_l - margin_r) / _density
		_left.size.x = rail_w
		_right.size.x = rail_w
	var right_y := _left.position.y + (_left.size.y * _density + 4.0 if _stacked else 0.0)
	_right.position = Vector2(size.x - _safe_end.x - margin_r - _right.size.x * _density, right_y)
	stage_hub.place(size, _safe_start, _safe_end, _left, _right, _portrait, compact, bars, rise)
	_signature.modulate.a = smoothstep(0.15, 0.84, _entrance)
	_signature.position = Vector2(_safe_start.x + (38.0 if compact else 54.0),
			size.y - _safe_end.y - _signature.size.y - (16.0 if compact else 35.0) + rise)
	for i in _landmarks.size():
		var mark := _landmarks[i]
		var alpha := smoothstep(0.03 + i * 0.075, 0.61 + i * 0.084, _entrance)
		mark.modulate.a = alpha
		mark.position = mark.origin + Vector2(22.0 * (1.0 - alpha), 0.0)

func _process(delta: float) -> void:
	var live := is_visible_in_tree() and not _preview and _entrance >= 1.0
	if _idle:
		if live and not reduced_motion and not stage_frozen:
			if not _idle.is_playing():
				_idle.play()
			_idle.visible = _idle.visible or _idle.stream_position > 0.01
		elif _idle.is_playing() or _idle.visible:
			_idle.hide()
			_idle.stop()
		cover.visible = not _idle.visible
	if not is_visible_in_tree() or _preview or _entrance <= 0.0:
		return
	var still := reduced_motion or stage_frozen
	if not still:
		_time += delta
	var strength := 0.0 if still else smoothstep(0.0, 0.88, _time)
	_light.set_shader_parameter(&"phase", _time)
	_light.set_shader_parameter(&"strength", strength)
	_light.set_shader_parameter(&"glance", get_local_mouse_position() / size.max(Vector2.ONE) - Vector2.ONE * 0.5)
	var owner_control := get_viewport().gui_get_focus_owner()
	var navigating := owner_control is HomeLandmark and owner_control.has_focus(true)
	for mark in _landmarks:
		var active := _entrance == 1.0 and (mark == owner_control if navigating else mark.is_hovered())
		mark.set_light(move_toward(mark.highlight, 1.0 if active else 0.0, 1.0 if still else delta * 6.0), _time)


func retract_controls() -> void:
	var departure := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for element: Control in [_left, _right, _status, stage_hub, _signature, workshop, archive, settings, launch, leave]:
		var slide := Vector2(42, 0)
		if element in [_left, _right, _status, stage_hub]:
			slide = Vector2(0, -21)
		elif element == _signature:
			slide = Vector2(-28, 0)
		elif element == launch:
			slide = Vector2(0, -23)
		departure.tween_property(element, "position", element.position + slide, 0.16)
		departure.tween_property(element, "modulate:a", 0.0, 0.14)
	departure.chain().tween_interval(0.12)
	departure.chain().tween_callback(_place_controls)

func refresh_campaign(snap: Dictionary, stages_doc: Dictionary = {}) -> void:
	var copy := stage_hub.refresh(snap, stages_doc)
	launch.heading = str(copy["title"])
	launch.caption = str(copy["sub"])
	launch.accessibility_name = launch.heading.replace("接入 S", "出战  S")
	launch.accessibility_description = launch.caption
	_place_controls()
	launch.queue_redraw()
