extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 8: await process_frame


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	var point := control.get_global_rect().get_center()
	var view := control.get_viewport()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	view.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		view.push_input(event, true)
	await settle()


func input_text(field: LineEdit, value: String) -> void:
	await click(field)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		field.get_viewport().push_input(event, true)
	await settle()


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var lib = main.library
	var previous_layout := FileAccess.file_exists("user://workspace.json")
	var previous_events := FileAccess.file_exists("user://calendar_events.json")
	await click(main.add_button)
	assert(lib.visible and lib.rows.get_child_count() == 8 and lib.rows.columns == 2)
	await click(lib.categories.get_child(2))
	assert(not lib.rows.get_node("calendar").visible and lib.rows.get_node("countdown").visible)
	assert(not lib.rows.get_node("countdown/Margin/Content/Add").disabled)
	assert(not lib.rows.get_node("quick_notes/Margin/Content/Add").disabled)
	await input_text(lib.search, "calendar")
	assert(lib.get_node("Content/Empty").visible and not lib.get_node("Content/Scroll").visible)
	await click(lib.categories.get_child(0))
	assert(lib.rows.get_node("calendar").visible and not lib.rows.get_node("date_time").visible)
	await click(lib.get_ok_button())
	assert(FileAccess.file_exists("user://workspace.json") == previous_layout)
	assert(FileAccess.file_exists("user://calendar_events.json") == previous_events)
	await click(main.add_button)
	lib.size = Vector2i(400, 600)
	await settle()
	assert(lib.rows.columns == 1)
	lib.size = Vector2i(590, 600)
	await settle()
	assert(lib.rows.columns == 2)
	lib.size = Vector2i(800, 620)
	await settle()
	assert(lib.rows.columns == 2)
	lib.size = Vector2i(1000, 620)
	await settle()
	assert(lib.rows.columns == 3)
	var manager = root.get_node("ThemeManager")
	for folder in ["nordic", "warm-paper", "retro"]:
		var path := ProjectSettings.globalize_path("res://examples/themes/" + folder)
		var entry: Dictionary = manager.inspect_theme(path)
		assert(not entry.has("error") and manager.import_theme(path).is_empty())
		var problem: String = manager.select_theme(entry.id)
		assert(problem.is_empty())
		assert(lib.rows.get_node("calendar/Margin/Content/Preview").widget_type == "calendar")
	assert(manager.select_theme("builtin").is_empty())
	await click(lib.rows.get_node("calendar/Margin/Content/Add"))
	assert(not lib.visible and main._widget_count() == 1)
	await click(main.add_button)
	await click(lib.rows.get_node("calendar/Margin/Content/Add"))
	assert(not lib.visible and main._widget_count() == 2)
	await click(main.add_button)
	await click(lib.rows.get_node("calendar/Margin/Content/Add"))
	assert(not lib.visible and main._widget_count() == 3)
	await click(main.add_button)
	await click(lib.rows.get_node("calendar/Margin/Content/Add"))
	assert(lib.visible and lib.message.text.contains("Not enough space") and main._widget_count() == 3)
	print("PASS widget library search, filters, sizing and addition")
	quit()
