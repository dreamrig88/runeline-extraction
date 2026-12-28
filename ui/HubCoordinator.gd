class_name HubCoordinator
extends RefCounted
## Home screen, Workshop, Archive, Settings, and UI preferences coordinator extracted from Main.gd (M1-4).

signal save_imported(data: Dictionary)

const FPS_CAPS := [60, 120, 0]

var hub_view: HomeScreen
var workshop_overlay: HomePanel
var archive_overlay: ArchivePanel
var settings_overlay: HomePanel
var armory_overlay: LoadoutArmoryOverlay

var _last_snapshot := {}
var _start_run_cb := Callable()
var _armory_stage := 0

var _workshop_balance: Label
var _dmg_title: Label
var _dmg_desc: Label
var _dmg_btn: Button
var _grid_title: Label
var _grid_desc: Label
var _grid_btn: Button
var _grid_map := Control.new()
var _current: Array = []
var _expanded: Array = []
var _settings_audio: Button
var _settings_speed: Button
var _settings_display: Button
var _settings_motion: Button
var _settings_fps: Button
var _settings_font: Button
var _settings_cb: Button
var _settings_skip_intro: Button
var _settings_blur_pause: Button
var _vol_sliders := {}
var _vol_vals := {"Master": 1.0, "BGM": 1.0, "SFX": 1.0}
var _save_box: TextEdit
var _save_status: Label
var reduced_motion := false
var fps_cap := 60
var font_scale := 1.0
var colorblind_assist := false
var skip_intro := false
var auto_pause_blur := true

func build(parent: Control, cb: Dictionary) -> void:
	hub_view = HomeScreen.new()
	parent.add_child(hub_view)
	_build_workshop(parent, cb["buy_upgrade"] as Callable)
	_build_settings(parent, cb)
	archive_overlay = ArchivePanel.new()
	parent.add_child(archive_overlay)
	archive_overlay.reset_confirmed.connect(cb["reset_archive"] as Callable)
	armory_overlay = LoadoutArmoryOverlay.new()
	parent.add_child(armory_overlay)
	_start_run_cb = cb["start_run"] as Callable
	armory_overlay.configure(cb["modules"], cb["cards"], cb["dispatch"] as Callable, _deploy_armory, cb["toast"] as Callable)

	hub_view.replay.pressed.connect(cb["return_to_title"] as Callable)
	hub_view.armory.pressed.connect(open_armory)
	hub_view.tutorial.pressed.connect(cb["replay_tutorial"] as Callable)
	hub_view.manual.pressed.connect(cb["open_help"] as Callable)
	hub_view.mute.pressed.connect(cb["toggle_mute"] as Callable)
	hub_view.launch.pressed.connect(_on_launch_pressed)
	hub_view.workshop.pressed.connect(workshop_overlay.present)
	hub_view.archive.pressed.connect(cb["open_archive"] as Callable)
	hub_view.settings.pressed.connect(settings_overlay.present)
	hub_view.leave.pressed.connect(cb["save_and_exit"] as Callable)


func open_armory(stage_id := 0) -> void:
	# A fresh briefing always replaces the previous (possibly cancelled) route.
	_armory_stage = stage_id
	armory_overlay.open(_last_snapshot)


func _deploy_armory() -> void:
	var target := _armory_stage
	_armory_stage = 0
	_start_run_cb.call(target)


func _on_launch_pressed() -> void:
	if str(_last_snapshot.get("phase", "HUB")) != "HUB":
		if _start_run_cb.is_valid():
			_start_run_cb.call()
		return
	open_armory(int(StageHubWidget.default_campaign(_last_snapshot).selected_stage))


func handle_sim_events(events: Array) -> bool:
	return armory_overlay != null and armory_overlay.handle_sim_events(events)


func handle_rejection(p: Dictionary) -> String:
	return LoadoutArmoryChrome.format_reject(p)


func handle_back() -> bool:
	if armory_overlay != null and TransitionDirector.is_modal_open(armory_overlay):
		armory_overlay.dismiss()
		return true
	if TransitionDirector.is_modal_open(workshop_overlay):
		workshop_overlay.dismiss()
		return true
	if TransitionDirector.is_modal_open(archive_overlay):
		archive_overlay.dismiss()
		return true
	if TransitionDirector.is_modal_open(settings_overlay):
		settings_overlay.dismiss()
		return true
	return false

