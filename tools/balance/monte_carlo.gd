extends RefCounted
const Bot := preload("res://tools/balance/bot_policies.gd")
const PROFILE_RUNS := 100
const FIRST_SEED := 2026121301

var _gross_rates := {}
var _net_rates := {}
var _early_exits := []


static func _percentiles(values: Array) -> Array:
	if values.is_empty():
		return []
	values.sort()
	var result := []
	for p in [10, 50, 90]:
		result.append(values[(values.size() * p - 1) / 100])
	return result


static func _percent(count: int, total: int) -> String:
	if total == 0:
		return "n/a"
	return "%.2f%%" % (100.0 * count / total)


# One independent world per profile. Reduce in seed order regardless of scheduling.
func _profile(name: String, data: Dictionary, offset: int, count: int) -> Array:
	var bot := Bot.new(name, data)
	var results := []
	for i in count:
		var seed_value := FIRST_SEED + offset + i
		var result := bot.play(seed_value)
		if result.is_empty() or result.ticks <= 0:
			printerr("FAIL policy=%s seed=%d %s" % [name, seed_value, bot.error])
			return []
		results.append(result)
	return results


func _economy_ok(name: String, result: Dictionary, index: int, rules: Dictionary) -> bool:
	var w: int = result.completed_waves
	var loss: bool = result.outcome == "FAILED_VAULT_ONLY"
	var total := 0
	var basis := 0
	if loss and result.relics_secured != result.locked:
		return false
	if result.payouts.size() != result.relics_secured.size():
		return false
	for item in result.payouts:
		if item.base <= 0 or item.escort_waves < 0 or item.escort_waves >= w:
			return false
		basis += item.base
		var active: int = item.base
		if item.escort_waves > 0:
			active = active * rules.extract_multipliers_milli[str(w)] / rules.fixed_scale
		var expected := active
		if loss:
			expected = mini(item.base, active * rules.failed_vault_multiplier_milli / rules.fixed_scale)
			if expected >= active:
				return false
		if item.amount != expected or item.instance_id not in result.relics_secured:
			return false
		total += expected
	if total != result.earned_currency or (not loss and basis != result.board_base):
		return false
	match name:
		Bot.CONSERVATIVE:
			_early_exits.append({"payout": total, "items": result.payouts})
			return (not loss and w == 2 and total > result.board_base and result.payouts.size() == 2
				and result.payouts.all(func(item): return item.escort_waves == 1))
		Bot.INSURANCE_FRAUD:
			var safe: Dictionary = _early_exits[index]
			if not loss or w != 1 or result.finale_ticks != 0 or result.stripped <= 0:
				return false
			if result.payouts.size() != rules.safe_vault_slots or total >= safe.payout:
				return false
			for i in result.payouts.size():
				var item: Dictionary = result.payouts[i]
				if item.template_id != safe.items[i].template_id or item.base != safe.items[i].base:
					return false
			return true
		Bot.LAST_MINUTE:
			if result.finale_ticks == 0:
				return loss and result.board_base == 0 and total == 0
			return (loss and result.stripped > 0 and result.board_base > total and result.payouts.size() == rules.safe_vault_slots
				and result.payouts.all(func(item): return item.escort_waves == 0))
	# Only compare equivalent cargo: same items, refinement, damage and placement.
	return loss or (w > 1 and total > result.board_base)


