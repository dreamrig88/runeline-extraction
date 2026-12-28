class_name StageHubWidget
extends PanelContainer
## Compact Home expedition progress bar + shared M15 campaign/tier helpers.

const H_INK := Color("10182c")
const H_BLUE := Color("0e2eff")
const H_GOLD := Color("d4982a")
const H_PURPLE := Color("b896ff")

const FALLBACK_UNLOCKS := {
	200104: 1, 200203: 2, 200106: 3, 200204: 4, 200105: 5,
	200002: 6, 200107: 7, 200206: 8, 200205: 9, 200003: 10,
}
const FALLBACK_POWER := {
	200001: 42, 200101: 46, 200102: 48, 200103: 40, 200201: 50, 200202: 52,
	200002: 68, 200104: 66, 200105: 70, 200106: 64, 200203: 72, 200204: 68,
	200003: 90, 200107: 86, 200205: 94, 200206: 92,
}
static var _enemy_cache := {}
static var _mod_cache := {}
static var _modules_json_cache := []
static var _stages_json_cache := {}

var _row := HBoxContainer.new()
var _progress_lbl := Label.new()
var _cleared := 0
var _scan := -2.0
var _scan_tween: Tween
var reduced_motion := false
var stages_btn: Button
var endless_btn: Button
var _compact_mode := false
var _last_snap := {}
var _last_stages := {}


static func load_json_safe(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	return PlatformAdapter.load_json_resource(res_path)


static func cached_stages() -> Dictionary:
	if _stages_json_cache.is_empty():
		_stages_json_cache = load_json_safe("res://data/stages.json")
	return _stages_json_cache


static func default_campaign(snap: Dictionary) -> Dictionary:
	var c: Dictionary = snap.get("campaign", {}) as Dictionary if snap.get("campaign", {}) is Dictionary else {}
	var cleared: Array = c.get("cleared_stages", [])
	var unlocked: Array = c.get("unlocked_modules", [200001, 200101, 200102, 200103, 200201, 200202])
	return {
		"active_stage_id": int(c.get("active_stage_id", 0)),
		"selected_stage": int(c.get("selected_stage", 1)),
		"cleared_stages": cleared,
		"stage_stars": c.get("stage_stars", {}) as Dictionary,
		"total_stars": int(c.get("total_stars", 0)),
		"unlocked_modules": unlocked,
		"unlocked_module_count": int(c.get("unlocked_module_count", unlocked.size())),
		"total_module_count": int(c.get("total_module_count", 16)),
		"endless_unlocked": bool(c.get("endless_unlocked", false)),
		"endless_best_wave": int(c.get("endless_best_wave", 0)),
	}


static func resolve_stages(stages_doc: Dictionary) -> Array:
	var src := stages_doc if not stages_doc.is_empty() else cached_stages()
	var arr: Variant = src.get("stages", [])
	return arr as Array if arr is Array else []


static func find_stage(stages_doc: Dictionary, stage_id: int) -> Dictionary:
	var src := stages_doc if not stages_doc.is_empty() else cached_stages()
	if stage_id == 99:
		var end_v: Variant = src.get("endless", {})
		return end_v as Dictionary if (end_v is Dictionary and not (end_v as Dictionary).is_empty()) else {"stage_id": 99, "code": "∞", "name": "深渊无尽", "bg_theme": "vault", "subtitle": "全武器 16/16 解封 · 无上限波次与倍率冲榜"}
	for item in resolve_stages(src):
		if item is Dictionary and int((item as Dictionary).get("stage_id", (item as Dictionary).get("id", 0))) == stage_id: return item as Dictionary
	return {"stage_id": stage_id, "code": "S%02d" % stage_id, "name": "雾蚀外廊", "wave_count": 3, "pacing_beat": "序", "bg_theme": "corridor", "star_hp_threshold": 70}


static func tier_of(mid: int, stages_doc: Dictionary = {}) -> int:
	var tiers: Dictionary = stages_doc.get("module_tiers", {}) as Dictionary
	var raw := str(tiers.get(str(mid), tiers.get(mid, "")))
	if raw in ["3", "GOLD", "T3"]: return 3
	if raw in ["2", "PURPLE", "T2"]: return 2
	if raw in ["1", "WHITE", "T1"]: return 1
	var code := WeaponOfferCard.tier_for_module(mid)
	return 3 if code == "GOLD" else (2 if code == "PURPLE" else 1)


static func tier_meta(tier: int) -> Dictionary:
	if tier == 3:
		return {"label": "T3 曜金", "col": Color("f5c451"), "border": H_GOLD, "bg": Color("241b0c", 0.94)}
	if tier == 2:
		return {"label": "T2 紫曜", "col": H_PURPLE, "border": Color("9b72f2"), "bg": Color("1a1530", 0.94)}
	return {"label": "T1 素印", "col": Color("b8c6e0"), "border": Color("6e81a6"), "bg": Color("131c2e", 0.94)}


static func power_rating(mid: int, spec: Dictionary, stages_doc: Dictionary = {}) -> int:
	if spec.has("power_rating"):
		return clampi(int(spec.get("power_rating", 50)), 1, 100)
	var table: Dictionary = stages_doc.get("weapon_power", stages_doc.get("power_ratings", {})) as Dictionary
	if table.has(str(mid)): return clampi(int(table[str(mid)]), 1, 100)
	if table.has(mid): return clampi(int(table[mid]), 1, 100)
	return int(FALLBACK_POWER.get(mid, 45))


static func unlock_stage_for(mid: int, stages_doc: Dictionary) -> int:
	for s in resolve_stages(stages_doc):
		if s is Dictionary and int((s as Dictionary).get("unlock_module_id", 0)) == mid:
			return int((s as Dictionary).get("stage_id", 0))
	return int(FALLBACK_UNLOCKS.get(mid, 0))


static func module_tex(mid: int) -> Texture2D:
	if _mod_cache.has(mid): return _mod_cache[mid]
	var path := "res://assets/modules/mod_%d.png" % mid
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_mod_cache[mid] = tex
	return tex


static func enemy_tex(eid: int) -> Texture2D:
	if _enemy_cache.has(eid): return _enemy_cache[eid]
	var path := "res://assets/art/combat/enemy_%d.png" % eid
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_enemy_cache[eid] = tex
	return tex


static func build_campaign_button() -> Button:
	var b := Button.new()
	b.text = "战役航图"; b.custom_minimum_size = Vector2(86, 42); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 12); TechChrome.style_button(b, "klein", 5.0, Vector2(9, 2))
	b.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
	b.pressed.connect(func() -> void: AudioManager.play_ui_click())
	return b


