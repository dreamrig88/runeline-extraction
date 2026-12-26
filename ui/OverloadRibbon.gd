extends Control
## Occupies the combat dock alongside DirectiveRail. Display only, including the
## risk decision, denial cause, ghost card thermal preview, and draw cadence sliver.

const GOLD := Color("ffe19a")
const INK := ThemeFactory.COL_INK
const ALERT := Color("ff6556")
const READY := Color("80eed3")
const KLEIN_GHOST := Color("4f7cff")
const VENT_ICE := Color("4ec4e8")
const REDLINE_STAMP := Color("d12638")
const DENIAL := {
	"OVERLOAD_UNPOWERED": "未接通炮台",
	"OVERLOAD_COOLDOWN": "冷却中",
	"OVERLOAD_EMPTY": "本波次数用尽",
}

var _blueprints: Control
var _rules: Dictionary
var _snapshot := {}
var _speed := 1
var _denial := ""
var _remaining := 0.0
var _portrait := false
var _cards_unlocked := false
var _ghost_active := false
var _ghost_delta := 0
var _recycle_hover := false
var _recycle_cd := 0
var _recycle_heat := 150


func configure(blueprints: Control, rules: Dictionary) -> void:
	_blueprints = blueprints
	_rules = rules
	name = "OverloadRibbon"
	custom_minimum_size = Vector2(0, 62)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)


func set_layout_mode(portrait: bool, cards_unlocked: bool) -> void:
	_portrait = portrait
	_cards_unlocked = cards_unlocked
	if not _cards_unlocked:
		custom_minimum_size = Vector2(0, 62)
	elif _portrait:
		custom_minimum_size = Vector2(0, 20)
	else:
		custom_minimum_size = Vector2(360, 74)
	queue_redraw()


func set_ghost_preview(delta_milli: int, active: bool, recycle_hover := false, recycle_cd := 0, recycle_heat := 150) -> void:
	_ghost_active = active
	_ghost_delta = delta_milli
	_recycle_hover = recycle_hover
	_recycle_cd = recycle_cd
	_recycle_heat = recycle_heat
	queue_redraw()


func valve_global_rect() -> Rect2:
	var local := Rect2(7.0, 4.0, 86.0, maxf(16.0, size.y - 8.0))
	var xf := get_global_transform_with_canvas()
	return Rect2(xf * local.position, local.size)


func sync(snapshot: Dictionary, speed := 1) -> void:
	_speed = 1 if snapshot.extraction_active else maxi(1, speed)
	_snapshot = snapshot
	visible = snapshot.phase == "COMBAT"
	_blueprints.visible = not visible
	# A denial must never mask a newly actionable thermal warning.
	if not visible or snapshot.overload_risky or (snapshot.overload_cooldown_left == 0 and _denial == "OVERLOAD_COOLDOWN"):
		_remaining = 0.0
		set_process(false)
	if not visible:
		_ghost_active = false
		_recycle_hover = false
	queue_redraw()


func handle_rejection(p: Dictionary) -> bool:
	if not visible or not DENIAL.has(p.code):
		return false
	_denial = p.code
	_remaining = 0.8
	set_process(true)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining <= 0.0:
		set_process(false)
		queue_redraw()


# Simulation supplies the decision. Convert the strict cutoff to a wait time,
# rounding UP so a still-risky tick never reads as safe or zero seconds.
func wait_ticks() -> int:
	var cool := int(_snapshot.overload_cooldown_left)
	if not _snapshot.overload_risky:
		return cool
	var excess := int(_snapshot.overload_heat_milli) + int(_rules.overload_heat_gain_milli) - 1000
	return maxi(cool, 1 + excess / int(_rules.overload_heat_decay_milli))


func _seconds(ticks: int) -> String:
	var tenth := ceili(ticks * 10.0 / (int(_rules.tick_hz) * _speed))
	return "%.1f 秒" % (tenth * 0.1)


