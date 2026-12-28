extends Control
## Occupies the combat dock alongside DirectiveRail. Display only, including the
## risk decision, denial cause, ghost thermal preview, M7 resonance/pity/heat-lock indicators.

const GOLD := Color("f5c451")
const GOLD_HI := Color("fff1be")
const INK := ThemeFactory.COL_INK
const ALERT := Color("ff6556")
const READY := Color("80eed3")
const KLEIN_GHOST := Color("2f5bff")
const VENT_ICE := Color("4ec4e8")
const REDLINE_STAMP := ThemeFactory.COL_CRIMSON
const PURPLE := Color("b896ff")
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
var _compact_land := false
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


func set_layout_mode(portrait: bool, cards_unlocked: bool, compact_land := false) -> void:
	_portrait = portrait
	_cards_unlocked = cards_unlocked
	_compact_land = compact_land
	if not _cards_unlocked:
		custom_minimum_size = Vector2(0, 62)
	elif _portrait:
		custom_minimum_size = Vector2(0, 22)
	elif _compact_land:
		custom_minimum_size = Vector2(232, 72)
	else:
		custom_minimum_size = Vector2(360, 76)
	queue_redraw()


func set_ghost_preview(delta_milli: int, active: bool, recycle_hover := false, recycle_cd := 0, recycle_heat := 150) -> void:
	_ghost_active = active
	_ghost_delta = delta_milli
	_recycle_hover = recycle_hover
	_recycle_cd = recycle_cd
	_recycle_heat = recycle_heat
	queue_redraw()


func valve_global_rect() -> Rect2:
	var vw := 62.0 if _compact_land else 84.0
	var local := Rect2(7.0, 4.0, vw, maxf(16.0, size.y - 8.0))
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


func _draw_thermal_bar(x: float, y: float, w: float, h: float, heat: int, cut: int, hot: bool, locked := false) -> void:
	draw_rect(Rect2(x, y, w, h), Color("253147"))
	draw_rect(Rect2(x + w * cut / 1000.0, y, w * (1000 - cut) / 1000.0, h), Color("68292c"))
	var bar_col := GOLD if locked else (ALERT if hot else Color("ffe19a"))
	draw_rect(Rect2(x, y, w * heat * 0.001, h), bar_col)
	if locked:
		draw_rect(Rect2(x, y, w, h), GOLD, false, 1.2)
	if _ghost_active and _ghost_delta != 0 and not locked:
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


