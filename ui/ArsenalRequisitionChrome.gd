class_name ArsenalRequisitionChrome
extends RefCounted
## Stateless responsive layout solver, weapon telemetry formatter, Top Loot Banner
## (3D relics + hover tooltips), and AE 2024 VFX sheet renderer for M8 Arsenal Requisition.

const AE_CUTIN_TEX: Texture2D = preload("res://assets/vfx/reward/ae_reward_armory_cutin.png")
const AE_LOOT_TEX: Texture2D = preload("res://assets/vfx/reward/ae_reward_loot_drop.png")
const AE_CAST_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_cast_burst.png")
const Guide := preload("res://ui/BuildGuide.gd")

const KLEIN := Color("0e2eff"); const GOLD := Color("f5c451"); const GOLD_HI := Color("fff1be")
const INK := Color("070a12"); const PANEL_BG := Color("0d1322", 0.92)
const PAPER_HI := Color("f4f1ea"); const SUB_TXT := Color("a8b8d6")

static var _relic_tex_cache := {}
static var _mod_tex_cache := {}


static func relic_tex(rid: int) -> Texture2D:
	if _relic_tex_cache.has(rid):
		return _relic_tex_cache[rid]
	var path := "res://assets/relics/relic_%d.png" % rid
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_relic_tex_cache[rid] = tex
	return tex


static func module_tex(mid: int) -> Texture2D:
	var key := "mod_%d" % mid
	if _mod_tex_cache.has(key):
		return _mod_tex_cache[key]
	var path := "res://assets/modules/%s.png" % key
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_mod_tex_cache[key] = tex
	return tex


static func module_back_tex() -> Texture2D:
	if _mod_tex_cache.has("module_back"):
		return _mod_tex_cache["module_back"]
	var path := "res://assets/modules/module_back.png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_mod_tex_cache["module_back"] = tex
	return tex


static func format_weapon_stats(spec: Dictionary, short := false) -> String:
	var parts := PackedStringArray()
	match str(spec.get("role", "")):
		"TIER_0_SOURCE":
			var dmg := int(spec.get("aura_dmg_bonus_milli", 0)) / 10
			var cost := int(spec.get("start_wave_wall_cost", 0))
			if cost > 0:
				parts.append("伤+%d%%" % dmg); parts.append("献祭%dHP" % cost)
			else:
				parts.append("通电%d格" % int(spec.get("power_reach", 1)))
				if dmg > 0:
					parts.append("伤+%d%%" % dmg)
		"TIER_1_CATALYST":
			var dmg := int(spec.get("aura_dmg_bonus_milli", 0)) / 10
			var haste := int(spec.get("aura_haste_milli", 0)) / 10
			var crit := int(spec.get("aura_crit_rate_milli", 0)) / 10
			var cdmg := int(spec.get("aura_crit_dmg_milli", 0)) / 10
			var pen := int(spec.get("aura_armor_pen_milli", 0)) / 10
			var slow := int(spec.get("aura_slow_milli", 0)) / 10
			if pen > 0: parts.append(("穿+%d%%" if short else "穿甲+%d%%") % pen)
			if haste > 0: parts.append("速+%d%%" % haste)
			if crit > 0: parts.append("暴+%d%%" % crit)
			if cdmg > 0: parts.append("暴伤+%d%%" % cdmg)
			if dmg > 0: parts.append(("增伤+%d%%" if parts.is_empty() else "伤+%d%%") % dmg)
			if slow > 0: parts.append(("缓%d%%" % slow) if short else ("缓%d%% %.0fs" % [slow, float(int(spec.get("aura_slow_ticks", 0))) / 20.0]))
		"TIER_1_REFINER":
			parts.append("精炼+%d/波" % int(spec.get("refine_stacks_per_wave", 1)))
			var espeed := int(spec.get("enemy_speed_bonus_milli", 0)) / 10
			if espeed > 0: parts.append("敌速+%d%%" % espeed)
			elif not short: parts.append("邻格奇物")
		"TIER_2_TURRET":
			var pen := int(spec.get("base_armor_pen_milli", 0)) / 10
			var crit := int(spec.get("base_crit_rate_milli", 0)) / 10
			var slow := int(spec.get("slow_milli", 0)) / 10
			var ramp := int(spec.get("kill_ramp_dmg_milli", 0)) / 10
			var targets := int(spec.get("splash_targets", 1))
			parts.append("伤%d" % int(spec.get("base_damage", 0)))
			parts.append("%.1fs" % (float(int(spec.get("base_interval_ticks", 20))) / 20.0))
			if pen >= 20: parts.append("穿%d%%" % pen)
			elif slow > 0: parts.append("缓%d%%" % slow)
			elif ramp > 0 and not short: parts.append("杀+%d%%" % ramp)
			elif crit >= 10 and not short: parts.append("暴%d%%" % crit)
			parts.append(("%d链电" if str(spec.get("code", "")) == "ARC_COIL_SPIRE" else "%d目标") % targets)
	return " · ".join(parts)


