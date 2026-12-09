extends AcceptDialog

signal widget_requested(type_id: String)

const REGISTRY = preload("res://core/WidgetRegistry.gd")

@onready var rows: VBoxContainer = $Margin/Content/Rows
@onready var message: Label = $Margin/Content/Message


func _ready() -> void:
	get_ok_button().text = "Close"
	for entry in REGISTRY.WIDGETS:
		_add_entry(entry)


func _add_entry(entry: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	rows.add_child(row)
	var icon := Label.new()
	icon.custom_minimum_size.x = 32
	icon.text = entry.icon
	icon.add_theme_font_size_override("font_size", 24)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(icon)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var title := Label.new()
	title.text = entry.name
	details.add_child(title)
	var description := Label.new()
	description.theme_type_variation = &"MutedLabel"
	description.text = entry.description
	details.add_child(description)
	var button := Button.new()
	button.text = "Add" if entry.available else "Coming soon"
	button.disabled = not entry.available
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	if entry.available:
		button.pressed.connect(_request_widget.bind(entry.id))


func _request_widget(type_id: String) -> void:
	widget_requested.emit(type_id)


func open_library() -> void:
	message.text = " "
	popup_centered()


func show_message(text: String) -> void:
	message.text = text
