extends "res://tests/sim_case.gd"
const Diagnosis := preload("res://ui/RunDiagnosis.gd")


func _read() -> String:
	return "\n".join(Diagnosis.describe(world.summary, world.get_snapshot(), world._modules, world._relics))


func test_unpowered_leak_and_uninsured_loss() -> bool:
	setup()
	advance()
	advance()
	send("REMOVE_ITEM", {"from_cell": 19})
	fight()
	var report := _read()
	if not report.contains("3 座炮台") or not report.contains("损失 4 件") or not report.contains("破甲"):
		return false
	if not report.contains("阵内未保 0 件") or not report.contains("暂存未带出 4 件") or report.contains("上保险"):
		return false
	var combat: Dictionary = world.summary.combat
	if combat.breach_max_hp != 520 or combat.breach_defense != 55:
		return false
	var saved := world.export_save_v3(7)
	setup(false)
	return world.import_save_v1(saved).ok and _read() == report


func test_extraction_breach_has_specific_diagnosis() -> bool:
	setup()
	advance()
	place(11, 26)
	send("TOGGLE_INSURE", {"cell": 26})
	advance()
	send("REMOVE_ITEM", {"from_cell": 19})
	extract_and_defend()
	if world.summary.outcome != "FAILED_VAULT_ONLY" or not world.summary.combat.extraction:
		return false
	var report := _read()
	if not report.contains("阵内未保 0 件") or not report.contains("暂存未带出 3 件"):
		return false
	var saved := world.export_save_v3(8)
	setup(false)
	return report.contains("归航失守") and world.import_save_v1(saved).ok and _read() == report


func test_success_uses_real_damage_and_payout_after_dismantling() -> bool:
	setup()
	advance()
	place(11, 26)
	advance()
	# Remove one gun and keep the remaining branch online for the finale.
	send("REMOVE_ITEM", {"from_cell": 12})
	send("EXTRACT")
	send("TRIGGER_OVERLOAD", {"cell": 19})
	step(400)
	if world.summary.outcome != "EXTRACTED_EARLY" or not world.summary.combat.extraction:
		return false
	var report := _read()
	var item: Dictionary = world.summary.payouts[0]
	if not report.contains("主导流派") or not report.contains("护航 1 波") or not report.contains(relic(item.template_id).name):
		return false
	if not report.contains("多带出 %d" % (item.amount - item.base)) or report.contains("断链"):
		return false
	send("CONFIRM_SUMMARY")
	send("START_RUN", {"run_seed": 2})
	send("REMOVE_ITEM", {"from_cell": 19})
	fight()
	return world.summary.combat.damage_by_module.is_empty()


func test_only_uninsurable_relic_lost() -> bool:
	setup()
	advance()
	place(11, 26)
	send("REMOVE_ITEM", {"from_cell": 19})
	fight()
	var snapshot := world.get_snapshot()
	for item in snapshot.grid:
		if item.kind == "RELIC":
			item.template_id = 300006
	var report := "\n".join(Diagnosis.describe(world.summary, snapshot, world._modules, world._relics))
	return "不可投保" in report and "上保险" not in report and "上保险" in _read()
