extends Control
## 《灵纹产线：深渊撤离》深蓝互动(Bluepoch)杂志档案风 × 克莱因蓝版画重构版（1280x720 16:9）
## 左侧 59% 版画巨构长桥战场 + 中央粗野混凝土城门与大型科幻电磁激光巨炮 + 右侧 41% 城门后方档案阵眼蓝图
## 底层 Contracts v2.0.0 仿真、SaveV2 持久化与确定性不变量 100% 保持。

const TICK_DURATION := 0.05

@onready var _safe_margin: MarginContainer = $RootSafeMargin
@onready var _content_host: Control = $RootSafeMargin/ContentHost

var _sim: Variant = null
var _data: Dictionary = {}
var _module_map: Dictionary = {}
var _relic_map: Dictionary = {}
var _wave_map: Dictionary = {}
var _upgrade_dmg_def: Dictionary = {}
var _upgrade_grid_def: Dictionary = {}

var _seq: int = 0
var _last_snapshot: Dictionary = {}
var _last_links: Array = []
var _last_reward_event: Dictionary = {}
var _last_summary_event: Dictionary = {}

var _tick_accum: float = 0.0
var _combat_speed: int = 1
var _selected_bench_id: int = -1
var _selected_grid_cell: int = -1
var _bench_render_key: String = ""
var _toast_timer: float = 0.0
var _home_portal: bool = false
var _tutorial: TutorialOverlay
var _tutorial_paused := false
var _tutorial_step := 0
var _tutorial_replay := false
var _tutorial_pending := false
var _first_combat_elapsed := 0.0
var _prep_explained := false
var _combat_explained := false
var _bench_scroll: ScrollContainer
var _first_relic_card: Button

# UI Views
var _hub_view: HomeScreen
var _title_intro: TitleIntroOverlay
var _transition: TransitionDirector
var _workshop_overlay: HomePanel
var _archive_overlay: ArchivePanel
var _settings_overlay: HomePanel
var _workshop_balance: Label
var _settings_audio: Button
var _settings_speed: Button
var _settings_display: Button
var _battle_view: VBoxContainer
var _reward_overlay: ColorRect
var _summary_overlay: ColorRect
var _help_overlay: ColorRect

# HUB widgets
var _hub_cover_tex: TextureRect
var _hub_agent_tex: TextureRect
var _hub_currency_lbl: Label
var _hub_stats_lbl: Label
var _hub_dmg_title: Label
var _hub_dmg_desc: Label
var _hub_dmg_btn: Button
var _hub_grid_title: Label
var _hub_grid_desc: Label
var _hub_grid_btn: Button

# Battle widgets
var _top_wave_lbl: Label
var _top_hp_lbl: Label
var _top_mult_lbl: Label
var _mute_btn: Button
var _combat_stage: CombatStage
var _telemetry_lbl: RichTextLabel
var _bp_save_btns: Array[Button] = []
var _bp_load_btns: Array[Button] = []
var _grid_board: RuneGridBoard
var _inspector_lbl: Label
var _insure_btn: Button
var _remove_btn: Button
var _bench_box: HBoxContainer
var _bench_hint_lbl: Label
var _start_wave_btn: Button
var _speed_btn: Button
var _extract_btn: Button
var _toast_lbl: Label

# Overlays
var _reward_sub_lbl: Label
var _reward_cards_box: VBoxContainer
var _summary_title_lbl: Label
var _summary_body_lbl: Label
var _summary_hash_lbl: Label

func _ready() -> void:
	theme = ThemeFactory.build_theme()
	_apply_safe_area_margins()
	PlatformAdapter.back_requested.connect(_on_android_back)
	get_tree().set_quit_on_go_back(false)

	_load_ssot_data()
	_build_ui_tree()
	_load_preferences()
	_init_simulation()
	_home_portal = DisplayServer.get_name() != "headless"
	if _home_portal:
		_title_intro.show_title()
	_refresh_all_views()

func _apply_safe_area_margins() -> void:
	var insets := PlatformAdapter.get_safe_area_insets()
	_safe_margin.add_theme_constant_override("margin_top", maxi(6, int(insets.get("top", 0))))
	_safe_margin.add_theme_constant_override("margin_bottom", maxi(6, int(insets.get("bottom", 0))))
	_safe_margin.add_theme_constant_override("margin_left", maxi(8, int(insets.get("left", 0))))
	_safe_margin.add_theme_constant_override("margin_right", maxi(8, int(insets.get("right", 0))))

func _load_ssot_data() -> void:
	_data = {
		"rules": PlatformAdapter.load_json_resource("res://data/rules.json"),
		"currencies": PlatformAdapter.load_json_resource("res://data/currencies.json"),
		"modules": PlatformAdapter.load_json_resource("res://data/modules.json"),
		"relics": PlatformAdapter.load_json_resource("res://data/relics.json"),
		"waves": PlatformAdapter.load_json_resource("res://data/waves.json"),
		"meta_upgrades": PlatformAdapter.load_json_resource("res://data/meta_upgrades.json"),
	}
	for m in _data["modules"].get("modules", []):
		_module_map[int(m["id"])] = m
	for r in _data["relics"].get("relics", []):
		_relic_map[int(r["id"])] = r
	for w in _data["waves"].get("waves", []):
		_wave_map[int(w["wave_index"])] = w
	for u in _data["meta_upgrades"].get("upgrades", []):
		if int(u["id"]) == 500001:
			_upgrade_dmg_def = u
		elif int(u["id"]) == 500002:
			_upgrade_grid_def = u

func _init_simulation() -> void:
	var sim_path := "res://sim/sim_world.gd"
	if not ResourceLoader.exists(sim_path):
		_show_toast("等待 sim/sim_world.gd 加载...", 6.0)
		return
	var sim_script: GDScript = load(sim_path)
	_sim = sim_script.new()
	if _sim.has_method("init_from_data"):
		_sim.init_from_data(_data)

	var saved := PlatformAdapter.load_state_dict()
	if not saved.is_empty() and _sim.has_method("import_save_v1"):
		var res: Dictionary = _sim.import_save_v1(saved)
		if not bool(res.get("ok", true)):
			PlatformAdapter.backup_corrupt_save()
			_show_toast("旧存档校验异常，已备份并重置新档", 3.5)

	_last_snapshot = _sim.get_snapshot()
	_seq = int(_last_snapshot.get("last_seq", 0))
	_last_links = _last_snapshot.get("links", [])
	_last_summary_event = _last_snapshot.get("summary", {})
	if str(_last_snapshot.get("phase", "")) == "REWARD_PICK":
		_last_reward_event = {
			"wave": int(_last_snapshot.get("wave", 1)),
			"module_offers": _last_snapshot.get("pending_offers", []),
			"dropped_relic_templates": _last_snapshot.get("pending_relic_templates", []),
		}

func _next_seq() -> int:
	_seq += 1
	return _seq

func _dispatch_write(cmd_type: String, payload: Dictionary = {}) -> Array:
	if _sim == null:
		return []
	var cmd := {"type": cmd_type, "seq": _next_seq(), "payload": payload}
	var events: Array = _sim.dispatch(cmd)
	_handle_events(events)
	_last_snapshot = _sim.get_snapshot()
	if _last_snapshot.has("links"):
		_last_links = _last_snapshot.get("links", [])
	_refresh_all_views()
	return events

func _dispatch_preview(source_kind: String, instance_id: int, from_cell: int, to_cell: int) -> void:
	if _sim == null:
		return
	var cmd := {
		"type": "CMD_PREVIEW_PLACEMENT",
		"seq": 0,
		"payload": {
			"source_kind": source_kind,
			"instance_id": instance_id,
			"from_cell": from_cell,
			"to_cell": to_cell,
		},
	}
	var events: Array = _sim.dispatch(cmd)
	for evt in events:
		if str(evt.get("type", "")) == "EVT_PREVIEW_RESULT":
			_render_preview_telemetry(evt.get("payload", {}))