func _build_workshop(parent: Control, on_buy_upgrade: Callable) -> void:
	workshop_overlay = HomePanel.new("核心改装", "CORE WORKSHOP", 640)
	parent.add_child(workshop_overlay)
	var panel := workshop_overlay
	_workshop_balance = panel.label(panel.body, "", 15, HomePanel.BLUE)
	var damage := panel.card(panel.body)
	panel.label(damage, "500001   /   CORE ETCHING", 11, HomePanel.BLUE)
	_dmg_title = panel.label(damage, "", 18, HomePanel.INK)
	_dmg_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dmg_desc = panel.label(damage, "")
	_dmg_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dmg_btn = panel.action(damage, "", true)
	_dmg_btn.pressed.connect(func() -> void: on_buy_upgrade.call(500001))
	var grid := panel.card(panel.body)
	panel.label(grid, "500002   /   GRID EXPANSION", 11, HomePanel.BLUE)
	_grid_title = panel.label(grid, "", 18, HomePanel.INK)
	_grid_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var expansion := HBoxContainer.new()
	expansion.add_theme_constant_override("separation", 16)
	grid.add_child(expansion)
	_grid_map.custom_minimum_size = Vector2(96, 72)
	_grid_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_map.draw.connect(_draw_expansion)
	expansion.add_child(_grid_map)
	_grid_desc = panel.label(expansion, "", 15, HomePanel.INK)
	_grid_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grid_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grid_btn = panel.action(grid, "", true)
	_grid_btn.pressed.connect(func() -> void: on_buy_upgrade.call(500002))

func _draw_expansion() -> void:
	for cell in 48:
		var tint := Color("e0e6ef")
		if cell in _current:
			tint = HomePanel.INK
		elif cell in _expanded:
			tint = HomePanel.BLUE
		var tile := Rect2((cell % 8) * 12, floorf(cell / 8.0) * 12, 10, 10)
		_grid_map.draw_rect(tile, tint)
		if cell in _expanded and cell not in _current:
			_grid_map.draw_rect(Rect2(tile.position + Vector2(2, 4), Vector2(6, 2)), Color.WHITE)
			_grid_map.draw_rect(Rect2(tile.position + Vector2(4, 2), Vector2(2, 6)), Color.WHITE)

func _add_vol_slider(panel: HomePanel, label_text: String, bus: String, pref_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.body.add_child(row)
	var lbl := panel.label(row, label_text, 14, HomePanel.INK)
	lbl.custom_minimum_size.x = 96
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(_vol_vals.get(bus, 1.0))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pct := panel.label(row, "%d%%" % roundi(slider.value * 100.0), 13, HomePanel.BLUE)
	pct.custom_minimum_size.x = 42
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void:
		_vol_vals[bus] = v
		pct.text = "%d%%" % roundi(v * 100.0)
		AudioManager.set_bus_volume_linear(bus, v)
		TutorialOverlay.merge_preferences({pref_key: v})
	)
	row.add_child(slider)
	row.move_child(pct, row.get_child_count() - 1)
	_vol_sliders[bus] = slider

