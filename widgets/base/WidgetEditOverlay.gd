extends Panel

const HANDLE_SIZE := 6.0


func _draw() -> void:
	var points := [
		Vector2(0, 0), Vector2(size.x / 2.0, 0), Vector2(size.x, 0),
		Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0),
		Vector2(0, size.y), Vector2(size.x / 2.0, size.y), size
	]
	for point in points:
		var center: Vector2 = point.clamp(Vector2.ONE * HANDLE_SIZE / 2.0, size - Vector2.ONE * HANDLE_SIZE / 2.0)
		draw_rect(Rect2(center - Vector2.ONE * HANDLE_SIZE / 2.0, Vector2.ONE * HANDLE_SIZE), Color(0.65, 0.84, 1.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _ready() -> void:
	mouse_entered.connect(_update_hover_cursor)


func _update_hover_cursor() -> void:
	update_cursor(get_local_mouse_position())


func update_cursor(at_position: Vector2) -> void:
	var desired: Control.CursorShape = get_parent().cursor_for_position(at_position)
	if mouse_default_cursor_shape != desired:
		mouse_default_cursor_shape = desired
