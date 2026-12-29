class_name LoadoutArmoryChrome
extends RefCounted
## Stateless Hypergryph / Arknights Obsidian Editorial styling, localized reject copy,
## telemetry formatters, stash row/widget builders, budget pip meter, and AE 2024 VFX renderer.

const S := preload("res://ui/DirectiveCardStyle.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")

const INK := Color("0b0f17")
const PANEL_BG := Color("0b0f17", 0.96)
const PANEL_INNER := Color("111724", 0.96)
const KLEIN := Color("0e2eff")
const CYAN := Color("c8d3e6")
const GOLD := Color("cfa354")
const GOLD_HI := Color("f0d394")
const PAPER_HI := Color("f3f1eb")
const SUB_TXT := Color("8792a6")
const CRIMSON := Color("cf2e3b")
const CRIMSON_HI := Color("eb6370")
const TEAL := Color("207a6c")
const HAIRLINE := Color(0.953, 0.945, 0.922, 0.18)

const TIER_CN := {"WHITE": "素制", "PURPLE": "精工", "GOLD": "重器"}
const KIND_CN := {"MODULE": "武装", "CARD": "策令"}
const TIER_SPINE := {"WHITE": Color("9aa6ba"), "PURPLE": Color("a48cd9"), "GOLD": Color("cfa354")}

const REJECT_TEXT := {
	"LOADOUT_TIER_LOCKED": "该品阶货架尚未解锁 · 精工需通 W2 / 重器需通 W5",
	"LOADOUT_SOLD_OUT": "该货位已售罄 · 刷新货架或下潜结算后补货",
	"LOADOUT_NO_FUNDS": "灵髓不足 · 无法支付此次战备费用",
	"LOADOUT_STASH_FULL": "战备仓存已满 (16/16) · 请先出售旧战备",
	"LOADOUT_BUDGET_EXCEEDED": "超出战备配额上限或起手策令上限 (4/4)",
	"LOADOUT_BAD_ITEM": "战备记录不存在 · 请重新选择",
	"LOADOUT_ALREADY_EQUIPPED": "该战备已处于携行状态",
	"LOADOUT_INSURE_LIMIT": "每次下潜仅可投保 1 件战备 · 请先取消原保单",
	"LOADOUT_NOT_EQUIPPED": "仅已装备的战备可投保或卸下",
	"LOADOUT_REROLL_UNAVAILABLE": "本期货架刷新次数已用尽 · 下潜结算后重置",
}


static func format_reject(payload: Dictionary) -> String:
	return str(REJECT_TEXT.get(str(payload.get("code", "")), ""))


static func tier_cn(rarity: String) -> String:
	return str(TIER_CN.get(rarity, "素制"))


static func kind_cn(kind: String) -> String:
	return str(KIND_CN.get(kind, "战备"))


static func item_name(kind: String, tid: int, module_map: Dictionary, card_map: Dictionary) -> String:
	var src: Dictionary = card_map if kind == "CARD" else module_map
	return str((src.get(tid, {}) as Dictionary).get("name", "策令" if kind == "CARD" else "武装"))


static func item_tag(kind: String, tid: int, module_map: Dictionary, card_map: Dictionary, tight := false) -> String:
	if kind == "CARD":
		return str((card_map.get(tid, {}) as Dictionary).get("tag", ""))
	return M8.format_weapon_stats(module_map.get(tid, {}), tight)


static func item_desc(kind: String, tid: int, module_map: Dictionary, card_map: Dictionary) -> String:
	var src: Dictionary = card_map if kind == "CARD" else module_map
	return str((src.get(tid, {}) as Dictionary).get("desc", ""))


static func item_texture(kind: String, tid: int, card_map: Dictionary) -> Texture2D:
	if kind == "CARD":
		return S.emblem_tex(str((card_map.get(tid, {}) as Dictionary).get("emblem", "")))
	return M8.module_tex(tid)


static func draw_ticks(cv: Control, rect: Rect2, col: Color, chamfer := 7.0, arm := 3.2) -> void:
	for pt in [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - chamfer - 5.0, rect.position.y + 6.0),
		Vector2(rect.position.x + chamfer + 5.0, rect.end.y - 6.0),
		rect.end - Vector2(6.0, 6.0),
	]:
		ThemeFactory.registration(cv, pt, col, arm)


