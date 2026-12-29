extends Control
## Swiss-blueprint bathymetric relief plate with editorial obsidian waypoints.
signal picked(sid: int)

const H := preload("res://ui/StageHubWidget.gd")
const B := preload("res://ui/StageClearBanner.gd")
const RELIEF := preload("res://assets/art/bathymetry.png")

const OBSIDIAN := Color("0b0f17")
const BONE := Color("f3f1eb")
const SLATE := Color("8792a6")
const KLEIN := Color("2948ff")
const BRASS := Color("cfa354")
const BRASS_HI := Color("f0d394")
const VERMILION := Color("cf2e3b")
const VERMILION_HI := Color("e65863")
const FONT := ThemeFactory.TYPEFACE
const COL_LABELS := ["A", "B", "C", "D", "E", "F"]
const PATH := [
	Vector2(.132, .272), Vector2(.312, .222), Vector2(.500, .248), Vector2(.684, .288), Vector2(.858, .272),
	Vector2(.864, .548), Vector2(.688, .606), Vector2(.500, .526), Vector2(.314, .504), Vector2(.138, .572),
	Vector2(.500, .865)
]

const RELIEF_SHADER := """
shader_type canvas_item;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float contour = pow(clamp(lum * 1.18, 0.0001, 1.0), 1.38);
	vec2 d = UV - vec2(0.5);
	float vig = 1.0 - smoothstep(0.26, 0.86, dot(d, d) * 1.72);
	vec3 dark_col = vec3(0.032, 0.044, 0.068);
	vec3 silver_col = vec3(0.365, 0.415, 0.495);
	vec3 base = mix(dark_col, silver_col, contour * (0.52 + 0.48 * vig));
	base *= mix(0.48, 1.0, vig);
	COLOR = vec4(base, 1.0);
}
"""

var buttons := {}
var _plate := TextureRect.new()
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
	_plate.texture = RELIEF
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.show_behind_parent = true
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var sh := Shader.new()
	sh.code = RELIEF_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_plate.material = mat
	add_child(_plate)
	_plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(arrange)
	for sid in range(1, 12):
		var id := 99 if sid == 11 else sid
		var btn := Button.new()
		btn.name = "Waypoint%d" % id
		btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			picked.emit(id))
		btn.mouse_entered.connect(func() -> void:
			AudioManager.play_ui_hover()
			queue_redraw())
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
		if sid == 99:
			ready_now = bool(campaign.endless_unlocked)
		buttons[sid].accessibility_name = ("" if sid == 99 else "S%02d " % sid) + str(st.name)
		buttons[sid].tooltip_text = str(st.name) + (" · 已通关" if done else (" · 可出击" if ready_now else " · 未解锁"))
	arrange()


func _process(dt: float) -> void:
	if is_visible_in_tree():
		_clock += dt
		queue_redraw()


func _point(i: int) -> Vector2:
	return (PATH[i] * size).round()


func _gate_size() -> Vector2:
	return Vector2(clampf(size.x * 0.62, 224.0, 412.0), clampf(size.y * 0.125, 46.0, 72.0))


func arrange() -> void:
	if buttons.size() < 11 or size.x < 1.0:
		return
	_radius = minf(size.x * 0.064, size.y * 0.080)
	var hit := maxf(42.0, _radius * 1.78)
	var gsize := _gate_size()
	_curves.clear()
	for i in 11:
		var btn: Button = buttons[i + 1 if i < 10 else 99]
		btn.size = Vector2(hit, hit) if i < 10 else gsize
		btn.position = (_point(i) - btn.size * 0.5).round()
		if i == 10:
			break
		var a := _point(i)
		var b := _point(i + 1)
		var dx := (b.x - a.x) * 0.46
		var h1 := a + Vector2(dx, 0)
		var h2 := b - Vector2(dx, 0)
		if i == 4:
			h1 = a + Vector2(size.x * 0.105, size.y * 0.055)
			h2 = b + Vector2(size.x * 0.072, -size.y * 0.055)
		if i == 9:
			var dock_left := b.x - gsize.x * 0.5
			h1 = a + Vector2(-size.x * 0.075, size.y * 0.22)
			h2 = Vector2(dock_left - clampf(size.x * 0.075, 22.0, 56.0), b.y)
			b = Vector2(dock_left, b.y)
		var pts := PackedVector2Array()
		for j in 33:
			pts.append(a.bezier_interpolate(h1, h2, b, float(j) / 32.0))
		_curves.append(pts)
	queue_redraw()


