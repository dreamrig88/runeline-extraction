extends Control
## 《灵纹产线：深渊撤离》主场景控制器（表现层与交互协调）
## 严格遵循 contracts/ v1.0.0：所有状态变化仅通过 SimWorld.dispatch(cmd) 驱动，绝不内嵌规则逻辑。

const TICK_DURATION := 0.05 # 20 Hz fixed simulation tick

@onready var _safe_margin: MarginContainer = $RootSafeMargin
@onready var _content_host: Control = $RootSafeMargin/ContentHost

var _sim: Variant = null # SimWorld instance (loaded dynamically for strict layer isolation)
var _data: Dictionary = {}
var _module_map: Dictionary = {}
var _relic_map: Dictionary = {}
var _wave_map: Dictionary = {}
var _upgrade_def: Dictionary = {}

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

# UI Views
var _hub_view: VBoxContainer
var _battle_view: VBoxContainer
var _reward_overlay: ColorRect
var _summary_overlay: ColorRect
var _help_overlay: ColorRect

# HUB widgets
var _hub_currency_lbl: Label
var _hub_stats_lbl: Label
var _hub_upgrade_title: Label
var _hub_upgrade_desc: Label
var _hub_upgrade_btn: Button

# Battle widgets
var _top_wave_lbl: Label
var _top_hp_lbl: Label
var _top_mult_lbl: Label
var _mute_btn: Button
var _combat_stage: CombatStage
var _telemetry_panel: PanelContainer
var _telemetry_lbl: RichTextLabel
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

# Reward / Summary widgets
var _reward_sub_lbl: Label
var _reward_cards_box: VBoxContainer
var _summary_title_lbl: Label
var _summary_body_lbl: Label
var _summary_hash_lbl: Label

func _ready() -> void:
	theme = ThemeFactory.build_theme()
	_apply_safe_area_margins()
	PlatformAdapter.back_requested.connect(_on_android_back)

	_load_ssot_data()
	_build_ui_tree()
	_init_simulation()
	_refresh_all_views()

func _apply_safe_area_margins() -> void:
	var insets := PlatformAdapter.get_safe_area_insets()
	_safe_margin.add_theme_constant_override("margin_top", maxi(18, int(insets.get("top", 0)) + 8))
	_safe_margin.add_theme_constant_override("margin_bottom", maxi(16, int(insets.get("bottom", 0)) + 8))
	_safe_margin.add_theme_constant_override("margin_left", maxi(14, int(insets.get("left", 0)) + 8))
	_safe_margin.add_theme_constant_override("margin_right", maxi(14, int(insets.get("right", 0)) + 8))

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
	var upgs: Array = _data["meta_upgrades"].get("upgrades", [])
	if upgs.size() > 0:
		_upgrade_def = upgs[0]

func _init_simulation() -> void:
	var sim_path := "res://sim/sim_world.gd"
	if not ResourceLoader.exists(sim_path):
		_show_toast("等待 sim/sim_world.gd 内核合入...", 8.0)
		return
	var sim_script: GDScript = load(sim_path)
	_sim = sim_script.new()
	if _sim.has_method("init_from_data"):
		_sim.init_from_data(_data)
	elif _sim.has_method("load_default_data"):
		_sim.load_default_data()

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
	var cmd := {
		"type": cmd_type,
		"seq": _next_seq(),
		"payload": payload,
	}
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
	_combat_stage.apply_events(events)
	for evt in events:
		var etype: String = str(evt.get("type", ""))
		var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_COMMAND_REJECTED":
				AudioManager.play_sfx("sfx_invalid")
				_show_toast(str(p.get("detail", p.get("code", "操作被拒绝"))), 2.2)
			"EVT_GRID_RECOMPUTED":
				_last_links = p.get("links", [])
			"EVT_TURRET_FIRED":
				var mid := int(p.get("module_id", 200201))
				if bool(p.get("is_crit", false)):
					AudioManager.play_sfx("sfx_crit", randf_range(0.95, 1.08), -4.0)
				elif mid == 200202:
					AudioManager.play_sfx("sfx_fire_obelisk", randf_range(0.92, 1.05), -6.0)
				else:
					AudioManager.play_sfx("sfx_fire_ballista", randf_range(0.94, 1.12), -8.0)
			"EVT_ENEMY_KILLED":
				AudioManager.play_sfx("sfx_kill", randf_range(0.9, 1.15), -9.0)
			"EVT_WALL_DAMAGED":
				AudioManager.play_sfx("sfx_wall_hit", 1.0, 0.0)
			"EVT_RELIC_REFINED":
				AudioManager.play_sfx("sfx_refine", 1.05, 1.0)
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
				_persist_save()
			"EVT_PHASE_CHANGED":
				var to_p := str(p.get("to_phase", ""))
				if to_p == "HUB":
					_persist_save()
				elif to_p == "COMBAT":
					_combat_stage.reset_stage()
					_grid_board.clear_selection()
					_selected_bench_id = -1
					_selected_grid_cell = -1

