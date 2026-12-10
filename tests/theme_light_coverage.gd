extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1100, 720)
	var manager = root.get_node("ThemeManager")
	assert(manager._valid_values({"widget": {"text": "#112233", "accent": "#abcdef"}, "widgets": {"calendar": {"color": "#ffffff", "radius": 12}}}))
	assert(not manager._valid_values({"widgets": {"../bad": {"color": "#ffffff"}}}))
	assert(not manager._valid_values({"widgets": {"calendar": {"text": "#xyzxyz"}}}))
	var path := ProjectSettings.globalize_path("res://examples/themes/warm-paper")
	var entry: Dictionary = manager.inspect_theme(path)
	assert(manager.import_theme(path).is_empty())
	assert(manager.select_theme(entry.id).is_empty())
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 8: await process_frame
	main._add_widget("date_time")
	main._add_widget("calendar")
	var frames := get_nodes_in_group("widgets")
	assert(frames.size() == 2)
	var frame = frames[0]
	var original = frame.widget_settings.duplicate(true)
	frame.apply_settings({"appearance": {"color": "#182631"}})
	var clock = frame.content.get_child(0)
	var ink: Color = clock.time_label.get_theme_color("font_color")
	assert(manager.contrast_ratio(ink, Color("#182631")) >= 4.5)
	assert(frame.widget_settings == original)
	frame.apply_settings(original)
	ink = clock.time_label.get_theme_color("font_color")
	assert(manager.contrast_ratio(ink, Color("#d5e3e8")) >= 4.5)
	assert(manager.select_theme("builtin").is_empty())
	var source := FileAccess.get_file_as_string("res://examples/themes/warm-paper/manifest.json")
	var manifest: Dictionary = JSON.parse_string(source)
	manifest.id = "coverage-test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://themes/coverage-test"))
	var manifest_file := FileAccess.open("user://themes/coverage-test/manifest.json", FileAccess.WRITE)
	manifest_file.store_string(JSON.stringify(manifest))
	manifest_file.close()
	var theme_file := FileAccess.open("user://themes/coverage-test/theme.json", FileAccess.WRITE)
	theme_file.store_string(JSON.stringify({"widget": {"color": "#eeeeee", "text": "#112233"}, "widgets": {"calendar": {"color": "#445566", "accent": "#abcdef"}}}))
	theme_file.close()
	assert(manager.apply_theme("coverage-test"))
	assert(manager.widget_appearance("calendar").color == "#445566")
	assert(manager.widget_appearance("calendar").text == "#112233")
	assert(manager.widget_appearance("date_time").color == "#eeeeee")
	print("PASS light theme contrast and extended schema")
	quit()
