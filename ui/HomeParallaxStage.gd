class_name HomeParallaxStage
extends Control
## 4-layer 2.5D parallax Home stage driven by ComfyUI-extracted snowfield layers.
## Renders via float draw_set_transform() to prevent 1px pixel-snap jitter during ease-out.

const CORE := Vector2(0.500, 0.4854)
const DESIGN_SIZE := Vector2(1280.0, 720.0)

const LAYER_0_PAPER := preload("res://assets/art/home_layers/layer_0_paper.png")
const LAYER_1_HORIZON := preload("res://assets/art/home_layers/layer_1_horizon.png")
const LAYER_2_CORE := preload("res://assets/art/home_layers/layer_2_core.png")
const LAYER_3_ORBITS := preload("res://assets/art/home_layers/layer_3_orbits.png")

var _progress := 2.0
var _preview := false
var _time := 0.0
var _pointer := Vector2.ZERO
var _idle_weight := 1.0
var _core_center := Vector2(640.0, 349.5)
var _core_scale := 1.0
var _hero_scale := 1.0

func _ready() -> void:
	name = "HomeParallaxStage"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_recompute_core_metrics)
	_recompute_core_metrics()

func get_layer_textures() -> Array[Texture2D]:
	return [LAYER_0_PAPER, LAYER_1_HORIZON, LAYER_2_CORE, LAYER_3_ORBITS]

func get_core_center() -> Vector2:
	return _core_center

func get_core_scale() -> float:
	return _core_scale

func get_hero_scale() -> float:
	return _hero_scale

func set_reveal(progress: float, preview: bool) -> void:
	_progress = clampf(progress, 0.0, 2.0)
	_preview = preview
	if preview or _progress <= 1.0:
		_time = 0.0
		_pointer = Vector2.ZERO
	_idle_weight = 0.0 if preview else smoothstep(1.38, 1.98, _progress)
	_recompute_core_metrics()
	queue_redraw()

func lock_rest() -> void:
	_time = 0.0
	_pointer = Vector2.ZERO
	_idle_weight = 0.0
	_recompute_core_metrics()
	queue_redraw()

func set_preview_parallax(pointer_norm: Vector2, idle_time := 0.0) -> void:
	_preview = true
	_pointer = Vector2(clampf(pointer_norm.x, -1.0, 1.0), clampf(pointer_norm.y, -1.0, 1.0))
	_time = idle_time
	_idle_weight = 1.0
	_recompute_core_metrics()
	queue_redraw()

func step_motion(delta: float, interactive: bool) -> void:
	if _preview or DisplayServer.get_name() == "headless":
		return
	_time += delta
	var target := Vector2.ZERO
	if interactive and size.x > 1.0 and size.y > 1.0:
		if OS.has_feature("mobile") or size.y > size.x * 1.05:
			target = Vector2(sin(_time * 0.42) * 0.28, cos(_time * 0.31) * 0.20)
		else:
			var local_mouse := get_local_mouse_position()
			target = Vector2(
				clampf((local_mouse.x / size.x - 0.5) * 2.0, -1.0, 1.0),
				clampf((local_mouse.y / size.y - 0.5) * 2.0, -1.0, 1.0)
			)
	var damp := 1.0 - exp(-delta * 5.2)
	_pointer = _pointer.lerp(target, damp)
	if _progress >= 2.0:
		_idle_weight = move_toward(_idle_weight, 1.0 if interactive else 0.35, delta * 2.4)
	_recompute_core_metrics()
	queue_redraw()

static func paper_center_y(view: Vector2, scale_bg: float) -> float:
	var height := DESIGN_SIZE.y * scale_bg
	var center := view.y * 0.5 + (CORE.y - 0.5) * height
	# On wide phones favour the lower margin without cropping the first sphere.
	return center - minf(0.26 * (height - view.y), view.y * 0.05)

