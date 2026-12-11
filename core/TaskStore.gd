extends Node

signal changed(list_id: String)

const JsonFile = preload("res://core/JsonFile.gd")
const CalendarDate = preload("res://core/CalendarDate.gd")
const PATH := "user://tasks.json"
const SCHEMA_VERSION := 1
var tasks: Array = []
var dirty := false
var error := ""
var load_blocked := false
var allocated_ids := {}


func _ready() -> void:
	_load()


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
		error = "Cannot read tasks.json. Original file preserved; fix it and retry."
		return
	tasks = json.data.tasks
	load_blocked = false
	error = ""


func new_id() -> String:
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	while allocated_ids.has(id) or tasks.any(func(task): return task.id == id or task.list_id == id):
		id = Crypto.new().generate_random_bytes(16).hex_encode()
	allocated_ids[id] = true
	return id


func valid_id(id: String) -> bool:
	if id.length() != 32:
		return false
	for c in id:
		if c not in "0123456789abcdef": return false
	return true


func for_list(list_id: String) -> Array:
	var result := []
	for task in tasks:
		if task.list_id == list_id:
			var copy: Dictionary = task.duplicate(true)
			if not copy.has("due_date"): copy["due_date"] = ""
			if not copy.has("priority"): copy["priority"] = "none"
			result.append(copy)
	result.sort_custom(func(a, b): return a.sort_order < b.sort_order if a.sort_order != b.sort_order else a.id < b.id)
	return result


func add(list_id: String, title: String) -> bool:
	if load_blocked or not valid_id(list_id) or title.strip_edges().is_empty(): return false
	var stamp := Time.get_datetime_string_from_system(true) + "Z"
	var order := 0
	for task in tasks:
		if task.list_id == list_id: order = maxi(order, int(task.sort_order) + 1)
	tasks.append({"id": new_id(), "list_id": list_id, "title": title.strip_edges(), "completed": false, "created_at": stamp, "updated_at": stamp, "completed_at": "", "sort_order": order, "due_date": "", "priority": "none"})
	_commit(list_id)
	return true


func update(list_id: String, id: String, title: String, completed: bool) -> bool:
	if load_blocked or title.strip_edges().is_empty(): return false
	for task in tasks:
		if task.list_id == list_id and task.id == id:
			var stamp := Time.get_datetime_string_from_system(true) + "Z"
			if task.completed != completed: task.completed_at = stamp if completed else ""
			task.title = title.strip_edges()
			task.completed = completed
			task.updated_at = stamp
			_commit(list_id)
			return true
	return false


func edit_details(list_id: String, id: String, title: String, due_date: String, priority: String) -> bool:
	if load_blocked or title.strip_edges().is_empty() or (not due_date.is_empty() and not CalendarDate.is_valid(due_date)) or priority not in ["none", "low", "medium", "high"]:
		return false
	for task in tasks:
		if task.list_id == list_id and task.id == id:
			task.title = title.strip_edges()
			task["due_date"] = due_date
			task["priority"] = priority
			task.updated_at = Time.get_datetime_string_from_system(true) + "Z"
			_commit(list_id)
			return true
	return false


func remove(list_id: String, id: String) -> bool:
	if load_blocked: return false
	for i in tasks.size():
		if tasks[i].list_id == list_id and tasks[i].id == id:
			tasks.remove_at(i)
			_commit(list_id)
			return true
	return false


func _commit(list_id: String) -> void:
	dirty = true
	flush_pending()
	changed.emit(list_id)


func flush_pending() -> bool:
	if not dirty: return true
	if load_blocked:
		return false
	var previous_error := error
	var result := JsonFile.replace(PATH, {"schema_version": SCHEMA_VERSION, "tasks": tasks})
	if result != OK:
		error = "Could not save tasks: " + error_string(result) + ". Click Retry."
		if error != previous_error: changed.emit("")
		return false
	dirty = false
	error = ""
	if error != previous_error: changed.emit("")
	return true


func retry() -> void:
	if load_blocked:
		_load()
	else:
		flush_pending()
	changed.emit("")


func _valid_document(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema_version") != SCHEMA_VERSION or not data.get("tasks") is Array: return false
	var ids := {}
	for task in data.tasks:
		if not task is Dictionary: return false
		for key in ["id", "list_id", "title", "created_at", "updated_at", "completed_at"]:
			if not task.get(key) is String: return false
		if not valid_id(task.id) or not valid_id(task.list_id) or ids.has(task.id) or task.title.strip_edges().is_empty(): return false
		if not task.get("completed") is bool or not (task.get("sort_order") is int or task.get("sort_order") is float): return false
		if not is_finite(task.sort_order) or task.sort_order < 0 or task.sort_order != floor(task.sort_order): return false
		if task.created_at.is_empty() or task.updated_at.is_empty() or (task.completed and task.completed_at.is_empty()) or (not task.completed and not task.completed_at.is_empty()): return false
		if not task.get("due_date", "") is String or (not task.get("due_date", "").is_empty() and not CalendarDate.is_valid(task.due_date)): return false
		if not task.get("priority", "none") is String or task.get("priority", "none") not in ["none", "low", "medium", "high"]: return false
		ids[task.id] = true
	return true
