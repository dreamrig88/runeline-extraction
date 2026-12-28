class_name BenchTrayPanel
extends RefCounted
## Specimen card factory and bottom bench tray controller extracted from scenes/Main.gd (M1-3).

const TEX_BENCH_EMPTY: Texture2D = preload("res://assets/art/board_c/bench_slot_empty.png")

class IconSlotWell extends Control:
	var _shadow_alpha := 0.42
	func setup(sz: float, is_relic: bool) -> void:
		custom_minimum_size = Vector2.ONE * sz
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shadow_alpha = 0.34 if is_relic else 0.46
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.11, 0.18, 0.14))
		draw_rect(r, Color(0.10, 0.14, 0.22, 0.32), false, 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.84)
		var rx := size.x * 0.34
		var ry := maxf(2.6, size.y * 0.085)
		draw_set_transform(c, 0.0, Vector2(rx, ry))
		draw_circle(Vector2.ZERO, 1.32, Color(0.05, 0.07, 0.12, _shadow_alpha * 0.32))
		draw_circle(Vector2.ZERO, 0.92, Color(0.05, 0.07, 0.12, _shadow_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _make_empty_slot_style() -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX_BENCH_EMPTY
	sb.texture_margin_left = 14.0
	sb.texture_margin_right = 14.0
	sb.texture_margin_top = 12.0
	sb.texture_margin_bottom = 12.0
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	sb.modulate_color = Color(0.76, 0.83, 0.94, 0.92)
	return sb

var first_relic_card: Button = null

var _bench_box: HBoxContainer
var _bench_hint_lbl: Label
var _grid_board: RuneGridBoard
var _module_map: Dictionary = {}
var _relic_map: Dictionary = {}
var _render_key := ""

func configure(
		bench_box: HBoxContainer, bench_hint_lbl: Label, grid_board: RuneGridBoard,
		module_map: Dictionary, relic_map: Dictionary) -> void:
	_bench_box = bench_box
	_bench_hint_lbl = bench_hint_lbl
	_grid_board = grid_board
	_module_map = module_map
	_relic_map = relic_map

func invalidate() -> void:
	_render_key = ""

func refresh(bench: Array, is_prep: bool, selected_bench_id: int, on_toggle: Callable) -> void:
	var key_parts := PackedStringArray([str(is_prep), str(_grid_board._combat), str(selected_bench_id), str(_grid_board.build_hints.hash())])
	for b in bench:
		key_parts.append("%d:%d:%d:%d:%d:%d" % [
			int(b["instance_id"]), int(b["template_id"]),
			int(b.get("refine_stacks", 0)), int(bool(b.get("cracked", false))),
			int(b.get("loadout_uid", 0)), int(bool(b.get("loadout_insured", false)))])
	var new_key := "|".join(key_parts)
	if new_key == _render_key:
		return
	_render_key = new_key

	first_relic_card = null
	for child in _bench_box.get_children():
		_bench_box.remove_child(child)
		child.queue_free()

	var unplaced_relics := 0
	for b in bench:
		if str(b.get("kind", "")) == "RELIC":
			unplaced_relics += 1

	if unplaced_relics > 0:
		_bench_hint_lbl.text = "  暂存栏　·　%d 件奇物未上阵，无法带出  " % unplaced_relics
		_bench_hint_lbl.add_theme_color_override("font_color", Color("ffe6e9"))
		_bench_hint_lbl.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("5a1722"), ThemeFactory.COL_CRIMSON, 0, 1, 2))
	else:
		_bench_hint_lbl.text = "  暂存栏　·　%d 件组件" % bench.size()
		_bench_hint_lbl.add_theme_color_override("font_color", Color("e6edf7"))
		_bench_hint_lbl.remove_theme_stylebox_override("normal")

	if bench.is_empty():
		var empty := Label.new()
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 66
		empty.text = "暂存栏空置" if _grid_board._combat else "暂存栏空置    ·    点选阵眼组件后可卸回，或用鼠标右键直接收回"
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color("d5dfee"))
		empty.add_theme_stylebox_override("normal", _make_empty_slot_style())
		_bench_box.add_child(empty)

	# Keep unplaced loot in view without reordering the simulation bench.
	var ordered := bench.filter(func(item: Dictionary) -> bool: return item.kind == "RELIC")
	ordered.append_array(bench.filter(func(item: Dictionary) -> bool: return item.kind != "RELIC"))
	var icon_fn := func(tid: int) -> Texture2D: return _grid_board.get_icon_for_template(tid)
	for b in ordered:
		var iid := int(b["instance_id"])
		var tid := int(b["template_id"])
		var kind := str(b["kind"])
		var btn := make_specimen_card(b, -1, iid == selected_bench_id, _module_map, _relic_map, icon_fn)
		if kind == "RELIC" and first_relic_card == null:
			first_relic_card = btn
		btn.disabled = not is_prep
		if is_prep:
			preload("res://ui/BuildGuide.gd").decorate(btn, _grid_board.build_hints.get(iid, {}), false)
			_grid_board.bind_card(btn, b)
		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled:
				AudioManager.play_ui_hover()
		)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			if on_toggle.is_valid():
				on_toggle.call(iid, tid, kind)
		)
		_bench_box.add_child(btn)

