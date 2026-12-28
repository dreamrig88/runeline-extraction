extends Node
## Cross-platform adapter for Windows / Web (TapTap H5) / Android APK.
## Owns hardened SaveV1 I/O (atomic tmp+flush+rename, rolling .bak, Web localStorage mirror),
## import/export backup helpers, Android back-button signal, and safe-area geometry.

signal back_requested

const SAVE_PATH := "user://save_v1.json"
const SAVE_TMP_PATH := "user://save_v1.tmp"
const SAVE_BAK_PATH := "user://save_v1.bak.json"
const SAVE_BAK_TMP_PATH := "user://save_v1.bak.tmp"
const SAVE_CORRUPT_PREFIX := "user://save_v1.corrupt."
const WEB_LS_KEY := "runeline_save_v1"
const WEB_LS_BAK_KEY := "runeline_save_v1_bak"

const DESIGN_LANDSCAPE := Vector2(1280.0, 720.0)
const DESIGN_PORTRAIT := Vector2(540.0, 960.0)

var last_load_status := "MISSING"
var last_load_error := ""
var last_save_error := ""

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
	var parsed := _try_parse_dict(text)
	if not bool(parsed.get("ok", false)):
		push_error("Invalid JSON in %s: %s" % [res_path, str(parsed.get("error", ""))])
		return {}
	return parsed.get("data", {}) as Dictionary

func get_last_load_status() -> String:
	return last_load_status

func get_last_load_error() -> String:
	return last_load_error

func get_last_save_error() -> String:
	return last_save_error

