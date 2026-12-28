class_name CardDraftOverlay
extends Control
## Fullscreen Hypergryph / Arknights Frosted Obsidian 3-of-1 Directive Draft Modal (M7).
## Choreography: AE cut-in -> 75ms staggered card_back deal-in -> rarity seam pre-tell
## -> 240ms 3D flip (+150ms Gold hold) + AE bursts -> 2.5D pointer tilt -> Bezier fly + Voronoi dissolve.

const AE_PURPLE_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_flip_purple.png")
const AE_GOLD_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_flip_gold.png")

var reduced_motion := false
var _card_defs := {}; var _card_rules := {}; var _rail: DirectiveRail; var _dispatch_cb: Callable
var _snapshot := {}; var _offer: Array = []; var _offer_sig := ""; var _rolled_odds := {}
var _pity_triggered := false; var _vp_size := Vector2(1280, 720); var _insets := {}
var _layout := {}; var _modal_active := false; var _intro_playing := false; var _closing_fx := false
var _pending_pick_slot := -1; var _hover_slot := -1; var _flip_done := [false, false, false]
var _tilts := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _target_tilts := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _scrim_alpha := 0.0; var _gold_flash := 0.0; var _cutin_age := -1.0
var _flip_fx: Array[Dictionary] = []; var _fly_data := {}; var _dissolve_cards: Array[Dictionary] = []
var _tweens: Array[Tween] = []; var _cards: Array[DirectiveCardView] = []
var _vfx_back: Control; var _vfx_front: Control


func _init() -> void:
	name = "CardDraftOverlay"; top_level = true; z_index = 40; visible = false
	mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_preset(PRESET_TOP_LEFT)


func _ready() -> void:
	_vfx_back = Control.new()
	_vfx_back.mouse_filter = MOUSE_FILTER_IGNORE; _vfx_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vfx_back.draw.connect(func() -> void: CardDraftChrome.draw_vfx_back(_vfx_back, _flip_fx)); add_child(_vfx_back)
	for i in 3:
		var cv := DirectiveCardView.new(); cv.name = "DraftCard%d" % i; cv.visible = false
		add_child(cv); _cards.append(cv)
	_vfx_front = Control.new()
	_vfx_front.mouse_filter = MOUSE_FILTER_IGNORE; _vfx_front.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vfx_front.draw.connect(func() -> void: CardDraftChrome.draw_vfx_front(_vfx_front, _cutin_age, _gold_flash)); add_child(_vfx_front)
	resized.connect(_relayout)


func configure(cards_data: Dictionary, _rules_data: Dictionary, rail: DirectiveRail, dispatch_cb: Callable) -> void:
	_card_rules = cards_data.get("card_rules", {}); _rail = rail; _dispatch_cb = dispatch_cb
	_card_defs.clear()
	for c in cards_data.get("cards", []):
		_card_defs[int(c["id"])] = c


static func should_auto_open(snapshot: Dictionary, already_done: bool) -> bool:
	var cmax := int(snapshot.get("draft_charges_max", 2))
	return not already_done and bool(snapshot.get("cards_unlocked", false)) and cmax > 0 \
		and int(snapshot.get("draft_charges_left", 0)) == cmax and not bool(snapshot.get("draft_open", false))


func set_viewport_metrics(vp_size: Vector2, insets: Dictionary) -> void:
	_vp_size = vp_size; _insets = insets; position = Vector2.ZERO; size = vp_size; _relayout()


func is_modal_active() -> bool:
	return _modal_active


func get_slot_rects() -> Array:
	return _layout.get("slots", [])


func get_skip_rect() -> Rect2:
	return _layout.get("skip_rect", Rect2())


func hide_instant() -> void:
	_kill_tweens()
	_modal_active = false; _intro_playing = false; _closing_fx = false; _offer.clear(); _offer_sig = ""
	_pending_pick_slot = -1; _hover_slot = -1; _flip_done = [false, false, false]
	_flip_fx.clear(); _fly_data.clear(); _dissolve_cards.clear()
	_cutin_age = -1.0; _scrim_alpha = 0.0; mouse_filter = MOUSE_FILTER_IGNORE; visible = false
	for cv in _cards:
		cv.visible = false


