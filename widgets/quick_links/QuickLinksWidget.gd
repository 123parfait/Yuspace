extends PanelContainer

const ICON_SCRIPT = preload("res://widgets/quick_links/ShortcutIcon.gd")
const LocalLauncher = preload("res://core/LocalLauncher.gd")
var launcher = LocalLauncher.new()
var pending_application := {}
var pending_digest := ""
var group_id := ""
var options := {}
var editing := false
var pending_delete := ""
var opener: Callable = func(url: String): return OS.shell_open(url)
var primary := Color.WHITE
var secondary := Color.WHITE
@onready var title_label: Label = $Margin/Content/Header/Title
@onready var add_button: Button = $Margin/Content/Header/Add
@onready var scroll: ScrollContainer = $Margin/Content/Scroll
@onready var grid: GridContainer = $Margin/Content/Scroll/Items
@onready var empty: Label = $Margin/Content/Empty
@onready var error_button: Button = $Margin/Content/Error
@onready var authorize: ConfirmationDialog = $AuthorizeApplication
@onready var editor = $ShortcutEditor
@onready var confirm: ConfirmationDialog = $ConfirmDelete
@onready var warning_dialog: AcceptDialog = $OpenError

func _ready() -> void:
	options = default_content_settings()
	add_button.pressed.connect(func(): editor.open_for(group_id))
	error_button.pressed.connect(ShortcutStore.retry)
	confirm.confirmed.connect(_confirm_delete)
	authorize.confirmed.connect(_approve_application)
	authorize.canceled.connect(_clear_authorization)
	authorize.close_requested.connect(_clear_authorization)
	ShortcutStore.changed.connect(_changed)
	scroll.resized.connect(_fit)
	_refresh()

func initialize_persistent_state(settings: Dictionary) -> void:
	if not settings.has("group_id"): settings["group_id"] = ShortcutStore.new_id()
	group_id = str(settings.get("group_id", ""))
	if ShortcutStore.valid_id(group_id): ShortcutStore.allocated[group_id] = true
	_refresh()

func default_content_settings() -> Dictionary:
	return {"title": "Quick Links", "mode": "grid", "show_title": true, "show_names": true, "show_url": false, "icon_size": 40}

func initial_content_settings() -> Dictionary:
	return default_content_settings()

func content_settings_fields() -> Array:
	return [{"key": "title", "label": "Group title", "type": "text"}, {"key": "mode", "label": "Display mode", "type": "choice", "choices": {"Grid": "grid", "List": "list"}}, {"key": "show_title", "label": "Show title", "type": "bool"}, {"key": "show_names", "label": "Show shortcut names", "type": "bool"}, {"key": "show_url", "label": "Show URL in list", "type": "bool"}, {"key": "icon_size", "label": "Icon size", "type": "number", "min": 28, "max": 64}]

func apply_content_settings(settings: Dictionary) -> void:
	options = default_content_settings()
	options.merge(settings, true)
	if is_node_ready(): _refresh()

func _changed(id: String) -> void:
	if id.is_empty() or id == group_id: _refresh.call_deferred()

func _fit() -> void:
	if not is_node_ready(): return
	grid.columns = 1 if options.get("mode", "grid") == "list" else maxi(1, int((scroll.size.x + 8) / 118.0))

func _refresh() -> void:
	if not is_node_ready(): return
	var available := ShortcutStore.valid_id(group_id) and not ShortcutStore.load_blocked
	add_button.disabled = not available
	error_button.visible = not available or not ShortcutStore.error.is_empty()
	error_button.text = "Shortcuts unavailable - Retry" if not available else "Save failed - Retry"
	error_button.tooltip_text = ShortcutStore.error
	title_label.text = str(options.get("title", "Quick Links"))
	title_label.tooltip_text = title_label.text
	title_label.visible = options.get("show_title", true)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var entries: Array = ShortcutStore.for_group(group_id)
	empty.visible = entries.is_empty()
	scroll.visible = not entries.is_empty()
	for i in entries.size(): _add_card(entries[i], i, entries.size())
	_fit()

func _add_card(item: Dictionary, index: int, count: int) -> void:
	var list_mode: bool = options.get("mode", "grid") == "list"
	var card: Container = HBoxContainer.new() if list_mode else VBoxContainer.new()
	card.name = item.id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	var header := HBoxContainer.new()
	header.name = "Header"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(header)
	var open := Button.new()
	open.name = "Open"
	open.flat = true
	open.tooltip_text = item.title + " ? " + item.type.capitalize() + "\n" + item.target
	if item.type != "url" and LocalLauncher.supported():
		var exists := DirAccess.dir_exists_absolute(item.target) if item.type == "folder" else FileAccess.file_exists(item.target)
		if not exists: open.tooltip_text += "\nTarget missing; edit to choose it again."
	var icon_size := clampi(int(options.get("icon_size", 40)), 28, 64)
	open.custom_minimum_size = Vector2(icon_size + 4, icon_size + 4)
	open.pressed.connect(_open_item.bind(item))
	header.add_child(open)
	var icon := Control.new()
	icon.set_script(ICON_SCRIPT)
	icon.item = item
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	open.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if list_mode:
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(details)
		_add_text(details, item, true)
	else:
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(spacer)
	var menu := MenuButton.new()
	menu.name = "Actions"
	menu.text = "..."
	menu.tooltip_text = "Edit or reorder " + item.title
	menu.focus_mode = Control.FOCUS_ALL
	header.add_child(menu)
	var popup := menu.get_popup()
	popup.add_item("Edit", 0)
	popup.add_item("Move up", 1)
	popup.add_item("Move down", 2)
	popup.add_item("Delete", 3)
	popup.set_item_disabled(1, index == 0)
	popup.set_item_disabled(2, index == count - 1)
	popup.id_pressed.connect(_action.bind(item))
	if not list_mode: _add_text(card, item, false)

