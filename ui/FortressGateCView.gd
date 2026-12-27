class_name FortressGateCView
extends RefCounted
## Coordinates are in the unmirrored CombatStage. Only the background faces left.
const RIG: JSON = preload("res://assets/art/fortress_c/gate_c_rig.json")
const GATE := preload("res://assets/art/fortress_c/gate_c_normal.png")
const STEAM := preload("res://assets/art/fortress_c/gate_c_vapour.png")
const LIGHT := preload("res://assets/art/fortress_c/gate_c_light.png")
const HEAVY := preload("res://assets/art/fortress_c/gate_c_heavy.png")
const ALARM := preload("res://assets/art/fortress_c/gate_c_alarm.png")
const POWER := preload("res://assets/art/fortress_c/gate_c_power.png")
const SOCKET := preload("res://assets/art/fortress_c/turret_socket.png")
const GUNS := [
	preload("res://assets/art/fortress_c/turret_twin.png"),
	preload("res://assets/art/fortress_c/turret_rail.png"),
	preload("res://assets/art/fortress_c/turret_brake.png"),
]

static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func gate_scale(sz: Vector2) -> float:
	# The old stage scale has a 0.56 floor. Short combat panels need the full
	# tested vertical clearance even when the rest of the HUD reaches its floor.
	return minf(CombatStageRenderer.stage_scale(sz), sz.y / float(RIG.data.mount.tested_min_height_over_scale))

static func face_x(sz: Vector2) -> float:
	return ceilf(sz.x * float(RIG.data.face_ratio))

static func pivot(sz: Vector2, slot: int) -> Vector2:
	return Vector2(face_x(sz) + 8.0 * gate_scale(sz), sz.y * float(RIG.data.guns[slot].y_ratio))

static func pitch(value: float) -> float:
	var limits: Array = RIG.data.mount.pitch_rad
	return clampf(value, limits[0], limits[1])

static func _gun_pose(sz: Vector2, slot: int, angle: float, recoil: float) -> Transform2D:
	var axis := pitch(angle)
	var distance := clampf(recoil, 0.0, 1.0) * float(RIG.data.guns[slot].recoil_max)
	var sc := gate_scale(sz)
	var base := pivot(sz, slot) - Vector2.from_angle(axis) * distance * sc
	return Transform2D(axis, Vector2.ONE * sc, 0.0, base)

static func tip(sz: Vector2, slot: int, angle: float, recoil: float, bore: int) -> Vector2:
	var offsets: Array = RIG.data.guns[slot].bore_offsets
	return _gun_pose(sz, slot, angle, recoil) * _point(offsets[bore % offsets.size()])

# Multiple live beams can share one mount but come from different barrels.
# Keep the firing bore on each effect as the mount swings and returns from recoil.
static func follow_shots(vfx: CombatVfxSystem, sz: Vector2, angles: PackedFloat32Array, recoils: PackedFloat32Array) -> void:
	for beam in vfx.beams:
		if beam.has("mount"):
			var slot: int = beam.mount
			beam.from_pos = tip(sz, slot, angles[slot], recoils[slot], beam.bore)
	for chain in vfx.chains:
		if chain.has("mount"):
			var slot: int = chain.mount
			chain.pts[0] = tip(sz, slot, angles[slot], recoils[slot], chain.bore)

static func _ground(c: Control, sc: float, face: float) -> void:
	# Ink fades along the road, underneath all actors and their plates.
	var foot := Vector2(face + 34.0 * sc, c.size.y * 0.914)
	var back := Vector2(-22.0 * sc, -c.size.y * 0.072)
	var cast := Vector2(120.0 * sc, -c.size.y * 0.036)
	var start := foot - Vector2(48.0 * sc, 0)
	var ink := ThemeFactory.COL_INK
	c.draw_polygon(PackedVector2Array([start, foot + cast, foot + back + cast, start + back]),
		PackedColorArray([Color(ink, 0.43), Color(ink, 0), Color(ink, 0), Color(ink, 0.26)]))
	for row in 7:
		var origin := foot + back * ((row + 0.5) / 7.0)
		for i in 21:
			var u := (i + 0.5 * (row % 2)) / 21.0
			c.draw_circle(origin + cast * u, (1.55 - u) * sc, Color(ink, 0.47 * (1.0 - u)))

static func _steam(c: Control, box: Rect2, s: Dictionary) -> void:
	if s.reduced_motion:
		c.draw_texture_rect(STEAM, box, false, Color(Color.WHITE, 0.8))
		return
	# The two plumes share one continuous alpha matte. Pin the chimney lips
	# while the upper plume drifts, so there is no seam along their overlap.
	var t: float = s.anim_time
	var lip := box.size.y * (47.0 / 535.0)
	var drift := (0.025 * sin(1.38 * t) + 0.012 * sin(2.17 * t + 0.9)) * box.size.x
	var lift := 1.0 + 0.065 * sin(1.71 * t + 0.45)
	var tr := Transform2D(Vector2.RIGHT, Vector2(-drift / lip, lift), Vector2(drift, lip * (1.0 - lift)))
	tr.origin += Vector2(s.current_shake)
	c.draw_set_transform_matrix(tr)
	c.draw_texture_rect(STEAM, box, false, Color(Color.WHITE, 0.8 + 0.11 * sin(2.1 * t)))
	c.draw_set_transform(s.current_shake, 0.0)

