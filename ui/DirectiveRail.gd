class_name DirectiveRail
extends Control
## Editorial Klein-Blue Directive Card Rail (M6): card rendering, drag/hold/hotkey 1/2/3/R,
## 0.15x <=3.0s bullet-time, 1px cubic Bezier tether to RuneGridBoard, and archival tooltip.

signal card_played(payload: Dictionary)

const PAPER := Color("f4f1ea"); const PAPER_RL := Color("fdf4e4"); const PAPER_NEXT := Color("e6e4dd")
const INK := Color("10182c"); const INK_SOFT := Color("2e3547"); const KLEIN := Color("0e2eff")
const VENT_ICE := Color("2a7fa8"); const VERMILION := Color("d12638"); const GOLD := Color("ffe19a")
const IDLE := -2; const MOUSE := -1; const DRAG_PX := 12.0

const REJECT_TEXT := {
	"CARD_LOCKED": "策令系统将在第 2 波解锁", "CARD_NOT_IN_HAND": "该策令已不在手中",
	"CARD_TARGET_MISMATCH": "策令目标类型不匹配", "CARD_BAD_TARGET": "无效的目标格位",
	"CARD_NO_TARGET": "当前战场没有可锁定目标", "CARD_SOURCE_OFFLINE": "源模块已熔断断电 · 可拖至过载阀回炉",
	"CARD_OVERHEAT": "出牌热量将超过 100% · 请先散热或泄压", "CARD_NOTHING_TO_VENT": "热量不足 15.0% · 无需泄压",
	"CARD_WALL_TOO_LOW": "城门生命不足 11 · 无法血祭", "CARD_WAVE_LIMIT": "本波该策令施放次数已达上限",
	"CARD_RECYCLE_COOLDOWN": "回炉冷却中 · 请稍候再弃换", "CARD_GCD": "策令调谐间隔中（1.0 秒）",
}

var _card_defs := {}; var _card_rules := {}; var _snapshot := {}
var _board: RuneGridBoard; var _stage: CombatStage; var _ribbon: Control; var _overlay: Control
var _hand: Array = []; var _next_card := {}; var _picked_enemy := {}
var _portrait := false; var _unlocked := false; var _aim_usable := false; var _aim_key_mode := false
var _drag_moved := false; var _recycle_hover := false
var _hover_idx := -1; var _aim_idx := -1; var _aim_uid := 0; var _pointer_id := IDLE; var _shake_idx := -1
var _aim_elapsed := 0.0; var _aim_max_sec := 3.0; var _aim_scale := 0.15; var _shake_time := 0.0
var _drag_origin := Vector2.ZERO; var _drag_pos := Vector2.ZERO

func _ready() -> void:
	name = "DirectiveRail"; mouse_filter = MOUSE_FILTER_STOP
	size_flags_vertical = SIZE_SHRINK_CENTER; custom_minimum_size = Vector2(534, 74)
	_overlay = Control.new()
	_overlay.name = "DirectiveOverlay"; _overlay.top_level = true; _overlay.z_index = 20
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay); add_child(_overlay)
	visibility_changed.connect(func() -> void:
		_overlay.visible = _unlocked and is_visible_in_tree()
		if not _overlay.visible: cancel_aim()
	)
	mouse_exited.connect(func() -> void:
		if _hover_idx >= 0: _hover_idx = -1; (func(): if _aim_idx < 0: _sync_previews()).call(); _redraw()
	)

func configure(cards_data: Dictionary, _rules_data: Dictionary, _modules_data: Dictionary,
		board: RuneGridBoard, stage: CombatStage, ribbon: Control) -> void:
	_card_rules = cards_data.get("card_rules", {})
	_aim_scale = float(int(_card_rules.get("aim_time_scale_milli", 150))) * 0.001
	_aim_max_sec = float(int(_card_rules.get("aim_max_real_ms", 3000))) * 0.001
	_board = board; _stage = stage; _ribbon = ribbon; _card_defs.clear()
	var prep_tags := {}
	for c in cards_data.get("cards", []):
		_card_defs[int(c["id"])] = c
		var gch := str(c.get("short_name", "")).left(1)
		for tid_v in c.get("source_template_ids", []): prep_tags[int(tid_v)] = gch
	if _board != null and _board.has_method("set_module_card_tags"): _board.set_module_card_tags(prep_tags)