func _add_text(parent: Control, item: Dictionary, list_mode: bool) -> void:
	if options.get("show_names", true):
		var label := Button.new()
		label.name = "Name"
		label.text = item.title
		label.tooltip_text = item.title + "\n" + item.target
		label.flat = true
		label.alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.pressed.connect(_open_item.bind(item))
		parent.add_child(label)
	if item.type != "url":
		var status_text := ""
		if not LocalLauncher.supported(): status_text = "Unavailable on this platform"
		elif not (DirAccess.dir_exists_absolute(item.target) if item.type == "folder" else FileAccess.file_exists(item.target)):
			status_text = "Target missing - edit to relocate"
		if not status_text.is_empty():
			var status := Label.new()
			status.name = "TargetStatus"
			status.text = status_text
			status.tooltip_text = status_text
			status.clip_text = true
			status.add_theme_font_size_override("font_size", 10)
			status.add_theme_color_override("font_color", secondary)
			parent.add_child(status)
	if list_mode and options.get("show_url", false):
		var url := Label.new()
		url.name = "URL"
		url.text = item.target
		url.tooltip_text = item.target
		url.clip_text = true
		url.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		url.add_theme_color_override("font_color", secondary)
		parent.add_child(url)

func _open_item(item: Dictionary) -> void:
	if editing: return
	var current := ShortcutStore.for_group(group_id)
	if not current.any(func(entry): return entry.id == item.id and entry.type == item.type and entry.target == item.target):
		_show_error("The shortcut changed. Select it again.")
		return
	if item.type == "url":
		_open_link(item.target)
		return
	var problem := LocalLauncher.validate_target(item.type, item.target)
	if not problem.is_empty():
		_show_error(problem)
		return
	if item.type == "application":
		var digest: String = launcher.fingerprint(item.target)
		if digest.is_empty():
			_show_error("Cannot read the application; choose it again.")
			return
		if not launcher.is_approved(item.id, item.target, digest):
			pending_application = item.duplicate(true)
			pending_digest = digest
			authorize.dialog_text = "Allow this application for this session?\n\n%s\n\nSHA-256: %s\n\nNo arguments will be passed." % [item.target, digest]
			authorize.popup_centered(Vector2i(500, 250))
			return
		_launch_application(item, digest)
	else:
		var error: int = launcher.open_document(item.type, item.target)
		if error != OK: _show_error("Cannot open this target: " + error_string(error))

func _approve_application() -> void:
	var item := pending_application.duplicate(true)
	var digest := pending_digest
	_clear_authorization()
	if item.is_empty() or editing: return
	var current: Array = ShortcutStore.for_group(group_id)
	if not current.any(func(entry): return entry.id == item.id and entry.type == "application" and entry.target == item.target):
		_show_error("The shortcut changed. Select it again.")
		return
	var error := LocalLauncher.validate_target("application", item.target)
	if not error.is_empty() or launcher.fingerprint(item.target) != digest:
		_show_error("The application changed or is unavailable. Select it again.")
		return
	launcher.approve(item.id, item.target, digest)
	_launch_application(item, digest)

func _launch_application(item: Dictionary, digest: String) -> void:
	var error := LocalLauncher.validate_target("application", item.target)
	if not error.is_empty() or launcher.fingerprint(item.target) != digest:
		_show_error("The application changed or is unavailable. Select it again.")
		return
	if launcher.launch(item.id, item.target, digest) <= 0: _show_error("The application could not be started.")

func _clear_authorization() -> void:
	pending_application = {}
	pending_digest = ""


func _open_link(url: String) -> void:
	if editing: return
	if not ShortcutStore.valid_url(url):
		_show_error("This website address is invalid or not permitted.")
		return
	var result: int = opener.call(url)
	if result != OK: _show_error("Could not open this website on the current platform: " + error_string(result))

func _show_error(message: String) -> void:
	warning_dialog.dialog_text = message
	warning_dialog.popup_centered(Vector2i(380, 150))

func _action(id: int, item: Dictionary) -> void:
	match id:
		0: editor.open_for(group_id, item)
		1: ShortcutStore.move(group_id, item.id, -1)
		2: ShortcutStore.move(group_id, item.id, 1)
		3:
			pending_delete = item.id
			confirm.dialog_text = "Delete shortcut '%s'?" % item.title
			confirm.popup_centered(Vector2i(360, 150))

func _confirm_delete() -> void:
	var id := pending_delete
	pending_delete = ""
	if not id.is_empty(): ShortcutStore.remove(group_id, id)

func set_layout_editing(enabled: bool) -> void:
	editing = enabled
	if enabled and get_viewport().gui_get_focus_owner() != null and is_ancestor_of(get_viewport().gui_get_focus_owner()): get_viewport().gui_get_focus_owner().release_focus()

func apply_widget_appearance(text: Color, muted: Color, _accent: Color, _background: Color) -> void:
	primary = text
	secondary = muted
	title_label.add_theme_color_override("font_color", primary)
	empty.add_theme_color_override("font_color", secondary)
	_refresh()

func flush_pending() -> bool:
	return ShortcutStore.flush_pending()

func removal_message() -> String:
	if ShortcutStore.load_blocked: return "Shortcut data is unavailable. Removing the widget keeps user://shortcuts.json."
	return "Remove this widget? Its shortcuts will be kept in user://shortcuts.json." if not ShortcutStore.for_group(group_id).is_empty() else ""
