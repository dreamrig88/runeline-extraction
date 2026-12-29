class_name BattleOverlays
extends RefCounted
## Reward, Run Summary, and Field Manual overlays (M16 Obsidian Editorial Proof).

const Diagnosis := preload("res://ui/RunDiagnosis.gd")
const Guide := preload("res://ui/BuildGuide.gd")
const ArsenalOverlay := preload("res://ui/ArsenalRequisitionOverlay.gd")
const ClearBanner := preload("res://ui/StageClearBanner.gd")
const Seal := preload("res://ui/ArrivalSeal.gd")

const BP_PAPER := Color("f3f1eb")
const BP_SUB := Color("8792a6")
const BP_CYAN := Color("d9e4f5")
const BP_GOLD := Color("cfa354")
const BP_GOLD_HI := Color("f0d394")
const BP_VERM := Color("eb6370")

var reward_overlay: ColorRect
var reward_view: ArsenalRequisitionOverlay
var summary_overlay: ColorRect
var help_overlay: ColorRect

var _summary_panel: PanelContainer
var _receipt_fit := 1.0
var _summary_split := BoxContainer.new()
var _receipt_scroll := preload("res://ui/CampaignScroll.gd").new()
var _receipt := VBoxContainer.new()
var _last_receipt := {}
var _reduced := false
var _summary_title_lbl: Label
var _summary_body_lbl: Label
var _loadout_strip: PanelContainer
var _loadout_lbl: Label
var _earnings: Label
var _summary_hash_lbl: Label
var _details := Button.new()
var _cargo := HBoxContainer.new()
var _diagnosis: PanelContainer
var _stage_banner: PanelContainer
var _help_panel: PanelContainer
var _help_scroll: ScrollContainer
var _help_title := Label.new()
var _help_close := Button.new()
var _help_tabs: Array[Button] = []
var _help_pages: Array[Label] = []
var _viewport_size := Vector2(1280, 720)
var _insets := {"top": 0, "bottom": 0, "left": 0, "right": 0}

func build(parent: Control, rules: Dictionary, on_confirm_summary: Callable,
		cards_rules: Dictionary = {}, loadout_rules: Dictionary = {}) -> void:
	var c_rules := cards_rules if not cards_rules.is_empty() else (PlatformAdapter.load_json_resource("res://data/cards.json").get("card_rules", {}) as Dictionary)
	var l_rules := loadout_rules if not loadout_rules.is_empty() else (PlatformAdapter.load_json_resource("res://data/loadout.json").get("loadout_rules", {}) as Dictionary)
	_build_reward(parent)
	_build_summary(parent, on_confirm_summary)
	_build_help(parent, rules, c_rules, l_rules)

func _build_reward(parent: Control) -> void:
	reward_view = ArsenalOverlay.new()
	reward_overlay = reward_view
	parent.add_child(reward_view)

func _draw_chrome(panel: PanelContainer, mark: String, accent: Color) -> void:
	var sz := panel.size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	panel.draw_rect(Rect2(1.0, 1.0, maxf(0.0, sz.x - 11.0), 2.0), accent)
	ClearBanner.ticks(panel, Rect2(Vector2.ZERO, sz), Color(BP_PAPER, 0.26), 9.0, 3.5)
	ClearBanner.ink(panel, mark, Vector2(0, sz.y - 54.0), int(clampf(sz.x * 0.14, 48.0, 96.0)), Color(BP_PAPER, 0.042), HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 16.0)

