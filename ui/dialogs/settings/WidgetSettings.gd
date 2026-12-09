extends ConfirmationDialog

signal settings_applied

const PRESETS := ["#303f4f", "#3f4c43", "#514550", "#58483e"]

var target: Control
var original: Dictionary
var draft: Dictionary
var rebuilding := false
var color_picker: ColorPickerButton
var custom_mode := false

@onready var sections: VBoxContainer = $Scroll/Sections


func _ready() -> void:
	get_ok_button().theme_type_variation = &"PrimaryButton"
	get_ok_button().text = "Apply"
	get_cancel_button().text = "Cancel"
	add_button("Restore Defaults", true, "defaults")
	confirmed.connect(_apply)
	canceled.connect(hide)
	close_requested.connect(hide)
	custom_action.connect(_custom_action)
	visibility_changed.connect(_visibility_changed)


func open_for(frame: Control) -> void:
	target = frame
	original = frame.widget_settings.duplicate(true)
	draft = _with_defaults(original)
	custom_mode = not draft.appearance.is_empty()
	_rebuild()
	popup_centered(Vector2i(520, 620))


func _with_defaults(settings: Dictionary) -> Dictionary:
	var result: Dictionary = settings.duplicate(true)
	if not result.get("appearance") is Dictionary:
		result["appearance"] = {}
	var content: Dictionary = target.default_settings().content
	if result.get("content") is Dictionary:
		content.merge(result.content, true)
	result["content"] = content
	return result


func _rebuild() -> void:
	rebuilding = true
	for child in sections.get_children():
		sections.remove_child(child)
		child.queue_free()
	_add_heading("Appearance")
	var mode := OptionButton.new()
	mode.name = "AppearanceMode"
	mode.add_item("Follow theme")
	mode.add_item("Custom appearance")
	mode.select(1 if custom_mode else 0)
	mode.item_selected.connect(_appearance_mode_changed)
	sections.add_child(mode)
	var reset := Button.new()
	reset.name = "ResetAppearance"
	reset.text = "Reset to theme"
	reset.pressed.connect(_reset_appearance)
	sections.add_child(reset)
	var appearance: Dictionary = target.default_settings().appearance
	appearance.merge(draft.appearance, true)
	var color_row := HBoxContainer.new()
	sections.add_child(color_row)
	var color_label := Label.new()
	color_label.text = "Background color"
	color_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_row.add_child(color_label)
	color_picker = ColorPickerButton.new()
	color_picker.edit_alpha = false
	color_picker.custom_minimum_size = Vector2(70, 32)
	color_picker.color = Color.from_string(str(appearance.color), Color("#303f4f"))
	color_picker.color_changed.connect(_color_changed)
	color_row.add_child(color_picker)
	_add_inheritance_button(color_row, "color")
	var presets := HBoxContainer.new()
	presets.name = "ColorPresets"
	presets.add_theme_constant_override("separation", 8)
	sections.add_child(presets)
	for hex in PRESETS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(36, 28)
		button.tooltip_text = hex
		var swatch := StyleBoxFlat.new()
		swatch.bg_color = Color(hex)
		swatch.set_corner_radius_all(4)
		button.add_theme_stylebox_override("normal", swatch)
		button.add_theme_stylebox_override("hover", swatch)
		button.add_theme_stylebox_override("pressed", swatch)
		button.pressed.connect(_preset_chosen.bind(Color(hex)))
		presets.add_child(button)
	_number_field("Opacity (%)", "appearance", "opacity", 20, 100, float(appearance.opacity) * 100.0)
	_number_field("Corner radius (px)", "appearance", "radius", 0, 30, float(appearance.radius))
	_add_heading("Content")
	var widget = target.content.get_child(0) if target.content.get_child_count() > 0 else null
	if widget != null and widget.has_method("content_settings_fields"):
		for field in widget.content_settings_fields():
			if field.type == "bool":
				var check := CheckBox.new()
				check.text = field.label
				check.button_pressed = bool(draft.content.get(field.key, false))
				check.toggled.connect(_bool_changed.bind(field.key))
				sections.add_child(check)
			elif field.type == "number":
				_number_field(field.label, "content", field.key, field.min, field.max, draft.content.get(field.key, field.min))
	rebuilding = false


func _add_heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"AppTitle"
	sections.add_child(label)


func _number_field(label_text: String, section: String, key: String, minimum: float, maximum: float, value: float) -> void:
	var row := HBoxContainer.new()
	row.name = section + "_" + key
	sections.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var input := SpinBox.new()
	input.min_value = minimum
	input.max_value = maximum
	input.step = 1
	input.value = value
	input.custom_minimum_size.x = 100
	input.value_changed.connect(_number_changed.bind(section, key))
	row.add_child(input)
	if section == "appearance":
		_add_inheritance_button(row, key)


func _add_inheritance_button(row: HBoxContainer, key: String) -> void:
	var button := Button.new()
	button.name = "Reset_" + key
	button.text = "Reset" if draft.appearance.has(key) else "Following"
	button.disabled = not draft.appearance.has(key)
	button.tooltip_text = "Restore this property to the theme"
	button.pressed.connect(_reset_property.bind(key))
	row.add_child(button)


func _appearance_mode_changed(index: int) -> void:
	custom_mode = index == 1
	if not custom_mode:
		draft.appearance.clear()
		_preview()
	_rebuild()


func _reset_appearance() -> void:
	draft.appearance.clear()
	custom_mode = false
	_preview()
	_rebuild()


func _reset_property(key: String) -> void:
	draft.appearance.erase(key)
	custom_mode = not draft.appearance.is_empty()
	_preview()
	_rebuild()


func _sync_appearance_controls() -> void:
	var mode := sections.get_node("AppearanceMode") as OptionButton
	mode.select(1 if custom_mode else 0)
	for key in ["color", "opacity", "radius"]:
		var button := sections.find_child("Reset_" + key, true, false) as Button
		button.disabled = not draft.appearance.has(key)
		button.text = "Reset" if button.disabled == false else "Following"


func _color_changed(color: Color) -> void:
	draft.appearance.color = "#" + color.to_html(false)
	custom_mode = true
	_preview()
	_sync_appearance_controls()


func _preset_chosen(color: Color) -> void:
	color_picker.color = color
	_color_changed(color)


func _number_changed(value: float, section: String, key: String) -> void:
	draft[section][key] = value / 100.0 if key == "opacity" else int(value)
	if section == "appearance":
		custom_mode = true
	_preview()
	if section == "appearance":
		_sync_appearance_controls()


func _bool_changed(value: bool, key: String) -> void:
	draft.content[key] = value
	_preview()


func _preview() -> void:
	if not rebuilding and is_instance_valid(target):
		target.apply_settings(draft)


func _custom_action(action: StringName) -> void:
	if action == &"defaults" and is_instance_valid(target):
		draft = {"appearance": {}, "content": target.default_settings().content}
		custom_mode = false
		_preview()
		_rebuild()


func _apply() -> void:
	if is_instance_valid(target):
		target.widget_settings = draft.duplicate(true)
		target.apply_settings(target.widget_settings)
		target = null
		settings_applied.emit()
	hide()


func _visibility_changed() -> void:
	if not visible and is_instance_valid(target):
		target.apply_settings(original)
		target = null
