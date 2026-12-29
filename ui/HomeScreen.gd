class_name HomeScreen
extends Control

const BLUE := HomeLandmark.BLUE
const INK := HomeLandmark.INK
const SLATE := HomeLandmark.SLATE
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
var launch := HomeLandmark.new(1, "INITIATE DIVE", "接入深渊", "整备军械库 · ARMORY")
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
var _ultrawide := false
var _density := 1.0
var _stacked := false
var _safe_start := Vector2.ZERO
var _safe_end := Vector2.ZERO
var _time := 0.0
var _entrance := 1.0
var _preview := false
var _grain := ShaderMaterial.new()
var _film := ColorRect.new()
var _rail_hover := StyleBoxFlat.new()
var _rail_press := StyleBoxFlat.new()
var _meta_font := FontVariation.new()

func _ready() -> void:
	name = "HomeScreen"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cover)
	cover.texture = WORLD
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT); cover.mouse_filter = MOUSE_FILTER_IGNORE; cover.hide()
	add_child(stage)
	_print.name = "Engraving"; _print.mouse_filter = MOUSE_FILTER_IGNORE
	_ink.shader = preload("res://assets/shaders/home_ink_reveal.gdshader")
	_ink.set_shader_parameter(&"wash", TitleIntroOverlay.SNOW_DISSOLVE)
	_ink.set_shader_parameter(&"flow", TitleIntroOverlay.SNOW_FLOW)
	_print.material = _ink; _print.hide(); add_child(_print)
	_print.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_air)
	_air.name = "HomeAtmosphere"; _air.mouse_filter = MOUSE_FILTER_IGNORE
	_air.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _air.draw.connect(_draw_air)
	_init_rail_styles(); _build_strips(); _build_signature()
	_landmarks = [workshop, archive, settings, leave, launch]
	for mark in _landmarks: add_child(mark)
	_film.name = "PaperGrain"; _film.mouse_filter = MOUSE_FILTER_IGNORE
	_grain.shader = GRAIN; _film.material = _grain; add_child(_film)
	_film.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
	if (_ultrawide or _portrait) and panel == _left:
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
	_status.text = "TERMINAL // RUNELINE-09 · BUILD v" + SimWorld.VERSION
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_font_override("font", _meta_font)
	_status.add_theme_font_size_override("font_size", 9)
	_status.add_theme_color_override("font_color", Color(SLATE, 0.82))

func _build_signature() -> void:
	add_child(_signature)
	_signature.mouse_filter = MOUSE_FILTER_IGNORE
	_signature.draw.connect(_draw_signature_mist)
	var crop := AtlasTexture.new()
	crop.atlas = EMBLEM
	crop.region = Rect2(126, 8, 528, 224)
	var lettering := ShaderMaterial.new()
	lettering.shader = preload("res://assets/shaders/home_signature.gdshader")
	_emblem.material = lettering
	_emblem.texture = crop
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.size = Vector2(260, 110)
	_emblem.mouse_filter = MOUSE_FILTER_IGNORE
	_signature.add_child(_emblem)
	_signature.add_child(stats)
	stats.position = Vector2(4, 108)
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats.add_theme_font_override("font", _meta_font)
	stats.add_theme_color_override("font_color", Color(INK, 0.78))

func _draw_signature_mist() -> void:
	var w := maxf(_emblem.size.x, stats.size.x)
	var h := stats.position.y + 20.0
	var base_x := _emblem.position.x if _portrait else 0.0
	HomeLandmark.draw_mist(_signature, Rect2(base_x - 44.0, -14.0, w + 96.0, h + 44.0), 0.86)
	HomeLandmark.draw_mist(_signature, Rect2(stats.position.x - 24.0, stats.position.y - 10.0, stats.size.x + 56.0, 36.0), 0.78)

func set_insets(insets: Dictionary) -> void:
	_safe_start = Vector2(float(insets.get("left", 0)), float(insets.get("top", 0)))
	_safe_end = Vector2(float(insets.get("right", 0)), float(insets.get("bottom", 0)))
	_layout()

