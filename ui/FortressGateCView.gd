class_name FortressGateCView
extends RefCounted
## Coordinates are in the unmirrored CombatStage. Only the background faces left.
const RIG: JSON = preload("res://assets/art/fortress_c/gate_c_rig.json")
const GATE := preload("res://assets/art/fortress_c/gate_c_normal.png")
const STEAM := preload("res://assets/art/fortress_c/gate_c_vapour.png")
const SHADOW := preload("res://assets/art/fortress_c/gate_c_shadow.png")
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

static var _plume_cache_ready := false
static var _plume_left: Texture2D
static var _plume_right: Texture2D

static func _ensure_plumes() -> void:
	if _plume_cache_ready:
		return
	_plume_cache_ready = true
	var img := STEAM.get_image()
	if img == null or img.is_empty():
		return
	var w := img.get_width()
	var h := img.get_height()
	var li := img.duplicate() as Image
	var ri := img.duplicate() as Image
	for y in h:
		# Follow the diagonal gap between left (lip x~197, y=42.7/535) and right (lip x~272, y=50.0/535) plumes.
		var seam_x := lerpf(198.0, 212.0, clampf((float(y) - 60.0) / 70.0, 0.0, 1.0)) * (float(w) / 540.0)
		for x in w:
			var w_r := smoothstep(seam_x - 8.0, seam_x + 8.0, float(x))
			var c := img.get_pixel(x, y)
			li.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * (1.0 - w_r)))
			ri.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * w_r))
	_plume_left = ImageTexture.create_from_image(li)
	_plume_right = ImageTexture.create_from_image(ri)

static func _ground(c: Control, sc: float, face: float) -> void:
	# Textured soft oblique cast shadow from Blender (replaces 147 CPU draw_circle calls).
	var sh_rect := Rect2(face - 22.0 * sc, c.size.y * 0.84, 186.0 * sc, c.size.y * 0.145)
	c.draw_texture_rect(SHADOW, sh_rect, false, Color.WHITE)

static func _draw_plume(c: Control, tex: Texture2D, box: Rect2, shake: Vector2, lip_ref_y: float, phase: float, freq_d: float, freq_l: float, alpha_base: float) -> void:
	var lip_local := maxf(12.0, box.size.y * (lip_ref_y / 535.0))
	var pivot_y := box.position.y + lip_local
	var drift := (0.024 * sin(freq_d * phase) + 0.011 * sin((freq_d * 1.57) * phase + 0.9)) * box.size.x
	var lift := 1.0 + 0.068 * sin(freq_l * phase + 0.45)
	# box.position.y-safe shear transform anchored at exact nozzle lip y = box.position.y + lip_local.
	var x_axis := Vector2.RIGHT
	var y_axis := Vector2(-drift / lip_local, lift)
	var origin := shake + Vector2(drift, pivot_y * (1.0 - lift)) + Vector2(drift * (box.position.y / lip_local), 0.0)
	c.draw_set_transform_matrix(Transform2D(x_axis, y_axis, origin))
	c.draw_texture_rect(tex, box, false, Color(Color.WHITE, alpha_base + 0.11 * sin(2.1 * phase)))

static func _steam(c: Control, box: Rect2, s: Dictionary) -> void:
	if s.reduced_motion:
		c.draw_texture_rect(STEAM, box, false, Color(Color.WHITE, 0.8))
		return
	_ensure_plumes()
	var t: float = s.anim_time
	var shake := Vector2(s.current_shake)
	if _plume_left != null and _plume_right != null:
		# Independent dual-nozzle staggered sway at exact measured lips (42.7 vs 50.0 ref px).
		_draw_plume(c, _plume_left, box, shake, 42.7, t, 1.38, 1.71, 0.80)
		_draw_plume(c, _plume_right, box, shake, 50.0, t + 1.85, 1.24, 1.58, 0.78)
	else:
		_draw_plume(c, STEAM, box, shake, 47.0, t, 1.38, 1.71, 0.80)
	c.draw_set_transform(shake, 0.0)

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
