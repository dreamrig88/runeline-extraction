extends Control
## 《灵纹产线：深渊撤离》Phase 2A 主场景控制器
## 严格遵循 Contracts v2.0.0：16 模块 / 8 奇物 / 10 波+无尽深渊 / 3x3→8x6 扩容 / 3 槽蓝图 / ComfyUI 厚涂试点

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

# UI Views
var _hub_view: VBoxContainer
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

	_load_ssot_data()
	_build_ui_tree()
	_init_simulation()
	_refresh_all_views()

func _apply_safe_area_margins() -> void:
	var insets := PlatformAdapter.get_safe_area_insets()
	_safe_margin.add_theme_constant_override("margin_top", maxi(14, int(insets.get("top", 0)) + 6))
	_safe_margin.add_theme_constant_override("margin_bottom", maxi(12, int(insets.get("bottom", 0)) + 6))
	_safe_margin.add_theme_constant_override("margin_left", maxi(12, int(insets.get("left", 0)) + 6))
	_safe_margin.add_theme_constant_override("margin_right", maxi(12, int(insets.get("right", 0)) + 6))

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
		_show_toast("等待 sim/sim_world.gd v2.0 合入...", 6.0)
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
	# Reset combat stage BEFORE applying batch so wave-start heal/sacrifice FX are preserved!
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
					_show_toast("蓝图 %d 已保存（%d 件模块）" % [int(p.get("slot", 0)) + 1, int(p.get("module_count", 0))], 1.8)
			"EVT_BLUEPRINT_APPLIED":
				AudioManager.play_sfx("sfx_place", 1.15)
				_selected_bench_id = -1
				_selected_grid_cell = -1
				_bench_render_key = ""
				_grid_board.clear_selection()
				need_persist = true
				_show_toast("已套用蓝图 %d（已摆 %d，跳过 %d）" % [int(p.get("slot", 0)) + 1, int(p.get("placed_count", 0)), int(p.get("skipped_count", 0))], 1.8)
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
	_toast_lbl.anchor_left = 0.06
	_toast_lbl.anchor_right = 0.94
	_toast_lbl.anchor_top = 0.06
	_toast_lbl.anchor_bottom = 0.11
	_toast_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("2b121c"), ThemeFactory.COL_GOLD_BRIGHT, 10, 2, 8))
	_toast_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	add_child(_toast_lbl)

