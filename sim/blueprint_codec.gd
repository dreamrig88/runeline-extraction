class_name BlueprintCodec
extends RefCounted
## Compact RLBP1 blueprint share code + deterministic weekly seed helpers (pure integer, zero floats).
const PREFIX := "RLBP1:"
const MAX_ENTRIES := 48
const B64_ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"


static func crc16_ccitt(bytes: PackedByteArray) -> int:
	var crc := 0xFFFF
	for b in bytes:
		crc = crc ^ (int(b) << 8)
		for _i in 8:
			if (crc & 0x8000) != 0:
				crc = ((crc << 1) ^ 0x1021) & 0xFFFF
			else:
				crc = (crc << 1) & 0xFFFF
	return crc


static func _b64url_encode(data: PackedByteArray) -> String:
	var out := ""
	var i := 0
	var n := data.size()
	while i < n:
		var b0 := int(data[i])
		var has1 := i + 1 < n
		var has2 := i + 2 < n
		var b1 := int(data[i + 1]) if has1 else 0
		var b2 := int(data[i + 2]) if has2 else 0
		var v := (b0 << 16) | (b1 << 8) | b2
		out += B64_ALPHABET[(v >> 18) & 63]
		out += B64_ALPHABET[(v >> 12) & 63]
		if has1:
			out += B64_ALPHABET[(v >> 6) & 63]
		if has2:
			out += B64_ALPHABET[v & 63]
		i += 3
	return out


static func _b64url_decode(text: String) -> Dictionary:
	var out := PackedByteArray()
	var n := text.length()
	if n == 0 or (n % 4) == 1:
		return {"ok": false}
	var i := 0
	while i < n:
		var c0 := B64_ALPHABET.find(text[i])
		var c1 := B64_ALPHABET.find(text[i + 1])
		var has2 := i + 2 < n
		var has3 := i + 3 < n
		var c2 := B64_ALPHABET.find(text[i + 2]) if has2 else 0
		var c3 := B64_ALPHABET.find(text[i + 3]) if has3 else 0
		if c0 < 0 or c1 < 0 or c2 < 0 or c3 < 0:
			return {"ok": false}
		var v := (c0 << 18) | (c1 << 12) | (c2 << 6) | c3
		out.append((v >> 16) & 0xFF)
		if has2:
			out.append((v >> 8) & 0xFF)
		if has3:
			out.append(v & 0xFF)
		i += 4
	return {"ok": true, "bytes": out}


static func encode(layout: Array, valid_modules: Dictionary = {}) -> String:
	if layout.size() > MAX_ENTRIES:
		return ""
	var sorted := []
	var seen := {}
	for entry in layout:
		if not entry is Dictionary or not entry.get("cell") is int or not entry.get("template_id") is int:
			return ""
		var cell: int = entry.cell
		var tid: int = entry.template_id
		if cell < 0 or cell >= MAX_ENTRIES or seen.has(cell) or tid < 0 or tid > 0xFFFFFF:
			return ""
		if not valid_modules.is_empty() and not valid_modules.has(tid):
			return ""
		seen[cell] = true
		sorted.append({"cell": cell, "template_id": tid})
	sorted.sort_custom(func(a, b): return a.cell < b.cell)
	var body := PackedByteArray()
	body.append(sorted.size())
	for entry in sorted:
		var tid: int = entry.template_id
		body.append(entry.cell)
		body.append((tid >> 16) & 0xFF)
		body.append((tid >> 8) & 0xFF)
		body.append(tid & 0xFF)
	var crc := crc16_ccitt(body)
	body.append((crc >> 8) & 0xFF)
	body.append(crc & 0xFF)
	return PREFIX + _b64url_encode(body)


static func decode(code: String, valid_modules: Dictionary = {}) -> Dictionary:
	var trimmed := code.strip_edges()
	if not trimmed.begins_with(PREFIX):
		return {"ok": false, "code": "BP_BAD_PREFIX"}
	var b64 := trimmed.trim_prefix(PREFIX)
	var res := _b64url_decode(b64)
	if not res.ok:
		return {"ok": false, "code": "BP_BAD_ENCODING"}
	var raw: PackedByteArray = res.bytes
	if raw.size() < 3:
		return {"ok": false, "code": "BP_TRUNCATED"}
	var count := int(raw[0])
	if count > MAX_ENTRIES or raw.size() != 1 + count * 4 + 2:
		return {"ok": false, "code": "BP_BAD_LENGTH"}
	var body := raw.slice(0, raw.size() - 2)
	var got_crc := (int(raw[raw.size() - 2]) << 8) | int(raw[raw.size() - 1])
	if crc16_ccitt(body) != got_crc:
		return {"ok": false, "code": "BP_BAD_CHECKSUM"}
	var seen := {}
	var layout := []
	for i in count:
		var base := 1 + i * 4
		var cell := int(raw[base])
		var tid := (int(raw[base + 1]) << 16) | (int(raw[base + 2]) << 8) | int(raw[base + 3])
		if cell < 0 or cell >= MAX_ENTRIES or seen.has(cell):
			return {"ok": false, "code": "BP_BAD_CELL"}
		if not valid_modules.is_empty() and not valid_modules.has(tid):
			return {"ok": false, "code": "BP_UNKNOWN_MODULE"}
		seen[cell] = true
		layout.append({"cell": cell, "template_id": tid})
	layout.sort_custom(func(a, b): return a.cell < b.cell)
	return {"ok": true, "layout": layout}


static func weekly_seed(iso_year: int, iso_week: int) -> int:
	var key := (iso_year * 100 + iso_week) ^ 0x5745454B4C595F31
	var s := SimRng.splitmix64(key) & 0x7FFFFFFFFFFFFFFF
	return s if s > 0 else 1


static func weekly_best_entry(prev: Dictionary, wave: int, score: int, iso_year: int, iso_week: int) -> Dictionary:
	if prev.get("year", 0) != iso_year or prev.get("week", 0) != iso_week:
		return {"year": iso_year, "week": iso_week, "best_wave": maxi(0, wave), "best_score": maxi(0, score)}
	return {
		"year": iso_year,
		"week": iso_week,
		"best_wave": maxi(int(prev.get("best_wave", 0)), wave),
		"best_score": maxi(int(prev.get("best_score", 0)), score),
	}