static func draw_panel_chrome(cv: Control, accent: Color, watermark := "", chamfer := 7.0) -> void:
	var sz := cv.size
	if sz.x < 40.0 or sz.y < 24.0:
		return
	cv.draw_rect(Rect2(1.0, 1.0, maxf(0.0, sz.x - chamfer - 2.0), 2.0), Color(accent, 0.86))
	draw_ticks(cv, Rect2(Vector2.ZERO, sz), Color(PAPER_HI, 0.24), chamfer, 3.0)
	if not watermark.is_empty() and sz.y >= 46.0:
		var fsz := int(clampf(sz.y * 0.56 if watermark.length() <= 2 else sz.y * 0.44, 24.0, 64.0))
		cv.draw_string(ThemeFactory.TYPEFACE, Vector2(0.0, minf(sz.y - 8.0, float(fsz) + 4.0)), watermark,
			HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 14.0, fsz, Color(PAPER_HI, 0.045))


static func make_panel_style(accent: Color = KLEIN, pad := Vector2(10, 8), bg := PANEL_BG, show_spine := true) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.fill_color = bg; sb.border_color = HAIRLINE; sb.accent_color = Color(accent, 0.88)
	sb.accent_width = 2.0 if show_spine else 0.0; sb.border_width = 1.0
	sb.chamfer_tr = 7.0; sb.chamfer_bl = 7.0
	sb.highlight_color = Color(PAPER_HI, 0.09); sb.tick_color = Color(PAPER_HI, 0.22)
	sb.show_ticks = show_spine
	sb.pad_l = pad.x; sb.pad_r = pad.x; sb.pad_t = pad.y; sb.pad_b = pad.y
	sb._sync_margins()
	return sb


static func make_btn_style(variant: String, chamfer := 6.0, pad := Vector2(10, 5)) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.chamfer_tr = chamfer; sb.chamfer_bl = chamfer; sb.border_width = 1.0; sb.accent_width = 2.0
	sb.pad_l = pad.x; sb.pad_r = pad.x; sb.pad_t = pad.y; sb.pad_b = pad.y; sb._sync_margins()
	sb.tick_color = Color(PAPER_HI, 0.24)
	match variant:
		"klein":
			sb.fill_color = KLEIN; sb.border_color = Color(PAPER_HI, 0.28); sb.accent_color = PAPER_HI
			sb.highlight_color = Color(PAPER_HI, 0.34); sb.tick_color = Color(PAPER_HI, 0.44)
		"klein_hover":
			sb.fill_color = Color("2442ff"); sb.border_color = Color(PAPER_HI, 0.62); sb.accent_color = PAPER_HI
			sb.highlight_color = Color(PAPER_HI, 0.48)
		"klein_line":
			sb.fill_color = Color("111828", 0.96); sb.border_color = Color(PAPER_HI, 0.22); sb.accent_color = KLEIN
			sb.accent_width = 3.0; sb.highlight_color = Color(PAPER_HI, 0.14)
		"amber":
			sb.fill_color = Color("1b150c", 0.96); sb.border_color = Color(GOLD, 0.52); sb.accent_color = GOLD
			sb.highlight_color = Color(GOLD, 0.18); sb.tick_color = Color(GOLD, 0.40)
		"amber_hover":
			sb.fill_color = Color("271e11", 0.98); sb.border_color = Color(GOLD_HI, 0.85); sb.accent_color = GOLD_HI
			sb.highlight_color = Color(GOLD_HI, 0.26); sb.tick_color = Color(GOLD_HI, 0.55)
		"vermilion":
			sb.fill_color = Color("2c1218", 0.98); sb.border_color = Color(CRIMSON_HI, 0.78); sb.accent_color = CRIMSON_HI
			sb.highlight_color = Color(CRIMSON_HI, 0.18); sb.tick_color = Color(CRIMSON_HI, 0.48)
		"dark_hover":
			sb.fill_color = Color("192234", 0.98); sb.border_color = Color(PAPER_HI, 0.40); sb.accent_color = PAPER_HI
			sb.highlight_color = Color(PAPER_HI, 0.18)
		"disabled":
			sb.fill_color = Color("0e131e", 0.90); sb.border_color = Color(PAPER_HI, 0.10)
			sb.accent_color = Color(SUB_TXT, 0.28); sb.highlight_color = Color(PAPER_HI, 0.04)
			sb.tick_color = Color(SUB_TXT, 0.16)
		_:
			sb.fill_color = Color("111724", 0.95); sb.border_color = HAIRLINE
			sb.accent_color = Color(SUB_TXT, 0.52); sb.highlight_color = Color(PAPER_HI, 0.10)
	return sb


