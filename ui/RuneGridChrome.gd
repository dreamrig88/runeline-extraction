class_name RuneGridChrome
extends RefCounted
## Deep-sea heavy-industrial blueprint board chassis & socket skin (M11).
## Pairs Blender 5.3.0 9-slice armor steel framing and sockets with the 24 existing
## Blender 3D module/relic PNG sprites. Emissive masks are pure white and tinted live.

const RIG: JSON = preload("res://assets/art/board_c/board_rig.json")
const FRAME_TEX: Texture2D = preload("res://assets/art/board_c/board_frame_panel.png")
const SOCK_POW: Texture2D = preload("res://assets/art/board_c/cell_socket_powered.png")
const SOCK_RELIC: Texture2D = preload("res://assets/art/board_c/cell_socket_relic.png")
const SOCK_GLOW: Texture2D = preload("res://assets/art/board_c/cell_socket_glow.png")
const SOCK_EMPTY: Texture2D = preload("res://assets/art/board_c/cell_socket_empty.png")
const BUS_TEX: Texture2D = preload("res://assets/art/board_c/power_bus_port.png")
const BUS_GLOW: Texture2D = preload("res://assets/art/board_c/power_bus_glow.png")
const COLLAR_TEX: Texture2D = preload("res://assets/art/board_c/bus_collar.png")

const COL_KLEIN_ACCENT := Color("2f5bff")
const COL_EMBER := Color("ffbf36")
const COL_GOLD := Color("d4a13a")
const COL_CRIMSON := Color("d12638")
const COL_SHELL_TOP := Color("e8ebf0")
const COL_SHELL_BOT := Color("dce1e8")
const COL_LABEL_BAR := Color(0.055, 0.071, 0.102, 0.90)
const COL_TEXT_BRIGHT := Color("f2f5fa")
const COL_STEEL_TEXT := Color("444e5e")
const COL_INDEX_LIGHT := Color("dde6f4")
const COL_EMPTY_HINT := Color("c6d2e5")
const COL_SLATE_DIM := Color("586478")

static var _frame_box: StyleBoxTexture
static var _dot_tex: ImageTexture

static func relic_short_name(spec: Dictionary) -> String:
	return str(spec.get("short_name", str(spec.get("name", "奇物")).right(2)))

static func _get_dot_tex() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var dot := Color("1c2434", 0.09)
	for dx in 2:
		for dy in 2:
			img.set_pixel(18 + dx, 18 + dy, dot)
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex

static func _get_frame_box() -> StyleBoxTexture:
	if _frame_box != null:
		return _frame_box
	var sb := StyleBoxTexture.new()
	sb.texture = FRAME_TEX
	var margin: float = float(RIG.data.frame_9slice_margin_px)
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.draw_center = true
	_frame_box = sb
	return sb

static func role_color(kind: String, active: bool, cracked: bool, mdef: Dictionary) -> Color:
	if kind == "RELIC":
		return COL_CRIMSON if cracked else COL_GOLD
	if not active:
		return COL_CRIMSON
	var role := str(mdef.get("role", ""))
	var code := str(mdef.get("code", ""))
	if code in ["BLIGHT_OBELISK", "CRIMSON_SMELTER", "BLOOD_ALTAR_CORE"]:
		return Color("e03a46")
	if role == "TIER_1_REFINER" or code == "GALE_TUNER":
		return COL_GOLD
	return COL_KLEIN_ACCENT

