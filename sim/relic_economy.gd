extends RefCounted
## One rounding boundary per relic, shared by forecasts and settlement.

static func extract(base: int, escorts: int, rate: int, rules: Dictionary) -> int:
	var applied: int = rate if escorts > 0 else rules.unescorted_multiplier_milli
	return base * applied / GridDag.SCALE


static func rescue(base: int, escorts: int, rate: int, rules: Dictionary) -> int:
	var active := extract(base, escorts, rate, rules)
	return mini(base, active * rules.failed_vault_multiplier_milli / GridDag.SCALE)


static func settle(dag: GridDag, grid: Array, bench: Array, failed: bool, rate: int, legacy: bool) -> Dictionary:
	var rules := dag._rules
	var multiplier: int = rules.failed_vault_multiplier_milli if failed else rate
	if legacy:
		multiplier = 1000 if failed else (700 if rate == 1000 else rate)
	var secured := []
	var lost := []
	var payouts := []
	var total := 0
	var old_base := 0
	for cell in grid.size():
		var item = grid[cell]
		if item == null or item.kind != "RELIC":
			continue
		if failed and not item.insured:
			lost.append(item.instance_id)
			continue
		secured.append(item.instance_id)
		var base := dag.relic_value(grid, cell, item.refine_stacks)
		var amount := rescue(base, item.escort_waves, rate, rules) if failed else extract(base, item.escort_waves, rate, rules)
		# Honor an already-issued V2 receipt. Preserve its once-per-basket rounding.
		if legacy:
			old_base += base
			amount = old_base * multiplier / GridDag.SCALE - total
		total += amount
		payouts.append({"instance_id": item.instance_id, "template_id": item.template_id,
			"base": base, "escort_waves": item.escort_waves, "amount": amount})
	for item in bench:
		if item.kind == "RELIC":
			lost.append(item.instance_id)
	return {"multiplier_milli": multiplier, "relics_secured": secured, "relics_lost": lost,
		"payouts": payouts, "earned_currency": total, "legacy_receipt": legacy}