static func style_btn(btn: Button, variant: String, chamfer := 6.0, pad := Vector2(10, 5)) -> void:
	var hov := "klein_hover" if variant == "klein" else ("amber_hover" if variant == "amber" else ("vermilion" if variant == "vermilion" else "dark_hover"))
	btn.add_theme_stylebox_override("normal", make_btn_style(variant, chamfer, pad))
	btn.add_theme_stylebox_override("hover", make_btn_style(hov, chamfer, pad))
	btn.add_theme_stylebox_override("pressed", make_btn_style("klein" if variant != "klein" else "dark", chamfer, pad))
	btn.add_theme_stylebox_override("focus", make_btn_style(hov, chamfer, pad))
	btn.add_theme_stylebox_override("disabled", make_btn_style("disabled", chamfer, pad))
	var fg := GOLD_HI if variant == "amber" else (Color("f5b2b9") if variant == "vermilion" else PAPER_HI)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("7e8aa0"))


static func make_stash_row_style(rarity: String, selected: bool, hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var spine: Color = TIER_SPINE.get(rarity, Color("9aa6ba"))
	sb.bg_color = Color("192133", 0.96) if selected else (Color("141b2b", 0.94) if hovered else Color("0e131e", 0.92))
	sb.border_color = Color(GOLD, 0.72) if selected else (Color(PAPER_HI, 0.34) if hovered else (Color(spine, 0.38) if rarity != "WHITE" else Color(PAPER_HI, 0.14)))
	sb.border_width_left = 3 if selected else 2
	sb.border_width_top = 1; sb.border_width_right = 1; sb.border_width_bottom = 1
	sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 5; sb.content_margin_bottom = 5
	return sb


static func make_lbl(txt: String, fsz: int, col: Color, clip := false) -> Label:
	var l := Label.new()
	l.text = txt; l.clip_text = clip
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


static func make_btn(txt: String, variant: String, fsz: int, min_sz: Vector2, cb: Callable, chamfer := 6.0, pad := Vector2(10, 5)) -> Button:
	var b := Button.new()
	b.text = txt; b.custom_minimum_size = min_sz
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", fsz)
	style_btn(b, variant, chamfer, pad)
	b.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	b.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		cb.call()
	)
	return b


static func make_pill(txt: String, bg: Color, fg: Color, bd := Color.TRANSPARENT) -> Label:
	var l := make_lbl(" %s " % txt, 11, fg)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", ThemeFactory.make_box(bg, bg if bd.a <= 0.0 else bd, 0, 1, 2))
	return l


