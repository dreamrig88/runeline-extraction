extends Control
## Occupies the PREP blueprint row during battle. Display only, including the
## risk decision and denial cause, which come directly from the simulation.

const GOLD := Color("ffe19a")
const INK := ThemeFactory.COL_INK
const ALERT := Color("ff6556")
const DENIAL := {
	"OVERLOAD_UNPOWERED": "未接通炮台",
	"OVERLOAD_COOLDOWN": "冷却中",
	"OVERLOAD_EMPTY": "本波次数用尽",
}
var _blueprints: Control
var _rules: Dictionary
var _snapshot := {}
var _speed := 1
const READY := Color("80eed3")
var _denial := ""
var _remaining := 0.0

func configure(blueprints: Control, rules: Dictionary) -> void:
	_blueprints = blueprints
	_rules = rules
	name = "OverloadRibbon"
	custom_minimum_size.y = 62
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)

func sync(snapshot: Dictionary, speed := 1) -> void:
	_speed = 1 if snapshot.extraction_active else maxi(1, speed)
	_snapshot = snapshot
	visible = snapshot.phase == "COMBAT"
	_blueprints.visible = not visible
	# A denial must never mask a newly actionable thermal warning.
	if not visible or snapshot.overload_risky or (snapshot.overload_cooldown_left == 0 and _denial == "OVERLOAD_COOLDOWN"):
		_remaining = 0
		set_process(false)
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
	if _remaining <= 0:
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
	if _remaining > 0:
		return [DENIAL[_denial], "请点闪电标记", ALERT]
	return ["可安全过载", "按住闪电格 · 松手释放", READY]


func _label(caption: String, x: float, base: float, w: float, pixels: int, color: Color) -> void:
	draw_string(get_theme_default_font(), Vector2(x, base), caption, HORIZONTAL_ALIGNMENT_CENTER, w, pixels, color)


func _draw() -> void:
	if _snapshot.is_empty() or not visible:
		return
	var state := readout()
	var heat := int(_snapshot.overload_heat_milli)
	var cut := 1000 - int(_rules.overload_heat_gain_milli)
	var hot := bool(_snapshot.overload_risky)
	var accent: Color = state[2]
	var y := floorf(size.y * 0.5)
	var right := minf(206, size.x * 0.405)
	var x := size.x - right
	var start := 106.0
	var w := maxf(40.0, x - start - 18.0)

	# Chamfered Arknights/Endfield Titanium Thermal Module casing
	var cut_px := 9.0
	var poly := PackedVector2Array([
		Vector2.ZERO,
		Vector2(size.x - cut_px, 0.0),
		Vector2(size.x, cut_px),
		size,
		Vector2(cut_px, size.y),
		Vector2(0.0, size.y - cut_px),
	])
	draw_colored_polygon(poly, INK)
	var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	draw_polyline(loop, Color(accent, 0.55), 1.25, true)
	draw_line(Vector2(2.0, 1.5), Vector2(size.x - cut_px - 4.0, 1.5), Color(0.55, 0.85, 1.0, 0.25), 1.0)
	draw_rect(Rect2(1.0, 2.0, 4.0, maxf(4.0, size.y - cut_px - 4.0)), accent)
	draw_rect(Rect2(7.0, 4.0, 86.0, size.y - 8.0), Color(0.28, 0.42, 0.72, 0.14))
	_label("VALVE //", 7.0, y - 13.0, 86.0, 10, Color("7ccfff"))
	_label("过载阀", 7.0, y + 4.0, 86.0, 14, Color.WHITE)
	_label("余 %d 次" % _snapshot.overload_charges, 7.0, y + 22.0, 86.0, 14, GOLD)

	_label("热量 %.1f%%" % (heat * 0.1), start, y - 5.0, w, 15, ALERT if hot else Color.WHITE)
	# Precision calibrated thermal track + danger threshold ticks
	draw_rect(Rect2(start, y + 6.0, w, 9.0), Color("253147"))
	draw_rect(Rect2(start + w * cut / 1000.0, y + 6.0, w * (1000 - cut) / 1000.0, 9.0), Color("68292c"))
	draw_rect(Rect2(start, y + 6.0, w * heat * 0.001, 9.0), ALERT if hot else GOLD)
	for tick in range(1, 10):
		var tx := start + w * float(tick) * 0.1
		draw_line(Vector2(tx, y + 6.0), Vector2(tx, y + 15.0), Color(INK, 0.55), 1.0)
	var mark := roundf(start + w * cut / 1000.0)
	draw_rect(Rect2(mark - 2.0, y + 2.0, 4.0, 17.0), INK)
	draw_rect(Rect2(mark - 1.0, y + 2.0, 2.0, 17.0), Color.WHITE)

	draw_rect(Rect2(x, 5.0, right - 6.0, size.y - 10.0), Color(accent, 0.14))
	draw_line(Vector2(x, 5.0), Vector2(x, size.y - 5.0), Color(accent, 0.48), 1.0)
	_label(state[0], x, y - 2.0, right - 6.0, 17, accent)
	_label(state[1], x, y + 19.0, right - 6.0, 13, Color("eef4ff"))
