extends RefCounted
class_name CombatTechVfx

## Tech-illustration laser beam, AE 2024 impact spritesheet, and post-beam ion dissipation.

const BEAM_CORE_TEX: Texture2D = preload("res://assets/vfx/tech_beam_core.png")
const AE_IMPACT_TEX: Texture2D = preload("res://assets/vfx/ae_laser_impact_sheet.png")

const AE_COLS := 5
const AE_ROWS := 4
const AE_FRAMES := 20
const AE_CELL := 128
const AE_PAD := 2
const AE_STRIDE := 132
const AE_FPS := 30.0
const MAX_AE_BURSTS := 28

const INK_BACK := Color("09142b")
const KLEIN := Color("0e2eff")
const CYAN_CORE := Color("59dcff")
const WHITE := Color(1.0, 1.0, 1.0, 1.0)
const GOLD := Color("e6b84c")
const CORAL := Color("e84a2a")


static func update_ae_bursts(bursts: Array[Dictionary], dt: float) -> void:
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b["age"] = float(b["age"]) + dt
		var dur := float(b.get("dur", float(AE_FRAMES) / AE_FPS))
		if float(b["age"]) >= dur:
			bursts.remove_at(i)


static func _evict_oldest_spark(sparks: Array[Dictionary]) -> void:
	if sparks.is_empty():
		return
	var min_i := 0
	var min_ttl := float(sparks[0].get("ttl", 0.0))
	for i in range(1, sparks.size()):
		var t := float(sparks[i].get("ttl", 0.0))
		if t < min_ttl:
			min_ttl = t
			min_i = i
	var last_i := sparks.size() - 1
	if min_i != last_i:
		sparks[min_i] = sparks[last_i]
	sparks.pop_back()


static func spawn_ae_impact(
	bursts: Array[Dictionary],
	pos: Vector2,
	color: Color,
	scale_px: float = 78.0,
	rot: float = 0.0,
	speed: float = 1.0
) -> void:
	var entry := {
		"pos": pos,
		"color": color,
		"size": scale_px,
		"rot": rot,
		"age": 0.0,
		"dur": (float(AE_FRAMES) / AE_FPS) / maxf(speed, 0.4),
	}
	if bursts.size() >= MAX_AE_BURSTS:
		var old_i := 0
		var max_age := float(bursts[0].get("age", 0.0))
		for i in range(1, bursts.size()):
			var ag := float(bursts[i].get("age", 0.0))
			if ag > max_age:
				max_age = ag
				old_i = i
		bursts[old_i] = entry
		return
	bursts.append(entry)


static func spawn_beam_dissipation(
	sparks: Array[Dictionary],
	bursts: Array[Dictionary],
	from_pos: Vector2,
	to_pos: Vector2,
	color: Color,
	count: int,
	shape: String,
	max_particles: int = 380,
	reduced_motion: bool = false,
	emit_ae: bool = true
) -> void:
	var span := to_pos - from_pos
	var dist := maxf(span.length(), 1.0)
	var dir := span / dist
	var normal := Vector2(-dir.y, dir.x)
	if reduced_motion:
		var dots := mini(maxi(0, count), 4)
		for i in dots:
			if sparks.size() >= max_particles:
				_evict_oldest_spark(sparks)
			var u := (float(i) + 0.5) / float(maxi(1, dots))
			sparks.append({
				"pos": from_pos.lerp(to_pos, u), "vel": normal * (6.0 if i % 2 == 0 else -6.0),
				"drag": 2.4, "color": WHITE.lerp(color, 0.72), "size": 2.6, "shape": "mote",
				"rot": 0.0, "vrot": 0.0, "ttl": 0.28, "max_ttl": 0.28,
			})
		return

	if emit_ae:
		spawn_ae_impact(bursts, to_pos, color, 70.0 if shape == "obelisk" else 58.0, dir.angle(), 1.15)

	var total := maxi(0, count)
	while sparks.size() + total > max_particles and not sparks.is_empty():
		_evict_oldest_spark(sparks)
	for i in total:
		var t := (float(i) + randf_range(0.08, 0.90)) / float(maxi(1, total))
		var pos := from_pos.lerp(to_pos, clampf(t, 0.0, 1.0)) + normal * randf_range(-6.0, 6.0)
		var drift_sign := -1.0 if (i % 2 == 0) else 1.0
		var drift := normal * drift_sign * randf_range(18.0, 48.0)
		drift += Vector2(randf_range(-10.0, 20.0), randf_range(-42.0, -16.0))
		drift += dir * randf_range(10.0, 36.0)
		var life := randf_range(0.50, 0.88)
		var is_ion := (i % 3 != 0)
		var pcol := WHITE.lerp(color, 0.45) if (i % 4 == 0) else color
		sparks.append({
			"pos": pos,
			"vel": drift,
			"drag": randf_range(1.4, 2.2),
			"color": pcol,
			"size": randf_range(3.2, 4.8) if is_ion else randf_range(2.2, 3.6),
			"shape": "tech_ion" if is_ion else "mote",
			"rot": dir.angle() + drift_sign * 0.3,
			"vrot": randf_range(-1.8, 1.8),
			"ttl": life,
			"max_ttl": life,
		})

	# Scaled soft thermal ionization mist lingering over cooled channel
	var mist_n := mini(4, ceili(float(total) / 4.0))
	for k in mist_n:
		if sparks.size() >= max_particles:
			_evict_oldest_spark(sparks)
		var u := 0.28 + 0.19 * float(k)
		var m_pos := from_pos.lerp(to_pos, clampf(u, 0.0, 0.98)) + normal * randf_range(-7.0, 7.0)
		var m_life := randf_range(0.52, 0.82)
		sparks.append({
			"pos": m_pos,
			"vel": Vector2(randf_range(-15.0, 15.0), randf_range(-30.0, -16.0)),
			"drag": 1.8,
			"color": color,
			"size": randf_range(4.0, 5.4),
			"shape": "mist",
			"rot": 0.0,
			"vrot": 0.0,
			"ttl": m_life,
			"max_ttl": m_life,
		})


