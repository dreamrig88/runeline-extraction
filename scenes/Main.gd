extends Control
## 《灵纹产线：深渊撤离》深蓝互动(Bluepoch)杂志档案风 × 克莱因蓝版画重构版（1280x720 16:9）
## 左侧城防战场与右侧阵眼依阶段调整，竖屏上下分区。
## 底层 Contracts v2.2.0 仿真、SaveV3 持久化，兼容旧档。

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
var _toast_timer: float = 0.0
var _pending_load_toast: String = ""
var _last_duck_key: String = ""
var _last_font_scale: float = 1.0
var _home_portal: bool = false
var _tutorial_ctrl: TutorialController
var _overlays: BattleOverlays
var _bench_tray: BenchTrayPanel
var _hub: HubCoordinator
var _pause_modal: BattlePauseModal
var _bench_scroll: ScrollContainer
var _responsive := ResponsiveLayout.new()
var _layout_refs := {}

# UI Views
var _hub_view: HomeScreen
var _stage_overlay: StageSelectOverlay
var _stages_doc: Dictionary = {}
var _title_intro: TitleIntroOverlay
var _transition: TransitionDirector
var _shutter: EditorialShutter
var _op_card: OperationEntryCard
var _workshop_overlay: HomePanel
var _archive_overlay: ArchivePanel
var _settings_overlay: HomePanel
var _battle_view: VBoxContainer
var _reward_overlay: ColorRect
var _summary_overlay: ColorRect
var _help_overlay: ColorRect

# HUB compatibility refs
var _hub_cover_tex: TextureRect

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
var _dock := preload("res://ui/BattleDock.gd").new()
var _overload := preload("res://ui/OverloadRibbon.gd").new()
var _directives := preload("res://ui/DirectiveRail.gd").new()
var _draft_overlay := preload("res://ui/CardDraftOverlay.gd").new()
var _wave_auto_drafted := false
var _inspector_lbl: Label
var _insure_btn: Button
var _remove_btn: Button
var _bench_box: HBoxContainer
var _bench_hint_lbl: Label
var _start_wave_btn: Button
var _speed_btn: Button
var _extract_btn: Button
var _toast_lbl: Label

func _ready() -> void:
	theme = ThemeFactory.build_theme()
	get_viewport().size_changed.connect(_apply_safe_area_margins, CONNECT_DEFERRED)
	PlatformAdapter.back_requested.connect(_on_android_back)
	get_tree().set_quit_on_go_back(false)

	_load_ssot_data()
	_build_ui_tree()
	_apply_safe_area_margins()
	_load_preferences()
	_init_simulation()
	_home_portal = DisplayServer.get_name() != "headless"
	if _home_portal and not _hub.skip_intro:
		_title_intro.show_title()
	else:
		_title_intro.hide()
		_flush_pending_toast()
	_refresh_all_views()

func _exit_tree() -> void:
	AudioManager.stop_all(false)

func _apply_safe_area_margins() -> void:
	var insets := PlatformAdapter.get_safe_area_insets()
	_responsive.apply(insets, get_viewport_rect().size)
	if _pause_modal != null:
		_pause_modal.set_viewport_metrics(get_viewport_rect().size, insets)

