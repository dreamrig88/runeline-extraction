class_name LoadoutItemTile
extends Control
## Obsidian Editorial Rotating Armory Shelf Card (M16 Pre-Dive Armory).
## Reuses M7 Blender frames/seals + card_foil_rarity.gdshader, M8 3D weapon sculptures
## (mod_<id>.png / module_back.png), and M7 3D directive emblems (emblem_<slug>.png).

signal slot_clicked(slot_index: int)

const FOIL_SHADER: Shader = preload("res://assets/shaders/card_foil_rarity.gdshader")
const S := preload("res://ui/DirectiveCardStyle.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")
const C := preload("res://ui/LoadoutArmoryChrome.gd")

var _slot_index := 0
var _slot := {}
var _rarity := "WHITE"
var _kind := "MODULE"
var _name_txt := ""
var _stat_full := ""
var _stat_short := ""
var _affordable := true
var _locked := false
var _sold := false
var _disabled_view := false
var _hovered := false
var _hover := 0.0
var _tilt := Vector2.ZERO
var _target_tilt := Vector2.ZERO
var _sweep := -0.5
var _time := 0.0

var _chassis: ColorRect
var _well_bg: ColorRect
var _art_rect: TextureRect
var _seal_rect: TextureRect
var _art_canvas: Control
var _frame_rect: TextureRect
var _sheen_rect: ColorRect
var _back_rect: TextureRect
var _overlay_canvas: Control
var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(142, 134)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL


