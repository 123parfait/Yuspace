extends PanelContainer

const TaskVisuals = preload("res://widgets/tasks/TaskVisuals.gd")

var list_id := ""
var options := {}
var filter := "all"
var sort_mode := "default"
var today := ""
var pending_delete := ""
var editing_id := ""
var primary := Color.WHITE
var secondary := Color.WHITE
var accent := Color.WHITE
var background := Color.BLACK
@onready var title_label: Label = $Margin/Content/Header/Title
@onready var count_label: Label = $Margin/Content/Header/Count
@onready var progress: ProgressBar = $Margin/Content/Progress
@onready var filters: HBoxContainer = $Margin/Content/Filters
@onready var rows: VBoxContainer = $Margin/Content/Scroll/Rows
@onready var input: LineEdit = $Margin/Content/AddRow/Input
@onready var error_button: Button = $Margin/Content/Error
@onready var confirm: ConfirmationDialog = $ConfirmTaskDelete
@onready var task_editor = $TaskEditor
@onready var menu: MenuButton = $Margin/Content/Filters/More


func _ready() -> void:
	options = default_content_settings()
	var group := ButtonGroup.new()
	for button in [filters.get_node("All"), filters.get_node("Active"), filters.get_node("Completed")]:
		button.button_group = group
		button.pressed.connect(_set_filter.bind(button.name.to_lower()))
	filters.get_node("All").button_pressed = true
	var popup := menu.get_popup()
	popup.add_radio_check_item("Today", 0)
	popup.add_radio_check_item("Overdue", 1)
	popup.add_separator("Sort")
	popup.add_radio_check_item("Default order", 10)
	popup.add_radio_check_item("Due date", 11)
	popup.add_radio_check_item("Priority", 12)
	popup.id_pressed.connect(_menu_selected)
	today = Time.get_date_string_from_system()
	$DateTimer.timeout.connect(_check_today)
	input.text_submitted.connect(func(_text): _add())
	$Margin/Content/AddRow/Add.pressed.connect(_add)
	error_button.pressed.connect(TaskStore.retry)
	confirm.confirmed.connect(_confirm_delete)
	TaskStore.changed.connect(_store_changed)
	resized.connect(_fit)
	_fit()


func initialize_persistent_state(settings: Dictionary) -> void:
	if not settings.has("list_id"):
		settings["list_id"] = TaskStore.new_id()
	list_id = str(settings.get("list_id", ""))
	if TaskStore.valid_id(list_id): TaskStore.allocated_ids[list_id] = true
	_refresh()


func default_content_settings() -> Dictionary:
	return {"title": "Tasks", "show_title": true, "show_progress": true, "show_filters": true, "show_completed": true}


func initial_content_settings() -> Dictionary:
	return default_content_settings()


func content_settings_fields() -> Array:
	return [
		{"key": "title", "label": "List title", "type": "text"},
		{"key": "show_title", "label": "Show title", "type": "bool"},
		{"key": "show_progress", "label": "Show progress", "type": "bool"},
		{"key": "show_filters", "label": "Show filters", "type": "bool"},
		{"key": "show_completed", "label": "Show completed in All", "type": "bool"}
	]


func apply_content_settings(settings: Dictionary) -> void:
	options = default_content_settings()
	options.merge(settings, true)
	if not options.show_filters:
		filter = "all"
		if is_node_ready():
			filters.get_node("All").button_pressed = true
			_update_menu()
	if is_node_ready(): _refresh()


func _fit() -> void:
	if not is_node_ready(): return
	progress.visible = bool(options.get("show_progress", true)) and size.y >= 240


func _store_changed(id: String) -> void:
	_update_error()
	if id.is_empty() or id == list_id:
		_refresh.call_deferred()


func _update_error() -> void:
	var message: String = TaskStore.error if TaskStore.valid_id(list_id) else "Invalid task list ID; original data preserved."
	error_button.visible = not message.is_empty()
	error_button.text = "Invalid list ID" if not TaskStore.valid_id(list_id) else ("Tasks unavailable · Retry" if TaskStore.load_blocked else "Save failed · Retry")
	error_button.tooltip_text = message
	input.editable = TaskStore.valid_id(list_id) and not TaskStore.load_blocked


