class_name CombatVfxSystem
extends RefCounted
## Combat particles, laser beams, lightning chains, impact rings, slashes, flares, and popups (M1-5).

const MAX_PARTICLES := 380
const ALLY := Color("0e2eff")
const THREAT := Color("d92b3a")
const RELIC := Color("d4a853")
const FROST := Color("2ec4d6")
const EMBER := Color("ffcd78")
var echoes: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var chains: Array[Dictionary] = []
var flares: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var aperture_rings: Array[Dictionary] = []
var dissipate_particles: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var ambient_motes: Array[Dictionary] = []
var speed := 1
var reduced_motion := false
var _density_divisor := 1

func set_presentation(multiplier: int, reduced: bool) -> void:
	speed = clampi(multiplier, 1, 3)
	reduced_motion = reduced
	_density_divisor = speed * (2 if reduced else 1)
	if reduced:
		reset_shake()
		flares.clear()

var _kick_offset: Vector2 = Vector2.ZERO
var _kick_vel: Vector2 = Vector2.ZERO
var _tremor_timer: float = 0.0
var _tremor_max: float = 0.20
var _tremor_amp: float = 0.0

func add_kick(impulse: Vector2, tremor_amp: float = 0.0, tremor_dur: float = 0.18) -> void:
	if reduced_motion:
		return
	_kick_vel += impulse
	if _kick_vel.length() > 140.0:
		_kick_vel = _kick_vel.normalized() * 140.0
	if tremor_amp > _tremor_amp or _tremor_timer <= 0.02:
		_tremor_amp = minf(9.0, tremor_amp)
		_tremor_max = maxf(0.05, tremor_dur)
		_tremor_timer = maxf(_tremor_timer, tremor_dur)

func reset_shake() -> void:
	_kick_offset = Vector2.ZERO
	_kick_vel = Vector2.ZERO
	_tremor_timer = 0.0
	_tremor_amp = 0.0

func step_shake(delta: float) -> Vector2:
	# Bounded substeps keep the critically damped spring unconditionally stable even at <=10 FPS or tab switch.
	var rem := minf(maxf(delta, 0.0), 0.12)
	while rem > 0.0:
		var dt := minf(rem, 1.0 / 60.0)
		rem -= dt
		var accel := -_kick_offset * 340.0 - _kick_vel * 24.0
		_kick_vel += accel * dt
		_kick_offset += _kick_vel * dt
	if not _kick_offset.is_finite() or not _kick_vel.is_finite():
		reset_shake()
	_kick_offset = _kick_offset.limit_length(12.0)
	if _kick_offset.length() < 0.04 and _kick_vel.length() < 0.2:
		_kick_offset = Vector2.ZERO
		_kick_vel = Vector2.ZERO
	var tremor := Vector2.ZERO
	if _tremor_timer > 0.0:
		_tremor_timer = maxf(0.0, _tremor_timer - minf(delta, 0.12))
		var decay := _tremor_timer / maxf(0.05, _tremor_max)
		tremor = Vector2(randf_range(-1.0, 1.0), randf_range(-0.72, 0.72)) * (_tremor_amp * decay * decay)
		if _tremor_timer <= 0.0:
			_tremor_amp = 0.0
	return (_kick_offset + tremor).limit_length(9.0)

func init_ambient_motes() -> void:
	ambient_motes.clear()
	for _i in range(28):
		ambient_motes.append({
			"u": randf(), "v": randf(), "vx": randf_range(0.010, 0.026), "vy": randf_range(-0.014, -0.003),
			"r": randf_range(1.2, 2.6), "light": randf() < 0.35, "alpha": randf_range(0.22, 0.55),
		})

func clear() -> void:
	beams.clear()
	echoes.clear()
	chains.clear()
	flares.clear()
	slashes.clear()
	rings.clear()
	aperture_rings.clear()
	dissipate_particles.clear()
	popups.clear()
	reset_shake()

func _push_particle(p: Dictionary) -> void:
	if dissipate_particles.size() >= MAX_PARTICLES:
		dissipate_particles.pop_front()
	dissipate_particles.append(p)

