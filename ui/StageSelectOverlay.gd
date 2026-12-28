class_name StageSelectOverlay
extends ColorRect
## Full-screen Deep-Sea Industrial Blueprint Campaign Map & 16-Weapon Codex (M15).

signal stage_deploy_requested(stage_id: int)
signal armory_requested(stage_id: int)

const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")

const KLEIN := Color("1430ff"); const CYAN := Color("56d2ff"); const GOLD := Color("d4982a")
const GOLD_HI := Color("f5c451"); const PURPLE := Color("b896ff"); const RED := Color("d12638")
const PAPER := Color("e6e9ef"); const SUB := Color("9fb0cf")

var reduced_motion := false
var _module_map := {}; var _stages_doc := {}; var _enemy_map := {}; var _snap := {}
var _active_tab := 0; var _selected_id := 1; var _vp_size := Vector2(1280, 720); var _insets := {}; var _pulse_t := 0.0
var _blur_mat: ShaderMaterial; var _frame := MarginContainer.new()
var _title := Label.new(); var _progress_pill := Label.new(); var _tab_row := HBoxContainer.new()
var _tab_btns: Array[Button] = []; var _hdr_row1 := HBoxContainer.new(); var _hdr_row2 := HBoxContainer.new()
var _close_btn := Button.new(); var _exp_split := BoxContainer.new(); var _map_panel := PanelContainer.new()
var _map_canvas := Control.new(); var _node_btns := {}; var _endless_btn := Button.new()
var _endless_bar: B.PowerBar; var _dossier_panel := PanelContainer.new(); var _dossier_vb := VBoxContainer.new()
var _deploy_btn := Button.new(); var _armory_btn := Button.new()
var _codex_scroll := ScrollContainer.new(); var _codex_vb := VBoxContainer.new()


func _init() -> void:
	name = "StageSelectOverlay"; visible = false; z_index = 18; mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color(0.03, 0.05, 0.11, 0.84))


func _ready() -> void:
	_build_ui()
	resized.connect(func() -> void:
		if size.x >= 10.0 and size.y >= 10.0: _vp_size = size
		_apply_layout()
	)


func configure(module_map: Dictionary, stages_doc: Dictionary = {}) -> void:
	_module_map = module_map.duplicate()
	if _module_map.is_empty():
		for m in H.load_json_safe("res://data/modules.json").get("modules", []):
			if m is Dictionary: _module_map[int(m.get("id", 0))] = m
	_stages_doc = stages_doc if not stages_doc.is_empty() else H.cached_stages()
	_enemy_map.clear()
	for e in H.load_json_safe("res://data/waves.json").get("enemies", []):
		if e is Dictionary: _enemy_map[int(e.get("id", 0))] = e


func open(snapshot: Dictionary, tab: int = 0) -> void:
	if _module_map.is_empty() or _stages_doc.is_empty(): configure(_module_map, _stages_doc)
	_snap = snapshot
	var c := H.default_campaign(snapshot); var sel := int(c["selected_stage"])
	_selected_id = 99 if (sel == 99 and bool(c["endless_unlocked"])) else clampi(sel, 1, 10)
	_active_tab = clampi(tab, 0, 1)
	_refresh_all(); _apply_layout()
	AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(self, true, _frame, _blur_mat)
	_layout_map_nodes.call_deferred()


func dismiss() -> void:
	if not is_open(): return
	AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(self, false, _frame, _blur_mat)


func is_open() -> bool:
	return TransitionDirector.is_modal_open(self)


func set_viewport_metrics(vp_size: Vector2, insets: Dictionary) -> void:
	_vp_size = vp_size; _insets = insets
	if is_node_ready(): _apply_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled(); dismiss()


func _process(delta: float) -> void:
	if is_open() and not reduced_motion and _active_tab == 0:
		_pulse_t += delta; _map_canvas.queue_redraw()


func _wire_btn(b: Button, txt: String, fsz: int, min_sz: Vector2, cb: Callable) -> Button:
	b.text = txt; b.custom_minimum_size = min_sz; b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", fsz)
	b.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	b.pressed.connect(func() -> void: AudioManager.play_ui_click(); cb.call())
	return b


