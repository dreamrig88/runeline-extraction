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
	var start := 103.0
	var w := x - start - 16.0
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0, 0, 4, size.y), accent)
	draw_rect(Rect2(5, 3, 83, size.y - 6), Color(1, 1, 1, 0.07))
	_label("过载阀", 6, y - 3, 80, 15, Color.WHITE)
	_label("余 %d 次" % _snapshot.overload_charges, 6, y + 19, 80, 16, GOLD)
	_label("热量 %.1f%%" % (heat * 0.1), start, y - 4, w, 16, ALERT if hot else Color.WHITE)
	draw_rect(Rect2(start, y + 7, w, 8), Color("425069"))
	draw_rect(Rect2(start + w * cut / 1000.0, y + 7, w * (1000 - cut) / 1000.0, 8), Color("76393a"))
	draw_rect(Rect2(start, y + 7, w * heat * 0.001, 8), ALERT if hot else GOLD)
	var mark := roundf(start + w * cut / 1000.0)
	draw_rect(Rect2(mark - 2, y + 3, 4, 16), INK)
	draw_rect(Rect2(mark - 1, y + 3, 2, 16), Color.WHITE)
	draw_rect(Rect2(x, 4, right - 4, size.y - 8), Color(accent, 0.115))
	_label(state[0], x, y - 2, right - 4, 18, accent)
	_label(state[1], x, y + 19, right - 4, 14, Color.WHITE)