func spawn_line_dissipation(p0: Vector2, p1: Vector2, col: Color, count: int, shape: String = "square") -> void:
	count = ceili(float(count) / _density_divisor)
	var seg_dir := (p1 - p0).normalized()
	var perp := Vector2(-seg_dir.y, seg_dir.x)
	for i in range(count):
		var frac := (float(i) + randf_range(0.0, 0.9)) / float(maxi(1, count))
		var base_pos := p0.lerp(p1, frac) + perp * randf_range(-7.0, 7.0)
		var drift := Vector2(randf_range(-24.0, 20.0), randf_range(-44.0, -8.0)) + perp * randf_range(-24.0, 24.0)
		var life := randf_range(0.27, 0.39)
		var pcol := col if randf() < 0.65 else (ThemeFactory.COL_INK if randf() < 0.55 else Color.WHITE)
		_push_particle({
			"pos": base_pos, "vel": drift, "drag": randf_range(1.6, 2.7),
			"color": pcol, "size": randf_range(2.2, 4.6), "shape": shape,
			"rot": randf_range(0.0, TAU), "vrot": randf_range(-5.0, 5.0),
			"ttl": life, "max_ttl": life,
		})

func spawn_burst_dissipation(origin: Vector2, col: Color, count: int, speed_max: float = 145.0, shape: String = "shard") -> void:
	for _i in ceili(float(count) / _density_divisor):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(24.0, speed_max)
		var life := randf_range(0.48, 1.02)
		var pcol := col if randf() < 0.68 else ThemeFactory.COL_INK
		_push_particle({
			"pos": origin + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(-18.0, -24.0),
			"drag": randf_range(1.8, 3.1),
			"color": pcol, "size": randf_range(2.2, 5.4), "shape": shape,
			"rot": randf_range(0.0, TAU), "vrot": randf_range(-7.0, 7.0),
			"ttl": life, "max_ttl": life,
		})

func _push_capped(arr: Array[Dictionary], item: Dictionary, cap: int) -> void:
	if arr.size() >= cap:
		arr.pop_front()
	arr.append(item)

func spawn_flare(pos: Vector2, col: Color, rx: float, ry: float, ttl: float = 0.24) -> void:
	if reduced_motion:
		return
	_push_capped(flares, {"pos": pos, "color": col, "rx": rx, "ry": ry, "ttl": ttl, "max_ttl": ttl}, 64)

func spawn_aperture_rings(src: Vector2, aim_dir: Vector2, col: Color, slot: int) -> void:
	# A fresh shot replaces only the rings on its own muzzle.
	for i in range(aperture_rings.size() - 1, -1, -1):
		if aperture_rings[i].slot == slot:
			aperture_rings.remove_at(i)
	for r_i in maxi(1, 4 - _density_divisor):
		_push_capped(aperture_rings, {
			"pos": src + aim_dir * (8.0 + float(r_i) * 14.0), "dir": aim_dir, "slot": slot,
			"radius": 10.0 + float(r_i) * 6.0, "color": col, "ttl": 0.22, "max_ttl": 0.22,
		}, 48)

func add_beam(from_pos: Vector2, to_pos: Vector2, col: Color, width: float, shape: String, mid: int) -> void:
	var ttl := 0.23 if mid in [200201, 200205] else 0.19
	_push_capped(beams, {
		"mid": mid, "from_pos": from_pos, "to_pos": to_pos, "color": col,
		"ttl": ttl, "max_ttl": ttl, "width": width, "shape": shape,
	}, 64)

func shatter(pos: Vector2, tex: Texture2D, size: float) -> void:
	_push_capped(echoes, {"pos": pos, "tex": tex, "size": size, "ttl": 0.27}, 16)
	spawn_burst_dissipation(pos, THREAT, 12, 164, "dot")

func add_chain(pts: Array[Vector2], col: Color, ttl: float = 0.20) -> void:
	_push_capped(chains, {"pts": pts, "color": col, "ttl": ttl, "max_ttl": ttl, "dissipated": false}, 24)

