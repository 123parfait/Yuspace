extends SceneTree

func _initialize() -> void: call_deferred("run")

func zip(path: String, entries: Array) -> void:
	var writer := ZIPPacker.new()
	assert(writer.open(path) == OK)
	for entry in entries:
		assert(writer.start_file(entry[0]) == OK)
		assert(writer.write_file(entry[1].to_utf8_buffer()) == OK)
		assert(writer.close_file() == OK)
	assert(writer.close() == OK)

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var manager = main.get_node("BackupDialog").manager
	var archive = load("res://core/BackupZip.gd")
	var path := "user://bad.zip"
	zip(path, [["../escape", "bad"]])
	assert(archive.preflight(path).has("error"))
	zip(path, [["/absolute", "bad"]])
	assert(archive.preflight(path).has("error"))
	zip(path, [["data/workspace.json", "x"], ["data/workspace.json", "y"]])
	assert(archive.preflight(path).has("error"))
	zip(path, [["data/workspace.json", "x"]])
	assert(manager.validate_backup(path, main.layout_manager).has("error"))
	zip(path, [["manifest.json", JSON.stringify({"backup_format_version": 2, "application_version": "0.1.0", "created_at": "2028-01-01T00:00:00Z", "files": []})]])
	assert(manager.validate_backup(path, main.layout_manager).has("error"))
	var manifest := {"backup_format_version": 1, "application_version": "0.1.0", "created_at": "2028-01-01T00:00:00Z", "files": [{"path": "data/workspace.json", "size": 1, "sha256": "0".repeat(64)}]}
	zip(path, [["manifest.json", JSON.stringify(manifest)], ["data/workspace.json", "x"]])
	assert(manager.validate_backup(path, main.layout_manager).has("error"))
	var bytes := FileAccess.get_file_as_bytes(path)
	var central := -1
	for i in bytes.size() - 4:
		if bytes[i] == 80 and bytes[i + 1] == 75 and bytes[i + 2] == 1 and bytes[i + 3] == 2:
			central = i
			break
	assert(central >= 0)
	bytes[central + 24] = 0
	bytes[central + 25] = 0
	bytes[central + 26] = 0
	bytes[central + 27] = 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	assert(archive.preflight(path).has("error"))
	zip(path, [["manifest.json", "{}"]])
	bytes = FileAccess.get_file_as_bytes(path)
	central = -1
	for i in bytes.size() - 4:
		if bytes[i] == 80 and bytes[i + 1] == 75 and bytes[i + 2] == 1 and bytes[i + 3] == 2:
			central = i
			break
	bytes[central + 5] = 3
	bytes[central + 40] = 0
	bytes[central + 41] = 0xa0
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	assert(archive.preflight(path).has("error"))
	zip(path, [["manifest.json", "{}"]])
	bytes = FileAccess.get_file_as_bytes(path)
	var eocd := bytes.size() - 22
	bytes[eocd + 8] = 1
	bytes[eocd + 9] = 8
	bytes[eocd + 10] = 1
	bytes[eocd + 11] = 8
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	assert(archive.preflight(path).has("error"))
	assert(not FileAccess.file_exists("user://escape"))
	print("PASS backup hostile ZIP checks")
	quit()
