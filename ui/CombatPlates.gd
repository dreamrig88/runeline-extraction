extends Control
## One sprite per live actor, pooled in drawing order. The parent draws shadows and
## barriers, then these sprites draw behind this control's VFX, meters and warnings.
const FLASH := preload("res://assets/shaders/combat_flash.gdshader")
const THREAT := CombatVfxSystem.THREAT
const FROST := CombatVfxSystem.FROST
const EMBER := CombatVfxSystem.EMBER

var _actors: Array[Sprite2D] = []
var _meters: Array[Dictionary] = []
var _boss := {}
var _used := 0
var reduced_motion := false
var _damage := 0
var _damage_timer := 0.0
var _cracks := 0
var _crack_timer := 0.0

func clear_alerts() -> void:
	_damage_timer = 0.0
	_crack_timer = 0.0

func wall_hit(amount: int) -> void:
	_damage = amount + (_damage if _damage_timer > 0.65 else 0)
	_damage_timer = 1.2

func relic_cracked() -> void:
	_cracks = 1 + (_cracks if _crack_timer > 0.0 else 0)
	_crack_timer = 2.0

func step_alerts(delta: float) -> void:
	_damage_timer = maxf(0.0, _damage_timer - delta)
	_crack_timer = maxf(0.0, _crack_timer - delta)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reserve(count: int) -> void:
	while _actors.size() < count:
		var sprite := Sprite2D.new()
		var print_ink := ShaderMaterial.new()
		print_ink.shader = FLASH
		print_ink.set_shader_parameter("threat", THREAT)
		print_ink.set_shader_parameter("ink", ThemeFactory.COL_INK)
		print_ink.set_shader_parameter("bounce_col", CombatVfxSystem.ALLY)
		print_ink.set_shader_parameter("bounce_amt", 0.14)
		sprite.material = print_ink
		sprite.show_behind_parent = true
		sprite.hide()
		add_child(sprite)
		_actors.append(sprite)

func begin_frame() -> void:
	_boss = {}
	_meters.clear()
	_used = 0

func end_frame() -> void:
	for index in range(_used, _actors.size()):
		_actors[index].hide()
	queue_redraw()

static func extent(e: Dictionary) -> float:
	match int(e.enemy_id):
		400010: return 226.0
		400008: return 192.0 if e.boss else 130.0
		400006: return 141.0
		400007: return 78.0
	return 116.0 if e.is_elite else 88.0

func place(stage: Control, tex: Texture2D, e: Dictionary, base: Vector2, shake: Vector2, t: float) -> void:
	if tex == null:
		return
	var side := extent(e) * CombatStageRenderer.stage_scale(stage.size)
	var flying := int(e.enemy_id) in [400003, 400004, 400006, 400008, 400010]
	var speed := float(e.speed) * (1.0 - float(e.slow_milli) * 0.001) / 40.0
	var motion_t := 0.0 if reduced_motion else t
	var phase := motion_t * (2.8 + speed) + float(e.phase)
	var bob := 0.0 if reduced_motion else sin(phase) * (5.5 if flying else 2.3)
	var pos := base + Vector2(0.0 if reduced_motion else float(e.hit_push), bob)
	var is_crit := bool(e.get("hit_is_crit", false))
	var hit_norm := clampf(float(e.hit_flash) / (0.16 if is_crit else 0.13), 0.0, 1.0)
	var hit := hit_norm * (0.35 if reduced_motion else 1.0)
	var stretch := 0.0 if reduced_motion else sin(hit * 5.5 - 1.5) * hit * 0.19
	var breath := 1.0 if reduced_motion else (1.0 + cos(phase) * 0.022)
	var lean := 0.0 if reduced_motion else (sin(phase) * 0.039 + speed * -0.037 + hit * 0.09)
	var scale := Vector2(1 - stretch, 1 + stretch) * breath
	if e.boss:
		_orbits(stage, pos, side * 0.43, motion_t)
	if int(e.defense) >= 55:
		_barrier(stage, pos, side * 0.46, motion_t, hit)
	if int(e.slow_milli) > 0:
		var radius := side * 0.48
		stage.draw_arc(pos, radius, motion_t, motion_t + TAU, 7, Color(ThemeFactory.COL_INK, 0.76), 4, true)
		stage.draw_arc(pos, radius, motion_t, motion_t + TAU, 7, FROST, 2.5, true)
	var actor := _actors[_used]
	_used += 1
	actor.texture = tex
	actor.position = shake + pos
	actor.scale = scale * side / tex.get_width()
	actor.rotation = lean
	var flash_peak := (0.68 if e.boss else 0.90) * (1.28 if is_crit else 1.0)
	var bcol: Color = e.get("bounce_col", CombatVfxSystem.ALLY)
	var bamt := clampf(0.14 + float(e.get("bounce_amt", 0.0)), 0.0, 1.0)
	actor.material.set_shader_parameter("flash", hit * hit * flash_peak)
	actor.material.set_shader_parameter("bounce_col", bcol)
	actor.material.set_shader_parameter("bounce_amt", bamt)
	actor.show()
	if e.boss:
		_boss = e
	else:
		_meters.append({"enemy": e, "anchor": actor.position - Vector2(0, side * 0.42 + 11)})

