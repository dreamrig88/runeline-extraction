class_name StageSelectOverlay
extends ColorRect

signal stage_deploy_requested(stage_id: int)
signal armory_requested(stage_id: int)

const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")
const Chart := preload("res://ui/CampaignChart.gd")
const Dossier := preload("res://ui/CampaignDossier.gd")
const Catalogue := preload("res://ui/WeaponCatalogue.gd")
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
var _tab_btns: Array[Button] = []
var _close_btn := Button.new()
var _map_canvas := Chart.new()
var _dossier_panel := Control.new()
var _dossier := Dossier.new()
var _deploy_btn := Button.new()
var _armory_btn := Button.new()
var _codex_scroll := Catalogue.new()
var _header := Control.new()
var _view := Vector2.ZERO

func _init() -> void:
	name = "StageSelectOverlay"
	hide()
	z_index = 18
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blur_mat = TransitionDirector.setup_blur_backdrop(self,Color(.018,.038,.085,.935))

func _ready() -> void:
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame.add_child(_space)
	_space.add_child(_header)
	_header.draw.connect(_draw_header)
	for i in 2:
		var btn := Button.new()
		_wire_btn(btn,"战役航图" if i==0 else "武器图鉴",func() -> void:
			if i != _active_tab: _switch(i))
		_header.add_child(btn)
		_tab_btns.append(btn)
	_header.add_child(_close_btn)
	_wire_btn(_close_btn,"返回",dismiss)
	TechChrome.style_button(_close_btn,"dark",6,Vector2(5,2))
	_space.add_child(_map_canvas)
	_map_canvas.picked.connect(_inspect)
	_space.add_child(_dossier_panel)
	_dossier_panel.draw.connect(_draw_bg)
	_dossier_panel.add_child(_dossier)
	_dossier_panel.add_child(_deploy_btn)
	_dossier_panel.add_child(_armory_btn)
	_wire_btn(_deploy_btn,"",func() -> void: stage_deploy_requested.emit(_selected_id))
	_wire_btn(_armory_btn,"军械库",func() -> void: armory_requested.emit(_selected_id))
	TechChrome.style_button(_armory_btn,"dark",6,Vector2(8,3))
	_space.add_child(_codex_scroll)
	resized.connect(_apply_layout)
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()

func configure(module_map: Dictionary, stages_doc: Dictionary = {}) -> void:
	_module_map = module_map.duplicate()
	if _module_map.is_empty():
		for m in H.load_json_safe("res://data/modules.json").get("modules",[]):
			if m is Dictionary: _module_map[int(m.id)] = m
	_stages_doc = stages_doc if not stages_doc.is_empty() else H.cached_stages()
	_enemy_map.clear()
	for e in H.load_json_safe("res://data/waves.json").get("enemies",[]):
		if e is Dictionary: _enemy_map[int(e.id)] = e

func open(snapshot: Dictionary, tab: int = 0) -> void:
	if _module_map.is_empty() or _stages_doc.is_empty(): configure(_module_map,_stages_doc)
	_campaign = H.default_campaign(snapshot)
	_can_start = str(snapshot.get("phase","HUB")) == "HUB"
	var sel := int(_campaign.selected_stage)
	_selected_id = 99 if sel == 99 and _campaign.endless_unlocked else clampi(sel,1,10)
	_apply_layout()
	_switch(clampi(tab,0,1))
	AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(self,true,_frame,_blur_mat,reduced_motion)

func dismiss() -> void:
	if not is_open(): return
	AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(self,false,_frame,_blur_mat,reduced_motion)

func is_open() -> bool:
	return TransitionDirector.is_modal_open(self)

func set_viewport_metrics(_vp_size: Vector2, insets: Dictionary) -> void:
	_insets = insets
	if is_node_ready(): _apply_layout()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		dismiss()

func _wire_btn(btn: Button, txt: String, callback: Callable) -> void:
	btn.text = txt
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",14)
	btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	btn.pressed.connect(func() -> void: AudioManager.play_ui_click(); callback.call())

func _switch(tab: int) -> void:
	_active_tab = tab
	_map_canvas.visible = tab == 0
	_dossier_panel.visible = tab == 0
	_codex_scroll.visible = tab == 1
	for i in 2:
		TechChrome.style_button(_tab_btns[i],"klein" if tab == i else "dark",6,Vector2(7,3))
	if tab == 0: _inspect(_selected_id)
	else: _codex_scroll.populate(_module_map,_stages_doc,_campaign,reduced_motion)
	_header.queue_redraw()

