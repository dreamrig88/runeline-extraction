extends RefCounted
## The last board may have been dismantled for extraction. Use damage actually
## dealt throughout the run to name the leading build, even after a reload.

const Guide := preload("res://ui/BuildGuide.gd")
const GOLD := Color("d4a853")
const RED := Color("d92b3a")

static func _dominant(damage: Dictionary) -> String:
	var totals := {}
	for id in damage:
		var path := Guide.path(int(id))
		totals[path] = totals.get(path, 0) + int(damage[id])
	var best := ""
	for path in Guide.PATHS:
		if totals.get(path, 0) > totals.get(best, 0):
			best = path
	return best


static func _top_damage_line(damage: Dictionary, modules: Dictionary) -> String:
	if damage.is_empty():
		return ""
	var entries: Array = []
	var total := 0
	for id in damage:
		var dmg := int(damage[id])
		if dmg <= 0:
			continue
		total += dmg
		entries.append({"id": int(id), "dmg": dmg})
	if entries.is_empty() or total <= 0:
		return ""
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["dmg"]) > int(b["dmg"]))
	var parts := PackedStringArray()
	for entry in entries.slice(0, 3):
		var mid := int(entry["id"])
		var mname := str((modules.get(mid, {}) as Dictionary).get("name", "#%d" % mid))
		var dmg := int(entry["dmg"])
		parts.append("%s %d (%d%%)" % [mname, dmg, roundi(100.0 * dmg / total)])
	return "输出前三 · " + "  ·  ".join(parts)


static func _relic_warnings(grid: Array, relics: Dictionary) -> PackedStringArray:
	var warns := PackedStringArray()
	var cracked := 0
	var blood := 0
	var bell := 0
	var uninsurable := 0
	for item in grid:
		if not (item is Dictionary) or str(item.get("kind", "")) != "RELIC":
			continue
		var rdef: Dictionary = relics.get(int(item.get("template_id", 0)), {})
		if bool(item.get("cracked", false)) and bool(rdef.get("fragile", false)):
			cracked += 1
		if int(rdef.get("neighbor_turret_dmg_penalty_milli", 0)) > 0:
			blood += 1
		if int(rdef.get("enemy_hp_bonus_milli", 0)) > 0:
			bell += 1
		if not bool(rdef.get("insurable", true)):
			uninsurable += 1
	if cracked > 0:
		warns.append("碎裂易碎×%d(估值折半)" % cracked)
	if blood > 0:
		warns.append("血玉×%d(邻格炮台降伤)" % blood)
	if bell > 0:
		warns.append("铜铃×%d(敌血提升)" % bell)
	if uninsurable > 0:
		warns.append("禁保奇物×%d(失守必丢)" % uninsurable)
	return warns


static func _essence_math_line(result: Dictionary, failed: bool) -> String:
	var payouts: Array = result.get("payouts", []) as Array
	var ls: Dictionary = result.get("loadout_settlement", {}) as Dictionary
	var loadout_delta := int(ls.get("net_essence_delta", 0))
	var actual := int(result.get("earned_currency", 0))
	var campaign: Variant = result.get("campaign_result", {})
	var first := int(campaign.get("first_clear_essence", 0)) if campaign is Dictionary else 0
	if payouts.is_empty() and loadout_delta == 0 and first == 0:
		return ""
	# Use the issued receipt (including per-item rounding), not the forecast.
	# On defeat compare insured recovery with the original appraised value.
	var expected := first + loadout_delta
	for item in payouts:
		if item is Dictionary:
			expected += int(item.get("base" if failed else "amount", 0))
	var notes := PackedStringArray()
	if first > 0:
		notes.append("首通 +%d" % first)
	if loadout_delta != 0:
		notes.append("战备净额 %+d" % loadout_delta)
	var note := "（含%s）" % "，".join(notes) if not notes.is_empty() else ""
	return "灵髓核算 · 应得 %d / 实得 %d / 差额 %+d%s" % [expected, actual, actual - expected, note]


