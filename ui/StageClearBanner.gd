class_name StageClearBanner
extends RefCounted
## The unlock stamp is local to one receipt. Neither animation nor sound awards loot.
const H := preload("res://ui/StageHubWidget.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")
const DIALS := preload("res://assets/art/waypoints.png")
const FOIL := preload("res://assets/shaders/card_foil_rarity.gdshader")
const FONT := ThemeFactory.TYPEFACE
const GOLD := Color("e8c475")
const BRASS := Color("cfa354")
const ICE := Color("d9e4f5")
const INK := Color("0b0f17")
const CARD := Color("111724")
const PAPER := Color("f3f1eb")
const SUB := Color("8792a6")
const KLEIN := Color("0e2eff")
const VERMILION := Color("eb6370")
const ROLE_CN := {"TIER_0_SOURCE": "产源", "TIER_1_CATALYST": "催化", "TIER_1_REFINER": "精炼", "TIER_2_TURRET": "炮台"}

static func medal(c: Control, index: int, at: Vector2, side: float, tint := Color.WHITE) -> void:
	var cell := DIALS.get_size().x / 3
	var src := Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, Vector2.ONE * cell)
	var box := Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	c.draw_texture_rect_region(DIALS, Rect2(box.position + Vector2(0, 3), box.size), src, Color(INK, 0.78))
	c.draw_texture_rect_region(DIALS, box, src, tint)

static func stars_text(count: int) -> String:
	return "★".repeat(clampi(count, 0, 3)) + "☆".repeat(3 - clampi(count, 0, 3))

static func ink(c: Control, s: String, at: Vector2, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(FONT, at.round(), s, align, width, px, col)

static func model(c: Control, tex: Texture2D, center: Vector2, side: float, tint: Color, opacity := 1.0) -> void:
	if not tex:
		return
	var sz := tex.get_size() * side / maxf(tex.get_width(), tex.get_height())
	var r := Rect2(center - sz * 0.5, sz)
	HomeLandmark.draw_mist(c, r.grow(side * 0.14), 0.19 * opacity, tint)
	c.draw_texture_rect(tex, Rect2(r.position + Vector2(-2, 4), sz), false, Color(Color.BLACK, 0.62 * opacity))
	c.draw_texture_rect(tex, r, false, Color(Color.WHITE, opacity))

static func gauge(c: Control, at: Vector2, length: float, score: int, tone: Color) -> void:
	var w := length / 20.0
	var gap := 1.5 if w >= 4.0 else 1.0
	for i in 20:
		var p := at + Vector2(i * w, 0)
		var h := 5.0 if i % 5 == 0 else 3.0
		var seg := Rect2(p.x, p.y - h, maxf(1.0, w - gap), h)
		c.draw_rect(seg, Color("222b3d"))
		var amount := clampf((score - i * 5) * 0.2, 0.0, 1.0)
		if amount > 0.0:
			seg.size.x *= amount
			c.draw_rect(seg, tone.darkened(0.26).lerp(tone.lightened(0.12), i / 19.0))

static func ticks(c: Control, rect: Rect2, col: Color, chamfer := 7.0, arm := 3.5) -> void:
	var pts := [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - chamfer - 5.0, rect.position.y + 6.0),
		Vector2(rect.position.x + chamfer + 5.0, rect.end.y - 6.0),
		rect.end - Vector2(6.0, 6.0),
	]
	for pt in pts:
		ThemeFactory.registration(c, pt, col, arm)

