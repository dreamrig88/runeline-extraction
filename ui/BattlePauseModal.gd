class_name BattlePauseModal
extends ColorRect
## Compact Deep-Sea Industrial Blueprint pause overlay + battle hotkey dispatcher.

signal resumed
signal action_requested(action: String)

const BP_CYAN := Color("56d2ff")
const BP_PAPER := Color("f4f1ea")
const BP_SUB := Color("9fb0cf")
const BP_RED := Color("d12638")

var _panel: PanelContainer
var _blur_mat: ShaderMaterial
var _sub_lbl: Label
var _resume_btn: Button
var _retreat_btn: Button
var _armed := false
var _viewport_size := Vector2(1280, 720)
var _insets := {"top": 0, "bottom": 0, "left": 0, "right": 0}


func _init() -> void:
	name = "BattlePauseModal"
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color(0.03, 0.05, 0.10, 0.72))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(360, 0)
	_panel.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 10.0, Vector2(22, 20), BP_CYAN))
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	var title := Label.new()
	title.text = "战术暂停    /    PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.heading(title, 20, 1)
	title.add_theme_color_override("font_color", BP_PAPER)
	title.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 6.0, Vector2(10, 8), ThemeFactory.COL_KLEIN))
	vb.add_child(title)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", BP_SUB)
	vb.add_child(_sub_lbl)

	var rule := ColorRect.new()
	rule.color = Color(BP_CYAN, 0.25)
	rule.custom_minimum_size.y = 1
	vb.add_child(rule)

	_resume_btn = _make_btn(vb, "继续战斗", "klein", func() -> void:
		close_pause()
		resumed.emit()
	)
	set_meta(&"_td_focus", _resume_btn)

	_make_btn(vb, "系统设置", "dark", func() -> void: action_requested.emit("settings"))
	_make_btn(vb, "档案手册", "dark", func() -> void: action_requested.emit("manual"))
	_make_btn(vb, "重播教学", "dark", func() -> void: action_requested.emit("tutorial"))

	var sep := Control.new()
	sep.custom_minimum_size.y = 2
	vb.add_child(sep)

	_retreat_btn = _make_btn(vb, "撤退回主页", "dark", _on_retreat_pressed)
	_retreat_btn.add_theme_color_override("font_color", Color("ff8e98"))
	_retreat_btn.add_theme_color_override("font_focus_color", Color("ff8e98"))

	var hint := Label.new()
	hint.text = "Esc / P 暂停  ·  Space 开战/切速  ·  Q/E 调速  ·  H 手册  ·  M 静音"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("7f92b3"))
	vb.add_child(hint)

	visibility_changed.connect(_disarm_retreat)


func _make_btn(parent: Control, label_text: String, variant: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.add_theme_font_size_override("font_size", 15)
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	TechChrome.style_button(btn, variant, 7.0, Vector2(12, 8))
	btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		on_press.call()
	)
	parent.add_child(btn)
	return btn


func _disarm_retreat() -> void:
	_armed = false
	if _retreat_btn != null:
		_retreat_btn.text = "撤退回主页"
		TechChrome.style_button(_retreat_btn, "dark", 7.0, Vector2(12, 8))
		_retreat_btn.add_theme_color_override("font_color", Color("ff8e98"))
		_retreat_btn.add_theme_color_override("font_focus_color", Color("ff8e98"))


