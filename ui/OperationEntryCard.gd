class_name OperationEntryCard
extends Control
## Non-blocking Hypergryph / Arknights tactical operation entry banner powered by
## AE 2024 16bpc ae_operation_stamp.png reticle lock + StudioKit foley.

const STAMP_TEX := preload("res://assets/vfx/transitions/ae_operation_stamp.png")
const COLS := 6
const ROWS := 3
const TOTAL := 18
const CELL := 256.0
const TOTAL_DUR := 1.42

const OBSIDIAN := Color("0b0f17")
const BONE := Color("f3f1eb")
const SLATE := Color("b4bfd0")
const KLEIN := Color("0e2eff")
const BRASS := Color("d1a453")
const VERMILION := Color("cf2e3b")

var _active := false
var _elapsed := 0.0
var _code := "S01"
var _title := ""
var _sub := ""
var _tag := "OPERATION"
var _accent := KLEIN
var _reduced := false
var _font_bold := FontVariation.new()
var _font_meta := FontVariation.new()


func _ready() -> void:
	name = "OperationEntryCard"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 25
	_font_bold.base_font = ThemeFactory.TYPEFACE
	_font_bold.variation_embolden = 0.62
	_font_bold.spacing_glyph = 2
	_font_meta.base_font = ThemeFactory.TYPEFACE
	_font_meta.variation_embolden = 0.25
	_font_meta.spacing_glyph = 3
	hide()
	set_process(false)


func show_operation(stage_code: String, stage_name: String, wave_count: int, boss_stage: bool, endless: bool, reduced := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_code = "∞" if endless else stage_code.replace("S", "")
	_title = stage_name
	_sub = "全武装解封 · 无限波次冲榜" if endless else ("%02d 波次 · %s" % [wave_count, "高危首领区域" if boss_stage else "标准作战区"])
	_tag = "ENDLESS // 无限深渊" if endless else ("HAZARD // BOSS OP" if boss_stage else "OPERATION // " + stage_code)
	_accent = BRASS if endless else (VERMILION if boss_stage else KLEIN)
	_reduced = reduced
	_elapsed = 0.0
	_active = true
	show()
	AudioManager.play_sfx("sfx_op_stamp", 0.94 if boss_stage else 1.0, -2.0, "hero")
	set_process(true)
	queue_redraw()


func dismiss_instant() -> void:
	_active = false
	set_process(false)
	hide()


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var cap := 0.36 if _reduced else TOTAL_DUR
	if _elapsed >= cap:
		dismiss_instant()
		return
	queue_redraw()


func _draw() -> void:
	if not _active or size.x < 100.0 or size.y < 100.0:
		return
	var dur := 0.36 if _reduced else TOTAL_DUR
	var enter := 1.0 if _reduced else (1.0 - pow(1.0 - clampf(_elapsed / 0.20, 0.0, 1.0), 3.0))
	var exit_a := 1.0 - smoothstep(dur - 0.30, dur, _elapsed)
	var alpha := clampf(enter * exit_a, 0.0, 1.0)
	var band_h := clampf(size.y * 0.145, 68.0, 108.0)
	var cy := roundf(size.y * 0.36)
	var half := band_h * 0.5
	var slide := 0.0 if _reduced else (1.0 - enter) * -32.0
	var rect := Rect2(0.0, cy - half, size.x, band_h)

	# Full-bleed razor editorial carbon band (subtle opacity so live combat world stays visible!)
	draw_rect(rect, Color(OBSIDIAN, 0.84 * alpha))
	draw_line(Vector2(0.0, rect.position.y), Vector2(size.x, rect.position.y), Color(BONE, 0.26 * alpha), 1.0)
	draw_line(Vector2(0.0, rect.end.y), Vector2(size.x, rect.end.y), Color(BONE, 0.22 * alpha), 1.0)
	# Sweeping razor accent bar along top edge
	var bar_w := size.x * (1.0 if _reduced else clampf(_elapsed / 0.28, 0.0, 1.0))
	draw_rect(Rect2(0.0, rect.position.y, bar_w, 2.5), Color(_accent, alpha))

	# Giant low-opacity ghost numeral on left margin
	var ghost_x := roundf(size.x * 0.08 + slide * 0.5)
	var g_sz := int(band_h * 1.18)
	draw_string(_font_bold, Vector2(ghost_x, rect.end.y + 8.0), _code, HORIZONTAL_ALIGNMENT_LEFT, -1, g_sz, Color(BONE, 0.08 * alpha))

	# AE 2024 16bpc optical reticle lock behind title block
	if not _reduced and _elapsed < 0.72:
		var sp := clampf(_elapsed / 0.60, 0.0, 0.999)
		var frame := mini(int(floor(sp * float(TOTAL))), TOTAL - 1)
		var c := frame % COLS
		var r := int(floor(float(frame) / float(COLS)))
		var src := Rect2(float(c) * CELL, float(r) * CELL, CELL, CELL)
		var ssz := band_h * 1.85
		var center := Vector2(size.x * 0.22, cy)
		draw_texture_rect_region(STAMP_TEX, Rect2(center - Vector2.ONE * ssz * 0.5, Vector2.ONE * ssz), src, Color(_accent.lerp(BONE, 0.55), 0.78 * exit_a))

	# Crisp asymmetric typography lockup
	var tx := roundf(size.x * 0.16 + slide)
	var tag_sz := 10 if size.x >= 680.0 else 9
	var title_sz := 28 if size.x >= 680.0 else 20
	draw_string(_font_meta, Vector2(tx, rect.position.y + band_h * 0.30), _tag, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.68, tag_sz, Color(_accent.lerp(BONE, 0.35), alpha))
	draw_string(_font_bold, Vector2(tx, rect.position.y + band_h * 0.76), _title, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.64, title_sz, Color(BONE, alpha))

	# Right-aligned telemetry + registration crosshair
	var rx := size.x * 0.90
	draw_string(_font_meta, Vector2(0.0, cy + 5.0), _sub, HORIZONTAL_ALIGNMENT_RIGHT, rx, maxi(10, tag_sz + 1), Color(SLATE, alpha * 0.95))
	var ch := Vector2(size.x * 0.935, cy)
	draw_line(ch + Vector2(-7, 0), ch + Vector2(7, 0), Color(BONE, 0.45 * alpha), 1.0)
	draw_line(ch + Vector2(0, -7), ch + Vector2(0, 7), Color(BONE, 0.45 * alpha), 1.0)
