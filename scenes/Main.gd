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

# UI Views
var _hub_view: Control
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

# =========================== UI BUILDER (BLUEPOCH EDITORIAL × KLEIN BLUE) ===========================

func _build_ui_tree() -> void:
	_build_hub_view()
	_build_battle_view()
	_build_reward_overlay()
	_build_summary_overlay()
	_build_help_overlay()

	_toast_lbl = Label.new()
	_toast_lbl.visible = false
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.anchor_left = 0.25
	_toast_lbl.anchor_right = 0.75
	_toast_lbl.anchor_top = 0.08
	_toast_lbl.offset_bottom = 38
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_toast_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(ThemeFactory.COL_INK, ThemeFactory.COL_KLEIN, 1, 8, 3))
	add_child(_toast_lbl)

func _build_hub_view() -> void:
	_hub_view = Control.new()
	_hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content_host.add_child(_hub_view)

	# Full-bleed Risograph Klein-Blue Exhibition Poster
	_hub_cover_tex = TextureRect.new()
	_hub_cover_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub_cover_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hub_cover_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/art/cover_monolith.png"):
		_hub_cover_tex.texture = load("res://assets/art/cover_monolith.png")
	_hub_view.add_child(_hub_cover_tex)

	# Crisp outer editorial magazine frame
	var outer_border := PanelContainer.new()
	outer_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_border.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0, 0, 0, 0), ThemeFactory.COL_INK, 0, 2, 0))
	_hub_view.add_child(outer_border)

	var main_hbox := HBoxContainer.new()
	main_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_hbox.add_theme_constant_override("separation", 20)
	_hub_view.add_child(main_hbox)

	# LEFT 54%: Editorial Title Spread + Artwork Showcase (Bluepoch Asymmetric Magazine Layout!)
	var left_pad := MarginContainer.new()
	left_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pad.size_flags_stretch_ratio = 1.22
	left_pad.add_theme_constant_override("margin_left", 28)
	left_pad.add_theme_constant_override("margin_top", 22)
	left_pad.add_theme_constant_override("margin_bottom", 26)
	main_hbox.add_child(left_pad)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_pad.add_child(left_vb)

	# Top Editorial Index Stamp (Bluepoch Type-as-Graphic!)
	var top_tag_row := HBoxContainer.new()
	top_tag_row.add_theme_constant_override("separation", 0)
	left_vb.add_child(top_tag_row)

	var stamp_blue := Label.new()
	stamp_blue.text = "  ISSUE 02 // ARCHIVE  "
	stamp_blue.add_theme_font_size_override("font_size", 12)
	stamp_blue.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	stamp_blue.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN, ThemeFactory.COL_INK, 0, 1, 5))
	top_tag_row.add_child(stamp_blue)

	var stamp_ink := Label.new()
	stamp_ink.text = "  RUNELINE · ABYSSAL EXTRACTION  "
	stamp_ink.add_theme_font_size_override("font_size", 12)
	stamp_ink.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	stamp_ink.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 0, 1, 5))
	top_tag_row.add_child(stamp_ink)

	var spacer_l := Control.new()
	spacer_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(spacer_l)

	# Hidden ref kept for E2E compatibility
	_hub_agent_tex = TextureRect.new()
	_hub_agent_tex.visible = false
	if ResourceLoader.exists("res://assets/art/agent_01_neutral.png"):
		_hub_agent_tex.texture = load("res://assets/art/agent_01_neutral.png")
	left_vb.add_child(_hub_agent_tex)

	# Editorial Magazine Title Plate with Hard Offset Carbon-Ink Print Shadow
	var title_box := PanelContainer.new()
	title_box.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(Color("f5f4ef", 0.95), ThemeFactory.COL_INK, 2, 16, 5))
	left_vb.add_child(title_box)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 5)
	title_box.add_child(tvb)

	var title := Label.new()
	title.text = "灵纹产线：深渊撤离"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	tvb.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "城门重炮防线  ×  8×6 城后阵眼蓝图  ×  奇物精炼撤离"
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN)
	tvb.add_child(subtitle)

	_hub_stats_lbl = Label.new()
	_hub_stats_lbl.add_theme_font_size_override("font_size", 12)
	_hub_stats_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	tvb.add_child(_hub_stats_lbl)

	# RIGHT 46%: Bluepoch Archival Folio Workshop Dock
	var right_pad := MarginContainer.new()
	right_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pad.size_flags_stretch_ratio = 1.0
	right_pad.add_theme_constant_override("margin_right", 26)
	right_pad.add_theme_constant_override("margin_top", 22)
	right_pad.add_theme_constant_override("margin_bottom", 26)
	main_hbox.add_child(right_pad)

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(Color("f4f3ee", 0.96), ThemeFactory.COL_INK, 2, 18, 5))
	right_pad.add_child(dock)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 12)
	dock.add_child(rvb)

	# Solid Carbon-Ink Header Ribbon
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 1, 8))
	rvb.add_child(ribbon)
	var rib_row := HBoxContainer.new()
	rib_row.add_theme_constant_override("separation", 10)
	ribbon.add_child(rib_row)

	_hub_currency_lbl = Label.new()
	_hub_currency_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_currency_lbl.add_theme_font_size_override("font_size", 20)
	_hub_currency_lbl.add_theme_color_override("font_color", ThemeFactory.COL_PAPER_CARD)
	rib_row.add_child(_hub_currency_lbl)

	var help_btn := Button.new()
	help_btn.text = "档案说明"
	help_btn.custom_minimum_size = Vector2(84, 30)
	help_btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.style_primary_button(help_btn, ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, ThemeFactory.COL_INK)
	help_btn.pressed.connect(func() -> void: _help_overlay.visible = true)
	rib_row.add_child(help_btn)

	# Upgrade Card 01: Core Etching (500001)
	var dmg_card := PanelContainer.new()
	dmg_card.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 1, 13, 3))
	rvb.add_child(dmg_card)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 7)
	dmg_card.add_child(dvb)

	var d_idx := Label.new()
	d_idx.text = "FILE 01 // ORDNANCE CALIBRATION"
	d_idx.add_theme_font_size_override("font_size", 11)
	d_idx.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN)
	dvb.add_child(d_idx)

	_hub_dmg_title = Label.new()
	_hub_dmg_title.add_theme_font_size_override("font_size", 17)
	_hub_dmg_title.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	dvb.add_child(_hub_dmg_title)

	_hub_dmg_desc = Label.new()
	_hub_dmg_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_dmg_desc.add_theme_font_size_override("font_size", 13)
	_hub_dmg_desc.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	dvb.add_child(_hub_dmg_desc)

	_hub_dmg_btn = Button.new()
	_hub_dmg_btn.custom_minimum_size = Vector2(0, 40)
	_hub_dmg_btn.add_theme_font_size_override("font_size", 14)
	ThemeFactory.style_primary_button(_hub_dmg_btn, ThemeFactory.COL_PAPER, ThemeFactory.COL_INK, ThemeFactory.COL_INK)
	_hub_dmg_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500001}))
	dvb.add_child(_hub_dmg_btn)

	# Upgrade Card 02: Grid Expansion (500002)
	var grid_card := PanelContainer.new()
	grid_card.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 1, 13, 3))
	rvb.add_child(grid_card)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 7)
	grid_card.add_child(gvb)

	var g_idx := Label.new()
	g_idx.text = "FILE 02 // MATRIX ARCHITECTURE"
	g_idx.add_theme_font_size_override("font_size", 11)
	g_idx.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN)
	gvb.add_child(g_idx)

	_hub_grid_title = Label.new()
	_hub_grid_title.add_theme_font_size_override("font_size", 17)
	_hub_grid_title.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	gvb.add_child(_hub_grid_title)

	_hub_grid_desc = Label.new()
	_hub_grid_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_grid_desc.add_theme_font_size_override("font_size", 13)
	_hub_grid_desc.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	gvb.add_child(_hub_grid_desc)

	_hub_grid_btn = Button.new()
	_hub_grid_btn.custom_minimum_size = Vector2(0, 40)
	_hub_grid_btn.add_theme_font_size_override("font_size", 14)
	ThemeFactory.style_primary_button(_hub_grid_btn, ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, ThemeFactory.COL_KLEIN)
	_hub_grid_btn.pressed.connect(func() -> void: _dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500002}))
	gvb.add_child(_hub_grid_btn)

	var spacer_r := Control.new()
	spacer_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(spacer_r)

	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(0, 56)
	start_btn.text = "DEPLOY  //  开启深渊下潜"
	start_btn.add_theme_font_size_override("font_size", 19)
	ThemeFactory.style_klein_cta(start_btn)
	start_btn.pressed.connect(_on_start_run_pressed)
	rvb.add_child(start_btn)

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
	hud.add_theme_constant_override("separation", 12)
	top_bar.add_child(hud)

	# Solid Klein-Blue Editorial Stage Stamp
	_top_wave_lbl = Label.new()
	_top_wave_lbl.add_theme_font_size_override("font_size", 14)
	_top_wave_lbl.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_top_wave_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN, ThemeFactory.COL_INK, 0, 1, 5))
	hud.add_child(_top_wave_lbl)

	_top_hp_lbl = Label.new()
	_top_hp_lbl.add_theme_font_size_override("font_size", 14)
	_top_hp_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)
	hud.add_child(_top_hp_lbl)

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
	_speed_btn.pressed.connect(func() -> void:
		_combat_speed = 2 if _combat_speed == 1 else (3 if _combat_speed == 2 else 1)
		_speed_btn.text = "%dx" % _combat_speed
	)
	hud.add_child(_speed_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "音效开"
	_mute_btn.custom_minimum_size = Vector2(62, 28)
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_mute_btn.pressed.connect(_on_toggle_mute)
	hud.add_child(_mute_btn)

	var hbtn := Button.new()
	hbtn.text = "?"
	hbtn.custom_minimum_size = Vector2(30, 28)
	hbtn.add_theme_font_size_override("font_size", 13)
	hbtn.pressed.connect(func() -> void: _help_overlay.visible = true)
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
	combat_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PAPER, ThemeFactory.COL_INK, 0, 2, 0))
	stage_split.add_child(combat_frame)

	_combat_stage = CombatStage.new()
	_combat_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_stage.configure(_data["waves"], _data["rules"])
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
	bp_tag.text = " 城后蓝图 "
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
	_inspector_lbl.custom_minimum_size = Vector2(0, 32)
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
	bench_vb.add_child(_bench_hint_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 70)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bench_vb.add_child(scroll)

	_bench_box = HBoxContainer.new()
	_bench_box.add_theme_constant_override("separation", 7)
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
	_reward_overlay.color = Color(0.05, 0.06, 0.09, 0.62)
	_reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_reward_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 20, 7))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var ttl := Label.new()
	ttl.text = "WAVE CLEARED  //  波次肃清 · 实体组件配给"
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
	_reward_cards_box.add_theme_constant_override("separation", 8)
	vb.add_child(_reward_cards_box)

