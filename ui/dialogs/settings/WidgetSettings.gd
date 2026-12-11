extends ConfirmationDialog

signal settings_applied

const PRESETS := ["#303f4f", "#3f4c43", "#514550", "#58483e"]
const DATE_PICKER = preload("res://ui/components/date_picker/DatePicker.tscn")

var target: Control
var original: Dictionary
var draft: Dictionary
var rebuilding := false
var color_picker: ColorPickerButton
var custom_mode := false

@onready var sections: VBoxContainer = $Tabs/Content/Sections
@onready var appearance_sections: VBoxContainer = $Tabs/Appearance/Sections
@onready var tabs: TabContainer = $Tabs


func _ready() -> void:
	ThemeManager.theme_changed.connect(_queue_tab_style)
	_queue_tab_style()
	get_ok_button().theme_type_variation = &"PrimaryButton"
	get_ok_button().text = "Apply"
	get_cancel_button().text = "Cancel"
	add_button("Restore Defaults", true, "defaults")
	confirmed.connect(_apply)
	canceled.connect(hide)
	close_requested.connect(hide)
	custom_action.connect(_custom_action)
	visibility_changed.connect(_visibility_changed)


func _queue_tab_style() -> void:
	_apply_tab_style.call_deferred()


func _apply_tab_style() -> void:
	var bar := tabs.get_tab_bar()
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for pair in [["tab_selected", "pressed"], ["tab_unselected", "normal"], ["tab_hovered", "hover"], ["tab_disabled", "disabled"], ["tab_focus", "focus"]]:
		var style := get_theme_stylebox(pair[1], "Button")
		bar.add_theme_stylebox_override(pair[0], style)
		tabs.add_theme_stylebox_override(pair[0], style)
	for pair in [["font_selected_color", "font_pressed_color"], ["font_unselected_color", "font_color"], ["font_hovered_color", "font_hover_color"], ["font_disabled_color", "font_disabled_color"]]:
		var color := get_theme_color(pair[1], "Button")
		bar.add_theme_color_override(pair[0], color)
		tabs.add_theme_color_override(pair[0], color)


func open_for(frame: Control) -> void:
	target = frame
	original = frame.widget_settings.duplicate(true)
	draft = _with_defaults(original)
	custom_mode = not draft.appearance.is_empty()
	tabs.current_tab = 0
	_rebuild()
	_apply_tab_style()
	var available := Vector2i(get_parent().get_viewport_rect().size)
	var wanted := Vector2i(mini(520, maxi(360, available.x - 24)), mini(620, maxi(240, available.y - 48)))
	min_size = wanted
	popup_centered(wanted)
	_finish_open.call_deferred(wanted)


func _finish_open(wanted: Vector2i) -> void:
	await get_tree().process_frame
	if visible:
		size = wanted
		min_size = Vector2i(360, 240)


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
	for group in [sections, appearance_sections]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	var mode := OptionButton.new()
	mode.name = "AppearanceMode"
	mode.add_item("Follow theme")
	mode.add_item("Custom appearance")
	mode.select(1 if custom_mode else 0)
	mode.item_selected.connect(_appearance_mode_changed)
	appearance_sections.add_child(mode)
	var reset := Button.new()
	reset.name = "ResetAppearance"
	reset.text = "Reset to theme"
	reset.pressed.connect(_reset_appearance)
	appearance_sections.add_child(reset)
	var appearance: Dictionary = target.default_settings().appearance
	appearance.merge(draft.appearance, true)
	var color_row := HBoxContainer.new()
	appearance_sections.add_child(color_row)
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
	appearance_sections.add_child(presets)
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
			elif field.type in ["text", "date", "choice"]:
				_content_field(field)
	if sections.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "No content settings for this widget."
		empty.theme_type_variation = &"MutedLabel"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sections.add_child(empty)
	var error := Label.new()
	error.name = "ContentError"
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sections.add_child(error)
	rebuilding = false
	_update_content_error()


func _content_field(field: Dictionary) -> void:
	var group := VBoxContainer.new()
	group.name = "content_" + field.key
	sections.add_child(group)
	var label := Label.new()
	label.text = field.label
	group.add_child(label)
	var value: String = str(draft.content.get(field.key, ""))
	if field.type == "text":
		var input := LineEdit.new()
		input.name = "LineEdit"
		input.text = value
		input.text_changed.connect(_content_text_changed.bind(field.key))
		group.add_child(input)
	elif field.type == "date":
		var picker = DATE_PICKER.instantiate()
		picker.name = "DatePicker"
		group.add_child(picker)
		if not picker.set_date(value):
			picker.field.text = value
		picker.field.text_changed.connect(_content_text_changed.bind(field.key))
		picker.date_changed.connect(_content_text_changed.bind(field.key))
	else:
		var choices := OptionButton.new()
		choices.name = "OptionButton"
		group.add_child(choices)
		for title in field.choices:
			choices.add_item(title)
			choices.set_item_metadata(choices.item_count - 1, field.choices[title])
			if field.choices[title] == value:
				choices.select(choices.item_count - 1)
		choices.item_selected.connect(func(index): _content_text_changed(choices.get_item_metadata(index), field.key))


func _content_text_changed(value: String, key: String) -> void:
	draft.content[key] = value
	_update_content_error()
	_preview()


func _content_error() -> String:
	if not is_instance_valid(target) or target.content.get_child_count() == 0:
		return ""
	var widget = target.content.get_child(0)
	if widget.has_method("validate_content_settings"):
		return widget.validate_content_settings(draft.content)
	return ""


func _update_content_error() -> void:
	var label := sections.get_node_or_null("ContentError") as Label
	if label:
		label.text = _content_error()
		label.visible = not label.text.is_empty()


func _number_field(label_text: String, section: String, key: String, minimum: float, maximum: float, value: float) -> void:
	var row := HBoxContainer.new()
	row.name = section + "_" + key
	(appearance_sections if section == "appearance" else sections).add_child(row)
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
	var mode := appearance_sections.get_node("AppearanceMode") as OptionButton
	mode.select(1 if custom_mode else 0)
	for key in ["color", "opacity", "radius"]:
		var button := appearance_sections.find_child("Reset_" + key, true, false) as Button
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
		draft["appearance"] = {}
		draft["content"] = target.default_settings().content
		custom_mode = false
		_preview()
		_rebuild()


func _apply() -> void:
	if not _content_error().is_empty():
		tabs.current_tab = 0
		_update_content_error()
		$Tabs/Content.ensure_control_visible(sections.get_node("ContentError"))
		return
	if is_instance_valid(target):
		var widget = target.content.get_child(0) if target.content.get_child_count() > 0 else null
		if widget != null and widget.has_method("commit_content_settings"):
			var failure: String = widget.commit_content_settings(draft.content)
			if not failure.is_empty():
				tabs.current_tab = 0
				var label: Label = sections.get_node("ContentError")
				label.text = failure
				label.show()
				return
		target.widget_settings = draft.duplicate(true)
		if widget != null and widget.has_method("persisted_content_settings"):
			target.widget_settings.content = widget.persisted_content_settings(draft.content)
		target.apply_settings(target.widget_settings)
		target = null
		settings_applied.emit()
	hide()


func _visibility_changed() -> void:
	if not visible and is_instance_valid(target):
		target.apply_settings(original)
		target = null