func _inspect(sid: int) -> void:
	_selected_id = sid
	var endless := sid == 99
	var available: bool = _campaign.endless_unlocked if endless else (sid==1 or sid-1 in _campaign.cleared_stages)
	var stage := H.find_stage(_stages_doc,sid)
	_map_canvas.show_route(_stages_doc,_campaign,sid,reduced_motion)
	_dossier.inspect(stage,_campaign,_module_map,_stages_doc,_enemy_map,available,reduced_motion)
	_deploy_btn.disabled = not available or not _can_start
	_armory_btn.disabled = _deploy_btn.disabled
	_deploy_btn.text = ("∞  出击无尽" if endless else "出击  S%02d    →" % sid) if available else ("需集齐 16 件武器" if endless else "需先通关 S%02d" % (sid-1))
	TechChrome.style_button(_deploy_btn,("amber" if endless else "klein") if available else "dark",7,Vector2(5,3))
	if not _can_start: _deploy_btn.text = "当前战局未结束"
	for btn in [_deploy_btn, _armory_btn]:
		var inactive := TechChrome.make_chamfer("dark",6,Vector2(5,3),Color("526783"))
		inactive.fill_color = Color("222d41")
		inactive.border_color = Color("56637b")
		btn.add_theme_stylebox_override("disabled",inactive)
		btn.add_theme_color_override("font_disabled_color",Color("c2cfe5"))
	_dossier_panel.queue_redraw()

func _apply_layout() -> void:
	if size.x < 10 or size.y < 10: return
	# A 720-unit canvas can occupy only 390 physical pixels. Keep the modal
	# controls in screen units, independent of animation on the parent frame.
	var start := Vector2(_insets.get("left",0),_insets.get("top",0))
	var end := Vector2(_insets.get("right",0),_insets.get("bottom",0))
	var safe := size-start-end
	var fit := clampf(float(get_window().size.x)/size.x,0.4,1.0)
	var portrait := safe.x < safe.y*1.07
	fit = maxf(fit, maxf(336.0/safe.x,585.0/safe.y) if portrait else maxf(703.0/safe.x,350.0/safe.y))
	var pad := 18 if safe.y*fit > 545 and not portrait else 8
	_view = (safe*fit).floor()-Vector2.ONE*pad*2
	_space.scale = Vector2.ONE/fit
	_space.position = start + Vector2.ONE*pad/fit
	_space.size = _view
	var big := _view.x >= 970 and _view.y >= 530
	var head := 75 if portrait else (56 if big else 44)
	var gap := 12 if big else 8
	_header.size = Vector2(_view.x,head)
	for i in 2:
		var w := 145 if big else (100 if portrait else 116)
		var btn := _tab_btns[i]
		btn.position = Vector2(i*(w+6),0)
		btn.size = Vector2(w,48 if big else 42)
		btn.text = ("01    战役航图" if i == 0 else "02    武器图鉴") if big else ("战役航图" if i == 0 else "武器图鉴")
	_close_btn.text = "返回  Esc" if big else "返回"
	_close_btn.size = Vector2(100 if big else 65,48 if big else 42)
	_close_btn.position = Vector2(_view.x-_close_btn.size.x,0)
	_header.queue_redraw()
	var y := head + gap
	var span := _view.y-y
	_codex_scroll.position = Vector2(0,y)
	_codex_scroll.size = Vector2(_view.x,span)
	var map_size := Vector2(_view.x,roundf(span*.442)) if portrait else Vector2(roundf((_view.x-gap)*.57),span)
	_map_canvas.position = Vector2(0,y)
	_map_canvas.size = map_size
	_dossier_panel.position = Vector2(0,y+map_size.y+gap) if portrait else Vector2(map_size.x+gap,y)
	var rem := _view-_dossier_panel.position
	_dossier_panel.size = rem
	_dossier_panel.queue_redraw()
	var h := 50 if big else 42
	var inset := 20 if big else 10
	_dossier.size = Vector2(rem.x,rem.y-h-inset-6)
	_armory_btn.size = Vector2(118 if big else 86,h)
	_armory_btn.position = rem-_armory_btn.size-Vector2.ONE*inset
	_deploy_btn.position = Vector2(inset,_armory_btn.position.y)
	_deploy_btn.size = Vector2(_armory_btn.position.x-inset-8,h)

func _draw_header() -> void:
	if _campaign.is_empty(): return
	var w := _header.size.x
	var y := _header.size.y
	var portrait := y > 62
	var big := w > 960
	var msg := "战役  %d/10      武器  %d/16      ★  %d/30" % [_campaign.cleared_stages.size(),_campaign.unlocked_module_count,_campaign.total_stars]
	var right := w if portrait else _close_btn.position.x-22
	B.ink(_header,msg,Vector2(0,65 if portrait else (30 if big else 26)),15 if big else 13,B.GOLD if _campaign.endless_unlocked else B.PAPER,HORIZONTAL_ALIGNMENT_RIGHT,right)
	_header.draw_line(Vector2(0,y-1),Vector2(w,y-1),Color(B.SUB,.3))
	if big and w > 1050:
		B.ink(_header,["CAMPAIGN    /    01 — 10","ARMORY    /    16"][ _active_tab ],Vector2(333,30),13,B.SUB)

func _draw_bg() -> void:
	var r := Rect2(Vector2.ZERO,_dossier_panel.size)
	_dossier_panel.draw_rect(r,TechChrome.INK)
	_dossier_panel.draw_texture_rect(TechChrome.TEX_TITANIUM,r,false,Color(1,1,1,.052))
	_dossier_panel.draw_rect(r.grow(-.5),Color(B.SUB,.44),false,1)
