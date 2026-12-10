extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 8: await process_frame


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


func key(view: Viewport, code: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.pressed = down
		view.push_input(event, true)


func type_text(control: TextEdit, value: String) -> void:
	await click(control)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER if character == "\n" else character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		control.get_viewport().push_input(event, true)
	await settle()


func drag(start: Vector2, end: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = start
	press.global_position = start
	press.pressed = true
	root.push_input(press, true)
	await settle()
	var move := InputEventMouseMotion.new()
	move.position = end
	move.global_position = end
	move.relative = end - start
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	await settle()
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = end
	press.global_position = end
	root.push_input(press, true)
	await settle()


func find_button(node: Node, text: String) -> Button:
	for button in node.find_children("*", "Button", true, false):
		if button.text == text: return button
	return null


func replace_line(input: LineEdit, value: String) -> void:
	await click(input)
	key(input.get_viewport(), KEY_A, true)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		input.get_viewport().push_input(event, true)
	await settle()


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
	assert(dialog.tabs.current_tab == index)


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "restart":
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://notes-test.json"))
		var frames := get_nodes_in_group("widgets")
		assert(frames.size() == 1)
		var note = frames[0].content.get_child(0)
		assert(note.note_id == saved.second_id and note.editor.text == saved.second_text)
		assert(not note.dirty)
		assert(FileAccess.get_file_as_string("user://notes/" + saved.first_id + ".md") == saved.first_text)
		assert(not FileAccess.get_file_as_string("user://workspace.json").contains(saved.second_text))
		print("PASS quick notes: restart")
		quit()
		return
	await click(main.add_button)
	assert(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://notes")))
	await click(main.library.categories.get_child(3))
	for i in 2:
		if i > 0:
			await click(main.add_button)
			await click(main.library.categories.get_child(3))
		await click(main.library.rows.get_node("quick_notes/Margin/Content/Add"))
		assert(not main.library.visible)
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 2)
	var first = frames[0].content.get_child(0)
	var second = frames[1].content.get_child(0)
	var clipboard_before := ""
	if DisplayServer.get_name() != "headless":
		clipboard_before = DisplayServer.clipboard_get()
	assert(first.note_id != second.note_id and first.note_id.length() == 32)
	await type_text(first.editor, "Hello 中文 café 🐈\nSecond line")
	assert(first.editor.text == "Hello 中文 café 🐈\nSecond line")
	assert(first.count_label.text == "%d characters" % first.editor.text.length())
	await create_timer(1.0).timeout
	assert(not first.dirty and FileAccess.get_file_as_string(first._path()) == first.editor.text)
	if DisplayServer.get_name() != "headless":
		await click(first.get_node("Margin/Content/Header/Copy"))
		assert(DisplayServer.clipboard_get().replace("\r\n", "\n") == first.editor.text)
		await click(second.editor)
		key(second.editor.get_viewport(), KEY_V, true)
		await settle()
		assert(second.editor.text == first.editor.text)
		key(second.editor.get_viewport(), KEY_Z, true)
		await settle()
		assert(second.editor.text.is_empty())
		key(second.editor.get_viewport(), KEY_Z, true, true)
		await settle()
		assert(second.editor.text == first.editor.text)
	else:
		await type_text(second.editor, "Second note")
	# Block the temporary sibling path, preserving the existing note file.
	var temp_path := ProjectSettings.globalize_path(first._path() + ".tmp")
	assert(DirAccess.make_dir_absolute(temp_path) == OK)
	var previous: String = FileAccess.get_file_as_string(first._path())
	await type_text(first.editor, "!")
	await create_timer(1.0).timeout
	assert(first.dirty and first.status.text.contains("failed"))
	assert(FileAccess.get_file_as_string(first._path()) == previous)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await settle()
	assert(is_instance_valid(main) and first.dirty)
	assert(DirAccess.remove_absolute(temp_path) == OK)
	await click(first.status)
	assert(not first.dirty and FileAccess.get_file_as_string(first._path()) == first.editor.text)
	await click(main.edit_button)
	assert(first.editor.has_focus() == false and frames[0].editing)
	await click(main.snap_toggle)
	await click(main.magnets)
	var original: Rect2 = frames[0].get_global_rect()
	await drag(original.get_center(), original.get_center() + Vector2(20, 150))
	assert(frames[0].position != Vector2(32, 32))
	var moved: Rect2 = frames[0].get_global_rect()
	var edge := Vector2(moved.end.x - 2, moved.get_center().y)
	await drag(edge, edge + Vector2(24, 0))
	assert(frames[0].size.x > original.size.x)
	main.targets.select(0)
	await click(main.tools_bar.get_node("Settings"))
	var dialog = main.settings_dialog
	var restore := find_button(dialog, "Restore Defaults")
	await click(restore)
	await click(dialog.get_ok_button())
	assert(frames[0].widget_settings.note_id == first.note_id and first.editor.text == FileAccess.get_file_as_string(first._path()))
	await click(main.tools_bar.get_node("Settings"))
	await replace_line(dialog.sections.get_node("content_title/LineEdit"), "Draft title")
	await tab(dialog, 1)
	await tab(dialog, 0)
	assert(first.title_label.text == "Draft title" and dialog.draft.content.title == "Draft title")
	await click(dialog.get_cancel_button())
	assert(first.title_label.text == "Quick Notes" and first.editor.text == FileAccess.get_file_as_string(first._path()))
	await click(main.tools_bar.get_node("Settings"))
	await replace_line(dialog.sections.get_node("content_title/LineEdit"), "Work")
	await click(dialog.get_ok_button())
	assert(frames[0].widget_settings.content.title == "Work" and frames[0].widget_settings.note_id == first.note_id)
	var first_body: String = first.editor.text
	var second_body: String = second.editor.text
	var manager = root.get_node("ThemeManager")
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var theme: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty() and manager.select_theme(theme.id).is_empty())
	assert(first.editor.text == first_body and second.editor.text == second_body)
	assert(frames[0].widget_settings.note_id == first.note_id)
	main.targets.select(0)
	await click(main.tools_bar.get_node("Delete"))
	assert(main.get_node("ConfirmNoteRemoval").visible and main._widget_count() == 2)
	await click(main.get_node("ConfirmNoteRemoval").get_cancel_button())
	assert(main._widget_count() == 2 and FileAccess.file_exists(first._path()))
	var first_id: String = first.note_id
	await click(main.tools_bar.get_node("Delete"))
	await click(main.get_node("ConfirmNoteRemoval").get_ok_button())
	assert(main._widget_count() == 1 and FileAccess.file_exists("user://notes/" + first_id + ".md"))
	var first_text := FileAccess.get_file_as_string("user://notes/" + first_id + ".md")
	await click(main.edit_button)
	await type_text(second.editor, "!")
	assert(second.dirty)
	var expected := {"first_id": first_id, "first_text": first_text, "second_id": second.note_id, "second_text": second.editor.text}
	var test_file := FileAccess.open("user://notes-test.json", FileAccess.WRITE)
	test_file.store_string(JSON.stringify(expected))
	test_file.close()
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(clipboard_before)
	print("PASS quick notes: exercise")
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