func _build_ui() -> void:
	add_child(_frame); _frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 8); _frame.add_child(root)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(12, 7), KLEIN)); root.add_child(top)
	var top_vb := VBoxContainer.new(); top_vb.add_theme_constant_override("separation", 6); top.add_child(top_vb)
	_hdr_row1.add_theme_constant_override("separation", 10); _hdr_row2.add_theme_constant_override("separation", 8)
	_hdr_row2.visible = false; top_vb.add_child(_hdr_row1); top_vb.add_child(_hdr_row2)

	_title.text = "战役航图 // CAMPAIGN EXPEDITION"; _title.size_flags_horizontal = SIZE_EXPAND_FILL; _title.clip_text = true
	_title.add_theme_color_override("font_color", PAPER); ThemeFactory.heading(_title, 15, 1); _hdr_row1.add_child(_title)
	_progress_pill.add_theme_font_size_override("font_size", 11); _progress_pill.add_theme_color_override("font_color", PAPER)
	_progress_pill.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 5.0, Vector2(9, 4), CYAN))
	_hdr_row1.add_child(_progress_pill)

	_tab_row.add_theme_constant_override("separation", 6)
	for i in 2:
		var tb := _wire_btn(Button.new(), "战役航图" if i == 0 else "武器图鉴 16", 12, Vector2(94, 32), func() -> void: _active_tab = i; _refresh_all())
		_tab_row.add_child(tb); _tab_btns.append(tb)
	_hdr_row1.add_child(_tab_row)
	_wire_btn(_close_btn, "[Esc]", 12, Vector2(68, 32), dismiss)
	TechChrome.style_button(_close_btn, "dark", 5.0, Vector2(8, 2)); _hdr_row1.add_child(_close_btn)

	_exp_split.size_flags_vertical = SIZE_EXPAND_FILL; _exp_split.add_theme_constant_override("separation", 10); root.add_child(_exp_split)
	_map_panel.size_flags_horizontal = SIZE_EXPAND_FILL; _map_panel.size_flags_vertical = SIZE_EXPAND_FILL
	_map_panel.size_flags_stretch_ratio = 1.25
	_map_panel.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(10, 10), CYAN))
	_exp_split.add_child(_map_panel)
	var map_vb := VBoxContainer.new(); map_vb.add_theme_constant_override("separation", 6); _map_panel.add_child(map_vb)
	map_vb.add_child(B.make_lbl("S型战役航线 · 蓝=已通  青=当前  灰=未解封  红=BOSS", 11, SUB))
	_map_canvas.size_flags_horizontal = SIZE_EXPAND_FILL; _map_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	_map_canvas.draw.connect(_draw_conduits); _map_canvas.resized.connect(_layout_map_nodes); map_vb.add_child(_map_canvas)

	for sid in range(1, 11):
		var nb := _wire_btn(Button.new(), "", 11, Vector2(52, 50), func() -> void: _selected_id = sid; _refresh_map_and_dossier())
		_map_canvas.add_child(nb); _node_btns[sid] = nb
	_wire_btn(_endless_btn, "", 12, Vector2(160, 44), func() -> void: _selected_id = 99; _refresh_map_and_dossier())
	_map_canvas.add_child(_endless_btn)
	_endless_bar = B.PowerBar.new(); _endless_bar.custom_minimum_size = Vector2(80, 6); _endless_btn.add_child(_endless_bar)

	_dossier_panel.size_flags_horizontal = SIZE_EXPAND_FILL; _dossier_panel.size_flags_vertical = SIZE_EXPAND_FILL
	_dossier_panel.size_flags_stretch_ratio = 1.0
	_dossier_panel.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(12, 10), KLEIN))
	_exp_split.add_child(_dossier_panel)
	var dos_outer := VBoxContainer.new(); dos_outer.add_theme_constant_override("separation", 8); _dossier_panel.add_child(dos_outer)
	var dos_scroll := ScrollContainer.new(); dos_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	dos_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; dos_outer.add_child(dos_scroll)
	_dossier_vb.size_flags_horizontal = SIZE_EXPAND_FILL; _dossier_vb.add_theme_constant_override("separation", 8); dos_scroll.add_child(_dossier_vb)

	var act_row := HBoxContainer.new(); act_row.add_theme_constant_override("separation", 8); dos_outer.add_child(act_row)
	_wire_btn(_deploy_btn, "", 13, Vector2(0, 42), func() -> void: stage_deploy_requested.emit(_selected_id))
	_deploy_btn.size_flags_horizontal = SIZE_EXPAND_FILL; _deploy_btn.size_flags_stretch_ratio = 1.4; act_row.add_child(_deploy_btn)
	_wire_btn(_armory_btn, "整备军械库", 13, Vector2(110, 42), func() -> void: armory_requested.emit(_selected_id))
	TechChrome.style_button(_armory_btn, "dark", 6.0, Vector2(10, 6)); act_row.add_child(_armory_btn)

	_codex_scroll.visible = false; _codex_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; root.add_child(_codex_scroll)
	_codex_vb.size_flags_horizontal = SIZE_EXPAND_FILL; _codex_vb.add_theme_constant_override("separation", 10); _codex_scroll.add_child(_codex_vb)


