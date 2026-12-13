class_name SimRng
extends RefCounted
## SplitMix64. Signed constants and results carry the same 64 bits as uint64.
const GAMMA := -7046029254386353131
const MIX_A := -4658895280553007687
const MIX_B := -7723592293110705685

var state: int


func _init(seed_value: int = 0) -> void:
	state = seed_value


func get_state() -> int:
	return state


func set_state(value: int) -> void:
	state = value


static func splitmix64(value: int) -> int:
	var z := value + GAMMA
	z = (z ^ ((z >> 30) & 0x3ffffffff)) * MIX_A
	z = (z ^ ((z >> 27) & 0x1fffffffff)) * MIX_B
	return z ^ ((z >> 31) & 0x1ffffffff)


func next_u64() -> int:
	var result := splitmix64(state)
	state += GAMMA
	return result


## Both endpoints included. Reject the short tail of the 63-bit sample space.
func next_range_int(min_val: int, max_val: int) -> int:
	assert(min_val <= max_val)
	var span := max_val - min_val + 1
	if span <= 0: # Range covers at least half the signed domain.
		while true:
			var full := next_u64()
			if min_val <= full and full <= max_val:
				return full
	var sample := next_u64() & 0x7fffffffffffffff
	var offset := sample % span
	while sample - offset > 0x7fffffffffffffff - (span - 1):
		sample = next_u64() & 0x7fffffffffffffff
		offset = sample % span
	return min_val + offset


func next_milli() -> int:
	return next_range_int(0, 999)


func weighted_pick_index(weights: Array) -> int:
	var total := 0
	for weight: int in weights:
		if weight < 0:
			return -1
		total += weight
	if total <= 0:
		return -1
	var roll := next_range_int(0, total - 1)
	for i in weights.size():
		roll -= weights[i]
		if roll < 0:
			return i
	return -1
