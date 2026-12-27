extends RefCounted
## Headless UI smoke suite for M9 Pre-Dive Armory & Extraction Loadout (v2.5.0).
## Invoked from tools/smoke_ui.gd using the same isolated profile and Main.tscn host.


func _fail(reason: String) -> bool:
	printerr("[SMOKE_LOADOUT FAIL] " + reason)
	return false


func _check_armory_layout(main: Control, armory: LoadoutArmoryOverlay, tag: String, insets: Dictionary) -> bool:
	var bounds := Rect2(
		float(insets.get("left", 0)), float(insets.get("top", 0)),
		main.size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)),
		main.size.y - float(insets.get("top", 0)) - float(insets.get("bottom", 0)))
	var rects := armory.get_section_rects()
	if rects.size() != 4:
		return _fail("%s expected 4 section rects" % tag)
	for i in rects.size():
		var r: Rect2 = rects[i]
		if r.size.x < 40.0 or r.size.y < 24.0:
			return _fail("%s section %d collapsed: %s" % [tag, i, r])
		if not bounds.grow(1.5).encloses(r):
			return _fail("%s section %d clipped %s in %s" % [tag, i, r, bounds])
		for j in range(i + 1, rects.size()):
			if r.grow(-1.0).intersects(rects[j].grow(-1.0)):
				return _fail("%s section %d overlaps %d: %s vs %s" % [tag, i, j, r, rects[j]])
	for btn: Control in [armory._reroll_btn, armory._deploy_btn, armory._close_btn]:
		var br := btn.get_global_rect()
		if not btn.is_visible_in_tree() or not main.get_global_rect().grow(1.5).encloses(br):
			return _fail("%s CTA clipped/hidden %s box=%s in %s" % [tag, btn.name, br, main.get_global_rect()])
	return true