func _is_stage_unlocked(sid: int, c: Dictionary) -> bool:
	return bool(c["endless_unlocked"]) if sid == 99 else (sid == 1 or ((sid - 1) in (c["cleared_stages"] as Array)))


func _apply_layout() -> void:
	var portrait := _vp_size.y > _vp_size.x * 1.05
	var compact := not portrait and _vp_size.y < 500.0
	var pad := 10.0 if (portrait or compact) else 16.0
	_frame.add_theme_constant_override("margin_left", int(pad + float(_insets.get("left", 0))))
	_frame.add_theme_constant_override("margin_right", int(pad + float(_insets.get("right", 0))))
	_frame.add_theme_constant_override("margin_top", int(pad + float(_insets.get("top", 0))))
	_frame.add_theme_constant_override("margin_bottom", int(pad + float(_insets.get("bottom", 0))))
	_title.text = "战役航图" if (portrait or compact) else "战役航图 // CAMPAIGN EXPEDITION"
	var want_parent: Control = _hdr_row2 if portrait else _hdr_row1
	if _tab_row.get_parent() != want_parent:
		_tab_row.get_parent().remove_child(_tab_row); want_parent.add_child(_tab_row)
		if not portrait: want_parent.move_child(_tab_row, _hdr_row1.get_child_count() - 2)
	_hdr_row2.visible = portrait; _exp_split.vertical = portrait
	_map_canvas.custom_minimum_size.y = 200.0 if portrait else (190.0 if compact else 300.0)
	_layout_map_nodes()
	if _active_tab == 1: _rebuild_codex()


func _layout_map_nodes() -> void:
	var w := maxf(240.0, _map_canvas.size.x); var h := maxf(180.0, _map_canvas.size.y)
	var gap_x := 8.0 if w < 480.0 else 12.0; var end_h := clampf(h * 0.22, 46.0, 62.0)
	var area_h := h - end_h - 16.0
	var node_w := clampf(floorf((w - gap_x * 4.0 - 16.0) / 5.0), 52.0, 114.0)
	var node_h := clampf(floorf((area_h - 28.0) * 0.5), 50.0, 88.0)
	var total_w := node_w * 5.0 + gap_x * 4.0; var x0 := floorf((w - total_w) * 0.5)
	var y1 := 8.0 + node_h + clampf(area_h - node_h * 2.0, 18.0, 48.0)
	for i in 5:
		var tb: Button = _node_btns.get(i + 1)
		if tb != null: tb.size = Vector2(node_w, node_h); tb.position = Vector2(x0 + i * (node_w + gap_x), 8.0)
		var bb: Button = _node_btns.get(10 - i)
		if bb != null: bb.size = Vector2(node_w, node_h); bb.position = Vector2(x0 + i * (node_w + gap_x), y1)
	_endless_btn.size = Vector2(minf(total_w, 340.0), end_h)
	_endless_btn.position = Vector2(floorf((w - _endless_btn.size.x) * 0.5), h - end_h - 4.0)
	_endless_bar.position = Vector2(12.0, end_h - 11.0); _endless_bar.size = Vector2(_endless_btn.size.x - 24.0, 6.0)
	_map_canvas.queue_redraw()


