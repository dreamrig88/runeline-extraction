class_name DirectiveRailHelper
extends RefCounted
## Target resolution, scope calculation, layout geometry, and overlay preview/tether renderer for DirectiveRail (M7).

const S := preload("res://ui/DirectiveCardStyle.gd")
const INK := Color("131a29")
const KLEIN := Color("1430ff")
const VENT_ICE := Color("2a7fa8")
const VERMILION := Color("d12638")
const GOLD := Color("d4982a")
const GOLD_TEXT := Color("f5c451")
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
	cv.draw_string(font, vr.position + Vector2(0, 17), "VALVE", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 10, Color("7ccfff"))
	cv.draw_string(font, vr.position + Vector2(0, 38), "过载阀", HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 12 if vr.size.x >= 54.0 else 11, Color.WHITE)
	cv.draw_string(font, vr.position + Vector2(0, 58), "锁热" if locked else ("余%d次" % int(snap.get("overload_charges", 0))), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 11, GOLD_TEXT)


static func use_compact_strip(rail: Control, portrait: bool) -> bool:
	if portrait or rail == null:
		return false
	var vp := rail.get_viewport_rect().size
	if vp.y < 460.0:
		return true
	return bool(rail.get("_compact_land"))


static func compact_preview_rect(rail: Control, r_local: Rect2) -> Rect2:
	var vp := rail.get_viewport_rect().size
	var bound_x := vp.x
	var root_ctrl := rail.get_tree().current_scene as Control if rail.is_inside_tree() else null
	if root_ctrl != null and root_ctrl.size.x > 100.0:
		bound_x = minf(bound_x, root_ctrl.size.x)
	var sw := minf(352.0, maxf(280.0, bound_x - 16.0))
	var sh := 84.0
	var anchor: Vector2 = rail.get_global_transform_with_canvas() * Vector2(r_local.position.x + r_local.size.x * 0.5, r_local.position.y - 6.0)
	return Rect2(Vector2(clampf(roundf(anchor.x - sw * 0.5), 8.0, bound_x - sw - 8.0), maxf(28.0, roundf(anchor.y - sh - 8.0))), Vector2(sw, sh))


static func sync_preview_card(card: DirectiveCardView, rail: Control, show: bool, entry: Dictionary,
		def: Dictionary, r_local: Rect2, portrait: bool, aiming: bool, aim_usable: bool,
		aim_elapsed: float, aim_max_sec: float) -> void:
	if card == null:
		return
	if not show or use_compact_strip(rail, portrait):
		card.visible = false
		return
	var vp := rail.get_viewport_rect().size
	card.visible = true
	var pw := 168.0 if portrait else 206.0
	var ph := floorf(pw / 0.706)
	var anchor: Vector2 = rail.get_global_transform_with_canvas() * Vector2(r_local.position.x + r_local.size.x * 0.5, r_local.position.y - 6.0)
	card.size = Vector2(pw, ph)
	card.position = Vector2(clampf(roundf(anchor.x - pw * 0.5), 8.0, vp.x - pw - 8.0), maxf(26.0, anchor.y - ph - 14.0))
	card.set_card(def, entry, bool(entry.get("redline_active", false))); card.set_hover(0.65)
	card.set_bullet_time(-1.0)


