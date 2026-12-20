extends RefCounted
## The ascent uses combat ticks for progress. Particles and heartbeat use the
## presentation clock so visual hitstop can never delay settlement.

const INK := ThemeFactory.COL_INK
const GOLD := Color("ffe19a")
const WHITE := Color("fffdf1")
const WHALE := preload("res://assets/art/home_layers/layer_2_core.png")
const WHALE_BOUNDS := Rect2(182, 209, 867, 321)
var reduced_motion := false
var active := false
var charged_slots := {}
var preview_slots := {}
var preview_risky := false
var _turrets := {}
var _seconds := 0.0
var _progress := 0.0
var _hz := 20.0

func configure(rules: Dictionary) -> void:
	_hz = float(rules.tick_hz)

func sync(snapshot: Dictionary) -> void:
	active = snapshot.extraction_active
	if active:
		_seconds = ceilf(10.0 * snapshot.extraction_ticks_left / _hz) * 0.1
		_progress = 1.0 - float(snapshot.extraction_ticks_left) / snapshot.extraction_duration_ticks
	# Several grid turrets can share a physical muzzle. Use the same mapping
	# for the preview, the active ring and EVT_TURRET_FIRED.
	_turrets.clear()
	for link in snapshot.links:
		if link.kind == "BUFF_TURRET":
			_turrets[link.to_cell] = -1
	for item in snapshot.grid:
		if _turrets.has(item.cell):
			_turrets[item.cell] = CombatStageRenderer.turret_slot(item.cell, item.template_id)
	preview_risky = snapshot.overload_risky
	if snapshot.phase != "COMBAT" or snapshot.overload_cooldown_left > 0 or snapshot.overload_charges <= 0:
		preview_slots.clear()
	charged_slots.clear()
	if snapshot.overload_ticks_left > 0:
		_mark_slots(snapshot.overload_cells, charged_slots)

func preview_branch(cells: Array) -> void:
	preview_slots.clear()
	_mark_slots(cells, preview_slots)

func _mark_slots(cells: Array, slots: Dictionary) -> void:
	for cell in cells:
		if _turrets.has(cell):
			slots[_turrets[cell]] = true

func draw_light(canvas: Control, t: float) -> void:
	if not active:
		return
	var size := canvas.size
	var horizon := size.y * (0.32 + _progress * 0.63)
	var glow := 0.19 + 0.68 * _progress
	var top := Color(WHITE, glow)
	var clear := Color(GOLD, 0)
	canvas.draw_polygon(PackedVector2Array([Vector2(-12, -12), Vector2(size.x + 12, -12),
		Vector2(size.x + 12, horizon), Vector2(-12, horizon)]), PackedColorArray([top, top, clear, clear]))
	# The engraved whale rises behind the actors. Frame it with the same
	# blue registration window as the cover without masking the firing lanes.
	if _seconds <= 5.0:
		var rise := smoothstep(0.0, 5.0, 5.0 - _seconds)
		var weight := smoothstep(0.0, 0.8, 5.0 - _seconds)
		var width := minf(size.x * 0.73, size.y * 1.1)
		var extent := WHALE_BOUNDS.size * (width / WHALE_BOUNDS.size.x)
		var y := size.y * (0.32 if reduced_motion else lerpf(0.47, 0.30, rise))
		var center := Vector2(size.x * 0.56, y)
		var window := Rect2(center - extent * 0.43, extent * 0.86)
		canvas.draw_rect(window, Color(CombatVfxSystem.ALLY, weight * 0.23))
		canvas.draw_texture_rect_region(WHALE, Rect2(center - extent * 0.5, extent), WHALE_BOUNDS, Color(WHITE, weight * 0.55))
	if reduced_motion:
		return
	# Slanted, ridged shafts in the middle distance. The actors retain their contrast.
	for i in 10:
		var x := size.x * (0.22 + i * 0.094 + 0.032 * sin(t * 0.7 + i * 2.2))
		var ray := size.x * (0.022 + (i % 4) * 0.012)
		var toe := Vector2(x - horizon * 0.42, horizon * (0.64 + 0.3 * cos(t * 1.3 + i)))
		var color := Color(GOLD if i % 2 else WHITE, glow * 0.7)
		canvas.draw_polygon(PackedVector2Array([Vector2(x, -10), Vector2(x + ray, -10),
			toe + Vector2(ray * 0.46, 0), toe]), PackedColorArray([color, color, clear, clear]))
	for i in 32:
		var x := 0.20 + 0.78 * fposmod(i * 0.618 + 0.02 * sin(t * 0.9 + i), 1.0)
		var rise := fposmod(i * 0.379 + t * (0.23 + 0.032 * (i % 7)), 1.0)
		var p := size * Vector2(x, 1.0 - rise)
		var alpha := sin(PI * rise) * glow
		canvas.draw_line(p, p + Vector2(-1, 4 + i % 9), Color(WHITE, alpha), 1.6)
		if i % 6 == 0:
			CombatVfxSystem.draw_cross_flare(canvas, p, 5, 9, Color(GOLD, alpha))

func banner_rect(size: Vector2) -> Rect2:
	var compact := size.x < 650
	var width := minf(422, size.x - 132)
	var x := maxf(105, (size.x - width) * 0.5)
	return Rect2(roundf(x), 7 if compact else 12, width, 43 if compact else 54)

func draw_banner(canvas: Control, t: float) -> void:
	var box := banner_rect(canvas.size)
	var small := box.size.y < 50
	var w := box.size.x
	var h := box.size.y
	var heart := pow(maxf(0.0, cos(t * 9.0)), 4.0) if _seconds <= 5 and not reduced_motion else 0.0
	var accent := GOLD.lerp(Color.WHITE, heart)
	var font := canvas.get_theme_default_font()
	canvas.draw_set_transform(box.position, 0, Vector2.ONE)
	canvas.draw_rect(Rect2(3, 3, w, h), CombatVfxSystem.RELIC)
	canvas.draw_rect(Rect2(0, 0, w, h), INK)
	canvas.draw_rect(Rect2(2, 2, w - 4, h - 4), Color(accent, 0.64 + 0.36 * heart), false, 1)
	var baseline := 24.0 if small else 31.0
	for i in 3:
		var a := Vector2(21, baseline - 16 + i * 5)
		canvas.draw_polyline(PackedVector2Array([a + Vector2(-6, 4), a, a + Vector2(6, 4)]), accent, 2)
	canvas.draw_string(font, Vector2(39, baseline), "巨鲸上浮  /  坚守城门", HORIZONTAL_ALIGNMENT_LEFT, int(w - 132), 16 if small else 19, accent)
	# Centre each numeral in a fixed cell even with proportional CJK fonts.
	var remaining := "%4.1fs" % _seconds
	var advance := 13 if small else 15
	for i in remaining.length():
		var pos := Vector2(w - 15 - advance * (remaining.length() - i), baseline)
		canvas.draw_string(font, pos, remaining[i], HORIZONTAL_ALIGNMENT_CENTER, advance, 20 if small else 24, WHITE)
	var tick := (w - 26) / 40
	for i in 40:
		var lit := float(i) < _progress * 40.0
		var height := 6 if i % 5 == 0 else 4
		canvas.draw_rect(Rect2(13 + i * tick, h - 7 - height, tick - 2, height), accent if lit else Color("555967"))
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
