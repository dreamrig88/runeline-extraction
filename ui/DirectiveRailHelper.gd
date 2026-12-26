class_name DirectiveRailHelper
extends RefCounted
## Target resolution, scope calculation, layout geometry, and overlay preview/tether renderer for DirectiveRail (M7).

const INK := Color("0d1324")
const KLEIN := Color("0e2eff")
const VENT_ICE := Color("2a7fa8")
const VERMILION := Color("d12638")
const GOLD := Color("f5c451")
const PURPLE := Color("b896ff")


static func valid_cells_for(board: RuneGridBoard, snapshot: Dictionary, module_defs: Dictionary, def: Dictionary) -> Array[int]:
	var ttype := str(def.get("target_type", "GLOBAL")); var scope := str(def.get("scope", ""))
	var out: Array[int] = []
	if board == null:
		return out
	var offline := int(snapshot.get("overload_offline_cell", -1))
	for c in board._unlocked_cells:
		if ttype == "GRID_ANY":
			out.append(c); continue
		var item: Variant = board._grid_map.get(c, null)
		if item == null:
			continue
		var kind := str(item.get("kind", ""))
		var active := bool(item.get("active", false)) and c != offline
		if ttype == "TURRET":
			if kind == "MODULE" and active and int(module_defs.get(int(item.get("template_id", 0)), {}).get("dag_tier", -1)) == 2:
				out.append(c)
		elif ttype == "CELL":
			if (scope == "ADJ" and kind == "RELIC") or (kind == "MODULE" and active):
				out.append(c)
	return out


static func default_cell_for(board: RuneGridBoard, snapshot: Dictionary, module_defs: Dictionary, entry: Dictionary, def: Dictionary) -> int:
	var ttype := str(def.get("target_type", "GLOBAL"))
	if ttype == "SOURCE":
		return int(entry.get("source_cell", -1))
	if ttype in ["GLOBAL", "ENEMY"]:
		return -1
	var valid := valid_cells_for(board, snapshot, module_defs, def)
	if valid.is_empty():
		return -1
	if ttype == "GRID_ANY":
		for c in valid:
			var item: Variant = board._grid_map.get(c, null)
			if item != null and not bool(item.get("active", false)):
				return c
		return valid[int(valid.size() / 2)]
	if ttype == "CELL" and str(def.get("scope", "")) == "ADJ":
		for c in valid:
			if str(board._grid_map.get(c, {}).get("kind", "")) == "RELIC":
				return c
	return valid[0]


static func scope_cells_for(board: RuneGridBoard, cell: int, def: Dictionary) -> Array:
	if cell < 0:
		return []
	var scope := str(def.get("scope", "SINGLE"))
	if scope == "BRANCH" and board != null:
		var route: Array = board._feedback._routes.get(cell, {}).get("cells", [])
		if not route.is_empty():
			return route
	var cx := cell % 8; var cy := int(cell / 8)
	if scope == "AREA_3X3":
		var out := []
		for dr in [-1, 0, 1]:
			for dc in [-1, 0, 1]:
				var nx: int = cx + dc; var ny: int = cy + dr
				if nx >= 0 and nx < 8 and ny >= 0 and ny < 6 and (board == null or board._unlocked_set.has(ny * 8 + nx)):
					out.append(ny * 8 + nx)
		return out
	if scope == "ADJ":
		var out := [cell]
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + d.x; var ny: int = cy + d.y
			if nx >= 0 and nx < 8 and ny >= 0 and ny < 6 and (board == null or board._unlocked_set.has(ny * 8 + nx)):
				out.append(ny * 8 + nx)
		return out
	return [cell]


static func default_enemy_pick(snapshot: Dictionary) -> Dictionary:
	var best := {}; var best_lane := -1; var best_uid := 1 << 30
	for e in snapshot.get("enemies", []):
		var lane := int(e.get("lane_pos_milli", 0)); var uid := int(e.get("enemy_uid", 0))
		if lane > best_lane or (lane == best_lane and uid < best_uid):
			best_lane = lane; best_uid = uid; best = {"enemy_uid": uid, "lane_pos_milli": lane}
	return best


