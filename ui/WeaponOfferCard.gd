class_name WeaponOfferCard
extends Control
## Museum-grade Hypergryph / Arknights Armory Specimen Weapon Card (M8, 300x440 logical).
## Reuses M7 Blender frames/seals + card_foil_rarity.gdshader, renders Blender 3D weapon
## sculptures (assets/modules/mod_<id>.png) & Armory Containment Lid (module_back.png),
## Swiss telemetry typography derived purely from modules.json, and integrated RewardDiagram.

const FOIL_SHADER: Shader = preload("res://assets/shaders/card_foil_rarity.gdshader")
const S := preload("res://ui/DirectiveCardStyle.gd")
const Chrome := preload("res://ui/ArsenalRequisitionChrome.gd")
const Diagram := preload("res://ui/RewardDiagram.gd")

const TIER_MAP := {
	200001: "WHITE", 200101: "WHITE", 200102: "WHITE", 200103: "WHITE", 200201: "WHITE", 200202: "WHITE",
	200002: "PURPLE", 200104: "PURPLE", 200105: "PURPLE", 200106: "PURPLE", 200203: "PURPLE", 200204: "PURPLE",
	200003: "GOLD", 200107: "GOLD", 200205: "GOLD", 200206: "GOLD",
}
const SERIAL_MAP := {
	200001: 1, 200002: 2, 200003: 3, 200101: 4, 200102: 5, 200103: 6, 200104: 7, 200105: 8,
	200106: 9, 200107: 10, 200201: 11, 200202: 12, 200203: 13, 200204: 14, 200205: 15, 200206: 16,
}
const TIER_LABEL := {"WHITE": "素制 · I", "PURPLE": "精工 · II", "GOLD": "重器 · III"}
const ROLE_CN := {"TIER_0_SOURCE": "产源", "TIER_1_CATALYST": "催化", "TIER_1_REFINER": "精炼", "TIER_2_TURRET": "炮台"}
const ROLE_COL := {"TIER_0_SOURCE": Color("0e2eff"), "TIER_1_CATALYST": Color("148a78"), "TIER_1_REFINER": Color("b88b2e"), "TIER_2_TURRET": Color("3a4c70")}

var _spec := {}; var _tier := "WHITE"; var _module_id := 0; var _offer_index := 0
var _path_name := ""; var _stat_full := ""; var _stat_short := ""
var _rec_action := ""; var _rec_delta := ""; var _rec_linked := false
var _face_down := false; var _tilt := Vector2.ZERO; var _hover := 0.0
var _sweep := -0.5; var _dissolve := 0.0; var _seam_glow := 0.0; var _time := 0.0

var _chassis: ColorRect; var _well_bg: ColorRect; var _weapon_rect: TextureRect; var _seal_rect: TextureRect
var _art_canvas: Control; var _diagram: Control; var _frame_rect: TextureRect
var _sheen_rect: ColorRect; var _back_rect: TextureRect; var _mats: Array[ShaderMaterial] = []


static func tier_for_module(mid: int) -> String:
	return str(TIER_MAP.get(mid, "WHITE"))


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(160, 234)


func _ready() -> void:
	_build_layers(); resized.connect(_layout_layers); _layout_layers(); _sync_shader_params()