func _on_retreat_pressed() -> void:
	if _armed:
		_disarm_retreat()
		action_requested.emit("return_home")
	else:
		_armed = true
		_retreat_btn.text = "再次确认 · 保存进度并返回主页"
		TechChrome.style_button(_retreat_btn, "amber", 7.0, Vector2(12, 8))
		_retreat_btn.add_theme_color_override("font_color", Color("fff1be"))
		_retreat_btn.add_theme_color_override("font_focus_color", Color("fff1be"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _panel.get_global_rect().has_point(get_global_mouse_position()):
			close_pause()
			resumed.emit()
			accept_event()


func set_viewport_metrics(vp_size: Vector2, insets: Dictionary) -> void:
	_viewport_size = vp_size
	_insets = insets
	if _panel == null:
		return
	var avail_w := maxf(290.0, vp_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 24.0)
	_panel.custom_minimum_size.x = minf(380.0, avail_w)
	_panel.reset_size()


func is_open() -> bool:
	return TransitionDirector.is_modal_open(self)


func open_pause(snapshot: Dictionary, speed: int) -> void:
	_disarm_retreat()
	var wave := int(snapshot.get("wave", 1))
	var phase := str(snapshot.get("phase", "PREP"))
	var returning := bool(snapshot.get("extraction_active", false))
	var phase_txt := "归航 1×" if returning else ("交战 %d×" % speed if phase == "COMBAT" else "布阵整备")
	_sub_lbl.text = "第 %d 波  ·  %s  ·  进度已自动存档" % [wave, phase_txt]
	set_viewport_metrics(_viewport_size, _insets)
	TransitionDirector.set_modal_open(self, true, _panel, _blur_mat, false, true)


func close_pause(silent := false) -> void:
	_disarm_retreat()
	TransitionDirector.set_modal_open(self, false, _panel, _blur_mat, false, not silent)


func hide_instant() -> void:
	_disarm_retreat()
	TransitionDirector.set_modal_open(self, false, _panel, _blur_mat, true, false)


static func handle_hotkey(event: InputEvent, ctx: Dictionary) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	var vp: Viewport = ctx.get("viewport")
	var fo: Control = vp.gui_get_focus_owner() if vp != null else null
	if fo is LineEdit or fo is TextEdit:
		return false
	if bool(ctx.get("title_visible", false)) or bool(ctx.get("transition_busy", false)):
		return false

	var ke := event as InputEventKey
	var k := ke.keycode
	var mod := ke.ctrl_pressed or ke.meta_pressed
	var clean := not mod and not ke.alt_pressed
	var phase := str(ctx.get("phase", "HUB"))
	var home_vis := bool(ctx.get("home_visible", false))
	var pause_open := bool(ctx.get("pause_open", false))
	var blocked := bool(ctx.get("blocked_by_overlay", false))
	var draft_open := bool(ctx.get("draft_open", false))
	var summary_open := bool(ctx.get("summary_open", false))
	var aiming := bool(ctx.get("directives_aiming", false))

	if k == KEY_F11:
		(ctx["on_toggle_fullscreen"] as Callable).call()
		return true
	if k == KEY_M and clean:
		(ctx["on_toggle_mute"] as Callable).call()
		return true
	if k == KEY_P and clean:
		if pause_open or (not home_vis and phase in ["PREP", "COMBAT"] and not blocked and not draft_open and not aiming):
			(ctx["on_toggle_pause"] as Callable).call()
			return true
		return false
	if k == KEY_H and clean and not blocked and not pause_open and not draft_open:
		(ctx["on_open_manual"] as Callable).call()
		return true
	if k == KEY_Z and mod and not ke.alt_pressed:
		if not home_vis and phase == "PREP" and not blocked and not pause_open and bool(ctx.get("prep_undo_visible", false)):
			(ctx["on_undo_prep"] as Callable).call()
			return true
		return false
	if home_vis or blocked or pause_open or draft_open:
		return false
	if k == KEY_SPACE and clean and not summary_open:
		if phase == "PREP":
			(ctx["on_start_wave"] as Callable).call()
			return true
		if phase == "COMBAT":
			(ctx["on_cycle_speed"] as Callable).call(1)
			return true
	elif k == KEY_Q and clean and phase in ["PREP", "COMBAT"]:
		(ctx["on_cycle_speed"] as Callable).call(-1)
		return true
	elif k == KEY_E and clean and phase in ["PREP", "COMBAT"]:
		(ctx["on_cycle_speed"] as Callable).call(1)
		return true
	elif k in [KEY_ENTER, KEY_KP_ENTER] and clean and not (fo is BaseButton):
		if summary_open and phase == "RUN_SUMMARY":
			(ctx["on_confirm_summary"] as Callable).call()
			return true
		if phase == "PREP" and not aiming:
			(ctx["on_start_wave"] as Callable).call()
			return true
	return false


static func play_event_sfx(etype: String, cmd_type: String, p: Dictionary) -> void:
	match etype:
		"EVT_GRID_RECOMPUTED":
			if cmd_type in ["CMD_PLACE_ITEM", "CMD_MOVE_ITEM"]: AudioManager.play_sfx("sfx_place")
			elif cmd_type == "CMD_REMOVE_ITEM": AudioManager.play_sfx("sfx_pick", 0.9)
			elif cmd_type == "CMD_TOGGLE_INSURE": AudioManager.play_sfx("sfx_insure")
		"EVT_PHASE_CHANGED":
			var fp := str(p.get("from_phase", "")); var tp := str(p.get("to_phase", ""))
			if fp == "PREP" and tp == "COMBAT": AudioManager.play_sfx("sfx_place", 0.85)
			elif fp == "REWARD_PICK" and tp == "PREP": AudioManager.play_sfx("sfx_place", 1.1)


static func compute_bgm_duck(pause_open: bool, help_open: bool, home_portal: bool, bullet_time: bool, draft_open: bool, phase: String) -> Dictionary:
	if pause_open or help_open: return {"key": "modal", "db": -9.0, "hz": 900.0}
	if not home_portal and bullet_time: return {"key": "bullet", "db": -6.5, "hz": 1100.0}
	if not home_portal and draft_open: return {"key": "draft", "db": -7.0, "hz": 1400.0}
	if not home_portal and phase in ["REWARD_PICK", "RUN_SUMMARY"]: return {"key": "overlay", "db": -5.5, "hz": 2200.0}
	return {"key": "clear", "db": 0.0, "hz": 20000.0}


static func load_save_into_sim(sim: Variant) -> String:
	var lr := PlatformAdapter.load_state_with_status()
	var st := str(lr.get("status", "MISSING"))
	var msg := "主存档异常，已从备用档自动恢复" if st == "RECOVERED_BAK" else ("存档校验异常，已备份并重置新档" if st == "CORRUPT" else "")
	var saved: Dictionary = lr.get("data", {}) as Dictionary
	if not saved.is_empty() and sim.has_method("import_save_v1"):
		if not bool((sim.import_save_v1(saved) as Dictionary).get("ok", true)):
			PlatformAdapter.backup_corrupt_save()
			msg = "旧存档校验异常，已备份并重置新档"
	return msg


static func sanitize_blueprint(layout: Array, module_map: Dictionary) -> Array:
	var clean := []; var seen := {}
	for entry in layout:
		if not entry is Dictionary:
			continue
		var c := int(entry.get("cell", -1)); var tid := int(entry.get("template_id", 0))
		if c >= 0 and c < 48 and not seen.has(c) and module_map.has(tid):
			seen[c] = true
			clean.append({"cell": c, "template_id": tid})
	return clean


static func build_top_hud(parent: VBoxContainer, tut_btn: Button, on_speed: Callable, on_mute: Callable, on_help: Callable) -> Dictionary:
	var top_bar := PanelContainer.new()
	TechChrome.style_panel(top_bar, "light", 7.0, Vector2(8, 5))
	parent.add_child(top_bar)
	var hud_stack := VBoxContainer.new(); top_bar.add_child(hud_stack)
	var hud := HBoxContainer.new(); hud.add_theme_constant_override("separation", 9); hud_stack.add_child(hud)
	var hud_row2 := HBoxContainer.new(); hud_row2.visible = false; hud_stack.add_child(hud_row2)
	var hud_row3 := HBoxContainer.new(); hud_row3.visible = false; hud_stack.add_child(hud_row3)

	var wave_lbl := Label.new()
	wave_lbl.add_theme_font_size_override("font_size", 14)
	wave_lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	wave_lbl.add_theme_stylebox_override("normal", TechChrome.make_chamfer("klein", 8.0, Vector2(10, 5), Color("8ae6ff")))
	hud.add_child(wave_lbl)

	var hp_lbl := Label.new()
	hp_lbl.custom_minimum_size = Vector2(132, 34)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hp_lbl.add_theme_font_size_override("font_size", 14)
	hp_lbl.add_theme_color_override("font_color", ThemeFactory.COL_PAPER_CARD)
	hp_lbl.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 7.0, Vector2(8, 3), Color("38b6ff")))
	hud.add_child(hp_lbl)
	var gauge := Control.new(); hp_lbl.add_child(gauge)
	gauge.mouse_filter = MOUSE_FILTER_IGNORE; gauge.set_anchors_preset(PRESET_BOTTOM_WIDE)
	gauge.offset_left = 6; gauge.offset_right = -6; gauge.offset_top = -10; gauge.offset_bottom = -4

	var mult_lbl := Label.new()
	mult_lbl.add_theme_font_size_override("font_size", 14)
	mult_lbl.add_theme_color_override("font_color", Color("6e5b1c"))
	hud.add_child(mult_lbl)

	var telem := RichTextLabel.new()
	telem.bbcode_enabled = true; telem.fit_content = true; telem.scroll_active = false
	telem.size_flags_horizontal = SIZE_EXPAND_FILL; telem.size_flags_vertical = SIZE_SHRINK_CENTER
	telem.custom_minimum_size = Vector2(280, 0)
	telem.add_theme_font_size_override("normal_font_size", 14)
	hud.add_child(telem)

	var speed_btn := Button.new(); speed_btn.text = "1x"; speed_btn.custom_minimum_size = Vector2(46, 28)
	speed_btn.add_theme_font_size_override("font_size", 13); ThemeFactory.style_ink_pill(speed_btn)
	speed_btn.pressed.connect(on_speed)

	var mute_btn := Button.new(); mute_btn.text = "音效开"; mute_btn.custom_minimum_size = Vector2(62, 28)
	mute_btn.add_theme_font_size_override("font_size", 12); mute_btn.pressed.connect(on_mute); hud.add_child(mute_btn)
	hud.add_child(tut_btn)

	var hbtn := Button.new(); hbtn.text = "?"; hbtn.custom_minimum_size = Vector2(30, 28)
	hbtn.add_theme_font_size_override("font_size", 13); hbtn.pressed.connect(on_help); hud.add_child(hbtn)

	return {"hud_stack": hud_stack, "hud_row1": hud, "hud_row2": hud_row2, "hud_row3": hud_row3,
		"top_wave": wave_lbl, "top_hp": hp_lbl, "top_mult": mult_lbl, "telemetry": telem,
		"speed_btn": speed_btn, "mute_btn": mute_btn, "help_btn": hbtn, "gauge": gauge}


