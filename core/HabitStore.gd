extends Node

signal changed(id: String)
const JsonFile = preload("res://core/JsonFile.gd")
const Date = preload("res://core/CalendarDate.gd")
const PATH := "user://habits.json"
var habits: Dictionary = {}
var dirty := false
var load_blocked := false
var error := ""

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
	if file == null or json.parse(file.get_as_text()) != OK or not _valid(json.data):
		load_blocked = true
		error = "Cannot read habits.json. Original file preserved; fix it and retry."
		return
	habits = json.data.habits
	load_blocked = false
	error = ""

func _valid(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema_version") != 1 or not data.get("habits") is Dictionary: return false
	for id in data.habits:
		var h = data.habits[id]
		if not valid_id(id) or not h is Dictionary or not h.get("title") is String or h.title.strip_edges().is_empty() or not h.get("start_date") is String or not Date.is_valid(h.start_date) or not h.get("checkins") is Array: return false
		var seen := {}
		for date in h.checkins:
			if not date is String or not Date.is_valid(date) or date < h.start_date or seen.has(date): return false
			seen[date] = true
	return true

func valid_id(id: String) -> bool:
	if id.length() != 32: return false
	for c in id:
		if c not in "0123456789abcdef": return false
	return true

func create(title: String, start: String) -> String:
	if load_blocked or title.strip_edges().is_empty() or not Date.is_valid(start): return ""
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	while habits.has(id): id = Crypto.new().generate_random_bytes(16).hex_encode()
	habits[id] = {"title": title.strip_edges(), "start_date": start, "checkins": []}
	_commit(id)
	return id

func get_habit(id: String) -> Dictionary:
	return habits.get(id, {}).duplicate(true)

func update_details(id: String, title: String, start: String) -> bool:
	if load_blocked or not habits.has(id) or title.strip_edges().is_empty() or not Date.is_valid(start): return false
	for date in habits[id].checkins:
		if date < start: return false
	habits[id].title = title.strip_edges()
	habits[id].start_date = start
	_commit(id)
	return true

func set_checked(id: String, date: String, checked: bool, today := "") -> bool:
	if today.is_empty(): today = Time.get_date_string_from_system()
	if load_blocked or not habits.has(id) or not Date.is_valid(date) or not Date.is_valid(today) or date < habits[id].start_date or date > today: return false
	var checkins: Array = habits[id].checkins
	if checked and not checkins.has(date): checkins.append(date)
	elif not checked and checkins.has(date): checkins.erase(date)
	else: return true
	checkins.sort()
	_commit(id)
	return true

static func statistics(habit: Dictionary, today: String) -> Dictionary:
	var start: String = habit.start_date
	var valid := []
	for date in habit.checkins:
		if date >= start and date <= today: valid.append(date)
	valid.sort()
	var best := 0
	var run := 0
	var previous := ""
	for date in valid:
		run = run + 1 if not previous.is_empty() and Date.days_between(previous, date) == 1 else 1
		best = maxi(best, run)
		previous = date
	var current := 0
	var cursor := today if valid.has(today) else Date.add_days(today, -1)
	while cursor >= start and valid.has(cursor):
		current += 1
		cursor = Date.add_days(cursor, -1)
	var days := maxi(0, Date.days_between(start, today) + 1)
	return {"current": current, "best": best, "total": valid.size(), "rate": float(valid.size()) / days if days > 0 else 0.0}

func _commit(id: String) -> void:
	dirty = true
	flush_pending()
	changed.emit(id)

func flush_pending() -> bool:
	if not dirty: return true
	if load_blocked: return false
	var result := JsonFile.replace(PATH, {"schema_version": 1, "habits": habits})
	if result != OK:
		error = "Could not save habits: " + error_string(result) + ". Click Retry."
		changed.emit("")
		return false
	dirty = false
	error = ""
	return true

func retry() -> void:
	if load_blocked: _load()
	else: flush_pending()
	changed.emit("")
