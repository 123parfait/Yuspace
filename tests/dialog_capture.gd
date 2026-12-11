extends "res://tests/tasks.gd"
const NoteStore = preload("res://core/NoteStore.gd")

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(640, 400) if OS.get_environment("YUSPACE_DIALOG_SMALL") == "1" else Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	if OS.get_environment("YUSPACE_DIALOG_LIGHT") == "1":
		var themes = root.get_node("ThemeManager")
		assert(themes.import_theme(ProjectSettings.globalize_path("res://examples/themes/warm-paper")).is_empty())
		assert(themes.select_theme("warm-paper-light").is_empty())
	for i in 12: assert(NoteStore.write(NoteStore.new_id(), "Example note") == OK)
	if OS.get_environment("YUSPACE_DIALOG_GLOBAL") == "1":
		main.get_node("GlobalSettings").open_settings()
	else:
		main.get_node("DataLibrary").open_for(main)
	await settle()
	var output := OS.get_environment("YUSPACE_DIALOG_SCREENSHOT")
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(output)
	assert(error == OK)
	print("PASS dialog screenshot: ", output)
	quit()