func _persist_save() -> void:
	if _sim != null and _sim.has_method("export_save_v1"):
		var save_dict: Dictionary = _sim.export_save_v1(int(Time.get_unix_time_from_system()))
		var ok := PlatformAdapter.save_state_dict(save_dict)
		if not ok:
			push_error("Failed to persist SaveV1 to storage.")
			_show_toast("⚠ 存档写入失败，请检查存储空间或浏览器权限", 4.0)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false

	if _sim == null:
		return
	if str(_last_snapshot.get("phase", "")) == "COMBAT":
		_tick_accum += delta * float(_combat_speed)
		var steps := 0
		while _tick_accum >= TICK_DURATION and steps < 4:
			_tick_accum -= TICK_DURATION
			steps += 1
			_dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
			if str(_last_snapshot.get("phase", "")) != "COMBAT":
				_tick_accum = 0.0
				break
	else:
		_tick_accum = 0.0

# =========================== UI BUILDER ===========================

func _build_ui_tree() -> void:
	_build_hub_view()
	_build_battle_view()
	_build_reward_overlay()
	_build_summary_overlay()
	_build_help_overlay()

	_toast_lbl = Label.new()
	_toast_lbl.visible = false
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.anchor_left = 0.08
	_toast_lbl.anchor_right = 0.92
	_toast_lbl.anchor_top = 0.08
	_toast_lbl.anchor_bottom = 0.13
	_toast_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("2b121c"), ThemeFactory.COL_GOLD_BRIGHT, 10, 2, 8))
	_toast_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	add_child(_toast_lbl)

