extends Node
## Cross-platform adapter for Windows / Web (TapTap H5) / Android APK.
## Owns persistent SaveV1 I/O, Android back-button signal, and safe-area geometry.

signal back_requested

const SAVE_PATH := "user://save_v1.json"
const SAVE_TMP_PATH := "user://save_v1.tmp"

func _ready() -> void:
	get_tree().set_auto_accept_quit(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_requested.emit()

func get_platform_tag() -> String:
	if OS.has_feature("web"):
		return "WEB_H5"
	if OS.has_feature("android"):
		return "ANDROID_APK"
	return "DESKTOP_" + OS.get_name().to_upper()

const DESIGN_LANDSCAPE := Vector2(1280.0, 720.0)
const DESIGN_PORTRAIT := Vector2(540.0, 960.0)

static func is_portrait_size(pixels: Vector2) -> bool:
	return pixels.x > 0.0 and pixels.y > pixels.x * 1.05

# Safe rectangles from the display are physical pixels. Web CSS reports fractions
# so devicePixelRatio, page zoom and Godot's internal canvas resolution can differ.
func get_safe_area_insets() -> Dictionary:
	var window := get_window()
	var pixels := Vector2(DisplayServer.window_get_size())
	if pixels.x <= 1.0 or pixels.y <= 1.0:
		pixels = Vector2(window.size)
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if OS.has_feature("web"):
		safe = Rect2(Vector2.ZERO, pixels)
		var js_window = JavaScriptBridge.get_interface("window")
		if js_window and js_window.runelineSafeArea:
			var edges = js_window.runelineSafeArea()
			var begin := Vector2(float(edges[0]), float(edges[1])) * pixels
			safe = Rect2(begin, pixels - begin - Vector2(float(edges[2]), float(edges[3])) * pixels)
	elif not OS.has_feature("mobile"):
		# Desktop work areas are monitor-relative, not window-relative.
		safe = Rect2(Vector2.ZERO, pixels)
	var layout := safe_layout(pixels, safe)
	if not is_equal_approx(window.content_scale_factor, layout.factor):
		window.content_scale_factor = layout.factor
	return layout

static func safe_layout(pixels: Vector2, safe: Rect2) -> Dictionary:
	var portrait := is_portrait_size(pixels)
	var design := DESIGN_PORTRAIT if portrait else DESIGN_LANDSCAPE
	safe = safe.intersection(Rect2(Vector2.ZERO, pixels))
	if not safe.has_area() or pixels.x <= 0.0 or pixels.y <= 0.0:
		return {"top": 0, "bottom": 0, "left": 0, "right": 0, "factor": 1.0, "portrait": portrait, "design": design}
	var base := minf(pixels.x / DESIGN_LANDSCAPE.x, pixels.y / DESIGN_LANDSCAPE.y)
	var fit := minf(safe.size.x / design.x, safe.size.y / design.y)
	return {
		"top": ceili(safe.position.y / fit),
		"bottom": ceili((pixels.y - safe.end.y) / fit),
		"left": ceili(safe.position.x / fit),
		"right": ceili((pixels.x - safe.end.x) / fit),
		"factor": fit / base,
		"portrait": portrait,
		"design": design,
	}

func load_json_resource(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		push_error("Missing JSON resource: %s" % res_path)
		return {}
	var text := FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid JSON root in: %s" % res_path)
		return {}
	return parsed

func save_state_dict(payload: Dictionary) -> bool:
	var text := JSON.stringify(payload, "  ")
	if OS.has_feature("web"):
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(text)
		f.close()
		return true

	var tmp := FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if tmp == null:
		return false
	tmp.store_string(text)
	tmp.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(SAVE_TMP_PATH),
		ProjectSettings.globalize_path(SAVE_PATH)
	)
	return err == OK

func load_state_dict() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		backup_corrupt_save()
		return {}
	return parsed

func backup_corrupt_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var bf := FileAccess.open("user://save_v1.corrupt.json", FileAccess.WRITE)
	if bf != null:
		bf.store_string(text)
		bf.close()
