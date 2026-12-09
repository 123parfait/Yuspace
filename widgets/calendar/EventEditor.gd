extends ConfirmationDialog

const COLORS := {"Blue": Color("#79add2"), "Green": Color("#86bd96"), "Purple": Color("#a599d8"), "Orange": Color("#dcad77")}
const DatePicker = preload("res://ui/components/date_picker/DatePicker.gd")
const TimePicker = preload("res://ui/components/time_picker/TimePicker.gd")
const ColorSelector = preload("res://ui/components/color_selector/ColorSelector.gd")

var editing_id := ""
var initializing := false
@onready var form: VBoxContainer = $Scroll/Form
@onready var title_input: LineEdit = $Scroll/Form/Title
@onready var date_input: DatePicker = $Scroll/Form/Date
@onready var end_date_input: DatePicker = $Scroll/Form/Advanced/EndDateGroup/EndDate
@onready var all_day: BaseButton = $Scroll/Form/AllDayRow/AllDay
@onready var multi_day: BaseButton = $Scroll/Form/Advanced/MultiRow/MultiDay
@onready var start_input: TimePicker = $Scroll/Form/Times/StartColumn/Start
@onready var end_input: TimePicker = $Scroll/Form/Times/EndColumn/End
@onready var colors: ColorSelector = $Scroll/Form/Advanced/Color
@onready var description: TextEdit = $Scroll/Form/Advanced/Description
@onready var message: Label = $Scroll/Form/Error
@onready var more: Button = $Scroll/Form/More
@onready var advanced: VBoxContainer = $Scroll/Form/Advanced
@onready var confirm_single: ConfirmationDialog = $ConfirmSingleDay


func _ready() -> void:
	get_ok_button().theme_type_variation = &"PrimaryButton"
	get_cancel_button().theme_type_variation = &"SecondaryButton"
	ThemeManager.theme_changed.connect(_queue_primary_colors)
	_queue_primary_colors()
	all_day.toggled.connect(_show_time_fields)
	multi_day.toggled.connect(_multi_day_changed)
	more.toggled.connect(_show_advanced)
	date_input.date_changed.connect(_on_start_date_changed)
	end_date_input.date_changed.connect(func(_value): _update_more_label())
	colors.color_changed.connect(func(_value): _update_more_label())
	description.text_changed.connect(_update_more_label)
	confirmed.connect(_save)
	canceled.connect(hide)
	close_requested.connect(hide)
	confirm_single.confirmed.connect(_confirm_single_day)


func _queue_primary_colors() -> void:
	_update_primary_colors.call_deferred()


func _update_primary_colors() -> void:
	var button := get_ok_button()
	var dark := Color(ThemeManager.values.colors.app_background)
	var light := Color(ThemeManager.values.colors.text)
	for state in ["normal", "hover", "pressed"]:
		var style := button.get_theme_stylebox(state)
		if not style is StyleBoxFlat:
			continue
		var background: float = style.bg_color.srgb_to_linear().get_luminance()
		var dark_luminance := dark.srgb_to_linear().get_luminance()
		var light_luminance := light.srgb_to_linear().get_luminance()
		var dark_contrast := (maxf(background, dark_luminance) + 0.05) / (minf(background, dark_luminance) + 0.05)
		var light_contrast := (maxf(background, light_luminance) + 0.05) / (minf(background, light_luminance) + 0.05)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		button.add_theme_color_override(key, dark if dark_contrast >= light_contrast else light)


func open_for(day: int) -> void:
	initializing = true
	title = "New event"
	form.get_node("Heading").text = title
	get_ok_button().text = "Create Event"
	editing_id = ""
	title_input.clear()
	date_input.set_date(Time.get_date_string_from_unix_time(day))
	end_date_input.set_date(date_input.get_date())
	multi_day.set_pressed_no_signal(false)
	all_day.set_pressed_no_signal(false)
	start_input.set_time("09:00")
	end_input.set_time("10:00")
	_load_color(COLORS.Blue)
	description.clear()
	more.set_pressed_no_signal(false)
	initializing = false
	_open_form()


func open_existing(id: String) -> void:
	var event := CalendarEvents.get_event(id)
	if event.is_empty():
		return
	initializing = true
	title = "Edit event"
	form.get_node("Heading").text = title
	get_ok_button().text = "Save Changes"
	editing_id = id
	title_input.text = event.title
	date_input.set_date(event.start_datetime.left(10))
	end_date_input.set_date(CalendarEvents.display_end_date(event))
	var multiple := date_input.get_date() != end_date_input.get_date()
	multi_day.set_pressed_no_signal(multiple)
	all_day.set_pressed_no_signal(event.all_day)
	start_input.set_time("09:00" if event.all_day else event.start_datetime.substr(11, 5))
	end_input.set_time("10:00" if event.all_day else event.end_datetime.substr(11, 5))
	description.text = event.description
	_load_color(Color(event.color))
	more.set_pressed_no_signal(multiple or not event.description.is_empty() or Color(event.color) != COLORS.Blue)
	initializing = false
	_open_form()


