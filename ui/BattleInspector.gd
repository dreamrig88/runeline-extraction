class_name BattleInspector
extends RefCounted
## Telemetry readout and cell/bench inspector bar formatter extracted from Main.gd.

static func render_normal_telemetry(telemetry_lbl: RichTextLabel, snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var dps := float(int(snapshot.get("total_dps_milli", 0))) / 1000.0
	var sdps := float(int(snapshot.get("total_splash_dps_milli", 0))) / 1000.0
	var ref_gain := int(snapshot.get("expected_refine_gain_value", 0))
	var ins_cnt: int = (snapshot.get("insured_instance_ids", []) as Array).size()
	var vault_cap := int(snapshot.get("safe_vault_slots", 2))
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
				return

	if selected_grid_cell >= 0:
		for g in snapshot.get("grid", []):
			if int(g["cell"]) == selected_grid_cell:
				var tid := int(g["template_id"])
				var kind := str(g["kind"])
				if kind == "RELIC":
					var rdef: Dictionary = relic_map.get(tid, {})
					var st := int(g.get("refine_stacks", 0))
					var val := int((int(rdef.get("base_value", 100)) * (1000 + st * int(rdef.get("refine_bonus_per_stack_milli", 600)))) / 1000)
					if bool(g.get("cracked", false)):
						val = int(val / 2)
					var pair_b := int(rdef.get("pair_bonus_milli", 0))
					if pair_b > 0:
						var has_adj_relic := false
						var gx: int = selected_grid_cell % 8
						var gy: int = int(selected_grid_cell / 8)
						for og in snapshot.get("grid", []):
							if str(og.get("kind", "")) != "RELIC":
								continue
							var oc := int(og.get("cell", -1))
							if oc != selected_grid_cell and absi((oc % 8) - gx) + absi(int(oc / 8) - gy) == 1:
								has_adj_relic = true
								break
						if has_adj_relic:
							val = int((val * (1000 + pair_b)) / 1000)
					var insured := bool(g.get("insured", false))
					var can_ins := bool(rdef.get("insurable", true))
					var tag := "碎裂折半" if bool(g.get("cracked", false)) else ("禁保" if not can_ins else ("已保险" if insured else "未保险"))
					inspector_lbl.text = "【%s ★%d】估值 %d (%s) · %s" % [str(rdef.get("name", "奇物")), st, val, tag, str(rdef.get("desc", ""))]
					insure_btn.visible = is_prep and can_ins
					insure_btn.text = "解保" if insured else "上保险锁"
					remove_btn.visible = is_prep
				else:
					var mdef: Dictionary = module_map.get(tid, {})
					var act := "已通电" if bool(g.get("active", false)) else "未通电"
					inspector_lbl.text = "【%s】(%s) %s" % [str(mdef.get("name", "模块")), act, str(mdef.get("desc", ""))]
					remove_btn.visible = is_prep
				return

	inspector_lbl.text = "点选或拖动组件  /  悬停预览收益  /  右键卸回暂存栏" if is_prep else "阵型锁定    /    通电炮台自动交火"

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
	var nxt_m := int(snapshot.get("next_wave_multiplier_milli", 700))
	var endless := wave > int(rules.get("campaign_waves", 10))
	var wdef: Dictionary = wave_map.get(wave, {})
	var wave_name := ("无尽深渊 · 第 %d 层" % wave) if endless else str(wdef.get("name", "第 %d 波" % wave))
	var bg_theme := "vault" if endless else str(wdef.get("bg_theme", "corridor"))

	top_wave_lbl.text = (" ∞ W%d // 无尽 " % wave) if endless else (" STAGE %02d/10 · %s " % [wave, wave_name])
	top_hp_lbl.text = "城门  %d / %d" % [maxi(0, hp), max_hp]
	top_mult_lbl.text = "撤离×%.1f → 下波×%.1f" % [float(ext_m) / 1000.0, float(nxt_m) / 1000.0]

	var is_prep := (phase == "PREP")
	var bps: Array = snapshot.get("blueprints", [[], [], []])
	for s in range(3):
		var cnt: int = (bps[s] as Array).size() if s < bps.size() and bps[s] is Array else 0
		bp_save_btns[s].disabled = not is_prep
		bp_load_btns[s].disabled = (not is_prep) or (cnt == 0)
		bp_load_btns[s].text = ("用%d(%d)" % [s + 1, cnt]) if cnt > 0 else ("空%d" % (s + 1))

	start_wave_btn.disabled = not is_prep
	start_wave_btn.text = (("挑战无尽 W%d" % wave) if endless else ("DEPLOY // 第 %d 波" % wave)) if is_prep else "COMBAT // 交战中"
	speed_btn.visible = (phase == "COMBAT")

	var can_extract := is_prep and completed >= 1
	var board_val := int(snapshot.get("total_board_relic_value", 0))
	var est_payout := int((board_val * ext_m) / 1000)
	extract_btn.disabled = not can_extract
	extract_btn.text = ("安全撤离\n+%d 灵髓" % est_payout) if can_extract else "过 W1 解锁撤离"
	return {"wave": wave, "hp": hp, "max_hp": max_hp, "wave_name": wave_name, "bg_theme": bg_theme, "is_prep": is_prep}
