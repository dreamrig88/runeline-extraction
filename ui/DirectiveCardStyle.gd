class_name DirectiveCardStyle
extends RefCounted
## Shared M7 card palette tokens, Blender 3D texture cache, redline copy, and compact rail token renderer.

const RARITY_CN := {"WHITE": "素印", "PURPLE": "紫曜", "GOLD": "曜金"}
const RARITY_TIER := {"WHITE": "I", "PURPLE": "II", "GOLD": "III"}
const TARGET_CN := {
	"TURRET": "单炮", "CELL": "阵格", "GRID_ANY": "任选格",
	"ENEMY": "敌群", "GLOBAL": "全局", "SOURCE": "源格",
}
const REDLINE_NOTE := {
	"VENT_PURGE": "泄360热 · 缓速50% 3.25s",
	"RELAY_PULSE": "支路急速+38% · 4.5s",
	"OVERCLOCK_BURST": "附+22%伤 · 延至3.75s",
	"FOCUS_MARK": "+22%增伤 · 下发必暴",
	"PRISM_REFRACT": "齐射目标+2 · 4.5s",
	"ARMOR_BREACH": "+55%穿甲 · 下发必暴",
	"ECHO_VOLLEY": "幻影追击85% · 4.5s",
	"THERMAL_CONDUIT": "转伤65%/穿45% · 保炽",
	"PHANTOM_BRIDGE": "延至8.0s · +20%增伤",
	"RESONANCE_SIGIL": "+35%伤 · 70%减CD电爆",
	"FORGE_AMPLIFY": "四邻+45%伤 · +40%暴",
	"APEX_ORBITAL": "+150%终焉伤 · 目标+3 · 6s",
	"ASTRAL_BUS": "每格+22%(10格) · +60%速",
	"STASIS_SHATTER": "6500廊道 · 3s · 170%伤",
	"ASH_PROTOCOL": "延至5s · +65%速 · 降200热",
}
const SERIAL_INDEX := {
	700001: 1, 700002: 2, 700003: 3, 700101: 4, 700102: 5, 700103: 6,
	700201: 7, 700202: 8, 700203: 9, 700204: 10, 700205: 11,
	700301: 12, 700302: 13, 700303: 14, 700304: 15,
}

const REJECT_TEXT := {
	"CARD_LOCKED": "策令系统将在第 2 波解锁", "CARD_NOT_IN_HAND": "该策令已不在手中",
	"CARD_TARGET_MISMATCH": "策令目标类型不匹配", "CARD_BAD_TARGET": "无效的目标格位",
	"CARD_NO_TARGET": "当前战场没有可锁定目标", "CARD_SOURCE_OFFLINE": "目标模块已熔断断电",
	"CARD_OVERHEAT": "出牌热量将超过 100% · 请先散热或泄压", "CARD_NOTHING_TO_VENT": "热量不足 15.0% · 无需泄压",
	"CARD_WALL_TOO_LOW": "城门生命不足 · 无法施放", "CARD_WAVE_LIMIT": "本波该策令施放次数已达上限",
	"CARD_RECYCLE_COOLDOWN": "回炉冷却中 · 请稍候", "CARD_GCD": "策令调谐间隔中",
	"DRAFT_ACTIVE": "请先完成当前策令征调", "DRAFT_NOT_OPEN": "当前没有进行中的征调",
	"DRAFT_NO_CHARGES": "本波征调次数已用尽", "DRAFT_BAD_SLOT": "无效的征调候选槽位",
	"DRAFT_HAND_FULL": "手牌已满 4/4 · 请选择替换槽位", "DRAFT_BAD_REPLACE_SLOT": "无效的替换手牌槽位",
}

