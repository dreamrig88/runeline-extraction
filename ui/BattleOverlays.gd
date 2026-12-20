class_name BattleOverlays
extends RefCounted
## Reward, Run Summary, and Field Manual overlays extracted from scenes/Main.gd (M1-3).

const Diagnosis := preload("res://ui/RunDiagnosis.gd")
const Guide := preload("res://ui/BuildGuide.gd")

var reward_overlay: ColorRect
var summary_overlay: ColorRect
var help_overlay: ColorRect

var _reward_panel: PanelContainer
var _reward_scroll: ScrollContainer
var _reward_vb: VBoxContainer
var _reward_title := Label.new()
var _reward_loot := HBoxContainer.new()
var _reward_height_cap := 600.0
var _reward_cards_box: VBoxContainer
var _summary_panel: PanelContainer
var _summary_title_lbl: Label
var _summary_body_lbl: Label
var _earnings: Label
const Seal := preload("res://ui/ArrivalSeal.gd")
var _summary_hash_lbl: Label
var _details := Button.new()
var _cargo := HBoxContainer.new()
var _diagnosis: PanelContainer
var _help_panel: PanelContainer
var _help_scroll: ScrollContainer
var _help_title := Label.new()
var _help_close := Button.new()
var _help_tabs: Array[Button] = []
var _help_pages: Array[Label] = []
var _viewport_size := Vector2(1280, 720)
var _insets := {"top": 0, "bottom": 0, "left": 0, "right": 0}

func build(parent: Control, rules: Dictionary, on_confirm_summary: Callable) -> void:
	_build_reward(parent)
	_build_summary(parent, on_confirm_summary)
	_build_help(parent, rules)

func _build_reward(parent: Control) -> void:
	reward_overlay = ColorRect.new()
	reward_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(reward_overlay, Color(0.05, 0.08, 0.16, 0.58))
	reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(reward_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reward_overlay.add_child(center)

	_reward_panel = PanelContainer.new()
	_reward_panel.custom_minimum_size = Vector2(784, 0)
	_reward_panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 16, 7))
	center.add_child(_reward_panel)

	_reward_scroll = ScrollContainer.new()
	_reward_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reward_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_reward_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reward_panel.add_child(_reward_scroll)

	_reward_vb = VBoxContainer.new()
	_reward_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reward_vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_reward_vb.add_theme_constant_override("separation", 12)
	_reward_vb.resized.connect(_fit_reward)
	_reward_scroll.add_child(_reward_vb)
	var vb := _reward_vb

	_reward_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.heading(_reward_title, 19)
	_reward_title.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_reward_title.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN, ThemeFactory.COL_INK, 0, 0, 9))
	vb.add_child(_reward_title)

	var loot := PanelContainer.new()
	loot.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_OCHRE_BG, ThemeFactory.COL_OCHRE, 0, 0, 8))
	vb.add_child(loot)
	_reward_loot.alignment = BoxContainer.ALIGNMENT_CENTER
	_reward_loot.add_theme_constant_override("separation", 10)
	loot.add_child(_reward_loot)
	var choice := Label.new()
	choice.text = "另选 1 件组件，一同收入暂存    /    金点为推荐位"
	choice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice.add_theme_font_size_override("font_size", 16)
	vb.add_child(choice)

	_reward_cards_box = VBoxContainer.new()
	_reward_cards_box.add_theme_constant_override("separation", 12)
	vb.add_child(_reward_cards_box)

