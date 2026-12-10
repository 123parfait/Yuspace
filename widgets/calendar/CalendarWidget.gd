extends PanelContainer



const CalendarDate = preload("res://core/CalendarDate.gd")
const MONTHS := CalendarDate.MONTHS
var dim_color := Color.WHITE
var text_color := Color.WHITE
var accent_color := Color.WHITE

var displayed_year: int
var displayed_month: int
var last_today: int
var selected_day: int
var first_cell_day: int
var empty_style := StyleBoxEmpty.new()
var today_style := StyleBoxFlat.new()

@onready var month_label: Label = $Margin/Content/Header/MonthLabel
@onready var days: GridContainer = $Margin/Content/Days
@onready var agenda: VBoxContainer = $Margin/Content/SelectedDayAgenda
@onready var rows: VBoxContainer = agenda.get_node("Scroll/Events")


func _ready() -> void:
	today_style.bg_color = Color(0.35, 0.53, 0.67, 1)
	today_style.set_corner_radius_all(6)
	$Margin/Content/Header/Previous.pressed.connect(_change_month.bind(-1))
	$Margin/Content/Header/Next.pressed.connect(_change_month.bind(1))
	$Margin/Content/Header/Today.pressed.connect(_go_to_today)
	$Timer.timeout.connect(_check_today)
	for cell in days.get_children():
		cell.pressed.connect(_select_cell.bind(cell.get_index()))
	agenda.get_node("Heading/AddEvent").pressed.connect(func(): $EventEditor.open_for(selected_day))
	$EventDetails.edit_requested.connect($EventEditor.open_existing)
	CalendarEvents.events_changed.connect(_render_calendar)
	resized.connect(_fit_agenda)
	_fit_agenda()
	_go_to_today()


func _fit_agenda() -> void:
	agenda.visible = size.y >= 352


func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, background: Color) -> void:
	text_color = primary
	dim_color = secondary
	accent_color = accent
	today_style.bg_color = background.lerp(accent, 0.3)
	for label in $Margin/Content/Weekdays.get_children():
		label.add_theme_color_override("font_color", secondary)
	if displayed_year > 0:
		_render_calendar()


func _select_cell(index: int) -> void:
	selected_day = first_cell_day + index * CalendarEvents.DAY
	var date := Time.get_date_dict_from_unix_time(selected_day)
	displayed_year = date.year
	displayed_month = date.month
	_render_calendar()


func _change_month(delta: int) -> void:
	var month_index := displayed_year * 12 + displayed_month - 1 + delta
	if month_index < 12 or month_index >= 10000 * 12:
		return
	displayed_year = month_index / 12
	displayed_month = month_index % 12 + 1
	_render_calendar()


func _go_to_today() -> void:
	var now := Time.get_date_dict_from_system()
	displayed_year = now.year
	displayed_month = now.month
	last_today = Time.get_unix_time_from_datetime_dict(now)
	selected_day = last_today
	_render_calendar()


func _check_today() -> void:
	var now := Time.get_date_dict_from_system()
	var today := Time.get_unix_time_from_datetime_dict(now)
	if today != last_today:
		last_today = today
		_render_calendar()


func _render_calendar() -> void:
	month_label.text = "%s %d" % [MONTHS[displayed_month - 1], displayed_year]
	first_cell_day = CalendarDate.first_grid_day(displayed_year, displayed_month)
	for i in range(42):
		var day := first_cell_day + i * CalendarEvents.DAY
		var date := Time.get_date_dict_from_unix_time(day)
		var cell: Button = days.get_child(i)
		cell.text = str(date.day)
		var ink := text_color if date.month == displayed_month else dim_color
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			cell.add_theme_color_override(key, ink)
		for state in ["normal", "hover", "pressed"]:
			cell.add_theme_stylebox_override(state, today_style if day == last_today else empty_style)
		cell.get_node("Selection").visible = day == selected_day
		var selection := cell.get_node("Selection") as Panel
		var border := selection.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		border.border_color = accent_color
		selection.add_theme_stylebox_override("panel", border)
		cell.get_node("Dot").visible = not CalendarEvents.events_for_day(day).is_empty()
	_render_agenda()


func _render_agenda() -> void:
	var date := Time.get_date_dict_from_unix_time(selected_day)
	var events := CalendarEvents.events_for_day(selected_day)
	agenda.get_node("Heading/Date").text = "%s %d, %d" % [MONTHS[date.month - 1], date.day, date.year]
	agenda.get_node("Heading/Count").text = "%d event%s" % [events.size(), "" if events.size() == 1 else "s"]
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	agenda.get_node("Scroll").scroll_vertical = 0
	if events.is_empty():
		var empty := Label.new()
		empty.text = "No events scheduled" if CalendarEvents.load_error.is_empty() else "Local events unavailable"
		rows.add_child(empty)
	for event in events:
		var item := PanelContainer.new()
		item.add_theme_stylebox_override("panel", empty_style)
		rows.add_child(item)
		var button := Button.new()
		button.flat = true
		button.tooltip_text = event.title
		button.pressed.connect($EventDetails.open_for.bind(event.id))
		item.add_child(button)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(row)
		var marker := ColorRect.new()
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.custom_minimum_size.x = 4
		marker.color = Color(event.color)
		row.add_child(marker)
		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text = event.title
		row.add_child(title)
		var times := Label.new()
		times.theme_type_variation = &"MutedLabel"
		if event.all_day:
			times.text = "All day"
		else:
			times.text = "%s – %s" % [event.start_datetime.substr(11, 5), event.end_datetime.substr(11, 5)]
			if event.start_datetime.left(10) != event.end_datetime.left(10):
				times.text += "\nMulti-day"
		row.add_child(times)
