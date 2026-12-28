class_name CombatStageRenderer
extends RefCounted
## Stateless Risograph backdrop, engraving, concrete causeway, Fortress Gate, and Sci-Fi laser turret renderer (M1-5).

const RIFT_ANCHOR := preload("res://assets/art/fortress_c/rift_anchor.png")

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

static func draw_sky(canvas: Control, plate: Texture2D, horizon: float, sky_frac: float, anim_time: float, reduced_motion: bool = false) -> void:
	var sz := canvas.size
	var t := 0.0 if reduced_motion else anim_time
	canvas.draw_rect(Rect2(Vector2.ZERO, sz).grow(6), ThemeFactory.COL_PAPER)
	if plate:
		var x := -14.0 + 7.0 * sin(t * 0.23)
		var y := -10.0 + 3.0 * cos(t * 0.31)
		var src := Rect2(0, 0, plate.get_width(), plate.get_height() * sky_frac)
		canvas.draw_texture_rect_region(plate, Rect2(x, y, sz.x + 28, horizon - y), src)
		if plate.resource_path == "res://assets/art/bg_corridor.png":
			# Feather only the printed arc. Gate, lanes and actors are drawn later.
			HomeLandmark.draw_mist(canvas, Rect2(-sz.x * 0.18, -horizon * 0.18, sz.x * 1.38, horizon * 1.30), 0.14, Color("dbe0ea"))

static func draw_engraving(canvas: Control, horizon: float, anim_time: float, reduced_motion: bool = false) -> void:
	var sz := canvas.size
	var t := 0.0 if reduced_motion else anim_time
	var center := Vector2(sz.x * 0.44 + cos(t * 0.16) * 18, horizon * 0.54 + sin(t * 0.23) * 6)
	var radius := minf(horizon * 0.39, sz.x * 0.20)
	var angle := t * 0.085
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
		var drift := sin(t * 0.28 + band * PI) * 24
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

	# Cool low-lying atmospheric mist gradient concentrated along the horizon band
	# (never alters SHA-256-locked bg_*.png; keeps foreground actors & shadows high-contrast).
	var mist_core := Color("cdd8e8", 0.46)
	var mist_top := Color("d6e0ee", 0.0)
	var mist_bot := Color("c4d0e2", 0.0)
	canvas.draw_polygon(PackedVector2Array([
		Vector2(-10, horizon - 52), Vector2(sz.x + 10, horizon - 52),
		Vector2(sz.x + 10, horizon + 4), Vector2(-10, horizon + 4),
	]), PackedColorArray([mist_top, mist_top, mist_core, mist_core]))
	canvas.draw_polygon(PackedVector2Array([
		Vector2(-10, horizon + 4), Vector2(sz.x + 10, horizon + 4),
		Vector2(sz.x + 10, minf(sz.y + 6, horizon + 68)), Vector2(-10, minf(sz.y + 6, horizon + 68)),
	]), PackedColorArray([mist_core, mist_core, mist_bot, mist_bot]))

static func draw_rift_portal(canvas: Control, spawn_x_ratio: float, anim_time: float, reduced_motion: bool = false, horizon_y: float = -1.0) -> void:
	var sz := canvas.size
	var sc := stage_scale(sz)
	var t := 0.0 if reduced_motion else anim_time
	var px := sz.x * spawn_x_ratio
	var floor_y := sz.y * 0.84 if horizon_y < 0.0 else clampf(horizon_y + (sz.y - horizon_y) * 0.48, horizon_y + 10.0, sz.y - 14.0)
	var pulse := 0.84 if reduced_motion else (0.78 + 0.22 * sin(t * 2.4))
	# Grounded perspective rift ellipse along floor band
	canvas.draw_set_transform(Vector2(px - 6.0 * sc, floor_y), 0.0, Vector2(1.0, 0.26))
	canvas.draw_circle(Vector2.ZERO, 44.0 * sc, Color(ThemeFactory.COL_INK, 0.34))
	canvas.draw_circle(Vector2.ZERO, 30.0 * sc, Color(CombatVfxSystem.THREAT, 0.24 * pulse))
	canvas.draw_arc(Vector2.ZERO, 36.0 * sc, 0.0, TAU, 28, Color(CombatVfxSystem.THREAT, 0.65 * pulse), 2.2)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Gate-C-matched right-edge industrial abyss rift pylon (160x512 RGBA)
	var pylon_h := minf(sz.y * 0.96, 512.0 * sc * 1.05)
	var pylon_w := pylon_h * (160.0 / 512.0)
	var pylon_x := minf(sz.x - pylon_w * 0.58, px - pylon_w * 0.14)
	var pylon_rect := Rect2(pylon_x, sz.y - pylon_h, pylon_w, pylon_h)
	canvas.draw_texture_rect(RIFT_ANCHOR, pylon_rect, false)
	# Subtle abyssal fissure glow line & spark flare aligned to pylon emitter channel
	var seam_x := pylon_x + pylon_w * 0.41
	var py := pylon_rect.position.y + pylon_h * 0.52
	canvas.draw_line(Vector2(seam_x, pylon_rect.position.y + pylon_h * 0.18), Vector2(seam_x, pylon_rect.end.y - pylon_h * 0.18), Color(CombatVfxSystem.THREAT, 0.32 * pulse), 3.2 * sc, true)
	CombatVfxSystem.draw_cross_flare(canvas, Vector2(seam_x, py), 14.0 * sc * pulse, 20.0 * sc * pulse, Color(CombatVfxSystem.THREAT, 0.85 * pulse))

static func draw_frost_band(canvas: Control, xa: float, xb: float, sz: Vector2, anim_time: float, preview: bool, rl: bool, reduced_motion: bool) -> void:
	var rect := Rect2(minf(xa, xb), sz.y * 0.28, maxf(16.0, absf(xb - xa)), sz.y * 0.62)
	var col := Color("ff6556") if (preview and rl) else CombatVfxSystem.FROST
	canvas.draw_rect(rect, Color(col, 0.14 if preview else 0.19))
	canvas.draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(col, 0.85), 1.6)
	canvas.draw_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(col, 0.85), 1.6)
	var step := maxf(18.0, rect.size.x * 0.14)
	var x := rect.position.x + (0.0 if reduced_motion else fposmod(anim_time * 22.0, step))
	while x < rect.end.x:
		canvas.draw_line(Vector2(x, rect.position.y), Vector2(maxf(rect.position.x, x - 14.0), rect.end.y), Color(col, 0.22), 1.0)
		x += step

static func draw_reticle(plates: Control, font: Font, pos: Vector2, tag: String, col: Color, r: float, anim_time: float, reduced_motion: bool) -> void:
	var box := Rect2(pos - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	GridJuiceLayer.draw_corner_brackets(plates, box, maxf(7.0, r * 0.34), col, 2.2)
	var rot := 0.0 if reduced_motion else anim_time * 1.6
	plates.draw_arc(pos, r * 0.72, rot, rot + TAU * 0.75, 24, Color(col, 0.78), 1.4, true)
	var stamp := Rect2(pos.x - 11.0, box.end.y + 3.0, 22.0, 16.0)
	plates.draw_rect(stamp, col)
	plates.draw_string(font, stamp.position + Vector2(0.0, 12.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, Color.WHITE)

static func draw_fortress_gate(canvas: Control, s: Dictionary) -> void:
	FortressGateCView.draw(canvas, s)

static func turret_slot(cell: int, mid: int) -> int:
	var row := int(cell / 8)
	return 1 if (mid in [200205, 200206, 200202] or row in [2, 3]) else (0 if row <= 1 else 2)