static func _barrier(stage: Control, pos: Vector2, r: float, t: float, hit: float) -> void:
	var strength := 0.56 + sin(t * 3) * 0.14 + hit * 0.3
	for i in 5:
		var a := PI - 0.92 + i * 0.368
		var left := Vector2.from_angle(a)
		var right := Vector2.from_angle(a + 0.34)
		var points := PackedVector2Array([pos + left * r, pos + right * r,
			pos + right * (r - 7), pos + left * (r - 3)])
		stage.draw_colored_polygon(points, Color(THREAT, strength * 0.60))
		stage.draw_line(points[0], points[1], Color(ThemeFactory.COL_INK, strength), 5, true)
		stage.draw_line(points[0], points[1], Color(THREAT, strength), 3, true)

static func _orbits(stage: Control, center: Vector2, radius: float, t: float) -> void:
	for ring in 2:
		var start := t * (0.59 if ring else -0.38)
		var r := radius + ring * 8.0
		var color := EMBER if ring else THREAT
		for segment in 4:
			var angle := start + segment * PI / 2
			stage.draw_arc(center, r, angle, angle + 1.32, 28, color, 1.6, true)
			var star := center + Vector2.from_angle(angle) * r
			CombatVfxSystem.draw_cross_flare(stage, star, 8, 5, color)

func _draw_enemy_meter(e: Dictionary, anchor: Vector2, title: String, font: Font, used: Array[Rect2]) -> void:
	var elite := bool(e.is_elite)
	var width := 58.0 if elite else 40.0
	var height := 6.0 if elite else 4.0
	var x := clampf(roundf(anchor.x - width * 0.5), 17, size.x - width - 20)
	var label := elite and int(e.enemy_id) != 400008
	var top := 21.0 if label else 5.0
	var left := 16.0 if int(e.defense) >= 15 else 10.0
	var right := 20.0 if int(e.slow_milli) > 0 else 10.0
	var lower_bound := 40.0 if _boss.is_empty() else 78.0
	var box := Rect2(x - left, maxf(lower_bound, roundf(anchor.y) - top), width + left + right, top + height + 5)
	# Try above first. Under a Boss banner, continue below the original row
	# instead of pinning successive labels to the same top edge.
	var initial_y := box.position.y
	for direction in [-1, 1]:
		box.position.y = initial_y
		for attempt in range(used.size() + 1):
			var previous_y := box.position.y
			for prev in used:
				if prev.intersects(box):
					box.position.y = prev.position.y - box.size.y - 1 if direction < 0 else prev.end.y + 1
			if box.position.y == previous_y:
				break
		if box.position.y >= lower_bound and box.end.y <= size.y:
			break
	if box.end.y > size.y:
		return
	used.append(box)
	var y := box.position.y + top
	var ratio := float(e.hp) / float(e.max_hp)
	var trail := float(e.prev_hp_visual) / float(e.max_hp)
	var origin := Vector2(x, y)
	var ink := ThemeFactory.COL_INK
	var paper := ThemeFactory.COL_PAPER_CARD
	var frame := PackedVector2Array([
		origin + Vector2(-1, -2), origin + Vector2(width + 5, -2),
		origin + Vector2(width + 1, height + 2), origin + Vector2(-5, height + 2),
		origin + Vector2(-1, -2)])
	draw_colored_polygon(frame, ink)
	draw_polyline(frame, paper, 1)
	draw_rect(Rect2(x, y, width, height), Color("555967"))
	if trail > ratio:
		draw_rect(Rect2(x, y, width * trail, height), Color.WHITE)
	draw_rect(Rect2(x, y, width * ratio, height), THREAT)
	if int(e.defense) >= 15:
		var shield := origin + Vector2(-10, height * 0.5)
		var pip := PackedVector2Array()
		for p in [Vector2(-5, -6), Vector2(5, -6), Vector2(4, 2), Vector2(0, 6), Vector2(-4, 2), Vector2(-5, -6)]:
			pip.append(shield + p)
		draw_colored_polygon(pip, THREAT)
		draw_polyline(pip, ink, 1.5)
		draw_line(shield + Vector2(0, -4), shield + Vector2(0, 2), paper, 1.5)
	if int(e.slow_milli) > 0:
		_draw_frost(origin + Vector2(width + 11, height * 0.5))
	if label:
		var tag := Rect2(x - 9, y - 20, width + 18, 16)
		draw_rect(tag, ink)
		draw_string(font, tag.position + Vector2(0, 12), title, HORIZONTAL_ALIGNMENT_CENTER, int(tag.size.x), 11, paper)

