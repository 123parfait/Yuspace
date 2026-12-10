extends BaseButton

const TRACK_SIZE := Vector2(44, 24)


func _draw() -> void:
	var track := Rect2((size - TRACK_SIZE) / 2, TRACK_SIZE)
	var fill := get_theme_color("accent", "ToggleSwitch") if button_pressed else Color(ThemeManager.values.colors.border)
	var thumb := ThemeManager.readable_color(Color(ThemeManager.values.colors.text), fill, 3.0)
	if disabled:
		fill = fill.darkened(0.35)
		thumb = ThemeManager.readable_color(Color(ThemeManager.values.colors.secondary_text), fill, 3.0)
	elif is_hovered():
		fill = fill.lightened(0.14)
	if has_focus():
		_draw_pill(track.grow(2), ThemeManager.readable_color(Color(ThemeManager.values.colors.accent), Color(ThemeManager.values.colors.dialog_surface), 3.0))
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
