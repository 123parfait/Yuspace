extends PanelContainer

const Date = preload("res://core/CalendarDate.gd")
var habit_id := ""
var persistent_settings: Dictionary
var options := {}
var today := ""
var pending_date := ""
@onready var title_label: Label = $Margin/Content/Title
@onready var stats: Label = $Margin/Content/Stats
@onready var heatmap = $Margin/Content/HeatScroll/Heatmap
@onready var heat_scroll: ScrollContainer = $Margin/Content/HeatScroll
@onready var check_button: Button = $Margin/Content/Check
@onready var error_button: Button = $Margin/Content/Error
@onready var confirm: ConfirmationDialog = $ConfirmCheckin

func _ready() -> void:
	options = default_content_settings()
	check_button.pressed.connect(_toggle_today)
	heatmap.date_selected.connect(_select_date)
	confirm.confirmed.connect(_confirm_date)
	error_button.pressed.connect(_retry)
	HabitStore.changed.connect(_changed)
	$Timer.timeout.connect(_check_date)
	resized.connect(_refresh)
	today = Time.get_date_string_from_system()
	_refresh()

func initialize_persistent_state(settings: Dictionary) -> void:
	persistent_settings = settings
	if not settings.has("habit_id"):
		settings["habit_id"] = HabitStore.create("New habit", Time.get_date_string_from_system())
	habit_id = str(settings.get("habit_id", ""))
	_refresh()

func default_content_settings() -> Dictionary:
	var habit: Dictionary = HabitStore.get_habit(habit_id)
	return {"title": habit.get("title", "New habit"), "start_date": habit.get("start_date", Time.get_date_string_from_system()), "show_title": true, "show_current": true, "show_best": true, "show_total": true, "show_rate": true, "range": "auto"}

func initial_content_settings() -> Dictionary:
	return persisted_content_settings(default_content_settings())

func persisted_content_settings(content: Dictionary) -> Dictionary:
	var result := content.duplicate(true)
	result.erase("title")
	result.erase("start_date")
	return result

func content_settings_fields() -> Array:
	return [{"key": "title", "label": "Habit title", "type": "text"}, {"key": "start_date", "label": "Start date", "type": "date"}, {"key": "show_title", "label": "Show title", "type": "bool"}, {"key": "show_current", "label": "Show current streak", "type": "bool"}, {"key": "show_best", "label": "Show best streak", "type": "bool"}, {"key": "show_total", "label": "Show total check-ins", "type": "bool"}, {"key": "show_rate", "label": "Show completion rate", "type": "bool"}, {"key": "range", "label": "Heatmap range", "type": "choice", "choices": {"Auto": "auto", "4 weeks": "28", "12 weeks": "84", "365 days": "365"}}]

func validate_content_settings(settings: Dictionary) -> String:
	var start := str(settings.get("start_date", ""))
	if str(settings.get("title", "")).strip_edges().is_empty(): return "Enter a habit title."
	if not Date.is_valid(start): return "Enter a valid start date."
	var habit := HabitStore.get_habit(habit_id)
	for date in habit.get("checkins", []):
		if date < start: return "Start date cannot be after existing check-ins."
	return ""

func commit_content_settings(settings: Dictionary) -> String:
	if not HabitStore.update_details(habit_id, settings.title, settings.start_date):
		return "Habit data is unavailable. Retry or repair habits.json."
	return ""

func apply_content_settings(settings: Dictionary) -> void:
	var merged := default_content_settings()
	merged.merge(settings, true)
	if not validate_content_settings(merged).is_empty(): return
	options = merged
	if is_node_ready(): _refresh()

func _retry() -> void:
	HabitStore.retry()
	if habit_id.is_empty() and not HabitStore.load_blocked:
		habit_id = HabitStore.create("New habit", Time.get_date_string_from_system())
		persistent_settings["habit_id"] = habit_id
		var frame = get_parent().get_parent()
		if frame.has_signal("interaction_finished"): frame.interaction_finished.emit()
	_refresh()


func _changed(id: String) -> void:
	if id.is_empty() or id == habit_id: _refresh.call_deferred()

func _check_date() -> void:
	var date := Time.get_date_string_from_system()
	if date != today:
		today = date
		_refresh()

