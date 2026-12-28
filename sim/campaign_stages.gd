class_name CampaignStages
extends RefCounted
## Pure integer fixed-point M15 Campaign Progression (S01..S10 + Endless 99).
## Zero floats, deterministic, legacy-compatible (active_stage_id == 0 is classic).
const ENDLESS_STAGE_ID := 99
const MAX_STAGE_ID := 10
const DEFAULT_STAGES_PATH := "res://data/stages.json"

var active_stage_id := 0
var selected_stage := 1
var cleared_stages := []
var stage_stars := {}
var unlocked_modules := []
var endless_unlocked := false
var endless_best_wave := 0
var total_module_count := 16

var _stages := {}
var _endless_def := {}
var _starter_modules := []
var _module_unlock_stage := {}
var _valid_modules := {}
var _initial_campaign := {}


static func load_default() -> Dictionary:
	var raw := FileAccess.get_file_as_string(DEFAULT_STAGES_PATH)
	if raw.is_empty():
		return {}
	var parsed = JSON.parse_string(raw)
	return SimWorld._normalize_json(parsed) if parsed is Dictionary else {}


func init_data(data_bundle: Dictionary) -> void:
	var stages_doc: Dictionary = data_bundle.get("stages", {})
	if stages_doc.is_empty():
		stages_doc = load_default()
	_stages.clear()
	for entry in stages_doc.get("stages", []):
		_stages[int(entry.stage_id)] = entry
	_endless_def = stages_doc.get("endless", {})
	_starter_modules.clear()
	_module_unlock_stage.clear()
	_valid_modules.clear()
	total_module_count = 0
	for spec in data_bundle.get("modules", {}).get("modules", []):
		var mid := int(spec.id)
		var unlock_st := int(spec.get("unlock_stage", 0))
		_valid_modules[mid] = true
		_module_unlock_stage[mid] = unlock_st
		if not spec.get("deprecated", false):
			total_module_count += 1
			if unlock_st == 0:
				_starter_modules.append(mid)
	_starter_modules.sort()
	reset_default()


func reset_default() -> void:
	active_stage_id = 0
	selected_stage = 1
	cleared_stages.clear()
	stage_stars.clear()
	unlocked_modules = _starter_modules.duplicate()
	endless_unlocked = false
	endless_best_wave = 0
	_initial_campaign.clear()


func clear_run() -> void:
	active_stage_id = 0
	_initial_campaign.clear()


func start_run(stage_id: int) -> void:
	_initial_campaign = serialize()
	active_stage_id = stage_id


func has_initial_snapshot() -> bool:
	return not _initial_campaign.is_empty()


func initial_snapshot() -> Dictionary:
	return _initial_campaign.duplicate(true)


func get_stage_def(stage_id: int) -> Dictionary:
	if stage_id == ENDLESS_STAGE_ID:
		return _endless_def
	return _stages.get(stage_id, {})


func active_stage_wave_count() -> int:
	if active_stage_id >= 1 and active_stage_id <= MAX_STAGE_ID and _stages.has(active_stage_id):
		return int(_stages[active_stage_id].wave_count)
	return 0


func should_clear_stage(completed_waves: int) -> bool:
	var target := active_stage_wave_count()
	return target > 0 and completed_waves >= target


func validate_start(p: Dictionary) -> String:
	if not p.has("stage_id"):
		return ""
	if not (p.stage_id is int):
		return "INVALID_STAGE"
	var sid: int = p.stage_id
	if sid == 0:
		return ""
	if sid == ENDLESS_STAGE_ID:
		return "" if endless_unlocked else "ENDLESS_LOCKED"
	if sid >= 1 and sid <= MAX_STAGE_ID and _stages.has(sid):
		return "" if sid == 1 or (sid - 1) in cleared_stages else "STAGE_LOCKED"
	return "INVALID_STAGE"


