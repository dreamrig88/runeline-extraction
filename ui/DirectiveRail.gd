class_name DirectiveRail
extends Control
## M7 4-Slot Editorial Directive Hand Rail & Draft Trigger:
## Blender 3D mini-cards, gleaming 征调 X/2 CTA (hotkey D), hotkeys 1/2/3/4,
## 0.15x <=3.0s bullet-time, high-craft DirectiveCardView preview, and Bezier tether.

signal card_played(payload: Dictionary)
signal draft_requested()

const H := preload("res://ui/DirectiveRailHelper.gd")
const IDLE := -2; const MOUSE := -1; const DRAG_PX := 12.0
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

var _card_defs := {}; var _card_rules := {}; var _module_defs := {}; var _snapshot := {}
var _board: RuneGridBoard; var _stage: CombatStage; var _ribbon: Control
var _overlay: Control; var _preview_card: DirectiveCardView
var _hand: Array = []; var _picked_enemy := {}; var _picked_cell := -1
var _portrait := false; var _compact_land := false; var _unlocked := false
var _aim_usable := false; var _aim_key_mode := false; var _drag_moved := false
var _recycle_hover := false; var _draft_hover := false
var _hover_idx := -1; var _aim_idx := -1; var _aim_uid := 0; var _pointer_id := IDLE; var _shake_idx := -1
var _aim_elapsed := 0.0; var _aim_max_sec := 3.0; var _aim_scale := 0.15; var _shake_time := 0.0; var _pulse_time := 0.0
var _drag_origin := Vector2.ZERO; var _drag_pos := Vector2.ZERO


func _ready() -> void:
	name = "DirectiveRail"; mouse_filter = MOUSE_FILTER_STOP
	size_flags_vertical = SIZE_SHRINK_CENTER; custom_minimum_size = Vector2(620, 76)
	_overlay = Control.new()
	_overlay.name = "DirectiveOverlay"; _overlay.top_level = true; _overlay.z_index = 22
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE; _overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay); add_child(_overlay)
	_preview_card = DirectiveCardView.new(); _preview_card.name = "DirectivePreviewCard"; _preview_card.visible = false
	_overlay.add_child(_preview_card)
	visibility_changed.connect(func() -> void:
		_overlay.visible = _unlocked and is_visible_in_tree()
		if not _overlay.visible:
			cancel_aim(); _preview_card.visible = false
	)
	mouse_exited.connect(func() -> void:
		if _hover_idx >= 0 or _draft_hover:
			_hover_idx = -1; _draft_hover = false
			if _aim_idx < 0:
				_sync_previews(); _update_preview_card()
			_redraw()
	)


func configure(cards_data: Dictionary, _rules_data: Dictionary, modules_data: Dictionary,
		board: RuneGridBoard, stage: CombatStage, ribbon: Control) -> void:
	_card_rules = cards_data.get("card_rules", {})
	_aim_scale = float(int(_card_rules.get("aim_time_scale_milli", 150))) * 0.001
	_aim_max_sec = float(int(_card_rules.get("aim_max_real_ms", 3000))) * 0.001
	_board = board; _stage = stage; _ribbon = ribbon
	_card_defs.clear(); _module_defs.clear()
	for m in modules_data.get("modules", []):
		_module_defs[int(m["id"])] = m
	var prep_tags := {}
	for c in cards_data.get("cards", []):
		_card_defs[int(c["id"])] = c
		var gch := str(c.get("short_name", "")).left(1)
		for tid_v in c.get("source_template_ids", []):
			prep_tags[int(tid_v)] = gch
	if _board != null and _board.has_method("set_module_card_tags"):
		_board.set_module_card_tags(prep_tags)


func set_portrait_mode(portrait: bool, compact_land := false) -> void:
	if _portrait == portrait and _compact_land == compact_land:
		return
	_portrait = portrait; _compact_land = compact_land
	if _portrait:
		custom_minimum_size = Vector2(0, 82); size_flags_horizontal = SIZE_EXPAND_FILL
	elif _compact_land:
		custom_minimum_size = Vector2(494, 72); size_flags_horizontal = SIZE_SHRINK_CENTER
	else:
		custom_minimum_size = Vector2(620, 76); size_flags_horizontal = SIZE_SHRINK_CENTER
	_redraw()


func _is_m6_compat() -> bool:
	return _snapshot.has("cards_next")


func _hand_max() -> int:
	return 3 if _is_m6_compat() else int(_snapshot.get("cards_hand_max", 4))