func _load_ssot_data() -> void:
	_data = {
		"rules": PlatformAdapter.load_json_resource("res://data/rules.json"), "currencies": PlatformAdapter.load_json_resource("res://data/currencies.json"),
		"modules": PlatformAdapter.load_json_resource("res://data/modules.json"), "relics": PlatformAdapter.load_json_resource("res://data/relics.json"),
		"waves": PlatformAdapter.load_json_resource("res://data/waves.json"), "meta_upgrades": PlatformAdapter.load_json_resource("res://data/meta_upgrades.json"),
		"cards": PlatformAdapter.load_json_resource("res://data/cards.json"), "loadout": PlatformAdapter.load_json_resource("res://data/loadout.json"),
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

	_grid_board.bind_world(_sim)
	_pending_load_toast = BattlePauseModal.load_save_into_sim(_sim)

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

func _dispatch_write(cmd_type: String, payload: Dictionary = {}, remember_placement := true) -> Array:
	if _sim == null:
		return []
	var cmd := {"type": cmd_type, "seq": _next_seq(), "payload": payload}
	var events: Array = _sim.dispatch(cmd)
	if remember_placement and _last_snapshot.get("phase") == "PREP" and not _tutorial_ctrl.pending:
		_dock.remember(cmd_type, payload, _last_snapshot.grid, events)
	_handle_events(events, cmd_type)
	_last_snapshot = _sim.get_snapshot()
	if _last_snapshot.has("links"):
		_last_links = _last_snapshot.get("links", [])
	_refresh_all_views()
	return events

func _dispatch_preview(source_kind: String, instance_id: int, from_cell: int, to_cell: int, render := true) -> Dictionary:
	if _sim == null:
		return {}
	var cmd := {"type": "CMD_PREVIEW_PLACEMENT", "seq": 0, "payload": {"source_kind": source_kind,
		"instance_id": instance_id, "from_cell": from_cell, "to_cell": to_cell}}
	var events: Array = _sim.dispatch(cmd)
	for evt in events:
		if str(evt.get("type", "")) == "EVT_PREVIEW_RESULT":
			if render:
				_render_preview_telemetry(evt.get("payload", {}))
			return evt.get("payload", {})
	return {}

func _handle_events(events: Array, cmd_type: String = "") -> void:
	for pre_evt in events:
		if str(pre_evt.get("type", "")) == "EVT_PHASE_CHANGED" and str(pre_evt.get("payload", {}).get("to_phase", "")) == "COMBAT":
			_combat_stage.reset_stage()
			break
	_combat_stage.apply_events(events)
	_grid_board.notify_sim_events(events)
	_directives.handle_sim_events(events)
	_draft_overlay.handle_sim_events(events)
	var need_persist := _hub.handle_sim_events(events)
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		AudioManager.play_battle_event(etype, p)
		match etype:
			"EVT_COMMAND_REJECTED":
				AudioManager.play_sfx("sfx_invalid")
				var cmsg := _directives.handle_rejection(p)
				if cmsg.is_empty():
					cmsg = _hub.handle_rejection(p)
				if not cmsg.is_empty():
					_show_toast(cmsg, 2.2)
				elif not _overload.handle_rejection(p):
					_show_toast(str(p.get("detail", p.get("code", "操作被拒绝"))), 2.2)
			"EVT_GRID_RECOMPUTED":
				_last_links = p.get("links", [])
				BattlePauseModal.play_event_sfx(etype, cmd_type, p)
			"EVT_BLUEPRINT_SAVED":
				AudioManager.play_sfx("sfx_insure", 1.1)
				if _persist_save():
					_show_toast("蓝图 %d 已归档（%d 件模块）" % [int(p.get("slot", 0)) + 1, int(p.get("module_count", 0))], 1.8)
			"EVT_BLUEPRINT_APPLIED":
				AudioManager.play_sfx("sfx_place", 1.15)
				_selected_bench_id = -1; _selected_grid_cell = -1; _bench_tray.invalidate(); _grid_board.clear_selection()
				need_persist = true
				_show_toast("已套用蓝图 %d（部署 %d / 跳过 %d）" % [int(p.get("slot", 0)) + 1, int(p.get("placed_count", 0)), int(p.get("skipped_count", 0))], 1.8)
			"EVT_REWARD_OFFERED":
				_last_reward_event = p.duplicate(true)
			"EVT_RUN_ENDED":
				_last_summary_event = p.duplicate(true)
				if p.combat.extraction or p.outcome == "FAILED_VAULT_ONLY":
					_overlays.show_receipt(p, _hub.reduced_motion, _grid_board.get_icon_for_template)
			"EVT_META_UPGRADED":
				AudioManager.play_sfx("sfx_upgrade", 1.0, 1.0)
				need_persist = true
			"EVT_PHASE_CHANGED":
				BattlePauseModal.play_event_sfx(etype, cmd_type, p)
				var to_p := str(p.get("to_phase", ""))
				if to_p in ["HUB", "PREP", "REWARD_PICK", "RUN_SUMMARY"]:
					need_persist = true; _wave_auto_drafted = false
				if to_p == "COMBAT":
					_wave_auto_drafted = false; _grid_board.clear_selection(); _selected_bench_id = -1; _selected_grid_cell = -1
	if need_persist:
		_persist_save()

func _persist_save() -> bool:
	if _sim != null and _sim.has_method("export_save_v3"):
		var save_dict: Dictionary = _sim.export_save_v3(int(Time.get_unix_time_from_system()))
		var ok := PlatformAdapter.save_state_dict(save_dict)
		if not ok:
			push_error("Failed to persist SaveV3 to storage.")
			_show_toast("⚠ 存档写入失败，请检查存储空间或权限", 4.0)
		return ok
	return false

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if _sim != null:
			_persist_save()
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _hub != null and _hub.auto_pause_blur \
				and not _home_portal and str(_last_snapshot.get("phase", "")) == "COMBAT" \
				and not _title_intro.visible and not _is_battle_blocked():
			_open_pause()

func _is_battle_blocked() -> bool:
	return _transition.is_busy() or (_shutter != null and _shutter.is_busy()) or _tutorial_ctrl.is_visible() or TransitionDirector.is_modal_open(_help_overlay) \
		or _hub.workshop_overlay.visible or _hub.archive_overlay.visible or _hub.settings_overlay.visible \
		or _hub.armory_overlay.visible or (_pause_modal != null and _pause_modal.is_open())

func _open_pause() -> void:
	if _pause_modal == null or _pause_modal.is_open():
		return
	_persist_save()
	_pause_modal.open_pause(_last_snapshot, _combat_speed)

func _on_pause_action(action: String) -> void:
	match action:
		"settings": _settings_overlay.present()
		"manual":
			var ret := bool(_last_snapshot.get("extraction_active", false))
			_overlays.open_help((1 if ret else _combat_speed) if _last_snapshot.get("phase") == "COMBAT" else 0, ret)
		"tutorial":
			_pause_modal.close_pause(true)
			_tutorial_ctrl.replay()
		"return_home":
			_pause_modal.hide_instant()
			_persist_save()
			_home_portal = true
			_refresh_all_views()

func _sync_battle_freeze() -> void:
	var frozen := _help_overlay.visible or (_pause_modal != null and _pause_modal.visible)
	_battle_view.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	if frozen:
		_grid_board._pointer.cancel()
		_directives.cancel_aim()
	_sync_bgm_duck()

func _sync_bgm_duck() -> void:
	var d := BattlePauseModal.compute_bgm_duck(_pause_modal != null and _pause_modal.is_open(),
		TransitionDirector.is_modal_open(_help_overlay), _home_portal, _directives.is_bullet_time_active(),
		bool(_last_snapshot.get("draft_open", false)), str(_last_snapshot.get("phase", "")))
	if str(d["key"]) != _last_duck_key:
		_last_duck_key = str(d["key"])
		AudioManager.set_bgm_duck(float(d["db"]), float(d["hz"]))

func _flush_pending_toast() -> void:
	if not _pending_load_toast.is_empty():
		_show_toast(_pending_load_toast, 3.8)
		_pending_load_toast = ""

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false
	_sync_bgm_duck()
	if _sim == null or _tutorial_ctrl.paused or _home_portal or _help_overlay.visible \
			or (_pause_modal != null and _pause_modal.visible) or _transition.is_busy():
		return
	if str(_last_snapshot.get("phase", "")) == "COMBAT":
		_tutorial_ctrl.tick_combat(delta)
		_directives.step_aim(delta)
		if CardDraftOverlay.should_auto_open(_last_snapshot, _wave_auto_drafted):
			_wave_auto_drafted = true
			_dispatch_write("CMD_DRAFT_OPEN", {})
			return
		if bool(_last_snapshot.get("draft_open", false)):
			return
		var rate := _directives.aim_time_scale() if _directives.is_bullet_time_active() else (1.0 if _last_snapshot.extraction_active else float(_combat_speed))
		_tick_accum += delta * rate
		var steps := 0
		while _tick_accum >= TICK_DURATION and steps < 4:
			_tick_accum -= TICK_DURATION
			steps += 1
			_dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
			if _tutorial_ctrl.paused:
				break
			if str(_last_snapshot.get("phase", "")) != "COMBAT":
				_tick_accum = 0.0
				break
	else:
		_tick_accum = 0.0

# =========================== UI BUILDER (BLUEPOCH EDITORIAL × KLEIN BLUE) ===========================

func _build_ui_tree() -> void:
	_tutorial_ctrl = TutorialController.new()
	_build_hub_view()
	_build_battle_view()
	_bench_tray = BenchTrayPanel.new()
	_bench_tray.configure(_bench_box, _bench_hint_lbl, _grid_board, _module_map, _relic_map)
	_overlays = BattleOverlays.new()
	_overlays.build(self, _data["rules"], func() -> void:
		if _transition.is_busy():
			return
		AudioManager.play_ui_click()
		_transition.play_return_home(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {}))
	)
	_overlays.reward_view.set_fly_target_provider(func() -> Vector2:
		return (_overlays.reward_view.get_global_transform_with_canvas().affine_inverse() * _bench_scroll.get_global_rect().get_center()) \
			if _bench_scroll.is_visible_in_tree() else Vector2(_overlays.reward_view.size.x * 0.34, _overlays.reward_view.size.y - 44.0)
	)
	_reward_overlay = _overlays.reward_overlay; _summary_overlay = _overlays.summary_overlay; _help_overlay = _overlays.help_overlay
	_pause_modal = BattlePauseModal.new()
	add_child(_pause_modal)
	move_child(_pause_modal, _settings_overlay.get_index())
	_pause_modal.action_requested.connect(_on_pause_action)
	_pause_modal.visibility_changed.connect(_sync_battle_freeze)
	_help_overlay.visibility_changed.connect(_sync_battle_freeze)

	_toast_lbl = BattlePauseModal.build_toast_label()
	add_child(_toast_lbl)
	_draft_overlay.configure(_data["cards"], _data["rules"], _directives, func(cmd: String, p: Dictionary) -> void: _dispatch_write(cmd, p))
	add_child(_draft_overlay)

	add_child(_tutorial_ctrl.overlay)
	_transition = TransitionDirector.new()
	add_child(_transition)
	_shutter = EditorialShutter.new()
	add_child(_shutter)
	_op_card = OperationEntryCard.new()
	add_child(_op_card)
	var check_guide := func() -> void: _tutorial_ctrl.check_phase(str(_last_snapshot.get("phase", "")))
	_transition.stage_guide.connect(check_guide)
	_transition.transition_finished.connect(check_guide)
	_tutorial_ctrl.configure({
		"previous_hash": func() -> String: return _sim.compute_state_hash(false, true),
		"start_btn": _start_wave_btn, "deploy": func() -> void: _start_wave_btn.pressed.emit(),
		"move": func(a: int, b: int) -> void: _dispatch_write("CMD_MOVE_ITEM", {"from_cell": a, "to_cell": b}, false),
		"battle_view": _battle_view, "combat_stage": _combat_stage, "grid_board": _grid_board,
		"bench_scroll": _bench_scroll, "telemetry_lbl": _telemetry_lbl, "top_hp_lbl": _top_hp_lbl,
		"speed_btn": _speed_btn, "extract_btn": _extract_btn, "help_overlay": _help_overlay,
		"transition": _transition, "settings_overlay": _settings_overlay, "rules": _data.rules,
	}, func() -> Dictionary: return _last_snapshot, func() -> Button: return _bench_tray.first_relic_card)
	_title_intro = TitleIntroOverlay.new()
	add_child(_title_intro)
	_title_intro.progress_changed.connect(play_home_entrance)
	_title_intro.home_lock_changed.connect(_sync_home_input)
	_hub_view.encore.pressed.connect(_title_intro.replay_entrance)
	_stage_overlay = StageSelectOverlay.new()
	_stages_doc = StageHubWidget.load_json_safe("res://data/stages.json")
	_stage_overlay.configure(_module_map, _stages_doc)
	_stage_overlay.stage_deploy_requested.connect(func(sid: int) -> void: _stage_overlay.dismiss(); _on_start_run_pressed(sid))
	_stage_overlay.armory_requested.connect(func(sid: int) -> void:
		_shutter.play_shutter(func() -> void: _stage_overlay.dismiss(); _hub.open_armory(sid), "ARMORY // PRE-DIVE", TechChrome.GOLD, _hub.reduced_motion))
	add_child(_stage_overlay)
	_hub_view.stages_btn.pressed.connect(func() -> void:
		_shutter.play_shutter(func() -> void: _stage_overlay.open(_last_snapshot, 0), "CAMPAIGN // 01—10", TechChrome.BLUE, _hub.reduced_motion))
	_hub_view.endless_btn.pressed.connect(_on_start_run_pressed.bind(99))
	_layout_refs.merge({"safe_margin": _safe_margin, "hub_view": _hub_view, "title_intro": _title_intro,
		"overlays": _overlays, "toast_lbl": _toast_lbl, "home_panels": [_workshop_overlay, _archive_overlay, _settings_overlay, _hub.armory_overlay, _draft_overlay, _stage_overlay]}, true)
	_responsive.configure(_layout_refs)
	for overlay in [_workshop_overlay, _archive_overlay, _settings_overlay, _hub.armory_overlay, _stage_overlay, _help_overlay, _tutorial_ctrl.overlay, _transition, _title_intro]:
		overlay.visibility_changed.connect(_sync_home_input)

