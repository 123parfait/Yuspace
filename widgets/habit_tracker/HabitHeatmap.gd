extends Control

signal date_selected(date: String)
const Date = preload("res://core/CalendarDate.gd")
var today := ""
var start_date := ""
var checkins: Array = []
var days := 84
var primary := Color.WHITE
var secondary := Color.WHITE
var accent := Color.WHITE
var background := Color.BLACK
var selected := ""
const CELL := 8.0
const STEP := 11.0
const LEFT := 22.0
const TOP := 19.0

func configure(current: String, start: String, dates: Array, range_days: int) -> void:
	today = current
	start_date = start
	checkins = dates.duplicate()
	days = range_days
	var first := Date.add_days(today, -(days - 1))
	var offset := (Date.day_number(first) - 1) % 7
	var weeks := ceili(float(offset + days) / 7.0)
	custom_minimum_size = Vector2(LEFT + weeks * STEP, TOP + 7 * STEP)
	if selected.is_empty() or selected > today or selected < first: selected = today
	queue_redraw()

func _draw() -> void:
	if today.is_empty(): return
	var first := Date.add_days(today, -(days - 1))
	var offset := (Date.day_number(first) - 1) % 7
	var font := get_theme_default_font()
	var last_month := ""
	var tail := 6 - ((Date.day_number(today) - 1) % 7)
	for i in days + tail:
		var date := Date.add_days(first, i)
		var column := (i + offset) / 7
		var row := (i + offset) % 7
		var rect := Rect2(LEFT + column * STEP, TOP + row * STEP, CELL, CELL)
		var disabled := date < start_date or date > today
		var color := background.lerp(secondary, 0.16 if not disabled else 0.06)
		if checkins.has(date) and not disabled: color = accent
		draw_rect(rect, color)
		if date == today: draw_rect(rect.grow(1), primary, false, 1.0)
		if has_focus() and date == selected: draw_rect(rect.grow(2), primary, false, 1.0)
		var month := date.substr(0, 7)
		if month != last_month and row == 0:
			draw_string(font, Vector2(LEFT + column * STEP, 12), Date.MONTHS[int(date.substr(5, 2)) - 1].substr(0, 3), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, secondary)
			last_month = month
	for pair in [[0, "M"], [2, "W"], [4, "F"]]:
		draw_string(font, Vector2(1, TOP + pair[0] * STEP + 8), pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, secondary)

func _date_at(point: Vector2) -> String:
	if today.is_empty() or point.x < LEFT or point.y < TOP: return ""
	var col := floori((point.x - LEFT) / STEP)
	var row := floori((point.y - TOP) / STEP)
	if row < 0 or row > 6 or fmod(point.x - LEFT, STEP) >= CELL or fmod(point.y - TOP, STEP) >= CELL: return ""
	var first := Date.add_days(today, -(days - 1))
	var offset := (Date.day_number(first) - 1) % 7
	var index := col * 7 + row - offset
	var tail := 6 - ((Date.day_number(today) - 1) % 7)
	if index < 0 or index >= days + tail: return ""
	return Date.add_days(first, index)

func _get_tooltip(at_position: Vector2) -> String:
	var date := _date_at(at_position)
	if date.is_empty(): return ""
	return date + (" · Before start" if date < start_date else (" · Completed" if checkins.has(date) else " · Not completed"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var date := _date_at(event.position)
		if not date.is_empty():
			selected = date
			grab_focus()
			queue_redraw()
			date_selected.emit(date)
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		var step := 0
		match event.keycode:
			KEY_LEFT: step = -7
			KEY_RIGHT: step = 7
			KEY_UP: step = -1
			KEY_DOWN: step = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				date_selected.emit(selected)
				accept_event()
				return
		if step != 0:
			var next := Date.add_days(selected, step)
			var first := Date.add_days(today, -(days - 1))
			if next >= first and next <= Date.add_days(today, 6 - ((Date.day_number(today) - 1) % 7)): selected = next
			queue_redraw()
			accept_event()
