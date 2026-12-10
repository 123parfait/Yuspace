extends PanelContainer

const NoteStore = preload("res://core/NoteStore.gd")

var note_id := ""
var dirty := false
var load_failed := false
var save_error := ""
var options := {}
@onready var editor: TextEdit = $Margin/Content/Editor
@onready var title_label: Label = $Margin/Content/Header/Title
@onready var count_label: Label = $Margin/Content/Footer/Count
@onready var status: Button = $Margin/Content/Footer/Status
@onready var timer: Timer = $SaveTimer


func _ready() -> void:
	options = default_content_settings()
	editor.text_changed.connect(_text_changed)
	editor.focus_exited.connect(_focus_exited)
	$Margin/Content/Header/Copy.pressed.connect(func(): DisplayServer.clipboard_set(editor.text))
	status.pressed.connect(_retry)
	timer.timeout.connect(flush_pending)
	_update_display()


func default_content_settings() -> Dictionary:
	return {"title": "Quick Notes", "font_size": 14, "show_title": true, "show_count": true, "show_status": true}


func initial_content_settings() -> Dictionary:
	return default_content_settings()


func content_settings_fields() -> Array:
	return [
		{"key": "title", "label": "Note title", "type": "text"},
		{"key": "font_size", "label": "Font size", "type": "number", "min": 10, "max": 36},
		{"key": "show_title", "label": "Show title", "type": "bool"},
		{"key": "show_count", "label": "Show character count", "type": "bool"},
		{"key": "show_status", "label": "Show save status", "type": "bool"}
	]


func initialize_persistent_state(settings: Dictionary) -> void:
	var is_new := not settings.has("note_id")
	if is_new:
		settings["note_id"] = NoteStore.new_id()
	note_id = str(settings.get("note_id", ""))
	if not _valid_id(note_id):
		_load_error("Invalid note ID; original data was preserved.")
		return
	var path := _path()
	if not FileAccess.file_exists(path):
		if is_new:
			dirty = true
			flush_pending()
		else:
			_load_error("Note file is missing; restore it and retry.")
		return
	_load_note()


func _valid_id(id: String) -> bool:
	return NoteStore.valid_id(id)


func _path() -> String:
	return NoteStore.path(note_id)


func _load_note() -> void:
	if not _valid_id(note_id):
		return
	var result := NoteStore.read(note_id)
	if result.has("error"):
		_load_error(result.error)
		return
	load_failed = false
	editor.editable = true
	editor.text = result.content
	dirty = false
	_update_display()


func _load_error(message: String) -> void:
	load_failed = true
	editor.editable = false
	status.text = "Load failed · Retry"
	status.tooltip_text = message
	status.visible = true


func _text_changed() -> void:
	if load_failed:
		return
	dirty = true
	timer.start()
	_update_display()


func _focus_exited() -> void:
	flush_pending()


func _retry() -> void:
	if load_failed:
		_load_note()
	elif dirty:
		flush_pending()


func flush_pending() -> bool:
	if not dirty:
		return true
	if load_failed or not _valid_id(note_id):
		return false
	timer.stop()
	var error := NoteStore.write(note_id, editor.text)
	if error != OK:
		save_error = "Could not save note: " + error_string(error)
		_update_display()
		return false
	dirty = false
	save_error = ""
	_update_display()
	return true


func has_note_content() -> bool:
	return not editor.text.is_empty() or load_failed


func set_layout_editing(enabled: bool) -> void:
	if enabled and editor.has_focus():
		editor.release_focus()


func apply_content_settings(settings: Dictionary) -> void:
	options = default_content_settings()
	options.merge(settings, true)
	if is_node_ready():
		_update_display()


func _update_display() -> void:
	if not is_node_ready():
		return
	title_label.text = str(options.get("title", "Quick Notes"))
	title_label.tooltip_text = title_label.text
	title_label.visible = bool(options.get("show_title", true))
	editor.add_theme_font_size_override("font_size", clampi(int(options.get("font_size", 14)), 10, 36))
	var count := editor.text.length()
	count_label.text = "%d character%s" % [count, "" if count == 1 else "s"]
	count_label.visible = bool(options.get("show_count", true))
	if not load_failed:
		status.text = "Save failed · Retry" if not save_error.is_empty() else ("Unsaved" if dirty else "Saved")
		status.tooltip_text = save_error if not save_error.is_empty() else ("Click to retry saving" if dirty else "Note saved")
	status.visible = bool(options.get("show_status", true)) or dirty or load_failed


func apply_widget_appearance(primary: Color, secondary: Color, accent: Color, _background: Color) -> void:
	title_label.add_theme_color_override("font_color", primary)
	count_label.add_theme_color_override("font_color", secondary)
	var copy: Button = $Margin/Content/Header/Copy
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := copy.get_theme_stylebox(state, "Button")
		if style is StyleBoxFlat:
			var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
			copy.add_theme_color_override(key, ThemeManager.readable_color(primary, style.bg_color))
	copy.add_theme_color_override("font_focus_color", copy.get_theme_color("font_color"))
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		status.add_theme_color_override(key, secondary)
	editor.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	editor.add_theme_color_override("font_color", primary)
	editor.add_theme_color_override("font_placeholder_color", secondary)
	editor.add_theme_color_override("caret_color", primary)
	editor.add_theme_color_override("selection_color", Color(accent.r, accent.g, accent.b, 0.45))