func _build_hub_view() -> void:
	_hub = HubCoordinator.new()
	_hub.build(self, {
		"buy_upgrade": func(uid: int) -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": uid}),
		"dispatch": func(cmd: String, p: Dictionary) -> Array: return _dispatch_write(cmd, p),
		"toast": _show_toast, "modules": _module_map, "cards": _data["cards"],
		"reset_archive": _reset_archive, "return_to_title": _return_to_title,
		"replay_tutorial": func() -> void: _tutorial_ctrl.replay(), "open_help": func() -> void: _overlays.open_help(),
		"toggle_mute": _on_toggle_mute, "sync": _sync_preferences, "start_run": _on_start_run_pressed,
		"open_archive": func() -> void: _archive_overlay.inspect(_last_snapshot),
		"save_and_exit": _save_and_exit, "cycle_speed": _cycle_speed, "toggle_fullscreen": _toggle_fullscreen,
	})
	_hub_view = _hub.hub_view
	_hub_cover_tex = _hub_view.cover
	_workshop_overlay = _hub.workshop_overlay
	_archive_overlay = _hub.archive_overlay
	_archive_overlay.relic_map = _relic_map
	_archive_overlay.module_map = _module_map
	_archive_overlay.blueprint_imported.connect(_on_blueprint_imported)
	_hub.save_imported.connect(_on_save_imported)
	_settings_overlay = _hub.settings_overlay
	_settings_overlay.visibility_changed.connect(func() -> void:
		if not _settings_overlay.visible: _sync_preferences()
	)