func _simulate(name: String, data: Dictionary, runs: int) -> bool:
	var n: int = data.rules.campaign_waves
	var cleared := []
	var attempted := []
	var extracted := []
	for j in n:
		cleared.append(0)
		attempted.append(0)
		extracted.append(0)
	var failed := 0
	var ascents := 0
	var breached := 0
	var finale_ticks := 0
	var overloads := 0
	var anomalies := []
	var gross := 0
	var exit_gross := 0
	var exit_basis := 0
	var net := 0
	var elapsed := 0
	var rates := []
	var gross_rates := []
	var bot := Bot.new(name, data)
	var grid_at := []
	var core_at := []
	for i in bot.upgrades[SimWorld.GRID].max_level:
		grid_at.append([])
	for i in bot.upgrades[SimWorld.CORE].max_level:
		core_at.append([])
	var period := 1800 * int(data.rules.tick_hz)
	var profile_ticks := 0
	var profile_net := 0
	var profile_gross := 0
	var batch := mini(10, OS.get_processor_count()) * PROFILE_RUNS
	var results := []
	for start in range(0, runs, batch):
		var threads := []
		for offset in range(start, mini(start + batch, runs), PROFILE_RUNS):
			var thread := Thread.new()
			var count := mini(runs - offset, PROFILE_RUNS)
			if thread.start(_profile.bind(name, data, offset, count)) != OK:
				break
			threads.append(thread)
		for thread in threads:
			var profile = thread.wait_to_finish()
			if profile is Array:
				results.append_array(profile)
		if results.size() != mini(start + batch, runs):
			return false
		print("  %s %d/%d" % [name, results.size(), runs])
	for i in runs:
		if i % PROFILE_RUNS == 0:
			profile_ticks = 0
			profile_net = 0
			profile_gross = 0
		var seed_value := FIRST_SEED + i
		var result: Dictionary = results[i]
		var w: int = result.completed_waves
		var loss: bool = result.outcome == "FAILED_VAULT_ONLY"
		var ascending: bool = result.finale_ticks > 0
		var attempts := w + int(loss and not ascending)
		if w < 0 or attempts > n or (w == 0 and not loss):
			printerr("Invalid wave count at seed ", seed_value)
			return false
		if ascending != result.combat.extraction or (not ascending and not loss):
			printerr("Invalid extraction phase at seed ", seed_value)
			return false
		if ascending:
			ascents += 1
			breached += int(loss)
			finale_ticks += result.finale_ticks
			if (w not in data.rules.extract_window_waves or result.finale_ticks > data.rules.extraction_duration_ticks
					or (not loss and result.finale_ticks != data.rules.extraction_duration_ticks)):
				printerr("Invalid extraction window or duration at seed ", seed_value)
				return false
		overloads += result.overloads
		if loss:
			failed += 1
		else:
			extracted[w - 1] += 1
			exit_gross += result.earned_currency
			exit_basis += result.board_base
		for j in attempts:
			attempted[j] += 1
		for j in w:
			cleared[j] += 1
		var spend := 0
		for level in range(result.start_level, result.end_level):
			spend += bot.upgrades[SimWorld.CORE].levels[level].cost
			core_at[level].append(i % PROFILE_RUNS + 1)
		for level in range(result.start_grid, result.end_grid):
			spend += bot.upgrades[SimWorld.GRID].levels[level].cost
			grid_at[level].append(i % PROFILE_RUNS + 1)
		var cap: int = data.currencies.currencies[0].max_cap
		var expected := mini(cap, profile_net + result.earned_currency) - spend
		var multiplier: int = data.rules.failed_vault_multiplier_milli if loss else data.rules.extract_multipliers_milli[str(w)]
		if (w == 0 or not _economy_ok(name, result, i, data.rules) or result.multiplier_milli != multiplier
				or result.end_level < result.start_level or result.end_grid < result.start_grid
				or profile_net + result.net != expected or expected < 0 or result.earned_currency < 0
				or (not loss and result.earned_currency == 0)):
			anomalies.append(seed_value)
		profile_gross += result.earned_currency
		gross += result.earned_currency
		net += result.net
		elapsed += result.ticks
		profile_ticks += result.ticks
		profile_net += result.net
		if (i + 1) % PROFILE_RUNS == 0 or i + 1 == runs:
			rates.append(profile_net * period / profile_ticks)
			gross_rates.append(profile_gross * period / profile_ticks)
	_gross_rates[name] = gross_rates
	_net_rates[name] = rates.duplicate()
	var conditional := []
	for j in n:
		conditional.append(_percent(cleared[j], attempted[j]))
	print("[%s] N=%d clears=%s conditional=%s" % [name, runs, cleared, conditional])
	print("  extracted=%s failed=%d (%s) gross/run=%.2f" % [extracted, failed, _percent(failed, runs), float(gross) / runs])
	print("  ascents=%d breached=%d ascent_win=%s finale_ticks=%d overloads=%d" % [
		ascents, breached, _percent(ascents - breached, ascents), finale_ticks, overloads])
	if name == Bot.INSURANCE_FRAUD:
		print("  W2 claims=%d paired W2 exit=%d" % [gross, _early_exits.reduce(func(a, b): return a + b.payout, 0)])
	else:
		print("  successful exits=%d same board at 1x=%d" % [exit_gross, exit_basis])
	print("  ticks=%d gross=%d net=%d gross/30min=%d net/30min=%d profile net P10/50/90=%s" % [
		elapsed, gross, net, gross * period / elapsed, net * period / elapsed, _percentiles(rates)])
	print("  grid purchase run P10/50/90=%s profiles=%s" % [grid_at.map(_percentiles), grid_at.map(func(a): return a.size())])
	print("  core purchase run P10/50/90=%s" % [core_at.map(_percentiles)])
	print("  anomaly_seeds=%s" % [anomalies])
	return anomalies.is_empty()


func run(data: Dictionary, runs: int) -> bool:
	_early_exits.clear()
	print("Paired seeds %d..%d per policy | fresh profile every %d runs | net = payout - upgrades, scaled by combat ticks only" % [FIRST_SEED, FIRST_SEED + runs - 1, PROFILE_RUNS])
	for name in Bot.POLICIES:
		if not _simulate(name, data, runs):
			return false
	# A partial profile can be dominated by one upgrade purchase. Gate complete
	# 100-run profiles only, retaining all runs for the seed-by-seed checks above.
	var profiles := runs / PROFILE_RUNS
	var passed := true
	for name in [Bot.DPS_GREEDY, Bot.GREEDY_REFINE]:
		for rival in [Bot.CONSERVATIVE, Bot.INSURANCE_FRAUD, Bot.LAST_MINUTE]:
			var gross_wins := 0
			var net_wins := 0
			for i in profiles:
				gross_wins += int(_gross_rates[name][i] > _gross_rates[rival][i])
				net_wins += int(_net_rates[name][i] > _net_rates[rival][i])
			print("  %s vs %s per 30min: gross wins %d/%d, net wins %d/%d" % [
				name, rival, gross_wins, profiles, net_wins, profiles])
			if gross_wins != profiles or net_wins != profiles:
				passed = false
	return passed