func _build_hub_view() -> void:
	_hub_view = VBoxContainer.new()
	_hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub_view.add_theme_constant_override("separation", 18)
	_content_host.add_child(_hub_view)

	# Top utility row
	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_theme_constant_override("separation", 10)
	_hub_view.add_child(top_bar)

	var help_btn := Button.new()
	help_btn.text = "规则速览"
	help_btn.custom_minimum_size = Vector2(110, 42)
	help_btn.pressed.connect(func() -> void: _help_overlay.visible = true)
	top_bar.add_child(help_btn)

	# Hero banner
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.11, 0.07, 0.14, 0.90), ThemeFactory.COL_GOLD, 16, 2, 22))
	_hub_view.add_child(hero)
	var hero_vb := VBoxContainer.new()
	hero_vb.add_theme_constant_override("separation", 10)
	hero.add_child(hero_vb)

	var title := Label.new()
	title.text = "灵纹产线：深渊撤离"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	hero_vb.add_child(title)

	var sub := Label.new()
	sub.text = "3×3 黄金阵眼 · 奇物占格精炼 · 贪婪撤离"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	hero_vb.add_child(sub)

	var hook := Label.new()
	hook.text = "“每多精炼一件古玉，都必须亲手拆掉自己的火力链。”"
	hook.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hook.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hook.add_theme_font_size_override("font_size", 17)
	hook.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
	hero_vb.add_child(hook)

	# Currency & stats panel
	var stat_panel := PanelContainer.new()
	_hub_view.add_child(stat_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 8)
	stat_panel.add_child(svb)

	_hub_currency_lbl = Label.new()
	_hub_currency_lbl.text = "灵髓库存：0"
	_hub_currency_lbl.add_theme_font_size_override("font_size", 28)
	_hub_currency_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	svb.add_child(_hub_currency_lbl)

	_hub_stats_lbl = Label.new()
	_hub_stats_lbl.text = "累计下潜：0 | 成功撤离：0 | 翻车：0"
	_hub_stats_lbl.add_theme_font_size_override("font_size", 16)
	_hub_stats_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	svb.add_child(_hub_stats_lbl)

	# Permanent meta upgrade card
	var upg_panel := PanelContainer.new()
	upg_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("191322"), ThemeFactory.COL_GOLD * Color(1, 1, 1, 0.72), 14, 2, 18))
	_hub_view.add_child(upg_panel)
	var uvb := VBoxContainer.new()
	uvb.add_theme_constant_override("separation", 10)
	upg_panel.add_child(uvb)

	_hub_upgrade_title = Label.new()
	_hub_upgrade_title.add_theme_font_size_override("font_size", 24)
	_hub_upgrade_title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	uvb.add_child(_hub_upgrade_title)

	_hub_upgrade_desc = Label.new()
	_hub_upgrade_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_upgrade_desc.add_theme_font_size_override("font_size", 17)
	uvb.add_child(_hub_upgrade_desc)

	_hub_upgrade_btn = Button.new()
	_hub_upgrade_btn.custom_minimum_size = Vector2(0, 62)
	_hub_upgrade_btn.text = "刻蚀升级"
	ThemeFactory.style_primary_button(_hub_upgrade_btn, Color("292136"), ThemeFactory.COL_GOLD)
	_hub_upgrade_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500001}))
	uvb.add_child(_hub_upgrade_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_view.add_child(spacer)

	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(0, 82)
	start_btn.text = "开启深渊下潜 (3波撤离循环)"
	start_btn.add_theme_font_size_override("font_size", 25)
	ThemeFactory.style_primary_button(start_btn, Color("7d1f33"), ThemeFactory.COL_GOLD_BRIGHT)
	start_btn.pressed.connect(_on_start_run_pressed)
	_hub_view.add_child(start_btn)

func _build_battle_view() -> void:
	_battle_view = VBoxContainer.new()
	_battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_view.add_theme_constant_override("separation", 8)
	_battle_view.visible = false
	_content_host.add_child(_battle_view)

	# 1. Top HUD Bar
	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 8)
	_battle_view.add_child(hud)

	_top_wave_lbl = Label.new()
	_top_wave_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_wave_lbl.add_theme_font_size_override("font_size", 18)
	_top_wave_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	hud.add_child(_top_wave_lbl)

	_top_hp_lbl = Label.new()
	_top_hp_lbl.add_theme_font_size_override("font_size", 18)
	_top_hp_lbl.add_theme_color_override("font_color", Color("ff7888"))
	hud.add_child(_top_hp_lbl)

	_top_mult_lbl = Label.new()
	_top_mult_lbl.add_theme_font_size_override("font_size", 17)
	_top_mult_lbl.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
	hud.add_child(_top_mult_lbl)

	_mute_btn = Button.new()
	_mute_btn.text = "音效开"
	_mute_btn.custom_minimum_size = Vector2(76, 36)
	_mute_btn.add_theme_font_size_override("font_size", 15)
	_mute_btn.pressed.connect(_on_toggle_mute)
	hud.add_child(_mute_btn)

	var hbtn := Button.new()
	hbtn.text = "?"
	hbtn.custom_minimum_size = Vector2(40, 36)
	hbtn.pressed.connect(func() -> void: _help_overlay.visible = true)
	hud.add_child(hbtn)

	# 2. Upper Combat Stage
	_combat_stage = CombatStage.new()
	_combat_stage.custom_minimum_size = Vector2(0, 215)
	_combat_stage.configure(_data["waves"], _data["rules"])
	_battle_view.add_child(_combat_stage)

	# 3. Direct & Fast Telemetry / Live Hover Preview Strip
	_telemetry_panel = PanelContainer.new()
	_telemetry_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("16101e"), ThemeFactory.COL_GOLD * Color(1, 1, 1, 0.72), 10, 2, 8))
	_battle_view.add_child(_telemetry_panel)

	_telemetry_lbl = RichTextLabel.new()
	_telemetry_lbl.bbcode_enabled = true
	_telemetry_lbl.fit_content = true
	_telemetry_lbl.scroll_active = false
	_telemetry_lbl.custom_minimum_size = Vector2(0, 48)
	_telemetry_lbl.add_theme_font_size_override("normal_font_size", 16)
	_telemetry_panel.add_child(_telemetry_lbl)

	# 4. 3x3 Golden Tactical Grid Board
	_grid_board = RuneGridBoard.new()
	_grid_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_board.custom_minimum_size = Vector2(0, 405)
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
		_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": fc})
	)
	_grid_board.cell_selected.connect(func(c: int) -> void:
		_selected_grid_cell = c
		_selected_bench_id = -1
		AudioManager.play_sfx("sfx_pick", 1.0, -4.0)
		_refresh_inspector_bar()
	)
	_battle_view.add_child(_grid_board)

	# 5. Selected Item Inspector & Quick Actions (Insure / Remove)
	var insp_panel := PanelContainer.new()
	insp_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("181220"), Color("493b5c"), 10, 1, 8))
	_battle_view.add_child(insp_panel)
	var insp_row := HBoxContainer.new()
	insp_row.add_theme_constant_override("separation", 8)
	insp_panel.add_child(insp_row)

	_inspector_lbl = Label.new()
	_inspector_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_lbl.add_theme_font_size_override("font_size", 15)
	_inspector_lbl.text = "点击或拖拽棋盘/暂存栏物品；悬停可实时预览 DPS 与精炼价差"
	insp_row.add_child(_inspector_lbl)

	_insure_btn = Button.new()
	_insure_btn.text = "保险锁定"
	_insure_btn.visible = false
	_insure_btn.custom_minimum_size = Vector2(112, 46)
	ThemeFactory.style_primary_button(_insure_btn, Color("5c4214"), ThemeFactory.COL_GOLD_BRIGHT)
	_insure_btn.pressed.connect(func() -> void:
		if _selected_grid_cell >= 0:
			AudioManager.play_sfx("sfx_insure")
			_dispatch_write("CMD_TOGGLE_INSURE", {"cell": _selected_grid_cell})
	)
	insp_row.add_child(_insure_btn)

	_remove_btn = Button.new()
	_remove_btn.text = "卸回暂存"
	_remove_btn.visible = false
	_remove_btn.custom_minimum_size = Vector2(96, 46)
	_remove_btn.pressed.connect(func() -> void:
		if _selected_grid_cell >= 0:
			AudioManager.play_sfx("sfx_pick", 0.9)
			var c := _selected_grid_cell
			_selected_grid_cell = -1
			_grid_board.clear_selection()
			_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": c})
	)
	insp_row.add_child(_remove_btn)

	# 6. Bench Tray
	var bench_panel := PanelContainer.new()
	bench_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("130f1a"), Color("463856"), 10, 1, 8))
	_battle_view.add_child(bench_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 6)
	bench_panel.add_child(bvb)

	_bench_hint_lbl = Label.new()
	_bench_hint_lbl.add_theme_font_size_override("font_size", 14)
	_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	bvb.add_child(_bench_hint_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 96)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bvb.add_child(scroll)

	_bench_box = HBoxContainer.new()
	_bench_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_bench_box)

	# 7. Bottom Dual Action Buttons (Dive vs Greedy Extract)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	_battle_view.add_child(act_row)

	_start_wave_btn = Button.new()
	_start_wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_wave_btn.custom_minimum_size = Vector2(0, 68)
	_start_wave_btn.add_theme_font_size_override("font_size", 21)
	ThemeFactory.style_primary_button(_start_wave_btn, Color("872137"), ThemeFactory.COL_GOLD_BRIGHT)
	_start_wave_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_place", 0.85)
		_dispatch_write("CMD_START_WAVE", {})
	)
	act_row.add_child(_start_wave_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.visible = false
	_speed_btn.custom_minimum_size = Vector2(88, 68)
	_speed_btn.pressed.connect(func() -> void:
		_combat_speed = 2 if _combat_speed == 1 else 1
		_speed_btn.text = "%dx" % _combat_speed
	)
	act_row.add_child(_speed_btn)

	_extract_btn = Button.new()
	_extract_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extract_btn.custom_minimum_size = Vector2(0, 68)
	_extract_btn.add_theme_font_size_override("font_size", 19)
	ThemeFactory.style_primary_button(_extract_btn, Color("4f3b16"), ThemeFactory.COL_GOLD_BRIGHT)
	_extract_btn.pressed.connect(func() -> void: _dispatch_write("CMD_EXTRACT", {}))
	act_row.add_child(_extract_btn)

func _build_reward_overlay() -> void:
	_reward_overlay = ColorRect.new()
	_reward_overlay.visible = false
	_reward_overlay.color = Color(0.03, 0.02, 0.05, 0.86)
	_reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_reward_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("16101e"), ThemeFactory.COL_GOLD_BRIGHT, 16, 2, 20))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var ttl := Label.new()
	ttl.text = "波次肃清 · 深渊补给三选一"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 28)
	ttl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	vb.add_child(ttl)

	_reward_sub_lbl = Label.new()
	_reward_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_sub_lbl.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
	vb.add_child(_reward_sub_lbl)

	_reward_cards_box = VBoxContainer.new()
	_reward_cards_box.add_theme_constant_override("separation", 10)
	vb.add_child(_reward_cards_box)