func _text(s: String, pos: Vector2, px: int, ink: Color, centered := true) -> void:
	var p := pos.round()
	if centered:
		p.x -= roundf(FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5)
	draw_string_outline(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color(OBSIDIAN, 0.90))
	draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw_cross(p: Vector2, arm: float, col: Color) -> void:
	draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), col, 1.0)
	draw_line(p - Vector2(0, arm), p + Vector2(0, arm), col, 1.0)


func _draw() -> void:
	if _campaign.is_empty() or _curves.size() != 10:
		return
	var large := size.y >= 440.0 and size.x > 540.0
	var bounds := Rect2(Vector2.ZERO, size)
	# Subtle Swiss blueprint grid (6x6) + edge coordinate index rails.
	for j in range(1, 6):
		var gx := roundf(size.x * float(j) / 6.0)
		var gy := roundf(size.y * float(j) / 6.0)
		draw_line(Vector2(gx, 0), Vector2(gx, size.y), Color(BONE, 0.055), 1.0)
		draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(BONE, 0.055), 1.0)
	if large:
		for j in 6:
			var cx := size.x * (float(j) + 0.5) / 6.0
			_text(COL_LABELS[j], Vector2(cx, 13.0), 9, Color(SLATE, 0.45))
			var ry := size.y * (float(j) + 0.5) / 6.0
			_text("%02d" % (j + 1), Vector2(10.0, ry + 3.0), 9, Color(SLATE, 0.42), false)
	else:
		for j in range(1, 6):
			var tx := roundf(size.x * float(j) / 6.0)
			draw_line(Vector2(tx, 0), Vector2(tx, 4.0), Color(BONE, 0.22), 1.0)
			draw_line(Vector2(tx, size.y - 4.0), Vector2(tx, size.y), Color(BONE, 0.22), 1.0)
	# Giant low-opacity blueprint watermark behind the trench valley.
	var wm_px := clampi(roundi(size.x * 0.23), 72, 164)
	var wm_sz := FONT.get_string_size("DEPTH", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_px)
	draw_string(FONT, Vector2(size.x * 0.5 - wm_sz.x * 0.5, size.y * 0.41 + wm_px * 0.30).round(), "DEPTH", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_px, Color(BONE, 0.042))
	# Clean top editorial legend bar.
	var margin := 20.0 if large else 12.0
	var key_y := 34.0 if large else 17.0
	_text("深渊航线  /  01 — 10" if large else "深渊航线  01—10", Vector2(margin, key_y), 13 if large else 11, BONE, false)
	var items := [["锁定", SLATE], ["首领", VERMILION_HI], ["推荐", KLEIN], ["已通关", BONE]]
	var rx := size.x - margin
	for entry in items:
		var lbl := str(entry[0])
		var col: Color = entry[1]
		var tw := FONT.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if not large else 11).x
		_text(lbl, Vector2(rx - tw, key_y), 10 if not large else 11, Color(SLATE if lbl == "锁定" else BONE, 0.85), false)
		draw_rect(Rect2(rx - tw - 9.0, key_y - 6.5, 5.0, 5.0), col)
		rx -= tw + (24.0 if large else 16.0)
	for i in 10:
		_conduit(i)
	for sid in range(1, 11):
		_station(sid, large)
	_gate(large)
	if large:
		_text("N ↑", Vector2(margin, size.y - 12.0), 10, Color(SLATE, 0.62), false)
		_text("BATHYMETRY // 01", Vector2(size.x - margin - 52.0, size.y - 12.0), 10, Color(SLATE, 0.56))
	draw_rect(bounds.grow(-0.5), Color(BONE, 0.16), false, 1.0)
	for sx in [0.0, size.x]:
		for sy in [0.0, size.y]:
			_draw_cross(Vector2(sx, sy), 5.0, Color(BONE, 0.36))


