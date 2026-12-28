class_name ArchivePanel
extends HomePanel

signal reset_confirmed
signal blueprint_imported(slot: int, layout: Array)

const METRICS := ["下潜次数", "撤离成功", "城门失守", "最高波次", "归档奇物", "当前灵髓", "核心刻蚀", "已解封阵眼"]
const Guide := preload("res://ui/BuildGuide.gd")
const Codec := preload("res://sim/blueprint_codec.gd")
const RelicArt := preload("res://ui/ArsenalRequisitionChrome.gd")

var relic_map := {}
var module_map := {}
var _last_blueprints: Array = [[], [], []]
var _collection: Label
var _relic_grid: GridContainer
var _milestones: Array[Label] = []
var _timestamp: Label
var _storage: Label
var _hash: Label
var _tech_toggle: Button
var _tech_box: VBoxContainer
var _values: Array[Label] = []
var _slots: Array[Label] = []
var _bp_slot: OptionButton
var _bp_input: LineEdit
var _bp_status: Label
var _reset: Button
var _metrics_grid: GridContainer
var _paths_grid: GridContainer
var _slots_box: BoxContainer
var _bp_row: BoxContainer
var _footer_box: BoxContainer
var _armed := false

func _init() -> void:
	super("档案回溯", "ARCHIVE LOG", 800)
	body.add_theme_constant_override("separation", 10)
	_timestamp = label(body, "", 13, SLATE)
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
	_relic_grid = GridContainer.new()
	_relic_grid.columns = 4
	_relic_grid.add_theme_constant_override("h_separation", 8)
	_relic_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_relic_grid)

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

	_build_bp_share()

	_footer_box = BoxContainer.new()
	_footer_box.add_theme_constant_override("separation", 8)
	body.add_child(_footer_box)
	_tech_toggle = action(_footer_box, "技术信息  +")
	_tech_toggle.toggle_mode = true
	_tech_toggle.custom_minimum_size = Vector2(140, 38)
	_tech_toggle.toggled.connect(func(open: bool) -> void:
		_tech_box.visible = open
		_tech_toggle.text = "收起技术信息  −" if open else "技术信息  +"
	)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	_footer_box.add_child(spacer)
	_reset = action(_footer_box, "重置档案")
	_reset.add_theme_color_override("font_color", Color("9c2947"))
	_reset.add_theme_color_override("font_focus_color", Color("9c2947"))
	_reset.pressed.connect(_request_reset)

	_tech_box = VBoxContainer.new()
	_tech_box.hide()
	_tech_box.add_theme_constant_override("separation", 4)
	body.add_child(_tech_box)
	_storage = label(_tech_box, "", 12, SLATE)
	_storage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hash = label(_tech_box, "", 12, SLATE)
	_hash.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visibility_changed.connect(_disarm)

