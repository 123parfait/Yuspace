extends Control

const MarkdownRenderer = preload("res://widgets/smart_notes/MarkdownRenderer.gd")
const SAMPLE := "# A small experiment\n\nClick a paragraph to edit **Markdown**.\n\n- First idea\n- Another idea"

var markdown := SAMPLE
var blocks: PackedStringArray = []
var block_nodes: Array[Dictionary] = []
var active := -1
var foreground := Color.WHITE
var secondary := Color.WHITE
var accent := Color.WHITE
@onready var card: PanelContainer = $Center/Card
@onready var mode: OptionButton = $Center/Card/Margin/Content/Header/Mode
@onready var source: TextEdit = $Center/Card/Margin/Content/Source
@onready var reading: RichTextLabel = $Center/Card/Margin/Content/Reading
@onready var live_scroll: ScrollContainer = $Center/Card/Margin/Content/LiveScroll
@onready var container: VBoxContainer = $Center/Card/Margin/Content/LiveScroll/Blocks


func _ready() -> void:
	mode.add_item("Source")
	mode.add_item("Reading")
	mode.add_item("Live Preview")
	source.text = markdown
	source.text_changed.connect(func(): markdown = source.text)
	mode.item_selected.connect(_select_mode)
	$Center/Card/Margin/Content/Header/Copy.pressed.connect(func(): DisplayServer.clipboard_set(markdown))
	ThemeManager.theme_changed.connect(_apply_theme)
	_apply_theme()


func _apply_theme() -> void:
	theme = ThemeManager.current_theme
	$Background.color = Color(ThemeManager.values.colors.app_background)
	var appearance := ThemeManager.widget_appearance("smart_notes")
	var background := Color(appearance.color)
	foreground = ThemeManager.readable_color(Color(appearance.text), background)
	secondary = ThemeManager.readable_color(Color(appearance.secondary_text), background)
	accent = ThemeManager.readable_color(Color(appearance.accent), background)
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.bg_color.a = float(appearance.opacity)
	style.set_corner_radius_all(int(appearance.radius))
	card.add_theme_stylebox_override("panel", style)
	$Center/Card/Margin/Content/Header/Title.add_theme_color_override("font_color", foreground)
	$Center/Card/Margin/Content/Notice.add_theme_color_override("font_color", secondary)
	_configure_editor(source)
	_render(reading, markdown)
	for item in block_nodes:
		_configure_editor(item.editor)
		_render(item.reader, blocks[item.index])


func _configure_editor(editor: TextEdit) -> void:
	editor.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	editor.add_theme_color_override("font_color", foreground)
	editor.add_theme_color_override("caret_color", foreground)


func _render(label: RichTextLabel, raw: String) -> void:
	MarkdownRenderer.render(label, raw, foreground, secondary, accent, 14)


func _select_mode(index: int) -> void:
	if active >= 0:
		_leave_block(active)
	source.visible = index == 0
	reading.visible = index == 1
	live_scroll.visible = index == 2
	if index == 0:
		if source.text != markdown:
			source.text = markdown
	elif index == 1:
		_render(reading, markdown)
	else:
		_build_blocks()


func _build_blocks() -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	block_nodes.clear()
	blocks = markdown.split("\n\n", true)
	for index in blocks.size():
		var holder := VBoxContainer.new()
		holder.name = "Block%d" % index
		container.add_child(holder)
		var reader := RichTextLabel.new()
		reader.name = "Rendered"
		reader.fit_content = true
		reader.scroll_active = false
		reader.custom_minimum_size.y = 24
		reader.mouse_filter = Control.MOUSE_FILTER_STOP
		reader.focus_mode = Control.FOCUS_ALL
		reader.tooltip_text = "Click or press Enter to edit this paragraph"
		holder.add_child(reader)
		var editor := TextEdit.new()
		editor.name = "Editor"
		editor.visible = false
		editor.custom_minimum_size.y = 48
		editor.scroll_fit_content_height = true
		editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		editor.text = blocks[index]
		holder.add_child(editor)
		_configure_editor(editor)
		_render(reader, blocks[index])
		block_nodes.append({"index": index, "reader": reader, "editor": editor})
		reader.gui_input.connect(_reader_input.bind(index))
		editor.gui_input.connect(_list_input.bind(index))
		editor.text_changed.connect(_block_changed.bind(index))
		editor.focus_exited.connect(_leave_block.bind(index))


func _reader_input(event: InputEvent, index: int) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_enter_block(index)


func _enter_block(index: int) -> void:
	if active >= 0 and active != index:
		_leave_block(active)
	active = index
	var item := block_nodes[index]
	item.reader.hide()
	item.editor.show()
	item.editor.grab_focus()
	var last: int = item.editor.get_line_count() - 1
	item.editor.set_caret_line(last)
	item.editor.set_caret_column(item.editor.get_line(last).length())


func _leave_block(index: int) -> void:
	if active != index or index >= block_nodes.size():
		return
	active = -1
	var item := block_nodes[index]
	blocks[index] = item.editor.text
	markdown = "\n\n".join(blocks)
	_render(item.reader, blocks[index])
	item.editor.hide()
	item.reader.show()


func _block_changed(index: int) -> void:
	blocks[index] = block_nodes[index].editor.text
	markdown = "\n\n".join(blocks)


func _list_input(event: InputEvent, index: int) -> void:
	var editor: TextEdit = block_nodes[index].editor
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode not in [KEY_ENTER, KEY_KP_ENTER] or event.ctrl_pressed or event.alt_pressed or event.shift_pressed or editor.has_selection():
		return
	var line := editor.get_caret_line()
	if editor.get_caret_column() != editor.get_line(line).length():
		return
	var regex := RegEx.new()
	regex.compile("^(\\s*)([-+*]|[0-9]+[.)]) +(?:\\[([ xX])\\] +)?(.+)$")
	var found := regex.search(editor.get_line(line))
	if found == null:
		return
	var marker := found.get_string(2)
	if marker not in ["-", "+", "*"]:
		marker = str(int(marker.left(marker.length() - 1)) + 1) + marker.right(1)
	var prefix := found.get_string(1) + marker + " "
	if not found.get_string(3).is_empty():
		prefix += "[ ] "
	var old_lines := editor.get_line_count()
	editor.begin_complex_operation()
	_finish_list_input.call_deferred(editor, line, old_lines, prefix)


func _finish_list_input(editor: TextEdit, line: int, old_lines: int, prefix: String) -> void:
	if not is_instance_valid(editor):
		return
	if editor.get_line_count() == old_lines + 1 and editor.get_caret_line() == line + 1 and editor.get_caret_column() == 0:
		editor.insert_text_at_caret(prefix)
	editor.end_complex_operation()