const PALETTE := {
	"WHITE": {
		"tier": 0.0, "bg": Color("edf0f5"), "bg_rl": Color("fbf1e3"),
		"well": Color("dfe4ec"), "rule": Color("131a29", 0.24),
		"accent": Color("1430ff"), "title": Color("131a29"),
		"sub": Color("475569"), "body": Color("1a2335"),
		"pill_bg": Color("131a29"), "pill_fg": Color("edf0f5"), "pill_bd": Color("1430ff"),
		"rim": Color("3f4c63"), "glow": Color("2f5bff"),
	},
	"PURPLE": {
		"tier": 1.0, "bg": Color("191e2e"), "bg_rl": Color("241a2b"),
		"well": Color("0e111b"), "rule": Color("b896ff", 0.34),
		"accent": Color("b896ff"), "title": Color("f0f3f7"),
		"sub": Color("a296c4"), "body": Color("dcd6ec"),
		"pill_bg": Color("241942"), "pill_fg": Color("e2d4ff"), "pill_bd": Color("7b4eff"),
		"rim": Color("7b4eff"), "glow": Color("7b4eff"),
	},
	"GOLD": {
		"tier": 2.0, "bg": Color("131a29"), "bg_rl": Color("221418"),
		"well": Color("0b101b"), "rule": Color("d4982a", 0.48),
		"accent": Color("f5c451"), "title": Color("fff6dc"),
		"sub": Color("c2b082"), "body": Color("efe6cf"),
		"pill_bg": Color("2a1f0a"), "pill_fg": Color("f5c451"), "pill_bd": Color("d4982a"),
		"rim": Color("d4982a"), "glow": Color("d4982a"),
	},
}
const COOL_BG := Color("113447")
const COOL_FG := Color("9ce3ff")
const COOL_BD := Color("2a7fa8")
const REDLINE_COL := Color("d12638")
const KLEIN := Color("1430ff")

static var _tex_cache := {}