func _cover_metrics() -> Dictionary:
	var bg_scale := maxf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	var cover_size := DESIGN_SIZE * bg_scale
	var portrait := size.y > size.x * 1.05
	var hero_scale := clampf(size.x / 920.0, 0.42, bg_scale) if portrait else bg_scale
	var hero_size := DESIGN_SIZE * hero_scale
	var bg_pivot := size * 0.5 + (CORE - Vector2(0.5, 0.5)) * cover_size
	if not portrait:
		bg_pivot.y = paper_center_y(size, bg_scale)
	var hero_pivot := Vector2(size.x * 0.5, size.y * 0.445) if portrait else bg_pivot
	return {
		"base_scale": bg_scale,
		"cover_size": cover_size,
		"bg_pivot": bg_pivot,
		"hero_scale": hero_scale,
		"hero_size": hero_size,
		"pivot": hero_pivot,
	}

func _recompute_core_metrics() -> void:
	var m := _cover_metrics()
	var hero_scale: float = m["hero_scale"]
	var pivot: Vector2 = m["pivot"]
	var reveal_t := clampf(2.0 - _progress, 0.0, 1.0)
	var w := _idle_weight
	var core_offset := (-_pointer * 9.5 + Vector2(0.0, sin(_time * 1.15) * 3.2)) * hero_scale * w
	_core_center = pivot + core_offset
	_core_scale = 1.0 + 0.190 * reveal_t + 0.004 * sin(_time * 1.15 - 0.6) * w
	_hero_scale = hero_scale

func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var m := _cover_metrics()
	var base_scale: float = m["base_scale"]
	var cover_size: Vector2 = m["cover_size"]
	var bg_pivot: Vector2 = m["bg_pivot"]
	var hero_scale: float = m["hero_scale"]
	var hero_size: Vector2 = m["hero_size"]
	var pivot: Vector2 = m["pivot"]
	var bg_rect := Rect2(-cover_size * CORE, cover_size)
	var hero_rect := Rect2(-hero_size * CORE, hero_size)
	var reveal_t := clampf(2.0 - _progress, 0.0, 1.0)
	var w := _idle_weight

	# Layer 0: ComfyUI FolioImpose archival snowfield paper (gentle counter-parallax + overscan).
	var paper_off := (_pointer * 2.2) * base_scale * w
	var paper_scale := 1.016 + 0.040 * reveal_t
	_draw_layer(LAYER_0_PAPER, bg_pivot + paper_off, 0.0, paper_scale, bg_rect)

	# Layer 1: Mid-ground Klein-blue window & telemetry horizon (keep framed with hero whale in portrait).
	var portrait := size.y > size.x * 1.05
	var horizon_off := (-_pointer * 4.8 + Vector2(0.0, sin(_time * 0.72) * 1.0)) * (hero_scale if portrait else base_scale) * w
	var horizon_scale := 1.0 + (0.105 if portrait else 0.018) * reveal_t
	if not portrait:
		# Keep the star inset (x=205) to the right of the paper's last orb,
		# even at the leftmost pointer excursion and during the opening zoom.
		horizon_off.x += (6.0 + 435.0 * (horizon_scale - 1.0)) * base_scale
	_draw_layer(LAYER_1_HORIZON, (pivot if portrait else bg_pivot) + horizon_off, 0.0, horizon_scale, hero_rect if portrait else bg_rect)

	# Layer 2: Hero centerpiece Klein-blue window & engraved abyssal whale.
	_recompute_core_metrics()
	_draw_layer(LAYER_2_CORE, _core_center, 0.0, _core_scale, hero_rect)

	# Layer 3: Foreground orbiting chrome spheres & fine orbital ellipses.
	var orbit_off := (-_pointer * 16.5 + Vector2(cos(_time * 0.62) * 1.6, sin(_time * 0.92 + 1.4) * 4.2)) * hero_scale * w
	var orbit_rot := sin(_time * 0.68) * 0.011 * w
	var orbit_scale := 1.0 + 0.270 * reveal_t
	_draw_layer(LAYER_3_ORBITS, pivot + orbit_off, orbit_rot, orbit_scale, hero_rect)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_layer(tex: Texture2D, pos: Vector2, rot: float, sc: float, rect: Rect2) -> void:
	draw_set_transform(pos, rot, Vector2(sc, sc))
	draw_texture_rect(tex, rect, false)