## Scales enemy stats for active stage without double-applying endless scaling.
## When base_hp <= 0, derives wave HP from spec.max_hp including endless wave steps.
func scale_enemy(spec: Dictionary, wave: int, campaign_waves: int, rules: Dictionary, base_hp := 0) -> Dictionary:
	var extra := maxi(0, wave - campaign_waves)
	var scale: int = rules.fixed_scale
	var hp: int = base_hp if base_hp > 0 else spec.max_hp * (scale + extra * rules.endless_hp_step_milli) / scale
	var defense: int = spec.defense + extra * rules.endless_def_step
	var speed: int = spec.speed_milli_per_tick
	if active_stage_id == 0:
		return {"hp": hp, "defense": defense, "speed": speed}
	var st := get_stage_def(active_stage_id)
	if not st.is_empty():
		hp = maxi(1, hp * int(st.get("hp_mult_milli", scale)) / scale)
		defense = maxi(0, defense + int(st.get("def_bonus", 0)))
		speed = maxi(1, speed * int(st.get("speed_mult_milli", scale)) / scale)
	return {"hp": hp, "defense": defense, "speed": speed}


## Filters reward offer weights when playing campaign/endless (classic 0 untouched).
## Boosts the most recently unlocked weapon weight x2 so players sample new unlocks.
func filter_offer_weights(offer_ids: Array, weights: Array) -> Array:
	var out := weights.duplicate()
	if active_stage_id == 0:
		return out
	var newest_id := 0
	var newest_stage := 0
	for mid in unlocked_modules:
		var st_num: int = _module_unlock_stage.get(mid, 0)
		if st_num > newest_stage:
			newest_stage = st_num
			newest_id = mid
	for i in out.size():
		var mid := int(offer_ids[i])
		if mid not in unlocked_modules:
			out[i] = 0
		elif newest_id > 0 and mid == newest_id and out[i] > 0:
			out[i] *= 2
	return out


func _unlock_module(module_id: int) -> bool:
	if module_id <= 0 or not _valid_modules.has(module_id) or module_id in unlocked_modules:
		return false
	unlocked_modules.append(module_id)
	unlocked_modules.sort()
	return true


func record_stage_clear(world: RefCounted, _events: Array) -> Dictionary:
	var sid := active_stage_id
	var st := get_stage_def(sid)
	if sid < 1 or sid > MAX_STAGE_ID or st.is_empty():
		return {}
	var first_clear := sid not in cleared_stages
	if first_clear:
		cleared_stages.append(sid)
		cleared_stages.sort()
	var bonus: int = int(st.get("first_clear_essence", 0)) if first_clear else 0
	var unlocked_id := int(st.get("unlock_module_id", 0))
	var newly_unlocked := _unlock_module(unlocked_id)
	var reported_unlock := unlocked_id if (first_clear or newly_unlocked) else 0
	var star_hp_pct: int = int(st.get("star_hp_threshold", 70))
	var wall_max: int = world._rules.wall_max_hp
	var stars := 1
	if world.wall_hp * 100 >= wall_max * star_hp_pct:
		stars += 1
	var relics_secured: Array = world.summary.get("relics_secured", [])
	if world.wall_hp >= wall_max or not relics_secured.is_empty():
		stars += 1
	var key := str(sid)
	var best := maxi(int(stage_stars.get(key, 0)), stars)
	stage_stars[key] = best
	var was_endless := endless_unlocked
	if unlocked_modules.size() >= total_module_count:
		endless_unlocked = true
	var endless_just_unlocked := (not was_endless) and endless_unlocked
	if selected_stage != ENDLESS_STAGE_ID:
		if sid < MAX_STAGE_ID and sid + 1 > selected_stage:
			selected_stage = sid + 1
		elif sid == MAX_STAGE_ID and endless_unlocked:
			selected_stage = ENDLESS_STAGE_ID
	return {
		"stage_id": sid,
		"stage_cleared": true,
		"first_clear": first_clear,
		"stars_earned": stars,
		"best_stars": best,
		"unlocked_module_id": reported_unlock,
		"first_clear_essence": bonus,
		"endless_just_unlocked": endless_just_unlocked,
		"endless_best_wave": endless_best_wave,
	}


func record_endless_run(completed_waves: int) -> void:
	endless_best_wave = maxi(endless_best_wave, completed_waves)


