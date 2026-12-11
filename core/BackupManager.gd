extends RefCounted

const Archive = preload("res://core/BackupZip.gd")
const NoteStore = preload("res://core/NoteStore.gd")
const CalendarDate = preload("res://core/CalendarDate.gd")
const REGISTRY = preload("res://core/WidgetRegistry.gd")
const FORMAT := 1
const APP_VERSION := "0.1.0"
const ROOT_FILES := ["workspace.json", "calendar_events.json", "tasks.json", "habits.json", "shortcuts.json"]

func _hash(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if not data.is_empty(): ctx.update(data)
	return ctx.finish().hex_encode()

func _read(path: String, maximum := Archive.MAX_FILE) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {"error": "Cannot read " + path}
	var before := FileAccess.get_modified_time(path)
	var size := file.get_length()
	if size > maximum: return {"error": "File exceeds backup size limit: " + path}
	var bytes := file.get_buffer(size)
	if bytes.size() != size or file.get_length() != size or FileAccess.get_modified_time(path) != before: return {"error": "File changed or could not be read: " + path}
	return {"bytes": bytes}

func _parse(bytes: PackedByteArray) -> Variant:
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes: return null
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null

func _is_regular(dir: DirAccess, name: String) -> bool:
	return not dir.is_link(name) and not dir.dir_exists(name)

func _put(files: Dictionary, path: String, bytes: PackedByteArray) -> bool:
	if files.size() >= Archive.MAX_COUNT - 1 or bytes.size() > Archive.MAX_FILE: return false
	var total := bytes.size()
	for previous in files.values(): total += previous.size()
	if total > Archive.MAX_TOTAL: return false
	files[path] = bytes
	return true

func snapshot(main: Control) -> Dictionary:
	if main.restoring or main.layout_manager.save_blocked: return {"error": "Workspace cannot be saved safely."}
	if TaskStore.load_blocked or HabitStore.load_blocked or ShortcutStore.load_blocked or not CalendarEvents.load_error.is_empty() or not ThemeManager.settings_error.is_empty():
		return {"error": "A data file is invalid or unavailable; fix it before backup."}
	for frame in main.workspace.get_children():
		if frame.is_in_group("widgets") and frame.content.get_child_count() > 0:
			var widget = frame.content.get_child(0)
			if widget.has_method("has_note_content") and widget.get("load_failed") == true: return {"error": "A note cannot be read; backup stopped."}
			if widget.has_method("flush_pending") and not widget.flush_pending(): return {"error": "A widget could not save; backup stopped."}
	for store in [TaskStore, HabitStore, ShortcutStore]:
		if not store.flush_pending(): return {"error": "A data service could not save; backup stopped."}
	if not main._save_layout(): return {"error": "Could not save the workspace; backup stopped."}
	var root := DirAccess.open("user://")
	if root == null: return {"error": "Cannot access user data."}
	var files := {}
	for name in ROOT_FILES:
		if root.is_link(name): return {"error": "Linked data files are not supported: " + name}
		if FileAccess.file_exists("user://" + name):
			var read := _read("user://" + name)
			if read.has("error"): return read
			if not _put(files, "data/" + name, read.bytes): return {"error": "Backup exceeds file count or size limits."}
	if root.is_link("settings.json"): return {"error": "Linked settings are not supported."}
	if FileAccess.file_exists("user://settings.json"):
		var existing := _read("user://settings.json")
		if existing.has("error"): return existing
		var existing_settings = _parse(existing.bytes)
		if not existing_settings is Dictionary or not existing_settings.get("theme_id", "builtin") is String: return {"error": "Invalid settings.json."}
	# Only the explicitly supported non-secret setting is exported.
	if not _put(files, "data/settings.json", JSON.stringify({"theme_id": str(ThemeManager.settings.get("theme_id", "builtin"))}).to_utf8_buffer()): return {"error": "Backup exceeds file count or size limits."}
	if root.is_link("notes"): return {"error": "Linked notes directory is not supported."}
	if DirAccess.dir_exists_absolute("user://notes"):
		var dir := DirAccess.open("user://notes")
		if dir == null: return {"error": "Cannot access notes directory."}
		for name in dir.get_files():
			if name.ends_with(".md") and NoteStore.valid_id(name.trim_suffix(".md")):
				if not _is_regular(dir, name): return {"error": "Linked note is not supported: " + name}
				var read := _read("user://notes/" + name)
				if read.has("error"): return read
				if read.bytes.get_string_from_utf8().to_utf8_buffer() != read.bytes: return {"error": "Invalid UTF-8 note: " + name}
				if not _put(files, "data/notes/" + name, read.bytes): return {"error": "Backup exceeds file count or size limits."}
	if root.is_link("themes"): return {"error": "Linked themes directory is not supported."}
	if DirAccess.dir_exists_absolute("user://themes"):
		var dir := DirAccess.open("user://themes")
		if dir == null: return {"error": "Cannot access themes directory."}
		for id in dir.get_directories():
			if dir.is_link(id) or not ThemeManager._safe_id(id) or id == "builtin": return {"error": "Invalid or linked theme: " + id}
			var theme_dir := DirAccess.open("user://themes/" + id)
			if theme_dir == null: return {"error": "Cannot access theme: " + id}
			for name in ["manifest.json", "theme.json", "preview.png"]:
				if theme_dir.is_link(name): return {"error": "Linked theme file is not supported."}
				if theme_dir.file_exists(name):
					var read := _read("user://themes/" + id + "/" + name, Archive.MAX_FILE if name == "preview.png" else ThemeManager.MAX_FILE_SIZE)
					if read.has("error"): return read
					if not _put(files, "data/themes/" + id + "/" + name, read.bytes): return {"error": "Backup exceeds file count or size limits."}
	var valid := validate_data(files, main.layout_manager)
	if valid.has("error"): return valid
	return {"files": files, "warnings": valid.warnings}

func validate_data(files: Dictionary, layouts) -> Dictionary:
	if not files.has("data/workspace.json") or not files.has("data/settings.json"): return {"error": "Required workspace or settings is missing."}
	var layout = _parse(files["data/workspace.json"])
	var settings = _parse(files["data/settings.json"])
	if not layouts._valid_layout(layout) or not _workspace_structure_valid(layout): return {"error": "Invalid workspace data."}
	if not settings is Dictionary or settings.keys() != ["theme_id"] or not settings.theme_id is String or (settings.theme_id != "builtin" and not ThemeManager._safe_id(settings.theme_id)): return {"error": "Invalid backup settings."}
	var docs := {}
	for pair in [["calendar_events.json", CalendarEvents], ["tasks.json", TaskStore], ["habits.json", HabitStore], ["shortcuts.json", ShortcutStore]]:
		var path: String = "data/" + pair[0]
		if files.has(path):
			var data = _parse(files[path])
			var validator: String = "_valid" if pair[0] == "habits.json" else "_valid_document"
			if not pair[1].call(validator, data): return {"error": "Invalid business data: " + pair[0]}
			if not _known_fields(pair[0], data): return {"error": "Unrecognized fields in " + pair[0]}
			docs[pair[0]] = data
	var themes := {}
	for path in files:
		if path.begins_with("data/notes/"):
			var content: PackedByteArray = files[path]
			if content.get_string_from_utf8().to_utf8_buffer() != content: return {"error": "Invalid UTF-8 note."}
		if path.begins_with("data/themes/"):
			var id: String = path.split("/")[2]
			themes[id] = true
	for id in themes:
		var prefix: String = "data/themes/" + id + "/"
		if not files.has(prefix + "manifest.json") or not files.has(prefix + "theme.json"): return {"error": "Theme files are incomplete: " + id}
		if files[prefix + "manifest.json"].size() > ThemeManager.MAX_FILE_SIZE or files[prefix + "theme.json"].size() > ThemeManager.MAX_FILE_SIZE: return {"error": "Theme is too large."}
		var theme_manifest = _parse(files[prefix + "manifest.json"])
		if not ThemeManager._valid_manifest(theme_manifest, id) or not ThemeManager._valid_values(_parse(files[prefix + "theme.json"])): return {"error": "Invalid theme: " + id}
		for key in theme_manifest:
			if key not in ["id", "name", "author", "version", "schema_version", "min_app_version", "description"]: return {"error": "Unsupported theme metadata: " + id}
		if files.has(prefix + "preview.png"):
			var image: PackedByteArray = files[prefix + "preview.png"]
			if image.size() < 8 or image.slice(0, 8) != PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]): return {"error": "Invalid theme preview: " + id}
	if settings.theme_id != "builtin" and not themes.has(settings.theme_id): return {"error": "Selected theme is missing."}
	var used := {}
	var warnings := []
	var all_widgets := []
	for workspace_layout in layouts.layouts_from(layout): all_widgets.append_array(workspace_layout.widgets)
	for widget in all_widgets:
		var type: String = widget.widget_type
		if not _workspace_settings_valid(widget): return {"error": "Invalid or unsupported widget settings."}
		if REGISTRY.find(type).is_empty(): return {"error": "Unknown widget type: " + type}
		var kind: String = {"quick_notes": "note_id", "smart_notes": "note_id", "tasks": "list_id", "habit_tracker": "habit_id", "quick_links": "group_id"}.get(type, "")
		if kind.is_empty(): continue
		var id = widget.settings.get(kind)
		if not id is String or not NoteStore.valid_id(id): return {"error": "Invalid widget resource ID."}
		var key: String = kind + ":" + str(id)
		if used.has(key): return {"error": "A resource is associated with multiple widgets."}
		used[key] = true
		if kind == "note_id" and not files.has("data/notes/" + id + ".md"): return {"error": "A linked note is missing."}
		if kind == "habit_id" and (not docs.has("habits.json") or not docs["habits.json"].habits.has(id)): return {"error": "A linked habit is missing."}
		if kind == "list_id" and not docs.get("tasks.json", {}).get("tasks", []).any(func(task): return task.list_id == id): warnings.append("Task list " + id + " has no records: it may be empty or missing.")
		if kind == "group_id" and not docs.get("shortcuts.json", {}).get("shortcuts", []).any(func(item): return item.group_id == id): warnings.append("Shortcut group " + id + " has no records: it may be empty or missing.")
	return {"layout": layout, "docs": docs, "themes": themes, "warnings": warnings}

