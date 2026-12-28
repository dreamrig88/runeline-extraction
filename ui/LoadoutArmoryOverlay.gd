class_name LoadoutArmoryOverlay
extends ColorRect
## Fullscreen Frosted Obsidian Pre-Dive Armory & Extraction Loadout Modal (M9).
## 6-slot rotating shelf (3W/2P/1G), live Essence & Budget Pips, Stash & Equipped Rail
## with Insurance (+20% -> 50% breach refund, item still LOST) & 50% Sellback,
## Extraction Risk Strip, Dual Deploy CTAs, and AE 2024 vault-doors cut-in.

const C := preload("res://ui/LoadoutArmoryChrome.gd")

var reduced_motion := false
var _module_map := {}; var _card_map := {}; var _snapshot := {}; var _loadout_rules := {}
var _dispatch_cb := Callable(); var _deploy_cb := Callable(); var _toast_cb := Callable()
var _selected_uid := 0; var _sell_armed_uid := 0; var _vp_size := Vector2(1280, 720); var _insets := {}
var _portrait := false; var _short_land := false
var _cutin_age := -1.0; var _bursts: Array[Dictionary] = []

var _blur_mat: ShaderMaterial; var _frame: MarginContainer; var _root_vb: VBoxContainer
var _masthead: PanelContainer; var _mh_row1: HBoxContainer; var _mh_row2: HBoxContainer
var _title_lbl: Label; var _essence_lbl: Label; var _budget_ctrl: Control
var _reroll_btn: Button; var _close_btn: Button
var _body_split: BoxContainer; var _shelf_panel: PanelContainer
var _shelf_hdr_lbl: Label; var _tier_lbl: Label; var _shelf_grid: GridContainer
var _tiles: Array[LoadoutItemTile] = []
var _stash_panel: PanelContainer; var _stash_hdr_lbl: Label; var _stash_list: VBoxContainer
var _detail_lbl: Label; var _equip_btn: Button; var _insure_btn: Button; var _sell_btn: Button
var _footer: PanelContainer; var _foot_box: BoxContainer; var _sum_lbl: Label
var _naked_btn: Button; var _deploy_btn: Button; var _vfx_front: Control


func _init() -> void:
	name = "LoadoutArmoryOverlay"; visible = false; z_index = 16; mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blur_mat = TransitionDirector.setup_blur_backdrop(self, Color(0.032, 0.048, 0.098, 0.82))


func _ready() -> void:
	_build_tree()
	resized.connect(func() -> void:
		if size.x >= 10.0 and size.y >= 10.0:
			_vp_size = size
		_apply_layout()
	)


func configure(module_map: Dictionary, cards_data: Dictionary,
		dispatch_cb: Callable, deploy_cb: Callable, toast_cb: Callable, loadout_rules: Dictionary = {}) -> void:
	_module_map = module_map; _card_map.clear()
	for c in cards_data.get("cards", []):
		_card_map[int(c["id"])] = c
	_loadout_rules = loadout_rules if not loadout_rules.is_empty() else (PlatformAdapter.load_json_resource("res://data/loadout.json").get("loadout_rules", {}) as Dictionary)
	_dispatch_cb = dispatch_cb; _deploy_cb = deploy_cb; _toast_cb = toast_cb


func _prem_pct() -> int: return int(_loadout_rules.get("insurance_premium_milli", 120)) / 10
func _ref_pct() -> int: return int(_loadout_rules.get("insurance_refund_milli", 700)) / 10
func _maint_pct() -> int: return int(_loadout_rules.get("maintenance_fee_milli", 150)) / 10


