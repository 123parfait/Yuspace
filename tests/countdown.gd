extends SceneTree

const CalendarDate = preload("res://core/CalendarDate.gd")
const Countdown = preload("res://widgets/countdown/CountdownWidget.gd")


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


func type_text(input: LineEdit, value: String, scroll: ScrollContainer) -> void:
	scroll.ensure_control_visible(input)
	await settle()
	await click(input)
	var select_all := InputEventKey.new()
	select_all.keycode = KEY_A
	select_all.ctrl_pressed = true
	select_all.pressed = true
	input.get_viewport().push_input(select_all, true)
	for character in value:
		var event := InputEventKey.new()
		event.keycode = character.unicode_at(0)
		event.unicode = character.unicode_at(0)
		event.pressed = true
		input.get_viewport().push_input(event, true)
	await settle()


func find_button(node: Node, text: String) -> Button:
	for button in node.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null


func key(code: Key, view: Viewport) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		view.push_input(event, true)


func drag(start: Vector2, end: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = start
	motion.global_position = start
	root.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = start
	press.global_position = start
	press.pressed = true
	root.push_input(press, true)
	await settle()
	motion = InputEventMouseMotion.new()
	motion.position = end
	motion.global_position = end
	motion.relative = end - start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await settle()
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = end
	press.global_position = end
	press.pressed = false
	root.push_input(press, true)
	await settle()


func open_settings(main, index: int) -> void:
	main.targets.select(index)
	await click(main.tools_bar.get_node("Settings"))
	assert(main.settings_dialog.visible)
	assert(main.settings_dialog.tabs.current_tab == 0)


func select_tab(dialog, index: int) -> void:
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
	assert(CalendarDate.days_between("2027-02-28", "2027-03-01") == 1)
	assert(CalendarDate.days_between("2028-02-28", "2028-03-01") == 2)
	assert(CalendarDate.days_between("2027-12-31", "2028-01-01") == 1)
	assert(CalendarDate.days_between("2028-03-11", "2028-03-13") == 2)
	assert(CalendarDate.days_between("2028-11-04", "2028-11-06") == 2)
	assert(Countdown.remaining_text(0, "days") == "Today")
	assert(Countdown.remaining_text(1, "days") == "1 day")
	assert(Countdown.remaining_text(-2, "days") == "2 days ago")
	assert(Countdown.remaining_text(15, "weeks_days") == "2 weeks + 1 day")
	assert(Countdown.progress_for("2028-01-05", "2028-01-01", "2028-01-09") == 0.5)
	assert(Countdown.progress_for("2027-01-01", "2028-01-01", "2028-01-09") == 0.0)
	assert(Countdown.progress_for("2029-01-01", "2028-01-01", "2028-01-09") == 1.0)
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	if OS.get_cmdline_user_args()[0] == "restart":
		var restored := get_nodes_in_group("widgets")
		assert(restored.size() == 2)
		assert(restored[0].widget_settings.content.title == "Trip")
		assert(restored[0].widget_settings.content.target_date == "2028-03-01")
		assert(restored[0].widget_settings.content.display_format == "weeks_days")
		assert(restored[0].widget_settings.content.show_progress)
		assert(restored[1].widget_settings.content.title == "Upcoming event")
		print("PASS countdown: restart")
		quit()
		return
	for i in 2:
		await click(main.add_button)
		await click(main.library.categories.get_child(2))
		await click(main.library.rows.get_node("countdown/Margin/Content/Add"))
		assert(not main.library.visible)
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 2 and frames[0].widget_settings.content.target_date != "")
	await click(main.edit_button)
	await click(main.snap_toggle)
	await click(main.magnets)
	var before: Rect2 = frames[0].get_global_rect()
	await drag(before.get_center(), before.get_center() + Vector2(20, 150))
	assert(frames[0].position != Vector2(32, 32))
	var moved: Rect2 = frames[0].get_global_rect()
	var edge := Vector2(moved.end.x - 2, moved.get_center().y)
	await drag(edge, edge + Vector2(24, 0))
	assert(frames[0].size.x > before.size.x)
	await open_settings(main, 0)
	var dialog = main.settings_dialog
	var scroll: ScrollContainer = dialog.get_node("Tabs/Content")
	var appearance_scroll: ScrollContainer = dialog.get_node("Tabs/Appearance")
	var fields = dialog.sections
	var title: LineEdit = fields.get_node("content_title/LineEdit")
	await type_text(title, "Trip", scroll)
	assert(frames[0].content.get_child(0).title_label.text == "Trip")
	assert(frames[0].content.get_child(0).title_label.size.y > 0)
	await select_tab(dialog, 1)
	assert(dialog.draft.content.title == "Trip" and frames[0].widget_settings.content.title == "Upcoming event")
	await select_tab(dialog, 0)
	assert(dialog.sections.get_node("content_title/LineEdit").text == "Trip")
	var picker = fields.get_node("content_target_date/DatePicker")
	scroll.ensure_control_visible(picker)
	await settle()
	await click(picker.opener)
	assert(picker.panel.visible)
	await click(picker.panel.get_node("Content/Today"))
	assert(dialog.draft.content.target_date == Time.get_date_string_from_system())
	await click(dialog.get_cancel_button())
	assert(frames[0].widget_settings.content.title == "Upcoming event")
	await open_settings(main, 0)
	fields = dialog.sections
	await type_text(fields.get_node("content_title/LineEdit"), "Trip", scroll)
	await type_text(fields.get_node("content_target_date/DatePicker/Field"), "2028-03-01", scroll)
	var choices: OptionButton = fields.get_node("content_display_format/OptionButton")
	scroll.ensure_control_visible(choices)
	await settle()
	await click(choices)
	var menu := choices.get_popup()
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
	assert(dialog.draft.content.display_format == "weeks_days")
	var progress := find_button(fields, "Show progress bar")
	assert(progress != null)
	scroll.ensure_control_visible(progress)
	await settle()
	await click(progress)
	assert(dialog.draft.content.show_progress)
	await type_text(fields.get_node("content_start_date/DatePicker/Field"), "2028-03-02", scroll)
	await select_tab(dialog, 1)
	await click(dialog.get_ok_button())
	assert(dialog.visible and dialog.tabs.current_tab == 0 and not fields.get_node("ContentError").text.is_empty())
	await type_text(fields.get_node("content_start_date/DatePicker/Field"), "2028-02-01", scroll)
	await click(dialog.get_ok_button())
	assert(not dialog.visible and frames[0].widget_settings.content.title == "Trip")
	assert(frames[0].content.get_child(0).progress_bar.visible)
	assert(frames[1].widget_settings.content.title == "Upcoming event")
	await open_settings(main, 0)
	var restore := find_button(dialog, "Restore Defaults")
	assert(restore != null)
	await click(restore)
	assert(frames[0].content.get_child(0).title_label.text == "Upcoming event")
	await click(dialog.get_cancel_button())
	assert(frames[0].content.get_child(0).title_label.text == "Trip")
	await open_settings(main, 0)
	await select_tab(dialog, 1)
	appearance_scroll.ensure_control_visible(dialog.appearance_sections.get_node("ColorPresets"))
	await settle()
	await click(dialog.appearance_sections.get_node("ColorPresets").get_child(1))
	await click(dialog.get_ok_button())
	var manager = root.get_node("ThemeManager")
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var entry: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty())
	assert(manager.select_theme(entry.id).is_empty())
	assert(frames[0].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#3f4c43")))
	assert(frames[1].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#d5e3e8")))
	assert(frames[0].widget_settings.content.title == "Trip")
	await open_settings(main, 0)
	await select_tab(dialog, 1)
	appearance_scroll.ensure_control_visible(dialog.appearance_sections.get_node("ResetAppearance"))
	await settle()
	await click(dialog.appearance_sections.get_node("ResetAppearance"))
	assert(frames[0].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#d5e3e8")))
	await click(dialog.get_cancel_button())
	assert(frames[0].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#3f4c43")))
	await open_settings(main, 0)
	await select_tab(dialog, 1)
	appearance_scroll.ensure_control_visible(dialog.appearance_sections.get_node("ResetAppearance"))
	await settle()
	await click(dialog.appearance_sections.get_node("ResetAppearance"))
	await click(dialog.get_ok_button())
	assert(frames[0].widget_settings.appearance.is_empty())
	print("PASS countdown: exercise")
	quit()