func _draw_frost(center: Vector2) -> void:
	draw_circle(center, 8, ThemeFactory.COL_INK)
	draw_circle(center, 6.5, FROST)
	for i in 3:
		var ray := Vector2.from_angle(i * PI / 3) * 5.0
		draw_line(center - ray, center + ray, ThemeFactory.COL_INK, 1.5)

func _draw_boss_banner(boss: Dictionary, title: String, font: Font, warning: float, gate: float) -> void:
	var w := minf(448.0, size.x * (0.70 if CombatStageRenderer.stage_scale(size) < 0.85 else 0.72))
	var origin := Vector2(roundf(maxf(size.x * gate + 14.0, (size.x * (1.0 + gate) - w) * 0.5)), 8 if CombatStageRenderer.stage_scale(size) < 0.85 else 12)
	var box := Rect2(origin, Vector2(w, 60))
	draw_rect(Rect2(origin + Vector2(3, 3), box.size), THREAT)
	draw_rect(box, ThemeFactory.COL_INK)
	draw_string(font, origin + Vector2(12, 22), title, HORIZONTAL_ALIGNMENT_LEFT, 155, 17, Color.WHITE)
	draw_string(font, origin + Vector2(10, 22), "%d / %d" % [boss.hp, boss.max_hp], HORIZONTAL_ALIGNMENT_RIGHT, int(w - 22), 14, EMBER)
	if int(boss.slow_milli) > 0:
		_draw_frost(origin + Vector2(136, 16))
	var track := Rect2(origin + Vector2(12, 30), Vector2(w - 24, 8))
	CombatStageRenderer.draw_meter(self, track, float(boss.hp) / boss.max_hp, float(boss.prev_hp_visual) / boss.max_hp, THREAT)
	for n in range(1, 12):
		draw_rect(Rect2(track.position + Vector2(n * track.size.x / 12, 0), Vector2(2, 8)), ThemeFactory.COL_INK)
	var warning_text := "首领来袭  /  ABYSSAL BOSS" if warning > 0 else "DEEP SIGNAL  /  ABYSSAL BOSS"
	if warning > 0:
		draw_rect(Rect2(origin.x, origin.y + 41, w, 19), THREAT)
		var sweep := (1.0 - warning / 1.7) * w
		draw_rect(Rect2(origin.x + sweep, origin.y + 41, 3, 19), EMBER)
	draw_string(font, origin + Vector2(12, 55), warning_text, HORIZONTAL_ALIGNMENT_LEFT, int(w - 24), 12, Color.WHITE)

func _draw_alerts(font: Font, used: Array[Rect2], hp_ratio: float) -> void:
	# Reserve independent slots on the gate and the causeway before placing
	# any damage numbers. A full popup queue must never hide a lost relic.
	if _damage_timer > 0.0 or hp_ratio < 0.35:
		var box := Rect2(6, 8, 92, 31)
		used.append(box.grow(3))
		draw_rect(box, ThemeFactory.COL_INK)
		draw_rect(Rect2(box.position, Vector2(4, box.size.y)), THREAT)
		var text := "城门 -%d" % _damage if _damage_timer > 0.0 else "城门告急"
		draw_string(font, box.position + Vector2(3, 21), text, HORIZONTAL_ALIGNMENT_CENTER, 87, 16, Color.WHITE)
	if _crack_timer > 0.0:
		var count := " ×%d" % _cracks if _cracks > 1 else ""
		var text := "琉璃盏碎裂%s   /   估值折半" % count
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30
		var box := Rect2(10, size.y - 45, w, 35)
		used.append(box.grow(4))
		draw_rect(box, ThemeFactory.COL_INK)
		draw_rect(Rect2(box.position, Vector2(5, box.size.y)), THREAT)
		draw_string(font, box.position + Vector2(4, 24), text, HORIZONTAL_ALIGNMENT_CENTER, int(w - 4), 17, Color.WHITE)