func set_portrait_mode(portrait: bool) -> void:
	if _portrait == portrait: return
	_portrait = portrait; custom_minimum_size = Vector2(0, 82) if _portrait else Vector2(534, 74)
	size_flags_horizontal = SIZE_EXPAND_FILL if _portrait else SIZE_SHRINK_CENTER; _redraw()

func sync(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_unlocked = str(snapshot.get("phase", "")) == "COMBAT" and bool(snapshot.get("cards_unlocked", false))
	_hand = snapshot.get("cards_hand", []) as Array if _unlocked else []
	_next_card = snapshot.get("cards_next", {}) as Dictionary if _unlocked else {}
	if not _unlocked:
		cancel_aim(); _hover_idx = -1
	elif _aim_idx >= 0:
		var found := -1
		for i in _hand.size():
			if int(_hand[i].get("card_uid", 0)) == _aim_uid: found = i; break
		if found < 0: cancel_aim()
		else: _aim_idx = found; _aim_usable = _is_usable(_hand[found]); _sync_previews()
	elif _hover_idx >= _hand.size():
		_hover_idx = -1; _sync_previews()
	_overlay.visible = _unlocked and is_visible_in_tree()
	_redraw()

func is_aiming() -> bool: return _aim_idx >= 0 and _unlocked
func is_bullet_time_active() -> bool: return _unlocked and _aim_idx >= 0 and _aim_usable and _aim_elapsed < _aim_max_sec
func aim_time_scale() -> float: return _aim_scale
func _redraw() -> void: queue_redraw(); _overlay.queue_redraw()
func _is_usable(e: Dictionary) -> bool: return bool(e.get("affordable", false)) and not bool(e.get("offline", false)) and int(_snapshot.get("cards_gcd_left", 0)) <= 0

func step_aim(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time <= 0.0: _shake_idx = -1
		queue_redraw()
	if _aim_idx >= 0:
		if _aim_usable:
			_aim_elapsed += delta
			if _aim_elapsed >= _aim_max_sec: cancel_aim(); return
		_redraw()

func cancel_aim() -> void:
	var was := _aim_idx >= 0 or _pointer_id != IDLE
	_aim_idx = -1; _aim_uid = 0; _aim_usable = false; _aim_key_mode = false
	_aim_elapsed = 0.0; _pointer_id = IDLE; _drag_moved = false; _recycle_hover = false; _picked_enemy = {}
	if was: _sync_previews(); _redraw()

func handle_sim_events(events: Array) -> void:
	for evt in events:
		var etype := str(evt.get("type", "")); var p: Dictionary = evt.get("payload", {})
		if etype == "EVT_CARD_PLAYED":
			var rl := bool(p.get("redline", false))
			if int(p.get("heat_delta_milli", 0)) < 0: AudioManager.play_sfx("sfx_insure", 1.25 if rl else 1.08, -1.5)
			else:
				AudioManager.play_sfx("sfx_refine", 1.28 if rl else 1.10, -1.5)
				if rl: AudioManager.play_sfx("sfx_crit", 1.06, -4.5)
		elif etype == "EVT_CARD_RECYCLED": AudioManager.play_sfx("sfx_ui_click", 0.76, -1.0)
		elif etype == "EVT_CARD_DRAWN": AudioManager.play_sfx("sfx_ui_hover", 1.18, -7.5)

func handle_rejection(p: Dictionary) -> String:
	var code := str(p.get("code", ""))
	if not REJECT_TEXT.has(code): return ""
	_shake_idx = maxi(0, _aim_idx if _aim_idx >= 0 else _hover_idx)
	_shake_time = 0.28; queue_redraw()
	return str(REJECT_TEXT[code])

func play_card_slot(slot_idx: int, enemy_pick := {}) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size(): return
	var entry: Dictionary = _hand[slot_idx]
	var ttype := str(_card_defs.get(int(entry.get("card_id", 0)), {}).get("target_type", "SOURCE"))
	var pick := enemy_pick if not enemy_pick.is_empty() else _default_enemy_pick()
	var payload := {"card_uid": int(entry["card_uid"]), "target_type": ttype,
		"target_cell": -1 if ttype == "ENEMY" else int(entry.get("source_cell", -1)),
		"target_enemy_uid": int(pick.get("enemy_uid", 0)) if ttype == "ENEMY" else 0,
		"target_lane_milli": int(pick.get("lane_pos_milli", 0)) if ttype == "ENEMY" else 0}
	cancel_aim(); card_played.emit(payload)

func recycle_card_slot(slot_idx: int) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size(): return
	var uid := int(_hand[slot_idx]["card_uid"]); cancel_aim()
	card_played.emit({"card_uid": uid, "target_type": "RECYCLE", "target_cell": -1, "target_enemy_uid": 0, "target_lane_milli": 0})

func start_aim_slot(slot_idx: int, key_mode := true) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size(): return
	_aim_idx = slot_idx; _aim_uid = int(_hand[slot_idx]["card_uid"]); _aim_usable = _is_usable(_hand[slot_idx])
	_aim_key_mode = key_mode; _aim_elapsed = 0.0; _drag_moved = false; _recycle_hover = false
	_picked_enemy = _default_enemy_pick()
	AudioManager.play_sfx("sfx_pick", 1.08, -4.0); _sync_previews(); _redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]: cancel_aim()

func _default_enemy_pick() -> Dictionary:
	var best := {}; var best_lane := -1; var best_uid := 1 << 30
	for e in _snapshot.get("enemies", []):
		var lane := int(e.get("lane_pos_milli", 0)); var uid := int(e.get("enemy_uid", 0))
		if lane > best_lane or (lane == best_lane and uid < best_uid):
			best_lane = lane; best_uid = uid; best = {"enemy_uid": uid, "lane_pos_milli": lane}
	return best

func _layout_rects() -> Dictionary:
	var cards: Array = []
	if _portrait:
		var x0 := maxf(0.0, floorf((size.x - 512.0) * 0.5))
		for i in 3: cards.append(Rect2(x0 + 81.0 + float(i) * 126.0, 0.0, 122.0, 82.0))
		return {"valve": Rect2(x0, 0.0, 76.0, 82.0), "cards": cards, "next": Rect2(x0 + 460.0, 7.0, 52.0, 68.0)}
	var y0 := maxf(0.0, floorf((size.y - 72.0) * 0.5))
	for i in 3: cards.append(Rect2(float(i) * 156.0, y0, 150.0, 72.0))
	return {"valve": Rect2(), "cards": cards, "next": Rect2(470.0, y0 + 4.0, 64.0, 64.0)}

func get_recycle_global_rect() -> Rect2:
	if _portrait:
		var r: Rect2 = _layout_rects()["valve"]
		return Rect2(get_global_transform_with_canvas() * r.position, r.size)
	return _ribbon.valve_global_rect() if (_ribbon != null and _ribbon.has_method("valve_global_rect")) else Rect2()

func _hit_card_local(pos: Vector2) -> int:
	var cards: Array = _layout_rects()["cards"]
	for i in mini(cards.size(), _hand.size()):
		if (cards[i] as Rect2).has_point(pos): return i
	return -1

func _commit_cast(idx: int, gpos: Vector2) -> void:
	var is_enemy := str(_card_defs.get(int(_hand[idx]["card_id"]), {}).get("target_type", "SOURCE")) == "ENEMY"
	var pick := _stage.pick_enemy_at(gpos) if (is_enemy and _stage != null) else {}
	play_card_slot(idx, pick if not pick.is_empty() else _picked_enemy)

func _gui_input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or event.device == InputEvent.DEVICE_ID_EMULATION: return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion): return
	if event is InputEventMouseMotion and _pointer_id == IDLE:
		var hi := _hit_card_local(event.position)
		if hi != _hover_idx:
			_hover_idx = hi
			if hi >= 0: AudioManager.play_ui_hover()
			if _aim_idx < 0: _sync_previews()
			_redraw()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _aim_idx >= 0: AudioManager.play_ui_close(); cancel_aim(); accept_event()
		return
	if (event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT) or not event.is_pressed() or _pointer_id != IDLE: return
	var hit := _hit_card_local(event.position)
	if hit < 0: return
	accept_event()
	var gpos: Vector2 = get_global_transform_with_canvas() * event.position
	if _aim_key_mode and _aim_idx == hit and str(_card_defs.get(int(_hand[hit]["card_id"]), {}).get("target_type", "SOURCE")) == "SOURCE":
		play_card_slot(hit); return
	_pointer_id = event.index if touch else MOUSE; _drag_origin = gpos; _drag_pos = gpos
	start_aim_slot(hit, false)

