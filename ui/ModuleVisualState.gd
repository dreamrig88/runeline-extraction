class_name ModuleVisualState
extends RefCounted
## Smooth 5-state visual driver (`dormant / powered / active / fire / recover`) for grid modules & wall turrets.
## Feeds normalized uniforms into assets/shaders/miniature_module.gdshader without touching sim/.

const STATE_DORMANT := "dormant"
const STATE_POWERED := "powered"
const STATE_ACTIVE := "active"
const STATE_FIRE := "fire"
const STATE_RECOVER := "recover"

var power_progress: float = 0.0
var heat_level: float = 0.0
var gold_flash: float = 0.0
var target_active: bool = false
var _fire_hold: float = 0.0

func set_active(active: bool, reduced_motion: bool = false) -> void:
	target_active = active
	if reduced_motion:
		power_progress = 1.0 if active else 0.0

func trigger_fire(reduced_motion: bool = false) -> void:
	heat_level = 0.35 if reduced_motion else 1.0
	_fire_hold = 0.06 if reduced_motion else 0.14

func trigger_gold(strength: float = 1.0, reduced_motion: bool = false) -> void:
	gold_flash = maxf(gold_flash, strength * (0.28 if reduced_motion else 1.0))

func reset() -> void:
	power_progress = 0.0
	heat_level = 0.0
	gold_flash = 0.0
	target_active = false
	_fire_hold = 0.0

func step(delta: float, reduced_motion: bool = false) -> void:
	var target := 1.0 if target_active else 0.0
	if reduced_motion:
		power_progress = target
	else:
		var rate := 2.85 if target_active else 4.2
		power_progress = move_toward(power_progress, target, delta * rate)
	if _fire_hold > 0.0:
		_fire_hold = maxf(0.0, _fire_hold - delta)
	else:
		heat_level = move_toward(heat_level, 0.0, delta * 2.6)
	if gold_flash > 0.0:
		gold_flash = move_toward(gold_flash, 0.0, delta * 2.2)

func state_name() -> String:
	if _fire_hold > 0.0:
		return STATE_FIRE
	if heat_level > 0.08:
		return STATE_RECOVER
	if not target_active and power_progress <= 0.05:
		return STATE_DORMANT
	if target_active and power_progress < 0.92:
		return STATE_POWERED
	return STATE_ACTIVE

func apply_to_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter(&"power_progress", power_progress)
	mat.set_shader_parameter(&"heat_level", heat_level)
	mat.set_shader_parameter(&"gold_flash", gold_flash)
	mat.set_shader_parameter(&"dormant_desat", 1.0 - power_progress)