func _build_tree() -> void:
	_frame = MarginContainer.new(); _frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_frame)
	_root_vb = VBoxContainer.new(); _root_vb.add_theme_constant_override("separation", 8); _frame.add_child(_root_vb)

	# 1. Masthead
	_masthead = PanelContainer.new(); _masthead.add_theme_stylebox_override("panel", C.make_panel_style(C.KLEIN, Vector2(12, 7))); _root_vb.add_child(_masthead)
	var mh_vb := VBoxContainer.new(); mh_vb.add_theme_constant_override("separation", 4); _masthead.add_child(mh_vb)
	_mh_row1 = HBoxContainer.new(); _mh_row1.add_theme_constant_override("separation", 10); mh_vb.add_child(_mh_row1)
	_mh_row2 = HBoxContainer.new(); _mh_row2.add_theme_constant_override("separation", 8); _mh_row2.visible = false; mh_vb.add_child(_mh_row2)

	_title_lbl = C.make_lbl("PRE-DIVE ARMORY // 深渊军械库", 16, C.PAPER_HI, true)
	ThemeFactory.heading(_title_lbl, 16, 1); _title_lbl.size_flags_horizontal = SIZE_EXPAND_FILL; _mh_row1.add_child(_title_lbl)
	_essence_lbl = C.make_lbl("◈ 灵髓 0", 14, C.GOLD_HI)
	_essence_lbl.add_theme_stylebox_override("normal", TechChrome.make_chamfer("amber", 6.0, Vector2(10, 4), C.GOLD)); _mh_row1.add_child(_essence_lbl)
	_budget_ctrl = Control.new(); _budget_ctrl.custom_minimum_size = Vector2(256, 32); _budget_ctrl.size_flags_vertical = SIZE_SHRINK_CENTER
	_budget_ctrl.draw.connect(_draw_budget); _mh_row1.add_child(_budget_ctrl)
	_reroll_btn = C.make_btn("刷新货架 · 60 灵髓 (余5)", "dark", 12, Vector2(174, 34), _on_reroll, 6.0, Vector2(10, 4)); _mh_row1.add_child(_reroll_btn)
	_close_btn = C.make_btn("返回 [Esc]", "dark", 12, Vector2(88, 34), func() -> void: dismiss(false), 6.0, Vector2(8, 4)); _mh_row1.add_child(_close_btn)

	# 2. Body Split: Rotating Shelf + Stash Rail
	_body_split = BoxContainer.new(); _body_split.size_flags_vertical = SIZE_EXPAND_FILL
	_body_split.add_theme_constant_override("separation", 10); _root_vb.add_child(_body_split)

	_shelf_panel = PanelContainer.new(); _shelf_panel.size_flags_horizontal = SIZE_EXPAND_FILL; _shelf_panel.size_flags_vertical = SIZE_EXPAND_FILL
	_shelf_panel.size_flags_stretch_ratio = 1.56; _shelf_panel.add_theme_stylebox_override("panel", C.make_panel_style(C.CYAN, Vector2(10, 8))); _body_split.add_child(_shelf_panel)
	var shelf_vb := VBoxContainer.new(); shelf_vb.add_theme_constant_override("separation", 6); _shelf_panel.add_child(shelf_vb)
	var shelf_hdr := HBoxContainer.new(); shelf_hdr.add_theme_constant_override("separation", 8); shelf_vb.add_child(shelf_hdr)
	_shelf_hdr_lbl = C.make_lbl("轮换货架 · 第 1 期 (3白/2紫/1金)", 13, C.PAPER_HI, true); _shelf_hdr_lbl.size_flags_horizontal = SIZE_EXPAND_FILL; shelf_hdr.add_child(_shelf_hdr_lbl)
	_tier_lbl = C.make_lbl("素✓ · 紫W2 · 金W5", 11, C.SUB_TXT); shelf_hdr.add_child(_tier_lbl)

	var shelf_scroll := ScrollContainer.new(); shelf_scroll.size_flags_horizontal = SIZE_EXPAND_FILL; shelf_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	shelf_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; shelf_vb.add_child(shelf_scroll)
	_shelf_grid = GridContainer.new(); _shelf_grid.columns = 3; _shelf_grid.size_flags_horizontal = SIZE_EXPAND_FILL; _shelf_grid.size_flags_vertical = SIZE_EXPAND_FILL
	_shelf_grid.add_theme_constant_override("h_separation", 8); _shelf_grid.add_theme_constant_override("v_separation", 8); shelf_scroll.add_child(_shelf_grid)
	for i in 6:
		var tile := LoadoutItemTile.new(); tile.name = "ShelfTile%d" % i
		tile.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
		tile.slot_clicked.connect(_on_shelf_clicked); _shelf_grid.add_child(tile); _tiles.append(tile)

	_stash_panel = PanelContainer.new(); _stash_panel.size_flags_horizontal = SIZE_EXPAND_FILL; _stash_panel.size_flags_vertical = SIZE_EXPAND_FILL
	_stash_panel.size_flags_stretch_ratio = 1.0; _stash_panel.add_theme_stylebox_override("panel", C.make_panel_style(C.GOLD, Vector2(10, 8))); _body_split.add_child(_stash_panel)
	var stash_vb := VBoxContainer.new(); stash_vb.add_theme_constant_override("separation", 6); _stash_panel.add_child(stash_vb)
	_stash_hdr_lbl = C.make_lbl("仓存 0/16 · 已携 0 · 险 0/1", 13, C.GOLD_HI, true); stash_vb.add_child(_stash_hdr_lbl)
	var stash_scroll := ScrollContainer.new(); stash_scroll.size_flags_horizontal = SIZE_EXPAND_FILL; stash_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stash_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; stash_vb.add_child(stash_scroll)
	_stash_list = VBoxContainer.new(); _stash_list.size_flags_horizontal = SIZE_EXPAND_FILL; _stash_list.add_theme_constant_override("separation", 5); stash_scroll.add_child(_stash_list)

	var detail_box := PanelContainer.new(); detail_box.add_theme_stylebox_override("panel", C.make_panel_style(C.KLEIN, Vector2(8, 6), C.PANEL_INNER)); stash_vb.add_child(detail_box)
	var d_vb := VBoxContainer.new(); d_vb.add_theme_constant_override("separation", 6); detail_box.add_child(d_vb)
	_detail_lbl = C.make_lbl("点选左侧货架购入武装或策令", 11, C.SUB_TXT); _detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_lbl.custom_minimum_size = Vector2(0, 38); d_vb.add_child(_detail_lbl)
	var act_row := HBoxContainer.new(); act_row.add_theme_constant_override("separation", 6); d_vb.add_child(act_row)
	_equip_btn = C.make_btn("装备", "klein", 12, Vector2(0, 34), _on_toggle_equip, 6.0, Vector2(6, 4)); _equip_btn.size_flags_horizontal = SIZE_EXPAND_FILL; act_row.add_child(_equip_btn)
	_insure_btn = C.make_btn("战备险 +%d%%" % _prem_pct(), "amber", 12, Vector2(0, 34), _on_toggle_insure, 6.0, Vector2(6, 4)); _insure_btn.size_flags_horizontal = SIZE_EXPAND_FILL; act_row.add_child(_insure_btn)
	_sell_btn = C.make_btn("出售 +50%", "dark", 12, Vector2(0, 34), _on_sell_selected, 6.0, Vector2(6, 4)); _sell_btn.size_flags_horizontal = SIZE_EXPAND_FILL; act_row.add_child(_sell_btn)

	# 3. Footer Risk Strip & Dual Deploy CTAs
	_footer = PanelContainer.new(); _footer.add_theme_stylebox_override("panel", C.make_panel_style(C.CRIMSON, Vector2(12, 7))); _root_vb.add_child(_footer)
	_foot_box = BoxContainer.new(); _foot_box.add_theme_constant_override("separation", 10); _footer.add_child(_foot_box)
	var risk_vb := VBoxContainer.new(); risk_vb.size_flags_horizontal = SIZE_EXPAND_FILL; risk_vb.add_theme_constant_override("separation", 2); _foot_box.add_child(risk_vb)
	risk_vb.add_child(C.make_lbl("撤离带回(武装%d%%维修 · 未用策令免损) · 失守未保全部遗失（Lv.3 预算上限 %d）" % [_maint_pct(), int((_loadout_rules.get("budget_by_grid_level", {}) as Dictionary).get("3", 6))], 12, Color("ffb3bc"), true))
	_sum_lbl = C.make_lbl("当前空仓：携带 9 件免费起手武装轻装潜入", 11, C.SUB_TXT, true); risk_vb.add_child(_sum_lbl)
	var cta_row := HBoxContainer.new(); cta_row.add_theme_constant_override("separation", 8); cta_row.size_flags_vertical = SIZE_SHRINK_CENTER; _foot_box.add_child(cta_row)
	_naked_btn = C.make_btn("轻装潜入", "dark", 13, Vector2(104, 42), _on_naked_deploy, 7.0, Vector2(10, 6)); cta_row.add_child(_naked_btn)
	_deploy_btn = C.make_btn("携装下潜 · DEPLOY", "klein", 15, Vector2(198, 42), _on_deploy, 9.0, Vector2(14, 6)); _deploy_btn.size_flags_horizontal = SIZE_EXPAND_FILL; cta_row.add_child(_deploy_btn)

	_vfx_front = Control.new(); _vfx_front.name = "ArmoryVfxFront"; _vfx_front.mouse_filter = MOUSE_FILTER_IGNORE; _vfx_front.z_index = 10
	_vfx_front.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _vfx_front.draw.connect(func() -> void: C.draw_vfx_front(_vfx_front, _cutin_age, _bursts)); add_child(_vfx_front)