static func build_recommendation(mid: int, hint: Dictionary, snapshot: Dictionary, module_map: Dictionary) -> Dictionary:
	var path_name := Guide.path(mid)
	var c := int(hint.get("cell", -1))
	if c < 0:
		return {"linked": false, "action": "暂存备选", "delta": path_name, "path": path_name}
	var coord := "%s%d" % [char(65 + c % 8), c / 8 + 1]
	var action := "放入 %s" % coord
	if bool(hint.get("replace", false)):
		var old_name := ""
		for item in snapshot.get("grid", []):
			if int(item.get("cell", -1)) == c:
				old_name = str(module_map.get(int(item.get("template_id", 0)), {}).get("name", ""))
				break
		action = ("换下%s · %s" % [old_name, coord]) if not old_name.is_empty() else ("换入 %s" % coord)
	var gain := PackedStringArray()
	var gval := int(hint.get("gain", 0)); var pair := int(hint.get("pair", 0))
	var dps := int(hint.get("dps", 0)); var splash := int(hint.get("splash", 0))
	if gval > 0: gain.append("精炼 +%d" % gval)
	if pair > 0: gain.append("成双 +%d" % pair)
	if splash > 0 and (dps <= 0 or splash > dps):
		gain.append("群伤 %+.1f" % (float(splash) / 1000.0))
	elif dps != 0:
		gain.append("DPS %+.1f" % (float(dps) / 1000.0))
	elif splash != 0:
		gain.append("群伤 %+.1f" % (float(splash) / 1000.0))
	if gval < 0 and gain.is_empty(): gain.append("精炼 %d" % gval)
	return {"linked": true, "action": action, "delta": " · ".join(gain) if not gain.is_empty() else path_name, "path": path_name}


