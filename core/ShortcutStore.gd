extends Node

signal changed(group_id: String)
const JsonFile = preload("res://core/JsonFile.gd")
const LocalLauncher = preload("res://core/LocalLauncher.gd")
const PATH := "user://shortcuts.json"
var shortcuts: Array = []
var allocated := {}
var dirty := false
var load_blocked := false
var error := ""

func _ready() -> void:
	_load()

func valid_id(id: String) -> bool:
	if id.length() != 32: return false
	for c in id:
		if c not in "0123456789abcdef": return false
	return true

func new_id() -> String:
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	while allocated.has(id) or shortcuts.any(func(item): return item.id == id or item.group_id == id):
		id = Crypto.new().generate_random_bytes(16).hex_encode()
	allocated[id] = true
	return id

# Strict URL subset: ASCII host or bracketed IPv6, no credentials, control
# characters, backslashes, malformed percent escapes, or non-HTTP schemes.
static func valid_url(url: String) -> bool:
	if url.is_empty() or url.length() > 2048 or url != url.strip_edges(): return false
	for c in url:
		var code := c.unicode_at(0)
		if code <= 32 or code == 127 or c in ["\\", "\"", "<", ">"]: return false
	var regex := RegEx.new()
	regex.compile("(?i)^https?://([^/?#]+)([^#]*)(#.*)?$")
	var match_url := regex.search(url)
	if match_url == null: return false
	var authority := match_url.get_string(1)
	if "@" in authority: return false
	var host := authority
	var port := ""
	if authority.begins_with("["):
		var end := authority.find("]")
		if end < 0: return false
		host = authority.substr(1, end - 1)
		if not host.is_valid_ip_address() or not ":" in host: return false
		var rest := authority.substr(end + 1)
		if not rest.is_empty():
			if not rest.begins_with(":"): return false
			port = rest.substr(1)
			if port.is_empty(): return false
	else:
		var colon := authority.find(":")
		if colon >= 0:
			host = authority.left(colon)
			port = authority.substr(colon + 1)
			if port.is_empty(): return false
		if host.is_empty() or host.length() > 253: return false
		var host_re := RegEx.new()
		host_re.compile("(?i)^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)*$")
		if host_re.search(host) == null: return false
		for label in host.split("."):
			if label.length() > 63: return false
	if not port.is_empty():
		for c in port:
			if c not in "0123456789": return false
		if port.length() > 5 or int(port) < 1 or int(port) > 65535: return false
	for i in url.length():
		if url[i] == "%":
			if i + 2 >= url.length() or url[i + 1] not in "0123456789abcdefABCDEF" or url[i + 2] not in "0123456789abcdefABCDEF": return false
	return true

func _valid_item(item: Variant) -> bool:
	if not item is Dictionary: return false
	for key in ["id", "group_id", "title", "type", "target", "icon_type", "icon_value", "icon_color"]:
		if not item.get(key) is String: return false
	if not valid_id(item.id) or not valid_id(item.group_id) or item.title.strip_edges().is_empty() or item.title.length() > 200: return false
	if item.type not in ["url", "file", "folder", "application"]: return false
	if item.type == "url" and not valid_url(item.target): return false
	if item.type != "url" and not LocalLauncher.valid_path_syntax(item.target): return false
	if item.icon_type not in ["auto", "initials", "builtin"]: return false
	if item.icon_type == "initials" and (item.icon_value.strip_edges().is_empty() or item.icon_value.length() > 2): return false
	if item.icon_type == "builtin" and item.icon_value not in ["globe", "link", "star"]: return false
	if item.icon_color.length() != 7 or not item.icon_color.begins_with("#") or not Color.html_is_valid(item.icon_color): return false
	var order = item.get("sort_order")
	return (order is int or order is float) and is_finite(order) and order >= 0 and order == floor(order)

func _load() -> void:
	if RecoveryGate.blocked:
		load_blocked = true
		error = "Recovery is required; data access is blocked."
		return
	if not FileAccess.file_exists(PATH):
		load_blocked = false
		error = ""
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	var json := JSON.new()
	if file == null or json.parse(file.get_as_text()) != OK or not _valid_document(json.data):
		load_blocked = true
		error = "Cannot read shortcuts.json. Original file preserved; repair it and retry."
		return
	shortcuts = json.data.shortcuts
	load_blocked = false
	error = ""

func _valid_document(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema_version") != 1 or not data.get("shortcuts") is Array: return false
	var ids := {}
	for item in data.shortcuts:
		if not _valid_item(item) or ids.has(item.id): return false
		ids[item.id] = true
	return true

func for_group(group_id: String) -> Array:
	var result := []
	for item in shortcuts:
		if item.group_id == group_id: result.append(item.duplicate(true))
	result.sort_custom(func(a, b): return a.sort_order < b.sort_order if a.sort_order != b.sort_order else a.id < b.id)
	return result

func save(group_id: String, id: String, fields: Dictionary) -> bool:
	if load_blocked or not valid_id(group_id): return false
	var found := -1
	for i in shortcuts.size():
		if shortcuts[i].id == id and shortcuts[i].group_id == group_id: found = i
	if not id.is_empty() and found < 0: return false
	var next_order := 0
	for existing in for_group(group_id): next_order = maxi(next_order, int(existing.sort_order) + 1)
	var entry := {"id": id if found >= 0 else new_id(), "group_id": group_id, "title": str(fields.get("title", "")).strip_edges(), "type": str(fields.get("type", "url")), "target": str(fields.get("target", "")).strip_edges(), "icon_type": str(fields.get("icon_type", "auto")), "icon_value": str(fields.get("icon_value", "")), "icon_color": str(fields.get("icon_color", "")), "sort_order": shortcuts[found].sort_order if found >= 0 else next_order}
	if not _valid_item(entry): return false
	if found >= 0: shortcuts[found] = entry
	else: shortcuts.append(entry)
	_commit(group_id)
	return true

func remove(group_id: String, id: String) -> bool:
	if load_blocked: return false
	for i in shortcuts.size():
		if shortcuts[i].group_id == group_id and shortcuts[i].id == id:
			shortcuts.remove_at(i)
			_commit(group_id)
			return true
	return false

func move(group_id: String, id: String, direction: int) -> bool:
	if load_blocked or direction not in [-1, 1]: return false
	var sorted := for_group(group_id)
	var index := -1
	for i in sorted.size():
		if sorted[i].id == id: index = i
	var neighbor := index + direction
	if index < 0 or neighbor < 0 or neighbor >= sorted.size(): return false
	var value = sorted[index]
	sorted[index] = sorted[neighbor]
	sorted[neighbor] = value
	for i in sorted.size():
		for item in shortcuts:
			if item.id == sorted[i].id: item.sort_order = i
	_commit(group_id)
	return true

func _commit(group_id: String) -> void:
	dirty = true
	flush_pending()
	changed.emit(group_id)

func flush_pending() -> bool:
	if not dirty: return true
	if load_blocked: return false
	var result := JsonFile.replace(PATH, {"schema_version": 1, "shortcuts": shortcuts})
	if result != OK:
		error = "Could not save shortcuts: " + error_string(result) + ". Click Retry."
		changed.emit("")
		return false
	dirty = false
	error = ""
	return true

func retry() -> void:
	if load_blocked: _load()
	else: flush_pending()
	changed.emit("")