func _layout() -> void:
	cover.pivot_offset = size * CORE
	var area := Vector2(maxf(300.0, size.x - _safe_start.x - _safe_end.x), maxf(300.0, size.y - _safe_start.y - _safe_end.y))
	_portrait = size.y > size.x * 1.05
	_ultrawide = not _portrait and size.x > size.y * 1.92

	# Godot expands the logical canvas to 1558×720 on a physical 844×390 phone.
	_density = clampf(get_viewport_rect().size.x / maxf(1.0, get_window().size.x), 1.0, 2.1)
	var compact := not _portrait and area.y / _density < 520.0
	_stacked = _portrait and area.x / _density < 514
	for rail in [_left, _right, stage_hub]:
		rail.scale = Vector2.ONE * _density
	var tight := compact or _portrait
	replay.custom_minimum_size = Vector2(52 if tight else 72, 42)
	encore.custom_minimum_size = Vector2(42 if tight else 52, 42)
	currency.custom_minimum_size.x = 114 if tight else 134
	currency.add_theme_font_size_override("font_size", 11 if tight else 12)
	stats.add_theme_font_size_override("font_size", maxi(11, roundi(8.5 * _density)))
	armory.custom_minimum_size = Vector2(52 if tight else 74, 42)
	tutorial.custom_minimum_size = Vector2(64 if tight else 82, 42)
	manual.custom_minimum_size = Vector2(64 if tight else 82, 42)
	mute.custom_minimum_size = Vector2(54 if tight else 72, 42)
	var nav_scale := 1.0 if _portrait else minf(_density, 1.48)
	for mark in _landmarks:
		mark.scale = Vector2.ONE * nav_scale
	if _portrait:
		var left := _safe_start.x + 22.0
		var width := area.x - 44.0
		var bottom := size.y - _safe_end.y - 20.0
		var h := clampf((area.y - 114.0 - size.y * 0.59) / 3.0 - 10.0, maxf(50.0, ceilf(42.0 * _density)), 74.0)
		launch.size = Vector2(width * 0.62, 68.0)
		leave.size = Vector2(width * 0.34, maxf(52.0, ceilf(42.0 * _density)))
		launch.origin = Vector2(left, bottom - launch.size.y)
		leave.origin = Vector2(left + width - leave.size.x, bottom - leave.size.y)
		for i in 3:
			var item := _landmarks[i]
			item.size = Vector2(width, h)
			item.origin = Vector2(left, bottom - launch.size.y - 22.0 - h - (2 - i) * (h + 10.0))
			item.set_veil(0.76)
		leave.set_veil(0.76)
		var emb_h := clampf(area.x * 0.27, 88.0, 118.0)
		_emblem.size = Vector2(roundf(334.0 * emb_h / 142.0), emb_h)
		stats.position = Vector2(0.0, emb_h - 2.0)
		stats.size.x = area.x - 24.0
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_signature.size = Vector2(area.x - 24.0, stats.position.y + 18.0)
	else:
		var margin_r := 14.0 if (compact or _safe_end.x > 1.0) else 32.0
		var bottom_pad := 12.0 if (compact or _safe_end.y > 1.0) else 30.0
		var datum_y := size.y - _safe_end.y - bottom_pad
		var col_w := 172.0 if compact else clampf(roundf(area.x * 0.140625), 144.0, 180.0)
		var col_x := roundf(size.x - _safe_end.x - margin_r - col_w * nav_scale)
		var item_h := maxf(ceilf(42.0 * _density / nav_scale), clampf(roundf(area.y * 0.0889 / nav_scale), 44.0, 64.0))
		var spacing := maxf((item_h + 10.0) * nav_scale, clampf(roundf(area.y * 0.1222), 52.0, 88.0))
		var top_min := _safe_start.y + (64.0 if compact else 272.0)
		var stack_h := item_h * nav_scale + 2.0 * spacing
		var stack_y := clampf(roundf(_safe_start.y + area.y * 0.3778), top_min, datum_y - 68.0 - stack_h)
		var nav_veils := [0.88, 0.86, 0.90]
		for i in 3:
			var item := _landmarks[i]
			item.size = Vector2(col_w, item_h)
			item.origin = Vector2(col_x, roundf(stack_y + i * spacing))
			item.set_veil(nav_veils[i])

		var launch_h := 60.0 if compact else 64.0
		var launch_w := clampf(roundf(area.x * 0.2078), 216.0, 266.0)
		var leave_h := maxf(52.0, ceilf(42.0 * _density / nav_scale))
		leave.size = Vector2(col_w, leave_h)
		leave.origin = Vector2(col_x, datum_y - leave_h)
		leave.set_veil(0.88)

		var swiss_x := roundf(_safe_start.x + area.x * 0.5 - 38.0)
		var launch_x := clampf(swiss_x, _safe_start.x + 280.0, col_x - launch_w * nav_scale - 28.0)
		launch.size = Vector2(launch_w, launch_h)
		launch.origin = Vector2(launch_x, datum_y - launch_h)

		var emb_h := minf(120.0, roundf(72.0 * _density)) if compact else clampf(roundf(area.y * 0.153), 90.0, 110.0)
		_emblem.size = Vector2(roundf(334.0 * emb_h / 142.0), emb_h)
		stats.position = Vector2(4.0, emb_h - 4.0)
		stats.size.x = minf(420.0 * _density, launch_x - _safe_start.x - 44.0)
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_signature.size = Vector2(maxf(_emblem.size.x, stats.size.x), stats.position.y + 18.0)
	launch.pivot_offset.y = launch.size.y
	leave.pivot_offset.y = leave.size.y
	_status.visible = not _portrait and not compact
	_place_controls()
	for layer in [_left, _right, _status, _signature, _air]:
		layer.queue_redraw()

