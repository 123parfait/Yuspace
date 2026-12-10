extends Control

const REGISTRY = preload("res://core/WidgetRegistry.gd")
const WIDGET_FRAME = preload("res://widgets/base/WidgetFrame.tscn")
const LAYOUT_MANAGER = preload("res://core/LayoutManager.gd")

var editing := false
var next_instance_id := 1
var restoring := true
var layout_manager = LAYOUT_MANAGER.new()
var pending_note_removal: Control

@onready var workspace: Control = $MainLayout/WidgetWorkspace
@onready var empty_state: Control = $MainLayout/WidgetWorkspace/EmptyState
@onready var add_button: Button = $MainLayout/TopBar/Margin/Content/AddWidgetButton
@onready var first_button: Button = $MainLayout/WidgetWorkspace/EmptyState/Content/AddFirstWidgetButton
@onready var count_label: Label = $MainLayout/StatusBar/Margin/Content/WidgetCountLabel
@onready var edit_button: Button = $MainLayout/TopBar/Margin/Content/EditLayoutButton
@onready var grid: Control = $MainLayout/WidgetWorkspace/EditGrid
@onready var edit_tools_scroll: ScrollContainer = $MainLayout/TopBar/Margin/Content/EditToolsScroll
@onready var edit_tools: HBoxContainer = edit_tools_scroll.get_node("EditTools")
@onready var snap_toggle: CheckButton = edit_tools.get_node("SnapToGrid")
@onready var library = $WidgetLibrary
@onready var settings_dialog = $WidgetSettings
@onready var magnets: CheckButton = edit_tools.get_node("SnapToWidgets")
@onready var align_button: Button = edit_tools.get_node("AlignToGrid")
@onready var tools_bar: HBoxContainer = $MainLayout/StatusBar/Margin/Content/WidgetTools
@onready var targets: OptionButton = tools_bar.get_node("Target")


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().title = "YUSPACE"
	ThemeManager.theme_changed.connect(_apply_theme)
	_apply_theme()
	add_button.pressed.connect(library.open_library)
	$MainLayout/TopBar/Margin/Content/SettingsButton.pressed.connect($GlobalSettings.open_settings)
	first_button.pressed.connect(library.open_library)
	library.widget_requested.connect(_add_widget)
	edit_button.pressed.connect(_toggle_editing)
	edit_tools.get_node("DoneEditing").pressed.connect(_toggle_editing)
	snap_toggle.toggled.connect(_set_snap_enabled)
	settings_dialog.settings_applied.connect(_save_layout)
	magnets.toggled.connect(_toggle_magnets)
	align_button.pressed.connect(_align_all)
	tools_bar.get_node("Settings").pressed.connect(func(): settings_dialog.open_for(targets.get_selected_metadata()))
	tools_bar.get_node("Delete").pressed.connect(func(): _remove_widget(targets.get_selected_metadata()))
	$ConfirmNoteRemoval.confirmed.connect(_confirm_note_removal)
	_update_workspace()
	var layout: Dictionary = layout_manager.load_layout()
	if not layout.is_empty():
		_restore_window(layout.window)
	await get_tree().process_frame
	await get_tree().process_frame
	if not layout.is_empty():
		_restore_layout(layout)
	restoring = false


func _apply_theme() -> void:
	theme = ThemeManager.current_theme
	$Background.color = Color(ThemeManager.values.colors.app_background)
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			child.apply_settings(child.widget_settings)


func _add_widget(type_id: String) -> void:
	var entry: Dictionary = REGISTRY.find(type_id)
	if entry.is_empty() or not entry.available or entry.scene == null:
		library.show_message("This widget is not available.")
		return
	var widget_size: Vector2 = entry.default_size.max(entry.min_size)
	var placement := _find_widget_position(widget_size)
	if placement == Vector2.INF:
		library.show_message("Not enough space in the workspace for this widget.")
		return
	_create_widget(entry, next_instance_id, placement, widget_size, {})
	next_instance_id += 1
	library.show_message(" ")
	_update_workspace()
	_save_layout()
	library.hide()


