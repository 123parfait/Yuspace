extends Node

signal events_changed

const JsonFile = preload("res://core/JsonFile.gd")
const CalendarDate = preload("res://core/CalendarDate.gd")
const PATH := "user://calendar_events.json"
const DAY := CalendarDate.DAY
const SCHEMA_VERSION := 1

var load_error := ""
var _events: Array = []


func _ready() -> void:
	if RecoveryGate.blocked:
		load_error = "Recovery is required; calendar access is blocked."
		return
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file != null and json.parse(file.get_as_text()) == OK and _valid_document(json.data):
		_events = json.data.events
	else:
		load_error = "Cannot read local events. Check calendar_events.json before saving."
		push_warning(load_error)


func events_for_day(day_start: int) -> Array[Dictionary]:
	var day := Time.get_date_string_from_unix_time(day_start)
	var matches: Array[Dictionary] = []
	var midnight := day + "T00:00:00"
	for event in _events:
		# A half-open interval covers this day if it starts before tomorrow
		# and ends strictly after this day's local midnight.
		if event.start_datetime.left(10) <= day and event.end_datetime > midnight:
			matches.append(event.duplicate(true))
	matches.sort_custom(func(a, b):
		if a.all_day != b.all_day:
			return a.all_day
		return a.start_datetime < b.start_datetime)
	return matches


func _validate_fields(title: String, start_day: String, end_day: String, start: String, end: String, all_day: bool) -> String:
	if title.strip_edges().is_empty():
		return "Enter an event title."
	if not CalendarDate.is_valid(start_day) or not CalendarDate.is_valid(end_day):
		return "Enter valid start and end dates in YYYY-MM-DD format."
	if end_day < start_day:
		return "End date must be on or after start date."
	if all_day:
		if end_day == "9999-12-31":
			return "The latest supported all-day end date is 9999-12-30."
		return ""
	if not _valid_time(start) or not _valid_time(end):
		return "Enter both times in 24-hour HH:MM format."
	if end_day == start_day and end <= start:
		return "End date and time must be later than the start."
	return ""


func _shift_date(day: String, offset: int) -> String:
	# Calendar arithmetic only: the input and result are timezone-free date labels.
	var midnight := Time.get_unix_time_from_datetime_string(day + "T00:00:00")
	return Time.get_date_string_from_unix_time(midnight + offset * DAY)


func display_end_date(event: Dictionary) -> String:
	var day: String = event.end_datetime.left(10)
	return _shift_date(day, -1) if event.all_day else day


func _fields(title: String, start_day: String, end_day: String, start: String, end: String, all_day: bool, color: Color, description: String) -> Dictionary:
	if all_day:
		start = "00:00"
		end = "00:00"
		end_day = _shift_date(end_day, 1)
	return {"title": title.strip_edges(), "start_datetime": start_day + "T" + start + ":00",
		"end_datetime": end_day + "T" + end + ":00", "all_day": all_day, "description": description,
		"color": "#" + color.to_html(false), "updated_at": Time.get_datetime_string_from_system(true) + "Z"}


func create_event(title: String, start_day: String, start: String, end: String, color: Color, description: String, end_day: String = start_day, all_day := false) -> String:
	var problem := _validate_fields(title, start_day, end_day, start, end, all_day)
	if not problem.is_empty():
		return problem
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	if id.is_empty() or _events.any(func(e): return e.id == id):
		return "Could not assign a unique event ID. Please try again."
	var record := _fields(title, start_day, end_day, start, end, all_day, color, description)
	record.merge({"id": id, "source": "local", "created_at": record.updated_at})
	var pending := _events.duplicate()
	pending.append(record)
	return _commit(pending)


func _index_for(id: String) -> int:
	for index in _events.size():
		if _events[index].id == id:
			return index
	return -1


func get_event(id: String) -> Dictionary:
	var index := _index_for(id)
	return {} if index < 0 else _events[index].duplicate(true)


func update_event(id: String, title: String, start_day: String, start: String, end: String, color: Color, description: String, end_day: String = start_day, all_day := false) -> String:
	var index := _index_for(id)
	if index < 0:
		return "This event is no longer available."
	var problem := _validate_fields(title, start_day, end_day, start, end, all_day)
	if not problem.is_empty():
		return problem
	var pending := _events.duplicate()
	var record: Dictionary = _events[index].duplicate(true)
	record.merge(_fields(title, start_day, end_day, start, end, all_day, color, description), true)
	pending[index] = record
	return _commit(pending)


func delete_event(id: String) -> String:
	var index := _index_for(id)
	if index < 0:
		return "This event is no longer available."
	var pending := _events.duplicate()
	pending.remove_at(index)
	return _commit(pending)


func _commit(pending: Array) -> String:
	if not load_error.is_empty():
		return load_error
	var error := JsonFile.replace(PATH, {"schema_version": SCHEMA_VERSION, "events": pending})
	if error != OK:
		return "Could not save the event: " + error_string(error)
	_events = pending
	events_changed.emit()
	return ""


func _valid_document(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema_version") != SCHEMA_VERSION or not data.get("events") is Array:
		return false
	var ids := {}
	for e in data.events:
		if not e is Dictionary:
			return false
		for key in ["id", "title", "description", "color", "source", "start_datetime", "end_datetime", "created_at", "updated_at"]:
			if not e.get(key) is String:
				return false
		if e.id.is_empty() or ids.has(e.id) or e.title.strip_edges().is_empty():
			return false
		ids[e.id] = true
		if e.source != "local" or not e.get("all_day") is bool or e.color.length() != 7 or not e.color.begins_with("#") or not Color.html_is_valid(e.color):
			return false
		if not _valid_timestamp(e.start_datetime) or not _valid_timestamp(e.end_datetime):
			return false
		if e.end_datetime <= e.start_datetime:
			return false
		if e.all_day and (not e.start_datetime.ends_with("T00:00:00") or not e.end_datetime.ends_with("T00:00:00")):
			return false
		for stamp in [e.created_at, e.updated_at]:
			if not stamp.ends_with("Z") or not _valid_timestamp(stamp.left(-1)):
				return false
	return true


func _digits(s: String, length: int) -> bool:
	return s.length() == length and s.is_valid_int() and not s.begins_with("+") and not s.begins_with("-")


func _valid_time(s: String) -> bool:
	var parts := s.split(":")
	return parts.size() == 2 and _digits(parts[0], 2) and _digits(parts[1], 2) and int(parts[0]) < 24 and int(parts[1]) < 60


func _valid_timestamp(s: String) -> bool:
	return s.length() == 19 and CalendarDate.is_valid(s.left(10)) and s[10] == "T" and _valid_time(s.substr(11, 5)) and s[16] == ":" and _digits(s.right(2), 2) and int(s.right(2)) < 60