static func make_stash_row(item: Dictionary, selected: bool, short_land: bool,
		module_map: Dictionary, card_map: Dictionary, on_select: Callable) -> Button:
	var uid := int(item.get("stash_uid", 0))
	var kind := str(item.get("item_kind", "MODULE"))
	var tid := int(item.get("template_id", 0))
	var rarity := str(item.get("rarity", "WHITE"))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 38 if short_land else 48)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", make_stash_row_style(rarity, selected, false))
	btn.add_theme_stylebox_override("hover", make_stash_row_style(rarity, selected, true))
	btn.add_theme_stylebox_override("pressed", make_stash_row_style(rarity, true, true))
	btn.add_theme_stylebox_override("focus", make_stash_row_style(rarity, selected, true))
	btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		on_select.call(uid)
	)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.add_theme_constant_override("separation", 7)
	btn.add_child(row)

	var icon := TextureRect.new()
	icon.texture = item_texture(kind, tid, card_map)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * (26.0 if short_land else 34.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	col.add_child(make_lbl("%s · %s · %d点" % [
		item_name(kind, tid, module_map, card_map), kind_cn(kind), int(item.get("budget_cost", 1))], 12, PAPER_HI, true))
	col.add_child(make_lbl(item_tag(kind, tid, module_map, card_map, true), 10, SUB_TXT, true))

	if bool(item.get("equipped", false)):
		row.add_child(make_pill("已携", KLEIN, PAPER_HI))
	if bool(item.get("insured", false)):
		row.add_child(make_pill("保", Color("261c0c"), GOLD_HI, Color(GOLD, 0.78)))
	return btn


static func format_detail(item: Dictionary, active_dive: bool, module_map: Dictionary, card_map: Dictionary,
		prem_pct := 12, ref_pct := 70) -> Dictionary:
	if item.is_empty():
		return {
			"text": "探索进行中 · 本次战备配给已锁定" if active_dive else "点选左侧货架购入武装或策令 · 选中仓存条目可装备、投保或出售",
			"equip": "装备 / 卸下", "insure": "战备险 +%d%%" % prem_pct, "sell": "出售 +50%",
		}
	var kind := str(item.get("item_kind", "MODULE"))
	var tid := int(item.get("template_id", 0))
	var eq := bool(item.get("equipped", false))
	var ins := bool(item.get("insured", false))
	var price := int(item.get("price", 0))
	var prem := int(item.get("insurance_premium", 0))
	var ref := int(item.get("insurance_refund", 0))
	var maint := int(item.get("maintenance_fee", 0))
	var loss_no_ins := price
	var loss_ins := maxi(0, price + prem - ref)
	var save_delta := loss_no_ins - loss_ins
	var upkeep := ("撤离维修 -%d" % maint) if kind == "MODULE" else "未用撤离免损"
	var loss_txt := ("失守净损 -%d（未保 -%d · 投保省 %+d）" % [loss_ins, loss_no_ins, save_delta]) if ins else ("失守净损 -%d（投保 -%d / 退 +%d）" % [loss_no_ins, prem, ref])
	return {
		"text": "【%s】%s · %s\n%s · %s" % [
			item_name(kind, tid, module_map, card_map), item_tag(kind, tid, module_map, card_map, true), upkeep,
			"战备险 %d%%→退%d%%" % [prem_pct, ref_pct], loss_txt],
		"equip": "卸下" if eq else ("装备 (%d点)" % int(item.get("budget_cost", 1))),
		"insure": "取消险" if ins else ("战备险 -%d" % prem),
		"sell": "出售 +%d" % int(item.get("sell_value", 0)),
	}


static func format_footer(arm: Dictionary, active_dive: bool) -> Dictionary:
	if active_dive:
		return {
			"summary": "探索进行中 · 已携战备 %d 件 · 撤离结算后解锁补货" % (arm.get("carried", []) as Array).size(),
			"deploy": "继续深渊 · RESUME", "show_naked": false,
		}
	var eq_mods := 0; var eq_cards := 0; var est_maint := 0; var ins_refund := 0
	var uninsured_val := 0; var insured_net_loss := 0
	for it in arm.get("stash", []):
		if bool(it.get("equipped", false)):
			var price := int(it.get("price", 0))
			if str(it.get("item_kind", "")) == "CARD":
				eq_cards += 1
			else:
				eq_mods += 1
				est_maint += int(it.get("maintenance_fee", 0))
			if bool(it.get("insured", false)):
				var ref := int(it.get("insurance_refund", 0))
				ins_refund += ref
				insured_net_loss += maxi(0, price + int(it.get("insurance_premium", 0)) - ref)
			else:
				uninsured_val += price
	var total_eq := eq_mods + eq_cards
	if total_eq > 0:
		return {
			"summary": "已配装：武装 %d (维修 -%d) · 策令 %d · 失守净损 -%d（险赔 +%d）" % [eq_mods, est_maint, eq_cards, uninsured_val + insured_net_loss, ins_refund],
			"deploy": "携装下潜 (%d) · DEPLOY" % total_eq, "show_naked": true,
		}
	return {
		"summary": "当前空仓：携带 9 件免费起手武装轻装潜入 · 零战备损耗",
		"deploy": "携装下潜 · DEPLOY", "show_naked": true,
	}


static func draw_budget_pips(cv: Control, used: int, cap: int, cards_used: int, cards_max: int, compact: bool) -> void:
	var font := cv.get_theme_default_font()
	var h := cv.size.y; var w := cv.size.x
	if w < 40.0 or h < 16.0:
		return
	cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color("0d121c", 0.96))
	cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(PAPER_HI, 0.16), false, 1.0)
	cv.draw_rect(Rect2(0.0, 0.0, 2.0, h), GOLD if (used >= cap and cap > 0) else KLEIN)

	var fsz := 11 if compact else 12
	var cy := h * 0.5; var x := 10.0
	cv.draw_string(font, Vector2(x, cy + float(fsz) * 0.36), "配额", HORIZONTAL_ALIGNMENT_LEFT, 34.0, fsz, SUB_TXT)
	x += 28.0 if compact else 32.0
	var pip_sz := (9.0 if cap >= 5 else 10.0) if compact else 12.0
	var pip_gap := (3.0 if cap >= 5 else 4.0) if compact else 5.0
	var total := maxi(1, cap)
	for i in total:
		var pr := Rect2(x + float(i) * (pip_sz + pip_gap), cy - pip_sz * 0.5, pip_sz, pip_sz)
		var filled := i < used
		cv.draw_rect(pr, GOLD if (filled and used >= total) else (KLEIN if filled else Color("171f2e")))
		cv.draw_rect(pr, Color(GOLD_HI if (filled and used >= total) else (PAPER_HI if filled else SUB_TXT), 0.72 if filled else 0.36), false, 1.0)
		if filled:
			cv.draw_rect(pr.grow(-3.0), Color(PAPER_HI, 0.38))
	x += float(total) * (pip_sz + pip_gap) + 5.0
	cv.draw_string(font, Vector2(x, cy + float(fsz) * 0.36), "%d/%d" % [used, cap], HORIZONTAL_ALIGNMENT_LEFT, 32.0, fsz, GOLD_HI if used >= cap else PAPER_HI)
	var ctxt := ("策%d/%d" if compact else "起手策令 %d/%d") % [cards_used, cards_max]
	cv.draw_string(font, Vector2(x + 24.0, cy + float(fsz) * 0.36), ctxt, HORIZONTAL_ALIGNMENT_RIGHT,
		maxf(36.0, w - x - 32.0), fsz, GOLD_HI if cards_used >= cards_max else (PAPER_HI if cards_used > 0 else SUB_TXT))