func _load_color(value: Color) -> void:
	var palette := COLORS.duplicate()
	if not palette.values().has(value):
		palette["#" + value.to_html(false)] = value
	colors.set_palette(palette)
	colors.set_color(value)


func _on_start_date_changed(day: String) -> void:
	if initializing:
		return
	var end_day := end_date_input.get_date()
	if not multi_day.button_pressed or (not end_day.is_empty() and end_day < day):
		end_date_input.set_date(day)


func _show_time_fields(is_all_day: bool) -> void:
	form.get_node("Times").visible = not is_all_day
	if is_all_day:
		form.get_node("TimeError").hide()
	_schedule_resize()


func _multi_day_changed(enabled: bool) -> void:
	if not enabled and date_input.get_date() != end_date_input.get_date():
		multi_day.set_pressed_no_signal(true)
		confirm_single.popup_centered(Vector2i(380, 150))
		return
	form.get_node("Advanced/EndDateGroup").visible = enabled
	_update_more_label()
	_schedule_resize()


func _confirm_single_day() -> void:
	var day := date_input.get_date()
	if day.is_empty():
		_show_problem("Enter valid start and end dates in YYYY-MM-DD format.")
		return
	end_date_input.set_date(day)
	multi_day.set_pressed_no_signal(false)
	form.get_node("Advanced/EndDateGroup").hide()
	_update_more_label()
	_schedule_resize()


func _show_advanced(expanded: bool) -> void:
	advanced.visible = expanded
	_update_more_label()
	_schedule_resize()


func _update_more_label() -> void:
	if initializing or not is_node_ready():
		return
	var customized := multi_day.button_pressed or not description.text.is_empty() or colors.get_color() != COLORS.Blue
	more.text = ("Less options" if more.button_pressed else "More options") + (" • configured" if customized else "")


func _open_form() -> void:
	for label in [form.get_node("TitleError"), form.get_node("DateError"), form.get_node("TimeError"), form.get_node("Advanced/EndDateGroup/Error"), message]:
		label.hide()
	message.text = CalendarEvents.load_error
	message.visible = not message.text.is_empty()
	form.get_node("Times").visible = not all_day.button_pressed
	form.get_node("Advanced/EndDateGroup").visible = multi_day.button_pressed
	advanced.visible = more.button_pressed
	_update_more_label()
	popup_centered(Vector2i(440, 400))
	_schedule_resize()
	title_input.grab_focus()


func _schedule_resize() -> void:
	if initializing or not is_node_ready():
		return
	_resize_to_content.call_deferred()


func _resize_to_content() -> void:
	await get_tree().process_frame
	if not visible:
		return
	var available: Vector2 = get_parent().get_viewport_rect().size
	var wanted := Vector2i(440, ceili(form.get_combined_minimum_size().y) + 120)
	wanted.x = mini(wanted.x, maxi(320, int(available.x) - 24))
	wanted.y = mini(wanted.y, maxi(180, int(available.y) - 48))
	size = wanted
	if is_embedded():
		position = position.clamp(Vector2i.ZERO, (Vector2i(available) - size).max(Vector2i.ZERO))


func _show_problem(problem: String) -> void:
	for label in [form.get_node("TitleError"), form.get_node("DateError"), form.get_node("TimeError"), form.get_node("Advanced/EndDateGroup/Error"), message]:
		label.hide()
	var label: Label = message
	if problem.begins_with("Enter an event title"):
		label = form.get_node("TitleError")
	elif problem.begins_with("Enter valid start and end dates"):
		if date_input.get_date().is_empty() or not multi_day.button_pressed:
			label = form.get_node("DateError")
		else:
			more.button_pressed = true
			label = form.get_node("Advanced/EndDateGroup/Error")
	elif problem.begins_with("End date must") or problem.begins_with("The latest supported"):
		more.button_pressed = true
		label = form.get_node("Advanced/EndDateGroup/Error")
	elif problem.begins_with("Enter both times") or problem.begins_with("End date and time"):
		label = form.get_node("TimeError")
	label.text = problem
	label.visible = not problem.is_empty()
	_schedule_resize()


func _save() -> void:
	var color := colors.get_color()
	var day := date_input.get_date()
	var end_day := end_date_input.get_date()
	var start := start_input.get_time()
	var end := end_input.get_time()
	var problem: String
	if editing_id.is_empty():
		problem = CalendarEvents.create_event(title_input.text, day, start, end, color, description.text, end_day, all_day.button_pressed)
	else:
		problem = CalendarEvents.update_event(editing_id, title_input.text, day, start, end, color, description.text, end_day, all_day.button_pressed)
	_show_problem(problem)
	if problem.is_empty():
		hide()