func add_ring(pos: Vector2, col: Color, max_radius: float, ttl: float = 0.28, ring_width: float = 2.2, double_ring: bool = false) -> void:
	_push_capped(rings, {
		"pos": pos, "color": col, "radius": 8.0, "max_radius": max_radius,
		"ttl": ttl, "max_ttl": ttl, "width": ring_width, "double": double_ring,
	}, 48)

func add_slash(pos: Vector2, length: float, col: Color, ttl: float = 0.26) -> void:
	_push_capped(slashes, {"pos": pos, "len": length, "ang": randf_range(-0.28, 0.28), "color": col, "ttl": ttl, "max_ttl": ttl}, 32)

func add_damage(uid: int, pos: Vector2, amount: int, critical: bool) -> void:
	# Simultaneous area hits share one total per victim. Crit stamps keep their own sum.
	for pop in popups:
		if pop.uid == uid and pop.badge == critical and pop.ttl >= (0.24 if speed == 1 else 0.12):
			pop.amount += amount
			return
	add_popup(pos, "", ALLY if critical else ThemeFactory.COL_INK, 0.43, 1.0, critical)
	popups.back().uid = uid
	popups.back().amount = amount

func add_popup(pos: Vector2, text: String, col: Color, ttl: float = 0.62, scale_val: float = 1.0, is_badge: bool = false) -> void:
	_push_capped(popups, {"pos": pos, "uid": -1, "amount": 0, "text": text, "color": col,
		"ttl": ttl, "max_ttl": ttl, "scale": scale_val, "badge": is_badge}, 32)

func step(delta: float, anim_time: float, stage_size: Vector2, gate_face_ratio: float, hp_ratio: float) -> void:
	# Motion and numbers stay on the player's clock. Shorten only the tails.
	var fade := delta * (1.0 + 0.43 * (speed - 1))
	for m in ambient_motes:
		m["u"] = fposmod(float(m["u"]) + float(m["vx"]) * delta, 1.0)
		m["v"] = fposmod(float(m["v"]) + float(m["vy"]) * delta, 1.0)

	for i in range(echoes.size() - 1, -1, -1):
		echoes[i].ttl -= fade
		if echoes[i].ttl <= 0:
			echoes.remove_at(i)
	for i in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[i]
		b["ttl"] = float(b["ttl"]) - fade
		if float(b["ttl"]) <= 0.0:
			spawn_line_dissipation(b["from_pos"], b["to_pos"], b["color"], 20, str(b["shape"]))
			beams.remove_at(i)

	for i in range(chains.size() - 1, -1, -1):
		var ch: Dictionary = chains[i]
		ch["ttl"] = float(ch["ttl"]) - fade
		if not bool(ch["dissipated"]) and float(ch["ttl"]) <= float(ch["max_ttl"]) * 0.45:
			ch["dissipated"] = true
			var pts: Array = ch["pts"]
			for k in range(pts.size() - 1):
				spawn_line_dissipation(pts[k], pts[k + 1], ch["color"], 12, "spark")
		if float(ch["ttl"]) <= 0.0:
			chains.remove_at(i)

	for i in range(aperture_rings.size() - 1, -1, -1):
		var ap: Dictionary = aperture_rings[i]
		ap["ttl"] = float(ap["ttl"]) - fade
		ap["pos"] = Vector2(ap["pos"]) + Vector2(ap["dir"]) * 48.0 * delta
		ap["radius"] = float(ap["radius"]) + 24.0 * delta
		if float(ap["ttl"]) <= 0.0:
			aperture_rings.remove_at(i)

	for i in range(flares.size() - 1, -1, -1):
		flares[i]["ttl"] = float(flares[i]["ttl"]) - fade
		if float(flares[i]["ttl"]) <= 0.0:
			flares.remove_at(i)

	for i in range(slashes.size() - 1, -1, -1):
		slashes[i]["ttl"] = float(slashes[i]["ttl"]) - fade
		if float(slashes[i]["ttl"]) <= 0.0:
			slashes.remove_at(i)

	for i in range(rings.size() - 1, -1, -1):
		var rg: Dictionary = rings[i]
		rg["ttl"] = float(rg["ttl"]) - fade
		var frac := 1.0 - clampf(float(rg["ttl"]) / float(rg["max_ttl"]), 0.0, 1.0)
		rg["radius"] = lerpf(8.0, float(rg["max_radius"]), 1.0 - pow(1.0 - frac, 2.0))
		if float(rg["ttl"]) <= 0.0:
			rings.remove_at(i)

	for i in range(dissipate_particles.size() - 1, -1, -1):
		var pt: Dictionary = dissipate_particles[i]
		pt["ttl"] = float(pt["ttl"]) - fade
		var vel: Vector2 = pt["vel"]
		var drag: float = float(pt["drag"])
		vel = vel * maxf(0.0, 1.0 - drag * delta)
		vel += Vector2(6.0 * sin(anim_time * 3.0 + float(i)), -16.0) * delta
		pt["vel"] = vel
		pt["pos"] = Vector2(pt["pos"]) + vel * delta
		pt["rot"] = float(pt["rot"]) + float(pt["vrot"]) * delta
		if float(pt["ttl"]) <= 0.0:
			dissipate_particles.remove_at(i)

	for i in range(popups.size() - 1, -1, -1):
		var pop: Dictionary = popups[i]
		pop["ttl"] = float(pop["ttl"]) - delta
		var frac := 1.0 - clampf(float(pop["ttl"]) / maxf(0.01, float(pop["max_ttl"])), 0.0, 1.0)
		var rise := lerpf(56.0, 14.0, clampf(frac * 1.4, 0.0, 1.0))
		pop["pos"] = Vector2(pop["pos"]) + Vector2(0.0, -rise * delta)
		if float(pop["ttl"]) <= 0.0:
			popups.remove_at(i)

	if hp_ratio < 0.68 and randf() < delta * (4.5 if hp_ratio < 0.35 else 1.8):
		var spos := Vector2(stage_size.x * gate_face_ratio + randf_range(-10.0, 12.0), stage_size.y * randf_range(0.32, 0.84))
		spawn_burst_dissipation(spos, THREAT if hp_ratio < 0.35 else ALLY, 2, 55.0, "square")

