extends RefCounted

const PATH := "user://workspace.json"
const JsonFile = preload("res://core/JsonFile.gd")
const RecoveryAccess = preload("res://core/RecoveryAccess.gd")
const SCHEMA_VERSION := 1

var save_blocked := false
const DEFAULT_ID := "00000000000000000000000000000000"
var active_id := DEFAULT_ID
var workspaces: Array = [{"id": DEFAULT_ID, "name": "Default", "layout": {}}]


func load_layout() -> Dictionary:
	if not RecoveryAccess.allowed():
		save_blocked = true
		return {}
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return _invalid("Cannot read layout file")
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return _invalid("Invalid layout JSON")
	var data = parser.data
	if not _valid_layout(data):
		return _invalid("Invalid or unsupported layout data")
	if data.has("workspaces"):
		workspaces = data.workspaces.duplicate(true)
		active_id = data.active_workspace_id
		for item in workspaces:
			if item.id == active_id: return item.layout.duplicate(true)
	else:
		workspaces = [{"id": DEFAULT_ID, "name": "Default", "layout": data.duplicate(true)}]
	return data


func _invalid(reason: String) -> Dictionary:
	save_blocked = true
	push_warning("%s; original layout will not be overwritten: %s" % [reason, PATH])
	return {}


func _valid_layout(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if data.get("schema_version") != SCHEMA_VERSION or not data.get("snap_enabled") is bool:
		return false
	var window = data.get("window")
	if not window is Dictionary or not _valid_vector(window.get("position")) or not _valid_vector(window.get("size"), true):
		return false
	var widgets = data.get("widgets")
	if not widgets is Array:
		return false
	var ids := {}
	for widget in widgets:
		if not widget is Dictionary:
			return false
		var id = widget.get("instance_id")
		var z = widget.get("z_order")
		if not _integer(id) or id < 1 or ids.has(id) or not _integer(z):
			return false
		if not widget.get("widget_type") is String or widget.widget_type.is_empty():
			return false
		if not _valid_vector(widget.get("position")) or not _valid_vector(widget.get("size"), true) or not widget.get("settings") is Dictionary:
			return false
		ids[id] = true
	if data.has("workspaces") or data.has("active_workspace_id"):
		if not data.get("workspaces") is Array or data.workspaces.is_empty() or data.workspaces.size() > 100 or not data.get("active_workspace_id") is String: return false
		var found := false
		var seen := {}
		var resources := {}
		for item in data.workspaces:
			if not item is Dictionary or item.size() != 3 or not item.get("id") is String or not _valid_id(item.id) or seen.has(item.id): return false
			if not item.get("name") is String or item.name.strip_edges().is_empty() or item.name.length() > 80: return false
			if not item.get("layout") is Dictionary or item.layout.has("workspaces") or item.layout.has("active_workspace_id") or not _valid_layout(item.layout): return false
			for widget in item.layout.widgets:
				var key: String = {"quick_notes":"note_id", "smart_notes":"note_id", "tasks":"list_id", "habit_tracker":"habit_id", "quick_links":"group_id"}.get(widget.widget_type, "")
				if not key.is_empty() and widget.settings.has(key):
					var token := key + ":" + str(widget.settings[key])
					if resources.has(token): return false
					resources[token] = true
			seen[item.id] = true
			if item.id == data.active_workspace_id:
				found = true
				for key in ["schema_version", "snap_enabled", "window", "widgets"]:
					if data[key] != item.layout[key]: return false
		if not found: return false
	return true

func _valid_id(id: String) -> bool:
	if id.length() != 32: return false
	for c in id:
		if c not in "0123456789abcdef": return false
	return true

func layouts_from(data: Dictionary) -> Array:
	if not data.has("workspaces"): return [data]
	var result := []
	for item in data.workspaces: result.append(item.layout)
	return result

func commit_workspaces(items: Array, selected_id: String) -> bool:
	if not RecoveryAccess.allowed() or save_blocked: return false
	var active := {}
	for item in items:
		if item.id == selected_id: active = item.layout.duplicate(true)
	if active.is_empty(): return false
	active["workspaces"] = items.duplicate(true)
	active["active_workspace_id"] = selected_id
	if not _valid_layout(active): return false
	if JsonFile.replace(PATH, active) != OK: return false
	workspaces = items.duplicate(true)
	active_id = selected_id
	return true


func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value == floor(value) and abs(value) < 1000000000


func _valid_vector(value: Variant, positive := false) -> bool:
	if not value is Dictionary or not value.has("x") or not value.has("y"):
		return false
	for component in [value.x, value.y]:
		if not (component is int or component is float) or not is_finite(component) or abs(component) > 10000000:
			return false
		if positive and component <= 0:
			return false
	return true


func save_layout(data: Dictionary) -> bool:
	if not RecoveryAccess.allowed(): return false
	if save_blocked:
		return false
	var items := workspaces.duplicate(true)
	for item in items:
		if item.id == active_id: item.layout = data.duplicate(true)
	return commit_workspaces(items, active_id)