static func draw_compact_preview_strip(cv: Control, r: Rect2, entry: Dictionary, def: Dictionary) -> void:
	var font := cv.get_theme_default_font()
	var rarity := str(def.get("rarity", entry.get("rarity", "WHITE")))
	var pal: Dictionary = S.PALETTE.get(rarity, S.PALETTE["WHITE"])
	var rl := bool(entry.get("redline_active", false))
	var accent: Color = pal["accent"]
	var cut := 7.0
	var poly := PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])
	var sh := PackedVector2Array()
	for pt in poly:
		sh.append(pt + Vector2(2.0, 3.0))
	cv.draw_colored_polygon(sh, Color("070a12", 0.52))
	cv.draw_colored_polygon(poly, pal["bg_rl"] if rl else pal["bg"])
	cv.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - cut - 1.0, 3.0), accent)
	var well := Rect2(r.position.x + 7.0, r.position.y + 10.0, 62.0, 62.0)
	cv.draw_rect(well, Color(pal["well"], 0.94))
	cv.draw_rect(well, Color(accent, 0.45), false, 1.0)
	var etex := S.emblem_tex(str(def.get("emblem", "")))
	if etex != null:
		cv.draw_texture_rect(etex, well.grow(-4.0), false)
	var stex := S.seal_tex(rarity)
	if stex != null:
		cv.draw_texture_rect(stex, Rect2(well.position - Vector2(2.0, 2.0), Vector2(16.0, 16.0)), false)
	var right_w := 74.0
	var tx := well.end.x + 8.0
	var tw := maxf(80.0, r.end.x - tx - right_w - 8.0)
	cv.draw_string(font, Vector2(tx, r.position.y + 23.0), str(def.get("name", "策令")),
		HORIZONTAL_ALIGNMENT_LEFT, tw, 14, pal["title"])
	var meta := "%s · %s" % [str(S.RARITY_CN.get(rarity, "")), str(S.TARGET_CN.get(str(def.get("target_type", "GLOBAL")), "全局"))]
	cv.draw_string(font, Vector2(tx, r.position.y + 40.0), "%s  //  %s" % [meta, str(def.get("tag", ""))],
		HORIZONTAL_ALIGNMENT_LEFT, tw, 11, pal["body"])
	var rl_r := Rect2(tx, r.position.y + 52.0, tw, 20.0)
	cv.draw_rect(rl_r, Color(VERMILION, 0.24 if rl else 0.12))
	cv.draw_rect(rl_r, Color(VERMILION, 0.85 if rl else 0.44), false, 1.0)
	cv.draw_rect(Rect2(rl_r.position, Vector2(18.0, 20.0)), VERMILION)
	cv.draw_string(font, Vector2(rl_r.position.x, rl_r.end.y - 4.0), "炽", HORIZONTAL_ALIGNMENT_CENTER, 18.0, 11, Color.WHITE)
	var rl_fg := VERMILION if rarity == "WHITE" else Color("ffe8eb")
	cv.draw_string(font, Vector2(rl_r.position.x + 22.0, rl_r.end.y - 4.0), S.redline_summary(def),
		HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, rl_r.size.x - 24.0), 11, rl_fg)
	var delta := int(entry.get("redline_heat_delta", def.get("redline_heat_delta_milli", 0)) if rl else entry.get("heat_delta", def.get("heat_delta_milli", 0)))
	var htxt := "锁热 950" if str(def.get("code", "")) == "ASH_PROTOCOL" else (("▽%d 热" % absi(delta)) if delta < 0 else ("+%d 热" % delta))
	var px := r.end.x - right_w - 6.0
	var pr := Rect2(px, r.position.y + 18.0, right_w, 26.0)
	cv.draw_rect(pr, S.COOL_BG if delta < 0 else pal["pill_bg"])
	cv.draw_rect(pr, S.COOL_BD if delta < 0 else pal["pill_bd"], false, 1.2)
	cv.draw_string(font, Vector2(pr.position.x, pr.end.y - 7.0), htxt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11, S.COOL_FG if delta < 0 else pal["pill_fg"])
	var pleft := int(entry.get("plays_left", -1))
	if pleft >= 0:
		cv.draw_string(font, Vector2(px, pr.end.y + 18.0), "余 %d 次" % pleft,
			HORIZONTAL_ALIGNMENT_CENTER, right_w, 11, VERMILION if pleft == 0 else accent)
	var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	cv.draw_polyline(loop, VERMILION if rl else accent, 1.6, true)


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
	cv.draw_string(font, Vector2(r.position.x, mid_y - 12.0), "DRAFT" if not portrait else "D", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, GOLD_TEXT if avail else Color("6c7690"))
	cv.draw_string(font, Vector2(r.position.x, mid_y + 5.0), "征调", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if r.size.x >= 60.0 else 12, Color.WHITE if avail else Color("7c869e"))
	cv.draw_string(font, Vector2(r.position.x, mid_y + 22.0), "%d/%d%s" % [left, cmax, " [D]" if (not portrait and r.size.x >= 80.0) else ""],
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color("fff1be") if avail else Color("5c657c"))


static func draw_tether_overlay(overlay: Control, card_top: Vector2, entry: Dictionary, def: Dictionary,
		board: RuneGridBoard, tcell: int, drag_active: bool, drag_pos: Vector2,
		aim_usable: bool, aim_elapsed: float, aim_max_sec: float, portrait: bool, aim_key_mode: bool,
		preview_rect := Rect2(), show_compact_strip := false) -> void:
	var rl := bool(entry.get("redline_active", false))
	var rarity := str(def.get("rarity", "WHITE"))
	var col := VERMILION if rl else (GOLD_TEXT if rarity == "GOLD" else (PURPLE if rarity == "PURPLE" else (VENT_ICE if int(entry.get("heat_delta", 0)) < 0 else KLEIN)))
	if tcell >= 0 and board != null and board.is_visible_in_tree() and board.has_method("cell_global_center"):
		var dst: Vector2 = board.cell_global_center(tcell)
		draw_bezier(overlay, card_top, dst, col, 1.35 if aim_usable else 1.0)
		overlay.draw_circle(dst, 4.0, col)
	if show_compact_strip and preview_rect.size.x > 10.0:
		draw_compact_preview_strip(overlay, preview_rect, entry, def)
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