func _handle_events(events: Array) -> void:
	for pre_evt in events:
		if str(pre_evt.get("type", "")) == "EVT_PHASE_CHANGED" and str(pre_evt.get("payload", {}).get("to_phase", "")) == "COMBAT":
			_combat_stage.reset_stage()
			break
	_combat_stage.apply_events(events)
	var need_persist := false
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_COMMAND_REJECTED":
				AudioManager.play_sfx("sfx_invalid")
				_show_toast(str(p.get("detail", p.get("code", "操作被拒绝"))), 2.2)
			"EVT_GRID_RECOMPUTED":
				_last_links = p.get("links", [])
			"EVT_BLUEPRINT_SAVED":
				AudioManager.play_sfx("sfx_insure", 1.1)
				if _persist_save():
					_show_toast("蓝图 %d 已归档（%d 件模块）" % [int(p.get("slot", 0)) + 1, int(p.get("module_count", 0))], 1.8)
			"EVT_BLUEPRINT_APPLIED":
				AudioManager.play_sfx("sfx_place", 1.15)
				_selected_bench_id = -1
				_selected_grid_cell = -1
				_bench_render_key = ""
				_grid_board.clear_selection()
				need_persist = true
				_show_toast("已套用蓝图 %d（部署 %d / 跳过 %d）" % [int(p.get("slot", 0)) + 1, int(p.get("placed_count", 0)), int(p.get("skipped_count", 0))], 1.8)
			"EVT_TURRET_FIRED":
				var mid := int(p.get("module_id", 200201))
				if bool(p.get("is_crit", false)):
					AudioManager.play_sfx("sfx_crit", randf_range(0.95, 1.08), -5.0)
				elif mid in [200202, 200205, 200206]:
					AudioManager.play_sfx("sfx_fire_obelisk", randf_range(0.88, 1.08), -7.0)
				else:
					AudioManager.play_sfx("sfx_fire_ballista", randf_range(0.92, 1.15), -9.0)
			"EVT_ENEMY_KILLED":
				AudioManager.play_sfx("sfx_kill", randf_range(0.9, 1.15), -10.0)
			"EVT_WALL_DAMAGED":
				AudioManager.play_sfx("sfx_wall_hit", 1.0, 0.0)
			"EVT_WALL_HEALED":
				AudioManager.play_sfx("sfx_insure", 1.2, -3.0)
			"EVT_RELIC_CRACKED":
				AudioManager.play_sfx("sfx_invalid", 0.8, 1.0)
			"EVT_RELIC_REFINED":
				AudioManager.play_sfx("sfx_refine", 1.05, 0.5)
			"EVT_REWARD_OFFERED":
				_last_reward_event = p.duplicate(true)
			"EVT_RUN_ENDED":
				_last_summary_event = p.duplicate(true)
				if str(p.get("outcome", "")) == "FAILED_VAULT_ONLY":
					AudioManager.play_sfx("sfx_fail", 1.0, 1.0)
				else:
					AudioManager.play_sfx("sfx_extract", 1.0, 1.0)
			"EVT_META_UPGRADED":
				AudioManager.play_sfx("sfx_upgrade", 1.0, 1.0)
				need_persist = true
			"EVT_PHASE_CHANGED":
				var to_p := str(p.get("to_phase", ""))
				if to_p in ["HUB", "PREP", "REWARD_PICK", "RUN_SUMMARY"]:
					need_persist = true
				if to_p == "COMBAT":
					_grid_board.clear_selection()
					_selected_bench_id = -1
					_selected_grid_cell = -1
	if need_persist:
		_persist_save()

func _persist_save() -> bool:
	if _sim != null and _sim.has_method("export_save_v1"):
		var save_dict: Dictionary = _sim.export_save_v1(int(Time.get_unix_time_from_system()))
		var ok := PlatformAdapter.save_state_dict(save_dict)
		if not ok:
			push_error("Failed to persist SaveV2 to storage.")
			_show_toast("⚠ 存档写入失败，请检查存储空间或权限", 4.0)
		return ok
	return false

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if _sim != null and str(_last_snapshot.get("phase", "")) != "COMBAT":
			_persist_save()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false

	if _sim == null or _tutorial_paused or _home_portal:
		return
	if str(_last_snapshot.get("phase", "")) == "COMBAT":
		if _tutorial_pending and not _combat_explained:
			_first_combat_elapsed += delta
		_tick_accum += delta * float(_combat_speed)
		var steps := 0
		while _tick_accum >= TICK_DURATION and steps < 4:
			_tick_accum -= TICK_DURATION
			steps += 1
			_dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
			if _tutorial_paused:
				break
			if str(_last_snapshot.get("phase", "")) != "COMBAT":
				_tick_accum = 0.0
				break
	else:
		_tick_accum = 0.0

# =========================== UI BUILDER (BLUEPOCH EDITORIAL × KLEIN BLUE) ===========================

func _build_ui_tree() -> void:
	_build_hub_view()
	_build_battle_view()
	_build_reward_overlay()
	_build_summary_overlay()
	_build_help_overlay()

	_toast_lbl = Label.new()
	_toast_lbl.visible = false
	_toast_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	_toast_lbl.z_index = 1
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.anchor_left = 0.25
	_toast_lbl.anchor_right = 0.75
	_toast_lbl.anchor_top = 0.08
	_toast_lbl.anchor_bottom = 0.08
	_toast_lbl.offset_bottom = 38
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_toast_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(ThemeFactory.COL_INK, ThemeFactory.COL_KLEIN, 1, 8, 3))
	add_child(_toast_lbl)

	_tutorial = TutorialOverlay.new()
	add_child(_tutorial)
	_tutorial.advance.connect(_advance_tutorial)
	_tutorial.skip.connect(_finish_tutorial)
	_tutorial_pending = DisplayServer.get_name() != "headless" and not TutorialOverlay.seen()
	_transition = TransitionDirector.new()
	add_child(_transition)
	_transition.transition_finished.connect(func() -> void: _check_tutorial(str(_last_snapshot.get("phase", ""))))
	_title_intro = TitleIntroOverlay.new()
	add_child(_title_intro)
	_title_intro.progress_changed.connect(play_home_entrance)
	_title_intro.home_lock_changed.connect(_sync_home_input)
	for overlay in [_workshop_overlay, _archive_overlay, _settings_overlay, _help_overlay, _tutorial, _transition, _title_intro]:
		overlay.visibility_changed.connect(_sync_home_input)

func _tutorial_button() -> Button:
	var btn := Button.new()
	btn.text = "玩法教学"
	btn.custom_minimum_size = Vector2(78, 30)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.style_primary_button(btn, ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, ThemeFactory.COL_KLEIN_DEEP)
	btn.pressed.connect(_replay_tutorial)
	return btn

func _replay_tutorial() -> void:
	_settings_overlay.hide()
	_tutorial_replay = true
	_show_tutorial(1)

func _check_tutorial(phase: String) -> void:
	if not _tutorial_pending or _tutorial.visible or _help_overlay.visible or _transition.is_busy():
		return
	var wave := int(_last_snapshot.get("wave", 0))
	if phase == "PREP" and wave == 1 and not _prep_explained:
		_prep_explained = true
		_show_tutorial(1)
	elif phase == "COMBAT" and wave == 1 and not _combat_explained:
		if _first_combat_elapsed >= 1.0 and not _last_snapshot.get("enemies", []).is_empty():
			_combat_explained = true
			_show_tutorial(4)
	elif phase == "PREP" and wave == 2:
		_show_tutorial(5)

func _show_tutorial(step: int) -> void:
	_tutorial_step = step
	var fighting := str(_last_snapshot.get("phase", "")) == "COMBAT"
	_tutorial_paused = fighting and DisplayServer.get_name() != "headless"
	_combat_stage.set_process(not _tutorial_paused)
	var targets: Array[Control] = []
	var anchor: Control = null
	if _battle_view.visible:
		anchor = _grid_board if step == 4 else _combat_stage
		match step:
			1, 3: targets = [_grid_board]
			2: targets = [_bench_scroll, _grid_board, _telemetry_lbl]
			4: targets = [_combat_stage, _top_hp_lbl, _speed_btn]
			5:
				targets = [_grid_board, _extract_btn]
				if is_instance_valid(_first_relic_card):
					_bench_scroll.scroll_horizontal = 0
					targets.append(_first_relic_card)
				else:
					targets.append(_bench_scroll)
	var action := "下一步"
	if not _tutorial_replay and step == 3:
		action = "开始整备"
	elif not _tutorial_replay and step == 4:
		action = "继续交火"
	elif step == 5:
		action = "继续交火" if fighting else "完成教学"
	_tutorial.present(step, targets, anchor, _grid_board, _data.rules, action)

