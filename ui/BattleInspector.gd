class_name BattleInspector
extends RefCounted
## Telemetry readout and cell/bench inspector bar formatter extracted from Main.gd.

const Guide := preload("res://ui/BuildGuide.gd")

static func render_normal_telemetry(telemetry_lbl: RichTextLabel, snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var dps := float(int(snapshot.get("total_dps_milli", 0))) / 1000.0
	var sdps := float(int(snapshot.get("total_splash_dps_milli", 0))) / 1000.0
	var ref_gain := int(snapshot.get("expected_refine_gain_value", 0))
	var ins_cnt: int = (snapshot.get("insured_instance_ids", []) as Array).size()
	var vault_cap := int(snapshot.get("safe_vault_slots", 2))
	if snapshot.get("extraction_active", false):
		telemetry_lbl.text = "[color=#0d0f14]基础 DPS %.1f[/color]   |   [color=#7d6822]负重 %d 件   /   保险 %d/%d[/color]" % [
			dps, snapshot.extraction_load, ins_cnt, vault_cap]
		return
	telemetry_lbl.text = (
		"[color=#0d0f14]DPS %.1f[/color] [color=#1430ff](溅射 %.1f)[/color]  |  "
		+ "[color=#147a6a]下波精炼 +%d[/color]  |  [color=#7d6822]保险 %d/%d[/color]"
	) % [dps, sdps, ref_gain, ins_cnt, vault_cap]

static func render_preview_telemetry(
		telemetry_lbl: RichTextLabel, grid_board: RuneGridBoard,
		snapshot: Dictionary, p: Dictionary) -> void:
	if not bool(p.get("valid", false)):
		grid_board.set_preview_links([])
		render_normal_telemetry(telemetry_lbl, snapshot)
		return
	var cur_d := float(int(p.get("current_dps_milli", 0))) / 1000.0
	var pre_d := float(int(p.get("preview_dps_milli", 0))) / 1000.0
	var del_d := float(int(p.get("delta_dps_milli", 0))) / 1000.0
	var cur_r := int(p.get("current_refine_gain", 0))
	var pre_r := int(p.get("preview_refine_gain", 0))
	var del_r := int(p.get("delta_refine_gain", 0))

	var d_col := "#1430ff" if del_d >= 0.0 else "#d12638"
	var d_sym := "▲" if del_d > 0.0 else ("▼" if del_d < 0.0 else "—")
	var r_col := "#147a6a" if del_r >= 0 else "#d12638"
	var r_sym := "▲" if del_r > 0 else ("▼" if del_r < 0 else "—")

	telemetry_lbl.text = (
		"[color=#1430ff]PREVIEW[/color] [color=#0d0f14]DPS %.1f→%.1f[/color] [color=%s](%+.1f%s)[/color]  |  "
		+ "[color=#0d0f14]精炼 +%d→+%d[/color] [color=%s](%+d%s)[/color]"
	) % [cur_d, pre_d, d_col, del_d, d_sym, cur_r, pre_r, r_col, del_r, r_sym]
	grid_board.set_preview_links(p.get("preview_links", []))

static func refresh_inspector(
		inspector_lbl: Label, insure_btn: Button, remove_btn: Button,
		snapshot: Dictionary, selected_bench_id: int, selected_grid_cell: int,
		module_map: Dictionary, relic_map: Dictionary) -> void:
	var is_prep := (str(snapshot.get("phase", "")) == "PREP")
	var forecast: Dictionary = snapshot.get("forecast", {})
	inspector_lbl.add_theme_color_override("font_color", ThemeFactory.COL_INK_SOFT)
	insure_btn.visible = false
	remove_btn.visible = false

	if selected_bench_id > 0:
		for b in snapshot.get("bench", []):
			if int(b["instance_id"]) == selected_bench_id:
				var tid := int(b["template_id"])
				var kind := str(b["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = relic_map.get(tid, {})
					var st := int(b.get("refine_stacks", 0))
					var crack_tag := " [碎裂·折半]" if bool(b.get("cracked", false)) else ""
					inspector_lbl.text = "暂存【%s ★%d】%s · %s" % [str(rdef.get("name", "奇物")), st, crack_tag, str(rdef.get("desc", ""))]
				else:
					var mdef: Dictionary = module_map.get(tid, {})
					inspector_lbl.text = "暂存【%s】· %s" % [str(mdef.get("name", "模块")), str(mdef.get("desc", ""))]
				var hint: Dictionary = forecast.get("bench", {}).get(selected_bench_id, {})
				if not hint.is_empty():
					inspector_lbl.text = "%s  /  %s\n%s" % [Guide.path(tid), Guide.preview(hint), inspector_lbl.text]
				return

	if selected_grid_cell >= 0:
		for g in snapshot.get("grid", []):
			if int(g["cell"]) == selected_grid_cell:
				var tid := int(g["template_id"])
				var kind := str(g["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = relic_map.get(tid, {})
					var st := int(g.get("refine_stacks", 0))
					var val := int(forecast.get("secured", {}).get(selected_grid_cell, 0))
					var insured := bool(g.get("insured", false))
					var can_ins := bool(rdef.get("insurable", true))
					var tag := "碎裂折半" if bool(g.get("cracked", false)) else ("禁保" if not can_ins else ("已保险" if insured else "未保险"))
					inspector_lbl.text = "【%s ★%d】护航 %d 波 · %s\n归航估值 +%d   %s" % [rdef.name, st, g.escort_waves, tag, val, "未护航按原值" if g.escort_waves == 0 else "已享护航倍率"]
					insure_btn.visible = is_prep and can_ins
					insure_btn.text = "解保" if insured else "上保险锁"
					remove_btn.visible = is_prep
				else:
					var mdef: Dictionary = module_map.get(tid, {})
					var incoming := 0
					for link in snapshot.links:
						if link.to_cell == selected_grid_cell:
							incoming += 1
					var act := "已通电" if bool(g.get("active", false)) else "未通电"
					if incoming > 0:
						act = "%s · %d 路连携" % [Guide.path(tid), incoming]
					inspector_lbl.text = "【%s】(%s) %s" % [str(mdef.get("name", "模块")), act, str(mdef.get("desc", ""))]
					remove_btn.visible = is_prep
				return

	var paths := Guide.active(snapshot)
	var build := "  +  ".join(paths) if not paths.is_empty() else "未通电 · 请连接产源、催化与炮台"
	if snapshot.phase == "COMBAT":
		var hint := "轻点任一通电格，强化同一路炮台。等热量下降后再按。"
		if snapshot.overload_offline_cell >= 0:
			hint = "模块过热离线，本波结束后自动恢复。"
			inspector_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)
		elif snapshot.total_dps_milli == 0:
			hint = "过载需要通电炮台。备战时检查产源与催化器。"
		elif snapshot.overload_risky and snapshot.overload_charges > 0:
			hint = "热量过高，等警告消失再按。熔断会让一件模块本波离线。"
			inspector_lbl.add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON)
		elif snapshot.overload_ticks_left > 0:
			hint = "白金支路已强化   /   冷却剩余 %.1fs" % (snapshot.overload_cooldown_left * 0.05) if snapshot.overload_charges > 0 else "白金支路已强化   /   最后一次过载"
		elif snapshot.overload_charges == 0:
			hint = "本场过载次数用尽。下次交战时重新充能。"
		inspector_lbl.text = "%s\n%s" % [build, hint]
		return
	if not is_prep:
		inspector_lbl.text = "阵型锁定    /    " + build
		return
	var tip := "点选或拖动组件　·　金标推荐　·　暂存栏可横滑"
	var info := "点选已放组件查看连携或收回"
	if snapshot.completed_waves > 0:
		var values: Dictionary = forecast.get("values", {})
		var count := values.size()
		var covered: int = snapshot.insured_instance_ids.size()
		var exposed := count - covered
		info = "阵内 %d 件　·　已保 %d　·　未保 %d" % [count, covered, exposed]
		if count == 0:
			info = "尚未携带奇物　·　从暂存栏拖入阵眼才能带出"
		elif snapshot.extract_available:
			tip = "现在归航预计 +%d　/　失守保底 +%d" % [forecast.extract, forecast.vault]
		if exposed > 0 or count == 0:
			inspector_lbl.add_theme_color_override("font_color", ThemeFactory.COL_OCHRE)
	inspector_lbl.text = "%s\n%s\n%s" % [build, info, tip]


static func refresh_battle_header(
		top_wave_lbl: Label, top_hp_lbl: Label, top_mult_lbl: Label,
		start_wave_btn: Button, speed_btn: Button, extract_btn: Button,
		bp_save_btns: Array[Button], bp_load_btns: Array[Button],
		snapshot: Dictionary, wave_map: Dictionary, rules: Dictionary) -> Dictionary:
	var phase := str(snapshot.get("phase", "PREP"))
	var wave := int(snapshot.get("wave", 1))
	var completed := int(snapshot.get("completed_waves", 0))
	var hp := int(snapshot.get("wall_hp", 100))
	var max_hp := int(snapshot.get("wall_max_hp", 100))
	var ext_m := int(snapshot.get("extract_multiplier_milli", 0))
	var nxt_m := int(snapshot.get("next_wave_multiplier_milli", 1000))
	var endless := wave > int(rules.get("campaign_waves", 10))
	var wdef: Dictionary = wave_map.get(wave, {})
	var wave_name := ("无尽深渊 · 第 %d 层" % wave) if endless else str(wdef.get("name", "第 %d 波" % wave))
	var bg_theme := "vault" if endless else str(wdef.get("bg_theme", "corridor"))

	top_wave_lbl.text = (" ∞ W%d // 无尽 " % wave) if endless else (" STAGE %02d/10 · %s " % [wave, wave_name])
	top_hp_lbl.text = "城门  %d / %d" % [maxi(0, hp), max_hp]
	var finale: bool = snapshot.extraction_active
	top_mult_lbl.text = "首个信标 W%d" % snapshot.next_extract_wave if completed == 0 else "护航×%.1f → 下波×%.1f" % [ext_m * 0.001, nxt_m * 0.001]
	if finale:
		top_mult_lbl.text = "护航倍率 ×%.1f" % (ext_m * 0.001)

	var is_prep := (phase == "PREP")
	var bps: Array = snapshot.get("blueprints", [[], [], []])
	for s in range(3):
		var cnt: int = (bps[s] as Array).size() if s < bps.size() and bps[s] is Array else 0
		bp_save_btns[s].disabled = not is_prep
		bp_load_btns[s].disabled = (not is_prep) or (cnt == 0)
		bp_load_btns[s].text = ("用%d(%d)" % [s + 1, cnt]) if cnt > 0 else ("空%d" % (s + 1))

	start_wave_btn.disabled = not is_prep
	start_wave_btn.text = (("挑战无尽 W%d" % wave) if endless else ("开始第 %d 波" % wave)) if is_prep else "COMBAT // 交战中"
	speed_btn.visible = phase == "COMBAT" and not finale
	var can_extract: bool = is_prep and snapshot.extract_available
	var forecast: Dictionary = snapshot.get("forecast", {})
	extract_btn.disabled = not can_extract
	extract_btn.text = "撤离信标未开\n过 W%d 开启归航" % snapshot.next_extract_wave
	extract_btn.tooltip_text = ""
	start_wave_btn.tooltip_text = ""
	start_wave_btn.add_theme_font_size_override("font_size", 14 if completed > 0 else 17)
	if finale:
		extract_btn.text = "归航已启动\n负重 %d 件奇物" % snapshot.extraction_load
		start_wave_btn.text = "坚守城门  //  归航中"
	elif phase == "COMBAT":
		extract_btn.text = "交战中 · 撤离锁定"
	elif is_prep and completed > 0:
		var count: int = forecast.values.size()
		var current: int = forecast.extract
		var next: int = forecast.next
		var rescue: int = forecast.vault
		if can_extract:
			var duration: int = rules.extraction_duration_ticks / rules.tick_hz
			extract_btn.text = "启动归航 · 守 %d 秒\n携带 %d 件  /  预计 +%d\n负重越大，追兵越快" % [duration, count, current]
			extract_btn.tooltip_text = "归航携带 %d 件奇物。负重会加速追兵，务必保留火力。\n未护航按原值，归航战不计护航波次。" % count
		var window: int = snapshot.next_extract_wave
		var route := "再守 %d 波 · 过 W%d 可归航" % [window - completed, window]
		start_wave_btn.text = "深潜 W%d · 账面 +%d\n%s\n增收 %+d  /  保底 +%d" % [wave, next, route, forecast.delta, rescue]
		start_wave_btn.tooltip_text = "按当前阵型无损过关并完成精炼估算，不含新掉落。\n下个信标在 W%d 后。失守仅保上锁奇物，按撤离估值六成赔付，最高为基础估值，易碎品先折半。" % snapshot.next_extract_wave
	return {"wave": wave, "hp": hp, "max_hp": max_hp, "wave_name": wave_name, "bg_theme": bg_theme, "is_prep": is_prep}
