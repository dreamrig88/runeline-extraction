class_name TechChrome
extends RefCounted

## Arknights / Endfield inspired tech-illustration UI chrome, StyleBox chamfer, and AE 2024 beacon.

const SHADER_PANEL: Shader = preload("res://assets/shaders/tech_ui_panel.gdshader")
const TEX_TITANIUM: Texture2D = preload("res://assets/textures/ui_titanium_grain.png")
const TEX_FIBER: Texture2D = preload("res://assets/textures/ui_editorial_fiber.png")
const AE_BEACON_TEX: Texture2D = preload("res://assets/vfx/ae_ui_beacon_sheet.png")

const INK := Color("131a29")
const INK_DEEP := Color("0d1320")
const INK_ELEVATED := Color("1a2335")
const PAPER := Color("e6e9ef")
const PAPER_ALT := Color("d8dde6")
const BLUE := Color("1430ff")
const BLUE_BRIGHT := Color("2f5bff")
const CYAN := Color("38b6ff")
const GOLD := Color("d4982a")
const RED := Color("d12638")
const SLATE_LINE := Color("8b98ae")


class ChamferBox extends StyleBox:
	var fill_color := Color("e6e9ef")
	var border_color := Color("1a2335")
	var accent_color := Color("1430ff")
	var highlight_color := Color(1.0, 1.0, 1.0, 0.36)
	var tick_color := Color(0.10, 0.14, 0.22, 0.48)
	var chamfer_tr := 9.0
	var chamfer_bl := 9.0
	var border_width := 1.25
	var accent_width := 3.0
	var show_ticks := true
	var pad_l := 10.0
	var pad_t := 6.0
	var pad_r := 10.0
	var pad_b := 6.0

	func _init() -> void:
		content_margin_left = pad_l
		content_margin_top = pad_t
		content_margin_right = pad_r
		content_margin_bottom = pad_b

	func _sync_margins() -> void:
		content_margin_left = pad_l
		content_margin_top = pad_t
		content_margin_right = pad_r
		content_margin_bottom = pad_b

	func _get_draw_rect(rect: Rect2) -> Rect2:
		return rect.grow(2.0)

	func _draw(ci: RID, rect: Rect2) -> void:
		if rect.size.x < 6.0 or rect.size.y < 6.0:
			return
		var x0 := rect.position.x
		var y0 := rect.position.y
		var x1 := x0 + rect.size.x
		var y1 := y0 + rect.size.y
		var ctr := minf(chamfer_tr, minf(rect.size.x, rect.size.y) * 0.45)
		var cbl := minf(chamfer_bl, minf(rect.size.x, rect.size.y) * 0.45)
		var poly := PackedVector2Array([
			Vector2(x0, y0),
			Vector2(x1 - ctr, y0),
			Vector2(x1, y0 + ctr),
			Vector2(x1, y1),
			Vector2(x0 + cbl, y1),
			Vector2(x0, y1 - cbl),
		])
		var cols := PackedColorArray()
		cols.resize(poly.size())
		cols.fill(fill_color)
		RenderingServer.canvas_item_add_polygon(ci, poly, cols)

		# Inner top specular bevel
		if rect.size.x > ctr + 12.0:
			RenderingServer.canvas_item_add_line(
				ci,
				Vector2(x0 + 2.0, y0 + 1.5),
				Vector2(x1 - ctr - 3.0, y0 + 1.5),
				highlight_color,
				1.0
			)

		# Leading edge tactical signal spine
		if accent_width > 0.5 and accent_color.a > 0.01:
			var ay1 := y1 - cbl - 2.0
			if ay1 > y0 + 4.0:
				RenderingServer.canvas_item_add_rect(
					ci,
					Rect2(x0 + 1.0, y0 + 2.0, accent_width, ay1 - (y0 + 2.0)),
					accent_color
				)

		# Architectural perimeter & chamfer border
		var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
		RenderingServer.canvas_item_add_polyline(ci, loop, PackedColorArray([border_color]), border_width, true)

		# Top-right micro-calibration ticks (Arknights HUD telemetry accent)
		if show_ticks and rect.size.x > 64.0:
			for i in 4:
				var tx := x1 - ctr - 10.0 - float(i) * 5.0
				if tx > x0 + 24.0:
					var h := 4.0 if i == 0 else 2.5
					RenderingServer.canvas_item_add_line(
						ci,
						Vector2(tx, y0 + 2.0),
						Vector2(tx, y0 + 2.0 + h),
						tick_color,
						1.0
					)
			# Bottom-right precision corner bracket tick
			RenderingServer.canvas_item_add_line(
				ci,
				Vector2(x1 - 7.0, y1 - 2.0),
				Vector2(x1 - 2.0, y1 - 2.0),
				tick_color,
				1.2
			)
			RenderingServer.canvas_item_add_line(
				ci,
				Vector2(x1 - 2.0, y1 - 7.0),
				Vector2(x1 - 2.0, y1 - 2.0),
				tick_color,
				1.2
			)