func draw_hud(defs: Dictionary, vfx: CombatVfxSystem, combat: bool, warning: float, gate: float, ascent: RefCounted, t: float, hp_ratio: float) -> void:
	var font := get_theme_default_font()
	if not font:
		return
	var used: Array[Rect2] = []
	_draw_alerts(font, used, hp_ratio)
	if ascent.active:
		used.append(ascent.banner_rect(size).grow(5))
	for meter in _meters:
		_draw_enemy_meter(meter.enemy, meter.anchor, defs[meter.enemy.enemy_id].name, font, used)
	vfx.draw_popups(self, font, used)
	if ascent.active:
		ascent.draw_banner(self, t)
		return
	if not _boss.is_empty() and int(_boss.hp) > 0:
		_draw_boss_banner(_boss, defs[_boss.enemy_id].name, font, warning, gate)
		return
	if not combat and hp_ratio >= 0.35 and _damage_timer <= 0:
		var pill := Rect2(8, 10, 114, 24)
		var cut := 6.0
		var bpoly := PackedVector2Array([
			pill.position,
			Vector2(pill.end.x - cut, pill.position.y),
			Vector2(pill.end.x, pill.position.y + cut),
			pill.end,
			Vector2(pill.position.x + cut, pill.end.y),
			Vector2(pill.position.x, pill.end.y - cut),
		])
		draw_colored_polygon(bpoly, Color(0.06, 0.10, 0.19, 0.88))
		draw_polyline(PackedVector2Array([bpoly[0], bpoly[1], bpoly[2], bpoly[3], bpoly[4], bpoly[5], bpoly[0]]), Color(0.32, 0.72, 1.0, 0.75), 1.1, true)
		draw_rect(Rect2(pill.position.x + 1, pill.position.y + 2, 3, pill.size.y - cut - 4), Color("38b6ff"))
		var blink := 0.85 if reduced_motion else (0.55 + 0.45 * sin(t * 4.0))
		draw_circle(pill.position + Vector2(14, pill.size.y * 0.5), 3.0, Color("59dcff", blink))
		draw_string(font, pill.position + Vector2(22, 17), "PREP // 整备中", HORIZONTAL_ALIGNMENT_LEFT, 86, 12, Color("eef5ff"))

static func draw_ground_shadows(stage: Control, enemies: Dictionary, shake: Vector2, horizon_y: float = -1.0) -> void:
	var h := horizon_y
	if h < 0.0:
		var theme: String = str(stage.get("_current_bg_theme"))
		var fracs: Dictionary = stage.SKY_FRACTIONS
		h = roundf(stage.size.y * float(fracs.get(theme, 0.785)))
	var floor_top := h + 8.0
	var floor_bot := maxf(floor_top + 4.0, stage.size.y - 10.0)
	var ink := ThemeFactory.COL_INK
	for enemy in enemies.values():
		var airborne := int(enemy.enemy_id) in [400003, 400004, 400006, 400008, 400010]
		var actor_pos: Vector2 = stage._enemy_screen_pos(enemy)
		var span := extent(enemy) * CombatStageRenderer.stage_scale(stage.size)
		var ground := Vector2(actor_pos.x, actor_pos.y + span * 0.40)
		if airborne:
			# Anchor airborne shadow onto the active floor band below horizon (never floating in sky).
			ground.y = clampf(h + (floor_bot - h) * (0.28 + 0.24 * float(enemy.y_lane)), floor_top, floor_bot)
		else:
			ground.y = clampf(ground.y, floor_top, floor_bot)
		var alt := maxf(0.0, ground.y - actor_pos.y)
		var alt_scale := clampf(1.0 - alt / maxf(stage.size.y * 0.68, 1.0), 0.44, 1.0) if airborne else 1.0
		var r_base := span * (0.37 * alt_scale if airborne else 0.41)
		var core_a := 0.39 * alt_scale if airborne else 0.45
		stage.draw_set_transform(shake + ground, 0.0, Vector2(1.0, 0.23))
		# Soft outer feather ring + mid falloff + crisp grounded AO core (0.38-0.46)
		stage.draw_circle(Vector2.ZERO, r_base * 1.46, Color(ink, core_a * 0.24))
		stage.draw_circle(Vector2.ZERO, r_base * 1.12, Color(ink, core_a * 0.54))
		stage.draw_circle(Vector2.ZERO, r_base * 0.72, Color(ink, core_a))
	stage.draw_set_transform(shake, 0.0, Vector2.ONE)
