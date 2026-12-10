extends AcceptDialog

signal widget_requested(type_id: String)

const REGISTRY = preload("res://core/WidgetRegistry.gd")
const CARD = preload("res://ui/dialogs/library/WidgetCard.tscn")
const CARD_WIDTH := 250
const CARD_GAP := 12
var category := "All"
var card_entries: Array[Dictionary] = []
@onready var rows: GridContainer = $Content/Scroll/Cards
@onready var message: Label = $Content/Message
@onready var search: LineEdit = $Content/Search
@onready var categories: HFlowContainer = $Content/Categories


func _ready() -> void:
	get_ok_button().text = "Close"
	var names: Array[String] = ["All"]
	for entry in REGISTRY.WIDGETS:
		if not names.has(entry.category):
			names.append(entry.category)
	var group := ButtonGroup.new()
	for name in names:
		var button := Button.new()
		button.text = name
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = name == "All"
		button.pressed.connect(_select_category.bind(name))
		categories.add_child(button)
	for entry in REGISTRY.WIDGETS:
		_add_entry(entry)
	search.text_changed.connect(func(_query): _filter())
	$Content/Scroll.resized.connect(_fit_columns)
	ThemeManager.theme_changed.connect(_queue_focus_colors)
	_queue_focus_colors()
	_fit_columns()


func _queue_focus_colors() -> void:
	_update_focus_colors.call_deferred()


func _update_focus_colors() -> void:
	var color := Color(ThemeManager.values.colors.text)
	get_ok_button().add_theme_color_override("font_focus_color", color)
	for button in categories.get_children():
		button.add_theme_color_override("font_focus_color", color)
	for item in card_entries:
		item.card.get_node("Margin/Content/Add").add_theme_color_override("font_focus_color", color)


func _add_entry(entry: Dictionary) -> void:
	var card := CARD.instantiate()
	card.name = entry.id
	rows.add_child(card)
	var content := card.get_node("Margin/Content")
	content.get_node("Name").text = entry.name
	content.get_node("Description").text = entry.description
	var preview = content.get_node("Preview")
	preview.widget_type = entry.id
	preview.preview_type = entry.preview_type
	var add: Button = content.get_node("Add")
	add.disabled = not entry.available
	add.text = "Add Widget" if entry.available else "Coming soon"
	if entry.available:
		add.pressed.connect(_request_widget.bind(entry.id))
	card_entries.append({"entry": entry, "card": card})


func _select_category(value: String) -> void:
	category = value
	_filter()


func _filter() -> void:
	var query := search.text.strip_edges().to_lower()
	var count := 0
	for item in card_entries:
		var entry: Dictionary = item.entry
		var matches: bool = (category == "All" or entry.category == category) and (query.is_empty() or query in entry.name.to_lower() or query in entry.description.to_lower())
		item.card.visible = matches
		if matches:
			count += 1
	$Content/Empty.visible = count == 0
	$Content/Scroll.visible = count > 0
	$Content/Scroll.scroll_vertical = 0


func _fit_columns() -> void:
	var scroll := $Content/Scroll as ScrollContainer
	var width: float = scroll.size.x
	if scroll.get_v_scroll_bar().visible:
		width -= scroll.get_v_scroll_bar().size.x
	rows.columns = maxi(1, int((width + CARD_GAP) / (CARD_WIDTH + CARD_GAP)))


func _request_widget(type_id: String) -> void:
	widget_requested.emit(type_id)


func open_library() -> void:
	show_message("")
	search.clear()
	category = "All"
	categories.get_child(0).button_pressed = true
	_filter()
	var available: Vector2 = get_parent().get_viewport_rect().size
	var wanted := Vector2i(mini(800, maxi(300, int(available.x) - 24)), mini(620, maxi(300, int(available.y) - 48)))
	min_size = wanted
	popup_centered(wanted)
	call_deferred("_fit_after_open", wanted)


func _fit_after_open(wanted: Vector2i) -> void:
	await get_tree().process_frame
	if visible:
		size = wanted
		min_size = Vector2i(300, 250)


func show_message(text: String) -> void:
	message.text = text
	message.visible = not text.is_empty()
