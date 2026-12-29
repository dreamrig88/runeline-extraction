class_name TitlePosterChrome
extends Control
## M18 Hypergryph 6th-Anniversary / Endfield / Yuji-F071 editorial obsidian title poster.
## Zero characters — strictly architectural typography, bathymetry sonar chart, whale window
## preview, rotating multi-ring astrolabe, tapered calligraphic ribbon arcs, and razor hairlines.

const WORLD := preload("res://assets/art/home_world.png")
const BATHY := preload("res://assets/art/bathymetry.png")
const LOGO := preload("res://assets/art/title_runeline_italic.png")
const GRAIN_TEX := preload("res://assets/textures/ui_titanium_grain.png")
const LOGO_SHADER := preload("res://assets/shaders/title_logo_platinum.gdshader")

const OBSIDIAN := Color("080c14")
const BONE := Color("f4f1ea")
const KLEIN := Color("0e2eff")
const KLEIN_SOFT := Color("4f74ff")
const BRASS := Color("cfa354")
const SLATE := Color("8895ae")

var _time := 0.0
var _progress := 0.0
var _safe_top := 0.0
var _safe_bottom := 0.0
var _safe_left := 0.0
var _safe_right := 0.0
var _logo_rect := TextureRect.new()
var _logo_mat := ShaderMaterial.new()
var _bold_font := FontVariation.new()
var _mono_font := FontVariation.new()
var _title_font := FontVariation.new()
var _bokeh := GradientTexture2D.new()


func _ready() -> void:
	name = "TitlePosterChrome"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

	_bold_font.base_font = ThemeFactory.TYPEFACE
	_bold_font.variation_embolden = 0.55
	_bold_font.spacing_glyph = 2

	_mono_font.base_font = ThemeFactory.TYPEFACE
	_mono_font.spacing_glyph = 3

	_title_font.base_font = ThemeFactory.TYPEFACE
	_title_font.variation_embolden = 0.28
	_title_font.spacing_glyph = 6

	_logo_mat.shader = LOGO_SHADER
	_logo_rect.name = "PlatinumLogo"
	_logo_rect.texture = LOGO
	_logo_rect.material = _logo_mat
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_logo_rect.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_logo_rect)

	_bokeh.width = 64
	_bokeh.height = 64
	_bokeh.fill = GradientTexture2D.FILL_RADIAL
	_bokeh.fill_from = Vector2(0.5, 0.5)
	_bokeh.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.0)])
	_bokeh.gradient = grad

	resized.connect(_layout_logo)
	_layout_logo()


func set_state(time_sec: float, progress_val: float) -> void:
	_time = time_sec
	_progress = clampf(progress_val, 0.0, 1.0)
	_logo_mat.set_shader_parameter(&"time_sec", _time)
	_layout_logo()
	queue_redraw()


func set_insets(insets: Dictionary) -> void:
	_safe_top = float(maxi(0, int(insets.get("top", 0))))
	_safe_bottom = float(maxi(0, int(insets.get("bottom", 0))))
	_safe_left = float(maxi(0, int(insets.get("left", 0))))
	_safe_right = float(maxi(0, int(insets.get("right", 0))))
	_layout_logo()
	queue_redraw()


func _is_portrait() -> bool:
	return size.y > size.x * 1.05


func _layout_logo() -> void:
	if size.x <= 10.0 or size.y <= 10.0:
		return
	var portrait := _is_portrait()
	var sc := minf(size.x / 1280.0, size.y / 720.0)
	var w := clampf(size.x * (0.78 if portrait else 0.46), 260.0, 620.0)
	var h := w * (480.0 / 1600.0)
	var x := (size.x - w) * 0.5 if portrait else maxf(24.0, size.x * 0.072 + _safe_left - 24.0 * sc)
	var y := (size.y * 0.41 - h * 0.5) if portrait else (size.y * 0.435 - h * 0.5)
	_logo_rect.position = Vector2(x, y)
	_logo_rect.size = Vector2(w, h)
	var fade := 1.0 - smoothstep(0.08, 0.42, _progress)
	_logo_rect.modulate.a = fade
	_logo_rect.scale = Vector2.ONE