func _build_bp_share() -> void:
	var panel := card(body, 10)
	_bp_row = BoxContainer.new()
	_bp_row.add_theme_constant_override("separation", 6)
	panel.add_child(_bp_row)
	_bp_slot = OptionButton.new()
	for i in 3:
		_bp_slot.add_item("槽位 %d" % (i + 1), i)
	_bp_slot.custom_minimum_size = Vector2(88, 36)
	_bp_slot.add_theme_font_size_override("font_size", 13)
	_bp_row.add_child(_bp_slot)
	_bp_input = LineEdit.new()
	_bp_input.size_flags_horizontal = SIZE_EXPAND_FILL
	_bp_input.placeholder_text = "粘贴 RLBP1: 蓝图分享码..."
	_bp_input.custom_minimum_size.y = 36
	_bp_input.add_theme_font_size_override("font_size", 12)
	_bp_row.add_child(_bp_input)
	var exp_btn := action(_bp_row, "导出复制")
	exp_btn.custom_minimum_size = Vector2(96, 36)
	exp_btn.pressed.connect(_on_export_bp)
	var imp_btn := action(_bp_row, "导入槽位", true)
	imp_btn.custom_minimum_size = Vector2(96, 36)
	imp_btn.pressed.connect(_on_import_bp)
	_bp_status = label(panel, "支持 RLBP1 紧凑分享码导入与导出。", 12, SLATE)
	_bp_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _on_export_bp() -> void:
	var slot := clampi(_bp_slot.selected, 0, 2)
	var layout: Array = _last_blueprints[slot] if slot < _last_blueprints.size() else []
	if layout.is_empty():
		_bp_status.text = "槽位 %d 为空，请先在阵眼界面保存蓝图。" % (slot + 1)
		_bp_status.add_theme_color_override("font_color", Color("9c2947"))
		return
	var clean: Array = []
	for entry in layout:
		if entry is Dictionary:
			clean.append({"cell": int(entry.get("cell", -1)), "template_id": int(entry.get("template_id", 0))})
	var code := Codec.encode(clean, module_map)
	if code.is_empty():
		_bp_status.text = "导出失败：槽位 %d 含非法模块或超上限。" % (slot + 1)
		_bp_status.add_theme_color_override("font_color", Color("9c2947"))
		return
	_bp_input.text = code
	DisplayServer.clipboard_set(code)
	_bp_status.text = "已导出槽位 %d 并复制到剪贴板（%d 件模块）。" % [slot + 1, clean.size()]
	_bp_status.add_theme_color_override("font_color", BLUE)

func _on_import_bp() -> void:
	var slot := clampi(_bp_slot.selected, 0, 2)
	var raw := _bp_input.text.strip_edges()
	if raw.is_empty():
		raw = DisplayServer.clipboard_get().strip_edges()
		_bp_input.text = raw
	var res := Codec.decode(raw, module_map)
	if not bool(res.get("ok", false)):
		var err_map := {
			"BP_BAD_PREFIX": "须以 RLBP1: 开头",
			"BP_BAD_ENCODING": "编码字符非法",
			"BP_TRUNCATED": "代码不完整",
			"BP_BAD_LENGTH": "长度校验失败",
			"BP_BAD_CHECKSUM": "CRC16 校验未通过",
			"BP_BAD_CELL": "格位重复或越界",
			"BP_UNKNOWN_MODULE": "含未知模块 ID",
		}
		var err_code := str(res.get("code", ""))
		_bp_status.text = "导入失败：%s。" % str(err_map.get(err_code, err_code))
		_bp_status.add_theme_color_override("font_color", Color("9c2947"))
		return
	var layout: Array = res.get("layout", []) as Array
	blueprint_imported.emit(slot, layout)
	_bp_status.text = "已校验导入 %d 件模块至槽位 %d。" % [layout.size(), slot + 1]
	_bp_status.add_theme_color_override("font_color", Color("147a6a"))

func set_viewport_metrics(viewport_size: Vector2, insets: Dictionary) -> void:
	var avail_w := maxf(300.0, viewport_size.x - float(insets.get("left", 0)) - float(insets.get("right", 0)) - 20.0)
	var narrow := avail_w < 640.0
	_metrics_grid.columns = 2 if narrow else 4
	_relic_grid.columns = 2 if narrow else 4
	_paths_grid.columns = 2 if narrow else 4
	_slots_box.vertical = narrow
	_bp_row.vertical = narrow
	_footer_box.vertical = narrow
	super.set_viewport_metrics(viewport_size, insets)

func _disarm() -> void:
	_armed = false
	_reset.text = "重置档案"
	if _tech_toggle != null:
		_tech_toggle.button_pressed = false

func _request_reset() -> void:
	if _armed:
		_disarm()
		reset_confirmed.emit()
	else:
		_armed = true
		_reset.text = "再次点击确认清档"

func clear_collection() -> void:
	TutorialOverlay.reset_tutorial_seen()
	TutorialOverlay.merge_preferences({"secured_relics": {}, "build_waves": {}})