static func get_tex(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := "res://assets/cards/%s.png" % key
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[key] = tex
	return tex


static func frame_tex(rarity: String) -> Texture2D:
	return get_tex("frame_%s" % rarity.to_lower())


static func seal_tex(rarity: String) -> Texture2D:
	return get_tex("seal_%s" % rarity.to_lower())


static func emblem_tex(slug: String) -> Texture2D:
	return null if slug.is_empty() else get_tex("emblem_%s" % slug)


static func back_tex() -> Texture2D:
	return get_tex("card_back")


static func redline_summary(def: Dictionary) -> String:
	var code := str(def.get("code", ""))
	if REDLINE_NOTE.has(code):
		return str(REDLINE_NOTE[code])
	var rl_dur := int(def.get("redline_duration_ticks", 0))
	return "红区强化 · %.1fs" % (float(rl_dur) / 20.0) if rl_dur > 0 else "红区强化"


static func draw_compact_token(cv: Control, r: Rect2, def: Dictionary, entry: Dictionary, opts: Dictionary = {}) -> void:
	var font := cv.get_theme_default_font()
	var rarity := str(def.get("rarity", entry.get("rarity", "WHITE")))
	var pal: Dictionary = PALETTE.get(rarity, PALETTE["WHITE"])
	var rl := bool(opts.get("redline", entry.get("redline_active", false)))
	var aimed := bool(opts.get("aimed", false))
	var hovered := bool(opts.get("hovered", false))
	var ready := bool(opts.get("ready", true))
	var blocked := bool(opts.get("blocked", false))
	var gcd_frac := float(opts.get("gcd_frac", 0.0))
	var hotkey := str(opts.get("hotkey", ""))
	var is_lock := str(def.get("code", "")) == "ASH_PROTOCOL"
	var delta := int(entry.get("redline_heat_delta", def.get("redline_heat_delta_milli", 0)) if rl else entry.get("heat_delta", def.get("heat_delta_milli", 0)))
	var narrow := r.size.x < 86.0
	var cut := 5.0 if narrow else 7.0
	var poly := PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])
	var sh := PackedVector2Array()
	for pt in poly:
		sh.append(pt + Vector2(2.0, 3.0))
	cv.draw_colored_polygon(sh, Color("070a12", 0.42 if aimed else 0.24))
	cv.draw_colored_polygon(poly, pal["bg_rl"] if rl else pal["bg"])

	var accent: Color = pal["accent"]
	cv.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - cut - 1.0, 3.5), accent)
	if hovered or aimed:
		cv.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 5.0, r.size.x - 4.0, 10.0), Color(accent, 0.14))

	var etex := emblem_tex(str(def.get("emblem", "")))
	var htxt := "锁950" if is_lock else (("▽%d" % absi(delta)) if delta < 0 else ("+%d" % delta))
	var pbg: Color = REDLINE_COL if blocked else (COOL_BG if delta < 0 else pal["pill_bg"])
	var pfg: Color = Color.WHITE if blocked else (COOL_FG if delta < 0 else pal["pill_fg"])
	var pleft := int(entry.get("plays_left", -1))
	var luid := int(entry.get("loadout_uid", 0))
	var lins := bool(entry.get("loadout_insured", false))
	var l_bw := (18.0 if (narrow or lins) else 30.0) if luid > 0 else 0.0
	if narrow:
		if etex != null:
			var esz := clampf(r.size.x * 0.44, 24.0, 34.0)
			cv.draw_texture_rect(etex, Rect2(r.position.x + (r.size.x - esz) * 0.5, r.position.y + 7.0, esz, esz), false)
		cv.draw_string(font, Vector2(r.position.x + 2.0, r.position.y + 53.0), str(def.get("short_name", "策令")),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, 12, pal["title"])
		var pr := Rect2(r.position.x + 5.0, r.end.y - 20.0, r.size.x - 10.0, 16.0)
		cv.draw_rect(pr, pbg)
		cv.draw_string(font, Vector2(pr.position.x, pr.end.y - 3.0), htxt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11 if is_lock else 10, pfg)
		if pleft >= 0:
			var ly := r.position.y + (24.0 if (luid > 0 and rl and not blocked) else 6.0)
			var lr := Rect2(r.position.x + 2.0, ly, 27.0, 16.0)
			cv.draw_rect(lr, Color("0d1320", 0.92))
			cv.draw_rect(lr, REDLINE_COL if pleft == 0 else accent, false, 1.0)
			cv.draw_string(font, Vector2(lr.position.x, lr.end.y - 3.0), "余%d" % pleft, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x, 11, REDLINE_COL if pleft == 0 else Color.WHITE)
	else:
		var esz := clampf(r.size.y * (0.40 if r.size.x < 108.0 else 0.46), 27.0, 38.0)
		var well := Rect2(r.position.x + 5.0, r.position.y + 9.0, esz + 4.0, esz + 4.0)
		cv.draw_rect(well, Color(pal["well"], 0.92))
		cv.draw_rect(well, Color(accent, 0.42), false, 1.0)
		if etex != null:
			cv.draw_texture_rect(etex, well.grow(-2.0), false)
		var stex := seal_tex(rarity)
		if stex != null:
			cv.draw_texture_rect(stex, Rect2(well.position - Vector2(2.0, 2.0), Vector2(14.0, 14.0)), false)
		var tx := well.end.x + 4.0
		var tw := r.end.x - tx - 4.0
		var right_res := (18.0 if (rl and not blocked) else 0.0) + (l_bw + 3.0 if luid > 0 else 0.0)
		cv.draw_string(font, Vector2(tx, r.position.y + 22.0), str(def.get("short_name", "策令")),
			HORIZONTAL_ALIGNMENT_LEFT, maxf(24.0, tw - right_res), 13 if r.size.x >= 106.0 else 12, pal["title"])
		var pw := clampf(tw - 28.0, 32.0, 44.0) if pleft >= 0 else minf(tw, 48.0)
		var pr := Rect2(tx, r.position.y + 26.0, pw, 16.0)
		cv.draw_rect(pr, pbg)
		cv.draw_rect(pr, Color(accent, 0.55), false, 1.0)
		cv.draw_string(font, Vector2(pr.position.x, pr.end.y - 3.0), htxt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11 if is_lock else 10, pfg)
		if pleft >= 0:
			cv.draw_string(font, Vector2(pr.end.x + 2.0, pr.end.y - 3.0), "余%d" % pleft,
				HORIZONTAL_ALIGNMENT_LEFT, maxf(24.0, r.end.x - pr.end.x - 3.0), 11, REDLINE_COL if pleft == 0 else accent)
		var ttxt := str(TARGET_CN.get(str(def.get("target_type", "GLOBAL")), ""))
		cv.draw_string(font, Vector2(r.position.x + 6.0, r.end.y - 6.0),
			"%s · %s" % [str(RARITY_CN.get(rarity, "")), ttxt], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28.0, 11, pal["sub"])
		if not hotkey.is_empty():
			cv.draw_string(font, Vector2(r.end.x - 24.0, r.end.y - 6.0), hotkey, HORIZONTAL_ALIGNMENT_RIGHT, 20.0, 10, accent)

	if luid > 0:
		var lb_x := r.end.x - l_bw - (22.0 if (rl and not blocked) else 4.0)
		var lb_r := Rect2(lb_x, r.position.y + 6.0, l_bw, 16.0)
		cv.draw_rect(lb_r, Color("2b1f09") if lins else Color("0e1e48"))
		cv.draw_rect(lb_r, Color("d4982a") if lins else Color("56d2ff"), false, 1.0)
		var lb_txt := "保" if lins else ("备" if narrow else "战备")
		cv.draw_string(font, Vector2(lb_r.position.x, lb_r.end.y - 3.0), lb_txt,
			HORIZONTAL_ALIGNMENT_CENTER, lb_r.size.x, 11, Color("f5c451") if lins else Color("e6f4ff"))
	if rl and not blocked:
		var sr := Rect2(r.end.x - 20.0, r.position.y + 6.0, 16.0, 16.0)
		cv.draw_rect(sr, REDLINE_COL)
		cv.draw_string(font, Vector2(sr.position.x, sr.end.y - 3.0), "炽", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 11, Color.WHITE)
	if blocked:
		cv.draw_colored_polygon(poly, Color("0a0e17", 0.42))
	if gcd_frac > 0.001:
		cv.draw_rect(Rect2(r.position.x + cut, r.end.y - 3.0, (r.size.x - cut) * clampf(gcd_frac, 0.0, 1.0), 3.0), Color(accent, 0.85))
	var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	var rim: Color = KLEIN if aimed else (REDLINE_COL if (rl and ready) else (accent if (ready or hovered) else Color(pal["rim"])))
	cv.draw_polyline(loop, rim, 2.2 if aimed else (1.7 if (ready or hovered) else 1.1), true)


