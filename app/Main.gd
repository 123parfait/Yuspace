extends Control

const REGISTRY = preload("res://core/WidgetRegistry.gd")
const WIDGET_FRAME = preload("res://widgets/base/WidgetFrame.tscn")
const LAYOUT_MANAGER = preload("res://core/LayoutManager.gd")
const DATA_RESOURCES = preload("res://core/DataResources.gd")
const NOTE_STORE = preload("res://core/NoteStore.gd")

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
@onready var workspace_selector: OptionButton = $MainLayout/TopBar/Margin/Content/WorkspaceSelector


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().title = "YUSPACE"
	ThemeManager.theme_changed.connect(_apply_theme)
	_apply_theme()
	add_button.pressed.connect(library.open_library)
	$MainLayout/TopBar/Margin/Content/SettingsButton.pressed.connect($GlobalSettings.open_settings)
	$GlobalSettings.data_library_requested.connect(func(): $DataLibrary.open_for(self))
	$GlobalSettings.backup_requested.connect(func(): $BackupDialog.open_for(self))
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
	workspace_selector.item_selected.connect(_workspace_selected)
	_update_workspace()
	var layout: Dictionary = layout_manager.load_layout()
	if not layout.is_empty():
		_restore_window(layout.window)
	await get_tree().process_frame
	await get_tree().process_frame
	if not layout.is_empty():
		_restore_layout(layout)
	restoring = false
	_refresh_workspace_selector()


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


func _create_widget(entry: Dictionary, id: int, placement: Vector2, widget_size: Vector2, settings: Dictionary) -> Control:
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
	return frame


func _resource_key(kind: String) -> String:
	return {"notes": "note_id", "tasks": "list_id", "habits": "habit_id", "shortcuts": "group_id"}.get(kind, "")


func resource_in_use(kind: String, id: String) -> bool:
	var key := _resource_key(kind)
	if key.is_empty(): return false
	for child in workspace.get_children():
		if child.is_in_group("widgets") and str(child.widget_settings.get(key, "")) == id: return true
	for item in layout_manager.workspaces:
		if item.id == layout_manager.active_id: continue
		for widget in item.layout.get("widgets", []):
			if str(widget.settings.get(key, "")) == id: return true
	return false


func resource_title(kind: String, id: String) -> String:
	var key := _resource_key(kind)
	for child in workspace.get_children():
		if child.is_in_group("widgets") and str(child.widget_settings.get(key, "")) == id:
			var content = child.widget_settings.get("content", {})
			if content is Dictionary: return str(content.get("title", ""))
	for item in layout_manager.workspaces:
		if item.id == layout_manager.active_id: continue
		for widget in item.layout.get("widgets", []):
			if str(widget.settings.get(key, "")) == id:
				var content = widget.settings.get("content", {})
				if content is Dictionary: return str(content.get("title", ""))
	return ""

func _refresh_workspace_selector() -> void:
	workspace_selector.clear()
	var selected := 0
	for item in layout_manager.workspaces:
		workspace_selector.add_item(item.name)
		workspace_selector.set_item_metadata(workspace_selector.item_count - 1, item.id)
		if item.id == layout_manager.active_id: selected = workspace_selector.item_count - 1
	workspace_selector.add_separator()
	workspace_selector.add_item("Manage Workspaces…")
	workspace_selector.select(selected)

func _workspace_selected(index: int) -> void:
	var id = workspace_selector.get_item_metadata(index)
	if id == null:
		_refresh_workspace_selector()
		$WorkspaceManager.open_for(self)
		return
	var problem := switch_workspace(str(id))
	_refresh_workspace_selector()
	if not problem.is_empty():
		$WorkspaceManager.open_for(self)
		$WorkspaceManager.message.text = problem

func _flush_workspace() -> bool:
	for frame in workspace.get_children():
		if frame.is_in_group("widgets") and frame.content.get_child_count() > 0:
			var widget = frame.content.get_child(0)
			if widget.get("load_failed") == true: return false
			if widget.has_method("flush_pending") and not widget.flush_pending(): return false
	for store in [TaskStore, HabitStore, ShortcutStore]:
		if not store.flush_pending(): return false
	return _save_layout()

