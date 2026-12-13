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

func get_safe_area_insets() -> Dictionary:
	var win_size := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win_size.x <= 0 or win_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return {"top": 0, "bottom": 0, "left": 0, "right": 0}
	return {
		"top": maxi(0, safe.position.y),
		"bottom": maxi(0, win_size.y - (safe.position.y + safe.size.y)),
		"left": maxi(0, safe.position.x),
		"right": maxi(0, win_size.x - (safe.position.x + safe.size.x)),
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
