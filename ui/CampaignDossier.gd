extends Control
## Editorial Obsidian operation dossier with diagonal split-header & specimen card.
const B := preload("res://ui/StageClearBanner.gd")
const H := preload("res://ui/StageHubWidget.gd")
const PLATES := {
	"corridor": preload("res://assets/art/bg_corridor.png"),
	"furnace": preload("res://assets/art/bg_furnace.png"),
	"vault": preload("res://assets/art/bg_vault.png"),
}

const OBSIDIAN := Color("0e141f")
const SLAB := Color("111724")
const BONE := Color("f3f1eb")
const SLATE := Color("8792a6")
const KLEIN := Color("0e2eff")
const BRASS := Color("cfa354")
const BRASS_HI := Color("f0d394")
const VERMILION := Color("cf2e3b")
const VERMILION_HI := Color("e65863")
const FONT := ThemeFactory.TYPEFACE

const SPLIT_SHADER := """
shader_type canvas_item;
uniform vec2 u_rect = vec2(500.0, 160.0);
uniform vec2 u_tex = vec2(1280.0, 720.0);
uniform float u_cut_ratio = 0.56;
uniform float u_cut_drop = 12.0;
void fragment() {
	float ra = u_rect.x / max(u_rect.y, 1.0);
	float ta = u_tex.x / max(u_tex.y, 1.0);
	vec2 uv = UV;
	if (ta > ra) {
		float sc = ra / ta;
		uv.x = (uv.x - 0.5) * sc + 0.5;
	} else {
		float sc = ta / ra;
		uv.y = uv.y * sc * 0.85 + 0.04;
	}
	vec3 raw = texture(TEXTURE, clamp(uv, 0.0, 1.0)).rgb;
	float lum = dot(raw, vec3(0.299, 0.587, 0.114));
	vec3 silver = mix(vec3(0.055, 0.072, 0.105), vec3(0.56, 0.60, 0.66), pow(max(lum, 0.0001), 0.96));
	float left_scrim = mix(0.30, 0.86, smoothstep(0.0, 0.68, UV.x));
	float bot_scrim = mix(1.0, 0.28, smoothstep(0.38, 1.0, UV.y));
	vec3 col = silver * left_scrim * bot_scrim;
	float px = UV.x * u_rect.x;
	float py = UV.y * u_rect.y;
	float x0 = u_rect.x * u_cut_ratio;
	float cut_y = u_rect.y - u_cut_drop * clamp((px - x0) / 22.0, 0.0, 1.0);
	float mask = py <= cut_y ? 1.0 : 0.0;
	COLOR = vec4(col, mask);
}
"""

var _header_plate := TextureRect.new()
var _plate_mat := ShaderMaterial.new()
var _stage := {}
var _campaign := {}
var _weapon := {}
var _enemies := {}
var _tier := 1
var _rating := 0
var _unlocked := false
var _t := 0.0
var _foil: ColorRect
var _reward_rect := Rect2()
var _reduced := false


func _ready() -> void:
	clip_contents = true
	var sh := Shader.new()
	sh.code = SPLIT_SHADER
	_plate_mat.shader = sh
	_header_plate.material = _plate_mat
	_header_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_header_plate.show_behind_parent = true
	_header_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_header_plate)
	_foil = B.foil(self)
	_foil.hide()
	resized.connect(queue_redraw)
	set_process(false)


func inspect(stage: Dictionary, campaign: Dictionary, modules: Dictionary, doc: Dictionary, enemies: Dictionary, ready_now: bool, reduced: bool) -> void:
	_stage = stage
	_campaign = campaign
	_enemies = enemies
	_unlocked = ready_now
	var id := int(stage.get("unlock_module_id", 0))
	_weapon = modules.get(id, {})
	_tier = H.tier_of(id, doc) if id else 1
	_rating = H.power_rating(id, _weapon, doc) if id else 0
	_reduced = reduced
	_t = 0.0
	_foil.hide()
	set_process(not reduced and id != 0)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var time := fposmod(_t, 5.8)
	_foil.visible = time > 0.08 and time < 1.22
	if _foil.visible:
		B.shine(_foil, _reward_rect, _tier, time - 0.08)


func _tier_color(tier: int) -> Color:
	if tier == 3:
		return BRASS
	if tier == 2:
		return Color("9f88d6")
	return Color("b4bfd0")


