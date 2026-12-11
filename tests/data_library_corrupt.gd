extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var file := FileAccess.open("user://tasks.json", FileAccess.WRITE)
	file.store_string("{ corrupt")
	file.close()
	var store = root.get_node("TaskStore")
	store._load()
	assert(store.load_blocked)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var result: Dictionary = main.DATA_RESOURCES.collect(main)
	assert(not result.errors.is_empty() and result.errors[0].contains("tasks.json"))
	assert(not main.restore_resource("tasks", "11111111111111111111111111111111", "", "").is_empty())
	assert(main._widget_count() == 0 and FileAccess.get_file_as_string("user://tasks.json") == "{ corrupt")
	print("PASS data library corrupt protection")
	quit()
