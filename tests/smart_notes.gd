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


func type_text(input: TextEdit, value: String, focused := false) -> void:
	if not focused:
		await click(input)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER if character == "\n" else character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		input.get_viewport().push_input(event, true)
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
	if OS.get_cmdline_user_args()[0] == "restart":
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://smart-test.json"))
		var frames := get_nodes_in_group("widgets")
		assert(frames.size() == 2)
		assert(frames[0].content.get_child(0).editor.text == saved.quick)
		assert(frames[1].content.get_child(0).editor.text == saved.smart)
		assert(frames[1].content.get_child(0).reading)
		assert(frames[0].content.get_child(0).note_id != frames[1].content.get_child(0).note_id)
		assert(FileAccess.get_file_as_string("user://notes/" + saved.removed_id + ".md") == saved.removed_text)
		print("PASS smart notes: restart")
		quit()
		return
	for id in ["quick_notes", "smart_notes", "smart_notes"]:
		await click(main.add_button)
		await click(main.library.categories.get_child(3))
		await click(main.library.rows.get_node(id + "/Margin/Content/Add"))
		assert(not main.library.visible)
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 3)
	var quick = frames[0].content.get_child(0)
	var smart = frames[1].content.get_child(0)
	var other = frames[2].content.get_child(0)
	assert(quick.note_id != smart.note_id and smart.note_id != other.note_id)
	await type_text(quick.editor, "Original 中文 café")
	await type_text(smart.editor, "# Heading\n中文 café 🐈\n**bold** *italic* ~~gone~~ `code`\n- [x] Task\n> quote\n<script> [url=https://bad]safe[/url]")
	var raw: String = smart.editor.text
	assert(raw.contains("中文 café 🐈") and raw.contains("**bold**"))
	if DisplayServer.get_name() != "headless":
		var clipboard_before := DisplayServer.clipboard_get()
		await click(smart.get_node("Margin/Content/Header/Copy"))
		assert(DisplayServer.clipboard_get().replace("\r\n", "\n") == raw)
		DisplayServer.clipboard_set(clipboard_before)
	await click(smart.mode_button)
	assert(smart.reading and not smart.editor.visible and smart.reader.visible)
	var rendered: String = smart.reader.get_parsed_text()
	assert(rendered.contains("Heading") and rendered.contains("bold") and rendered.contains("☑"))
	assert(rendered.contains("<script>") and rendered.contains("[url=https://bad]safe[/url]"))
	assert(smart.editor.text == raw and FileAccess.get_file_as_string(smart._path()) == raw)
	var renderer = load("res://widgets/smart_notes/MarkdownRenderer.gd")
	var preview := RichTextLabel.new()
	root.add_child(preview)
	renderer.render(preview, "## H2\n### H3\n1. Ordered\n- [ ] Todo\n---\n```\nprint('safe')\n```", Color.WHITE, Color.WHITE, Color.WHITE, 14)
	var display := preview.get_parsed_text()
	assert(display.contains("H2") and display.contains("H3") and display.contains("1. Ordered") and display.contains("☐ Todo") and display.contains("print('safe')"))
	preview.queue_free()
	await click(smart.mode_button)
	assert(smart.editor.text == raw)
	await click(smart.editor)
	key(smart.editor.get_viewport(), KEY_A, true)
	await type_text(smart.editor, "- one", true)
	key(smart.editor.get_viewport(), KEY_ENTER)
	await settle()
	assert(smart.editor.text == "- one\n- ")
	key(smart.editor.get_viewport(), KEY_Z, true)
	await settle()
	assert(smart.editor.text == "- one")
	key(smart.editor.get_viewport(), KEY_Z, true, true)
	await settle()
	assert(smart.editor.text == "- one\n- ")
	key(smart.editor.get_viewport(), KEY_A, true)
	await type_text(smart.editor, "1. first", true)
	key(smart.editor.get_viewport(), KEY_ENTER)
	await settle()
	assert(smart.editor.text == "1. first\n2. ")
	key(smart.editor.get_viewport(), KEY_A, true)
	await type_text(smart.editor, "- [x] done", true)
	key(smart.editor.get_viewport(), KEY_ENTER)
	await settle()
	assert(smart.editor.text == "- [x] done\n- [ ] ")
	await type_text(other.editor, "Independent note")
	await create_timer(1.0).timeout
	assert(FileAccess.get_file_as_string(other._path()) == "Independent note")
	var old := FileAccess.get_file_as_string(smart._path())
	var temp := ProjectSettings.globalize_path(smart._path() + ".tmp")
	assert(DirAccess.make_dir_absolute(temp) == OK)
	await type_text(smart.editor, "!")
	await create_timer(1.0).timeout
	assert(smart.dirty and smart.status.text.contains("failed") and FileAccess.get_file_as_string(smart._path()) == old)
	assert(DirAccess.remove_absolute(temp) == OK)
	await click(smart.status)
	assert(not smart.dirty and FileAccess.get_file_as_string(smart._path()) == smart.editor.text)
	var changed_text: String = smart.editor.text
	await click(main.edit_button)
	await click(main.snap_toggle)
	await click(main.magnets)
	var original: Rect2 = frames[1].get_global_rect()
	await drag(original.get_center(), original.get_center() + Vector2(20, 150))
	assert(frames[1].get_global_rect().position != original.position)
	var moved: Rect2 = frames[1].get_global_rect()
	var edge := Vector2(moved.end.x - 2, moved.get_center().y)
	await drag(edge, edge + Vector2(20, 0))
	assert(frames[1].size.x > original.size.x and smart.editor.text == changed_text)
	main.targets.select(1)
	await click(main.tools_bar.get_node("Settings"))
	var dialog = main.settings_dialog
	var choice: OptionButton = dialog.sections.get_node("content_default_mode/OptionButton")
	dialog.get_node("Tabs/Content").ensure_control_visible(choice)
	await settle()
	await choose_reading(choice)
	assert(smart.reading and smart.editor.text == changed_text)
	await click(dialog.get_cancel_button())
	assert(not smart.reading and smart.editor.text == changed_text)
	await click(main.tools_bar.get_node("Settings"))
	choice = dialog.sections.get_node("content_default_mode/OptionButton")
	dialog.get_node("Tabs/Content").ensure_control_visible(choice)
	await settle()
	await choose_reading(choice)
	await click(dialog.get_ok_button())
	assert(smart.reading and frames[1].widget_settings.content.default_mode == "reading")
	await click(main.tools_bar.get_node("Settings"))
	var restore: Button
	for button in dialog.find_children("*", "Button", true, false):
		if button.text == "Restore Defaults": restore = button
	assert(restore != null)
	await click(restore)
	assert(not smart.reading and smart.editor.text == changed_text)
	await click(dialog.get_cancel_button())
	assert(smart.reading and smart.editor.text == changed_text and frames[1].widget_settings.note_id == smart.note_id)
	var manager = root.get_node("ThemeManager")
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var theme: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty() and manager.select_theme(theme.id).is_empty())
	assert(smart.reading and smart.editor.text == changed_text and smart.reader.visible)
	main.targets.select(2)
	var removed_id: String = other.note_id
	var removed_text: String = other.editor.text
	await click(main.tools_bar.get_node("Delete"))
	assert(main.get_node("ConfirmNoteRemoval").visible)
	await click(main.get_node("ConfirmNoteRemoval").get_ok_button())
	assert(main._widget_count() == 2 and FileAccess.file_exists("user://notes/" + removed_id + ".md"))
	await click(main.edit_button)
	await click(smart.mode_button)
	await type_text(smart.editor, " pending")
	assert(smart.dirty)
	var test_file := FileAccess.open("user://smart-test.json", FileAccess.WRITE)
	test_file.store_string(JSON.stringify({"quick": quick.editor.text, "smart": smart.editor.text, "removed_id": removed_id, "removed_text": removed_text}))
	test_file.close()
	print("PASS smart notes: exercise")
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


func choose_reading(choice: OptionButton) -> void:
	await click(choice)
	var menu := choice.get_popup()
	var point := Vector2(menu.position) + Vector2(menu.size.x / 2.0, menu.size.y * 0.75)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
	await settle()