func _draw() -> void:
	if size.x <= 10.0 or size.y <= 10.0 or _progress >= 0.999:
		return
	var w := size.x
	var h := size.y
	var sc := minf(w / 1280.0, h / 720.0)
	var portrait := _is_portrait()
	var reveal_fade := 1.0 - smoothstep(0.18, 0.95, _progress)

	# 1. Deep abyssal obsidian backdrop + Klein atmospheric radial bloom
	draw_rect(Rect2(Vector2.ZERO, size), OBSIDIAN)
	var astro_c := Vector2(w * (0.50 if portrait else 0.69), h * (0.36 if portrait else 0.50))
	var bloom_r := maxf(w, h) * 0.56
	draw_texture_rect(_bokeh, Rect2(astro_c - Vector2(bloom_r, bloom_r), Vector2(bloom_r * 2.0, bloom_r * 2.0)), false, Color(0.055, 0.180, 1.0, 0.23 * reveal_fade))
	var gold_p := Vector2(w * 0.16, h * 0.80)
	var gold_r := maxf(w, h) * 0.34
	draw_texture_rect(_bokeh, Rect2(gold_p - Vector2(gold_r, gold_r), Vector2(gold_r * 2.0, gold_r * 2.0)), false, Color(0.81, 0.64, 0.33, 0.08 * reveal_fade))

	# 2. Architectural background dot/line grid
	var step := maxf(48.0, 64.0 * sc)
	var gx := 0.0
	while gx <= w:
		draw_line(Vector2(gx, 0.0), Vector2(gx, h), Color(BONE, 0.032), 1.0)
		gx += step
	var gy := 0.0
	while gy <= h:
		draw_line(Vector2(0.0, gy), Vector2(w, gy), Color(BONE, 0.032), 1.0)
		gy += step

	# 3. Drifting abyssal bathymetry sonar contour texture (read-only existing art!)
	var b_sz := Vector2(maxf(w, h * 1.15), maxf(w * 0.88, h))
	var b_drift := Vector2(sin(_time * 0.08) * 18.0, cos(_time * 0.06) * 12.0) * sc
	draw_texture_rect(BATHY, Rect2((size - b_sz) * 0.5 + b_drift, b_sz), false, Color(0.42, 0.58, 1.0, 0.11 * reveal_fade))

	# 4. Giant background ghost watermark numerals & editorial header (Hypergryph PV signature!)
	draw_string(_bold_font, Vector2(w * 0.025, h * 0.19), "RUNELINE", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(138.0 * sc, 56.0, 176.0)), Color(BONE, 0.034))
	draw_string(_bold_font, Vector2(w * (0.58 if not portrait else 0.38), h * 0.94), "09", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(310.0 * sc, 150.0, 380.0)), Color(BONE, 0.048))

	# 5. Diagonal -19deg architectural gallery slit hinting at the engraved whale underneath!
	_draw_whale_slit(w, h, sc, portrait, reveal_fade)

	# 6. Multi-ring rotating precision astrolabe compass (asymmetric focal center!)
	_draw_astrolabe(astro_c, (minf(w, h) * 0.39) if not portrait else (w * 0.41), sc, reveal_fade)

	# 7. Tapered calligraphic geometric ribbon arcs sweeping gracefully OUTSIDE the whale silhouette (Yuji-F071!)
	_draw_tapered_arc(
		astro_c + Vector2(-285.0, 222.0) * sc,
		astro_c + Vector2(20.0, 265.0) * sc,
		astro_c + Vector2(360.0, -52.0) * sc,
		11.5 * sc, Color(KLEIN, 0.86 * reveal_fade), 0.14 * sin(_time * 0.52)
	)
	_draw_tapered_arc(
		astro_c + Vector2(-210.0, -215.0) * sc,
		astro_c + Vector2(65.0, -268.0) * sc,
		astro_c + Vector2(335.0, -145.0) * sc,
		5.2 * sc, Color(BONE, 0.68 * reveal_fade), -0.09 * cos(_time * 0.46)
	)
	_draw_tapered_arc(
		astro_c + Vector2(-120.0, 250.0) * sc,
		astro_c + Vector2(180.0, 210.0) * sc,
		astro_c + Vector2(315.0, 22.0) * sc,
		3.6 * sc, Color(BRASS, 0.72 * reveal_fade), 0.06 * sin(_time * 0.65)
	)

	# 8. Tactile StudioKit titanium grain overlay (museum print cohesion)
	draw_texture_rect(GRAIN_TEX, Rect2(Vector2.ZERO, size), true, Color(1.0, 1.0, 1.0, 0.045))

	# 9. Left-anchored editorial typography lockup & CTA
	_draw_editorial_lockup(w, h, sc, portrait, reveal_fade)

	# 10. Outer razor 1px architectural margin frame & + registration ticks
	_draw_margin_frame(w, h, sc, portrait)