static func draw_shell_and_chassis(
		board: Control, frame: Rect2, cols: int, rows: int,
		powered_count: int, total_cells: int, sockets: Dictionary,
		juice: GridJuiceLayer, clock: float, reduced_motion: bool, font: Font) -> void:
	var sz := board.size
	if sz.x <= 8.0 or sz.y <= 8.0:
		return

	# 1. Cool-anodized architectural drafting outer shell (bridges light HUD & steel chassis)
	board.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]),
		PackedColorArray([COL_SHELL_TOP, COL_SHELL_TOP.darkened(0.02), COL_SHELL_BOT.darkened(0.02), COL_SHELL_BOT]))
	board.draw_texture_rect(_get_dot_tex(), Rect2(Vector2.ZERO, sz), true)
	board.draw_rect(Rect2(0.5, 0.5, sz.x - 1.0, sz.y - 1.0), Color("5c6678"), false, 1.5)
	board.draw_rect(Rect2(3.5, 3.5, sz.x - 7.0, sz.y - 7.0), Color("8c96a6", 0.45), false, 1.0)
	board.draw_rect(Rect2(0, 0, minf(56.0, sz.x * 0.2), 4.0), ThemeFactory.COL_KLEIN, true)
	board.draw_rect(Rect2(maxf(0.0, sz.x - 16.0), sz.y - 4.0, 16.0, 4.0), ThemeFactory.COL_INK, true)

	# 2. Corner registration crosshairs & right-edge micro calibration ruler
	for rx in [frame.position.x - 8.0, frame.end.x + 8.0]:
		for ry in [frame.position.y - 8.0, frame.end.y + 8.0]:
			ThemeFactory.registration(board, Vector2(rx, ry), Color("687282", 0.72), 4.0)
	if sz.x - frame.end.x >= 14.0:
		var tick_x := sz.x - 6.0
		var ty := frame.position.y + 18.0
		var idx := 0
		while ty < frame.end.y - 14.0:
			var tw := 7.0 if idx % 5 == 0 else 3.0
			board.draw_line(Vector2(tick_x - tw, ty), Vector2(tick_x, ty), Color("647082", 0.62), 1.0)
			ty += 18.0
			idx += 1

	# 3. Three armored horizontal power bus conduits exiting left edge toward Gate C turrets
	var bus_w := maxf(0.0, frame.position.x + 12.0)
	var bus_h := clampf(frame.size.y * 0.044, 14.0, 24.0)
	for slot in 3:
		var cy := roundf(frame.position.y + frame.size.y * (float(slot) + 0.5) / 3.0)
		var is_overload := bool(sockets.get(slot, false))
		var is_powered := sockets.has(slot)
		if bus_w > 6.0:
			var brect := Rect2(0.0, cy - bus_h * 0.5, bus_w, bus_h)
			board.draw_rect(Rect2(brect.position + Vector2(0, 3), brect.size), Color("0a0e16", 0.28), true)
			board.draw_texture_rect(BUS_TEX, brect, false)
			var gcol := COL_EMBER if is_overload else (COL_KLEIN_ACCENT if is_powered else Color(COL_SLATE_DIM, 0.35))
			board.draw_texture_rect(BUS_GLOW, brect, false, gcol)
			if is_overload and juice != null:
				juice.draw_current(Vector2(frame.position.x, cy), Vector2(4.0, cy), clock)
			elif is_powered and not reduced_motion:
				var u := fposmod(clock * 0.95 + float(slot) * 0.27, 1.0)
				var px := lerpf(frame.position.x, 4.0, u)
				board.draw_circle(Vector2(px, cy), 4.5, Color(COL_KLEIN_ACCENT, 0.38))
				board.draw_circle(Vector2(px, cy), 2.3, Color.WHITE)
		# Bolted steel collar flange mounted onto the chassis left rim
		var collar_h := clampf(bus_h * 1.48, 22.0, 36.0)
		var collar_w := collar_h * 0.72
		var crect := Rect2(frame.position.x - collar_w * 0.42, cy - collar_h * 0.5, collar_w, collar_h)
		board.draw_texture_rect(COLLAR_TEX, crect, false)
		var slit_col := COL_EMBER if is_overload else (COL_KLEIN_ACCENT if is_powered else Color(COL_SLATE_DIM, 0.5))
		board.draw_rect(Rect2(crect.position.x + 1.0, cy - collar_h * 0.14, crect.size.x - 2.0, collar_h * 0.28), slit_col, true)

	# 4. Soft grounded shadow + scaled 9-slice Blender armor steel frame so all corner bolts stay exposed
	board.draw_rect(Rect2(frame.position + Vector2(5, 8), frame.size), Color("0a0e16", 0.22), true)
	board.draw_rect(Rect2(frame.position + Vector2(2, 4), frame.size), Color("0a0e16", 0.32), true)
	var fs := clampf(minf(frame.size.x, frame.size.y) / 960.0, 0.30, 0.42)
	board.draw_set_transform(frame.position, 0.0, Vector2(fs, fs))
	board.draw_style_box(_get_frame_box(), Rect2(Vector2.ZERO, frame.size / fs))
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Subtle top-left ceramic accent bar + Klein Blue optical indicator strip on chassis rim
	if frame.size.x >= 200.0:
		var bar_w := minf(84.0, frame.size.x * 0.18)
		var bar_rect := Rect2(frame.position.x + frame.size.x * 0.13, frame.position.y + 4.0, bar_w, 7.0)
		board.draw_rect(bar_rect, Color("c8cdd6"), true)
		board.draw_rect(Rect2(bar_rect.position + Vector2(2.0, 1.5), Vector2(bar_w * 0.52, 4.0)), ThemeFactory.COL_KLEIN, true)

	# 5. Architectural header & footer typography (only when viewport provides headroom)
	if font == null:
		return
	if frame.position.y >= 30.0 and frame.size.x >= 220.0:
		var hy := frame.position.y - 16.0
		board.draw_rect(Rect2(frame.position.x, hy - 7.0, 6.0, 10.0), ThemeFactory.COL_KLEIN, true)
		var title := "ARRAY // %d×%d  深海阵列配电盘" % [cols, rows] if frame.size.x >= 340.0 else "ARRAY // %d×%d" % [cols, rows]
		board.draw_string(font, Vector2(frame.position.x + 11.0, hy + 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, int(frame.size.x * 0.62), 12, ThemeFactory.COL_INK)
		var stat := "POWERED %d/%d" % [powered_count, total_cells]
		board.draw_string(font, Vector2(frame.end.x - 134.0, hy + 2.0), stat, HORIZONTAL_ALIGNMENT_RIGHT, 134, 11, COL_STEEL_TEXT)
		var ry := frame.position.y - 7.0
		board.draw_line(Vector2(frame.position.x, ry), Vector2(frame.end.x, ry), Color("606c80", 0.60), 1.0)
		var tx := frame.position.x
		var ti := 0
		while tx <= frame.end.x:
			var th := 4.0 if ti % 4 == 0 else 2.0
			board.draw_line(Vector2(tx, ry - th), Vector2(tx, ry), Color("606c80", 0.55), 1.0)
			tx += 26.0
			ti += 1

	if sz.y - frame.end.y >= 26.0 and frame.size.x >= 260.0:
		var fy := frame.end.y + 8.0
		board.draw_line(Vector2(frame.position.x, fy), Vector2(frame.end.x, fy), Color("606c80", 0.55), 1.0)
		board.draw_string(font, Vector2(frame.position.x, fy + 16.0), "POWER BUS // 03 → 左门三联炮座", HORIZONTAL_ALIGNMENT_LEFT, 236, 11, COL_STEEL_TEXT)
		if frame.size.x >= 410.0:
			var lx := frame.end.x
			for entry in [["蚀炎/断电", Color("e03a46")], ["急速/奇物", COL_GOLD], ["供能/催化", COL_KLEIN_ACCENT]]:
				var lbl: String = entry[0]
				var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				lx -= tw
				board.draw_string(font, Vector2(lx, fy + 16.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, int(tw + 4.0), 11, COL_STEEL_TEXT)
				lx -= 11.0
				board.draw_rect(Rect2(lx, fy + 8.0, 7.0, 7.0), entry[1], true)
				lx -= 12.0

static func draw_empty_socket(board: Control, rect: Rect2, c: int, cs: float, is_hover: bool, bd: Color, font: Font) -> void:
	board.draw_texture_rect(SOCK_EMPTY, rect, false)
	if is_hover:
		board.draw_rect(rect.grow(-1.0), Color(bd, 0.20), true)
		board.draw_rect(rect.grow(-0.5), bd, false, 2.0)
	if font != null and cs >= 40.0:
		# Offset inward past the top-left metallic locking clamp for crisp legibility
		var coord := "%s%d" % [char(65 + (c % 8)), int(c / 8) + 1]
		var cfsz := 11 if cs >= 64.0 else 10
		board.draw_string(font, rect.position + Vector2(maxf(5.0, cs * 0.145), maxf(13.0, cs * 0.14 + 9.5)), coord, HORIZONTAL_ALIGNMENT_LEFT, 32, cfsz, COL_INDEX_LIGHT)
	if font != null and cs >= 88.0:
		board.draw_string(font, Vector2(rect.position.x + 6.0, rect.end.y - cs * 0.14), "待装阵列", HORIZONTAL_ALIGNMENT_CENTER, int(cs - 12.0), 11, COL_EMPTY_HINT)

static func draw_occupied_socket(
		board: Control, rect: Rect2, item: Dictionary, mdef: Dictionary,
		cs: float, is_sel: bool, is_hover: bool, bd: Color) -> Color:
	var kind := str(item.get("kind", "MODULE"))
	var active := bool(item.get("active", false))
	var cracked := bool(item.get("cracked", false))
	var role_col := role_color(kind, active, cracked, mdef)

	board.draw_texture_rect(SOCK_RELIC if kind == "RELIC" else SOCK_POW, rect, false)
	# Tintable pure-white emissive left slit (matches Gate C pure Klein / gold / crimson!)
	var glow_col := role_col
	if kind == "MODULE" and not active:
		glow_col = Color(COL_SLATE_DIM, 0.45)
	board.draw_texture_rect(SOCK_GLOW, rect, false, glow_col)

	if kind == "RELIC" and cracked:
		board.draw_rect(rect.grow(-2.0), Color(COL_CRIMSON, 0.22), true)
	elif active or kind == "RELIC":
		# Restrained ambient pool directly beneath 3D silhouette inside octagon plinth
		var ctr := rect.position + Vector2(cs * 0.5, cs * 0.44)
		board.draw_circle(ctr, cs * 0.27, Color(role_col, 0.14))
		board.draw_circle(ctr, cs * 0.17, Color(role_col, 0.11))

	if is_hover:
		board.draw_rect(rect.grow(-1.0), Color(bd, 0.14), true)
		board.draw_rect(rect, bd, false, 2.0)
	if is_sel:
		board.draw_rect(rect, ThemeFactory.COL_KLEIN, false, 2.5)
	return role_col

static func draw_sprite_and_badge(
		board: Control, rect: Rect2, cs: float, tex: Texture2D,
		item: Dictionary, role_col: Color, _combat: bool) -> void:
	var kind := str(item.get("kind", "MODULE"))
	var active := bool(item.get("active", false))
	var cracked := bool(item.get("cracked", false))
	var bottom_reserve := (cs * 0.22) if cs >= 58.0 else 4.0
	var pad := maxf(4.0, cs * 0.10)
	var icon_sz := minf(cs - pad * 2.0, cs - pad * 0.65 - bottom_reserve)
	var icon_pos := Vector2(
		rect.position.x + (cs - icon_sz) * 0.5,
		rect.position.y + maxf(2.0, (cs - bottom_reserve - icon_sz) * 0.52))

	if tex != null:
		# Soft grounded contact shadow polygon (no draw_set_transform so spring/shake transforms stay intact)
		var sh_ctr := Vector2(rect.position.x + cs * 0.5, icon_pos.y + icon_sz * 0.87)
		var rx := icon_sz * 0.38
		var ry := icon_sz * 0.095
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU * float(i) / 16.0
			pts.append(sh_ctr + Vector2(cos(a) * rx, sin(a) * ry))
		board.draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.52))

		var tint := Color.WHITE if (active or kind == "RELIC") else Color(0.68, 0.72, 0.78, 0.64)
		if cracked:
			tint = Color(1.0, 0.68, 0.72, 0.94)
		board.draw_texture_rect(tex, Rect2(icon_pos, Vector2(icon_sz, icon_sz)), false, tint)

	# Compact top-left status LED chip (Klein blue bolt for powered, gold diamond for relic)
	if cs >= 50.0:
		var bsz := clampf(cs * 0.135, 11.0, 18.0)
		var brect := Rect2(rect.position + Vector2(maxf(3.0, cs * 0.068), maxf(3.0, cs * 0.068)), Vector2(bsz, bsz))
		var bcol := (COL_CRIMSON if cracked else COL_GOLD) if kind == "RELIC" else (ThemeFactory.COL_KLEIN if active else COL_SLATE_DIM)
		board.draw_rect(brect, bcol, true)
		board.draw_rect(brect, Color(0.88, 0.93, 1.0, 0.72 if (active or kind == "RELIC") else 0.30), false, 1.0)
		var c := brect.get_center()
		var s := bsz * 0.32
		if kind == "RELIC":
			board.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0),
			]), Color("fff8e2"))
		else:
			board.draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.22, -s), c + Vector2(-s * 0.58, s * 0.08), c + Vector2(s * 0.04, s * 0.08),
				c + Vector2(-s * 0.24, s), c + Vector2(s * 0.62, -s * 0.12), c + Vector2(-s * 0.04, -s * 0.12),
			]), Color.WHITE if active else Color("d0d6e2"))
	elif cs >= 30.0:
		# 8x6 compact role dot preserves powered/relic legibility below 50px
		var r := clampf(cs * 0.09, 3.0, 4.5)
		var dc := Vector2(rect.end.x - r - 3.0, rect.end.y - r - 3.0)
		var dcol := (COL_CRIMSON if cracked else COL_GOLD) if kind == "RELIC" else (ThemeFactory.COL_KLEIN if active else COL_CRIMSON)
		board.draw_circle(dc, r + 1.2, Color("0d111a", 0.92))
		board.draw_circle(dc, r, dcol)