func _build_settings(parent: Control, cb: Dictionary) -> void:
	settings_overlay = HomePanel.new("设置", "SYSTEM CONFIG", 600)
	parent.add_child(settings_overlay)
	var panel := settings_overlay
	_settings_audio = panel.option("音效与环境音")
	_settings_audio.pressed.connect(cb["toggle_mute"] as Callable)
	_add_vol_slider(panel, "主音量", "Master", "vol_master")
	_add_vol_slider(panel, "背景音乐", "BGM", "vol_bgm")
	_add_vol_slider(panel, "音效音量", "SFX", "vol_sfx")
	_settings_speed = panel.option("默认战斗倍速")
	_settings_speed.pressed.connect(cb["cycle_speed"] as Callable)
	_settings_fps = panel.option("帧率上限")
	_settings_fps.pressed.connect(func() -> void:
		var idx := FPS_CAPS.find(fps_cap)
		fps_cap = FPS_CAPS[(idx + 1) % FPS_CAPS.size()]
		Engine.max_fps = fps_cap
		TutorialOverlay.merge_preferences({"fps_cap": fps_cap})
		_sync_extra_settings()
	)
	_settings_font = panel.option("字体缩放")
	_settings_font.pressed.connect(func() -> void:
		font_scale = 1.12 if font_scale < 1.05 else 1.0
		TutorialOverlay.merge_preferences({"font_scale": font_scale})
		_sync_extra_settings()
	)
	_settings_cb = panel.option("色盲辅助")
	_settings_cb.pressed.connect(func() -> void:
		colorblind_assist = not colorblind_assist
		TutorialOverlay.merge_preferences({"colorblind_assist": colorblind_assist})
		_sync_extra_settings()
	)
	_settings_motion = panel.option("减弱震动与闪光")
	_settings_motion.pressed.connect(func() -> void:
		reduced_motion = not reduced_motion
		TutorialOverlay.merge_preferences({"reduced_motion": reduced_motion})
		cb["sync"].call()
	)
	_settings_skip_intro = panel.option("跳过开场动画")
	_settings_skip_intro.pressed.connect(func() -> void:
		skip_intro = not skip_intro
		TutorialOverlay.merge_preferences({"skip_intro": skip_intro})
		_sync_extra_settings()
	)
	_settings_blur_pause = panel.option("失焦自动暂停")
	_settings_blur_pause.pressed.connect(func() -> void:
		auto_pause_blur = not auto_pause_blur
		TutorialOverlay.merge_preferences({"auto_pause_blur": auto_pause_blur})
		_sync_extra_settings()
	)
	_settings_display = panel.option("显示模式")
	_settings_display.disabled = OS.has_feature("web")
	_settings_display.pressed.connect(cb["toggle_fullscreen"] as Callable)

	var backup := panel.card(panel.body, 10)
	panel.label(backup, "存档备份    //    JSON EXPORT & IMPORT", 11, HomePanel.BLUE)
	_save_box = TextEdit.new()
	_save_box.custom_minimum_size.y = 76
	_save_box.placeholder_text = "点击「导出」生成存档 JSON，或粘贴备份内容后点击「导入」..."
	_save_box.add_theme_font_size_override("font_size", 11)
	backup.add_child(_save_box)
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 8)
	backup.add_child(b_row)
	var exp_btn := panel.action(b_row, "导出存档 JSON")
	exp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_btn.pressed.connect(_on_export_save)
	var imp_btn := panel.action(b_row, "校验并导入", true)
	imp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_btn.pressed.connect(_on_import_save)
	_save_status = panel.label(backup, "导出将自动复制到剪贴板。", 12, HomePanel.SLATE)
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	panel.action(panel.body, "重新演练 3 步玩法教学").pressed.connect(cb["replay_tutorial"] as Callable)
	panel.action(panel.body, "重播雪原开场动画", true).pressed.connect(cb["return_to_title"] as Callable)

func _on_export_save() -> void:
	var raw := PlatformAdapter.export_save_json()
	if raw.is_empty():
		_save_status.text = "尚无已落盘存档可供导出。"
		_save_status.add_theme_color_override("font_color", Color("9c2947"))
		return
	_save_box.text = raw
	DisplayServer.clipboard_set(raw)
	_save_status.text = "已导出 %d 字节并复制到剪贴板。" % raw.length()
	_save_status.add_theme_color_override("font_color", HomePanel.BLUE)

func _on_import_save() -> void:
	var raw := _save_box.text.strip_edges()
	if raw.is_empty():
		raw = DisplayServer.clipboard_get().strip_edges()
		_save_box.text = raw
	var res := PlatformAdapter.import_save_json(raw, true)
	if not bool(res.get("ok", false)):
		_save_status.text = "导入失败：" + str(res.get("error", "格式错误"))
		_save_status.add_theme_color_override("font_color", Color("9c2947"))
		return
	_save_status.text = "存档已校验并写入本地，重启或重载后生效。"
	_save_status.add_theme_color_override("font_color", Color("147a6a"))
	save_imported.emit(res.get("data", {}) as Dictionary)

func _sync_extra_settings() -> void:
	if _settings_fps != null:
		_settings_fps.text = "不限" if fps_cap <= 0 else "%d FPS" % fps_cap
	if _settings_font != null:
		_settings_font.text = "放大 (112%)" if font_scale > 1.05 else "标准"
	if _settings_cb != null:
		_settings_cb.text = "色盲辅助" if colorblind_assist else "关闭"
	if _settings_skip_intro != null:
		_settings_skip_intro.text = "开启" if skip_intro else "关闭"
	if _settings_blur_pause != null:
		_settings_blur_pause.text = "开启" if auto_pause_blur else "关闭"