func _build_summary(parent: Control, on_confirm_summary: Callable) -> void:
	summary_overlay = ColorRect.new()
	summary_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(summary_overlay, Color(0.028, 0.038, 0.068, 0.78))
	summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(summary_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	summary_overlay.add_child(center)
	_summary_panel = PanelContainer.new()
	_summary_panel.add_theme_stylebox_override("panel", ClearBanner.plate("obsidian", 9.0, Vector2(22, 18), Color.TRANSPARENT))
	_summary_panel.draw.connect(func() -> void: _draw_chrome(_summary_panel, "CLEAR", Color(BP_PAPER, 0.62)))
	center.add_child(_summary_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_summary_panel.add_child(vb)
	_summary_title_lbl = Label.new()
	_summary_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_summary_title_lbl)
	vb.add_child(_summary_split)
	_summary_split.add_theme_constant_override("separation", 12)
	_stage_banner = ClearBanner.build()
	_stage_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_banner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_summary_split.add_child(_stage_banner)
	_receipt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_receipt_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_split.add_child(_receipt_scroll)
	_receipt.add_theme_constant_override("separation", 10)
	_receipt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_receipt_scroll.add_child(_receipt)
	for el in [_receipt, _stage_banner, _summary_title_lbl]:
		el.minimum_size_changed.connect(_fit_receipt)
	_earnings = Label.new()
	_earnings.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_earnings.add_theme_stylebox_override("normal", ClearBanner.plate("brass", 6.0, Vector2(12, 10), BP_GOLD))
	_earnings.add_theme_color_override("font_color", BP_GOLD_HI)
	_earnings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_earnings.resized.connect(_wrap_total)
	_receipt.add_child(_earnings)
	_summary_body_lbl = Label.new()
	_summary_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body_lbl.add_theme_font_size_override("font_size", 15)
	_summary_body_lbl.add_theme_color_override("font_color", BP_PAPER)
	_receipt.add_child(_summary_body_lbl)
	_loadout_strip = PanelContainer.new()
	_loadout_strip.name = "LoadoutReceiptStrip"
	_loadout_strip.visible = false
	_loadout_strip.add_theme_stylebox_override("panel", ClearBanner.plate("obsidian", 6.0, Vector2(10, 6), BP_GOLD))
	_receipt.add_child(_loadout_strip)
	_loadout_lbl = Label.new()
	_loadout_lbl.name = "LoadoutReceiptLabel"
	_loadout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loadout_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loadout_lbl.add_theme_font_size_override("font_size", 13)
	_loadout_lbl.add_theme_color_override("font_color", BP_PAPER)
	_loadout_strip.add_child(_loadout_lbl)
	_diagnosis = Diagnosis.card()
	_receipt.add_child(_diagnosis)
	var row := HBoxContainer.new()
	_receipt.add_child(row)
	_cargo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_cargo)
	_details.text = "战局详情  +"
	_details.toggle_mode = true
	_details.custom_minimum_size = Vector2(96, 40)
	ClearBanner.style_btn(_details, "obsidian", 5.0, Vector2(10, 4))
	_details.toggled.connect(func(open: bool) -> void:
		AudioManager.play_ui_click()
		_summary_hash_lbl.visible = open
		if open: _receipt_scroll.ensure_control_visible.call_deferred(_summary_hash_lbl)
		_details.text = "收起详情  −" if open else "战局详情  +"
	)
	row.add_child(_details)
	_summary_hash_lbl = Label.new()
	_summary_hash_lbl.hide()
	_summary_hash_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_hash_lbl.add_theme_font_size_override("font_size", 11)
	_summary_hash_lbl.add_theme_color_override("font_color", BP_SUB)
	_receipt.add_child(_summary_hash_lbl)
	var ok_btn := Button.new()
	ok_btn.custom_minimum_size = Vector2(0, 48)
	ok_btn.text = "收下灵髓，返回主页"
	ok_btn.add_theme_font_size_override("font_size", 16)
	ClearBanner.style_btn(ok_btn, "klein", 7.0, Vector2(14, 8))
	ok_btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	ok_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if on_confirm_summary.is_valid():
			on_confirm_summary.call()
	)
	vb.add_child(ok_btn)