func _workspace_name(value: String) -> String:
	return value.strip_edges()

func create_workspace(value: String) -> Dictionary:
	var name := _workspace_name(value)
	if name.is_empty() or name.length() > 80: return {"error": "Enter a workspace name (up to 80 characters)."}
	if layout_manager.workspaces.size() >= 100: return {"error": "Workspace limit reached."}
	if not _flush_workspace(): return {"error": "Could not save current data; workspace was not created."}
	var items: Array = layout_manager.workspaces.duplicate(true)
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	for item in items:
		if item.id == id: return {"error": "Could not allocate a unique workspace ID."}
	var layout: Dictionary = items.filter(func(item): return item.id == layout_manager.active_id)[0].layout.duplicate(true)
	layout.widgets = []
	items.append({"id": id, "name": name, "layout": layout})
	if not layout_manager.commit_workspaces(items, layout_manager.active_id): return {"error": "Could not save the new workspace."}
	_refresh_workspace_selector()
	return {"id": id}

func rename_workspace(id: String, value: String) -> String:
	var name := _workspace_name(value)
	if name.is_empty() or name.length() > 80: return "Enter a workspace name (up to 80 characters)."
	if not _flush_workspace(): return "Could not save current data."
	var items: Array = layout_manager.workspaces.duplicate(true)
	var found := false
	for item in items:
		if item.id == id: item.name = name; found = true
	if not found or not layout_manager.commit_workspaces(items, layout_manager.active_id): return "Could not rename the workspace."
	_refresh_workspace_selector()
	return ""

func _validate_workspace_target(layout: Dictionary) -> String:
	if not layout_manager._valid_layout(layout): return "Workspace layout is invalid."
	for item in layout.widgets:
		var entry: Dictionary = REGISTRY.find(item.widget_type)
		if entry.is_empty() or not entry.available or entry.scene == null: return "A widget type is unavailable."
		var key: String = {"quick_notes":"note_id", "smart_notes":"note_id", "tasks":"list_id", "habit_tracker":"habit_id", "quick_links":"group_id"}.get(item.widget_type, "")
		if not key.is_empty():
			var id = item.settings.get(key)
			if not id is String or not NOTE_STORE.valid_id(id): return "A widget resource ID is invalid."
			if key == "note_id" and NOTE_STORE.read(id).has("error"): return "A linked note cannot be read."
			if key == "habit_id" and HabitStore.get_habit(id).is_empty(): return "A linked habit cannot be read."
	return ""

func switch_workspace(id: String) -> String:
	if restoring: return "Workspace is still loading."
	if id == layout_manager.active_id: return ""
	var next := {}
	for item in layout_manager.workspaces:
		if item.id == id: next = item.layout
	if next.is_empty(): return "Workspace was not found."
	var problem := _validate_workspace_target(next)
	if not problem.is_empty(): return problem
	if not _flush_workspace(): return "Could not save current data; switching was canceled."
	if editing: _toggle_editing(false)
	var previous_snap := snap_toggle.button_pressed
	var previous := []
	for frame in workspace.get_children():
		if frame.is_in_group("widgets"):
			previous.append(frame)
			workspace.remove_child(frame)
	targets.clear()
	var previous_next := next_instance_id
	next_instance_id = 1
	restoring = true
	_restore_layout(next)
	var failed := false
	for frame in workspace.get_children():
		if frame.is_in_group("widgets") and frame.content.get_child_count() > 0 and frame.content.get_child(0).get("load_failed") == true: failed = true
	if not failed: failed = not layout_manager.commit_workspaces(layout_manager.workspaces, id)
	if failed:
		for frame in workspace.get_children():
			if frame.is_in_group("widgets"): workspace.remove_child(frame); frame.queue_free()
		for frame in previous:
			workspace.add_child(frame)
			frame.snap_enabled = previous_snap
			var entry: Dictionary = REGISTRY.find(frame.widget_type_id)
			targets.add_item("%s #%d" % [entry.name, frame.instance_id])
			targets.set_item_metadata(targets.item_count - 1, frame)
		next_instance_id = previous_next
		snap_toggle.set_pressed_no_signal(previous_snap)
	else:
		for frame in previous: frame.queue_free()
	restoring = false
	_update_workspace()
	_refresh_workspace_selector()
	return "Could not load or save the selected workspace." if failed else ""