func _draw_conduits() -> void:
	var c := H.default_campaign(_snap); var cleared: Array = c["cleared_stages"]
	for sid in range(1, 10):
		var a: Button = _node_btns.get(sid); var b: Button = _node_btns.get(sid + 1)
		if a == null or b == null: continue
		var p0 := a.position + a.size * 0.5; var p1 := b.position + b.size * 0.5
		var col := KLEIN if (sid in cleared) else (Color(CYAN, 0.55 + 0.35 * (0.5 + 0.5 * sin(_pulse_t * 3.6))) if _is_stage_unlocked(sid, c) else Color("384969", 0.72))
		_map_canvas.draw_line(p0, p1, col, 4.0 if (sid in cleared) else 3.0, true)
		if sid in cleared: _map_canvas.draw_line(p0, p1, Color(CYAN, 0.75), 1.4, true)
	var s10: Button = _node_btns.get(10)
	if s10 != null:
		var q0 := s10.position + Vector2(s10.size.x * 0.5, s10.size.y)
		var q1 := _endless_btn.position + Vector2(_endless_btn.size.x * 0.5, 0.0)
		var ym := (q0.y + q1.y) * 0.5
		var ec := Color(GOLD_HI, 0.78 + 0.22 * sin(_pulse_t * 3.0)) if bool(c["endless_unlocked"]) else Color("384969", 0.65)
		_map_canvas.draw_polyline(PackedVector2Array([q0, Vector2(q0.x, ym), Vector2(q1.x, ym), q1]), ec, 3.0, true)


func _refresh_all() -> void:
	var c := H.default_campaign(_snap); var end_unl := bool(c["endless_unlocked"])
	_progress_pill.text = "关卡 %d/10 · 武器 %d/%d · ★%d/30" % [(c["cleared_stages"] as Array).size(), int(c["unlocked_module_count"]), int(c["total_module_count"]), int(c["total_stars"])]
	_progress_pill.add_theme_stylebox_override("normal", TechChrome.make_chamfer("amber" if end_unl else "dark", 5.0, Vector2(9, 4), GOLD_HI if end_unl else CYAN))
	for i in 2: TechChrome.style_button(_tab_btns[i], "klein" if i == _active_tab else "dark", 5.0, Vector2(10, 4))
	_exp_split.visible = _active_tab == 0; _codex_scroll.visible = _active_tab == 1
	if _active_tab == 0: _refresh_map_and_dossier()
	else: _rebuild_codex()


