extends "res://widgets/base/NoteWidget.gd"

const MarkdownRenderer = preload("res://widgets/smart_notes/MarkdownRenderer.gd")

var reading := false
var previous_default := ""
var primary_color := Color.WHITE
var secondary_color := Color.WHITE
var accent_color := Color.WHITE
@onready var reader: RichTextLabel = $Margin/Content/Reading
@onready var mode_button: Button = $Margin/Content/Header/Mode


func _ready() -> void:
	super()
	mode_button.pressed.connect(func(): _set_mode(not reading))
	editor.gui_input.connect(_list_input)
	_set_mode(options.get("default_mode", "source") == "reading")
	previous_default = options.get("default_mode", "source")


func default_content_settings() -> Dictionary:
	var defaults := super()
	defaults.title = "Smart Notes"
	defaults["default_mode"] = "source"
	return defaults


func content_settings_fields() -> Array:
	var fields := super()
	fields.append({"key": "default_mode", "label": "Default display mode", "type": "choice", "choices": {"Source": "source", "Reading": "reading"}})
	return fields


func apply_content_settings(settings: Dictionary) -> void:
	super(settings)
	if is_node_ready():
		var wanted: String = options.get("default_mode", "source")
		if wanted != previous_default:
			_set_mode(wanted == "reading")
		previous_default = wanted
		_render()


func _set_mode(value: bool) -> void:
	reading = value
	editor.visible = not reading
	reader.visible = reading
	mode_button.text = "Edit" if reading else "Read"
	mode_button.tooltip_text = "Switch to source mode" if reading else "Switch to reading mode"
	if reading:
		_render()


func _text_changed() -> void:
	super()
	if reading:
		_render()


func _render() -> void:
	if is_node_ready():
		MarkdownRenderer.render(reader, editor.text, primary_color, secondary_color, accent_color, clampi(int(options.get("font_size", 14)), 10, 36))


func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, background: Color) -> void:
	super(primary, secondary, accent, background)
	primary_color = primary
	secondary_color = secondary
	accent_color = ThemeManager.readable_color(accent, background)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := mode_button.get_theme_stylebox(state, "Button")
		if style is StyleBoxFlat:
			var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
			mode_button.add_theme_color_override(key, ThemeManager.readable_color(primary, style.bg_color))
	mode_button.add_theme_color_override("font_focus_color", mode_button.get_theme_color("font_color"))
	_render()


func _list_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode not in [KEY_ENTER, KEY_KP_ENTER] or event.ctrl_pressed or event.alt_pressed or event.shift_pressed or editor.has_selection():
		return
	var line := editor.get_caret_line()
	if editor.get_caret_column() != editor.get_line(line).length():
		return
	var regex := RegEx.new()
	regex.compile("^(\\s*)([-+*]|[0-9]+[.)]) +(?:\\[([ xX])\\] +)?(.+)$")
	var found := regex.search(editor.get_line(line))
	if found == null:
		return
	var marker := found.get_string(2)
	if marker not in ["-", "+", "*"]:
		marker = str(int(marker.left(marker.length() - 1)) + 1) + marker.right(1)
	var prefix := found.get_string(1) + marker + " "
	if not found.get_string(3).is_empty():
		prefix += "[ ] "
	# Let TextEdit process Enter first. An IME commit that does not insert a
	# newline will therefore never cause list continuation.
	var old_lines := editor.get_line_count()
	editor.begin_complex_operation()
	_finish_list_input.call_deferred(line, old_lines, prefix)


func _finish_list_input(line: int, old_lines: int, prefix: String) -> void:
	if editor.get_line_count() == old_lines + 1 and editor.get_caret_line() == line + 1 and editor.get_caret_column() == 0:
		editor.insert_text_at_caret(prefix)
	editor.end_complex_operation()
