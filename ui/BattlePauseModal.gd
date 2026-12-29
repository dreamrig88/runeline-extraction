class_name BattlePauseModal
extends ColorRect
## Compact Obsidian Editorial Pause Strip + battle hotkey dispatcher & HUD strip builders.

signal resumed
signal action_requested(action: String)

const BP_CYAN := Color("d9e4f5")
const BP_PAPER := Color("f3f1eb")
const BP_SUB := Color("8792a6")
const BP_RED := Color("cf2e3b")
const BP_VERM := Color("eb6370")
const BP_KLEIN := Color("0e2eff")
const BP_BRASS := Color("cfa354")
const BP_GOLD_HI := Color("f0d394")
const BP_OBS := Color("0b0f17")
const BP_CARD := Color("111724")

var _panel: PanelContainer
var _blur_mat: ShaderMaterial
var _sub_lbl: Label
var _resume_btn: Button
var _retreat_btn: Button
var _armed := false
var _viewport_size := Vector2(1280, 720)
var _insets := {"top": 0, "bottom": 0, "left": 0, "right": 0}


static func _make_box(fill: Color, border: Color, accent: Color, chamfer := 7.0, pad := Vector2(12, 8), accent_w := 2.0, hl_alpha := 0.14) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.fill_color = fill; sb.border_color = border; sb.accent_color = accent
	sb.accent_width = accent_w; sb.border_width = 1.0
	sb.chamfer_tr = chamfer; sb.chamfer_bl = chamfer
	sb.highlight_color = Color(BP_PAPER, hl_alpha); sb.tick_color = Color(BP_PAPER, 0.24)
	sb.pad_l = pad.x; sb.pad_r = pad.x; sb.pad_t = pad.y; sb.pad_b = pad.y; sb._sync_margins()
	return sb


static func _style_menu_btn(btn: Button, role := "default") -> void:
	var pad := Vector2(14, 9)
	var cfg := [Color("101622", 0.95), Color("182132", 0.98), Color("1e2940"),
		Color(BP_PAPER, 0.14), Color(BP_PAPER, 0.36), Color(BP_SUB, 0.55), BP_PAPER, BP_PAPER, Color.WHITE, 5.0, 0.08]
	match role:
		"klein":
			cfg = [BP_KLEIN, Color("2442ff"), Color("0a22c4"),
				Color(BP_PAPER, 0.30), Color(BP_PAPER, 0.65), BP_PAPER, BP_PAPER, BP_PAPER, Color.WHITE, 6.0, 0.34]
		"vermilion":
			cfg = [Color("160f13", 0.96), Color("241319", 0.98), Color("2e141c"),
				Color(BP_VERM, 0.28), Color(BP_VERM, 0.65), Color(BP_VERM, 0.72), BP_VERM, BP_VERM, Color("ffb5bc"), 5.0, 0.10]
		"brass":
			cfg = [Color("231a0d", 0.98), Color("2e2211"), Color("191208"),
				Color(BP_BRASS, 0.76), BP_GOLD_HI, BP_GOLD_HI, BP_GOLD_HI, BP_GOLD_HI, Color.WHITE, 5.0, 0.20]
	var hov := _make_box(cfg[1], cfg[4], cfg[7], cfg[9], pad, 2.0, float(cfg[10]) + 0.08)
	btn.add_theme_stylebox_override("normal", _make_box(cfg[0], cfg[3], cfg[5], cfg[9], pad, 2.0, cfg[10]))
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("pressed", _make_box(cfg[2], cfg[4], cfg[7], cfg[9], pad, 2.0, 0.18))
	btn.add_theme_color_override("font_color", cfg[6])
	btn.add_theme_color_override("font_focus_color", cfg[6])
	btn.add_theme_color_override("font_hover_color", cfg[8])
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