func _input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or event.device == InputEvent.DEVICE_ID_EMULATION: return
	if _pointer_id == IDLE and not (_aim_key_mode and _aim_idx >= 0): return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		AudioManager.play_ui_close(); cancel_aim(); get_viewport().set_input_as_handled(); return
	if _pointer_id != IDLE:
		if (event.index if touch else MOUSE) != _pointer_id: return
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			_drag_pos = event.position
			if _drag_pos.distance_to(_drag_origin) >= DRAG_PX: _drag_moved = true
			_update_aim_target(_drag_pos); get_viewport().set_input_as_handled()
		elif not event.is_pressed() and (touch or event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			var idx := _aim_idx; var gpos: Vector2 = event.position
			if event.is_canceled() or idx < 0 or idx >= _hand.size(): cancel_aim(); return
			_update_aim_target(gpos)
			if get_recycle_global_rect().grow(6.0).has_point(gpos): recycle_card_slot(idx)
			elif not _drag_moved and get_global_rect().has_point(gpos): _pointer_id = IDLE; _aim_key_mode = true; _redraw()
			elif (get_parent().get_global_rect() if get_parent() is Control else get_global_rect()).has_point(gpos):
				AudioManager.play_ui_close(); cancel_aim()
			else: _commit_cast(idx, gpos)
		return
	if event is InputEventMouseMotion: _drag_pos = event.position; _update_aim_target(_drag_pos)
	elif event.is_pressed() and (touch or event.button_index == MOUSE_BUTTON_LEFT):
		var gpos: Vector2 = event.position
		if get_recycle_global_rect().grow(6.0).has_point(gpos): recycle_card_slot(_aim_idx); get_viewport().set_input_as_handled()
		elif not get_global_rect().has_point(gpos): _update_aim_target(gpos); _commit_cast(_aim_idx, gpos); get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or not (event is InputEventKey and event.pressed and not event.echo): return
	var k := (event as InputEventKey).keycode
	if k in [KEY_1, KEY_2, KEY_3] and k - KEY_1 < _hand.size():
		var idx := k - KEY_1
		if _aim_key_mode and _aim_idx == idx: play_card_slot(idx, _picked_enemy)
		else: start_aim_slot(idx, true)
		get_viewport().set_input_as_handled()
	elif k == KEY_R:
		var ridx := _aim_idx if _aim_idx >= 0 else _hover_idx
		if ridx >= 0 and ridx < _hand.size(): recycle_card_slot(ridx); get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE and _aim_idx >= 0: AudioManager.play_ui_close(); cancel_aim(); get_viewport().set_input_as_handled()

func _update_aim_target(gpos: Vector2) -> void:
	_recycle_hover = get_recycle_global_rect().grow(6.0).has_point(gpos)
	if _aim_idx >= 0 and _aim_idx < _hand.size() and _stage != null and str(_card_defs.get(int(_hand[_aim_idx]["card_id"]), {}).get("target_type", "")) == "ENEMY":
		var pick := _stage.pick_enemy_at(gpos)
		if not pick.is_empty(): _picked_enemy = pick
	_sync_previews(); _redraw()

func _scope_cells_for(entry: Dictionary, def: Dictionary) -> Array:
	var src := int(entry.get("source_cell", -1))
	if src < 0: return []
	var scope := str(def.get("scope", "ADJ"))
	if scope == "BRANCH" and _board != null:
		var route: Array = _board._feedback._routes.get(src, {}).get("cells", [])
		if not route.is_empty(): return route
	if scope == "ADJ":
		var out := [src]; var cx := src % 8; var cy := int(src / 8)
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = cx + d.x; var ny: int = cy + d.y
			if nx >= 0 and nx < 8 and ny >= 0 and ny < 6 and (_board == null or _board._unlocked_set.has(ny * 8 + nx)): out.append(ny * 8 + nx)
		return out
	return [src]

func _sync_previews() -> void:
	var idx := _aim_idx if _aim_idx >= 0 else _hover_idx
	if not _unlocked or idx < 0 or idx >= _hand.size():
		if _ribbon != null: _ribbon.set_ghost_preview(0, false)
		if _board != null: _board.set_card_highlight(-1, [])
		if _stage != null: _stage.set_card_aim(0, -1)
		return
	var entry: Dictionary = _hand[idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var rl := bool(entry.get("redline_active", false)); var rheat := int(_card_rules.get("recycle_heat_milli", 150))
	var delta := rheat if _recycle_hover else int(entry.get("redline_heat_delta", entry.get("heat_delta", 0)) if rl else entry.get("heat_delta", 0))
	if _ribbon != null: _ribbon.set_ghost_preview(delta, true, _recycle_hover, int(_snapshot.get("cards_recycle_cd_left", 0)), rheat)
	if _board != null: _board.set_card_highlight(int(entry.get("source_cell", -1)), _scope_cells_for(entry, def), rl)
	if _stage != null:
		var band := 0
		for fx in (def.get("redline_effects", []) if rl else def.get("effects", [])):
			if str(fx.get("kind", "")) == "SLOW_ZONE": band = int(fx.get("param", 0))
		if str(def.get("target_type", "")) == "ENEMY":
			var pick := _picked_enemy if not _picked_enemy.is_empty() else _default_enemy_pick()
			_stage.set_card_aim(int(pick.get("enemy_uid", 0)), int(pick.get("lane_pos_milli", -1)), band, false, rl)
		elif str(def.get("scope", "")) == "LANE_WINDOW" and band > 0: _stage.set_card_aim(0, 10000, band, true, rl)
		else: _stage.set_card_aim(0, -1, 0, false, rl)

func _lbl(cv: Control, pos: Vector2, txt: String, w: float, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	cv.draw_string(get_theme_default_font(), pos, txt, align, w, sz, col)

func _draw() -> void:
	if not _unlocked or not visible: return
	var rects := _layout_rects()
	if _portrait: _draw_portrait_valve(rects["valve"])
	for i in 3:
		var r: Rect2 = (rects["cards"] as Array)[i]
		if i < _hand.size():
			var lift := (-3.0 if _portrait else -4.0) if (i == _aim_idx or (i == _hover_idx and _aim_idx < 0)) else 0.0
			var jx := sin(_shake_time * 48.0) * 4.0 if (i == _shake_idx and _shake_time > 0.0) else 0.0
			_draw_card(Rect2(r.position + Vector2(jx, lift), r.size), _hand[i], i)
		else:
			draw_rect(r, Color("e6e4dd", 0.75)); draw_rect(r, Color("9fa4b0"), false, 1.0)
			_lbl(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4.0), "待抽牌", r.size.x, 11, Color("6e7482"))
	_draw_next_slot(rects["next"])

func _draw_portrait_valve(r: Rect2) -> void:
	var heat := int(_snapshot.get("overload_heat_milli", 0)); var rheat := int(_card_rules.get("recycle_heat_milli", 150))
	var rcd := int(_snapshot.get("cards_recycle_cd_left", 0))
	var accent := Color("ff6556") if bool(_snapshot.get("overload_risky", false)) else Color("80eed3")
	draw_rect(r, INK)
	if _recycle_hover:
		var blk := rcd > 0 or heat + rheat >= 1000; var col := VERMILION if blk else Color("c98b24")
		draw_rect(r, Color(col, 0.36)); draw_rect(r, col, false, 2.0)
		_lbl(self, r.position + Vector2(0, 24), "回炉 ↺", r.size.x, 12, Color.WHITE)
		_lbl(self, r.position + Vector2(0, 46), "冷却中" if rcd > 0 else ("过热禁弃" if blk else "松手弃换"), r.size.x, 12, GOLD)
		_lbl(self, r.position + Vector2(0, 68), "+%d 热" % rheat, r.size.x, 11, Color("ffe9c2")); return
	draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), accent)
	draw_rect(r, Color(GOLD if _aim_idx >= 0 else accent, 0.72), false, 1.4 if _aim_idx >= 0 else 1.0)
	_lbl(self, r.position + Vector2(0, 18), "VALVE //", r.size.x, 9, Color("7ccfff"))
	_lbl(self, r.position + Vector2(0, 38), "过载阀", r.size.x, 13, Color.WHITE)
	_lbl(self, r.position + Vector2(0, 57), "余 %d 次" % int(_snapshot.get("overload_charges", 0)), r.size.x, 12, GOLD)
	_lbl(self, r.position + Vector2(0, 74), "拖此回炉" if _aim_idx >= 0 else "热控闸", r.size.x, 10, Color("9eb4d6"))

