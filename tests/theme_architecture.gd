extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func write_json(path: String, data: Variant) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(data))
	file.close()


func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var manager = root.get_node("ThemeManager")
	assert(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://themes")))
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var registry = load("res://core/WidgetRegistry.gd")
	main._create_widget(registry.find("date_time"), 1, Vector2(32, 32), Vector2(320, 224), {})
	main._create_widget(registry.find("calendar"), 2, Vector2(400, 32), Vector2(352, 352),
		{"appearance": {"color": "#123456", "radius": 17, "opacity": 0.6}})
	var frames := []
	for child in main.workspace.get_children():
		if child.is_in_group("widgets") and child.instance_id in [1, 2]:
			frames.append(child)
	frames = frames.slice(frames.size() - 2)
	assert(frames[0].background.get_theme_stylebox("panel").bg_color == Color("#304d60"))
	assert(frames[0].background.get_theme_stylebox("panel").corner_radius_top_left == 16)
	assert(main.get_node("MainLayout/TopBar/Margin/Content/AppTitle").text == "YUSPACE")
	var before := [frames[0].position, frames[0].size, frames[1].position, frames[1].size]
	var workspace_before := FileAccess.get_file_as_string("user://workspace.json")
	var events_before := FileAccess.get_file_as_string("user://calendar_events.json")
	var path := "user://themes/isolated"
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path)) == OK)
	write_json(path + "/manifest.json", {"schema_version": 1, "id": "isolated", "name": "Test", "author": "Test",
		"version": "1.0.0", "min_app_version": "0.1.0", "description": ""})
	write_json(path + "/theme.json", {"colors": {"input_surface": "#4a5566", "app_background": "#010203"},
		"widget": {"color": "#abcdef", "radius": 20}})
	assert(manager.apply_theme("isolated"))
	assert(main.theme == manager.current_theme and main.get_node("Background").color == Color("#010203"))
	assert(main.theme.get_stylebox("normal", "LineEdit").bg_color == Color("#4a5566"))
	assert(manager.values.colors.dialog_surface == "#222a35")
	assert(frames[0].background.get_theme_stylebox("panel").bg_color == Color("#abcdef"))
	assert(frames[0].background.get_theme_stylebox("panel").corner_radius_top_left == 20)
	assert(frames[1].background.get_theme_stylebox("panel").bg_color.is_equal_approx(Color(0x12 / 255.0, 0x34 / 255.0, 0x56 / 255.0, 0.6)))
	assert(frames[1].background.get_theme_stylebox("panel").corner_radius_top_left == 17)
	assert(before == [frames[0].position, frames[0].size, frames[1].position, frames[1].size])
	assert(FileAccess.get_file_as_string("user://workspace.json") == workspace_before)
	assert(FileAccess.get_file_as_string("user://calendar_events.json") == events_before)
	write_json(path + "/theme.json", {"colors": {"accent": "#123456"}})
	assert(manager.apply_theme("isolated"))
	assert(frames[0].background.get_theme_stylebox("panel").bg_color == Color("#304d60"))
	assert(frames[1].background.get_theme_stylebox("panel").corner_radius_top_left == 17)
	frames[1].apply_settings({})
	assert(frames[1].background.get_theme_stylebox("panel").bg_color == Color("#45485f"))
	frames[1].apply_settings(frames[1].widget_settings)
	write_json(path + "/theme.json", {"widget": {"radius": 999}})
	assert(not manager.apply_theme("isolated"))
	assert(manager.current_theme == manager.BASE_THEME and frames[0].background.get_theme_stylebox("panel").bg_color == Color("#304d60"))
	assert(frames[1].background.get_theme_stylebox("panel").corner_radius_top_left == 17)
	write_json(path + "/theme.json", {"colors": {"input_surface": "#xx0000"}})
	assert(not manager.apply_theme("isolated"))
	write_json(path + "/theme.json", {"font_sizes": {"body": "14"}})
	assert(not manager.apply_theme("isolated"))
	var oversized := FileAccess.open(path + "/theme.json", FileAccess.WRITE)
	oversized.store_string(" ".repeat(manager.MAX_FILE_SIZE + 1))
	oversized.close()
	assert(not manager.apply_theme("isolated"))
	assert(not manager.apply_theme("../isolated"))
	write_json(path + "/manifest.json", {"schema_version": 2, "id": "isolated"})
	write_json(path + "/theme.json", {})
	assert(not manager.apply_theme("isolated"))
	print("PASS theme validation, fallback, isolated styles and preserved data")
	quit()
