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


func list_click(list: ItemList, index: int) -> void:
	var point := list.get_global_transform_with_canvas() * list.get_item_rect(index).get_center()
	var view := list.get_viewport()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		view.push_input(event, true)
	await settle()


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func frame_for(main, id: int):
	for frame in main.workspace.get_children():
		if frame.is_in_group("widgets") and frame.instance_id == id:
			return frame
	return null


func style(frame) -> StyleBoxFlat:
	return frame.background.get_theme_stylebox("panel")


func open_settings(main, id: int) -> void:
	for i in main.targets.item_count:
		if main.targets.get_item_metadata(i).instance_id == id:
			main.targets.select(i)
	await click(main.tools_bar.get_node("Settings"))
	assert(main.settings_dialog.visible)
	var bar: TabBar = main.settings_dialog.tabs.get_tab_bar()
	var point := bar.get_global_transform_with_canvas() * bar.get_tab_rect(1).get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		bar.get_viewport().push_input(event, true)
	await settle()
	assert(main.settings_dialog.tabs.current_tab == 1)


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var manager = root.get_node("ThemeManager")
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "exercise":
		var theme: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://examples/themes/nordic/theme.json"))
		theme.widget.opacity = 0.7
		theme.widget.radius = 22
		var file := FileAccess.open("user://themes/nordic/theme.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(theme))
		file.close()
		assert(manager.select_theme("builtin").is_empty())
		# Independent schema-1 layout with two inheriting clocks and an old calendar.
		var legacy := {"appearance": {"color": "#303f4f", "opacity": 0.6, "radius": 12}}
		var layout := {"schema_version": 1, "snap_enabled": true, "window": {"position": {"x": 60, "y": 80}, "size": {"x": 1100, "y": 720}}, "widgets": []}
		for item in [[1, "date_time", 32, 32, {}], [2, "date_time", 400, 32, {}], [3, "calendar", 32, 280, legacy]]:
			layout.widgets.append({"instance_id": item[0], "widget_type": item[1], "position": {"x": item[2], "y": item[3]},
				"size": {"x": 320 if item[1] == "date_time" else 352, "y": 224 if item[1] == "date_time" else 352},
				"z_order": item[0], "settings": item[4]})
		file = FileAccess.open("user://workspace.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(layout))
		file.close()
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var first = frame_for(main, 1)
	var second = frame_for(main, 2)
	var calendar = frame_for(main, 3)
	assert(first != null and second != null and calendar != null)
	if phase == "fallback":
		assert(manager.current_id == "builtin")
		assert(style(first).bg_color == Color("#3f4c43") and style(first).corner_radius_top_left == 16)
		assert(style(second).bg_color == Color("#304d60"))
		assert(calendar.widget_settings.appearance.color == "#303f4f")
		print("PASS widget inheritance: fallback")
		quit()
		return
	if phase == "restart":
		assert(manager.current_id == "nordic")
		assert(first.widget_settings.appearance == {"color": "#3f4c43"})
		assert(style(first).bg_color.is_equal_approx(Color("#3f4c43", 0.7)) and style(first).corner_radius_top_left == 22)
		assert(second.widget_settings.get("appearance", {}).is_empty() and style(second).corner_radius_top_left == 22)
		assert(calendar.widget_settings.appearance.color == "#303f4f")
		var file := FileAccess.open("user://themes/nordic/theme.json", FileAccess.WRITE)
		file.store_string("{")
		file.close()
		print("PASS widget inheritance: restart")
		quit()
		return
	var geometry := [first.position, first.size, second.position, second.size, calendar.position, calendar.size]
	var events := FileAccess.get_file_as_string("user://calendar_events.json")
	assert(first.widget_settings.is_empty() and second.widget_settings.is_empty())
	assert(style(first).bg_color == Color("#304d60") and style(calendar).bg_color.is_equal_approx(Color("#303f4f", 0.6)))
	await click(main.edit_button)
	await open_settings(main, 3)
	var dialog = main.settings_dialog
	var mode: OptionButton = dialog.appearance_sections.get_node("AppearanceMode")
	assert(mode.selected == 1)
	await click(mode)
	key(KEY_UP)
	key(KEY_UP)
	key(KEY_ENTER)
	await settle()
	assert(dialog.draft.appearance.is_empty())
	await click(dialog.get_cancel_button())
	assert(calendar.widget_settings.appearance.color == "#303f4f" and style(calendar).corner_radius_top_left == 12)
	await open_settings(main, 1)
	assert(dialog.draft.appearance.is_empty())
	await click(dialog.get_ok_button())
	assert(first.widget_settings.appearance.is_empty())
	await open_settings(main, 1)
	await click(dialog.appearance_sections.get_node("ColorPresets").get_child(1))
	assert(dialog.draft.appearance == {"color": "#3f4c43"})
	await click(dialog.get_cancel_button())
	assert(first.widget_settings.appearance.is_empty() and style(first).bg_color == Color("#304d60"))
	await open_settings(main, 1)
	await click(dialog.appearance_sections.get_node("ColorPresets").get_child(1))
	await click(dialog.get_ok_button())
	assert(first.widget_settings.appearance == {"color": "#3f4c43"})
	var calendar_view = calendar.content.get_child(0)
	calendar_view.displayed_year = 2028
	calendar_view.displayed_month = 2
	calendar_view._render_calendar()
	var selected_day: int = calendar_view.selected_day
	await click(main.get_node("MainLayout/TopBar/Margin/Content/SettingsButton"))
	var global = main.get_node("GlobalSettings")
	var index := -1
	for i in global.entries.size():
		if global.entries[i].id == "nordic": index = i
	assert(index >= 0)
	await list_click(global.list, index)
	await click(global.details.get_node("Apply"))
	await click(global.get_ok_button())
	assert(manager.current_id == "nordic")
	assert(style(first).bg_color.is_equal_approx(Color("#3f4c43", 0.7)))
	assert(style(first).corner_radius_top_left == 22)
	assert(style(second).bg_color.is_equal_approx(Color("#36505a", 0.7)))
	assert(style(calendar).bg_color.is_equal_approx(Color("#303f4f", 0.6)) and style(calendar).corner_radius_top_left == 12)
	assert(calendar_view.displayed_year == 2028 and calendar_view.displayed_month == 2 and calendar_view.selected_day == selected_day)
	await open_settings(main, 1)
	await click(dialog.appearance_sections.get_node("ResetAppearance"))
	assert(dialog.draft.appearance.is_empty() and style(first).bg_color.is_equal_approx(Color("#36505a", 0.7)))
	await click(dialog.get_cancel_button())
	assert(first.widget_settings.appearance == {"color": "#3f4c43"} and style(first).bg_color.is_equal_approx(Color("#3f4c43", 0.7)))
	await open_settings(main, 1)
	await click(dialog.appearance_sections.find_child("Reset_color", true, false))
	await click(dialog.get_ok_button())
	assert(first.widget_settings.appearance.is_empty() and style(first).bg_color.is_equal_approx(Color("#36505a", 0.7)))
	await open_settings(main, 1)
	await click(dialog.appearance_sections.get_node("ColorPresets").get_child(1))
	await click(dialog.get_ok_button())
	assert([first.position, first.size, second.position, second.size, calendar.position, calendar.size] == geometry)
	assert(FileAccess.get_file_as_string("user://calendar_events.json") == events)
	print("PASS widget inheritance: exercise")
	quit()