func _build_help(parent: Control, rules: Dictionary, c_rules: Dictionary, l_rules: Dictionary) -> void:
	help_overlay = ColorRect.new()
	help_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(help_overlay, Color(0.028, 0.038, 0.068, 0.78))
	help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(help_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_overlay.add_child(center)
	_help_panel = PanelContainer.new()
	_help_panel.custom_minimum_size = Vector2(720, 0)
	_help_panel.add_theme_stylebox_override("panel", ClearBanner.plate("obsidian", 9.0, Vector2(20, 18), Color.TRANSPARENT))
	_help_panel.draw.connect(func() -> void: _draw_chrome(_help_panel, "MANUAL", Color(BP_PAPER, 0.56)))
	center.add_child(_help_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	_help_panel.add_child(stack)
	_help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.heading(_help_title, 20)
	_help_title.add_theme_color_override("font_color", BP_PAPER)
	_help_title.add_theme_stylebox_override("normal", ClearBanner.plate("obsidian_hdr", 6.0, Vector2(12, 8)))
	stack.add_child(_help_title)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	stack.add_child(tabs)
	for tab_name in ["阵眼连线", "交战过载", "护航带出", "策令征调", "战备军械"]:
		var tab := Button.new()
		tab.text = tab_name
		tab.custom_minimum_size.y = 40
		tab.add_theme_font_size_override("font_size", 14)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
		tab.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_show_help_page(_help_tabs.find(tab))
		)
		_help_tabs.append(tab)
		tabs.add_child(tab)
	_help_scroll = ScrollContainer.new()
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_help_scroll)
	var hz := int(rules.get("tick_hz", 20))
	var mults: Dictionary = rules.get("extract_multipliers_milli", {})
	var m2 := float(int(mults.get("2", 1700))) / 1000.0
	var m10 := float(int(mults.get("10", 20000))) / 1000.0
	var gain := int(rules.get("overload_heat_gain_milli", 450)) / 10
	var budgets: Dictionary = l_rules.get("budget_by_grid_level", {})
	var unlocks: Dictionary = l_rules.get("unlock_best_wave_by_rarity", {})
	var pages := [
		[
			"从产源出发，沿蓝线接通炮台或奇物。",
			"灵石炉 → 催化器 → 炮台\n灵石炉 → 精炼器 → 奇物",
			"点选后再点落格，或直接拖动。金色标记推荐格。从暂存栏换入时，原组件退回暂存。选中后可收回，鼠标也可右键卸回。",
			"四种流派可共存。棱镜和破甲蚀刻仪应对重甲，暴伤共鸣核强化雷链，疾风调谐器加速群攻，炼金坩埚紧挨奇物。",
			"工坊可逐步解封至 8 × 6，支持保存 3 套蓝图。",
		],
		[
			"轻点接通炮台的支路，即可强化这一路的炮台。",
			"每场 %d 次，伤害 ×%.2f，持续 %d 秒，冷却 %d 秒。计时随倍速加快，归航固定 1×。" % [
				int(rules.get("overload_max_charges_per_wave", 3)), float(int(rules.get("overload_dmg_mult_milli", 1850))) / 1000.0,
				int(rules.get("overload_duration_ticks", 60)) / hz, int(rules.get("overload_cooldown_ticks", 80)) / hz],
			"每次升温 %d%%，每秒散热 %d%%。冷却结束后，热量还要低于 %d%% 才能安全启动。" % [
				gain, int(rules.get("overload_heat_decay_milli", 2)) * hz / 10, 100 - gain],
			"热量达到 100% 会熔断。强化取消，中间模块离线一件，战后恢复。产源和奇物安全。",
			"建议留一次过载，在追兵逼近城门时使用。",
		],
		[
			"只有阵眼内的奇物能带出，暂存栏里的会留下。",
			"每过偶数波可归航。守住城门 %d 秒即可带出，装载越多追兵越快。归航中仍能过载。过 W10 后可继续挑战无尽深渊。" % (int(rules.get("extraction_duration_ticks", 400)) / hz),
			"护航判定（W1 起生效）：奇物须置于通电格，或紧邻已通电的产源/催化/精炼模块，并随阵赢过至少一波，才享护航倍率（W2 ×%.1f → W10 ×%.1f）。归航不增加护航波次，临时装入只算基础精炼值。" % [m2, m10],
			"失守仅救上锁奇物，赔撤离估值六成，基础估值封顶。琉璃盏遇城门受损会碎裂折半，虚空星核不能上锁。",
			"古玉易精炼，血玉削弱相邻炮台，铜铃增强敌人，镇魂印修复城门，双生灵璧靠近其他奇物可增值，龙渊金印是稀有重宝。",
		],
		[
			"第 %d 波解锁策令征调（若在军械库携行策令，第 1 波即可使用）。" % int(c_rules.get("unlock_wave", 2)),
			"每波提供 %d 次三选一征调，手牌上限 %d 张，释放间隔 %.1f 秒。热量达 %d%% 以上进入红区，策令效果强化。" % [
				int(c_rules.get("draft_charges_per_wave", 2)), int(c_rules.get("hand_max", 4)),
				float(int(c_rules.get("card_gcd_ticks", 16))) / float(hz), int(c_rules.get("redline_heat_milli", 550)) / 10],
			"连续 %d 次选牌未出金必触发保底。跳过本轮可泄热 %d%%（需热量≥10%%）并积攒 %d%% 共鸣（上限 %d%%，提升紫/金出现率）。" % [
				int(c_rules.get("gold_pity_threshold", 3)), int(c_rules.get("skip_vent_milli", 150)) / 10,
				int(c_rules.get("skip_resonance_milli", 100)) / 10, int(c_rules.get("resonance_cap_milli", 300)) / 10],
			"手牌满时选中新策令可替换任意槽位；过热熔断期间策令仍受热量阈值约束，注意留泄压手段。",
		],
		[
			"下潜前可在深渊军械库购入武装与策令，轮换货架固定 3 白 / 2 紫 / 1 金（紫品需通 W%d，金品需通 W%d）。" % [
				int(unlocks.get("PURPLE", 2)), int(unlocks.get("GOLD", 5))],
			"仓存上限 %d 件，每期最多刷新 %d 次（每次 %d 灵髓）。随阵眼扩容等级提升，携行预算从 Lv.0 的 %d 点升至 Lv.3 的 %d 点。" % [
				int(l_rules.get("stash_max", 16)), int(l_rules.get("max_rerolls_per_cycle", 5)),
				int(l_rules.get("reroll_cost", 60)), int(budgets.get("0", 3)), int(budgets.get("3", 6))],
			"战备险：每局最多投保 1 件已装备战备，预付原价 %d%% 保费；若城门失守且该战备未被消耗，退赔原价 %d%%（物品仍遗失）。" % [
				int(l_rules.get("insurance_premium_milli", 120)) / 10, int(l_rules.get("insurance_refund_milli", 700)) / 10],
			"安全撤离时武装需扣原价 %d%% 维修费，未使用策令免损带回；出售仓存战备返还原价 %d%%（紫/金需二次确认防误卖）。" % [
				int(l_rules.get("maintenance_fee_milli", 150)) / 10, int(l_rules.get("sellback_milli", 500)) / 10],
		],
	]
	for paragraphs in pages:
		var page := Label.new()
		page.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_font_size_override("font_size", 15)
		page.add_theme_color_override("font_color", BP_PAPER)
		page.add_theme_constant_override("line_spacing", 4)
		page.text = "\n\n".join(paragraphs)
		_help_scroll.add_child(page)
		_help_pages.append(page)
	_help_close.custom_minimum_size.y = 48
	_help_close.add_theme_font_size_override("font_size", 16)
	ClearBanner.style_btn(_help_close, "klein", 7.0, Vector2(14, 8))
	_help_close.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	_help_close.pressed.connect(close_help)
	help_overlay.set_meta(&"_td_focus", _help_close)
	stack.add_child(_help_close)

