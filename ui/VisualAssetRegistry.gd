class_name VisualAssetRegistry
extends RefCounted
## Runtime loader & cache for frozen `visual_asset_v1` contracts produced by Codex.
## Safely returns empty results when pilot or final baked assets are not yet delivered.

const SCHEMA_VERSION := "visual_asset_v1"
const ASSET_DIR_FMT := "res://assets/%s/"

const KNOWN_FORTRESS_MANIFESTS: Array[String] = [
	"fortress_whalebone_v1.json",
]

const KNOWN_MODULE_MANIFESTS: Array[String] = [
	"mod_200201_ballista.json",
	"turret_200201_ballista.json",
	"mod_200001_furnace.json",
	"mod_200101_prism.json",
]

var _fortress: Dictionary = {}
var _modules: Dictionary = {}
var _loaded := false

func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_scan_dir(ASSET_DIR_FMT % "fortress", KNOWN_FORTRESS_MANIFESTS, true)
	_scan_dir(ASSET_DIR_FMT % "modules", KNOWN_MODULE_MANIFESTS, false)

func reload() -> void:
	_fortress.clear()
	_modules.clear()
	_loaded = false
	ensure_loaded()

func _scan_dir(base_dir: String, known_files: Array[String], is_fortress: bool) -> void:
	var candidates: Dictionary = {}
	for fname in known_files:
		candidates[base_dir + fname] = true
	if DirAccess.dir_exists_absolute(base_dir):
		var da := DirAccess.open(base_dir)
		if da != null:
			da.list_dir_begin()
			var entry := da.get_next()
			while entry != "":
				if not da.current_is_dir() and entry.ends_with(".json") and entry != "provenance.json":
					candidates[base_dir + entry] = true
				entry = da.get_next()
			da.list_dir_end()
	for path: String in candidates.keys():
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			_load_contract(path, is_fortress)

func _load_contract(path: String, is_fortress: bool) -> void:
	if not FileAccess.file_exists(path):
		return
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_warning("VisualAssetRegistry: invalid JSON in %s" % path)
		return
	var doc: Dictionary = parsed
	if str(doc.get("schema_version", "")) != SCHEMA_VERSION:
		return
	var asset_id := str(doc.get("asset_id", ""))
	if asset_id.is_empty():
		return
	var tex_cfg: Dictionary = doc.get("textures", {})
	var albedo_path := str(tex_cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		return
	var csz := _vec2(doc.get("canvas_size", [512, 512]), Vector2(512, 512))
	var dpiv := _vec2(doc.get("pivot", [csz.x * 0.5, csz.y * 0.5]), csz * 0.5)
	var rec := {
		"asset_id": asset_id,
		"module_id": int(doc.get("module_id", 0)),
		"variant": str(doc.get("variant", "default")),
		"canvas_size": csz,
		"pivot": dpiv,
		"facing": _vec2(doc.get("facing", [1.0, 0.0]), Vector2.RIGHT),
		"recoil_axis": _vec2(doc.get("recoil_axis", [-1.0, 0.0]), Vector2.LEFT),
		"sockets": _parse_sockets(doc.get("sockets", {})),
		"parts": _parse_parts(doc.get("parts", []), dpiv),
		"states": doc.get("states", []),
		"albedo": load(albedo_path) as Texture2D,
		"mask": _load_optional_tex(str(tex_cfg.get("mask", ""))),
		"shadow": _load_optional_tex(str(tex_cfg.get("shadow", ""))),
		"sha256": str(doc.get("sha256", "")),
	}
	if rec["albedo"] == null:
		return
	if is_fortress:
		_fortress[asset_id] = rec
	else:
		var key := "%d:%s" % [int(rec["module_id"]), str(rec["variant"])]
		_modules[key] = rec

func _parse_parts(raw_parts: Variant, default_pivot: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (raw_parts is Array):
		return out
	for p in raw_parts:
		if not (p is Dictionary):
			continue
		var pd: Dictionary = p
		var pt: Dictionary = pd.get("textures", {})
		var p_albedo := _load_optional_tex(str(pt.get("albedo", "")))
		if p_albedo == null:
			continue
		out.append({
			"id": str(pd.get("id", "")),
			"motion": str(pd.get("motion", "static")),
			"pivot": _vec2(pd.get("pivot", [default_pivot.x, default_pivot.y]), default_pivot),
			"parent": str(pd.get("parent", "")),
			"z_index": int(pd.get("z_index", 0)),
			"albedo": p_albedo,
			"mask": _load_optional_tex(str(pt.get("mask", ""))),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["z_index"]) < int(b["z_index"]))
	return out

func _load_optional_tex(res_path: String) -> Texture2D:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	return load(res_path) as Texture2D

func _parse_sockets(raw_sockets: Variant) -> Dictionary:
	var out: Dictionary = {}
	if raw_sockets is Dictionary:
		for k in raw_sockets.keys():
			out[str(k)] = _vec2(raw_sockets[k], Vector2.ZERO)
	return out

func _vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	return fallback

func has_fortress(asset_id: String = "fortress_whalebone_v1") -> bool:
	ensure_loaded()
	return _fortress.has(asset_id)

func get_fortress(asset_id: String = "fortress_whalebone_v1") -> Dictionary:
	ensure_loaded()
	return _fortress.get(asset_id, {})

func has_module(module_id: int, variant: String = "default") -> bool:
	ensure_loaded()
	return _modules.has("%d:%s" % [module_id, variant])

func get_module(module_id: int, variant: String = "default") -> Dictionary:
	ensure_loaded()
	return _modules.get("%d:%s" % [module_id, variant], {})