static func compute_layout(size: Vector2, insets: Dictionary, relic_count: int) -> Dictionary:
	var left := float(insets.get("left", 0)); var right := float(insets.get("right", 0))
	var top := float(insets.get("top", 0)); var bottom := float(insets.get("bottom", 0))
	var safe := Rect2(left + 8.0, top + 6.0, maxf(280.0, size.x - left - right - 16.0), maxf(280.0, size.y - top - bottom - 12.0))
	var portrait := size.y > size.x * 1.05
	var short_land := (not portrait) and safe.size.y < 460.0
	var hdr_h := 52.0 if short_land else (104.0 if portrait else 88.0)
	var foot_h := 22.0 if short_land else (28.0 if portrait else 34.0)
	var hdr_rect := Rect2(safe.position.x, safe.position.y, safe.size.x, hdr_h)
	var foot_rect := Rect2(safe.position.x, safe.end.y - foot_h, safe.size.x, foot_h)

	var area_top := hdr_rect.end.y + (6.0 if short_land else 14.0)
	var area_bot := foot_rect.position.y - (6.0 if short_land else 12.0)
	var avail_h := maxf(160.0, area_bot - area_top)
	var slots: Array[Rect2] = []
	var ratio := 300.0 / 440.0
	if portrait and safe.size.x < 600.0:
		var gap := 10.0 if safe.size.x < 440.0 else 14.0
		var max_ch := floorf((avail_h - gap) * 0.5)
		var max_cw := floorf((safe.size.x - gap) * 0.5)
		var cw := minf(max_cw, minf(264.0, floorf(max_ch * ratio)))
		var ch := floorf(cw / ratio)
		var y0 := floorf(area_top + maxf(0.0, (avail_h - (ch * 2.0 + gap)) * 0.5))
		var rx := floorf(safe.position.x + (safe.size.x - (cw * 2.0 + gap)) * 0.5)
		slots = [Rect2(rx, y0, cw, ch), Rect2(rx + cw + gap, y0, cw, ch),
			Rect2(floorf(safe.position.x + (safe.size.x - cw) * 0.5), y0 + ch + gap, cw, ch)]
	else:
		var gap := 28.0 if (not portrait and not short_land) else (14.0 if short_land else 12.0)
		var max_cw := floorf((safe.size.x - gap * 2.0) / 3.0)
		var ch := clampf(avail_h, 170.0, 284.0 if short_land else 440.0)
		var cw := minf(max_cw, floorf(ch * ratio))
		ch = floorf(cw / ratio)
		var x0 := floorf(safe.position.x + (safe.size.x - (cw * 3.0 + gap * 2.0)) * 0.5)
		var y0 := floorf(area_top + maxf(0.0, (avail_h - ch) * 0.5))
		slots = [Rect2(x0, y0, cw, ch), Rect2(x0 + cw + gap, y0, cw, ch), Rect2(x0 + (cw + gap) * 2.0, y0, cw, ch)]

	var relic_rects: Array[Rect2] = []
	var n := maxi(0, relic_count)
	if n > 0:
		if portrait:
			var ry := hdr_rect.position.y + 42.0; var rh := hdr_rect.end.y - ry - 6.0
			var rgap := 6.0 if hdr_rect.size.x < 440.0 else 8.0
			var rx := hdr_rect.position.x + 70.0
			var avail_rw := hdr_rect.end.x - rx - 8.0
			var rw := minf(224.0, floorf((avail_rw - rgap * float(n - 1)) / float(n)))
			for i in n:
				relic_rects.append(Rect2(rx + float(i) * (rw + rgap), ry, rw, rh))
		else:
			var rh := 40.0 if short_land else 62.0; var ry := hdr_rect.position.y + (hdr_rect.size.y - rh) * 0.5
			var rgap := 5.0 if short_land else (8.0 if n >= 3 else 10.0)
			var rw := (152.0 if short_land else 192.0) if n <= 2 else (126.0 if short_land else 172.0)
			var rx := hdr_rect.end.x - (float(n) * rw + float(n - 1) * rgap) - 10.0
			for i in n:
				relic_rects.append(Rect2(rx + float(i) * (rw + rgap), ry, rw, rh))

	return {"safe": safe, "portrait": portrait, "short_land": short_land,
		"hdr_rect": hdr_rect, "foot_rect": foot_rect, "slots": slots, "relic_rects": relic_rects}