func _show_help_page(index: int) -> void:
	var idx := clampi(index, 0, _help_pages.size() - 1)
	for i in _help_tabs.size():
		_help_pages[i].visible = i == idx
		ClearBanner.style_btn(_help_tabs[i], "tab_on" if i == idx else "obsidian", 5.0, Vector2(6, 6))
	_help_scroll.scroll_vertical = 0

func _wrap_total() -> void:
	var flat := _earnings.text.replace("\n= ", " = ")
	var width := _earnings.get_theme_font("font").get_string_size(flat, HORIZONTAL_ALIGNMENT_LEFT, -1, _earnings.get_theme_font_size("font_size")).x
	_earnings.text = flat.replace(" = ", "\n= ") if width + 28 > _earnings.size.x else flat

func _fit_receipt() -> void:
	# Keep title, unlock and confirmation pinned. Allow only the receipt to scroll.
	var limit := (_viewport_size.y - 2.0 * maxf(_insets.get("top", 0), _insets.get("bottom", 0))) * _receipt_fit - 134.0
	limit -= _summary_title_lbl.get_combined_minimum_size().y
	if _summary_split.vertical and _stage_banner.visible:
		limit -= _stage_banner.get_combined_minimum_size().y + 12.0
	_receipt_scroll.custom_minimum_size.y = minf(_receipt.get_combined_minimum_size().y, maxf(60, limit))

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	_viewport_size = viewport_size
	_insets = insets
	if reward_view != null:
		reward_view.set_viewport_metrics(viewport_size, insets)
	if _summary_panel == null:
		return
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var avail_h := maxf(360.0, viewport_size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)) - 28.0)
	var safe_w := viewport_size.x - 2.0 * maxf(insets.get("left", 0), insets.get("right", 0)) - 20.0
	# Match the real display scale without letting the modal tween reset it.
	var center := _summary_panel.get_parent() as CenterContainer
	var fit := float(summary_overlay.get_window().size.x) / maxf(1, viewport_size.x)
	_receipt_fit = maxf(minf(fit, 1), maxf(352.0 / viewport_size.y, 328.0 / viewport_size.x))
	center.scale = Vector2.ONE / _receipt_fit
	center.set_anchor_and_offset(SIDE_RIGHT, _receipt_fit, 0.0)
	center.set_anchor_and_offset(SIDE_BOTTOM, _receipt_fit, 0.0)
	safe_w = (safe_w + 20) * _receipt_fit - 20
	var split := safe_w >= 660.0 and avail_h * _receipt_fit < 520.0
	_summary_split.vertical = not split
	_summary_panel.custom_minimum_size.x = minf(816.0 if split else 580.0, safe_w)
	_summary_title_lbl.add_theme_font_size_override("font_size", 19 if safe_w < 540.0 or split else 24)
	_earnings.add_theme_font_size_override("font_size", 15 if safe_w < 540.0 or split else 19)
	_fit_receipt()
	_help_panel.custom_minimum_size.x = minf(760.0, avail_w)
	_help_scroll.custom_minimum_size.y = minf(374.0 if avail_w < 640.0 else 300.0, avail_h - 235.0)
	for tab in _help_tabs:
		tab.add_theme_font_size_override("font_size", 12 if avail_w < 540.0 else 14)
	_summary_panel.reset_size()
	_help_panel.reset_size()

