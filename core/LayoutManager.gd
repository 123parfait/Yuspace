extends RefCounted

const PATH := "user://workspace.json"
const JsonFile = preload("res://core/JsonFile.gd")
const SCHEMA_VERSION := 1

var save_blocked := false


func load_layout() -> Dictionary:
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


func save_layout(data: Dictionary) -> void:
	if save_blocked:
		return
	var result := JsonFile.replace(PATH, data)
	if result != OK:
		push_warning("Could not replace layout file: %s" % error_string(result))
