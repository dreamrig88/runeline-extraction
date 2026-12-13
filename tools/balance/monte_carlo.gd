extends RefCounted
const Bot := preload("res://tools/balance/bot_policies.gd")
const PROFILE_RUNS := 100
const FIRST_SEED := 2026121301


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


func _simulate(name: String, data: Dictionary, runs: int) -> bool:
	var cleared := [0, 0, 0]
	var attempted := [0, 0, 0]
	var extracted := [0, 0, 0]
	var failed := 0
	var anomalies := []
	var gross := 0
	var rates := []
	var waits := []
	var by_level := []
	for i in data.meta_upgrades.upgrades[0].max_level + 1:
		waits.append([])
		by_level.append([0, 0, 0, 0])
	var bot: Bot
	var last_purchase := 0
	var elapsed := 0
	var net := 0
	for i in runs:
		if i % PROFILE_RUNS == 0:
			bot = Bot.new(name, data)
			last_purchase = i
			elapsed = 0
			net = 0
		var seed_value := FIRST_SEED + i
		var result := bot.play(seed_value, data)
		if result.is_empty() or result.ticks <= 0:
			printerr("FAIL policy=%s seed=%d %s" % [name, seed_value, bot.error])
			return false
		var w: int = result.completed_waves
		var loss: bool = result.outcome == "FAILED_VAULT_ONLY"
		if loss:
			failed += 1
		else:
			extracted[w - 1] += 1
		for j in w + int(loss):
			attempted[j] += 1
		by_level[result.start_level][0] += 1
		for j in w:
			cleared[j] += 1
			by_level[result.start_level][j + 1] += 1
		# Losing a hard wave is expected. Flag unexpected opening losses,
		# zero-income extractions and breaks in the economy / progression bounds.
		if w == 0 or (not loss and result.earned_currency == 0) or result.net > result.earned_currency or result.end_level < result.start_level:
			anomalies.append(seed_value)
		for level in range(result.start_level + 1, result.end_level + 1):
			waits[level].append(i + 1 - last_purchase)
			last_purchase = i + 1
		gross += result.earned_currency
		net += result.net
		elapsed += result.ticks
		if (i + 1) % PROFILE_RUNS == 0 or i + 1 == runs:
			rates.append(net * 1800 * data.rules.tick_hz / elapsed)
	var all_rates := []
	var conditional := []
	for j in 3:
		all_rates.append(_percent(cleared[j], runs))
		conditional.append(_percent(cleared[j], attempted[j]))
	var waiting := []
	for level in range(1, waits.size()):
		waiting.append(_percentiles(waits[level]))
	print("[%s] N=%d clear/all W1..3=%s clear/attempt=%s" % [name, runs, all_rates, conditional])
	print("  extracted W1..3=%s failed=%d (%s) gross/run=%.2f" % [extracted, failed, _percent(failed, runs), float(gross) / runs])
	print("  net/30min P10/P50/P90=%s upgrade waits L1..10=%s" % [_percentiles(rates), waiting])
	print("  L0..10 [starts,W1,W2,W3]=%s" % [by_level])
	print("  anomaly_seeds=%s" % [anomalies])
	return true


func run(data: Dictionary, runs: int) -> bool:
	print("Paired seeds %d..%d per policy | fresh profile every %d runs | net = payout - upgrades, scaled by combat ticks only" % [FIRST_SEED, FIRST_SEED + runs - 1, PROFILE_RUNS])
	for name in Bot.POLICIES:
		if not _simulate(name, data, runs):
			return false
	return true