func set_reduced_motion(reduced: bool) -> void:
	_reduced = reduced
	if reward_view != null:
		reward_view.reduced_motion = reduced

func open_help(combat_speed: int = 0, returning := false) -> void:
	var context := "归航" if returning else "交战"
	_help_title.text = "%s已暂停    /    档案手册" % context if combat_speed > 0 else "灵纹产线    /    档案手册"
	_help_close.text = "继续%s    ·    %d×" % [context, combat_speed] if combat_speed > 0 else "合上档案"
	_show_help_page(2 if returning else (1 if combat_speed > 0 else 0))
	set_viewport_metrics(_viewport_size, _insets)
	AudioManager.play_ui_open()
	TransitionDirector.set_modal_open(help_overlay, true, null, null, false, true)

func close_help() -> void:
	AudioManager.play_ui_close()
	TransitionDirector.set_modal_open(help_overlay, false, null, null, false, true)

func hide_battle_modals_instant() -> void:
	if reward_view != null:
		reward_view.hide_instant()
	TransitionDirector.set_modal_open(reward_overlay, false, null, null, true)
	TransitionDirector.set_modal_open(summary_overlay, false, null, null, true)

func refresh_reward(reward_event: Dictionary, snapshot: Dictionary, module_map: Dictionary,
		relic_map: Dictionary, _icon_provider: Callable, on_pick_offer: Callable) -> void:
	Guide.record_wave(snapshot)
	if reward_view != null:
		reward_view.present_reward(reward_event, snapshot, module_map, relic_map, on_pick_offer)
	set_viewport_metrics(_viewport_size, _insets)

func show_receipt(receipt: Dictionary, reduced: bool, icons: Callable) -> void:
	# A saved receipt never replays the arrival.
	if reduced or DisplayServer.get_name() == "headless":
		return
	var seal := Seal.new()
	summary_overlay.get_parent().add_child(seal)
	seal.begin(receipt, icons)

func _receipt_icons(src: Dictionary, icons: Callable, relics: Dictionary) -> void:
	for child in _cargo.get_children():
		_cargo.remove_child(child)
		child.queue_free()
	var entries: Array = src.get("payouts", [])
	for item in entries.slice(0, 6):
		var icon := TextureRect.new()
		icon.texture = icons.call(int(item.template_id))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(24, 30)
		icon.tooltip_text = "%s  +%d 灵髓" % [relics[int(item.template_id)].name, item.amount]
		_cargo.add_child(icon)
	if entries.size() > 6:
		var more := Label.new()
		more.text = "+%d" % (entries.size() - 6)
		_cargo.add_child(more)

