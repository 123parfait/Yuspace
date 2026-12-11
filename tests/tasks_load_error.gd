extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10: await process_frame


func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		control.get_viewport().push_input(event, true)
	await settle()


func run() -> void:
	root.size = Vector2i(1100, 720)
	var file := FileAccess.open("user://tasks.json", FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	var store = root.get_node("TaskStore")
	store._load()
	assert(store.load_blocked and store.flush_pending())
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	await click(main.add_button)
	await click(main.library.categories.get_child(2))
	await click(main.library.rows.get_node("tasks/Margin/Content/Add"))
	var frame = get_nodes_in_group("widgets")[0]
	var widget = frame.content.get_child(0)
	assert(widget.error_button.visible and not widget.input.editable)
	assert(not store.add(widget.list_id, "Should not overwrite"))
	assert(FileAccess.get_file_as_string("user://tasks.json") == "{broken")
	file = FileAccess.open("user://tasks.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 1, "tasks": []}))
	file.close()
	await click(widget.error_button)
	assert(not store.load_blocked and widget.input.editable and not widget.error_button.visible)
	print("PASS tasks corrupted-file protection")
	quit()