func _on_blueprint_imported(slot: int, layout: Array) -> void:
	if _sim == null or slot < 0 or slot >= _sim.blueprints.size():
		return
	if str(_last_snapshot.get("phase", "")) != "HUB":
		_show_toast("请先返回主页再导入蓝图槽位", 2.4); return
	var clean := BattlePauseModal.sanitize_blueprint(layout, _module_map)
	_sim.blueprints[slot] = clean
	if _persist_save():
		_last_snapshot = _sim.get_snapshot()
		if _archive_overlay.visible: _archive_overlay.inspect(_last_snapshot)
		_show_toast("蓝图槽位 %d 已导入（%d 件模块）" % [slot + 1, clean.size()], 2.2)

func _on_save_imported(_data_dict: Dictionary) -> void:
	_pending_load_toast = "存档已导入并重载"
	_selected_bench_id = -1; _selected_grid_cell = -1; _bench_tray.invalidate()
	_grid_board.clear_selection(); _grid_board._juice.reset(); _combat_stage.reset_stage(); _tutorial_ctrl.reset_run()
	_init_simulation()
	_refresh_all_views()
	_flush_pending_toast()

func play_home_entrance(progress: float = 2.0, preview: bool = false) -> void:
	_hub_view.stage_frozen = _title_intro.is_film_active()
	_hub_view.set_reveal(progress, preview)

