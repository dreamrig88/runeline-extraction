class_name CombatStageRenderer
extends RefCounted
## Stateless Risograph backdrop, engraving, concrete causeway, Fortress Gate, and Sci-Fi laser turret renderer (M1-5).

const RAILGUN := preload("res://assets/art/combat/prism_railgun.png")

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
	var sz := canvas.size
	var gate_face_ratio: float = float(s["gate_face_ratio"])
	var muzzle_y_ratios: PackedFloat32Array = s["muzzle_y_ratios"]
	var wall_hp: int = int(s["wall_hp"])
	var wall_max_hp: int = int(s["wall_max_hp"])
	var wall_flash: float = float(s["wall_flash"])
	var wall_heal_flash: float = float(s["wall_heal_flash"])
	var slit_col: Color = s["gate_color"]
	var anim_time: float = float(s["anim_time"])

	var shake: Vector2 = s.current_shake
	var assets: VisualAssetRegistry = s.get("visual_assets", null)
	if assets != null and assets.has_fortress("fortress_whalebone_v1"):
		var wall_rec := assets.get_fortress("fortress_whalebone_v1")
		var wall_tex: Texture2D = wall_rec.get("albedo", null)
		if wall_tex != null:
			var wall_sc := sz.y / maxf(1.0, float(wall_tex.get_height()))
			var wall_w := float(wall_tex.get_width()) * wall_sc
			canvas.draw_set_transform(shake, 0, Vector2.ONE)
			var wall_shadow: Texture2D = wall_rec.get("shadow", null)
			if wall_shadow != null:
				canvas.draw_texture_rect(wall_shadow, Rect2(0.0, 0.0, wall_w, sz.y), false, Color(1, 1, 1, 0.80))
			canvas.draw_texture_rect(wall_tex, Rect2(0.0, 0.0, wall_w, sz.y), false)
			var exhaust: Vector2 = wall_rec.get("sockets", {}).get("exhaust_valve", Vector2(103.0, 21.0)) * wall_sc
			var epulse := 0.85 if s.reduced_motion else (0.65 + 0.35 * sin(anim_time * 4.5))
			var ecol := CombatVfxSystem.THREAT if (float(wall_hp) / float(maxi(1, wall_max_hp)) < 0.35) else CombatVfxSystem.ALLY
			canvas.draw_circle(exhaust, 6.0 * epulse, Color(ecol, 0.35))
			canvas.draw_circle(exhaust, 2.5, Color.WHITE)
			if wall_flash > 0.0 and not s.reduced_motion:
				canvas.draw_rect(Rect2(0.0, 0.0, wall_w * 0.42, sz.y), CombatVfxSystem.THREAT * Color(1, 1, 1, wall_flash * 0.48), true)
			if wall_heal_flash > 0.0 and not s.reduced_motion:
				var sweep_y := lerpf(sz.y, 0.0, 1.0 - wall_heal_flash / 0.55)
				canvas.draw_rect(Rect2(0.0, sweep_y - 24.0, wall_w * 0.42, 48.0), CombatVfxSystem.FROST * Color(1, 1, 1, wall_heal_flash * 0.52), true)
			for slot in [0, 2, 1]:
				draw_scifi_laser_turret(canvas, slot, slot == 1, s)
			return
	canvas.draw_set_transform(shake + Vector2(sz.x, 0), 0, Vector2(-1, 1))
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
	canvas.draw_line(Vector2(gx - 4.0, h * 0.18), Vector2(gx + gw - 6.0, h * 0.04), CombatVfxSystem.ALLY, 2.0)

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
	var slit_pulse := 0.9 if s.reduced_motion else 0.72 + 0.28 * sin(anim_time * (8.0 if hp_ratio < 0.35 else 2.5))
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
		canvas.draw_polyline(fpts1, CombatVfxSystem.THREAT if hp_ratio < 0.35 else ThemeFactory.COL_INK, 2.6)
	if hp_ratio < 0.35:
		var fpts2 := PackedVector2Array([
			Vector2(gx - 4.0, h * 0.67), Vector2(gx + 18.0, h * 0.63),
			Vector2(gx + 36.0, h * 0.72), Vector2(gx + 52.0, h * 0.68),
		])
		canvas.draw_polyline(fpts2, CombatVfxSystem.THREAT, 3.0)

	for slot in range(3):
		var my: float = h * muzzle_y_ratios[slot]
		var line := CombatVfxSystem.EMBER if s.charged_slots.has(slot) else CombatVfxSystem.ALLY
		if s.preview_slots.has(slot):
			line = CombatVfxSystem.THREAT if s.preview_risky else CombatVfxSystem.EMBER
		canvas.draw_line(Vector2(gx + 8.0, my), Vector2(sz.x, my), line, 2.4)
		canvas.draw_rect(Rect2(sz.x - 6.0, my - 4.0, 6.0, 8.0), line, true)

	if wall_flash > 0.0 and not s.reduced_motion:
		canvas.draw_rect(Rect2(gx - 12.0, 0.0, gw + 12.0, h), CombatVfxSystem.THREAT * Color(1, 1, 1, wall_flash * 0.85), true)
	if wall_heal_flash > 0.0 and not s.reduced_motion:
		var sweep_y := lerpf(h, 0.0, 1.0 - wall_heal_flash / 0.55)
		canvas.draw_rect(Rect2(gx - 8.0, sweep_y - 24.0, gw + 8.0, 48.0), CombatVfxSystem.FROST * Color(1, 1, 1, wall_heal_flash * 0.65), true)

	canvas.draw_set_transform(shake, 0, Vector2.ONE)
	for slot in [0, 2, 1]:
		draw_scifi_laser_turret(canvas, slot, slot == 1, s)

