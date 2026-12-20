extends RefCounted
## A pointer sample asks for both cargo and combat telemetry. Share one evaluation
## for that placement until the next write or reload. No mutable state escapes
## through the command API, and this derived view is never saved or replayed.
var _key := []
var _trial := []
var _metrics := {}


func clear() -> void:
	if not _key.is_empty():
		_key.clear()
		_trial.clear()
		_metrics = {}


func project(world: RefCounted, iid: int, source: int, target: int) -> Dictionary:
	var key := [iid, source, target]
	if _key != key:
		_key = key
		_trial = world.grid.duplicate()
		if source >= 0:
			_trial[source] = world.grid[target]
			_trial[target] = world.grid[source]
		else:
			_trial[target] = world.bench[world._bench_index(iid)]
		_metrics = world._dag.evaluate(_trial, world._meta_bonus(), true).metrics
	return _metrics


func cargo(world: RefCounted) -> Dictionary:
	var query := preload("res://sim/build_forecast.gd").new(
		world._dag, _trial, _metrics, world.unlocked_cells, world._meta_bonus())
	return query.read([], [], world._multiplier(world.completed_waves), world._multiplier(world.completed_waves + 1))
