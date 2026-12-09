extends Control

var widget_type := ""
var preview_type := ""


func _draw() -> void:
	var appearance := ThemeManager.widget_appearance(widget_type)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(appearance.color)
	box.bg_color.a = float(appearance.opacity)
	box.set_corner_radius_all(int(appearance.radius))
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	var text := get_theme_color("font_color", "Label")
	var muted := text.lerp(box.bg_color, 0.25)
	if preview_type == "clock":
		draw_string(font, Vector2(14, 24), "September 2028", HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 12, muted)
		draw_string(font, Vector2(14, 63), "10:08:24", HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 27, text)
		draw_string(font, Vector2(14, 84), "Wednesday, 6 September", HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 11, text)
		draw_string(font, Vector2(14, size.y - 22), "Year progress    68%", HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 10, muted)
		draw_line(Vector2(14, size.y - 10), Vector2(size.x - 14, size.y - 10), muted.darkened(0.45), 4, true)
		draw_line(Vector2(14, size.y - 10), Vector2(14 + (size.x - 28) * 0.68, size.y - 10), muted, 4, true)
	elif preview_type == "calendar":
		draw_string(font, Vector2(14, 22), "February 2027", HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 14, text)
		var labels := ["M", "T", "W", "T", "F", "S", "S"]
		var width := (size.x - 28) / 7.0
		for column in 7:
			draw_string(font, Vector2(14 + width * column, 43), labels[column], HORIZONTAL_ALIGNMENT_CENTER, width, 10, muted)
		for index in 28:
			var x := 14 + width * (index % 7)
			var y := 62.0 + (index / 7) * 18.0
			draw_string(font, Vector2(x, y), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, width, 10, text)
	else:
		draw_string(font, Vector2(14, size.y * 0.5), "Coming soon", HORIZONTAL_ALIGNMENT_CENTER, size.x - 28, 14, muted)