func _build_summary_overlay() -> void:
	_summary_overlay = ColorRect.new()
	_summary_overlay.visible = false
	_summary_overlay.color = Color(0.05, 0.06, 0.09, 0.65)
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
	ok_btn.pressed.connect(func() -> void: _dispatch_write("CMD_CONFIRM_SUMMARY", {}))
	vb.add_child(ok_btn)

func _build_help_overlay() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.visible = false
	_help_overlay.color = Color(0.05, 0.06, 0.09, 0.65)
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
	_top_hp_lbl.text = "城门 %d/%d" % [hp, max_hp]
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

	_inspector_lbl.text = "拖拽或点选阵眼/暂存栏实体组件；悬停 0 延迟预览 DPS 与精炼价差（右键卸回）"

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
		_bench_hint_lbl.text = "暂存栏 (%d) — ⚠ 有 %d 件奇物未放入城后阵眼（未上阵无法精炼也无法带出）" % [bench.size(), unplaced_relics]
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)
	else:
		_bench_hint_lbl.text = "暂存栏 (%d) — 点选后点击城门后方阵眼部署或互换" % bench.size()
		_bench_hint_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)

	for b in bench:
		var iid := int(b["instance_id"])
		var tid := int(b["template_id"])
		var kind := str(b["kind"])
		var st := int(b.get("refine_stacks", 0))
		var cracked := bool(b.get("cracked", false))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(98, 66)
		btn.disabled = not is_prep
		btn.icon = _grid_board.get_icon_for_template(tid)
		btn.expand_icon = false
		btn.add_theme_constant_override("icon_max_width", 36)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_font_size_override("font_size", 11)
		btn.text = ("%s★%d%s" % [_item_name(kind, tid).left(4), st, "裂" if cracked else ""]) if kind == "RELIC" else _item_name(kind, tid).left(5)

		var is_sel := (iid == _selected_bench_id)
		var bg := ThemeFactory.COL_KLEIN_TINT if is_sel else (ThemeFactory.COL_CRIMSON_BG if (kind == "RELIC" and cracked) else (ThemeFactory.COL_OCHRE_BG if kind == "RELIC" else ThemeFactory.COL_PAPER_CARD))
		var bd := ThemeFactory.COL_KLEIN if is_sel else (ThemeFactory.COL_CRIMSON if (kind == "RELIC" and cracked) else ThemeFactory.COL_INK)
		btn.add_theme_stylebox_override("normal", ThemeFactory.make_print_box(bg, bd, 2 if is_sel else 1, 4, 2))
		btn.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN if is_sel else ThemeFactory.COL_INK)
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
		var mdef: Dictionary = _module_map.get(mid, {})
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(620, 74)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = _grid_board.get_icon_for_template(mid)
		btn.expand_icon = false
		btn.add_theme_constant_override("icon_max_width", 48)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = " 【%s】\n %s" % [str(mdef.get("name", "模块")), str(mdef.get("desc", ""))]
		btn.add_theme_font_size_override("font_size", 14)
		ThemeFactory.style_primary_button(btn, ThemeFactory.COL_PAPER, ThemeFactory.COL_INK, ThemeFactory.COL_INK)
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