func _sync_home_input() -> void:
	var blocked := _workshop_overlay.visible or _archive_overlay.visible or _settings_overlay.visible or _hub.armory_overlay.visible \
		or (_stage_overlay != null and _stage_overlay.visible) or _help_overlay.visible or _tutorial_ctrl.is_visible() or _title_intro.blocks_home() or _transition.is_busy()
	_hub_view.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if blocked else FOCUS_BEHAVIOR_INHERITED
	_hub_view.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if blocked else MOUSE_BEHAVIOR_INHERITED
	$AtmosphereVignette.visible = not (_hub_view.visible or _title_intro.visible)
	if _hub_view.visible and not _title_intro.blocks_home():
		_flush_pending_toast()

func _return_to_title() -> void:
	_settings_overlay.hide()
	_title_intro.show_title(true)

func _reset_archive() -> void:
	if not _archive_overlay.visible or not _hub_view.visible:
		return
	var clr := PlatformAdapter.clear_all_save_artifacts()
	if not bool(clr.get("ok", false)):
		_show_toast("清档失败 · 请检查存储权限")
		return
	_archive_overlay.clear_collection()
	_archive_overlay.hide()
	_last_reward_event = {}
	_selected_bench_id = -1; _selected_grid_cell = -1; _bench_tray.invalidate()
	_grid_board.clear_selection(); _grid_board._juice.reset(); _combat_stage.reset_stage(); _tutorial_ctrl.reset_run()
	_init_simulation()
	_refresh_all_views()
	_show_toast("档案已重置 · 雪原终端已重新接入")

func _load_preferences() -> void:
	_combat_speed = _hub.load_preferences(get_window())
	_sync_preferences()

func _sync_preferences() -> void:
	_hub.sync_preferences(_mute_btn, _speed_btn, _combat_speed, get_window())
	TransitionDirector.global_reduced_motion = _hub.reduced_motion
	_transition.reduced_motion = _hub.reduced_motion
	_directives.reduced_motion = _hub.reduced_motion
	_grid_board.reduced_motion = _hub.reduced_motion
	_title_intro.reduced_motion = _hub.reduced_motion
	_hub_view.reduced_motion = _hub.reduced_motion
	if _stage_overlay != null:
		_stage_overlay.reduced_motion = _hub.reduced_motion
	_draft_overlay.reduced_motion = _hub.reduced_motion
	_overlays.set_reduced_motion(_hub.reduced_motion)
	_hub_view.encore.visible = not _hub.reduced_motion
	if not is_equal_approx(_last_font_scale, _hub.font_scale):
		_last_font_scale = _hub.font_scale
		theme.default_font_size = int(roundf(15.0 * _hub.font_scale))
	_grid_board.set_meta(&"colorblind_assist", _hub.colorblind_assist)
	if not _last_snapshot.is_empty() and str(_last_snapshot.get("phase", "")) != "HUB":
		_refresh_inspector_bar()
	if _last_snapshot.get("phase") == "COMBAT":
		_combat_stage.set_presentation(1 if _last_snapshot.extraction_active else _combat_speed, _hub.reduced_motion)
		_overload.sync(_last_snapshot, _combat_speed)

func _cycle_speed(step: int = 1) -> void:
	AudioManager.play_ui_click()
	_combat_speed = posmod(_combat_speed - 1 + step, 3) + 1
	TutorialOverlay.merge_preferences({"combat_speed": _combat_speed})
	_sync_preferences()

