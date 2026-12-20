extends RefCounted
## The simulation owns the calculations. This object only formats read-only results
## and keeps a held pointer's preview alive as combat snapshots advance.
const BLUE := ThemeFactory.COL_KLEIN
const RED := ThemeFactory.COL_CRIMSON
const GOLD := Color("905803")
const PAPER := ThemeFactory.COL_PAPER_CARD
const INK := ThemeFactory.COL_INK
var board: RuneGridBoard
var _world: SimWorld
var placement := {}
var _swap := false
var _old_count := 0
var _combat := false
var _offline := -1
var _routes := {}
var _pressed := -1
var _highlight := []
var _can_fire := false
var _empty := false
var _risky := false

func bind_world(world: SimWorld) -> void:
	_world = world
	_combat = false
	_routes.clear()
	placement.clear()
	press(-1)

func sync(s: Dictionary) -> void:
	if s.phase != "COMBAT":
		_combat = false
		_old_count = s.get("forecast", {}).get("values", {}).size()
		return
	if not _combat or _offline != s.overload_offline_cell:
		_combat = true
		_offline = s.overload_offline_cell
		_routes = _world.preview_branches() if _world else {}
	_empty = s.overload_charges == 0
	_can_fire = not _empty and s.overload_cooldown_left == 0
	_risky = s.overload_risky
	if _pressed >= 0:
		_update_route()

func preview(bench: int, source: int, cell: int) -> void:
	_swap = source >= 0
	placement = _world.preview_cargo(bench, source, cell) if _world else {}

func _blackout() -> bool:
	return not placement.is_empty() and placement.dps == 0 and placement.delta < 0

func ink() -> Color:
	if _blackout():
		return RED
	return GOLD if board._grid_map.has(board._last_hover_cell) else BLUE

func _name(tid: int) -> String:
	return str(board._module_defs.get(tid, board._relic_defs.get(tid, {})).get("name", "空位"))

func _coord(cell: int) -> String:
	return "%s%d" % [char(65 + cell % 8), 1 + cell / 8]

func draw_target(rect: Rect2) -> void:
	# One visual grammar at all scales: open corners, swap arrows, or hatch.
	var s := rect.size.x
	if _blackout():
		for i in range(1, 13):
			var t := s * i / 7.0
			var a := rect.position + Vector2(maxf(0, t - s), minf(t, s))
			var b := rect.position + Vector2(minf(t, s), maxf(0, t - s))
			board.draw_line(a, b, Color(RED, 0.29), 2.4, true)
		return
	if not board._grid_map.has(board._last_hover_cell):
		return
	var c := rect.position + Vector2(s - 11, 11)
	board.draw_rect(Rect2(c - Vector2(10,9), Vector2(20,18)), GOLD)
	for direction in [-1, 1]:
		var tip := c + Vector2(direction * 6, direction * -3)
		board.draw_line(tip, tip + Vector2(-12 * direction, 0), Color.WHITE, 1.7)
		board.draw_line(tip, tip + Vector2(-3, -3) * direction, Color.WHITE, 1.7, true)

func draw_placement(canvas: Control, tid: int) -> void:
	var cell := board._last_hover_cell
	var target: Dictionary = board._grid_map.get(cell, {})
	var action := "放入空位"
	if not target.is_empty():
		action = ("换位 " if _swap else "换下 ") + _name(target.template_id)
		if not _swap and target.insured:
			action += " · 解保"
	var delta := int(placement.delta)
	var result := "火力不变" if delta == 0 else "DPS  %+.1f" % (delta * 0.001)
	if _blackout():
		result = "炮台停火  ·  DPS %.1f → 0" % (-delta * 0.001)
	var cargo := ""
	if placement.count > 0 or _old_count > 0:
		cargo = "携带 %d 件 · 估值 %d · 下波后 %d" % [placement.count, placement.extract, placement.next]
	_badge(canvas, cell, tid, "%s   %s" % [_coord(cell), action], result, cargo, ink())

func draw_inspection(canvas: Control, cell: int) -> void:
	var item: Dictionary = board._grid_map.get(cell, {})
	if item.is_empty():
		return
	var info := "已通电" if item.active else "未通电"
	if item.kind == "RELIC":
		info = "已投保" if item.insured else "未投保"
		if not board._relic_defs.get(item.template_id, {}).get("insurable", true):
			info = "不可投保"
	_badge(canvas, cell, item.template_id, _coord(cell) + "   " + info, _name(item.template_id), "", BLUE)

func press(cell: int) -> void:
	if cell == _pressed:
		return
	_pressed = cell
	_update_route()

func _update_route() -> void:
	var next: Array = _routes.get(_pressed, {}).get("cells", []) if _can_fire else []
	if _highlight != next:
		_highlight = next
		board.branch_preview.emit(_highlight.duplicate())
	board.queue_redraw()
	board._pointer.queue_redraw()