func _known_fields(name: String, data: Dictionary) -> bool:
	var top: Array = ["schema_version", "events" if name == "calendar_events.json" else ("tasks" if name == "tasks.json" else ("habits" if name == "habits.json" else "shortcuts"))]
	for key in data:
		if key not in top: return false
	var fields: Array = []
	var records: Array = []
	match name:
		"calendar_events.json":
			fields = ["id", "title", "description", "color", "source", "start_datetime", "end_datetime", "created_at", "updated_at", "all_day"]
			records = data.events
		"tasks.json":
			fields = ["id", "list_id", "title", "completed", "created_at", "updated_at", "completed_at", "sort_order", "due_date", "priority"]
			records = data.tasks
		"habits.json":
			fields = ["title", "start_date", "checkins"]
			records = data.habits.values()
		"shortcuts.json":
			fields = ["id", "group_id", "title", "type", "target", "icon_type", "icon_value", "icon_color", "sort_order"]
			records = data.shortcuts
	for record in records:
		for key in record:
			if key not in fields: return false
	return true

func _workspace_structure_valid(layout: Dictionary) -> bool:
	for key in layout:
		if key not in ["schema_version", "snap_enabled", "window", "widgets", "workspaces", "active_workspace_id"]: return false
	if layout.has("workspaces"):
		for item in layout.workspaces:
			for key in item:
				if key not in ["id", "name", "layout"]: return false
			if not _workspace_structure_valid(item.layout): return false
	for key in layout.window:
		if key not in ["position", "size"]: return false
	for vector in [layout.window.position, layout.window.size]:
		for key in vector:
			if key not in ["x", "y"]: return false
	for widget in layout.widgets:
		for key in widget:
			if key not in ["instance_id", "widget_type", "position", "size", "z_order", "settings"]: return false
		for vector in [widget.position, widget.size]:
			for key in vector:
				if key not in ["x", "y"]: return false
	return true