func on_run_ended(world: RefCounted, outcome: String, events: Array) -> Dictionary:
	if active_stage_id == 0:
		return {}
	if active_stage_id == ENDLESS_STAGE_ID:
		record_endless_run(world.completed_waves)
		return {
			"stage_id": ENDLESS_STAGE_ID,
			"stage_cleared": false,
			"first_clear": false,
			"stars_earned": 0,
			"best_stars": 0,
			"unlocked_module_id": 0,
			"first_clear_essence": 0,
			"endless_just_unlocked": false,
			"endless_best_wave": endless_best_wave,
		}
	if outcome != "FAILED_VAULT_ONLY" and should_clear_stage(world.completed_waves):
		return record_stage_clear(world, events)
	return {
		"stage_id": active_stage_id,
		"stage_cleared": false,
		"first_clear": false,
		"stars_earned": 0,
		"best_stars": int(stage_stars.get(str(active_stage_id), 0)),
		"unlocked_module_id": 0,
		"first_clear_essence": 0,
		"endless_just_unlocked": false,
		"endless_best_wave": endless_best_wave,
	}


func total_stars() -> int:
	var total := 0
	for k in stage_stars:
		total += int(stage_stars[k])
	return total


func is_pristine() -> bool:
	return (
		selected_stage == 1
		and cleared_stages.is_empty()
		and stage_stars.is_empty()
		and not endless_unlocked
		and endless_best_wave == 0
		and unlocked_modules == _starter_modules
	)


func serialize() -> Dictionary:
	var stars_copy := {}
	var keys := stage_stars.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		stars_copy[str(k)] = int(stage_stars[k])
	return {
		"selected_stage": selected_stage,
		"cleared_stages": cleared_stages.duplicate(),
		"stage_stars": stars_copy,
		"unlocked_modules": unlocked_modules.duplicate(),
		"endless_unlocked": endless_unlocked,
		"endless_best_wave": endless_best_wave,
	}


func deserialize(d: Dictionary) -> void:
	reset_default()
	if d.is_empty():
		return
	endless_best_wave = maxi(0, int(d.get("endless_best_wave", 0)))
	var c_set := {}
	for sid in d.get("cleared_stages", []):
		var s_int := int(sid)
		if s_int >= 1 and s_int <= MAX_STAGE_ID:
			c_set[s_int] = true
	cleared_stages = c_set.keys()
	cleared_stages.sort()
	var stars_in: Dictionary = d.get("stage_stars", {})
	for k in stars_in:
		var s_int := int(k)
		if c_set.has(s_int):
			stage_stars[str(s_int)] = clampi(int(stars_in[k]), 1, 3)
	var u_set := {}
	for mid in _starter_modules:
		u_set[mid] = true
	for mid in d.get("unlocked_modules", []):
		var m_int := int(mid)
		if _valid_modules.has(m_int):
			u_set[m_int] = true
	unlocked_modules = u_set.keys()
	unlocked_modules.sort()
	endless_unlocked = bool(d.get("endless_unlocked", false)) or unlocked_modules.size() >= total_module_count
	var sel := int(d.get("selected_stage", 1))
	selected_stage = sel if (sel >= 1 and sel <= MAX_STAGE_ID) or (sel == ENDLESS_STAGE_ID and endless_unlocked) else 1


func snapshot_fields() -> Dictionary:
	return {
		"active_stage_id": active_stage_id,
		"active_stage_wave_count": active_stage_wave_count(),
		"selected_stage": selected_stage,
		"cleared_stages": cleared_stages.duplicate(),
		"stage_stars": stage_stars.duplicate(),
		"total_stars": total_stars(),
		"unlocked_modules": unlocked_modules.duplicate(),
		"unlocked_module_count": unlocked_modules.size(),
		"total_module_count": total_module_count,
		"endless_unlocked": endless_unlocked,
		"endless_best_wave": endless_best_wave,
	}


func hash_tail() -> String:
	if active_stage_id == 0:
		return ""
	var c := PackedStringArray()
	for sid in cleared_stages:
		c.append(str(sid))
	var s := PackedStringArray()
	var keys := stage_stars.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		s.append("%s.%d" % [k, int(stage_stars[k])])
	var u := PackedStringArray()
	for mid in unlocked_modules:
		u.append(str(mid))
	return "|CP:%d:%d:%d:%d:%s:%s:%s" % [
		active_stage_id, selected_stage, int(endless_unlocked), endless_best_wave,
		",".join(c), ",".join(s), ",".join(u),
	]
