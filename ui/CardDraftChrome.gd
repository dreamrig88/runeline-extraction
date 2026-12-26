class_name CardDraftChrome
extends RefCounted
## Stateless layout solver and editorial chrome / AE VFX renderer for CardDraftOverlay (M7).

const AE_CUTIN_TEX: Texture2D = preload("res://assets/vfx/cards/ae_draft_cutin_sheet.png")
const KLEIN := Color("0e2eff")
const GOLD := Color("f5c451")
const GOLD_HI := Color("fff1be")
const INK := Color("070a12")


static func compute_layout(size: Vector2, insets: Dictionary, hand_full: bool) -> Dictionary:
	var left := float(insets.get("left", 0))
	var right := float(insets.get("right", 0))
	var top := float(insets.get("top", 0))
	var bottom := float(insets.get("bottom", 0))
	var safe := Rect2(left + 8.0, top + 6.0, maxf(280.0, size.x - left - right - 16.0), maxf(280.0, size.y - top - bottom - 12.0))
	var portrait := size.y > size.x * 1.05
	var short_land := (not portrait) and safe.size.y < 460.0
	var hdr_h := 34.0 if short_land else (72.0 if portrait else 52.0)
	var foot_h := (44.0 if hand_full else 38.0) if short_land else (48.0 if portrait else 50.0)
	var swap_h := (0.0 if short_land else (68.0 if portrait else 74.0)) if hand_full else 0.0
	var area_top := safe.position.y + hdr_h + (8.0 if short_land else 14.0)
	var area_bot := safe.end.y - foot_h - swap_h - (10.0 if short_land else 18.0)
	var avail_h := maxf(170.0, area_bot - area_top)
	var slots: Array[Rect2] = []
	if portrait and safe.size.x < 600.0:
		var gap := 10.0
		var ch := minf((avail_h - gap) * 0.5, 310.0)
		var cw := minf((safe.size.x - gap) * 0.5, floorf(ch * 0.706))
		ch = floorf(cw / 0.706)
		var y0 := floorf(area_top + maxf(0.0, (avail_h - (ch * 2.0 + gap)) * 0.5))
		var rx := floorf(safe.position.x + (safe.size.x - (cw * 2.0 + gap)) * 0.5)
		slots = [Rect2(rx, y0, cw, ch), Rect2(rx + cw + gap, y0, cw, ch),
			Rect2(floorf(safe.position.x + (safe.size.x - cw) * 0.5), y0 + ch + gap, cw, ch)]
	else:
		var gap := 26.0 if (not portrait and not short_land) else (16.0 if short_land else 10.0)
		var max_cw := floorf((safe.size.x - gap * 2.0) / 3.0)
		var ch := clampf(avail_h, 180.0, 392.0)
		var cw := minf(max_cw, floorf(ch * 0.706))
		ch = floorf(cw / 0.706)
		var x0 := floorf(safe.position.x + (safe.size.x - (cw * 3.0 + gap * 2.0)) * 0.5)
		var y0 := floorf(area_top + maxf(0.0, (avail_h - ch) * 0.5))
		slots = [Rect2(x0, y0, cw, ch), Rect2(x0 + cw + gap, y0, cw, ch), Rect2(x0 + (cw + gap) * 2.0, y0, cw, ch)]

	var swap_rects: Array[Rect2] = []
	var skip_rect := Rect2()
	if hand_full:
		if short_land:
			var sw := minf(118.0, floorf((safe.size.x - 216.0) / 4.0))
			var skip_w := 178.0
			var sx0 := floorf(safe.position.x + (safe.size.x - (sw * 4.0 + 28.0 + skip_w)) * 0.5)
			var sy := safe.end.y - 42.0
			for j in 4:
				swap_rects.append(Rect2(sx0 + float(j) * (sw + 6.0), sy, sw, 40.0))
			skip_rect = Rect2(sx0 + sw * 4.0 + 28.0, sy, skip_w, 40.0)
		else:
			var sgap := 8.0 if portrait else 12.0
			var sw := minf(184.0, floorf((safe.size.x - sgap * 3.0) / 4.0))
			var sh := 62.0 if portrait else 68.0
			var sy := safe.end.y - foot_h - sh - 8.0
			var sx0 := floorf(safe.position.x + (safe.size.x - (sw * 4.0 + sgap * 3.0)) * 0.5)
			for j in 4:
				swap_rects.append(Rect2(sx0 + float(j) * (sw + sgap), sy, sw, sh))
			var skip_w := minf(320.0, safe.size.x - 16.0)
			skip_rect = Rect2(floorf(safe.position.x + (safe.size.x - skip_w) * 0.5), safe.end.y - foot_h + 2.0, skip_w, 42.0)
	else:
		var skip_w := minf(336.0, safe.size.x - 16.0)
		skip_rect = Rect2(floorf(safe.position.x + (safe.size.x - skip_w) * 0.5), safe.end.y - foot_h + 2.0, skip_w, 36.0 if short_land else 42.0)
	return {"safe": safe, "portrait": portrait, "short_land": short_land, "hdr_h": hdr_h, "slots": slots, "swap_rects": swap_rects, "skip_rect": skip_rect}