func load_preferences(window: Window) -> int:
	var prefs := TutorialOverlay._preferences()
	reduced_motion = bool(prefs.get("reduced_motion", false))
	AudioManager.set_muted(bool(prefs.get("muted", false)))
	for pair in [["Master", "vol_master"], ["BGM", "vol_bgm"], ["SFX", "vol_sfx"]]:
		var bus: String = pair[0]
		var key: String = pair[1]
		var v := clampf(float(prefs.get(key, 1.0)), 0.0, 1.0)
		_vol_vals[bus] = v
		AudioManager.set_bus_volume_linear(bus, v)
		if _vol_sliders.has(bus):
			(_vol_sliders[bus] as HSlider).set_value_no_signal(v)
	fps_cap = int(prefs.get("fps_cap", 60))
	if fps_cap not in FPS_CAPS:
		fps_cap = 60
	Engine.max_fps = fps_cap
	font_scale = clampf(float(prefs.get("font_scale", 1.0)), 1.0, 1.2)
	colorblind_assist = bool(prefs.get("colorblind_assist", false))
	skip_intro = bool(prefs.get("skip_intro", false))
	auto_pause_blur = bool(prefs.get("auto_pause_blur", true))
	var speed := clampi(int(prefs.get("combat_speed", 1)), 1, 3)
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless" and prefs.has("fullscreen"):
		window.mode = Window.MODE_FULLSCREEN if prefs.fullscreen else Window.MODE_WINDOWED
	return speed

func sync_preferences(mute_btn: Button, speed_btn: Button, combat_speed: int, window: Window) -> void:
	mute_btn.text = "已静音" if AudioManager.muted else "音效开"
	hub_view.mute.text = mute_btn.text
	_settings_audio.text = "已静音" if AudioManager.muted else "开启"
	speed_btn.text = "%dx" % combat_speed
	_settings_speed.text = speed_btn.text
	_settings_motion.text = "开启" if reduced_motion else "关闭"
	_sync_extra_settings()
	if armory_overlay != null:
		armory_overlay.reduced_motion = reduced_motion
	_settings_display.text = "全屏" if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "窗口化"
	if OS.has_feature("web"):
		_settings_display.text = "由浏览器管理"

func toggle_fullscreen(window: Window) -> void:
	if OS.has_feature("web"):
		return
	var fullscreen := window.mode not in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	TutorialOverlay.merge_preferences({"fullscreen": fullscreen})