func draw_press(canvas: Control) -> void:
	if _pressed < 0:
		return
	var tid := int(board._grid_map.get(_pressed, {}).get("template_id", 0))
	var status := "未接通炮台"
	var accent := ThemeFactory.COL_MUTED
	if _empty:
		status = "本场过载次数用尽"
	elif _routes.has(_pressed):
		if not _can_fire:
			status = "过载冷却中"
		elif _risky:
			var fuse: int = _routes[_pressed].fuse
			status = "将熔断 %s %s" % [_coord(fuse), _name(board._grid_map[fuse].template_id)]
			accent = RED
		else:
			status = "松手过载 · 滑开取消"
			accent = BLUE
	var title := _coord(_pressed) + "   " + _name(tid)
	_badge(canvas, _pressed, tid, title, status, "滑开取消" if accent == RED else "", accent)

func draw_branches() -> void:
	if not _can_fire:
		return
	var accent := RED if _risky else BLUE
	var fuse := int(_routes.get(_pressed, {}).get("fuse", -1)) if _risky else -1
	for cell in _routes:
		var r := board._cell_rect(cell)
		if not _highlight.is_empty() and cell not in _highlight:
			board.draw_rect(r, Color(PAPER, 0.58))
			continue
		if cell in _highlight:
			board.draw_rect(r.grow(-2), Color(RED if cell == fuse else GOLD, 0.10))
			GridJuiceLayer.draw_corner_brackets(board, r.grow(-2), 10, RED if cell == fuse else GOLD, 3)
		# Ink-cut lightning mark, distinct from the gold insurance lock.
		var p := r.position + Vector2(3, 2)
		var area := clampf(r.size.x * 0.21, 13.0, 19.0)
		board.draw_rect(Rect2(p, Vector2.ONE * area), accent)
		var points := PackedVector2Array()
		for v in [Vector2(.58,.06), Vector2(.19,.56), Vector2(.46,.56), Vector2(.36,.94), Vector2(.81,.39), Vector2(.51,.39)]:
			points.append(p + v * area)
		board.draw_colored_polygon(points, Color.WHITE)
		if cell == fuse:
			var tag := Rect2(r.get_center() - Vector2(19, 11), Vector2(38, 22))
			board.draw_rect(tag, RED)
			board.draw_string(board.get_theme_default_font(), tag.position + Vector2(0,16), "熔断", HORIZONTAL_ALIGNMENT_CENTER, 38, 14, Color.WHITE)

func _badge(canvas: Control, cell: int, tid: int, top: String, headline: String, detail: String, accent: Color) -> void:
	# The lifted proof stays above the finger and outside the destination cell.
	# Anchor to the actual cell, not the jitter of a stationary touch contact.
	var font := canvas.get_theme_default_font()
	var dest := board._cell_rect(cell)
	var row := 23 if board._compact else 22
	var height := 17 + row * (2 if detail.is_empty() else 3)
	var label_w := maxf(font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x,
		font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	label_w = maxf(label_w, font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	var width := minf(board.size.x - 10.0, maxf(224, ceilf(label_w) + 95))
	var x := clampf(roundf(dest.get_center().x - width * 0.5), 5, board.size.x - width - 5)
	# When the vulnerable catalyst is directly above the pressed tile, the
	# usual tooltip would cover the very component we are warning about.
	var avoid := dest
	if _combat and _can_fire and _risky and _routes.has(cell):
		var fuse := int(_routes[cell].fuse)
		if fuse >= 0:
			avoid = avoid.merge(board._cell_rect(fuse))
	var y := avoid.position.y - height - 14
	if y + board.get_global_rect().position.y < 4:
		y = avoid.end.y + 14
	var box := Rect2(x, y, width, height)
	var text_x := x + 74
	canvas.draw_rect(Rect2(box.position + Vector2(3,4), box.size), Color(INK, 0.30))
	canvas.draw_rect(box, PAPER)
	canvas.draw_rect(box, accent, false, 2)
	canvas.draw_rect(Rect2(x,y,5,height), accent)
	var icon := board.get_icon_for_template(tid)
	if icon:
		canvas.draw_texture_rect(icon, Rect2(x+10, y+(height-54)*0.5, 54, 54), false)
	canvas.draw_string(font, Vector2(text_x, y+21), top, HORIZONTAL_ALIGNMENT_LEFT, int(width)-80, 15, INK)
	canvas.draw_string(font, Vector2(text_x, y+22+row), headline, HORIZONTAL_ALIGNMENT_LEFT, int(width)-80, 18, accent)
	if not detail.is_empty():
		canvas.draw_string(font, Vector2(text_x, y+21+row*2), detail, HORIZONTAL_ALIGNMENT_LEFT, int(width)-80, 15, INK)