func _create_widget(entry: Dictionary, id: int, placement: Vector2, widget_size: Vector2, settings: Dictionary) -> void:
	var frame := WIDGET_FRAME.instantiate()
	frame.position = placement
	frame.custom_minimum_size = entry.min_size
	frame.size = widget_size
	frame.instance_id = id
	frame.widget_type_id = entry.id
	frame.widget_settings = settings.duplicate(true)
	workspace.add_child(frame)
	frame.grid = grid
	frame.snap_enabled = snap_toggle.button_pressed
	frame.edit_target.connect(_select_frame)
	targets.add_item("%s #%d" % [entry.name, id])
	targets.set_item_metadata(targets.item_count - 1, frame)
	frame.interaction_finished.connect(_save_layout)
	var widget: Control = entry.scene.instantiate()
	frame.get_node("Content").add_child(widget)
	widget.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not frame.widget_settings.has("content") and widget.has_method("initial_content_settings"):
		frame.widget_settings["content"] = widget.initial_content_settings()
	if widget.has_method("initialize_persistent_state"):
		widget.initialize_persistent_state(frame.widget_settings)
	frame.apply_settings(frame.widget_settings)
	frame.set_editing(editing)


func _find_widget_position(widget_size: Vector2) -> Vector2:
	var xs: Array[float] = [grid.GRID_SPACING, 0.0]
	var ys: Array[float] = [grid.GRID_SPACING, 0.0]
	var occupied: Array[Rect2] = []
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			var rect := Rect2(child.position, child.size)
			occupied.append(rect)
			xs.append(rect.end.x + grid.WIDGET_GAP)
			ys.append(rect.end.y + grid.WIDGET_GAP)
	# Prefer 12 px gutters; allow a flush fit when space is tight.
	for rect in occupied:
		xs.append(rect.end.x)
		ys.append(rect.end.y)
	for y in ys:
		for x in xs:
			var candidate := Rect2(Vector2(x, y), widget_size)
			if candidate.end.x > workspace.size.x or candidate.end.y > workspace.size.y:
				continue
			var free := true
			for rect in occupied:
				if candidate.intersects(rect):
					free = false
					break
			if free:
				return candidate.position
	return Vector2.INF


func _remove_widget(frame: Control) -> void:
	if not editing or frame.get_parent() != workspace:
		return
	var widget = frame.content.get_child(0) if frame.content.get_child_count() > 0 else null
	if widget != null and widget.has_method("flush_pending"):
		if not widget.flush_pending():
			return
		if widget.has_method("has_note_content") and widget.has_note_content():
			pending_note_removal = frame
			$ConfirmNoteRemoval.dialog_text = "Remove this widget? The Markdown note will be kept in user://notes/."
			$ConfirmNoteRemoval.popup_centered(Vector2i(420, 160))
			return
	_remove_widget_now(frame)


func _confirm_note_removal() -> void:
	var frame := pending_note_removal
	pending_note_removal = null
	if not is_instance_valid(frame) or frame.get_parent() != workspace or not editing:
		return
	var widget = frame.content.get_child(0)
	if widget.has_method("flush_pending") and not widget.flush_pending():
		return
	_remove_widget_now(frame)


func _remove_widget_now(frame: Control) -> void:
	_select_frame(frame)
	targets.remove_item(targets.selected)
	if targets.item_count > 0:
		targets.select(0)
	workspace.remove_child(frame)
	frame.queue_free()
	_update_workspace()
	_save_layout()


func _widget_count() -> int:
	var count := 0
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			count += 1
	return count


func _update_workspace() -> void:
	var count := _widget_count()
	empty_state.visible = count == 0
	count_label.text = "%d Widget%s" % [count, "" if count == 1 else "s"]
	tools_bar.visible = editing and count > 0


func _select_frame(frame: Control) -> void:
	for i in targets.item_count:
		if targets.get_item_metadata(i) == frame:
			targets.select(i)
			return


func _toggle_magnets(enabled: bool) -> void:
	grid.widget_snapping = enabled
	grid.clear_guides()


