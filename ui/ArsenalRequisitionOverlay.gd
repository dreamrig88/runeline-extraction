class_name ArsenalRequisitionOverlay
extends ColorRect
## Fullscreen Frosted Dark-Obsidian Post-Wave Weapon & Relic Requisition Modal (M8).
## Vault choreography: AE brushed-steel laser vault doors -> 80ms staggered module_back deal-in
## -> 60ms seam pre-tell -> 240ms 3D flip (+150ms Gold hold) + AE bursts + 3D relic chime drops
## -> 2.5D pointer tilt -> AE cast burst + Cubic Bezier bench arc + Voronoi dissolve -> on_pick_offer.

const AE_PURPLE_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_flip_purple.png")
const AE_GOLD_TEX: Texture2D = preload("res://assets/vfx/cards/ae_card_flip_gold.png")
const Guide := preload("res://ui/BuildGuide.gd")
const Chrome := preload("res://ui/ArsenalRequisitionChrome.gd")

var reduced_motion := false
var _vp_size := Vector2(1280, 720); var _insets := {}; var _layout := {}; var _offer_sig := ""
var _offers: Array = []; var _dropped_relics: Array = []; var _relic_map := {}; var _title_text := ""
var _on_pick_offer := Callable()
var _fly_target_cb := Callable()
var _modal_active := false; var _intro_playing := false; var _claiming := false; var _claimed_idx := -1
var _hover_slot := -1; var _hover_relic := -1; var _flip_done := [false, false, false]
var _tilts := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var _target_tilts := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _relic_scales: Array[float] = []; var _cutin_age := -1.0; var _gold_flash := 0.0
var _flip_fx: Array[Dictionary] = []; var _cast_fx: Array[Dictionary] = []; var _loot_fx: Array[Dictionary] = []
var _fly_data := {}; var _dissolve_cards: Array[Dictionary] = []; var _tweens: Array[Tween] = []
var _stage_root: Control; var _chrome_layer: Control; var _vfx_back: Control
var _cards: Array[WeaponOfferCard] = []; var _vfx_front: Control


func _init() -> void:
	name = "ArsenalRequisitionOverlay"; visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	TransitionDirector.setup_blur_backdrop(self, Color(0.032, 0.048, 0.098, 0.78))


func _ready() -> void:
	_stage_root = Control.new(); _stage_root.name = "StageRoot"; _stage_root.mouse_filter = MOUSE_FILTER_IGNORE
	_stage_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_stage_root)
	_chrome_layer = Control.new(); _chrome_layer.name = "ChromeLayer"; _chrome_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_chrome_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _chrome_layer.draw.connect(_draw_chrome); _stage_root.add_child(_chrome_layer)
	_vfx_back = Control.new(); _vfx_back.name = "VfxBack"; _vfx_back.mouse_filter = MOUSE_FILTER_IGNORE
	_vfx_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vfx_back.draw.connect(func() -> void: Chrome.draw_vfx_back(_vfx_back, _flip_fx, _cast_fx)); _stage_root.add_child(_vfx_back)
	for i in 3:
		var wc := WeaponOfferCard.new(); wc.name = "WeaponOfferCard%d" % i; wc.visible = false
		_stage_root.add_child(wc); _cards.append(wc)
	_vfx_front = Control.new(); _vfx_front.name = "VfxFront"; _vfx_front.mouse_filter = MOUSE_FILTER_IGNORE; _vfx_front.z_index = 10
	_vfx_front.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vfx_front.draw.connect(_draw_vfx_front); _stage_root.add_child(_vfx_front)
	resized.connect(_relayout); visibility_changed.connect(_on_visibility_changed)


func set_viewport_metrics(vp_size: Vector2, insets: Dictionary) -> void:
	_vp_size = vp_size; _insets = insets; _relayout()

func set_fly_target_provider(cb: Callable) -> void:
	_fly_target_cb = cb


func get_cards() -> Array[WeaponOfferCard]: return _cards
func get_layout() -> Dictionary: return _layout
func get_dropped_relics() -> Array: return _dropped_relics
func get_relic_texture(rid: int) -> Texture2D: return Chrome.relic_tex(rid)
func is_modal_active() -> bool: return _modal_active


func hide_instant() -> void:
	_kill_tweens()
	_modal_active = false; _intro_playing = false; _claiming = false; _claimed_idx = -1
	_offer_sig = ""; _hover_slot = -1; _hover_relic = -1; _cutin_age = -1.0; _gold_flash = 0.0
	_flip_done = [false, false, false]
	_flip_fx.clear(); _cast_fx.clear(); _loot_fx.clear(); _fly_data.clear(); _dissolve_cards.clear()
	for wc in _cards:
		wc.visible = false