func _draw_card(r: Rect2, entry: Dictionary, idx: int) -> void:
	var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var rl := bool(entry.get("redline_active", false)); var offline := bool(entry.get("offline", false))
	var affordable := bool(entry.get("affordable", false)); var overheat := bool(entry.get("will_overheat", false))
	var gcd := int(_snapshot.get("cards_gcd_left", 0)); var delta := int(entry.get("redline_heat_delta", entry.get("heat_delta", 0)) if rl else entry.get("heat_delta", 0))
	var is_vent := delta < 0; var aimed := idx == _aim_idx; var wcost := int(def.get("wall_cost", 0))
	var hard_block := (not offline) and (overheat or (is_vent and int(_snapshot.get("overload_heat_milli", 0)) < int(_card_rules.get("vent_min_heat_milli", 150))) or (wcost > 0 and int(_snapshot.get("wall_hp", 100)) <= wcost) or int(entry.get("plays_left", -1)) == 0 or (str(def.get("target_type", "")) == "ENEMY" and (_snapshot.get("enemies", []) as Array).is_empty()))
	var ready := affordable and not offline and gcd <= 0
	draw_rect(Rect2(r.position + Vector2(2.0, 3.0), r.size), Color(INK, 0.28 if aimed else 0.16))
	draw_rect(r, PAPER_RL if (rl and not offline) else PAPER)
	draw_line(Vector2(r.end.x - 8.0, r.position.y + 1.0), Vector2(r.end.x - 1.0, r.position.y + 8.0), Color(INK, 0.22), 1.0)
	var scol := VERMILION if (hard_block or offline) else (VENT_ICE if is_vent else KLEIN)
	var stxt := ("▽%d" % absi(delta)) if is_vent else ("+%d" % delta)
	var sw := 44.0 if _portrait else 48.0; var srect := Rect2(r.position.x + 4.0, r.position.y + 4.0, sw, 17.0)
	draw_rect(srect, scol); _lbl(self, Vector2(srect.position.x, srect.end.y - 4.0), stxt, sw, 11, Color.WHITE)
	if wcost > 0:
		var wr := Rect2(srect.end.x + 3.0, r.position.y + 4.0, 28.0, 17.0)
		draw_rect(wr, Color("f4d8db")); draw_rect(wr, VERMILION, false, 1.0); _lbl(self, Vector2(wr.position.x, wr.end.y - 4.0), "-%d" % wcost, 28.0, 10, VERMILION)
	if rl and not offline:
		var seal := Rect2(r.end.x - 21.0, r.position.y + 4.0, 17.0, 17.0)
		draw_rect(seal, VERMILION); _lbl(self, Vector2(seal.position.x, seal.end.y - 3.0), "炽", 17.0, 11, Color.WHITE)
	elif str(def.get("target_type", "")) == "ENEMY":
		var tr := Rect2(r.end.x - 22.0, r.position.y + 4.0, 18.0, 16.0)
		draw_rect(tr, Color(VERMILION, 0.12)); draw_rect(tr, VERMILION, false, 1.0); _lbl(self, Vector2(tr.position.x, tr.end.y - 3.0), "敌", 18.0, 10, VERMILION)
	elif not _portrait: _lbl(self, Vector2(r.end.x - 20.0, r.position.y + 15.0), "[%d]" % (idx + 1), 16.0, 10, Color("6c7484"), HORIZONTAL_ALIGNMENT_RIGHT)
	var ty := r.position.y + (39.0 if _portrait else 38.0)
	_draw_glyph(Vector2(r.position.x + 13.0, ty - 5.0), str(def.get("glyph", "")), scol)
	_lbl(self, Vector2(r.position.x + 23.0, ty), str(def.get("short_name", "策令")), r.size.x - 28.0, 14 if _portrait else 15, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_lbl(self, Vector2(r.position.x + 5.0, r.position.y + (57.0 if _portrait else 53.0)), str(def.get("tag", "")), r.size.x - 10.0, 10 if _portrait else 11, INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	draw_line(Vector2(r.position.x + 4.0, r.end.y - 16.0), Vector2(r.end.x - 4.0, r.end.y - 16.0), Color(INK, 0.14), 1.0)
	_lbl(self, Vector2(r.position.x + 5.0, r.end.y - 5.0), "C·%02d" % int(entry.get("source_cell", 0)), 48.0, 10, Color("5a6275"), HORIZONTAL_ALIGNMENT_LEFT)
	var pleft := int(entry.get("plays_left", -1))
	var rtxt := ("余%d次" % pleft) if pleft >= 0 else (("过热" if overheat else ("热低" if is_vent else ("血低" if wcost > 0 else "待敌"))) if hard_block else ("R 回炉" if (not _portrait and idx == _hover_idx) else ""))
	if not rtxt.is_empty(): _lbl(self, Vector2(r.position.x + 48.0, r.end.y - 5.0), rtxt, r.size.x - 53.0, 10, VERMILION if hard_block else Color("5a6275"), HORIZONTAL_ALIGNMENT_RIGHT)
	if offline:
		draw_rect(r, Color("d8d5cd", 0.56))
		for k in range(1, 10):
			var o := float(k) * 18.0
			draw_line(Vector2(r.position.x + maxf(0.0, o - r.size.y), r.position.y + minf(r.size.y, o)), Vector2(r.position.x + minf(r.size.x, o), r.position.y + maxf(0.0, o - r.size.x)), Color(INK, 0.20), 1.0)
		var b := Rect2(r.position.x + 8.0, r.position.y + r.size.y * 0.5 - 9.0, r.size.x - 16.0, 18.0)
		draw_rect(b, VERMILION); _lbl(self, Vector2(b.position.x, b.end.y - 4.0), "断电 · 可回炉", b.size.x, 10, Color.WHITE)
	elif hard_block:
		draw_rect(r, Color("d8d5cd", 0.50)); draw_rect(srect, VERMILION); _lbl(self, Vector2(srect.position.x, srect.end.y - 4.0), stxt, sw, 11, Color.WHITE)
	if gcd > 0:
		draw_rect(Rect2(r.position.x, r.end.y - 3.0, r.size.x * clampf(float(gcd) / float(maxi(1, int(_card_rules.get("card_gcd_ticks", 20)))), 0.0, 1.0), 3.0), Color(INK, 0.65))
	var rim := KLEIN if (aimed or ready) else (VERMILION if offline else INK)
	draw_rect(r, VERMILION if (rl and ready and not aimed) else rim, false, 2.2 if aimed else (1.5 if ready else 1.0))

func _draw_glyph(c: Vector2, glyph: String, col: Color) -> void:
	if glyph in ["vent", "cryo"]:
		draw_polyline(PackedVector2Array([c + Vector2(-4, -2), c + Vector2(0, 4), c + Vector2(4, -2)]), col, 1.5, true); draw_line(c + Vector2(-4, -4), c + Vector2(4, -4), col, 1.2)
	elif glyph == "mark":
		draw_arc(c, 4.5, 0.0, TAU, 12, col, 1.3, true); draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), col, 1.0); draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 1.0)
	elif glyph == "blood": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 1), c + Vector2(0, 5), c + Vector2(-4, 1)]), VERMILION)
	else: draw_polyline(PackedVector2Array([c + Vector2(-4, 3), c + Vector2(0, -4), c + Vector2(4, 3), c + Vector2(-4, 3)]), col, 1.3, true)