static func draw_ae_bursts(canvas: CanvasItem, bursts: Array[Dictionary]) -> void:
	for b in bursts:
		var dur := maxf(float(b.get("dur", 0.66)), 0.01)
		var p := clampf(float(b["age"]) / dur, 0.0, 0.999)
		var frame := mini(int(floor(p * float(AE_FRAMES))), AE_FRAMES - 1)
		var col_idx := frame % AE_COLS
		var row_idx := int(floor(float(frame) / float(AE_COLS)))
		var src := Rect2(
			float(col_idx * AE_STRIDE + AE_PAD),
			float(row_idx * AE_STRIDE + AE_PAD),
			float(AE_CELL),
			float(AE_CELL)
		)
		var sz := float(b.get("size", 76.0))
		var pos: Vector2 = b["pos"]
		var rot := float(b.get("rot", 0.0))
		var base_col: Color = b.get("color", KLEIN)
		# Sheet is neutral luminance white (245..255), so tint stays pure for Klein/gold/purple/crimson.
		var tint := WHITE.lerp(base_col, 0.90)
		tint.a = 0.95
		canvas.draw_set_transform(pos, rot, Vector2.ONE)
		canvas.draw_texture_rect_region(AE_IMPACT_TEX, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), src, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_tech_beam(canvas: CanvasItem, beam: Dictionary, elapsed: float, reduced: bool) -> void:
	var a: float = clampf(float(beam["ttl"]) / maxf(float(beam["max_ttl"]), 0.001), 0.0, 1.0)
	var col: Color = beam["color"]
	var w: float = float(beam["width"])
	var start: Vector2 = beam.from_pos
	var end_p: Vector2 = beam.to_pos
	var span := end_p - start
	var dist := span.length()
	if dist < 2.0:
		return
	var dir := span / dist
	var mid: int = int(beam.get("mid", 0))
	if mid in [200202, 200204, 200206]:
		end_p = start.lerp(end_p, minf(1.0, (1.0 - a) * 2.25))
		start = start.lerp(end_p, clampf(1.3 - a * 1.5, 0.0, 1.0))
		span = end_p - start
		dist = span.length()
		if dist < 2.0:
			return
		dir = span / dist
		if mid == 200204:
			canvas.draw_arc(beam.to_pos, 56.0 * (1.0 - a), 0.0, TAU, 28, Color(col, a * 0.9), 3.2, true)
	elif mid == 200205:
		end_p += dir * 44.0
		span = end_p - start
		dist = span.length()
		for k in 3:
			var center: Vector2 = beam.to_pos + dir * (float(k) * 18.0 + 15.0 * (1.0 - a))
			canvas.draw_arc(center, 8.0 + (1.0 - a) * 14.0, 0.0, TAU, 24, Color(col, a * 0.85), 1.8, true)

	var normal := Vector2(-dir.y, dir.x)
	var ang := dir.angle()
	var env := pow(a, 0.65)
	var beam_half := maxf(10.0, w * 4.2) * (0.72 + 0.36 * env)

	# Subdued ink optical backing so luminous laser remains vivid over light editorial paper & snow
	if not reduced:
		canvas.draw_line(start, end_p, Color(INK_BACK, env * 0.24), beam_half * 1.10, true)

	# Pure bcol-driven outer/inner ramp (Klein/gold/purple/crimson/frost straight to white core)
	var outer_col := Color(col, env * 0.94)
	var inner_col := Color(col.lerp(WHITE, 0.70), env * 0.98)
	canvas.draw_set_transform(start, ang, Vector2.ONE)
	canvas.draw_texture_rect(BEAM_CORE_TEX, Rect2(0.0, -beam_half, dist, beam_half * 2.0), false, outer_col)
	canvas.draw_texture_rect(BEAM_CORE_TEX, Rect2(0.0, -beam_half * 0.52, dist, beam_half * 1.04), false, inner_col)

	if not reduced and dist > 32.0:
		var pulse_t := fmod(elapsed * 3.8 + dist * 0.013, 1.0)
		var pkt_len := clampf(dist * 0.22, 26.0, 92.0)
		var pkt_x := clampf(pulse_t * maxf(dist - pkt_len * 0.4, 8.0), 0.0, maxf(dist - pkt_len, 0.0))
		canvas.draw_texture_rect(
			BEAM_CORE_TEX,
			Rect2(pkt_x, -beam_half * 0.66, minf(pkt_len, dist - pkt_x), beam_half * 1.32),
			false,
			Color(WHITE, env * 0.85)
		)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Muzzle guide caliper rails & optical impact target reticle ticks
	var rail_off := maxf(4.8, w * 1.05)
	var rail_col := Color(col.lerp(WHITE, 0.22), env * 0.78)
	canvas.draw_line(start + normal * rail_off, start + dir * 16.0 + normal * rail_off, rail_col, 1.2, true)
	canvas.draw_line(start - normal * rail_off, start + dir * 16.0 - normal * rail_off, rail_col, 1.2, true)
	var lock_r := 8.5 + (1.0 - env) * 5.5
	for sgn in [-1.0, 1.0]:
		var bp: Vector2 = end_p + normal * (lock_r * float(sgn))
		canvas.draw_line(bp - dir * 5.0, bp + dir * 5.0, Color(WHITE, env * 0.80), 1.3, true)
	canvas.draw_circle(end_p, maxf(2.8, w * 0.95), Color(WHITE, env * 0.92))


