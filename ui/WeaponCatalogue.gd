extends "res://ui/CampaignScroll.gd"
## Editorial Obsidian weapon archive: 3 tier columns on desktop, stacked on mobile.
const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")

const OBSIDIAN := Color("0c111a")
const SLAB := Color("111724")
const SLAB_LOCKED := Color("0d121c")
const SLAB_HOVER := Color("182235")
const BONE := Color("f3f1eb")
const SLATE := Color("8792a6")
const SAGE := Color("93b7ad")
const FONT := ThemeFactory.TYPEFACE
const TIER_TITLES := ["I · 素印  STANDARD", "II · 紫曜  REFINED", "III · 曜金  APEX"]
const TIER_COLORS := [Color("b4bfd0"), Color("9f88d6"), Color("cfa354")]
const TIER_ROMAN := ["I", "II", "III"]

var _shelf := Control.new()
var _entries := {}
var _groups := {}
var _headers := {}
var _selected := 0
var _hovered := 0
var _detail := Rect2()
var _sheet: ColorRect
var _time := 0.0
var _reduced := false


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	super._ready()
	_shelf.mouse_filter = MOUSE_FILTER_PASS
	_shelf.size_flags_horizontal = SIZE_EXPAND_FILL
	_shelf.draw.connect(_paint)
	add_child(_shelf)
	_sheet = B.foil(_shelf)
	_sheet.hide()
	resized.connect(arrange)
	visibility_changed.connect(arrange)


func populate(modules: Dictionary, doc: Dictionary, campaign: Dictionary, reduced: bool) -> void:
	for row in _entries.values():
		row.btn.queue_free()
	_entries.clear()
	_hovered = 0
	_selected = 0
	_reduced = reduced
	for tier in [1, 2, 3]:
		var ids: Array[int] = []
		for key in modules:
			if H.tier_of(int(key), doc) == tier:
				ids.append(int(key))
		ids.sort_custom(func(a: int, b: int) -> bool:
			return H.power_rating(a, modules[a], doc) < H.power_rating(b, modules[b], doc))
		_groups[tier] = ids
		for id in ids:
			var spec: Dictionary = modules[id]
			var unlocked: bool = id in campaign.unlocked_modules
			var condition := H.unlock_stage_for(id, doc)
			var btn := Button.new()
			btn.name = "Module%d" % id
			btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			btn.mouse_filter = MOUSE_FILTER_PASS
			btn.accessibility_name = str(spec.name)
			for style in ["normal", "focus", "pressed", "hover", "hover_pressed"]:
				btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
			btn.mouse_entered.connect(func() -> void: _focus_card(id))
			btn.mouse_exited.connect(func() -> void:
				if _hovered == id:
					_focus_card(0))
			btn.focus_entered.connect(func() -> void: _focus_card(id))
			btn.pressed.connect(func() -> void:
				_selected = id
				AudioManager.play_ui_click()
				_focus_card(id))
			_shelf.add_child(btn)
			_entries[id] = {
				"btn": btn, "tier": tier, "name": spec.name, "open": unlocked,
				"score": H.power_rating(id, spec, doc),
				"role": B.ROLE_CN.get(spec.role, "武装"),
				"sid": condition,
				"stats": B.M8.format_weapon_stats(spec, false),
				"short": B.M8.format_weapon_stats(spec, true),
			}
			if _selected == 0 and not unlocked:
				_selected = id
	if _selected == 0:
		_selected = int(_groups[3].back())
	scroll_vertical = 0
	arrange()
	_focus_card(0)


func _focus_card(id: int) -> void:
	if id != 0 and _hovered != id:
		AudioManager.play_ui_hover()
	_hovered = id
	_shelf.queue_redraw()
	_time = 0.0
	_sheet.hide()
	set_process(not _reduced)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var id := _hovered if _hovered != 0 else _selected
	if not _entries.has(id):
		return
	_time += delta
	var row: Dictionary = _entries[id]
	_sheet.visible = _time < 0.64
	if _sheet.visible:
		B.shine(_sheet, row.btn.get_rect(), row.tier, _time * 1.7)
	else:
		set_process(false)


