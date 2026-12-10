extends PanelContainer

const CalendarDate = preload("res://core/CalendarDate.gd")

var options: Dictionary = {}
var last_date := ""
@onready var caption: Label = $Margin/Content/Caption
@onready var remaining: Label = $Margin/Content/Remaining
@onready var title_label: Label = $Margin/Content/Title
@onready var target_label: Label = $Margin/Content/Target
@onready var progress_label: Label = $Margin/Content/ProgressLabel
@onready var progress_bar: ProgressBar = $Margin/Content/ProgressBar


func _ready() -> void:
	$Timer.timeout.connect(_check_date)
	resized.connect(_fit_number)
	apply_content_settings({})


func default_content_settings() -> Dictionary:
	return {"title": "Upcoming event", "target_date": CalendarDate.add_days(Time.get_date_string_from_system(), 30), "start_date": "", "display_format": "days", "show_title": true, "show_target_date": true, "show_progress": false}


func initial_content_settings() -> Dictionary:
	return default_content_settings()


func content_settings_fields() -> Array:
	return [
		{"key": "title", "label": "Countdown title", "type": "text"},
		{"key": "target_date", "label": "Target date", "type": "date"},
		{"key": "display_format", "label": "Display format", "type": "choice", "choices": {"Days": "days", "Weeks + Days": "weeks_days"}},
		{"key": "show_title", "label": "Show title", "type": "bool"},
		{"key": "show_target_date", "label": "Show target date", "type": "bool"},
		{"key": "show_progress", "label": "Show progress bar", "type": "bool"},
		{"key": "start_date", "label": "Start date (optional)", "type": "date", "optional": true}
	]


func validate_content_settings(settings: Dictionary) -> String:
	var target: String = str(settings.get("target_date", ""))
	var start: String = str(settings.get("start_date", ""))
	if not CalendarDate.is_valid(target):
		return "Enter a valid target date in YYYY-MM-DD format."
	if not start.is_empty() and not CalendarDate.is_valid(start):
		return "Enter a valid start date, or leave it empty."
	if not start.is_empty() and start >= target:
		return "Start date must be earlier than target date."
	return ""


func apply_content_settings(settings: Dictionary) -> void:
	var merged := default_content_settings()
	merged.merge(settings, true)
	if not validate_content_settings(merged).is_empty():
		return
	options = merged
	if is_node_ready():
		_update_for_date(Time.get_date_string_from_system())


static func remaining_text(days: int, display_format: String) -> String:
	if days == 0:
		return "Today"
	var amount := absi(days)
	var result := "%d day%s" % [amount, "" if amount == 1 else "s"]
	if display_format == "weeks_days":
		var weeks := amount / 7
		var extra := amount % 7
		result = "%d week%s + %d day%s" % [weeks, "" if weeks == 1 else "s", extra, "" if extra == 1 else "s"]
	return result + (" ago" if days < 0 else "")


static func progress_for(today: String, start: String, target: String) -> float:
	return clampf(float(CalendarDate.days_between(start, today)) / float(CalendarDate.days_between(start, target)), 0.0, 1.0)


func _check_date() -> void:
	var today := Time.get_date_string_from_system()
	if today != last_date:
		_update_for_date(today)


func _update_for_date(today: String) -> void:
	last_date = today
	var days := CalendarDate.days_between(today, options.target_date)
	remaining.text = remaining_text(days, options.display_format)
	title_label.text = options.title
	title_label.tooltip_text = options.title
	title_label.visible = options.show_title
	target_label.text = "Target: " + options.target_date
	target_label.visible = options.show_target_date
	var show: bool = options.show_progress and not options.start_date.is_empty()
	progress_label.visible = show
	progress_bar.visible = show
	if show:
		var progress := progress_for(today, options.start_date, options.target_date)
		progress_label.text = "Progress  %d%%" % roundi(progress * 100)
		progress_bar.value = progress * 100
	_fit_number()


func _fit_number() -> void:
	if not is_node_ready():
		return
	var font := remaining.get_theme_font("font")
	var font_size := clampi(roundi(size.y * 0.18), 30, 54)
	while font_size > 12 and font.get_string_size(remaining.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > size.x - 32:
		font_size -= 1
	remaining.add_theme_font_size_override("font_size", font_size)
	var title_font := title_label.get_theme_font("font")
	var title_size := 14
	while title_size > 10 and title_font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > size.x - 32:
		title_size -= 1
	title_label.add_theme_font_size_override("font_size", title_size)


func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, background: Color) -> void:
	for label in [remaining, title_label]:
		label.add_theme_color_override("font_color", primary)
	for label in [caption, target_label, progress_label]:
		label.add_theme_color_override("font_color", secondary)
	for pair in [["background", primary.lerp(background, 0.7)], ["fill", accent]]:
		var style := StyleBoxFlat.new()
		style.bg_color = pair[1]
		style.set_corner_radius_all(4)
		progress_bar.add_theme_stylebox_override(pair[0], style)
