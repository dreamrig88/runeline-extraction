class_name TransitionDirector
extends Control
## Timeline-authored transition director (AnimationPlayer + WebGL2 frost-blur modal helpers).
## Beat-synced to sfx_ui_launch.wav for Enter Abyss polygon Match-Cut and fast Return Home defocus.

signal transition_finished
signal stage_guide

const DIVE_SHOT := preload("res://ui/DiveShot.gd")
const PORTAL_SHADER := preload("res://assets/shaders/portal_match_cut.gdshader")
const BLUR_SHADER := preload("res://assets/shaders/ui_blur_backdrop.gdshader")
const DISSOLVE_TEX := preload("res://assets/textures/snow_dissolve_mask.png")

const ENTER_DURATION := 0.78
const RETURN_DURATION := 0.36
const MODAL_OPEN_SECONDS := 0.22
const MODAL_CLOSE_SECONDS := 0.15

var _dive: DIVE_SHOT
var _mat := ShaderMaterial.new()
var _bbc := BackBufferCopy.new()
var _rect := ColorRect.new()
var _anim := AnimationPlayer.new()
var _busy := false
var _preview_mode := false
var _midpoint_called := false
var _midpoint: Callable = Callable()
var reduced_motion := false
static var global_reduced_motion := false
var _fade_tw: Tween

func _is_reduced() -> bool:
	return reduced_motion or global_reduced_motion

var portal_mode := 0.0:
	set(v):
		portal_mode = v
		_mat.set_shader_parameter(&"mode", v)

var portal_dim := 0.0:
	set(v):
		portal_dim = v
		_mat.set_shader_parameter(&"dim_amount", v)

var portal_radius := 0.0:
	set(v):
		portal_radius = v
		_mat.set_shader_parameter(&"portal_radius", v)

var portal_rim := 0.0:
	set(v):
		portal_rim = v
		_mat.set_shader_parameter(&"rim_glow", v)

var portal_veil := 0.0:
	set(v):
		portal_veil = v
		_mat.set_shader_parameter(&"veil_alpha", v)

var portal_rot := 0.0:
	set(v):
		portal_rot = v
		_mat.set_shader_parameter(&"portal_rot", v)

func _ready() -> void:
	name = "TransitionDirector"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 20

	# Capture full rendered backbuffer (including blurred modals) before reading hint_screen_texture.
	_bbc.name = "PortalBackBufferCopy"
	_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_bbc)

	_mat.shader = PORTAL_SHADER
	_mat.set_shader_parameter(&"center", HomeParallaxStage.CORE)
	_mat.set_shader_parameter(&"dissolve_tex", DISSOLVE_TEX)
	_rect.name = "PortalBackdrop"
	_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_rect.material = _mat
	add_child(_rect)

	_anim.name = "TransitionPlayer"
	add_child(_anim)
	_build_animations()
	_anim.animation_finished.connect(_on_animation_finished)
	hide()

func _input(event: InputEvent) -> void:
	if not _busy:
		return
	if event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventScreenTouch or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if _dive != null:
			_dive.skip(event)

func _build_animations() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"enter_abyss", _make_enter_animation())
	lib.add_animation(&"return_home", _make_return_animation())
	_anim.add_animation_library(&"", lib)

func _make_enter_animation() -> Animation:
	var a := Animation.new()
	a.length = ENTER_DURATION
	_add_prop_track(a, ".:portal_dim", [
		[0.00, 0.0, 0.42],
		[0.21, 0.96, 1.0],
		[0.62, 0.92, 2.2],
		[0.78, 0.0, 1.0],
	])
	_add_prop_track(a, ".:portal_veil", [
		[0.00, 0.0, 1.0],
		[0.16, 0.22, 0.35],
		[0.22, 1.0, 1.8],
		[0.29, 0.0, 1.0],
	])
	_add_prop_track(a, ".:portal_radius", [
		[0.00, 0.0, 1.0],
		[0.218, 0.0, 1.0],
		[0.22, 0.06, 0.65],
		[0.44, 0.52, 0.55],
		[0.68, 1.50, 0.70],
		[0.78, 1.62, 1.0],
	])
	_add_prop_track(a, ".:portal_rim", [
		[0.00, 0.0, 0.40],
		[0.22, 1.0, 1.0],
		[0.56, 0.80, 2.1],
		[0.78, 0.0, 1.0],
	])
	_add_prop_track(a, ".:portal_rot", [
		[0.00, -0.22, 0.45],
		[0.22, 0.0, 0.28],
		[0.78, 0.34, 1.0],
	])
	var mid_track := a.add_track(Animation.TYPE_METHOD)
	a.track_set_path(mid_track, NodePath("."))
	a.track_insert_key(mid_track, 0.22, {"method": "_fire_midpoint", "args": []})
	return a

