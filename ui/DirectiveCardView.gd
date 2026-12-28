class_name DirectiveCardView
extends Control
## Shared Hypergryph / Arknights editorial directive card component (M7).
## Renders Blender 3D frame/back/seal/emblem, analytical foil/dissolve shader,
## 2.5D parallax, Swiss telemetry typography, redline upgrade strip, and compact token mode.

const FOIL_SHADER: Shader = preload("res://assets/shaders/card_foil_rarity.gdshader")
const S := preload("res://ui/DirectiveCardStyle.gd")

var compact := false
var reduced_motion := false
var _def := {}
var _entry := {}
var _rarity := "WHITE"
var _face_down := false
var _redline := false
var _tilt := Vector2.ZERO
var _hover := 0.0
var _sweep := -0.5
var _dissolve := 0.0
var _seam_glow := 0.0
var _time := 0.0
var _badge_text := ""
var _hotkey_text := ""
var _bt_ratio := -1.0
var _bt_text := ""

var _chassis: ColorRect
var _well_bg: ColorRect
var _emblem_rect: TextureRect
var _seal_rect: TextureRect
var _art_canvas: Control
var _frame_rect: TextureRect
var _sheen_rect: ColorRect
var _back_rect: TextureRect
var _mats: Array[ShaderMaterial] = []


static func draw_compact_token(cv: Control, r: Rect2, def: Dictionary, entry: Dictionary, opts: Dictionary = {}) -> void:
	S.draw_compact_token(cv, r, def, entry, opts)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 170)


func _ready() -> void:
	_build_layers()
	resized.connect(_layout_layers)
	_layout_layers()
	_sync_shader_params()