func _build_summary_overlay() -> void:
	_summary_overlay = ColorRect.new()
	_summary_overlay.visible = false
	_summary_overlay.color = Color(0.03, 0.02, 0.05, 0.88)
	_summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_summary_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("17101f"), ThemeFactory.COL_GOLD_BRIGHT, 16, 2, 24))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	_summary_title_lbl = Label.new()
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title_lbl.add_theme_font_size_override("font_size", 32)
	vb.add_child(_summary_title_lbl)

	_summary_body_lbl = Label.new()
	_summary_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body_lbl.add_theme_font_size_override("font_size", 19)
	vb.add_child(_summary_body_lbl)

	_summary_hash_lbl = Label.new()
	_summary_hash_lbl.add_theme_font_size_override("font_size", 13)
	_summary_hash_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	vb.add_child(_summary_hash_lbl)

	var ok_btn := Button.new()
	ok_btn.custom_minimum_size = Vector2(0, 68)
	ok_btn.text = "收拢灵髓 · 返回工坊"
	ok_btn.add_theme_font_size_override("font_size", 22)
	ThemeFactory.style_primary_button(ok_btn, Color("6b1c2f"), ThemeFactory.COL_GOLD_BRIGHT)
	ok_btn.pressed.connect(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {}))
	vb.add_child(ok_btn)

