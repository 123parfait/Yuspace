extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10: await process_frame


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	var pos := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = down
		control.get_viewport().push_input(event, true)
	await settle()


func select_tab(dialog, index: int) -> void:
	var bar: TabBar = dialog.tabs.get_tab_bar()
	var pos := bar.get_global_transform_with_canvas() * bar.get_tab_rect(index).get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = down
		bar.get_viewport().push_input(event, true)
	await settle()
	assert(dialog.tabs.current_tab == index)


func run() -> void:
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	for id in ["date_time", "calendar", "countdown"]:
		await click(main.add_button)
		var lib = main.library
		lib.get_node("Content/Scroll").ensure_control_visible(lib.rows.get_node(id))
		await settle()
		await click(lib.rows.get_node(id + "/Margin/Content/Add"))
		assert(not lib.visible)
	assert(main._widget_count() == 3)
	await click(main.edit_button)
	var frames := get_nodes_in_group("widgets")
	var geometry := []
	for frame in frames: geometry.append(Rect2(frame.position, frame.size))
	var saved := FileAccess.get_file_as_string("user://workspace.json")
	for i in frames.size():
		main.targets.select(i)
		await click(main.tools_bar.get_node("Settings"))
		var dialog = main.settings_dialog
		assert(dialog.visible and dialog.tabs.current_tab == 0)
		if frames[i].widget_type_id == "calendar":
			assert(dialog.sections.get_child(0).text == "No content settings for this widget.")
		if frames[i].widget_type_id == "date_time":
			var seconds: CheckBox
			for check in dialog.sections.find_children("*", "CheckBox", true, false):
				if check.text == "Show seconds": seconds = check
			assert(seconds != null and seconds.button_pressed)
			await click(seconds)
			assert(not dialog.draft.content.show_seconds)
		await select_tab(dialog, 1)
		assert(dialog.appearance_sections.get_node("AppearanceMode").visible)
		await select_tab(dialog, 0)
		if frames[i].widget_type_id == "date_time":
			assert(not dialog.draft.content.show_seconds)
		assert(FileAccess.get_file_as_string("user://workspace.json") == saved)
		dialog.size = Vector2i(400, 300)
		await settle()
		assert(dialog.size.y <= 300)
		assert(dialog.get_ok_button().get_global_rect().end.y <= dialog.size.y)
		assert(dialog.get_cancel_button().get_global_rect().end.y <= dialog.size.y)
		var restore: Button
		for button in dialog.find_children("*", "Button", true, false):
			if button.text == "Restore Defaults": restore = button
		assert(restore != null and restore.get_global_rect().end.y <= dialog.size.y)
		await click(dialog.get_cancel_button())
		assert(not dialog.visible)
	for i in frames.size(): assert(Rect2(frames[i].position, frames[i].size) == geometry[i])
	assert(FileAccess.get_file_as_string("user://workspace.json") == saved)
	print("PASS widget settings tabs and small window")
	quit()
