extends RefCounted
## One moving ruler drives both the print's colour front and the menu leader.
## All positions are in HomeScreen coordinates, including safe-area offsets.

const BLUE := HomeLandmark.BLUE
const INK := Color("192b55")
const WHITE_END := 1.09
const INK_END := 1.31
const START := 1.39
const FINISH := 1.72
var _progress := 2.0
var _front := 1.0
var _start: Vector2
var _end: Vector2
var _rail: Vector2
var _sheet: Control
var _portrait := false

func layout(stage: HomeParallaxStage, first: HomeLandmark, portrait: bool) -> void:
	var scale := stage.get_hero_scale() * stage.get_core_scale()
	_start = stage.get_core_center() + Vector2(-371, 141) * scale
	_rail = first.origin + Vector2(-12 if portrait else -16, 2)
	_portrait = portrait
	_end = stage.get_core_center() + Vector2(366, -103) * scale if portrait else _rail

func seek(progress: float, effect: ShaderMaterial, area: Vector2) -> void:
	_progress = progress
	var u := clampf(inverse_lerp(START, FINISH, progress), 0, 1)
	_front = 1.0 - pow(1.0 - u, 1.46)
	if progress >= 1.0 and progress < FINISH:
		var ink := inverse_lerp(WHITE_END, INK_END, progress)
		effect.set_shader_parameter(&"print_phase", ink * 1.5 - 0.25)
		effect.set_shader_parameter(&"front", _front * 1.16 - 0.08)
		effect.set_shader_parameter(&"start_uv", _start / area)
		effect.set_shader_parameter(&"end_uv", _end / area)

func draw(sheet: Control, marks: Array[HomeLandmark], seal: Vector2, time: float) -> void:
	_sheet = sheet
	var lead := _start.lerp(_end, _front)
	var energy := maxf(marks[0].highlight, maxf(marks[1].highlight, marks[2].highlight))
	var flash := 1.0 - smoothstep(1.67, FINISH, _progress)
	var opacity := 0.37 + 0.28 * energy + 0.33 * flash
	_hairline(_start, lead, opacity)
	_pin(_start, energy * 0.5)
	for i in range(1, 9):
		var t := i / 9.0
		if t >= _front:
			break
		var point := _start.lerp(_end, t)
		var normal := (_end - _start).normalized().orthogonal()
		_sheet.draw_line(point - normal * 2, point + normal * 3, Color(Color.WHITE, opacity), 1.0, true)
	if flash > 0.0:
		_pin(lead, flash)
		_sheet.draw_line(lead.lerp(_start, 0.052), lead, Color(Color.WHITE, flash), 2.0, true)
	else:
		_trace(_start, _end, time * 0.12, energy)
	if _portrait:
		# Return across the margin below the whale, outside the menu hit area.
		var elbow := Vector2(_end.x, _rail.y - 18)
		var hook := Vector2(_rail.x, elbow.y)
		var turn := smoothstep(1.70, 1.76, _progress)
		_hairline(_end, elbow, turn * 0.57)
		_hairline(elbow, hook, turn * 0.57)
		_hairline(hook, _rail, turn * 0.57)
	_menu(marks, energy)
	_baseline(marks[4], marks[3], seal, time)

func _menu(marks: Array[HomeLandmark], energy: float) -> void:
	var down := smoothstep(1.68, 1.81, _progress)
	var last := Vector2(_rail.x, marks[2].origin.y + marks[2].size.y * 0.5)
	_hairline(_rail, _rail.lerp(last, down), 0.68)
	for i in 3:
		var mark := marks[i]
		var point := Vector2(_rail.x, mark.origin.y + mark.size.y * 0.5)
		var phase := smoothstep(1.69 + i * 0.041, 1.74 + i * 0.041, _progress)
		if phase == 0.0:
			continue
		var focus := 1.0 - pow(1.0 - mark.highlight, 3.0)
		var tip := Vector2(mark.origin.x, point.y)
		if focus > 0.0:
			var reach := minf(focus * 1.4, 1.0)
			_sheet.draw_line(_rail, _rail.lerp(point, reach), Color(BLUE, focus), 1.7, true)
			_sheet.draw_line(point, point.lerp(tip, smoothstep(0.6, 1.0, focus)), Color(BLUE, focus), 3.0, true)
		_pin(point, focus, phase)
		_hairline(point, point.lerp(tip, phase), 0.59 * (1.0 - focus))
		for j in range(-2, 3):
			var tick := point + Vector2(0, j * 7)
			_sheet.draw_line(tick, tick + Vector2(-3 - focus * 5, 0), Color(BLUE, phase * (0.38 + focus * 0.62)), 1.0, true)
	_pin(_rail, energy, down)

func _baseline(launch: HomeLandmark, leave: HomeLandmark, seal: Vector2, time: float) -> void:
	var enter := launch.origin + Vector2(0, launch.size.y * 0.5)
	var exit := leave.origin + Vector2(0, leave.size.y * 0.5)
	var start := enter + Vector2(launch.size.x, 0)
	var progress := smoothstep(1.55, 1.82, _progress)
	if _portrait:
		var margin := Vector2(_rail.x, seal.y)
		_hairline(seal, margin, progress * 0.52)
		_pin(seal, launch.highlight, progress)
		seal = Vector2(_rail.x, _rail.y - 18)
		_hairline(margin, seal, progress * 0.52)
		var elbow := Vector2(seal.x, enter.y)
		_hairline(seal, elbow, progress * 0.52)
		seal = elbow
	var first := minf(1.0, progress * 2.0)
	var second := maxf(0.0, progress * 2.0 - 1.0)
	_hairline(seal, seal.lerp(enter, first), 0.6 + 0.4 * launch.highlight)
	_hairline(start, start.lerp(exit, second), 0.6 + 0.4 * leave.highlight)
	_pin(seal, launch.highlight, first)
	_pin(enter, launch.highlight, first)
	_pin(start, launch.highlight, second)
	_pin(exit, leave.highlight, second)
	if progress == 1.0 and not _portrait:
		_trace(seal, enter, time * 0.22, launch.highlight)
		_trace(start, exit, time * 0.22 - 0.42, leave.highlight)

func _hairline(a: Vector2, b: Vector2, opacity: float) -> void:
	_sheet.draw_line(a, b, Color(Color.WHITE, opacity), 2.1, true)
	_sheet.draw_line(a, b, Color(INK.lerp(BLUE, opacity), opacity), 1.0, true)

func _pin(point: Vector2, focus: float, opacity := 1.0) -> void:
	_sheet.draw_circle(point, 3.3 + 2.2 * focus, Color(Color.WHITE, opacity), true, -1, true)
	_sheet.draw_circle(point, 2.2 + 1.6 * focus, Color(BLUE, opacity), true, -1, true)
	if focus > 0.0:
		_sheet.draw_arc(point, 4 + focus * 4, 0, TAU, 24, Color(BLUE, focus * opacity), 1.0, true)

func _trace(a: Vector2, b: Vector2, cycle: float, focus: float) -> void:
	var t := fposmod(cycle, 1.0)
	var light := sin(t * PI)
	var point := a.lerp(b, t)
	_sheet.draw_line(a.lerp(b, maxf(0.0, t - 0.058)), point, Color(Color.WHITE, light), 2.0, true)
	_sheet.draw_circle(point, 2.0 + focus, Color(BLUE, light), true, -1, true)
