class_name EditorialShutter
extends Control
## Hypergryph / Arknights diagonal obsidian shutter powered by AE 2024 16bpc sprite sheet.
## Purely graphical (no characters); fires on_midpoint cleanly while screen is occluded.

signal shutter_finished

const SHUTTER_TEX := preload("res://assets/vfx/transitions/ae_editorial_shutter.png")
const COLS := 4
const ROWS := 4
const TOTAL := 16
const CELL_W := 480.0
const CELL_H := 270.0
const DURATION := 0.48
const MIDPOINT_T := 0.24

var _busy := false
var _elapsed := 0.0
var _mid_fired := false
var _on_mid := Callable()
var _label_code := ""
var _accent := Color("0e2eff")
var _reduced := false
var _fade_tw: Tween
var _fade_alpha := 0.0


func _ready() -> void:
	name = "EditorialShutter"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 40
	hide()
	set_process(false)


func is_busy() -> bool:
	return _busy


func play_shutter(on_midpoint: Callable, label_code := "", accent := Color("0e2eff"), reduced := false) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	if _busy:
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	_busy = true
	_elapsed = 0.0
	_mid_fired = false
	_on_mid = on_midpoint
	_label_code = label_code
	_accent = accent
	_reduced = reduced
	_fade_alpha = 0.0
	mouse_filter = MOUSE_FILTER_STOP
	show()
	AudioManager.play_sfx("sfx_shutter_transit", 1.0, -2.5, "hero")
	if reduced:
		if _fade_tw != null and _fade_tw.is_valid():
			_fade_tw.kill()
		_fade_tw = create_tween()
		_fade_tw.tween_method(_set_fade, 0.0, 0.88, 0.06)
		_fade_tw.tween_callback(_fire_mid)
		_fade_tw.tween_method(_set_fade, 0.88, 0.0, 0.06)
		_fade_tw.tween_callback(_finish)
		return
	set_process(true)
	queue_redraw()


func _set_fade(v: float) -> void:
	_fade_alpha = v
	queue_redraw()


func _fire_mid() -> void:
	if _mid_fired:
		return
	_mid_fired = true
	if _on_mid.is_valid():
		_on_mid.call()


func _finish() -> void:
	_busy = false
	_on_mid = Callable()
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	hide()
	shutter_finished.emit()


func _process(delta: float) -> void:
	if not _busy or _reduced:
		return
	_elapsed += delta
	if not _mid_fired and _elapsed >= MIDPOINT_T:
		_fire_mid()
	if _elapsed >= DURATION:
		_finish()
		return
	queue_redraw()


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	if _reduced:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.043, 0.059, 0.090, _fade_alpha))
		return
	var p := clampf(_elapsed / DURATION, 0.0, 0.999)
	var frame := mini(int(floor(p * float(TOTAL))), TOTAL - 1)
	var c := frame % COLS
	var r := int(floor(float(frame) / float(COLS)))
	var src := Rect2(float(c) * CELL_W, float(r) * CELL_H, CELL_W, CELL_H)
	draw_texture_rect_region(SHUTTER_TEX, Rect2(Vector2.ZERO, size), src, Color.WHITE)
	# Crisp editorial telemetry stamp during occluded apex (frames 5..10)
	if not _label_code.is_empty() and frame >= 5 and frame <= 10:
		var a := smoothstep(4.5, 6.0, float(frame)) * (1.0 - smoothstep(9.0, 11.0, float(frame)))
		var mid_y := roundf(size.y * 0.5)
		var fsz := 14 if size.x >= 720.0 else 11
		var font := ThemeFactory.TYPEFACE
		draw_line(Vector2(size.x * 0.14, mid_y + 22.0), Vector2(size.x * 0.42, mid_y + 22.0), Color(_accent, a * 0.92), 2.0)
		draw_string(font, Vector2(size.x * 0.14, mid_y - 24.0), _label_code, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.72, fsz, Color(0.953, 0.945, 0.922, a * 0.96))
		var sub := "RUNELINE // PRTS TRANSIT"
		draw_string(font, Vector2(0.0, mid_y - 24.0), sub, HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.86, maxi(9, fsz - 4), Color(0.68, 0.73, 0.82, a * 0.88))