func set_reveal(progress: float, preview: bool) -> void:
	_preview = preview
	_print.visible = progress >= 1.0 and progress < _guide.FINISH
	_air.visible = progress > _guide.START
	_air.modulate.a = smoothstep(_guide.START, _guide.START + 0.05, progress)
	_film.visible = progress >= _guide.FINISH
	var zoom := 2.0 - 0.45 * pow(2.0 - progress, 3.2) if progress >= 1.0 else progress
	stage.set_reveal(zoom, preview)
	if stage_frozen:
		stage.lock_rest()
	_guide.layout(stage, workshop, _portrait)
	_guide.seek(progress, _ink, size.max(Vector2.ONE))
	_grain.set_shader_parameter(&"preview_frame", 0.0 if preview else -1.0)
	if preview or progress == 0.0:
		_time = 0.0
		for mark in _landmarks:
			mark.set_light(0.0, _time)
	cover.scale = Vector2.ONE * stage.get_core_scale()
	_entrance = clampf((progress - 1.49) / (TitleIntroOverlay.HOME_READY - 1.49), 0.0, 1.0)
	_place_controls()
	_air.queue_redraw()

func _place_controls() -> void:
	var bars := smoothstep(0.19, 0.66, _entrance)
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
	_status.size.x = maxf(_right.size.x, 226.0)
	var status_y := _right.position.y + (_right.size.y * _density + 6.0 if _ultrawide else clampf(roundf(area.y * 0.189), 96.0, 180.0))
	_status.position = Vector2(size.x - _safe_end.x - margin_r - _status.size.x, status_y)
	var seal := smoothstep(0.08, 0.75, _entrance)
	_signature.modulate.a = seal
	if _portrait:
		var sig_y := _right.position.y + _right.size.y * _density + stage_hub.portrait_offset() + 16.0
		_signature.position = Vector2(_safe_start.x + 12.0, sig_y + (1.0 - seal) * 14.0)
		_emblem.position.x = floorf((area.x - 24.0 - _emblem.size.x) * 0.5)
	else:
		_emblem.position.x = 0.0
		var datum_y := launch.origin.y + launch.size.y
		var sig_h := stats.position.y + maxf(16.0, stats.get_minimum_size().y)
		_signature.position = Vector2(_safe_start.x + margin_l, datum_y - sig_h + (1.0 - seal) * 14.0)
	for i in _landmarks.size():
		var mark := _landmarks[i]
		var fade := smoothstep(0.32 + i * 0.07, 0.72 + i * 0.07, _entrance)
		mark.modulate.a = fade
		mark.position = mark.origin + Vector2(0.0, (1.0 - fade) * 14.0)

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

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _preview or _entrance == 0.0:
		return
	var pref_reduced := reduced_motion or bool(TutorialOverlay._preferences().get("reduced_motion", false))
	var animate := not pref_reduced and not stage_frozen
	if animate:
		_time += delta
		stage.step_motion(delta, _entrance == 1.0 and mouse_behavior_recursive != MOUSE_BEHAVIOR_DISABLED)
	cover.scale = Vector2.ONE * stage.get_core_scale()
	var owner_control := get_viewport().gui_get_focus_owner()
	var navigating := owner_control is HomeLandmark and owner_control.has_focus(true)
	var dirty_mark := false
	for mark in _landmarks:
		var active := _entrance == 1.0 and (mark == owner_control if navigating else mark.is_hovered())
		var value := move_toward(mark.highlight, 1.0 if active else 0.0, 1.0 if pref_reduced else delta * 6.0)
		if not is_equal_approx(value, mark.highlight):
			dirty_mark = true
		mark.set_light(value, _time)
	if animate or dirty_mark:
		_air.queue_redraw()

