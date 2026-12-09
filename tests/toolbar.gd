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


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	assert(not main.editing and not main.edit_tools_scroll.visible)
	for button in [main.add_button, main.edit_button, main.get_node("MainLayout/TopBar/Margin/Content/SettingsButton")]:
		assert(not button.tooltip_text.is_empty() and button.focus_mode == Control.FOCUS_ALL and button.text.is_empty())
	await click(main.add_button)
	assert(main.library.visible)
	await click(main.library.rows.get_node("date_time/Margin/Content/Add"))
	assert(not main.library.visible)
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 1)
	var frame = frames[0]
	var original := Rect2(frame.position, frame.size)
	await click(main.edit_button)
	assert(main.editing and main.edit_tools_scroll.visible and main.grid.visible and frame.editing)
	assert(Rect2(frame.position, frame.size) == original)
	await click(main.snap_toggle)
	assert(not main.snap_toggle.button_pressed and not frame.snap_enabled)
	await click(main.magnets)
	assert(not main.magnets.button_pressed and not main.grid.widget_snapping)
	await click(main.snap_toggle)
	await click(main.magnets)
	assert(frame.snap_enabled and main.grid.widget_snapping)
	frame.position = Vector2(40, 40)
	await click(main.align_button)
	assert(frame.position == Vector2(32, 32))
	var done: Button = main.edit_tools.get_node("DoneEditing")
	assert(main.edit_tools_scroll.get_global_rect().encloses(done.get_global_rect()))
	await click(done)
	assert(not main.editing and not main.edit_tools_scroll.visible and not frame.editing)
	await click(main.get_node("MainLayout/TopBar/Margin/Content/SettingsButton"))
	assert(main.get_node("GlobalSettings").visible)
	await click(main.get_node("GlobalSettings").get_ok_button())
	print("PASS toolbar controls and layout")
	quit()
