extends PanelContainer

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WEEKDAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
var options := {"use_24_hour": true, "show_seconds": true, "show_date": true, "show_progress": true, "font_size": 34}

@onready var time_label: Label = $Margin/Content/TimeLabel
@onready var date_label: Label = $Margin/Content/DateLabel
@onready var month_label: Label = $Margin/Content/MonthLabel
@onready var progress_label: Label = $Margin/Content/ProgressLabel
@onready var progress_bar: ProgressBar = $Margin/Content/ProgressBar


func _ready() -> void:
	_update_clock()
	$Timer.timeout.connect(_update_clock)
	resized.connect(_fit_time_font)


func default_content_settings() -> Dictionary:
	return {"use_24_hour": true, "show_seconds": true, "show_date": true, "show_progress": true, "font_size": 34}


func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, background: Color) -> void:
	for label in [time_label, date_label]:
		label.add_theme_color_override("font_color", primary)
	for label in [month_label, progress_label]:
		label.add_theme_color_override("font_color", secondary)
	for pair in [["background", primary.lerp(background, 0.7)], ["fill", accent]]:
		var style := progress_bar.get_theme_stylebox(pair[0]).duplicate() as StyleBoxFlat
		style.bg_color = pair[1]
		progress_bar.add_theme_stylebox_override(pair[0], style)


func content_settings_fields() -> Array:
	return [
		{"key": "use_24_hour", "label": "24-hour time", "type": "bool"},
		{"key": "show_seconds", "label": "Show seconds", "type": "bool"},
		{"key": "show_date", "label": "Show date", "type": "bool"},
		{"key": "show_progress", "label": "Show year progress", "type": "bool"},
		{"key": "font_size", "label": "Time font size", "type": "number", "min": 20, "max": 72}
	]


func apply_content_settings(settings: Dictionary) -> void:
	options = default_content_settings()
	for key in ["use_24_hour", "show_seconds", "show_date", "show_progress"]:
		if settings.get(key) is bool:
			options[key] = settings[key]
	var font_size = settings.get("font_size")
	if font_size is int or font_size is float:
		options.font_size = clampi(int(font_size), 20, 72)
	date_label.visible = options.show_date
	month_label.visible = options.show_date
	progress_label.visible = options.show_progress
	progress_bar.visible = options.show_progress
	_update_clock()


func _update_clock() -> void:
	var now := Time.get_datetime_dict_from_system()
	var year: int = now.year
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var days_in_month := [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var elapsed_days: float = now.day - 1
	for month in range(now.month - 1):
		elapsed_days += days_in_month[month]
	elapsed_days += (now.hour * 3600.0 + now.minute * 60.0 + now.second) / 86400.0
	var percent: float = elapsed_days / (366.0 if leap else 365.0) * 100.0
	var hour: int = now.hour if options.use_24_hour else (now.hour + 11) % 12 + 1
	var time_text := "%02d:%02d" % [hour, now.minute]
	if options.show_seconds:
		time_text += ":%02d" % now.second
	if not options.use_24_hour:
		time_text += " AM" if now.hour < 12 else " PM"
	time_label.text = time_text
	date_label.text = "%s, %d %s" % [WEEKDAYS[now.weekday], now.day, MONTHS[now.month - 1]]
	month_label.text = "%s %d" % [MONTHS[now.month - 1], year]
	progress_label.text = "Year progress   %.2f%%" % percent
	progress_bar.value = percent
	_fit_time_font()


func _fit_time_font() -> void:
	if not is_node_ready():
		return
	var font := time_label.get_theme_font("font")
	var available_width := maxf(1.0, size.x - 40.0)
	var available_height := size.y - 40.0 - 25.0
	for node in [month_label, date_label, progress_label, progress_bar]:
		if node.visible:
			available_height -= node.get_combined_minimum_size().y
	var font_size: int = options.font_size
	while font_size > 1 and (font.get_string_size(time_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available_width or font.get_height(font_size) > available_height):
		font_size -= 1
	if time_label.get_theme_font_size("font_size") != font_size:
		time_label.add_theme_font_size_override("font_size", font_size)
