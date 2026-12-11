extends RefCounted


static func semantic_color(kind: String, background: Color) -> Color:
	var color := Color("#cd777b") if kind in ["high", "overdue"] else (Color("#d7a865") if kind == "medium" else Color("#83b897"))
	return ThemeManager.readable_color(color, background, 4.5)