func _build_hub_view() -> void:
	_hub_view = VBoxContainer.new()
	_hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub_view.add_theme_constant_override("separation", 12)
	_content_host.add_child(_hub_view)

	# Hero banner with ComfyUI painterly cover + Chief Artificer Agent portrait
	var hero := PanelContainer.new()
	hero.custom_minimum_size = Vector2(0, 270)
	hero.clip_contents = true
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.09, 0.06, 0.12, 0.92), ThemeFactory.COL_GOLD, 14, 2, 0))
	_hub_view.add_child(hero)

	var hero_stack := Control.new()
	hero_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.add_child(hero_stack)

	_hub_cover_tex = TextureRect.new()
	_hub_cover_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub_cover_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hub_cover_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hub_cover_tex.modulate = Color(0.55, 0.50, 0.62, 0.85)
	if ResourceLoader.exists("res://assets/art/cover_workshop.png"):
		_hub_cover_tex.texture = load("res://assets/art/cover_workshop.png")
	hero_stack.add_child(_hub_cover_tex)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.03, 0.08, 0.52)
	hero_stack.add_child(shade)

	var hero_row := HBoxContainer.new()
	hero_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_row.add_theme_constant_override("separation", 14)
	var hero_pad := MarginContainer.new()
	hero_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_pad.add_theme_constant_override("margin_left", 16)
	hero_pad.add_theme_constant_override("margin_right", 16)
	hero_pad.add_theme_constant_override("margin_top", 14)
	hero_pad.add_theme_constant_override("margin_bottom", 14)
	hero_stack.add_child(hero_pad)
	hero_pad.add_child(hero_row)

	# ComfyUI Agent Portrait Frame
	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(180, 232)
	port_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("120d18"), ThemeFactory.COL_GOLD_BRIGHT, 12, 2, 3))
	hero_row.add_child(port_frame)

	_hub_agent_tex = TextureRect.new()
	_hub_agent_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hub_agent_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/art/agent_01_neutral.png"):
		_hub_agent_tex.texture = load("res://assets/art/agent_01_neutral.png")
	port_frame.add_child(_hub_agent_tex)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 8)
	hero_row.add_child(title_vb)

	var title := Label.new()
	title.text = "灵纹产线：深渊撤离"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	title_vb.add_child(title)

	var sub := Label.new()
	sub.text = "Phase 2A · 16模块 × 8奇物 × 10波无尽"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", ThemeFactory.COL_CYAN)
	title_vb.add_child(sub)

	var quote := Label.new()
	quote.text = "首席代行者 · 沈玄霜：\n“每贪一件重宝，都要亲手割舍一段火力。”"
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.add_theme_font_size_override("font_size", 15)
	quote.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	title_vb.add_child(quote)

	var help_btn := Button.new()
	help_btn.text = "规则与图鉴速览"
	help_btn.custom_minimum_size = Vector2(150, 38)
	help_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	help_btn.pressed.connect(func() -> void: _help_overlay.visible = true)
	title_vb.add_child(help_btn)

	# Currency & Stats Strip
	var stat_panel := PanelContainer.new()
	_hub_view.add_child(stat_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	stat_panel.add_child(svb)

	_hub_currency_lbl = Label.new()
	_hub_currency_lbl.add_theme_font_size_override("font_size", 26)
	_hub_currency_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	svb.add_child(_hub_currency_lbl)

	_hub_stats_lbl = Label.new()
	_hub_stats_lbl.add_theme_font_size_override("font_size", 15)
	_hub_stats_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	svb.add_child(_hub_stats_lbl)

	# Orthogonal Upgrade 1: 500001 Vertical Core Overclock
	var dmg_panel := PanelContainer.new()
	dmg_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("191322"), ThemeFactory.COL_GOLD * Color(1, 1, 1, 0.72), 12, 2, 14))
	_hub_view.add_child(dmg_panel)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	dmg_panel.add_child(dvb)

	_hub_dmg_title = Label.new()
	_hub_dmg_title.add_theme_font_size_override("font_size", 21)
	_hub_dmg_title.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	dvb.add_child(_hub_dmg_title)

	_hub_dmg_desc = Label.new()
	_hub_dmg_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_dmg_desc.add_theme_font_size_override("font_size", 15)
	dvb.add_child(_hub_dmg_desc)

	_hub_dmg_btn = Button.new()
	_hub_dmg_btn.custom_minimum_size = Vector2(0, 50)
	ThemeFactory.style_primary_button(_hub_dmg_btn, Color("292136"), ThemeFactory.COL_GOLD)
	_hub_dmg_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500001}))
	dvb.add_child(_hub_dmg_btn)

	# Orthogonal Upgrade 2: 500002 Horizontal Grid Expansion
	var grd_panel := PanelContainer.new()
	grd_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("131a24"), ThemeFactory.COL_CYAN * Color(1, 1, 1, 0.75), 12, 2, 14))
	_hub_view.add_child(grd_panel)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 6)
	grd_panel.add_child(gvb)

	_hub_grid_title = Label.new()
	_hub_grid_title.add_theme_font_size_override("font_size", 21)
	_hub_grid_title.add_theme_color_override("font_color", ThemeFactory.COL_CYAN)
	gvb.add_child(_hub_grid_title)

	_hub_grid_desc = Label.new()
	_hub_grid_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_grid_desc.add_theme_font_size_override("font_size", 15)
	gvb.add_child(_hub_grid_desc)

	_hub_grid_btn = Button.new()
	_hub_grid_btn.custom_minimum_size = Vector2(0, 50)
	ThemeFactory.style_primary_button(_hub_grid_btn, Color("182c3d"), ThemeFactory.COL_CYAN)
	_hub_grid_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500002}))
	gvb.add_child(_hub_grid_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_view.add_child(spacer)

	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(0, 76)
	start_btn.text = "开启深渊下潜 (10波战役 + 无尽深渊)"
	start_btn.add_theme_font_size_override("font_size", 23)
	ThemeFactory.style_primary_button(start_btn, Color("7d1f33"), ThemeFactory.COL_GOLD_BRIGHT)
	start_btn.pressed.connect(_on_start_run_pressed)
	_hub_view.add_child(start_btn)

func _build_battle_view() -> void:
	_battle_view = VBoxContainer.new()
	_battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_view.add_theme_constant_override("separation", 6)
	_battle_view.visible = false
	_content_host.add_child(_battle_view)

	# 1. Top HUD
	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 8)
	_battle_view.add_child(hud)

	_top_wave_lbl = Label.new()
	_top_wave_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_wave_lbl.add_theme_font_size_override("font_size", 17)
	_top_wave_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	hud.add_child(_top_wave_lbl)

	_top_hp_lbl = Label.new()
	_top_hp_lbl.add_theme_font_size_override("font_size", 17)
	_top_hp_lbl.add_theme_color_override("font_color", Color("ff7888"))
	hud.add_child(_top_hp_lbl)

	_top_mult_lbl = Label.new()
	_top_mult_lbl.add_theme_font_size_override("font_size", 16)
	_top_mult_lbl.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
	hud.add_child(_top_mult_lbl)

	_mute_btn = Button.new()
	_mute_btn.text = "音效开"
	_mute_btn.custom_minimum_size = Vector2(70, 34)
	_mute_btn.add_theme_font_size_override("font_size", 14)
	_mute_btn.pressed.connect(_on_toggle_mute)
	hud.add_child(_mute_btn)

	var hbtn := Button.new()
	hbtn.text = "?"
	hbtn.custom_minimum_size = Vector2(36, 34)
	hbtn.pressed.connect(func() -> void: _help_overlay.visible = true)
	hud.add_child(hbtn)

	# 2. Upper Combat Stage
	_combat_stage = CombatStage.new()
	_combat_stage.custom_minimum_size = Vector2(0, 198)
	_combat_stage.configure(_data["waves"], _data["rules"])
	_battle_view.add_child(_combat_stage)

	# 3. Direct & Fast Telemetry Bar
	var tel_panel := PanelContainer.new()
	tel_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("16101e"), ThemeFactory.COL_GOLD * Color(1, 1, 1, 0.72), 9, 2, 6))
	_battle_view.add_child(tel_panel)

	_telemetry_lbl = RichTextLabel.new()
	_telemetry_lbl.bbcode_enabled = true
	_telemetry_lbl.fit_content = true
	_telemetry_lbl.scroll_active = false
	_telemetry_lbl.custom_minimum_size = Vector2(0, 44)
	_telemetry_lbl.add_theme_font_size_override("normal_font_size", 15)
	tel_panel.add_child(_telemetry_lbl)

	# 4. 3-Slot One-Click Blueprint Strip
	var bp_row := HBoxContainer.new()
	bp_row.add_theme_constant_override("separation", 6)
	_battle_view.add_child(bp_row)
	var bp_tag := Label.new()
	bp_tag.text = "蓝图:"
	bp_tag.add_theme_font_size_override("font_size", 14)
	bp_tag.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	bp_row.add_child(bp_tag)
	for slot in range(3):
		var sbtn := Button.new()
		sbtn.text = "存%d" % (slot + 1)
		sbtn.custom_minimum_size = Vector2(52, 32)
		sbtn.add_theme_font_size_override("font_size", 13)
		var slot_idx := slot
		sbtn.pressed.connect(func() -> void: _dispatch_write("CMD_SAVE_BLUEPRINT", {"slot": slot_idx}))
		bp_row.add_child(sbtn)
		_bp_save_btns.append(sbtn)

		var lbtn := Button.new()
		lbtn.text = "套用%d" % (slot + 1)
		lbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbtn.custom_minimum_size = Vector2(72, 32)
		lbtn.add_theme_font_size_override("font_size", 13)
		lbtn.pressed.connect(func() -> void: _dispatch_write("CMD_APPLY_BLUEPRINT", {"slot": slot_idx}))
		bp_row.add_child(lbtn)
		_bp_load_btns.append(lbtn)

	# 5. Adaptive Tactical Grid Board (3x3 -> 5x3 -> 7x4 -> 8x6)
	_grid_board = RuneGridBoard.new()
	_grid_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_board.custom_minimum_size = Vector2(0, 390)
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
	_battle_view.add_child(_grid_board)

	# 6. Selected Item Inspector
	var insp_panel := PanelContainer.new()
	insp_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("181220"), Color("493b5c"), 9, 1, 6))
	_battle_view.add_child(insp_panel)
	var insp_row := HBoxContainer.new()
	insp_row.add_theme_constant_override("separation", 8)
	insp_panel.add_child(insp_row)

	_inspector_lbl = Label.new()
	_inspector_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_lbl.add_theme_font_size_override("font_size", 14)
	insp_row.add_child(_inspector_lbl)

	_insure_btn = Button.new()
	_insure_btn.text = "保险锁定"
	_insure_btn.visible = false
	_insure_btn.custom_minimum_size = Vector2(104, 42)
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
	_remove_btn.custom_minimum_size = Vector2(92, 42)
	_remove_btn.pressed.connect(func() -> void:
		if _selected_grid_cell >= 0:
			AudioManager.play_sfx("sfx_pick", 0.9)
			var c := _selected_grid_cell
			_selected_grid_cell = -1
			_grid_board.clear_selection()
			_dispatch_write("CMD_REMOVE_ITEM", {"from_cell": c})
	)
	insp_row.add_child(_remove_btn)

	# 7. Bench Tray
	var bench_panel := PanelContainer.new()
	bench_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("130f1a"), Color("463856"), 9, 1, 6))
	_battle_view.add_child(bench_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bench_panel.add_child(bvb)

	_bench_hint_lbl = Label.new()
	_bench_hint_lbl.add_theme_font_size_override("font_size", 13)
	bvb.add_child(_bench_hint_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 90)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bvb.add_child(scroll)

	_bench_box = HBoxContainer.new()
	_bench_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_bench_box)

	# 8. Bottom Dual CTA
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	_battle_view.add_child(act_row)

	_start_wave_btn = Button.new()
	_start_wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_wave_btn.custom_minimum_size = Vector2(0, 62)
	_start_wave_btn.add_theme_font_size_override("font_size", 20)
	ThemeFactory.style_primary_button(_start_wave_btn, Color("872137"), ThemeFactory.COL_GOLD_BRIGHT)
	_start_wave_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_place", 0.85)
		_dispatch_write("CMD_START_WAVE", {})
	)
	act_row.add_child(_start_wave_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.visible = false
	_speed_btn.custom_minimum_size = Vector2(80, 62)
	_speed_btn.pressed.connect(func() -> void:
		_combat_speed = 2 if _combat_speed == 1 else (3 if _combat_speed == 2 else 1)
		_speed_btn.text = "%dx" % _combat_speed
	)
	act_row.add_child(_speed_btn)

	_extract_btn = Button.new()
	_extract_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extract_btn.custom_minimum_size = Vector2(0, 62)
	_extract_btn.add_theme_font_size_override("font_size", 18)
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
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("16101e"), ThemeFactory.COL_GOLD_BRIGHT, 16, 2, 18))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var ttl := Label.new()
	ttl.text = "波次肃清 · 战利品与模块补给"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 26)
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
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("17101f"), ThemeFactory.COL_GOLD_BRIGHT, 16, 2, 22))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	_summary_title_lbl = Label.new()
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title_lbl.add_theme_font_size_override("font_size", 30)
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
	ok_btn.custom_minimum_size = Vector2(0, 64)
	ok_btn.text = "收拢灵髓 · 返回工坊"
	ok_btn.add_theme_font_size_override("font_size", 22)
	ThemeFactory.style_primary_button(ok_btn, Color("6b1c2f"), ThemeFactory.COL_GOLD_BRIGHT)
	ok_btn.pressed.connect(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {}))
	vb.add_child(ok_btn)