func _refresh() -> void:
	if not is_node_ready(): return
	_update_error()
	title_label.text = str(options.get("title", "Tasks"))
	title_label.tooltip_text = title_label.text
	title_label.visible = bool(options.get("show_title", true))
	filters.visible = bool(options.get("show_filters", true))
	var tasks: Array = TaskStore.for_list(list_id)
	var done := 0
	for task in tasks:
		if task.completed: done += 1
	progress.value = 100.0 * done / tasks.size() if not tasks.is_empty() else 0.0
	count_label.text = "%d / %d · %d%%" % [done, tasks.size(), roundi(progress.value)]
	progress.tooltip_text = "%d%% complete" % roundi(progress.value)
	_fit()
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	var shown := 0
	tasks.sort_custom(_compare_tasks)
	for task in tasks:
		if filter == "today" and (task.completed or task.due_date != today): continue
		if filter == "overdue" and (task.completed or task.due_date.is_empty() or task.due_date >= today): continue
		if filter == "active" and task.completed: continue
		if filter == "completed" and not task.completed: continue
		if filter == "all" and task.completed and not options.get("show_completed", true): continue
		_add_row(task)
		shown += 1
	if shown == 0:
		var empty := Label.new()
		empty.text = "No tasks yet" if tasks.is_empty() else "No matching tasks"
		empty.add_theme_color_override("font_color", secondary)
		rows.add_child(empty)


func _set_filter(value: String) -> void:
	filter = value
	_update_menu()
	_refresh()


func _menu_selected(id: int) -> void:
	if id == 0 or id == 1:
		filter = "today" if id == 0 else "overdue"
		for node in ["All", "Active", "Completed"]:
			filters.get_node(node).set_pressed_no_signal(false)
	elif id >= 10 and id <= 12:
		sort_mode = ["default", "due", "priority"][id - 10]
	_update_menu()
	_refresh()


func _update_menu() -> void:
	var popup := menu.get_popup()
	for pair in [[0, filter == "today"], [1, filter == "overdue"], [10, sort_mode == "default"], [11, sort_mode == "due"], [12, sort_mode == "priority"]]:
		popup.set_item_checked(popup.get_item_index(pair[0]), pair[1])
	menu.text = "Today" if filter == "today" else ("Late" if filter == "overdue" else "?")
	menu.tooltip_text = "Filter: %s ? Sort: %s" % [filter.capitalize(), sort_mode.capitalize()]


func _compare_tasks(a: Dictionary, b: Dictionary) -> bool:
	if sort_mode == "due" and a.due_date != b.due_date:
		if a.due_date.is_empty(): return false
		if b.due_date.is_empty(): return true
		return a.due_date < b.due_date
	if sort_mode == "priority":
		var ranks := {"high": 0, "medium": 1, "low": 2, "none": 3}
		if ranks[a.priority] != ranks[b.priority]: return ranks[a.priority] < ranks[b.priority]
	if a.sort_order != b.sort_order: return a.sort_order < b.sort_order
	return a.id < b.id


func _check_today(value: String = "") -> void:
	var current := Time.get_date_string_from_system() if value.is_empty() else value
	if current != today:
		today = current
		if editing_id.is_empty(): _refresh()



func _add() -> void:
	if TaskStore.add(list_id, input.text):
		input.clear()
		input.grab_focus.call_deferred()