static func draw(c: Control, s: Dictionary) -> void:
	var sc := gate_scale(c.size)
	if sc <= 0.0:
		return
	var face := face_x(c.size)
	var box := Rect2(face - 133.0 * sc, 0, 180.0 * sc, c.size.y)
	var hp := float(s.wall_hp) / maxi(1, s.wall_max_hp)
	var layers: Array = RIG.data.gate.layers_back_to_front
	var danger := hp < float(layers[3].hp_below)
	var t := 0.0 if s.reduced_motion else float(s.anim_time)
	c.draw_set_transform(s.current_shake, 0)
	_ground(c, sc, face)
	c.draw_texture_rect(GATE, box, false)
	_steam(c, box, s)
	if hp < float(layers[2].hp_below):
		c.draw_texture_rect(LIGHT, box, false)
	if danger:
		c.draw_texture_rect(HEAVY, box, false)
		c.draw_texture_rect(ALARM, box, false, Color(CombatVfxSystem.THREAT, 0.87 + 0.13 * sin(t * 7.0)))
	var tint := CombatVfxSystem.ALLY
	if not s.charged_slots.is_empty() or not s.preview_slots.is_empty():
		tint = CombatVfxSystem.EMBER
	if danger or (s.preview_risky and not s.preview_slots.is_empty()):
		tint = CombatVfxSystem.THREAT
	c.draw_texture_rect(POWER, box, false, Color(tint, 0.85 + 0.10 * sin(t * (7.0 if danger else 2.4))))
	if not s.reduced_motion:
		if s.wall_flash > 0.0:
			c.draw_texture_rect(GATE, box, false, Color(CombatVfxSystem.THREAT, s.wall_flash * 1.85))
		if s.wall_heal_flash > 0.0:
			var band := Rect2(box.position.x, box.size.y * s.wall_heal_flash / 0.55 - 24, box.size.x, 48)
			band = band.intersection(box)
			var src := Rect2((band.position - box.position) / box.size * GATE.get_size(), band.size / box.size * GATE.get_size())
			c.draw_texture_rect_region(GATE, band, src, Color(CombatVfxSystem.FROST, s.wall_heal_flash * 1.5))
	for slot in 3:
		_mount(c, slot, s, sc, t)

static func _mount(c: Control, slot: int, s: Dictionary, sc: float, t: float) -> void:
	var p := pivot(c.size, slot)
	var powered: bool = s.charged_slots.has(slot)
	var ink := CombatVfxSystem.EMBER if powered else CombatVfxSystem.ALLY
	var radius := (37.0 if slot == 1 else 29.0) * sc
	if powered:
		var ring := radius + 2.5 * sc * sin(t * 17.0)
		c.draw_circle(p, ring + 6 * sc, Color(CombatVfxSystem.RELIC, 0.36))
		c.draw_arc(p, ring, 0, TAU, 56, ink, 5 * sc, true)
		c.draw_arc(p, ring, 0, TAU, 56, Color.WHITE, 1.8 * sc, true)
		for segment in 4:
			var rad := t * 5.0 + segment * PI * 0.5
			c.draw_arc(p, ring + 5 * sc, rad, rad + 0.65, 14, CombatVfxSystem.RELIC, 2 * sc, true)
	if s.preview_slots.has(slot):
		var preview := CombatVfxSystem.THREAT if s.preview_risky else CombatVfxSystem.EMBER
		for quadrant in 4:
			var a := PI * 0.5 * quadrant + 0.18
			c.draw_arc(p, radius + 9 * sc, a, a + 1.21, 20, ThemeFactory.COL_INK, 7 * sc, true)
			c.draw_arc(p, radius + 9 * sc, a, a + 1.21, 20, preview, 3.5 * sc, true)
	var socket := Rect2(p - _point(RIG.data.mount.socket_pivot_px) * sc / 4.0, SOCKET.get_size() * sc / 4.0)
	c.draw_texture_rect(SOCKET, socket, false)
	var pose := _gun_pose(c.size, slot, s.muzzle_angle[slot], s.muzzle_recoil[slot])
	pose.origin += Vector2(s.current_shake)
	c.draw_set_transform_matrix(pose)
	var texture: Texture2D = GUNS[slot]
	c.draw_texture_rect(texture, Rect2(-_point(RIG.data.guns[slot].pivot_px) / 4.0, texture.get_size() / 4.0), false)
	var charge: float = s.muzzle_charge[slot]
	if charge < 1.0:
		c.draw_arc(Vector2.ZERO, 10.0, -PI / 2, TAU * charge - PI / 2, 32, ink, 2.0, true)
	c.draw_set_transform(s.current_shake, 0.0)