func _build_help_overlay() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.visible = false
	_help_overlay.color = Color(0.02, 0.02, 0.04, 0.88)
	_help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_help_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("181222"), ThemeFactory.COL_GOLD, 16, 2, 20))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "Phase 2A · 灵纹产线机制速览"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
	vb.add_child(t)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	var mults: Dictionary = _data["rules"].get("extract_multipliers_milli", {})
	var m1 := float(int(mults.get("1", 700))) / 1000.0
	var m2 := float(int(mults.get("2", 1700))) / 1000.0
	var m3 := float(int(mults.get("3", 3200))) / 1000.0
	var m10 := float(int(mults.get("10", 20000))) / 1000.0
	body.text = "\n".join([
		"1. 16 种差异化模块：星跃中继核(跨2格通电)、血祭魔炉(献祭8HP换+35%伤)、破甲蚀刻仪(专克重甲)、暴伤共鸣核、霜纹减速仪、猩红熔炉(+2层精炼但加速敌人)、雷链天枢(4链闪电)、寒渊冰棱、诛魔破城弩(斩首最高血)、噬魂重炮(击杀成长)。",
		"2. 8 种高危奇物：易碎琉璃盏(掉血碎裂折半)、贪婪血玉(吞噬四邻炮台-20%伤)、招灾铜铃(敌+18%HP)、青铜镇魂印(开波回6HP)、虚空星核(禁上保险最高5.0x)、双生灵璧(相邻奇物+40%溢价)、龙渊金印(Boss天价重宝)。",
		"3. 空间扩容与蓝图：基地【阵眼解封】可解锁 3×3 → 5×3 → 7×4 → 8×6；整备栏支持一键存/用 3 套蓝图（自动保留棋盘奇物与保险锁！）。",
		"4. 10 波与无尽深渊：W1 早撤 %.1fx → W2 %.1fx → W3 %.1fx → W10 %.1fx！过第 10 波可选择凯旋撤离或直闯无尽深渊 W11+！" % [m1, m2, m3, m10],
	])
	vb.add_child(body)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(0, 52)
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
	var dmg_lv := int(_last_snapshot.get("meta_level", 0))
	var grid_lv := int(_last_snapshot.get("meta_grid_level", 0))
	var stats: Dictionary = _last_snapshot.get("stats", {})
	if stats.is_empty() and _sim != null and _sim.has_method("export_save_v1"):
		stats = _sim.export_save_v1(0).get("meta", {}).get("stats", {})

	_hub_currency_lbl.text = "灵髓库存：%d" % essence
	_hub_stats_lbl.text = "下潜 %d | 撤离 %d | 翻车 %d | 最高第 %d 波 | 带出奇物 %d" % [
		int(stats.get("runs_started", 0)),
		int(stats.get("runs_extracted", 0)),
		int(stats.get("runs_failed", 0)),
		int(stats.get("highest_wave_cleared", 0)),
		int(stats.get("relics_extracted_total", 0)),
	]

	# Upgrade 1: 500001
	var max_dmg := int(_upgrade_dmg_def.get("max_level", 15))
	var d_levels: Array = _upgrade_dmg_def.get("levels", [])
	var cur_bonus := 0
	if dmg_lv > 0 and dmg_lv <= d_levels.size():
		cur_bonus = int(d_levels[dmg_lv - 1].get("global_dmg_bonus_milli", 0)) / 10
	_hub_dmg_title.text = "灵纹核心刻蚀 Lv.%d / %d（全炮台 +%d%%）" % [dmg_lv, max_dmg, cur_bonus]
	if dmg_lv >= max_dmg:
		_hub_dmg_desc.text = "已达满级刻蚀，所有里程碑起手模块已永久继承。"
		_hub_dmg_btn.text = "已满级"
		_hub_dmg_btn.disabled = true
	else:
		var nxt: Dictionary = d_levels[dmg_lv]
		var cost := int(nxt.get("cost", 0))
		var nxt_b := int(nxt.get("global_dmg_bonus_milli", 0)) / 10
		var bmod := int(nxt.get("bonus_starter_module_id", 0))
		var extra := (" | ★解锁起手模块【%s】" % str(_module_map[bmod]["name"])) if (bmod > 0 and _module_map.has(bmod)) else ""
		_hub_dmg_desc.text = "下级：+%d%% → +%d%%%s" % [cur_bonus, nxt_b, extra]
		_hub_dmg_btn.text = "消耗 %d 灵髓升级" % cost
		_hub_dmg_btn.disabled = (essence < cost)

	# Upgrade 2: 500002 Grid Unbind
	var max_grd := int(_upgrade_grid_def.get("max_level", 3))
	var g_levels: Array = _upgrade_grid_def.get("levels", [])
	var cur_cells := (_last_snapshot.get("unlocked_cells", []) as Array).size()
	if cur_cells <= 0:
		cur_cells = 9
	_hub_grid_title.text = "阵眼解封扩容 Lv.%d / %d（当前 %d 格）" % [grid_lv, max_grd, cur_cells]
	if grid_lv >= max_grd:
		_hub_grid_desc.text = "8×6 完整 48 格深渊大阵已全面解封！"
		_hub_grid_btn.text = "已全面解封"
		_hub_grid_btn.disabled = true
	else:
		var gnxt: Dictionary = g_levels[grid_lv]
		var gcost := int(gnxt.get("cost", 0))
		_hub_grid_desc.text = "下级解封：%s（展开更大星跃与多炉阵型空间）" % str(gnxt.get("label", "扩容"))
		_hub_grid_btn.text = "消耗 %d 灵髓解封阵眼" % gcost
		_hub_grid_btn.disabled = (essence < gcost)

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

	_top_wave_lbl.text = ("∞ 无尽 W%d" % wave) if endless else ("第 %d / 10 波" % wave)
	_top_hp_lbl.text = "城墙 %d/%d" % [hp, max_hp]
	_top_mult_lbl.text = "撤离×%.1f / 下波×%.1f" % [float(ext_m) / 1000.0, float(nxt_m) / 1000.0]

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
	_start_wave_btn.text = (("挑战无尽第 %d 波" % wave) if endless else ("开启第 %d 波下潜" % wave)) if is_prep else "深渊交战中..."
	_speed_btn.visible = (phase == "COMBAT")

	var can_extract := is_prep and completed >= 1
	var board_val := int(_last_snapshot.get("total_board_relic_value", 0))
	var est_payout := int((board_val * ext_m) / 1000)
	_extract_btn.disabled = not can_extract
	if can_extract:
		_extract_btn.text = "立即撤离 (+%d 灵髓)" % est_payout
	else:
		_extract_btn.text = "过第1波解锁撤离"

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
		+ "[color=#46d893]下波预计精炼增值: +%d[/color]  |  [color=#ffd86b]保险锁: %d / %d[/color]"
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
		+ "预计精炼增值: +%d → +%d [color=%s](%+d %s)[/color]"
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
					var crack_tag := " [已碎裂·估值折半]" if bool(b.get("cracked", false)) else ""
					_inspector_lbl.text = "暂存【%s ★%d】%s：拖入阵眼才可精炼与撤离\n%s" % [str(rdef.get("name", "奇物")), st, crack_tag, str(rdef.get("desc", ""))]
				else:
					var desc := str(_module_map.get(tid, {}).get("desc", ""))
					_inspector_lbl.text = "暂存【%s】：点击或悬停上方格位预览\n%s" % [_item_name(kind, tid), desc]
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
					var tag := "已碎裂(估值折半)" if bool(g.get("cracked", false)) else ("禁保奇物" if not can_ins else ("已保险" if insured else "未保险"))
					_inspector_lbl.text = "【%s ★%d】当前估值 %d (%s) | %s" % [str(rdef.get("name", "奇物")), st, val, tag, str(rdef.get("desc", ""))]
					_insure_btn.visible = is_prep and can_ins
					_insure_btn.text = "解除保险" if insured else "上保险锁"
					_remove_btn.visible = is_prep
				else:
					var mdef: Dictionary = _module_map.get(tid, {})
					var act := "已通电" if bool(g.get("active", false)) else "未通电"
					_inspector_lbl.text = "【%s】(%s) %s" % [str(mdef.get("name", "模块")), act, str(mdef.get("desc", ""))]
					_remove_btn.visible = is_prep
				return

	_inspector_lbl.text = "拖拽或点选阵眼/暂存栏模块；悬停 0 延迟预览 DPS 与精炼价差（右键卸回）"

