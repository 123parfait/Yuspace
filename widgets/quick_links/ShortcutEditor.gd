extends ConfirmationDialog

const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
var group_id := ""
var shortcut_id := ""
var original_type := "url"
var original_target := ""
var selected_path := ""
var selected_type := ""
const LocalLauncher = preload("res://core/LocalLauncher.gd")
const TYPES := ["url", "application", "folder", "file"]
@onready var type_field: OptionButton = $Scroll/Form/Type
@onready var browse: Button = $Scroll/Form/Browse
@onready var picker: FileDialog = $TargetPicker
@onready var title_field: LineEdit = $Scroll/Form/Title
@onready var url_field: LineEdit = $Scroll/Form/URL
@onready var style_field: OptionButton = $Scroll/Form/Style
@onready var initials_field: LineEdit = $Scroll/Form/Initials
@onready var builtin_field: OptionButton = $Scroll/Form/Builtin
@onready var color_field: ColorPickerButton = $Scroll/Form/Color
@onready var message: Label = $Scroll/Form/Error
const STYLES := ["auto", "initials", "builtin"]
const BUILTINS := ["globe", "link", "star"]

func _ready() -> void:
	get_ok_button().theme_type_variation = &"PrimaryButton"
	for value in ["Website", "Application", "Folder", "File"]: type_field.add_item(value)
	for i in range(1, 4): type_field.set_item_disabled(i, not LocalLauncher.supported())
	type_field.item_selected.connect(_type_changed)
	browse.pressed.connect(_browse_target)
	picker.file_selected.connect(_target_selected)
	picker.dir_selected.connect(_target_selected)
	for label in ["Automatic initials", "Custom initials", "Line icon"]: style_field.add_item(label)
	for label in ["Globe", "Link", "Star"]: builtin_field.add_item(label)
	style_field.item_selected.connect(_style_changed)
	confirmed.connect(_save)
	canceled.connect(hide)
	close_requested.connect(hide)

func open_for(group: String, item: Dictionary = {}) -> void:
	group_id = group
	shortcut_id = str(item.get("id", ""))
	original_type = str(item.get("type", "url"))
	original_target = str(item.get("target", ""))
	selected_path = ""
	selected_type = ""
	type_field.select(maxi(0, TYPES.find(original_type)))
	_type_changed(type_field.selected)
	title = "Edit shortcut" if not shortcut_id.is_empty() else "Add website"
	title_field.text = item.get("title", "")
	url_field.text = item.get("target", "")
	var style: String = item.get("icon_type", "auto")
	style_field.select(maxi(0, STYLES.find(style)))
	initials_field.text = item.get("icon_value", "") if style == "initials" else ""
	builtin_field.select(maxi(0, BUILTINS.find(item.get("icon_value", "globe"))))
	color_field.color = Color.from_string(item.get("icon_color", ""), Color(ThemeManager.values.colors.accent))
	_style_changed(style_field.selected)
	message.hide()
	DialogLayout.open(self, Vector2i(420, 420))
	title_field.grab_focus()

func _style_changed(index: int) -> void:
	initials_field.visible = index == 1
	builtin_field.visible = index == 2

func _save() -> void:
	var target := url_field.text.strip_edges()
	var kind: String = TYPES[type_field.selected]
	var target_error := ""
	if kind == "url":
		if not ShortcutStore.valid_url(target): target_error = "Enter a valid HTTP or HTTPS website URL."
	elif kind != original_type or target != original_target or shortcut_id.is_empty():
		if selected_path != target or selected_type != kind: target_error = "Choose the target using the file picker."
		else: target_error = LocalLauncher.validate_target(kind, target)
	var icon_type: String = STYLES[style_field.selected]
	var icon_value: String = initials_field.text.strip_edges() if icon_type == "initials" else (BUILTINS[builtin_field.selected] if icon_type == "builtin" else "")
	if title_field.text.strip_edges().is_empty():
		message.text = "Enter a shortcut name."
	elif not target_error.is_empty():
		message.text = target_error
	elif icon_type == "initials" and (icon_value.is_empty() or icon_value.length() > 2):
		message.text = "Enter one or two initials."
	elif not ShortcutStore.save(group_id, shortcut_id, {"title": title_field.text, "type": kind, "target": target, "icon_type": icon_type, "icon_value": icon_value, "icon_color": "#" + color_field.color.to_html(false)}):
		message.text = "The shortcut could not be saved. Check the name and retry."
	else:
		hide()
		return
	message.show()


func _type_changed(index: int) -> void:
	var kind: String = TYPES[index]
	$Scroll/Form/UrlLabel.text = "Website URL" if kind == "url" else ("Application path" if kind == "application" else ("Folder path" if kind == "folder" else "File path"))
	url_field.editable = kind == "url"
	browse.visible = kind != "url"
	browse.disabled = not LocalLauncher.supported()
	if kind != original_type: url_field.text = ""
	elif not original_target.is_empty(): url_field.text = original_target

func _browse_target() -> void:
	if not LocalLauncher.supported(): return
	var kind: String = TYPES[type_field.selected]
	picker.file_mode = FileDialog.FILE_MODE_OPEN_DIR if kind == "folder" else FileDialog.FILE_MODE_OPEN_FILE
	picker.clear_filters()
	if kind == "application": picker.add_filter("*.exe", "Applications")
	elif kind == "file": picker.add_filter("*.txt,*.md,*.pdf,*.png,*.jpg,*.jpeg,*.webp,*.bmp", "Documents and images")
	picker.popup_centered_ratio(0.75)

func _target_selected(path: String) -> void:
	selected_path = path
	selected_type = TYPES[type_field.selected]
	url_field.text = path
	if title_field.text.strip_edges().is_empty():
		var name := path.trim_suffix("/").trim_suffix("\\").get_file()
		title_field.text = name.get_basename() if selected_type != "folder" else name