func _add_row(task: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.name = task.id
	rows.add_child(row)
	var check := CheckBox.new()
	check.name = "Complete"
	check.button_pressed = task.completed
	check.tooltip_text = "Mark active" if task.completed else "Mark completed"
	check.toggled.connect(func(value): TaskStore.update(list_id, task.id, task.title, value))
	row.add_child(check)
	var details := VBoxContainer.new()
	details.name = "Details"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 0)
	row.add_child(details)
	var label := Button.new()
	label.name = "Title"
	label.text = task.title
	label.tooltip_text = "Edit task title"
	label.flat = true
	label.alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		label.add_theme_color_override(key, secondary if task.completed else primary)
	if task.completed:
		label.draw.connect(func():
			var font := label.get_theme_font("font")
			var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			label.draw_line(Vector2(6, label.size.y / 2), Vector2(minf(label.size.x - 4, width + 6), label.size.y / 2), secondary, 1.0))
	details.add_child(label)
	var meta := HBoxContainer.new()
	meta.name = "Meta"
	meta.add_theme_constant_override("separation", 8)
	details.add_child(meta)
	if not task.due_date.is_empty():
		var due_label := Label.new()
		due_label.name = "Due"
		var overdue: bool = not task.completed and task.due_date < today
		due_label.text = "Overdue" if overdue else ("Today" if task.due_date == today else task.due_date)
		due_label.tooltip_text = "Due " + task.due_date
		due_label.add_theme_font_size_override("font_size", 11)
		due_label.add_theme_color_override("font_color", TaskVisuals.semantic_color("overdue", background) if overdue else secondary)
		meta.add_child(due_label)
	if task.priority != "none":
		var priority_label := Label.new()
		priority_label.name = "Priority"
		priority_label.text = "? " + task.priority.capitalize()
		priority_label.tooltip_text = task.priority.capitalize() + " priority"
		priority_label.add_theme_font_size_override("font_size", 11)
		priority_label.add_theme_color_override("font_color", TaskVisuals.semantic_color(task.priority, background))
		meta.add_child(priority_label)
	meta.visible = meta.get_child_count() > 0
	var edit := LineEdit.new()
	edit.name = "Edit"
	edit.visible = false
	edit.text = task.title
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_submitted.connect(func(_value): _finish_edit(edit, task))
	edit.focus_exited.connect(func(): _finish_edit(edit, task))
	row.add_child(edit)
	label.pressed.connect(func():
		editing_id = task.id
		details.hide()
		edit.show()
		edit.grab_focus()
		edit.select_all())
	var more := Button.new()
	more.name = "More"
	more.text = "?"
	more.tooltip_text = "Edit task details"
	more.pressed.connect(func(): task_editor.open_for(list_id, task))
	row.add_child(more)
	var remove := Button.new()
	remove.name = "Delete"
	remove.text = "×"
	remove.tooltip_text = "Delete task"
	remove.pressed.connect(_request_delete.bind(task))
	row.add_child(remove)


func _finish_edit(edit: LineEdit, task: Dictionary) -> void:
	if editing_id != task.id: return
	editing_id = ""
	if edit.text.strip_edges().is_empty():
		_refresh.call_deferred()
		return
	if edit.text.strip_edges() != task.title:
		TaskStore.update(list_id, task.id, edit.text, task.completed)
	else:
		_refresh.call_deferred()


func _request_delete(task: Dictionary) -> void:
	pending_delete = task.id
	confirm.dialog_text = "Delete task “%s”?" % task.title
	confirm.popup_centered(Vector2i(360, 150))


func _confirm_delete() -> void:
	var id := pending_delete
	pending_delete = ""
	if not id.is_empty(): TaskStore.remove(list_id, id)


func flush_pending() -> bool:
	if not editing_id.is_empty():
		var row := rows.get_node_or_null(editing_id)
		if row:
			for task in TaskStore.for_list(list_id):
				if task.id == editing_id:
					_finish_edit(row.get_node("Edit"), task)
					break
	return TaskStore.flush_pending()


func removal_message() -> String:
	if TaskStore.load_blocked:
		return "The tasks file is unavailable. Removing this widget keeps user://tasks.json, but its list cannot be reattached here."
	return "Remove this widget? Its tasks will be kept in user://tasks.json." if not TaskStore.for_list(list_id).is_empty() else ""


func set_layout_editing(enabled: bool) -> void:
	if enabled and get_viewport().gui_get_focus_owner() != null and is_ancestor_of(get_viewport().gui_get_focus_owner()):
		get_viewport().gui_get_focus_owner().release_focus()


func apply_widget_appearance(text: Color, muted: Color, highlight: Color, bg: Color) -> void:
	primary = text
	secondary = muted
	accent = highlight
	background = bg
	title_label.add_theme_color_override("font_color", primary)
	count_label.add_theme_color_override("font_color", secondary)
	for pair in [["background", primary.lerp(background, 0.7)], ["fill", accent]]:
		var style := StyleBoxFlat.new()
		style.bg_color = pair[1]
		style.set_corner_radius_all(3)
		progress.add_theme_stylebox_override(pair[0], style)
	_refresh()
