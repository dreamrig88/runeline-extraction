class_name CombatStageRenderer
extends RefCounted
## Stateless Risograph backdrop, engraving, concrete causeway, Fortress Gate, and Sci-Fi laser turret renderer (M1-5).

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
	var copper := Color("ceaf75", 0.40)
	var blue := Color(ThemeFactory.COL_KLEIN, 0.66)
	for scale_factor: float in [0.68, 0.95, 1.0]:
		canvas.draw_arc(center, radius * scale_factor, 0, TAU, 96, copper, 1, true)
	for orbit in 3:
		var start := angle + orbit * TAU / 3
		canvas.draw_arc(center, radius * 1.04, start, start + 0.79, 28, blue, 2, true)
		ThemeFactory.registration(canvas, center + Vector2.from_angle(start) * radius * 1.04, blue, 4)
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

static func draw_rift_portal(canvas: Control, spawn_x_ratio: float, anim_time: float) -> void:
	var sz := canvas.size
	var px := sz.x * spawn_x_ratio
	var py := sz.y * 0.65
	var pulse := 0.78 + 0.22 * sin(anim_time * 2.4)
	canvas.draw_line(Vector2(px, sz.y * 0.10), Vector2(px, sz.y * 0.94), ThemeFactory.COL_KLEIN * Color(1, 1, 1, 0.45), 1.5)
	canvas.draw_arc(Vector2(px, py), 46.0, -PI * 0.45, PI * 0.45, 24, ThemeFactory.COL_KLEIN * Color(1, 1, 1, 0.72 * pulse), 2.0)
	canvas.draw_arc(Vector2(px, py), 30.0, -PI * 0.42, PI * 0.42, 20, ThemeFactory.COL_INK * Color(1, 1, 1, 0.78), 1.5)
	CombatVfxSystem.draw_cross_flare(canvas, Vector2(px, py), 18.0 * pulse, 24.0 * pulse, ThemeFactory.COL_KLEIN)