func _rebuild_relic_gallery(catalog: Dictionary) -> int:
	for ch in _relic_grid.get_children():
		_relic_grid.remove_child(ch)
		ch.queue_free()
	var ids: Array = relic_map.keys()
	ids.sort()
	var owned_count := 0
	for raw_id in ids:
		var rid := int(raw_id)
		var rdef: Dictionary = relic_map[raw_id]
		var entry: Variant = catalog.get(str(rid), null)
		var collected := false
		var count := 0
		if entry is Dictionary:
			collected = bool(entry.get("collected", int(entry.get("count", 1)) > 0))
			count = int(entry.get("count", 1 if collected else 0))
		elif entry is bool:
			collected = entry
			count = 1 if collected else 0
		elif entry is int or entry is float:
			count = int(entry)
			collected = count > 0
		if collected:
			owned_count += 1
		var tile := card(_relic_grid, 8)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		tile.add_child(top)
		var icon := TextureRect.new()
		icon.texture = RelicArt.relic_tex(rid)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32, 32)
		icon.modulate = Color.WHITE if collected else Color(0.55, 0.58, 0.65, 0.55)
		top.add_child(icon)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		top.add_child(info)
		label(info, str(rdef.get("short_name", rdef.get("name", "奇物"))), 13, INK if collected else SLATE)
		var badge_txt := ("已带出 ×%d" % count) if (collected and count > 1) else ("已归档" if collected else "未带出")
		label(info, badge_txt, 11, BLUE if collected else Color("7c8ca8"))
		var desc := label(tile, str(rdef.get("desc", "深渊出土奇物，带出后录入档案。")) if collected else "撤离或保险抢救成功后点亮档案。", 11, SLATE)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.max_lines_visible = 2
	return owned_count

func inspect(snapshot: Dictionary) -> void:
	var prefs := TutorialOverlay._preferences()
	var catalog: Dictionary = prefs.get("secured_relics", {})
	var waves: Dictionary = prefs.get("build_waves", {})
	var owned := _rebuild_relic_gallery(catalog)
	_collection.text = "奇物图鉴  %d / %d     //     本机图鉴记录" % [owned, relic_map.size()]
	for i in _milestones.size():
		var best := int(waves.get(Guide.PATHS[i], 0))
		_milestones[i].text = "W%02d   已达成" % best if best > 0 else "等待首次过关"
		_milestones[i].add_theme_color_override("font_color", BLUE if best > 0 else SLATE)
	var saved := PlatformAdapter.load_state_dict()
	var time := int(saved.get("updated_unix", 0))
	var stamp := "尚无记录"
	if time > 0:
		stamp = Time.get_datetime_string_from_unix_time(time, true) + " UTC"
	_timestamp.text = "本机档案    ·    上次归档  " + stamp
	_storage.text = "存储：%s    /    %s    /    SaveV%d" % [
		PlatformAdapter.get_platform_tag(), PlatformAdapter.SAVE_PATH, int(saved.get("save_version", 3))]
	var stats: Dictionary = snapshot.get("stats", {})
	var values := [
		int(stats.get("runs_started", 0)), int(stats.get("runs_extracted", 0)), int(stats.get("runs_failed", 0)),
		int(stats.get("highest_wave_cleared", 0)), int(stats.get("relics_extracted_total", 0)),
		int(snapshot.get("currency_essence", 0)), "Lv.%d" % int(snapshot.get("meta_level", 0)),
		"%d 格" % (snapshot.get("unlocked_cells", []) as Array).size(),
	]
	for i in _values.size():
		_values[i].text = str(values[i])
	_last_blueprints = (snapshot.get("blueprints", [[], [], []]) as Array).duplicate(true)
	for i in _slots.size():
		var count: int = (_last_blueprints[i] as Array).size() if i < _last_blueprints.size() else 0
		_slots[i].text = "槽位 %d    /    %s" % [i + 1, "已归档 %d 件模块" % count if count else "空槽"]
	_hash.text = "状态校验    /    " + str(snapshot.get("state_hash", ""))
	_bp_status.text = "支持 RLBP1 紧凑分享码导入与导出。"
	_bp_status.add_theme_color_override("font_color", SLATE)
	present()