func present_reward(reward_event: Dictionary, snapshot: Dictionary,
		module_map: Dictionary, relic_map: Dictionary, on_pick_offer: Callable) -> void:
	_on_pick_offer = on_pick_offer; _relic_map = relic_map
	var offers: Array = reward_event.get("module_offers", snapshot.get("pending_offers", []))
	var dropped: Array = reward_event.get("dropped_relic_templates", snapshot.get("pending_relic_templates", []))
	var active := Guide.active(snapshot)
	_title_text = "第 %d 波守住了 // %s" % [int(snapshot.get("completed_waves", 1)), " + ".join(active) if not active.is_empty() else "未形成连携"]
	var sig := "%d|%s|%s" % [int(snapshot.get("completed_waves", 0)), str(offers), str(dropped)]
	var newly_opened := (sig != _offer_sig) or (not _modal_active and not _claiming)
	_offers = offers.duplicate(); _dropped_relics = dropped.duplicate(); _offer_sig = sig
	if _vp_size.x < 10.0:
		_vp_size = get_viewport_rect().size
	_relayout()

	var offer_hints: Dictionary = (snapshot.get("forecast", {}) as Dictionary).get("offers", {})
	for i in 3:
		var wc := _cards[i]; wc.visible = i < _offers.size()
		if wc.visible:
			var mid := int(_offers[i])
			wc.set_offer(mid, i, module_map.get(mid, {}), offer_hints.get(mid, {}), snapshot, module_map)
	if not newly_opened:
		_redraw_all(); return
	_start_open_choreography()


func _is_instant() -> bool:
	return reduced_motion or DisplayServer.get_name() == "headless"


func _kill_tweens() -> void:
	for tw in _tweens:
		if is_instance_valid(tw):
			tw.kill()
	_tweens.clear()


func _new_tween() -> Tween:
	var tw := create_tween(); _tweens.append(tw); return tw