func open(snapshot: Dictionary) -> void:
	sync(snapshot)
	set_viewport_metrics(get_viewport_rect().size, PlatformAdapter.get_safe_area_insets())
	var instant := reduced_motion or DisplayServer.get_name() == "headless"
	_cutin_age = -1.0 if instant else 0.0
	if not instant:
		for tile in _tiles:
			tile.trigger_sweep()
	_sell_armed_uid = 0; AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(self, true, _frame, _blur_mat, instant, not instant)


func dismiss(instant := false) -> void:
	if not visible:
		return
	var fast := instant or reduced_motion or DisplayServer.get_name() == "headless"
	_sell_armed_uid = 0; _cutin_age = -1.0; _bursts.clear()
	AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(self, false, _frame, _blur_mat, fast, not fast)


func set_viewport_metrics(vp_size: Vector2, insets: Dictionary) -> void:
	_vp_size = vp_size; _insets = insets; _apply_layout()


func _apply_layout() -> void:
	if _frame == null:
		return
	var eff := _vp_size if (_vp_size.x >= 10.0 and _vp_size.y >= 10.0) else size
	if eff.x < 10.0 or eff.y < 10.0:
		return
	var left := int(_insets.get("left", 0)); var right := int(_insets.get("right", 0))
	var top := int(_insets.get("top", 0)); var bottom := int(_insets.get("bottom", 0))
	_portrait = eff.y > eff.x * 1.05
	_short_land = (not _portrait) and (eff.y - float(top + bottom)) < 460.0
	var px := 6 if (_portrait or _short_land) else 14
	var py := 4 if _short_land else (6 if _portrait else 10)
	_frame.add_theme_constant_override("margin_left", left + px); _frame.add_theme_constant_override("margin_right", right + px)
	_frame.add_theme_constant_override("margin_top", top + py); _frame.add_theme_constant_override("margin_bottom", bottom + py)
	_root_vb.add_theme_constant_override("separation", 4 if _short_land else (6 if _portrait else 8))
	_body_split.vertical = _portrait; _body_split.add_theme_constant_override("separation", 6 if (_portrait or _short_land) else 10)
	_foot_box.vertical = _portrait; _foot_box.add_theme_constant_override("separation", 5 if _portrait else 10)
	var pad_bar := Vector2(8, 4) if _short_land else (Vector2(8, 5) if _portrait else Vector2(12, 7))
	_masthead.add_theme_stylebox_override("panel", C.make_panel_style(C.KLEIN, pad_bar))
	_footer.add_theme_stylebox_override("panel", C.make_panel_style(C.CRIMSON, pad_bar))

	_mh_row2.visible = _portrait
	_move_to(_budget_ctrl, _mh_row2 if _portrait else _mh_row1, 0 if _portrait else 2)
	_move_to(_reroll_btn, _mh_row2 if _portrait else _mh_row1, 1 if _portrait else 3)
	_budget_ctrl.size_flags_horizontal = SIZE_EXPAND_FILL if _portrait else SIZE_SHRINK_CENTER
	_budget_ctrl.custom_minimum_size = Vector2(194 if _short_land else (164 if _portrait else 256), 28 if _short_land else 32)
	_reroll_btn.custom_minimum_size = Vector2(110 if (_portrait or _short_land) else 178, 28 if _short_land else 34)
	_close_btn.custom_minimum_size = Vector2(56 if (_portrait or _short_land) else 88, 28 if _short_land else 34)
	_close_btn.text = "返回" if (_portrait or _short_land) else "返回 [Esc]"
	_title_lbl.text = "深渊军械库" if (_portrait or _short_land) else "PRE-DIVE ARMORY // 深渊军械库"
	_title_lbl.add_theme_font_size_override("font_size", 14 if (_portrait or _short_land) else 16)
	_essence_lbl.add_theme_font_size_override("font_size", 12 if (_portrait or _short_land) else 14)
	var arm: Dictionary = _snapshot.get("armory", {})
	_reroll_btn.text = ("刷新 %d (余%d)" if (_portrait or _short_land) else "刷新货架 · %d 灵髓 (余%d)") % [int(arm.get("reroll_cost", 60)), int(arm.get("rerolls_left", 5))]

	var safe_w := eff.x - float(left + right + px * 2); var safe_h := eff.y - float(top + bottom + py * 2)
	var shelf_w := safe_w - 22.0 if _portrait else safe_w * 0.59 - 24.0
	var cols := 2 if (_portrait and shelf_w < 410.0) else 3
	_shelf_grid.columns = cols
	var tile_h := 120.0 if _short_land else (152.0 if cols == 2 else (clampf((safe_h * 0.52 - 58.0) * 0.5, 160.0, 212.0) if _portrait else clampf((safe_h - 216.0) * 0.5, 164.0, 236.0)))
	for t in _tiles:
		t.custom_minimum_size = Vector2(0.0, tile_h)
	_shelf_panel.size_flags_stretch_ratio = 1.38 if _portrait else 1.56
	_detail_lbl.custom_minimum_size.y = 26 if _short_land else 38
	for b in [_equip_btn, _insure_btn, _sell_btn]:
		b.custom_minimum_size.y = 26 if _short_land else 34
	var cta_h := 30 if _short_land else (38 if _portrait else 42)
	_naked_btn.custom_minimum_size = Vector2(80 if _short_land else 104, cta_h)
	_deploy_btn.custom_minimum_size = Vector2(146 if _short_land else 198, cta_h)
	_sum_lbl.visible = not _short_land
	_budget_ctrl.queue_redraw()


