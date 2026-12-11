extends ConfirmationDialog

const CalendarDate = preload("res://core/CalendarDate.gd")
const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
const PRIORITIES := ["none", "low", "medium", "high"]
var list_id := ""
var task_id := ""
@onready var title_input: LineEdit = $Scroll/Form/Title
@onready var due = $Scroll/Form/DueRow/DueDate
@onready var priority: OptionButton = $Scroll/Form/Priority
@onready var message: Label = $Scroll/Form/Error


func _ready() -> void:
	get_ok_button().theme_type_variation = &"PrimaryButton"
	for value in PRIORITIES: priority.add_item(value.capitalize())
	$Scroll/Form/DueRow/Clear.pressed.connect(func(): due.field.clear())
	due.field.text_changed.connect(func(value):
		if value.strip_edges().is_empty():
			due.field.remove_theme_color_override("font_color")
			due.field.tooltip_text = "")
	confirmed.connect(_save)
	canceled.connect(hide)
	close_requested.connect(hide)


func open_for(current_list: String, task: Dictionary) -> void:
	list_id = current_list
	task_id = task.id
	title_input.text = task.title
	var date: String = task.get("due_date", "")
	if date.is_empty():
		due.field.clear()
	else:
		due.set_date(date)
	priority.select(maxi(0, PRIORITIES.find(task.get("priority", "none"))))
	message.hide()
	DialogLayout.open(self, Vector2i(420, 300))
	title_input.grab_focus()


func _save() -> void:
	var date: String = due.field.text.strip_edges()
	if title_input.text.strip_edges().is_empty():
		message.text = "Enter a task title."
	elif not date.is_empty() and not CalendarDate.is_valid(date):
		message.text = "Enter a valid due date in YYYY-MM-DD format."
	elif not TaskStore.edit_details(list_id, task_id, title_input.text, date, PRIORITIES[priority.selected]):
		message.text = "The task could not be updated."
	else:
		hide()
		return
	message.show()