func refresh_summary(summary_event: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary, icons: Callable) -> void:
	var src: Dictionary = summary_event if not summary_event.is_empty() else snapshot.get("summary", {})
	if TransitionDirector.is_modal_open(summary_overlay) and _last_receipt == src:
		return
	_last_receipt = src
	_receipt_scroll.scroll_vertical = 0
	var out := str(src.get("outcome", "EXTRACTED_EARLY"))
	var cr: Variant = src.get("campaign_result", {})
	if out == "EXTRACTED_FULL" and cr is Dictionary and cr.get("stage_cleared", false):
		out = "STAGE_CLEARED"
	var cw := int(src.get("completed_waves", 0))
	var mult := float(int(src.get("multiplier_milli", 1000))) / 1000.0
	var raw_sec: Variant = src.get("relics_secured", 0)
	var raw_lost: Variant = src.get("relics_lost", 0)
	var sec: int = (raw_sec as Array).size() if typeof(raw_sec) == TYPE_ARRAY else int(raw_sec)
	var lost: int = (raw_lost as Array).size() if typeof(raw_lost) == TYPE_ARRAY else int(raw_lost)
	if raw_sec is Array:
		Guide.record_relics(snapshot, raw_sec)
	_details.button_pressed = false
	_receipt_icons(src, icons, relics)
	match out:
		"STAGE_CLEARED":
			_summary_title_lbl.text = "战役通关    /    STAGE CLEARED"
			_summary_title_lbl.add_theme_color_override("font_color", BP_GOLD_HI)
		"EXTRACTED_FULL":
			_summary_title_lbl.text = "深渊凯旋    /    EXTRACTED"
			_summary_title_lbl.add_theme_color_override("font_color", BP_CYAN)
		"EXTRACTED_EARLY":
			_summary_title_lbl.text = "安全撤离    /    EXTRACTED"
			_summary_title_lbl.add_theme_color_override("font_color", BP_PAPER)
		_:
			_summary_title_lbl.text = "城门失守    /    BREACHED"
			_summary_title_lbl.add_theme_color_override("font_color", BP_VERM)
	if out != "STAGE_CLEARED" and src.get("combat", {}).get("extraction", false):
		_summary_title_lbl.text = "归航失守    /    BREACHED" if out == "FAILED_VAULT_ONLY" else "归航凯旋    /    EXTRACTED"
	var rate := "护航 ×%.1f    /    未护航 ×1" % mult
	if out == "FAILED_VAULT_ONLY":
		rate = "保险抢救 · 撤离估值六成，基础估值封顶"
	if src.get("legacy_receipt", false):
		rate = "旧档结算 ×%.1f" % mult
	_earnings.text = Seal.breakdown(src)
	_wrap_total()
	var stock := "带出 %d 件    /    暂存未带出 %d 件" % [sec, lost]
	if out == "FAILED_VAULT_ONLY":
		stock = "保险救回 %d 件    /    共损失 %d 件" % [sec, lost]
	_summary_body_lbl.text = "%s %d 波    /    %s\n%s" % ["无尽已过" if cw > 10 else "已过", cw, stock, rate]
	var ls: Dictionary = src.get("loadout_settlement", {})
	var l_cnt := int(ls.get("carried_count", 0))
	_loadout_strip.visible = l_cnt > 0
	if l_cnt > 0:
		_loadout_lbl.text = "战备结算  //  带回 %d · 消耗 %d · 遗失 %d · 维修 -%d · 险赔 +%d" % [
			(ls.get("returned", []) as Array).size(), (ls.get("consumed", []) as Array).size(),
			(ls.get("lost", []) as Array).size(), int(ls.get("maintenance_fee", 0)),
			int(ls.get("insured_refund_total", 0))]
	Diagnosis.render(_diagnosis, src, snapshot, modules, relics)
	ClearBanner.render(_stage_banner, cr as Dictionary if cr is Dictionary else {}, modules, icons, _reduced)
	_fit_receipt()
	_summary_hash_lbl.text = "战局校验  /  %s" % str(src.get("state_hash", ""))