func arrange() -> void:
	if _entries.is_empty() or size.x < 50.0:
		return
	var desk := size.x >= 990.0 and size.y >= 545.0
	var cols := 3 if desk else (2 if size.x > 665.0 else 1)
	var gap := 14.0 if desk else 8.0
	var w := floorf((size.x - (0.0 if desk else 16.0) - gap * (cols - 1)) / float(cols))
	var h := floorf((size.y - 44.0) / 6.0) if desk else 84.0
	var y := 0.0
	var x := 0.0
	for tier in [1, 2, 3]:
		if desk:
			x = (w + gap) * float(tier - 1)
		_headers[tier] = Rect2(x, y, w if desk else size.x - 16.0, 36.0)
		var ids: Array = _groups[tier]
		for i in ids.size():
			var btn: Button = _entries[ids[i]].btn
			var col := 0 if desk else i % cols
			var line := i if desk else floori(i / float(cols))
			btn.position = Vector2(x + (w + gap) * col, y + 43.0 + line * h)
			btn.size = Vector2(w, h - 7.0)
		if not desk:
			y += 54.0 + ceilf(ids.size() / float(cols)) * h
	_detail = Rect2(x, 43.0 + 4.0 * h, w, 2.0 * h - 7.0) if desk else Rect2()
	_shelf.custom_minimum_size = Vector2(0, size.y - 1.0 if desk else y)
	_shelf.queue_redraw()


func _draw_cross(c: Control, p: Vector2, arm: float, col: Color) -> void:
	c.draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), col, 1.0)
	c.draw_line(p - Vector2(0, arm), p + Vector2(0, arm), col, 1.0)


func _draw_ticks(c: Control, at: Vector2, length: float, score: int, tone: Color) -> void:
	var count := 16
	var step := length / float(count)
	for i in count:
		var rx := at.x + i * step
		var bh := 5.0 if i % 4 == 0 else 3.5
		var seg := Rect2(rx, at.y - bh, maxf(1.5, step - 2.0), bh)
		c.draw_rect(seg, Color(BONE, 0.10))
		var fill := clampf((score - i * 6.25) / 6.25, 0.0, 1.0)
		if fill > 0.0:
			seg.size.x *= fill
			c.draw_rect(seg, tone.darkened(0.18).lerp(tone.lightened(0.12), float(i) / 15.0))


func _draw_hatch(c: Control, r: Rect2, col: Color) -> void:
	var step := 14.0
	var h := r.size.y
	var d := -h
	while d < r.size.x + h:
		var x0 := clampf(r.position.x + d, r.position.x, r.end.x)
		var x1 := clampf(r.position.x + d + h, r.position.x, r.end.x)
		var t0 := (x0 - (r.position.x + d)) / maxf(h, 1.0)
		var t1 := (x1 - (r.position.x + d)) / maxf(h, 1.0)
		var p0 := Vector2(x0, r.end.y - t0 * h)
		var p1 := Vector2(x1, r.end.y - t1 * h)
		if p0.distance_squared_to(p1) > 4.0:
			c.draw_line(p0, p1, col, 1.0)
		d += step


func _draw_model_clean(c: Control, tex: Texture2D, center: Vector2, side: float, opacity: float) -> void:
	if not tex:
		return
	var sz := tex.get_size() * side / maxf(tex.get_width(), tex.get_height())
	var r := Rect2(center - sz * 0.5, sz)
	c.draw_texture_rect(tex, Rect2(r.position + Vector2(0, 3), sz), false, Color(0, 0, 0, 0.50 * opacity))
	c.draw_texture_rect(tex, r, false, Color(1, 1, 1, opacity))