func _draw_next_slot(r: Rect2) -> void:
	draw_rect(r, PAPER_NEXT); draw_rect(r, Color("727887"), false, 1.0)
	draw_line(Vector2(r.position.x + 3.0, r.position.y + 13.0), Vector2(r.end.x - 3.0, r.position.y + 13.0), Color("969ca8"), 1.0)
	_lbl(self, Vector2(r.position.x, r.position.y + 10.0), "NEXT", r.size.x, 9, Color("4c5363"))
	if not _next_card.is_empty():
		var def: Dictionary = _card_defs.get(int(_next_card.get("card_id", 0)), {}); var hd := int(def.get("heat_delta_milli", 0))
		_lbl(self, Vector2(r.position.x, r.position.y + 30.0), str(def.get("short_name", "—")), r.size.x, 12, INK)
		_lbl(self, Vector2(r.position.x, r.position.y + 45.0), ("▽%d" % absi(hd)) if hd < 0 else ("+%d" % hd), r.size.x, 10, VENT_ICE if hd < 0 else KLEIN)
	_lbl(self, Vector2(r.position.x, r.end.y - 5.0), "库%d" % (int(_snapshot.get("cards_draw_count", 0)) + int(_snapshot.get("cards_discard_count", 0))), r.size.x, 9, Color("5a6275"))