func _conduit(i: int) -> void:
	var pts := _curves[i]
	var active: bool = bool(_states[i + 1][0])
	var gold_seg := i == 9
	draw_polyline(pts, Color("06090f", 0.90), 5.5, true)
	if active:
		draw_polyline(pts, BRASS if gold_seg else KLEIN, 2.3, true)
		draw_polyline(pts, BRASS_HI if gold_seg else Color(BONE, 0.78), 1.0, true)
		if _motion:
			var head := fposmod(_clock * 0.55 - i * 0.21, 1.0) * 32.0
			for j in 5:
				var idx := int(head) - j
				if idx >= 0 and idx < 32:
					draw_line(pts[idx], pts[idx + 1], Color(BRASS_HI if gold_seg else BONE, 0.95 - 0.19 * j), 2.2 - 0.28 * j, true)
			var hi := clampi(int(head), 0, 32)
			draw_circle(pts[hi], 2.5, BRASS_HI if gold_seg else BONE)
	else:
		for j in range(0, 32, 4):
			draw_line(pts[j], pts[mini(j + 2, 32)], Color(SLATE, 0.44), 1.15, true)


func _draw_reticle_diamond(p: Vector2, half: float, col: Color, angle: float, width: float) -> void:
	var dirs := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var corners := PackedVector2Array()
	for d in dirs:
		corners.append(p + d.rotated(angle) * half)
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		draw_line(a, a.lerp(b, 0.24), col, width, true)
		draw_line(b, b.lerp(a, 0.24), col, width, true)