func draw_dust(canvas: Control, stage_size: Vector2, gate_face_ratio: float) -> void:
	for m in ambient_motes:
		var pos := Vector2(stage_size.x * lerpf(gate_face_ratio + 0.04, 1.0, m.u), float(m.v) * stage_size.y)
		var col := Color.WHITE if bool(m.light) else ThemeFactory.COL_INK
		var opacity := float(m.alpha) * sin(float(m.v) * PI)
		canvas.draw_circle(pos, float(m.r) * 0.75, Color(col, opacity))
		if float(m.r) > 2.0:
			canvas.draw_circle(pos + Vector2(4, -4), 0.9, Color(col, opacity * 0.6))

func draw_fx(canvas: Control) -> void:
	for echo in echoes:
		var a := float(echo.ttl) / 0.27
		var side := float(echo.size) * (1.23 - a * 0.23)
		var corner: Vector2 = echo.pos - Vector2.ONE * side * 0.5
		canvas.draw_texture_rect(echo.tex, Rect2(corner, Vector2.ONE * side), false, Color(THREAT, a * 0.60))
	for pt in dissipate_particles:
		var a := clampf(float(pt["ttl"]) / float(pt["max_ttl"]), 0.0, 1.0)
		var col: Color = pt["color"]
		var sz: float = float(pt["size"]) * (0.35 + 0.65 * a)
		var p: Vector2 = pt["pos"]
		var shape := str(pt["shape"])
		var c := col * Color(1, 1, 1, a * 0.94)
		if shape == "dot":
			canvas.draw_circle(p, sz * 0.65, c)
		elif shape == "shard":
			var r: float = float(pt["rot"])
			var pts := PackedVector2Array([
				p + Vector2(cos(r), sin(r)) * sz * 1.5,
				p + Vector2(cos(r + 2.2), sin(r + 2.2)) * sz * 0.7,
				p + Vector2(cos(r + 4.3), sin(r + 4.3)) * sz * 1.1,
			])
			canvas.draw_colored_polygon(pts, c)
		elif shape == "diamond":
			var pts := PackedVector2Array([
				p + Vector2(0, -sz), p + Vector2(sz * 0.85, 0),
				p + Vector2(0, sz), p + Vector2(-sz * 0.85, 0),
			])
			canvas.draw_colored_polygon(pts, c)
		elif shape == "spark":
			var v: Vector2 = Vector2(pt["vel"]).normalized() * (sz * 2.4)
			canvas.draw_line(p - v, p + v, c, 1.8)
		elif shape == "square":
			canvas.draw_rect(Rect2(p - Vector2(sz * 0.6, sz * 0.6), Vector2(sz * 1.2, sz * 1.2)), c, true)
		else:
			canvas.draw_circle(p, sz * 0.72, c)

	for ap in aperture_rings:
		var a := clampf(float(ap["ttl"]) / float(ap["max_ttl"]), 0.0, 1.0)
		var p: Vector2 = ap["pos"]
		var dir: Vector2 = ap["dir"]
		var perp := Vector2(-dir.y, dir.x)
		var r: float = float(ap["radius"])
		var col: Color = ap["color"]
		var pts := PackedVector2Array()
		for k in range(17):
			var ang := float(k) * (TAU / 16.0)
			pts.append(p + perp * (cos(ang) * r) + dir * (sin(ang) * r * 0.28))
		canvas.draw_polyline(pts, col * Color(1, 1, 1, a * 0.9), 2.0)

	for rg in rings:
		var a := clampf(float(rg["ttl"]) / float(rg["max_ttl"]), 0.0, 1.0)
		var col: Color = rg["color"]
		var rw := float(rg.get("width", 2.2))
		var r := float(rg["radius"])
		var pos: Vector2 = rg["pos"]
		canvas.draw_arc(pos, r, 0.0, TAU, 36, col * Color(1, 1, 1, a * 0.9), rw)
		if bool(rg.get("double", false)):
			canvas.draw_arc(pos, r * 0.72, 0.0, TAU, 28, Color(Color.WHITE, a * 0.80), maxf(1.2, rw * 0.55))
			for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				canvas.draw_line(pos + dir * (r - 3.0), pos + dir * (r + 5.0), Color(col, a * 0.88), 1.5)

	for b in beams:
		var a := clampf(float(b["ttl"]) / float(b["max_ttl"]), 0.0, 1.0)
		var col: Color = b["color"]
		var w: float = float(b["width"])
		var start: Vector2 = b.from_pos
		var end: Vector2 = b.to_pos
		var dir := start.direction_to(end)
		if b.mid == 200201: CombatStageRenderer.draw_ballista_bolt(canvas, start, end, dir, col, w, a); continue
		if b.mid in [200202, 200204, 200206]:
			# Fan out from the same muzzle, then leave short tapering streaks.
			end = start.lerp(end, minf(1, (1 - a) * 2.25))
			start = start.lerp(end, clampf(1.3 - a * 1.5, 0, 1))
			draw_cross_flare(canvas, end, 11, 6, Color(col, a))
			if b.mid == 200204:
				canvas.draw_arc(b.to_pos, 56 * (1 - a), 0, TAU, 24, Color(col, a), 4, true)
		elif b.mid == 200205:
			end += dir * 48.0
			for k in 3:
				var center: Vector2 = b.to_pos + dir * (k * 18 + 15 * (1 - a))
				canvas.draw_arc(center, 8 + (1 - a) * 14, 0, TAU, 20, Color(col, a), 2, true)
		if not reduced_motion:
			canvas.draw_line(start, end, Color(col, a * (0.34 if speed == 1 else 0.18)), w * 3.6)
		canvas.draw_line(start, end, Color(col, a * 0.92), w * 1.55)
		canvas.draw_line(start, end, Color(Color.WHITE, a * (0.48 if reduced_motion else 1.0)), maxf(1.5, w * 0.65))

	for ch in chains:
		var a := clampf(float(ch["ttl"]) / float(ch["max_ttl"]), 0.0, 1.0)
		var pts: Array = ch["pts"]
		var col: Color = ch["color"]
		for k in range(pts.size() - 1):
			var p0: Vector2 = pts[k]
			var p1: Vector2 = pts[k + 1]
			var seg := PackedVector2Array([p0])
			for s in range(1, 5):
				var t := float(s) / 5.0
				var mid := p0.lerp(p1, t)
				if not reduced_motion:
					mid += Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
				seg.append(mid)
			seg.append(p1)
			canvas.draw_polyline(seg, col * Color(1, 1, 1, a * 0.85), 4.2)
			canvas.draw_polyline(seg, Color.WHITE * Color(1, 1, 1, a), 1.6)

	for sl in slashes:
		var a := clampf(float(sl["ttl"]) / float(sl["max_ttl"]), 0.0, 1.0)
		var p: Vector2 = sl["pos"]
		var dir := Vector2(cos(float(sl["ang"])), sin(float(sl["ang"])))
		var half := float(sl["len"]) * (0.65 + 0.55 * (1.0 - a))
		canvas.draw_line(p - dir * half, p + dir * half, Color(sl["color"]) * Color(1, 1, 1, a * 0.78), 4.6 * a)
		canvas.draw_line(p - dir * half, p + dir * half, Color.WHITE * Color(1, 1, 1, a), 1.8)

	for fl in flares:
		var a := clampf(float(fl["ttl"]) / float(fl["max_ttl"]), 0.0, 1.0)
		var s := 0.5 + 0.5 * a
		draw_cross_flare(canvas, fl["pos"], float(fl["rx"]) * s, float(fl["ry"]) * s, Color(fl["color"]) * Color(1, 1, 1, a))