func _advance_tutorial() -> void:
	if _tutorial_step == 5:
		_finish_tutorial()
	elif _tutorial_replay or _tutorial_step < 3:
		_show_tutorial(_tutorial_step + 1)
	else:
		_close_tutorial()

func _close_tutorial() -> void:
	_tutorial.hide()
	_tutorial_paused = false
	_combat_stage.set_process(true)
	_tutorial_replay = false
	_tutorial_step = 0

func _finish_tutorial() -> void:
	_close_tutorial()
	if _tutorial_pending:
		_tutorial_pending = false
		TutorialOverlay.mark_seen()

func _build_hub_view() -> void:
	_hub_view = HomeScreen.new()
	add_child(_hub_view)
	_hub_cover_tex = _hub_view.cover
	_hub_currency_lbl = _hub_view.currency
	_hub_stats_lbl = _hub_view.stats
	_hub_agent_tex = TextureRect.new()
	_hub_agent_tex.texture = preload("res://assets/art/agent_01_neutral.png")
	_hub_agent_tex.hide()
	_hub_view.add_child(_hub_agent_tex)

	_build_workshop()
	_build_settings()
	_archive_overlay = ArchivePanel.new()
	add_child(_archive_overlay)
	_archive_overlay.reset_confirmed.connect(_reset_archive)
	_hub_view.replay.pressed.connect(_return_to_title)
	_hub_view.tutorial.pressed.connect(_replay_tutorial)
	_hub_view.manual.pressed.connect(func() -> void: TransitionDirector.set_modal_open(_help_overlay, true, null, null, false, true))
	_hub_view.mute.pressed.connect(_on_toggle_mute)
	_hub_view.launch.pressed.connect(_on_start_run_pressed)
	_hub_view.workshop.pressed.connect(_workshop_overlay.present)
	_hub_view.archive.pressed.connect(func() -> void: _archive_overlay.inspect(_last_snapshot))
	_hub_view.settings.pressed.connect(_settings_overlay.present)
	_hub_view.leave.pressed.connect(_save_and_exit)

func play_home_entrance(progress: float = 2.0, preview: bool = false) -> void:
	_hub_view.set_reveal(progress, preview)

func _sync_home_input() -> void:
	var blocked := _workshop_overlay.visible or _archive_overlay.visible or _settings_overlay.visible \
		or _help_overlay.visible or _tutorial.visible or _title_intro.blocks_home() or _transition.is_busy()
	_hub_view.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if blocked else FOCUS_BEHAVIOR_INHERITED
	_hub_view.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if blocked else MOUSE_BEHAVIOR_INHERITED
	$AtmosphereVignette.visible = not (_hub_view.visible or _title_intro.visible)

func _return_to_title() -> void:
	_settings_overlay.hide()
	_title_intro.show_title(true)

func _build_workshop() -> void:
	_workshop_overlay = HomePanel.new("核心改装", "CORE WORKSHOP", 640)
	add_child(_workshop_overlay)
	var panel := _workshop_overlay
	_workshop_balance = panel.label(panel.body, "", 15, HomePanel.BLUE)
	var damage := panel.card(panel.body)
	panel.label(damage, "500001   /   CORE ETCHING", 11, HomePanel.BLUE)
	_hub_dmg_title = panel.label(damage, "", 18, HomePanel.INK)
	_hub_dmg_desc = panel.label(damage, "")
	_hub_dmg_btn = panel.action(damage, "", true)
	_hub_dmg_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500001}))
	var grid := panel.card(panel.body)
	panel.label(grid, "500002   /   GRID EXPANSION", 11, HomePanel.BLUE)
	_hub_grid_title = panel.label(grid, "", 18, HomePanel.INK)
	_hub_grid_desc = panel.label(grid, "")
	_hub_grid_btn = panel.action(grid, "", true)
	_hub_grid_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500002}))

func _reset_archive() -> void:
	if not _archive_overlay.visible or not _hub_view.visible:
		return
	var path := PlatformAdapter.SAVE_PATH
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK:
		_show_toast("清档失败 · 请检查存储权限")
		return
	_archive_overlay.hide()
	_last_reward_event = {}
	_selected_bench_id = -1
	_selected_grid_cell = -1
	_bench_render_key = ""
	_grid_board.clear_selection()
	_combat_stage.reset_stage()
	_init_simulation()
	_refresh_all_views()
	_show_toast("档案已重置 · 雪原终端已重新接入")

func _build_settings() -> void:
	_settings_overlay = HomePanel.new("终端校准", "SYSTEM CONFIG", 540)
	add_child(_settings_overlay)
	var panel := _settings_overlay
	_settings_audio = panel.option("音效与环境音")
	_settings_audio.pressed.connect(_on_toggle_mute)
	_settings_speed = panel.option("默认战斗倍速")
	_settings_speed.pressed.connect(_cycle_speed)
	_settings_display = panel.option("显示模式")
	_settings_display.disabled = OS.has_feature("web")
	_settings_display.pressed.connect(_toggle_fullscreen)
	panel.action(panel.body, "重新演练 5 步玩法教学").pressed.connect(_replay_tutorial)
	panel.action(panel.body, "重播雪原开场动画", true).pressed.connect(_return_to_title)

func _load_preferences() -> void:
	var prefs := TutorialOverlay._preferences()
	AudioManager.set_muted(bool(prefs.get("muted", false)))
	_combat_speed = clampi(int(prefs.get("combat_speed", 1)), 1, 3)
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless" and prefs.has("fullscreen"):
		get_window().mode = Window.MODE_FULLSCREEN if prefs.fullscreen else Window.MODE_WINDOWED
	_sync_preferences()

func _sync_preferences() -> void:
	_mute_btn.text = "已静音" if AudioManager.muted else "音效开"
	_hub_view.mute.text = _mute_btn.text
	_settings_audio.text = "已静音" if AudioManager.muted else "开启"
	_speed_btn.text = "%dx" % _combat_speed
	_settings_speed.text = _speed_btn.text
	_settings_display.text = "全屏" if get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "窗口化"
	if OS.has_feature("web"):
		_settings_display.text = "由浏览器管理"

func _cycle_speed() -> void:
	AudioManager.play_ui_click()
	_combat_speed = _combat_speed % 3 + 1
	TutorialOverlay.merge_preferences({"combat_speed": _combat_speed})
	_sync_preferences()

func _toggle_fullscreen() -> void:
	if OS.has_feature("web"):
		return
	var fullscreen := get_window().mode not in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	TutorialOverlay.merge_preferences({"fullscreen": fullscreen})
	_sync_preferences()

func _save_and_exit() -> void:
	AudioManager.play_ui_close()
	if not _persist_save():
		return
	if OS.has_feature("web"):
		_return_to_title()
		_show_toast("档案已安全归档 · 已返回雪原封面")
	else:
		get_tree().quit()

