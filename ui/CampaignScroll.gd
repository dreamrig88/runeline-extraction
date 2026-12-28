extends ScrollContainer
## Handle direct screen drags as well as the native mouse/wheel path.
## Use absolute displacement so touch-to-mouse emulation never adds a second delta.
var _touch := -1
var _origin := Vector2.ZERO
var _initial := 0
var _drag := false

func _ready() -> void:
	follow_focus = true
	visibility_changed.connect(_reset)

func _reset() -> void:
	_touch = -1
	_drag = false

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not get_v_scroll_bar().visible: return
	if event is InputEventScreenTouch:
		if event.pressed and _touch < 0:
			var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			if not Rect2(Vector2.ZERO,size).has_point(p): return
			_origin = p
			_initial = scroll_vertical
			_touch = event.index
			_drag = false
		elif event.index == _touch and not event.pressed:
			_touch = -1
			if _drag:
				propagate_notification(NOTIFICATION_SCROLL_END)
				_drag = false
	elif event is InputEventScreenDrag and event.index == _touch:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var distance: float = _origin.y - local.y
		if not _drag and absf(distance) >= 9:
			_drag = true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		if _drag:
			scroll_vertical = _initial + roundi(distance)
			get_viewport().set_input_as_handled()