func _refresh_bench_tray(is_prep: bool) -> void:
	var bench: Array = _last_snapshot.get("bench", [])
	var key_parts := PackedStringArray([str(is_prep), str(_selected_bench_id)])
	for b in bench:
		key_parts.append("%d:%d:%d:%d" % [int(b["instance_id"]), int(b["template_id"]), int(b.get("refine_stacks", 0)), int(bool(b.get("cracked", false)))])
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
		_bench_hint_lbl.text = "暂存栏 (%d) — ⚠ 有 %d 件奇物留在暂存栏！未上阵眼无法精炼也无法撤离！" % [bench.size(), unplaced_relics]
		_bench_hint_lbl.add_theme_color_override("font_color", Color("ff808f"))
	else:
		_bench_hint_lbl.text = "暂存栏 (%d) — 点选后点击上方已解封阵眼摆放或互换" % bench.size()
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)

	for b in bench:
		var iid := int(b["instance_id"])
		var tid := int(b["template_id"])
		var kind := str(b["kind"])
		var st := int(b.get("refine_stacks", 0))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(114, 82)
		btn.disabled = not is_prep
		btn.icon = _grid_board.get_icon_for_template(tid)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_font_size_override("font_size", 13)
		var cracked := bool(b.get("cracked", false))
		btn.text = ("%s★%d%s" % [_item_name(kind, tid).left(4), st, "裂" if cracked else ""]) if kind == "RELIC" else _item_name(kind, tid)

		var is_sel := (iid == _selected_bench_id)
		var bg := Color("2b121c") if (kind == "RELIC" and cracked) else (Color("123026") if kind == "RELIC" else Color("1d1628"))
		var bd := ThemeFactory.COL_GOLD_BRIGHT if is_sel else (Color("ff5c72") if (kind == "RELIC" and cracked) else (ThemeFactory.COL_JADE if kind == "RELIC" else Color("6e5a85")))
		btn.add_theme_stylebox_override("normal", ThemeFactory.make_box(bg, bd, 9, 3 if is_sel else 2, 5))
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
	_reward_sub_lbl.text = "本波掉落奇物：%s\n请选择 1 件战术模块一并带入下波整备：" % ("、".join(drop_names) if not drop_names.is_empty() else "无")

	for i in range(offers.size()):
		var mid := int(offers[i])
		var mdef: Dictionary = _module_map.get(mid, {})
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(600, 92)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = _grid_board.get_icon_for_template(mid)
		btn.expand_icon = false
		btn.add_theme_constant_override("icon_max_width", 56)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = " 【%s】\n %s" % [str(mdef.get("name", "模块")), str(mdef.get("desc", ""))]
		btn.add_theme_font_size_override("font_size", 16)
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
			_summary_title_lbl.text = "深渊征服 · 满载凯旋！"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_BRIGHT)
		"EXTRACTED_EARLY":
			_summary_title_lbl.text = ("无尽深渊 · 满载撤离 (W%d)" % cw) if cw >= 10 else "见好就收 · 安全撤离"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_JADE)
		_:
			_summary_title_lbl.text = "城墙失守 · 保险箱保底抢救"
			_summary_title_lbl.add_theme_color_override("font_color", Color("ff6e80"))

	_summary_body_lbl.text = "\n".join([
		"通关波次：第 %d 波%s" % [cw, "（已踏入无尽深渊！）" if cw > 10 else ""],
		"结算贪婪倍率：×%.1f" % mult,
		"成功带出奇物：%d 件  |  深渊遗失：%d 件" % [sec, lost],
		"本局实得灵髓：+%d" % earn,
	])
	_summary_hash_lbl.text = "确定性校验哈希：%s" % h

func _item_name(kind: String, tid: int) -> String:
	if kind == "RELIC":
		return str(_relic_map.get(tid, {}).get("name", "奇物"))
	return str(_module_map.get(tid, {}).get("name", "模块"))

func _on_start_run_pressed() -> void:
	AudioManager.play_sfx("sfx_place", 0.9)
	var seed_val := int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system())
	if seed_val <= 0:
		seed_val = 2026121301
	_combat_stage.reset_stage()
	_selected_bench_id = -1
	_selected_grid_cell = -1
	_bench_render_key = ""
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
		_bench_render_key = ""
		_grid_board.clear_selection()
		_render_normal_telemetry()
		_refresh_inspector_bar()
		_show_toast("已取消选中", 1.5)

func _show_toast(msg: String, sec: float = 2.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = sec
