extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10: await process_frame


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	var point := control.get_global_rect().get_center()
	var view := control.get_viewport()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	view.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		view.push_input(event, true)
	await settle()


func key(view: Viewport, code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = down
		view.push_input(event, true)
	await settle()


func type_text(input: LineEdit, value: String, already_focused := false) -> void:
	if not already_focused: await click(input)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		input.get_viewport().push_input(event, true)
	await settle()


func find_button(node: Node, text: String) -> Button:
	for button in node.find_children("*", "Button", true, false):
		if button.text == text: return button
	return null


func tab(dialog, index: int) -> void:
	var bar: TabBar = dialog.tabs.get_tab_bar()
	var point := bar.get_global_transform_with_canvas() * bar.get_tab_rect(index).get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		bar.get_viewport().push_input(event, true)
	await settle()


func drag(start: Vector2, end: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = start
	button.global_position = start
	button.pressed = true
	root.push_input(button, true)
	await settle()
	var move := InputEventMouseMotion.new()
	move.position = end
	move.global_position = end
	move.relative = end - start
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	await settle()
	button = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = end
	button.global_position = end
	root.push_input(button, true)
	await settle()


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var store = root.get_node("TaskStore")
	if OS.get_cmdline_user_args()[0] == "restart":
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://tasks-test.json"))
		var frames := get_nodes_in_group("widgets")
		assert(frames.size() == 1 and frames[0].widget_settings.list_id == saved.first_id)
		assert(store.for_list(saved.first_id).size() == saved.first_count)
		assert(store.for_list(saved.removed_id).size() == 1)
		assert(store.for_list(saved.first_id)[0].title == "Renamed 中文")
		print("PASS tasks: restart")
		quit()
		return
	await click(main.add_button)
	assert(not FileAccess.file_exists("user://tasks.json"))
	await click(main.library.categories.get_child(2))
	for i in 2:
		if i > 0:
			await click(main.add_button)
			await click(main.library.categories.get_child(2))
		await click(main.library.rows.get_node("tasks/Margin/Content/Add"))
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 2)
	var first = frames[0].content.get_child(0)
	var second = frames[1].content.get_child(0)
	assert(first.list_id != second.list_id and first.progress.value == 0 and first.count_label.text == "0 / 0 · 0%")
	await type_text(first.input, "First 中文")
	await key(first.input.get_viewport(), KEY_ENTER)
	assert(first.input.has_focus() and store.for_list(first.list_id).size() == 1)
	await type_text(first.input, "Deuxième 🐈", true)
	await key(first.input.get_viewport(), KEY_ENTER)
	assert(store.for_list(first.list_id).size() == 2 and store.for_list(second.list_id).is_empty())
	await type_text(first.input, "   ", true)
	await key(first.input.get_viewport(), KEY_ENTER)
	assert(store.for_list(first.list_id).size() == 2)
	await key(first.input.get_viewport(), KEY_A, true)
	await key(first.input.get_viewport(), KEY_BACKSPACE)
	await type_text(second.input, "Other list")
	await key(second.input.get_viewport(), KEY_ENTER)
	var id: String = store.for_list(first.list_id)[0].id
	await click(first.rows.get_node(id + "/Details/Title"))
	var edit: LineEdit = first.rows.get_node(id + "/Edit")
	await type_text(edit, "Renamed 中文", true)
	await key(edit.get_viewport(), KEY_ENTER)
	assert(store.for_list(first.list_id)[0].title == "Renamed 中文")
	await click(first.rows.get_node(id + "/Complete"))
	assert(store.for_list(first.list_id)[0].completed and not store.for_list(first.list_id)[0].completed_at.is_empty())
	assert(first.count_label.text == "1 / 2 · 50%" and is_equal_approx(first.progress.value, 50.0))
	await click(first.filters.get_node("Completed"))
	assert(first.rows.get_child_count() == 1 and first.count_label.text == "1 / 2 · 50%")
	await click(first.rows.get_node(id + "/Complete"))
	assert(not store.for_list(first.list_id)[0].completed and store.for_list(first.list_id)[0].completed_at.is_empty())
	await click(first.filters.get_node("Active"))
	assert(first.rows.get_child_count() == 2)
	var other_id: String = store.for_list(first.list_id)[1].id
	await click(first.rows.get_node(other_id + "/Delete"))
	assert(first.confirm.visible)
	await click(first.confirm.get_cancel_button())
	assert(store.for_list(first.list_id).size() == 2)
	await click(first.rows.get_node(other_id + "/Delete"))
	await click(first.confirm.get_ok_button())
	assert(store.for_list(first.list_id).size() == 1)
	var last_id: String = store.for_list(second.list_id)[0].id
	await click(second.rows.get_node(last_id + "/Delete"))
	await click(second.confirm.get_ok_button())
	assert(store.for_list(second.list_id).is_empty() and second.progress.value == 0 and second.rows.get_child(0).text == "No tasks yet")
	await type_text(second.input, "Other list")
	await key(second.input.get_viewport(), KEY_ENTER)
	var temp := ProjectSettings.globalize_path("user://tasks.json.tmp")
	assert(DirAccess.make_dir_absolute(temp) == OK)
	await type_text(first.input, "Pending first")
	await key(first.input.get_viewport(), KEY_ENTER)
	await type_text(second.input, "Pending second")
	await key(second.input.get_viewport(), KEY_ENTER)
	assert(store.dirty and not store.error.is_empty() and first.error_button.visible and second.error_button.visible)
	assert(store.for_list(first.list_id).size() == 2 and store.for_list(second.list_id).size() == 2)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await settle()
	assert(is_instance_valid(main) and store.dirty)
	assert(DirAccess.remove_absolute(temp) == OK)
	await click(first.error_button)
	assert(not store.dirty and store.error.is_empty())
	await click(main.edit_button)
	await click(main.snap_toggle)
	await click(main.magnets)
	var original: Rect2 = frames[0].get_global_rect()
	await drag(original.get_center(), original.get_center() + Vector2(20, 160))
	assert(frames[0].get_global_rect().position != original.position)
	var moved: Rect2 = frames[0].get_global_rect()
	var edge := Vector2(moved.end.x - 2, moved.get_center().y)
	await drag(edge, edge + Vector2(24, 0))
	assert(frames[0].size.x > original.size.x)
	main.targets.select(0)
	await click(main.tools_bar.get_node("Settings"))
	var dialog = main.settings_dialog
	var title: LineEdit = dialog.sections.get_node("content_title/LineEdit")
	await click(title)
	await key(title.get_viewport(), KEY_A, true)
	await type_text(title, "Work", true)
	assert(first.title_label.text == "Work")
	await click(dialog.get_cancel_button())
	assert(first.title_label.text == "Tasks" and store.for_list(first.list_id).size() == 2)
	await click(main.tools_bar.get_node("Settings"))
	title = dialog.sections.get_node("content_title/LineEdit")
	await click(title)
	await key(title.get_viewport(), KEY_A, true)
	await type_text(title, "Work", true)
	await click(dialog.get_ok_button())
	assert(first.title_label.text == "Work" and frames[0].widget_settings.content.title == "Work")
	await click(main.tools_bar.get_node("Settings"))
	var restore := find_button(dialog, "Restore Defaults")
	await click(restore)
	await click(dialog.get_ok_button())
	assert(first.title_label.text == "Tasks" and frames[0].widget_settings.list_id == first.list_id and store.for_list(first.list_id).size() == 2)
	await click(main.tools_bar.get_node("Settings"))
	await tab(dialog, 1)
	await click(dialog.appearance_sections.get_node("ColorPresets").get_child(1))
	await click(dialog.get_ok_button())
	var before_theme: Rect2 = Rect2(frames[0].position, frames[0].size)
	var manager = root.get_node("ThemeManager")
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var theme: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty() and manager.select_theme(theme.id).is_empty())
	assert(frames[0].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#3f4c43")))
	assert(frames[1].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#d5e3e8")))
	assert(Rect2(frames[0].position, frames[0].size) == before_theme and store.for_list(first.list_id).size() == 2)
	var removed_id: String = second.list_id
	main.targets.select(1)
	await click(main.tools_bar.get_node("Delete"))
	assert(main.get_node("ConfirmNoteRemoval").visible and main.get_node("ConfirmNoteRemoval").dialog_text.contains("tasks.json"))
	await click(main.get_node("ConfirmNoteRemoval").get_ok_button())
	assert(main._widget_count() == 1 and store.for_list(removed_id).size() == 2)
	# Keep one task in the removed list to verify it is preserved on restart.
	var removed: Array = store.for_list(removed_id)
	store.remove(removed_id, removed[1].id)
	var file := FileAccess.open("user://tasks-test.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"first_id": first.list_id, "first_count": 2, "removed_id": removed_id}))
	file.close()
	print("PASS tasks: exercise")
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
