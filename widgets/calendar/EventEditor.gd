extends ConfirmationDialog

const COLORS := {"Blue": Color("#79add2"), "Green": Color("#86bd96"), "Purple": Color("#a599d8"), "Orange": Color("#dcad77")}
const ColorSelector = preload("res://ui/components/color_selector/ColorSelector.gd")
const DatePicker = preload("res://ui/components/date_picker/DatePicker.gd")
const TimePicker = preload("res://ui/components/time_picker/TimePicker.gd")
var editing_id := ""
@onready var title_input: LineEdit = $Form/Fields/Title
@onready var date_input: DatePicker = $Form/Fields/Date
@onready var end_date_input: DatePicker = $Form/Fields/EndDate
@onready var all_day: BaseButton = $Form/Fields/AllDay
@onready var start_input: TimePicker = $Form/Fields/Start
@onready var end_input: TimePicker = $Form/Fields/End
@onready var colors: ColorSelector = $Form/Fields/Color
@onready var description: TextEdit = $Form/Fields/Description
@onready var message: Label = $Form/Error


func _ready() -> void:
	all_day.toggled.connect(_show_time_fields)
	date_input.date_changed.connect(_on_start_date_changed)
	confirmed.connect(_save)
	canceled.connect(hide)
	close_requested.connect(hide)


func open_for(day: int) -> void:
	title = "Add Event"
	editing_id = ""
	title_input.clear()
	date_input.set_date(Time.get_date_string_from_unix_time(day))
	end_date_input.set_date(date_input.get_date())
	all_day.button_pressed = false
	start_input.set_time("09:00")
	end_input.set_time("10:00")
	_load_color(COLORS.Blue)
	description.clear()
	_open_form()


func open_existing(id: String) -> void:
	var event := CalendarEvents.get_event(id)
	if event.is_empty():
		return
	title = "Edit Event"
	editing_id = id
	title_input.text = event.title
	date_input.set_date(event.start_datetime.left(10))
	end_date_input.set_date(CalendarEvents.display_end_date(event))
	all_day.button_pressed = event.all_day
	start_input.set_time("09:00" if event.all_day else event.start_datetime.substr(11, 5))
	end_input.set_time("10:00" if event.all_day else event.end_datetime.substr(11, 5))
	description.text = event.description
	_load_color(Color(event.color))
	_open_form()


func _load_color(value: Color) -> void:
	var palette := COLORS.duplicate()
	if not palette.values().has(value):
		palette["#" + value.to_html(false)] = value
	colors.set_palette(palette)
	colors.set_color(value)


func _on_start_date_changed(day: String) -> void:
	var end_day := end_date_input.get_date()
	if not end_day.is_empty() and end_day < day:
		end_date_input.set_date(day)


func _show_time_fields(is_all_day: bool) -> void:
	for control in [$Form/Fields/StartLabel, start_input, $Form/Fields/EndLabel, end_input]:
		control.visible = not is_all_day


func _open_form() -> void:
	message.text = CalendarEvents.load_error
	popup_centered(Vector2i(430, 480))
	title_input.grab_focus()


func _save() -> void:
	var color := colors.get_color()
	var day := date_input.get_date()
	var end_day := end_date_input.get_date()
	var start := start_input.get_time()
	var end := end_input.get_time()
	if editing_id.is_empty():
		message.text = CalendarEvents.create_event(title_input.text, day, start, end, color, description.text, end_day, all_day.button_pressed)
	else:
		message.text = CalendarEvents.update_event(editing_id, title_input.text, day, start, end, color, description.text, end_day, all_day.button_pressed)
	if message.text.is_empty():
		hide()
