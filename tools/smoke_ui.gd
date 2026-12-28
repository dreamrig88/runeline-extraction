extends SceneTree
## M1-1 无头 UI 冒烟安全网（Antigravity 独占区 tools/）
## 验证 Main.tscn 实例化、封面预览、主页四大弹窗、开局布阵、交火、奖励与撤离结算零报错。

const SAVE_PATH := "user://save_v1.json"
const SAVE_BAK_PATH := "user://save_v1.bak.json"
const PREFS_PATH := "user://ui_prefs.json"

func _initialize() -> void:
	_run_smoke.call_deferred()

func _backup_file(path: String) -> Dictionary:
	var existed := FileAccess.file_exists(path)
	var content := FileAccess.get_file_as_string(path) if existed else ""
	if existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return {"existed": existed, "content": content}

func _restore_file(path: String, state: Dictionary) -> void:
	if bool(state.get("existed", false)):
		var wf := FileAccess.open(path, FileAccess.WRITE)
		if wf != null:
			wf.store_string(str(state.get("content", "")))
			wf.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _assert_ok(cond: bool, msg: String) -> bool:
	if not cond:
		printerr("[SMOKE_UI FAIL] " + msg)
		return false
	return true

func _run_smoke() -> void:
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()

	var save_bak := _backup_file(SAVE_PATH)
	var rolling_bak := _backup_file(SAVE_BAK_PATH)
	var prefs_bak := _backup_file(PREFS_PATH)

	var ok := await _exercise_ui()

	_restore_file(SAVE_PATH, save_bak)
	_restore_file(SAVE_BAK_PATH, rolling_bak)
	_restore_file(PREFS_PATH, prefs_bak)

	if not ok:
		quit(1)
		return
	print("[SMOKE_UI PASS] Main.tscn, Title/Home/Modals, Prep, Combat, Reward, Summary verified.")
	quit(0)