static func build_toast_label() -> Label:
	var lbl := Label.new()
	lbl.visible = false; lbl.mouse_filter = MOUSE_FILTER_IGNORE; lbl.z_index = 50
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.anchor_left = 0.25; lbl.anchor_right = 0.75; lbl.anchor_top = 0.08; lbl.anchor_bottom = 0.08; lbl.offset_bottom = 38
	lbl.add_theme_font_size_override("font_size", 14); lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	lbl.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(ThemeFactory.COL_INK, ThemeFactory.COL_KLEIN, 1, 8, 3))
	return lbl


static func build_blueprint_btns(bp_row: HBoxContainer, on_save: Callable, on_load: Callable) -> Dictionary:
	var saves: Array[Button] = []; var loads: Array[Button] = []
	for slot in range(3):
		var slot_idx := slot
		var sbtn := Button.new(); sbtn.text = "存%d" % (slot + 1); sbtn.custom_minimum_size = Vector2(38, 25)
		sbtn.add_theme_font_size_override("font_size", 12); sbtn.pressed.connect(func() -> void: on_save.call(slot_idx))
		bp_row.add_child(sbtn); saves.append(sbtn)
		var lbtn := Button.new(); lbtn.text = "空%d" % (slot + 1); lbtn.size_flags_horizontal = SIZE_EXPAND_FILL
		lbtn.custom_minimum_size = Vector2(52, 25); lbtn.add_theme_font_size_override("font_size", 12)
		lbtn.pressed.connect(func() -> void: on_load.call(slot_idx))
		bp_row.add_child(lbtn); loads.append(lbtn)
	return {"save_btns": saves, "load_btns": loads}


static func build_inspector_strip(parent: VBoxContainer, on_insure: Callable, on_remove: Callable) -> Dictionary:
	var box := PanelContainer.new(); TechChrome.style_panel(box, "subtle", 6.0, Vector2(8, 5)); parent.add_child(box)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); box.add_child(row)
	var lbl := Label.new(); lbl.size_flags_horizontal = SIZE_EXPAND_FILL; lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(0, 48); lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12); lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK_SOFT)
	row.add_child(lbl)
	var insure_btn := Button.new(); insure_btn.text = "上保险锁"; insure_btn.visible = false
	insure_btn.custom_minimum_size = Vector2(80, 32); insure_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_primary_button(insure_btn, ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_OCHRE, Color("5c4b14"))
	insure_btn.pressed.connect(on_insure); row.add_child(insure_btn)
	var remove_btn := Button.new(); remove_btn.text = "卸回"; remove_btn.visible = false
	remove_btn.custom_minimum_size = Vector2(52, 32); remove_btn.add_theme_font_size_override("font_size", 12)
	remove_btn.pressed.connect(on_remove); row.add_child(remove_btn)
	return {"box": box, "lbl": lbl, "insure_btn": insure_btn, "remove_btn": remove_btn}
