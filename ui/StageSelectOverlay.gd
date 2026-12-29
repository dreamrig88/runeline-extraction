class_name StageSelectOverlay
extends ColorRect

signal stage_deploy_requested(stage_id: int)
signal armory_requested(stage_id: int)

const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")
const Chart := preload("res://ui/CampaignChart.gd")
const Dossier := preload("res://ui/CampaignDossier.gd")
const Catalogue := preload("res://ui/WeaponCatalogue.gd")

const OBSIDIAN := Color("0b0f17")
const OBSIDIAN_CARD := Color("111724")
const OBSIDIAN_HOVER := Color("182235")
const BONE := Color("f3f1eb")
const SLATE := Color("8792a6")
const KLEIN := Color("0e2eff")
const KLEIN_HOVER := Color("2044ff")
const BRASS := Color("cfa354")
const BRASS_HI := Color("f0d394")
const FONT := ThemeFactory.TYPEFACE

var reduced_motion := false
var _module_map := {}
var _stages_doc := {}
var _enemy_map := {}
var _campaign := {}
var _can_start := true
var _active_tab := 0
var _selected_id := 1
var _insets := {}
var _blur_mat: ShaderMaterial
var _frame := Control.new()
var _space := Control.new()
var _header := Control.new()
var _tab_btns: Array[Button] = []
var _close_btn := Button.new()
var _map_canvas := Chart.new()
var _dossier_panel := Control.new()
var _dossier := Dossier.new()
var _deploy_btn := Button.new()
var _armory_btn := Button.new()
var _codex_scroll := Catalogue.new()
var _view := Vector2.ZERO
var _big := true
var _portrait := false


func _init() -> void:
	name = "StageSelectOverlay"
	hide()
	z_index = 18
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color(0.031, 0.047, 0.078, 0.955))


func _ready() -> void:
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame.add_child(_space)
	_header.mouse_filter = MOUSE_FILTER_PASS
	_header.draw.connect(_draw_header)
	_space.add_child(_header)
	for i in 2:
		var btn := Button.new()
		btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.mouse_entered.connect(func() -> void:
			AudioManager.play_ui_hover()
			_header.queue_redraw())
		btn.mouse_exited.connect(_header.queue_redraw)
		btn.focus_entered.connect(_header.queue_redraw)
		btn.focus_exited.connect(_header.queue_redraw)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			if i != _active_tab:
				_switch(i))
		_header.add_child(btn)
		_tab_btns.append(btn)
	_header.add_child(_close_btn)
	_wire_btn(_close_btn, "ESC / 返回", dismiss)
	_apply_hairline_btn(_close_btn, false)
	_space.add_child(_map_canvas)
	_map_canvas.picked.connect(_inspect)
	_space.add_child(_dossier_panel)
	_dossier_panel.draw.connect(_draw_bg)
	_dossier_panel.add_child(_dossier)
	_dossier_panel.add_child(_deploy_btn)
	_dossier_panel.add_child(_armory_btn)
	_wire_btn(_deploy_btn, "", func() -> void: stage_deploy_requested.emit(_selected_id))
	_wire_btn(_armory_btn, "军械库", func() -> void: armory_requested.emit(_selected_id))
	_apply_hairline_btn(_armory_btn, false)
	_space.add_child(_codex_scroll)
	resized.connect(_apply_layout)
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()


func configure(module_map: Dictionary, stages_doc: Dictionary = {}) -> void:
	_module_map = module_map.duplicate()
	if _module_map.is_empty():
		for m in H.load_json_safe("res://data/modules.json").get("modules", []):
			if m is Dictionary:
				_module_map[int(m.id)] = m
	_stages_doc = stages_doc if not stages_doc.is_empty() else H.cached_stages()
	_enemy_map.clear()
	for e in H.load_json_safe("res://data/waves.json").get("enemies", []):
		if e is Dictionary:
			_enemy_map[int(e.id)] = e