func _refresh_map_and_dossier() -> void:
	var c := H.default_campaign(_snap); var cleared: Array = c["cleared_stages"]; var smap: Dictionary = c["stage_stars"]
	for sid in range(1, 11):
		var st := H.find_stage(_stages_doc, sid); var btn: Button = _node_btns[sid]
		var is_clr := sid in cleared; var is_unl := _is_stage_unlocked(sid, c); var is_sel := sid == _selected_id
		var is_boss := bool(st.get("boss_stage", st.get("is_boss", sid == 5 or sid == 10)))
		var s_txt := ""
		if is_clr:
			var sc := int(smap.get(str(sid), 0))
			for k in 3: s_txt += "★" if k < sc else "☆"
		else:
			s_txt = "BOSS" if is_boss else (str(st.get("pacing_beat", st.get("beat", ""))) if is_unl else "锁定")
		btn.text = "S%02d\n%s" % [sid, s_txt]
		var accent := GOLD_HI if is_sel else (RED if is_boss else (CYAN if (is_unl and not is_clr) else (KLEIN if is_clr else Color("384969"))))
		var box := TechChrome.make_chamfer("dark", 6.0, Vector2(4, 3), accent)
		box.fill_color = Color("162a68", 0.96) if is_clr else (Color("1a2640", 0.96) if is_unl else Color("0d1320", 0.86))
		box.border_color = GOLD_HI if is_sel else Color(accent, 0.88 if is_unl else 0.45)
		box.border_width = 2.4 if is_sel else 1.25
		btn.add_theme_stylebox_override("normal", box); btn.add_theme_stylebox_override("hover", box)
		btn.add_theme_color_override("font_color", PAPER if is_unl else Color("6c7b96"))
	var end_unl := bool(c["endless_unlocked"]); var mc := int(c["unlocked_module_count"]); var mt := maxi(1, int(c["total_module_count"]))
	_endless_btn.text = ("∞ 深渊无尽 · 最高 W%02d" % int(c["endless_best_wave"])) if end_unl else ("∞ 深渊无尽 · %d/%d 武器解锁" % [mc, mt])
	var ebox := TechChrome.make_chamfer("amber" if end_unl else "dark", 7.0, Vector2(10, 4), GOLD_HI if end_unl else Color("384969"))
	if _selected_id == 99: ebox.border_width = 2.5
	_endless_btn.add_theme_stylebox_override("normal", ebox); _endless_btn.add_theme_stylebox_override("hover", ebox)
	_endless_btn.add_theme_color_override("font_color", Color("fff1be") if end_unl else SUB)
	_endless_bar.visible = not end_unl; _endless_bar.set_rating(int(round(float(mc) * 100.0 / float(mt))), GOLD_HI if end_unl else CYAN)
	_map_canvas.queue_redraw(); _rebuild_dossier(c)


func _rebuild_dossier(c: Dictionary) -> void:
	for ch in _dossier_vb.get_children(): _dossier_vb.remove_child(ch); ch.queue_free()
	var st := H.find_stage(_stages_doc, _selected_id)
	var is_end := _selected_id == 99; var unlocked := _is_stage_unlocked(_selected_id, c)
	var boss := bool(st.get("boss_stage", st.get("is_boss", _selected_id == 5 or _selected_id == 10)))
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 6); _dossier_vb.add_child(head)
	var code_txt := "∞" if is_end else str(st.get("code", "S%02d" % _selected_id))
	var code_lbl := B.make_lbl("%s  %s" % [code_txt, str(st.get("name", ""))], 16, Color("fff1be") if is_end else PAPER)
	code_lbl.size_flags_horizontal = SIZE_EXPAND_FILL; ThemeFactory.heading(code_lbl, 16, 1); head.add_child(code_lbl)
	head.add_child(B.chip(str(st.get("pacing_beat", "终" if is_end else "破")), RED if boss else (GOLD_HI if is_end else CYAN)))
	head.add_child(B.chip(str(st.get("bg_theme", "vault")).to_upper(), SUB))
	if boss: head.add_child(B.chip("BOSS", RED))

	var chips := HBoxContainer.new(); chips.add_theme_constant_override("separation", 6); _dossier_vb.add_child(chips)
	if is_end:
		chips.add_child(B.chip("无限波次", GOLD_HI)); chips.add_child(B.chip("最高 W%02d" % int(c["endless_best_wave"]), CYAN)); chips.add_child(B.chip("全武器 16/16", PURPLE))
	else:
		chips.add_child(B.chip("%d 波" % int(st.get("wave_count", st.get("waves", 3))), CYAN))
		chips.add_child(B.chip("HP ×%.2f" % (float(st.get("hp_mult_milli", 1000)) / 1000.0), PAPER))
		chips.add_child(B.chip("甲 +%d" % int(st.get("def_bonus", st.get("armor_bonus", 0))), PAPER))
		chips.add_child(B.chip("速 ×%.2f" % (float(st.get("speed_mult_milli", 1000)) / 1000.0), PAPER))

	var enemies: Array = st.get("enemy_preview", st.get("preview_enemies", []))
	if not enemies.is_empty():
		var e_row := HBoxContainer.new(); e_row.add_theme_constant_override("separation", 6); e_row.add_child(B.make_lbl("敌军侦察", 11, SUB))
		for eid_v in enemies:
			var eid := int(eid_v); var edef: Dictionary = _enemy_map.get(eid, {}) as Dictionary
			var ep := PanelContainer.new(); ep.tooltip_text = str(edef.get("name", "敌军 #%d" % eid))
			ep.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 4.0, Vector2(4, 3), RED if bool(edef.get("is_elite", false)) else Color("4c5e80")))
			var tr := TextureRect.new(); tr.custom_minimum_size = Vector2(34, 34); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.texture = H.enemy_tex(eid); ep.add_child(tr); e_row.add_child(ep)
		_dossier_vb.add_child(e_row)

	if not is_end:
		var best_s := int((c["stage_stars"] as Dictionary).get(str(_selected_id), 0))
		var hp_req := int(st.get("star_hp_threshold", 70))
		var sbox := PanelContainer.new(); sbox.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 5.0, Vector2(9, 6), GOLD)); _dossier_vb.add_child(sbox)
		var svb := VBoxContainer.new(); svb.add_theme_constant_override("separation", 2); sbox.add_child(svb)
		var goals := ["1★ 通关", "2★ 城门≥%d%%" % hp_req, "3★ 无损或携奇物撤离"]
		for g in 3: svb.add_child(B.make_lbl("%s  %s" % ["●" if best_s > g else "○", goals[g]], 11, GOLD_HI if best_s > g else SUB))
		var umid := int(st.get("unlock_module_id", 0))
		if umid > 0:
			var already := umid in (c["unlocked_modules"] as Array)
			_dossier_vb.add_child(B.weapon_card(umid, _module_map.get(umid, {}) as Dictionary, _stages_doc, already, "已解锁" if already else "通关首授", str(st.get("counter_hint", ""))))
	else:
		var note := B.make_lbl(str(st.get("subtitle", "全武器 16/16 解封 · 无上限波次与倍率冲榜")), 12, Color("fff1be") if unlocked else SUB)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _dossier_vb.add_child(note)

	_deploy_btn.disabled = not unlocked
	_deploy_btn.text = ("∞ 出击无尽 · DEPLOY" if is_end else "出击本关 · DEPLOY") if unlocked else ("需解锁 16/16 武器" if is_end else "需先通关 S%02d" % (_selected_id - 1))
	TechChrome.style_button(_deploy_btn, ("amber" if is_end else "klein") if unlocked else "dark", 6.0, Vector2(10, 6))