static func _specimen_stat(m: Dictionary) -> String:
	match m.role:
		"TIER_0_SOURCE":
			if int(m.start_wave_wall_cost) > 0:
				return "献祭%dHP" % int(m.start_wave_wall_cost)
			return "通电%d格" % int(m.power_reach)
		"TIER_1_REFINER":
			return "+%d层" % int(m.refine_stacks_per_wave)
		"TIER_1_CATALYST":
			for key in ["haste", "armor_pen", "crit_dmg", "slow", "dmg_bonus"]:
				var value := int(m.get("aura_%s_milli" % key, 0))
				if value > 0:
					var unit: String = {"haste": "急速", "armor_pen": "穿甲", "crit_dmg": "暴伤", "slow": "减速", "dmg_bonus": "伤"}[key]
					return "%s%d%%" % [unit, value / 10]
		"TIER_2_TURRET":
			if int(m.slow_milli) > 0:
				return "减速%d%%" % (int(m.slow_milli) / 10)
			if int(m.kill_ramp_dmg_milli) > 0:
				return "击杀成长"
			if m.code == "ARC_COIL_SPIRE":
				return "%d链电" % int(m.splash_targets)
			if int(m.splash_targets) > 1:
				return "%d目标" % int(m.splash_targets)
			return "单发%d" % int(m.base_damage)
	return ""