func _build_battle_view() -> void:
	_battle_view = VBoxContainer.new()
	_battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_view.add_theme_constant_override("separation", 6)
	_battle_view.visible = false
	_content_host.add_child(_battle_view)

	# ==================== 1. EDITORIAL MASTHEAD TOP BAR (42px) ====================
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 1, 5, 2))
	_battle_view.add_child(top_bar)

	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 9)
	top_bar.add_child(hud)

	# Solid Klein-Blue Editorial Stage Stamp
	_top_wave_lbl = Label.new()
	_top_wave_lbl.add_theme_font_size_override("font_size", 14)
	_top_wave_lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_top_wave_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN, ThemeFactory.COL_INK, 0, 1, 5))
	hud.add_child(_top_wave_lbl)

	_top_hp_lbl = Label.new()
	_top_hp_lbl.custom_minimum_size = Vector2(128, 34)
	_top_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_top_hp_lbl.add_theme_font_size_override("font_size", 14)
	_top_hp_lbl.add_theme_color_override("font_color", ThemeFactory.COL_PAPER_CARD)
	_top_hp_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 1, 2))
	hud.add_child(_top_hp_lbl)
	var gauge := Control.new()
	_top_hp_lbl.add_child(gauge)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	gauge.offset_left = 6
	gauge.offset_right = -6
	gauge.offset_top = -10
	gauge.offset_bottom = -4

	_top_mult_lbl = Label.new()
	_top_mult_lbl.add_theme_font_size_override("font_size", 14)
	_top_mult_lbl.add_theme_color_override("font_color", Color("6e5b1c"))
	hud.add_child(_top_mult_lbl)

	# Centered inline telemetry on crisp light archival paper
	_telemetry_lbl = RichTextLabel.new()
	_telemetry_lbl.bbcode_enabled = true
	_telemetry_lbl.fit_content = true
	_telemetry_lbl.scroll_active = false
	_telemetry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_telemetry_lbl.custom_minimum_size = Vector2(280, 0)
	_telemetry_lbl.add_theme_font_size_override("normal_font_size", 14)
	hud.add_child(_telemetry_lbl)

	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.custom_minimum_size = Vector2(46, 28)
	_speed_btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.style_ink_pill(_speed_btn)
	_speed_btn.pressed.connect(_cycle_speed)
	hud.add_child(_speed_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "音效开"
	_mute_btn.custom_minimum_size = Vector2(62, 28)
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_mute_btn.pressed.connect(_on_toggle_mute)
	hud.add_child(_mute_btn)
	hud.add_child(_tutorial_button())

	var hbtn := Button.new()
	hbtn.text = "?"
	hbtn.custom_minimum_size = Vector2(30, 28)
	hbtn.add_theme_font_size_override("font_size", 13)
	hbtn.pressed.connect(func() -> void: TransitionDirector.set_modal_open(_help_overlay, true, null, null, false, true))
	hud.add_child(hbtn)

	# ==================== 2. HERO UNIFIED CROSS-SECTION: BATTLEFIELD (LEFT 59%) + GATE + BEHIND-GATE BLUEPRINT (RIGHT 41%) ====================
	var stage_split := HBoxContainer.new()
	stage_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_split.add_theme_constant_override("separation", 0)
	_battle_view.add_child(stage_split)

	var combat_frame := PanelContainer.new()
	combat_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	combat_frame.size_flags_stretch_ratio = 1.48
	combat_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PAPER, ThemeFactory.COL_INK, 0, 2, 2))
	stage_split.add_child(combat_frame)

	_combat_stage = CombatStage.new()
	_combat_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_stage.configure(_data["waves"], _data["rules"])
	_combat_stage.bind_hud_gauge(gauge)
	combat_frame.add_child(_combat_stage)

	# RIGHT 41%: Behind-Gate Archival Blueprint Folio
	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_stretch_ratio = 1.0
	grid_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PAPER, ThemeFactory.COL_INK, 0, 2, 6))
	stage_split.add_child(grid_panel)

	var grid_vb := VBoxContainer.new()
	grid_vb.add_theme_constant_override("separation", 5)
	grid_panel.add_child(grid_vb)

	# Behind-Gate Blueprint Ribbon Header
	var bp_row := HBoxContainer.new()
	bp_row.add_theme_constant_override("separation", 4)
	grid_vb.add_child(bp_row)

	var bp_tag := Label.new()
	bp_tag.text = "  +  城后蓝图  "
	bp_tag.add_theme_font_size_override("font_size", 12)
	bp_tag.add_theme_color_override("font_color", ThemeFactory.COL_PAPER_CARD)
	bp_tag.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 1, 4))
	bp_row.add_child(bp_tag)

	for slot in range(3):
		var sbtn := Button.new()
		sbtn.text = "存%d" % (slot + 1)
		sbtn.custom_minimum_size = Vector2(38, 25)
		sbtn.add_theme_font_size_override("font_size", 12)
		var slot_idx := slot
		sbtn.pressed.connect(func() -> void: _dispatch_write("CMD_SAVE_BLUEPRINT", {"slot": slot_idx}))
		bp_row.add_child(sbtn)
		_bp_save_btns.append(sbtn)

		var lbtn := Button.new()
		lbtn.text = "空%d" % (slot + 1)
		lbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbtn.custom_minimum_size = Vector2(52, 25)
		lbtn.add_theme_font_size_override("font_size", 12)
		lbtn.pressed.connect(func() -> void: _dispatch_write("CMD_APPLY_BLUEPRINT", {"slot": slot_idx}))
		bp_row.add_child(lbtn)
		_bp_load_btns.append(lbtn)

	_grid_board = RuneGridBoard.new()
	_grid_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_board.configure(_data["modules"], _data["relics"])
	_grid_board.preview_requested.connect(_dispatch_preview)
	_grid_board.preview_cleared.connect(_render_normal_telemetry)
	_grid_board.move_requested.connect(func(fc: int, tc: int) -> void:
		AudioManager.play_sfx("sfx_place")
		_selected_grid_cell = tc
		_selected_bench_id = -1
		_dispatch_write("CMD_MOVE_ITEM", {"from_cell": fc, "to_cell": tc})
	)
	_grid_board.place_requested.connect(func(iid: int, tc: int) -> void:
		AudioManager.play_sfx("sfx_place")
		_selected_bench_id = -1
		_selected_grid_cell = tc
		_dispatch_write("CMD_PLACE_ITEM", {"instance_id": iid, "target_cell": tc})
	)
	_grid_board.remove_requested.connect(func(fc: int) -> void:
		AudioManager.play_sfx("sfx_pick", 0.9)
		_selected_grid_cell = -1
		_selected_bench_id = -1
		_bench_render_key = ""
		_grid_board.clear_selection()
		_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": fc})
	)
	_grid_board.cell_selected.connect(func(c: int) -> void:
		_selected_grid_cell = c
		_selected_bench_id = -1
		AudioManager.play_sfx("sfx_pick", 1.0, -4.0)
		_refresh_inspector_bar()
	)
	grid_vb.add_child(_grid_board)

	# Archival Spec Footnote Strip
	var insp_box := PanelContainer.new()
	insp_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 0, 1, 5))
	grid_vb.add_child(insp_box)
	var insp_row := HBoxContainer.new()
	insp_row.add_theme_constant_override("separation", 6)
	insp_box.add_child(insp_row)

	_inspector_lbl = Label.new()
	_inspector_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_lbl.custom_minimum_size = Vector2(0, 48)
	_inspector_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_inspector_lbl.add_theme_font_size_override("font_size", 12)
	_inspector_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK_SOFT)
	insp_row.add_child(_inspector_lbl)

	_insure_btn = Button.new()
	_insure_btn.text = "上保险锁"
	_insure_btn.visible = false
	_insure_btn.custom_minimum_size = Vector2(80, 32)
	_insure_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_primary_button(_insure_btn, ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_OCHRE, Color("5c4b14"))
	_insure_btn.pressed.connect(func() -> void:
		if _selected_grid_cell >= 0:
			AudioManager.play_sfx("sfx_insure")
			_dispatch_write("CMD_TOGGLE_INSURE", {"cell": _selected_grid_cell})
	)
	insp_row.add_child(_insure_btn)

	_remove_btn = Button.new()
	_remove_btn.text = "卸回"
	_remove_btn.visible = false
	_remove_btn.custom_minimum_size = Vector2(52, 32)
	_remove_btn.add_theme_font_size_override("font_size", 12)
	_remove_btn.pressed.connect(func() -> void:
		if _selected_grid_cell >= 0:
			AudioManager.play_sfx("sfx_pick", 0.9)
			var c := _selected_grid_cell
			_selected_grid_cell = -1
			_grid_board.clear_selection()
			_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": c})
	)
	insp_row.add_child(_remove_btn)

	# ==================== 3. BOTTOM ARCHIVAL COMMAND DOCK ====================
	var bottom_dock := PanelContainer.new()
	bottom_dock.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 1, 6, 2))
	_battle_view.add_child(bottom_dock)

	var dock_hb := HBoxContainer.new()
	dock_hb.add_theme_constant_override("separation", 10)
	bottom_dock.add_child(dock_hb)

	var bench_vb := VBoxContainer.new()
	bench_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_vb.add_theme_constant_override("separation", 3)
	dock_hb.add_child(bench_vb)

	_bench_hint_lbl = Label.new()
	_bench_hint_lbl.add_theme_font_size_override("font_size", 12)
	_bench_hint_lbl.custom_minimum_size.y = 20
	_bench_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bench_vb.add_child(_bench_hint_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 78)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bench_vb.add_child(scroll)
	_bench_scroll = scroll

	_bench_box = HBoxContainer.new()
	_bench_box.add_theme_constant_override("separation", 7)
	_bench_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_bench_box)

	var act_row := HBoxContainer.new()
	act_row.custom_minimum_size = Vector2(360, 0)
	act_row.add_theme_constant_override("separation", 10)
	dock_hb.add_child(act_row)

	_extract_btn = Button.new()
	_extract_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extract_btn.custom_minimum_size = Vector2(150, 74)
	_extract_btn.add_theme_font_size_override("font_size", 14)
	ThemeFactory.style_primary_button(_extract_btn, ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_INK, ThemeFactory.COL_INK)
	_extract_btn.pressed.connect(func() -> void: _dispatch_write("CMD_EXTRACT", {}))
	act_row.add_child(_extract_btn)

	_start_wave_btn = Button.new()
	_start_wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_wave_btn.custom_minimum_size = Vector2(190, 74)
	_start_wave_btn.add_theme_font_size_override("font_size", 17)
	ThemeFactory.style_klein_cta(_start_wave_btn)
	_start_wave_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_place", 0.85)
		_dispatch_write("CMD_START_WAVE", {})
	)
	act_row.add_child(_start_wave_btn)