static func draw_empty_slot(cv: Control, r: Rect2, slot_num: int) -> void:
	cv.draw_rect(r, Color("131a29", 0.78))
	cv.draw_rect(r, Color("4a5a7a"), false, 1.0)
	cv.draw_string(cv.get_theme_default_font(), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4.0),
		"空槽 %d" % slot_num, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color("8a99b5"))


static func draw_rail_slots(cv: Control, cards: Array, hand: Array, card_defs: Dictionary,
		aim_idx: int, hover_idx: int, shake_idx: int, shake_time: float,
		gcd: int, gcd_max: int, portrait: bool, usable_fn: Callable) -> void:
	var gcd_frac := float(gcd) / float(maxi(1, gcd_max)) if gcd > 0 else 0.0
	for i in cards.size():
		var r: Rect2 = cards[i]
		if i < hand.size():
			var lift := (-3.0 if portrait else -4.0) if (i == aim_idx or (i == hover_idx and aim_idx < 0)) else 0.0
			var jx := sin(shake_time * 48.0) * 4.0 if (i == shake_idx and shake_time > 0.0) else 0.0
			var entry: Dictionary = hand[i]
			var def: Dictionary = card_defs.get(int(entry.get("card_id", 0)), {})
			draw_compact_token(cv, Rect2(r.position + Vector2(jx, lift), r.size), def, entry, {
				"aimed": i == aim_idx, "hovered": i == hover_idx, "ready": bool(usable_fn.call(entry)),
				"blocked": not bool(entry.get("affordable", false)),
				"gcd_frac": gcd_frac, "hotkey": "" if portrait else "[%d]" % (i + 1),
			})
		else:
			draw_empty_slot(cv, r, i + 1)


static func play_sim_event_sfx(events: Array) -> void:
	for evt in events:
		var etype := str(evt.get("type", "")); var p: Dictionary = evt.get("payload", {})
		if etype == "EVT_CARD_PLAYED":
			var rl := bool(p.get("redline", false)); var rarity := str(p.get("rarity", "WHITE"))
			if int(p.get("heat_delta_milli", 0)) < 0:
				AudioManager.play_sfx("sfx_insure", 1.25 if rl else 1.08, -1.5)
			else:
				AudioManager.play_sfx("sfx_refine", 1.32 if rarity == "GOLD" else (1.22 if rl else 1.10), -1.0)
				if rl or rarity == "GOLD":
					AudioManager.play_sfx("sfx_crit", 1.06, -3.5)
		elif etype == "EVT_CARD_RECYCLED": AudioManager.play_sfx("sfx_ui_click", 0.76, -1.0)
		elif etype == "EVT_CARD_DRAWN": AudioManager.play_sfx("sfx_ui_hover", 1.18, -7.5)
