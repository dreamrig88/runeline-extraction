class_name HubCoordinator
extends RefCounted
## Home screen, Workshop, Archive, Settings, and UI preferences coordinator extracted from Main.gd (M1-4).

var hub_view: HomeScreen
var workshop_overlay: HomePanel
var archive_overlay: ArchivePanel
var settings_overlay: HomePanel

var _workshop_balance: Label
var _dmg_title: Label
var _dmg_desc: Label
var _dmg_btn: Button
var _grid_title: Label
var _grid_desc: Label
var _grid_btn: Button
var _settings_audio: Button
var _settings_speed: Button
var _settings_display: Button
var _settings_motion: Button
var reduced_motion := false

func build(parent: Control, cb: Dictionary) -> void:
	hub_view = HomeScreen.new()
	parent.add_child(hub_view)
	_build_workshop(parent, cb["buy_upgrade"] as Callable)
	_build_settings(parent, cb)
	archive_overlay = ArchivePanel.new()
	parent.add_child(archive_overlay)
	archive_overlay.reset_confirmed.connect(cb["reset_archive"] as Callable)

	hub_view.replay.pressed.connect(cb["return_to_title"] as Callable)
	hub_view.tutorial.pressed.connect(cb["replay_tutorial"] as Callable)
	hub_view.manual.pressed.connect(cb["open_help"] as Callable)
	hub_view.mute.pressed.connect(cb["toggle_mute"] as Callable)
	hub_view.launch.pressed.connect(cb["start_run"] as Callable)
	hub_view.workshop.pressed.connect(workshop_overlay.present)
	hub_view.archive.pressed.connect(cb["open_archive"] as Callable)
	hub_view.settings.pressed.connect(settings_overlay.present)
	hub_view.leave.pressed.connect(cb["save_and_exit"] as Callable)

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
	_grid_desc = panel.label(grid, "")
	_grid_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grid_btn = panel.action(grid, "", true)
	_grid_btn.pressed.connect(func() -> void: on_buy_upgrade.call(500002))

func _build_settings(parent: Control, cb: Dictionary) -> void:
	settings_overlay = HomePanel.new("终端校准", "SYSTEM CONFIG", 540)
	parent.add_child(settings_overlay)
	var panel := settings_overlay
	_settings_audio = panel.option("音效与环境音")
	_settings_audio.pressed.connect(cb["toggle_mute"] as Callable)
	_settings_speed = panel.option("默认战斗倍速")
	_settings_speed.pressed.connect(cb["cycle_speed"] as Callable)
	_settings_motion = panel.option("减弱震动与闪光")
	_settings_motion.pressed.connect(func() -> void:
		reduced_motion = not reduced_motion
		TutorialOverlay.merge_preferences({"reduced_motion": reduced_motion})
		cb["sync"].call()
	)
	_settings_display = panel.option("显示模式")
	_settings_display.disabled = OS.has_feature("web")
	_settings_display.pressed.connect(cb["toggle_fullscreen"] as Callable)
	panel.action(panel.body, "重新演练 3 步玩法教学").pressed.connect(cb["replay_tutorial"] as Callable)
	panel.action(panel.body, "重播雪原开场动画", true).pressed.connect(cb["return_to_title"] as Callable)

func load_preferences(window: Window) -> int:
	var prefs := TutorialOverlay._preferences()
	reduced_motion = bool(prefs.get("reduced_motion", false))
	AudioManager.set_muted(bool(prefs.get("muted", false)))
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
		_dmg_btn.text = "消耗 %d 灵髓升级" % cost
		_dmg_btn.disabled = (essence < cost)

	var max_grd := int(upgrade_grid_def.get("max_level", 3))
	var g_levels: Array = upgrade_grid_def.get("levels", [])
	var cur_cells := (snapshot.get("unlocked_cells", []) as Array).size()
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
		_grid_desc.text = "下级解封：%s（扩展城门后方阵眼蓝图空间）" % str(gnxt.get("label", "扩容"))
		_grid_btn.text = "消耗 %d 灵髓解封" % gcost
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
		hub_view.launch.caption = "开始游戏 · LAUNCH EXPEDITION"
	hub_view.launch.queue_redraw()
	_workshop_balance.text = hub_view.currency.text
	hub_view.workshop.caption = "工坊校准 · 刻蚀Lv.%d / 阵眼%d格" % [dmg_lv, cur_cells]
	hub_view.workshop.available = (not active_dive) and not (_grid_btn.disabled and _dmg_btn.disabled)
	hub_view.workshop.queue_redraw()
