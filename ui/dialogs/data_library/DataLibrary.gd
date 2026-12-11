extends AcceptDialog

const Resources = preload("res://core/DataResources.gd")
const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
var main: Control
var entries: Array = []
var refresh_button: Button
@onready var category: OptionButton = $Content/Filters/Category
@onready var usage: OptionButton = $Content/Filters/Usage
@onready var search: LineEdit = $Content/Search
@onready var rows: VBoxContainer = $Content/Scroll/Body/Rows
@onready var message: Label = $Content/Scroll/Body/Message
@onready var empty: Label = $Content/Scroll/Body/Empty
const KINDS := ["all", "notes", "tasks", "habits", "shortcuts"]

func _ready() -> void:
	for value in ["All types", "Notes", "Task lists", "Habits", "Shortcut groups"]: category.add_item(value)
	for value in ["All statuses", "In use", "Not in use"]: usage.add_item(value)
	category.item_selected.connect(func(_i): _render())
	usage.item_selected.connect(func(_i): _render())
	search.text_changed.connect(func(_s): _render())
	refresh_button = add_button("Refresh", true, "refresh")
	custom_action.connect(func(action):
		if action == "refresh": _refresh())

func open_for(owner: Control) -> void:
	main = owner
	category.select(0)
	usage.select(0)
	search.clear()
	_refresh()
	DialogLayout.open(self, Vector2i(760, 590))

func _refresh() -> void:
	if not is_instance_valid(main): return
	var result := Resources.collect(main)
	entries = result.items
	message.text = "\n".join(result.errors)
	message.visible = not result.errors.is_empty()
	_render()

func _render() -> void:
	if not is_node_ready(): return
	$Content/Scroll.scroll_vertical = 0
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	var query := search.text.strip_edges().to_lower()
	var selected: String = KINDS[category.selected]
	var shown := 0
	for item in entries:
		if selected != "all" and item.kind != selected: continue
		if usage.selected == 1 and not item.in_use: continue
		if usage.selected == 2 and item.in_use: continue
		if not query.is_empty() and query not in item.name.to_lower() and query not in item.id.to_lower(): continue
		_add_row(item)
		shown += 1
	empty.visible = shown == 0
	empty.text = "No resources yet." if entries.is_empty() else "No matching resources."

func _add_row(item: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.name = item.kind + "_" + item.id
	rows.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var heading := Label.new()
	var type_name: String = {"notes": "Note", "tasks": "Task list", "habits": "Habit", "shortcuts": "Shortcut group"}.get(item.kind, item.kind)
	heading.text = item.name
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text = item.name + "\n" + item.id + (".md" if item.kind == "notes" else "")
	box.add_child(heading)
	var description := Label.new()
	description.theme_type_variation = &"MutedLabel"
	var summary: String = item.error if not item.error.is_empty() else item.summary
	if item.kind == "notes" and summary.begins_with(item.id + ".md"):
		summary = summary.trim_prefix(item.id + ".md").strip_edges().trim_prefix("·").strip_edges()
	description.text = "%s · %s" % [type_name, "In use" if item.in_use else "Not in use"]
	if not summary.is_empty(): description.text += " · " + summary
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	if item.in_use or not item.error.is_empty(): return
	var controls := HBoxContainer.new()
	box.add_child(controls)
	var title := LineEdit.new()
	title.name = "Title"
	title.placeholder_text = "Display title (optional)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.visible = item.kind != "habits"
	controls.add_child(title)
	var kind := OptionButton.new()
	kind.name = "NoteType"
	kind.visible = item.kind == "notes"
	if item.kind == "notes":
		kind.add_item("Quick Notes")
		kind.add_item("Smart Notes")
	controls.add_child(kind)
	var restore := Button.new()
	restore.name = "Restore"
	restore.text = "Restore"
	restore.tooltip_text = "Restore to workspace"
	controls.add_child(restore)
	restore.pressed.connect(func():
		var widget_type := "smart_notes" if item.kind == "notes" and kind.selected == 1 else "quick_notes"
		var failure: String = main.restore_resource(item.kind, item.id, widget_type, title.text)
		if failure.is_empty(): _refresh()
		else:
			message.text = failure
			message.show())