func _make_mat(mode: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new(); mat.shader = FOIL_SHADER; mat.set_shader_parameter("u_mode", mode)
	_mats.append(mat); return mat


func _make_tex_rect(stretch: TextureRect.StretchMode) -> TextureRect:
	var tr := TextureRect.new(); tr.mouse_filter = MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = stretch; tr.material = _make_mat(1.0)
	add_child(tr); return tr


func _build_layers() -> void:
	if _chassis != null:
		return
	_chassis = ColorRect.new(); _chassis.mouse_filter = MOUSE_FILTER_IGNORE; _chassis.material = _make_mat(0.0); add_child(_chassis)
	_well_bg = ColorRect.new(); _well_bg.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_well_bg)
	_weapon_rect = _make_tex_rect(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_seal_rect = _make_tex_rect(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_art_canvas = Control.new(); _art_canvas.mouse_filter = MOUSE_FILTER_IGNORE; _art_canvas.draw.connect(_draw_art); add_child(_art_canvas)
	_frame_rect = _make_tex_rect(TextureRect.STRETCH_SCALE)
	_sheen_rect = ColorRect.new(); _sheen_rect.mouse_filter = MOUSE_FILTER_IGNORE; _sheen_rect.material = _make_mat(2.0); add_child(_sheen_rect)
	_back_rect = _make_tex_rect(TextureRect.STRETCH_SCALE); _back_rect.texture = Chrome.module_back_tex(); _back_rect.visible = _face_down


func set_offer(mid: int, offer_idx: int, spec: Dictionary, hint: Dictionary, snapshot: Dictionary, module_map: Dictionary) -> void:
	_module_id = mid; _offer_index = offer_idx; _spec = spec; _tier = tier_for_module(mid)
	_stat_full = Chrome.format_weapon_stats(spec, false)
	_stat_short = Chrome.format_weapon_stats(spec, true)
	var rec := Chrome.build_recommendation(mid, hint, snapshot, module_map)
	_rec_linked = bool(rec["linked"]); _rec_action = str(rec["action"]); _rec_delta = str(rec["delta"]); _path_name = str(rec["path"])
	if _chassis == null:
		_build_layers()
	_frame_rect.texture = S.frame_tex(_tier); _seal_rect.texture = S.seal_tex(_tier); _weapon_rect.texture = Chrome.module_tex(mid)
	if _diagram != null and is_instance_valid(_diagram):
		_diagram.queue_free(); _diagram = null
	if snapshot.has("unlocked_cells"):
		_diagram = Diagram.new(snapshot, int(hint.get("cell", -1)), _tier != "WHITE")
		_diagram.custom_minimum_size = Vector2.ZERO
		_diagram.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_diagram)
		if _frame_rect != null:
			move_child(_diagram, _frame_rect.get_index())
	_layout_layers(); _sync_shader_params(); _redraw_all()


func get_tier() -> String: return _tier
func get_module_id() -> int: return _module_id
func get_weapon_texture() -> Texture2D: return _weapon_rect.texture if _weapon_rect != null else null
func get_stat_text() -> String: return _stat_full
func get_recommendation_text() -> String: return "%s | %s" % [_rec_action, _rec_delta]
func get_diagram() -> Control: return _diagram
func set_face_down(face_down: bool) -> void: _face_down = face_down; _layout_layers()
func set_seam_glow(v: float) -> void: _seam_glow = clampf(v, 0.0, 1.0); queue_redraw()


func set_tilt(tilt: Vector2) -> void:
	_tilt = tilt.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0)); _layout_parallax()
	for m in _mats: m.set_shader_parameter("u_tilt", _tilt)


func set_hover(v: float) -> void:
	_hover = clampf(v, 0.0, 1.0)
	for m in _mats: m.set_shader_parameter("u_hover", _hover)


func set_sweep(v: float) -> void:
	_sweep = v
	for m in _mats: m.set_shader_parameter("u_sweep", _sweep)


func set_dissolve(v: float) -> void:
	_dissolve = clampf(v, 0.0, 1.0)
	for m in _mats: m.set_shader_parameter("u_dissolve", _dissolve)
	var fade := clampf(1.0 - _dissolve * 2.2, 0.0, 1.0)
	if _art_canvas != null: _art_canvas.modulate.a = fade
	if _well_bg != null: _well_bg.modulate.a = fade
	if _diagram != null: _diagram.modulate.a = fade
	queue_redraw()


func step_fx(dt: float) -> void:
	_time += dt
	for m in _mats: m.set_shader_parameter("u_time", _time)


func _sync_shader_params() -> void:
	var tier_num := float(S.PALETTE[_tier]["tier"])
	for m in _mats:
		m.set_shader_parameter("u_rarity", tier_num); m.set_shader_parameter("u_redline", 0.0)
		m.set_shader_parameter("u_tilt", _tilt); m.set_shader_parameter("u_hover", _hover)
		m.set_shader_parameter("u_sweep", _sweep); m.set_shader_parameter("u_dissolve", _dissolve)
		m.set_shader_parameter("u_rect_size", size)


func _inner_rect() -> Rect2:
	return Rect2(size.x * 0.092, size.y * 0.072, size.x * 0.816, size.y * 0.856)


func _well_rect() -> Rect2:
	var inn := _inner_rect()
	return Rect2(inn.position.x + 2.0, inn.position.y + inn.size.y * 0.090, inn.size.x - 4.0, inn.size.y * 0.415)


func _footer_rect() -> Rect2:
	var inn := _inner_rect(); var fh := inn.size.y * 0.236
	return Rect2(inn.position.x + 2.0, inn.end.y - fh, inn.size.x - 4.0, fh)


func _diag_frame_rect() -> Rect2:
	var fr := _footer_rect()
	var dw := clampf(fr.size.y * 1.08, 38.0, 68.0)
	return Rect2(fr.end.x - dw - 4.0, fr.position.y + 3.0, dw, maxf(22.0, fr.size.y - 6.0))