func _ready() -> void:
	_build_layers()
	resized.connect(_layout_layers)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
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

	_art_rect = _make_tex_rect(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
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
	_back_rect.texture = M8.module_back_tex()
	_back_rect.visible = false

	_overlay_canvas = Control.new()
	_overlay_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay_canvas.draw.connect(_draw_overlay)
	add_child(_overlay_canvas)


func set_slot(slot_data: Dictionary, module_map: Dictionary, card_map: Dictionary, essence: int, read_only := false) -> void:
	_slot = slot_data.duplicate()
	_slot_index = int(slot_data.get("slot_index", 0))
	_rarity = str(slot_data.get("rarity", "WHITE"))
	if not S.PALETTE.has(_rarity):
		_rarity = "WHITE"
	_kind = str(slot_data.get("item_kind", "MODULE"))
	var tid := int(slot_data.get("template_id", 0))
	_locked = bool(slot_data.get("locked", false))
	_sold = bool(slot_data.get("sold", false))
	_disabled_view = read_only
	_affordable = essence >= int(slot_data.get("price", 0))
	_name_txt = C.item_name(_kind, tid, module_map, card_map)
	_stat_full = C.item_tag(_kind, tid, module_map, card_map, false)
	_stat_short = C.item_tag(_kind, tid, module_map, card_map, true)
	tooltip_text = ("通 W%d 解锁 %s 品阶" % [int(slot_data.get("unlock_best_wave", 2)), C.tier_cn(_rarity)]) if _locked \
		else ("%s · %s\n%s" % [_name_txt, _stat_full, C.item_desc(_kind, tid, module_map, card_map)])
	if _chassis == null:
		_build_layers()
	_frame_rect.texture = S.frame_tex(_rarity)
	_seal_rect.texture = S.seal_tex(_rarity)
	_art_rect.texture = C.item_texture(_kind, tid, card_map)
	_layout_layers()
	_sync_shader_params()
	_redraw_all()


func trigger_sweep() -> void:
	_sweep = 0.0


func get_slot_index() -> int: return _slot_index
func get_slot_data() -> Dictionary: return _slot
func get_art_texture() -> Texture2D: return _back_rect.texture if _locked else (_art_rect.texture if _art_rect != null else null)
func is_locked_slot() -> bool: return _locked
func is_sold_slot() -> bool: return _sold


func step_fx(dt: float, reduced: bool) -> void:
	_time += dt
	if _sweep >= 0.0:
		_sweep += dt * 3.4
		if _sweep > 1.35:
			_sweep = -0.5
	var smooth := 1.0 if reduced else (1.0 - exp(-14.0 * dt))
	_hover = lerpf(_hover, 1.0 if _hovered and not _locked and not _sold and not _disabled_view else 0.0, smooth)
	_tilt = _tilt.lerp(_target_tilt if (_hovered and not _locked and not _sold and not reduced) else Vector2.ZERO, smooth)
	_layout_parallax()
	for m in _mats:
		m.set_shader_parameter("u_time", _time)
		m.set_shader_parameter("u_hover", _hover)
		m.set_shader_parameter("u_tilt", _tilt)
		m.set_shader_parameter("u_sweep", _sweep)
	queue_redraw()


func _sync_shader_params() -> void:
	var tier_num := float(S.PALETTE[_rarity]["tier"])
	for m in _mats:
		m.set_shader_parameter("u_rarity", tier_num)
		m.set_shader_parameter("u_redline", 0.0)
		m.set_shader_parameter("u_dissolve", 0.0)
		m.set_shader_parameter("u_tilt", _tilt)
		m.set_shader_parameter("u_hover", _hover)
		m.set_shader_parameter("u_sweep", _sweep)
		m.set_shader_parameter("u_rect_size", size)


func _inner_rect() -> Rect2:
	return Rect2(size.x * 0.088, size.y * 0.068, size.x * 0.824, size.y * 0.864)


func _well_rect() -> Rect2:
	var inn := _inner_rect()
	var hdr_h := clampf(inn.size.y * 0.125, 15.0, 22.0)
	var well_h := inn.size.y * (0.37 if size.y < 165.0 else 0.43)
	return Rect2(inn.position.x + 2.0, inn.position.y + hdr_h + 3.0, inn.size.x - 4.0, well_h)


func _layout_layers() -> void:
	if _chassis == null:
		return
	for n in [_chassis, _art_canvas, _frame_rect, _sheen_rect, _back_rect, _overlay_canvas]:
		n.position = Vector2.ZERO
		n.size = size
	for m in _mats:
		m.set_shader_parameter("u_rect_size", size)
	var show_front := not _locked
	for n in [_chassis, _well_bg, _art_canvas, _art_rect, _seal_rect, _frame_rect, _sheen_rect]:
		n.visible = show_front
	_back_rect.visible = _locked
	_back_rect.modulate = Color(0.60, 0.64, 0.72, 0.90)
	var well := _well_rect()
	_well_bg.position = well.position
	_well_bg.size = well.size
	_well_bg.color = Color(S.PALETTE[_rarity]["well"], 0.92)
	_layout_parallax()
	_redraw_all()


func _layout_parallax() -> void:
	if _art_rect == null or size.x < 24.0 or size.y < 24.0:
		return
	var well := _well_rect()
	var asz := minf(well.size.x * 0.78, well.size.y * 0.88)
	_art_rect.position = well.get_center() - _tilt * (size.x * 0.018) - Vector2.ONE * (asz * 0.5)
	_art_rect.size = Vector2.ONE * asz
	var ssz := clampf(minf(size.x, size.y) * 0.125, 16.0, 28.0)
	_seal_rect.position = well.position + Vector2(3.0, 3.0) - _tilt * (size.x * 0.008)
	_seal_rect.size = Vector2.ONE * ssz


func _redraw_all() -> void:
	queue_redraw()
	if _art_canvas != null:
		_art_canvas.queue_redraw()
	if _overlay_canvas != null:
		_overlay_canvas.queue_redraw()


func _on_mouse_entered() -> void:
	_hovered = true
	if not _locked and not _sold and not _disabled_view:
		AudioManager.play_ui_hover()
	_redraw_all()


func _on_mouse_exited() -> void:
	_hovered = false
	_target_tilt = Vector2.ZERO
	_redraw_all()


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		if size.x > 4.0 and size.y > 4.0:
			_target_tilt = ((event.position - size * 0.5) / (size * 0.5)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
		return
	var pressed: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		accept_event()
		slot_clicked.emit(_slot_index)


func _draw() -> void:
	var base_r := Rect2(size * Vector2(0.024, 0.018), size * Vector2(0.952, 0.964))
	if _hover > 0.05 and not _locked and not _sold:
		var hcol := C.GOLD_HI if _rarity == "GOLD" else C.PAPER_HI
		draw_rect(base_r.grow(1.0), Color(hcol, _hover * 0.55), false, 1.2)


func _draw_hatching(cv: Control, rect: Rect2, col: Color, step := 12.0) -> void:
	var x_off := step
	while x_off < rect.size.x + rect.size.y:
		var p0 := Vector2(rect.position.x + maxf(0.0, x_off - rect.size.y), rect.position.y + minf(rect.size.y, x_off))
		var p1 := Vector2(rect.position.x + minf(rect.size.x, x_off), rect.position.y + maxf(0.0, x_off - rect.size.x))
		cv.draw_line(p0, p1, col, 1.0)
		x_off += step


func _draw_art() -> void:
	if _slot.is_empty() or _locked or size.x < 40.0 or size.y < 40.0:
		return
	var font := get_theme_default_font()
	var pal: Dictionary = S.PALETTE[_rarity]
	var inn := _inner_rect()
	var sc := clampf(minf(size.x / 210.0, size.y / 225.0), 0.58, 1.08)
	var tight := size.x < 185.0 or size.y < 175.0
	var accent: Color = pal["accent"]

	# 1. Header: Type pill + Tier label + Budget cost badge
	var hdr_h := clampf(inn.size.y * 0.125, 15.0, 22.0)
	var f_hdr := maxi(8, int(round(10.5 * sc)))
	var ktxt := C.kind_cn(_kind)
	var kw := font.get_string_size(ktxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_hdr).x + (8.0 if tight else 12.0)
	var kr := Rect2(inn.position.x + 2.0, inn.position.y + 1.0, kw, hdr_h - 2.0)
	_art_canvas.draw_rect(kr, C.TEAL if _kind == "CARD" else C.KLEIN)
	_art_canvas.draw_string(font, Vector2(kr.position.x, kr.end.y - 2.5), ktxt, HORIZONTAL_ALIGNMENT_CENTER, kw, f_hdr, C.PAPER_HI)

	var ttxt := C.tier_cn(_rarity)
	_art_canvas.draw_string(font, Vector2(kr.end.x + 4.0, kr.end.y - 2.5), ttxt, HORIZONTAL_ALIGNMENT_LEFT, inn.size.x * 0.36, f_hdr, accent)

	var bcost := int(_slot.get("budget_cost", 1))
	var btxt := "%d点" % bcost
	var bw := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_hdr).x + 8.0
	var br := Rect2(inn.end.x - bw - (10.0 if tight else 14.0), inn.position.y + 1.0, bw, hdr_h - 2.0)
	_art_canvas.draw_rect(br, Color(pal["pill_bg"], 0.94))
	_art_canvas.draw_rect(br, Color(accent, 0.56), false, 1.0)
	_art_canvas.draw_string(font, Vector2(br.position.x, br.end.y - 2.5), btxt, HORIZONTAL_ALIGNMENT_CENTER, bw, f_hdr, pal["pill_fg"])

	# 2. Hero 3D Art Well architectural crosshair + corner registration ticks
	var well := _well_rect()
	var gcol := Color(accent, 0.12 if _rarity == "WHITE" else 0.16)
	_art_canvas.draw_line(Vector2(well.get_center().x, well.position.y + 2.0), Vector2(well.get_center().x, well.end.y - 2.0), gcol, 1.0)
	_art_canvas.draw_line(Vector2(well.position.x + 2.0, well.get_center().y), Vector2(well.end.x - 2.0, well.get_center().y), gcol, 1.0)
	_art_canvas.draw_rect(well, Color(pal["rule"], 0.65), false, 1.0)
	C.draw_ticks(_art_canvas, well, Color(accent, 0.34), 0.0, 2.5)

	# 3. Title + Stat/Effect tag + Price Footer (crisp editorial plate)
	var foot_h := clampf(inn.size.y * 0.155, 19.0, 29.0)
	var foot_r := Rect2(inn.position.x + 2.0, inn.end.y - foot_h, inn.size.x - 4.0, foot_h)
	var mid_top := well.end.y + 3.0
	var mid_h := maxf(28.0, foot_r.position.y - mid_top - 3.0)

	var f_title := maxi(11, mini(int(round(16.0 * sc)), int(mid_h * 0.44)))
	_art_canvas.draw_string(font, Vector2(inn.position.x + 4.0, mid_top + f_title), _name_txt,
		HORIZONTAL_ALIGNMENT_LEFT, inn.size.x - 8.0, f_title, pal["title"])

	var stat_h := clampf(mid_h * 0.46, 15.0, 24.0)
	var stat_r := Rect2(inn.position.x + 2.0, foot_r.position.y - stat_h - 3.0, inn.size.x - 4.0, stat_h)
	_art_canvas.draw_rect(stat_r, Color(pal["well"], 0.94))
	_art_canvas.draw_rect(stat_r, Color(C.PAPER_HI, 0.16) if _rarity == "WHITE" else Color(accent, 0.32), false, 1.0)
	_art_canvas.draw_rect(Rect2(stat_r.position, Vector2(2.0, stat_h)), accent)
	var stxt := _stat_short if tight else _stat_full
	var max_sw := stat_r.size.x - 9.0
	var f_stat := maxi(8, mini(int(round(11.0 * sc)), int(stat_h * 0.62)))
	while f_stat > 8 and font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_stat).x > max_sw:
		f_stat -= 1
	if font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_stat).x > max_sw:
		while stxt.length() > 2 and font.get_string_size(stxt + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, f_stat).x > max_sw:
			stxt = stxt.left(stxt.length() - 1)
		stxt += "…"
	_art_canvas.draw_string(font, Vector2(stat_r.position.x + 6.0, stat_r.end.y - (stat_h - f_stat) * 0.38),
		stxt, HORIZONTAL_ALIGNMENT_LEFT, max_sw + 1.0, f_stat, pal["body"])

	var price := int(_slot.get("price", 0))
	var pbg := Color("172238") if (_hovered and _affordable and not _sold) else (Color("0f141f") if _affordable else Color("241216"))
	var pbd := Color(C.GOLD, 0.76) if _affordable else Color(C.CRIMSON_HI, 0.74)
	var pfg := C.GOLD_HI if _affordable else Color("f2a0a8")
	_art_canvas.draw_rect(foot_r, pbg)
	_art_canvas.draw_rect(foot_r, pbd, false, 1.0)
	var f_price := maxi(10, mini(int(round(13.0 * sc)), int(foot_h * 0.58)))
	_art_canvas.draw_string(font, Vector2(foot_r.position.x, foot_r.end.y - (foot_h - f_price) * 0.36),
		"◈ %d 灵髓" % price, HORIZONTAL_ALIGNMENT_CENTER, foot_r.size.x, f_price, pfg)


