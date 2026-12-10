extends HFlowContainer

signal color_changed(color: Color)

var _color := Color.TRANSPARENT


class Swatch extends BaseButton:
	var color: Color

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 14, color)
		if button_pressed:
			var ink := Color("#16212e") if color.srgb_to_linear().get_luminance() > 0.18 else Color.WHITE
			draw_arc(center, 12.5, 0, TAU, 48, ink, 2, true)
			var check := PackedVector2Array([center + Vector2(-6, 0), center + Vector2(-2, 4), center + Vector2(6, -4)])
			draw_polyline(check, ink, 2.5, true)
		if has_focus() or is_hovered():
			var ring := ThemeManager.readable_color(Color(ThemeManager.values.colors.accent if has_focus() else ThemeManager.values.colors.secondary_text), Color(ThemeManager.values.colors.dialog_surface), 3.0)
			draw_arc(center, 15.5, 0, TAU, 48, ring, 1.5, true)


func get_color() -> Color:
	return _color


func set_color(value: Color) -> bool:
	for swatch in get_children():
		if swatch.color == value:
			swatch.button_pressed = true
			_update_color(value)
			return true
	return false


# Keys are display names, values are Colors. Dictionary order is display order.
func set_palette(colors: Dictionary) -> bool:
	for label in colors:
		if not label is String or not colors[label] is Color:
			return false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	for label in colors:
		var swatch := Swatch.new()
		swatch.color = colors[label]
		swatch.tooltip_text = label
		swatch.custom_minimum_size = Vector2(32, 32)
		swatch.focus_mode = Control.FOCUS_ALL
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.pressed.connect(_update_color.bind(swatch.color))
		add_child(swatch)
	if colors.is_empty():
		_update_color(Color.TRANSPARENT)
	elif not set_color(_color):
		set_color(get_child(0).color)
	return true


func _update_color(value: Color) -> void:
	if _color != value:
		_color = value
		color_changed.emit(value)
