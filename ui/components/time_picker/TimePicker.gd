extends HBoxContainer

signal time_changed(time: String)

var _selected := Time.get_time_string_from_system().left(5)
var _draft_hour: int

@onready var field: LineEdit = $Field
@onready var opener: Button = $Open
@onready var panel: PopupPanel = $Panel
@onready var outside: Control = $PopupInputLayer/Outside
@onready var hours: GridContainer = $Panel/Content/Hours
@onready var minutes: GridContainer = $Panel/Content/Minutes
@onready var minute: LineEdit = $Panel/Content/MinuteRow/Minute
@onready var done: Button = $Panel/Content/Actions/Done


func _ready() -> void:
	ThemeManager.theme_changed.connect(_apply_picker_theme)
	_apply_picker_theme()
	field.text = _selected
	field.text_changed.connect(_on_text_changed)
	opener.pressed.connect(_open_panel)
	panel.popup_hide.connect(outside.hide)
	outside.gui_input.connect(_on_outside_input)
	for hour in 24:
		_add_choice(hours, hour, _choose_hour)
	for value in range(0, 60, 5):
		_add_choice(minutes, value, _choose_minute)
	minute.text_changed.connect(_refresh_minutes)
	$Panel/Content/Actions/Now.pressed.connect(func(): _load_draft(Time.get_time_string_from_system().left(5)))
	$Panel/Content/Actions/Cancel.pressed.connect(_close_panel)
	done.pressed.connect(_confirm)


func _apply_picker_theme() -> void:
	panel.theme = ThemeManager.picker_theme()


func _add_choice(grid: GridContainer, value: int, choose: Callable) -> void:
	var button := Button.new()
	button.text = "%02d" % value
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(34, 25)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(choose.bind(value))
	grid.add_child(button)


func _valid_pair(value: String, maximum: int) -> bool:
	return value.length() == 2 and value[0] in "0123456789" and value[1] in "0123456789" and int(value) <= maximum


func _valid_time(value: String) -> bool:
	return value.length() == 5 and value[2] == ":" and _valid_pair(value.left(2), 23) and _valid_pair(value.right(2), 59)


func get_time() -> String:
	if not is_node_ready():
		return _selected
	return field.text if _valid_time(field.text) else ""


func set_time(value: String) -> bool:
	if not _valid_time(value):
		return false
	var changed := value != _selected
	_selected = value
	if is_node_ready():
		if field.text != value:
			field.text = value
		field.remove_theme_color_override("font_color")
		field.tooltip_text = ""
		if panel.visible:
			_load_draft(value)
	if changed:
		time_changed.emit(value)
	return true


func _on_text_changed(value: String) -> void:
	if not set_time(value):
		field.add_theme_color_override("font_color", Color("#ffb399"))
		field.tooltip_text = "Enter a time in 24-hour HH:mm format."


func _open_panel() -> void:
	_load_draft(_selected)
	panel.reset_size()
	var transform_to_popup := get_screen_transform() * get_global_transform_with_canvas().affine_inverse()
	var bounds := Rect2i(transform_to_popup * get_viewport_rect())
	var anchor := Rect2i(get_screen_transform() * Rect2(Vector2.ZERO, size))
	var pos := Vector2i(anchor.position.x, anchor.end.y)
	if pos.y + panel.size.y > bounds.end.y:
		pos.y = anchor.position.y - panel.size.y
	pos = pos.clamp(bounds.position, (bounds.end - panel.size).max(bounds.position))
	# Embedded popups can pass a dismissal click to a button in the host window.
	outside.show()
	panel.popup(Rect2i(pos, panel.size))
	hours.get_child(_draft_hour).grab_focus()


func _on_outside_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		outside.accept_event()
		panel.hide()


func _load_draft(value: String) -> void:
	_choose_hour(int(value.left(2)))
	_choose_minute(int(value.right(2)))


func _choose_hour(value: int) -> void:
	_draft_hour = value
	for choice in hours.get_children():
		choice.set_pressed_no_signal(choice.get_index() == value)


func _choose_minute(value: int) -> void:
	minute.text = "%02d" % value
	_refresh_minutes(minute.text)


func _refresh_minutes(value: String) -> void:
	done.disabled = not _valid_pair(value, 59)
	for choice in minutes.get_children():
		choice.set_pressed_no_signal(choice.text == value)
	if done.disabled:
		minute.add_theme_color_override("font_color", Color("#ffb399"))
	else:
		minute.remove_theme_color_override("font_color")


func _confirm() -> void:
	if set_time("%02d:%s" % [_draft_hour, minute.text]):
		_close_panel()


func _close_panel() -> void:
	panel.hide()
	opener.grab_focus()