static func _card_label(parent: Control, caption: String, pixels: int, ink: Color, paper := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", ink)
	if paper.a > 0.0:
		label.add_theme_stylebox_override("normal", ThemeFactory.make_box(paper, paper, 0, 0, 2))
	return label

static func make_specimen_card(
		item: Dictionary, offer: int, selected: bool,
		module_map: Dictionary, relic_map: Dictionary, icon_provider: Callable) -> Button:
	var reward := offer >= 0
	var tid := int(item.template_id)
	var relic: bool = item.kind == "RELIC"
	var cracked := bool(item.get("cracked", false))
	var spec: Dictionary = relic_map[tid] if relic else module_map[tid]
	var role := "奇物"
	var stripe := ThemeFactory.COL_CRIMSON if cracked else ThemeFactory.COL_OCHRE
	var stat: String
	if relic:
		var bonus := int(item.get("refine_stacks", 0)) * int(spec.refine_bonus_per_stack_milli)
		stat = "碎裂折半" if cracked else "估%d" % (int(spec.base_value) * (1000 + bonus) / 1000)
	else:
		match spec.role:
			"TIER_0_SOURCE":
				role = "产源"
				stripe = ThemeFactory.COL_KLEIN
			"TIER_1_CATALYST":
				role = "催化"
				stripe = ThemeFactory.COL_TEAL
			"TIER_1_REFINER":
				role = "精炼"
				stripe = ThemeFactory.COL_OCHRE
			"TIER_2_TURRET":
				role = "炮台"
				stripe = ThemeFactory.COL_INK
		stat = _specimen_stat(spec)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 102) if reward else Vector2(140, 68)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if reward else Control.SIZE_SHRINK_BEGIN
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = str(spec.desc)
	var paper := ThemeFactory.COL_PAPER_CARD
	if relic:
		paper = ThemeFactory.COL_CRIMSON_BG if cracked else ThemeFactory.COL_OCHRE_BG
	var blue := ThemeFactory.COL_KLEIN
	var ink := ThemeFactory.COL_INK
	var tint := ThemeFactory.COL_KLEIN_TINT
	var norm_var := ("relic_cracked" if cracked else "relic") if relic else "light"
	var hov_var := ("relic_cracked_hover" if cracked else "relic_hover") if relic else "light_hover"
	var norm_sb := TechChrome.make_chamfer(norm_var if not selected else hov_var, 7.0, Vector2(4, 3), blue if selected else stripe)
	norm_sb.fill_color = (paper.lerp(tint, 0.20) if relic else tint) if selected else paper
	if selected:
		norm_sb.border_width = 2.0
		norm_sb.border_color = blue
	var hov_sb := TechChrome.make_chamfer(hov_var, 7.0, Vector2(4, 3), blue)
	btn.add_theme_stylebox_override("normal", norm_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", TechChrome.make_chamfer("klein", 7.0, Vector2(4, 3), Color("8ae6ff")))
	btn.add_theme_stylebox_override("disabled", TechChrome.make_chamfer("disabled", 7.0, Vector2(4, 3)))

	var row := HBoxContainer.new()
	btn.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.add_theme_constant_override("separation", 12 if reward else 5)
	var rule := ColorRect.new()
	rule.color = stripe
	rule.custom_minimum_size.x = 4
	row.add_child(rule)
	var icon_sz := 58.0 if reward else 42.0
	var well := IconSlotWell.new()
	well.setup(icon_sz, relic)
	row.add_child(well)
	var icon := TextureRect.new()
	icon.texture = icon_provider.call(tid) as Texture2D
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	icon.offset_bottom = -3.0
	well.add_child(icon)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 5 if reward else 2)
	row.add_child(column)
	btn.set_meta(&"labels", column)
	var badge_ink := ThemeFactory.COL_GOLD_BRIGHT if stripe == ThemeFactory.COL_OCHRE else stripe
	if reward:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		column.add_child(line)
		ThemeFactory.heading(_card_label(line, spec.name, 17, ink), 17)
		_card_label(line, "  %s  " % role, 12, Color.WHITE, badge_ink)
		_card_label(line, "  %s  " % stat, 12, ink, ThemeFactory.COL_STONE)
		var desc := _card_label(column, str(spec.desc).rsplit("】", true, 1)[-1], 13, ThemeFactory.COL_INK_SOFT)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card_label(row, "0%d → " % (offer + 1), 15, blue)
	else:
		var luid := int(item.get("loadout_uid", 0))
		if not relic and luid > 0:
			var lins := bool(item.get("loadout_insured", false))
			btn.custom_minimum_size.x = 198.0 if lins else 182.0
			var title_row := HBoxContainer.new()
			title_row.add_theme_constant_override("separation", 4)
			column.add_child(title_row)
			ThemeFactory.heading(_card_label(title_row, spec.name, 14, ink), 14)
			var badge := Label.new()
			badge.name = "LoadoutBadge"
			badge.text = "战备·保" if lins else "战备"
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.add_theme_font_size_override("font_size", 11)
			badge.add_theme_color_override("font_color", Color("f5c451") if lins else Color("e0f2ff"))
			badge.add_theme_stylebox_override("normal", ThemeFactory.make_box(
				Color("2a1d08") if lins else Color("10245c"),
				Color("d4982a") if lins else Color("38b6ff"), 0, 1, 2))
			title_row.add_child(badge)
			btn.tooltip_text += "\n[局前战备 · 已投保（失守赔50% · 仍遗失）]" if lins else "\n[局前战备 · 撤离15%维修 · 失守遗失]"
		else:
			ThemeFactory.heading(_card_label(column, spec.name, 14, ink), 14)
		_card_label(column, "%s·%s" % [role, stat], 11, Color.WHITE, badge_ink)
	return btn
