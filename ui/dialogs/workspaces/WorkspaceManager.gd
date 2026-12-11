extends AcceptDialog
const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
var main: Control
var selected_id := ""
@onready var list: ItemList = $Scroll/Content/List
@onready var field: LineEdit = $Scroll/Content/Name
@onready var message: Label = $Scroll/Content/Message
@onready var confirm: ConfirmationDialog = $Confirm

func _ready() -> void:
	list.item_selected.connect(_select)
	$Scroll/Content/Actions/Create.pressed.connect(_create)
	$Scroll/Content/Actions/Rename.pressed.connect(_rename)
	$Scroll/Content/Actions/Delete.pressed.connect(_delete)
	confirm.confirmed.connect(_confirm_delete)

func open_for(owner: Control) -> void:
	main = owner
	selected_id = main.layout_manager.active_id
	message.text = ""
	_refresh()
	DialogLayout.open(self, Vector2i(460, 400))

func _refresh() -> void:
	list.clear()
	var selected := 0
	for item in main.layout_manager.workspaces:
		list.add_item(item.name + (" · Current" if item.id == main.layout_manager.active_id else ""))
		list.set_item_metadata(list.item_count - 1, item.id)
		if item.id == selected_id: selected = list.item_count - 1
	list.select(selected)
	_select(selected)

func _select(index: int) -> void:
	selected_id = list.get_item_metadata(index)
	for item in main.layout_manager.workspaces:
		if item.id == selected_id: field.text = item.name
	$Scroll/Content/Actions/Delete.disabled = list.item_count <= 1

func _create() -> void:
	var result: Dictionary = main.create_workspace(field.text)
	message.text = result.get("error", "")
	if not result.has("error"):
		selected_id = result.id
		_refresh()

func _rename() -> void:
	message.text = main.rename_workspace(selected_id, field.text)
	_refresh()

func _delete() -> void:
	if list.item_count <= 1: return
	var selected_name := ""
	for item in main.layout_manager.workspaces:
		if item.id == selected_id: selected_name = item.name
	confirm.dialog_text = "Delete ‘%s’? Notes, tasks, habits and shortcuts will be kept in Data Library." % selected_name
	confirm.popup_centered(Vector2i(400, 160))

func _confirm_delete() -> void:
	message.text = main.delete_workspace(selected_id)
	if message.text.is_empty(): selected_id = main.layout_manager.active_id
	_refresh()
