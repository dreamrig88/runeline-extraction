extends RefCounted
## One moving ruler drives both the print's colour front and the menu leader.
## All positions are in HomeScreen coordinates, including safe-area offsets.
## Drafting language: 1px hairlines, smooth cubic Bezier tension echoing the
## whale's orbital ellipses, zero outlines or circuit dots.

const BLUE := HomeLandmark.BLUE
const INK := Color("121722")
const WHITE_END := 1.09
const INK_END := 1.31
const START := 1.39
const FINISH := 1.72
const REST := 0.20
const STEPS := 56
var _progress := 2.0
var _front := 1.0
var _start: Vector2
var _end: Vector2
var _c1: Vector2
var _c2: Vector2
var _rail: Vector2
var _sheet: Control
var _portrait := false

func layout(stage: HomeParallaxStage, first: HomeLandmark, portrait: bool) -> void:
	var scale := stage.get_hero_scale() * stage.get_core_scale()
	var core := stage.get_core_center()
	_start = core + Vector2(-371.0, 141.0) * scale
	_rail = first.origin + Vector2(-12.0 if portrait else -16.0, 0.5)
	_portrait = portrait
	_end = core + Vector2(366.0, -103.0) * scale if portrait else _rail
	# Echo the orbital ellipses smoothly beneath the belly, then curve up cleanly
	# through the open snow margin between the Klein-blue plate and index column.
	if portrait:
		_c1 = _start + Vector2(150.0, 70.0) * scale
		_c2 = _end + Vector2(-40.0, 150.0) * scale
	else:
		_c1 = _start + Vector2(230.0, 72.0) * scale
		_c2 = Vector2(_end.x - 86.0 * scale, core.y + 168.0 * scale)

func seek(progress: float, effect: ShaderMaterial, area: Vector2) -> void:
	_progress = progress
	var u := clampf(inverse_lerp(START, FINISH, progress), 0.0, 1.0)
	_front = 1.0 - pow(1.0 - u, 1.46)
	if progress >= 1.0 and progress < FINISH:
		var ink := inverse_lerp(WHITE_END, INK_END, progress)
		effect.set_shader_parameter(&"print_phase", ink * 1.5 - 0.25)
		effect.set_shader_parameter(&"front", _front * 1.16 - 0.08)
		effect.set_shader_parameter(&"start_uv", _start / area)
		effect.set_shader_parameter(&"end_uv", _end / area)

func _bezier(t: float) -> Vector2:
	return _start.bezier_interpolate(_c1, _c2, _end, t)