static func draw_tech_spark(canvas: CanvasItem, pt: Dictionary, a: float) -> void:
	var shape := str(pt.get("shape", "dot"))
	var col: Color = pt["color"]
	var sz: float = float(pt["size"]) * (0.38 + 0.62 * a)
	var p: Vector2 = pt["pos"]
	var c := Color(col.r, col.g, col.b, a * 0.94)
	if shape == "tech_ion":
		var vel: Vector2 = pt.get("vel", Vector2.RIGHT)
		var ang := vel.angle() if vel.length_squared() > 1.0 else float(pt.get("rot", 0.0))
		var fwd := Vector2(cos(ang), sin(ang))
		var side := Vector2(-fwd.y, fwd.x)
		var lr := sz * (1.85 + a * 0.9)
		var wr := sz * (0.48 + a * 0.25)
		canvas.draw_circle(p, sz * 1.45, Color(col, a * 0.22))
		canvas.draw_colored_polygon(PackedVector2Array([p + fwd * lr, p + side * wr, p - fwd * (lr * 0.72), p - side * wr]), c)
		canvas.draw_colored_polygon(PackedVector2Array([p + fwd * (lr * 0.5), p + side * (wr * 0.42), p - fwd * (lr * 0.36), p - side * (wr * 0.42)]), Color(WHITE, a * 0.90))
	elif shape == "mist":
		canvas.draw_circle(p, sz * (1.8 - a * 0.4), Color(col, a * 0.16))
		canvas.draw_circle(p, sz * 0.70, Color(WHITE, a * 0.28))
	elif shape == "mote":
		canvas.draw_circle(p, sz * 1.65, Color(col, a * 0.26))
		canvas.draw_circle(p, maxf(1.2, sz * 0.62), Color(WHITE, a * 0.88))
	elif shape == "shard":
		var r: float = float(pt["rot"])
		canvas.draw_colored_polygon(PackedVector2Array([
			p + Vector2(cos(r), sin(r)) * sz * 1.5,
			p + Vector2(cos(r + 2.2), sin(r + 2.2)) * sz * 0.7,
			p + Vector2(cos(r + 4.3), sin(r + 4.3)) * sz * 1.1,
		]), c)
	elif shape == "diamond":
		canvas.draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -sz), p + Vector2(sz * 0.85, 0),
			p + Vector2(0, sz), p + Vector2(-sz * 0.85, 0),
		]), c)
	elif shape == "spark":
		var v: Vector2 = Vector2(pt["vel"]).normalized() * (sz * 2.4)
		canvas.draw_line(p - v, p + v, c, 1.8, true)
	elif shape == "square":
		canvas.draw_rect(Rect2(p - Vector2(sz * 0.55, sz * 0.55), Vector2(sz * 1.1, sz * 1.1)), c, true)
	else:
		canvas.draw_circle(p, sz * 1.35, Color(col, a * 0.24))
		canvas.draw_circle(p, maxf(1.2, sz * 0.65), c)
