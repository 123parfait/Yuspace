extends BaseButton

const TRACK_SIZE := Vector2(44, 24)
const ACCENT := Color(0.48, 0.64, 0.86)


func _draw() -> void:
	var track := Rect2((size - TRACK_SIZE) / 2, TRACK_SIZE)
	var fill := ACCENT if button_pressed else Color("#384858")
	var thumb := Color("#f2f6fa")
	if disabled:
		fill = fill.darkened(0.35)
		thumb = Color("#85909a")
	elif is_hovered():
		fill = fill.lightened(0.14)
	if has_focus():
		_draw_pill(track.grow(2), Color("#c6e3ff"))
	_draw_pill(track, fill)
	var x := track.end.x - 12 if button_pressed else track.position.x + 12
	draw_circle(Vector2(x, track.get_center().y), 9, thumb)


func _draw_pill(rect: Rect2, color: Color) -> void:
	var radius := rect.size.y / 2
	var left := rect.position + Vector2(radius, radius)
	var right := Vector2(rect.end.x - radius, left.y)
	draw_circle(left, radius, color)
	draw_circle(right, radius, color)
	draw_rect(Rect2(left.x, rect.position.y, right.x - left.x, rect.size.y), color)