func readout() -> Array:
	var cooldown := int(_snapshot.overload_cooldown_left)
	var duration := int(_snapshot.overload_ticks_left)
	var boost := "增伤 ×%.2f · %s" % [_rules.overload_dmg_mult_milli * 0.001, _seconds(duration)]
	if _snapshot.overload_offline_cell >= 0:
		return ["已熔断", "模块本波离线", ALERT]
	if _snapshot.overload_charges == 0:
		return ["强化中" if duration else "次数用尽", boost if duration else "下一场补充", GOLD]
	if _snapshot.total_dps_milli == 0:
		return ["未通电", "需要接通炮台", ALERT]
	if _snapshot.overload_risky:
		var danger := "再按会熔断" if not cooldown else "高热冷却"
		return [danger, "%s后安全" % _seconds(wait_ticks()), ALERT]
	if duration:
		return ["强化中", boost, GOLD]
	if cooldown:
		return ["冷却中", "%s后可用" % _seconds(cooldown), GOLD]
	if _remaining > 0.0:
		return [DENIAL[_denial], "请点闪电标记", ALERT]
	return ["可安全过载", "按住闪电格 · 松手释放", READY]


func _label(caption: String, x: float, base: float, w: float, pixels: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(get_theme_default_font(), Vector2(x, base), caption, align, w, pixels, color)


func _draw_thermal_bar(x: float, y: float, w: float, h: float, heat: int, cut: int, hot: bool) -> void:
	draw_rect(Rect2(x, y, w, h), Color("253147"))
	draw_rect(Rect2(x + w * cut / 1000.0, y, w * (1000 - cut) / 1000.0, h), Color("68292c"))
	draw_rect(Rect2(x, y, w * heat * 0.001, h), ALERT if hot else GOLD)
	if _ghost_active and _ghost_delta != 0:
		var target := clampi(heat + _ghost_delta, 0, 1000)
		if _ghost_delta > 0:
			var safe_hi := mini(target, cut)
			if safe_hi > heat:
				var sx := x + w * heat * 0.001
				var sw := w * (safe_hi - heat) * 0.001
				draw_rect(Rect2(sx, y, sw, h), Color(KLEIN_GHOST, 0.78))
				draw_rect(Rect2(sx, y, sw, h), Color("a8c4ff"), false, 1.0)
			var red_lo := maxi(heat, cut)
			if target > red_lo:
				var rx := x + w * red_lo * 0.001
				var rw := w * (target - red_lo) * 0.001
				var over := heat + _ghost_delta >= 1000
				draw_rect(Rect2(rx, y, rw, h), Color("ff3242" if over else "ff5a47", 0.88))
				draw_rect(Rect2(rx, y, rw, h), Color.WHITE if over else Color("ffcab8"), false, 1.0)
		else:
			var vx := x + w * target * 0.001
			var vw := w * (heat - target) * 0.001
			if vw > 0.5:
				draw_rect(Rect2(vx, y, vw, h), Color(VENT_ICE, 0.82))
				draw_rect(Rect2(vx, y, vw, h), Color("c4f1ff"), false, 1.0)
	for tick in range(1, 10):
		var tx := x + w * float(tick) * 0.1
		draw_line(Vector2(tx, y), Vector2(tx, y + h), Color(INK, 0.55), 1.0)
	var mark := roundf(x + w * cut / 1000.0)
	draw_rect(Rect2(mark - 2.0, y - 3.0, 4.0, h + 6.0), INK)
	draw_rect(Rect2(mark - 1.0, y - 3.0, 2.0, h + 6.0), Color.WHITE)


func _draw_draw_sliver(x: float, y: float, w: float, h: float) -> void:
	var acc := int(_snapshot.get("cards_cool_acc", 0))
	var quantum := maxi(1, int(_snapshot.get("cards_draw_quantum", 300)))
	var frac := clampf(float(acc) / float(quantum), 0.0, 1.0)
	var finale := bool(_snapshot.get("extraction_active", false))
	var hand_full: bool = (_snapshot.get("cards_hand", []) as Array).size() >= 3
	draw_rect(Rect2(x, y, w, h), Color("1b2438"))
	var col := GOLD if finale else (Color("5a86b8") if hand_full else Color("3a6eff"))
	if frac > 0.001:
		draw_rect(Rect2(x, y, w * frac, h), col)
	draw_line(Vector2(x, y + h), Vector2(x + w, y + h), Color(0.55, 0.78, 1.0, 0.22), 1.0)


func _draw_casing(accent: Color, cut_px := 9.0) -> void:
	var poly := PackedVector2Array([
		Vector2.ZERO, Vector2(size.x - cut_px, 0.0), Vector2(size.x, cut_px),
		size, Vector2(cut_px, size.y), Vector2(0.0, size.y - cut_px),
	])
	draw_colored_polygon(poly, INK)
	var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	draw_polyline(loop, Color(accent, 0.55), 1.25, true)
	draw_line(Vector2(2.0, 1.5), Vector2(size.x - cut_px - 4.0, 1.5), Color(0.55, 0.85, 1.0, 0.25), 1.0)
	draw_rect(Rect2(1.0, 2.0, 4.0, maxf(4.0, size.y - cut_px - 4.0)), accent)


func _draw() -> void:
	if _snapshot.is_empty() or not visible:
		return
	var state := readout()
	var heat := int(_snapshot.overload_heat_milli)
	var cut := 1000 - int(_rules.overload_heat_gain_milli)
	var hot := bool(_snapshot.overload_risky)
	var accent: Color = state[2]
	if _cards_unlocked and _portrait:
		_draw_portrait_strip(state, heat, cut, hot, accent)
		return
	if _cards_unlocked:
		_draw_unified_pc(state, heat, cut, hot, accent)
		return
	_draw_m5(state, heat, cut, hot, accent)


func _draw_m5(state: Array, heat: int, cut: int, hot: bool, accent: Color) -> void:
	var y := floorf(size.y * 0.5)
	var right := minf(206.0, size.x * 0.405)
	var x := size.x - right
	var start := 106.0
	var w := maxf(40.0, x - start - 18.0)
	_draw_casing(accent, 9.0)
	draw_rect(Rect2(7.0, 4.0, 86.0, size.y - 8.0), Color(0.28, 0.42, 0.72, 0.14))
	_label("VALVE //", 7.0, y - 13.0, 86.0, 10, Color("7ccfff"))
	_label("过载阀", 7.0, y + 4.0, 86.0, 14, Color.WHITE)
	_label("余 %d 次" % _snapshot.overload_charges, 7.0, y + 22.0, 86.0, 14, GOLD)
	_label("热量 %.1f%%" % (heat * 0.1), start, y - 5.0, w, 15, ALERT if hot else Color.WHITE)
	_draw_thermal_bar(start, y + 6.0, w, 9.0, heat, cut, hot)
	draw_rect(Rect2(x, 5.0, right - 6.0, size.y - 10.0), Color(accent, 0.14))
	draw_line(Vector2(x, 5.0), Vector2(x, size.y - 5.0), Color(accent, 0.48), 1.0)
	_label(state[0], x, y - 2.0, right - 6.0, 17, accent)
	_label(state[1], x, y + 19.0, right - 6.0, 13, Color("eef4ff"))


func _draw_unified_pc(state: Array, heat: int, cut: int, hot: bool, accent: Color) -> void:
	var y := floorf(size.y * 0.5)
	var right := clampf(size.x * 0.255, 130.0, 162.0)
	var x := size.x - right
	var start := 102.0
	var w := maxf(76.0, x - start - 12.0)
	_draw_casing(accent, 8.0)

	var vrect := Rect2(7.0, 4.0, 86.0, size.y - 8.0)
	if _recycle_hover:
		var blocked := _recycle_cd > 0 or heat + _recycle_heat >= 1000
		var vcol := REDLINE_STAMP if blocked else Color("c98b24")
		draw_rect(vrect, Color(vcol, 0.34))
		draw_rect(vrect, vcol, false, 1.8)
		_label("回炉 ↺", vrect.position.x, y - 10.0, 86.0, 12, Color.WHITE)
		_label("冷却中" if _recycle_cd > 0 else ("过热禁弃" if blocked else "松手弃换"), vrect.position.x, y + 8.0, 86.0, 13, GOLD if not blocked else ALERT)
		_label("+%d 热" % _recycle_heat, vrect.position.x, y + 24.0, 86.0, 11, Color("ffe9c2"))
	else:
		draw_rect(vrect, Color(0.28, 0.42, 0.72, 0.14))
		if _ghost_active:
			draw_rect(vrect, Color(GOLD, 0.55), false, 1.0)
		_label("VALVE //", 7.0, y - 14.0, 86.0, 10, Color("7ccfff"))
		_label("过载阀", 7.0, y + 3.0, 86.0, 14, Color.WHITE)
		_label("拖此回炉" if _ghost_active else ("余 %d 次" % _snapshot.overload_charges), 7.0, y + 21.0, 86.0, 12 if _ghost_active else 13, GOLD)

	var redline := heat >= cut
	var htxt := "热量 %.1f%%" % (heat * 0.1)
	_label(htxt, start, 21.0, w, 13, ALERT if (hot or redline) else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	if redline:
		var sbox := Rect2(start + 84.0, 9.0, 56.0, 15.0)
		draw_rect(sbox, REDLINE_STAMP)
		_label("炽 · 红区", sbox.position.x, 20.0, sbox.size.x, 10, Color.WHITE)
	if _ghost_active and _ghost_delta != 0:
		var after := clampi(heat + _ghost_delta, 0, 1000)
		var over := heat + _ghost_delta >= 1000
		var gcol := ALERT if (over or (_ghost_delta > 0 and after >= cut)) else (VENT_ICE if _ghost_delta < 0 else Color("82aaff"))
		var gtxt := "过热!" if over else ("→ %.1f%%" % (after * 0.1))
		_label(gtxt, start, 21.0, w, 12, gcol, HORIZONTAL_ALIGNMENT_RIGHT)

	_draw_thermal_bar(start, 28.0, w, 11.0, heat, cut, hot)
	_draw_draw_sliver(start, 45.0, w, 4.0)

	var acc := int(_snapshot.get("cards_cool_acc", 0))
	var quantum := maxi(1, int(_snapshot.get("cards_draw_quantum", 300)))
	var finale := bool(_snapshot.get("extraction_active", false))
	var draw_txt := ("归航2×抽牌 %d/%d" if finale else "散热抽牌 %d/%d") % [acc, quantum]
	var rcd := int(_snapshot.get("cards_recycle_cd_left", 0))
	if rcd > 0:
		draw_txt += " · 回炉%.1fs" % (ceili(rcd * 10.0 / float(maxi(1, int(_rules.tick_hz)))) * 0.1)
	_label(draw_txt, start, 64.0, w, 11, GOLD if finale else Color("a8bad8"), HORIZONTAL_ALIGNMENT_LEFT)

	draw_rect(Rect2(x, 5.0, right - 6.0, size.y - 10.0), Color(accent, 0.14))
	draw_line(Vector2(x, 5.0), Vector2(x, size.y - 5.0), Color(accent, 0.48), 1.0)
	_label(state[0], x, y - 2.0, right - 6.0, 15, accent)
	_label(state[1], x, y + 18.0, right - 6.0, 11, Color("eef4ff"))


func _draw_portrait_strip(state: Array, heat: int, cut: int, hot: bool, accent: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0.0, 0.0, 3.0, size.y), accent)
	draw_rect(Rect2(Vector2.ZERO, size), Color(accent, 0.48), false, 1.0)
	var redline := heat >= cut
	var ltxt := ("炽 %.0f%%" if redline else "热 %.0f%%") % (heat * 0.1)
	_label(ltxt, 8.0, 14.0, 66.0, 11, ALERT if (hot or redline) else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	var track_x := 76.0
	var right_w := 98.0
	var track_w := maxf(80.0, size.x - track_x - right_w - 8.0)
	_draw_thermal_bar(track_x, 3.0, track_w, 8.0, heat, cut, hot)
	_draw_draw_sliver(track_x, 14.0, track_w, 3.0)
	_label(state[0], size.x - right_w - 4.0, 14.0, right_w, 11, accent, HORIZONTAL_ALIGNMENT_RIGHT)
