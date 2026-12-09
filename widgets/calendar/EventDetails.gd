extends AcceptDialog

signal edit_requested(id: String)

var event_id := ""
@onready var confirmation: ConfirmationDialog = $ConfirmDelete


func _ready() -> void:
	confirmation.get_ok_button().theme_type_variation = &"DangerButton"
	add_button("Edit Event", true, "edit")
	add_button("Delete Event", true, "delete")
	custom_action.connect(_on_action)
	confirmation.confirmed.connect(_delete)
	confirmation.canceled.connect(confirmation.hide)
	confirmation.close_requested.connect(confirmation.hide)


func open_for(id: String) -> void:
	var event := CalendarEvents.get_event(id)
	if event.is_empty():
		return
	event_id = id
	$Info/Name.text = event.title
	$Info/Color.color = Color(event.color)
	if event.all_day:
		$Info/When.text = "%s – %s   All day" % [event.start_datetime.left(10), CalendarEvents.display_end_date(event)]
	else:
		$Info/When.text = "%s – %s" % [event.start_datetime.left(16).replace("T", " "), event.end_datetime.left(16).replace("T", " ")]
	$Info/Description.text = event.description
	popup_centered(Vector2i(430, 280))


func _on_action(action: StringName) -> void:
	if action == &"edit":
		hide()
		edit_requested.emit(event_id)
	elif action == &"delete":
		confirmation.dialog_text = "Delete “%s”?" % $Info/Name.text
		confirmation.popup_centered(Vector2i(380, 140))


func _delete() -> void:
	var problem := CalendarEvents.delete_event(event_id)
	if not problem.is_empty():
		confirmation.dialog_text = "Delete “%s”?\n%s" % [$Info/Name.text, problem]
		return
	confirmation.hide()
	hide()