func exercise(main: Control) -> bool:
	# Reset to clean HUB state at desktop 1280x720 with sufficient essence for full armory flow.
	main.size = Vector2(1280, 720)
	main._responsive.apply({"portrait": false}, main.size)
	main._tutorial_ctrl.pending = false
	main._sim.init_from_data(main._data)
	main._sim.currency_essence = 1200
	main._seq = 0
	main._last_snapshot = main._sim.get_snapshot()
	main._last_summary_event = {}
	main._refresh_all_views()
	await main.get_tree().process_frame
	await main.get_tree().process_frame

	var armory: LoadoutArmoryOverlay = main._hub.armory_overlay
	if armory == null:
		return _fail("LoadoutArmoryOverlay missing on HubCoordinator")
	if main._hub_view.armory == null:
		return _fail("HomeScreen missing armory utility button")

	# 1. Home top-bar entry + back dismissal + Launch pre-dive briefing entry
	main._hub_view.armory.pressed.emit()
	await main.get_tree().process_frame
	if not armory.visible:
		return _fail("HomeScreen armory button failed to open LoadoutArmoryOverlay")
	main._on_android_back()
	await main.get_tree().process_frame
	if armory.visible:
		return _fail("Back action failed to close LoadoutArmoryOverlay")
	main._hub_view.launch.pressed.emit()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	if not armory.visible or str(main._last_snapshot.get("phase", "")) != "HUB":
		return _fail("Launch in HUB must open Pre-Dive Armory briefing before starting run")

	# 2. Verify 6-slot rotating shelf (3W/2P/1G) + 3D Blender art / sealed vault plate
	var tiles := armory.get_shelf_tiles()
	if tiles.size() != 6:
		return _fail("Expected 6 shelf tiles, got %d" % tiles.size())
	var counts := {"WHITE": 0, "PURPLE": 0, "GOLD": 0}
	for i in 6:
		var t := tiles[i]
		var sd := t.get_slot_data()
		var r := str(sd.get("rarity", ""))
		counts[r] = int(counts.get(r, 0)) + 1
		if not t.visible or t.get_art_texture() == null:
			return _fail("Shelf tile %d missing visible state or 3D texture" % i)
		var expect_lock := i >= 3
		if t.is_locked_slot() != expect_lock:
			return _fail("Shelf tile %d lock mismatch: got %s expected %s" % [i, t.is_locked_slot(), expect_lock])
	if counts["WHITE"] != 3 or counts["PURPLE"] != 2 or counts["GOLD"] != 1:
		return _fail("Unexpected shelf rarity split: %s" % str(counts))

	# 3. Clicking locked PURPLE (slot 3) & GOLD (slot 5) triggers localized reject toast
	var ess_before := int(main._last_snapshot.get("currency_essence", 0))
	for locked_slot in [3, 5]:
		main._toast_lbl.visible = false
		tiles[locked_slot].slot_clicked.emit(locked_slot)
		await main.get_tree().process_frame
		if not main._toast_lbl.visible or not main._toast_lbl.text.contains("解锁"):
			return _fail("Locked slot %d click must show tier lock toast, got: %s" % [locked_slot, main._toast_lbl.text])
		if int(main._last_snapshot.get("currency_essence", 0)) != ess_before:
			return _fail("Locked slot %d purchase mutated essence" % locked_slot)

	# 4. Reroll shelf (-60 essence, rerolls_left decrements)
	var r_left0 := int(main._last_snapshot["armory"]["rerolls_left"])
	armory._reroll_btn.pressed.emit()
	await main.get_tree().process_frame
	if int(main._last_snapshot.get("currency_essence", 0)) != ess_before - 60:
		return _fail("Reroll did not deduct 60 essence")
	if int(main._last_snapshot["armory"]["rerolls_left"]) != r_left0 - 1:
		return _fail("Reroll did not decrement rerolls_left")

	# 5. Buy WHITE MODULE (slot 0) + WHITE CARD (slot 1) -> stash + auto-equip + budget update
	tiles[0].slot_clicked.emit(0)
	await main.get_tree().process_frame
	if not tiles[0].is_sold_slot():
		return _fail("Bought slot 0 must display SOLD overlay")
	var arm: Dictionary = main._last_snapshot["armory"]
	if (arm["stash"] as Array).size() != 1 or int(arm["budget_used"]) != 1:
		return _fail("Slot 0 buy failed stash/auto-equip/budget update")
	var mod_uid := int(arm["stash"][0]["stash_uid"])
	if armory.get_selected_uid() != mod_uid:
		return _fail("Bought item must become selected in stash rail")

	# Clicking sold slot 0 again shows sold-out reject toast
	main._toast_lbl.visible = false
	tiles[0].slot_clicked.emit(0)
	await main.get_tree().process_frame
	if not main._toast_lbl.visible or not main._toast_lbl.text.contains("售罄"):
		return _fail("Re-clicking sold slot must show sold-out toast")

	tiles[1].slot_clicked.emit(1)
	await main.get_tree().process_frame
	arm = main._last_snapshot["armory"]
	if (arm["stash"] as Array).size() != 2 or int(arm["budget_used"]) != 2 or int(arm["equipped_cards"]) != 1:
		return _fail("Slot 1 card buy failed stash/budget/equipped_cards update")
	var card_uid := int(arm["stash"][1]["stash_uid"])

	# 6. Insure MODULE (max_insured=1), verify 2nd insure rejects LOADOUT_INSURE_LIMIT
	armory.select_stash_uid(mod_uid)
	await main.get_tree().process_frame
	var ess_pre_ins := int(main._last_snapshot["currency_essence"])
	var prem := int(arm["stash"][0]["insurance_premium"])
	armory._insure_btn.pressed.emit()
	await main.get_tree().process_frame
	arm = main._last_snapshot["armory"]
	if int(arm["insured_uid"]) != mod_uid or int(main._last_snapshot["currency_essence"]) != ess_pre_ins - prem:
		return _fail("Insure toggle failed to insure module or charge 20% premium")

	armory.select_stash_uid(card_uid)
	main._toast_lbl.visible = false
	armory._insure_btn.pressed.emit()
	await main.get_tree().process_frame
	if not main._toast_lbl.visible or not main._toast_lbl.text.contains("1 件"):
		return _fail("Second insure must reject LOADOUT_INSURE_LIMIT toast, got: %s" % main._toast_lbl.text)

	# 7. Buy slot 2, unequip it, and sell it back (+50%)
	tiles[2].slot_clicked.emit(2)
	await main.get_tree().process_frame
	arm = main._last_snapshot["armory"]
	if (arm["stash"] as Array).size() != 3 or int(arm["budget_used"]) != 3:
		return _fail("Slot 2 buy failed")
	var sell_uid := int(arm["stash"][2]["stash_uid"])
	var sell_val := int(arm["stash"][2]["sell_value"])
	armory.select_stash_uid(sell_uid)
	armory._equip_btn.pressed.emit()
	await main.get_tree().process_frame
	if int(main._last_snapshot["armory"]["budget_used"]) != 2:
		return _fail("Unequip failed to release budget")
	var ess_pre_sell := int(main._last_snapshot["currency_essence"])
	armory._sell_btn.pressed.emit()
	await main.get_tree().process_frame
	if (main._last_snapshot["armory"]["stash"] as Array).size() != 2 or int(main._last_snapshot["currency_essence"]) != ess_pre_sell + sell_val:
		return _fail("Sellback failed to remove item or refund 50%")

	# 8. Responsive geometry checks across PC 1280x720, Portrait 540x1168 & 390x844, Landscape 844x390
	var cfgs := [
		[Vector2(1280, 720), {"portrait": false}, "ARMORY_PC"],
		[Vector2(540, 1168), {"left": 0, "top": 62, "right": 0, "bottom": 42, "portrait": true}, "ARMORY_P540"],
		[Vector2(390, 844), {"portrait": true}, "ARMORY_P390"],
		[Vector2(844, 390), {"portrait": false}, "ARMORY_L844"],
	]
	for cfg in cfgs:
		main.size = cfg[0]
		main._responsive.apply(cfg[1], cfg[0])
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		if not _check_armory_layout(main, armory, cfg[2], cfg[1]):
			return false
	main.size = Vector2(1280, 720)
	main._responsive.apply({"portrait": false}, main.size)
	await main.get_tree().process_frame

	# 9. Deploy -> PREP with carried MODULE badge + carried CARD in W1 hand -> Extract -> RUN_SUMMARY receipt
	armory._deploy_btn.pressed.emit()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	if armory.visible or str(main._last_snapshot.get("phase", "")) != "PREP":
		return _fail("Deploy CTA must dismiss Armory and enter PREP")

	var found_mod_badge := false
	for ch: Node in main._bench_box.get_children():
		var badge: Node = ch.find_child("LoadoutBadge", true, false)
		if badge != null and badge is Label and (badge as Label).text == "战备·保":
			var par := badge.get_parent()
			if par is HBoxContainer and par.get_child_count() >= 2:
				var title_lbl := par.get_child(0) as Control
				if title_lbl.get_global_rect().intersects((badge as Control).get_global_rect()):
					return _fail("Carried MODULE LoadoutBadge overlaps module title in BenchTrayPanel")
			found_mod_badge = true
			break
	if not found_mod_badge:
		return _fail("Carried insured MODULE missing '战备·保' corner badge in BenchTrayPanel")

	var snap: Dictionary = main._last_snapshot
	if not bool(snap.get("cards_unlocked", false)) or (snap.get("cards_hand", []) as Array).size() != 1:
		return _fail("Carried CARD must unlock Directives at W1 and appear in cards_hand")
	if int(snap["cards_hand"][0].get("loadout_uid", 0)) != card_uid:
		return _fail("Carried CARD missing loadout_uid in W1 cards_hand")

	# W1 combat shows DirectiveRail immediately with carried card
	main._dispatch_write("CMD_START_WAVE", {})
	await main.get_tree().process_frame
	if not main._directives.visible:
		return _fail("DirectiveRail must be visible in W1 combat when carrying a loadout card")
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	if str(main._last_snapshot.get("phase", "")) == "COMBAT" and bool(main._last_snapshot.get("draft_open", false)):
		main._dispatch_write("CMD_DRAFT_SKIP", {})
		main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	if str(main._last_snapshot.get("phase", "")) != "REWARD_PICK":
		return _fail("Expected REWARD_PICK after W1, got %s" % str(main._last_snapshot.get("phase", "")))
	main._dispatch_write("CMD_PICK_REWARD", {"offer_index": 0})
	# W2 -> Reward -> Extract to verify RUN_SUMMARY loadout receipt strip
	main._dispatch_write("CMD_START_WAVE", {})
	if bool(main._last_snapshot.get("draft_open", false)):
		main._dispatch_write("CMD_DRAFT_SKIP", {})
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	if str(main._last_snapshot.get("phase", "")) != "REWARD_PICK":
		return _fail("Expected REWARD_PICK after W2, got %s" % str(main._last_snapshot.get("phase", "")))
	main._dispatch_write("CMD_PICK_REWARD", {"offer_index": 0})
	main._dispatch_write("CMD_EXTRACT", {})
	if bool(main._last_snapshot.get("draft_open", false)):
		main._dispatch_write("CMD_DRAFT_SKIP", {})
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 500})
	await main.get_tree().process_frame
	if str(main._last_snapshot.get("phase", "")) != "RUN_SUMMARY" or not main._summary_overlay.visible:
		return _fail("Expected RUN_SUMMARY after W2 extraction, got %s" % str(main._last_snapshot.get("phase", "")))
	if not main._overlays._loadout_strip.visible or not main._overlays._loadout_lbl.text.contains("战备结算"):
		return _fail("RUN_SUMMARY missing visible 战备结算 receipt strip")
	var ls: Dictionary = main._last_snapshot.get("summary", {}).get("loadout_settlement", {})
	if int(ls.get("carried_count", 0)) != 2:
		return _fail("Expected carried_count == 2 in loadout_settlement")

	# Confirm summary -> HUB shelf_cycle=2 & PURPLE tier unlocked (highest_wave_cleared >= 2)
	main._dispatch_write("CMD_CONFIRM_SUMMARY", {})
	await main.get_tree().process_frame
	if int(main._last_snapshot["armory"]["shelf_cycle"]) != 2:
		return _fail("CMD_CONFIRM_SUMMARY must advance shelf_cycle to 2")
	if tiles[3].is_locked_slot() or tiles[4].is_locked_slot() or not tiles[5].is_locked_slot():
		return _fail("Clearing W2 must unlock PURPLE shelf slots 3-4 while keeping GOLD slot 5 locked")

	print("[SMOKE_LOADOUT PASS] 6-slot shelf (3W/2P/1G), tier lock toasts, reroll, buy/equip/insure/sell, W1 carried badges, summary receipt, PC/Portrait/Landscape zero overflow.")
	return true