func _draw_whale_slit(w: float, h: float, sc: float, portrait: bool, fade: float) -> void:
	var slit_x := w * (0.50 if portrait else 0.71)
	var half_w := w * (0.34 if portrait else 0.19)
	var skew := h * 0.34
	var poly := PackedVector2Array([
		Vector2(slit_x - half_w + skew, 0.0),
		Vector2(slit_x + half_w + skew, 0.0),
		Vector2(slit_x + half_w - skew, h),
		Vector2(slit_x - half_w - skew, h),
	])
	# Subtle translucent slate slit
	draw_colored_polygon(poly, Color(0.055, 0.105, 0.24, 0.36 * fade))
	# Sample ghosted engraved whale slice inside clipped polygon using UV mapping!
	var uvs := PackedVector2Array()
	var tex_sz := WORLD.get_size()
	var cover := maxf(w / maxf(tex_sz.x, 1.0), h / maxf(tex_sz.y, 1.0))
	var draw_sz := tex_sz * cover
	var off := (Vector2(w, h) - draw_sz) * 0.5
	for p in poly:
		uvs.append(Vector2(clampf((p.x - off.x) / draw_sz.x, 0.0, 1.0), clampf((p.y - off.y) / draw_sz.y, 0.0, 1.0)))
	draw_polygon(poly, PackedColorArray([Color(0.62, 0.74, 1.0, 0.22 * fade)]), uvs, WORLD)
	# Razor left Klein leading edge + right bone hairline
	draw_line(poly[0], poly[3], Color(KLEIN, 0.85 * fade), 2.0)
	draw_line(poly[1], poly[2], Color(BONE, 0.26 * fade), 1.0)
	# Slender floating echo hairline
	var drift := sin(_time * 0.5) * 14.0 * sc
	draw_line(poly[0] + Vector2(-22.0 * sc + drift, 0.0), poly[3] + Vector2(-22.0 * sc + drift, 0.0), Color(BONE, 0.16 * fade), 1.0)