func _draw_overlay() -> void:
	var idx := _aim_idx if _aim_idx >= 0 else _hover_idx
	if not _unlocked or not is_visible_in_tree() or idx < 0 or idx >= _hand.size(): return
	var entry: Dictionary = _hand[idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var rl := bool(entry.get("redline_active", false)); var r_local: Rect2 = (_layout_rects()["cards"] as Array)[idx]
	var card_top: Vector2 = get_global_transform_with_canvas() * Vector2(r_local.position.x + r_local.size.x * 0.5, r_local.position.y - 4.0)
	var col := VERMILION if rl else (VENT_ICE if int(entry.get("heat_delta", 0)) < 0 else KLEIN)
	var src := int(entry.get("source_cell", -1))
	if src >= 0 and _board != null and _board.is_visible_in_tree() and _board.has_method("cell_global_center"):
		var dst: Vector2 = _board.cell_global_center(src)
		_draw_bezier(card_top, dst, col, 1.35 if _aim_idx >= 0 else 1.0); _overlay.draw_circle(dst, 3.8, col)
	if _pointer_id != IDLE and _drag_moved:
		var dcol := Color("c98b24") if _recycle_hover else col
		_draw_bezier(card_top, _drag_pos, dcol, 1.5); _overlay.draw_circle(_drag_pos, 5.0, dcol)
		if _aim_idx >= 0 and _aim_usable: _draw_bt_pill(Vector2(card_top.x, card_top.y - (28.0 if _portrait else 12.0)))
		return
	if not _portrait or _aim_key_mode: _draw_tooltip(card_top, entry, def, rl)
	elif _aim_idx >= 0 and _aim_usable: _draw_bt_pill(Vector2(card_top.x, card_top.y - 28.0))

func _draw_bt_pill(center: Vector2) -> void:
	var rem := clampf(1.0 - _aim_elapsed / maxf(0.1, _aim_max_sec), 0.0, 1.0); var bx := center.x - 42.0; var by := center.y - 16.0
	_overlay.draw_rect(Rect2(bx, by, 84.0, 18.0), INK); _overlay.draw_rect(Rect2(bx, by + 15.0, 84.0 * rem, 3.0), VERMILION if rem < 0.25 else KLEIN)
	_lbl(_overlay, Vector2(bx, by + 12.0), "0.15× %.1fs" % maxf(0.0, _aim_max_sec - _aim_elapsed), 84.0, 10, Color.WHITE)

func _draw_bezier(p0: Vector2, p3: Vector2, col: Color, width: float) -> void:
	var dy := maxf(48.0, absf(p0.y - p3.y) * 0.45); var p1 := p0 + Vector2(0.0, -dy); var p2 := p3 + Vector2(0.0, dy * 0.35)
	var pts := PackedVector2Array()
	for s in 25:
		var t := float(s) / 24.0; var u := 1.0 - t
		pts.append(u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3)
	_overlay.draw_polyline(pts, Color(col, 0.88), width, true)

func _draw_tooltip(anchor: Vector2, entry: Dictionary, def: Dictionary, rl: bool) -> void:
	var vp := get_viewport_rect().size; var w := minf(316.0, vp.x - 16.0); var h := 78.0
	var x := clampf(roundf(anchor.x - w * 0.5), 8.0, vp.x - w - 8.0); var y := maxf(8.0, anchor.y - h - (32.0 if _portrait else 14.0)); var accent := VERMILION if rl else KLEIN
	_overlay.draw_rect(Rect2(x + 3.0, y + 3.0, w, h), Color(INK, 0.24)); _overlay.draw_rect(Rect2(x, y, w, h), PAPER_RL if rl else PAPER)
	_overlay.draw_rect(Rect2(x, y, 4.0, h), accent); _overlay.draw_rect(Rect2(x, y, w, h), INK, false, 1.2)
	var src := int(entry.get("source_cell", -1))
	var coord := "%s%d" % [char(65 + src % 8), 1 + int(src / 8)] if src >= 0 else "—"
	_lbl(_overlay, Vector2(x + 10.0, y + 18.0), "%s · %s%s" % [str(def.get("name", "策令")), coord, " [炽]" if rl else ""], w - 92.0, 13, accent if rl else INK, HORIZONTAL_ALIGNMENT_LEFT)
	if _aim_idx >= 0 and _aim_usable:
		var rem := clampf(1.0 - _aim_elapsed / maxf(0.1, _aim_max_sec), 0.0, 1.0); var pr := Rect2(x + w - 78.0, y + 5.0, 72.0, 16.0)
		_overlay.draw_rect(pr, INK); _lbl(_overlay, Vector2(pr.position.x, pr.end.y - 3.0), "0.15× %.1fs" % maxf(0.0, _aim_max_sec - _aim_elapsed), 72.0, 10, Color.WHITE)
		_overlay.draw_rect(Rect2(x + 4.0, y + h - 3.0, (w - 4.0) * rem, 3.0), VERMILION if rem < 0.25 else KLEIN)
	_overlay.draw_multiline_string(get_theme_default_font(), Vector2(x + 10.0, y + 37.0), str(def.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, w - 18.0, 11, 2, INK_SOFT)
	_lbl(_overlay, Vector2(x + 10.0, y + h - 7.0), "上拖/点击施放 · R或拖至过载阀回炉(+%d热) · Esc取消" % int(_card_rules.get("recycle_heat_milli", 150)), w - 16.0, 10, Color("5a6275"), HORIZONTAL_ALIGNMENT_LEFT)