func _layout_layers() -> void:
	if _chassis == null:
		return
	for n in [_chassis, _art_canvas, _frame_rect, _sheen_rect, _back_rect]:
		n.position = Vector2.ZERO; n.size = size
	for m in _mats: m.set_shader_parameter("u_rect_size", size)
	var show_front := not _face_down
	for n in [_chassis, _well_bg, _art_canvas, _weapon_rect, _seal_rect, _frame_rect, _sheen_rect]:
		n.visible = show_front
	if _diagram != null:
		_diagram.visible = show_front
		var df := _diag_frame_rect().grow(-2.0)
		_diagram.position = df.position
		_diagram.size = Vector2(maxf(16.0, df.size.x), maxf(16.0, df.size.y))
	var well := _well_rect()
	_well_bg.position = well.position; _well_bg.size = well.size; _well_bg.color = Color(S.PALETTE[_tier]["well"], 0.88)
	_back_rect.visible = _face_down
	_layout_parallax(); _redraw_all()


func _layout_parallax() -> void:
	if _weapon_rect == null or size.x < 24.0 or size.y < 24.0:
		return
	var well := _well_rect(); var wsz := minf(well.size.x * 0.78, well.size.y * 0.90)
	_weapon_rect.position = well.get_center() - _tilt * (size.x * 0.022) - Vector2.ONE * (wsz * 0.5)
	_weapon_rect.size = Vector2.ONE * wsz
	var ssz := clampf(size.x * 0.125, 20.0, 38.0)
	_seal_rect.position = well.position + Vector2(4.0, 4.0) - _tilt * (size.x * 0.009)
	_seal_rect.size = Vector2.ONE * ssz


func _redraw_all() -> void:
	queue_redraw()
	if _art_canvas != null: _art_canvas.queue_redraw()


func _chamfer_poly(r: Rect2) -> PackedVector2Array:
	var cb := minf(r.size.x, r.size.y) * 0.118; var cs := minf(r.size.x, r.size.y) * 0.042
	return PackedVector2Array([
		Vector2(r.position.x + cs, r.position.y), Vector2(r.end.x - cb, r.position.y),
		Vector2(r.end.x, r.position.y + cb), Vector2(r.end.x, r.end.y - cs),
		Vector2(r.end.x - cs, r.end.y), Vector2(r.position.x + cb, r.end.y),
		Vector2(r.position.x, r.end.y - cb), Vector2(r.position.x, r.position.y + cs),
	])


func _draw() -> void:
	var pal: Dictionary = S.PALETTE[_tier]
	var base_r := Rect2(size * Vector2(0.024, 0.018), size * Vector2(0.952, 0.964))
	var sh_alpha := (0.48 if _tier == "WHITE" else 0.72) * (1.0 - _dissolve)
	draw_colored_polygon(_chamfer_poly(Rect2(base_r.position + Vector2(4.0, 8.0 + _hover * 6.0), base_r.size)), Color(0.02, 0.03, 0.06, sh_alpha))
	if (_seam_glow > 0.01 or _hover > 0.05) and _dissolve < 0.05:
		var gcol: Color = pal["glow"]
		var ga := maxf(_seam_glow * 0.74, _hover * (0.24 if _tier == "WHITE" else 0.46))
		draw_colored_polygon(_chamfer_poly(base_r.grow(3.5 + _seam_glow * 5.0)), Color(gcol, ga * 0.34))
		var rim_p := _chamfer_poly(base_r.grow(1.5)); rim_p.append(rim_p[0])
		draw_polyline(rim_p, Color(gcol, ga), 2.0, true)


