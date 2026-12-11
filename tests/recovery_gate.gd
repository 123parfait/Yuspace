extends SceneTree
const NoteStore = preload("res://core/NoteStore.gd")
const JsonFile = preload("res://core/JsonFile.gd")
const Layout = preload("res://core/LayoutManager.gd")
const ID := "11111111111111111111111111111111"
const GROUP := "22222222222222222222222222222222"

func _initialize() -> void: call_deferred("run")

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var gate = root.get_node("RecoveryGate")
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "seed":
		assert(not gate.blocked)
		assert(NoteStore.write(ID, "original note") == OK)
		var file := FileAccess.open("user://tasks.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema_version": 1, "tasks": [{"id": ID, "list_id": GROUP, "title": "Before", "completed": false, "created_at": "2028-01-01T00:00:00Z", "updated_at": "2028-01-01T00:00:00Z", "completed_at": "", "sort_order": 0}]}))
		file.close()
		var themes := ProjectSettings.globalize_path("user://themes")
		if DirAccess.dir_exists_absolute(themes): assert(DirAccess.remove_absolute(themes) == OK)
		assert(DirAccess.make_dir_absolute(ProjectSettings.globalize_path("user://yuspace_restore_transaction")) == OK)
		file = FileAccess.open("user://yuspace_restore_transaction/journal.json", FileAccess.WRITE)
		file.store_string("{ corrupt transaction")
		file.close()
		print("PASS recovery gate: seed")
		quit()
		return
	if phase == "blocked":
		assert(gate.blocked and not gate.reason.is_empty())
		assert(root.get_node("TaskStore").load_blocked and root.get_node("TaskStore").tasks.is_empty())
		assert(root.get_node("HabitStore").load_blocked and root.get_node("ShortcutStore").load_blocked)
		assert(not root.get_node("CalendarEvents").load_error.is_empty())
		assert(not DirAccess.dir_exists_absolute("user://themes"))
		assert(NoteStore.read(ID).has("error") and NoteStore.write(ID, "overwrite") == ERR_UNAVAILABLE)
		assert(JsonFile.replace("user://tasks.json", {}) == ERR_UNAVAILABLE)
		var layout := Layout.new()
		assert(layout.load_layout().is_empty() and layout.save_blocked and not layout.save_layout({}))
		root.get_node("TaskStore").retry()
		assert(root.get_node("TaskStore").load_blocked and root.get_node("TaskStore").tasks.is_empty())
		assert(FileAccess.get_file_as_string(NoteStore.path(ID)) == "original note")
		assert(FileAccess.get_file_as_string("user://tasks.json").contains("Before"))
		assert(FileAccess.get_file_as_string("user://yuspace_restore_transaction/journal.json") == "{ corrupt transaction")
		var bootstrap = load("res://app/Bootstrap.tscn").instantiate()
		root.add_child(bootstrap)
		for i in 5: await process_frame
		assert(bootstrap.get_node("RecoveryError").visible and root.get_node_or_null("Main") == null)
		# Remove only the isolated test sentinel, then verify this process stays blocked.
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path("user://yuspace_restore_transaction/journal.json")) == OK)
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path("user://yuspace_restore_transaction")) == OK)
		assert(gate.blocked and NoteStore.write(ID, "overwrite") == ERR_UNAVAILABLE)
		print("PASS recovery gate: blocked")
		quit()
		return
	assert(not gate.blocked)
	assert(root.get_node("TaskStore").for_list(GROUP)[0].title == "Before")
	assert(NoteStore.read(ID).content == "original note")
	assert(DirAccess.dir_exists_absolute("user://themes"))
	var bootstrap = load("res://app/Bootstrap.tscn").instantiate()
	root.add_child(bootstrap)
	for i in 10: await process_frame
	assert(current_scene != null and current_scene.scene_file_path == "res://app/Main.tscn")
	print("PASS recovery gate: clean")
	quit()