static func draw_cross_flare(canvas: Control, pos: Vector2, rx: float, ry: float, col: Color) -> void:
	canvas.draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), col * Color(1, 1, 1, 0.72), 3.6)
	canvas.draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), col * Color(1, 1, 1, 0.72), 3.6)
	canvas.draw_line(pos - Vector2(rx, 0), pos + Vector2(rx, 0), Color.WHITE * Color(1, 1, 1, col.a), 1.4)
	canvas.draw_line(pos - Vector2(0, ry), pos + Vector2(0, ry), Color.WHITE * Color(1, 1, 1, col.a), 1.4)
	canvas.draw_circle(pos, 3.0, Color.WHITE * Color(1, 1, 1, col.a))

func draw_popups(canvas: Control, font: Font, used: Array[Rect2]) -> void:
	# Resolve collisions after edge clamping, newest hit first.
	for i in range(popups.size() - 1, -1, -1):
		var pop: Dictionary = popups[i]
		var max_ttl := maxf(0.01, float(pop["max_ttl"]))
		var a := clampf(float(pop["ttl"]) / max_ttl, 0.0, 1.0)
		var age := 1.0 - a
		var punch := 1.0 + 0.18 * maxf(0.0, 1.0 - age * 6.5)
		var col: Color = pop["color"]
		var fsz := int(round(15.0 * float(pop["scale"]) * punch))
		var txt := str(pop["text"])
		if pop.uid >= 0:
			txt = ("CRIT %d" if pop.badge else "%d") % pop.amount
		var pos: Vector2 = pop["pos"]
		var width := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 14
		pos.x = clampf(pos.x, 8, canvas.size.x - width)
		var box := Rect2(pos.x - 5, maxf(82, pos.y - fsz), width, fsz + 8)
		var free := false
		for lane in 6:
			free = true
			for previous in used:
				if previous.intersects(box):
					free = false
					box.position.y = previous.position.y - box.size.y - 2
					if box.position.y < 82:
						box.position = Vector2(box.position.x - width - 8, maxf(82, pos.y - fsz))
					break
			if free:
				break
		if not free or box.position.x < 8 or box.end.y > canvas.size.y:
			continue
		used.append(box)
		pos = box.position + Vector2(5, fsz)
		if bool(pop.get("badge", false)):
			canvas.draw_rect(box, Color(ThemeFactory.COL_INK, a * 0.90), true)
			canvas.draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(col, a), true)
			canvas.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, int(width), fsz, Color(col if col == RELIC else Color.WHITE, a))
		else:
			for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				canvas.draw_string(font, pos + off, txt, HORIZONTAL_ALIGNMENT_LEFT, int(width), fsz, Color(0.96, 0.96, 0.94, a * 0.92))
			canvas.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, int(width), fsz, col * Color(1, 1, 1, a))