func _rebuild_codex() -> void:
	for ch in _codex_vb.get_children(): _codex_vb.remove_child(ch); ch.queue_free()
	var c := H.default_campaign(_snap); var unl_list: Array = c["unlocked_modules"]
	var cols := 1 if _vp_size.y > _vp_size.x * 1.05 else (2 if _vp_size.x < 1040.0 else 3)
	var headers := {1: "T1 素印 · 初始核心 (6)", 2: "T2 紫曜 · 进阶武装 (6)", 3: "T3 曜金 · 终极重器 (4)"}
	for tier in [1, 2, 3]:
		var tm := H.tier_meta(tier)
		var hdr := B.make_lbl(str(headers[tier]), 14, tm["col"]); ThemeFactory.heading(hdr, 14, 1); _codex_vb.add_child(hdr)
		var grid := GridContainer.new(); grid.columns = cols; grid.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); _codex_vb.add_child(grid)
		var ids: Array[int] = []
		for mid_v in _module_map.keys():
			if H.tier_of(int(mid_v), _stages_doc) == tier: ids.append(int(mid_v))
		ids.sort_custom(func(a: int, b: int) -> bool:
			var ua := H.unlock_stage_for(a, _stages_doc); var ub := H.unlock_stage_for(b, _stages_doc)
			return ua < ub if ua != ub else a < b
		)
		for mid in ids:
			var is_unl := mid in unl_list; var us := H.unlock_stage_for(mid, _stages_doc)
			var card := B.weapon_card(mid, _module_map.get(mid, {}) as Dictionary, _stages_doc, is_unl, "已入库" if is_unl else ("通 S%02d 解锁" % us if us > 0 else "初始核心"))
			card.size_flags_horizontal = SIZE_EXPAND_FILL; grid.add_child(card)