static func draw_nameplate(
		board: Control, rect: Rect2, cs: float, label_txt: String,
		role_col: Color, cracked: bool, active: bool, font: Font) -> void:
	if font == null or cs < 58.0:
		return
	var bar_h := clampf(cs * 0.19, 16.0, 22.0)
	var bar_rect := Rect2(
		rect.position.x + maxf(3.0, cs * 0.068),
		rect.end.y - bar_h - maxf(3.0, cs * 0.062),
		cs - maxf(6.0, cs * 0.136),
		bar_h)
	board.draw_rect(bar_rect, COL_LABEL_BAR, true)
	# Crisp high-contrast role accent rule along top edge of nameplate (>=2 physical px even when downscaled on mobile)
	var vp := board.get_viewport_rect().size
	var rule_h := 3.0 if (vp.x < 960.0 or cs < 82.0) else 2.0
	var rule_col := COL_CRIMSON if (cracked or not active) else role_col
	board.draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x, rule_h)), rule_col, true)
	var fsz := 12 if cs >= 92.0 else 11
	var txt_col := Color("ffcfd4") if cracked else (COL_TEXT_BRIGHT if active else Color("d8b4b8"))
	var baseline := bar_rect.position.y + (bar_rect.size.y + float(fsz)) * 0.5 - 1.5
	board.draw_string(font, Vector2(bar_rect.position.x + 2.0, baseline), label_txt, HORIZONTAL_ALIGNMENT_CENTER, int(bar_rect.size.x - 4.0), fsz, txt_col)