func _draw_overlay() -> void:
	if size.x < 24.0 or size.y < 24.0:
		return
	var font := get_theme_default_font()
	var sc := clampf(minf(size.x / 210.0, size.y / 225.0), 0.58, 1.08)
	var inner := _inner_rect()
	if _locked:
		_overlay_canvas.draw_rect(inner, Color("080b12", 0.62))
		_draw_hatching(_overlay_canvas, inner, Color(C.PAPER_HI, 0.055), 12.0)
		var accent: Color = C.TIER_SPINE.get(_rarity, C.GOLD)
		_overlay_canvas.draw_rect(inner, Color(C.PAPER_HI, 0.18), false, 1.0)
		var plate_h := clampf(inner.size.y * 0.42, 46.0, 82.0)
		var plate := Rect2(inner.position.x + 6.0, inner.get_center().y - plate_h * 0.5, inner.size.x - 12.0, plate_h)
		_overlay_canvas.draw_rect(plate, Color("0b0f17", 0.96))
		_overlay_canvas.draw_rect(plate, Color(C.PAPER_HI, 0.24), false, 1.0)
		_overlay_canvas.draw_rect(Rect2(plate.position, Vector2(plate.size.x, 2.0)), accent)
		C.draw_ticks(_overlay_canvas, plate, Color(accent, 0.48), 0.0, 2.5)
		var wreq := int(_slot.get("unlock_best_wave", 2))
		var f_sub := maxi(8, int(round(10.0 * sc)))
		var f_main := maxi(11, int(round(15.0 * sc)))
		_overlay_canvas.draw_string(font, Vector2(plate.position.x, plate.position.y + plate_h * 0.34),
			"SEALED // %s · %d点" % [C.tier_cn(_rarity), int(_slot.get("budget_cost", 2))],
			HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, f_sub, accent)
		_overlay_canvas.draw_string(font, Vector2(plate.position.x, plate.position.y + plate_h * 0.72),
			"通 W%d 解锁" % wreq, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, f_main, C.PAPER_HI)
	elif _sold:
		_overlay_canvas.draw_rect(inner, Color("080b12", 0.68))
		_draw_hatching(_overlay_canvas, inner, Color(C.PAPER_HI, 0.08), 12.0)
		var sh := clampf(inner.size.y * 0.24, 28.0, 42.0)
		var stamp := Rect2(inner.position.x + 8.0, inner.get_center().y - sh * 0.5, inner.size.x - 16.0, sh)
		_overlay_canvas.draw_rect(stamp, Color("0d121c", 0.97))
		_overlay_canvas.draw_rect(stamp, Color(C.GOLD, 0.78), false, 1.0)
		_overlay_canvas.draw_rect(stamp.grow(-2.5), Color(C.GOLD, 0.22), false, 1.0)
		C.draw_ticks(_overlay_canvas, stamp, Color(C.GOLD, 0.62), 0.0, 2.2)
		var f_st := maxi(10, int(round(13.0 * sc)))
		_overlay_canvas.draw_string(font, Vector2(stamp.position.x, stamp.end.y - (sh - f_st) * 0.36),
			"已入库  /  SOLD", HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x, f_st, C.GOLD_HI)