static func plate(variant := "obsidian", chamfer := 7.0, pad := Vector2(10, 6), accent := Color(0.953, 0.945, 0.922, 0.42)) -> TechChrome.ChamferBox:
	var sb := TechChrome.ChamferBox.new()
	sb.chamfer_tr = chamfer
	sb.chamfer_bl = chamfer
	sb.pad_l = pad.x
	sb.pad_r = pad.x
	sb.pad_t = pad.y
	sb.pad_b = pad.y
	sb.border_width = 1.0
	sb.accent_width = 2.0
	sb.tick_color = Color(PAPER, 0.26)
	sb._sync_margins()
	match variant:
		"klein":
			sb.fill_color = KLEIN
			sb.border_color = Color(PAPER, 0.28)
			sb.accent_color = Color(PAPER, 0.88)
			sb.highlight_color = Color(PAPER, 0.34)
			sb.tick_color = Color(PAPER, 0.44)
		"klein_hover":
			sb.fill_color = Color("2442ff")
			sb.border_color = Color(PAPER, 0.62)
			sb.accent_color = PAPER
			sb.highlight_color = Color(PAPER, 0.48)
		"tab_on":
			sb.fill_color = Color("161e30")
			sb.border_color = Color(PAPER, 0.26)
			sb.accent_color = KLEIN
			sb.accent_width = 3.0
			sb.highlight_color = Color(PAPER, 0.16)
		"obsidian_hover":
			sb.fill_color = Color("182132")
			sb.border_color = Color(PAPER, 0.38)
			sb.accent_color = PAPER
			sb.highlight_color = Color(PAPER, 0.18)
		"obsidian_hdr":
			sb.fill_color = Color("0e1420")
			sb.border_color = Color(PAPER, 0.16)
			sb.accent_color = KLEIN
			sb.accent_width = 3.0
			sb.highlight_color = Color(PAPER, 0.10)
		"brass":
			sb.fill_color = Color("1b150c", 0.96)
			sb.border_color = Color(BRASS, 0.62)
			sb.accent_color = GOLD
			sb.highlight_color = Color(GOLD, 0.18)
			sb.tick_color = Color(GOLD, 0.44)
		"vermilion":
			sb.fill_color = Color("221015", 0.96)
			sb.border_color = Color(VERMILION, 0.50)
			sb.accent_color = VERMILION
			sb.highlight_color = Color(VERMILION, 0.16)
			sb.tick_color = Color(VERMILION, 0.38)
		"disabled":
			sb.fill_color = Color("0c1018", 0.88)
			sb.border_color = Color(PAPER, 0.10)
			sb.accent_color = Color(SUB, 0.32)
			sb.highlight_color = Color(PAPER, 0.05)
			sb.tick_color = Color(SUB, 0.20)
		_:
			sb.fill_color = Color("0d121c", 0.97)
			sb.border_color = Color(PAPER, 0.20)
			sb.accent_color = accent
			sb.highlight_color = Color(PAPER, 0.12)
	return sb

static func style_btn(btn: Button, variant := "obsidian", chamfer := 6.0, pad := Vector2(10, 6)) -> void:
	var hov := "klein_hover" if variant == "klein" else "obsidian_hover"
	var acc := KLEIN if variant == "tab_on" else Color(PAPER, 0.38)
	btn.add_theme_stylebox_override("normal", plate(variant, chamfer, pad, acc))
	btn.add_theme_stylebox_override("hover", plate(hov, chamfer, pad, PAPER))
	btn.add_theme_stylebox_override("pressed", plate("klein" if variant != "klein" else "obsidian", chamfer, pad, PAPER))
	btn.add_theme_stylebox_override("focus", plate(hov, chamfer, pad, PAPER))
	btn.add_theme_stylebox_override("disabled", plate("disabled", chamfer, pad))
	var fg := PAPER if variant != "brass" else Color("f0d394")
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", PAPER)
	btn.add_theme_color_override("font_pressed_color", PAPER)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("69758b"))

static func foil(c: Control) -> ColorRect:
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FOIL
	mat.set_shader_parameter("u_mode", 2.0)
	sheet.material = mat
	c.add_child(sheet)
	return sheet

static func shine(sheet: ColorRect, rect: Rect2, tier: int, travel: float) -> void:
	sheet.position = rect.position
	sheet.size = rect.size
	var mat := sheet.material as ShaderMaterial
	mat.set_shader_parameter("u_rarity", float(tier - 1))
	mat.set_shader_parameter("u_sweep", travel)
	mat.set_shader_parameter("u_rect_size", sheet.size)
	sheet.modulate.a = 0.62 * smoothstep(0.0, 0.12, travel) * (1.0 - smoothstep(0.88, 1.08, travel))

