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
		totals[path] = totals.get(path, 0) + damage[id]
	var best := ""
	for path in Guide.PATHS:
		if totals.get(path, 0) > totals.get(best, 0):
			best = path
	return best


static func describe(result: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var combat: Dictionary = result.combat
	var unpowered := 0
	for item in snapshot.grid:
		if item.kind == "MODULE" and not item.active and int(modules[item.template_id].dag_tier) == 2:
			unpowered += 1
	if result.outcome == "FAILED_VAULT_ONLY":
		if combat.get("extraction", false):
			if snapshot.get("total_dps_milli", 0) == 0:
				lines.append("归航失守 · 没有通电炮台。下次保留产源、催化器和炮台，再装奇物。")
			elif snapshot.get("extraction_load", 0) > 0:
				lines.append("归航失守 · 减少负重可减缓追兵。留一次过载应对最后 5 秒。")
			else:
				lines.append("归航失守 · 启动归航前补足火力，留一次过载应对最后 5 秒。")
		if unpowered > 0:
			lines.append("供电断链 · %d 座炮台未接入灵石炉供能。检查催化器。" % unpowered)
		if combat.breach_defense >= 55 or combat.breach_max_hp >= 1500:
			lines.append("破甲 / 火力缺口 · 漏怪最高防御 %d，最高生命 %d。用破甲蚀刻仪或双催化夹击主炮。" % [
				combat.breach_defense, combat.breach_max_hp])
		if lines.is_empty():
			lines.append("防线告急 · 把群攻炮台接入疾风调谐器，优先清理冲到城门前的敌群。")
		var lost: int = result.relics_lost.size()
		var stored := 0
		for item in snapshot.bench:
			if item.kind == "RELIC" and item.instance_id in result.relics_lost:
				stored += 1
		var exposed := lost - stored
		lines.append("共损失 %d 件 · 阵内未保 %d 件 / 暂存未带出 %d 件" % [lost, exposed, stored])
		var excluded := 0
		for item in snapshot.grid:
			if item.kind == "RELIC" and item.instance_id in result.relics_lost and not relics[item.template_id].insurable:
				excluded += 1
		if excluded:
			lines.append("阵内有 %d 件奇物不可投保，带上后优先在信标处归航。" % excluded)
		if exposed > excluded:
			lines.append("下次出战前，优先给可投保的高价奇物上保险。")
		return lines

	var best := {}
	var bonus := 0
	for item in result.payouts:
		if item.escort_waves > 0:
			bonus += item.amount - item.base
			if item.amount > best.get("amount", 0):
				best = item
	var lead := _dominant(combat.damage_by_module)
	if not lead.is_empty():
		lines.append("主导流派 · %s" % lead)
	if result.legacy_receipt:
		lines.append("已保留旧版结算金额。下次出发，奇物随阵获胜即可享受护航倍率。")
	elif not best.is_empty():
		lines.append("头号藏品 · %s   /   护航 %d 波   /   +%d 灵髓" % [
			relics[best.template_id].name, best.escort_waves, best.amount])
		lines.append("护航增收 · 本局比基础估值多带出 %d 灵髓。" % bonus)
	elif result.payouts.is_empty():
		lines.append("空仓撤离 · 奇物留在暂存栏无法带出。下次撤离前先放入阵眼。")
	else:
		lines.append("原值带出 · 奇物尚未护航。下次带着它守住一波，就能拿到当期倍率。")
	return lines


static func card() -> PanelContainer:
	var panel := PanelContainer.new()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	for key in ["Title", "Lines"]:
		var label := Label.new()
		label.name = key
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", ThemeFactory.COL_INK)
		label.add_theme_constant_override("line_spacing", 4)
		column.add_child(label)
	return panel


static func render(panel: PanelContainer, result: Dictionary, snapshot: Dictionary, modules: Dictionary, relics: Dictionary) -> void:
	var failed: bool = result.outcome == "FAILED_VAULT_ONLY"
	var box := ThemeFactory.make_box(ThemeFactory.COL_CRIMSON_BG if failed else ThemeFactory.COL_OCHRE_BG,
		RED if failed else GOLD, 0, 0, 14)
	box.border_width_left = 5
	panel.add_theme_stylebox_override("panel", box)
	var column := panel.get_child(0)
	column.get_node("Title").add_theme_color_override("font_color", ThemeFactory.COL_CRIMSON if failed else Color("705013"))
	column.get_node("Title").text = "战局复盘    /    " + ("防线诊断" if failed else "护航档案")
	column.get_node("Lines").text = "\n".join(describe(result, snapshot, modules, relics))
