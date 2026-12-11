extends RefCounted

const NoteStore = preload("res://core/NoteStore.gd")

# Only enumerate YUSPACE-owned notes and validated in-memory stores.
static func collect(main: Control) -> Dictionary:
	var items := []
	var errors := []
	var root := DirAccess.open("user://")
	if root == null:
		errors.append("Cannot access the user data directory.")
	elif root.is_link("notes"):
		errors.append("Notes directory is a link and was not scanned.")
	elif DirAccess.dir_exists_absolute(NoteStore.NOTES_DIR):
		var dir := DirAccess.open(NoteStore.NOTES_DIR)
		if dir == null:
			errors.append("Cannot read the notes directory.")
		else:
			dir.list_dir_begin()
			var name := dir.get_next()
			while not name.is_empty():
				if not dir.current_is_dir() and name.ends_with(".md") and NoteStore.valid_id(name.trim_suffix(".md")):
					var id := name.trim_suffix(".md")
					var item := {"kind": "notes", "id": id, "name": "Note " + id.substr(0, 8), "summary": name, "error": ""}
					if dir.is_link(name):
						item.error = "Linked note was not read."
					else:
						var result := NoteStore.read(id)
						if result.has("error"): item.error = result.error
						else: item.summary = "%s · %d characters" % [name, result.content.length()]
					items.append(item)
				name = dir.get_next()
			dir.list_dir_end()
	if TaskStore.load_blocked:
		errors.append(TaskStore.error)
	else:
		var groups := {}
		for task in TaskStore.tasks:
			if not groups.has(task.list_id): groups[task.list_id] = {"total": 0, "done": 0}
			groups[task.list_id].total += 1
			if task.completed: groups[task.list_id].done += 1
		for id in groups:
			items.append({"kind": "tasks", "id": id, "name": "Task list " + id.substr(0, 8), "summary": "%d tasks · %d completed" % [groups[id].total, groups[id].done], "error": ""})
	if HabitStore.load_blocked:
		errors.append(HabitStore.error)
	else:
		for id in HabitStore.habits:
			var habit: Dictionary = HabitStore.get_habit(id)
			items.append({"kind": "habits", "id": id, "name": habit.title, "summary": "Started %s · %d check-ins" % [habit.start_date, habit.checkins.size()], "error": ""})
	if ShortcutStore.load_blocked:
		errors.append(ShortcutStore.error)
	else:
		var groups := {}
		for entry in ShortcutStore.shortcuts:
			groups[entry.group_id] = groups.get(entry.group_id, 0) + 1
		for id in groups:
			items.append({"kind": "shortcuts", "id": id, "name": "Shortcut group " + id.substr(0, 8), "summary": "%d shortcuts" % groups[id], "error": ""})
	for item in items:
		item["in_use"] = main.resource_in_use(item.kind, item.id)
		var title: String = main.resource_title(item.kind, item.id)
		if not title.is_empty() and item.kind != "habits": item.name = title
	items.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0 if a.name != b.name else a.id < b.id)
	return {"items": items, "errors": errors}
