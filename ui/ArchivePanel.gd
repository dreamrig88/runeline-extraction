class_name ArchivePanel
extends HomePanel

signal reset_confirmed

const METRICS := ["下潜次数", "撤离成功", "城门失守", "最高波次", "归档奇物", "当前灵髓", "核心刻蚀", "已解封阵眼"]
const Guide := preload("res://ui/BuildGuide.gd")
var relic_map := {}
var _collection: Label
var _catalog: Label
var _milestones: Array[Label] = []
var _storage: Label
var _timestamp: Label
var _values: Array[Label] = []
var _slots: Array[Label] = []
var _hash: Label
var _reset: Button
var _metrics_grid: GridContainer
var _paths_grid: GridContainer
var _slots_box: BoxContainer
var _footer_box: BoxContainer
var _armed := false

func _init() -> void:
	super("档案回溯", "ARCHIVE LOG", 784)
	body.add_theme_constant_override("separation", 10)
	var info := VBoxContainer.new()
	body.add_child(info)
	_storage = label(info, "", 14, INK)
	_storage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_timestamp = label(info, "", 13)
	_metrics_grid = GridContainer.new()
	_metrics_grid.columns = 4
	_metrics_grid.add_theme_constant_override("h_separation", 8)
	_metrics_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_metrics_grid)
	for i in METRICS.size():
		var tile := card(_metrics_grid, 8)
		var header := HBoxContainer.new()
		tile.add_child(header)
		label(header, METRICS[i], 13).size_flags_horizontal = SIZE_EXPAND_FILL
		var serial := label(header, "%02d" % (i + 1), 10, Color("607399"))
		ThemeFactory.heading(serial, 10, 1)
		var value := label(tile, "", 20, BLUE)
		ThemeFactory.heading(value, 20, 1)
		_values.append(value)
	_collection = label(body, "", 14, INK)
	_collection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.heading(_collection, 14, 1)
	_catalog = label(body, "", 13, BLUE)
	_catalog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_paths_grid = GridContainer.new()
	_paths_grid.columns = 4
	_paths_grid.add_theme_constant_override("h_separation", 8)
	_paths_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_paths_grid)
	for title in Guide.PATHS:
		var tile := card(_paths_grid, 8)
		label(tile, title, 13, INK)
		_milestones.append(label(tile, "", 14))
	ThemeFactory.heading(label(body, "阵眼蓝图    //    BLUEPRINTS", 14, INK), 14, 1)
	_slots_box = BoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 8)
	body.add_child(_slots_box)
	for i in 3:
		_slots.append(label(card(_slots_box, 10), "", 13))
	_footer_box = BoxContainer.new()
	_footer_box.add_theme_constant_override("separation", 8)
	body.add_child(_footer_box)
	_hash = label(_footer_box, "", 13, SLATE)
	_hash.size_flags_horizontal = SIZE_EXPAND_FILL
	_hash.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset = action(_footer_box, "重置档案")
	_reset.add_theme_color_override("font_color", Color("9c2947"))
	_reset.add_theme_color_override("font_focus_color", Color("9c2947"))
	_reset.pressed.connect(_request_reset)
	visibility_changed.connect(_disarm)

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var narrow := avail_w < 640.0
	_metrics_grid.columns = 2 if narrow else 4
	_paths_grid.columns = 2 if narrow else 4
	_slots_box.vertical = narrow
	_footer_box.vertical = narrow
	super.set_viewport_metrics(viewport_size, insets)

func _disarm() -> void:
	_armed = false
	_reset.text = "重置档案"

func _request_reset() -> void:
	if _armed:
		_disarm()
		reset_confirmed.emit()
	else:
		_armed = true
		_reset.text = "再次点击确认清档"

func clear_collection() -> void:
	TutorialOverlay.merge_preferences({"secured_relics": {}, "build_waves": {}})

func inspect(snapshot: Dictionary) -> void:
	var prefs := TutorialOverlay._preferences()
	var catalog: Dictionary = prefs.get("secured_relics", {})
	var waves: Dictionary = prefs.get("build_waves", {})
	var names := PackedStringArray()
	for id in relic_map:
		if catalog.has(str(id)):
			names.append(relic_map[id].name)
	_collection.text = "已带出  %d / %d 种奇物     //     流派最高过关波次    ·    自 M3 起在本机记录" % [names.size(), relic_map.size()]
	_catalog.text = "   /   ".join(names) if not names.is_empty() else "撤离或保险抢救成功后，奇物将点亮图鉴。"
	for i in _milestones.size():
		var best := int(waves.get(Guide.PATHS[i], 0))
		_milestones[i].text = "W%02d   已达成" % best if best > 0 else "等待首次过关"
		_milestones[i].add_theme_color_override("font_color", BLUE if best > 0 else SLATE)
	var saved := PlatformAdapter.load_state_dict()
	var time := int(saved.get("updated_unix", 0))
	var stamp := "尚无记录"
	if time > 0:
		stamp = Time.get_datetime_string_from_unix_time(time, true) + " UTC"
	_storage.text = "%s    /    %s    /    SaveV%d" % [
		PlatformAdapter.get_platform_tag(), PlatformAdapter.SAVE_PATH, int(saved.get("save_version", 3))]
	_timestamp.text = "上次归档    " + stamp
	var stats: Dictionary = snapshot.stats
	var values := [stats.runs_started, stats.runs_extracted, stats.runs_failed, stats.highest_wave_cleared,
		stats.relics_extracted_total, snapshot.currency_essence, "Lv.%d" % int(snapshot.get("meta_level", 0)),
		"%d 格" % snapshot.unlocked_cells.size()]
	for i in _values.size():
		_values[i].text = str(values[i])
	for i in _slots.size():
		var count: int = snapshot.blueprints[i].size()
		_slots[i].text = "槽位 %d    /    %s" % [i + 1, "已归档 %d 件模块" % count if count else "空槽"]
	_hash.text = "STATE HASH    /    " + str(snapshot.state_hash)
	present()