func _build_summary(parent: Control, on_confirm_summary: Callable) -> void:
	summary_overlay = ColorRect.new()
	summary_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(summary_overlay, Color(0.05, 0.08, 0.16, 0.60))
	summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(summary_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	summary_overlay.add_child(center)

	_summary_panel = PanelContainer.new()
	_summary_panel.custom_minimum_size = Vector2(580, 0)
	_summary_panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 20, 7))
	center.add_child(_summary_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_summary_panel.add_child(vb)

	_summary_title_lbl = Label.new()
	_summary_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title_lbl.add_theme_font_size_override("font_size", 24)
	vb.add_child(_summary_title_lbl)

	_earnings = Label.new()
	_earnings.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_earnings.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 0, 10))
	_earnings.add_theme_color_override("font_color", Color("d4a853"))
	_earnings.add_theme_font_size_override("font_size", 26)
	vb.add_child(_earnings)

	_summary_body_lbl = Label.new()
	_summary_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body_lbl.add_theme_font_size_override("font_size", 18)
	_summary_body_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK)
	vb.add_child(_summary_body_lbl)

	_diagnosis = Diagnosis.card()
	vb.add_child(_diagnosis)

	var row := HBoxContainer.new()
	vb.add_child(row)
	_cargo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_cargo)
	_details.text = "战局详情  +"
	_details.toggle_mode = true
	_details.custom_minimum_size = Vector2(120, 38)
	_details.toggled.connect(func(open: bool) -> void:
		_summary_hash_lbl.visible = open
		_details.text = "收起详情  −" if open else "战局详情  +"
	)
	row.add_child(_details)
	_summary_hash_lbl = Label.new()
	_summary_hash_lbl.hide()
	_summary_hash_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_hash_lbl.add_theme_font_size_override("font_size", 11)
	_summary_hash_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	vb.add_child(_summary_hash_lbl)

	var ok_btn := Button.new()
	ok_btn.custom_minimum_size = Vector2(0, 50)
	ok_btn.text = "收下灵髓，返回主页"
	ok_btn.add_theme_font_size_override("font_size", 17)
	ThemeFactory.style_klein_cta(ok_btn)
	ok_btn.pressed.connect(func() -> void:
		if on_confirm_summary.is_valid():
			on_confirm_summary.call()
	)
	vb.add_child(ok_btn)

func _build_help(parent: Control, rules: Dictionary) -> void:
	help_overlay = ColorRect.new()
	help_overlay.visible = false
	TransitionDirector.setup_blur_backdrop(help_overlay, Color(0.05, 0.08, 0.16, 0.60))
	help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(help_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_overlay.add_child(center)

	_help_panel = PanelContainer.new()
	_help_panel.custom_minimum_size = Vector2(720, 0)
	_help_panel.add_theme_stylebox_override("panel", ThemeFactory.make_print_box(ThemeFactory.COL_PAPER_CARD, ThemeFactory.COL_INK, 2, 18, 7))
	center.add_child(_help_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	_help_panel.add_child(stack)
	_help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.heading(_help_title, 21)
	_help_title.add_theme_color_override("font_color", ThemeFactory.COL_WHITE)
	_help_title.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_INK, ThemeFactory.COL_INK, 0, 0, 10))
	stack.add_child(_help_title)
	var tabs := HBoxContainer.new()
	stack.add_child(tabs)
	for name in ["阵眼连线", "交战过载", "护航带出"]:
		var tab := Button.new()
		tab.text = name
		tab.custom_minimum_size.y = 48
		tab.add_theme_font_size_override("font_size", 17)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_show_help_page.bind(_help_tabs.size()))
		_help_tabs.append(tab)
		tabs.add_child(tab)

	_help_scroll = ScrollContainer.new()
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_help_scroll)
	var mults: Dictionary = rules.extract_multipliers_milli
	var m2 := float(int(mults.get("2", 1700))) / 1000.0
	var m10 := float(int(mults.get("10", 20000))) / 1000.0
	var gain := int(rules.overload_heat_gain_milli / 10)
	var pages := [
		[
			"从产源出发，沿蓝线接通炮台或奇物。",
			"灵石炉 → 催化器 → 炮台\n灵石炉 → 精炼器 → 奇物",
			"点选后再点落格，或直接拖动。金色标记推荐格。从暂存栏换入时，原组件退回暂存。选中后可收回，鼠标也可右键卸回。",
			"四种流派可共存。棱镜和破甲蚀刻仪应对重甲，暴伤共鸣核强化雷链，疾风调谐器加速群攻，精炼坩埚紧挨奇物。",
			"工坊可逐步解封至 8 × 6，支持保存 3 套蓝图。",
		],
		[
			"轻点接通炮台的支路，即可强化这一路的炮台。",
			"每场 %d 次，伤害 ×%.2f，持续 %d 秒，冷却 %d 秒。计时随倍速加快，归航固定 1×。" % [
				rules.overload_max_charges_per_wave, rules.overload_dmg_mult_milli / 1000.0,
				int(rules.overload_duration_ticks / rules.tick_hz), int(rules.overload_cooldown_ticks / rules.tick_hz)],
			"每次升温 %d%%，每秒散热 %d%%。冷却结束后，热量还要低于 %d%% 才能安全启动。" % [
				gain, int(rules.overload_heat_decay_milli * rules.tick_hz / 10), 100 - gain],
			"热量达到 100% 会熔断。强化取消，中间模块离线一件，战后恢复。产源和奇物安全。",
			"建议留一次过载，在追兵逼近城门时使用。",
		],
		[
			"只有阵眼内的奇物能带出，暂存栏里的会留下。",
			"每过偶数波可归航。守住城门 %d 秒即可带出，装载越多追兵越快。归航中仍能过载。过 W10 后可继续挑战无尽深渊。" % int(rules.extraction_duration_ticks / rules.tick_hz),
			"奇物随阵赢过至少一波，才享护航倍率（W2 ×%.1f → W10 ×%.1f）。归航不增加护航波次。临时装入只算基础精炼值。" % [m2, m10],
			"失守仅救上锁奇物，赔撤离估值六成，基础估值封顶。琉璃盏遇城门受损会碎裂折半，虚空星核不能上锁。",
			"古玉易精炼，血玉削弱相邻炮台，铜铃增强敌人，镇魂印修复城门，双生灵璧靠近其他奇物可增值，龙渊金印是稀有重宝。",
		]
	]
	for paragraphs in pages:
		var page := Label.new()
		page.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_font_size_override("font_size", 17)
		page.add_theme_constant_override("line_spacing", 3)
		page.text = "\n\n".join(paragraphs)
		_help_scroll.add_child(page)
		_help_pages.append(page)
	_help_close.custom_minimum_size.y = 52
	_help_close.add_theme_font_size_override("font_size", 18)
	ThemeFactory.style_klein_cta(_help_close)
	_help_close.pressed.connect(close_help)
	help_overlay.set_meta(&"_td_focus", _help_close)
	stack.add_child(_help_close)