static func draw_modal(cv: Control, s: Dictionary) -> void:
	var scrim := float(s["scrim_alpha"])
	if scrim <= 0.005:
		return
	cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(INK, scrim))
	if not bool(s["modal_active"]):
		return
	var font := cv.get_theme_default_font()
	var lay: Dictionary = s["layout"]
	var safe: Rect2 = lay["safe"]
	var portrait := bool(lay["portrait"])
	var short_land := bool(lay["short_land"])
	var snap: Dictionary = s["snapshot"]

	cv.draw_rect(Rect2(safe.position.x, safe.position.y, safe.size.x, 2.0), Color(KLEIN, 0.88))
	var hdr := Rect2(safe.position.x, safe.position.y + 2.0, safe.size.x, float(lay["hdr_h"]) - 2.0)
	cv.draw_rect(hdr, Color("0d1322", 0.90))
	cv.draw_rect(hdr, Color(KLEIN, 0.42), false, 1.0)

	var pull := int(snap.get("draft_pulls_this_wave", 1))
	var cmax := int(snap.get("draft_charges_max", 2))
	var wave := int(snap.get("wave", 2))
	var ext := bool(snap.get("extraction_active", false))
	var title_txt := "策令征调 // %s · 第 %d/%d 抽" % ["归航终局" if ext else ("W%d" % wave), pull, cmax]
	cv.draw_string(font, Vector2(hdr.position.x + 12.0, hdr.position.y + (21.0 if short_land else (24.0 if portrait else 31.0))),
		title_txt, HORIZONTAL_ALIGNMENT_LEFT, safe.size.x * (0.94 if portrait else 0.45), 13 if short_land else 16, Color("f4f1ea"))

	var rolled: Dictionary = s["rolled_odds"]
	var odds: Dictionary = rolled if not rolled.is_empty() else (snap.get("draft_preview_odds", {}) as Dictionary)
	var pity := int(snap.get("draft_pity_counter", 0))
	var pmax := maxi(1, int(snap.get("draft_pity_threshold", 3)))
	var res := int(snap.get("draft_resonance_milli", 0))
	var rcap := maxi(1, int(snap.get("draft_resonance_cap_milli", 300)))
	var pity_hit := bool(s["pity_triggered"])

	var ty := hdr.position.y + (21.0 if short_land else (54.0 if portrait else 31.0))
	var tx := hdr.position.x + (12.0 if portrait else safe.size.x * 0.42)
	var tw := safe.size.x - (24.0 if portrait else safe.size.x * 0.43)
	var fsz := 10 if (portrait or short_land) else 12
	cv.draw_string(font, Vector2(tx, ty), "素%d%%  紫%d%%  金%d%%" % [int(odds.get("WHITE", 620)) / 10, int(odds.get("PURPLE", 300)) / 10, int(odds.get("GOLD", 80)) / 10],
		HORIZONTAL_ALIGNMENT_LEFT, tw * 0.44, fsz, GOLD_HI)
	var ptxt := "★曜金保底!" if pity_hit else ("保底 %d/%d" % [pity, pmax])
	cv.draw_string(font, Vector2(tx + tw * 0.42, ty), ptxt, HORIZONTAL_ALIGNMENT_LEFT, tw * 0.28, fsz, GOLD if (pity_hit or pity >= pmax - 1) else Color("c9d3e8"))
	var pip_x := tx + tw * 0.42 + (54.0 if portrait else 68.0)
	for k in pmax:
		cv.draw_rect(Rect2(pip_x + float(k) * 10.0, ty - 9.0, 7.0, 7.0), GOLD if (pity_hit or k < pity) else Color("2a344c"))
	cv.draw_string(font, Vector2(tx + tw * 0.72, ty), "热谐振 %d/%d" % [res, rcap],
		HORIZONTAL_ALIGNMENT_RIGHT, tw * 0.28, fsz, Color("7ce8ff") if res >= 100 else Color("9db2d6"))

	var swap_rects: Array = lay["swap_rects"]
	var hand: Array = snap.get("cards_hand", []) as Array
	var pending := int(s["pending_pick_slot"])
	var defs: Dictionary = s["card_defs"]
	if not swap_rects.is_empty():
		if not short_land:
			var btxt := "手牌已满 (4/4) · " + ("点选下方槽位替换 [%d号候选]" % (pending + 1) if pending >= 0 else "先点选上方策令，再选下方替换槽位")
			cv.draw_string(font, Vector2(safe.position.x, (swap_rects[0] as Rect2).position.y - 6.0), btxt, HORIZONTAL_ALIGNMENT_CENTER, safe.size.x, 12, GOLD if pending >= 0 else Color("d6def2"))
		for j in mini(hand.size(), swap_rects.size()):
			var sr: Rect2 = swap_rects[j]
			var entry: Dictionary = hand[j]
			DirectiveCardStyle.draw_compact_token(cv, sr, defs.get(int(entry.get("card_id", 0)), {}), entry, {"ready": pending >= 0, "hovered": pending >= 0})
			if pending >= 0:
				cv.draw_rect(sr, GOLD, false, 1.8)

	var skip_rect: Rect2 = lay["skip_rect"]
	var heat := int(snap.get("overload_heat_milli", 0))
	var locked := bool(snap.get("cards_heat_locked", false))
	var skip_txt := "略过 (+100振/-150热)" if short_land else ("略过 (+100谐振)  [Esc]" if (locked or heat <= 0) else "略过 (+100谐振 / -150热)  [Esc]")
	cv.draw_rect(skip_rect, Color("141d32", 0.94))
	cv.draw_rect(skip_rect, Color(KLEIN, 0.85), false, 1.5)
	cv.draw_rect(Rect2(skip_rect.position, Vector2(4.0, skip_rect.size.y)), Color("7ce8ff"))
	cv.draw_string(font, Vector2(skip_rect.position.x, skip_rect.end.y - skip_rect.size.y * 0.34), skip_txt, HORIZONTAL_ALIGNMENT_CENTER, skip_rect.size.x, 12 if short_land else 14, Color("eef4ff"))