static func layout_rects(size: Vector2, portrait: bool, compact_land: bool, cap: int) -> Dictionary:
	var cards: Array = []
	if portrait:
		var w := maxf(180.0, size.x)
		var gap := 4.0 if w >= 440.0 else (3.0 if w >= 340.0 else 2.0)
		var vw := 58.0 if w >= 440.0 else clampf(floorf(w * 0.13), 38.0, 48.0)
		var dw := 62.0 if w >= 440.0 else clampf(floorf(w * 0.135), 40.0, 50.0)
		var cw := maxf(24.0, floorf((w - vw - dw - gap * float(cap + 1)) / float(cap)))
		var total := vw + dw + cw * float(cap) + gap * float(cap + 1)
		var x0 := maxf(0.0, floorf((w - total) * 0.5))
		for i in cap:
			cards.append(Rect2(x0 + vw + gap + float(i) * (cw + gap), 0.0, cw, 82.0))
		return {"valve": Rect2(x0, 0.0, vw, 82.0), "cards": cards, "draft": Rect2(x0 + vw + gap + float(cap) * (cw + gap), 2.0, dw, 78.0)}
	var ch := 70.0 if compact_land else 74.0
	var y0 := maxf(0.0, floorf((size.y - ch) * 0.5))
	var gap := 4.0 if compact_land else 6.0
	var dw := 72.0 if compact_land else 96.0
	var cw := 101.0 if compact_land else 124.0
	for i in cap:
		cards.append(Rect2(float(i) * (cw + gap), y0, cw, ch))
	return {"valve": Rect2(), "cards": cards, "draft": Rect2(float(cap) * (cw + gap) + 2.0, y0 + 2.0, dw, ch - 4.0)}


static func draw_portrait_valve(cv: Control, vr: Rect2, snap: Dictionary) -> void:
	var font := cv.get_theme_default_font()
	var locked := bool(snap.get("cards_heat_locked", false))
	var accent := Color("ff6556") if bool(snap.get("overload_risky", false)) else Color("80eed3")
	cv.draw_rect(vr, INK); cv.draw_rect(Rect2(vr.position, Vector2(3.0, vr.size.y)), GOLD if locked else accent)
	cv.draw_rect(vr, Color(GOLD if locked else accent, 0.75), false, 1.2)
	cv.draw_string(font, vr.position + Vector2(0, 17), "VALVE", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 9, Color("7ccfff"))
	cv.draw_string(font, vr.position + Vector2(0, 38), "过载阀", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 12 if vr.size.x >= 54.0 else 11, Color.WHITE)
	cv.draw_string(font, vr.position + Vector2(0, 58), "锁热" if locked else ("余%d次" % int(snap.get("overload_charges", 0))), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 11, GOLD)


static func sync_preview_card(card: DirectiveCardView, rail: Control, show: bool, entry: Dictionary,
		def: Dictionary, r_local: Rect2, portrait: bool, aiming: bool, aim_usable: bool,
		aim_elapsed: float, aim_max_sec: float) -> void:
	if card == null:
		return
	card.visible = show
	if not show:
		return
	var vp := rail.get_viewport_rect().size
	var pw := 168.0 if (portrait or vp.y < 460.0) else 206.0
	var ph := floorf(pw / 0.706)
	var anchor: Vector2 = rail.get_global_transform_with_canvas() * Vector2(r_local.position.x + r_local.size.x * 0.5, r_local.position.y - 6.0)
	card.size = Vector2(pw, ph)
	card.position = Vector2(clampf(roundf(anchor.x - pw * 0.5), 8.0, vp.x - pw - 8.0), maxf(26.0, anchor.y - ph - 14.0))
	card.set_card(def, entry, bool(entry.get("redline_active", false))); card.set_hover(0.65)
	card.set_bullet_time(-1.0)