func _init() -> void:
	name = "BattlePauseModal"
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color(0.028, 0.038, 0.068, 0.78))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(368, 0)
	_panel.add_theme_stylebox_override("panel", _make_box(Color(BP_OBS, 0.97), Color(BP_PAPER, 0.22), Color.TRANSPARENT, 8.0, Vector2(22, 20), 0.0, 0.12))
	_panel.draw.connect(_draw_panel_chrome)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	var eyebrow := Label.new()
	eyebrow.text = "OPERATION  //  SUSPENDED"
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", BP_SUB)
	vb.add_child(eyebrow)

	var title := Label.new()
	title.text = "战术暂停"
	ThemeFactory.heading(title, 22, 2)
	title.add_theme_color_override("font_color", BP_PAPER)
	vb.add_child(title)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", BP_SUB)
	vb.add_child(_sub_lbl)

	var rule := ColorRect.new()
	rule.color = Color(BP_PAPER, 0.16)
	rule.custom_minimum_size.y = 1
	vb.add_child(rule)

	_resume_btn = _make_btn(vb, "01    继续战斗", "klein", func() -> void:
		close_pause()
		resumed.emit()
	)
	set_meta(&"_td_focus", _resume_btn)

	_make_btn(vb, "02    系统设置", "default", func() -> void: action_requested.emit("settings"))
	_make_btn(vb, "03    档案手册", "default", func() -> void: action_requested.emit("manual"))
	_make_btn(vb, "04    重播教学", "default", func() -> void: action_requested.emit("tutorial"))

	var sep := ColorRect.new()
	sep.color = Color(BP_PAPER, 0.12)
	sep.custom_minimum_size.y = 1
	vb.add_child(sep)

	_retreat_btn = _make_btn(vb, "05    撤退回主页", "vermilion", _on_retreat_pressed)

	var hint_bar := PanelContainer.new()
	hint_bar.add_theme_stylebox_override("panel", _make_box(Color("080b12", 0.94), Color(BP_PAPER, 0.10), Color.TRANSPARENT, 3.0, Vector2(8, 6), 0.0, 0.04))
	vb.add_child(hint_bar)

	var hint := Label.new()
	hint.text = "ESC / P 暂停 · SPACE 开战/切速 · Q/E 调速 · H 手册 · M 静音"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("738097"))
	hint_bar.add_child(hint)

	visibility_changed.connect(_disarm_retreat)


func _draw_panel_chrome() -> void:
	var sz := _panel.size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	# Top 2px editorial rule hugging chamfer
	_panel.draw_rect(Rect2(1.0, 1.0, maxf(0.0, sz.x - 10.0), 2.0), Color(BP_PAPER, 0.72))
	# Giant faint bottom-right ghost watermark
	var fsz := int(clampf(sz.x * 0.24, 52.0, 88.0))
	_panel.draw_string(ThemeFactory.TYPEFACE, Vector2(0.0, sz.y - 34.0), "PAUSE", HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 12.0, fsz, Color(BP_PAPER, 0.048))
	# Micro corner '+' registration ticks
	for pt in [Vector2(7.0, 7.0), Vector2(sz.x - 14.0, 7.0), Vector2(14.0, sz.y - 7.0), Vector2(sz.x - 7.0, sz.y - 7.0)]:
		ThemeFactory.registration(_panel, pt, Color(BP_PAPER, 0.28), 3.5)


func _make_btn(parent: Control, label_text: String, role: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 44)
	btn.add_theme_font_size_override("font_size", 14)
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_style_menu_btn(btn, role)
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
		_retreat_btn.text = "05    撤退回主页"
		_style_menu_btn(_retreat_btn, "vermilion")


