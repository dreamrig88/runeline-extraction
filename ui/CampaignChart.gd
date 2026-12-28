extends Control
## Etched sonar plate. The hit boxes, tracers and labels use the same waypoints.
signal picked(sid: int)

const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")
const RELIEF := preload("res://assets/art/bathymetry.png")
const SKY := Color("69eaff")
const FOG := Color("adbed5")
const GOLD := Color("ffcf73")
const WHITE := Color("f3f7ff")
const NIGHT := Color("081323")
const FONT := ThemeFactory.TYPEFACE
const PATH := [
	Vector2(.106,.302), Vector2(.292,.230), Vector2(.485,.262), Vector2(.668,.335), Vector2(.862,.275),
	Vector2(.890,.581), Vector2(.702,.642), Vector2(.507,.553), Vector2(.314,.525), Vector2(.141,.620),
	Vector2(.52,.861)
]
var buttons := {}
var _curves: Array[PackedVector2Array] = []
var _names := {}
var _campaign := {}
var _states := {}
var _selected := 1
var _clock := 0.0
var _motion := true
var _radius := 0.0

func _ready() -> void:
	clip_contents = true
	resized.connect(arrange)
	for sid in range(1, 12):
		var id := 99 if sid == 11 else sid
		var btn := Button.new()
		btn.name = "Waypoint%d" % id
		btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		btn.pressed.connect(func() -> void: AudioManager.play_ui_click(); picked.emit(id))
		btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover(); queue_redraw())
		btn.mouse_exited.connect(queue_redraw)
		btn.focus_entered.connect(queue_redraw)
		btn.focus_exited.connect(queue_redraw)
		add_child(btn)
		buttons[id] = btn
	arrange()

func show_route(stages: Dictionary, campaign: Dictionary, selected: int, reduced: bool) -> void:
	_campaign = campaign
	_selected = selected
	_motion = not reduced
	_clock = 0.0
	set_process(_motion)
	for sid in buttons:
		var st := H.find_stage(stages, sid)
		var done: bool = sid in campaign.cleared_stages
		var ready_now: bool = sid == 1 or (sid - 1) in campaign.cleared_stages
		var boss := bool(st.get("boss_stage", false))
		_names[sid] = str(st.name)
		_states[sid] = [done, ready_now, boss]
		if sid == 99: ready_now = campaign.endless_unlocked
		buttons[sid].accessibility_name = ("" if sid == 99 else "S%02d " % sid) + str(st.name)
		buttons[sid].tooltip_text = str(st.name) + (" · 已通关" if done else (" · 可出击" if ready_now else " · 未解锁"))
	arrange()

func _process(dt: float) -> void:
	if is_visible_in_tree():
		_clock += dt
		queue_redraw()

func _point(i: int) -> Vector2:
	return (PATH[i] * size).round()

func arrange() -> void:
	if buttons.size() < 11 or size.x < 1: return
	_radius = minf(size.x * .071, size.y * .090)
	var hit := maxf(42, _radius * 1.77)
	_curves.clear()
	for i in 11:
		var btn: Button = buttons[i+1 if i < 10 else 99]
		btn.size = Vector2(hit, hit) if i < 10 else _gate_size()
		btn.position = (_point(i) - btn.size * .5).round()
		if i == 10: break
		var a := _point(i)
		var b := _point(i + 1)
		var dx := (b.x - a.x) * .48
		var handle := Vector2(dx, 0)
		var h1 := a + handle
		var h2 := b - handle
		if i == 4:
			h1 = a + Vector2(size.x * .121, size.y * .06)
			h2 = b + Vector2(size.x * .066, -size.y * .05)
		if i == 9:
			h1 = a + Vector2(-size.x * .155, size.y * .18)
			h2 = Vector2(size.x*.11,b.y)
		var pts := PackedVector2Array()
		for j in 33: pts.append(a.bezier_interpolate(h1, h2, b, float(j)/32))
		_curves.append(pts)
	queue_redraw()

func _gate_size() -> Vector2:
	return Vector2(clampf(size.x * .51, 204, 318), clampf(size.y * .142, 48, 82))

func _text(s: String, pos: Vector2, px: int, ink: Color, centered := true) -> void:
	var p := pos.round()
	if centered:
		p.x -= roundf(FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2)
	draw_string_outline(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(NIGHT,.88))
	draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

func _draw() -> void:
	if _campaign.is_empty() or _curves.size() != 10: return
	var large := size.y >= 440 and size.x > 540
	var bounds := Rect2(Vector2.ZERO, size)
	draw_texture_rect(RELIEF, bounds, false, Color(.44,.62,.78))
	draw_rect(bounds, Color("08152a",.48))
	var spacing := size.x / 12
	for j in 12:
		draw_line(Vector2(j*spacing,0), Vector2(j*spacing,size.y), Color(SKY,.067))
	for j in int(size.y / spacing)+1:
		draw_line(Vector2(0,j*spacing), Vector2(size.x,j*spacing), Color(SKY,.067))
	var margin := 20 if large else 12
	var key_y := 33 if large else 20
	_text("深渊航线    /    01 — 10" if large else "深渊航线", Vector2(margin,key_y), 15 if large else 12, WHITE,false)
	_text("已通关",Vector2(size.x-margin-155,key_y),12, Color("92bcff"))
	_text("推荐",Vector2(size.x-margin-97,key_y),12, SKY)
	_text("首领",Vector2(size.x-margin-53,key_y),12, Color("ff8182"))
	_text("锁定",Vector2(size.x-margin-12,key_y),12, FOG)
	for i in 10: _conduit(i)
	for sid in range(1,11): _station(sid, large)
	_gate(large)
	if large:
		_text("N   ↑",Vector2(margin,size.y-margin),13,FOG,false)
		_text("BATHYMETRY    /    01",Vector2(size.x-96,size.y-margin),11,FOG)
	draw_rect(bounds.grow(-.5),Color("739bc3",.65),false,1)
	for sign_x in [0,1]:
		for sign_y in [0,1]:
			var p := size * Vector2(sign_x, sign_y)
			draw_line(p,p+Vector2(12-24*sign_x,0),SKY,3)
			draw_line(p,p+Vector2(0,12-24*sign_y),SKY,3)

