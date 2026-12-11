extends RefCounted

# Keep the dialog footer outside its scrolling body; correct geometry after
# dynamically populated containers and theme metrics have settled.
static func open(dialog: Window, preferred: Vector2i) -> void:
	var available := Vector2i(dialog.get_parent().get_viewport_rect().size)
	if not dialog.is_embedded() and DisplayServer.get_name() != "headless":
		available = available.min(DisplayServer.screen_get_usable_rect(dialog.get_current_screen()).size)
	var wanted := Vector2i(mini(preferred.x, maxi(1, available.x - 24)), mini(preferred.y, maxi(1, available.y - 48)))
	var generation := int(dialog.get_meta("dialog_layout_generation", 0)) + 1
	dialog.set_meta("dialog_layout_generation", generation)
	dialog.min_size = Vector2i.ZERO
	dialog.popup_centered(wanted)
	_finish(dialog, wanted, available, generation)

static func _finish(dialog: Window, wanted: Vector2i, available: Vector2i, generation: int) -> void:
	var tree := dialog.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(dialog) or not dialog.visible or generation != dialog.get_meta("dialog_layout_generation"): return
	dialog.size = wanted
	if dialog.is_embedded():
		dialog.position = dialog.position.clamp(Vector2i.ZERO, (available - dialog.size).max(Vector2i.ZERO))
