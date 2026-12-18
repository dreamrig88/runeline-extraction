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
var _denial := ""
var _remaining := 0.0

func configure(blueprints: Control, rules: Dictionary) -> void:
	_blueprints = blueprints
	_rules = rules
	name = "OverloadRibbon"
	custom_minimum_size.y = 36
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)

func sync(snapshot: Dictionary) -> void:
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

func _draw() -> void:
	if _snapshot.is_empty() or not visible:
		return
	var heat: float = _snapshot.overload_heat_milli * 0.001
	var cooldown: int = _snapshot.overload_cooldown_left
	var duration: int = _snapshot.overload_ticks_left
	var left: int = _snapshot.overload_charges
	var risk: bool = _snapshot.overload_risky
	var hot := heat >= 0.7 or risk
	var color := ALERT if hot else GOLD
	var active := duration > 0
	var plate := GOLD if active else ThemeFactory.COL_KLEIN
	var status := "轻点通电格"
	var status_color := Color.WHITE
	if _snapshot.overload_offline_cell >= 0:
		status = "熔断 · 本波离线"
		status_color = ALERT
	elif active:
		status = "增伤 ×%.2f  %.1fs" % [_rules.overload_dmg_mult_milli * 0.001, float(duration) / _rules.tick_hz]
		status_color = GOLD
	elif left == 0:
		status = "本波次数用尽"
	elif cooldown > 0:
		status = "冷却  %.1fs" % (float(cooldown) / _rules.tick_hz)
	elif risk:
		status = "再按将熔断"
		status_color = ALERT
	elif _snapshot.total_dps_milli == 0:
		status = "未接通炮台"
	if _remaining > 0 and not active and _snapshot.overload_offline_cell < 0:
		status = DENIAL[_denial]
		status_color = ALERT
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0, 0, 74, size.y), plate)
	draw_string(font, Vector2(0, 23), "过载阀", HORIZONTAL_ALIGNMENT_CENTER, 74, 16, INK if active else Color.WHITE)
	draw_string(font, Vector2(79, 23), "余 %d 次" % left, HORIZONTAL_ALIGNMENT_CENTER, 59, 15, Color.WHITE)
	draw_string(font, Vector2(146, 23), "热量 %d%%" % roundi(heat * 100), HORIZONTAL_ALIGNMENT_LEFT, 80, 15, color)
	var track := Rect2(223, 13, maxf(1, size.x - 365), 10)
	draw_rect(track, Color("494f62"))
	draw_rect(Rect2(track.position, Vector2(track.size.x * heat, track.size.y)), color)
	for i in range(1, 10):
		draw_rect(Rect2(track.position.x + roundf(track.size.x * i / 10.0), 13, 2, 10), INK)
	draw_string(font, Vector2(size.x - 137, 23), status, HORIZONTAL_ALIGNMENT_CENTER, 133, 15, status_color)
