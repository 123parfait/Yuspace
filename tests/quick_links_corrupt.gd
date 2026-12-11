extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var file := FileAccess.open("user://shortcuts.json", FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	var store = root.get_node("ShortcutStore")
	store._load()
	assert(store.load_blocked and not store.error.is_empty())
	assert(not store.save("11111111111111111111111111111111", "", {"title": "Test", "target": "https://example.com", "icon_type": "auto", "icon_value": "", "icon_color": "#123456"}))
	assert(FileAccess.get_file_as_string("user://shortcuts.json") == "{ broken")
	var malicious := {"schema_version": 1, "shortcuts": [{"id": "11111111111111111111111111111111", "group_id": "22222222222222222222222222222222", "title": "Bad", "type": "url", "target": "javascript:alert(1)", "icon_type": "auto", "icon_value": "", "icon_color": "#123456", "sort_order": 0}]}
	file = FileAccess.open("user://shortcuts.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(malicious))
	file.close()
	var original := FileAccess.get_file_as_string("user://shortcuts.json")
	store._load()
	assert(store.load_blocked and FileAccess.get_file_as_string("user://shortcuts.json") == original)
	print("PASS quick links corrupt protection")
	quit()
