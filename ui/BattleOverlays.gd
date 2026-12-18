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
var _reward_sub_lbl: Label
var _reward_cards_box: VBoxContainer
var _summary_panel: PanelContainer
var _summary_title_lbl: Label
var _summary_body_lbl: Label
var _earnings: Label
var _summary_hash_lbl: Label
var _diagnosis: PanelContainer
var _help_panel: PanelContainer
var _help_scroll: ScrollContainer
var _help_vb: VBoxContainer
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
	_reward_vb.add_theme_constant_override("separation", 10)
	_reward_scroll.add_child(_reward_vb)
	var vb := _reward_vb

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

	_summary_hash_lbl = Label.new()
	_summary_hash_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_hash_lbl.add_theme_font_size_override("font_size", 11)
	_summary_hash_lbl.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	vb.add_child(_summary_hash_lbl)

	var ok_btn := Button.new()
	ok_btn.custom_minimum_size = Vector2(0, 50)
	ok_btn.text = "CONFIRM  //  收拢灵髓返回档案工坊"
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

	_help_scroll = ScrollContainer.new()
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_help_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_help_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_panel.add_child(_help_scroll)

	_help_vb = VBoxContainer.new()
	_help_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_vb.add_theme_constant_override("separation", 12)
	_help_scroll.add_child(_help_vb)
	var vb := _help_vb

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
	var mults: Dictionary = rules.get("extract_multipliers_milli", {})
	var m2 := float(int(mults.get("2", 1700))) / 1000.0
	var m10 := float(int(mults.get("10", 20000))) / 1000.0
	body.text = "\n\n".join([
		"01 // 阵眼通过克莱因蓝导管向城门巨炮供能。【产源 → 催化/精炼 → 炮台/奇物】单向传导。点选或拖放可预览增益，金色标记推荐格，选中后点收回或右键卸回。",
		"02 // 四种流派可同时生效。棱镜激光用聚灵棱镜与破甲蚀刻仪夹击重甲；传导雷链用暴伤共鸣核放大四目标连跳；散射压制用疾风调谐器加速群攻；深潜精炼让坩埚紧贴奇物。协同标记显示一处可行的增益，换入会将原组件卸回。",
		"03 // 8 种高危文物奇物：易碎琉璃盏(掉血碎裂折半)、贪婪血玉(吞噬四邻炮台-20%伤)、招灾铜铃(敌+18%HP)、青铜镇魂印(开波回6HP)、虚空星核(禁上保险最高5.0x)、双生灵璧(相邻奇物+40%溢价)、龙渊金印(Boss天价重宝)。",
		"04 // 交战时轻点通电格，所属支路的炮台伤害变为 %.2f 倍，持续 %d 秒，冷却 %d 秒。每场可用 %d 次，每次升温 %d%%，每秒散热 %d%%。热量达到 100%% 时，这次强化取消，一件模块离线至本场结束。产源与奇物安全。" % [
			float(rules.overload_dmg_mult_milli) / 1000.0, int(rules.overload_duration_ticks / rules.tick_hz), int(rules.overload_cooldown_ticks / rules.tick_hz),
			rules.overload_max_charges_per_wave, int(rules.overload_heat_gain_milli / 10), int(rules.overload_heat_decay_milli * rules.tick_hz / 10)],
		"05 // 每过偶数波可启动归航，守住城门 20 秒即撤离成功。阵眼里的奇物越多，追兵越快。留好火力，归航时仍能过载！过 W10 还可继续挑战无尽深渊。",
		"06 // 奇物在阵眼随队赢过至少一波才享护航倍率（W2 ×%.1f → W10 ×%.1f）。归航不增加护航波次。临时装入只取基础精炼值，暂存无法带出。失守仅救上锁奇物，赔撤离估值六成，最多赔基础估值。工坊可逐步解封至 8×6 阵眼，支持 3 槽蓝图。" % [m2, m10],
	])
	vb.add_child(body)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.text = "CLOSE  //  合上档案"
	ThemeFactory.style_klein_cta(close_btn)
	close_btn.pressed.connect(close_help)
	help_overlay.set_meta(&"_td_focus", close_btn)
	vb.add_child(close_btn)

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	_viewport_size = viewport_size
	_insets = insets
	if _reward_panel == null:
		return
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var avail_h := maxf(360.0, viewport_size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)) - 28.0)
	_reward_panel.custom_minimum_size.x = minf(784.0, avail_w)
	_summary_panel.custom_minimum_size.x = minf(580.0, avail_w)
	_help_panel.custom_minimum_size.x = minf(720.0, avail_w)
	var max_scroll := maxf(240.0, avail_h - 44.0)
	_reward_scroll.custom_minimum_size.y = minf(_reward_vb.get_combined_minimum_size().y, max_scroll)
	_help_scroll.custom_minimum_size.y = minf(_help_vb.get_combined_minimum_size().y, max_scroll)
	_reward_panel.reset_size()
	_summary_panel.reset_size()
	_help_panel.reset_size()

func open_help() -> void:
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
	var drop_names := PackedStringArray()
	for rid in dropped:
		drop_names.append("【%s】" % str(relic_map.get(int(rid), {}).get("name", "奇物")))
	Guide.record_wave(snapshot)
	var active := Guide.active(snapshot)
	var forecast: Dictionary = snapshot.get("forecast", {})
	_reward_sub_lbl.text = "W%02d    /    %s    ·    选一件组件加入暂存栏\n捕获  %s    ·    奇物放上阵眼才能带出" % [
		snapshot.completed_waves, " + ".join(active) if not active.is_empty() else "未形成连携",
		"、".join(drop_names) if not drop_names.is_empty() else "无"]

	for i in range(offers.size()):
		var mid := int(offers[i])
		var btn := BenchTrayPanel.make_specimen_card({"kind": "MODULE", "template_id": mid}, i, false, module_map, relic_map, icon_provider)
		Guide.decorate(btn, forecast.get("offers", {}).get(mid, {}), true)
		var offer_idx := i
		btn.pressed.connect(func() -> void:
			if on_pick_offer.is_valid():
				on_pick_offer.call(offer_idx)
		)
		_reward_cards_box.add_child(btn)
	set_viewport_metrics(_viewport_size, _insets)

func flash_arrival() -> void:
	# Only on the live EVT_RUN_ENDED edge, never when reopening a saved receipt.
	if DisplayServer.get_name() == "headless":
		return
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color("fff6d8", 0.9)
	summary_overlay.get_parent().add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := flash.create_tween()
	tween.tween_property(flash, "color:a", 0.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(flash.queue_free)

func refresh_summary(summary_event: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary) -> void:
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
	var earn := int(src.get("earned_currency", 0))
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
	_earnings.text = "灵髓  +%d" % earn
	_summary_body_lbl.text = "%s %d 波    /    带出 %d 件    /    遗失 %d 件\n%s" % [
		"无尽已过" if cw > 10 else "已过", cw, sec, lost, rate]
	Diagnosis.render(_diagnosis, src, snapshot, modules, relics)
	_summary_hash_lbl.text = "DETERMINISTIC HASH // %s" % h