static func draw_chrome(cv: Control, s: Dictionary) -> void:
	var lay: Dictionary = s["layout"]
	if lay.is_empty():
		return
	var font := cv.get_theme_default_font()
	var hdr: Rect2 = lay["hdr_rect"]; var foot: Rect2 = lay["foot_rect"]
	var portrait := bool(lay["portrait"]); var short_land := bool(lay["short_land"])

	cv.draw_rect(Rect2(hdr.position.x, hdr.position.y, hdr.size.x, 2.5), Color(KLEIN, 0.94))
	cv.draw_rect(Rect2(hdr.position.x, hdr.position.y + 2.5, hdr.size.x, hdr.size.y - 2.5), PANEL_BG)
	cv.draw_rect(hdr, Color(KLEIN, 0.45), false, 1.0)
	cv.draw_rect(Rect2(hdr.position.x, hdr.position.y + 2.5, 4.0, hdr.size.y - 2.5), GOLD)

	var title := str(s["title_text"])
	var left_w := hdr.size.x - 20.0 if portrait else (hdr.size.x * 0.48)
	if portrait:
		cv.draw_string(font, Vector2(hdr.position.x + 12.0, hdr.position.y + 28.0), title, HORIZONTAL_ALIGNMENT_LEFT, left_w, 15, PAPER_HI)
		cv.draw_line(Vector2(hdr.position.x + 10.0, hdr.position.y + 37.0), Vector2(hdr.end.x - 10.0, hdr.position.y + 37.0), Color(KLEIN, 0.35), 1.0)
	elif short_land:
		cv.draw_string(font, Vector2(hdr.position.x + 12.0, hdr.position.y + 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, left_w, 14, PAPER_HI)
		cv.draw_string(font, Vector2(hdr.position.x + 12.0, hdr.position.y + 42.0), "ARSENAL REQUISITION // 择1件入库 · 金点推荐位", HORIZONTAL_ALIGNMENT_LEFT, left_w, 10, SUB_TXT)
	else:
		cv.draw_string(font, Vector2(hdr.position.x + 16.0, hdr.position.y + 24.0), "ARSENAL REQUISITION // 战后武装征调", HORIZONTAL_ALIGNMENT_LEFT, left_w, 11, GOLD)
		cv.draw_string(font, Vector2(hdr.position.x + 16.0, hdr.position.y + 52.0), title, HORIZONTAL_ALIGNMENT_LEFT, left_w, 20, PAPER_HI)
		cv.draw_string(font, Vector2(hdr.position.x + 16.0, hdr.position.y + 74.0), "择 1 件武装收入暂存栏 · 金点标记模拟推荐落格 · 奇物已入暂存，上阵后方可带出", HORIZONTAL_ALIGNMENT_LEFT, left_w + 48.0, 11, SUB_TXT)

	var relics: Array = s["dropped_relics"]; var rrects: Array = lay["relic_rects"]
	var relic_map: Dictionary = s["relic_map"]; var scales: Array = s["relic_scales"]
	var hover_relic := int(s["hover_relic"])
	if relics.is_empty():
		cv.draw_string(font, Vector2(hdr.position.x + 12.0 if portrait else hdr.end.x - 240.0, hdr.position.y + (74.0 if portrait else hdr.size.y * 0.58)),
			"本波无奇物掉落 · 专注扩编武装", HORIZONTAL_ALIGNMENT_LEFT if portrait else HORIZONTAL_ALIGNMENT_RIGHT, 224.0, 11, SUB_TXT)
	else:
		if portrait:
			var tag_r := Rect2(hdr.position.x + 8.0, hdr.position.y + 42.0, 56.0, hdr.size.y - 48.0)
			cv.draw_rect(tag_r, Color("241c0d", 0.90)); cv.draw_rect(tag_r, Color(GOLD, 0.65), false, 1.0)
			cv.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 22.0), "已获奇物", HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 10, GOLD)
			cv.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 39.0), "%d 件" % relics.size(), HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 11, GOLD_HI)
		elif not rrects.is_empty():
			var lx := (rrects[0] as Rect2).position.x - 82.0
			cv.draw_string(font, Vector2(lx, hdr.position.y + (23.0 if short_land else 38.0)), "已获奇物", HORIZONTAL_ALIGNMENT_RIGHT, 74.0, 11 if short_land else 12, GOLD)
			cv.draw_string(font, Vector2(lx, hdr.position.y + (39.0 if short_land else 58.0)), "上阵方可带出", HORIZONTAL_ALIGNMENT_RIGHT, 74.0, 9 if short_land else 10, SUB_TXT)
		for i in mini(relics.size(), rrects.size()):
			var sc := float(scales[i]) if i < scales.size() else 1.0
			if sc <= 0.02:
				continue
			var rid := int(relics[i]); var rr: Rect2 = rrects[i]; var hov := (i == hover_relic)
			cv.draw_rect(rr, Color("1d1912", 0.96) if hov else Color("141722", 0.92))
			cv.draw_rect(rr, GOLD_HI if hov else Color(GOLD, 0.72), false, 1.6 if hov else 1.1)
			var slot_w := minf(rr.size.y - 4.0, 34.0 if (portrait or short_land) else 46.0)
			var isz := slot_w * clampf(sc, 0.2, 1.16)
			var ic := Vector2(rr.position.x + slot_w * 0.5 + 4.0, rr.get_center().y)
			var tex := relic_tex(rid)
			if tex != null:
				cv.draw_texture_rect(tex, Rect2(ic - Vector2.ONE * (isz * 0.5), Vector2.ONE * isz), false)
			var spec: Dictionary = relic_map.get(rid, {}); var tx := rr.position.x + slot_w + 8.0; var tw := maxf(24.0, rr.end.x - tx - 4.0)
			var f_name := 11 if (portrait or short_land) else 13
			var f_sub := 9 if (portrait or short_land) else 10
			cv.draw_string(font, Vector2(tx, rr.position.y + rr.size.y * 0.44), str(spec.get("name", "奇物")), HORIZONTAL_ALIGNMENT_LEFT, tw, f_name, GOLD_HI)
			var base_v := int(spec.get("base_value", 0)); var ref_pct := int(spec.get("refine_bonus_per_stack_milli", 0)) / 10
			var sub_txt := "估值 %d · +%d%%/层" % [base_v, ref_pct]
			if font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub).x > tw:
				sub_txt = "%d · +%d%%/层" % [base_v, ref_pct]
				if font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub).x > tw:
					f_sub = 8
			cv.draw_string(font, Vector2(tx, rr.position.y + rr.size.y * 0.80), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, tw, f_sub, SUB_TXT)

	cv.draw_rect(foot, Color("0c1220", 0.84)); cv.draw_rect(foot, Color(KLEIN, 0.36), false, 1.0)
	var intro := bool(s["intro_playing"])
	var ftxt := "武装库开仓中 · 点击任意位置或按键可跳过演出" if intro else ("点选武装或按 [1 / 2 / 3] 收入暂存栏 · 悬停奇物查看属性" if not portrait else "点选 1 件武装收入暂存栏 · 金点为推荐落格")
	cv.draw_string(font, Vector2(foot.position.x, foot.end.y - foot.size.y * 0.28), ftxt, HORIZONTAL_ALIGNMENT_CENTER, foot.size.x, 10 if short_land else (11 if portrait else 12), GOLD_HI if intro else SUB_TXT)