func delete_workspace(id: String) -> String:
	if layout_manager.workspaces.size() <= 1: return "The last workspace cannot be deleted."
	if id == layout_manager.active_id:
		for item in layout_manager.workspaces:
			if item.id != id:
				var error := switch_workspace(item.id)
				if not error.is_empty(): return error
				break
	if not _flush_workspace(): return "Could not save current data."
	var items: Array = layout_manager.workspaces.duplicate(true)
	var remaining := items.filter(func(item): return item.id != id)
	if remaining.size() == items.size() or not layout_manager.commit_workspaces(remaining, layout_manager.active_id): return "Could not delete the workspace."
	_refresh_workspace_selector()
	return ""


func restore_resource(kind: String, id: String, note_type: String, title: String) -> String:
	if restoring or layout_manager.save_blocked: return "The layout is unavailable; the resource was not restored."
	if resource_in_use(kind, id): return "This resource is already in use."
	var resource := {}
	for item in DATA_RESOURCES.collect(self).items:
		if item.kind == kind and item.id == id: resource = item; break
	if resource.is_empty() or not resource.error.is_empty(): return "The resource is unavailable or cannot be read."
	var widget_type: String = {"notes": note_type, "tasks": "tasks", "habits": "habit_tracker", "shortcuts": "quick_links"}.get(kind, "")
	if kind == "notes" and widget_type not in ["quick_notes", "smart_notes"]: return "Select a note widget type."
	var entry: Dictionary = REGISTRY.find(widget_type)
	if entry.is_empty() or not entry.available: return "This widget is unavailable."
	var widget_size: Vector2 = entry.default_size.max(entry.min_size)
	var placement := _find_widget_position(widget_size)
	if placement == Vector2.INF: return "Not enough space in the workspace."
	var settings := {_resource_key(kind): id}
	if kind != "habits" and not title.strip_edges().is_empty(): settings["content"] = {"title": title.strip_edges()}
	var frame := _create_widget(entry, next_instance_id, placement, widget_size, settings)
	var widget = frame.content.get_child(0)
	var failed: bool = kind == "notes" and widget.load_failed
	if not failed: failed = not _save_layout()
	if failed:
		for i in targets.item_count:
			if targets.get_item_metadata(i) == frame:
				targets.remove_item(i)
				break
		workspace.remove_child(frame)
		frame.queue_free()
		_update_workspace()
		return "Could not read the resource or save the layout; no widget was restored."
	next_instance_id += 1
	_update_workspace()
	return ""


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
		var message := ""
		if widget.has_method("removal_message"):
			message = widget.removal_message()
		elif widget.has_method("has_note_content") and widget.has_note_content():
			message = "Remove this widget? The Markdown note will be kept in user://notes/."
		if frame.widget_type_id in ["quick_notes", "smart_notes", "tasks", "habit_tracker", "quick_links"]:
			if message.is_empty(): message = "Remove this widget?"
			message += "\nYour data will be kept. You can restore it from Data Library."
		if not message.is_empty():
			pending_note_removal = frame
			$ConfirmNoteRemoval.title = "Remove widget?"
			$ConfirmNoteRemoval.dialog_text = message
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


func _toggle_editing(save_after := true) -> void:
	editing = not editing
	edit_button.button_pressed = editing
	workspace_selector.visible = not editing
	grid.visible = editing
	edit_tools_scroll.visible = editing
	$MainLayout/TopBar/Margin/Content/Spacer.size_flags_horizontal = 0 if editing else Control.SIZE_EXPAND_FILL
	tools_bar.visible = editing and targets.item_count > 0
	for child in workspace.get_children():
		if child.is_in_group("widgets"):
			child.set_editing(editing)
	if not editing and save_after:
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


func _save_layout() -> bool:
	if restoring or not is_node_ready():
		return false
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
	return layout_manager.save_layout({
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
			layout_manager.save_blocked = true
			push_warning("Skipping unknown or unavailable widget type; layout saving is blocked to preserve it: %s" % item.widget_type)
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