func _toggle_fullscreen() -> void:
	_hub.toggle_fullscreen(get_window())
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

	var tut_btn := _tutorial_ctrl.make_button()
	var top := BattlePauseModal.build_top_hud(_battle_view, tut_btn, _cycle_speed, _on_toggle_mute, func() -> void:
		var returning := bool(_last_snapshot.extraction_active)
		_overlays.open_help((1 if returning else _combat_speed) if _last_snapshot.phase == "COMBAT" else 0, returning)
	)
	_top_wave_lbl = top["top_wave"]; _top_hp_lbl = top["top_hp"]; _top_mult_lbl = top["top_mult"]
	_telemetry_lbl = top["telemetry"]; _speed_btn = top["speed_btn"]; _mute_btn = top["mute_btn"]
	var hud_stack: VBoxContainer = top["hud_stack"]; var hud: HBoxContainer = top["hud_row1"]
	var hud_row2: HBoxContainer = top["hud_row2"]; var hud_row3: HBoxContainer = top["hud_row3"]
	var hbtn: Button = top["help_btn"]; var gauge: Control = top["gauge"]
	var stage_split := BoxContainer.new()
	stage_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_split.add_theme_constant_override("separation", 0)
	_battle_view.add_child(stage_split)

	var combat_frame := PanelContainer.new()
	combat_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL; combat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	combat_frame.size_flags_stretch_ratio = 1.48; TechChrome.style_panel(combat_frame, "dark", 6.0, Vector2(3, 3))
	stage_split.add_child(combat_frame)
	_combat_stage = CombatStage.new()
	_combat_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _combat_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_stage.configure(_data["waves"], _data["rules"]); _combat_stage.bind_hud_gauge(gauge)
	combat_frame.add_child(_combat_stage)

	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_stretch_ratio = 1.0; TechChrome.style_panel(grid_panel, "light", 8.0, Vector2(7, 6))
	stage_split.add_child(grid_panel)
	var grid_vb := VBoxContainer.new(); grid_vb.add_theme_constant_override("separation", 5); grid_panel.add_child(grid_vb)
	var bp_row := HBoxContainer.new(); bp_row.add_theme_constant_override("separation", 4); grid_vb.add_child(bp_row)
	_overload.configure(bp_row, _data.rules)
	var bp_tag := Label.new(); bp_tag.text = "  +  城后蓝图  "; bp_tag.add_theme_font_size_override("font_size", 12)
	bp_tag.add_theme_color_override("font_color", ThemeFactory.COL_PAPER_CARD)
	bp_tag.add_theme_stylebox_override("normal", TechChrome.make_chamfer("dark", 6.0, Vector2(8, 3), Color("38b6ff")))
	bp_row.add_child(bp_tag)

	var bp := BattlePauseModal.build_blueprint_btns(bp_row,
		func(slot_idx: int) -> void: _dispatch_write("CMD_SAVE_BLUEPRINT", {"slot": slot_idx}),
		func(slot_idx: int) -> void: _dispatch_write("CMD_APPLY_BLUEPRINT", {"slot": slot_idx}))
	_bp_save_btns = bp["save_btns"]; _bp_load_btns = bp["load_btns"]

	_grid_board = RuneGridBoard.new()
	_grid_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _grid_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_board.configure(_data["modules"], _data["relics"])
	_grid_board.overload_requested.connect(func(cell: int) -> void: _dispatch_write("CMD_TRIGGER_OVERLOAD", {"cell": cell}))
	_grid_board.branch_preview.connect(_combat_stage.preview_branch)
	_grid_board.preview_requested.connect(_dispatch_preview)
	_grid_board.preview_query = _dispatch_preview.bind(false)
	_grid_board.preview_cleared.connect(_render_normal_telemetry)
	_grid_board.move_requested.connect(func(fc: int, tc: int) -> void:
		_selected_grid_cell = tc; _selected_bench_id = -1; _dispatch_write("CMD_MOVE_ITEM", {"from_cell": fc, "to_cell": tc}))
	_grid_board.place_requested.connect(func(iid: int, tc: int) -> void:
		_selected_bench_id = -1; _selected_grid_cell = tc; _dispatch_write("CMD_PLACE_ITEM", {"instance_id": iid, "target_cell": tc}))
	_grid_board.remove_requested.connect(func(fc: int) -> void:
		_selected_grid_cell = -1; _selected_bench_id = -1; _bench_tray.invalidate(); _grid_board.clear_selection()
		_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": fc}))
	_grid_board.cell_selected.connect(func(c: int) -> void:
		_selected_grid_cell = c; _selected_bench_id = -1; AudioManager.play_sfx("sfx_pick", 1.0, -4.0); _refresh_inspector_bar())
	grid_vb.add_child(_grid_board)

	var insp := BattlePauseModal.build_inspector_strip(grid_vb,
		func() -> void:
			if _selected_grid_cell >= 0: _dispatch_write("CMD_TOGGLE_INSURE", {"cell": _selected_grid_cell}),
		func() -> void:
			if _selected_grid_cell >= 0:
				var c := _selected_grid_cell; _selected_grid_cell = -1; _grid_board.clear_selection()
				_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": c}))
	var insp_box: PanelContainer = insp["box"]
	_inspector_lbl = insp["lbl"]; _insure_btn = insp["insure_btn"]; _remove_btn = insp["remove_btn"]

	_battle_view.add_child(_dock)
	_directives.configure(_data["cards"], _data["rules"], _data["modules"], _grid_board, _combat_stage, _overload)
	_directives.card_played.connect(func(p: Dictionary) -> void: _dispatch_write("CMD_PLAY_CARD", p))
	_directives.draft_requested.connect(func() -> void: _dispatch_write("CMD_DRAFT_OPEN", {}))
	_dock.build(_overload, _directives, _speed_btn)
	_bench_hint_lbl = _dock.hint
	_bench_scroll = _dock.scroll
	_bench_box = _dock.bench
	_extract_btn = _dock.extract
	_start_wave_btn = _dock.launch
	_extract_btn.pressed.connect(func() -> void: _dispatch_write("CMD_EXTRACT"))
	_start_wave_btn.pressed.connect(func() -> void: _dispatch_write("CMD_START_WAVE"))
	_dock.undo_requested.connect(func(commands: Array) -> void:
		_selected_bench_id = -1
		_selected_grid_cell = -1
		_grid_board.clear_selection()
		for action in commands:
			_dispatch_write(action[0], action[1])
		_show_toast("已撤销上次布阵", 1.1)
	)
	_layout_refs = {"battle_view": _battle_view, "hud_stack": hud_stack, "hud_row1": hud, "hud_row2": hud_row2,
		"hud_row3": hud_row3, "top_wave": _top_wave_lbl, "top_hp": _top_hp_lbl, "top_mult": _top_mult_lbl,
		"telemetry": _telemetry_lbl, "speed_btn": _speed_btn, "mute_btn": _mute_btn, "tut_btn": tut_btn, "help_btn": hbtn,
		"stage_split": stage_split, "combat_frame": combat_frame, "grid_panel": grid_panel, "bp_tag": bp_tag,
		"bp_save_btns": _bp_save_btns, "bp_load_btns": _bp_load_btns, "grid_board": _grid_board, "inspector_lbl": _inspector_lbl,
		"insure_btn": _insure_btn, "remove_btn": _remove_btn, "dock": _dock, "dock_box": _dock.prep, "act_row": _dock.actions, "inspector": insp_box,
		"bench_scroll": _bench_scroll, "extract_btn": _extract_btn, "start_wave_btn": _start_wave_btn}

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
		if _pause_modal != null:
			_pause_modal.hide_instant()
		_overlays.hide_battle_modals_instant()
		_draft_overlay.hide_instant()
		_hub.refresh(_last_snapshot, _sim, _upgrade_dmg_def, _upgrade_grid_def, _module_map)
		_hub_view.refresh_campaign(_last_snapshot, _stages_doc)
	else:
		_refresh_battle_view(phase)
		var icon_fn := func(tid: int) -> Texture2D: return _grid_board.get_icon_for_template(tid)
		if phase == "REWARD_PICK":
			_overlays.refresh_reward(_last_reward_event, _last_snapshot, _module_map, _relic_map, icon_fn, func(offer_idx: int) -> void:
				_dispatch_write("CMD_PICK_REWARD", {"offer_index": offer_idx})
			)
		elif phase == "RUN_SUMMARY":
			_overlays.refresh_summary(_last_summary_event, _last_snapshot, _module_map, _relic_map, icon_fn)
		TransitionDirector.set_modal_open(_reward_overlay, phase == "REWARD_PICK")
		TransitionDirector.set_modal_open(_summary_overlay, phase == "RUN_SUMMARY")
		_tutorial_ctrl.check_phase(phase)
	_sync_bgm_duck()

func _refresh_battle_view(phase: String) -> void:
	if phase in ["PREP", "REWARD_PICK"]:
		_last_snapshot["forecast"] = _sim.build_forecast()
	_overload.sync(_last_snapshot, _combat_speed)
	_combat_stage.set_presentation(1 if _last_snapshot.extraction_active else _combat_speed, _hub.reduced_motion)
	_combat_stage.sync_links(_last_links, _last_snapshot)
	var h := BattleInspector.refresh_battle_header(
		_top_wave_lbl, _top_hp_lbl, _top_mult_lbl, _start_wave_btn, _speed_btn, _extract_btn,
		_bp_save_btns, _bp_load_btns, _last_snapshot, _wave_map, _data["rules"])
	var is_prep: bool = bool(h["is_prep"])
	_combat_stage.sync_header(int(h["wave"]), int(h["hp"]), int(h["max_hp"]), phase == "COMBAT", str(h["wave_name"]), str(h["bg_theme"]))
	if phase == "COMBAT":
		_combat_stage.sync_enemies_from_snapshot(_last_snapshot.get("enemies", []))
	_grid_board.set_editable(is_prep)
	_grid_board.update_from_snapshot(_last_snapshot, _last_links)
	_directives.sync(_last_snapshot)
	_draft_overlay.sync(_last_snapshot)
	_dock.sync(_last_snapshot)
	_responsive.set_combat(phase == "COMBAT", bool(_last_snapshot.get("cards_unlocked", false)))
	_render_normal_telemetry()
	_refresh_inspector_bar()
	if phase != "COMBAT":
		_refresh_bench_tray(is_prep)

func _render_normal_telemetry() -> void:
	BattleInspector.render_normal_telemetry(_telemetry_lbl, _last_snapshot)

func _render_preview_telemetry(p: Dictionary) -> void:
	BattleInspector.render_preview_telemetry(_telemetry_lbl, _grid_board, _last_snapshot, p)

func _refresh_inspector_bar() -> void:
	BattleInspector.refresh_inspector(_inspector_lbl, _insure_btn, _remove_btn, _last_snapshot, _selected_bench_id, _selected_grid_cell, _module_map, _relic_map)
	if _hub != null:
		if _hub.colorblind_assist and not _top_mult_lbl.text.begins_with("◈"):
			_top_mult_lbl.text = "◈ " + _top_mult_lbl.text
		elif not _hub.colorblind_assist and _top_mult_lbl.text.begins_with("◈ "):
			_top_mult_lbl.text = _top_mult_lbl.text.substr(2)
		_inspector_lbl.add_theme_font_size_override("font_size", 13 if _hub.colorblind_assist else 12)

func _refresh_bench_tray(is_prep: bool) -> void:
	_bench_tray.refresh(_last_snapshot.get("bench", []), is_prep, _selected_bench_id, func(iid: int, tid: int, kind: String) -> void:
		AudioManager.play_sfx("sfx_pick")
		if _selected_bench_id == iid:
			_selected_bench_id = -1
			_grid_board.set_bench_selection(-1, 0, "")
		else:
			_selected_bench_id = iid
			_selected_grid_cell = -1
			_grid_board.set_bench_selection(iid, tid, kind)
		_bench_tray.invalidate()
		_refresh_bench_tray(is_prep)
		_refresh_inspector_bar()
	)

func _on_start_run_pressed(stage_id := 0) -> void:
	if _transition.is_busy():
		return
	var can_dive := str(_last_snapshot.get("phase", "HUB")) in ["HUB", "PREP", "COMBAT", "REWARD_PICK"]
	if can_dive and not _hub.reduced_motion and _transition.try_dive(_enter_run.bind(stage_id), [_layout_refs.combat_frame, _layout_refs.grid_panel, _dock]):
		_hub_view.retract_controls()
		return
	AudioManager.play_ui_launch()
	var core_uv := _hub_view.stage.get_core_center() / _hub_view.size if _hub_view.size.x > 1.0 and _hub_view.size.y > 1.0 else HomeParallaxStage.CORE
	_transition.play_enter_abyss(_enter_run.bind(stage_id), core_uv)

func _enter_run(stage_id := 0) -> void:
	_home_portal = false
	if _hub_view.visible and _op_card != null:
		_op_card.dismiss_instant()
	if str(_last_snapshot.get("phase", "HUB")) != "HUB":
		_refresh_all_views()
		return
	var seed_val := int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system())
	if seed_val <= 0:
		seed_val = 2026121301
	_combat_stage.reset_stage(); _grid_board._juice.reset(); _tutorial_ctrl.reset_run()
	_selected_bench_id = -1; _selected_grid_cell = -1; _bench_tray.invalidate(); _grid_board.clear_selection()
	var payload := {"run_seed": seed_val}
	if stage_id > 0:
		payload["stage_id"] = stage_id
	_dispatch_write("CMD_START_RUN", payload)
	if _op_card != null and stage_id > 0 and not _tutorial_ctrl.is_visible():
		var st := StageHubWidget.find_stage(_stages_doc, stage_id)
		_op_card.show_operation(str(st.get("code", "S%02d" % stage_id)), str(st.get("name", "雾蚀外廊")),
			int(st.get("wave_count", 3)), bool(st.get("boss_stage", false)), stage_id == 99, _hub.reduced_motion)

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
		return
	var phase := str(_last_snapshot.get("phase", "HUB"))
	var modal_blk := TransitionDirector.is_modal_open(_help_overlay) or _tutorial_ctrl.is_visible() or (_stage_overlay != null and _stage_overlay.visible) \
		or _hub.workshop_overlay.visible or _hub.archive_overlay.visible or _hub.settings_overlay.visible or _hub.armory_overlay.visible
	var handled := BattlePauseModal.handle_hotkey(event, {
		"viewport": get_viewport(), "phase": phase, "home_visible": _hub_view.visible,
		"title_visible": _title_intro.visible, "transition_busy": _transition.is_busy(),
		"pause_open": _pause_modal != null and _pause_modal.is_open(),
		"blocked_by_overlay": modal_blk, "draft_open": bool(_last_snapshot.get("draft_open", false)),
		"summary_open": TransitionDirector.is_modal_open(_summary_overlay), "directives_aiming": _directives.is_aiming(),
		"prep_undo_visible": _dock.undo.visible,
		"on_toggle_pause": func() -> void:
			if _pause_modal.is_open(): _pause_modal.close_pause()
			else: _open_pause(),
		"on_toggle_mute": _on_toggle_mute, "on_toggle_fullscreen": _toggle_fullscreen,
		"on_open_manual": func() -> void:
			var ret := bool(_last_snapshot.get("extraction_active", false))
			_overlays.open_help((1 if ret else _combat_speed) if phase == "COMBAT" and not _home_portal else 0, ret),
		"on_cycle_speed": _cycle_speed, "on_start_wave": func() -> void: _dispatch_write("CMD_START_WAVE"),
		"on_undo_prep": func() -> void: _dock._restore(),
		"on_confirm_summary": func() -> void: _transition.play_return_home(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {})),
	})
	if handled:
		get_viewport().set_input_as_handled()