func _exercise_ui() -> bool:
	var audio := root.get_node("AudioManager")
	var packed: PackedScene = load("res://scenes/Main.tscn")
	if not _assert_ok(packed != null, "Failed to load res://scenes/Main.tscn"):
		return false

	var main: Control = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# 1. Core initialization & loaded presentation resources
	if not _assert_ok(main._sim != null, "SimWorld not initialized"):
		return false
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "HUB", "Expected initial HUB phase"):
		return false
	if not _assert_ok(main._hub_view != null and main._hub_view.visible, "Expected HomeScreen visible in HUB"):
		return false
	if not _assert_ok(main._hub_cover_tex != null and main._hub_cover_tex.texture != null, "HUB cover texture missing"):
		return false
	if not _assert_ok(main._hub_view._status.text.ends_with("v" + main._last_snapshot.contract_version), "Home build tag differs from contract"):
		return false
	if not _assert_ok(main._hub_view.stage != null and main._hub_view.stage.get_layer_textures().size() == 4, "HomeParallaxStage 4 layers missing"):
		return false
	if not _assert_ok(main._transition != null, "TransitionDirector missing"):
		return false
	if not _assert_ok(main._tutorial_ctrl != null and main._overlays != null and main._bench_tray != null and main._hub != null, "M1 extracted controllers missing"):
		return false
	if not _assert_ok(main._combat_stage._vfx != null and main._grid_board._juice != null, "CombatVfxSystem or GridJuiceLayer missing"):
		return false
	if not _assert_ok(main._combat_stage._bg_textures.size() == 3, "Expected 3 combat stage biome textures"):
		return false
	var gate_size := Vector2(750, 535)
	var gate_view: GDScript = load("res://ui/FortressGateCView.gd")
	var top: Vector2 = gate_view.tip(gate_size, 0, 0, 1, 0)
	var other: Vector2 = gate_view.tip(gate_size, 0, 0, 1, 1)
	if not _assert_ok(top.is_equal_approx(Vector2(201, 170.1)) and other.is_equal_approx(Vector2(201, 183)), "Gate C twin bores / recoil"):
		return false
	for spec in main._data.waves.enemies:
		var texture: Texture2D = main._combat_stage._enemy_textures[int(spec.id)]
		if not _assert_ok(texture.resource_path.begins_with("res://assets/art/combat/"), "Missing combat PNG"):
			return false
	if not _assert_ok(main._grid_board._icons.size() >= 24, "Expected >= 24 3D PNG icons loaded"):
		return false

	# 2. Title Intro deterministic preview beats + headless dismiss
	if not _assert_ok(main._title_intro != null, "TitleIntroOverlay missing"):
		return false
	for beat in [0.0, 0.28, 0.62, 1.0, 1.38, 1.72, 2.0]:
		main._title_intro.set_preview_state(float(beat))
		await process_frame
		var expected := "title" if main._title_intro.blocks_home() else "home"
		if not _assert_ok(audio._bgm_mode == expected, "Unexpected BGM at title beat %s" % beat):
			return false
	if not _assert_ok(not main._title_intro.visible, "TitleIntroOverlay should hide at progress 2.0"):
		return false

	# 3. Home modals open/close & back-action dismissal
	var growth := main._hub._expanded as Array
	if not _assert_ok(growth.size() == 15 and growth.has(9) and growth.has(29) and main._hub._current.size() == 9, "Workshop upgrade map should mark first expansion cells"):
		return false
	main._workshop_overlay.present()
	await process_frame
	if not _assert_ok(main._workshop_overlay.visible, "Workshop modal failed to open"):
		return false
	main._on_android_back()
	await process_frame
	if not _assert_ok(not main._workshop_overlay.visible, "Workshop modal failed to close via back"):
		return false

	main._archive_overlay.inspect(main._last_snapshot)
	await process_frame
	if not _assert_ok(main._archive_overlay.visible, "Archive modal failed to open"):
		return false
	main._on_android_back()
	await process_frame
	if not _assert_ok(not main._archive_overlay.visible, "Archive modal failed to close via back"):
		return false

	main._settings_overlay.present()
	await process_frame
	if not _assert_ok(audio._bgm_mode == "home", "Home modals should keep home music"):
		return false
	if not _assert_ok(main._settings_overlay.visible, "Settings modal failed to open"):
		return false
	main._on_android_back()
	await process_frame
	if not _assert_ok(not main._settings_overlay.visible, "Settings modal failed to close via back"):
		return false

	var td: GDScript = load("res://ui/TransitionDirector.gd")
	td.set_modal_open(main._help_overlay, true)
	await process_frame
	if not _assert_ok(td.is_modal_open(main._help_overlay), "Help overlay failed to open"):
		return false
	main._on_android_back()
	await process_frame
	if not _assert_ok(not main._help_overlay.visible, "Help overlay failed to close via back"):
		return false

	# 4. Meta upgrade + start run into PREP
	main._sim.currency_essence = 800
	main._last_snapshot = main._sim.get_snapshot()
	main._refresh_all_views()
	main._dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500001})
	main._dispatch_write("CMD_BUY_META_UPGRADE", {"upgrade_id": 500002})
	if not _assert_ok((main._last_snapshot.get("unlocked_cells", []) as Array).size() == 15, "Grid Lv.1 expected 15 cells"):
		return false

	main._on_start_run_pressed()
	await process_frame
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "PREP", "Expected PREP after start run"):
		return false
	if not _assert_ok(main._battle_view.visible and not main._hub_view.visible, "Battle view should be visible in PREP"):
		return false
	if not _assert_ok(audio._bgm_mode == "battle", "PREP should start battle music"):
		return false
	for p in [0.0, 0.22, 0.45, 0.72, 1.0]:
		main._transition.set_preview_portal(float(p), 0)
		await process_frame
		if is_equal_approx(float(p), 0.45):
			if not _assert_ok(main._transition.portal_radius > 0.2, "Portal AnimationPlayer track failed to expand at p=0.45"):
				return false
	for p in [0.0, 0.55, 1.0]:
		main._transition.set_preview_portal(float(p), 1)
		await process_frame
	if not _assert_ok(not main._transition.visible, "TransitionDirector should hide at portal progress 1.0"):
		return false

	if not await load("res://tools/smoke_touch.gd").new().exercise(main):
		return false

	# 5. Blueprint save/apply + GridJuiceLayer headless safety + CombatVfxSystem shake stability + W1/W2 -> REWARD -> EXTRACT -> COMBAT -> HUB
	main._grid_board._juice.trigger_snap(19)
	main._grid_board._juice.trigger_invalid(10)
	if not _assert_ok(main._grid_board._juice._pulses.is_empty() and main._grid_board._juice._waves.is_empty(), "GridJuiceLayer must not accumulate FX in headless mode"):
		return false
	main._combat_stage._vfx.add_kick(Vector2(82.0, 16.0), 6.5, 0.26)
	var shake_sample: Vector2 = main._combat_stage._vfx.step_shake(0.5)
	if not _assert_ok(shake_sample.is_finite() and shake_sample.length() <= 9.01, "CombatVfxSystem shake spring diverged on large delta"):
		return false
	main._dispatch_write("CMD_SAVE_BLUEPRINT", {"slot": 0})
	main._dispatch_write("CMD_APPLY_BLUEPRINT", {"slot": 0})
	if not await load("res://tools/smoke_builds.gd").new().exercise(main):
		return false
	if not _assert_ok(not bool(main._last_snapshot.get("cards_unlocked", true)) and not main._directives.visible, "W1 first run must keep cards locked"):
		return false
	if not _assert_ok(audio._bgm_mode == "battle", "COMBAT should keep battle music"):
		return false
	var ticks := 0
	while str(main._last_snapshot.get("phase", "")) == "COMBAT" and ticks < 1200:
		main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1})
		ticks += 1
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "REWARD_PICK", "Expected REWARD_PICK after W1"):
		return false
	if not _assert_ok(main._reward_overlay.visible, "Reward overlay should be visible in REWARD_PICK"):
		return false
	if not _assert_ok(audio._bgm_mode == "battle", "Reward should keep battle music"):
		return false
	if not await _exercise_reward(main):
		return false
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "PREP" and not main._reward_overlay.visible, "Expected return to PREP after picking reward"):
		return false

	# Freeze the host clock while issuing deterministic ticks through the real UI.
	main.set_process(false)
	var probe := load("res://tools/smoke_touch.gd").new() as RefCounted
	if not await probe.defend_return(main, false):
		return false
	await process_frame
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "RUN_SUMMARY" and main._summary_overlay.visible, "Summary overlay should be visible in RUN_SUMMARY"):
		return false
	var report: Label = main._overlays._diagnosis.get_child(0).get_node("Lines")
	if not _assert_ok(report.text.contains("空仓撤离"), "Missing empty cargo diagnosis"):
		return false
	if not _assert_ok(audio._bgm_mode == "battle", "Summary should keep battle music"):
		return false

	main._dispatch_write("CMD_CONFIRM_SUMMARY", {})
	await process_frame
	if not _assert_ok(str(main._last_snapshot.get("phase", "")) == "HUB" and main._hub_view.visible, "Expected return to HUB after summary confirm"):
		return false
	if not _assert_ok(audio._bgm_mode == "home", "HUB should restore home music"):
		return false

	main._dispatch_write("CMD_START_RUN", {"run_seed": 2026121301})
	main.size = Vector2(540, 960)
	main._responsive.apply({"portrait": true}, main.size)
	main._start_wave_btn.pressed.emit()
	main._dispatch_write("CMD_STEP_TICKS", {"ticks": 1200})
	main._dispatch_write("CMD_PICK_REWARD", {"offer_index": 0})
	main._dispatch_write("CMD_PLACE_ITEM", {"instance_id": 11, "target_cell": 26})
	if not await probe.defend_return(main, true):
		return false
	if not _assert_ok(main._last_snapshot.summary.relics_secured == [11], "Portrait cargo receipt"):
		return false

	if not await load("res://tools/smoke_cards.gd").new().exercise(main):
		return false
	if not await load("res://tools/smoke_loadout.gd").new().exercise(main):
		return false

	main.queue_free()
	await process_frame
	return true