func _station(sid: int, large: bool) -> void:
	var b: Button = buttons[sid]
	var done: bool = bool(_states[sid][0])
	var unlocked: bool = bool(_states[sid][1])
	var boss: bool = bool(_states[sid][2])
	var current := unlocked and not done
	var hovered := b.is_hovered() or b.has_focus()
	var selected := sid == _selected
	var p := _point(sid - 1)
	var r := _radius * (1.05 if current or boss else (0.78 if not unlocked else 0.88))
	if _motion and hovered:
		r *= 1.05
	var art := (3 if unlocked else 5) if boss else (0 if done else (1 if unlocked else 2))
	var accent := BRASS_HI if selected else (VERMILION_HI if boss and unlocked else (Color(BONE, 0.72) if current else SLATE))
	if selected:
		var spin := _clock * 0.28 if _motion else 0.0
		_draw_reticle_diamond(p, r * 1.18, accent, spin, 1.35)
		for n in 4:
			var dir := Vector2(1, 0).rotated(n * PI * 0.5)
			draw_line(p + dir * (r * 1.04), p + dir * (r * 1.16), Color(accent, 0.78), 1.0, true)
	elif current or hovered:
		var spin := _clock * 0.32 if _motion else 0.0
		for n in 4:
			var a := n * PI * 0.5 + spin
			draw_arc(p, r * 1.08, a, a + 0.62, 12, Color(BONE, 0.68 if hovered else 0.45), 1.0, true)
	var medal_tint := Color("f6efe4") if boss and unlocked else (Color("e3e7f0") if unlocked else Color("98a4b8"))
	B.medal(self, art, p, 2.0 * r, medal_tint)
	var px := clampi(roundi(r * 0.40), 10, 17)
	if unlocked or boss:
		_text("%02d" % sid, p + Vector2(0, px * 0.36), px, BONE)
	var caption := "S%02d" % sid
	if large:
		caption += "  " + str(_names[sid])
	var cap_x := p.x
	if large:
		if sid == 1:
			cap_x += 10.0
		elif sid == 5 or sid == 6:
			cap_x -= 14.0
		elif sid == 10:
			cap_x += 18.0
	var cap_y := p.y + _radius * (1.28 if boss else 1.08) + (15.0 if large else 11.0)
	if not large and done:
		caption = ""
	if caption != "":
		var c_ink := BRASS_HI if selected else (BONE if unlocked else Color("c7d1e2"))
		_text(caption, Vector2(cap_x, cap_y), 12 if large else 10, c_ink)
	if done:
		var score := int(_campaign.stage_stars.get(str(sid), 0))
		_text(B.stars_text(score), Vector2(cap_x, cap_y + (15.0 if large else 0.0)), 12 if large else 10, BRASS_HI)
	if boss:
		var bw := 38.0 if large else 32.0
		var bh := 13.0 if large else 11.0
		var tag_r := Rect2(p.x - bw * 0.5, p.y - r * 1.18 - bh - 3.0, bw, bh)
		draw_rect(tag_r, VERMILION if unlocked else Color("3b242a"))
		draw_rect(tag_r.grow(-0.5), Color(BONE, 0.25 if unlocked else 0.14), false, 1.0)
		var bpx := 9 if large else 8
		var tw := FONT.get_string_size("BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, bpx).x
		draw_string(FONT, Vector2(p.x - tw * 0.5, tag_r.position.y + bh - 2.5).round(), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, bpx, BONE)
	if selected:
		var top_y := p.y - r * 1.18 - ((19.0 if large else 17.0) if boss else 5.0)
		var tri := PackedVector2Array([Vector2(p.x, top_y), Vector2(p.x - 4.5, top_y - 6.0), Vector2(p.x + 4.5, top_y - 6.0)])
		draw_colored_polygon(tri, BRASS_HI)


func _gate(large: bool) -> void:
	var b: Button = buttons[99]
	var box := b.get_rect()
	var gold: bool = bool(_campaign.endless_unlocked)
	var active := _selected == 99 or b.is_hovered() or b.has_focus()
	var accent := BRASS_HI if gold else (Color(BONE, 0.72) if active else SLATE)
	var sb := TechChrome.ChamferBox.new()
	sb.fill_color = Color("1b150c") if gold else Color("0f141e")
	sb.border_color = BRASS if (gold or active) else Color(BONE, 0.22)
	sb.border_width = 1.5 if active else 1.0
	sb.accent_color = BRASS if gold else Color(BONE, 0.34)
	sb.accent_width = 2.0
	sb.highlight_color = Color(BRASS_HI if gold else BONE, 0.14)
	sb.show_ticks = false
	sb.chamfer_tr = 7.0
	sb.chamfer_bl = 7.0
	draw_style_box(sb, box)
	var h := box.size.y
	var p := box.position + Vector2(h * 0.58, h * 0.48)
	B.medal(self, 4, p, h * 0.86, Color.WHITE if gold else Color("6f7a8f"))
	var sep_x := box.position.x + h * 1.12
	draw_line(Vector2(sep_x, box.position.y + 9.0), Vector2(sep_x, box.end.y - 12.0), Color(BONE, 0.14), 1.0)
	var tx := sep_x + (14.0 if large else 10.0)
	_text("∞  深渊无尽", Vector2(tx, p.y - 2.0), 16 if large else 13, BRASS_HI if gold else BONE, false)
	var count := int(_campaign.unlocked_module_count)
	var msg := "最高纪录  W%02d  ·  无上限冲榜" % int(_campaign.endless_best_wave) if gold else "解锁进度  %d / 16 武器" % count
	_text(msg, Vector2(tx, p.y + (17.0 if large else 13.0)), 11 if large else 10, accent, false)
	if large:
		var badge := "ONLINE" if gold else "SEALED"
		B.ink(self, badge, Vector2(0, p.y + 3.0), 10, Color(BRASS_HI if gold else SLATE, 0.65), HORIZONTAL_ALIGNMENT_RIGHT, box.end.x - 14.0)
	# Razor 16-segment weapon unlock meter inlaid along the bottom edge.
	var meter_w := box.size.x - 20.0
	var seg_w := meter_w / 16.0
	var my := box.end.y - 5.5
	for j in 16:
		var sp := Vector2(box.position.x + 10.0 + j * seg_w, my)
		draw_rect(Rect2(sp, Vector2(seg_w - 2.0, 2.5)), BRASS if j < count else Color(BONE, 0.11))
	_draw_cross(Vector2(box.position.x + 1.0, box.position.y + 1.0), 3.0, Color(BRASS_HI if gold else BONE, 0.42))
	_draw_cross(Vector2(box.end.x - 1.0, box.end.y - 1.0), 3.0, Color(BRASS_HI if gold else BONE, 0.42))