func _on_android_back() -> void:
	if _transition.is_busy():
		return
	if _tutorial_ctrl.is_visible():
		AudioManager.play_ui_close(); _tutorial_ctrl.finish()
	elif TransitionDirector.is_modal_open(_help_overlay):
		TransitionDirector.set_modal_open(_help_overlay, false, null, null, false, true)
	elif _stage_overlay != null and _stage_overlay.is_open():
		_stage_overlay.dismiss()
	elif _hub.handle_back() or _draft_overlay.handle_back():
		return
	elif _directives.is_aiming():
		AudioManager.play_ui_close(); _directives.cancel_aim()
	elif _pause_modal != null and _pause_modal.is_open():
		_pause_modal.close_pause()
	elif not _home_portal and str(_last_snapshot.get("phase", "")) == "PREP" and (_selected_bench_id >= 0 or _selected_grid_cell >= 0):
		_selected_bench_id = -1; _selected_grid_cell = -1; _bench_tray.invalidate(); _grid_board.clear_selection()
		_refresh_bench_tray(true); _render_normal_telemetry(); _refresh_inspector_bar(); _show_toast("已取消选中", 1.5)
	elif not _home_portal and str(_last_snapshot.get("phase", "")) in ["PREP", "COMBAT"] and not _title_intro.visible:
		_open_pause()

func _show_toast(msg: String, sec: float = 2.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = sec
