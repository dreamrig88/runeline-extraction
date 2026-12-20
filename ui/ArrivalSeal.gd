extends Control
## One-shot presentation only. Settlement has already happened in the simulation.
const Sea := preload("res://ui/Ascent.gd")
const PAPER := ThemeFactory.COL_PAPER_CARD
const INK := ThemeFactory.COL_INK
const BLUE := ThemeFactory.COL_KLEIN
const LENGTH := 0.65
var _icons: Array[Texture2D] = []
var _amount := ""
var _time := 0.0

static func breakdown(receipt: Dictionary) -> String:
	var base := 0
	for item in receipt.get("payouts", []):
		base += int(item.base)
	var total := int(receipt.earned_currency)
	if receipt.outcome == "FAILED_VAULT_ONLY" or receipt.get("legacy_receipt", false) or base > total:
		return "灵髓  +%d" % total
	return "%d 基础  +  %d 护航  =  %d 灵髓" % [base, total - base, total]

func begin(receipt: Dictionary, icon_provider: Callable) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	for item in receipt.get("payouts", []):
		var icon: Texture2D = icon_provider.call(int(item.template_id))
		if icon != null:
			_icons.append(icon)
	_amount = breakdown(receipt)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey or event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			queue_free()

func _process(delta: float) -> void:
	_time += delta
	if _time >= LENGTH:
		queue_free()
	else:
		modulate.a = 1.0 - smoothstep(0.54, LENGTH, _time)
		queue_redraw()

func _draw() -> void:
	var w := minf(528, minf(size.x - 44, size.y * 1.12))
	var c := size * 0.5
	var rise := smoothstep(0.0, 0.31, _time)
	var box := Rect2(c - Vector2(0.5, 0.31) * w, Vector2(w, w * 0.62))
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.90))
	draw_rect(box, PAPER)
	var window := Rect2(box.position + Vector2(10, 10), Vector2(w - 20, w * 0.41))
	draw_rect(window, BLUE)
	var whale := Vector2(w * 0.94, w * 0.94 * Sea.WHALE_BOUNDS.size.y / Sea.WHALE_BOUNDS.size.x)
	var middle := window.get_center() + Vector2.DOWN * (1.0 - rise) * w * 0.11
	draw_texture_rect_region(Sea.WHALE, Rect2(middle - whale * 0.5, whale), Sea.WHALE_BOUNDS, Color(Color.WHITE, rise))
	var n := mini(_icons.size(), 8)
	var step := minf(54, (w - 42) / maxi(n, 1))
	for i in n:
		var stamp := smoothstep(0.17, 0.31, _time - i * 0.017)
		var at := Vector2(c.x + (i - (n - 1) * 0.5) * step, window.end.y)
		var r := step * (0.46 + 0.18 * (1.0 - stamp))
		draw_circle(at, r, Color(PAPER, stamp))
		draw_arc(at, r - 2, 0, TAU, 40, Color(INK, stamp), 2, true)
		var extent := Vector2.ONE * r * 1.45
		draw_texture_rect(_icons[i], Rect2(at - extent * 0.5, extent), false, Color(Color.WHITE, stamp))
	draw_string(get_theme_default_font(), Vector2(box.position.x, box.end.y - w * 0.047), _amount,
		HORIZONTAL_ALIGNMENT_CENTER, int(w), int(w * 0.047), Color(INK, smoothstep(0.24, 0.36, _time)))