static func draw_relic_tooltip(cv: Control, s: Dictionary) -> void:
	var lay: Dictionary = s["layout"]
	if lay.is_empty():
		return
	var relics: Array = s["dropped_relics"]; var rrects: Array = lay["relic_rects"]
	var hover_relic := int(s["hover_relic"])
	if hover_relic < 0 or hover_relic >= mini(relics.size(), rrects.size()):
		return
	var font := cv.get_theme_default_font()
	var relic_map: Dictionary = s["relic_map"]
	var spec: Dictionary = relic_map.get(int(relics[hover_relic]), {}); var rr: Rect2 = rrects[hover_relic]
	var safe: Rect2 = lay["safe"]
	var tip_w := minf(320.0, safe.size.x - 16.0)
	var tr := Rect2(clampf(rr.get_center().x - tip_w * 0.5, safe.position.x + 4.0, safe.end.x - tip_w - 4.0), rr.end.y + 8.0, tip_w, 74.0)
	cv.draw_rect(Rect2(tr.position + Vector2(3.0, 4.0), tr.size), Color(INK, 0.55))
	cv.draw_rect(tr, Color("0a0e17", 0.97)); cv.draw_rect(tr, GOLD, false, 1.6)
	cv.draw_rect(Rect2(tr.position, Vector2(4.0, tr.size.y)), GOLD)
	cv.draw_string(font, Vector2(tr.position.x + 12.0, tr.position.y + 21.0), "%s  //  基础 %d 灵髓" % [str(spec.get("name", "")), int(spec.get("base_value", 0))], HORIZONTAL_ALIGNMENT_LEFT, tip_w - 22.0, 12, GOLD_HI)
	cv.draw_multiline_string(font, Vector2(tr.position.x + 12.0, tr.position.y + 39.0), str(spec.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, tip_w - 22.0, 11, 3, PAPER_HI)


static func draw_vfx_back(cv: Control, flip_fx: Array, cast_fx: Array) -> void:
	for fx in flip_fx:
		var total := int(fx["frames"]); var cols := int(fx["cols"])
		var frame := mini(int(floor(clampf(float(fx["age"]) / maxf(0.01, float(fx["dur"])), 0.0, 0.999) * float(total))), total - 1)
		var src := Rect2(float((frame % cols) * 260 + 2), float(int(floor(float(frame) / float(cols))) * 388 + 2), 256.0, 384.0)
		cv.draw_texture_rect_region(fx["tex"], Rect2(Vector2(fx["pos"]) - Vector2(fx["size"]) * 0.5, Vector2(fx["size"])), src, Color.WHITE)
	for cfx in cast_fx:
		var frame := mini(int(floor(clampf(float(cfx["age"]) / maxf(0.01, float(cfx["dur"])), 0.0, 0.999) * 18.0)), 17)
		var src := Rect2(float((frame % 6) * 324 + 2), float(int(floor(float(frame) / 6.0)) * 324 + 2), 320.0, 320.0)
		var sz := float(cfx["size"])
		cv.draw_texture_rect_region(AE_CAST_TEX, Rect2(Vector2(cfx["pos"]) - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), src, Color(cfx["color"], 0.96))


static func draw_vfx_front(cv: Control, cutin_age: float, loot_fx: Array, cast_fx: Array, gold_flash: float, tip_state: Dictionary) -> void:
	if cutin_age >= 0.0:
		var frame := mini(int(floor(clampf(cutin_age / (18.0 / 30.0), 0.0, 0.999) * 18.0)), 17)
		var src := Rect2(float((frame % 4) * 388 + 2), float(int(floor(float(frame) / 4.0)) * 220 + 2), 384.0, 216.0)
		var bh := minf(cv.size.y * 0.72, cv.size.x * 216.0 / 384.0)
		cv.draw_texture_rect_region(AE_CUTIN_TEX, Rect2(0.0, (cv.size.y - bh) * 0.5, cv.size.x, bh), src, Color.WHITE)
	for lfx in loot_fx:
		var frame := mini(int(floor(clampf(float(lfx["age"]) / maxf(0.01, float(lfx["dur"])), 0.0, 0.999) * 16.0)), 15)
		var src := Rect2(float((frame % 4) * 164 + 2), float(int(floor(float(frame) / 4.0)) * 164 + 2), 160.0, 160.0)
		var sz := float(lfx["size"])
		cv.draw_texture_rect_region(AE_LOOT_TEX, Rect2(Vector2(lfx["pos"]) - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), src, Color.WHITE)
	for cfx in cast_fx:
		var p := clampf(float(cfx["age"]) / 0.24, 0.0, 1.0)
		if p < 1.0:
			var a := (1.0 - p) * (1.0 - p)
			var rad := lerpf(34.0, float(cfx["size"]) * 0.48, 1.0 - (1.0 - p) * (1.0 - p))
			cv.draw_arc(Vector2(cfx["pos"]), rad, 0.0, TAU, 40, Color(cfx["color"], a * 0.85), 2.8, true)
	if gold_flash > 0.01:
		cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(GOLD_HI, gold_flash * 0.22))
	draw_relic_tooltip(cv, tip_state)