func _draw_astrolabe(c: Vector2, r: float, sc: float, fade: float) -> void:
	# Outer dashed telemetry ring (slow clockwise)
	var rot_a := _time * 0.11
	var segs := 36
	for i in segs:
		var a0 := rot_a + float(i) * TAU / float(segs)
		var a1 := a0 + TAU / float(segs) * 0.48
		draw_arc(c, r, a0, a1, 4, Color(BONE, 0.24 * fade), 1.0, true)

	# Klein primary sweep arc
	draw_arc(c, r * 0.94, rot_a - 1.15, rot_a + 0.55, 48, Color(KLEIN, 0.92 * fade), maxf(2.0, 2.6 * sc), true)
	draw_arc(c, r * 0.94, rot_a + 2.0, rot_a + 2.55, 24, Color(KLEIN_SOFT, 0.65 * fade), maxf(1.2, 1.5 * sc), true)

	# Middle solid hairline ring + counter-rotating ticks
	var rot_b := -_time * 0.17
	draw_arc(c, r * 0.77, 0.0, TAU, 72, Color(BONE, 0.30 * fade), 1.0, true)
	draw_arc(c, r * 0.77, rot_b, rot_b + 1.42, 40, Color(BONE, 0.78 * fade), maxf(1.4, 1.8 * sc), true)
	for i in 24:
		var ang := rot_b + float(i) * TAU / 24.0
		var dir := Vector2(cos(ang), sin(ang))
		var tick_len := (10.0 if i % 6 == 0 else 4.5) * sc
		draw_line(c + dir * (r * 0.77 - tick_len), c + dir * (r * 0.77 + tick_len * 0.35), Color(BONE, (0.55 if i % 6 == 0 else 0.26) * fade), 1.0)

	# Inner Klein dotted compass + brass single focus orb (Yuji-F071 focal dot!)
	var rot_c := _time * 0.26
	draw_arc(c, r * 0.52, 0.0, TAU, 64, Color(KLEIN_SOFT, 0.42 * fade), 1.0, true)
	var cross := r * 0.24
	draw_line(c + Vector2(-cross, 0.0), c + Vector2(cross, 0.0), Color(BONE, 0.26 * fade), 1.0)
	draw_line(c + Vector2(0.0, -cross), c + Vector2(0.0, cross), Color(BONE, 0.26 * fade), 1.0)

	# Brass orbital focal node + soft glow
	var orb := c + Vector2(cos(rot_a + 0.55), sin(rot_a + 0.55)) * (r * 0.94)
	draw_texture_rect(_bokeh, Rect2(orb - Vector2(18, 18) * sc, Vector2(36, 36) * sc), false, Color(BRASS, 0.38 * fade))
	draw_circle(orb, maxf(3.0, 4.2 * sc), Color(BRASS, 0.96 * fade))
	var orb2 := c + Vector2(cos(rot_c + 2.4), sin(rot_c + 2.4)) * (r * 0.52)
	draw_circle(orb2, maxf(2.0, 2.8 * sc), Color(BONE, 0.85 * fade))
	# Center brass reticle dot
	draw_circle(c, maxf(3.5, 5.2 * sc), Color(BRASS, 0.92 * fade))
	draw_arc(c, maxf(10.0, 14.0 * sc), 0.0, TAU, 24, Color(BONE, 0.45 * fade), 1.0, true)


func _draw_tapered_arc(p0: Vector2, p1: Vector2, p2: Vector2, max_half_w: float, col: Color, phase: float) -> void:
	var steps := 56
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var mid := p1 + Vector2(0.0, phase * 90.0)
	for i in steps + 1:
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var pt := omt * omt * p0 + 2.0 * omt * t * mid + t * t * p2
		var tan_v := (2.0 * omt * (mid - p0) + 2.0 * t * (p2 - mid)).normalized()
		var nrm := Vector2(-tan_v.y, tan_v.x)
		# Crisp calligraphic ribbon taper: razor needles -> sweeping crest
		var env := pow(sin(t * PI), 1.15) * (0.72 + 0.38 * sin(t * PI * 0.85))
		var hw := max_half_w * env
		top.append(pt + nrm * hw)
		bot.append(pt - nrm * hw)
	bot.reverse()
	var poly := PackedVector2Array()
	poly.append_array(top)
	poly.append_array(bot)
	draw_colored_polygon(poly, col)


