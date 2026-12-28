extends "res://ui/CampaignScroll.gd"
## Tier columns on desktop, stacked shelves on touch displays.
const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")
const LABELS := ["初始核心","进阶武装","终极重器"]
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
	for tier in [1,2,3]:
		var ids: Array[int] = []
		for key in modules:
			if H.tier_of(int(key),doc) == tier: ids.append(int(key))
		ids.sort_custom(func(a: int,b: int) -> bool: return H.power_rating(a,modules[a],doc) < H.power_rating(b,modules[b],doc))
		_groups[tier] = ids
		for id in ids:
			var spec: Dictionary = modules[id]
			var unlocked: bool = id in campaign.unlocked_modules
			var condition := H.unlock_stage_for(id,doc)
			var btn := Button.new()
			btn.name = "Module%d" % id
			btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			btn.mouse_filter = MOUSE_FILTER_PASS
			btn.accessibility_name = str(spec.name)
			for style in ["normal","focus","pressed","hover","hover_pressed"]:
				btn.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			btn.mouse_entered.connect(func() -> void: _focus_card(id))
			btn.mouse_exited.connect(func() -> void:
				if _hovered == id: _focus_card(0))
			btn.focus_entered.connect(func() -> void: _focus_card(id))
			btn.pressed.connect(func() -> void:
				_selected = id
				AudioManager.play_ui_click()
				_focus_card(id))
			_shelf.add_child(btn)
			_entries[id] = {"btn":btn,"tier":tier,"name":spec.name,"open":unlocked,
				"score":H.power_rating(id,spec,doc),"role":B.ROLE_CN.get(spec.role,"武装"),"sid":condition,
				"stats":B.M8.format_weapon_stats(spec,false),"short":B.M8.format_weapon_stats(spec,true)}
			if not _selected and not unlocked: _selected = id
	if _selected == 0: _selected = int(_groups[3].back())
	scroll_vertical = 0
	arrange()
	_focus_card(0)

func _focus_card(id: int) -> void:
	if id != 0 and _hovered != id: AudioManager.play_ui_hover()
	_hovered = id
	_shelf.queue_redraw()
	_time = 0
	_sheet.hide()
	set_process(not _reduced)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var id := _hovered if _hovered else _selected
	if not _entries.has(id): return
	_time += delta
	var row: Dictionary = _entries[id]
	_sheet.visible = _time < .64
	if _sheet.visible:
		B.shine(_sheet,row.btn.get_rect(),row.tier,_time*1.7)
	else:
		set_process(false)

func arrange() -> void:
	if _entries.is_empty() or size.x < 50: return
	var desk := size.x >= 990 and size.y >= 545
	var cols := 3 if desk else (2 if size.x > 665 else 1)
	var gap := 12 if desk else 7
	var w := floorf((size.x-(0 if desk else 17)-gap*(cols-1))/cols)
	var h := floorf((size.y-42)/6.0) if desk else 86.0
	var y := 0.0
	var x := 0.0
	for tier in [1,2,3]:
		if desk: x = (w+gap)*(tier-1)
		_headers[tier] = Rect2(x,y,w if desk else size.x-17,34)
		var ids: Array = _groups[tier]
		for i in ids.size():
			var btn: Button = _entries[ids[i]].btn
			var col := 0 if desk else i%cols
			var line := i if desk else floori(i/float(cols))
			btn.position = Vector2(x+(w+gap)*col,y+41+line*h)
			btn.size = Vector2(w,h-7)
		if not desk: y += 52+ceilf(ids.size()/float(cols))*h
	_detail = Rect2(x,41+4*h,w,2*h-7) if desk else Rect2()
	_shelf.custom_minimum_size = Vector2(0,size.y-1 if desk else y)
	_shelf.queue_redraw()

func _paint() -> void:
	var c := _shelf
	for tier in _headers:
		var box: Rect2 = _headers[tier]
		var tm := H.tier_meta(tier)
		var ink: Color = tm.col
		var count := 0
		for k in _groups[tier]:
			if _entries[k].open: count += 1
		c.draw_rect(box,Color(ink,.22))
		c.draw_rect(Rect2(box.position,Vector2(5,34)),ink)
		B.ink(c,"%s    /    %s" % [tm.label,LABELS[tier-1]],box.position+Vector2(16,23),15,ink)
		B.ink(c,"%02d  /  %02d" % [count,_groups[tier].size()],box.position+Vector2(0,23),14,B.PAPER,HORIZONTAL_ALIGNMENT_RIGHT,box.size.x-12)
	for id in _entries:
		var row: Dictionary = _entries[id]
		var r: Rect2 = row.btn.get_rect()
		var tm := H.tier_meta(row.tier)
		var col: Color = tm.col
		var on: bool = id == _selected or id == _hovered
		var style := TechChrome.make_chamfer("dark",7,Vector2.ZERO,col)
		style.fill_color = Color(tm.bg).lightened(.073) if on else tm.bg
		style.border_color = col if on else Color(col,.30)
		style.border_width = 2 if on else 1
		c.draw_style_box(style,r)
		var p := r.position
		var side := minf(r.size.y-8,74)
		B.model(c,H.module_tex(id),p+Vector2(side*.56,r.size.y*.49),side,col,1.0 if row.open or on else .68)
		var x := side+11
		var w := r.size.x - x - 12
		var h := r.size.y
		B.ink(c,row.name,p+Vector2(x,h*.267),15,B.PAPER)
		var status := "已入库" if row.open else "通 S%02d 解锁" % row.sid
		B.ink(c,status,p+Vector2(0,h*.267),12,Color("82deca") if row.open else col,HORIZONTAL_ALIGNMENT_RIGHT,r.size.x-12)
		B.ink(c,"战力  %d" % row.score,p+Vector2(x,h*.555),12,col)
		B.gauge(c,p+Vector2(x+62,h*.545),w-62,row.score,col)
		var str_line := str(row.stats)
		if B.FONT.get_string_size(str_line,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x > w: str_line = str(row.short)
		B.ink(c,str_line,p+Vector2(x,h*.837),12,B.SUB)
	if _detail.has_area():
		var id := _hovered if _hovered else _selected
		var row: Dictionary = _entries[id]
		var tone: Color = H.tier_meta(row.tier).col
		var p := _detail.position
		c.draw_rect(_detail,B.INK)
		c.draw_texture_rect(TechChrome.TEX_TITANIUM,_detail,false,Color(tone,.155))
		var side := _detail.size.y*.72
		B.model(c,H.module_tex(id),p+Vector2(side*.57,_detail.size.y*.5),side,tone)
		var x := side+22
		B.ink(c,"选中档案    /    "+row.role,p+Vector2(x,.26*_detail.size.y),13,tone)
		B.ink(c,row.name,p+Vector2(x,.51*_detail.size.y),19,B.PAPER)
		B.ink(c,"初始配备" if row.sid==0 else "来源   S%02d  %s" % [row.sid,H.find_stage(H.cached_stages(),row.sid).name],p+Vector2(x,.74*_detail.size.y),13,B.SUB)
