extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10: await process_frame


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	var point := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		control.get_viewport().push_input(event, true)
	await settle()


func select_mode(choice: OptionButton, index: int) -> void:
	await click(choice)
	var menu := choice.get_popup()
	var pos := Vector2(menu.position) + Vector2(menu.size.x * 0.5, menu.size.y * (float(index) + 0.5) / 3.0)
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = down
		root.push_input(event, true)
	await settle()
	assert(choice.selected == index)


func key(code: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.pressed = down
		root.push_input(event, true)
	await settle()


func type_text(value: String) -> void:
	for character in value:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER if character == "\n" else character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		root.push_input(event, true)
	await settle()


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(800, 600)
	var scene := load("res://widgets/smart_notes/live_preview/LivePreviewPrototype.tscn") as PackedScene
	var prototype = scene.instantiate()
	root.add_child(prototype)
	await settle()
	var original := "# Heading 中文\n\n**Bold** café 🐈  \n  indentation\n\n- One\n\n  \n\nUnsupported [url=x]literal[/url]"
	await click(prototype.source)
	await key(KEY_A, true)
	await type_text(original)
	assert(prototype.markdown == original)
	await select_mode(prototype.mode, 2)
	assert(prototype.markdown == original and "\n\n".join(prototype.blocks) == original)
	assert(prototype.block_nodes.size() == 5)
	var first = prototype.block_nodes[0]
	await click(first.reader)
	assert(prototype.active == 0 and first.editor.visible)
	assert(first.editor.get_caret_column() == first.editor.get_line(0).length())
	await type_text("!")
	assert(prototype.markdown == original.replace("# Heading 中文", "# Heading 中文!"))
	await key(KEY_BACKSPACE)
	assert(prototype.markdown == original)
	await key(KEY_HOME)
	await key(KEY_DELETE)
	assert(prototype.markdown.begins_with(" Heading 中文"))
	await key(KEY_Z, true)
	assert(prototype.markdown == original)
	await key(KEY_HOME)
	await key(KEY_RIGHT, false, true)
	assert(first.editor.has_selection())
	if DisplayServer.get_name() != "headless":
		var clipboard_before := DisplayServer.clipboard_get()
		await key(KEY_A, true)
		await key(KEY_C, true)
		assert(DisplayServer.clipboard_get() == "# Heading 中文")
		await key(KEY_END)
		await key(KEY_V, true)
		assert(first.editor.text == "# Heading 中文# Heading 中文")
		await key(KEY_Z, true)
		assert(first.editor.text == "# Heading 中文")
		DisplayServer.clipboard_set(clipboard_before)
	prototype.live_scroll.ensure_control_visible(prototype.block_nodes[2].reader)
	await settle()
	await click(prototype.block_nodes[2].reader)
	assert(prototype.active == 2 and not first.editor.visible)
	await key(KEY_ENTER)
	assert(prototype.block_nodes[2].editor.text == "- One\n- ")
	await key(KEY_Z, true)
	assert(prototype.block_nodes[2].editor.text == "- One")
	await key(KEY_Z, true, true)
	assert(prototype.block_nodes[2].editor.text == "- One\n- ")
	var changed: String = prototype.markdown
	await select_mode(prototype.mode, 1)
	assert(prototype.markdown == changed and prototype.reading.get_parsed_text().contains("Heading 中文"))
	await select_mode(prototype.mode, 0)
	assert(prototype.source.text == changed)
	var second = scene.instantiate()
	root.add_child(second)
	await settle()
	await click(second.source)
	await key(KEY_A, true)
	await type_text("Independent")
	assert(second.markdown == "Independent" and prototype.markdown == changed)
	second.queue_free()
	await settle()
	await select_mode(prototype.mode, 2)
	var manager = root.get_node("ThemeManager")
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var entry: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty() and manager.select_theme(entry.id).is_empty())
	assert(prototype.markdown == changed and prototype.live_scroll.visible)
	root.size = Vector2i(360, 300)
	await settle()
	assert(prototype.card.get_global_rect().end.x <= 360 and prototype.card.get_global_rect().end.y <= 300)
	assert(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://notes")))
	assert(not FileAccess.file_exists("user://workspace.json"))
	print("PASS live preview prototype")
	quit()