func _draw_editorial_lockup(w: float, h: float, _raw_sc: float, portrait: bool, fade: float) -> void:
	var x := maxf(24.0, w * 0.072 + _safe_left) if not portrait else maxf(28.0, w * 0.11)
	var sc := clampf(minf(w / 1280.0, h / 720.0), 0.72 if portrait else 0.60, 1.45)
	var logo_top := _logo_rect.position.y
	var logo_bot := _logo_rect.position.y + _logo_rect.size.y
	if portrait:
		# Subtle dark scrim band behind centered lockup so whale contours never compete with mobile text
		draw_rect(Rect2(0.0, logo_top - 48.0 * sc, w, (logo_bot - logo_top) + 230.0 * sc), Color(OBSIDIAN, 0.52 * fade))

	# Index chip [00] + kicker right above platinum logo
	var chip_y := logo_top - 32.0 * sc
	var chip_x := (w - 252.0 * sc) * 0.5 if portrait else x
	var chip_r := Rect2(chip_x, chip_y, 34.0 * sc, 20.0 * sc)
	var chip_poly := PackedVector2Array([
		chip_r.position,
		Vector2(chip_r.end.x - 5.0 * sc, chip_r.position.y),
		Vector2(chip_r.end.x, chip_r.position.y + 5.0 * sc),
		chip_r.end,
		Vector2(chip_r.position.x, chip_r.end.y),
	])
	draw_colored_polygon(chip_poly, Color(KLEIN, fade))
	draw_string(_bold_font, Vector2(chip_r.position.x, chip_r.position.y + 14.5 * sc), "00", HORIZONTAL_ALIGNMENT_CENTER, chip_r.size.x, int(clampf(11.0 * sc, 10.0, 14.0)), Color(Color.WHITE, fade))
	draw_string(_mono_font, Vector2(chip_r.end.x + 12.0 * sc, chip_r.position.y + 14.5 * sc), "ABYSSAL EXTRACTION TERMINAL", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(12.0 * sc, 9.5, 14.0)), Color(SLATE, fade))

	# Subtitle bar directly beneath logo
	var rule_y := logo_bot + 10.0 * sc
	var rule_w := minf(420.0 * sc, w - 56.0)
	var rule_x := (w - rule_w) * 0.5 if portrait else x
	draw_line(Vector2(rule_x, rule_y), Vector2(rule_x + rule_w, rule_y), Color(BONE, 0.34 * fade), 1.0)
	draw_line(Vector2(rule_x, rule_y), Vector2(rule_x + 76.0 * sc, rule_y), Color(KLEIN, 0.96 * fade), 2.5)
	if portrait:
		draw_string(_title_font, Vector2(0.0, rule_y + 30.0 * sc), "灵纹产线：深渊撤离", HORIZONTAL_ALIGNMENT_CENTER, w, int(clampf(22.0 * sc, 17.0, 26.0)), Color(BONE, 0.96 * fade))
		draw_string(_mono_font, Vector2(0.0, rule_y + 52.0 * sc), "拆掉一座炮，带一盏灯回家", HORIZONTAL_ALIGNMENT_CENTER, w, int(clampf(12.0 * sc, 10.0, 13.0)), Color(BRASS, 0.90 * fade))
	else:
		draw_string(_title_font, Vector2(x, rule_y + 30.0 * sc), "灵纹产线：深渊撤离", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(22.0 * sc, 16.0, 28.0)), Color(BONE, 0.96 * fade))
		draw_string(_mono_font, Vector2(x, rule_y + 54.0 * sc), "拆掉一座炮，带一盏灯回家  ·  SECTOR 01—10", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(12.0 * sc, 10.0, 14.0)), Color(BRASS, 0.86 * fade))

	# Tactile 45deg chamfered CTA button plate
	var cta_w := clampf(296.0 * sc, 232.0, 340.0)
	var cta_h := clampf(48.0 * sc, 42.0, 56.0)
	var cta_x := (w - cta_w) * 0.5 if portrait else x
	var cta_y := minf(h - 96.0 * sc - _safe_bottom, rule_y + (116.0 if portrait else 96.0) * sc)
	var cut := 10.0 * sc
	var cta_poly := PackedVector2Array([
		Vector2(cta_x, cta_y),
		Vector2(cta_x + cta_w - cut, cta_y),
		Vector2(cta_x + cta_w, cta_y + cut),
		Vector2(cta_x + cta_w, cta_y + cta_h),
		Vector2(cta_x + cut, cta_y + cta_h),
		Vector2(cta_x, cta_y + cta_h - cut),
	])
	var pulse := 0.84 + 0.16 * sin(_time * 2.2)
	draw_colored_polygon(cta_poly, Color(KLEIN, 0.95 * fade))
	draw_polyline(PackedVector2Array([cta_poly[0], cta_poly[1], cta_poly[2], cta_poly[3], cta_poly[4], cta_poly[5], cta_poly[0]]), Color(BONE, 0.55 * pulse * fade), 1.0, true)
	# Animated subtle diagonal -19deg glass sheen passing across CTA (soft, keeps text crisp!)
	var sheen_u := fposmod(_time * 0.34, 1.55) - 0.30
	var sx := cta_x + cta_w * sheen_u
	if sx > cta_x + 12.0 and sx < cta_x + cta_w - 28.0:
		var skew := 14.0 * sc
		var sh_poly := PackedVector2Array([
			Vector2(sx + skew, cta_y + 1.0),
			Vector2(sx + 18.0 * sc + skew, cta_y + 1.0),
			Vector2(sx + 18.0 * sc - skew, cta_y + cta_h - 1.0),
			Vector2(sx - skew, cta_y + cta_h - 1.0),
		])
		draw_colored_polygon(sh_poly, Color(Color.WHITE, 0.11 * fade))
	var cta_lbl := "接入雪原终端  //  ENTER  →"
	draw_string(_bold_font, Vector2(cta_x, cta_y + cta_h * 0.62), cta_lbl, HORIZONTAL_ALIGNMENT_CENTER, cta_w, int(clampf(14.5 * sc, 12.0, 17.0)), Color(Color.WHITE, fade))

	var hint := "轻触任意处进入" if DisplayServer.is_touchscreen_available() else "CLICK ANYWHERE  //  PRESS ENTER"
	draw_string(_mono_font, Vector2(cta_x, cta_y + cta_h + 22.0 * sc), hint, HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT, cta_w, int(clampf(10.5 * sc, 9.0, 12.0)), Color(SLATE, 0.72 * pulse * fade))