static func describe(result: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var combat: Dictionary = result.get("combat", {}) as Dictionary
	var grid: Array = snapshot.get("grid", []) as Array
	var damage: Dictionary = combat.get("damage_by_module", {}) as Dictionary
	var failed := str(result.get("outcome", "")) == "FAILED_VAULT_ONLY"
	var unpowered := 0
	for item in grid:
		if item is Dictionary and str(item.get("kind", "")) == "MODULE" and not bool(item.get("active", false)):
			if int((modules.get(int(item.get("template_id", 0)), {}) as Dictionary).get("dag_tier", 0)) == 2:
				unpowered += 1

	if failed:
		if bool(combat.get("extraction", false)):
			var rem_ticks := int(combat.get("extraction_remaining_ticks", snapshot.get("extraction_remaining_ticks", -1)))
			var rem_txt := ("（距归航还差 %.1f 秒）" % (float(rem_ticks) / 20.0)) if rem_ticks > 0 else ""
			if int(snapshot.get("total_dps_milli", 0)) == 0:
				lines.append("归航失守%s · 没有通电炮台。下次保留产源、催化器和炮台，再装奇物。" % rem_txt)
			elif int(snapshot.get("extraction_load", 0)) > 0:
				lines.append("归航失守%s · 减少负重可减缓追兵。留一次过载应对最后 5 秒。" % rem_txt)
			else:
				lines.append("归航失守%s · 启动归航前补足火力，留一次过载应对最后 5 秒。" % rem_txt)
		if unpowered > 0:
			lines.append("供电断链 · %d 座炮台未接入灵石炉供能。检查催化器。" % unpowered)
		var b_def := int(combat.get("breach_defense", 0))
		var b_hp := int(combat.get("breach_max_hp", 0))
		if b_def >= 55 or b_hp >= 1500:
			lines.append("破甲 / 火力缺口 · 漏怪最高防御 %d，最高生命 %d。用破甲蚀刻仪或双催化夹击主炮。" % [b_def, b_hp])
		elif b_def > 0 or b_hp > 0:
			lines.append("破城威胁 · 漏怪最高防御 %d，最高生命 %d。" % [b_def, b_hp])
		var unused_ov := int(snapshot.get("overload_charges_left", combat.get("overload_charges_left", -1)))
		var unused_cards := (snapshot.get("cards_hand", []) as Array).size()
		if unused_ov > 0 or unused_cards > 0:
			var res_parts := PackedStringArray()
			if unused_ov > 0:
				res_parts.append("过载×%d" % unused_ov)
			if unused_cards > 0:
				res_parts.append("手牌×%d" % unused_cards)
			lines.append("未用资源 · %s 尚未释放，危急时优先打出控场或爆发。" % " / ".join(res_parts))
		if lines.is_empty():
			lines.append("防线告急 · 把群攻炮台接入疾风调谐器，优先清理冲到城门前的敌群。")
		var lost_arr: Array = result.get("relics_lost", []) as Array
		var lost := lost_arr.size()
		var stored := 0
		for item in (snapshot.get("bench", []) as Array):
			if item is Dictionary and str(item.get("kind", "")) == "RELIC" and item.get("instance_id") in lost_arr:
				stored += 1
		var exposed := maxi(0, lost - stored)
		lines.append("共损失 %d 件 · 阵内未保 %d 件 / 暂存未带出 %d 件" % [lost, exposed, stored])
		var excluded := 0
		for item in grid:
			if item is Dictionary and str(item.get("kind", "")) == "RELIC" and item.get("instance_id") in lost_arr:
				if not bool((relics.get(int(item.get("template_id", 0)), {}) as Dictionary).get("insurable", true)):
					excluded += 1
		if excluded > 0:
			lines.append("阵内有 %d 件奇物不可投保，带上后优先在信标处归航。" % excluded)
		if exposed > excluded:
			lines.append("下次出战前，优先给可投保的高价奇物上保险。")
	else:
		var best := {}
		var bonus := 0
		var payouts: Array = result.get("payouts", []) as Array
		for item in payouts:
			if not (item is Dictionary):
				continue
			if int(item.get("escort_waves", 0)) > 0:
				bonus += int(item.get("amount", 0)) - int(item.get("base", 0))
				if int(item.get("amount", 0)) > int(best.get("amount", 0)):
					best = item
		var lead := _dominant(damage)
		if not lead.is_empty():
			lines.append("主导流派 · %s" % lead)
		if bool(result.get("legacy_receipt", false)):
			lines.append("已保留旧版结算金额。下次出发，奇物随阵获胜即可享受护航倍率。")
		elif not best.is_empty():
			var bname := str((relics.get(int(best.get("template_id", 0)), {}) as Dictionary).get("name", "奇物"))
			lines.append("头号藏品 · %s   /   护航 %d 波   /   +%d 灵髓" % [bname, int(best.get("escort_waves", 0)), int(best.get("amount", 0))])
			lines.append("护航增收 · 本局比基础估值多带出 %d 灵髓。" % bonus)
		elif payouts.is_empty():
			lines.append("空仓撤离 · 奇物留在暂存栏无法带出。下次撤离前先放入阵眼。")
		else:
			lines.append("原值带出 · 奇物尚未护航。下次带着它守住一波，就能拿到当期倍率。")

	var top_dmg := _top_damage_line(damage, modules)
	if not top_dmg.is_empty():
		lines.append(top_dmg)
	var warns := _relic_warnings(grid, relics)
	if not warns.is_empty():
		lines.append("负面警示 · " + " · ".join(warns))
	var math_line := _essence_math_line(result, failed)
	if not math_line.is_empty():
		lines.append(math_line)
	return lines


static func card() -> PanelContainer:
	var panel := PanelContainer.new()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	for key in ["Title", "Lines"]:
		var label := Label.new()
		label.name = key
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 15 if key == "Title" else 13)
		label.add_theme_color_override("font_color", Color("f4f1ea"))
		label.add_theme_constant_override("line_spacing", 4)
		column.add_child(label)
	return panel


static func render(panel: PanelContainer, result: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary) -> void:
	var failed := str(result.get("outcome", "")) == "FAILED_VAULT_ONLY"
	var accent := RED if failed else GOLD
	panel.add_theme_stylebox_override("panel", TechChrome.make_chamfer("dark", 8.0, Vector2(14, 12), accent))
	var column := panel.get_child(0)
	column.get_node("Title").add_theme_color_override("font_color", Color("ff808c") if failed else Color("fff1be"))
	column.get_node("Title").text = "战局复盘    /    " + ("防线诊断" if failed else "护航档案")
	column.get_node("Lines").text = "\n".join(describe(result, snapshot, modules, relics))
