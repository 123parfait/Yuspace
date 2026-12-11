extends AcceptDialog

const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
signal data_library_requested
signal backup_requested

var entries: Array[Dictionary] = []
var apply_button: Button
var refresh_button: Button
@onready var list: ItemList = $Scroll/Layout/Content/Themes/List
@onready var details: VBoxContainer = $Scroll/Layout/Content/Themes/Details
@onready var message: Label = $Scroll/Layout/Content/Message
@onready var chooser: FileDialog = $ImportDialog


func _ready() -> void:
	$Scroll/Layout/Categories/DataLibrary.pressed.connect(func(): hide(); data_library_requested.emit())
	$Scroll/Layout/Categories/Backup.pressed.connect(func(): hide(); backup_requested.emit())
	list.item_selected.connect(_select)
	apply_button = add_button("Apply Theme", true, "apply_theme")
	apply_button.theme_type_variation = &"PrimaryButton"
	refresh_button = add_button("Refresh", true, "refresh")
	custom_action.connect(func(action):
		if action == "apply_theme": _apply()
		elif action == "refresh": _refresh())
	$Scroll/Layout/Content/Actions/OpenFolder.pressed.connect(_open_folder)
	$Scroll/Layout/Content/Actions/Import.pressed.connect(func(): chooser.popup_centered_ratio(0.75))
	chooser.dir_selected.connect(_import)
	var desktop := OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linux")
	$Scroll/Layout/Content/Actions/OpenFolder.disabled = not desktop
	$Scroll/Layout/Content/Actions/Import.disabled = not desktop


func open_settings() -> void:
	message.text = ThemeManager.settings_error
	_refresh()
	DialogLayout.open(self, Vector2i(760, 520))


func _refresh() -> void:
	var previous := ThemeManager.current_id
	if list.is_anything_selected():
		previous = entries[list.get_selected_items()[0]].id
	entries = ThemeManager.list_themes()
	list.clear()
	var selected := 0
	for index in entries.size():
		var entry := entries[index]
		var name: String = entry.manifest.name if not entry.has("error") else entry.id + " (invalid)"
		if entry.id == ThemeManager.current_id:
			name += "  •  Current"
		list.add_item(name)
		if entry.id == previous:
			selected = index
	list.select(selected)
	_select(selected)


func _select(index: int) -> void:
	var entry := entries[index]
	var valid := not entry.has("error")
	apply_button.disabled = not valid or entry.id == ThemeManager.current_id
	details.get_node("Preview").visible = valid
	if not valid:
		details.get_node("Name").text = entry.id
		details.get_node("Meta").text = "Unavailable"
		details.get_node("Description").text = entry.error
		return
	details.get_node("Name").text = entry.manifest.name
	details.get_node("Meta").text = "%s  ·  %s" % [entry.manifest.author, entry.manifest.version]
	details.get_node("Description").text = entry.manifest.description
	var colors: Dictionary = entry.values.colors
	for pair in [["Background", "app_background"], ["Surface", "dialog_surface"], ["Input", "input_surface"], ["Accent", "accent"]]:
		details.get_node("Preview/" + pair[0]).color = Color(colors[pair[1]])


func _apply() -> void:
	var selected := list.get_selected_items()
	if selected.is_empty():
		return
	var problem: String = ThemeManager.select_theme(entries[selected[0]].id)
	message.text = "Theme applied." if problem.is_empty() else problem
	_refresh()


func _open_folder() -> void:
	var error := OS.shell_open(ProjectSettings.globalize_path(ThemeManager.THEMES_PATH))
	if error != OK:
		message.text = "Could not open themes folder: " + error_string(error)


func _import(path: String) -> void:
	var problem: String = ThemeManager.import_theme(path)
	message.text = "Theme imported. Select it to preview." if problem.is_empty() else problem
	_refresh()