func _make_mat(mode: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOIL_SHADER
	mat.set_shader_parameter("u_mode", mode)
	_mats.append(mat)
	return mat


func _make_tex_rect(stretch: TextureRect.StretchMode) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = stretch
	tr.material = _make_mat(1.0)
	add_child(tr)
	return tr


func _build_layers() -> void:
	if _chassis != null:
		return
	_chassis = ColorRect.new()
	_chassis.mouse_filter = MOUSE_FILTER_IGNORE
	_chassis.material = _make_mat(0.0)
	add_child(_chassis)

	_well_bg = ColorRect.new()
	_well_bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_well_bg)

	_emblem_rect = _make_tex_rect(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_seal_rect = _make_tex_rect(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)

	_art_canvas = Control.new()
	_art_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_art_canvas.draw.connect(_draw_art)
	add_child(_art_canvas)

	_frame_rect = _make_tex_rect(TextureRect.STRETCH_SCALE)

	_sheen_rect = ColorRect.new()
	_sheen_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_sheen_rect.material = _make_mat(2.0)
	add_child(_sheen_rect)

	_back_rect = _make_tex_rect(TextureRect.STRETCH_SCALE)
	_back_rect.texture = S.back_tex()
	_back_rect.visible = _face_down


func set_card(def: Dictionary, entry: Dictionary = {}, redline := false) -> void:
	_def = def
	_entry = entry
	_rarity = str(def.get("rarity", entry.get("rarity", "WHITE")))
	if not S.PALETTE.has(_rarity):
		_rarity = "WHITE"
	_redline = redline or bool(entry.get("redline_active", false))
	if _chassis == null:
		_build_layers()
	_frame_rect.texture = S.frame_tex(_rarity)
	_seal_rect.texture = S.seal_tex(_rarity)
	_emblem_rect.texture = S.emblem_tex(str(def.get("emblem", "")))
	_layout_layers()
	_sync_shader_params()
	_redraw_all()


func set_face_down(face_down: bool) -> void:
	_face_down = face_down
	_layout_layers()


func set_tilt(tilt: Vector2) -> void:
	_tilt = tilt.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	_layout_parallax()
	for m in _mats:
		m.set_shader_parameter("u_tilt", _tilt)


func set_hover(v: float) -> void:
	_hover = clampf(v, 0.0, 1.0)
	for m in _mats:
		m.set_shader_parameter("u_hover", _hover)


func set_sweep(v: float) -> void:
	_sweep = v
	for m in _mats:
		m.set_shader_parameter("u_sweep", _sweep)


func set_dissolve(v: float) -> void:
	_dissolve = clampf(v, 0.0, 1.0)
	for m in _mats:
		m.set_shader_parameter("u_dissolve", _dissolve)
	if _art_canvas != null:
		_art_canvas.modulate.a = clampf(1.0 - _dissolve * 2.2, 0.0, 1.0)
	if _well_bg != null:
		_well_bg.modulate.a = clampf(1.0 - _dissolve * 2.2, 0.0, 1.0)
	queue_redraw()


func set_seam_glow(v: float) -> void:
	_seam_glow = clampf(v, 0.0, 1.0)
	queue_redraw()


func set_redline(active: bool) -> void:
	if _redline == active:
		return
	_redline = active
	for m in _mats:
		m.set_shader_parameter("u_redline", 1.0 if _redline else 0.0)
	_redraw_all()


func set_badges(badge := "", hotkey := "") -> void:
	_badge_text = badge
	_hotkey_text = hotkey
	_redraw_all()


func set_bullet_time(ratio: float, text := "") -> void:
	_bt_ratio = ratio
	_bt_text = text
	_redraw_all()


func step_fx(dt: float, reduced := false) -> void:
	if reduced or reduced_motion:
		if _time != 0.0:
			_time = 0.0
			for m in _mats:
				m.set_shader_parameter("u_time", 0.0)
		return
	_time += dt
	for m in _mats:
		m.set_shader_parameter("u_time", _time)


func _sync_shader_params() -> void:
	var tier := float(S.PALETTE[_rarity]["tier"])
	for m in _mats:
		m.set_shader_parameter("u_rarity", tier)
		m.set_shader_parameter("u_redline", 1.0 if _redline else 0.0)
		m.set_shader_parameter("u_tilt", _tilt)
		m.set_shader_parameter("u_hover", _hover)
		m.set_shader_parameter("u_sweep", _sweep)
		m.set_shader_parameter("u_dissolve", _dissolve)
		m.set_shader_parameter("u_rect_size", size)


func _layout_layers() -> void:
	if _chassis == null:
		return
	for n in [_chassis, _art_canvas, _frame_rect, _sheen_rect, _back_rect]:
		n.position = Vector2.ZERO
		n.size = size
	for m in _mats:
		m.set_shader_parameter("u_rect_size", size)
	var show_full := not compact and not _face_down
	for n in [_chassis, _well_bg, _art_canvas, _emblem_rect, _seal_rect, _frame_rect, _sheen_rect]:
		n.visible = show_full
	if _well_bg != null:
		var well := _emblem_well_rect()
		_well_bg.position = well.position
		_well_bg.size = well.size
		_well_bg.color = Color(S.PALETTE[_rarity]["well"], 0.86)
	_back_rect.visible = _face_down and not compact
	_layout_parallax()
	_redraw_all()


func _layout_parallax() -> void:
	if _emblem_rect == null or size.x < 24.0 or size.y < 24.0:
		return
	var well := _emblem_well_rect()
	var esz := minf(well.size.x * 0.72, well.size.y * 0.86)
	_emblem_rect.position = well.get_center() - _tilt * (size.x * 0.018) - Vector2.ONE * (esz * 0.5)
	_emblem_rect.size = Vector2.ONE * esz
	var ssz := clampf(size.x * 0.135, 22.0, 42.0)
	_seal_rect.position = well.position + Vector2(5.0, 5.0) - _tilt * (size.x * 0.009)
	_seal_rect.size = Vector2.ONE * ssz


func _inner_rect() -> Rect2:
	return Rect2(size.x * 0.092, size.y * 0.072, size.x * 0.816, size.y * 0.856)


func _emblem_well_rect() -> Rect2:
	var inn := _inner_rect()
	var h_ratio := 0.415 if size.x < 210.0 else 0.455
	return Rect2(inn.position.x + 2.0, inn.position.y + inn.size.y * 0.095, inn.size.x - 4.0, inn.size.y * h_ratio)


func _redraw_all() -> void:
	queue_redraw()
	if _art_canvas != null:
		_art_canvas.queue_redraw()


func _chamfer_poly(r: Rect2) -> PackedVector2Array:
	var c_big := minf(r.size.x, r.size.y) * 0.118
	var c_sml := minf(r.size.x, r.size.y) * 0.042
	return PackedVector2Array([
		Vector2(r.position.x + c_sml, r.position.y),
		Vector2(r.end.x - c_big, r.position.y),
		Vector2(r.end.x, r.position.y + c_big),
		Vector2(r.end.x, r.end.y - c_sml),
		Vector2(r.end.x - c_sml, r.end.y),
		Vector2(r.position.x + c_big, r.end.y),
		Vector2(r.position.x, r.end.y - c_big),
		Vector2(r.position.x, r.position.y + c_sml),
	])


func _draw() -> void:
	if compact:
		S.draw_compact_token(self, Rect2(Vector2.ZERO, size), _def, _entry, {"redline": _redline, "hotkey": _hotkey_text})
		return
	var pal: Dictionary = S.PALETTE[_rarity]
	var base_r := Rect2(size * Vector2(0.024, 0.018), size * Vector2(0.952, 0.964))
	var sh_alpha := (0.48 if _rarity == "WHITE" else 0.72) * (1.0 - _dissolve)
	var sh_poly := _chamfer_poly(Rect2(base_r.position + Vector2(4.0, 8.0 + _hover * 6.0), base_r.size))
	draw_colored_polygon(sh_poly, Color(0.02, 0.03, 0.06, sh_alpha))
	if (_seam_glow > 0.01 or _hover > 0.05) and _dissolve < 0.05:
		var gcol: Color = pal["glow"]
		var ga := maxf(_seam_glow * 0.72, _hover * (0.22 if _rarity == "WHITE" else 0.44))
		draw_colored_polygon(_chamfer_poly(base_r.grow(3.5 + _seam_glow * 5.0)), Color(gcol, ga * 0.34))
		var rim_p := _chamfer_poly(base_r.grow(1.5))
		rim_p.append(rim_p[0])
		draw_polyline(rim_p, Color(gcol, ga), 2.0, true)


func _draw_art() -> void:
	if _def.is_empty() or size.x < 40.0 or size.y < 40.0:
		return
	var font := get_theme_default_font()
	var pal: Dictionary = S.PALETTE[_rarity]
	var inn := _inner_rect()
	var sc := clampf(size.x / 280.0, 0.56, 1.15)
	var accent: Color = pal["accent"]
	var rule: Color = pal["rule"]

	var hdr_h := maxf(16.0, 21.0 * sc)
	var cid := int(_def.get("id", 700001))
	var f_hdr := maxi(9, int(round(10.5 * sc)))
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, inn.position.y + hdr_h - 4.0),
		"DIR // %02d" % int(S.SERIAL_INDEX.get(cid, cid % 100)), HORIZONTAL_ALIGNMENT_LEFT, inn.size.x * 0.55, f_hdr, accent)
	_art_canvas.draw_string(font, Vector2(inn.position.x + 2.0, inn.position.y + hdr_h - 4.0),
		"%s · %s" % [str(S.RARITY_CN[_rarity]), str(S.RARITY_TIER[_rarity])], HORIZONTAL_ALIGNMENT_RIGHT, inn.size.x - 18.0 * sc, f_hdr, accent)

	var bar_y := inn.position.y + hdr_h + 2.0
	var bw := inn.size.x - 4.0
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0, bar_y, bw * 0.72, 3.0), accent)
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0 + bw * 0.74, bar_y, bw * 0.12, 3.0), S.KLEIN)
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0 + bw * 0.88, bar_y, bw * 0.12, 3.0), rule)

	var well := _emblem_well_rect()
	_art_canvas.draw_rect(well, rule, false, 1.0)
	var arm := 5.0 * sc
	for pt in [well.position + Vector2(6, 6), Vector2(well.end.x - 6, well.position.y + 6),
			Vector2(well.position.x + 6, well.end.y - 6), well.end - Vector2(6, 6)]:
		_art_canvas.draw_line(pt - Vector2(arm, 0), pt + Vector2(arm, 0), rule, 1.0)
		_art_canvas.draw_line(pt - Vector2(0, arm), pt + Vector2(0, arm), rule, 1.0)

	var ttxt := str(S.TARGET_CN.get(str(_def.get("target_type", "GLOBAL")), "全局"))
	var f_tag := maxi(9, int(round(10.0 * sc)))
	var tw := maxf(34.0 * sc, font.get_string_size(ttxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag).x + 10.0)
	var th := maxf(15.0, 17.0 * sc)
	var trect := Rect2(well.end.x - tw - 4.0, well.end.y - th - 4.0, tw, th)
	_art_canvas.draw_rect(trect, Color(pal["pill_bg"], 0.90))
	_art_canvas.draw_rect(trect, Color(accent, 0.78), false, 1.0)
	_art_canvas.draw_string(font, Vector2(trect.position.x, trect.end.y - 3.5), ttxt, HORIZONTAL_ALIGNMENT_CENTER, tw, f_tag, pal["pill_fg"])

	var top_tag := _badge_text if not _badge_text.is_empty() else _hotkey_text
	if not top_tag.is_empty():
		var bw2 := maxf(26.0, font.get_string_size(top_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag).x + 10.0)
		var brect := Rect2(well.end.x - bw2 - 4.0, well.position.y + 4.0, bw2, th)
		_art_canvas.draw_rect(brect, S.KLEIN if not _badge_text.is_empty() else Color(pal["pill_bg"], 0.85))
		_art_canvas.draw_string(font, Vector2(brect.position.x, brect.end.y - 3.5), top_tag, HORIZONTAL_ALIGNMENT_CENTER, bw2, f_tag, Color.WHITE)

	var y_cur := well.end.y + 5.0 * sc
	_art_canvas.draw_line(Vector2(inn.position.x + 2.0, y_cur), Vector2(inn.end.x - 2.0, y_cur), rule, 1.0)
	var f_title := maxi(13, int(round(21.0 * sc)))
	var title_y := y_cur + f_title + 3.0 * sc
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, title_y), str(_def.get("name", "策令")), HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_title, pal["title"])
	var f_sub := maxi(8, int(round(9.5 * sc)))
	var sub_y := title_y + f_sub + 3.0 * sc
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, sub_y),
		"%s // %s" % [str(_def.get("code", "")).replace("_", " "), str(S.RARITY_CN[_rarity])], HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_sub, pal["sub"])

	var div2_y := sub_y + 5.0 * sc
	_art_canvas.draw_line(Vector2(inn.position.x + 2.0, div2_y), Vector2(inn.end.x - 2.0, div2_y), rule, 1.0)
	var f_body := maxi(10, int(round(13.0 * sc)))
	_art_canvas.draw_multiline_string(font, Vector2(inn.position.x + 4.0, div2_y + f_body + 3.0 * sc),
		str(_def.get("tag", "")), HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_body, 2, pal["body"])

	var footer_h := maxf(22.0, 26.0 * sc)
	var footer_y := inn.end.y - footer_h
	var rl_h := maxf(16.0, 19.0 * sc)
	var rl_rect := Rect2(inn.position.x + 2.0, footer_y - rl_h - 4.0 * sc, inn.size.x - 4.0, rl_h)
	_art_canvas.draw_rect(rl_rect, Color(S.REDLINE_COL, 0.24 if _redline else 0.11))
	_art_canvas.draw_rect(rl_rect, Color(S.REDLINE_COL, 0.85 if _redline else 0.42), false, 1.0)
	var sw := maxf(15.0, 17.0 * sc)
	_art_canvas.draw_rect(Rect2(rl_rect.position, Vector2(sw, rl_h)), S.REDLINE_COL)
	var f_rl := maxi(8, int(round(9.5 * sc)))
	_art_canvas.draw_string(font, Vector2(rl_rect.position.x, rl_rect.end.y - 3.5), "炽", HORIZONTAL_ALIGNMENT_CENTER, sw, f_rl, Color.WHITE)
	var rl_col := S.REDLINE_COL if _rarity == "WHITE" else Color("ffe8eb")
	_art_canvas.draw_string(font, Vector2(rl_rect.position.x + sw + 3.0, rl_rect.end.y - 3.5),
		S.redline_summary(_def), HORIZONTAL_ALIGNMENT_LEFT, rl_rect.size.x - sw - 5.0, f_rl, rl_col)

	_art_canvas.draw_line(Vector2(inn.position.x + 2.0, footer_y - 2.0), Vector2(inn.end.x - 2.0, footer_y - 2.0), rule, 1.0)
	var bx := inn.position.x + 12.0 * sc
	var bar_h := footer_h * 0.56
	for w_px_i in [2, 1, 3, 1, 2, 2, 1, 3, 1, 2]:
		var w_px := float(w_px_i) * sc
		if bx + w_px < inn.position.x + inn.size.x * 0.44:
			_art_canvas.draw_rect(Rect2(bx, footer_y + (footer_h - bar_h) * 0.5, w_px, bar_h), Color(pal["sub"], 0.42))
		bx += w_px + 2.4 * sc

	var delta := int(_def.get("redline_heat_delta_milli", _def.get("heat_delta_milli", 0)) if _redline else _def.get("heat_delta_milli", 0))
	var htxt := "锁热 950" if str(_def.get("code", "")) == "ASH_PROTOCOL" else (("▽%d 泄热" % absi(delta)) if delta < 0 else ("+%d 热" % delta))
	var f_heat := maxi(10, int(round(12.0 * sc)))
	var pw := maxf(inn.size.x * 0.42, font.get_string_size(htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_heat).x + 12.0)
	var prect := Rect2(inn.end.x - pw - 2.0, footer_y + 2.0, pw, footer_h - 4.0)
	_art_canvas.draw_rect(prect, S.COOL_BG if delta < 0 else pal["pill_bg"])
	_art_canvas.draw_rect(prect, S.COOL_BD if delta < 0 else pal["pill_bd"], false, 1.2)
	_art_canvas.draw_string(font, Vector2(prect.position.x, prect.end.y - 4.0 * sc), htxt, HORIZONTAL_ALIGNMENT_CENTER, pw, f_heat, S.COOL_FG if delta < 0 else pal["pill_fg"])

	if _bt_ratio >= 0.0:
		var btr := Rect2(inn.position.x + inn.size.x * 0.22, inn.position.y - 18.0, inn.size.x * 0.56, 17.0)
		_art_canvas.draw_rect(btr, Color("0a0e17", 0.94))
		_art_canvas.draw_rect(Rect2(btr.position.x, btr.end.y - 3.0, btr.size.x * clampf(_bt_ratio, 0.0, 1.0), 3.0), S.REDLINE_COL if _bt_ratio < 0.25 else S.KLEIN)
		_art_canvas.draw_string(font, Vector2(btr.position.x, btr.end.y - 4.5), _bt_text, HORIZONTAL_ALIGNMENT_CENTER, btr.size.x, 10, Color.WHITE)
