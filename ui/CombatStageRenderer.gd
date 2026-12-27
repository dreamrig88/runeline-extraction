class_name CombatStageRenderer
extends RefCounted
## Stateless Risograph backdrop, engraving, concrete causeway, Fortress Gate, and Sci-Fi laser turret renderer (M1-5).

static func stage_scale(sz: Vector2) -> float:
	return clampf(minf(sz.x / 750.0, sz.y / 535.0), 0.56, 1.0)

static func draw_meter(canvas: Control, track: Rect2, ratio: float, trail: float, color: Color) -> void:
	canvas.draw_rect(track.grow(1), ThemeFactory.COL_INK)
	canvas.draw_rect(track, Color("434956"))
	if trail > ratio:
		canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * trail, track.size.y)), Color.WHITE)
	canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * ratio, track.size.y)), color)
	for i in range(1, 4):
		var x := roundf(track.position.x + track.size.x * i * 0.25)
		canvas.draw_rect(Rect2(x, track.position.y, 1, track.size.y), Color(ThemeFactory.COL_INK, 0.7))
		canvas.draw_rect(Rect2(x + 1, track.position.y, 1, 2), Color.WHITE)

static func draw_sky(canvas: Control, plate: Texture2D, horizon: float, sky_frac: float, anim_time: float) -> void:
	var sz := canvas.size
	canvas.draw_rect(Rect2(Vector2.ZERO, sz).grow(6), ThemeFactory.COL_PAPER)
	if plate:
		var x := -14.0 + 7.0 * sin(anim_time * 0.23)
		var y := -10.0 + 3.0 * cos(anim_time * 0.31)
		var src := Rect2(0, 0, plate.get_width(), plate.get_height() * sky_frac)
		canvas.draw_texture_rect_region(plate, Rect2(x, y, sz.x + 28, horizon - y), src)

static func draw_engraving(canvas: Control, horizon: float, anim_time: float) -> void:
	var sz := canvas.size
	var center := Vector2(sz.x * 0.44 + cos(anim_time * 0.16) * 18, horizon * 0.54 + sin(anim_time * 0.23) * 6)
	var radius := minf(horizon * 0.39, sz.x * 0.20)
	var angle := anim_time * 0.085
	var copper := Color("968e80", 0.35)
	var orbit_ink := Color(ThemeFactory.COL_INK_SOFT, 0.30)
	for scale_factor: float in [0.68, 0.95, 1.0]:
		canvas.draw_arc(center, radius * scale_factor, 0, TAU, 96, copper, 1, true)
	for orbit in 3:
		var start := angle + orbit * TAU / 3
		canvas.draw_arc(center, radius * 1.04, start, start + 0.79, 28, orbit_ink, 2, true)
		ThemeFactory.registration(canvas, center + Vector2.from_angle(start) * radius * 1.04, orbit_ink, 4)
	for i in 48:
		var radial := Vector2.from_angle(i * TAU / 48 - angle * 0.5)
		var tip := center + radial * radius
		canvas.draw_line(tip, tip - radial * (9 if i % 4 == 0 else 3), copper, 1)
	for band in 2:
		var drift := sin(anim_time * 0.28 + band * PI) * 24
		var origin := Vector2(sz.x * (0.10 + 0.45 * band) + drift, horizon * (0.74 - 0.48 * band))
		for row in 5:
			for column in 24:
				var coverage := sin(PI * (column + 1) / 25.0) * sin(PI * (row + 1) / 6.0)
				var dot := origin + Vector2(column * 7 + row % 2 * 3, row * 7 - column * 0.7)
				canvas.draw_circle(dot, 0.55 + coverage, Color(ThemeFactory.COL_INK if band == 0 else Color.WHITE, 0.32 * coverage))

static func draw_causeway(canvas: Control, plate: Texture2D, horizon: float, sky_frac: float, gate_face_ratio: float) -> void:
	var sz := canvas.size
	var floor_rect := Rect2(-6, horizon, sz.x + 12, sz.y - horizon + 6)
	if plate:
		var seam := plate.get_height() * sky_frac
		canvas.draw_texture_rect_region(plate, floor_rect, Rect2(0, seam, plate.get_width(), plate.get_height() - seam))
	else:
		canvas.draw_rect(floor_rect, ThemeFactory.COL_STONE)
	var mist := Color(ThemeFactory.COL_PAPER_CARD, 0.48)
	var clear := Color(mist, 0)
	canvas.draw_polygon(PackedVector2Array([
		Vector2(-6, horizon - 44), Vector2(sz.x, horizon - 44),
		Vector2(sz.x, horizon), Vector2(-6, horizon),
	]), PackedColorArray([clear, clear, mist, mist]))
	var limit := sz.x * gate_face_ratio
	for i in range(1, 6):
		var depth := pow(i / 5.0, 1.65)
		var y := lerpf(horizon + 4, sz.y - 12, depth)
		var tick := 4.0 + depth * 12.0
		canvas.draw_line(Vector2(10, y), Vector2(10 + tick, y), ThemeFactory.COL_INK)
		canvas.draw_line(Vector2(limit - tick - 32, y), Vector2(limit - 32, y), ThemeFactory.COL_INK)
	var baseline := sz.y - 12
	for i in range(25):
		var x := lerpf(42, limit - 72, i / 24.0)
		canvas.draw_line(Vector2(x, baseline), Vector2(x, baseline - (7 if i % 6 == 0 else 3)), Color(ThemeFactory.COL_INK, 0.5))

	# Wash only the engraved middle ground, leaving the gate and actors at full contrast.
	var sky := Color(ThemeFactory.COL_PAPER_CARD, 0.16)
	var ground := Color(ThemeFactory.COL_PAPER_CARD, 0.24)
	canvas.draw_polygon(PackedVector2Array([
		Vector2(-10, -10), Vector2(sz.x + 10, -10), sz + Vector2(10, 10), Vector2(-10, sz.y + 10)
	]), PackedColorArray([sky, sky, ground, ground]))

static func draw_rift_portal(canvas: Control, spawn_x_ratio: float, anim_time: float) -> void:
	var sz := canvas.size
	var sc := stage_scale(sz)
	var px := sz.x * spawn_x_ratio
	var py := sz.y * 0.65
	var pulse := 0.78 + 0.22 * sin(anim_time * 2.4)
	canvas.draw_line(Vector2(px, sz.y * 0.10), Vector2(px, sz.y * 0.94), CombatVfxSystem.THREAT * Color(1, 1, 1, 0.45), 1.5)
	canvas.draw_arc(Vector2(px, py), 46.0 * sc, PI * 0.55, PI * 1.45, 24, CombatVfxSystem.THREAT * Color(1, 1, 1, 0.72 * pulse), 2.0)
	canvas.draw_arc(Vector2(px, py), 30.0 * sc, PI * 0.58, PI * 1.42, 20, ThemeFactory.COL_INK * Color(1, 1, 1, 0.78), 1.5)
	CombatVfxSystem.draw_cross_flare(canvas, Vector2(px, py), 18.0 * sc * pulse, 24.0 * sc * pulse, CombatVfxSystem.THREAT)

static func draw_fortress_gate(canvas: Control, s: Dictionary) -> void:
	FortressGateCView.draw(canvas, s)

static func turret_slot(cell: int, mid: int) -> int:
	var row := int(cell / 8)
	return 1 if (mid in [200205, 200206, 200202] or row in [2, 3]) else (0 if row <= 1 else 2)