func _build_reward_overlay() -> void:
	_reward_overlay = ColorRect.new()
	_reward_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(_reward_overlay, Color(0.05, 0.08, 0.16, 0.58))
	_reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_reward_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 20, 7))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var ttl := Label.new()
	ttl.text = "波次肃清    /    W A V E    C L E A R"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 20)
	ttl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	ttl.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN, ThemeFactory.COL_INK, 0, 1, 8))
	vb.add_child(ttl)

	_reward_sub_lbl = Label.new()
	_reward_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_sub_lbl.add_theme_font_size_override("font_size", 14)
	_reward_sub_lbl.add_theme_color_override("font_color", Color("5c4b14"))
	vb.add_child(_reward_sub_lbl)

	_reward_cards_box = VBoxContainer.new()
	_reward_cards_box.add_theme_constant_override("separation", 12)
	vb.add_child(_reward_cards_box)

func _build_summary_overlay() -> void:
	_summary_overlay = ColorRect.new()
	_summary_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(_summary_overlay, Color(0.05, 0.08, 0.16, 0.60))
	_summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_summary_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 24, 7))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	_summary_title_lbl = Label.new()
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title_lbl.add_theme_font_size_override("font_size", 24)
	vb.add_child(_summary_title_lbl)

	_summary_body_lbl = Label.new()
	_summary_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body_lbl.add_theme_font_size_override("font_size", 16)
	_summary_body_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	vb.add_child(_summary_body_lbl)

	_summary_hash_lbl = Label.new()
	_summary_hash_lbl.add_theme_font_size_override("font_size", 11)
	_summary_hash_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	vb.add_child(_summary_hash_lbl)

	var ok_btn := Button.new()
	ok_btn.custom_minimum_size = Vector2(0, 50)
	ok_btn.text = "CONFIRM  //  收拢灵髓返回档案工坊"
	ok_btn.add_theme_font_size_override("font_size", 17)
	ThemeFactory.style_klein_cta(ok_btn)
	ok_btn.pressed.connect(func() -> void:
		if _transition.is_busy():
			return
		AudioManager.play_ui_click()
		_transition.play_return_home(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {}))
	)
	vb.add_child(ok_btn)

func _build_help_overlay() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(_help_overlay, Color(0.05, 0.08, 0.16, 0.60))
	_help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_help_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 22, 7))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "FIELD MANUAL  //  灵纹产线档案手册"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	t.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 1, 8))
	vb.add_child(t)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	var mults: Dictionary = _data["rules"].get("extract_multipliers_milli", {})
	var m1 := float(int(mults.get("1", 700))) / 1000.0
	var m2 := float(int(mults.get("2", 1700))) / 1000.0
	var m3 := float(int(mults.get("3", 3200))) / 1000.0
	var m10 := float(int(mults.get("10", 20000))) / 1000.0
	body.text = "\n\n".join([
		"01 // 城门后方阵眼产线：右侧阵眼网格通过克莱因蓝能量导管向城门电磁巨炮供能。【产源 → 催化/精炼 → 炮台/奇物】呈严格无环传导；悬停拖放即时 0 延迟预览 DPS 与精炼价差（右键快速卸回）。",
		"02 // 16 种差异化实体组件：星跃中继核(跨2格通电)、血祭魔炉(献祭8HP换+35%伤)、破甲蚀刻仪(专克重甲)、暴伤共鸣核、霜纹凝滞仪、猩红熔炉(+2层精炼但加速敌人)、雷链天枢(4链闪电)、寒渊冰棱、诛魔破城弩(斩首最高血)、噬魂重炮(击杀成长)。",
		"03 // 8 种高危文物奇物：易碎琉璃盏(掉血碎裂折半)、贪婪血玉(吞噬四邻炮台-20%伤)、招灾铜铃(敌+18%HP)、青铜镇魂印(开波回6HP)、虚空星核(禁上保险最高5.0x)、双生灵璧(相邻奇物+40%溢价)、龙渊金印(Boss天价重宝)。",
		"04 // 10 波战役与无尽深渊：W1 早撤 %.1fx → W2 %.1fx → W3 %.1fx → W10 %.1fx；过第 10 波可凯旋撤离或直闯无尽深渊 W11+！工坊【阵眼解封】可扩展 3×3 → 5×3 → 7×4 → 8×6，并支持 3 槽一键蓝图。" % [m1, m2, m3, m10],
	])
	vb.add_child(body)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.text = "CLOSE  //  合上档案"
	ThemeFactory.style_klein_cta(close_btn)
	close_btn.pressed.connect(func() -> void: TransitionDirector.set_modal_open(_help_overlay, false, null, null, false, true))
	_help_overlay.set_meta(&"_td_focus", close_btn)
	vb.add_child(close_btn)

# =========================== VIEW REFRESH ===========================

func _refresh_all_views() -> void:
	if _last_snapshot.is_empty():
		return
	var phase := str(_last_snapshot.get("phase", "HUB"))
	var show_home := (phase == "HUB") or _home_portal
	_hub_view.visible = show_home
	AudioManager.set_bgm(_title_intro.hub_bgm() if show_home else "battle")
	$AtmosphereVignette.visible = not show_home and not _title_intro.visible
	$CorridorBackdrop.visible = not show_home
	_battle_view.visible = not show_home
	if show_home:
		TransitionDirector.set_modal_open(_reward_overlay, false, null, null, true)
		TransitionDirector.set_modal_open(_summary_overlay, false, null, null, true)
		_refresh_hub_view()
	else:
		_refresh_battle_view(phase)
		if phase == "REWARD_PICK":
			_refresh_reward_overlay()
		elif phase == "RUN_SUMMARY":
			_refresh_summary_overlay()
		TransitionDirector.set_modal_open(_reward_overlay, phase == "REWARD_PICK")
		TransitionDirector.set_modal_open(_summary_overlay, phase == "RUN_SUMMARY")
		_check_tutorial(phase)