func _conduit(i: int) -> void:
	var pts := _curves[i]
	var active: bool = _states[i+1][0]
	var tone := GOLD if i == 9 else SKY
	draw_polyline(pts,Color(NIGHT,.86),8,true)
	if active:
		draw_polyline(pts,Color("b78032") if i == 9 else Color("164aff"),5,true)
		draw_polyline(pts,tone,1.9,true)
		if _motion:
			var head := fposmod(_clock*.72 - i*.23,1)*32
			for j in 5:
				var index := int(head) - j
				if index >= 0:
					draw_line(pts[index],pts[index+1],Color(WHITE,1.0-.19*j),3,true)
	else:
		draw_polyline(pts,Color("526783"),3.0,true)
		for j in range(0,32,4): draw_line(pts[j],pts[j+2],FOG,1.25,true)

func _station(sid: int, large: bool) -> void:
	var b: Button = buttons[sid]
	var done: bool = _states[sid][0]
	var unlocked: bool = _states[sid][1]
	var boss: bool = _states[sid][2]
	var current := unlocked and not done
	var hovered := b.is_hovered() or b.has_focus()
	var selected := sid == _selected
	var p := _point(sid-1)
	var r := _radius * (1.07 if current or boss else (.79 if not unlocked else .88))
	if _motion and hovered: r *= 1.055
	var art := (3 if unlocked else 5) if boss else (0 if done else (1 if unlocked else 2))
	var color := GOLD if selected else SKY
	if selected or current or hovered:
		var pulse := .5+.5*sin(_clock*3)
		HomeLandmark.draw_mist(self,Rect2(p-Vector2.ONE*r*1.65,Vector2.ONE*r*3.3),.23+.12*pulse,color)
		for n in 4:
			var t := n * PI*.5 + _clock*.43
			draw_arc(p,r*(1.02+.068*pulse),t,t+.8,18,color,2.1 if selected else 1.2,true)
	B.medal(self,art,p,2*r,Color.WHITE if unlocked else Color("bccbdf"))
	var px := clampi(roundi(r*.4),11,19)
	if unlocked or boss:
		_text("%02d" % sid,p+Vector2(0,px*.36),px,WHITE)
	var caption := "S%02d" % sid
	if large: caption += "  " + str(_names[sid])
	var y := p.y + _radius * 1.04 + (13 if large else 9)
	if sid == 10 and large: p.x += 16
	if not large and done: caption = ""
	if caption != "":
		_text(caption,Vector2(p.x,y),13 if large else 11, GOLD if selected else (WHITE if unlocked else FOG))
	if done:
		var score := int(_campaign.stage_stars.get(str(sid),0))
		_text(B.stars_text(score), Vector2(p.x, y + (17 if large else 0)), 14 if large else 11,GOLD)
	if boss:
		_text("BOSS",p-Vector2(0,r*1.08+3),12 if large else 10,Color("ff8583"))
	if selected:
		var top := p - Vector2(0,r*1.14 + (18 if boss else 3))
		draw_colored_polygon(PackedVector2Array([top,top+Vector2(-5,-7),top+Vector2(5,-7)]),GOLD)

func _gate(large: bool) -> void:
	var b: Button = buttons[99]
	var box := b.get_rect()
	var gold: bool = _campaign.endless_unlocked
	var accent := GOLD if gold else FOG
	var active := _selected == 99 or b.is_hovered() or b.has_focus()
	var trim := GOLD if active else accent
	var s := TechChrome.make_chamfer("amber" if gold else "dark",8,Vector2.ZERO,trim)
	s.border_color = Color(trim,1 if active else .56)
	s.border_width = 2 if active else 1
	draw_style_box(s,box)
	var h := box.size.y
	var p := box.position + Vector2(h*.6,h*.5)
	if gold:
		HomeLandmark.draw_mist(self,box.grow(9),.14+.055*sin(_clock*3),GOLD)
	B.medal(self,4,p,h,Color.WHITE if gold else Color(.44,.56,.72))
	var x := p.x+h*.56
	_text("深渊无尽",Vector2(x,p.y-2),18 if large else 14,WHITE if not gold else GOLD,false)
	var count := int(_campaign.unlocked_module_count)
	var msg := "最高纪录  W%02d" % int(_campaign.endless_best_wave) if gold else "武器解锁   %d / 16" % count
	_text(msg,Vector2(x,p.y+(20 if large else 14)),13 if large else 11,accent,false)
	for j in 16:
		var pos := box.position + Vector2(8+j*((box.size.x-16)/16.0),h-4)
		draw_line(pos,pos+Vector2((box.size.x-16)/16.0-2,0),accent if j<count else Color("384865"),2)
