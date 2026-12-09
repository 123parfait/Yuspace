extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 6:
		await process_frame


func click(button: Control) -> void:
	assert(button.is_visible_in_tree())
	var point := button.get_global_rect().get_center()
	var view := button.get_viewport()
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


func click_list(list: ItemList, index: int) -> void:
	var point := list.get_global_transform_with_canvas() * list.get_item_rect(index).get_center()
	var view := list.get_viewport()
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


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var manager = root.get_node("ThemeManager")
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "fallback":
		assert(manager.current_id == "builtin" and manager.settings.unrelated == "preserved")
		assert(manager.settings.theme_id == "nordic")
		print("PASS theme management: fallback")
		quit()
		return
	if phase == "restart":
		assert(manager.current_id == "nordic" and manager.values.colors.accent == "#8fcbc3")
		var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
		assert(settings.theme_id == "nordic" and settings.unrelated == "preserved")
		var corrupt := FileAccess.open("user://themes/nordic/theme.json", FileAccess.WRITE)
		corrupt.store_string("{")
		corrupt.close()
		print("PASS theme management: restart")
		quit()
		return
	var settings_file := FileAccess.open("user://settings.json", FileAccess.WRITE)
	settings_file.store_string(JSON.stringify({"unrelated":"preserved"}))
	settings_file.close()
	manager._load_settings()
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var saved_layout := FileAccess.get_file_as_string("user://workspace.json")
	var saved_events := FileAccess.get_file_as_string("user://calendar_events.json")
	var frames := get_nodes_in_group("widgets")
	var geometries := frames.map(func(frame): return [frame.instance_id, frame.position, frame.size, frame.widget_settings.duplicate(true)])
	await click(main.get_node("MainLayout/TopBar/Margin/Content/SettingsButton"))
	var dialog = main.get_node("GlobalSettings")
	assert(dialog.size.y <= 560)
	assert(dialog.visible and dialog.list.get_item_text(0).contains("YUSPACE Default"))
	assert(dialog.entries[0].id == "builtin" and manager.current_id == "builtin")
	await click(dialog.get_node("Layout/Content/Actions/Import"))
	assert(dialog.chooser.visible)
	dialog.chooser.current_dir = ProjectSettings.globalize_path("res://examples/themes/nordic")
	await settle()
	await click(dialog.chooser.get_ok_button())
	assert(not dialog.chooser.visible and dialog.message.text.begins_with("Theme imported"))
	assert(manager.current_id == "builtin" and dialog.entries.any(func(e): return e.id == "nordic"))
	var installed := FileAccess.get_file_as_string("user://themes/nordic/theme.json")
	var source := "user://invalid-source"
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(source)) == OK)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://examples/themes/nordic/manifest.json"))
	var file := FileAccess.open(source + "/manifest.json", FileAccess.WRITE)
	manifest.id = "../escape"
	file.store_string(JSON.stringify(manifest))
	file.close()
	file = FileAccess.open(source + "/theme.json", FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	assert(not manager.import_theme(source).is_empty())
	manifest.id = "invalid"
	manifest.schema_version = 999
	file = FileAccess.open(source + "/manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	assert(not manager.import_theme(source).is_empty())
	manifest.schema_version = 1
	file = FileAccess.open(source + "/manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	file = FileAccess.open(source + "/theme.json", FileAccess.WRITE)
	file.store_string("{")
	file.close()
	assert(not manager.import_theme(source).is_empty())
	assert(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://themes/invalid")))
	assert(FileAccess.get_file_as_string("user://themes/nordic/theme.json") == installed)
	file = FileAccess.open(source + "/theme.json", FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	file = FileAccess.open(source + "/plugin.exe", FileAccess.WRITE)
	file.store_string("disallowed")
	file.close()
	assert(not manager.import_theme(source).is_empty())
	assert(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://themes/invalid")))
	var nordic_index := -1
	for i in dialog.entries.size():
		if dialog.entries[i].id == "nordic": nordic_index = i
	await click_list(dialog.list, nordic_index)
	assert(manager.current_id == "builtin" and dialog.details.get_node("Name").text == "Nordic")
	await click(dialog.details.get_node("Apply"))
	assert(manager.current_id == "nordic" and main.get_node("Background").color == Color("#1b2733"))
	assert(frames.map(func(frame): return [frame.instance_id, frame.position, frame.size, frame.widget_settings.duplicate(true)]) == geometries)
	assert(FileAccess.get_file_as_string("user://workspace.json") == saved_layout)
	assert(FileAccess.get_file_as_string("user://calendar_events.json") == saved_events)
	await click_list(dialog.list, 0)
	await click(dialog.details.get_node("Apply"))
	assert(manager.current_id == "builtin")
	await click(dialog.get_node("Layout/Content/Actions/Import"))
	dialog.chooser.current_dir = ProjectSettings.globalize_path("res://examples/themes/nordic")
	await settle()
	await click(dialog.chooser.get_ok_button())
	assert(dialog.message.text.contains("already exists") and FileAccess.get_file_as_string("user://themes/nordic/theme.json") == installed)
	await click_list(dialog.list, nordic_index)
	await click(dialog.details.get_node("Apply"))
	assert(manager.current_id == "nordic")
	assert(not manager.select_theme("../nordic").is_empty() and manager.current_id == "nordic")
	await click(dialog.get_ok_button())
	assert(not dialog.visible)
	print("PASS theme management: exercise")
	quit()