func _build_help_overlay() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.visible = false
	_help_overlay.color = Color(0.02, 0.02, 0.04, 0.86)
	_help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_help_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("181222"), ThemeFactory.COL_GOLD, 16, 2, 22))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "灵纹工坊 · 核心铁律"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	vb.add_child(t)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 17)
	body.text = "\n".join([
		"1. 单向能量拓扑：灵石炉(产源) → 上下左右激活 催化/坩埚 → 激活并增幅相邻炮台。聚灵棱镜(+35%增伤) 与 疾风调谐器(+30%急速+15%暴击) 跨乘区相乘，远强于同区堆叠！",
		"2. 奇物占格精炼：古玉必须摆进 3×3 黄金阵眼才能撤离变现；贴靠通电的【炼金坩埚】过波可逐层精炼（每层 +60%，最高 3 层 2.8x）。但坩埚与古玉零输出，必须忍痛拆火力！",
		"3. 贪婪撤离与保险箱：通关第 1 波可 1.0x 撤离，第 2 波 1.6x，第 3 波满关 2.6x。点击棋盘古玉可标记【保险锁定】(最多2件)，即使翻车也可保底带回 1.0x 精炼估值！",
	])
	vb.add_child(body)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(0, 56)
	close_btn.text = "明白了"
	close_btn.pressed.connect(func() -> void: _help_overlay.visible = false)
	vb.add_child(close_btn)

# =========================== VIEW REFRESH ===========================

func _refresh_all_views() -> void:
	if _last_snapshot.is_empty():
		return
	var phase := str(_last_snapshot.get("phase", "HUB"))
	_hub_view.visible = (phase == "HUB")
	_battle_view.visible = (phase != "HUB")
	_reward_overlay.visible = (phase == "REWARD_PICK")
	_summary_overlay.visible = (phase == "RUN_SUMMARY")

	if phase == "HUB":
		_refresh_hub_view()
	else:
		_refresh_battle_view(phase)
	if phase == "REWARD_PICK":
		_refresh_reward_overlay()
	elif phase == "RUN_SUMMARY":
		_refresh_summary_overlay()