func open(snapshot: Dictionary, tab: int = 0) -> void:
	if _module_map.is_empty() or _stages_doc.is_empty():
		configure(_module_map, _stages_doc)
	_campaign = H.default_campaign(snapshot)
	_can_start = str(snapshot.get("phase", "HUB")) == "HUB"
	var sel := int(_campaign.selected_stage)
	_selected_id = 99 if sel == 99 and _campaign.endless_unlocked else clampi(sel, 1, 10)
	_apply_layout()
	_switch(clampi(tab, 0, 1))
	AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(self, true, _frame, _blur_mat, reduced_motion)


func dismiss() -> void:
	if not is_open():
		return
	AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(self, false, _frame, _blur_mat, reduced_motion)


func is_open() -> bool:
	return TransitionDirector.is_modal_open(self)


func set_viewport_metrics(_vp_size: Vector2, insets: Dictionary) -> void:
	_insets = insets
	if is_node_ready():
		_apply_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		dismiss()


func _wire_btn(btn: Button, txt: String, callback: Callable) -> void:
	btn.text = txt
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 14)
	btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		callback.call())


func _make_plate(fill: Color, border: Color, border_w: float, spine: Color, chamfer: float, pad: Vector2) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.fill_color = fill
	sb.border_color = border
	sb.border_width = border_w
	sb.accent_color = spine
	sb.accent_width = 2.0 if spine.a > 0.01 else 0.0
	sb.highlight_color = Color(BONE, 0.14)
	sb.tick_color = Color(BONE, 0.30)
	sb.show_ticks = chamfer >= 5.0
	sb.chamfer_tr = chamfer
	sb.chamfer_bl = chamfer
	sb.pad_l = pad.x
	sb.pad_r = pad.x
	sb.pad_t = pad.y
	sb.pad_b = pad.y
	sb._sync_margins()
	return sb


