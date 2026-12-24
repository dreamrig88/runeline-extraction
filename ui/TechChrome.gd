class_name TechChrome
extends RefCounted

## Arknights / Endfield inspired tech-illustration UI chrome, StyleBox chamfer, and AE 2024 beacon.

const SHADER_PANEL: Shader = preload("res://assets/shaders/tech_ui_panel.gdshader")
const TEX_TITANIUM: Texture2D = preload("res://assets/textures/ui_titanium_grain.png")
const TEX_FIBER: Texture2D = preload("res://assets/textures/ui_editorial_fiber.png")
const AE_BEACON_TEX: Texture2D = preload("res://assets/vfx/ae_ui_beacon_sheet.png")

const INK := Color("10172a")
const INK_DEEP := Color("09101f")
const PAPER := Color("f5f6f2")
const PAPER_ALT := Color("ebedf0")
const BLUE := Color("0e2eff")
const CYAN := Color("38b6ff")
const GOLD := Color("d4982a")
const RED := Color("d63f2c")
const SLATE_LINE := Color("8c9ab5")


class ChamferBox extends StyleBox:
	var fill_color := Color("f5f6f2")
	var border_color := Color("1a2744")
	var accent_color := Color("0e2eff")
	var highlight_color := Color(1.0, 1.0, 1.0, 0.25)
	var tick_color := Color(0.18, 0.28, 0.50, 0.45)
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
			sb.fill_color = Color("0f1729")
			sb.border_color = Color(0.32, 0.48, 0.78, 0.72)
			sb.accent_color = CYAN if accent == BLUE else accent
			sb.highlight_color = Color(0.45, 0.72, 1.0, 0.28)
			sb.tick_color = Color(0.45, 0.78, 1.0, 0.55)
		"dark_hover":
			sb.fill_color = Color("16223d")
			sb.border_color = Color(0.45, 0.84, 1.0, 0.92)
			sb.accent_color = CYAN
			sb.highlight_color = Color(0.65, 0.90, 1.0, 0.42)
			sb.tick_color = Color(0.55, 0.88, 1.0, 0.85)
		"klein":
			sb.fill_color = BLUE
			sb.border_color = Color(0.52, 0.88, 1.0, 0.92)
			sb.accent_color = Color("99e6ff")
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.42)
			sb.tick_color = Color(0.75, 0.94, 1.0, 0.75)
		"klein_hover":
			sb.fill_color = Color("1842ff")
			sb.border_color = Color(1.0, 1.0, 1.0, 0.92)
			sb.accent_color = Color(1.0, 1.0, 1.0, 0.95)
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.55)
			sb.tick_color = Color(1.0, 1.0, 1.0, 0.90)
		"amber":
			sb.fill_color = Color("21190d")
			sb.border_color = Color(0.88, 0.70, 0.30, 0.86)
			sb.accent_color = GOLD
			sb.highlight_color = Color(0.95, 0.82, 0.48, 0.30)
			sb.tick_color = Color(0.90, 0.72, 0.32, 0.72)
		"light_hover":
			sb.fill_color = Color("eef2fa")
			sb.border_color = BLUE
			sb.accent_color = BLUE
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.65)
			sb.tick_color = Color(0.055, 0.18, 0.996, 0.78)
		"subtle":
			sb.fill_color = Color("f0f2ec")
			sb.border_color = Color(0.24, 0.32, 0.46, 0.44)
			sb.accent_color = Color(0.055, 0.18, 0.996, 0.45)
			sb.accent_width = 2.0
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.4)
			sb.tick_color = Color(0.20, 0.30, 0.50, 0.35)
		"disabled":
			sb.fill_color = Color("eef1f5")
			sb.border_color = Color(0.44, 0.52, 0.66, 0.65)
			sb.accent_color = Color(0.44, 0.52, 0.66, 0.45)
			sb.accent_width = 2.0
			sb.tick_color = Color(0.44, 0.52, 0.66, 0.42)
			sb.show_ticks = true
		_:
			sb.fill_color = PAPER
			sb.border_color = Color(0.11, 0.18, 0.34, 0.68)
			sb.accent_color = accent
			sb.highlight_color = Color(1.0, 1.0, 1.0, 0.55)
			sb.tick_color = Color(0.08, 0.22, 0.62, 0.48)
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