func _refresh_hub_view() -> void:
	var essence := int(_last_snapshot.get("currency_essence", 0))
	var dmg_lv := int(_last_snapshot.get("meta_level", 0))
	var grid_lv := int(_last_snapshot.get("meta_grid_level", 0))
	var stats: Dictionary = _last_snapshot.get("stats", {})
	if stats.is_empty() and _sim != null and _sim.has_method("export_save_v1"):
		stats = _sim.export_save_v1(0).get("meta", {}).get("stats", {})

	_hub_currency_lbl.text = "灵髓储备  %d" % essence
	_hub_stats_lbl.text = "下潜 %d  /  撤离 %d  /  失守 %d  /  最高 W%d  /  归档奇物 %d" % [
		int(stats.get("runs_started", 0)),
		int(stats.get("runs_extracted", 0)),
		int(stats.get("runs_failed", 0)),
		int(stats.get("highest_wave_cleared", 0)),
		int(stats.get("relics_extracted_total", 0)),
	]

	var max_dmg := int(_upgrade_dmg_def.get("max_level", 15))
	var d_levels: Array = _upgrade_dmg_def.get("levels", [])
	var cur_bonus := 0
	if dmg_lv > 0 and dmg_lv <= d_levels.size():
		cur_bonus = int(d_levels[dmg_lv - 1].get("global_dmg_bonus_milli", 0)) / 10
	_hub_dmg_title.text = "灵纹核心刻蚀  Lv.%d / %d（全炮台 +%d%%）" % [dmg_lv, max_dmg, cur_bonus]
	if dmg_lv >= max_dmg:
		_hub_dmg_desc.text = "已达满级刻蚀，所有里程碑起手组件已永久继承。"
		_hub_dmg_btn.text = "MAXED // 已满级"
		_hub_dmg_btn.disabled = true
	else:
		var nxt: Dictionary = d_levels[dmg_lv]
		var cost := int(nxt.get("cost", 0))
		var nxt_b := int(nxt.get("global_dmg_bonus_milli", 0)) / 10
		var bmod := int(nxt.get("bonus_starter_module_id", 0))
		var extra := ("  ·  解锁起手【%s】" % str(_module_map[bmod]["name"])) if (bmod > 0 and _module_map.has(bmod)) else ""
		_hub_dmg_desc.text = "下级增益：+%d%% → +%d%%%s" % [cur_bonus, nxt_b, extra]
		_hub_dmg_btn.text = "消耗 %d 灵髓升级" % cost
		_hub_dmg_btn.disabled = (essence < cost)

	var max_grd := int(_upgrade_grid_def.get("max_level", 3))
	var g_levels: Array = _upgrade_grid_def.get("levels", [])
	var cur_cells := (_last_snapshot.get("unlocked_cells", []) as Array).size()
	if cur_cells <= 0:
		cur_cells = 9
	_hub_grid_title.text = "阵眼解封扩容  Lv.%d / %d（当前 %d 格）" % [grid_lv, max_grd, cur_cells]
	if grid_lv >= max_grd:
		_hub_grid_desc.text = "8×6 完整 48 格城后大阵已全面解封。"
		_hub_grid_btn.text = "MAXED // 已全面解封"
		_hub_grid_btn.disabled = true
	else:
		var gnxt: Dictionary = g_levels[grid_lv]
		var gcost := int(gnxt.get("cost", 0))
		_hub_grid_desc.text = "下级解封：%s（扩展城门后方阵眼蓝图空间）" % str(gnxt.get("label", "扩容"))
		_hub_grid_btn.text = "消耗 %d 灵髓解封" % gcost
		_hub_grid_btn.disabled = (essence < gcost)
	var active_dive := str(_last_snapshot.get("phase", "HUB")) != "HUB"
	if active_dive:
		_hub_dmg_btn.disabled = true
		_hub_grid_btn.disabled = true
		_hub_dmg_btn.text = "探索进行中 · 撤离后可改装"
		_hub_grid_btn.text = "探索进行中 · 撤离后可解封"
		_hub_view.launch.heading = "继续深渊"
		_hub_view.launch.caption = "继续第 %d 波探索 · RESUME DIVE" % int(_last_snapshot.get("wave", 1))
	else:
		_hub_view.launch.heading = "接入深渊"
		_hub_view.launch.caption = "开始游戏 · LAUNCH EXPEDITION"
	_hub_view.launch.queue_redraw()
	_workshop_balance.text = _hub_currency_lbl.text
	_hub_view.workshop.caption = "工坊校准 · 刻蚀Lv.%d / 阵眼%d格" % [dmg_lv, cur_cells]
	_hub_view.workshop.available = (not active_dive) and not (_hub_grid_btn.disabled and _hub_dmg_btn.disabled)
	_hub_view.workshop.queue_redraw()

func _refresh_battle_view(phase: String) -> void:
	var wave := int(_last_snapshot.get("wave", 1))
	var completed := int(_last_snapshot.get("completed_waves", 0))
	var hp := int(_last_snapshot.get("wall_hp", 100))
	var max_hp := int(_last_snapshot.get("wall_max_hp", 100))
	var ext_m := int(_last_snapshot.get("extract_multiplier_milli", 0))
	var nxt_m := int(_last_snapshot.get("next_wave_multiplier_milli", 700))
	var endless := wave > int(_data["rules"].get("campaign_waves", 10))
	var wdef: Dictionary = _wave_map.get(wave, {})
	var wave_name := ("无尽深渊 · 第 %d 层" % wave) if endless else str(wdef.get("name", "第 %d 波" % wave))
	var bg_theme := "vault" if endless else str(wdef.get("bg_theme", "corridor"))

	_top_wave_lbl.text = (" ∞ W%d // 无尽 " % wave) if endless else (" STAGE %02d/10 · %s " % [wave, wave_name])
	_top_hp_lbl.text = "城门  %d / %d" % [maxi(0, hp), max_hp]
	_top_mult_lbl.text = "撤离×%.1f → 下波×%.1f" % [float(ext_m) / 1000.0, float(nxt_m) / 1000.0]

	var is_prep := (phase == "PREP")
	_combat_stage.sync_header(wave, hp, max_hp, phase == "COMBAT", wave_name, bg_theme)
	if phase == "COMBAT":
		_combat_stage.sync_enemies_from_snapshot(_last_snapshot.get("enemies", []))
	_grid_board.set_editable(is_prep)
	_grid_board.update_from_snapshot(_last_snapshot, _last_links)

	var bps: Array = _last_snapshot.get("blueprints", [[], [], []])
	for s in range(3):
		var cnt: int = (bps[s] as Array).size() if s < bps.size() and bps[s] is Array else 0
		_bp_save_btns[s].disabled = not is_prep
		_bp_load_btns[s].disabled = (not is_prep) or (cnt == 0)
		_bp_load_btns[s].text = ("用%d(%d)" % [s + 1, cnt]) if cnt > 0 else ("空%d" % (s + 1))

	_render_normal_telemetry()
	_refresh_inspector_bar()
	_refresh_bench_tray(is_prep)

	_start_wave_btn.disabled = not is_prep
	_start_wave_btn.text = (("挑战无尽 W%d" % wave) if endless else ("DEPLOY // 第 %d 波" % wave)) if is_prep else "COMBAT // 交战中"
	_speed_btn.visible = (phase == "COMBAT")

	var can_extract := is_prep and completed >= 1
	var board_val := int(_last_snapshot.get("total_board_relic_value", 0))
	var est_payout := int((board_val * ext_m) / 1000)
	_extract_btn.disabled = not can_extract
	if can_extract:
		_extract_btn.text = "安全撤离\n+%d 灵髓" % est_payout
	else:
		_extract_btn.text = "过 W1 解锁撤离"

func _render_normal_telemetry() -> void:
	if _last_snapshot.is_empty():
		return
	var dps := float(int(_last_snapshot.get("total_dps_milli", 0))) / 1000.0
	var sdps := float(int(_last_snapshot.get("total_splash_dps_milli", 0))) / 1000.0
	var ref_gain := int(_last_snapshot.get("expected_refine_gain_value", 0))
	var ins_cnt: int = (_last_snapshot.get("insured_instance_ids", []) as Array).size()
	var vault_cap := int(_last_snapshot.get("safe_vault_slots", 2))
	_telemetry_lbl.text = (
		"[color=#0d0f14]DPS %.1f[/color] [color=#1430ff](溅射 %.1f)[/color]  |  "
		+ "[color=#147a6a]下波精炼 +%d[/color]  |  [color=#7d6822]保险 %d/%d[/color]"
	) % [dps, sdps, ref_gain, ins_cnt, vault_cap]

func _render_preview_telemetry(p: Dictionary) -> void:
	if not bool(p.get("valid", false)):
		_grid_board.set_preview_links([])
		_render_normal_telemetry()
		return
	var cur_d := float(int(p.get("current_dps_milli", 0))) / 1000.0
	var pre_d := float(int(p.get("preview_dps_milli", 0))) / 1000.0
	var del_d := float(int(p.get("delta_dps_milli", 0))) / 1000.0
	var cur_r := int(p.get("current_refine_gain", 0))
	var pre_r := int(p.get("preview_refine_gain", 0))
	var del_r := int(p.get("delta_refine_gain", 0))

	var d_col := "#1430ff" if del_d >= 0.0 else "#d12638"
	var d_sym := "▲" if del_d > 0.0 else ("▼" if del_d < 0.0 else "—")
	var r_col := "#147a6a" if del_r >= 0 else "#d12638"
	var r_sym := "▲" if del_r > 0 else ("▼" if del_r < 0 else "—")

	_telemetry_lbl.text = (
		"[color=#1430ff]PREVIEW[/color] [color=#0d0f14]DPS %.1f→%.1f[/color] [color=%s](%+.1f%s)[/color]  |  "
		+ "[color=#0d0f14]精炼 +%d→+%d[/color] [color=%s](%+d%s)[/color]"
	) % [cur_d, pre_d, d_col, del_d, d_sym, cur_r, pre_r, r_col, del_r, r_sym]
	_grid_board.set_preview_links(p.get("preview_links", []))