func _refresh_hub_view() -> void:
	var essence := int(_last_snapshot.get("currency_essence", 0))
	var lv := int(_last_snapshot.get("meta_level", 0))
	var max_lv := int(_upgrade_def.get("max_level", 10))
	var levels: Array = _upgrade_def.get("levels", [])

	_hub_currency_lbl.text = "灵髓库存：%d" % essence
	var stats: Dictionary = {}
	if _sim != null and _sim.has_method("export_save_v1"):
		var sv: Dictionary = _sim.export_save_v1(0)
		stats = sv.get("meta", {}).get("stats", {})
	_hub_stats_lbl.text = "累计下潜：%d  |  成功撤离：%d  |  翻车：%d  |  带出古玉：%d" % [
		int(stats.get("runs_started", 0)),
		int(stats.get("runs_extracted", 0)),
		int(stats.get("runs_failed", 0)),
		int(stats.get("relics_extracted_total", 0)),
	]

	var cur_bonus := 0
	if lv > 0 and lv <= levels.size():
		cur_bonus = int(levels[lv - 1].get("global_dmg_bonus_milli", 0)) / 10
	_hub_upgrade_title.text = "灵纹核心刻蚀  Lv.%d / %d  (全炮台 +%d%% 伤害)" % [lv, max_lv, cur_bonus]

	if lv >= max_lv:
		_hub_upgrade_desc.text = "已达 Phase 1 满级刻蚀！所有开局补给模块已累计继承。"
		_hub_upgrade_btn.text = "已满级"
		_hub_upgrade_btn.disabled = true
	else:
		var nxt: Dictionary = levels[lv]
		var cost := int(nxt.get("cost", 0))
		var nxt_bonus := int(nxt.get("global_dmg_bonus_milli", 0)) / 10
		var bmod := int(nxt.get("bonus_starter_module_id", 0))
		var extra := ""
		if bmod > 0 and _module_map.has(bmod):
			extra = "\n★ 节点突破奖励：以后每局开局永久额外自带【%s】！" % str(_module_map[bmod]["name"])
		_hub_upgrade_desc.text = "下级效果：全炮台基础伤害 +%d%% → +%d%%%s" % [cur_bonus, nxt_bonus, extra]
		_hub_upgrade_btn.text = "消耗 %d 灵髓刻蚀升级" % cost
		_hub_upgrade_btn.disabled = (essence < cost)

func _refresh_battle_view(phase: String) -> void:
	var wave := int(_last_snapshot.get("wave", 1))
	var completed := int(_last_snapshot.get("completed_waves", 0))
	var hp := int(_last_snapshot.get("wall_hp", 100))
	var max_hp := int(_last_snapshot.get("wall_max_hp", 100))
	var ext_m := int(_last_snapshot.get("extract_multiplier_milli", 1000))
	var nxt_m := int(_last_snapshot.get("next_wave_multiplier_milli", 1000))
	var wave_name := str(_wave_map.get(wave, {}).get("name", "第 %d 波" % wave))

	_top_wave_lbl.text = "第 %d / 3 波" % wave
	_top_hp_lbl.text = "城墙 %d/%d" % [hp, max_hp]
	_top_mult_lbl.text = "撤离×%.1f / 下波×%.1f" % [float(ext_m) / 1000.0, float(nxt_m) / 1000.0]

	var is_prep := (phase == "PREP")
	_combat_stage.sync_header(wave, hp, max_hp, phase == "COMBAT", wave_name)
	if phase == "COMBAT":
		_combat_stage.sync_enemies_from_snapshot(_last_snapshot.get("enemies", []))
	_grid_board.set_editable(is_prep)
	_grid_board.update_from_snapshot(_last_snapshot, _last_links)

	_render_normal_telemetry()
	_refresh_inspector_bar()
	_refresh_bench_tray(is_prep)

	_start_wave_btn.disabled = not is_prep
	_start_wave_btn.text = ("开启第 %d 波下潜" % wave) if is_prep else "深渊交战中..."
	_speed_btn.visible = (phase == "COMBAT")

	var can_extract := is_prep and completed >= 1
	var board_val := _estimate_current_extract_value()
	_extract_btn.disabled = not can_extract
	if can_extract:
		_extract_btn.text = "立即撤离 (+%d 灵髓)" % board_val
	else:
		_extract_btn.text = "过第1波解锁撤离"

func _estimate_current_extract_value() -> int:
	var completed := int(_last_snapshot.get("completed_waves", 0))
	if completed < 1:
		return 0
	var mult := int(_last_snapshot.get("extract_multiplier_milli", 1000))
	var sum_base := 0
	for item in _last_snapshot.get("grid", []):
		if str(item.get("kind", "")) == "RELIC":
			var rdef: Dictionary = _relic_map.get(int(item.get("template_id", 0)), {})
			var bv := int(rdef.get("base_value", 100))
			var bonus := int(rdef.get("refine_bonus_per_stack_milli", 600))
			var st := int(item.get("refine_stacks", 0))
			sum_base += (bv * (1000 + st * bonus)) / 1000
	return (sum_base * mult) / 1000

func _render_normal_telemetry() -> void:
	if _last_snapshot.is_empty():
		return
	var dps := float(int(_last_snapshot.get("total_dps_milli", 0))) / 1000.0
	var sdps := float(int(_last_snapshot.get("total_splash_dps_milli", 0))) / 1000.0
	var ref_gain := int(_last_snapshot.get("expected_refine_gain_value", 0))
	var ins_cnt: int = (_last_snapshot.get("insured_instance_ids", []) as Array).size()
	var vault_cap := int(_last_snapshot.get("safe_vault_slots", 2))
	_telemetry_lbl.text = (
		"[color=#f5cf78]单目标 DPS: %.1f[/color]  [color=#61c6ff](满溅射 %.1f)[/color]\n"
		+ "[color=#46d893]本波预计精炼增值: +%d 灵髓[/color]  |  [color=#ffd86b]保险锁定: %d / %d[/color]"
	) % [dps, sdps, ref_gain, ins_cnt, vault_cap]