static func format_launch_copy(snap: Dictionary, stages_doc: Dictionary = {}) -> Dictionary:
	if str(snap.get("phase", "HUB")) != "HUB":
		return {"title": "继续深渊", "sub": "返回当前战局 · CONTINUE"}
	var c := default_campaign(snap)
	var sid := int(c["selected_stage"])
	if sid == 99 and bool(c["endless_unlocked"]):
		return {"title": "接入深渊无尽", "sub": "∞ 最高波次 W%02d · 无限挑战" % int(c["endless_best_wave"])}
	sid = clampi(sid, 1, 10)
	var st := find_stage(stages_doc, sid)
	var sname := str(st.get("name", "雾蚀外廊"))
	var umid := int(st.get("unlock_module_id", 0))
	var sub := "%s · %d 波" % [sname, int(st.get("wave_count", st.get("waves", 3)))]
	if umid > 0 and not (umid in (c["unlocked_modules"] as Array)):
		if _modules_json_cache.is_empty():
			_modules_json_cache = load_json_safe("res://data/modules.json").get("modules", []) as Array
		for m in _modules_json_cache:
			if m is Dictionary and int(m.get("id", 0)) == umid:
				sub = "%s · 解锁%s" % [sname, str(m.get("name", ""))]
				break
	elif int((c["stage_stars"] as Dictionary).get(str(sid), 0)) > 0:
		sub = "%s · 最高 %d★" % [sname, int((c["stage_stars"] as Dictionary).get(str(sid), 0))]
	return {"title": "接入 S%02d" % sid, "sub": sub}


func _init() -> void:
	name = "StageHubWidget"
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	draw.connect(_draw_backdrop)
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)
	var face := FontVariation.new()
	face.base_font = ThemeFactory.TYPEFACE
	face.variation_embolden = 0.24
	_progress_lbl.add_theme_font_override("font", face)
	_progress_lbl.add_theme_color_override("font_color", H_INK)
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_lbl.resized.connect(queue_redraw)
	_row.add_child(_progress_lbl)


func bind_buttons(p_stages_btn: Button, p_endless_btn: Button) -> void:
	stages_btn = p_stages_btn
	endless_btn = p_endless_btn
	for btn in [stages_btn, endless_btn]:
		var gold: bool = btn == endless_btn
		btn.accessibility_name = "深渊无尽" if gold else "战役航图"
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.mouse_entered.connect(_hover)
		btn.focus_entered.connect(_trace)
		btn.pressed.connect(func() -> void: AudioManager.play_ui_click())
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var down: bool = state in ["pressed", "hover_pressed"]
			var lit: bool = state in ["hover", "focus"]
			var cut := TechChrome.make_chamfer("amber" if gold else "klein", 6, Vector2(6, 2))
			cut.accent_width = 0
			cut.show_ticks = false
			cut.border_width = 1
			cut.border_color = Color("ac771c") if gold else H_BLUE
			if gold:
				cut.fill_color = Color("fed784") if lit else Color("fff0cc")
			else:
				cut.fill_color = H_BLUE if lit else Color("eff2ff")
			if down: cut.fill_color = H_INK
			btn.add_theme_stylebox_override(state, cut)
			var color_name: String = "font_color" if state == "normal" else "font_" + state + "_color"
			var ink: Color = Color("533611") if gold else H_BLUE
			btn.add_theme_color_override(color_name, Color.WHITE if down or (lit and not gold) else ink)
		_row.add_child(btn)
	refresh({}, {})