func refresh(
		snapshot: Dictionary, sim: Variant,
		upgrade_dmg_def: Dictionary, upgrade_grid_def: Dictionary,
		module_map: Dictionary) -> void:
	_last_snapshot = snapshot
	if armory_overlay != null:
		armory_overlay.sync(snapshot)
	var essence := int(snapshot.get("currency_essence", 0))
	var dmg_lv := int(snapshot.get("meta_level", 0))
	var grid_lv := int(snapshot.get("meta_grid_level", 0))
	var stats: Dictionary = snapshot.get("stats", {})
	if stats.is_empty() and sim != null and sim.has_method("export_save_v1"):
		stats = sim.export_save_v1(0).get("meta", {}).get("stats", {})

	hub_view.currency.text = "灵髓储备  %d" % essence
	hub_view.stats.text = "下潜 %d  /  撤离 %d  /  失守 %d  /  最高 W%d  /  归档奇物 %d" % [
		int(stats.get("runs_started", 0)),
		int(stats.get("runs_extracted", 0)),
		int(stats.get("runs_failed", 0)),
		int(stats.get("highest_wave_cleared", 0)),
		int(stats.get("relics_extracted_total", 0)),
	]

	var max_dmg := int(upgrade_dmg_def.get("max_level", 15))
	var d_levels: Array = upgrade_dmg_def.get("levels", [])
	var cur_bonus := 0
	if dmg_lv > 0 and dmg_lv <= d_levels.size():
		cur_bonus = int(d_levels[dmg_lv - 1].get("global_dmg_bonus_milli", 0)) / 10
	_dmg_title.text = "灵纹核心刻蚀  Lv.%d / %d（全炮台 +%d%%）" % [dmg_lv, max_dmg, cur_bonus]
	if dmg_lv >= max_dmg:
		_dmg_desc.text = "已达满级刻蚀，所有里程碑起手组件已永久继承。"
		_dmg_btn.text = "MAXED // 已满级"
		_dmg_btn.disabled = true
	else:
		var nxt: Dictionary = d_levels[dmg_lv]
		var cost := int(nxt.get("cost", 0))
		var nxt_b := int(nxt.get("global_dmg_bonus_milli", 0)) / 10
		var bmod := int(nxt.get("bonus_starter_module_id", 0))
		var extra := ("  ·  解锁起手【%s】" % str(module_map[bmod]["name"])) if (bmod > 0 and module_map.has(bmod)) else ""
		_dmg_desc.text = "下级增益：+%d%% → +%d%%%s" % [cur_bonus, nxt_b, extra]
		_dmg_btn.text = "还差 %d 灵髓" % (cost - essence) if essence < cost else "消耗 %d 灵髓升级" % cost
		_dmg_btn.disabled = (essence < cost)

	var max_grd := int(upgrade_grid_def.get("max_level", 3))
	var g_levels: Array = upgrade_grid_def.get("levels", [])
	_current = snapshot.get("unlocked_cells", [])
	# Raw JSON cell numbers are floats. Array.has requires identical variants.
	_expanded = []
	for cell in (g_levels[grid_lv].unlocked_cells if grid_lv < max_grd else _current):
		_expanded.append(int(cell))
	_grid_map.queue_redraw()
	var cur_cells := _current.size()
	if cur_cells <= 0:
		cur_cells = 9
	_grid_title.text = "阵眼解封扩容  Lv.%d / %d（当前 %d 格）" % [grid_lv, max_grd, cur_cells]
	if grid_lv >= max_grd:
		_grid_desc.text = "8×6 完整 48 格城后大阵已全面解封。"
		_grid_btn.text = "MAXED // 已全面解封"
		_grid_btn.disabled = true
	else:
		var gnxt: Dictionary = g_levels[grid_lv]
		var gcost := int(gnxt.get("cost", 0))
		_grid_desc.text = "%d → %d 格    /    解封需 %d 灵髓\n蓝色加号为新增位置" % [cur_cells, _expanded.size(), gcost]
		_grid_btn.text = "还差 %d 灵髓" % (gcost - essence) if essence < gcost else "消耗 %d 灵髓解封" % gcost
		_grid_btn.disabled = (essence < gcost)

	var active_dive := str(snapshot.get("phase", "HUB")) != "HUB"
	if active_dive:
		_dmg_btn.disabled = true
		_grid_btn.disabled = true
		_dmg_btn.text = "探索进行中 · 撤离后可改装"
		_grid_btn.text = "探索进行中 · 撤离后可解封"
		hub_view.launch.heading = "继续深渊"
		hub_view.launch.caption = "继续第 %d 波探索 · RESUME DIVE" % int(snapshot.get("wave", 1))
	else:
		hub_view.launch.heading = "接入深渊"
		var arm: Dictionary = snapshot.get("armory", {})
		var eq_cnt := 0
		for it in arm.get("stash", []):
			if bool(it.get("equipped", false)):
				eq_cnt += 1
		hub_view.launch.caption = ("已携 %d 件 · 配额 %d/%d · LAUNCH" % [
			eq_cnt, int(arm.get("budget_used", 0)), int(arm.get("budget_max", 3))]) if eq_cnt > 0 else "整备军械库 · ARMORY"
		hub_view.armory.tooltip_text = "深渊军械库 · 配额 %d/%d · 仓存 %d/%d" % [
			int(arm.get("budget_used", 0)), int(arm.get("budget_max", 3)),
			(arm.get("stash", []) as Array).size(), int(arm.get("stash_max", 16))]
	hub_view.launch.accessibility_name = hub_view.launch.heading
	hub_view.launch.accessibility_description = hub_view.launch.caption
	hub_view.launch.queue_redraw()
	_workshop_balance.text = hub_view.currency.text
	hub_view.workshop.caption = "工坊校准 · 刻蚀Lv.%d / 阵眼%d格" % [dmg_lv, cur_cells]
	hub_view.workshop.accessibility_description = hub_view.workshop.caption
	hub_view.workshop.available = (not active_dive) and not (_grid_btn.disabled and _dmg_btn.disabled)
	hub_view.workshop.queue_redraw()