func _exercise_reward(main: Control) -> bool:
	var rv: ColorRect = main._overlays.reward_view
	if not _assert_ok(rv != null and rv.is_modal_active(), "ArsenalRequisitionOverlay must be active in REWARD_PICK"):
		return false
	var cards: Array = rv.get_cards()
	if not _assert_ok(cards.size() == 3, "Expected 3 WeaponOfferCards"):
		return false
	var has_dps_hint := false
	for wc in cards:
		if not _assert_ok(wc.visible and wc.get_weapon_texture() != null and wc.get_diagram() != null and not wc.get_stat_text().is_empty(), "WeaponOfferCard missing 3D render/diagram/stats"):
			return false
		if wc.get_recommendation_text().contains("DPS") or wc.get_recommendation_text().contains("精炼") or wc.get_recommendation_text().contains("暂存") or wc.get_recommendation_text().contains("群伤"):
			has_dps_hint = true
	if not _assert_ok(has_dps_hint, "WeaponOfferCards missing forecast recommendation text"):
		return false
	var dropped: Array = rv.get_dropped_relics()
	if not _assert_ok(not dropped.is_empty() and rv.get_relic_texture(int(dropped[0])) != null, "Expected 3D Blender relic drop texture in top banner"):
		return false
	for cfg in [[Vector2(1280, 720), {"portrait": false}, "REW_PC"], [Vector2(540, 1168), {"top": 62, "bottom": 42, "portrait": true}, "REW_P540"],
			[Vector2(390, 844), {"portrait": true}, "REW_P390"], [Vector2(844, 390), {"portrait": false}, "REW_L844"]]:
		main.size = cfg[0]; main._responsive.apply(cfg[1], cfg[0]); await process_frame
		var lay: Dictionary = rv.get_layout(); var bounds := Rect2(Vector2.ZERO, cfg[0])
		var boxes: Array[Rect2] = [lay["hdr_rect"], lay["foot_rect"]]
		for sr in lay["slots"]:
			boxes.append(sr)
		for i in boxes.size():
			if not _assert_ok(bounds.encloses(boxes[i]), "%s clipped %s in %s" % [cfg[2], boxes[i], bounds]):
				return false
			for j in range(i + 1, boxes.size()):
				if not _assert_ok(not boxes[i].intersects(boxes[j]), "%s overlap %s vs %s" % [cfg[2], boxes[i], boxes[j]]):
					return false
		for wc in cards:
			var dg: Control = wc.get_diagram()
			if not _assert_ok(Rect2(Vector2.ZERO, wc.size).encloses(dg.get_rect()), "%s RewardDiagram overflows card %s vs %s" % [cfg[2], dg.get_rect(), wc.size]):
				return false
	if not _assert_ok(rv._vfx_front.z_index >= 10, "VfxFront/tooltip layer must float above WeaponOfferCards"):
		return false
	main.size = Vector2(1280, 720); main._responsive.apply({"portrait": false}, main.size); await process_frame
	var seq_before := int(main._sim.last_seq)
	rv.pick_offer(0)
	await process_frame
	if not _assert_ok(int(main._sim.last_seq) == seq_before + 1 and str(main._last_snapshot.get("phase", "")) == "PREP", "WeaponOfferCard claim must dispatch CMD_PICK_REWARD"):
		return false
	print("[SMOKE_REWARD PASS] 3 WeaponOfferCards, 3D relics, RewardDiagram+DPS hint, claim CMD_PICK_REWARD, PC/Portrait/Landscape zero overflow.")
	return true
