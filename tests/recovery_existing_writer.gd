extends SceneTree
const JsonFile = preload("res://core/JsonFile.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	assert(not root.get_node("RecoveryGate").blocked)
	var ready := FileAccess.open(OS.get_environment("YUSPACE_TEST_READY"), FileAccess.WRITE)
	ready.store_string("ready")
	ready.close()
	while not FileAccess.file_exists(OS.get_environment("YUSPACE_TEST_GO")): OS.delay_msec(50)
	assert(JsonFile.replace("user://tasks.json", {"schema_version": 1, "tasks": []}) == OK)
	print("PASS pre-existing process can still write")
	quit()