func _render_preview_telemetry(p: Dictionary) -> void:
	if not bool(p.get("valid", false)):
		_render_normal_telemetry()
		return
	var cur_d := float(int(p.get("current_dps_milli", 0))) / 1000.0
	var pre_d := float(int(p.get("preview_dps_milli", 0))) / 1000.0
	var del_d := float(int(p.get("delta_dps_milli", 0))) / 1000.0
	var cur_r := int(p.get("current_refine_gain", 0))
	var pre_r := int(p.get("preview_refine_gain", 0))
	var del_r := int(p.get("delta_refine_gain", 0))

	var d_col := "#46d893" if del_d >= 0.0 else "#ff5c72"
	var d_sym := "▲" if del_d > 0.0 else ("▼" if del_d < 0.0 else "—")
	var r_col := "#46d893" if del_r >= 0 else "#ff5c72"
	var r_sym := "▲" if del_r > 0 else ("▼" if del_r < 0 else "—")

	_telemetry_lbl.text = (
		"[color=#76e5ff]【同帧预览】[/color] DPS: %.1f → %.1f [color=%s](%+.1f %s)[/color]\n"
		+ "本波精炼增值: +%d → +%d [color=%s](%+d %s)[/color]"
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
				var desc := str(_relic_map.get(tid, {}).get("desc", "")) if kind == "RELIC" else str(_module_map.get(tid, {}).get("desc", ""))
				_inspector_lbl.text = "已选暂存【%s】：点击上方任意黄金格放置（悬停看 DPS/精炼变化）\n%s" % [_item_name(kind, tid), desc]
				return

	if _selected_grid_cell >= 0:
		for g in _last_snapshot.get("grid", []):
			if int(g["cell"]) == _selected_grid_cell:
				var tid := int(g["template_id"])
				var kind := str(g["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = _relic_map.get(tid, {})
					var st := int(g.get("refine_stacks", 0))
					var val := (int(rdef.get("base_value", 100)) * (1000 + st * int(rdef.get("refine_bonus_per_stack_milli", 600)))) / 1000
					var insured := bool(g.get("insured", false))
					_inspector_lbl.text = "【%s ★%d】基础估值 %d 灵髓 | %s" % [str(rdef.get("name", "古玉")), st, val, "已保险锁定(翻车保底)" if insured else "未保险(翻车丢失)"]
					_insure_btn.visible = is_prep
					_insure_btn.text = "解除保险" if insured else "上保险锁"
					_remove_btn.visible = is_prep
				else:
					var mdef: Dictionary = _module_map.get(tid, {})
					var act := "已通电" if bool(g.get("active", false)) else "未通电(需相邻产源/催化)"
					_inspector_lbl.text = "【%s】(%s) %s" % [str(mdef.get("name", "模块")), act, str(mdef.get("desc", ""))]
					_remove_btn.visible = is_prep
				return

	_inspector_lbl.text = "拖拽或点选黄金格/暂存栏模块；悬停可 0 延迟预览 DPS 与精炼价差（右键快捷卸回）"

func _refresh_bench_tray(is_prep: bool) -> void:
	var bench: Array = _last_snapshot.get("bench", [])
	var key_parts := PackedStringArray([str(is_prep), str(_selected_bench_id)])
	for b in bench:
		key_parts.append("%d:%d:%d" % [int(b["instance_id"]), int(b["template_id"]), int(b.get("refine_stacks", 0))])
	var new_key := "|".join(key_parts)
	if new_key == _bench_render_key:
		return
	_bench_render_key = new_key

	for child in _bench_box.get_children():
		child.queue_free()
	var unplaced_relics := 0
	for b in bench:
		if str(b.get("kind", "")) == "RELIC":
			unplaced_relics += 1

	if unplaced_relics > 0:
		_bench_hint_lbl.text = "暂存栏 (%d) — ⚠ 有 %d 件古玉留在暂存栏！未放进棋盘无法精炼也无法撤离变现！" % [bench.size(), unplaced_relics]
		_bench_hint_lbl.add_theme_color_override("font_color", Color("ff808f"))
	else:
		_bench_hint_lbl.text = "暂存栏 (%d) — 点选后点击上方 3×3 黄金格摆放或直接互换" % bench.size()
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)

	for b in bench:
		var iid := int(b["instance_id"])
		var tid := int(b["template_id"])
		var kind := str(b["kind"])
		var st := int(b.get("refine_stacks", 0))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(118, 86)
		btn.disabled = not is_prep
		btn.icon = _grid_board.get_icon_for_template(tid)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_font_size_override("font_size", 14)
		btn.text = ("%s★%d" % [_item_name(kind, tid).left(4), st]) if kind == "RELIC" else _item_name(kind, tid)

		var is_sel := (iid == _selected_bench_id)
		var bg := Color("123026") if kind == "RELIC" else Color("1d1628")
		var bd := ThemeFactory.COL_GOLD_BRIGHT if is_sel else (ThemeFactory.COL_JADE if kind == "RELIC" else Color("6e5a85"))
		btn.add_theme_stylebox_override("normal", ThemeFactory.make_box(bg, bd, 10, 3 if is_sel else 2, 6))
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_pick")
			if _selected_bench_id == iid:
				_selected_bench_id = -1
				_grid_board.set_bench_selection(-1, 0, "")
			else:
				_selected_bench_id = iid
				_selected_grid_cell = -1
				_grid_board.set_bench_selection(iid, tid, kind)
			_refresh_bench_tray(is_prep)
			_refresh_inspector_bar()
		)
		_bench_box.add_child(btn)

func _refresh_reward_overlay() -> void:
	for child in _reward_cards_box.get_children():
		child.queue_free()

	var dropped: Array = _last_reward_event.get("dropped_relic_templates", _last_snapshot.get("pending_relic_templates", []))
	var offers: Array = _last_reward_event.get("module_offers", _last_snapshot.get("pending_offers", []))
	_reward_sub_lbl.text = "本波战利品：获得 %d 件【未铭刻古玉】！请选择 1 件战术模块一并带入下波整备：" % dropped.size()

	for i in range(offers.size()):
		var mid := int(offers[i])
		var mdef: Dictionary = _module_map.get(mid, {})
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 96)
		btn.icon = _grid_board.get_icon_for_template(mid)
		btn.expand_icon = false
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "  【%s】\n  %s" % [str(mdef.get("name", "模块")), str(mdef.get("desc", ""))]
		btn.add_theme_font_size_override("font_size", 17)
		ThemeFactory.style_primary_button(btn, Color("20182b"), ThemeFactory.COL_GOLD)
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
			_summary_title_lbl.text = "完美满关 · 鎏金撤离！"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
		"EXTRACTED_EARLY":
			_summary_title_lbl.text = "见好就收 · 安全撤离"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
		_:
			_summary_title_lbl.text = "城墙失守 · 保险箱保底抢救"
			_summary_title_lbl.add_theme_color_override("font_color", Color("ff6e80"))

	_summary_body_lbl.text = "\n".join([
		"通关波次：%d / 3 波" % cw,
		"结算贪婪倍率：×%.1f" % mult,
		"成功带出古玉：%d 件  |  深渊遗失：%d 件" % [sec, lost],
		"本局实得灵髓：+%d" % earn,
	])
	_summary_hash_lbl.text = "确定性校验哈希：%s" % h

func _item_name(kind: String, tid: int) -> String:
	if kind == "RELIC":
		return str(_relic_map.get(tid, {}).get("name", "古玉"))
	return str(_module_map.get(tid, {}).get("name", "模块"))

func _on_start_run_pressed() -> void:
	AudioManager.play_sfx("sfx_place", 0.9)
	var seed_val := int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system())
	if seed_val <= 0:
		seed_val = 2026121301
	_combat_stage.reset_stage()
	_selected_bench_id = -1
	_selected_grid_cell = -1
	_grid_board.clear_selection()
	_dispatch_write("CMD_START_RUN", {"run_seed": seed_val})

func _on_toggle_mute() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	_mute_btn.text = "已静音" if AudioManager.muted else "音效开"

func _on_android_back() -> void:
	if _help_overlay.visible:
		_help_overlay.visible = false
	elif str(_last_snapshot.get("phase", "")) == "PREP":
		_selected_bench_id = -1
		_selected_grid_cell = -1
		_grid_board.clear_selection()
		_refresh_inspector_bar()
		_show_toast("已取消选中（整备期请点击撤离或开始波次）", 1.8)

func _show_toast(msg: String, sec: float = 2.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = sec