func _hover() -> void:
	AudioManager.play_ui_hover()
	_trace()


func _trace() -> void:
	if _scan_tween: _scan_tween.kill()
	if reduced_motion:
		_set_scan(-2.0)
		return
	_scan_tween = create_tween()
	_scan_tween.tween_method(_set_scan, -1.0, 11.0, 0.36)


func _set_scan(v: float) -> void:
	_scan = v
	queue_redraw()


func _draw_backdrop() -> void:
	if size.x <= 2.0 or size.y <= 2.0: return
	var w := _progress_lbl.size.x
	HomeLandmark.draw_mist(self, Rect2(-36, -7, w + 72, size.y + 14), 0.86)
	var ink := H_GOLD if endless_btn and endless_btn.visible else H_BLUE
	# Ten survey marks, with a longer break between the two acts.
	var step := (w - 4.0) / 10.0
	for i in 10:
		var start := roundf(i * step) + (4.0 if i >= 5 else 0.0)
		var stop := roundf((i + 1) * step) + (4.0 if i >= 5 else 0.0) - 2.0
		var light := maxf(0, 1.0 - absf(_scan - i)) if not reduced_motion else 0.0
		var col := ink if i < _cleared else Color(H_INK, 0.25)
		var h := (3.0 if i < _cleared else 2.0) + roundf(2.0 * light)
		draw_rect(Rect2(start, size.y - h - 4, stop - start, h), col.lerp(Color("56bcff"), light))
		if i == _cleared:
			draw_rect(Rect2(start, size.y - 7, 3, 3), ink)


func refresh(snap: Dictionary, stages_doc: Dictionary = {}) -> Dictionary:
	_last_snap = snap
	_last_stages = stages_doc if not stages_doc.is_empty() else _last_stages
	var c := default_campaign(snap)
	_cleared = (c["cleared_stages"] as Array).size()
	var args := [_cleared, int(c["unlocked_module_count"]), int(c["total_module_count"]), int(c["total_stars"])]
	_progress_lbl.text = ("战役 %d/10  ·  武器 %d/%d  ·  ★%d/30" if _compact_mode else "战役  %d/10    ·    武器  %d/%d    ·    ★ %d/30") % args
	_progress_lbl.add_theme_font_size_override("font_size", 11 if _compact_mode else 13)
	_progress_lbl.custom_minimum_size.x = 181 if _compact_mode else 246
	if stages_btn and endless_btn:
		_row.add_theme_constant_override("separation", 5 if _compact_mode else 12)
		stages_btn.text = "战役航图"
		stages_btn.custom_minimum_size = Vector2(68 if _compact_mode else 90, 42)
		endless_btn.visible = bool(c["endless_unlocked"]) and str(snap.get("phase","HUB")) == "HUB"
		endless_btn.text = "∞ 无尽"
		endless_btn.custom_minimum_size = Vector2(58 if _compact_mode else 78, 42)
		for btn in [stages_btn, endless_btn]:
			btn.add_theme_font_size_override("font_size", 12 if _compact_mode else 14)
	queue_redraw()
	return format_launch_copy(snap, _last_stages)


func portrait_offset() -> float:
	return size.y * scale.y + 6.0 if visible else 0.0


func place(vp: Vector2, safe_start: Vector2, safe_end: Vector2, left_bar: Control, right_bar: Control, portrait: bool, compact: bool, bars_alpha: float, rise: float) -> void:
	var gap_l := left_bar.position.x + left_bar.size.x * left_bar.scale.x + 8.0
	var gap_r := right_bar.position.x - 8.0
	var next_compact := portrait or compact or gap_r - gap_l < 456.0 * scale.x
	if next_compact != _compact_mode:
		_compact_mode = next_compact
		refresh(_last_snap, _last_stages)
	modulate.a = bars_alpha
	size = get_combined_minimum_size()
	var extent := size * scale
	if not portrait and gap_r - gap_l >= extent.x:
		var centered := vp.x * 0.5 - extent.x * 0.5
		position = Vector2(roundf(clampf(centered, gap_l, gap_r - extent.x)), left_bar.position.y)
	else:
		var top := right_bar.position.y + right_bar.size.y * right_bar.scale.y
		position = Vector2(roundf((vp.x - safe_start.x - safe_end.x - extent.x) * 0.5 + safe_start.x), top + 6.0 - rise * 0.3)
	queue_redraw()
