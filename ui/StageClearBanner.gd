class_name StageClearBanner
extends RefCounted
## Compact chamfered Weapon Unlock Ceremony + 3-Star Banner for RUN_SUMMARY (M15)
## and shared weapon/chip widgets for StageSelectOverlay.

const H := preload("res://ui/StageHubWidget.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")

const GOLD_HI := Color("fff1be")
const GOLD := Color("d4982a")
const CYAN := Color("56d2ff")
const PAPER := Color("f4f1ea")
const SUB := Color("9fb0cf")
const RED := Color("d12638")
const TEAL := Color("189a84")
const ROLE_CN := {"TIER_0_SOURCE": "产源", "TIER_1_CATALYST": "催化", "TIER_1_REFINER": "精炼", "TIER_2_TURRET": "炮台"}


class PowerBar extends Control:
	var value := 0
	var bar_color := Color("56d2ff")

	func _init() -> void:
		custom_minimum_size = Vector2(88, 8)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_rating(v: int, col: Color) -> void:
		value = clampi(v, 0, 100)
		bar_color = col
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a0f1c", 0.92))
		draw_rect(Rect2(0.0, 0.0, maxf(2.0, size.x * float(value) / 100.0), size.y), bar_color)
		draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(bar_color, 0.42), false, 1.0)


static func make_lbl(txt: String, fsz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


static func chip(txt: String, col: Color) -> Label:
	var l := make_lbl(txt, 11, col)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0c1322", 0.92)
	sb.border_color = Color(col, 0.56)
	sb.set_border_width_all(1)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", sb)
	return l


static func weapon_card(mid: int, spec: Dictionary, stages_doc: Dictionary, is_unlocked: bool, stamp: String, hint_line: String = "") -> PanelContainer:
	var tier := H.tier_of(mid, stages_doc)
	var tm := H.tier_meta(tier)
	var pwr := H.power_rating(mid, spec, stages_doc)
	var col: Color = tm["col"]
	var pc := PanelContainer.new()
	var sb := TechChrome.make_chamfer("dark", 6.0, Vector2(9, 7), tm["border"])
	sb.fill_color = tm["bg"] if is_unlocked else Color("0d1220", 0.90)
	pc.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	pc.add_child(row)
	var tex_r := TextureRect.new()
	tex_r.custom_minimum_size = Vector2(48, 48)
	tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_r.texture = H.module_tex(mid)
	tex_r.modulate = Color.WHITE if is_unlocked else Color(0.55, 0.62, 0.74, 0.85)
	row.add_child(tex_r)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	row.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)
	var nm := make_lbl(str(spec.get("name", "武装 #%d" % mid)), 13, PAPER if is_unlocked else SUB)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	top.add_child(chip(str(ROLE_CN.get(str(spec.get("role", "")), "武装")), CYAN))
	top.add_child(chip(stamp, TEAL if is_unlocked else col))
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	prow.add_child(make_lbl("战力 %d/100" % pwr, 11, col))
	var pb := PowerBar.new()
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.set_rating(pwr, col)
	prow.add_child(pb)
	vb.add_child(prow)
	var stat := make_lbl(M8.format_weapon_stats(spec, false) + ((" · " + hint_line) if not hint_line.is_empty() else ""), 11, SUB)
	stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(stat)
	return pc


static func _stars_text(count: int) -> String:
	var s := ""
	for i in 3: s += "★" if i < count else "☆"
	return s


static func build() -> PanelContainer:
	var root := PanelContainer.new()
	root.name = "StageClearBanner"
	root.visible = false
	root.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(12, 9), CYAN))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	root.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	var title := make_lbl("", 15, PAPER); title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.heading(title, 15, 1); hdr.add_child(title)
	var stars := make_lbl("", 16, Color("f5c451")); stars.name = "Stars"; hdr.add_child(stars)
	var bonus := make_lbl("", 12, GOLD_HI); bonus.name = "Bonus"; bonus.visible = false
	bonus.add_theme_stylebox_override("normal", TechChrome.make_chamfer("amber", 4.0, Vector2(7, 2), GOLD))
	hdr.add_child(bonus)

	var unlock_card := PanelContainer.new(); unlock_card.name = "UnlockCard"; unlock_card.visible = false
	unlock_card.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 6.0, Vector2(9, 7), GOLD))
	vb.add_child(unlock_card)
	var u_row := HBoxContainer.new(); u_row.add_theme_constant_override("separation", 10); unlock_card.add_child(u_row)
	var icon := TextureRect.new(); icon.name = "WeaponIcon"
	icon.custom_minimum_size = Vector2(46, 46); icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; u_row.add_child(icon)
	var u_vb := VBoxContainer.new(); u_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_vb.add_theme_constant_override("separation", 3); u_row.add_child(u_vb)
	var u_top := HBoxContainer.new(); u_top.add_theme_constant_override("separation", 8); u_vb.add_child(u_top)
	var u_name := make_lbl("", 14, PAPER); u_name.name = "WeaponName"
	u_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; u_top.add_child(u_name)
	var u_tier := make_lbl("", 11, GOLD_HI); u_tier.name = "TierBadge"; u_top.add_child(u_tier)
	var p_row := HBoxContainer.new(); p_row.add_theme_constant_override("separation", 8); u_vb.add_child(p_row)
	var p_lbl := make_lbl("", 11, SUB); p_lbl.name = "PowerLabel"; p_row.add_child(p_lbl)
	var p_bar := PowerBar.new(); p_bar.name = "PowerBar"
	p_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p_row.add_child(p_bar)
	var u_stat := make_lbl("", 11, SUB); u_stat.name = "StatLine"
	u_stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; u_vb.add_child(u_stat)

	var ribbon := make_lbl("全武器 16/16 解封 · 深渊无尽模式已开启！", 13, GOLD_HI)
	ribbon.name = "EndlessRibbon"; ribbon.visible = false
	ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ribbon.add_theme_stylebox_override("normal", TechChrome.make_chamfer("amber", 6.0, Vector2(10, 5), Color("f5c451")))
	ThemeFactory.heading(ribbon, 13, 1); vb.add_child(ribbon)
	return root