func _apply_hairline_btn(btn: Button, primary_klein: bool, endless_brass: bool = false) -> void:
	var chamfer := 6.0 if _big else 4.0
	var pad := Vector2(10, 3) if _big else Vector2(6, 2)
	var disabled_box := _make_plate(Color("131a26"), Color(BONE, 0.11), 1.0, Color.TRANSPARENT, chamfer, pad)
	disabled_box.show_ticks = false
	btn.add_theme_stylebox_override("disabled", disabled_box)
	btn.add_theme_color_override("font_disabled_color", Color("6b7688"))
	if endless_brass:
		var n := _make_plate(Color("1c160c"), Color(BRASS, 0.78), 1.0, BRASS, chamfer, pad)
		var h := _make_plate(Color("282012"), BRASS_HI, 1.0, BRASS_HI, chamfer, pad)
		var p := _make_plate(BRASS, BRASS_HI, 1.0, BONE, chamfer, pad)
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("focus", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_color_override("font_color", BRASS_HI)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_focus_color", BRASS_HI)
		btn.add_theme_color_override("font_pressed_color", OBSIDIAN)
		return
	if primary_klein:
		var n := _make_plate(KLEIN, Color(BONE, 0.22), 1.0, BONE, chamfer, pad)
		var h := _make_plate(KLEIN_HOVER, Color(BONE, 0.56), 1.0, BONE, chamfer, pad)
		var p := _make_plate(Color("0a20b8"), BONE, 1.0, BONE, chamfer, pad)
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h)
		btn.add_theme_stylebox_override("focus", h)
		btn.add_theme_stylebox_override("pressed", p)
		btn.add_theme_color_override("font_color", BONE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_focus_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", BONE)
		return
	var n := _make_plate(OBSIDIAN_CARD, Color(BONE, 0.22), 1.0, Color.TRANSPARENT, 0.0, pad)
	var h := _make_plate(OBSIDIAN_HOVER, Color(BONE, 0.54), 1.0, Color(BONE, 0.65), 0.0, pad)
	var p := _make_plate(Color("0c111b"), Color(BONE, 0.42), 1.0, KLEIN, 0.0, pad)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_color_override("font_color", BONE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", BONE)


func _style_tabs() -> void:
	for i in 2:
		var btn := _tab_btns[i]
		var active := i == _active_tab
		btn.add_theme_font_size_override("font_size", 15 if _big else 13)
		btn.add_theme_color_override("font_color", BONE if active else SLATE)
		btn.add_theme_color_override("font_hover_color", BONE)
		btn.add_theme_color_override("font_focus_color", BONE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)


func _switch(tab: int) -> void:
	_active_tab = tab
	_map_canvas.visible = tab == 0
	_dossier_panel.visible = tab == 0
	_codex_scroll.visible = tab == 1
	_style_tabs()
	if tab == 0:
		_inspect(_selected_id)
	else:
		_codex_scroll.populate(_module_map, _stages_doc, _campaign, reduced_motion)
	_header.queue_redraw()


func _inspect(sid: int) -> void:
	_selected_id = sid
	var endless := sid == 99
	var available: bool = bool(_campaign.endless_unlocked) if endless else (sid == 1 or (sid - 1) in _campaign.cleared_stages)
	var stage := H.find_stage(_stages_doc, sid)
	_map_canvas.show_route(_stages_doc, _campaign, sid, reduced_motion)
	_dossier.inspect(stage, _campaign, _module_map, _stages_doc, _enemy_map, available, reduced_motion)
	_deploy_btn.disabled = not available or not _can_start
	_armory_btn.disabled = _deploy_btn.disabled
	_deploy_btn.text = ("∞  出击深渊无尽" if endless else "出击  S%02d    →" % sid) if available else ("需集齐 16 件武器" if endless else "需先通关 S%02d" % (sid - 1))
	if not _can_start:
		_deploy_btn.text = "当前战局未结束"
	_apply_hairline_btn(_deploy_btn, available and not endless, available and endless)
	_apply_hairline_btn(_armory_btn, false)
	_dossier_panel.queue_redraw()


func _apply_layout() -> void:
	if size.x < 10 or size.y < 10:
		return
	var start := Vector2(_insets.get("left", 0), _insets.get("top", 0))
	var end := Vector2(_insets.get("right", 0), _insets.get("bottom", 0))
	var safe := size - start - end
	var fit := clampf(float(get_window().size.x) / size.x, 0.4, 1.0)
	_portrait = safe.x < safe.y * 1.07
	fit = maxf(fit, maxf(336.0 / safe.x, 585.0 / safe.y) if _portrait else maxf(703.0 / safe.x, 350.0 / safe.y))
	var pad := 18 if safe.y * fit > 545 and not _portrait else 8
	_view = (safe * fit).floor() - Vector2.ONE * pad * 2
	_space.scale = Vector2.ONE / fit
	_space.position = start + Vector2.ONE * pad / fit
	_space.size = _view
	_big = _view.x >= 970 and _view.y >= 530
	var head := 70 if _portrait else (54 if _big else 42)
	var gap := 14 if _big else 8
	_header.size = Vector2(_view.x, head)
	var tab_h := 44 if _big else 36
	var tab_w := 152 if _big else (108 if _portrait else 124)
	for i in 2:
		var btn := _tab_btns[i]
		btn.position = Vector2(i * (tab_w + (22 if _big else 12)), 0)
		btn.size = Vector2(tab_w, tab_h)
		btn.text = ("01 / 战役航图" if i == 0 else "02 / 武器图鉴") if _big else ("01 战役航图" if i == 0 else "02 武器图鉴")
	_style_tabs()
	_close_btn.text = "ESC / 返回" if _big else "返回"
	_close_btn.add_theme_font_size_override("font_size", 13 if _big else 12)
	_close_btn.size = Vector2(108 if _big else 64, 34 if _big else 30)
	_close_btn.position = Vector2(_view.x - _close_btn.size.x, (tab_h - _close_btn.size.y) * 0.5)
	_apply_hairline_btn(_close_btn, false)
	_header.queue_redraw()
	var y := head + gap
	var span := _view.y - y
	_codex_scroll.position = Vector2(0, y)
	_codex_scroll.size = Vector2(_view.x, span)
	var map_size := Vector2(_view.x, roundf(span * 0.442)) if _portrait else Vector2(roundf((_view.x - gap) * 0.57), span)
	_map_canvas.position = Vector2(0, y)
	_map_canvas.size = map_size
	_dossier_panel.position = Vector2(0, y + map_size.y + gap) if _portrait else Vector2(map_size.x + gap, y)
	var rem := _view - _dossier_panel.position
	_dossier_panel.size = rem
	_dossier_panel.queue_redraw()
	var h := 48 if _big else 40
	var inset := 18 if _big else 10
	_dossier.position = Vector2(1, 1)
	_dossier.size = Vector2(rem.x - 2.0, rem.y - h - inset - 9.0)
	_armory_btn.size = Vector2(114 if _big else 82, h)
	_armory_btn.position = rem - _armory_btn.size - Vector2.ONE * inset
	_deploy_btn.position = Vector2(inset, _armory_btn.position.y)
	_deploy_btn.size = Vector2(_armory_btn.position.x - inset - 8, h)


func _draw_cross(c: CanvasItem, p: Vector2, arm: float, col: Color) -> void:
	c.draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), col, 1.0)
	c.draw_line(p - Vector2(0, arm), p + Vector2(0, arm), col, 1.0)