static func draw_draft_button(cv: Control, r: Rect2, snap: Dictionary, portrait: bool, hover: bool, pulse_t: float) -> void:
	var left := int(snap.get("draft_charges_left", 0)); var cmax := int(snap.get("draft_charges_max", 2))
	var avail := left > 0; var cut := 8.0; var font := cv.get_theme_default_font()
	var poly := PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])
	var pulse := 0.5 + 0.5 * sin(pulse_t * 4.5)
	cv.draw_colored_polygon(poly, Color("14245c") if avail else Color("161c29"))
	if avail:
		cv.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - cut - 2.0, 3.0), GOLD)
		if hover or pulse > 0.3:
			cv.draw_colored_polygon(poly, Color(KLEIN, 0.24 if hover else 0.12 * pulse))
	var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	cv.draw_polyline(loop, GOLD if (avail and (hover or pulse > 0.5)) else (KLEIN if avail else Color("434d64")), 1.8 if avail else 1.0, true)
	var mid_y := r.position.y + r.size.y * 0.5
	cv.draw_string(font, Vector2(r.position.x, mid_y - 12.0), "DRAFT" if not portrait else "D", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, GOLD if avail else Color("6c7690"))
	cv.draw_string(font, Vector2(r.position.x, mid_y + 5.0), "征调", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if r.size.x >= 60.0 else 12, Color.WHITE if avail else Color("7c869e"))
	cv.draw_string(font, Vector2(r.position.x, mid_y + 22.0), "%d/%d%s" % [left, cmax, " [D]" if (not portrait and r.size.x >= 80.0) else ""],
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color("fff1be") if avail else Color("5c657c"))


static func draw_tether_overlay(overlay: Control, card_top: Vector2, entry: Dictionary, def: Dictionary,
		board: RuneGridBoard, tcell: int, drag_active: bool, drag_pos: Vector2,
		aim_usable: bool, aim_elapsed: float, aim_max_sec: float, portrait: bool, aim_key_mode: bool, preview_rect := Rect2()) -> void:
	var rl := bool(entry.get("redline_active", false))
	var rarity := str(def.get("rarity", "WHITE"))
	var col := VERMILION if rl else (GOLD if rarity == "GOLD" else (PURPLE if rarity == "PURPLE" else (VENT_ICE if int(entry.get("heat_delta", 0)) < 0 else KLEIN)))
	if tcell >= 0 and board != null and board.is_visible_in_tree() and board.has_method("cell_global_center"):
		var dst: Vector2 = board.cell_global_center(tcell)
		draw_bezier(overlay, card_top, dst, col, 1.35 if aim_usable else 1.0)
		overlay.draw_circle(dst, 4.0, col)
	if drag_active:
		draw_bezier(overlay, card_top, drag_pos, col, 1.5)
		overlay.draw_circle(drag_pos, 5.0, col)
		if aim_usable:
			draw_bt_pill(overlay, Vector2(card_top.x, card_top.y - (26.0 if portrait else 12.0)), aim_elapsed, aim_max_sec)
	elif aim_usable:
		var bt_pos := Vector2(preview_rect.get_center().x, preview_rect.position.y - 6.0) if preview_rect.size.x > 10.0 else Vector2(card_top.x, card_top.y - 26.0)
		draw_bt_pill(overlay, bt_pos, aim_elapsed, aim_max_sec)


static func draw_bt_pill(cv: Control, center: Vector2, elapsed: float, max_sec: float) -> void:
	var rem := clampf(1.0 - elapsed / maxf(0.1, max_sec), 0.0, 1.0)
	var bx := center.x - 42.0; var by := center.y - 16.0
	cv.draw_rect(Rect2(bx, by, 84.0, 18.0), INK)
	cv.draw_rect(Rect2(bx, by + 15.0, 84.0 * rem, 3.0), VERMILION if rem < 0.25 else KLEIN)
	cv.draw_string(cv.get_theme_default_font(), Vector2(bx, by + 12.0), "0.15× %.1fs" % maxf(0.0, max_sec - elapsed), HORIZONTAL_ALIGNMENT_CENTER, 84.0, 10, Color.WHITE)


static func draw_bezier(cv: Control, p0: Vector2, p3: Vector2, col: Color, width: float) -> void:
	var dy := maxf(48.0, absf(p0.y - p3.y) * 0.45)
	var p1 := p0 + Vector2(0.0, -dy); var p2 := p3 + Vector2(0.0, dy * 0.35)
	var pts := PackedVector2Array()
	for s in 25:
		var t := float(s) / 24.0; var u := 1.0 - t
		pts.append(u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3)
	cv.draw_polyline(pts, Color(col, 0.88), width, true)