static func render(banner: PanelContainer, cr: Dictionary, module_map: Dictionary, icon_fn: Callable = Callable()) -> void:
	if banner == null: return
	var sid := int(cr.get("stage_id", 0))
	if cr.is_empty() or sid == 0:
		banner.visible = false
		return
	banner.visible = true
	var title := banner.find_child("Title", true, false) as Label
	var stars_lbl := banner.find_child("Stars", true, false) as Label
	var bonus := banner.find_child("Bonus", true, false) as Label
	var unlock_card := banner.find_child("UnlockCard", true, false) as PanelContainer
	var ribbon := banner.find_child("EndlessRibbon", true, false) as Label
	if sid == 99:
		banner.add_theme_stylebox_override("panel", TechChrome.make_chamfer("amber", 8.0, Vector2(12, 9), Color("f5c451")))
		title.text = "∞ 深渊无尽 · 最高波次 W%02d" % int(cr.get("endless_best_wave", 0))
		title.add_theme_color_override("font_color", GOLD_HI)
		stars_lbl.visible = false; bonus.visible = false; unlock_card.visible = false; ribbon.visible = false
		return

	var cleared := bool(cr.get("stage_cleared", false))
	var stars := clampi(int(cr.get("stars_earned", 0)), 0, 3)
	var best_s := clampi(int(cr.get("best_stars", stars)), 0, 3)
	var fc_ess := int(cr.get("first_clear_essence", 0))
	var umid := int(cr.get("unlocked_module_id", 0))
	var endless_now := bool(cr.get("endless_just_unlocked", false))

	banner.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(12, 9), GOLD if endless_now else (CYAN if cleared else RED)))
	title.text = ("S%02d 通关" % sid) if cleared else ("S%02d 未通关" % sid)
	title.add_theme_color_override("font_color", PAPER if cleared else Color("ff808b"))
	stars_lbl.visible = true
	stars_lbl.text = _stars_text(stars if cleared else best_s)
	stars_lbl.add_theme_color_override("font_color", Color("f5c451") if (stars if cleared else best_s) > 0 else SUB)
	bonus.visible = cleared and fc_ess > 0
	if bonus.visible: bonus.text = "首通 +%d 灵髓" % fc_ess

	unlock_card.visible = umid > 0
	if umid > 0:
		var sdoc := H.cached_stages()
		var spec: Dictionary = module_map.get(umid, {}) as Dictionary
		var tm := H.tier_meta(H.tier_of(umid, sdoc))
		var pwr := H.power_rating(umid, spec, sdoc)
		var tcol: Color = tm["col"]
		var u_box := TechChrome.make_chamfer("dark", 6.0, Vector2(9, 7), tm["border"])
		u_box.fill_color = tm["bg"]; unlock_card.add_theme_stylebox_override("panel", u_box)
		var tex := H.module_tex(umid)
		if tex == null and icon_fn.is_valid(): tex = icon_fn.call(umid) as Texture2D
		(unlock_card.find_child("WeaponIcon", true, false) as TextureRect).texture = tex
		(unlock_card.find_child("WeaponName", true, false) as Label).text = "解锁新武器：【%s】" % str(spec.get("name", "新武装"))
		var wt := unlock_card.find_child("TierBadge", true, false) as Label
		wt.text = str(tm["label"]); wt.add_theme_color_override("font_color", tcol)
		(unlock_card.find_child("PowerLabel", true, false) as Label).text = "战力 %d/100" % pwr
		(unlock_card.find_child("PowerBar", true, false) as PowerBar).set_rating(pwr, tcol)
		(unlock_card.find_child("StatLine", true, false) as Label).text = M8.format_weapon_stats(spec, false)
	ribbon.visible = endless_now
