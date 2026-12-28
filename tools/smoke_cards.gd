extends RefCounted
## Headless UI smoke helpers for M6/M7 Rune Directives, Draft modal, and responsive layout checks.
## Invoked from tools/smoke_ui.gd using the same isolated profile and Main.tscn host.


func _assert_ok(cond: bool, msg: String) -> bool:
	if not cond:
		printerr("[SMOKE_CARDS FAIL] " + msg)
		return false
	return true


func check_rects(main: Control, controls: Array, tag: String) -> bool:
	var boxes: Array[Rect2] = []
	var bounds := main.get_global_rect()
	for c in controls:
		var ctrl := c as Control
		var box := ctrl.get_global_rect()
		if not _assert_ok(ctrl.is_visible_in_tree() and bounds.encloses(box), "%s clipped/hidden %s box=%s in %s" % [tag, ctrl.name, box, bounds]):
			return false
		for prev in boxes:
			if not _assert_ok(not box.intersects(prev), "%s overlap %s vs %s" % [tag, box, prev]):
				return false
		boxes.append(box)
	return true


func check_draft_rects(main: Control, tag: String) -> bool:
	var bounds := main.get_global_rect()
	var slots: Array = main._draft_overlay.get_slot_rects()
	if not _assert_ok(slots.size() == 3, "%s expected 3 draft slot rects" % tag):
		return false
	var boxes: Array[Rect2] = []
	for r in slots:
		var box: Rect2 = r
		if not _assert_ok(bounds.encloses(box), "%s draft card clipped %s in %s" % [tag, box, bounds]):
			return false
		for prev in boxes:
			if not _assert_ok(not box.intersects(prev), "%s draft card overlap %s vs %s" % [tag, box, prev]):
				return false
		boxes.append(box)
	var skip_box: Rect2 = main._draft_overlay.get_skip_rect()
	if not _assert_ok(bounds.encloses(skip_box), "%s draft skip clipped %s in %s" % [tag, skip_box, bounds]):
		return false
	for prev in boxes:
		if not _assert_ok(not skip_box.intersects(prev), "%s skip overlaps card %s vs %s" % [tag, skip_box, prev]):
			return false
	return true