class AeBeaconOverlay extends Control:
	const COLS := 6
	const ROWS := 4
	const TOTAL := 24
	const CELL := 128
	const STRIDE := 132
	const PAD := 2
	const FPS := 30.0

	var _playing := false
	var _age := 0.0
	var _idle_cadence := 0.0
	var _idle_timer := 0.0
	var _anchor_pos := Vector2.ZERO
	var _use_ratio := true
	var _anchor_ratio := Vector2(0.88, 0.5)
	var _draw_size := 64.0
	var _tint := Color("5cd6ff")

	func setup(ratio: Vector2, draw_sz: float, tint: Color, idle_every: float = 0.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_use_ratio = true
		_anchor_ratio = ratio
		_draw_size = draw_sz
		_tint = tint
		_idle_cadence = idle_every
		_idle_timer = idle_every * 0.35

	func trigger() -> void:
		_playing = true
		_age = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		if _idle_cadence > 0.0 and not _playing:
			_idle_timer -= delta
			if _idle_timer <= 0.0:
				_idle_timer = _idle_cadence
				trigger()
		if _playing:
			_age += delta
			if _age >= float(TOTAL) / FPS:
				_playing = false
			queue_redraw()

	func _draw() -> void:
		if not _playing:
			return
		var p := clampf(_age / (float(TOTAL) / FPS), 0.0, 0.999)
		var frame := mini(int(floor(p * float(TOTAL))), TOTAL - 1)
		var c := frame % COLS
		var r := int(floor(float(frame) / float(COLS)))
		var src := Rect2(
			float(c * STRIDE + PAD),
			float(r * STRIDE + PAD),
			float(CELL),
			float(CELL)
		)
		var center := Vector2(size.x * _anchor_ratio.x, size.y * _anchor_ratio.y) if _use_ratio else _anchor_pos
		var half := _draw_size * 0.5
		draw_texture_rect_region(AE_BEACON_TEX, Rect2(center.x - half, center.y - half, _draw_size, _draw_size), src, _tint)


static func make_chamfer(
	variant: String = "light",
	chamfer_px: float = 8.0,
	pad: Vector2 = Vector2(10, 6),
	accent: Color = BLUE
) -> ChamferBox:
	var sb := ChamferBox.new()
	sb.chamfer_tr = chamfer_px
	sb.chamfer_bl = chamfer_px
	sb.pad_l = pad.x
	sb.pad_r = pad.x
	sb.pad_t = pad.y
	sb.pad_b = pad.y
	sb._sync_margins()
	match variant:
		"dark":
			sb.fill_color = INK
			sb.border_color = Color(0.36, 0.52, 0.80, 0.78)
			sb.accent_color = CYAN if accent == BLUE else accent
			sb.highlight_color = Color(0.55, 0.78, 1.0, 0.28)
			sb.tick_color = Color(0.52, 0.80, 1.0, 0.58)
		"dark_hover":
			sb.fill_color = INK_ELEVATED
			sb.border_color = Color(0.45, 0.84, 1.0, 0.94)
			sb.accent_color = CYAN
			sb.highlight_color = Color(0.68, 0.90, 1.0, 0.42)
			sb.tick_color = Color(0.58, 0.88, 1.0, 0.86)
		"klein":
			sb.fill_color = BLUE
			sb.border_color = Color(0.54, 0.88, 1.0, 0.94)
			sb.accent_color = Color("99e6ff")
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.44)
			sb.tick_color = Color(0.76, 0.94, 1.0, 0.78)
		"klein_hover":
			sb.fill_color = BLUE_BRIGHT
			sb.border_color = Color(1.0, 1.0, 1.0, 0.94)
			sb.accent_color = Color(1.0, 1.0, 1.0, 0.96)
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.56)
			sb.tick_color = Color(1.0, 1.0, 1.0, 0.92)
		"amber":
			sb.fill_color = Color("1f180c")
			sb.border_color = Color(GOLD, 0.88)
			sb.accent_color = GOLD
			sb.highlight_color = Color(0.95, 0.82, 0.48, 0.30)
			sb.tick_color = Color(GOLD, 0.74)
		"relic":
			sb.fill_color = Color("f3ead1")
			sb.border_color = Color("9e721a")
			sb.accent_color = GOLD
			sb.highlight_color = Color(1.0, 0.98, 0.90, 0.62)
			sb.tick_color = Color(0.62, 0.44, 0.10, 0.58)
		"relic_hover":
			sb.fill_color = Color("ede0ba")
			sb.border_color = GOLD
			sb.accent_color = BLUE_BRIGHT
			sb.highlight_color = Color(1.0, 0.98, 0.90, 0.74)
			sb.tick_color = Color(0.08, 0.19, 1.0, 0.76)
		"relic_cracked":
			sb.fill_color = Color("f6dfe2")
			sb.border_color = Color("b22030")
			sb.accent_color = RED
			sb.highlight_color = Color(1.0, 0.92, 0.93, 0.62)
			sb.tick_color = Color(0.82, 0.15, 0.22, 0.62)
		"relic_cracked_hover":
			sb.fill_color = Color("f0cdd2")
			sb.border_color = RED
			sb.accent_color = RED
			sb.highlight_color = Color(1.0, 0.92, 0.93, 0.74)
			sb.tick_color = Color(0.82, 0.15, 0.22, 0.82)
		"light_hover":
			sb.fill_color = Color("edf1fa")
			sb.border_color = BLUE_BRIGHT
			sb.accent_color = BLUE
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.68)
			sb.tick_color = Color(0.08, 0.19, 1.0, 0.80)
		"subtle":
			sb.fill_color = PAPER_ALT
			sb.border_color = Color(0.10, 0.14, 0.21, 0.44)
			sb.accent_color = Color(0.08, 0.19, 1.0, 0.52)
			sb.accent_width = 2.0
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.45)
			sb.tick_color = Color(0.10, 0.14, 0.21, 0.36)
		"disabled":
			sb.fill_color = PAPER_ALT
			sb.border_color = Color(0.42, 0.48, 0.59, 0.62)
			sb.accent_color = Color(0.42, 0.48, 0.59, 0.45)
			sb.accent_width = 2.0
			sb.tick_color = Color(0.42, 0.48, 0.59, 0.42)
			sb.show_ticks = true
		_:
			sb.fill_color = PAPER
			sb.border_color = Color(0.10, 0.14, 0.21, 0.72)
			sb.accent_color = accent
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.55)
			sb.tick_color = Color(0.08, 0.19, 0.68, 0.50)
	return sb


