extends HBoxContainer

signal date_changed(date: String)

const CalendarDate = preload("res://core/CalendarDate.gd")
const WEEKDAYS := ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

var _selected := Time.get_date_string_from_system()
var _first_day: int

@onready var field: LineEdit = $Field
@onready var opener: Button = $Open
@onready var panel: PopupPanel = $Calendar
@onready var grid: GridContainer = $Calendar/Content/Grid
@onready var navigation: HBoxContainer = $Calendar/Content/Navigation
@onready var month: OptionButton = navigation.get_node("Month")
@onready var year: SpinBox = navigation.get_node("Year")


func _ready() -> void:
	ThemeManager.theme_changed.connect(_apply_picker_theme)
	_apply_picker_theme()
	field.text = _selected
	field.text_changed.connect(_on_text_changed)
	opener.draw.connect(_draw_icon)
	opener.pressed.connect(_open_calendar)
	for name_of_month in CalendarDate.MONTHS:
		month.add_item(name_of_month)
	month.item_selected.connect(func(_index): _render())
	year.value_changed.connect(func(_value): _render())
	navigation.get_node("Previous").pressed.connect(_step_month.bind(-1))
	navigation.get_node("Next").pressed.connect(_step_month.bind(1))
	$Calendar/Content/Today.pressed.connect(func(): _choose(Time.get_date_string_from_system()))
	for weekday in WEEKDAYS:
		var label := Label.new()
		label.text = weekday
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme_type_variation = &"MutedLabel"
		grid.add_child(label)
	for index in 42:
		var cell := Button.new()
		cell.toggle_mode = true
		cell.custom_minimum_size = Vector2(32, 26)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.pressed.connect(func(): _choose(_cell_date(index)))
		cell.gui_input.connect(_day_key.bind(index))
		grid.add_child(cell)


# An invalid or incomplete draft has no date. Keep it visible for correction.
func get_date() -> String:
	if not is_node_ready():
		return _selected
	var draft := field.text.strip_edges()
	return draft if CalendarDate.is_valid(draft) else ""


func set_date(value: String) -> bool:
	if not CalendarDate.is_valid(value):
		return false
	var changed := value != _selected
	_selected = value
	if is_node_ready():
		if field.text != value:
			field.text = value
		field.remove_theme_color_override("font_color")
		field.tooltip_text = ""
		if panel.visible:
			_show_month(int(value.left(4)), int(value.substr(5, 2)))
	if changed:
		date_changed.emit(value)
	return true


func _on_text_changed(draft: String) -> void:
	if not set_date(draft.strip_edges()):
		field.add_theme_color_override("font_color", Color("#ffb399"))
		field.tooltip_text = "Enter a valid date in YYYY-MM-DD format."


func _draw_icon() -> void:
	var origin := (opener.size / 2).floor() - Vector2(8, 7)
	var ink := opener.get_theme_color("font_color")
	opener.draw_rect(Rect2(origin, Vector2(16, 14)), ink, false, 1.5)
	opener.draw_line(origin + Vector2(0, 4), origin + Vector2(16, 4), ink, 1.5)
	for x in [4, 12]:
		opener.draw_line(origin + Vector2(x, -2), origin + Vector2(x, 2), ink, 2)


func _open_calendar() -> void:
	_show_month(int(_selected.left(4)), int(_selected.substr(5, 2)))
	panel.reset_size()
	# Both rectangles use the coordinate space Godot uses for child popups.
	var transform_to_popup := get_screen_transform() * get_global_transform_with_canvas().affine_inverse()
	var bounds := Rect2i(transform_to_popup * get_viewport_rect())
	var anchor := Rect2i(get_screen_transform() * Rect2(Vector2.ZERO, size))
	var pos := Vector2i(anchor.position.x, anchor.end.y)
	if pos.y + panel.size.y > bounds.end.y:
		pos.y = anchor.position.y - panel.size.y
	pos = pos.clamp(bounds.position, (bounds.end - panel.size).max(bounds.position))
	panel.popup(Rect2i(pos, panel.size))
	_focus_date(Time.get_unix_time_from_datetime_string(_selected + "T00:00:00"))


func _show_month(y: int, m: int) -> void:
	year.set_value_no_signal(y)
	month.select(m - 1)
	_render()


func _step_month(delta: int) -> void:
	var index := int(year.value) * 12 + month.selected + delta
	if index >= 12 and index < 10000 * 12:
		_show_month(index / 12, index % 12 + 1)


func _cell_date(index: int) -> String:
	return Time.get_date_string_from_unix_time(_first_day + index * CalendarDate.DAY)


func _render() -> void:
	var y := int(year.value)
	var m := month.selected + 1
	_first_day = CalendarDate.first_grid_day(y, m)
	navigation.get_node("Previous").disabled = y == 1 and m == 1
	navigation.get_node("Next").disabled = y == 9999 and m == 12
	var today := Time.get_date_string_from_system()
	for index in 42:
		var day := _cell_date(index)
		var cell: Button = grid.get_child(7 + index)
		cell.text = str(int(day.right(2)))
		cell.disabled = not CalendarDate.is_valid(day)
		cell.tooltip_text = day + (" (Today)" if day == today else "")
		cell.set_pressed_no_signal(day == _selected)
		var ink := Color(ThemeManager.values.colors.text if int(day.substr(5, 2)) == m else ThemeManager.values.colors.secondary_text)
		if day == today:
			var today_style := panel.theme.get_stylebox("normal", "Button").duplicate() as StyleBoxFlat
			today_style.border_color = ThemeManager.readable_color(Color(ThemeManager.values.colors.accent), today_style.bg_color, 3.0)
			today_style.set_border_width_all(1)
			cell.add_theme_stylebox_override("normal", today_style)
		else:
			cell.remove_theme_stylebox_override("normal")
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			cell.add_theme_color_override(state, ink)


func _apply_picker_theme() -> void:
	panel.theme = ThemeManager.picker_theme()
	if panel.visible:
		_render()


func _focus_date(day: int) -> void:
	grid.get_child(7 + (day - _first_day) / CalendarDate.DAY).grab_focus()


func _day_key(event: InputEvent, index: int) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var steps := {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -7, KEY_DOWN: 7}
	if not steps.has(event.keycode):
		return
	var cell: Button = grid.get_child(7 + index)
	cell.accept_event()
	var day: int = _first_day + (index + steps[event.keycode]) * CalendarDate.DAY
	var date := Time.get_date_dict_from_unix_time(day)
	if date.year < 1 or date.year > 9999:
		return
	if date.month != month.selected + 1 or date.year != int(year.value):
		_show_month(date.year, date.month)
	_focus_date(day)


func _choose(value: String) -> void:
	if set_date(value):
		panel.hide()
		opener.grab_focus()