func _make_return_animation() -> Animation:
	var a := Animation.new()
	a.length = RETURN_DURATION
	_add_prop_track(a, ".:portal_veil", [
		[0.00, 0.0, 0.45],
		[0.16, 0.96, 2.2],
		[0.36, 0.0, 1.0],
	])
	_add_prop_track(a, ".:portal_radius", [
		[0.00, 0.0, 1.0],
		[0.16, 0.0, 0.30],
		[0.36, 1.52, 1.0],
	])
	_add_prop_track(a, ".:portal_rim", [
		[0.00, 0.0, 0.50],
		[0.16, 0.65, 1.8],
		[0.36, 0.0, 1.0],
	])
	var mid_track := a.add_track(Animation.TYPE_METHOD)
	a.track_set_path(mid_track, NodePath("."))
	a.track_insert_key(mid_track, 0.16, {"method": "_fire_midpoint", "args": []})
	return a

func _add_prop_track(a: Animation, path: String, keys: Array) -> void:
	var idx := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(idx, NodePath(path))
	a.track_set_interpolation_type(idx, Animation.INTERPOLATION_LINEAR)
	for k in keys:
		a.track_insert_key(idx, float(k[0]), float(k[1]), float(k[2]))

func is_busy() -> bool:
	return _busy

func blocks_tutorial() -> bool:
	# Prepare the tutorial's initial tower swap while the printed plate is still opaque.
	return _busy and not (_dive != null and _dive.staging)

func try_dive(on_midpoint: Callable, panels: Array[Control]) -> bool:
	if _busy or _is_reduced() or not is_inside_tree() or not DIVE_SHOT.supported(size):
		return false
	var shot := DIVE_SHOT.new()
	if not shot.prepare():
		shot.free()
		return false
	_busy = true
	_preview_mode = false
	_midpoint_called = false
	_midpoint = on_midpoint
	_rect.hide()
	_bbc.hide()
	_dive = shot
	shot.defer_panels(panels)
	mouse_filter = MOUSE_FILTER_STOP
	show()
	shot.cross_gate.connect(_fire_midpoint, CONNECT_ONE_SHOT)
	shot.stage_guide.connect(stage_guide.emit, CONNECT_ONE_SHOT)
	shot.released.connect(_end_dive, CONNECT_ONE_SHOT)
	add_child(shot)
	return true

func _end_dive() -> void:
	_dive = null
	_rect.show()
	_bbc.show()
	_on_animation_finished(&"dive")

func play_enter_abyss(on_midpoint: Callable, center_uv := HomeParallaxStage.CORE) -> void:
	_mat.set_shader_parameter(&"center", center_uv)
	_play_timeline(&"enter_abyss", 0.0, on_midpoint)

func play_return_home(on_midpoint: Callable) -> void:
	_mat.set_shader_parameter(&"center", HomeParallaxStage.CORE)
	_play_timeline(&"return_home", 1.0, on_midpoint)