static func style_button(btn: Button, variant: String = "light", chamfer_px: float = 7.0, pad: Vector2 = Vector2(10, 5)) -> void:
	var hover_var := variant + "_hover" if variant in ["dark", "klein", "light"] else "light_hover"
	btn.add_theme_stylebox_override("normal", make_chamfer(variant, chamfer_px, pad))
	btn.add_theme_stylebox_override("hover", make_chamfer(hover_var, chamfer_px, pad))
	btn.add_theme_stylebox_override("pressed", make_chamfer("klein" if variant == "dark" else "dark", chamfer_px, pad))
	btn.add_theme_stylebox_override("focus", make_chamfer(hover_var, chamfer_px, pad))
	btn.add_theme_stylebox_override("disabled", make_chamfer("disabled", chamfer_px, pad))
	var fg := PAPER if variant in ["dark", "klein", "amber"] else INK
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if variant in ["dark", "klein"] else BLUE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("6e788a"))


static func style_panel(panel: PanelContainer, variant: String = "light", chamfer_px: float = 8.0, pad: Vector2 = Vector2(8, 6)) -> void:
	panel.add_theme_stylebox_override("panel", make_chamfer(variant, chamfer_px, pad))


static func attach_grain_plate(ctrl: Control, mode: int = 1, chamfer_px: float = 9.0, accent_left: bool = true) -> ColorRect:
	var existing := ctrl.get_node_or_null("_tech_plate") as ColorRect
	if existing != null:
		return existing
	var plate := ColorRect.new()
	plate.name = "_tech_plate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.show_behind_parent = true
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_PANEL
	mat.set_shader_parameter("surface_mode", float(mode))
	mat.set_shader_parameter("chamfer", chamfer_px)
	mat.set_shader_parameter("accent_left", 1.0 if accent_left else 0.0)
	mat.set_shader_parameter("tex_grain", TEX_FIBER if mode == 0 else TEX_TITANIUM)
	mat.set_shader_parameter("rect_size", ctrl.size.max(Vector2(64.0, 32.0)))
	plate.material = mat
	ctrl.add_child(plate)
	ctrl.resized.connect(func(): mat.set_shader_parameter("rect_size", ctrl.size))
	return plate


static func attach_ae_beacon(ctrl: Control, ratio: Vector2 = Vector2(0.88, 0.5), size_px: float = 54.0, tint: Color = CYAN, idle_every: float = 0.0) -> AeBeaconOverlay:
	var ov := AeBeaconOverlay.new()
	ov.name = "_ae_beacon"
	ov.setup(ratio, size_px, tint, idle_every)
	ctrl.add_child(ov)
	if ctrl is BaseButton:
		ctrl.mouse_entered.connect(ov.trigger)
		ctrl.pressed.connect(ov.trigger)
	return ov