func _start_open_choreography() -> void:
	_kill_tweens()
	_modal_active = true; _claiming = false; _claimed_idx = -1; _hover_slot = -1; _hover_relic = -1
	_flip_fx.clear(); _cast_fx.clear(); _loot_fx.clear(); _fly_data.clear(); _dissolve_cards.clear()
	_tilts = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; _target_tilts = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	_relic_scales.clear()

	var instant := _is_instant(); var slots: Array = _layout.get("slots", [])
	for i in 3:
		var wc := _cards[i]
		if not wc.visible or i >= slots.size():
			_flip_done[i] = true; continue
		var r: Rect2 = slots[i]
		wc.size = r.size; wc.pivot_offset = r.size * 0.5; wc.set_dissolve(0.0); wc.set_hover(0.0)
		wc.set_seam_glow(0.0); wc.set_tilt(Vector2.ZERO); wc.modulate = Color.WHITE; wc.rotation = 0.0; wc.z_index = 1
		if instant:
			wc.set_face_down(false); wc.position = r.position; wc.scale = Vector2.ONE; _flip_done[i] = true
		else:
			wc.set_face_down(true); wc.position = Vector2((size.x - r.size.x) * 0.5, size.y + 96.0)
			wc.scale = Vector2(0.64, 0.64); wc.rotation = (float(i) - 1.0) * 0.14; _flip_done[i] = false
	for i in _dropped_relics.size():
		_relic_scales.append(1.0 if instant else 0.0)
	if instant:
		_intro_playing = false; _cutin_age = -1.0; _redraw_all(); return

	_intro_playing = true; _cutin_age = 0.0; AudioManager.play_ui_open()
	var rrects: Array = _layout.get("relic_rects", [])
	for j in mini(_dropped_relics.size(), rrects.size()):
		var ridx := j; var rtw := _new_tween()
		rtw.tween_interval(0.14 + float(j) * 0.15)
		rtw.tween_callback(func() -> void: _trigger_relic_drop(ridx))
		rtw.tween_method(func(v: float) -> void:
			if ridx < _relic_scales.size(): _relic_scales[ridx] = v
		, 0.15, 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var extra_hold := 0.0; var last_flip_end := 0.50
	for i in mini(3, mini(_offers.size(), slots.size())):
		var wc := _cards[i]; var r: Rect2 = slots[i]; var tier := wc.get_tier()
		var deal_delay := 0.16 + float(i) * 0.08
		if tier == "GOLD":
			extra_hold += 0.15
		var flip_gap := maxf(0.02, 0.04 + extra_hold)
		var idx := i; last_flip_end = maxf(last_flip_end, deal_delay + 0.26 + flip_gap + 0.30)
		var tw := _new_tween()
		tw.tween_interval(deal_delay)
		tw.tween_callback(func() -> void: AudioManager.play_sfx("sfx_pick", 0.94 + float(idx) * 0.06, -4.5))
		tw.set_parallel(true)
		tw.tween_property(wc, "position", r.position, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(wc, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(wc, "rotation", 0.0, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.chain()
		tw.set_parallel(false)
		tw.tween_interval(flip_gap)
		tw.tween_method(wc.set_seam_glow, 0.0, 1.0 if tier != "WHITE" else 0.55, 0.06)
		tw.tween_property(wc, "scale:x", 0.02, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: _on_flip_midpoint(idx, tier))
		tw.tween_property(wc, "scale:x", 1.0, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(wc.set_sweep, 0.0, 1.25, 0.34)
		tw.tween_callback(func() -> void:
			wc.set_seam_glow(0.0); _flip_done[idx] = true
			if _flip_done[0] and _flip_done[1] and _flip_done[2]:
				_intro_playing = false
		)
	var end_tw := _new_tween(); end_tw.tween_interval(last_flip_end + 0.06); end_tw.tween_callback(func() -> void: _intro_playing = false)


func _trigger_relic_drop(ridx: int) -> void:
	var rrects: Array = _layout.get("relic_rects", [])
	if ridx >= rrects.size():
		return
	var rr: Rect2 = rrects[ridx]
	_loot_fx.append({"pos": Vector2(rr.position.x + rr.size.y * 0.5, rr.get_center().y), "size": maxf(88.0, rr.size.y * 2.1), "age": 0.0, "dur": 16.0 / 30.0})
	AudioManager.play_sfx("sfx_refine", 1.08 + float(ridx) * 0.08, -3.0)


func _on_flip_midpoint(idx: int, tier: String) -> void:
	if idx >= _cards.size():
		return
	_cards[idx].set_face_down(false)
	var slots: Array = _layout.get("slots", [])
	if idx >= slots.size():
		return
	var r: Rect2 = slots[idx]; var center := r.get_center()
	if tier == "GOLD":
		_gold_flash = 1.0
		_flip_fx.append({"tex": AE_GOLD_TEX, "cols": 5, "frames": 20, "pos": center, "size": r.size * 1.48, "age": 0.0, "dur": 20.0 / 30.0})
		AudioManager.play_sfx("sfx_refine", 1.22, 0.5); AudioManager.play_sfx("sfx_crit", 1.12, -3.5)
	elif tier == "PURPLE":
		_flip_fx.append({"tex": AE_PURPLE_TEX, "cols": 4, "frames": 16, "pos": center, "size": r.size * 1.36, "age": 0.0, "dur": 16.0 / 30.0})
		AudioManager.play_sfx("sfx_insure", 1.16, -2.0)
	else:
		AudioManager.play_sfx("sfx_ui_click", 1.08, -4.0)


func skip_intro_if_playing() -> bool:
	if not _intro_playing:
		return false
	_kill_tweens(); _intro_playing = false; _cutin_age = -1.0
	var slots: Array = _layout.get("slots", [])
	for i in mini(3, mini(_offers.size(), slots.size())):
		var wc := _cards[i]; var r: Rect2 = slots[i]
		wc.set_face_down(false); wc.set_seam_glow(0.0); wc.position = r.position; wc.size = r.size
		wc.pivot_offset = r.size * 0.5; wc.scale = Vector2.ONE; wc.rotation = 0.0; _flip_done[i] = true
	for j in _relic_scales.size():
		_relic_scales[j] = 1.0
	_redraw_all(); return true


func _resolve_fly_target() -> Vector2:
	if _fly_target_cb.is_valid():
		var pt: Variant = _fly_target_cb.call()
		if pt is Vector2:
			return pt
	var parent_node := get_parent()
	if parent_node != null:
		var bench_node: Variant = parent_node.get("_bench_scroll")
		if bench_node is Control and (bench_node as Control).is_visible_in_tree():
			return get_global_transform_with_canvas().affine_inverse() * (bench_node as Control).get_global_rect().get_center()
		var dock_node: Variant = parent_node.get("_dock")
		if dock_node is Control and (dock_node as Control).is_visible_in_tree():
			return get_global_transform_with_canvas().affine_inverse() * (dock_node as Control).get_global_rect().get_center()
	return Vector2(size.x * 0.34, size.y - 44.0)


func pick_offer(offer_idx: int) -> void:
	if not _modal_active or _claiming or offer_idx < 0 or offer_idx >= _offers.size():
		return
	if _intro_playing or not _flip_done[offer_idx]:
		skip_intro_if_playing(); return
	_modal_active = false; _claiming = true; _claimed_idx = offer_idx; _hover_slot = -1; _hover_relic = -1
	if _is_instant():
		_finish_claim(); return

	_kill_tweens()
	var picked := _cards[offer_idx]; picked.set_face_down(false); picked.z_index = 6
	var p0 := picked.position + picked.size * 0.5; var p3 := _resolve_fly_target()
	var tier := picked.get_tier()
	var bcol := Color("f5c451") if tier == "GOLD" else (Color("b896ff") if tier == "PURPLE" else Color("6cb8ff"))
	_cast_fx.append({"pos": p0, "size": maxf(270.0, picked.size.x * 1.42), "color": bcol, "age": 0.0, "dur": 18.0 / 30.0})
	AudioManager.play_sfx("sfx_place", 1.14, -1.0); AudioManager.play_ui_close()

	_fly_data = {"card": picked, "t": 0.0, "pop": 0.07, "dur": 0.34,
		"p0": p0, "p1": p0 + Vector2(0.0, -96.0), "p2": p3 + Vector2(-70.0 if p3.x > p0.x else 70.0, -90.0), "p3": p3}
	_dissolve_cards.clear(); var stag := 0.0
	for i in mini(3, _offers.size()):
		if i == offer_idx:
			continue
		_cards[i].set_face_down(false)
		_dissolve_cards.append({"card": _cards[i], "delay": stag, "t": 0.0, "dur": 0.30, "base_y": _cards[i].position.y})
		stag += 0.04


func _finish_claim() -> void:
	var idx := _claimed_idx
	_claiming = false; _claimed_idx = -1; _offer_sig = ""
	for wc in _cards:
		wc.visible = false
	if idx >= 0 and _on_pick_offer.is_valid():
		_on_pick_offer.call(idx)


func _process(delta: float) -> void:
	if not visible:
		return
	if _cutin_age >= 0.0:
		_cutin_age += delta
		if _cutin_age >= 18.0 / 30.0: _cutin_age = -1.0
	if _gold_flash > 0.0:
		_gold_flash = maxf(0.0, _gold_flash - delta * 5.8)
	for arr in [_flip_fx, _cast_fx, _loot_fx]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i]["age"] = float(arr[i]["age"]) + delta
			if float(arr[i]["age"]) >= float(arr[i]["dur"]): arr.remove_at(i)

	if _modal_active:
		var smooth := 1.0 - exp(-14.0 * delta); var slots: Array = _layout.get("slots", [])
		for i in mini(3, mini(_offers.size(), slots.size())):
			var wc := _cards[i]; wc.step_fx(delta)
			if not _flip_done[i]:
				continue
			var hov := (i == _hover_slot)
			_tilts[i] = (_tilts[i] as Vector2).lerp(_target_tilts[i] if hov else Vector2.ZERO, smooth)
			wc.set_tilt(_tilts[i]); wc.set_hover(lerpf(wc._hover, 1.0 if hov else 0.0, smooth))
			var base: Rect2 = slots[i]; var lift := -15.0 if (hov and not reduced_motion) else 0.0
			var sc := 1.052 if (hov and not reduced_motion) else 1.0
			wc.position = wc.position.lerp(base.position + Vector2(0.0, lift), smooth)
			wc.scale = wc.scale.lerp(Vector2(sc, sc), smooth)
			wc.rotation = lerpf(wc.rotation, _tilts[i].x * 0.055 if hov else 0.0, smooth)
			var dim := 1.0 if (_hover_slot < 0 or hov) else 0.86
			wc.modulate = wc.modulate.lerp(Color(dim, dim, dim, 1.0), smooth); wc.z_index = 3 if hov else 1
	elif _claiming:
		_step_claiming(delta)
	_redraw_all()


func _step_claiming(delta: float) -> void:
	var alive := false
	if not _fly_data.is_empty():
		alive = true; var card: WeaponOfferCard = _fly_data["card"]; var pop := float(_fly_data["pop"])
		if pop > 0.0:
			_fly_data["pop"] = pop - delta; var s := lerpf(1.05, 1.13, 1.0 - clampf(pop / 0.07, 0.0, 1.0)); card.scale = Vector2(s, s)
		else:
			var t := clampf((float(_fly_data["t"]) + delta) / float(_fly_data["dur"]), 0.0, 1.0)
			_fly_data["t"] = float(_fly_data["t"]) + delta; var e := t * t * (3.0 - 2.0 * t); var ue := 1.0 - e
			var pos: Vector2 = ue * ue * ue * _fly_data["p0"] + 3.0 * ue * ue * e * _fly_data["p1"] + 3.0 * ue * e * e * _fly_data["p2"] + e * e * e * _fly_data["p3"]
			card.position = pos - card.size * 0.5; var sc := lerpf(1.13, 0.30, e); card.scale = Vector2(sc, sc)
			card.rotation = sin(t * PI) * 0.14 * (1.0 if _fly_data["p3"].x >= _fly_data["p0"].x else -1.0)
			card.modulate.a = clampf((1.0 - t) * 2.8, 0.0, 1.0)
			if t >= 1.0: card.visible = false; _fly_data.clear()
	for d in _dissolve_cards:
		var card: WeaponOfferCard = d["card"]
		if float(d["delay"]) > 0.0:
			d["delay"] = float(d["delay"]) - delta; alive = true; continue
		var t := clampf((float(d["t"]) + delta) / float(d["dur"]), 0.0, 1.0); d["t"] = float(d["t"]) + delta
		card.set_dissolve(t); card.position.y = float(d["base_y"]) - t * 24.0
		if t < 1.0: alive = true
		else: card.visible = false
	if not alive:
		_finish_claim()


func _relayout() -> void:
	var eff := size if (size.x >= 10.0 and size.y >= 10.0) else _vp_size
	if eff.x < 10.0 or eff.y < 10.0:
		return
	_layout = Chrome.compute_layout(eff, _insets, _dropped_relics.size())
	if _modal_active:
		var slots: Array = _layout["slots"]
		for i in mini(3, slots.size()):
			var r: Rect2 = slots[i]; _cards[i].size = r.size; _cards[i].pivot_offset = r.size * 0.5
			if _flip_done[i]: _cards[i].position = r.position
	_redraw_all()


func _on_visibility_changed() -> void:
	if not visible and not _claiming:
		_modal_active = false; _intro_playing = false; _offer_sig = ""


func _gui_input(event: InputEvent) -> void:
	if not _modal_active or _claiming or event.device == InputEvent.DEVICE_ID_EMULATION or _layout.is_empty():
		return
	var slots: Array = _layout["slots"]; var rrects: Array = _layout["relic_rects"]
	if event is InputEventMouseMotion:
		var prev_slot := _hover_slot; var prev_relic := _hover_relic
		_hover_slot = -1; _hover_relic = -1
		for j in rrects.size():
			if (rrects[j] as Rect2).has_point(event.position): _hover_relic = j; break
		if _hover_relic < 0 and not _intro_playing:
			for i in mini(3, mini(_offers.size(), slots.size())):
				var r: Rect2 = slots[i]
				if _flip_done[i] and r.has_point(event.position):
					_hover_slot = i; _target_tilts[i] = ((event.position - r.get_center()) / (r.size * 0.5)).clamp(Vector2(-1, -1), Vector2(1, 1)); break
		if (_hover_slot >= 0 and _hover_slot != prev_slot) or (_hover_relic >= 0 and _hover_relic != prev_relic):
			AudioManager.play_ui_hover()
		return
	var pressed: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	accept_event()
	if _intro_playing:
		skip_intro_if_playing(); return
	for i in mini(3, mini(_offers.size(), slots.size())):
		if (slots[i] as Rect2).has_point(event.position): pick_offer(i); return


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _modal_active or _claiming or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := (event as InputEventKey).keycode
	if _intro_playing and k in [KEY_1, KEY_2, KEY_3, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		skip_intro_if_playing(); get_viewport().set_input_as_handled(); return
	if k in [KEY_1, KEY_2, KEY_3] and k - KEY_1 < _offers.size():
		pick_offer(k - KEY_1); get_viewport().set_input_as_handled()


func _redraw_all() -> void:
	if _chrome_layer != null: _chrome_layer.queue_redraw()
	if _vfx_back != null: _vfx_back.queue_redraw()
	if _vfx_front != null: _vfx_front.queue_redraw()


func _draw_chrome() -> void:
	Chrome.draw_chrome(_chrome_layer, {
		"layout": _layout, "title_text": _title_text, "dropped_relics": _dropped_relics,
		"relic_map": _relic_map, "relic_scales": _relic_scales, "hover_relic": _hover_relic, "intro_playing": _intro_playing,
	})


func _draw_vfx_front() -> void:
	Chrome.draw_vfx_front(_vfx_front, _cutin_age, _loot_fx, _cast_fx, _gold_flash, {
		"layout": _layout, "dropped_relics": _dropped_relics, "relic_map": _relic_map, "hover_relic": _hover_relic,
	})