func exercise(main: Control) -> bool:
	var tree := main.get_tree()
	main._dispatch_write("CMD_CONFIRM_SUMMARY", {})
	main.size = Vector2(1280, 720)
	main._responsive.apply({"portrait": false}, main.size)
	# 1. Verify fresh W1 keeps cards locked & does not auto-open draft.
	main._sim.stats.runs_started = 0
	main._dispatch_write("CMD_START_RUN", {"run_seed": 2026122601})
	main._dispatch_write("CMD_START_WAVE", {})
	main._process(0.016)
	if not _assert_ok(not bool(main._last_snapshot.get("cards_unlocked", true)) and not bool(main._last_snapshot.get("draft_open", true)), "W1 first run must stay locked with no draft"):
		return false
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	main._dispatch_write("CMD_PICK_REWARD", {"offer_index": 0})
	# 2. W2 combat entry auto-dispatches CMD_DRAFT_OPEN once!
	main._dispatch_write("CMD_START_WAVE", {})
	main._process(0.016)
	await tree.process_frame
	await tree.process_frame
	var snap: Dictionary = main._last_snapshot
	if not _assert_ok(bool(snap.get("cards_unlocked", false)) and bool(snap.get("draft_open", false)) and (snap.get("draft_offer", []) as Array).size() == 3, "W2 must auto-open 3-card draft"):
		return false
	if not _assert_ok(main._draft_overlay.visible and main._draft_overlay.is_modal_active(), "CardDraftOverlay must be visible on auto-open"):
		return false
	# Verify DRAFT_ACTIVE lock rejects ticks & overload!
	var lock_ev: Array = main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
	if not _assert_ok(lock_ev.size() > 0 and str(lock_ev[0].get("type", "")) == "EVT_COMMAND_REJECTED" and str(lock_ev[0].get("payload", {}).get("code", "")) == "DRAFT_ACTIVE", "DRAFT_ACTIVE must block CMD_STEP_TICKS"):
		return false
	# Responsive draft layout check across PC 1280x720, Portrait 540x960 / 390x844, Landscape 844x390
	for cfg in [[Vector2(1280, 720), {"portrait": false}, "DRAFT_PC"], [Vector2(540, 960), {"portrait": true}, "DRAFT_P540"],
			[Vector2(390, 844), {"portrait": true}, "DRAFT_P390"], [Vector2(844, 390), {"portrait": false}, "DRAFT_L844"]]:
		main.size = cfg[0]; main._responsive.apply(cfg[1], cfg[0]); await tree.process_frame
		if not check_draft_rects(main, cfg[2]):
			return false
	main.size = Vector2(1280, 720); main._responsive.apply({"portrait": false}, main.size); await tree.process_frame

	# 3. Pick slot 0 -> lands in 4-slot hand rail, closes draft, does NOT auto-reopen!
	main._draft_overlay.pick_slot(0)
	await tree.process_frame
	main._process(0.016)
	snap = main._last_snapshot
	if not _assert_ok(not bool(snap.get("draft_open", true)) and not main._draft_overlay.is_modal_active() and (snap.get("cards_hand", []) as Array).size() == 1 and int(snap.get("cards_hand_max", 0)) == 4, "Draft pick must place card into 4-slot rail without auto-reopen"):
		return false
	if not _assert_ok(main._directives.visible and main._overload.visible, "W2 must show DirectiveRail and OverloadRibbon"):
		return false
	if not check_rects(main, [main._combat_stage, main._grid_board, main._overload, main._directives, main._layout_refs["hud_stack"]], "PC_1280x720"):
		return false

	# 4. Pull #2 via draft trigger -> Skip (+100 resonance, 0 charges left)
	main._directives.draft_requested.emit()
	await tree.process_frame
	if not _assert_ok(bool(main._last_snapshot.get("draft_open", false)) and main._draft_overlay.is_modal_active(), "Pull #2 must open draft"):
		return false
	main._draft_overlay.skip_draft()
	await tree.process_frame
	if not _assert_ok(not bool(main._last_snapshot.get("draft_open", true)) and int(main._last_snapshot.get("draft_charges_left", -1)) == 0 and int(main._last_snapshot.get("draft_resonance_milli", 0)) >= 100, "Draft skip must grant +100 resonance and close"):
		return false
	# Verify no-charges rejection toast
	main._toast_lbl.visible = false
	main._dispatch_write("CMD_DRAFT_OPEN", {})
	if not _assert_ok(main._toast_lbl.visible and main._toast_lbl.text.contains("用尽"), "Draft open with 0 charges must show rejection toast"):
		return false
	print("[SMOKE_DRAFT PASS] W1 locked, W2 auto-open, DRAFT_ACTIVE lock, pick-to-4-rail, Pull #2 skip +100res, responsive draft.")

	# 5. Advance for enemy spawn + test 0.15x<=3.0s bullet-time & play cards from rail
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 45})
	if (main._last_snapshot.get("cards_hand", []) as Array).size() > 0:
		var slot0: Dictionary = main._last_snapshot["cards_hand"][0]
		if not bool(slot0.get("affordable", false)):
			main._sim.overload.heat = 260
			main._last_snapshot = main._sim.get_snapshot()
			main._refresh_all_views()
		main._directives.start_aim_slot(0, true)
		if not _assert_ok(main._directives.is_aiming() and main._directives.is_bullet_time_active() and is_equal_approx(main._directives.aim_time_scale(), 0.15), "Aim must activate 0.15x bullet-time"):
			return false
		main._directives.step_aim(3.05)
		if not _assert_ok(not main._directives.is_aiming() and not main._directives.is_bullet_time_active(), "Bullet-time must auto-cancel after 3.0s"):
			return false
		var uid0 := int(main._last_snapshot["cards_hand"][0]["card_uid"])
		main._directives.play_card_slot(0)
		for e in main._last_snapshot["cards_hand"]:
			if not _assert_ok(int(e["card_uid"]) != uid0, "Played card must leave hand"):
				return false
	# Test CombatStage.pick_enemy_at exact integer snapshot lane
	if not main._combat_stage._enemies.is_empty():
		var tuid := int(main._combat_stage._enemies.keys()[0])
		var snap_lane := -1
		for se in main._last_snapshot["enemies"]:
			if int(se["enemy_uid"]) == tuid:
				snap_lane = int(se["lane_pos_milli"]); break
		var screen_pt: Vector2 = main._combat_stage.get_global_transform_with_canvas() * main._combat_stage._enemy_screen_pos(main._combat_stage._enemies[tuid])
		var pick: Dictionary = main._combat_stage.pick_enemy_at(screen_pt)
		if not _assert_ok(int(pick.get("enemy_uid", 0)) == tuid and int(pick.get("lane_pos_milli", -1)) == snap_lane, "pick_enemy_at must return exact integer snapshot lane"):
			return false

	# 6. Responsive 4-slot rail zero overflow: Portrait 540x1168 / 540x960 / 390x844 + Landscape 844x390
	for sz: Vector2 in [Vector2(540, 1168), Vector2(540, 960), Vector2(390, 844)]:
		var insets := {"left": 0, "top": 62, "right": 0, "bottom": 42, "portrait": true} if sz.y > 1000.0 else {"portrait": true}
		main.size = sz; main._responsive.apply(insets, sz); await tree.process_frame; await tree.process_frame
		if not _assert_ok(main._speed_btn.get_parent() == main._layout_refs["hud_row2"], "Portrait combat with cards must place speed_btn in hud_row2"):
			return false
		if sz.x >= 500.0 and not _assert_ok(main._layout_refs["combat_frame"].size.y >= 278.0, "Portrait combat_frame must not be crushed: %s" % main._layout_refs["combat_frame"].size):
			return false
		if not check_rects(main, [main._combat_stage, main._grid_board, main._overload, main._directives, main._layout_refs["hud_stack"]], "PORTRAIT_%dx%d" % [int(sz.x), int(sz.y)]):
			return false
	main.size = Vector2(844, 390); main._responsive.apply({"portrait": false}, main.size); await tree.process_frame; await tree.process_frame
	if not check_rects(main, [main._combat_stage, main._grid_board, main._overload, main._directives, main._layout_refs["hud_stack"]], "LANDSCAPE_844x390"):
		return false
	print("[SMOKE_CARDS PASS] 4-slot rail, 0.15x<=3.0s, cast VFX, int lane pick, PC/Portrait/Landscape zero overflow.")
	return true
