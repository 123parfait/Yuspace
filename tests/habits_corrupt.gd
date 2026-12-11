extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var file := FileAccess.open("user://habits.json", FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	var store = root.get_node("HabitStore")
	store._load()
	assert(store.load_blocked and not store.error.is_empty())
	assert(store.create("Habit", "2028-01-01").is_empty())
	assert(FileAccess.get_file_as_string("user://habits.json") == "{ broken")
	print("PASS habits corrupt protection")
	quit()
