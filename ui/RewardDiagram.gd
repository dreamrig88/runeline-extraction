extends Control
## The recommended cell comes from the simulation forecast, not from the drawing.
var _target: int
var _cells: Array
var _occupied := {}
var _origin := Vector2i(8, 6)
var _extent := Vector2i.ZERO
var dark_mode := false

func _init(snapshot: Dictionary, target: int, dark := false) -> void:
	_target = target
	dark_mode = dark
	_cells = snapshot.unlocked_cells
	for item in snapshot.grid:
		_occupied[item.cell] = true
	for cell in _cells:
		var slot := Vector2i(cell % 8, cell / 8)
		_origin = _origin.min(slot)
		_extent = _extent.max(slot)
	_extent = _extent - _origin + Vector2i.ONE
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(78, 62)
	size_flags_vertical = SIZE_SHRINK_CENTER

func _draw() -> void:
	if _cells.is_empty():
		return
	var pad_x := 4.0 if size.x < 68.0 else 8.0
	var side := maxf(2.0, floorf(minf((size.x - pad_x) / _extent.x, (size.y - 4.0) / _extent.y)))
	var origin := ((size - Vector2(_extent) * side) * 0.5).floor()
	for cell in _cells:
		var slot := Vector2i(cell % 8, cell / 8) - _origin
		var rect := Rect2(origin + Vector2(slot) * side, Vector2.ONE * maxf(2.0, side - 1.0))
		var occ_col := Color("627699") if dark_mode else Color("8598b3")
		var emp_col := Color("222a3d") if dark_mode else ThemeFactory.COL_STONE
		var fill := occ_col if _occupied.has(cell) else emp_col
		if cell == _target:
			draw_rect(rect, Color("f5c451") if dark_mode else Color("ffc554"))
			draw_rect(rect, Color("fff4c8") if dark_mode else ThemeFactory.COL_INK, false, 1.0)
			draw_circle(rect.get_center(), maxf(1.5, side * 0.16), ThemeFactory.COL_INK)
		else:
			draw_rect(rect, fill)