func _workspace_settings_valid(widget: Dictionary) -> bool:
	var settings: Dictionary = widget.settings
	var resource_key: String = {"quick_notes": "note_id", "smart_notes": "note_id", "tasks": "list_id", "habit_tracker": "habit_id", "quick_links": "group_id"}.get(widget.widget_type, "")
	for key in settings:
		if key not in ["content", "appearance", resource_key]: return false
	if settings.has("appearance") and not ThemeManager._valid_widget_values(settings.appearance): return false
	if settings.has("content"):
		if not settings.content is Dictionary: return false
		var keys: Array = {
			"date_time": ["use_24_hour", "show_seconds", "show_date", "show_progress", "font_size"],
			"calendar": [],
			"countdown": ["title", "target_date", "start_date", "display_format", "show_title", "show_target_date", "show_progress"],
			"quick_notes": ["title", "font_size", "show_title", "show_count", "show_status"],
			"smart_notes": ["title", "font_size", "show_title", "show_count", "show_status", "default_mode"],
			"tasks": ["title", "show_title", "show_progress", "show_filters", "show_completed"],
			"habit_tracker": ["show_title", "show_current", "show_best", "show_total", "show_rate", "range"],
			"quick_links": ["title", "mode", "show_title", "show_names", "show_url", "icon_size"]
		}.get(widget.widget_type, [])
		for key in settings.content:
			var value = settings.content[key]
			if key not in keys: return false
			if key.begins_with("show_") or key == "use_24_hour":
				if not value is bool: return false
			elif key in ["font_size", "icon_size"]:
				if not (value is int or value is float) or not is_finite(value) or value != floor(value): return false
				var minimum := 28 if key == "icon_size" else (20 if widget.widget_type == "date_time" else 10)
				var maximum := 64 if key == "icon_size" else (72 if widget.widget_type == "date_time" else 36)
				if value < minimum or value > maximum: return false
			else:
				if not value is String or value.length() > 2048: return false
				if key == "display_format" and value not in ["days", "weeks_days"]: return false
				if key == "default_mode" and value not in ["source", "reading"]: return false
				if key == "mode" and value not in ["grid", "list"]: return false
				if key == "range" and value not in ["auto", "28", "84", "365"]: return false
				if key == "target_date" and not CalendarDate.is_valid(value): return false
				if key == "start_date" and not value.is_empty() and not CalendarDate.is_valid(value): return false
		if widget.widget_type == "countdown":
			var start: String = settings.content.get("start_date", "")
			var target: String = settings.content.get("target_date", "")
			if not start.is_empty() and not target.is_empty() and start >= target: return false
	return true

