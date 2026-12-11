extends RefCounted

# ZIP central directory is inspected before ZIPReader allocates decompressed data.
const MAX_ARCHIVE := 40 * 1024 * 1024
const MAX_FILE := 8 * 1024 * 1024
const MAX_TOTAL := 32 * 1024 * 1024
const MAX_COUNT := 2048

static func _u16(b: PackedByteArray, i: int) -> int:
	return int(b[i]) | (int(b[i + 1]) << 8)

static func _u32(b: PackedByteArray, i: int) -> int:
	return _u16(b, i) | (_u16(b, i + 2) << 16)

static func preflight(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {"error": "Cannot open ZIP file."}
	var length := f.get_length()
	if length < 22 or length > MAX_ARCHIVE: return {"error": "ZIP size exceeds the allowed range."}
	var bytes := f.get_buffer(length)
	if bytes.size() != length or f.get_length() != length: return {"error": "Cannot read the complete ZIP file."}
	return preflight_bytes(bytes)

static func preflight_bytes(bytes: PackedByteArray) -> Dictionary:
	var length := bytes.size()
	if length < 22 or length > MAX_ARCHIVE: return {"error": "ZIP size exceeds the allowed range."}
	var end := -1
	for i in range(length - 22, maxi(-1, length - 65558), -1):
		if _u32(bytes, i) == 0x06054b50 and i + 22 + _u16(bytes, i + 20) == length:
			end = i
			break
	if end < 0: return {"error": "ZIP directory is missing or invalid."}
	if _u16(bytes, end + 20) != 0: return {"error": "ZIP comments are not supported."}
	var count := _u16(bytes, end + 10)
	var csize := _u32(bytes, end + 12)
	var coff := _u32(bytes, end + 16)
	if _u16(bytes, end + 4) != 0 or _u16(bytes, end + 6) != 0 or _u16(bytes, end + 8) != count or count < 1 or count > MAX_COUNT or coff + csize != end:
		return {"error": "Unsupported ZIP directory or entry count."}
	var cursor := coff
	var names := {}
	var sizes := {}
	var entries := {}
	var ranges := []
	var total := 0
	for unused in count:
		if cursor + 46 > end or _u32(bytes, cursor) != 0x02014b50: return {"error": "Invalid ZIP directory entry."}
		var made := _u16(bytes, cursor + 4)
		var flags := _u16(bytes, cursor + 8)
		var method := _u16(bytes, cursor + 10)
		var compressed := _u32(bytes, cursor + 20)
		var unpacked := _u32(bytes, cursor + 24)
		var nlen := _u16(bytes, cursor + 28)
		var xlen := _u16(bytes, cursor + 30)
		var clen := _u16(bytes, cursor + 32)
		var disk := _u16(bytes, cursor + 34)
		var attrs := _u32(bytes, cursor + 38)
		var local := _u32(bytes, cursor + 42)
		var next := cursor + 46 + nlen + xlen + clen
		if next > end or nlen < 1 or nlen > 255 or xlen != 0 or clen != 0 or disk != 0 or (flags & ~0x800) != 0 or method not in [0, 8]: return {"error": "Unsupported ZIP entry."}
		var mode := (attrs >> 16) & 0xf000
		if (made >> 8) == 3 and mode != 0 and mode != 0x8000: return {"error": "ZIP links or special files are not allowed."}
		if (attrs & 0x410) != 0: return {"error": "ZIP directory or reparse entries are not allowed."}
		var raw := bytes.slice(cursor + 46, cursor + 46 + nlen)
		var name := raw.get_string_from_utf8()
		if name.to_utf8_buffer() != raw or not allowed_path(name) or names.has(name.to_lower()): return {"error": "Invalid or duplicate ZIP path."}
		if unpacked > MAX_FILE or compressed > MAX_ARCHIVE or (compressed == 0 and unpacked > 0): return {"error": "ZIP entry exceeds size limits."}
		total += unpacked
		if total > MAX_TOTAL: return {"error": "ZIP contents exceed total size limit."}
		if local + 30 > coff or _u32(bytes, local) != 0x04034b50: return {"error": "Invalid ZIP local entry."}
		var ln := _u16(bytes, local + 26)
		var lx := _u16(bytes, local + 28)
		var data_start := local + 30 + ln + lx
		if data_start + compressed > coff or lx != 0 or _u16(bytes, local + 6) != flags or _u16(bytes, local + 8) != method or bytes.slice(local + 30, local + 30 + ln) != raw: return {"error": "Inconsistent ZIP entry."}
		if _u32(bytes, local + 14) != _u32(bytes, cursor + 16) or _u32(bytes, local + 18) != compressed or _u32(bytes, local + 22) != unpacked: return {"error": "Inconsistent ZIP sizes or checksum."}
		if method == 0 and compressed != unpacked: return {"error": "Invalid stored ZIP entry."}
		if unpacked == 0:
			if _u32(bytes, cursor + 16) != 0: return {"error": "Invalid empty ZIP entry."}
			if method == 8 and (compressed != 2 or bytes.slice(data_start, data_start + 2) != PackedByteArray([3, 0])): return {"error": "Unsupported empty ZIP entry."}
		for r in ranges:
			if local < r[1] and data_start + compressed > r[0]: return {"error": "Overlapping ZIP entries."}
		ranges.append([local, data_start + compressed])
		names[name.to_lower()] = true
		sizes[name] = unpacked
		entries[name] = {"start": data_start, "compressed": compressed, "size": unpacked, "method": method, "crc": _u32(bytes, cursor + 16)}
		cursor = next
	if cursor != end: return {"error": "Invalid ZIP directory length."}
	ranges.sort_custom(func(a, b): return a[0] < b[0])
	var expected := 0
	for range_item in ranges:
		if range_item[0] != expected: return {"error": "ZIP contains unindexed data."}
		expected = range_item[1]
	if expected != coff: return {"error": "ZIP contains unindexed data."}
	return {"sizes": sizes, "entries": entries, "total": total}

static func allowed_path(path: String) -> bool:
	if path == "manifest.json": return true
	if path in ["data/workspace.json", "data/settings.json", "data/calendar_events.json", "data/tasks.json", "data/habits.json", "data/shortcuts.json"]: return true
	var parts := path.split("/")
	if parts.size() == 3 and parts[0] == "data" and parts[1] == "notes" and parts[2].ends_with(".md"):
		var id := parts[2].trim_suffix(".md")
		if id.length() != 32: return false
		for c in id:
			if c not in "0123456789abcdef": return false
		return true
	if parts.size() == 4 and parts[0] == "data" and parts[1] == "themes" and parts[3] in ["manifest.json", "theme.json", "preview.png"]:
		var id := parts[2]
		if id.is_empty() or id.length() > 64 or id == "builtin": return false
		for c in id:
			if c not in "abcdefghijklmnopqrstuvwxyz0123456789-_": return false
		return true
	return false


# Decode strictly from the same immutable byte snapshot used for preflight.
# A ZIP's raw deflate stream is wrapped in gzip with its central CRC and size,
# so Godot's bounded zlib decoder verifies both without reopening a path.
static func decode_entry(snapshot: PackedByteArray, entry: Dictionary) -> Dictionary:
	var size: int = entry.size
	if size == 0: return {"bytes": PackedByteArray()}
	var raw := snapshot.slice(entry.start, entry.start + entry.compressed)
	var gzip := PackedByteArray([31, 139, 8, 0, 0, 0, 0, 0, 0, 255])
	if entry.method == 8:
		gzip.append_array(raw)
	else:
		var pos := 0
		while pos < raw.size():
			var amount := mini(65535, raw.size() - pos)
			gzip.append(1 if pos + amount == raw.size() else 0)
			gzip.append(amount & 255)
			gzip.append((amount >> 8) & 255)
			var inverse := amount ^ 65535
			gzip.append(inverse & 255)
			gzip.append((inverse >> 8) & 255)
			gzip.append_array(raw.slice(pos, pos + amount))
			pos += amount
	for value in [entry.crc, size]:
		for shift in [0, 8, 16, 24]: gzip.append((int(value) >> shift) & 255)
	var unpacked := gzip.decompress(size, FileAccess.COMPRESSION_GZIP)
	if unpacked.size() != size: return {"error": "ZIP decompression or CRC failed."}
	return {"bytes": unpacked}
