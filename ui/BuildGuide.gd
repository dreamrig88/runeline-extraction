extends RefCounted
## Name active play styles from real powered links. A stored, disconnected tower never counts.
const PATHS := ["棱镜激光", "传导雷链", "散射压制", "深潜精炼"]


static func path(id: int) -> String:
	match id:
		200201, 200205, 200101, 200104, 200003: return PATHS[0]
		200203, 200105: return PATHS[1]
		200202, 200204, 200206, 200102, 200106: return PATHS[2]
		200001, 200002: return "通用供能"
	return PATHS[3]


static func active(snapshot: Dictionary) -> PackedStringArray:
	var items := {}
	var result := PackedStringArray()
	for item in snapshot.grid:
		items[item.cell] = item.template_id
	for link in snapshot.links:
		if link.kind != "BUFF_TURRET" and link.kind != "REFINE_RELIC":
			continue
		var title := path(items[link.to_cell])
		if title not in result:
			result.append(title)
	return result


static func preview(hint: Dictionary) -> String:
	var c := int(hint.get("cell", -1))
	if c < 0:
		return "暂无增益落点，可先暂存"
	var gain := PackedStringArray()
	if hint.gain > 0:
		gain.append("精炼 +%d" % hint.gain)
	if hint.pair > 0:
		gain.append("成双 +%d" % hint.pair)
	if hint.dps != 0:
		gain.append("DPS %+.1f" % (hint.dps / 1000.0))
	if hint.splash != hint.dps and hint.splash != 0:
		gain.append("群伤 %+.1f" % (hint.splash / 1000.0))
	if hint.gain < 0:
		gain.append("精炼 %d" % hint.gain)
	return "%s %s%d   %s" % ["换入" if hint.replace else "放入", char(65 + c % 8), c / 8 + 1, "  ".join(gain)]


static func decorate(button: Button, hint: Dictionary, reward: bool, snapshot := {}, modules := {}) -> void:
	if hint.is_empty():
		return
	var column := button.get_meta(&"labels", null) as VBoxContainer
	if not column:
		# Reward cards can also be constructed by the original M1 card factory.
		column = button.find_children("*", "VBoxContainer", true, false).front() as VBoxContainer
	var linked := int(hint.cell) >= 0
	var title := path(hint.template_id)
	var note := preview(hint)
	if reward and snapshot.has("unlocked_cells"):
		var row := column.get_parent() as HBoxContainer
		row.add_theme_constant_override("separation", 8)
		var description := column.get_child(-1) as Label
		if description:
			description.add_theme_font_size_override("font_size", 15)
		# Replace the trailing offer number with the actual current layout.
		var arrow := row.get_child(-1) as Label
		if arrow:
			arrow.hide()
		row.add_child(preload("res://ui/RewardDiagram.gd").new(snapshot, hint.cell))
		if linked and hint.replace:
			for item in snapshot.grid:
				if item.cell == hint.cell:
					note = note.replace("换入", "换下%s ·" % modules[item.template_id].name)
					break
	button.tooltip_text += "\n%s  /  %s" % [title, note]
	var badge := Label.new()
	badge.text = ("协同 · " if linked else "") + title
	if reward:
		badge.text = note if linked else (title + "   /   " + note)
	badge.add_theme_font_size_override("font_size", 15 if reward else 11)
	badge.add_theme_color_override("font_color", ThemeFactory.COL_KLEIN if linked else ThemeFactory.COL_MUTED)
	if linked:
		badge.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_KLEIN_TINT, ThemeFactory.COL_KLEIN, 0, 0, 1))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if reward:
		badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(badge)


static func record_wave(snapshot: Dictionary) -> void:
	var milestones: Dictionary = TutorialOverlay._preferences().get("build_waves", {})
	var changed := false
	for title in active(snapshot):
		if snapshot.completed_waves > int(milestones.get(title, 0)):
			milestones[title] = snapshot.completed_waves
			changed = true
	if changed:
		TutorialOverlay.merge_preferences({"build_waves": milestones})


static func record_relics(snapshot: Dictionary, secured: Array) -> void:
	var catalog: Dictionary = TutorialOverlay._preferences().get("secured_relics", {})
	var count := catalog.size()
	for item in snapshot.grid:
		if item.kind == "RELIC" and item.instance_id in secured:
			catalog[str(item.template_id)] = true
	if catalog.size() != count:
		TutorialOverlay.merge_preferences({"secured_relics": catalog})