func export_backup(destination: String, main: Control) -> Dictionary:
	if destination.is_empty() or not destination.to_lower().ends_with(".zip"): return {"error": "Choose a .zip file."}
	if FileAccess.file_exists(destination) or DirAccess.dir_exists_absolute(destination): return {"error": "File already exists; choose a new name."}
	var result := snapshot(main)
	if result.has("error"): return result
	var files: Dictionary = result.files
	if files.size() + 1 > Archive.MAX_COUNT: return {"error": "Too many files for a backup."}
	var total := 0
	var records := []
	var paths := files.keys()
	paths.sort()
	for path in paths:
		var bytes: PackedByteArray = files[path]
		total += bytes.size()
		if bytes.size() > Archive.MAX_FILE or total > Archive.MAX_TOTAL: return {"error": "Backup exceeds size limits."}
		records.append({"path": path, "size": bytes.size(), "sha256": _hash(bytes)})
	var manifest := {"backup_format_version": FORMAT, "application_version": APP_VERSION, "created_at": Time.get_datetime_string_from_system(true) + "Z", "files": records}
	var manifest_bytes := JSON.stringify(manifest, "\t").to_utf8_buffer()
	if manifest_bytes.size() > Archive.MAX_FILE or total + manifest_bytes.size() > Archive.MAX_TOTAL: return {"error": "Backup manifest exceeds size limits."}
	var temporary := destination + "." + Crypto.new().generate_random_bytes(16).hex_encode() + ".tmp"
	if FileAccess.file_exists(temporary) or DirAccess.dir_exists_absolute(temporary): return {"error": "Cannot create temporary backup."}
	var writer := ZIPPacker.new()
	var error := writer.open(temporary)
	if error != OK: return {"error": "Cannot create backup: " + error_string(error)}
	paths.push_front("manifest.json")
	files["manifest.json"] = manifest_bytes
	for path in paths:
		error = writer.start_file(path)
		if error == OK: error = writer.write_file(files[path])
		if error == OK: error = writer.close_file()
		if error != OK: break
	var close_error := writer.close()
	if error == OK: error = close_error
	if error == OK:
		var checked := validate_backup(temporary, main.layout_manager)
		if checked.has("error"): error = ERR_FILE_CORRUPT
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return {"error": "Could not create or verify backup: " + error_string(error)}
	if FileAccess.file_exists(destination) or DirAccess.dir_exists_absolute(destination):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return {"error": "Destination already exists; backup was not overwritten."}
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(destination))
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return {"error": "Could not finish backup: " + error_string(error)}
	var archive := FileAccess.open(destination, FileAccess.READ)
	return {"path": destination, "size": archive.get_length() if archive != null else 0, "warnings": result.warnings}

