extends RefCounted
## Enemy animation and overprint. All positions are visual, independent of the fixed-step world.

const BLUE := Color("0e2eff")
const GOLD := Color("ecbf62")
const FLASH := preload("res://assets/shaders/combat_flash.gdshader")
var _material := ShaderMaterial.new()
var _flashes: Array[Sprite2D] = []
var _used := 0

func _init() -> void:
	_material.shader = FLASH

func prepare_hit(stage: Control, count: int) -> void:
	while _flashes.size() < mini(count, 32):
		var sprite := Sprite2D.new()
		sprite.material = _material
		sprite.visible = false
		stage.add_child(sprite)
		_flashes.append(sprite)

func begin_frame() -> void:
	for index in _used:
		_flashes[index].hide()
	_used = 0

static func extent(e: Dictionary) -> float:
	match int(e.enemy_id):
		400010: return 226.0
		400008: return 192.0 if e.boss else 130.0
		400006: return 141.0
		400007: return 78.0
	return 116.0 if e.is_elite else 88.0

func draw(stage: Control, tex: Texture2D, e: Dictionary, base: Vector2, shake: Vector2, t: float, stage_sc := 1.0) -> Rect2:
	var side := extent(e) * stage_sc
	var flying := int(e.enemy_id) in [400003, 400004, 400006, 400008, 400010]
	var speed := float(e.speed) * (1.0 - float(e.slow_milli) * 0.001) / 40.0
	var phase := t * (2.8 + speed) + float(e.phase)
	var bob := sin(phase) * (5.5 if flying else 2.3)
	var pos := base + Vector2(float(e.hit_push), bob)
	var hit := clampf(e.hit_flash / 0.13, 0, 1)
	var stretch := sin(hit * 5.5 - 1.5) * hit * 0.19
	var breath := 1.0 + cos(phase) * 0.022
	var lean := sin(phase) * 0.039 + speed * -0.037 + hit * 0.09
	var scale := Vector2(1 - stretch, 1 + stretch) * breath
	if e.boss:
		_orbits(stage, pos, side * 0.43, t)
	if int(e.defense) >= 55:
		_barrier(stage, pos, side * 0.46, t, hit)
	stage.draw_set_transform(shake + pos, lean, scale)
	var rect := Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side)
	var tint := Color("95cbff") if int(e.slow_milli) > 0 else Color.WHITE
	stage.draw_texture_rect(tex, rect, false, tint)
	if hit > 0 and _used < _flashes.size():
		var flash := _flashes[_used]
		_used += 1
		flash.texture = tex
		flash.position = shake + pos
		flash.scale = scale * side / tex.get_width()
		flash.rotation = lean
		flash.self_modulate.a = hit * hit * (0.68 if e.boss else 0.90)
		flash.show()
	stage.draw_set_transform(shake, 0, Vector2.ONE)
	if int(e.slow_milli) > 0:
		stage.draw_arc(pos, side * 0.47, t, t + TAU, 7, BLUE, 2, true)
	return Rect2(pos - Vector2(side * 0.5, side * 0.42), Vector2.ONE * side)

static func _barrier(stage: Control, pos: Vector2, r: float, t: float, hit: float) -> void:
	var strength := 0.56 + sin(t * 3) * 0.14 + hit * 0.3
	for i in 5:
		var a := PI - 0.92 + i * 0.368
		var left := Vector2.from_angle(a)
		var right := Vector2.from_angle(a + 0.34)
		var points := PackedVector2Array([pos + left * r, pos + right * r,
			pos + right * (r - 7), pos + left * (r - 3)])
		stage.draw_colored_polygon(points, Color(BLUE, strength * 0.34))
		stage.draw_line(points[0], points[1], Color(Color.WHITE, strength), 4, true)
		stage.draw_line(points[0], points[1], Color(BLUE, strength), 2, true)

static func _orbits(stage: Control, center: Vector2, radius: float, t: float) -> void:
	for ring in 2:
		var start := t * (0.59 if ring else -0.38)
		var r := radius + ring * 8.0
		var color := GOLD if ring else BLUE
		for segment in 4:
			var angle := start + segment * PI / 2
			stage.draw_arc(center, r, angle, angle + 1.32, 28, color, 1.6, true)
			var star := center + Vector2.from_angle(angle) * r
			CombatVfxSystem.draw_cross_flare(stage, star, 8, 5, color)