func _align_all() -> void:
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			child.align_to_grid()
	grid.clear_guides()
	_save_layout()


func _toggle_editing() -> void:
	editing = not editing
	edit_button.button_pressed = editing
	grid.visible = editing
	edit_tools_scroll.visible = editing
	$MainLayout/TopBar/Margin/Content/Spacer.size_flags_horizontal = 0 if editing else Control.SIZE_EXPAND_FILL
	tools_bar.visible = editing and targets.item_count > 0
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			child.set_editing(editing)
	if not editing:
		_save_layout()


func _set_snap_enabled(enabled: bool) -> void:
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			child.snap_enabled = enabled
	_save_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not is_node_ready():
			return
		for child in workspace.get_children():
			if child.is_in_group("widgets") and child.content.get_child_count() > 0:
				var widget = child.content.get_child(0)
				if widget.has_method("flush_pending") and not widget.flush_pending():
					return
		_save_layout()
		get_tree().quit()


func _save_layout() -> void:
	if restoring or not is_node_ready():
		return
	var widgets: Array = []
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			widgets.append({
				"instance_id": child.instance_id,
				"widget_type": child.widget_type_id,
				"position": _vector_data(child.position),
				"size": _vector_data(child.size),
				"z_order": child.get_index(),
				"settings": child.widget_settings.duplicate(true)
			})
	var window := get_window()
	layout_manager.save_layout({
		"schema_version": LAYOUT_MANAGER.SCHEMA_VERSION,
		"snap_enabled": snap_toggle.button_pressed,
		"window": {"position": _vector_data(window.position), "size": _vector_data(window.size)},
		"widgets": widgets
	})


func _vector_data(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}


func _restore_layout(layout: Dictionary) -> void:
	snap_toggle.button_pressed = layout.snap_enabled
	var items: Array = layout.widgets.duplicate()
	items.sort_custom(func(a, b): return a.z_order < b.z_order)
	for item in items:
		var id := int(item.instance_id)
		next_instance_id = maxi(next_instance_id, id + 1)
		var entry: Dictionary = REGISTRY.find(item.widget_type)
		if entry.is_empty() or not entry.available or entry.scene == null:
			push_warning("Skipping unknown or unavailable widget type: %s" % item.widget_type)
			continue
		var widget_size := Vector2(item.size.x, item.size.y).max(entry.min_size)
		widget_size = widget_size.min(workspace.size.max(entry.min_size))
		var placement := Vector2(item.position.x, item.position.y)
		placement = placement.clamp(Vector2.ZERO, (workspace.size - widget_size).max(Vector2.ZERO))
		_create_widget(entry, id, placement, widget_size, item.settings)
	_update_workspace()


func _restore_window(saved: Dictionary) -> void:
	var wanted_size := Vector2i(int(saved.size.x), int(saved.size.y))
	var wanted_pos := Vector2i(int(saved.position.x), int(saved.position.y))
	var window := get_window()
	var screens := DisplayServer.get_screen_count()
	if screens > 0:
		var area := DisplayServer.screen_get_usable_rect(0)
		var center := wanted_pos + wanted_size / 2
		for screen in range(screens):
			var candidate := DisplayServer.screen_get_usable_rect(screen)
			if candidate.has_point(center):
				area = candidate
				break
		if area.size.x > 0 and area.size.y > 0:
			# Saved positions and sizes describe the client area. Include the
			# native title bar and borders when fitting it to the work area.
			var decoration_offset := window.position - window.get_position_with_decorations()
			var decoration_size := (window.get_size_with_decorations() - window.size).max(Vector2i.ZERO)
			decoration_offset = decoration_offset.clamp(Vector2i.ZERO, decoration_size)
			var available := (area.size - decoration_size).max(Vector2i.ONE)
			wanted_size = wanted_size.clamp(Vector2i(400, 300).min(available), available)
			var min_position := area.position + decoration_offset
			var max_position := area.end - wanted_size - decoration_size + decoration_offset
			wanted_pos = wanted_pos.clamp(min_position, max_position)
	window.size = wanted_size
	window.position = wanted_pos
