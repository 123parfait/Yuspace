extends Control

var item := {}

func _draw() -> void:
	if item.is_empty(): return
	var bg := Color(item.icon_color)
	var ink := readable_ink(bg)
	var center := size / 2.0
	var radius := minf(size.x, size.y) * 0.45
	draw_circle(center, radius, bg)
	var kind: String = item.icon_type
	var value: String = item.icon_value
	if kind == "builtin":
		if value == "globe":
			draw_arc(center, radius * 0.55, 0, TAU, 24, ink, 1.5, true)
			draw_line(center + Vector2(-radius * 0.5, 0), center + Vector2(radius * 0.5, 0), ink, 1.5, true)
			draw_line(center + Vector2(0, -radius * 0.5), center + Vector2(0, radius * 0.5), ink, 1.5, true)
		elif value == "star":
			var points := PackedVector2Array()
			for i in 10:
				var r := radius * (0.55 if i % 2 == 0 else 0.24)
				points.append(center + Vector2.from_angle(-PI / 2 + i * PI / 5) * r)
			points.append(points[0])
			draw_polyline(points, ink, 1.5, true)
		else:
			draw_line(center + Vector2(-radius * 0.45, radius * 0.35), center + Vector2(radius * 0.45, -radius * 0.35), ink, 2, true)
			draw_arc(center + Vector2(-radius * 0.25, radius * 0.2), radius * 0.27, 0.3, PI + 0.3, 12, ink, 1.5, true)
			draw_arc(center + Vector2(radius * 0.25, -radius * 0.2), radius * 0.27, PI + 0.3, TAU + 0.3, 12, ink, 1.5, true)
	else:
		var letters: String = value if kind == "initials" else item.title.substr(0, 1).to_upper()
		var font := get_theme_default_font()
		var font_size := maxi(10, roundi(radius * 0.8))
		draw_string(font, Vector2(0, center.y + font.get_ascent(font_size) / 2), letters, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, ink)
	if item.get("type", "url") != "url":
		var marker: String = {"file": "D", "folder": "F", "application": "A"}.get(item.type, "")
		var font := get_theme_default_font()
		draw_string(font, Vector2(size.x - 12, size.y - 2), marker, HORIZONTAL_ALIGNMENT_CENTER, 10, 9, ink)


static func readable_ink(bg: Color) -> Color:
	var ink := ThemeManager.readable_color(Color.WHITE, bg)
	if ThemeManager.contrast_ratio(ink, bg) < 4.5:
		ink = Color.BLACK if ThemeManager.contrast_ratio(Color.BLACK, bg) >= ThemeManager.contrast_ratio(Color.WHITE, bg) else Color.WHITE
	return ink