func _play_timeline(anim_name: StringName, mode_val: float, on_midpoint: Callable) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	if _busy:
		return
	_busy = true; _preview_mode = false; _midpoint_called = false; _midpoint = on_midpoint
	_reset_portal_uniforms(); _anim.stop()
	mouse_filter = MOUSE_FILTER_STOP; show()
	if _is_reduced():
		# <=0.12s opacity crossfade, skipping spinning hex portal & blur zoom.
		portal_mode = 1.0
		if _fade_tw != null and _fade_tw.is_valid(): _fade_tw.kill()
		_fade_tw = create_tween()
		_fade_tw.tween_property(self, "portal_veil", 0.92, 0.06)
		_fade_tw.tween_callback(_fire_midpoint)
		_fade_tw.tween_property(self, "portal_veil", 0.0, 0.06)
		_fade_tw.tween_callback(func() -> void: _on_animation_finished(&"reduced_fade"))
		return
	portal_mode = mode_val
	_anim.assigned_animation = anim_name
	_anim.seek(0.0, true, true)
	_anim.play(anim_name)

func _reset_portal_uniforms() -> void:
	portal_dim = 0.0
	portal_radius = 0.0
	portal_rim = 0.0
	portal_veil = 0.0
	portal_rot = 0.0

func _fire_midpoint() -> void:
	if _preview_mode or _midpoint_called:
		return
	_midpoint_called = true
	if _midpoint.is_valid():
		_midpoint.call()

func _on_animation_finished(_anim_name: StringName) -> void:
	if not _midpoint_called and not _preview_mode and _midpoint.is_valid():
		_midpoint_called = true
		_midpoint.call()
	_midpoint = Callable()
	_busy = false
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	transition_finished.emit()

func set_preview_portal(progress: float, mode_val := 0) -> void:
	if _busy:
		return
	var p := clampf(progress, 0.0, 1.0)
	_preview_mode = true
	_anim.stop()
	portal_mode = float(mode_val)
	_mat.set_shader_parameter(&"center", HomeParallaxStage.CORE)
	if p <= 0.0 or p >= 1.0:
		_reset_portal_uniforms()
		mouse_filter = MOUSE_FILTER_IGNORE
		hide()
		return
	var anim_name := &"return_home" if mode_val == 1 else &"enter_abyss"
	var dur := RETURN_DURATION if mode_val == 1 else ENTER_DURATION
	show()
	mouse_filter = MOUSE_FILTER_IGNORE
	_anim.assigned_animation = anim_name
	_anim.seek(p * dur, true, true)