func validate_backup(path: String, layouts) -> Dictionary:
	var source := _read(path, Archive.MAX_ARCHIVE)
	if source.has("error"): return source
	return validate_backup_bytes(source.bytes, layouts)


# The caller may retain these bytes for a future explicitly approved restore.
# Validation and bounded decompression never reopen the user-supplied path.
func validate_backup_bytes(snapshot: PackedByteArray, layouts, include_contents := false) -> Dictionary:
	var checked := Archive.preflight_bytes(snapshot)
	if checked.has("error"): return checked
	if not checked.entries.has("manifest.json"): return {"error": "Manifest is missing."}
	var manifest_entry := Archive.decode_entry(snapshot, checked.entries["manifest.json"])
	if manifest_entry.has("error"): return manifest_entry
	var manifest = _parse(manifest_entry.bytes)
	if not manifest is Dictionary or manifest.get("backup_format_version") != FORMAT or not manifest.get("application_version") is String or not manifest.get("created_at") is String or not manifest.get("files") is Array:
		return {"error": "Invalid or unsupported backup manifest."}
	if ThemeManager._version(manifest.application_version).is_empty() or not manifest.created_at.ends_with("Z") or not CalendarEvents._valid_timestamp(manifest.created_at.left(-1)):
		return {"error": "Invalid backup version or creation time."}
	if manifest.size() != 4 or manifest.files.size() != checked.entries.size() - 1:
		return {"error": "Manifest file list does not match ZIP."}
	var files := {}
	for record in manifest.files:
		if not record is Dictionary or record.size() != 3 or not record.get("path") is String or not record.get("sha256") is String or not (record.get("size") is int or record.get("size") is float):
			return {"error": "Invalid file record."}
		var name: String = record.path
		if name == "manifest.json" or not checked.entries.has(name) or files.has(name) or record.size != checked.sizes[name] or record.sha256.length() != 64:
			return {"error": "Manifest entry does not match ZIP."}
		var decoded := Archive.decode_entry(snapshot, checked.entries[name])
		if decoded.has("error"): return decoded
		var bytes: PackedByteArray = decoded.bytes
		if bytes.size() != record.size or _hash(bytes) != record.sha256:
			return {"error": "Backup checksum or size mismatch: " + name}
		files[name] = bytes
	var valid := validate_data(files, layouts)
	if valid.has("error"): return valid
	var notes := 0
	for name in files:
		if name.begins_with("data/notes/"): notes += 1
	var docs: Dictionary = valid.docs
	var result := {"created_at": manifest.created_at, "application_version": manifest.application_version, "backup_format_version": manifest.backup_format_version, "notes": notes, "tasks": docs.get("tasks.json", {}).get("tasks", []).size(), "habits": docs.get("habits.json", {}).get("habits", {}).size(), "shortcuts": docs.get("shortcuts.json", {}).get("shortcuts", []).size(), "themes": valid.themes.size(), "total_bytes": checked.total, "files": files.keys(), "warnings": valid.warnings}
	if include_contents: result["contents"] = files
	return result