func _draw_air() -> void:
	var center := stage.get_core_center()
	var radius := 158.0 * stage.get_hero_scale() * stage.get_core_scale()
	for i in 36:
		var depth := float(i % 3 + 1) / 3.0
		var uv := Vector2(fposmod(0.618 * i + _time * depth * 0.014 + 0.02 * sin(i + _time * 0.5), 1.0),
			fposmod(i * 0.411 + _time * (0.005 + depth * 0.020), 1.0))
		var r := 0.40 + depth * 1.15
		var pulse := 0.72 + 0.28 * sin(_time * 1.6 + i)
		_air.draw_circle(uv * size, r * 1.4, Color(0.18, 0.30, 0.62, 0.14 * pulse), true, -1, true)
		_air.draw_circle(uv * size, r, Color(Color.WHITE, 0.85 * pulse), true, -1, true)
	if not _portrait:
		var sc := stage.get_hero_scale() * stage.get_core_scale()
		for corner: Vector3 in [Vector3(-396.0, -134.0, 1.0), Vector3(380.0, 182.0, -1.0)]:
			var p := center + Vector2(corner.x, corner.y) * sc
			var d := corner.z * 22.0
			_air.draw_line(p, p + Vector2(d, 0.0), Color(INK, 0.22), 1.0)
			_air.draw_line(p, p + Vector2(0.0, d), Color(INK, 0.22), 1.0)
			_air.draw_line(p + Vector2(-4.0, 0.0), p + Vector2(4.0, 0.0), Color(INK, 0.30), 1.0)
			_air.draw_line(p + Vector2(0.0, -4.0), p + Vector2(0.0, 4.0), Color(INK, 0.30), 1.0)
	var orbit := radius * 1.12
	for i in 2:
		var angle := 0.72 + PI * i - _time * 0.085
		var node := center + Vector2.from_angle(angle) * orbit
		_air.draw_arc(center, orbit, angle, angle + 2.55, 96, Color("35477838"), 1.0, true)
		_air.draw_arc(center, orbit - 1.0, angle, angle + 0.62, 32, Color("e1efff78"), 1.0, true)
		_air.draw_circle(node, 2.0, Color(BLUE, 0.55), true, -1, true)
	for i in 4:
		var start := _time * 0.042 + i * PI * 0.5
		_air.draw_arc(center, radius, start, start + 1.24, 54, Color(BLUE, 0.18), 1.0, true)
		for j in 5:
			var axis := Vector2.from_angle(start + j * 0.045)
			var pulse := 0.36 + 0.22 * sin(_time * 1.6 - j * 0.42)
			_air.draw_line(center + axis * (radius + 2.0), center + axis * (radius + (8.0 if j == 0 else 4.0)),
				Color(BLUE, pulse), 1.0, true)
	_guide.layout(stage, workshop, _portrait)
	var sig_right := _signature.position.x + maxf(_emblem.size.x, minf(stats.size.x, 300.0)) + 16.0
	var seal := Vector2(sig_right, launch.origin.y + launch.size.y)
	_guide.draw(_air, _landmarks, seal, _time)
	if _status.visible and _status.modulate.a > 0.01:
		var sr := Rect2(_status.position + Vector2(-18.0, -6.0), _status.size + Vector2(36.0, 12.0))
		HomeLandmark.draw_mist(_air, sr, 0.68 * _status.modulate.a)

func refresh_campaign(snap: Dictionary, stages_doc: Dictionary = {}) -> void:
	var copy := stage_hub.refresh(snap, stages_doc)
	launch.heading = str(copy["title"])
	launch.caption = str(copy["sub"])
	launch.accessibility_name = launch.heading
	launch.accessibility_description = launch.caption
	_place_controls()
	launch.queue_redraw()