func _draw_art() -> void:
	if _spec.is_empty() or size.x < 40.0 or size.y < 40.0:
		return
	var font := get_theme_default_font(); var pal: Dictionary = S.PALETTE[_tier]
	var inn := _inner_rect(); var sc := clampf(size.x / 290.0, 0.56, 1.12)
	var accent: Color = pal["accent"]; var rule: Color = pal["rule"]; var tight := size.x < 210.0

	# 1. Top Header: ARM // XX + role tag + tier label
	var hdr_h := maxf(15.0, 21.0 * sc); var f_hdr := maxi(8, int(round(10.5 * sc)))
	var serial_txt := ("ARM//%02d" if tight else "ARM // %02d") % int(SERIAL_MAP.get(_module_id, _offer_index + 1))
	_art_canvas.draw_string(font, Vector2(inn.position.x + 3.0, inn.position.y + hdr_h - 3.5), serial_txt, HORIZONTAL_ALIGNMENT_LEFT, inn.size.x * 0.42, f_hdr, accent)
	var role_key := str(_spec.get("role", "TIER_2_TURRET")); var role_txt := str(ROLE_CN.get(role_key, "组件"))
	var ser_w := font.get_string_size(serial_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_hdr).x
	var f_role := maxi(8, int(round(9.5 * sc)))
	var rw := font.get_string_size(role_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_role).x + (6.0 if tight else 10.0)
	var rh := maxf(12.0, 15.0 * sc)
	var rrect := Rect2(inn.position.x + ser_w + (6.0 if tight else 9.0), inn.position.y + (hdr_h - rh) * 0.5 - 1.0, rw, rh)
	_art_canvas.draw_rect(rrect, Color(ROLE_COL.get(role_key, S.KLEIN), 0.94))
	_art_canvas.draw_rect(rrect, Color(accent, 0.72), false, 1.0)
	_art_canvas.draw_string(font, Vector2(rrect.position.x, rrect.end.y - 2.5), role_txt, HORIZONTAL_ALIGNMENT_CENTER, rw, f_role, Color.WHITE)
	_art_canvas.draw_string(font, Vector2(inn.position.x + 2.0, inn.position.y + hdr_h - 3.5), str(TIER_LABEL[_tier]), HORIZONTAL_ALIGNMENT_RIGHT, inn.size.x - (14.0 if tight else 18.0) * sc, f_hdr, accent)

	var bar_y := inn.position.y + hdr_h + 1.5; var bw := inn.size.x - 4.0
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0, bar_y, bw * 0.72, 2.5), accent)
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0 + bw * 0.74, bar_y, bw * 0.12, 2.5), S.KLEIN)
	_art_canvas.draw_rect(Rect2(inn.position.x + 2.0 + bw * 0.88, bar_y, bw * 0.12, 2.5), rule)

	# 2. Hero 3D Weapon Render Well (blueprint crosshair grid + hotkey + path tag)
	var well := _well_rect(); var grid_col := Color(accent, 0.10 if _tier == "WHITE" else 0.14)
	for gx in [0.25, 0.5, 0.75]:
		_art_canvas.draw_line(Vector2(well.position.x + well.size.x * gx, well.position.y + 3.0), Vector2(well.position.x + well.size.x * gx, well.end.y - 3.0), grid_col, 1.0)
	for gy in [0.33, 0.67]:
		_art_canvas.draw_line(Vector2(well.position.x + 3.0, well.position.y + well.size.y * gy), Vector2(well.end.x - 3.0, well.position.y + well.size.y * gy), grid_col, 1.0)
	_art_canvas.draw_arc(well.get_center(), minf(well.size.x, well.size.y) * 0.34, 0.0, TAU, 32, Color(accent, 0.16), 1.0, true)
	_art_canvas.draw_rect(well, rule, false, 1.0)
	var arm := 4.5 * sc
	for pt in [well.position + Vector2(5, 5), Vector2(well.end.x - 5, well.position.y + 5), Vector2(well.position.x + 5, well.end.y - 5), well.end - Vector2(5, 5)]:
		_art_canvas.draw_line(pt - Vector2(arm, 0), pt + Vector2(arm, 0), rule, 1.0)
		_art_canvas.draw_line(pt - Vector2(0, arm), pt + Vector2(0, arm), rule, 1.0)

	var f_tag := maxi(8, int(round(10.0 * sc))); var th := maxf(14.0, 17.0 * sc)
	var hk_txt := "[%d]" % (_offer_index + 1)
	var hk_w := maxf(24.0, font.get_string_size(hk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag).x + 8.0)
	var hk_r := Rect2(well.end.x - hk_w - 4.0, well.position.y + 4.0, hk_w, th)
	_art_canvas.draw_rect(hk_r, S.KLEIN if _hover > 0.3 else Color(pal["pill_bg"], 0.88)); _art_canvas.draw_rect(hk_r, Color(accent, 0.8), false, 1.0)
	_art_canvas.draw_string(font, Vector2(hk_r.position.x, hk_r.end.y - 3.0), hk_txt, HORIZONTAL_ALIGNMENT_CENTER, hk_w, f_tag, Color.WHITE)

	var pw := maxf(40.0 * sc, font.get_string_size(_path_name, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag).x + 8.0)
	var pr := Rect2(well.end.x - pw - 4.0, well.end.y - th - 4.0, pw, th)
	_art_canvas.draw_rect(pr, Color(pal["pill_bg"], 0.88)); _art_canvas.draw_rect(pr, Color(accent, 0.65), false, 1.0)
	_art_canvas.draw_string(font, Vector2(pr.position.x, pr.end.y - 3.0), _path_name, HORIZONTAL_ALIGNMENT_CENTER, pw, f_tag, pal["pill_fg"])

	# 3. Title + English Code + Key Stat Strip (inside lower-half shader text_quiet zone)
	var fr := _footer_rect(); var mid_top := well.end.y + 3.0 * sc; var mid_h := maxf(36.0, fr.position.y - mid_top - 3.0 * sc)
	_art_canvas.draw_line(Vector2(inn.position.x + 2.0, mid_top), Vector2(inn.end.x - 2.0, mid_top), rule, 1.0)
	var f_title := maxi(12, mini(int(round(20.0 * sc)), int(mid_h * 0.34)))
	var title_y := mid_top + f_title + 2.0 * sc
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, title_y), str(_spec.get("name", "组件")), HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_title, pal["title"])
	var f_sub := maxi(7, mini(int(round(9.5 * sc)), int(mid_h * 0.16)))
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, title_y + f_sub + 2.0 * sc), str(_spec.get("code", "")).replace("_", " "), HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_sub, pal["sub"])

	var stat_h := clampf(mid_h * 0.34, 16.0, 26.0)
	var stat_r := Rect2(inn.position.x + 2.0, fr.position.y - stat_h - 4.0 * sc, inn.size.x - 4.0, stat_h)
	_art_canvas.draw_rect(stat_r, Color(pal["well"], 0.94)); _art_canvas.draw_rect(stat_r, Color(accent, 0.50), false, 1.0)
	_art_canvas.draw_rect(Rect2(stat_r.position, Vector2(3.0, stat_h)), accent)
	var f_stat := maxi(8, mini(int(round(11.5 * sc)), int(stat_h * 0.62)))
	_art_canvas.draw_string(font, Vector2(stat_r.position.x + 6.0, stat_r.end.y - (stat_h - f_stat) * 0.42), _stat_short if tight else _stat_full, HORIZONTAL_ALIGNMENT_LEFT, stat_r.size.x - 9.0, f_stat, pal["body"])

	# 4. Integrated Recommendation Footer (chamfer-safe left target/delta pill + RewardDiagram right)
	var bl_cut := maxf(8.0, 13.0 * sc)
	var f_poly := PackedVector2Array([fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x + bl_cut, fr.end.y), Vector2(fr.position.x, fr.end.y - bl_cut)])
	_art_canvas.draw_colored_polygon(f_poly, Color(pal["well"], 0.92))
	var f_loop := PackedVector2Array([f_poly[0], f_poly[1], f_poly[2], f_poly[3], f_poly[4], f_poly[0]])
	_art_canvas.draw_polyline(f_loop, Color(accent if _rec_linked else rule, 0.78 if _rec_linked else 0.50), 1.0, true)

	var diag_frame := _diag_frame_rect()
	_art_canvas.draw_rect(diag_frame, Color("080c15", 0.55) if _tier != "WHITE" else Color("e5e0d4", 0.95))
	_art_canvas.draw_rect(diag_frame, Color(rule, 0.55), false, 1.0)

	var lx := fr.position.x + 5.0; var lw := maxf(36.0, diag_frame.position.x - lx - 5.0)
	var f_act := maxi(8, mini(int(round(11.5 * sc)), int(fr.size.y * 0.25)))
	_art_canvas.draw_string(font, Vector2(lx, fr.position.y + f_act + maxf(4.0, fr.size.y * 0.14)), _rec_action, HORIZONTAL_ALIGNMENT_LEFT, lw, f_act, pal["title"] if _rec_linked else pal["sub"])

	var pill_h := clampf(fr.size.y * 0.36, 16.0, 26.0)
	var pill_x := fr.position.x + bl_cut + 1.0; var pill_w := maxf(36.0, diag_frame.position.x - pill_x - 5.0)
	var pill_r := Rect2(pill_x, fr.end.y - pill_h - maxf(4.0, fr.size.y * 0.11), pill_w, pill_h)
	var p_bg: Color = (Color("182964") if _tier == "WHITE" else pal["pill_bg"]) if _rec_linked else Color(pal["well"])
	var p_fg: Color = (Color("fff4c8") if _tier == "GOLD" else Color.WHITE) if _rec_linked else pal["sub"]
	_art_canvas.draw_rect(pill_r, p_bg); _art_canvas.draw_rect(pill_r, accent if _rec_linked else rule, false, 1.2)
	var f_delta := maxi(8, mini(int(round(11.5 * sc)), int(pill_h * 0.62)))
	_art_canvas.draw_string(font, Vector2(pill_r.position.x + 2.0, pill_r.end.y - (pill_h - f_delta) * 0.42), _rec_delta, HORIZONTAL_ALIGNMENT_CENTER, pill_w - 4.0, f_delta, p_fg)