static func draw_vfx_back(cv: Control, flip_fx: Array) -> void:
	for fx in flip_fx:
		var p := clampf(float(fx["age"]) / maxf(0.01, float(fx["dur"])), 0.0, 0.999)
		var total := int(fx["frames"])
		var cols := int(fx["cols"])
		var frame := mini(int(floor(p * float(total))), total - 1)
		var src := Rect2(float((frame % cols) * 260 + 2), float(int(floor(float(frame) / float(cols))) * 388 + 2), 256.0, 384.0)
		var sz: Vector2 = fx["size"]
		var pos: Vector2 = fx["pos"]
		cv.draw_texture_rect_region(fx["tex"], Rect2(pos - sz * 0.5, sz), src, Color.WHITE)


static func draw_vfx_front(cv: Control, cutin_age: float, gold_flash: float) -> void:
	if cutin_age >= 0.0:
		var p := clampf(cutin_age / (18.0 / 30.0), 0.0, 0.999)
		var frame := mini(int(floor(p * 18.0)), 17)
		var src := Rect2(float((frame % 4) * 388 + 2), float(int(floor(float(frame) / 4.0)) * 220 + 2), 384.0, 216.0)
		var bh := minf(cv.size.y * 0.55, cv.size.x * 216.0 / 384.0)
		cv.draw_texture_rect_region(AE_CUTIN_TEX, Rect2(0.0, (cv.size.y - bh) * 0.5, cv.size.x, bh), src, Color.WHITE)
	if gold_flash > 0.01:
		cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(GOLD_HI, gold_flash * 0.22))
