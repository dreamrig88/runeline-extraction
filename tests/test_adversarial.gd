extends "res://tests/sim_case.gd"

const Bot := preload("res://tools/balance/bot_policies.gd")


func test_w1_fraud_loses_to_w2_escort_on_identical_cargo() -> bool:
	var exit := Bot.new(Bot.CONSERVATIVE, data)
	var fraud := Bot.new(Bot.INSURANCE_FRAUD, data)
	for seed_value in range(1, 9):
		var safe := exit.play(seed_value)
		var claim := fraud.play(seed_value)
		if safe.is_empty() or claim.is_empty():
			return false
		if claim.completed_waves != 1 or claim.outcome != "FAILED_VAULT_ONLY":
			return false
		if safe.completed_waves != 2 or safe.outcome != "EXTRACTED_EARLY" or safe.finale_ticks != 400:
			return false
		if claim.relics_secured.size() != data.rules.safe_vault_slots or claim.board_base != safe.board_base:
			return false
		if claim.finale_ticks != 0 or claim.stripped == 0 or safe.overloads < 3 or safe.ticks <= safe.finale_ticks:
			return false
		if safe.payouts.size() != 2 or safe.payouts.any(func(item): return item.escort_waves != 1):
			return false
		if claim.earned_currency <= 0 or claim.earned_currency >= safe.earned_currency:
			return false
	return true


func test_last_minute_strips_every_gun_and_loses_during_ascent() -> bool:
	var late := Bot.new(Bot.LAST_MINUTE, data).play(42)
	var real := Bot.new(Bot.DPS_GREEDY, data).play(42)
	for result in [late, real]:
		if result.is_empty() or result.completed_waves != 2 or not result.combat.extraction:
			return false
	if late.outcome != "FAILED_VAULT_ONLY" or late.stripped < 3 or late.finale_ticks <= 0 or late.finale_ticks > 400:
		return false
	if late.payouts.size() != 2 or late.relics_secured != late.locked or late.relics_lost.size() != 2:
		return false
	if late.payouts.any(func(item): return item.escort_waves != 0 or item.amount >= item.base):
		return false
	return (real.outcome == "EXTRACTED_EARLY" and real.finale_ticks == 400 and real.earned_currency > real.board_base
		and late.earned_currency < late.board_base and real.earned_currency > late.earned_currency)


# Preserve the same W1 jade and final cell. Only deployment time and the
# decision to break the gate vary. All later rewards stay on the bench.
func _settle(cleared: int, escort: bool, sabotage: bool) -> int:
	setup()
	advance()
	var id: int = world.bench.back().instance_id
	if escort:
		place(id, 26)
	for i in cleared - 1:
		advance()
	if not escort:
		place(id, 26)
	if sabotage:
		send("TOGGLE_INSURE", {"cell": 26})
		send("REMOVE_ITEM", {"from_cell": 19})
		fight()
	elif cleared % 2 == 1:
		# Closed windows still quote their M4 valuation, including the cap at W23.
		if not rejected("EXTRACT", {}, "EXTRACT_NOT_AVAILABLE"):
			return -1
		return world.build_forecast().extract
	else:
		extract_and_defend()
	if world.phase != "RUN_SUMMARY" or world.completed_waves != cleared:
		return -1
	if (world.summary.outcome == "FAILED_VAULT_ONLY") != sabotage:
		return -1
	if world.summary.relics_secured != [id] or world.grid[26].escort_waves != (cleared - 1 if escort else 0):
		return -1
	return world.summary.earned_currency


func test_same_jade_exit_late_loading_and_fraud_through_endless_cap() -> bool:
	easy_waves()
	data.waves.waves[0].drop_relic_pool = [300001]
	for spec in data.waves.enemies:
		spec.wall_damage = data.rules.wall_max_hp
		spec.speed_milli_per_tick = 500
	var rules: Dictionary = data.rules
	var last: int = rules.campaign_waves
	var end_rate: int = rules.extract_multipliers_milli[str(last)]
	var past_cap: int = last + (rules.endless_mult_cap_milli - end_rate) / rules.endless_mult_step_milli + 2
	var base := value_of(300001)
	for w in range(1, past_cap + 1):
		var rate := mini(rules.endless_mult_cap_milli, end_rate + (w - last) * rules.endless_mult_step_milli)
		if w <= last:
			rate = rules.extract_multipliers_milli[str(w)]
		var late := _settle(w, false, false)
		var active := _settle(w, true, false)
		var claim := _settle(w, true, true)
		if late != base or active != base * rate / rules.fixed_scale:
			return false
		if claim != mini(base, active * rules.failed_vault_multiplier_milli / rules.fixed_scale) or claim >= active:
			return false
		if w > 1 and late >= active:
			return false
	return true
