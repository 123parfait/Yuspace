extends AcceptDialog

var entries: Array[Dictionary] = []
@onready var list: ItemList = $Layout/Content/Themes/List
@onready var details: VBoxContainer = $Layout/Content/Themes/Details
@onready var message: Label = $Layout/Content/Message
@onready var chooser: FileDialog = $ImportDialog


func _ready() -> void:
	list.item_selected.connect(_select)
	details.get_node("Apply").pressed.connect(_apply)
	$Layout/Content/Actions/Refresh.pressed.connect(_refresh)
	$Layout/Content/Actions/OpenFolder.pressed.connect(_open_folder)
	$Layout/Content/Actions/Import.pressed.connect(func(): chooser.popup_centered_ratio(0.75))
	chooser.dir_selected.connect(_import)
	var desktop := OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linux")
	$Layout/Content/Actions/OpenFolder.disabled = not desktop
	$Layout/Content/Actions/Import.disabled = not desktop


func open_settings() -> void:
	message.text = ThemeManager.settings_error
	_refresh()
	popup_centered(Vector2i(760, 520))
	call_deferred("_fit_initial_size")


func _fit_initial_size() -> void:
	await get_tree().process_frame
	if visible:
		popup_centered(Vector2i(760, 520))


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
	details.get_node("Apply").disabled = not valid or entry.id == ThemeManager.current_id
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
