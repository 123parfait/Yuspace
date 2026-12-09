extends SceneTree

# Run in a disposable project copy named YuspaceCalendarRangeTest-<unique id>.
# Start three Godot processes with --script res://tests/calendar_event_ranges.gd
# and the user argument (-- seed, -- exercise, then -- restart).
var store
var calendar
var other
var editor
var details
var filename := "user://calendar_events.json"


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for frame in 5:
		await process_frame


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	await click_at(control.get_viewport(), control.get_global_rect().get_center())


func click_at(view: Viewport, point: Vector2, hold_across_frames := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	view.push_input(motion, true)
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = point
		mouse.global_position = point
		mouse.pressed = down
		view.push_input(mouse, true)
		if down and hold_across_frames:
			await settle()
	await settle()


func date_value(date: String) -> int:
	return Time.get_unix_time_from_datetime_string(date + "T00:00:00")


func send_key(view: Viewport, code: Key, character := 0, ctrl := false) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.unicode = character
		key.ctrl_pressed = ctrl
		key.pressed = down
		view.push_input(key, true)


func type_text(field: LineEdit, value: String) -> void:
	await click(field)
	var view := field.get_viewport()
	send_key(view, KEY_A, 0, true)
	for character in value:
		var code := character.unicode_at(0)
		send_key(view, code, code)
	await settle()


func titles(date: String) -> Array:
	return store.events_for_day(date_value(date)).map(func(e): return e.title)


func cell(widget, date: String) -> Button:
	return widget.days.get_child((date_value(date) - widget.first_cell_day) / store.DAY)


func select_date(widget, date: String) -> void:
	# Set up a deterministic month, then use the actual day button.
	widget.displayed_year = int(date.left(4))
	widget.displayed_month = int(date.substr(5, 2))
	widget._render_calendar()
	await settle()
	await click(cell(widget, date))
	assert(widget.selected_day == date_value(date))


func open_new(title: String, start_day: String, end_day: String) -> void:
	await click(calendar.agenda.get_node("Heading/AddEvent"))
	assert(editor.visible and not editor.all_day.button_pressed)
	assert(editor.gui_get_focus_owner() == editor.title_input)
	assert(editor.date_input.get_date() == Time.get_date_string_from_unix_time(calendar.selected_day))
	assert(editor.date_input.get_date() == editor.end_date_input.get_date())
	editor.title_input.text = title
	await type_text(editor.date_input.field, start_day)
	if start_day != end_day:
		await enable_multi()
		await type_text(editor.end_date_input.field, end_day)


func enable_multi() -> void:
	if not editor.more.button_pressed:
		await click(editor.more)
	if not editor.multi_day.button_pressed:
		await click(editor.multi_day)


func open_details() -> void:
	await click(calendar.rows.get_child(0).get_child(0))
	assert(details.visible)


func action(label: String) -> Button:
	for button in details.find_children("*", "Button", true, false):
		if button.text == label:
			return button
	return null


func picker_cell(picker, date: String) -> Button:
	for node in picker.grid.get_children():
		if node is Button and node.tooltip_text.begins_with(date):
			return node
	return null


func exercise_picker() -> void:
	await click(calendar.agenda.get_node("Heading/AddEvent"))
	await enable_multi()
	var start = editor.date_input
	var end = editor.end_date_input
	await click(start.opener)
	assert(start.panel.visible and not end.panel.visible)
	assert(start.year.get_line_edit().text == "2027" and start.month.selected == 11)
	await click(start.navigation.get_node("Next"))
	assert(int(start.year.value) == 2028 and start.month.selected == 0)
	await click(start.navigation.get_node("Previous"))
	assert(int(start.year.value) == 2027 and start.month.selected == 11)
	# Select February via the native month menu, then enter the leap year.
	await click(start.month)
	var menu: PopupMenu = start.month.get_popup()
	assert(menu.visible)
	send_key(root, KEY_DOWN)
	send_key(root, KEY_DOWN)
	send_key(root, KEY_ENTER)
	await settle()
	assert(not menu.visible and start.month.selected == 1)
	await type_text(start.year.get_line_edit(), "2028")
	send_key(start.panel, KEY_ENTER)
	await settle()
	assert(int(start.year.value) == 2028 and start.panel.visible)
	await click(picker_cell(start, "2028-02-29"))
	assert(not start.panel.visible and start.get_date() == "2028-02-29")
	assert(end.get_date() == start.get_date())
	await click(end.opener)
	# Arrow from the selected leap day across a month boundary; Enter commits.
	send_key(end.panel, KEY_RIGHT)
	await settle()
	assert(end.month.selected == 2 and end.panel.gui_get_focus_owner() == picker_cell(end, "2028-03-01"))
	send_key(end.panel, KEY_ENTER)
	await settle()
	assert(end.get_date() == "2028-03-01" and not end.panel.visible)
	assert(start.get_date() == "2028-02-29")
	await click(end.opener)
	await click(end.navigation.get_node("Next"))
	send_key(root, KEY_ESCAPE)
	await settle()
	assert(editor.visible and not end.panel.visible and end.get_date() == "2028-03-01")
	await click(end.opener)
	await click(end.panel.get_node("Content/Today"))
	assert(end.get_date() == Time.get_date_string_from_system() and not end.panel.visible)
	await click(editor.get_cancel_button())
	assert(not editor.visible)
	print("PASS date picker navigation, manual entry, range linkage, independent popups and cancel")


func exercise_picker_edges() -> void:
	await check_picker_edges(load("res://ui/components/date_picker/DatePicker.tscn"), "Content/Today")
	await check_picker_edges(load("res://ui/components/time_picker/TimePicker.tscn"), "Content/Actions/Done")


func exercise_editor_small() -> void:
	root.size = Vector2i(440, 360)
	var container := Control.new()
	root.add_child(container)
	var small = load("res://widgets/calendar/EventEditor.tscn").instantiate()
	container.add_child(small)
	await settle()
	small.open_for(date_value("2028-02-28"))
	await settle()
	assert(small.visible and small.size.y <= 360 and small.gui_get_focus_owner() == small.title_input)
	assert(Rect2(Vector2.ZERO, Vector2(small.size)).encloses(small.get_ok_button().get_global_rect()))
	assert(Rect2(Vector2.ZERO, Vector2(small.size)).encloses(small.get_cancel_button().get_global_rect()))
	send_key(small, KEY_TAB)
	await settle()
	assert(small.gui_get_focus_owner() == small.date_input.field)
	send_key(small, KEY_ENTER)
	await settle()
	assert(small.visible)
	# Enter while editing a time must not submit the form.
	small.start_input.field.grab_focus()
	send_key(small, KEY_ENTER)
	await settle()
	assert(small.visible)
	small.get_node("Scroll").ensure_control_visible(small.more)
	await settle()
	await click(small.more)
	assert(small.advanced.visible and small.size.y <= 360)
	assert(Rect2(Vector2.ZERO, Vector2(small.size)).encloses(small.get_ok_button().get_global_rect()))
	small.get_node("Scroll").ensure_control_visible(small.description)
	await settle()
	small.description.grab_focus()
	send_key(small, KEY_ENTER, 13)
	await settle()
	assert(small.visible and small.description.text.contains("\n"))
	await click(small.get_cancel_button())
	container.queue_free()
	root.size = Vector2i(1100, 720)
	await settle()


func check_picker_edges(scene: PackedScene, last_control: NodePath) -> void:
	var picker = scene.instantiate()
	root.add_child(picker)
	picker.size = Vector2(200, 36)
	await settle()
	for bottom in [false, true]:
		picker.position = Vector2(root.size) - picker.size if bottom else Vector2.ZERO
		await click(picker.opener)
		var popup_rect := Rect2i(picker.panel.position, picker.panel.size)
		assert(Rect2i(Vector2i.ZERO, root.size).encloses(popup_rect))
		assert(popup_rect.size.x >= 200 and popup_rect.size.x < 400 and popup_rect.size.y < 400)
		assert(Rect2(Vector2.ZERO, Vector2(popup_rect.size)).encloses(picker.panel.get_node(last_control).get_global_rect()))
		if bottom:
			assert(popup_rect.end.y <= picker.position.y)
		else:
			assert(popup_rect.position.y >= picker.position.y + picker.size.y)
		send_key(root, KEY_ESCAPE)
		await settle()
		assert(not picker.panel.visible)
	picker.queue_free()
	await settle()


func exercise_time_picker() -> void:
	await click(calendar.agenda.get_node("Heading/AddEvent"))
	editor.title_input.text = "Picker input test"
	var start = editor.start_input
	var end = editor.end_input
	assert(start.get_time() == "09:00" and end.get_time() == "10:00")
	var changes: Array[String] = []
	start.time_changed.connect(func(value): changes.append(value))
	await type_text(start.field, "09:37")
	send_key(editor, KEY_ENTER)
	await settle()
	assert(changes == ["09:37"] and editor.visible)

	await click(start.opener)
	assert(start.hours.get_child(9).button_pressed and start.minute.text == "37")
	await click(start.hours.get_child(12))
	await click(start.minutes.get_child(5))
	assert(start.hours.get_child(12).button_pressed and start.minutes.get_child(5).button_pressed)
	assert(start.minute.text == "25" and changes == ["09:37"] and start.get_time() == "09:37")
	await click(start.panel.get_node("Content/Actions/Cancel"))
	assert(editor.visible and not start.panel.visible and changes == ["09:37"])

	await click(start.opener)
	var before_now := Time.get_time_string_from_system().left(5)
	await click(start.panel.get_node("Content/Actions/Now"))
	var draft := "%s:%s" % [start.hours.get_children().filter(func(b): return b.button_pressed)[0].text, start.minute.text]
	assert(draft in [before_now, Time.get_time_string_from_system().left(5)])
	send_key(root, KEY_ESCAPE)
	await settle()
	assert(editor.visible and not start.panel.visible and start.get_time() == "09:37" and changes == ["09:37"])

	await click(start.opener)
	await click(start.hours.get_child(14))
	var outside := Vector2(editor.position) + Vector2(8, editor.size.y / 2.0)
	assert(not Rect2(Vector2(start.panel.position), Vector2(start.panel.size)).has_point(outside))
	await click_at(root, outside, true)
	assert(not start.panel.visible and start.get_time() == "09:37" and changes == ["09:37"])

	# The end picker opens above its row, leaving Save Event outside the popup.
	await click(end.opener)
	await click(end.hours.get_child(16))
	var save: Button = editor.get_ok_button()
	outside = save.get_screen_transform() * (save.size / 2)
	assert(not Rect2(Vector2(end.panel.position), Vector2(end.panel.size)).has_point(outside))
	await click_at(root, outside, true)
	assert(not end.panel.visible and editor.visible and end.get_time() == "10:00")

	await click(start.opener)
	assert(start.minute.text == "37" and start.hours.get_child(9).button_pressed)
	send_key(start.panel, KEY_RIGHT)
	send_key(start.panel, KEY_SPACE)
	await settle()
	assert(start.hours.get_child(10).button_pressed and start.minute.text == "37")
	await type_text(start.minute, "60")
	assert(start.done.disabled)
	await type_text(start.minute, "19")
	await click_at(root, start.done.get_screen_transform() * (start.done.size / 2), true)
	assert(editor.visible and not start.panel.visible and changes == ["09:37", "10:19"])
	assert(start.get_time() == "10:19" and end.get_time() == "10:00")
	await click(editor.get_ok_button())
	assert(editor.visible and editor.form.get_node("TimeError").text.contains("later than the start"))
	assert(editor.date_input.get_date() == editor.end_date_input.get_date())

	for bad in ["24:00", "12:60", "9:3", "-1:00"]:
		await type_text(end.field, bad)
		assert(end.get_time().is_empty() and end.field.text == bad)
	await click(end.opener)
	await click(end.minutes.get_child(1))
	send_key(root, KEY_ESCAPE)
	await settle()
	assert(end.get_time().is_empty() and end.field.text == "-1:00")
	await type_text(start.field, "00:00")
	await type_text(end.field, "23:59")
	assert(start.get_time() == "00:00" and end.get_time() == "23:59")
	await click(editor.get_cancel_button())
	assert(titles("2027-12-31").is_empty())
	print("PASS time picker precise input, local Now, draft isolation, outside click, Esc, Cancel and Done")


func exercise_form_controls() -> void:
	var scene := load("res://ui/components/color_selector/ColorSelector.tscn") as PackedScene
	var first = scene.instantiate()
	var second = scene.instantiate()
	var palette := {"Mint": Color.AQUAMARINE, "Slate": Color.SLATE_GRAY, "Coral": Color.CORAL}
	for selector in [first, second]:
		selector.set_palette(palette)
		root.add_child(selector)
		selector.size = Vector2(78, 0)
	second.position.x = 120
	await settle()
	assert(first.get_child(2).position.y > first.get_child(0).position.y)
	var changes: Array[Color] = []
	first.color_changed.connect(func(value): changes.append(value))
	await click(first.get_child(1))
	assert(first.get_color() == Color.SLATE_GRAY and first.get_child(1).has_focus())
	assert(first.get_child(1).button_pressed and not first.get_child(0).button_pressed)
	assert(first.get_child(1).tooltip_text == "Slate" and first.get_child(1).is_hovered())
	send_key(root, KEY_LEFT)
	send_key(root, KEY_SPACE)
	await settle()
	assert(first.get_child(0).has_focus() and first.get_child(0).button_pressed)
	assert(not first.get_child(1).button_pressed and changes == [Color.SLATE_GRAY, Color.AQUAMARINE])
	assert(second.get_color() == Color.AQUAMARINE and second.get_child(0).button_pressed)
	second.set_color(Color.CORAL)
	assert(first.get_color() == Color.AQUAMARINE and not second.set_color(Color.BLACK))
	first.size.x = 180
	await settle()
	assert(first.get_child(2).position.y == first.get_child(0).position.y)
	var toggle = load("res://ui/components/toggle_switch/ToggleSwitch.tscn").instantiate()
	root.add_child(toggle)
	toggle.position.y = 120
	await click(toggle)
	assert(toggle.button_pressed and toggle.has_focus())
	send_key(root, KEY_SPACE)
	assert(not toggle.button_pressed)
	toggle.set_pressed_no_signal(true)
	toggle.disabled = true
	await click(toggle)
	send_key(root, KEY_ENTER)
	assert(toggle.button_pressed)
	for control in [first, second, toggle]:
		control.queue_free()
	await settle()
	print("PASS color selection, wrapping, instance isolation, keyboard focus and toggle states")


func run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"):
		push_error("Use a disposable project with an isolated user data directory.")
		quit(1)
		return
	store = root.get_node("CalendarEvents")
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "seed":
		assert(not FileAccess.file_exists(filename))
		var legacy := {"id":"old", "source":"local", "all_day":false, "title":"Legacy",
			"description":"original", "color":"#4c8291", "start_datetime":"2027-12-20T09:00:00",
			"end_datetime":"2027-12-20T10:00:00", "created_at":"2026-12-08T14:03:00Z",
			"updated_at":"2026-12-08T14:03:00Z"}
		var file := FileAccess.open(filename, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema_version":1, "events":[legacy]}))
		file.close()
	elif phase == "exercise":
		await exercise()
	elif phase == "restart":
		assert(store.load_error.is_empty() and store.get_event("old").is_empty())
		assert(titles("2028-02-29") == ["Leap"])
		assert(titles("2027-12-31") == ["Holiday", "Overnight"])
		var holiday: Dictionary = store.events_for_day(date_value("2027-12-31"))[0]
		assert(holiday.all_day and holiday.color == "#a599d8")
		assert(titles("2028-01-01") == ["Holiday", "Overnight"])
		assert(titles("2028-01-02") == ["Midnight"])
		assert(titles("2028-01-03").is_empty())
		var overnight: Dictionary = store.events_for_day(date_value("2027-12-31"))[1]
		assert(overnight.start_datetime == "2027-12-31T23:59:00" and overnight.end_datetime == "2028-01-01T02:03:00")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(filename))
		assert(titles("2028-02-28") == ["Meeting"])
		assert(saved.schema_version == 1 and saved.events.size() == 5)
	else:
		quit(1)
		return
	print("PASS calendar ranges: ", phase)
	quit()


func exercise() -> void:
	assert(titles("2027-12-20") == ["Legacy"])
	root.size = Vector2i(1100, 720)
	await exercise_form_controls()
	await exercise_picker_edges()
	await exercise_editor_small()
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	await click(main.first_button)
	await click(main.library.rows.get_node("calendar/Margin/Content/Add"))
	assert(not main.library.visible)
	await click(main.add_button)
	await click(main.library.rows.get_node("calendar/Margin/Content/Add"))
	assert(not main.library.visible)
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 2)
	# Give Agenda enough height for two rows.
	for frame in frames:
		frame.size.y = 520
	calendar = frames[0].content.get_child(0)
	other = frames[1].content.get_child(0)
	editor = calendar.get_node("EventEditor")
	details = calendar.get_node("EventDetails")
	await select_date(calendar, "2027-12-31")
	await select_date(other, "2028-01-01")
	await exercise_picker()
	await exercise_time_picker()

	await open_new("Overnight", "2027-12-31", "2027-12-31")
	assert(not editor.more.button_pressed)
	await enable_multi()
	await click(editor.end_date_input.opener)
	await click(picker_cell(editor.end_date_input, "2028-01-01"))
	await click(editor.more)
	assert(not editor.advanced.visible and editor.more.text.contains("configured"))
	await click(editor.more)
	assert(editor.end_date_input.get_date() == "2028-01-01")
	await click(editor.multi_day)
	assert(editor.confirm_single.visible and editor.multi_day.button_pressed)
	await click(editor.confirm_single.get_cancel_button())
	assert(editor.multi_day.button_pressed and editor.end_date_input.get_date() == "2028-01-01")
	await click(editor.multi_day)
	await click(editor.confirm_single.get_ok_button())
	assert(not editor.multi_day.button_pressed and editor.end_date_input.get_date() == "2027-12-31")
	await click(editor.multi_day)
	await click(editor.end_date_input.opener)
	await click(picker_cell(editor.end_date_input, "2028-01-01"))
	await type_text(editor.start_input.field, "23:59")
	await type_text(editor.end_input.field, "01:37")
	await click(editor.all_day)
	assert(not editor.start_input.is_visible_in_tree() and not editor.end_input.is_visible_in_tree())
	await click(editor.all_day)
	assert(editor.start_input.is_visible_in_tree() and editor.end_input.is_visible_in_tree())
	assert(editor.start_input.get_time() == "23:59" and editor.end_input.get_time() == "01:37")
	await click(editor.get_ok_button())
	assert(not editor.visible and titles("2028-01-01") == ["Overnight"])
	assert(other.rows.get_child(0).get_child(1).get_child(2).text.ends_with("Multi-day"))
	await open_details()
	assert(details.get_node("Info/When").text == "2027-12-31 23:59 – 2028-01-01 01:37")
	await click(action("Edit Event"))
	assert(editor.start_input.get_time() == "23:59" and editor.end_input.get_time() == "01:37")
	await click(editor.end_input.opener)
	await click(editor.end_input.hours.get_child(2))
	await type_text(editor.end_input.minute, "03")
	await click(editor.end_input.done)
	await click(editor.get_ok_button())
	assert(not editor.visible and titles("2028-01-01") == ["Overnight"])

	await open_new("Holiday", "2027-12-30", "2027-12-30")
	await enable_multi()
	editor.description.text = "Winter break"
	assert(editor.colors.get_color() == Color("#79add2") and editor.colors.get_child(0).button_pressed)
	await click(editor.colors.get_child(1))
	send_key(editor, KEY_RIGHT)
	send_key(editor, KEY_ENTER)
	assert(editor.colors.get_color() == Color("#a599d8") and editor.colors.get_child(2).has_focus())
	await click(editor.more)
	assert(editor.more.text.contains("configured") and not editor.advanced.visible)
	await click(editor.more)
	assert(editor.description.text == "Winter break" and editor.colors.get_color() == Color("#a599d8"))
	await click(editor.all_day)
	await click(editor.end_date_input.opener)
	await click(picker_cell(editor.end_date_input, "2028-01-01"))
	await click(editor.get_ok_button())
	assert(titles("2027-12-29").is_empty() and titles("2027-12-30") == ["Holiday"])
	assert(titles("2027-12-31") == ["Holiday", "Overnight"])
	assert(titles("2028-01-01") == ["Holiday", "Overnight"] and titles("2028-01-02").is_empty())
	assert(other.rows.get_child(0).get_child(1).get_child(2).text == "All day")
	for widget in [calendar, other]:
		assert(widget.rows.get_child(0).get_child(1).get_child(0).color == Color("#a599d8"))
	await open_details()
	assert(details.get_node("Info/When").text == "2027-12-30 – 2028-01-01   All day")
	await click(action("Edit Event"))
	assert(editor.all_day.button_pressed and editor.date_input.get_date() == "2027-12-30" and editor.end_date_input.get_date() == "2028-01-01")
	assert(editor.more.button_pressed and editor.description.text == "Winter break")
	assert(editor.colors.get_color() == Color("#a599d8") and editor.colors.get_child(2).button_pressed)
	var saved_form := FileAccess.get_file_as_string(filename)
	await click(editor.colors.get_child(3))
	await click(editor.all_day)
	await type_text(editor.end_date_input.field, "2028-01-10")
	await click(editor.get_cancel_button())
	assert(not editor.visible and titles("2028-01-02").is_empty())
	assert(FileAccess.get_file_as_string(filename) == saved_form)
	await open_details()
	await click(action("Edit Event"))
	assert(editor.all_day.button_pressed and editor.colors.get_color() == Color("#a599d8"))
	await click(editor.colors.get_child(0))
	await click(editor.all_day)
	# Click the embedded EventEditor title bar's close button.
	await click_at(root, Vector2(editor.position) + Vector2(editor.size.x - 13, -12), true)
	assert(not editor.visible and FileAccess.get_file_as_string(filename) == saved_form)
	var after_close: Dictionary = store.events_for_day(date_value("2027-12-30"))[0]
	assert(after_close.all_day and after_close.color == "#a599d8")

	await open_new("Midnight", "2028-01-02", "2028-01-03")
	await type_text(editor.start_input.field, "23:00")
	await type_text(editor.end_input.field, "00:00")
	await click(editor.get_ok_button())
	assert(titles("2028-01-02") == ["Midnight"] and titles("2028-01-03").is_empty())

	await open_new("Meeting", "2028-02-28", "2028-02-28")
	assert(not editor.more.button_pressed and editor.get_ok_button().text == "Create Event")
	await click(editor.get_ok_button())
	assert(not editor.visible and titles("2028-02-28") == ["Meeting"])

	await open_new("Leap", "2027-02-29", "2028-02-29")
	assert(editor.date_input.get_date().is_empty() and editor.date_input.field.text == "2027-02-29")
	await click(editor.get_ok_button())
	assert(editor.visible and editor.form.get_node("DateError").visible)
	await type_text(editor.date_input.field, "2028-02-29")
	for bad_end in ["25:00", "08:59", "09:00"]:
		await type_text(editor.end_input.field, bad_end)
		await click(editor.get_ok_button())
		assert(editor.visible and editor.form.get_node("TimeError").visible)
	await click(editor.all_day)
	await type_text(editor.end_date_input.field, "2028-02-28")
	await click(editor.get_ok_button())
	assert(editor.visible and editor.form.get_node("Advanced/EndDateGroup/Error").visible)
	await type_text(editor.end_date_input.field, "2028-02-29")
	var temporary := ProjectSettings.globalize_path(filename + ".tmp")
	var before := FileAccess.get_file_as_string(filename)
	assert(DirAccess.make_dir_absolute(temporary) == OK)
	await click(editor.get_ok_button())
	assert(editor.visible and editor.title_input.text == "Leap" and editor.message.text.begins_with("Could not save"))
	assert(titles("2028-02-29").is_empty() and FileAccess.get_file_as_string(filename) == before)
	assert(DirAccess.remove_absolute(temporary) == OK)
	await click(editor.get_ok_button())
	assert(not editor.visible and titles("2028-02-29") == ["Leap"])
	var leap: Dictionary = store.events_for_day(date_value("2028-02-29"))[0]
	assert(leap.end_datetime == "2028-03-01T00:00:00" and titles("2028-03-01").is_empty())

	await select_date(calendar, "2027-12-20")
	await select_date(other, "2027-12-22")
	await open_details()
	await click(action("Edit Event"))
	assert(editor.colors.get_color() == Color("#4c8291") and editor.colors.get_child(4).button_pressed)
	await enable_multi()
	await click(editor.all_day)
	await type_text(editor.end_date_input.field, "2027-12-22")
	await click(editor.get_ok_button())
	var updated: Dictionary = store.get_event("old")
	assert(updated.all_day and updated.color == "#4c8291" and updated.created_at == "2026-12-08T14:03:00Z" and updated.source == "local")
	assert(other.agenda.get_node("Heading/Count").text == "1 event")
	await open_details()
	await click(action("Edit Event"))
	await type_text(editor.date_input.field, "2027-12-23")
	assert(editor.end_date_input.get_date() == "2027-12-23")
	await type_text(editor.end_date_input.field, "2027-12-25")
	await click(editor.get_ok_button())
	for widget in [calendar, other]:
		for day in ["20", "21", "22", "26"]:
			assert(not cell(widget, "2027-12-" + day).get_node("Dot").visible)
		for day in ["23", "24", "25"]:
			assert(cell(widget, "2027-12-" + day).get_node("Dot").visible)
		assert(widget.agenda.get_node("Heading/Count").text == "0 events")
	await select_date(calendar, "2027-12-24")
	await open_details()
	await click(action("Delete Event"))
	await click(details.confirmation.get_cancel_button())
	assert(details.visible and not store.get_event("old").is_empty())
	await click(action("Delete Event"))
	await click(details.confirmation.get_ok_button())
	assert(not details.visible and store.get_event("old").is_empty())
	for widget in [calendar, other]:
		for day in ["23", "24", "25"]:
			assert(not cell(widget, "2027-12-" + day).get_node("Dot").visible)
	assert(calendar.selected_day == date_value("2027-12-24") and other.selected_day == date_value("2027-12-22"))
	print("PASS real controls, coverage changes, validation, cancel, retry and independent calendars")
