extends Control

signal interaction_finished
signal edit_target(frame: Control)

const EDGE_SIZE := 10.0

var editing := false
var dragging := false
var resizing := false
var drag_offset := Vector2.ZERO
var resize_edges := Vector2i.ZERO
var resize_start := Rect2()
var resize_mouse_start := Vector2.ZERO
var grid: Control
var snap_enabled := true
var instance_id := 0
var widget_type_id := ""
var widget_settings: Dictionary = {}
var interaction_start := Rect2()

@onready var edit_overlay: Control = $EditOverlay
@onready var size_hint: Label = $EditOverlay/SizeHint
@onready var content: Control = $Content
@onready var background: Panel = $Background


func _ready() -> void:
	get_parent().resized.connect(clamp_to_workspace)
	background.add_theme_stylebox_override("panel", background.get_theme_stylebox("panel").duplicate())


func default_settings() -> Dictionary:
	var defaults := {"appearance": ThemeManager.widget_appearance(widget_type_id), "content": {}}
	if content.get_child_count() > 0 and content.get_child(0).has_method("default_content_settings"):
		defaults.content = content.get_child(0).default_content_settings()
	return defaults


func apply_settings(settings: Dictionary) -> void:
	var defaults := default_settings()
	var appearance: Dictionary = defaults.appearance.duplicate()
	if settings.get("appearance") is Dictionary:
		appearance.merge(settings.appearance, true)
	var color_text = appearance.get("color")
	var color := Color.from_string(color_text, Color("#303f4f")) if color_text is String else Color("#303f4f")
	var opacity = appearance.get("opacity", 1.0)
	var radius = appearance.get("radius", 12)
	color.a = clampf(float(opacity), 0.2, 1.0) if opacity is int or opacity is float else 1.0
	var corner := clampi(int(radius), 0, 30) if radius is int or radius is float else 12
	var composite := Color(ThemeManager.values.colors.app_background).lerp(Color(color.r, color.g, color.b), color.a)
	var foreground := ThemeManager.readable_color(Color(appearance.text), composite)
	var secondary := ThemeManager.readable_color(Color(appearance.secondary_text), composite)
	var accent := ThemeManager.readable_color(Color(appearance.accent), composite, 3.0)
	var local_theme: Theme = ThemeManager.current_theme.duplicate()
	local_theme.set_color("font_color", "Label", foreground)
	local_theme.set_color("font_color", "MutedLabel", secondary)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		local_theme.set_color(state, "Button", foreground)
	var style := background.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = color
	style.set_corner_radius_all(corner)
	if content.get_child_count() > 0:
		var widget = content.get_child(0)
		if widget.has_node("Margin"):
			widget.get_node("Margin").theme = local_theme
		if widget is PanelContainer and not widget.get_theme_stylebox("panel") is StyleBoxEmpty:
			widget.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		if widget.has_method("apply_content_settings"):
			widget.apply_content_settings(settings.get("content", {}) if settings.get("content", {}) is Dictionary else {})
		if widget.has_method("apply_widget_appearance"):
			widget.apply_widget_appearance(foreground, secondary, accent, composite)


func set_editing(enabled: bool) -> void:
	editing = enabled
	if content.get_child_count() > 0 and content.get_child(0).has_method("set_layout_editing"):
		content.get_child(0).set_layout_editing(enabled)
	dragging = false
	resizing = false
	edit_overlay.visible = enabled
	size_hint.visible = false
	if grid:
		grid.clear_guides()
	if enabled:
		edit_overlay.update_cursor(edit_overlay.get_local_mouse_position())


func edges_at(point: Vector2) -> Vector2i:
	var edges := Vector2i.ZERO
	if point.x < EDGE_SIZE:
		edges.x = -1
	elif point.x >= size.x - EDGE_SIZE:
		edges.x = 1
	if point.y < EDGE_SIZE:
		edges.y = -1
	elif point.y >= size.y - EDGE_SIZE:
		edges.y = 1
	return edges


func cursor_for_position(point: Vector2) -> Control.CursorShape:
	if not editing:
		return Control.CURSOR_ARROW
	if dragging:
		return Control.CURSOR_MOVE
	var edges := resize_edges if resizing else edges_at(point)
	if edges.x != 0 and edges.y != 0:
		return Control.CURSOR_FDIAGSIZE if edges.x == edges.y else Control.CURSOR_BDIAGSIZE
	if edges.x != 0:
		return Control.CURSOR_HSIZE
	if edges.y != 0:
		return Control.CURSOR_VSIZE
	return Control.CURSOR_MOVE