func _draw_header() -> void:
	if _campaign.is_empty():
		return
	var w := _header.size.x
	var h := _header.size.y
	var base_y := 46.0 if _big else 37.0
	var word := "SECTOR" if _active_tab == 0 else "ARMORY"
	var wm_px := 78 if _big else (48 if _portrait else 44)
	var wm_x := (w * 0.36 if _big else w * 0.41) if not _portrait else w - FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, wm_px).x - 4
	B.ink(_header, word, Vector2(wm_x, base_y - 3), wm_px, Color(BONE, 0.048))
	# Full-width razor hairline baseline + micro registration ticks.
	_header.draw_line(Vector2(0, base_y), Vector2(w, base_y), Color(BONE, 0.16), 1.0)
	_draw_cross(_header, Vector2(0, base_y), 4.0, Color(BONE, 0.34))
	_draw_cross(_header, Vector2(w, base_y), 4.0, Color(BONE, 0.34))
	# Hairline slash divider between the two editorial tabs.
	var mid_x := (_tab_btns[0].position.x + _tab_btns[0].size.x + _tab_btns[1].position.x) * 0.5
	_header.draw_line(Vector2(mid_x + 3, 12), Vector2(mid_x - 3, base_y - 12), Color(BONE, 0.22), 1.0)
	# Active Klein underline bar + subtle inactive hover line.
	for i in 2:
		var btn := _tab_btns[i]
		if i == _active_tab:
			var uy := base_y - 1.0
			_header.draw_rect(Rect2(btn.position.x, uy - 1.0, btn.size.x, 2.5), KLEIN)
			_header.draw_rect(Rect2(btn.position.x, uy - 1.0, 12.0, 2.5), BONE)
		elif btn.is_hovered() or btn.has_focus():
			_header.draw_line(Vector2(btn.position.x, base_y), Vector2(btn.position.x + btn.size.x, base_y), Color(BONE, 0.42), 1.0)
	# Right-aligned tabular stats.
	var cleared := int(_campaign.cleared_stages.size())
	var weapons := int(_campaign.unlocked_module_count)
	var stars := int(_campaign.total_stars)
	var stat_msg := "战役 %d/10  ·  武器 %d/16  ·  ★%d/30" % [cleared, weapons, stars]
	var right_x := w if _portrait else _close_btn.position.x - 18.0
	var stat_y := (h - 7.0) if _portrait else (27.0 if _big else 22.0)
	var stat_col := BRASS_HI if bool(_campaign.endless_unlocked) else Color(BONE, 0.86)
	B.ink(_header, stat_msg, Vector2(0, stat_y), 13 if _big else 11, stat_col, HORIZONTAL_ALIGNMENT_RIGHT, right_x)


func _draw_bg() -> void:
	var r := Rect2(Vector2.ZERO, _dossier_panel.size)
	_dossier_panel.draw_rect(r, Color("0e141f"))
	_dossier_panel.draw_texture_rect(TechChrome.TEX_TITANIUM, r, false, Color(1, 1, 1, 0.038))
	_dossier_panel.draw_rect(r.grow(-0.5), Color(BONE, 0.16), false, 1.0)
	for cx in [0.0, r.size.x]:
		for cy in [0.0, r.size.y]:
			_draw_cross(_dossier_panel, Vector2(cx, cy), 4.0, Color(BONE, 0.34))