func _refresh() -> void:
	if not is_node_ready(): return
	var habit := HabitStore.get_habit(habit_id)
	var unavailable := habit.is_empty() or HabitStore.load_blocked
	error_button.visible = unavailable or not HabitStore.error.is_empty()
	error_button.text = "Habits unavailable · Retry" if unavailable else "Save failed · Retry"
	error_button.tooltip_text = HabitStore.error if not HabitStore.error.is_empty() else "Habit data is missing; original data was preserved."
	check_button.disabled = unavailable or (not habit.is_empty() and today < habit.start_date)
	check_button.tooltip_text = "Available from " + str(habit.get("start_date", "")) if check_button.disabled and not unavailable else ""
	if unavailable: return
	today = Time.get_date_string_from_system() if today.is_empty() else today
	var preview := habit.duplicate(true)
	preview.start_date = options.get("start_date", habit.start_date)
	var info := HabitStore.statistics(preview, today)
	title_label.text = str(options.get("title", habit.title))
	title_label.tooltip_text = title_label.text
	title_label.visible = options.get("show_title", true)
	var parts := []
	if options.get("show_current", true): parts.append("%d day streak" % info.current)
	if size.y >= 245 and options.get("show_best", true): parts.append("Best %d" % info.best)
	if size.y >= 245 and options.get("show_total", true): parts.append("%d check-ins" % info.total)
	if size.y >= 330 and options.get("show_rate", true): parts.append("%d%%" % roundi(info.rate * 100))
	stats.text = " · ".join(parts)
	stats.tooltip_text = "Current streak: %d · Best: %d · Total: %d · Completion: %d%%" % [info.current, info.best, info.total, roundi(info.rate * 100)]
	check_button.text = "Undo today" if habit.checkins.has(today) else "Check in today"
	var range_value := str(options.get("range", "auto"))
	var range_days := int(range_value) if range_value != "auto" else (365 if size.x >= 640 and size.y >= 300 else (84 if size.x >= 340 and size.y >= 245 else 28))
	heatmap.configure(today, preview.start_date, habit.checkins, range_days)
	if heat_scroll.size.x < heatmap.custom_minimum_size.x: heat_scroll.set_h_scroll.call_deferred(int(heatmap.custom_minimum_size.x))

func _toggle_today() -> void:
	var habit := HabitStore.get_habit(habit_id)
	if not habit.is_empty(): HabitStore.set_checked(habit_id, today, not habit.checkins.has(today))

func _select_date(date: String) -> void:
	pending_date = ""
	var habit := HabitStore.get_habit(habit_id)
	if habit.is_empty(): return
	if date < habit.start_date or date > today:
		confirm.dialog_text = "%s is outside this habit's available dates." % date
		confirm.get_ok_button().hide()
	else:
		pending_date = date
		confirm.dialog_text = "%s · %s\nChange this check-in?" % [date, "Completed" if habit.checkins.has(date) else "Not completed"]
		confirm.get_ok_button().text = "Undo check-in" if habit.checkins.has(date) else "Check in"
		confirm.get_ok_button().show()
	confirm.popup_centered(Vector2i(350, 160))

func _confirm_date() -> void:
	var habit := HabitStore.get_habit(habit_id)
	if not pending_date.is_empty() and not habit.is_empty(): HabitStore.set_checked(habit_id, pending_date, not habit.checkins.has(pending_date))
	pending_date = ""

func flush_pending() -> bool:
	return HabitStore.flush_pending()

func removal_message() -> String:
	return "Remove this widget? Its habit and check-ins remain in user://habits.json."

func set_layout_editing(enabled: bool) -> void:
	if enabled and get_viewport().gui_get_focus_owner() != null and is_ancestor_of(get_viewport().gui_get_focus_owner()): get_viewport().gui_get_focus_owner().release_focus()

func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, background: Color) -> void:
	title_label.add_theme_color_override("font_color", primary)
	stats.add_theme_color_override("font_color", secondary)
	heatmap.primary = primary
	heatmap.secondary = secondary
	heatmap.accent = accent
	heatmap.background = background
	heatmap.queue_redraw()