static func setup_blur_backdrop(overlay: ColorRect, tint := Color(0.043, 0.094, 0.227, 0.56)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BLUR_SHADER
	mat.set_shader_parameter(&"tint_color", tint)
	mat.set_shader_parameter(&"blur_amount", 1.0)
	overlay.color = Color.WHITE
	overlay.material = mat
	return mat

static func is_modal_open(overlay: Control) -> bool:
	if overlay == null or not overlay.visible:
		return false
	return bool(overlay.get_meta(&"_td_open")) if overlay.has_meta(&"_td_open") else true

static func set_modal_open(
		overlay: ColorRect, open: bool, panel: Control = null,
		mat: ShaderMaterial = null, instant := false, play_sfx := false) -> void:
	if overlay == null:
		return
	var was_open := bool(overlay.get_meta(&"_td_open")) if overlay.has_meta(&"_td_open") else overlay.visible
	var fast := instant or global_reduced_motion or DisplayServer.get_name() == "headless" or not overlay.is_inside_tree()

	# Check idempotency BEFORE cancelling any active tween to prevent mid-animation freezes.
	if not fast:
		if open and overlay.visible and was_open:
			return
		if not open and (not overlay.visible or not was_open):
			overlay.set_meta(&"_td_open", false)
			return

	var center := overlay.get_child(0) as Control if overlay.get_child_count() > 0 else null
	var card := panel if panel != null else (center.get_child(0) as Control if center != null and center.get_child_count() > 0 else null)
	var shader_mat := mat if mat != null else (overlay.material as ShaderMaterial)

	if overlay.has_meta(&"_td_tween"):
		var old_tween: Variant = overlay.get_meta(&"_td_tween")
		if old_tween is Tween and (old_tween as Tween).is_valid():
			(old_tween as Tween).kill()
		overlay.remove_meta(&"_td_tween")

	if play_sfx and overlay.is_inside_tree():
		var am: Node = overlay.get_tree().root.get_node_or_null(^"AudioManager")
		if am != null:
			if open and not (overlay.visible and was_open):
				am.call(&"play_ui_open")
			elif not open and overlay.visible and was_open:
				am.call(&"play_ui_close")

	if center != null:
		center.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if open else Control.MOUSE_BEHAVIOR_DISABLED
		center.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if open else Control.FOCUS_BEHAVIOR_DISABLED
	if not open and overlay.is_inside_tree():
		var fo := overlay.get_viewport().gui_get_focus_owner()
		if fo != null and overlay.is_ancestor_of(fo):
			fo.release_focus()

	if fast:
		overlay.set_meta(&"_td_open", open)
		overlay.visible = open
		overlay.mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
		if shader_mat != null:
			shader_mat.set_shader_parameter(&"blur_amount", 1.0 if open else 0.0)
		if center != null:
			center.offset_top = 0.0
			center.offset_bottom = 0.0
		if card != null:
			card.modulate.a = 1.0
			card.scale = Vector2.ONE
		if open and overlay.has_meta(&"_td_focus"):
			var f: Variant = overlay.get_meta(&"_td_focus")
			if f is Control and is_instance_valid(f):
				(f as Control).grab_focus()
		return

	if open:
		overlay.set_meta(&"_td_open", true)
		overlay.visible = true
		overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		if shader_mat != null:
			shader_mat.set_shader_parameter(&"blur_amount", 0.0)
		if center != null:
			center.offset_top = 18.0
			center.offset_bottom = 18.0
		if card != null:
			var sz := card.size
			if sz.x < 1.0 or sz.y < 1.0:
				sz = card.get_combined_minimum_size()
			card.pivot_offset = sz * 0.5
			card.modulate.a = 0.0
			card.scale = Vector2(0.968, 0.968)
		if overlay.has_meta(&"_td_focus"):
			var f: Variant = overlay.get_meta(&"_td_focus")
			if f is Control and is_instance_valid(f):
				(f as Control).grab_focus()
		var tw := overlay.create_tween().set_parallel(true)
		tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		if shader_mat != null:
			tw.tween_method(func(v: float) -> void: shader_mat.set_shader_parameter(&"blur_amount", v), 0.0, 1.0, MODAL_OPEN_SECONDS)
		if center != null:
			tw.tween_property(center, "offset_top", 0.0, MODAL_OPEN_SECONDS)
			tw.tween_property(center, "offset_bottom", 0.0, MODAL_OPEN_SECONDS)
		if card != null:
			tw.tween_property(card, "modulate:a", 1.0, MODAL_OPEN_SECONDS * 0.72)
			tw.tween_property(card, "scale", Vector2.ONE, MODAL_OPEN_SECONDS)
		overlay.set_meta(&"_td_tween", tw)
	else:
		overlay.set_meta(&"_td_open", false)
		overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		var start_blur := 1.0
		if shader_mat != null:
			var raw_blur: Variant = shader_mat.get_shader_parameter(&"blur_amount")
			if raw_blur is float or raw_blur is int:
				start_blur = float(raw_blur)
		var tw := overlay.create_tween().set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		if shader_mat != null:
			tw.tween_method(func(v: float) -> void: shader_mat.set_shader_parameter(&"blur_amount", v), start_blur, 0.0, MODAL_CLOSE_SECONDS)
		if center != null:
			tw.tween_property(center, "offset_top", 12.0, MODAL_CLOSE_SECONDS)
			tw.tween_property(center, "offset_bottom", 12.0, MODAL_CLOSE_SECONDS)
		if card != null:
			card.pivot_offset = card.size * 0.5
			tw.tween_property(card, "modulate:a", 0.0, MODAL_CLOSE_SECONDS)
			tw.tween_property(card, "scale", Vector2(0.978, 0.978), MODAL_CLOSE_SECONDS)
		tw.chain().tween_callback(func() -> void:
			var still_open := bool(overlay.get_meta(&"_td_open")) if overlay.has_meta(&"_td_open") else false
			if not still_open:
				overlay.visible = false
				overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if center != null:
					center.offset_top = 0.0
					center.offset_bottom = 0.0
				if card != null:
					card.modulate.a = 1.0
					card.scale = Vector2.ONE
		)
		overlay.set_meta(&"_td_tween", tw)