static func draw_fortress_gate(canvas: Control, s: Dictionary) -> void:
	var sz := canvas.size
	var gate_face_ratio: float = float(s["gate_face_ratio"])
	var muzzle_y_ratios: PackedFloat32Array = s["muzzle_y_ratios"]
	var wall_hp: int = int(s["wall_hp"])
	var wall_max_hp: int = int(s["wall_max_hp"])
	var wall_trail: float = float(s["wall_trail"])
	var wall_flash: float = float(s["wall_flash"])
	var wall_heal_flash: float = float(s["wall_heal_flash"])
	var slit_col: Color = s["gate_color"]
	var anim_time: float = float(s["anim_time"])

	var gx := floorf(sz.x * gate_face_ratio)
	var gw := sz.x - gx
	var h := sz.y
	var hp_ratio := clampf(float(wall_hp) / float(maxi(1, wall_max_hp)), 0.0, 1.0)

	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(gx - 42.0, h * 0.64), Vector2(gx, h * 0.64),
		Vector2(gx, h), Vector2(gx - 72.0, h),
	]), Color(0.05, 0.06, 0.08, 0.22))

	canvas.draw_rect(Rect2(gx, 0.0, gw, h), Color("d6d5ce"), true)
	canvas.draw_rect(Rect2(gx, 0.0, gw * 0.35, h), Color("e6e5df"), true)

	var top_poly := PackedVector2Array([
		Vector2(gx - 26.0, 0.0), Vector2(gx + gw, 0.0),
		Vector2(gx + gw, h * 0.22), Vector2(gx - 6.0, h * 0.19),
	])
	canvas.draw_colored_polygon(top_poly, Color("151820"))
	canvas.draw_polyline(top_poly, ThemeFactory.COL_INK, 2.0)
	canvas.draw_line(Vector2(gx - 4.0, h * 0.18), Vector2(gx + gw - 6.0, h * 0.04), ThemeFactory.COL_KLEIN, 2.0)

	var bot_poly := PackedVector2Array([
		Vector2(gx - 6.0, h * 0.87), Vector2(gx + gw, h * 0.85),
		Vector2(gx + gw, h), Vector2(gx - 30.0, h),
	])
	canvas.draw_colored_polygon(bot_poly, Color("1a1e28"))
	canvas.draw_polyline(bot_poly, ThemeFactory.COL_INK, 2.0)

	var bay_rect := Rect2(gx + 4.0, h * 0.21, maxf(30.0, gw - 10.0), h * 0.65)
	canvas.draw_rect(bay_rect, Color("12151c"), true)
	var door_rect := Rect2(gx + 9.0, h * 0.23, maxf(24.0, gw - 18.0), h * 0.61)
	canvas.draw_rect(door_rect, Color("252a36"), true)
	canvas.draw_rect(Rect2(door_rect.position.x, door_rect.position.y, door_rect.size.x * 0.24, door_rect.size.y), Color("363d4d"), true)
	canvas.draw_rect(door_rect, ThemeFactory.COL_INK, false, 2.0)

	for frac: float in [0.20, 0.40, 0.60, 0.80]:
		var sy: float = door_rect.position.y + door_rect.size.y * frac
		canvas.draw_line(Vector2(door_rect.position.x, sy), Vector2(door_rect.end.x, sy), ThemeFactory.COL_INK, 3.0)
		canvas.draw_line(Vector2(door_rect.position.x + 2.0, sy + 2.0), Vector2(door_rect.end.x - 2.0, sy + 2.0), Color("d8dce4", 0.55), 1.0)

	var mid_x := door_rect.position.x + door_rect.size.x * 0.54
	var slit_pulse := 0.72 + 0.28 * sin(anim_time * (8.0 if hp_ratio < 0.35 else 2.5))
	canvas.draw_rect(Rect2(mid_x - 4.0, door_rect.position.y + 6.0, 8.0, door_rect.size.y - 12.0), ThemeFactory.COL_INK, true)
	canvas.draw_line(Vector2(mid_x, door_rect.position.y + 10.0), Vector2(mid_x, door_rect.end.y - 10.0), slit_col * Color(1, 1, 1, slit_pulse), 3.0)

	canvas.draw_line(Vector2(gx - 26.0, 0.0), Vector2(gx - 6.0, h * 0.19), ThemeFactory.COL_INK, 2.2)
	canvas.draw_line(Vector2(gx - 6.0, h * 0.19), Vector2(gx - 6.0, h * 0.87), ThemeFactory.COL_INK, 2.4)
	canvas.draw_line(Vector2(gx - 6.0, h * 0.87), Vector2(gx - 30.0, h), ThemeFactory.COL_INK, 2.2)

	if hp_ratio < 0.70:
		var fpts1 := PackedVector2Array([
			Vector2(gx - 4.0, h * 0.45), Vector2(gx + 16.0, h * 0.49),
			Vector2(gx + 30.0, h * 0.44), Vector2(gx + 46.0, h * 0.51),
		])
		canvas.draw_polyline(fpts1, ThemeFactory.COL_CRIMSON if hp_ratio < 0.35 else ThemeFactory.COL_INK, 2.6)
	if hp_ratio < 0.35:
		var fpts2 := PackedVector2Array([
			Vector2(gx - 4.0, h * 0.67), Vector2(gx + 18.0, h * 0.63),
			Vector2(gx + 36.0, h * 0.72), Vector2(gx + 52.0, h * 0.68),
		])
		canvas.draw_polyline(fpts2, ThemeFactory.COL_CRIMSON, 3.0)

	for slot in range(3):
		var my: float = h * muzzle_y_ratios[slot]
		canvas.draw_line(Vector2(gx + 8.0, my), Vector2(sz.x, my), ThemeFactory.COL_KLEIN, 2.4)
		canvas.draw_rect(Rect2(sz.x - 6.0, my - 4.0, 6.0, 8.0), ThemeFactory.COL_KLEIN, true)

	draw_scifi_laser_turret(canvas, 0, false, s)
	draw_scifi_laser_turret(canvas, 2, false, s)
	draw_scifi_laser_turret(canvas, 1, true, s)

	if wall_flash > 0.0:
		canvas.draw_rect(Rect2(gx - 12.0, 0.0, gw + 12.0, h), ThemeFactory.COL_CRIMSON * Color(1, 1, 1, wall_flash * 0.85), true)
	if wall_heal_flash > 0.0:
		var sweep_y := lerpf(h, 0.0, 1.0 - wall_heal_flash / 0.55)
		canvas.draw_rect(Rect2(gx - 8.0, sweep_y - 24.0, gw + 8.0, 48.0), ThemeFactory.COL_TEAL * Color(1, 1, 1, wall_heal_flash * 0.65), true)

	var plate := Rect2(gx - 9, 9, gw + 1, 60)
	canvas.draw_rect(plate, ThemeFactory.COL_PAPER_CARD)
	canvas.draw_rect(plate, ThemeFactory.COL_INK, false, 2)
	canvas.draw_rect(Rect2(plate.position, Vector2(4, 60)), slit_col)
	var font := canvas.get_theme_default_font()
	var origin := plate.position + Vector2(10, 14)
	canvas.draw_string(font, origin, "G A T E   /   01", HORIZONTAL_ALIGNMENT_LEFT, int(gw - 14), 10, ThemeFactory.COL_INK_SOFT)
	canvas.draw_string(font, origin + Vector2(0, 20), "%d / %d" % [wall_hp, wall_max_hp], HORIZONTAL_ALIGNMENT_LEFT, int(gw - 14), 16, ThemeFactory.COL_INK)
	draw_meter(canvas, Rect2(origin + Vector2(0, 27), Vector2(gw - 18, 10)), hp_ratio, wall_trail, slit_col)