func _draw_margin_frame(w: float, h: float, sc: float, portrait: bool) -> void:
	var pad := maxf(14.0, 20.0 * sc)
	var r := Rect2(pad + _safe_left, pad + _safe_top, w - pad * 2.0 - _safe_left - _safe_right, h - pad * 2.0 - _safe_top - _safe_bottom)
	draw_rect(r, Color(BONE, 0.15), false, 1.0)
	var tk := 9.0 * sc
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		draw_line(corner + Vector2(-tk, 0.0), corner + Vector2(tk, 0.0), Color(BONE, 0.52), 1.0)
		draw_line(corner + Vector2(0.0, -tk), corner + Vector2(0.0, tk), Color(BONE, 0.52), 1.0)
	var msz := int(clampf(10.5 * sc, 9.0, 12.0))
	draw_string(_mono_font, r.position + Vector2(14.0, 18.0), "ARCHIVE // RUNELINE-09", HORIZONTAL_ALIGNMENT_LEFT, -1, msz, Color(BONE, 0.48))
	if not portrait:
		draw_string(_mono_font, Vector2(r.end.x - 320.0, r.position.y + 18.0), "M18 ATELIER  ·  SECTOR 01—10", HORIZONTAL_ALIGNMENT_RIGHT, 306.0, msz, Color(BONE, 0.48))
		draw_string(_mono_font, Vector2(r.position.x + 14.0, r.end.y - 10.0), "47°42′N · 128°19′E  ·  WHALE CITADEL", HORIZONTAL_ALIGNMENT_LEFT, -1, msz, Color(SLATE, 0.52))
	draw_string(_mono_font, Vector2(r.end.x - 210.0, r.end.y - 10.0), "PROOF // v2.5.0", HORIZONTAL_ALIGNMENT_RIGHT, 196.0, msz, Color(BRASS, 0.72))