func _layout_rects() -> Dictionary:
	return H.layout_rects(size, _portrait, _compact_land, _hand_max())


func sync(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_unlocked = str(snapshot.get("phase", "")) == "COMBAT" and bool(snapshot.get("cards_unlocked", false))
	_hand = snapshot.get("cards_hand", []) as Array if _unlocked else []
	if not _unlocked or bool(snapshot.get("draft_open", false)):
		cancel_aim(); _hover_idx = -1
	elif _aim_idx >= 0:
		var found := -1
		for i in _hand.size():
			if int(_hand[i].get("card_uid", 0)) == _aim_uid:
				found = i; break
		if found < 0:
			cancel_aim()
		else:
			_aim_idx = found; _aim_usable = _is_usable(_hand[found]); _sync_previews()
	elif _hover_idx >= _hand.size():
		_hover_idx = -1; _sync_previews()
	_overlay.visible = _unlocked and is_visible_in_tree() and not bool(snapshot.get("draft_open", false))
	_update_preview_card(); _redraw()


func is_aiming() -> bool: return _aim_idx >= 0 and _unlocked
func is_bullet_time_active() -> bool: return _unlocked and _aim_idx >= 0 and _aim_usable and _aim_elapsed < _aim_max_sec
func aim_time_scale() -> float: return _aim_scale
func _redraw() -> void: queue_redraw(); _overlay.queue_redraw()
func _is_usable(e: Dictionary) -> bool: return bool(e.get("affordable", false)) and not bool(e.get("offline", false)) and int(_snapshot.get("cards_gcd_left", 0)) <= 0


func get_hand_slot_global_center(slot_idx: int) -> Vector2:
	var cards: Array = _layout_rects()["cards"]
	if cards.is_empty():
		return get_global_rect().get_center()
	return get_global_transform_with_canvas() * (cards[clampi(slot_idx, 0, cards.size() - 1)] as Rect2).get_center()


func step_aim(delta: float) -> void:
	_pulse_time += delta
	if _preview_card.visible:
		_preview_card.step_fx(delta)
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time <= 0.0:
			_shake_idx = -1
		queue_redraw()
	if _aim_idx >= 0:
		if _aim_usable:
			_aim_elapsed += delta
			if _aim_elapsed >= _aim_max_sec:
				cancel_aim(); return
		_update_preview_card(); _redraw()
	elif int(_snapshot.get("draft_charges_left", 0)) > 0 and _unlocked:
		queue_redraw()


func cancel_aim() -> void:
	var was := _aim_idx >= 0 or _pointer_id != IDLE
	_aim_idx = -1; _aim_uid = 0; _aim_usable = false; _aim_key_mode = false
	_aim_elapsed = 0.0; _pointer_id = IDLE; _drag_moved = false; _recycle_hover = false
	_picked_enemy = {}; _picked_cell = -1
	if was:
		_sync_previews(); _update_preview_card(); _redraw()


func handle_sim_events(events: Array) -> void:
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


func handle_rejection(p: Dictionary) -> String:
	var code := str(p.get("code", ""))
	if not REJECT_TEXT.has(code):
		return ""
	_shake_idx = maxi(0, _aim_idx if _aim_idx >= 0 else _hover_idx); _shake_time = 0.28; queue_redraw()
	return str(REJECT_TEXT[code])


func play_card_slot(slot_idx: int, enemy_pick := {}, cell_override := -2) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size():
		return
	var entry: Dictionary = _hand[slot_idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var ttype := str(def.get("target_type", "GLOBAL"))
	var pick := enemy_pick if not enemy_pick.is_empty() else H.default_enemy_pick(_snapshot)
	var tcell := -1
	if ttype in ["TURRET", "CELL", "GRID_ANY", "SOURCE"]:
		tcell = cell_override if cell_override >= 0 else (_picked_cell if _picked_cell >= 0 else H.default_cell_for(_board, _snapshot, _module_defs, entry, def))
	cancel_aim()
	card_played.emit({"card_uid": int(entry["card_uid"]), "target_type": ttype,
		"target_cell": tcell if ttype in ["TURRET", "CELL", "GRID_ANY", "SOURCE"] else -1,
		"target_enemy_uid": int(pick.get("enemy_uid", 0)) if ttype == "ENEMY" else 0,
		"target_lane_milli": int(pick.get("lane_pos_milli", 0)) if ttype == "ENEMY" else 0})


func recycle_card_slot(slot_idx: int) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size():
		return
	if not _is_m6_compat():
		cancel_aim(); return
	var uid := int(_hand[slot_idx]["card_uid"]); cancel_aim()
	card_played.emit({"card_uid": uid, "target_type": "RECYCLE", "target_cell": -1, "target_enemy_uid": 0, "target_lane_milli": 0})


func start_aim_slot(slot_idx: int, key_mode := true) -> void:
	if not _unlocked or slot_idx < 0 or slot_idx >= _hand.size():
		return
	var entry: Dictionary = _hand[slot_idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	_aim_idx = slot_idx; _aim_uid = int(entry["card_uid"]); _aim_usable = _is_usable(entry)
	_aim_key_mode = key_mode; _aim_elapsed = 0.0; _drag_moved = false; _recycle_hover = false
	_picked_enemy = H.default_enemy_pick(_snapshot)
	_picked_cell = H.default_cell_for(_board, _snapshot, _module_defs, entry, def)
	AudioManager.play_sfx("sfx_pick", 1.08, -4.0); _sync_previews(); _update_preview_card(); _redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_aim()


func get_recycle_global_rect() -> Rect2:
	if _portrait:
		var r: Rect2 = _layout_rects()["valve"]
		return Rect2(get_global_transform_with_canvas() * r.position, r.size)
	return _ribbon.valve_global_rect() if (_ribbon != null and _ribbon.has_method("valve_global_rect")) else Rect2()


func _hit_card_local(pos: Vector2) -> int:
	var cards: Array = _layout_rects()["cards"]
	for i in mini(cards.size(), _hand.size()):
		if (cards[i] as Rect2).has_point(pos):
			return i
	return -1


func _hit_board_cell_global(gpos: Vector2, def: Dictionary) -> int:
	if _board == null or not _board.is_visible_in_tree():
		return -1
	var hit := _board._hit_cell(_board.get_global_transform_with_canvas().affine_inverse() * gpos)
	return hit if (hit >= 0 and hit in H.valid_cells_for(_board, _snapshot, _module_defs, def)) else -1


func _commit_cast(idx: int, gpos: Vector2) -> void:
	var def: Dictionary = _card_defs.get(int(_hand[idx]["card_id"]), {}); var ttype := str(def.get("target_type", "GLOBAL"))
	if ttype == "ENEMY":
		var pick := _stage.pick_enemy_at(gpos) if _stage != null else {}
		play_card_slot(idx, pick if not pick.is_empty() else _picked_enemy)
	elif ttype in ["TURRET", "CELL", "GRID_ANY"]:
		var hit := _hit_board_cell_global(gpos, def)
		play_card_slot(idx, {}, hit if hit >= 0 else _picked_cell)
	else:
		play_card_slot(idx)


func _gui_input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or event.device == InputEvent.DEVICE_ID_EMULATION or bool(_snapshot.get("draft_open", false)):
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var dr: Rect2 = _layout_rects()["draft"]
	if event is InputEventMouseMotion and _pointer_id == IDLE:
		var hi := _hit_card_local(event.position); var dh := dr.has_point(event.position)
		if hi != _hover_idx or dh != _draft_hover:
			_hover_idx = hi; _draft_hover = dh
			if hi >= 0 or dh:
				AudioManager.play_ui_hover()
			if _aim_idx < 0:
				_sync_previews(); _update_preview_card()
			_redraw()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _aim_idx >= 0:
			AudioManager.play_ui_close(); cancel_aim(); accept_event()
		return
	if (event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT) or not event.is_pressed() or _pointer_id != IDLE:
		return
	if dr.has_point(event.position):
		accept_event()
		if int(_snapshot.get("draft_charges_left", 0)) > 0:
			cancel_aim(); draft_requested.emit()
		else:
			AudioManager.play_sfx("sfx_invalid")
		return
	var hit := _hit_card_local(event.position)
	if hit < 0:
		return
	accept_event()
	var gpos: Vector2 = get_global_transform_with_canvas() * event.position
	if _aim_key_mode and _aim_idx == hit and str(_card_defs.get(int(_hand[hit]["card_id"]), {}).get("target_type", "GLOBAL")) in ["GLOBAL", "SOURCE"]:
		play_card_slot(hit); return
	_pointer_id = event.index if touch else MOUSE; _drag_origin = gpos; _drag_pos = gpos; start_aim_slot(hit, false)


func _input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if _pointer_id == IDLE and not (_aim_key_mode and _aim_idx >= 0):
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		AudioManager.play_ui_close(); cancel_aim(); get_viewport().set_input_as_handled(); return
	if _pointer_id != IDLE:
		if (event.index if touch else MOUSE) != _pointer_id:
			return
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			_drag_pos = event.position
			if _drag_pos.distance_to(_drag_origin) >= DRAG_PX:
				_drag_moved = true
			_update_aim_target(_drag_pos); get_viewport().set_input_as_handled()
		elif not event.is_pressed() and (touch or event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			var idx := _aim_idx; var gpos: Vector2 = event.position
			if event.is_canceled() or idx < 0 or idx >= _hand.size():
				cancel_aim(); return
			_update_aim_target(gpos)
			if _is_m6_compat() and get_recycle_global_rect().grow(6.0).has_point(gpos): recycle_card_slot(idx)
			elif not _drag_moved and get_global_rect().has_point(gpos): _pointer_id = IDLE; _aim_key_mode = true; _update_preview_card(); _redraw()
			elif (get_parent().get_global_rect() if get_parent() is Control else get_global_rect()).has_point(gpos): AudioManager.play_ui_close(); cancel_aim()
			else: _commit_cast(idx, gpos)
		return
	if event is InputEventMouseMotion:
		_drag_pos = event.position; _update_aim_target(_drag_pos)
	elif event.is_pressed() and (touch or event.button_index == MOUSE_BUTTON_LEFT):
		var gpos: Vector2 = event.position
		if _is_m6_compat() and get_recycle_global_rect().grow(6.0).has_point(gpos): recycle_card_slot(_aim_idx); get_viewport().set_input_as_handled()
		elif not get_global_rect().has_point(gpos): _update_aim_target(gpos); _commit_cast(_aim_idx, gpos); get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _unlocked or not is_visible_in_tree() or not can_process() or bool(_snapshot.get("draft_open", false)):
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := (event as InputEventKey).keycode
	if k in [KEY_1, KEY_2, KEY_3, KEY_4] and k - KEY_1 < _hand.size():
		var idx := k - KEY_1
		if _aim_key_mode and _aim_idx == idx: play_card_slot(idx, _picked_enemy, _picked_cell)
		else: start_aim_slot(idx, true)
		get_viewport().set_input_as_handled()
	elif k == KEY_D and int(_snapshot.get("draft_charges_left", 0)) > 0:
		cancel_aim(); draft_requested.emit(); get_viewport().set_input_as_handled()
	elif k == KEY_R and _is_m6_compat():
		var ridx := _aim_idx if _aim_idx >= 0 else _hover_idx
		if ridx >= 0 and ridx < _hand.size(): recycle_card_slot(ridx); get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE and _aim_idx >= 0:
		AudioManager.play_ui_close(); cancel_aim(); get_viewport().set_input_as_handled()


func _update_aim_target(gpos: Vector2) -> void:
	_recycle_hover = _is_m6_compat() and get_recycle_global_rect().grow(6.0).has_point(gpos)
	if _aim_idx >= 0 and _aim_idx < _hand.size():
		var def: Dictionary = _card_defs.get(int(_hand[_aim_idx]["card_id"]), {}); var ttype := str(def.get("target_type", "GLOBAL"))
		if ttype == "ENEMY" and _stage != null:
			var pick := _stage.pick_enemy_at(gpos)
			if not pick.is_empty(): _picked_enemy = pick
		elif ttype in ["TURRET", "CELL", "GRID_ANY"]:
			var hit := _hit_board_cell_global(gpos, def)
			if hit >= 0: _picked_cell = hit
	_sync_previews(); _update_preview_card(); _redraw()


func _sync_previews() -> void:
	var idx := _aim_idx if _aim_idx >= 0 else _hover_idx
	if not _unlocked or idx < 0 or idx >= _hand.size():
		if _ribbon != null: _ribbon.set_ghost_preview(0, false)
		if _board != null: _board.set_card_highlight(-1, [])
		if _stage != null: _stage.set_card_aim(0, -1)
		return
	var entry: Dictionary = _hand[idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var rl := bool(entry.get("redline_active", false))
	var delta := int(entry.get("redline_heat_delta", entry.get("heat_delta", 0)) if rl else entry.get("heat_delta", 0))
	if _ribbon != null: _ribbon.set_ghost_preview(delta, true, _recycle_hover, int(_snapshot.get("cards_recycle_cd_left", 0)), int(_card_rules.get("recycle_heat_milli", 150)))
	var tcell := _picked_cell if _aim_idx >= 0 else H.default_cell_for(_board, _snapshot, _module_defs, entry, def)
	if _board != null: _board.set_card_highlight(tcell, H.scope_cells_for(_board, tcell, def), rl)
	if _stage != null:
		var band := 0; var stasis := false
		for fx in (def.get("redline_effects", []) if rl else def.get("effects", [])):
			var k := str(fx.get("kind", ""))
			if k == "SLOW_ZONE": band = int(fx.get("param", 0))
			elif k == "STASIS_RECORD": band = int(fx.get("param", 0)); stasis = true
		if str(def.get("target_type", "")) == "ENEMY":
			var pick := _picked_enemy if not _picked_enemy.is_empty() else H.default_enemy_pick(_snapshot)
			_stage.set_card_aim(int(pick.get("enemy_uid", 0)), int(pick.get("lane_pos_milli", -1)), band, false, rl, stasis)
		elif str(def.get("scope", "")) == "LANE_WINDOW" and band > 0:
			_stage.set_card_aim(0, 10000, band, true, rl, false)
		else:
			_stage.set_card_aim(0, -1, 0, false, rl, false)


func _update_preview_card() -> void:
	var idx := _aim_idx if _aim_idx >= 0 else _hover_idx
	var show := _unlocked and is_visible_in_tree() and not bool(_snapshot.get("draft_open", false)) \
		and idx >= 0 and idx < _hand.size() and not (_pointer_id != IDLE and _drag_moved) and (not _portrait or _aim_key_mode)
	var entry: Dictionary = _hand[idx] if show else {}
	var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {}) if show else {}
	var r_local: Rect2 = (_layout_rects()["cards"] as Array)[idx] if show else Rect2()
	H.sync_preview_card(_preview_card, self, show, entry, def, r_local, _portrait, _aim_idx >= 0, _aim_usable, _aim_elapsed, _aim_max_sec)


func _draw() -> void:
	if not _unlocked or not visible:
		return
	var rects := _layout_rects(); var font := get_theme_default_font()
	if _portrait:
		H.draw_portrait_valve(self, rects["valve"], _snapshot)
	var cards: Array = rects["cards"]; var gcd := int(_snapshot.get("cards_gcd_left", 0)); var gcd_max := maxi(1, int(_card_rules.get("card_gcd_ticks", 16)))
	for i in cards.size():
		var r: Rect2 = cards[i]
		if i < _hand.size():
			var lift := (-3.0 if _portrait else -4.0) if (i == _aim_idx or (i == _hover_idx and _aim_idx < 0)) else 0.0
			var jx := sin(_shake_time * 48.0) * 4.0 if (i == _shake_idx and _shake_time > 0.0) else 0.0
			var entry: Dictionary = _hand[i]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
			DirectiveCardStyle.draw_compact_token(self, Rect2(r.position + Vector2(jx, lift), r.size), def, entry, {
				"aimed": i == _aim_idx, "hovered": i == _hover_idx, "ready": _is_usable(entry),
				"blocked": not bool(entry.get("affordable", false)),
				"gcd_frac": float(gcd) / float(gcd_max) if gcd > 0 else 0.0,
				"hotkey": "" if _portrait else "[%d]" % (i + 1),
			})
		else:
			draw_rect(r, Color("141a28", 0.72)); draw_rect(r, Color("3c4763"), false, 1.0)
			draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4.0), "空槽 %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Color("7d8aa8"))
	H.draw_draft_button(self, rects["draft"], _snapshot, _portrait, _draft_hover, _pulse_time)


func _draw_overlay() -> void:
	var idx := _aim_idx if _aim_idx >= 0 else _hover_idx
	if not _unlocked or not is_visible_in_tree() or bool(_snapshot.get("draft_open", false)) or idx < 0 or idx >= _hand.size():
		return
	var entry: Dictionary = _hand[idx]; var def: Dictionary = _card_defs.get(int(entry.get("card_id", 0)), {})
	var r_local: Rect2 = (_layout_rects()["cards"] as Array)[idx]
	var card_top: Vector2 = get_global_transform_with_canvas() * Vector2(r_local.position.x + r_local.size.x * 0.5, r_local.position.y - 4.0)
	var tcell := _picked_cell if _aim_idx >= 0 else H.default_cell_for(_board, _snapshot, _module_defs, entry, def)
	var prect := Rect2(_preview_card.position, _preview_card.size) if (_preview_card != null and _preview_card.visible) else Rect2()
	H.draw_tether_overlay(_overlay, card_top, entry, def, _board, tcell, _pointer_id != IDLE and _drag_moved, _drag_pos,
		_aim_idx >= 0 and _aim_usable, _aim_elapsed, _aim_max_sec, _portrait, _aim_key_mode, prect)
