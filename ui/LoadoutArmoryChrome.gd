class_name LoadoutArmoryChrome
extends RefCounted
## Stateless Hypergryph / Arknights styling, localized reject copy, telemetry formatters,
## stash row / widget builders, budget pip meter, and AE 2024 vault-door / burst VFX renderer.

const S := preload("res://ui/DirectiveCardStyle.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")

const INK := Color("070a12")
const PANEL_BG := Color("0c1220", 0.94)
const PANEL_INNER := Color("11192b", 0.94)
const KLEIN := Color("0e2eff")
const CYAN := Color("56d2ff")
const GOLD := Color("f5c451")
const GOLD_HI := Color("fff1be")
const PAPER_HI := Color("f4f1ea")
const SUB_TXT := Color("9fb0cf")
const CRIMSON := Color("d12638")
const TEAL := Color("189a84")

const TIER_CN := {"WHITE": "素制", "PURPLE": "精工", "GOLD": "重器"}
const KIND_CN := {"MODULE": "武装", "CARD": "策令"}
const TIER_SPINE := {"WHITE": Color("8ba4d6"), "PURPLE": Color("b896ff"), "GOLD": Color("f5c451")}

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


static func make_panel_style(accent: Color = KLEIN, pad := Vector2(10, 8), bg := PANEL_BG) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.fill_color = bg; sb.border_color = Color(accent, 0.52); sb.accent_color = accent
	sb.accent_width = 3.0; sb.chamfer_tr = 9.0; sb.chamfer_bl = 9.0
	sb.highlight_color = Color(0.55, 0.80, 1.0, 0.22); sb.tick_color = Color(accent, 0.55)
	sb.pad_l = pad.x; sb.pad_r = pad.x; sb.pad_t = pad.y; sb.pad_b = pad.y
	sb._sync_margins()
	return sb


static func make_stash_row_style(rarity: String, selected: bool, hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var spine: Color = TIER_SPINE.get(rarity, Color("8ba4d6"))
	sb.bg_color = Color("192646", 0.96) if selected else (Color("15203a", 0.94) if hovered else Color("0f1729", 0.90))
	sb.border_color = GOLD if selected else (Color(CYAN, 0.72) if hovered else Color(spine, 0.36))
	sb.border_width_left = 4; sb.border_width_top = 1; sb.border_width_right = 1; sb.border_width_bottom = 1
	sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 5; sb.content_margin_bottom = 5
	return sb


static func make_lbl(txt: String, fsz: int, col: Color, clip := false) -> Label:
	var l := Label.new()
	l.text = txt; l.clip_text = clip
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


static func make_btn(txt: String, variant: String, fsz: int, min_sz: Vector2, cb: Callable, chamfer := 7.0, pad := Vector2(10, 5)) -> Button:
	var b := Button.new()
	b.text = txt; b.custom_minimum_size = min_sz
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", fsz)
	TechChrome.style_button(b, variant, chamfer, pad)
	var dis := TechChrome.make_chamfer("dark", chamfer, pad, Color("384969"))
	dis.fill_color = Color("0d1424", 0.78); dis.border_color = Color("2b3a59", 0.62)
	dis.highlight_color = Color(0.35, 0.48, 0.72, 0.12); dis.tick_color = Color("354769", 0.36)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_disabled_color", Color("5c6e8f"))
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
		row.add_child(make_pill("已携", KLEIN, Color.WHITE))
	if bool(item.get("insured", false)):
		row.add_child(make_pill("保", Color("3d2c0a"), GOLD_HI, GOLD))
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
	cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color("0b1325", 0.92))
	cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(KLEIN, 0.48), false, 1.0)
	cv.draw_rect(Rect2(0.0, 0.0, 3.0, h), GOLD if (used >= cap and cap > 0) else CYAN)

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
		cv.draw_rect(pr, GOLD if (filled and used >= total) else (KLEIN if filled else Color("1d2a45")))
		cv.draw_rect(pr, Color(GOLD_HI if filled else SUB_TXT, 0.85 if filled else 0.45), false, 1.0)
		if filled:
			cv.draw_rect(pr.grow(-3.0), Color(Color.WHITE, 0.45))
	x += float(total) * (pip_sz + pip_gap) + 5.0
	cv.draw_string(font, Vector2(x, cy + float(fsz) * 0.36), "%d/%d" % [used, cap], HORIZONTAL_ALIGNMENT_LEFT, 32.0, fsz, GOLD_HI if used >= cap else PAPER_HI)
	var ctxt := ("策%d/%d" if compact else "起手策令 %d/%d") % [cards_used, cards_max]
	cv.draw_string(font, Vector2(x + 24.0, cy + float(fsz) * 0.36), ctxt, HORIZONTAL_ALIGNMENT_RIGHT,
		maxf(36.0, w - x - 32.0), fsz, GOLD if cards_used >= cards_max else (CYAN if cards_used > 0 else SUB_TXT))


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