func _draw_cross(p: Vector2, arm: float, col: Color) -> void:
	draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), col, 1.0)
	draw_line(p - Vector2(0, arm), p + Vector2(0, arm), col, 1.0)


func _draw_segmented_bar(at: Vector2, length: float, score: int, tone: Color) -> void:
	var segs := 20
	var step := length / float(segs)
	for i in segs:
		var p := at + Vector2(i * step, 0)
		var bh := 6.0 if i % 5 == 0 else 4.0
		var r := Rect2(p.x, p.y - bh, maxf(1.5, step - 2.0), bh)
		draw_rect(r, Color(BONE, 0.11))
		var amt := clampf((score - i * 5) * 0.2, 0.0, 1.0)
		if amt > 0.0:
			r.size.x *= amt
			draw_rect(r, tone.darkened(0.22).lerp(tone.lightened(0.12), float(i) / 19.0))


func _draw() -> void:
	if _stage.is_empty():
		return
	var end := int(_stage.stage_id) == 99
	var w := size.x
	var h := size.y
	var wide := w >= 420.0 and h >= 430.0
	var short := h < 310.0
	var pad := 20.0 if wide else 12.0
	var top := roundf(h * (0.285 if wide else 0.255))
	var cut_drop := 11.0 if wide else 7.0
	var cut_x := w * 0.56
	var plate: Texture2D = PLATES.get(str(_stage.get("bg_theme", "corridor")), PLATES["corridor"])
	_header_plate.texture = plate
	_header_plate.position = Vector2.ZERO
	_header_plate.size = Vector2(w, top)
	_plate_mat.set_shader_parameter(&"u_rect", Vector2(w, top))
	_plate_mat.set_shader_parameter(&"u_tex", plate.get_size())
	_plate_mat.set_shader_parameter(&"u_cut_ratio", 0.56)
	_plate_mat.set_shader_parameter(&"u_cut_drop", cut_drop)
	# Body background beneath header plate.
	draw_rect(Rect2(0, top, w, h - top), OBSIDIAN)
	# Crisp diagonal cut-line along header seam.
	var seam := PackedVector2Array([
		Vector2(0, top), Vector2(cut_x, top), Vector2(cut_x + 22.0, top - cut_drop), Vector2(w, top - cut_drop)
	])
	draw_polyline(seam, Color(BONE, 0.24), 1.0, true)
	draw_line(Vector2(0, top), Vector2(minf(w * 0.18, 86.0), top), BRASS if end else KLEIN, 2.0)
	_draw_cross(Vector2(w - pad, 14.0), 3.5, Color(BONE, 0.42))
	# Giant ghosted stage numeral inside header.
	var ghost := "∞" if end else ("%02d" % int(_stage.stage_id))
	var gpx := clampi(roundi(top * (0.88 if wide else 0.96)), 54, 118)
	var gw := FONT.get_string_size(ghost, HORIZONTAL_ALIGNMENT_LEFT, -1, gpx).x
	draw_string(FONT, Vector2(w - gw - pad + 4.0, top - cut_drop - 6.0).round(), ghost, HORIZONTAL_ALIGNMENT_LEFT, -1, gpx, Color(BONE, 0.095))
	# Header kicker + title + flat vermilion BOSS stencil.
	var kicker := "ENDLESS  //  ABYSS" if end else ("SECTOR %02d  //  %s" % [int(_stage.stage_id), str(_stage.bg_theme).to_upper()])
	B.ink(self, kicker, Vector2(pad, top * 0.31), 11 if wide else 10, BRASS_HI if end else Color(BONE, 0.65))
	B.ink(self, str(_stage.name), Vector2(pad, top * 0.77), 31 if wide else (20 if short else 24), BONE)
	if bool(_stage.get("boss_stage", false)):
		var btxt := "HAZARD // BOSS" if wide else "BOSS"
		var bpx := 10 if wide else 9
		var bw := FONT.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, bpx).x + (14.0 if wide else 10.0)
		var bh := 20.0 if wide else 16.0
		var br := Rect2(w - pad - bw - 14.0, 9.0, bw, bh)
		draw_rect(br, VERMILION)
		B.ink(self, btxt, Vector2(br.position.x + (7.0 if wide else 5.0), br.position.y + bh - 5.0), bpx, BONE)
	# 4-column tabular telemetry strip.
	var meter := roundf(h * (0.118 if wide else 0.132))
	var cols: Array = []
	if end:
		cols = [["∞", "波次"], ["W%02d" % int(_campaign.endless_best_wave), "最高纪录"], ["%d/16" % int(_campaign.unlocked_module_count), "武器解锁"]]
	else:
		cols = [
			["%02d" % int(_stage.wave_count), "波次"],
			["×%.2f" % (float(_stage.hp_mult_milli) * 0.001), "血量"],
			["+%d" % int(_stage.def_bonus), "护甲"],
			["×%.2f" % (float(_stage.speed_mult_milli) * 0.001), "移速"],
		]
	var band := (w - 2.0 * pad) / float(cols.size())
	var strip_y := top + meter
	draw_line(Vector2(pad, strip_y), Vector2(w - pad, strip_y), Color(BONE, 0.14), 1.0)
	for i in cols.size():
		var cx := pad + band * i
		if i > 0:
			draw_line(Vector2(cx, top + 10.0), Vector2(cx, strip_y - 10.0), Color(BONE, 0.14), 1.0)
		var val: String = cols[i][0]
		var lbl: String = cols[i][1]
		var val_col := (BRASS_HI if end else BONE) if i == 0 else BONE
		if wide:
			B.ink(self, val, Vector2(cx, top + meter * 0.48), 18, val_col, HORIZONTAL_ALIGNMENT_CENTER, band)
			B.ink(self, lbl, Vector2(cx, top + meter * 0.80), 10, SLATE, HORIZONTAL_ALIGNMENT_CENTER, band)
		else:
			B.ink(self, "%s %s" % [val, lbl], Vector2(cx, top + meter * 0.62), 11, val_col, HORIZONTAL_ALIGNMENT_CENTER, band)
	# Enemy Intel row.
	var enemies: Array = _stage.get("enemy_preview", [])
	var side := clampf(h * 0.112, 28.0, 56.0)
	var ey := strip_y + (14.0 if wide else 9.0)
	B.ink(self, "敌军侦察", Vector2(pad, ey + side * 0.48 + 3.0), 12 if wide else 11, Color(BONE, 0.72))
	if wide:
		B.ink(self, "INTEL", Vector2(pad, ey + side * 0.48 + 16.0), 9, Color(SLATE, 0.65))
	var icon_x := pad + (78.0 if wide else 62.0)
	for i in enemies.size():
		var eid := int(enemies[i])
		var elite := bool(_enemies.get(eid, {}).get("is_elite", false)) or eid >= 400008
		var r := Rect2(icon_x + i * (side + 8.0), ey, side, side)
		draw_rect(r, SLAB)
		draw_rect(r.grow(-0.5), Color(VERMILION, 0.62) if elite else Color(BONE, 0.18), false, 1.0)
		var tex := H.enemy_tex(eid)
		if tex:
			var sz := tex.get_size() * (side - 6.0) / maxf(tex.get_width(), tex.get_height())
			var er := Rect2(r.get_center() - sz * 0.5, sz)
			draw_texture_rect(tex, Rect2(er.position + Vector2(0, 2), sz), false, Color(0, 0, 0, 0.5))
			draw_texture_rect(tex, er, false, Color.WHITE)
		if elite:
			var t_sz := 10.0 if wide else 8.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(r.end.x - t_sz, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + t_sz)
			]), VERMILION)
	if not end and w > 335.0:
		var best := int(_campaign.stage_stars.get(str(_stage.stage_id), 0))
		B.ink(self, B.stars_text(best), Vector2(0, ey + side * 0.5 + 5.0), 16 if wide else 13, BRASS_HI if best > 0 else Color(SLATE, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, w - pad)
	var after_enemy := ey + side + (12.0 if wide else 8.0)
	if end:
		_infinite(after_enemy)
		return
	var floor_y := h - (146.0 if wide else (84.0 if short else 112.0))
	if not short:
		B.ink(self, str(_stage.subtitle), Vector2(pad, after_enemy + (floor_y - after_enemy) * 0.30), 13 if wide else 12, Color(BONE, 0.80))
	var goals := ["通关", "城门 ≥%d%%" % int(_stage.get("star_hp_threshold", 70)), "无损或携奇物撤离"]
	var gx := [0.0, 0.21, 0.53]
	var gy := after_enemy + (floor_y - after_enemy) * (0.50 if short else 0.72)
	for i in 3:
		var pt := Vector2(pad + (w - 2.0 * pad) * gx[i], gy)
		B.ink(self, "◇", pt, 13 if wide else 11, BRASS if i == 0 else SLATE)
		B.ink(self, goals[i], pt + Vector2(18.0 if wide else 14.0, 0.0), 13 if wide else 10, BONE)
	_reward_rect = Rect2(pad, floor_y, w - 2.0 * pad, maxf(68.0, h - floor_y - 6.0))
	_requisition(_reward_rect, wide, short)


func _requisition(r: Rect2, wide: bool, short: bool) -> void:
	var id := int(_stage.unlock_module_id)
	var fg := _tier_color(_tier)
	var tm := H.tier_meta(_tier)
	draw_rect(r, SLAB)
	draw_texture_rect(TechChrome.TEX_TITANIUM, r.grow(-2), false, Color(1, 1, 1, 0.045))
	draw_rect(r.grow(-0.5), Color(BONE, 0.15), false, 1.0)
	# Single 2px tier-colored top spine rule (zero glowing box!).
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), fg)
	_draw_cross(r.end - Vector2(1, 1), 3.5, Color(BONE, 0.34))
	var hh := r.size.y
	var side := minf(hh * 0.80, r.size.x * 0.24)
	var center := Vector2(r.position.x + side * 0.5 + 12.0, r.get_center().y + 1.0)
	# Subtle square hairline specimen reticle behind 3D weapon.
	var frame := Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	draw_rect(frame, Color(BONE, 0.08), false, 1.0)
	var tex := H.module_tex(id)
	if tex:
		var sz := tex.get_size() * (side * 0.90) / maxf(tex.get_width(), tex.get_height())
		var wr := Rect2(center - sz * 0.5, sz)
		draw_texture_rect(tex, Rect2(wr.position + Vector2(0, 3), sz), false, Color(0, 0, 0, 0.52))
		draw_texture_rect(tex, wr, false, Color.WHITE)
	var x := frame.end.x + 14.0
	var right := r.end.x - 14.0
	var y := r.position.y
	var owned: bool = id in _campaign.unlocked_modules
	var status := "已解锁" if owned else "首通解锁"
	B.ink(self, "%s  /  %s" % [status, str(tm.label)], Vector2(x, y + hh * 0.24), 11 if wide else 10, fg)
	B.ink(self, "首通已领" if owned else "+%d 灵髓" % int(_stage.first_clear_essence), Vector2(0, y + hh * 0.24), 11 if wide else 10, BRASS_HI if not owned else SLATE, HORIZONTAL_ALIGNMENT_RIGHT, right)
	B.ink(self, str(_weapon.get("name", "")), Vector2(x, y + hh * 0.52), 21 if wide else 15, BONE)
	B.ink(self, B.M8.format_weapon_stats(_weapon, short), Vector2(x, y + hh * 0.72), 12 if wide else 10, SLATE)
	B.ink(self, "战力 %d" % _rating, Vector2(x, y + hh * 0.90), 11 if wide else 10, fg)
	_draw_segmented_bar(Vector2(x + 56.0, y + hh * 0.89), maxf(40.0, right - x - 56.0), _rating, fg)


func _infinite(start: float) -> void:
	var cy := start + (size.y - start) * 0.44
	var side := minf(124.0, (size.y - start) * 0.62)
	var center := Vector2(size.x * 0.5, cy)
	# Concentric blueprint reticle behind the Blender gold ∞ medallion.
	draw_arc(center, side * 0.56, 0.0, TAU, 48, Color(BRASS, 0.22), 1.0, true)
	draw_arc(center, side * 0.72, 0.0, TAU, 48, Color(BONE, 0.08), 1.0, true)
	draw_line(center - Vector2(side * 0.84, 0), center + Vector2(side * 0.84, 0), Color(BONE, 0.10), 1.0)
	draw_line(center - Vector2(0, side * 0.84), center + Vector2(0, side * 0.84), Color(BONE, 0.10), 1.0)
	B.medal(self, 4, center, side, Color.WHITE if _unlocked else Color("7c8698"))
	var msg := "全武器已集结  /  挑战无限波次与倍率冲榜" if _unlocked else "通关 S10，集齐全部 16 件武器后开启"
	B.ink(self, msg, Vector2(0, size.y - 12.0), 14 if size.y > 410.0 else 11, BRASS_HI if _unlocked else SLATE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