func _draw_resonance_bar(x: float, y: float, w: float, h: float) -> void:
	var res := int(_snapshot.get("draft_resonance_milli", 0))
	var rcap := maxi(1, int(_snapshot.get("draft_resonance_cap_milli", 300)))
	var frac := clampf(float(res) / float(rcap), 0.0, 1.0)
	draw_rect(Rect2(x, y, w, h), Color("1b2438"))
	if frac > 0.001:
		draw_rect(Rect2(x, y, w * frac, h), GOLD if res >= 200 else Color("38b6ff"))
	# 100 / 200 resonance step dividers
	for step_i in [1, 2]:
		var sx := x + w * float(step_i) / 3.0
		draw_line(Vector2(sx, y), Vector2(sx, y + h), Color(INK, 0.85), 1.2)
	draw_line(Vector2(x, y + h), Vector2(x + w, y + h), Color(0.55, 0.78, 1.0, 0.25), 1.0)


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
	var locked := bool(_snapshot.get("cards_heat_locked", false))
	var dbl := int(_snapshot.get("cards_double_cast_charges", 0))
	var keep_rl := int(_snapshot.get("cards_keep_redline_charges", 0))
	var compact := size.x < 340.0
	var vw := 60.0 if compact else 82.0
	var right := clampf(size.x * 0.27, 68.0 if compact else 118.0, 144.0)
	var x := size.x - right
	var start := vw + 14.0
	var w := maxf(68.0, x - start - 10.0)
	_draw_casing(GOLD if locked else accent, 8.0)

	var vrect := Rect2(7.0, 4.0, vw, size.y - 8.0)
	draw_rect(vrect, Color(GOLD, 0.16) if locked else Color(0.28, 0.42, 0.72, 0.14))
	_label("VALVE", vrect.position.x, y - 14.0, vw, 10, GOLD if locked else Color("7ccfff"))
	_label("过载阀", vrect.position.x, y + 3.0, vw, 12 if compact else 14, Color.WHITE)
	_label("免熔" if locked else ("余%d次" % _snapshot.overload_charges), vrect.position.x, y + 21.0, vw, 11 if compact else 13, GOLD)

	var redline := heat >= cut or locked or keep_rl > 0
	_label("热 %.1f%%" % (heat * 0.1), start, 20.0, 74.0, 12 if compact else 13, GOLD if locked else (ALERT if (hot or redline) else Color.WHITE), HORIZONTAL_ALIGNMENT_LEFT)
	# Status badges: 炽 · 涅槃锁热 / 双发 ×N / 保炽 ×N
	var bx := start + (66.0 if compact else 72.0)
	if locked:
		var lticks := int(_snapshot.get("cards_heat_lock_ticks", 0))
		var ltxt := "炽·涅槃锁热" if w >= 195.0 else (("锁热%.0fs" % (float(lticks) / 20.0)) if w >= 145.0 else "锁热")
		var lw := 86.0 if w >= 195.0 else (56.0 if w >= 145.0 else 36.0)
		draw_rect(Rect2(bx, 7.0, lw, 16.0), REDLINE_STAMP)
		draw_rect(Rect2(bx, 7.0, lw, 16.0), GOLD, false, 1.0)
		_label(ltxt, bx, 19.0, lw, 11, GOLD_HI)
		bx += lw + 4.0
	elif redline:
		draw_rect(Rect2(bx, 7.0, 56.0, 16.0), REDLINE_STAMP)
		_label("炽·红区", bx, 19.0, 56.0, 11, Color.WHITE)
		bx += 60.0
	if dbl > 0 and bx + 50.0 <= start + w:
		draw_rect(Rect2(bx, 7.0, 50.0, 16.0), Color("36260b"))
		draw_rect(Rect2(bx, 7.0, 50.0, 16.0), GOLD, false, 1.0)
		_label("双发×%d" % dbl, bx, 19.0, 50.0, 11, GOLD_HI)
		bx += 54.0
	if keep_rl > 0 and bx + 50.0 <= start + w:
		draw_rect(Rect2(bx, 7.0, 50.0, 16.0), Color("2d1a48"))
		draw_rect(Rect2(bx, 7.0, 50.0, 16.0), PURPLE, false, 1.0)
		_label("保炽×%d" % keep_rl, bx, 19.0, 50.0, 11, Color("f0e4ff"))

	if _ghost_active and _ghost_delta != 0 and not locked:
		var after := clampi(heat + _ghost_delta, 0, 1000)
		var over := heat + _ghost_delta >= 1000
		var gcol := ALERT if (over or (_ghost_delta > 0 and after >= cut)) else (VENT_ICE if _ghost_delta < 0 else Color("82aaff"))
		_label("过热!" if over else ("→%.0f%%" % (after * 0.1)), start, 20.0, w, 11, gcol, HORIZONTAL_ALIGNMENT_RIGHT)

	_draw_thermal_bar(start, 27.0, w, 10.0, heat, cut, hot, locked)
	_draw_resonance_bar(start, 43.0, w, 5.0)

	# Bottom telemetry row: 热谐振 X/300 + 保底 X/3 pips (compact copy when w < 135)
	var res := int(_snapshot.get("draft_resonance_milli", 0))
	var rcap := maxi(1, int(_snapshot.get("draft_resonance_cap_milli", 300)))
	var pity := int(_snapshot.get("draft_pity_counter", 0))
	var pmax := maxi(1, int(_snapshot.get("draft_pity_threshold", 3)))
	var res_col := Color("7ce8ff") if res >= 100 else Color("a8bad8")
	var pity_col := GOLD if pity >= pmax - 1 else Color("c8d4ea")
	if w < 135.0:
		_label("振%d" % res, start, 64.0, w * 0.52, 11, res_col, HORIZONTAL_ALIGNMENT_LEFT)
		_label("保%d/%d" % [pity, pmax], start, 64.0, w, 11, pity_col, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_label("热谐振 %d/%d" % [res, rcap], start, 64.0, w * 0.56, 11, res_col, HORIZONTAL_ALIGNMENT_LEFT)
		var pip_area := float(pmax) * 8.0 + 4.0
		_label("保底 %d/%d" % [pity, pmax], start, 64.0, maxf(24.0, w - pip_area), 11, pity_col, HORIZONTAL_ALIGNMENT_RIGHT)
		for k in pmax:
			var px := start + w - pip_area + 4.0 + float(k) * 8.0
			draw_rect(Rect2(px, 56.0, 6.0, 6.0), GOLD if k < pity else Color("2a344c"))

	draw_rect(Rect2(x, 5.0, right - 6.0, size.y - 10.0), Color(GOLD if locked else accent, 0.14))
	draw_line(Vector2(x, 5.0), Vector2(x, size.y - 5.0), Color(GOLD if locked else accent, 0.48), 1.0)
	_label("涅槃锁热" if locked else state[0], x, y - 2.0, right - 6.0, 12 if compact else 14, GOLD if locked else accent)
	if not compact:
		_label("0GCD·免熔" if locked else state[1], x, y + 18.0, right - 6.0, 11, Color("eef4ff"))


func _draw_portrait_strip(state: Array, heat: int, cut: int, hot: bool, accent: Color) -> void:
	var locked := bool(_snapshot.get("cards_heat_locked", false))
	var dbl := int(_snapshot.get("cards_double_cast_charges", 0))
	var keep_rl := int(_snapshot.get("cards_keep_redline_charges", 0))
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0.0, 0.0, 3.0, size.y), GOLD if locked else accent)
	draw_rect(Rect2(Vector2.ZERO, size), Color(GOLD if locked else accent, 0.52), false, 1.0)
	var redline := heat >= cut or locked or keep_rl > 0
	var ltxt := "锁95%" if locked else (("炽%.0f%%" if redline else "热%.0f%%") % (heat * 0.1))
	_label(ltxt, 6.0, 15.0, 52.0, 11, GOLD if locked else (ALERT if (hot or redline) else Color.WHITE), HORIZONTAL_ALIGNMENT_LEFT)
	var pity := int(_snapshot.get("draft_pity_counter", 0))
	var pmax := maxi(1, int(_snapshot.get("draft_pity_threshold", 3)))
	var right_w := 134.0 if size.x >= 440.0 else 104.0
	var track_x := 60.0
	var track_w := maxf(68.0, size.x - track_x - right_w - 6.0)
	_draw_thermal_bar(track_x, 3.0, track_w, 8.0, heat, cut, hot, locked)
	_draw_resonance_bar(track_x, 14.0, track_w, 4.0)
	var rtxt := "双发×%d" % dbl if dbl > 0 else ("保炽×%d" % keep_rl if keep_rl > 0 else ("保底%d/%d" % [pity, pmax] if size.x < 440.0 else ("%s · 保%d/%d" % [state[0], pity, pmax])))
	_label(rtxt, size.x - right_w - 4.0, 15.0, right_w, 11, GOLD if (dbl > 0 or locked) else (PURPLE if keep_rl > 0 else accent), HORIZONTAL_ALIGNMENT_RIGHT)
