extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var manager = root.get_node("ThemeManager")
	var phase := OS.get_cmdline_user_args()[0]
	if phase == "restart":
		assert(manager.current_id == "retro")
		print("PASS community themes: restart")
		quit()
		return
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 8: await process_frame
	var registry = load("res://core/WidgetRegistry.gd")
	main._create_widget(registry.find("date_time"), 501, Vector2(32, 32), Vector2(320, 224),
		{"appearance": {"color": "#123456", "opacity": 0.6, "radius": 17}})
	var frame
	for node in main.workspace.get_children():
		if node.is_in_group("widgets") and node.instance_id == 501: frame = node
	var geometry := [frame.position, frame.size, frame.instance_id, frame.widget_settings.duplicate(true)]
	var events := FileAccess.get_file_as_string("user://calendar_events.json") if FileAccess.file_exists("user://calendar_events.json") else ""
	var layout := FileAccess.get_file_as_string("user://workspace.json") if FileAccess.file_exists("user://workspace.json") else ""
	for id in ["template", "nordic", "warm-paper", "retro"]:
		var source := ProjectSettings.globalize_path("res://examples/themes/" + id)
		var entry: Dictionary = manager.inspect_theme(source)
		assert(not entry.has("error"))
		assert(manager.import_theme(source).is_empty())
		var theme_id: String = entry.id
		assert(manager.select_theme(theme_id).is_empty() and manager.current_id == theme_id)
		assert(frame.background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color("#123456", 0.6)))
		assert(frame.background.get_theme_stylebox("panel").corner_radius_top_left == 17)
		assert([frame.position, frame.size, frame.instance_id, frame.widget_settings] == geometry)
		assert(manager.select_theme("builtin").is_empty() and manager.current_id == "builtin")
	assert(not manager._valid_values({"colors": {"invalid": "#ffffff"}}))
	assert(manager._valid_values({}))
	assert(manager.inspect_theme("res://examples/themes/nordic").values.font_sizes.body == 14)
	assert(not FileAccess.file_exists("user://themes/my-theme/README.md"))
	assert((FileAccess.get_file_as_string("user://calendar_events.json") if FileAccess.file_exists("user://calendar_events.json") else "") == events)
	assert((FileAccess.get_file_as_string("user://workspace.json") if FileAccess.file_exists("user://workspace.json") else "") == layout)
	assert(manager.select_theme("retro").is_empty())
	print("PASS community themes: exercise")
	quit()