func _curve(from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := maxi(2, int(ceil(absf(to - from) * STEPS)) + 1)
	for i in count:
		points.append(_bezier(lerpf(from, to, float(i) / float(count - 1))))
	return points

func draw(sheet: Control, marks: Array[HomeLandmark], seal: Vector2, time: float) -> void:
	_sheet = sheet
	var energy := maxf(marks[0].highlight, maxf(marks[1].highlight, marks[2].highlight))
	var flash := 1.0 - smoothstep(1.62, FINISH + 0.04, _progress)
	var settle := smoothstep(START, START + 0.06, _progress)
	var opacity := (REST + 0.08 * energy + 0.30 * flash) * settle
	if _front > 0.0 and opacity > 0.0:
		var tone := INK.lerp(BLUE, clampf(energy * 0.72 + flash * 0.45, 0.0, 1.0))
		var head := maxf(0.0, _front - 0.09)
		if head > 0.0:
			_sheet.draw_polyline(_curve(0.0, head), Color(tone, opacity), 1.0, true)
		_fade(head, _front, tone, opacity)
		if flash > 0.0:
			_glint(_front, 0.07, flash * 0.72)
		elif not _portrait:
			_glint(fposmod(time * 0.072, 1.0), 0.06, 0.24 + 0.38 * energy)
	_menu(marks, energy)
	_baseline(marks[4], marks[3], seal, time)

func _fade(from: float, to: float, tone: Color, opacity: float) -> void:
	if to <= from:
		return
	var points := _curve(from, to)
	for i in points.size() - 1:
		var k := 1.0 - float(i) / float(points.size() - 1)
		_sheet.draw_line(points[i], points[i + 1], Color(tone, opacity * k), 1.0, true)

func _glint(t: float, span: float, strength: float) -> void:
	var points := _curve(maxf(0.0, t - span), t)
	var n := points.size() - 1
	for i in n:
		var k := sin(PI * float(i + 1) / float(n + 1))
		_sheet.draw_line(points[i], points[i + 1], Color(BLUE, strength * k * sin(clampf(t, 0.0, 1.0) * PI)), 1.0, true)

func _menu(marks: Array[HomeLandmark], energy: float) -> void:
	var down := smoothstep(1.68, 1.84, _progress)
	if down <= 0.0:
		return
	var top := _rail
	var bottom := Vector2(_rail.x, marks[2].origin.y + marks[2].size.y)
	var reach := top.lerp(bottom, 1.0 - pow(1.0 - down, 2.4))
	_sheet.draw_line(top, reach, Color(INK, 0.20 * down), 1.0)
	for i in 3:
		var mark := marks[i]
		var phase := smoothstep(1.69 + i * 0.04, 1.76 + i * 0.04, _progress)
		if phase <= 0.0:
			continue
		var y := roundf(mark.origin.y) + 0.5
		var focus := 1.0 - pow(1.0 - mark.highlight, 3.0)
		var tick := 5.0 + 9.0 * focus
		_sheet.draw_line(Vector2(_rail.x, y), Vector2(_rail.x + tick * phase, y),
			Color(INK.lerp(BLUE, focus), (0.30 + 0.56 * focus) * phase), 1.0)
		if focus > 0.01:
			_sheet.draw_line(top, Vector2(_rail.x, lerpf(top.y, y, focus)), Color(BLUE, focus * 0.9), 1.0)
	if energy <= 0.01:
		_sheet.draw_line(top - Vector2(3.0, 0.0), top + Vector2(3.0, 0.0), Color(INK, 0.32 * down), 1.0)
		_sheet.draw_line(top - Vector2(0.0, 3.0), top + Vector2(0.0, 3.0), Color(INK, 0.32 * down), 1.0)

func _baseline(launch: HomeLandmark, leave: HomeLandmark, seal: Vector2, time: float) -> void:
	var progress := smoothstep(1.55, 1.84, _progress)
	if progress <= 0.0 or _portrait:
		return
	# Single architectural bottom datum unifying signature, launch plate, exit.
	var datum := roundf(launch.origin.y + launch.size.y) - 0.5
	var enter := Vector2(launch.origin.x - 12.0, datum)
	var start := Vector2(launch.origin.x + launch.size.x + 12.0, datum)
	var exit := Vector2(leave.origin.x - 12.0, datum)
	var from := Vector2(seal.x, datum)
	var first := 1.0 - pow(1.0 - minf(1.0, progress * 1.6), 2.0)
	var second := 1.0 - pow(1.0 - clampf(progress * 1.6 - 0.6, 0.0, 1.0), 2.0)
	var lit_a := launch.highlight
	var lit_b := leave.highlight
	if enter.x > from.x + 12.0:
		_sheet.draw_line(from, from.lerp(enter, first), Color(INK.lerp(BLUE, lit_a), 0.20 + 0.50 * lit_a), 1.0)
		_sheet.draw_line(from + Vector2(0.0, -3.0), from + Vector2(0.0, 3.0), Color(INK, 0.28 * first), 1.0)
	if exit.x > start.x + 12.0:
		_sheet.draw_line(start, start.lerp(exit, second), Color(INK.lerp(BLUE, lit_b), 0.20 + 0.50 * lit_b), 1.0)
		_sheet.draw_line(start + Vector2(0.0, -3.0), start + Vector2(0.0, 3.0), Color(INK, 0.28 * second), 1.0)
		_sheet.draw_line(exit + Vector2(0.0, -3.0), exit + Vector2(0.0, 3.0), Color(INK, 0.28 * second), 1.0)
		if progress >= 1.0:
			var t := fposmod(time * 0.11, 1.0)
			var glide := start.lerp(exit, t)
			var tail := start.lerp(exit, maxf(0.0, t - 0.09))
			_sheet.draw_line(tail, glide, Color(BLUE, 0.32 * sin(t * PI)), 1.0, true)
