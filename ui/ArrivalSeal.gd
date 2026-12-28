extends Control
## One-shot presentation only. Settlement has already happened in the simulation.
const Sea := preload("res://ui/Ascent.gd")
const PAPER := ThemeFactory.COL_PAPER_CARD
const INK := ThemeFactory.COL_INK
const BLUE := ThemeFactory.COL_KLEIN
const LOCK := preload("res://assets/icons/vault_lock.svg")
var _length := 0.65
var _failed := false
var _icons: Array[Texture2D] = []
var _amount := ""
var _time := 0.0

static func breakdown(receipt: Dictionary) -> String:
	var base := 0
	var escort := 0
	for item in receipt.get("payouts", []):
		base += int(item.base)
		if int(item.get("escort_waves", 0)) > 0:
			escort += int(item.get("amount", item.base)) - int(item.base)
	var total := int(receipt.earned_currency)
	var ls: Dictionary = receipt.get("loadout_settlement", {})
	if receipt.outcome == "FAILED_VAULT_ONLY":
		var refund := int(ls.get("insured_refund_total", 0))
		if refund > 0:
			var vault := int(ls.get("relic_payout", total - refund))
			return ("%d 保底  +  %d 险赔  =  %d 灵髓" % [vault, refund, total]) if vault > 0 else ("战备险赔  +%d 灵髓" % refund)
		return "灵髓  +%d" % total
	if receipt.get("legacy_receipt", false):
		return "灵髓  +%d" % total
	# Only per-relic payouts contain escort income. The run total also includes
	# equipment settlement and the one-time campaign reward.
	var campaign: Variant = receipt.get("campaign_result", {})
	var first := int(campaign.get("first_clear_essence", 0)) if campaign is Dictionary else 0
	var maint := int(ls.get("maintenance_fee", 0))
	if base + escort + first - maint != total:
		return "灵髓  +%d（含首通 %d）" % [total, first] if first > 0 else "灵髓  +%d" % total
	if base == 0 and first > 0:
		return "首通奖励  +%d 灵髓" % first
	var parts := "%d 基础 + %d 护航" % [base, escort]
	if first > 0:
		parts += " + %d 首通" % first
	if maint > 0:
		parts += " − %d 维修" % maint
	return "%s = %d 灵髓" % [parts, total]

func begin(receipt: Dictionary, icon_provider: Callable) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	for item in receipt.get("payouts", []):
		var icon: Texture2D = icon_provider.call(int(item.template_id))
		if icon != null:
			_icons.append(icon)
	_amount = breakdown(receipt)
	_failed = receipt.outcome == "FAILED_VAULT_ONLY"
	if _failed:
		_length = 0.44
		_amount = "保险救回 %d 件    /    %s" % [receipt.payouts.size(), _amount] if not receipt.payouts.is_empty() else "城门失守    /    未带回奇物"

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey or event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			queue_free()

func _process(delta: float) -> void:
	_time += delta
	if _time >= _length:
		queue_free()
	else:
		modulate.a = 1.0 - smoothstep(_length - 0.11, _length, _time)
		queue_redraw()

func _draw() -> void:
	var w := minf(528, minf(size.x - 44, size.y * 1.12))
	var c := size * 0.5
	var rise := smoothstep(0.0, 0.31, _time)
	var box := Rect2(c - Vector2(0.5, 0.31) * w, Vector2(w, w * 0.62))
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.97))
	if _failed:
		_draw_breach(c, w)
		return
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

func _draw_breach(c: Vector2, w: float) -> void:
	# Two broken ink strokes arrest on either side of the recovered cargo.
	var ink := ThemeFactory.COL_CRIMSON
	var stop := smoothstep(0.0, 0.13, _time)
	var origin := c - Vector2(0, 22)
	var rescued := not _icons.is_empty()
	for side in [-1, 1]:
		var direction := Vector2(side, 0)
		var tip := origin + direction * lerpf(w * 0.46, 62.0 if rescued else 12.0, stop)
		draw_polyline(PackedVector2Array([origin + direction * w * 0.47, tip + direction * 14,
			tip + Vector2(4 * side, -9), tip + Vector2(8 * side, 9), tip]), ink, 3, true)
	if rescued:
		draw_circle(origin, 36, ThemeFactory.COL_OCHRE_BG)
		draw_arc(origin, 36, 0, TAU, 48, Color("dda53f"), 3, true)
		draw_texture_rect(LOCK, Rect2(origin - Vector2(25, 25), Vector2(50, 50)), false)
	var y := c.y + 51
	draw_string(get_theme_default_font(), Vector2(c.x - w * 0.5, y), _amount,
		HORIZONTAL_ALIGNMENT_CENTER, int(w), int(w * 0.048), Color(PAPER, smoothstep(0.08, 0.18, _time)))