func _show_help_page(index: int) -> void:
	for i in _help_tabs.size():
		_help_pages[i].visible = i == index
		if i == index:
			ThemeFactory.style_ink_pill(_help_tabs[i])
		else:
			ThemeFactory.style_primary_button(_help_tabs[i], ThemeFactory.COL_PAPER, ThemeFactory.COL_LINE_SUBTLE)
	_help_scroll.scroll_vertical = 0

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	_viewport_size = viewport_size
	_insets = insets
	if _reward_panel == null:
		return
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var avail_h := maxf(360.0, viewport_size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)) - 28.0)
	_reward_panel.custom_minimum_size.x = minf(784.0, avail_w)
	for card in _reward_cards_box.get_children():
		card.custom_minimum_size.y = 142.0 if avail_w < 680.0 else 110.0
	_summary_panel.custom_minimum_size.x = minf(580.0, avail_w)
	_help_panel.custom_minimum_size.x = minf(720.0, avail_w)
	var max_scroll := maxf(240.0, avail_h - 44.0)
	_reward_height_cap = max_scroll
	_fit_reward()
	_help_scroll.custom_minimum_size.y = minf(374.0 if avail_w < 640.0 else 292.0, avail_h - 235.0)
	_reward_panel.reset_size()
	_summary_panel.reset_size()
	_help_panel.reset_size()

func open_help(combat_speed: int = 0, returning := false) -> void:
	var context := "归航" if returning else "交战"
	_help_title.text = "%s已暂停    /    档案手册" % context if combat_speed > 0 else "灵纹产线    /    档案手册"
	_help_close.text = "继续%s    ·    %d×" % [context, combat_speed] if combat_speed > 0 else "合上档案"
	_show_help_page(2 if returning else (1 if combat_speed > 0 else 0))
	set_viewport_metrics(_viewport_size, _insets)
	TransitionDirector.set_modal_open(help_overlay, true, null, null, false, true)

func close_help() -> void:
	TransitionDirector.set_modal_open(help_overlay, false, null, null, false, true)

func hide_battle_modals_instant() -> void:
	TransitionDirector.set_modal_open(reward_overlay, false, null, null, true)
	TransitionDirector.set_modal_open(summary_overlay, false, null, null, true)

