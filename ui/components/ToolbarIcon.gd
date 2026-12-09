extends Button

@export_enum("Add", "Edit", "Settings") var symbol := 0


func _draw() -> void:
	var color_name := "font_disabled_color" if disabled else ("font_hover_color" if is_hovered() else "font_color")
	var ink := get_theme_color(color_name, "Button")
	var center := size * 0.5
	if symbol == 0:
		draw_line(center + Vector2(-7, 0), center + Vector2(7, 0), ink, 1.8, true)
		draw_line(center + Vector2(0, -7), center + Vector2(0, 7), ink, 1.8, true)
	elif symbol == 1:
		draw_rect(Rect2(center + Vector2(-7, -7), Vector2(14, 14)), ink, false, 1.6, true)
		draw_line(center + Vector2(0, -7), center + Vector2(0, 7), ink, 1.6, true)
		draw_line(center + Vector2(-7, 0), center + Vector2(7, 0), ink, 1.6, true)
	else:
		draw_arc(center, 5.5, 0, TAU, 32, ink, 1.6, true)
		draw_arc(center, 1.8, 0, TAU, 16, ink, 1.5, true)
		for i in 8:
			var direction := Vector2.from_angle(TAU * i / 8.0)
			draw_line(center + direction * 6.5, center + direction * 9.0, ink, 1.8, true)