func handle_sim_events(events: Array) -> void:
	for evt in events:
		var etype := str(evt.get("type", "")); var p: Dictionary = evt.get("payload", {})
		if etype == "EVT_DRAFT_OFFERED":
			_rolled_odds = (p.get("odds_milli", {}) as Dictionary).duplicate()
			_pity_triggered = bool(p.get("pity_triggered", false))
		elif etype == "EVT_DRAFT_PICKED" and _modal_active:
			var slot := int(p.get("slot", -1))
			if slot >= 0 and slot < _cards.size():
				_begin_pick_flight(slot, int(p.get("hand_index", 0)))
		elif etype == "EVT_DRAFT_SKIPPED" and _modal_active:
			_begin_skip_dissolve()


func sync(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	var is_open := str(snapshot.get("phase", "")) == "COMBAT" and bool(snapshot.get("draft_open", false))
	var offer: Array = snapshot.get("draft_offer", []) as Array
	if not is_open or offer.is_empty():
		if _modal_active and not _closing_fx:
			hide_instant()
		return
	var sig := "%d:%d:%s" % [int(snapshot.get("wave", 0)), int(snapshot.get("draft_pulls_this_wave", 0)), str(offer)]
	var newly_opened := (not _modal_active) or (sig != _offer_sig)
	_offer = offer; _offer_sig = sig
	if newly_opened:
		_open_offer()
	else:
		var rl := _is_redline()
		for i in mini(3, _offer.size()):
			_cards[i].set_redline(rl)
		_relayout()


func _is_redline() -> bool:
	return int(_snapshot.get("overload_heat_milli", 0)) >= int(_card_rules.get("redline_heat_milli", 550)) \
		or bool(_snapshot.get("cards_heat_locked", false)) or int(_snapshot.get("cards_keep_redline_charges", 0)) > 0


func _kill_tweens() -> void:
	for tw in _tweens:
		if is_instance_valid(tw):
			tw.kill()
	_tweens.clear()


func _new_tween() -> Tween:
	var tw := create_tween(); _tweens.append(tw); return tw


func _is_instant() -> bool:
	return reduced_motion or DisplayServer.get_name() == "headless"


func _open_offer() -> void:
	_kill_tweens()
	_closing_fx = false; _modal_active = true; _pending_pick_slot = -1; _hover_slot = -1
	_flip_fx.clear(); _fly_data.clear(); _dissolve_cards.clear()
	_tilts = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; _target_tilts = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	visible = true; mouse_filter = MOUSE_FILTER_STOP
	if _vp_size.x < 10.0:
		_vp_size = get_viewport_rect().size
	size = _vp_size; _relayout()

	var rl := _is_redline(); var instant := _is_instant(); var slots: Array = _layout["slots"]
	for i in 3:
		var cv := _cards[i]; cv.visible = i < _offer.size()
		if not cv.visible:
			continue
		cv.set_card(_card_defs.get(int(_offer[i].get("card_id", 0)), {}), _offer[i], rl)
		cv.set_badges("", "[%d]" % (i + 1)); cv.set_dissolve(0.0); cv.set_hover(0.0)
		cv.set_seam_glow(0.0); cv.set_tilt(Vector2.ZERO); cv.modulate = Color.WHITE; cv.rotation = 0.0
		var r: Rect2 = slots[i]; cv.size = r.size; cv.pivot_offset = r.size * 0.5
		if instant:
			cv.set_face_down(false); cv.position = r.position; cv.scale = Vector2.ONE; _flip_done[i] = true
		else:
			cv.set_face_down(true); cv.position = Vector2((size.x - r.size.x) * 0.5, size.y + 90.0)
			cv.scale = Vector2(0.62, 0.62); cv.rotation = (float(i) - 1.0) * 0.16; _flip_done[i] = false
	if instant:
		_intro_playing = false; _scrim_alpha = 0.80; _cutin_age = -1.0; _redraw_all(); return

	_intro_playing = true; _scrim_alpha = 0.0; _cutin_age = 0.0; AudioManager.play_ui_open()
	_new_tween().tween_property(self, "_scrim_alpha", 0.80, 0.20).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	var extra_hold := 0.0; var max_end := 0.5
	for i in mini(3, _offer.size()):
		var cv := _cards[i]; var r: Rect2 = slots[i]; var rarity := str(_offer[i].get("rarity", "WHITE"))
		var delay := 0.08 + float(i) * 0.075
		if rarity == "GOLD":
			extra_hold += 0.15
		var flip_gap := maxf(0.02, 0.04 + extra_hold)
		var idx := i; max_end = maxf(max_end, delay + 0.25 + flip_gap + 0.30)
		var tw := _new_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: AudioManager.play_sfx("sfx_pick", 0.96 + float(idx) * 0.06, -5.0))
		tw.set_parallel(true)
		tw.tween_property(cv, "position", r.position, 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(cv, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(cv, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.chain()
		tw.set_parallel(false)
		tw.tween_interval(flip_gap)
		if rarity != "WHITE":
			tw.tween_method(cv.set_seam_glow, 0.0, 1.0, 0.06)
		tw.tween_property(cv, "scale:x", 0.02, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: _on_flip_midpoint(idx, rarity))
		tw.tween_property(cv, "scale:x", 1.0, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(cv.set_sweep, 0.0, 1.25, 0.34)
		tw.tween_callback(func() -> void:
			cv.set_seam_glow(0.0); _flip_done[idx] = true
			if _flip_done[0] and (not _cards[1].visible or _flip_done[1]) and (not _cards[2].visible or _flip_done[2]):
				_intro_playing = false
		)
	var end_tw := _new_tween(); end_tw.tween_interval(max_end + 0.05); end_tw.tween_callback(func() -> void: _intro_playing = false)


func skip_intro_if_playing() -> bool:
	if not _intro_playing:
		return false
	_kill_tweens(); _intro_playing = false; _cutin_age = -1.0; _scrim_alpha = 0.80
	var slots: Array = _layout.get("slots", [])
	for i in mini(3, mini(_offer.size(), slots.size())):
		var cv := _cards[i]; var r: Rect2 = slots[i]
		cv.set_face_down(false); cv.set_seam_glow(0.0); cv.position = r.position; cv.size = r.size
		cv.pivot_offset = r.size * 0.5; cv.scale = Vector2.ONE; cv.rotation = 0.0; _flip_done[i] = true
	_redraw_all(); return true


func _on_flip_midpoint(idx: int, rarity: String) -> void:
	if idx >= _cards.size():
		return
	_cards[idx].set_face_down(false)
	var r: Rect2 = (_layout["slots"] as Array)[idx]; var center := r.get_center()
	if rarity == "GOLD":
		_gold_flash = 1.0
		_flip_fx.append({"tex": AE_GOLD_TEX, "cols": 5, "frames": 20, "pos": center, "size": r.size * 1.48, "age": 0.0, "dur": 20.0 / 30.0})
		AudioManager.play_sfx("sfx_refine", 1.22, 0.5); AudioManager.play_sfx("sfx_crit", 1.12, -3.5)
	elif rarity == "PURPLE":
		_flip_fx.append({"tex": AE_PURPLE_TEX, "cols": 4, "frames": 16, "pos": center, "size": r.size * 1.36, "age": 0.0, "dur": 16.0 / 30.0})
		AudioManager.play_sfx("sfx_insure", 1.16, -2.0)
	else:
		AudioManager.play_sfx("sfx_ui_click", 1.08, -4.0)


func pick_slot(slot: int, replace_hand_slot := -1) -> void:
	if not _modal_active or slot < 0 or slot >= _offer.size():
		return
	if _intro_playing or not _flip_done[slot]:
		skip_intro_if_playing(); return
	var hand: Array = _snapshot.get("cards_hand", []) as Array
	if hand.size() >= int(_snapshot.get("cards_hand_max", 4)) and replace_hand_slot < 0:
		_pending_pick_slot = slot; _target_tilts[slot] = Vector2.ZERO; AudioManager.play_ui_click()
		for i in _cards.size():
			_cards[i].set_badges("待替换" if i == slot else "", "[%d]" % (i + 1))
		_relayout(); return
	_pending_pick_slot = -1
	var payload := {"slot": slot}
	if replace_hand_slot >= 0:
		payload["replace_hand_slot"] = replace_hand_slot
	if _dispatch_cb.is_valid():
		_dispatch_cb.call("CMD_DRAFT_PICK", payload)


func skip_draft() -> void:
	if not _modal_active:
		return
	AudioManager.play_ui_close(); _pending_pick_slot = -1
	if _dispatch_cb.is_valid():
		_dispatch_cb.call("CMD_DRAFT_SKIP", {})


func handle_back() -> bool:
	if not _modal_active:
		return false
	if _pending_pick_slot >= 0:
		_pending_pick_slot = -1
		for i in _cards.size():
			_cards[i].set_badges("", "[%d]" % (i + 1))
		_relayout(); return true
	skip_draft(); return true


func _begin_pick_flight(slot: int, hand_idx: int) -> void:
	_modal_active = false; _pending_pick_slot = -1; mouse_filter = MOUSE_FILTER_IGNORE
	if _is_instant():
		hide_instant(); return
	_kill_tweens(); _closing_fx = true; AudioManager.play_sfx("sfx_place", 1.14, -1.0)
	var picked := _cards[slot]; picked.set_face_down(false); picked.z_index = 5
	var p0 := picked.position + picked.size * 0.5
	var p3 := _rail.get_hand_slot_global_center(hand_idx) if (_rail != null and _rail.has_method("get_hand_slot_global_center")) else Vector2(size.x * 0.5, size.y - 44.0)
	_fly_data = {"card": picked, "t": 0.0, "pop": 0.09, "dur": 0.34,
		"p0": p0, "p1": p0 + Vector2(0.0, -120.0), "p2": p3 + Vector2(-80.0 if p3.x > p0.x else 80.0, -100.0), "p3": p3}
	_dissolve_cards.clear(); var stag := 0.0
	for i in mini(3, _offer.size()):
		if i == slot:
			continue
		_cards[i].set_face_down(false)
		_dissolve_cards.append({"card": _cards[i], "delay": stag, "t": 0.0, "dur": 0.28, "base_y": _cards[i].position.y})
		stag += 0.04


func _begin_skip_dissolve() -> void:
	_modal_active = false; _pending_pick_slot = -1; mouse_filter = MOUSE_FILTER_IGNORE
	if _is_instant():
		hide_instant(); return
	_kill_tweens(); _closing_fx = true; _fly_data.clear(); _dissolve_cards.clear()
	for i in mini(3, _offer.size()):
		_cards[i].set_face_down(false)
		_dissolve_cards.append({"card": _cards[i], "delay": float(i) * 0.03, "t": 0.0, "dur": 0.24, "base_y": _cards[i].position.y})


func _process(delta: float) -> void:
	if not visible:
		return
	if _cutin_age >= 0.0:
		_cutin_age += delta
		if _cutin_age >= 18.0 / 30.0:
			_cutin_age = -1.0
	if _gold_flash > 0.0:
		_gold_flash = maxf(0.0, _gold_flash - delta * 6.0)
	for i in range(_flip_fx.size() - 1, -1, -1):
		_flip_fx[i]["age"] = float(_flip_fx[i]["age"]) + delta
		if float(_flip_fx[i]["age"]) >= float(_flip_fx[i]["dur"]):
			_flip_fx.remove_at(i)
	if _modal_active:
		var smooth := 1.0 - exp(-14.0 * delta); var slots: Array = _layout.get("slots", [])
		for i in mini(3, mini(_offer.size(), slots.size())):
			var cv := _cards[i]; cv.step_fx(delta)
			if not _flip_done[i]:
				continue
			var hov := (i == _hover_slot) or (i == _pending_pick_slot)
			var use_tilt: Vector2 = _target_tilts[i] if (hov and i != _pending_pick_slot) else Vector2.ZERO
			_tilts[i] = (_tilts[i] as Vector2).lerp(use_tilt, smooth)
			cv.set_tilt(_tilts[i]); cv.set_hover(lerpf(cv._hover, 1.0 if hov else 0.0, smooth))
			var base: Rect2 = slots[i]
			var lift := -15.0 if (hov and not reduced_motion) else 0.0
			var sc := 1.055 if (hov and not reduced_motion) else 1.0
			cv.position = cv.position.lerp(base.position + Vector2(0.0, lift), smooth)
			cv.scale = cv.scale.lerp(Vector2(sc, sc), smooth)
			cv.rotation = lerpf(cv.rotation, _tilts[i].x * 0.055 if hov else 0.0, smooth)
			var dim := 1.0 if (_hover_slot < 0 or hov) else 0.86
			cv.modulate = cv.modulate.lerp(Color(dim, dim, dim, 1.0), smooth); cv.z_index = 3 if hov else 1
	elif _closing_fx:
		_step_closing(delta)
	_redraw_all()


func _step_closing(delta: float) -> void:
	_scrim_alpha = maxf(0.0, _scrim_alpha - delta * 3.8); var alive := false
	if not _fly_data.is_empty():
		alive = true; var card: DirectiveCardView = _fly_data["card"]; var pop := float(_fly_data["pop"])
		if pop > 0.0:
			_fly_data["pop"] = pop - delta; var s := lerpf(1.06, 1.14, 1.0 - clampf(pop / 0.09, 0.0, 1.0)); card.scale = Vector2(s, s)
		else:
			var t := clampf((float(_fly_data["t"]) + delta) / float(_fly_data["dur"]), 0.0, 1.0)
			_fly_data["t"] = float(_fly_data["t"]) + delta; var e := t * t * (3.0 - 2.0 * t); var ue := 1.0 - e
			var pos: Vector2 = ue * ue * ue * _fly_data["p0"] + 3.0 * ue * ue * e * _fly_data["p1"] + 3.0 * ue * e * e * _fly_data["p2"] + e * e * e * _fly_data["p3"]
			card.position = pos - card.size * 0.5; var sc := lerpf(1.14, 0.34, e); card.scale = Vector2(sc, sc)
			card.rotation = sin(t * PI) * 0.16 * (1.0 if _fly_data["p3"].x >= _fly_data["p0"].x else -1.0)
			card.modulate.a = clampf((1.0 - t) * 3.0, 0.0, 1.0)
			if t >= 1.0:
				card.visible = false; _fly_data.clear()
	for d in _dissolve_cards:
		var card: DirectiveCardView = d["card"]
		if float(d["delay"]) > 0.0:
			d["delay"] = float(d["delay"]) - delta; alive = true; continue
		var t := clampf((float(d["t"]) + delta) / float(d["dur"]), 0.0, 1.0); d["t"] = float(d["t"]) + delta
		card.set_dissolve(t); card.position.y = float(d["base_y"]) - t * 26.0
		if t < 1.0:
			alive = true
		else:
			card.visible = false
	if not alive and _scrim_alpha <= 0.01:
		hide_instant()


func _relayout() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	var hand: Array = _snapshot.get("cards_hand", []) as Array
	_layout = CardDraftChrome.compute_layout(size, _insets, hand.size() >= int(_snapshot.get("cards_hand_max", 4)))
	if _modal_active:
		var slots: Array = _layout["slots"]
		for i in 3:
			var r: Rect2 = slots[i]; _cards[i].size = r.size; _cards[i].pivot_offset = r.size * 0.5
			if _flip_done[i]:
				_cards[i].position = r.position
	_redraw_all()


func _gui_input(event: InputEvent) -> void:
	if not _modal_active or event.device == InputEvent.DEVICE_ID_EMULATION or _layout.is_empty():
		return
	var slots: Array = _layout["slots"]
	if event is InputEventMouseMotion:
		var prev_hover := _hover_slot; _hover_slot = -1
		if not _intro_playing:
			for i in mini(3, _offer.size()):
				var r: Rect2 = slots[i]
				if _flip_done[i] and r.has_point(event.position):
					_hover_slot = i
					_target_tilts[i] = ((event.position - r.get_center()) / (r.size * 0.5)).clamp(Vector2(-1, -1), Vector2(1, 1))
					break
		if _hover_slot >= 0 and _hover_slot != prev_hover:
			AudioManager.play_ui_hover()
		return
	var pressed: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	accept_event()
	if _intro_playing:
		skip_intro_if_playing(); return
	if (_layout["skip_rect"] as Rect2).has_point(event.position):
		skip_draft(); return
	if _pending_pick_slot >= 0:
		var srects: Array = _layout["swap_rects"]
		for j in srects.size():
			if (srects[j] as Rect2).has_point(event.position):
				pick_slot(_pending_pick_slot, j); return
	for i in mini(3, _offer.size()):
		if (slots[i] as Rect2).has_point(event.position):
			pick_slot(i); return


func _unhandled_input(event: InputEvent) -> void:
	if not _modal_active or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := (event as InputEventKey).keycode
	if k in [KEY_1, KEY_2, KEY_3] and k - KEY_1 < _offer.size():
		pick_slot(k - KEY_1); get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE:
		handle_back(); get_viewport().set_input_as_handled()


func _redraw_all() -> void:
	queue_redraw()
	if _vfx_back != null:
		_vfx_back.queue_redraw()
	if _vfx_front != null:
		_vfx_front.queue_redraw()


func _draw() -> void:
	if _layout.is_empty():
		return
	CardDraftChrome.draw_modal(self, {
		"scrim_alpha": _scrim_alpha, "modal_active": _modal_active, "layout": _layout,
		"snapshot": _snapshot, "rolled_odds": _rolled_odds, "pity_triggered": _pity_triggered,
		"pending_pick_slot": _pending_pick_slot, "card_defs": _card_defs,
	})
