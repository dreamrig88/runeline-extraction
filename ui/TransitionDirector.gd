class_name TransitionDirector
extends Control
## Timeline-authored transition director (AnimationPlayer + WebGL2 frost-blur modal helpers).
## Beat-synced to sfx_ui_launch.wav for Enter Abyss polygon Match-Cut and fast Return Home defocus.

const PORTAL_SHADER := preload("res://assets/shaders/portal_match_cut.gdshader")
const BLUR_SHADER := preload("res://assets/shaders/ui_blur_backdrop.gdshader")
const DISSOLVE_TEX := preload("res://assets/textures/snow_dissolve_mask.png")

const ENTER_DURATION := 0.78
const RETURN_DURATION := 0.36
const MODAL_OPEN_SECONDS := 0.22
const MODAL_CLOSE_SECONDS := 0.15

var _mat := ShaderMaterial.new()
var _rect := ColorRect.new()
var _anim := AnimationPlayer.new()
var _busy := false
var _preview_mode := false
var _midpoint_called := false
var _midpoint: Callable = Callable()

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

func play_enter_abyss(on_midpoint: Callable) -> void:
	_play_timeline(&"enter_abyss", 0.0, on_midpoint)

func play_return_home(on_midpoint: Callable) -> void:
	_play_timeline(&"return_home", 1.0, on_midpoint)

func _play_timeline(anim_name: StringName, mode_val: float, on_midpoint: Callable) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	if _busy:
		return
	_busy = true
	_preview_mode = false
	_midpoint_called = false
	_midpoint = on_midpoint
	portal_mode = mode_val
	mouse_filter = MOUSE_FILTER_STOP
	show()
	_anim.stop()
	_anim.play(anim_name)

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

func set_preview_portal(progress: float, mode_val := 0) -> void:
	var p := clampf(progress, 0.0, 1.0)
	_preview_mode = true
	_busy = false
	_anim.stop()
	portal_mode = float(mode_val)
	if p <= 0.0 or p >= 1.0:
		portal_dim = 0.0
		portal_radius = 0.0
		portal_rim = 0.0
		portal_veil = 0.0
		portal_rot = 0.0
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

static func set_modal_open(overlay: ColorRect, open: bool, panel: Control = null, mat: ShaderMaterial = null, instant := false) -> void:
	if overlay == null:
		return
	var was_open := bool(overlay.get_meta(&"_td_open")) if overlay.has_meta(&"_td_open") else overlay.visible
	var center := overlay.get_child(0) as Control if overlay.get_child_count() > 0 else null
	var card := panel if panel != null else (center.get_child(0) as Control if center != null and center.get_child_count() > 0 else null)
	var shader_mat := mat if mat != null else (overlay.material as ShaderMaterial)

	if overlay.has_meta(&"_td_tween"):
		var old_tween: Variant = overlay.get_meta(&"_td_tween")
		if old_tween is Tween and (old_tween as Tween).is_valid():
			(old_tween as Tween).kill()
		overlay.remove_meta(&"_td_tween")

	var fast := instant or DisplayServer.get_name() == "headless" or not overlay.is_inside_tree()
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
		return

	if open:
		if overlay.visible and was_open:
			return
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
		if not overlay.visible:
			overlay.set_meta(&"_td_open", false)
			return
		overlay.set_meta(&"_td_open", false)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var start_blur := float(shader_mat.get_shader_parameter(&"blur_amount")) if shader_mat != null else 1.0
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
				if center != null:
					center.offset_top = 0.0
					center.offset_bottom = 0.0
				if card != null:
					card.modulate.a = 1.0
					card.scale = Vector2.ONE
		)
		overlay.set_meta(&"_td_tween", tw)