func _on_edit_overlay_gui_input(event: InputEvent) -> void:
	if not editing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			edit_target.emit(self)
			interaction_start = Rect2(position, size)
			resize_edges = edges_at(event.position)
			resizing = resize_edges != Vector2i.ZERO
			dragging = not resizing
			var mouse: Vector2 = position + event.position
			if resizing:
				resize_start = Rect2(position, size)
				resize_mouse_start = mouse
				_update_size_hint()
			else:
				drag_offset = mouse - position
		else:
			var changed := (dragging or resizing) and Rect2(position, size) != interaction_start
			dragging = false
			resizing = false
			size_hint.visible = false
			grid.clear_guides()
			if changed:
				interaction_finished.emit()
		edit_overlay.update_cursor(edit_overlay.get_local_mouse_position())
		accept_event()
	elif event is InputEventMouseMotion:
		edit_overlay.update_cursor(event.position)
		var mouse: Vector2 = position + event.position
		if resizing:
			if _resize_from_delta(mouse - resize_mouse_start):
				_update_size_hint()
			accept_event()
		elif dragging:
			_move_to(mouse - drag_offset)
			accept_event()


func _move_to(target: Vector2) -> void:
	var maximum := ((get_parent() as Control).size - size).max(Vector2.ZERO)
	var raw := Rect2(target, size)
	position = Vector2(
		grid.resolve_axis(self, 0, target.x, 0, maximum.x, true, raw, snap_enabled),
		grid.resolve_axis(self, 1, target.y, 0, maximum.y, true, raw, snap_enabled)
	)


func align_to_grid() -> void:
	var bounds: Vector2 = get_parent().size
	var minimum := _minimum_widget_size()
	var aligned_size := size
	var aligned_position := position
	for axis in 2:
		aligned_size[axis] = grid.snap_axis(size[axis], minimum[axis], bounds[axis], 0)
		aligned_position[axis] = grid.snap_axis(position[axis], 0, maxf(0, bounds[axis] - aligned_size[axis]), grid.GRID_ORIGIN[axis])
	size = aligned_size
	position = aligned_position


func _minimum_widget_size() -> Vector2:
	var minimum := custom_minimum_size.max(Vector2.ONE)
	for child in content.get_children():
		if child is Control:
			minimum = minimum.max(child.get_combined_minimum_size())
	return minimum


func _resize_from_delta(delta: Vector2) -> bool:
	var bounds: Vector2 = (get_parent() as Control).size
	var minimum := _minimum_widget_size()
	var start := resize_start.position
	var end := resize_start.end
	for axis in 2:
		if resize_edges[axis] < 0:
			start[axis] = grid.resolve_axis(self, axis, start[axis] + delta[axis], 0, maxf(0, end[axis] - minimum[axis]), false, resize_start, snap_enabled)
		elif resize_edges[axis] > 0:
			end[axis] = grid.resolve_axis(self, axis, end[axis] + delta[axis], start[axis] + minimum[axis], maxf(bounds[axis], start[axis] + minimum[axis]), false, resize_start, snap_enabled)
	var new_size := end - start
	if position == start and size == new_size:
		return false
	position = start
	size = new_size
	return true


func _update_size_hint() -> void:
	size_hint.text = "%d × %d" % [roundi(size.x), roundi(size.y)]
	var hint_size := size_hint.get_combined_minimum_size()
	size_hint.size = hint_size
	var workspace_size: Vector2 = (get_parent() as Control).size
	var gap := 8.0
	var target := Vector2(position.x + size.x + gap, position.y)
	if target.x + hint_size.x > workspace_size.x:
		target.x = position.x - hint_size.x - gap
	if target.x < 0:
		target.x = position.x
		target.y = position.y + size.y + gap
		if target.y + hint_size.y > workspace_size.y:
			target.y = position.y - hint_size.y - gap
	target = target.clamp(Vector2.ZERO, (workspace_size - hint_size).max(Vector2.ZERO))
	size_hint.position = target - position
	size_hint.visible = true


func clamp_to_workspace() -> void:
	var workspace := get_parent() as Control
	if workspace == null:
		return
	var minimum := _minimum_widget_size()
	if workspace.size.x >= minimum.x:
		size.x = minf(size.x, workspace.size.x)
	if workspace.size.y >= minimum.y:
		size.y = minf(size.y, workspace.size.y)
	var maximum := (workspace.size - size).max(Vector2.ZERO)
	position = position.clamp(Vector2.ZERO, maximum)