func _paint() -> void:
	var c := _shelf
	for tier in _headers:
		var box: Rect2 = _headers[tier]
		var ink: Color = TIER_COLORS[tier - 1]
		var total: int = _groups[tier].size()
		var count := 0
		for k in _groups[tier]:
			if _entries[k].open:
				count += 1
		c.draw_rect(box, Color("0e141f"))
		c.draw_rect(Rect2(box.position, Vector2(box.size.x, 2.0)), ink)
		c.draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.end.y), Color(BONE, 0.14), 1.0)
		# Giant low-opacity tier-total watermark behind the header band.
		var wm := "%02d" % total
		var wm_w := FONT.get_string_size(wm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		c.draw_string(FONT, Vector2(box.end.x - wm_w - 64.0, box.end.y - 3.0).round(), wm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(BONE, 0.068))
		B.ink(c, TIER_TITLES[tier - 1], box.position + Vector2(10.0, 23.0), 13, ink)
		B.ink(c, "%02d / %02d" % [count, total], box.position + Vector2(0, 23.0), 13, BONE, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 10.0)
	for id in _entries:
		var row: Dictionary = _entries[id]
		var r: Rect2 = row.btn.get_rect()
		var col: Color = TIER_COLORS[int(row.tier) - 1]
		var open: bool = bool(row.open)
		var on: bool = id == _selected or id == _hovered
		c.draw_rect(r, SLAB_HOVER if on else (SLAB if open else SLAB_LOCKED))
		if not open:
			_draw_hatch(c, r.grow(-1), Color(BONE, 0.042))
		c.draw_rect(r.grow(-0.5), Color(col, 0.68) if on else Color(BONE, 0.12), false, 1.0)
		c.draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), col if (open or on) else Color(col, 0.36))
		var p := r.position
		var side := minf(r.size.y - 12.0, 68.0)
		var tex := H.module_tex(id)
		_draw_model_clean(c, tex, p + Vector2(side * 0.56 + 6.0, r.size.y * 0.5), side, 1.0 if (open or on) else 0.48)
		var x := side + 18.0
		var w := r.size.x - x - 12.0
		var h := r.size.y
		B.ink(c, str(row.name), p + Vector2(x, h * 0.28), 15, BONE if (open or on) else Color(BONE, 0.72))
		var status := "已入库" if open else "S%02d" % int(row.sid)
		B.ink(c, status, p + Vector2(0, h * 0.28), 11, SAGE if open else Color(col, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12.0)
		B.ink(c, "战力 %d" % int(row.score), p + Vector2(x, h * 0.56), 11, col if open else SLATE)
		_draw_ticks(c, p + Vector2(x + 56.0, h * 0.55), maxf(30.0, w - 56.0), int(row.score), col)
		var str_line := str(row.stats)
		if FONT.get_string_size(str_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > w:
			str_line = str(row.short)
		B.ink(c, str_line, p + Vector2(x, h * 0.83), 11, SLATE)
	if _detail.has_area():
		_paint_pedestal(c)


func _paint_pedestal(c: Control) -> void:
	var id := _hovered if _hovered != 0 else _selected
	var row: Dictionary = _entries[id]
	var tier := int(row.tier)
	var tone: Color = TIER_COLORS[tier - 1]
	var p := _detail.position
	var h := _detail.size.y
	c.draw_rect(_detail, OBSIDIAN)
	c.draw_texture_rect(TechChrome.TEX_TITANIUM, _detail, false, Color(1, 1, 1, 0.042))
	c.draw_rect(_detail.grow(-0.5), Color(BONE, 0.18), false, 1.0)
	c.draw_rect(Rect2(p, Vector2(_detail.size.x, 2.0)), tone)
	for cx in [p.x, _detail.end.x]:
		for cy in [p.y, _detail.end.y]:
			_draw_cross(c, Vector2(cx, cy), 4.5, Color(BONE, 0.40))
	# Faint giant Roman tier watermark behind the specimen metadata.
	var wm := str(TIER_ROMAN[tier - 1])
	var wm_w := FONT.get_string_size(wm, HORIZONTAL_ALIGNMENT_LEFT, -1, 108).x
	c.draw_string(FONT, Vector2(_detail.end.x - wm_w - 14.0, _detail.end.y - 16.0).round(), wm, HORIZONTAL_ALIGNMENT_LEFT, -1, 108, Color(BONE, 0.048))
	# Concentric blueprint reticle centered behind the 3D Blender weapon.
	var side := minf(h * 0.64, _detail.size.x * 0.30)
	var center := p + Vector2(side * 0.66 + 10.0, h * 0.50)
	c.draw_arc(center, side * 0.48, 0.0, TAU, 48, Color(tone, 0.24), 1.0, true)
	c.draw_arc(center, side * 0.60, 0.0, TAU, 48, Color(BONE, 0.09), 1.0, true)
	c.draw_line(center - Vector2(side * 0.64, 0), center + Vector2(side * 0.64, 0), Color(BONE, 0.09), 1.0)
	c.draw_line(center - Vector2(0, side * 0.64), center + Vector2(0, side * 0.64), Color(BONE, 0.09), 1.0)
	_draw_model_clean(c, H.module_tex(id), center, side * 0.90, 1.0)
	var tx := center.x + side * 0.64 + 16.0
	var tw := _detail.end.x - tx - 14.0
	B.ink(c, "SPECIMEN  //  %s" % str(row.role), Vector2(tx, p.y + h * 0.24), 11, tone)
	B.ink(c, str(row.name), Vector2(tx, p.y + h * 0.45), 20, BONE)
	var origin := "初始配备" if int(row.sid) == 0 else "获取  S%02d %s" % [int(row.sid), str(H.find_stage(H.cached_stages(), int(row.sid)).name)]
	B.ink(c, origin, Vector2(tx, p.y + h * 0.62), 12, SLATE)
	var stat_s := str(row.stats)
	if FONT.get_string_size(stat_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > tw:
		stat_s = str(row.short)
	B.ink(c, stat_s, Vector2(tx, p.y + h * 0.76), 11, Color(BONE, 0.72))
	B.ink(c, "战力 %d" % int(row.score), Vector2(tx, p.y + h * 0.90), 11, tone)
	_draw_ticks(c, Vector2(tx + 54.0, p.y + h * 0.89), maxf(30.0, tw - 54.0), int(row.score), tone)