class Stamp extends Control:
	var result := {}
	var spec := {}
	var tier := 1
	var power := 0
	var tex: Texture2D
	var elapsed := 0.0
	var finale := false
	var reduced := false
	var sheet: ColorRect

	func _ready() -> void:
		sheet = StageClearBanner.foil(self)
		sheet.hide()
		set_process(false)

	func show_result(cr: Dictionary, modules: Dictionary, icons: Callable, quiet: bool) -> void:
		result = cr.duplicate(true)
		reduced = quiet
		finale = cr.get("endless_just_unlocked", false)
		var mid := int(cr.get("unlocked_module_id", 0))
		spec = modules.get(mid, {})
		tex = H.module_tex(mid) if mid > 0 else null
		if mid > 0 and tex == null and icons.is_valid():
			tex = icons.call(mid) as Texture2D
		tier = H.tier_of(mid, H.cached_stages()) if mid > 0 else 1
		power = H.power_rating(mid, spec, H.cached_stages())
		custom_minimum_size = Vector2(268, (164 if finale else 118) if mid > 0 else 40)
		elapsed = 0.0 if mid > 0 else 2.0
		if sheet:
			sheet.hide()
		set_process(mid > 0)
		queue_redraw()

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			set_process(false)
			return
		var prev := elapsed
		elapsed += dt
		# Leave the run-end sound its own attack.
		if prev < 0.32 and elapsed >= 0.32:
			AudioManager.play_sfx("sfx_upgrade", 1.08 if not finale else 0.93, -2.5, "hero")
		if finale and prev < 0.84 and elapsed >= 0.84:
			AudioManager.play_sfx("sfx_wave_clear", 0.94, -2.0, "hero")
		if not reduced:
			sheet.visible = elapsed > 0.31 and elapsed < 1.23
			if sheet.visible:
				StageClearBanner.shine(sheet, Rect2(2, 35, size.x - 4, 82), tier, (elapsed - 0.31) * 1.2)
			queue_redraw()
		if elapsed >= 1.75:
			set_process(false)

	func _draw() -> void:
		if result.is_empty():
			return
		var sid := int(result.get("stage_id", 0))
		var won := bool(result.get("stage_cleared", false))
		var is_endless := sid == 99
		var title := "S%02d    %s" % [sid, "通关" if won else "未通关"]
		if is_endless:
			title = "∞   深渊无尽    /    最高波次 W%02d" % int(result.get("endless_best_wave", 0))
		var bonus := int(result.get("first_clear_essence", 0))
		var col := StageClearBanner.GOLD if (finale or is_endless) else (StageClearBanner.ICE if won else StageClearBanner.VERMILION)
		var panel := StageClearBanner.plate("obsidian", 7.0, Vector2.ZERO, Color(col, 0.72))
		panel.accent_width = 0.0
		panel.border_color = Color(StageClearBanner.GOLD, 0.44) if (finale or is_endless) else Color(StageClearBanner.PAPER, 0.20)
		draw_style_box(panel, Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(1.0, 1.0, maxf(0.0, size.x - 9.0), 2.0), col)
		var mark := "∞" if is_endless else ("S%02d" % sid)
		if int(result.get("unlocked_module_id", 0)) <= 0:
			var m_col := Color(StageClearBanner.GOLD if is_endless else StageClearBanner.PAPER, 0.075 if is_endless else 0.05)
			StageClearBanner.ink(self, mark, Vector2(0, 34), 34 if is_endless else 28, m_col, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0)
			StageClearBanner.ticks(self, Rect2(Vector2.ZERO, size), Color(col, 0.30), 7.0, 3.0)
			StageClearBanner.ink(self, title, Vector2(14, 25), 14, col)
			if is_endless:
				return
			var n0 := int(result.get("stars_earned", 0)) if won else 0
			StageClearBanner.ink(self, StageClearBanner.stars_text(n0), Vector2(108, 25), 14, StageClearBanner.GOLD if n0 else StageClearBanner.SUB)
			if bonus > 0:
				StageClearBanner.ink(self, "首通 +%d 灵髓" % bonus, Vector2(0, 25), 12, StageClearBanner.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14.0)
			return
		StageClearBanner.ink(self, title, Vector2(14, 24), 14, col)
		var n := int(result.get("stars_earned", 0)) if won else 0
		StageClearBanner.ink(self, StageClearBanner.stars_text(n), Vector2(108, 24), 14, StageClearBanner.GOLD if n else StageClearBanner.SUB)
		if bonus > 0:
			StageClearBanner.ink(self, "首通 +%d 灵髓" % bonus, Vector2(0, 24), 12, StageClearBanner.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14.0)
		draw_line(Vector2(2.0, 34.0), Vector2(size.x - 2.0, 34.0), Color(StageClearBanner.PAPER, 0.16), 1.0)
		var t := 2.0 if reduced else elapsed
		var style := H.tier_meta(tier)
		var accent: Color = StageClearBanner.GOLD if tier == 3 else (style.col as Color)
		var idplate := Rect2(2, 35, size.x - 4, 82)
		var base_fill := Color("0d121c").lerp(style.bg as Color, 0.36)
		draw_rect(idplate, base_fill)
		draw_texture_rect(TechChrome.TEX_TITANIUM, idplate, false, Color(accent, 0.085))
		draw_rect(Rect2(idplate.position, Vector2(2.0, idplate.size.y)), accent)
		var wm_col := Color(StageClearBanner.GOLD if finale else StageClearBanner.PAPER, 0.062)
		StageClearBanner.ink(self, mark, Vector2(0, 108), 66, wm_col, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14.0)
		StageClearBanner.ticks(self, idplate, Color(StageClearBanner.PAPER, 0.24), 2.0, 3.0)
		var hero := Vector2(48, 76)
		var progress := clampf((t - 0.12) * 2.02, 0.0, 1.0)
		var scale_up := 1.0 + 2.65 * pow(progress - 1.0, 3.0) + 1.65 * pow(progress - 1.0, 2.0)
		var wave := smoothstep(0.12, 1.03, t)
		var rad := 22.0 + 78.0 * wave
		var flare := StageClearBanner.GOLD if tier == 3 else StageClearBanner.KLEIN
		HomeLandmark.draw_mist(self, Rect2(hero - Vector2(rad, 40), Vector2(rad * 2.0, 80.0)), 0.14 + 0.34 * sin(PI * wave), flare)
		StageClearBanner.model(self, tex, hero, 71.0 * (0.72 + 0.28 * scale_up), accent)
		if t > 0.22 and t < 1.02:
			var frame := clampi(int((t - 0.22) * 30.0), 0, 23)
			var src := Rect2((frame % 6) * 132 + 2, floori(frame / 6.0) * 132 + 2, 128, 128)
			draw_texture_rect_region(TechChrome.AE_BEACON_TEX, Rect2(hero - Vector2(49, 49), Vector2(98, 98)), src, Color(accent, 0.72))
		StageClearBanner.ink(self, "新武器    /    " + str(style.label), Vector2(95, 55), 11, accent)
		StageClearBanner.ink(self, str(spec.get("name", "新武装")), Vector2(94, 79), 18, StageClearBanner.PAPER)
		StageClearBanner.ink(self, "战力  %d" % power, Vector2(95, 102), 11, accent)
		StageClearBanner.gauge(self, Vector2(156, 101), size.x - 172.0, power, accent)
		if size.x >= 386:
			StageClearBanner.ink(self, M8.format_weapon_stats(spec, true), Vector2(0, 77), 11, StageClearBanner.SUB, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 15.0)
		if not finale:
			return
		var box := Rect2(2, 118, size.x - 4, 44)
		draw_rect(box, Color("19120a"))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 12.0)), Color(StageClearBanner.GOLD, 0.06))
		draw_rect(box, Color(StageClearBanner.GOLD, 0.62), false, 1.0)
		draw_rect(box.grow(-3.0), Color(StageClearBanner.BRASS, 0.24), false, 1.0)
		StageClearBanner.ticks(self, box, Color(StageClearBanner.GOLD, 0.65), 2.0, 3.0)
		var pop := smoothstep(0.58, 0.90, t)
		HomeLandmark.draw_mist(self, box, 0.10 + 0.22 * sin(PI * pop), StageClearBanner.GOLD)
		var offset := maxf(0.0, (size.x - 285.0) * 0.5)
		var enamel := Vector2(offset + 32.0, 140.0)
		StageClearBanner.medal(self, 4, enamel, 48.0 * (0.76 + 0.24 * pop + 0.16 * sin(PI * pop)))
		if offset > 26.0:
			draw_line(Vector2(14.0, 140.0), Vector2(offset - 2.0, 140.0), Color(StageClearBanner.GOLD, 0.55), 1.0)
			draw_line(Vector2(size.x - offset + 2.0, 140.0), Vector2(size.x - 14.0, 140.0), Color(StageClearBanner.GOLD, 0.55), 1.0)
		StageClearBanner.ink(self, "16/16    →    ∞  深渊无尽已开启", Vector2(offset + 64.0, 145.0), 15 if size.x > 305.0 else 13, Color("f0d394"))

static func build() -> PanelContainer:
	var banner := PanelContainer.new()
	banner.name = "StageClearBanner"
	banner.hide()
	banner.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	banner.add_child(Stamp.new())
	return banner

static func render(banner: PanelContainer, cr: Dictionary, modules: Dictionary, icons := Callable(), reduced := false) -> void:
	if not banner:
		return
	banner.visible = int(cr.get("stage_id", 0)) != 0
	if banner.visible:
		(banner.get_child(0) as Stamp).show_result(cr, modules, icons, reduced)