func _on_retreat_pressed() -> void:
	if _armed:
		_disarm_retreat()
		action_requested.emit("return_home")
	else:
		_armed = true
		_retreat_btn.text = "05    再次确认 · 保存并返回主页"
		_style_menu_btn(_retreat_btn, "brass")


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
	_panel.custom_minimum_size.x = minf(384.0, avail_w)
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
	var shell := TechChrome.ChamferBox.new()
	shell.fill_color = Color("f0efe9")
	shell.border_color = Color(0.071, 0.090, 0.133, 0.24)
	shell.accent_color = Color(0.071, 0.090, 0.133, 0.55)
	shell.accent_width = 2.0; shell.border_width = 1.0; shell.chamfer_tr = 6.0; shell.chamfer_bl = 6.0
	shell.highlight_color = Color(1.0, 1.0, 1.0, 0.65); shell.tick_color = Color(0.071, 0.090, 0.133, 0.34)
	shell.pad_l = 8; shell.pad_r = 8; shell.pad_t = 5; shell.pad_b = 5; shell._sync_margins()
	top_bar.add_theme_stylebox_override("panel", shell)
	parent.add_child(top_bar)
	var hud_stack := VBoxContainer.new(); top_bar.add_child(hud_stack)
	var hud := HBoxContainer.new(); hud.add_theme_constant_override("separation", 9); hud_stack.add_child(hud)
	var hud_row2 := HBoxContainer.new(); hud_row2.visible = false; hud_stack.add_child(hud_row2)
	var hud_row3 := HBoxContainer.new(); hud_row3.visible = false; hud_stack.add_child(hud_row3)

	var wave_lbl := Label.new()
	wave_lbl.add_theme_font_size_override("font_size", 14)
	wave_lbl.add_theme_color_override("font_color", BP_PAPER)
	wave_lbl.add_theme_stylebox_override("normal", _make_box(BP_KLEIN, Color(BP_PAPER, 0.30), BP_PAPER, 6.0, Vector2(10, 5), 0.0, 0.42))
	hud.add_child(wave_lbl)

	var hp_lbl := Label.new()
	hp_lbl.custom_minimum_size = Vector2(132, 34)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hp_lbl.add_theme_font_size_override("font_size", 14)
	hp_lbl.add_theme_color_override("font_color", BP_PAPER)
	hp_lbl.add_theme_stylebox_override("normal", _make_box(Color("101624"), Color(BP_PAPER, 0.22), Color(BP_PAPER, 0.65), 6.0, Vector2(8, 3), 2.0, 0.16))
	hp_lbl.draw.connect(func() -> void:
		var track := Rect2(6.0, hp_lbl.size.y - 10.0, maxf(0.0, hp_lbl.size.x - 12.0), 6.0)
		hp_lbl.draw_rect(track, Color("1a2233"))
		hp_lbl.draw_rect(track, Color(BP_PAPER, 0.14), false, 1.0)
	)
	hud.add_child(hp_lbl)
	var gauge := Control.new(); hp_lbl.add_child(gauge)
	gauge.mouse_filter = MOUSE_FILTER_IGNORE; gauge.set_anchors_preset(PRESET_BOTTOM_WIDE)
	gauge.offset_left = 6; gauge.offset_right = -6; gauge.offset_top = -10; gauge.offset_bottom = -4

	var mult_lbl := Label.new()
	mult_lbl.add_theme_font_size_override("font_size", 14)
	mult_lbl.add_theme_color_override("font_color", Color("7d5d1a"))
	hud.add_child(mult_lbl)

	var telem := RichTextLabel.new()
	telem.bbcode_enabled = true; telem.fit_content = true; telem.scroll_active = false
	telem.size_flags_horizontal = SIZE_EXPAND_FILL; telem.size_flags_vertical = SIZE_SHRINK_CENTER
	telem.custom_minimum_size = Vector2(280, 0)
	telem.add_theme_font_size_override("normal_font_size", 14)
	hud.add_child(telem)

	var speed_btn := Button.new(); speed_btn.text = "1x"; speed_btn.custom_minimum_size = Vector2(46, 28)
	speed_btn.add_theme_font_size_override("font_size", 13)
	speed_btn.add_theme_stylebox_override("normal", _make_box(Color("101624"), Color(BP_PAPER, 0.22), Color(BP_PAPER, 0.55), 5.0, Vector2(8, 3), 2.0, 0.14))
	speed_btn.add_theme_stylebox_override("hover", _make_box(Color("1a2438"), Color(BP_PAPER, 0.45), BP_PAPER, 5.0, Vector2(8, 3), 2.0, 0.20))
	speed_btn.add_theme_stylebox_override("pressed", _make_box(BP_KLEIN, BP_PAPER, BP_PAPER, 5.0, Vector2(8, 3), 2.0, 0.28))
	speed_btn.add_theme_color_override("font_color", BP_PAPER)
	speed_btn.add_theme_color_override("font_hover_color", Color.WHITE)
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
	lbl.add_theme_font_size_override("font_size", 14); lbl.add_theme_color_override("font_color", BP_PAPER)
	lbl.add_theme_stylebox_override("normal", _make_box(Color(BP_OBS, 0.96), Color(BP_PAPER, 0.24), BP_KLEIN, 6.0, Vector2(12, 5), 2.0, 0.14))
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