func refresh_reward(
		reward_event: Dictionary, snapshot: Dictionary,
		module_map: Dictionary, relic_map: Dictionary,
		icon_provider: Callable, on_pick_offer: Callable) -> void:
	for child in _reward_cards_box.get_children():
		_reward_cards_box.remove_child(child)
		child.queue_free()

	var dropped: Array = reward_event.get("dropped_relic_templates", snapshot.get("pending_relic_templates", []))
	var offers: Array = reward_event.get("module_offers", snapshot.get("pending_offers", []))
	for child in _reward_loot.get_children():
		_reward_loot.remove_child(child)
		child.queue_free()
	var status := Label.new()
	status.text = "已获奇物 %d 件\n上阵后才能带出" % dropped.size()
	status.add_theme_color_override("font_color", Color("654d19"))
	status.add_theme_font_size_override("font_size", 14)
	_reward_loot.add_child(status)
	for rid in dropped:
		var icon := TextureRect.new()
		icon.texture = icon_provider.call(rid)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(38, 38)
		_reward_loot.add_child(icon)
		var caption := Label.new()
		caption.text = str(relic_map[rid].name)
		caption.add_theme_font_size_override("font_size", 16)
		_reward_loot.add_child(caption)
	Guide.record_wave(snapshot)
	var active := Guide.active(snapshot)
	var forecast: Dictionary = snapshot.get("forecast", {})
	_reward_title.text = "第 %d 波守住了    /    %s" % [snapshot.completed_waves, " + ".join(active) if not active.is_empty() else "未形成连携"]
	_reward_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_scroll.scroll_vertical = 0

	for i in range(offers.size()):
		var mid := int(offers[i])
		var btn := BenchTrayPanel.make_specimen_card({"kind": "MODULE", "template_id": mid}, i, false, module_map, relic_map, icon_provider)
		Guide.decorate(btn, forecast.get("offers", {}).get(mid, {}), true, snapshot, module_map)
		var offer_idx := i
		btn.pressed.connect(func() -> void:
			if on_pick_offer.is_valid():
				on_pick_offer.call(offer_idx)
		)
		_reward_cards_box.add_child(btn)
	set_viewport_metrics(_viewport_size, _insets)

func _fit_reward() -> void:
	_reward_scroll.custom_minimum_size.y = minf(_reward_vb.get_combined_minimum_size().y + 4.0, _reward_height_cap)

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
		icon.custom_minimum_size = Vector2(28, 30)
		icon.tooltip_text = "%s  +%d 灵髓" % [relics[int(item.template_id)].name, item.amount]
		_cargo.add_child(icon)
	if entries.size() > 6:
		var more := Label.new()
		more.text = "+%d" % (entries.size() - 6)
		_cargo.add_child(more)

func refresh_summary(summary_event: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary, icons: Callable) -> void:
	var src: Dictionary = summary_event if not summary_event.is_empty() else snapshot.get("summary", {})
	var out := str(src.get("outcome", "EXTRACTED_EARLY"))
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
	var h := str(src.get("state_hash", ""))

	match out:
		"EXTRACTED_FULL":
			_summary_title_lbl.text = "深渊凯旋    /    EXTRACTED"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN)
		"EXTRACTED_EARLY":
			_summary_title_lbl.text = "安全撤离    /    EXTRACTED"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK)
		_:
			_summary_title_lbl.text = "城门失守    /    BREACHED"
			_summary_title_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)

	if src.get("combat", {}).get("extraction", false):
		_summary_title_lbl.text = "归航失守    /    BREACHED" if out == "FAILED_VAULT_ONLY" else "归航凯旋    /    EXTRACTED"
	var rate := "护航 ×%.1f    /    未护航 ×1" % mult
	if out == "FAILED_VAULT_ONLY":
		rate = "保险抢救 · 撤离估值六成，基础估值封顶"
	if src.get("legacy_receipt", false):
		rate = "旧档结算 ×%.1f" % mult
	_earnings.text = Seal.breakdown(src)
	_earnings.add_theme_font_size_override("font_size", 18 if _viewport_size.x < 540 else 22)
	var stock := "带出 %d 件    /    暂存未带出 %d 件" % [sec, lost]
	if out == "FAILED_VAULT_ONLY":
		stock = "保险救回 %d 件    /    共损失 %d 件" % [sec, lost]
	_summary_body_lbl.text = "%s %d 波    /    %s\n%s" % ["无尽已过" if cw > 10 else "已过", cw, stock, rate]
	Diagnosis.render(_diagnosis, src, snapshot, modules, relics)
	_summary_hash_lbl.text = "战局校验  /  %s" % h
