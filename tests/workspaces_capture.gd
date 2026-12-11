extends "res://tests/tasks.gd"

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	root.size = Vector2i(1100, 720)
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	await settle()
	assert(main.rename_workspace(main.layout_manager.active_id, "Research").is_empty())
	main._add_widget("date_time")
	await settle()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("YUSPACE_WS_FIRST")) == OK)
	var created: Dictionary = main.create_workspace("Study")
	assert(not created.has("error") and main.switch_workspace(created.id).is_empty())
	main._add_widget("calendar")
	await settle()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("YUSPACE_WS_SECOND")) == OK)
	print("PASS workspace screenshots")
	quit()