func _refresh_inspector_bar() -> void:
	var is_prep := (str(_last_snapshot.get("phase", "")) == "PREP")
	_insure_btn.visible = false
	_remove_btn.visible = false

	if _selected_bench_id > 0:
		for b in _last_snapshot.get("bench", []):
			if int(b["instance_id"]) == _selected_bench_id:
				var tid := int(b["template_id"])
				var kind := str(b["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = _relic_map.get(tid, {})
					var st := int(b.get("refine_stacks", 0))
					var crack_tag := " [碎裂·折半]" if bool(b.get("cracked", false)) else ""
					_inspector_lbl.text = "暂存【%s ★%d】%s · %s" % [str(rdef.get("name", "奇物")), st, crack_tag, str(rdef.get("desc", ""))]
				else:
					var desc := str(_module_map.get(tid, {}).get("desc", ""))
					_inspector_lbl.text = "暂存【%s】· %s" % [_item_name(kind, tid), desc]
				return

	if _selected_grid_cell >= 0:
		for g in _last_snapshot.get("grid", []):
			if int(g["cell"]) == _selected_grid_cell:
				var tid := int(g["template_id"])
				var kind := str(g["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = _relic_map.get(tid, {})
					var st := int(g.get("refine_stacks", 0))
					var val := int((int(rdef.get("base_value", 100)) * (1000 + st * int(rdef.get("refine_bonus_per_stack_milli", 600)))) / 1000)
					if bool(g.get("cracked", false)):
						val = int(val / 2)
					var pair_b := int(rdef.get("pair_bonus_milli", 0))
					if pair_b > 0:
						var has_adj_relic := false
						var gx: int = _selected_grid_cell % 8
						var gy: int = int(_selected_grid_cell / 8)
						for og in _last_snapshot.get("grid", []):
							if str(og.get("kind", "")) != "RELIC":
								continue
							var oc := int(og.get("cell", -1))
							if oc == _selected_grid_cell:
								continue
							if absi((oc % 8) - gx) + absi(int(oc / 8) - gy) == 1:
								has_adj_relic = true
								break
						if has_adj_relic:
							val = int((val * (1000 + pair_b)) / 1000)
					var insured := bool(g.get("insured", false))
					var can_ins := bool(rdef.get("insurable", true))
					var tag := "碎裂折半" if bool(g.get("cracked", false)) else ("禁保" if not can_ins else ("已保险" if insured else "未保险"))
					_inspector_lbl.text = "【%s ★%d】估值 %d (%s) · %s" % [str(rdef.get("name", "奇物")), st, val, tag, str(rdef.get("desc", ""))]
					_insure_btn.visible = is_prep and can_ins
					_insure_btn.text = "解保" if insured else "上保险锁"
					_remove_btn.visible = is_prep
				else:
					var mdef: Dictionary = _module_map.get(tid, {})
					var act := "已通电" if bool(g.get("active", false)) else "未通电"
					_inspector_lbl.text = "【%s】(%s) %s" % [str(mdef.get("name", "模块")), act, str(mdef.get("desc", ""))]
					_remove_btn.visible = is_prep
				return

	_inspector_lbl.text = "点选或拖动组件  /  悬停预览收益  /  右键卸回暂存栏" if is_prep else "阵型锁定    /    通电炮台自动交火"

func _drag_bench_card(_pos: Vector2, item: Dictionary, button: Button) -> Variant:
	if button.disabled:
		return null
	var ghost := TextureRect.new()
	ghost.texture = _grid_board.get_icon_for_template(int(item.template_id))
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = Vector2(52, 52)
	ghost.position = Vector2(-26, -26)
	button.set_drag_preview(ghost)
	return {"bench_id": int(item.instance_id)}

func _specimen_stat(m: Dictionary) -> String:
	match m.role:
		"TIER_0_SOURCE":
			if int(m.start_wave_wall_cost) > 0:
				return "献祭%dHP" % int(m.start_wave_wall_cost)
			return "通电%d格" % int(m.power_reach)
		"TIER_1_REFINER":
			return "+%d层" % int(m.refine_stacks_per_wave)
		"TIER_1_CATALYST":
			for key in ["haste", "armor_pen", "crit_dmg", "slow", "dmg_bonus"]:
				var value := int(m.get("aura_%s_milli" % key, 0))
				if value > 0:
					var unit: String = {"haste":"急速", "armor_pen":"穿甲", "crit_dmg":"暴伤", "slow":"减速", "dmg_bonus":"伤"}[key]
					return "%s%d%%" % [unit, value / 10]
		"TIER_2_TURRET":
			if int(m.slow_milli) > 0:
				return "减速%d%%" % (int(m.slow_milli) / 10)
			if int(m.kill_ramp_dmg_milli) > 0:
				return "击杀成长"
			if m.code == "ARC_COIL_SPIRE":
				return "%d链电" % int(m.splash_targets)
			if int(m.splash_targets) > 1:
				return "%d目标" % int(m.splash_targets)
			return "单发%d" % int(m.base_damage)
	return ""

func _card_label(parent: Control, caption: String, pixels: int, ink: Color, paper := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", ink)
	if paper.a > 0.0:
		label.add_theme_stylebox_override("normal", ThemeFactory.make_box(paper, paper, 0, 0, 2))
	return label

func _specimen_card(item: Dictionary, offer: int, selected := false) -> Button:
	var reward := offer >= 0
	var tid := int(item.template_id)
	var relic: bool = item.kind == "RELIC"
	var cracked := bool(item.get("cracked", false))
	var spec: Dictionary = _relic_map[tid] if relic else _module_map[tid]
	var role := "奇物"
	var stripe := ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_OCHRE
	var stat: String
	if relic:
		var bonus := int(item.get("refine_stacks", 0)) * int(spec.refine_bonus_per_stack_milli)
		stat = "碎裂折半" if cracked else "估%d" % (int(spec.base_value) * (1000 + bonus) / 1000)
	else:
		match spec.role:
			"TIER_0_SOURCE":
				role = "产源"
				stripe = ThemeFactory.COL_KLEIN
			"TIER_1_CATALYST":
				role = "催化"
				stripe = ThemeFactory.COL_TEAL
			"TIER_1_REFINER":
				role = "精炼"
				stripe = ThemeFactory.COL_OCHRE
			"TIER_2_TURRET":
				role = "炮台"
				stripe = ThemeFactory.COL_INK
		stat = _specimen_stat(spec)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(650, 94) if reward else Vector2(140, 68)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = str(spec.desc)
	var paper := ThemeFactory.COL_PAPER_CARD
	if relic:
		paper = ThemeFactory.COL_CRIMSON_BG if cracked else ThemeFactory.COL_OCHRE_BG
	var blue := ThemeFactory.COL_KLEIN
	var ink := ThemeFactory.COL_INK
	var tint := ThemeFactory.COL_KLEIN_TINT
	btn.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(tint if selected else paper, blue if selected else ink, 2 if selected else 1, 0, 2))
	btn.add_theme_stylebox_override("hover", ThemeFactory.make_print_box(tint, blue, 2, 0, 3))
	btn.add_theme_stylebox_override("pressed", ThemeFactory.make_box(Color("cbd3ff"), blue, 0, 2, 0))
	btn.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_PAPER, ThemeFactory.COL_LINE_SUBTLE, 0, 1, 0))

	var row := HBoxContainer.new()
	btn.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.add_theme_constant_override("separation", 12 if reward else 5)
	var rule := ColorRect.new()
	rule.color = stripe
	rule.custom_minimum_size.x = 4
	row.add_child(rule)
	var icon := TextureRect.new()
	icon.texture = _grid_board.get_icon_for_template(tid)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * (58 if reward else 40)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 5)
	row.add_child(column)
	var badge_ink := ThemeFactory.COL_GOLD_BRIGHT if stripe == ThemeFactory.COL_OCHRE else stripe
	if reward:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		column.add_child(line)
		ThemeFactory.heading(_card_label(line, spec.name, 17, ink), 17)
		_card_label(line, "  %s  " % role, 12, Color.WHITE, badge_ink)
		_card_label(line, "  %s  " % stat, 12, ink, ThemeFactory.COL_STONE)
		var desc := _card_label(column, str(spec.desc).rsplit("】", true, 1)[-1], 13, ThemeFactory.COL_INK_SOFT)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card_label(row, "0%d   →   " % (offer + 1), 16, blue)
	else:
		ThemeFactory.heading(_card_label(column, spec.name, 14, ink), 14)
		_card_label(column, "%s·%s" % [role, stat], 11, Color.WHITE, badge_ink)
	return btn

func _refresh_bench_tray(is_prep: bool) -> void:
	var bench: Array = _last_snapshot.get("bench", [])
	var key_parts := PackedStringArray([str(is_prep), str(_selected_bench_id)])
	for b in bench:
		key_parts.append("%d:%d:%d:%d" % [int(b["instance_id"]), int(b["template_id"]), int(b.get("refine_stacks", 0)), int(bool(b.get("cracked", false)))])
	var new_key := "|".join(key_parts)
	if new_key == _bench_render_key:
		return
	_bench_render_key = new_key

	_first_relic_card = null
	for child in _bench_box.get_children():
		_bench_box.remove_child(child)
		child.queue_free()

	var unplaced_relics := 0
	for b in bench:
		if str(b.get("kind", "")) == "RELIC":
			unplaced_relics += 1

	if unplaced_relics > 0:
		_bench_hint_lbl.text = "  !   暂存栏  /  %02d      %d 件奇物未上阵    ·    放入阵眼后方可精炼与带出" % [bench.size(), unplaced_relics]
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)
		_bench_hint_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_CRIMSON_BG, ThemeFactory.COL_CRIMSON, 0, 0, 2))
	else:
		_bench_hint_lbl.text = "  暂存栏  /  %02d     +     B E N C H" % bench.size()
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK_SOFT)
		_bench_hint_lbl.remove_theme_stylebox_override("normal")

	if bench.is_empty():
		var empty := Label.new()
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 66
		empty.text = "暂存栏空置 — 过波次奖励或右键阵眼模块将收纳于此"
		empty.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
		empty.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_PAPER, ThemeFactory.COL_LINE_SUBTLE, 0, 1, 4))
		_bench_box.add_child(empty)

	# Keep unplaced loot in view without reordering the simulation bench.
	var ordered := bench.filter(func(item: Dictionary) -> bool: return item.kind == "RELIC")
	ordered.append_array(bench.filter(func(item: Dictionary) -> bool: return item.kind != "RELIC"))
	for b in ordered:
		var iid := int(b["instance_id"])
		var tid := int(b["template_id"])
		var kind := str(b["kind"])
		var btn := _specimen_card(b, -1, iid == _selected_bench_id)
		if kind == "RELIC" and _first_relic_card == null:
			_first_relic_card = btn
		btn.disabled = not is_prep
		if is_prep:
			btn.set_drag_forwarding(_drag_bench_card.bind(b, btn), Callable(), Callable())
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_pick")
			if _selected_bench_id == iid:
				_selected_bench_id = -1
				_grid_board.set_bench_selection(-1, 0, "")
			else:
				_selected_bench_id = iid
				_selected_grid_cell = -1
				_grid_board.set_bench_selection(iid, tid, kind)
			_bench_render_key = ""
			_refresh_bench_tray(is_prep)
			_refresh_inspector_bar()
		)
		_bench_box.add_child(btn)