static func turret_slot(cell: int, mid: int) -> int:
	var row := int(cell / 8)
	return 1 if (mid in [200205, 200206, 200202] or row in [2, 3]) else (0 if row <= 1 else 2)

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

	# The engraved plate has a diagonal bore. Centre the breech on the swivel.
	var assets: VisualAssetRegistry = s.get("visual_assets", null)
	var use_whale_wall := assets != null and assets.has_fortress("fortress_whalebone_v1")
	var sc := stage_scale(sz)
	var piv := Vector2(222.0 * (sz.y / 1024.0), sz.y * muzzle_y_ratios[slot]) if use_whale_wall \
		else Vector2(sz.x - floorf(sz.x * gate_face_ratio) + 8.0 * sc, sz.y * muzzle_y_ratios[slot])
	var angle := muzzle_angle[slot]
	var recoil := muzzle_recoil[slot] * (16.0 if is_heavy else 10.0) * sc
	var length := ((100.0 if is_heavy else 82.0) if use_whale_wall else turret_lengths[slot]) * sc
	var charge := muzzle_charge[slot]
	var powered: bool = s.charged_slots.has(slot)
	var blue := CombatVfxSystem.EMBER if powered else CombatVfxSystem.ALLY
	var r := (39.0 if is_heavy else 26.0) * sc
	if s.preview_slots.has(slot):
		var ink := CombatVfxSystem.THREAT if s.preview_risky else CombatVfxSystem.EMBER
		for quadrant in 4:
			var start := PI * 0.5 * quadrant + 0.18
			canvas.draw_arc(piv, r + 10, start, start + 1.21, 20, ThemeFactory.COL_INK, 8, true)
			canvas.draw_arc(piv, r + 10, start, start + 1.21, 20, ink, 4, true)
	if powered:
		var ring := r + 10.0 + (0.0 if s.reduced_motion else 2.5 * sin(anim_time * 17))
		canvas.draw_circle(piv, ring + 6, Color(CombatVfxSystem.RELIC, 0.43))
		canvas.draw_arc(piv, ring, 0, TAU, 56, blue, 6, true)
		canvas.draw_arc(piv, ring, 0, TAU, 56, Color.WHITE, 2.2, true)
		for segment in 4:
			var rad := (0.0 if s.reduced_motion else anim_time * 5) + segment * PI * 0.5
			canvas.draw_arc(piv, ring + 5, rad, rad + 0.65, 14, CombatVfxSystem.RELIC, 2, true)
	if not use_whale_wall:
		canvas.draw_circle(piv, r + 4, ThemeFactory.COL_INK)
		canvas.draw_circle(piv, r + 2, ThemeFactory.COL_PAPER)
		canvas.draw_circle(piv, r, Color("172138"))
		canvas.draw_arc(piv, r - 3, anim_time, anim_time + TAU * charge, 48, blue, 3, true)
		for i in 20:
			var bearing := Vector2.from_angle(i * PI / 10)
			canvas.draw_line(piv + bearing * r, piv + bearing * (r - 5), Color.WHITE)
	var direction := Vector2.from_angle(angle)
	var base := current_shake + piv - direction * recoil
	var drew_custom := false
	var is_ballista := false
	var slot_weapons: Array = s.get("slot_weapons", [])
	if assets != null:
		var mid := 200201
		if slot < slot_weapons.size():
			var mapped := int(slot_weapons[slot].get("module_id", 0))
			if mapped > 0 and assets.has_module(mapped, "turret"):
				mid = mapped
		var rec: Dictionary = assets.get_module(mid, "turret") if (mid > 0 and assets.has_module(mid, "turret")) else {}
		if not rec.is_empty():
			is_ballista = (mid == 200201)
			var csz: Vector2 = rec.get("canvas_size", Vector2(512, 512))
			var tpiv: Vector2 = rec.get("pivot", csz * 0.5)
			var sockets: Dictionary = rec.get("sockets", {})
			var muz: Vector2 = sockets.get("muzzle", Vector2(csz.x * 0.88, tpiv.y))
			var barrel_px := maxf(48.0, muz.distance_to(tpiv))
			var scale_f := length / barrel_px
			var parts: Array = rec.get("parts", [])
			if parts.is_empty():
				var tex: Texture2D = rec.get("albedo", null)
				canvas.draw_set_transform(base, angle, Vector2.ONE * scale_f)
				canvas.draw_texture_rect(tex, Rect2(-tpiv, csz), false)
			else:
				for p in parts:
					var pt: Dictionary = p
					var ptex: Texture2D = pt.get("albedo", null)
					if ptex == null:
						continue
					var ppiv: Vector2 = pt.get("pivot", tpiv)
					if str(pt.get("motion", "static")) == "static":
						canvas.draw_set_transform(current_shake + piv, 0.0, Vector2.ONE * scale_f)
						canvas.draw_texture_rect(ptex, Rect2(-tpiv, csz), false)
					else:
						canvas.draw_set_transform(base, angle, Vector2.ONE * scale_f)
						canvas.draw_texture_rect(ptex, Rect2(-ppiv, csz), false)
			drew_custom = true
	if not drew_custom:
		canvas.draw_set_transform(base, angle + 0.91, Vector2.ONE * length / 295.0)
		canvas.draw_texture_rect(RAILGUN, Rect2(-141, -269, 384, 384), false)
	if is_ballista:
		canvas.draw_set_transform(base + direction * length, angle, Vector2.ONE)
		canvas.draw_circle(Vector2.ZERO, (2.2 + 2.8 * (1.0 - charge)) * sc, Color(blue, 0.78))
		canvas.draw_circle(Vector2.ZERO, 2.0 * sc, Color.WHITE)
		canvas.draw_set_transform(current_shake, 0, Vector2.ONE)
		return
	canvas.draw_set_transform(base, angle, Vector2.ONE)
	canvas.draw_line(Vector2(13, 0), Vector2(length, 0), Color(blue, 0.42 + 0.4 * charge), 4.5, true)
	canvas.draw_line(Vector2(17, 0), Vector2(length, 0), Color.WHITE, 1.6, true)
	var aperture := (11.0 + 9.0 * (1.0 - charge) + 1.5 * sin(anim_time * 4.5)) * sc
	canvas.draw_set_transform(base + direction * length, angle, Vector2(0.42, 1))
	canvas.draw_arc(Vector2.ZERO, aperture, 0, TAU, 32, blue, 3.0 * sc, true)
	if powered:
		canvas.draw_arc(Vector2.ZERO, aperture + 5, 0, TAU, 32, Color.WHITE, 3.0, true)
		canvas.draw_arc(Vector2.ZERO, aperture + 8, 0, TAU, 32, blue, 1.5, true)
	canvas.draw_circle(Vector2.ZERO, aperture * charge * 0.72, Color(blue, 0.55))
	canvas.draw_circle(Vector2.ZERO, 3.5 * sc, Color.WHITE)
	canvas.draw_set_transform(current_shake, 0, Vector2.ONE)

static func draw_ballista_bolt(canvas: Control, start: Vector2, end: Vector2, dir: Vector2, col: Color, w: float, a: float) -> void:
	var head := start.lerp(end, clampf(1.0 - a * 0.85, 0.0, 1.0))
	var tail := head - dir * minf(head.distance_to(start), 76.0)
	var perp := Vector2(-dir.y, dir.x)
	canvas.draw_line(tail, head, Color(col, a * 0.65), maxf(2.0, w * 0.9), true)
	canvas.draw_line(tail.lerp(head, 0.35), head, Color(Color.WHITE, a), 1.6, true)
	canvas.draw_colored_polygon(PackedVector2Array([head + dir * 10.0, head - dir * 6.0 + perp * 4.5, head - dir * 3.0, head - dir * 6.0 - perp * 4.5]), Color(ThemeFactory.COL_INK, a))
	canvas.draw_colored_polygon(PackedVector2Array([head + dir * 9.0, head - dir * 5.0 + perp * 3.2, head - dir * 5.0 - perp * 3.2]), Color(col.lerp(Color.WHITE, 0.35), a))