static func _try_parse_dict(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {"ok": false, "error": "empty save payload", "data": {}}
	var parser := JSON.new()
	var err := parser.parse(text)
	if err != OK:
		return {
			"ok": false,
			"error": "JSON parse error line %d: %s" % [parser.get_error_line(), parser.get_error_message()],
			"data": {},
		}
	if typeof(parser.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "JSON root is not a Dictionary", "data": {}}
	return {"ok": true, "error": "", "data": parser.data as Dictionary}

func _read_file_checked(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "text": "", "error": "open error %d" % FileAccess.get_open_error()}
	var text := f.get_as_text()
	var err := f.get_error()
	f.close()
	if err != OK and err != ERR_FILE_EOF:
		return {"ok": false, "text": "", "error": "read error %d" % err}
	return {"ok": true, "text": text, "error": ""}

func _write_file_checked(path: String, text: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		var open_err := FileAccess.get_open_error()
		return open_err if open_err != OK else ERR_CANT_OPEN
	f.store_string(text)
	f.flush()
	var write_err := f.get_error()
	f.close()
	return write_err

func _write_atomic_file(target_path: String, tmp_path: String, text: String) -> Error:
	var err := _write_file_checked(tmp_path, text)
	if err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return err
	var rename_err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(target_path)
	)
	if rename_err != OK and FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	return rename_err

func _roll_backup() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var prev := _read_file_checked(SAVE_PATH)
	if not bool(prev.get("ok", false)):
		return
	var prev_text := str(prev.get("text", ""))
	if not bool(_try_parse_dict(prev_text).get("ok", false)):
		return
	if OS.has_feature("web"):
		_write_file_checked(SAVE_BAK_PATH, prev_text)
	else:
		_write_atomic_file(SAVE_BAK_PATH, SAVE_BAK_TMP_PATH, prev_text)

func _web_ls_set(key: String, value: String) -> String:
	if not OS.has_feature("web"):
		return ""
	var js_win = JavaScriptBridge.get_interface("window")
	if js_win == null:
		return "window unavailable"
	js_win.set("__rl_ls_k", key)
	js_win.set("__rl_ls_v", value)
	var res: Variant = JavaScriptBridge.eval(
		"(function(){try{window.localStorage.setItem(window.__rl_ls_k,window.__rl_ls_v);return '';}catch(e){return String(e);}finally{delete window.__rl_ls_k;delete window.__rl_ls_v;}})()"
	)
	return "" if res == null else str(res)

func _web_ls_get(key: String) -> String:
	if not OS.has_feature("web"):
		return ""
	var js_win = JavaScriptBridge.get_interface("window")
	if js_win == null:
		return ""
	js_win.set("__rl_ls_k", key)
	var res: Variant = JavaScriptBridge.eval(
		"(function(){try{var v=window.localStorage.getItem(window.__rl_ls_k);return v===null?'':String(v);}catch(e){return '';}finally{delete window.__rl_ls_k;}})()"
	)
	return "" if res == null else str(res)

func _web_ls_remove(key: String) -> void:
	if not OS.has_feature("web"):
		return
	var js_win = JavaScriptBridge.get_interface("window")
	if js_win == null:
		return
	js_win.set("__rl_ls_k", key)
	JavaScriptBridge.eval(
		"(function(){try{window.localStorage.removeItem(window.__rl_ls_k);}catch(e){}finally{delete window.__rl_ls_k;}})()"
	)

func save_state_dict(payload: Dictionary) -> bool:
	var text := JSON.stringify(payload, "  ")
	last_save_error = ""
	_roll_backup()
	if OS.has_feature("web"):
		var fs_err := _write_file_checked(SAVE_PATH, text)
		var prev_ls := _web_ls_get(WEB_LS_KEY)
		if not prev_ls.is_empty() and bool(_try_parse_dict(prev_ls).get("ok", false)):
			_web_ls_set(WEB_LS_BAK_KEY, prev_ls)
		var ls_err := _web_ls_set(WEB_LS_KEY, text)
		if fs_err != OK and not ls_err.is_empty():
			last_save_error = "fs_err=%d; ls_err=%s" % [fs_err, ls_err]
			return false
		if fs_err != OK:
			last_save_error = "fs_err=%d (mirrored to localStorage)" % fs_err
		elif not ls_err.is_empty():
			last_save_error = "ls_err=%s" % ls_err
		return true

	var err := _write_atomic_file(SAVE_PATH, SAVE_TMP_PATH, text)
	if err != OK:
		last_save_error = "atomic save failed (err=%d)" % err
		return false
	return true

func _restore_primary(text: String) -> void:
	if OS.has_feature("web"):
		_write_file_checked(SAVE_PATH, text)
		_web_ls_set(WEB_LS_KEY, text)
	else:
		_write_atomic_file(SAVE_PATH, SAVE_TMP_PATH, text)

func _finish_load(status: String, data: Dictionary, err: String, source: String) -> Dictionary:
	last_load_status = status
	last_load_error = err
	return {"status": status, "data": data, "error": err, "source": source}

func load_state_with_status() -> Dictionary:
	var primary_corrupt := false
	var primary_error := ""
	if FileAccess.file_exists(SAVE_PATH):
		var raw := _read_file_checked(SAVE_PATH)
		if bool(raw.get("ok", false)):
			var parsed := _try_parse_dict(str(raw.get("text", "")))
			if bool(parsed.get("ok", false)):
				return _finish_load("OK", parsed.get("data", {}) as Dictionary, "", "PRIMARY")
			primary_corrupt = true
			primary_error = str(parsed.get("error", "corrupt JSON"))
		else:
			primary_corrupt = true
			primary_error = str(raw.get("error", "read failed"))
		backup_corrupt_save()

	if OS.has_feature("web"):
		var ls_text := _web_ls_get(WEB_LS_KEY)
		if not ls_text.is_empty():
			var ls_parsed := _try_parse_dict(ls_text)
			if bool(ls_parsed.get("ok", false)):
				_restore_primary(ls_text)
				var note := primary_error if primary_corrupt else "recovered from localStorage mirror"
				return _finish_load("RECOVERED_BAK", ls_parsed.get("data", {}) as Dictionary, note, "WEB_LS")

	if FileAccess.file_exists(SAVE_BAK_PATH):
		var bak_raw := _read_file_checked(SAVE_BAK_PATH)
		if bool(bak_raw.get("ok", false)):
			var bak_text := str(bak_raw.get("text", ""))
			var bak_parsed := _try_parse_dict(bak_text)
			if bool(bak_parsed.get("ok", false)):
				_restore_primary(bak_text)
				var note := primary_error if primary_corrupt else "recovered from rolling .bak.json"
				return _finish_load("RECOVERED_BAK", bak_parsed.get("data", {}) as Dictionary, note, "BACKUP")

	if OS.has_feature("web"):
		var ls_bak := _web_ls_get(WEB_LS_BAK_KEY)
		if not ls_bak.is_empty():
			var ls_bak_parsed := _try_parse_dict(ls_bak)
			if bool(ls_bak_parsed.get("ok", false)):
				_restore_primary(ls_bak)
				var note := primary_error if primary_corrupt else "recovered from localStorage backup"
				return _finish_load("RECOVERED_BAK", ls_bak_parsed.get("data", {}) as Dictionary, note, "WEB_LS_BAK")

	if primary_corrupt:
		return _finish_load("CORRUPT", {}, primary_error, "NONE")
	return _finish_load("MISSING", {}, "", "NONE")

func load_state_dict() -> Dictionary:
	return load_state_with_status().get("data", {}) as Dictionary

func backup_corrupt_save() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return ""
	var raw := _read_file_checked(SAVE_PATH)
	if not bool(raw.get("ok", false)):
		return ""
	var stamp := int(Time.get_unix_time_from_system())
	var dest := "%s%d.json" % [SAVE_CORRUPT_PREFIX, stamp]
	var suffix := 1
	while FileAccess.file_exists(dest):
		dest = "%s%d_%d.json" % [SAVE_CORRUPT_PREFIX, stamp, suffix]
		suffix += 1
	return dest if _write_file_checked(dest, str(raw.get("text", ""))) == OK else ""

func export_save_json() -> String:
	if FileAccess.file_exists(SAVE_PATH):
		var raw := _read_file_checked(SAVE_PATH)
		if bool(raw.get("ok", false)):
			var text := str(raw.get("text", ""))
			if bool(_try_parse_dict(text).get("ok", false)):
				return text
	var data := load_state_dict()
	return "" if data.is_empty() else JSON.stringify(data, "  ")

func import_save_json(raw_json: String, commit := false) -> Dictionary:
	var parsed := _try_parse_dict(raw_json)
	if not bool(parsed.get("ok", false)):
		return {"ok": false, "data": {}, "error": str(parsed.get("error", "invalid JSON")), "saved": false}
	var data: Dictionary = parsed.get("data", {}) as Dictionary
	var ver := int(data.get("save_version", -1))
	if not (ver in [1, 2, 3]) or typeof(data.get("meta", null)) != TYPE_DICTIONARY or typeof(data.get("checksum", null)) != TYPE_STRING:
		return {"ok": false, "data": {}, "error": "missing or invalid SaveV1/V2/V3 fields (save_version/meta/checksum)", "saved": false}
	var saved := false
	if commit:
		saved = save_state_dict(data)
		if not saved:
			return {"ok": false, "data": data, "error": last_save_error, "saved": false}
	return {"ok": true, "data": data, "error": "", "saved": saved}

func clear_all_save_artifacts() -> Dictionary:
	var removed: Array[String] = []
	var failed: Array[String] = []
	var targets: Array[String] = [SAVE_PATH, SAVE_TMP_PATH, SAVE_BAK_PATH, SAVE_BAK_TMP_PATH]
	var dir := DirAccess.open("user://")
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while not entry.is_empty():
			if not dir.current_is_dir() and entry.begins_with("save_v1.corrupt") and entry.ends_with(".json"):
				var cpath := "user://" + entry
				if not targets.has(cpath):
					targets.append(cpath)
			entry = dir.get_next()
		dir.list_dir_end()
	for path in targets:
		if FileAccess.file_exists(path):
			var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			if err == OK:
				removed.append(path)
			else:
				failed.append(path)
	if OS.has_feature("web"):
		_web_ls_remove(WEB_LS_KEY)
		_web_ls_remove(WEB_LS_BAK_KEY)
	last_load_status = "MISSING"
	last_load_error = ""
	last_save_error = ""
	return {"ok": failed.is_empty(), "removed": removed, "failed": failed}