func _refresh_reward_overlay() -> void:
	for child in _reward_cards_box.get_children():
		child.queue_free()

	var dropped: Array = _last_reward_event.get("dropped_relic_templates", _last_snapshot.get("pending_relic_templates", []))
	var offers: Array = _last_reward_event.get("module_offers", _last_snapshot.get("pending_offers", []))
	var drop_names := PackedStringArray()
	for rid in dropped:
		drop_names.append("【%s】" % _item_name("RELIC", int(rid)))
	_reward_sub_lbl.text = "本波捕获奇物：%s  //  任选 1 件实体组件入库" % ("、".join(drop_names) if not drop_names.is_empty() else "无")

	for i in range(offers.size()):
		var mid := int(offers[i])
		var btn := _specimen_card({"kind": "MODULE", "template_id": mid}, i)
		var offer_idx := i
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_place", 1.1)
			_dispatch_write("CMD_PICK_REWARD", {"offer_index": offer_idx})
		)
		_reward_cards_box.add_child(btn)

func _refresh_summary_overlay() -> void:
	var src: Dictionary = _last_summary_event if not _last_summary_event.is_empty() else _last_snapshot.get("summary", {})
	var out := str(src.get("outcome", "EXTRACTED_EARLY"))
	var cw := int(src.get("completed_waves", 0))
	var mult := float(int(src.get("multiplier_milli", 1000))) / 1000.0
	var raw_sec: Variant = src.get("relics_secured", 0)
	var raw_lost: Variant = src.get("relics_lost", 0)
	var sec: int = (raw_sec as Array).size() if typeof(raw_sec) == TYPE_ARRAY else int(raw_sec)
	var lost: int = (raw_lost as Array).size() if typeof(raw_lost) == TYPE_ARRAY else int(raw_lost)
	var earn := int(src.get("earned_currency", 0))
	var h := str(src.get("state_hash", ""))

	match out:
		"EXTRACTED_FULL":
			_summary_title_lbl.text = "ARCHIVE COMPLETE // 深渊征服凯旋"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN)
		"EXTRACTED_EARLY":
			_summary_title_lbl.text = ("EXTRACTED // 无尽撤离 (W%d)" % cw) if cw >= 10 else "EXTRACTED // 安全撤离"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK)
		_:
			_summary_title_lbl.text = "BREACHED // 城门失守 · 保险箱抢救"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)

	_summary_body_lbl.text = "\n".join([
		"肃清波次：第 %d 波%s" % [cw, "（无尽深渊）" if cw > 10 else ""],
		"结算贪婪倍率：×%.1f" % mult,
		"带出奇物：%d 件   /   深渊遗失：%d 件" % [sec, lost],
		"本局实得灵髓：+%d" % earn,
	])
	_summary_hash_lbl.text = "DETERMINISTIC HASH // %s" % h

func _item_name(kind: String, tid: int) -> String:
	if kind == "RELIC":
		return str(_relic_map.get(tid, {}).get("name", "奇物"))
	return str(_module_map.get(tid, {}).get("name", "模块"))

func _on_start_run_pressed() -> void:
	if _transition.is_busy():
		return
	AudioManager.play_ui_launch()
	var core_uv := _hub_view.stage.get_core_center() / _hub_view.size if _hub_view.size.x > 1.0 and _hub_view.size.y > 1.0 else HomeParallaxStage.CORE
	_transition.play_enter_abyss(func() -> void:
		_home_portal = false
		if str(_last_snapshot.get("phase", "HUB")) != "HUB":
			_refresh_all_views()
			return
		var seed_val := int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system())
		if seed_val <= 0:
			seed_val = 2026121301
		_combat_stage.reset_stage()
		_first_combat_elapsed = 0.0
		_selected_bench_id = -1
		_selected_grid_cell = -1
		_bench_render_key = ""
		_grid_board.clear_selection()
		_dispatch_write("CMD_START_RUN", {"run_seed": seed_val})
	, core_uv)

func _on_toggle_mute() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	if not AudioManager.muted:
		AudioManager.play_ui_click()
	TutorialOverlay.merge_preferences({"muted": AudioManager.muted})
	_sync_preferences()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_android_back()
		get_viewport().set_input_as_handled()

func _on_android_back() -> void:
	if _transition.is_busy():
		return
	if _tutorial.visible:
		AudioManager.play_ui_close()
		_finish_tutorial()
	elif TransitionDirector.is_modal_open(_help_overlay):
		TransitionDirector.set_modal_open(_help_overlay, false, null, null, false, true)
	elif TransitionDirector.is_modal_open(_workshop_overlay):
		_workshop_overlay.dismiss()
	elif TransitionDirector.is_modal_open(_archive_overlay):
		_archive_overlay.dismiss()
	elif TransitionDirector.is_modal_open(_settings_overlay):
		_settings_overlay.dismiss()
	elif str(_last_snapshot.get("phase", "")) == "PREP":
		_selected_bench_id = -1
		_selected_grid_cell = -1
		_bench_render_key = ""
		_grid_board.clear_selection()
		_refresh_bench_tray(true)
		_render_normal_telemetry()
		_refresh_inspector_bar()
		_show_toast("已取消选中", 1.5)

func _show_toast(msg: String, sec: float = 2.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = sec