static func draw_vfx_front(cv: Control, cutin_age: float, bursts: Array) -> void:
	if cutin_age >= 0.0:
		var frame := mini(int(floor(clampf(cutin_age / (18.0 / 30.0), 0.0, 0.999) * 18.0)), 17)
		var src := Rect2(float((frame % 4) * 388 + 2), float(int(floor(float(frame) / 4.0)) * 220 + 2), 384.0, 216.0)
		var bh := minf(cv.size.y * 0.68, cv.size.x * 216.0 / 384.0)
		cv.draw_texture_rect_region(M8.AE_CUTIN_TEX, Rect2(0.0, (cv.size.y - bh) * 0.5, cv.size.x, bh), src, Color.WHITE)
	for b in bursts:
		var age := float(b["age"]); var dur := maxf(0.01, float(b["dur"]))
		var frame := mini(int(floor(clampf(age / dur, 0.0, 0.999) * 18.0)), 17)
		var src := Rect2(float((frame % 6) * 324 + 2), float(int(floor(float(frame) / 6.0)) * 324 + 2), 320.0, 320.0)
		var sz := float(b["size"]); var pos: Vector2 = b["pos"]
		cv.draw_texture_rect_region(M8.AE_CAST_TEX, Rect2(pos - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), src, Color(b["color"], 0.92))
		var rp := clampf(age / 0.24, 0.0, 1.0)
		if rp < 1.0:
			var a := (1.0 - rp) * (1.0 - rp)
			cv.draw_arc(pos, lerpf(22.0, sz * 0.44, 1.0 - a), 0.0, TAU, 36, Color(b["color"], a * 0.8), 2.4, true)