func _move_to(node: Control, target: Control, idx: int) -> void:
	if node.get_parent() != target:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		target.add_child(node)
	target.move_child(node, clampi(idx, 0, target.get_child_count() - 1))


func sync(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	if _essence_lbl == null:
		return
	var arm: Dictionary = snapshot.get("armory", {})
	var essence := int(snapshot.get("currency_essence", 0))
	var active_dive := str(snapshot.get("phase", "HUB")) != "HUB"
	_essence_lbl.text = "◈ 灵髓 %d" % essence
	_reroll_btn.text = ("刷新 %d (余%d)" if (_portrait or _short_land) else "刷新货架 · %d 灵髓 (余%d)") % [int(arm.get("reroll_cost", 60)), int(arm.get("rerolls_left", 0))]
	_reroll_btn.disabled = active_dive

	var tier_u: Dictionary = arm.get("tier_unlocked", {})
	_shelf_hdr_lbl.text = "轮换货架 · 第 %d 期 (3白/2紫/1金)" % int(arm.get("shelf_cycle", 1))
	_tier_lbl.text = "素%s · 紫%s · 金%s" % ["✓" if bool(tier_u.get("WHITE", true)) else "锁",
		"✓" if bool(tier_u.get("PURPLE", false)) else "W2", "✓" if bool(tier_u.get("GOLD", false)) else "W5"]
	var shelf: Array = arm.get("shelf", [])
	for i in _tiles.size():
		_tiles[i].visible = i < shelf.size()
		if _tiles[i].visible:
			_tiles[i].set_slot(shelf[i], _module_map, _card_map, essence, active_dive)

	_rebuild_stash(arm, active_dive)
	var foot := C.format_footer(arm, active_dive)
	_sum_lbl.text = str(foot["summary"]); _deploy_btn.text = str(foot["deploy"]); _naked_btn.visible = bool(foot["show_naked"])
	_budget_ctrl.queue_redraw()


func _rebuild_stash(arm: Dictionary, active_dive: bool) -> void:
	for ch in _stash_list.get_children():
		_stash_list.remove_child(ch); ch.queue_free()
	var stash: Array = arm.get("stash", [])
	var eq_cnt := 0; var sel_item := {}
	for it in stash:
		if bool(it.get("equipped", false)): eq_cnt += 1
		if int(it.get("stash_uid", 0)) == _selected_uid: sel_item = it
	if sel_item.is_empty() and not stash.is_empty():
		sel_item = stash[0]; _selected_uid = int(sel_item.get("stash_uid", 0))
	elif stash.is_empty():
		_selected_uid = 0

	_stash_hdr_lbl.text = "仓存 %d/%d · 已携 %d · 险 %d/%d" % [stash.size(), int(arm.get("stash_max", 16)), eq_cnt,
		1 if int(arm.get("insured_uid", 0)) > 0 else 0, int(arm.get("max_insured", 1))]
	if stash.is_empty():
		var empty := C.make_lbl("仓存空置 · 点选左侧货架购入武装或策令（自动装备），也可空仓轻装潜入。", 12, C.SUB_TXT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; empty.custom_minimum_size.y = 48; _stash_list.add_child(empty)
	else:
		for it in stash:
			_stash_list.add_child(C.make_stash_row(it, int(it.get("stash_uid", 0)) == _selected_uid, _short_land, _module_map, _card_map, select_stash_uid))

	var has_item := not sel_item.is_empty()
	if not has_item or int(sel_item.get("stash_uid", 0)) != _sell_armed_uid:
		_sell_armed_uid = 0
	for b in [_equip_btn, _insure_btn, _sell_btn]:
		b.disabled = active_dive or not has_item
	var det := C.format_detail(sel_item, active_dive, _module_map, _card_map, _prem_pct(), _ref_pct())
	_detail_lbl.text = str(det["text"]); _equip_btn.text = str(det["equip"]); _insure_btn.text = str(det["insure"])
	if _sell_armed_uid > 0:
		_sell_btn.text = "确认出售 +%d" % int(sel_item.get("sell_value", 0))
		var warn_sb := TechChrome.make_chamfer("dark", 6.0, Vector2(6, 4), C.CRIMSON)
		warn_sb.fill_color = Color("3a121c", 0.96)
		_sell_btn.add_theme_stylebox_override("normal", warn_sb)
		_sell_btn.add_theme_stylebox_override("hover", warn_sb)
		_sell_btn.add_theme_color_override("font_color", Color("ffb3bc"))
		_sell_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	else:
		_sell_btn.text = str(det["sell"])
		TechChrome.style_button(_sell_btn, "dark", 6.0, Vector2(6, 4))
		var dis_sb := TechChrome.make_chamfer("dark", 6.0, Vector2(6, 4), Color("3d4c66"))
		dis_sb.fill_color = Color("101828", 0.90)
		_sell_btn.add_theme_stylebox_override("disabled", dis_sb)
		_sell_btn.add_theme_color_override("font_disabled_color", Color("7a8ca8"))
	_insure_btn.tooltip_text = "投保预付 %d%% 不可退；城门失守且未消耗时退还 %d%% 灵髓，物品仍遗失。" % [_prem_pct(), _ref_pct()]


func _draw_budget() -> void:
	var arm: Dictionary = _snapshot.get("armory", {})
	C.draw_budget_pips(_budget_ctrl, int(arm.get("budget_used", 0)), int(arm.get("budget_max", 3)),
		int(arm.get("equipped_cards", 0)), int(arm.get("max_equipped_cards", 4)), _portrait or _short_land)


func _process(delta: float) -> void:
	if not visible:
		return
	var dirty_fx := false
	if _cutin_age >= 0.0:
		_cutin_age += delta; dirty_fx = true
		if _cutin_age >= 18.0 / 30.0: _cutin_age = -1.0
	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i]["age"] = float(_bursts[i]["age"]) + delta; dirty_fx = true
		if float(_bursts[i]["age"]) >= float(_bursts[i]["dur"]): _bursts.remove_at(i)
	for tile in _tiles:
		if tile.visible: tile.step_fx(delta, reduced_motion)
	if dirty_fx and _vfx_front != null:
		_vfx_front.queue_redraw()


func handle_sim_events(events: Array) -> bool:
	var mutated := false
	for evt in events:
		var etype := str(evt.get("type", "")); var p: Dictionary = evt.get("payload", {})
		match etype:
			"EVT_LOADOUT_BOUGHT":
				mutated = true; _selected_uid = int(p.get("stash_uid", _selected_uid))
				AudioManager.play_sfx("sfx_upgrade", 1.12, -1.5)
				_spawn_tile_burst(int(p.get("slot_index", 0)), C.GOLD if str(p.get("rarity", "")) == "GOLD" else C.CYAN)
			"EVT_LOADOUT_REROLLED":
				mutated = true; AudioManager.play_sfx("sfx_pick", 1.14, -1.0)
				if not reduced_motion and DisplayServer.get_name() != "headless":
					for tile in _tiles: tile.trigger_sweep()
			"EVT_LOADOUT_EQUIPPED", "EVT_LOADOUT_UNEQUIPPED":
				mutated = true; AudioManager.play_sfx("sfx_place" if etype == "EVT_LOADOUT_EQUIPPED" else "sfx_pick", 1.05, -2.0)
			"EVT_LOADOUT_INSURED":
				mutated = true; AudioManager.play_sfx("sfx_insure", 1.15 if bool(p.get("insured", false)) else 0.9, -1.0)
			"EVT_LOADOUT_SOLD":
				mutated = true; AudioManager.play_sfx("sfx_refine", 0.95, -2.0)
	return mutated


func _spawn_tile_burst(slot_idx: int, col: Color) -> void:
	if reduced_motion or DisplayServer.get_name() == "headless" or slot_idx < 0 or slot_idx >= _tiles.size():
		return
	var r := _tiles[slot_idx].get_global_rect()
	_bursts.append({"pos": get_global_transform_with_canvas().affine_inverse() * r.get_center(),
		"size": maxf(180.0, r.size.x * 1.18), "color": col, "age": 0.0, "dur": 18.0 / 30.0})


func _dispatch(cmd: String, payload: Dictionary) -> void:
	if _dispatch_cb.is_valid(): _dispatch_cb.call(cmd, payload)


func _on_shelf_clicked(slot_idx: int) -> void:
	AudioManager.play_ui_click()
	_dispatch("CMD_LOADOUT_BUY", {"slot_index": slot_idx, "auto_equip": true})
func _on_reroll() -> void: _dispatch("CMD_LOADOUT_REROLL", {})
func _on_sell_selected() -> void:
	if _selected_uid <= 0: return
	var it := _selected_item()
	var rarity := str(it.get("rarity", "WHITE"))
	if rarity in ["PURPLE", "GOLD"] and _sell_armed_uid != _selected_uid:
		_sell_armed_uid = _selected_uid
		if _toast_cb.is_valid(): _toast_cb.call("高阶战备 · 再次点击确认出售", 2.0)
		_rebuild_stash(_snapshot.get("armory", {}), str(_snapshot.get("phase", "HUB")) != "HUB")
		return
	_sell_armed_uid = 0
	_dispatch("CMD_LOADOUT_SELL", {"stash_uid": _selected_uid})


func select_stash_uid(uid: int) -> void:
	if uid != _selected_uid:
		_sell_armed_uid = 0
	_selected_uid = uid
	if not _snapshot.is_empty():
		_rebuild_stash(_snapshot.get("armory", {}), str(_snapshot.get("phase", "HUB")) != "HUB")


func _selected_item() -> Dictionary:
	for it in (_snapshot.get("armory", {}) as Dictionary).get("stash", []):
		if int(it.get("stash_uid", 0)) == _selected_uid: return it
	return {}


func _on_toggle_equip() -> void:
	var it := _selected_item()
	if not it.is_empty():
		_dispatch("CMD_LOADOUT_UNEQUIP" if bool(it.get("equipped", false)) else "CMD_LOADOUT_EQUIP", {"stash_uid": _selected_uid})


func _on_toggle_insure() -> void:
	var it := _selected_item()
	if not it.is_empty():
		_dispatch("CMD_LOADOUT_INSURE", {"stash_uid": _selected_uid, "insured": not bool(it.get("insured", false))})


func _on_naked_deploy() -> void:
	var arm: Dictionary = _snapshot.get("armory", {})
	if int(arm.get("insured_uid", 0)) > 0:
		if _toast_cb.is_valid(): _toast_cb.call("含已投保战备，请先手动卸下以确认放弃保单", 2.4)
		return
	for it in arm.get("stash", []):
		if bool(it.get("equipped", false)):
			_dispatch("CMD_LOADOUT_UNEQUIP", {"stash_uid": int(it["stash_uid"])})
	_on_deploy()


func _on_deploy() -> void:
	dismiss(true)
	if _deploy_cb.is_valid(): _deploy_cb.call()


func get_shelf_tiles() -> Array[LoadoutItemTile]: return _tiles
func get_selected_uid() -> int: return _selected_uid
func get_section_rects() -> Array[Rect2]:
	return [_masthead.get_global_rect(), _shelf_panel.get_global_rect(), _stash_panel.get_global_rect(), _footer.get_global_rect()]