static func draw_scifi_laser_turret(canvas: Control, slot: int, is_heavy: bool, s: Dictionary) -> void:
	var sz := canvas.size
	var gate_face_ratio: float = float(s["gate_face_ratio"])
	var muzzle_y_ratios: PackedFloat32Array = s["muzzle_y_ratios"]
	var turret_lengths: PackedFloat32Array = s["turret_lengths"]
	var muzzle_angle: PackedFloat32Array = s["muzzle_angle"]
	var muzzle_recoil: PackedFloat32Array = s["muzzle_recoil"]
	var muzzle_charge: PackedFloat32Array = s["muzzle_charge"]
	var current_shake: Vector2 = s["current_shake"]
	var anim_time: float = float(s["anim_time"])

	var piv := Vector2(floorf(sz.x * gate_face_ratio) - 8.0, sz.y * muzzle_y_ratios[slot])
	var ang: float = muzzle_angle[slot]
	var recoil: float = muzzle_recoil[slot] * (16.0 if is_heavy else 10.0)
	var pulse := 0.92 + 0.08 * sin(anim_time * 2.1 + slot * 1.7)
	var charge: float = muzzle_charge[slot] * pulse
	var len_tot: float = turret_lengths[slot]
	var sc := 1.0 if is_heavy else 0.72

	var base_r := 26.0 * sc
	canvas.draw_circle(piv + Vector2(6.0, 0.0), base_r + 3.0, ThemeFactory.COL_INK)
	canvas.draw_circle(piv + Vector2(6.0, 0.0), base_r, Color("d8d7d0"))
	canvas.draw_arc(piv + Vector2(6.0, 0.0), base_r * 0.62, 0.0, TAU, 20, ThemeFactory.COL_INK, 2.0)
	canvas.draw_circle(piv + Vector2(6.0, 0.0), base_r * 0.28, ThemeFactory.COL_KLEIN)

	canvas.draw_set_transform(current_shake + piv, ang, Vector2.ONE)
	var rx := recoil

	var shroud := PackedVector2Array([
		Vector2(20.0 * sc + rx * 0.4, -22.0 * sc),
		Vector2(-30.0 * sc + rx * 0.4, -20.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, -12.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, 14.0 * sc),
		Vector2(-28.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 22.0 * sc),
	])
	var shroud_sh := PackedVector2Array()
	for pt in shroud:
		shroud_sh.append(pt + Vector2(3.0, 4.0))
	canvas.draw_colored_polygon(shroud_sh, Color(0.05, 0.06, 0.08, 0.45))
	canvas.draw_colored_polygon(shroud, Color("f3f2ed"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-46.0 * sc + rx * 0.4, 4.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 4.0 * sc),
		Vector2(20.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(-28.0 * sc + rx * 0.4, 22.0 * sc),
		Vector2(-46.0 * sc + rx * 0.4, 14.0 * sc),
	]), Color("181c24"))
	canvas.draw_polyline(shroud, ThemeFactory.COL_INK, 2.0)
	canvas.draw_line(shroud[shroud.size() - 1], shroud[0], ThemeFactory.COL_INK, 2.0)

	if is_heavy:
		var dome := Rect2(-22.0 + rx * 0.4, -30.0, 26.0, 10.0)
		canvas.draw_rect(dome, Color("161922"), true)
		canvas.draw_rect(Rect2(-24.0 + rx * 0.4, -28.0, 7.0, 6.0), ThemeFactory.COL_KLEIN, true)
		canvas.draw_rect(dome, ThemeFactory.COL_INK, false, 1.5)

	var cap_w := 34.0 * sc
	var cap_x := -22.0 * sc + rx * 0.4
	var cap_y := -11.0 * sc
	canvas.draw_rect(Rect2(cap_x, cap_y, cap_w, 6.5 * sc), Color("161922"), true)
	canvas.draw_rect(Rect2(cap_x + 1.5, cap_y + 1.5, (cap_w - 3.0) * charge, 3.5 * sc), ThemeFactory.COL_KLEIN, true)

	for division in range(1, 5):
		var index_x := cap_x + cap_w * division / 5.0
		canvas.draw_line(Vector2(index_x, cap_y), Vector2(index_x, cap_y + 6.5 * sc), ThemeFactory.COL_INK)
	for bolt in [-1, 1]:
		canvas.draw_circle(Vector2(15 * sc + rx * 0.4, bolt * 16 * sc), 2 * sc, ThemeFactory.COL_MUTED)
	for rib in 4:
		var start := Vector2((-16 + rib * 6) * sc + rx * 0.4, 9 * sc)
		canvas.draw_line(start, start + Vector2(-3, 7) * sc, Color("87909e"), 1.5)

	var rail_x0 := -34.0 * sc + rx
	var rail_x1 := -len_tot + rx
	var rail_h := 7.0 * sc
	var gap_y := 5.5 * sc

	var core_glow := 0.55 + 0.45 * charge
	canvas.draw_rect(Rect2(rail_x1 + 6.0, -gap_y + 1.0, (rail_x0 - rail_x1) - 6.0, (gap_y - 1.0) * 2.0), Color("0d1222"), true)
	canvas.draw_line(Vector2(rail_x0, 0.0), Vector2(rail_x1 + 2.0, 0.0), ThemeFactory.COL_KLEIN * Color(1, 1, 1, core_glow), 4.2 * sc)
	canvas.draw_line(Vector2(rail_x0, 0.0), Vector2(rail_x1 + 2.0, 0.0), Color.WHITE * Color(1, 1, 1, core_glow * 0.85), 1.4 * sc)

	var upper_rail := Rect2(rail_x1, -gap_y - rail_h, rail_x0 - rail_x1, rail_h)
	var lower_rail := Rect2(rail_x1, gap_y, rail_x0 - rail_x1, rail_h)
	canvas.draw_rect(upper_rail, Color("f4f3ee"), true)
	canvas.draw_rect(upper_rail, ThemeFactory.COL_INK, false, 1.8)
	canvas.draw_rect(lower_rail, Color("d4d4ce"), true)
	canvas.draw_rect(lower_rail, ThemeFactory.COL_INK, false, 1.8)

	var coils := 4 if is_heavy else 3
	for ci in range(coils):
		var frac := (float(ci) + 0.5) / float(coils)
		var cx := lerpf(rail_x0 - 8.0 * sc, rail_x1 + 12.0 * sc, frac)
		var cw := 6.0 * sc
		canvas.draw_rect(Rect2(cx - cw * 0.5, -gap_y - rail_h - 3.0 * sc, cw, (gap_y + rail_h + 3.0 * sc) * 2.0), Color("161922"), true)
		canvas.draw_rect(Rect2(cx - cw * 0.3, -gap_y - rail_h - 1.0 * sc, cw * 0.6, (gap_y + rail_h + 1.0 * sc) * 2.0), ThemeFactory.COL_KLEIN, true)

	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(rail_x1, -gap_y - rail_h - 2.0),
		Vector2(rail_x1 - 10.0 * sc, -gap_y - 1.0),
		Vector2(rail_x1 - 4.0 * sc, -gap_y + 1.0),
		Vector2(rail_x1, -gap_y),
	]), ThemeFactory.COL_INK)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(rail_x1, gap_y + rail_h + 2.0),
		Vector2(rail_x1 - 10.0 * sc, gap_y + 1.0),
		Vector2(rail_x1 - 4.0 * sc, gap_y - 1.0),
		Vector2(rail_x1, gap_y),
	]), ThemeFactory.COL_INK)
	canvas.draw_circle(Vector2(rail_x1 - 2.0, 0.0), 4.0 * sc, ThemeFactory.COL_KLEIN)
	canvas.draw_circle(Vector2(rail_x1 - 2.0, 0.0), 2.0 * sc, Color.WHITE)

	canvas.draw_set_transform(current_shake, 0.0, Vector2.ONE)
