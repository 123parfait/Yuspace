extends RefCounted

# Use the RichTextLabel stack API and add_text exclusively: user content is
# never interpreted as BBCode, URLs, HTML, resources, or executable code.
static func render(output: RichTextLabel, source: String, text: Color, muted: Color, accent: Color, font_size: int) -> void:
	output.clear()
	output.add_theme_color_override("default_color", text)
	output.add_theme_font_size_override("normal_font_size", font_size)
	var fenced := false
	var lines := source.split("\n", true)
	for index in lines.size():
		var line: String = lines[index]
		var stripped := line.strip_edges()
		if stripped.begins_with("```"):
			fenced = not fenced
		elif fenced:
			output.push_color(accent)
			output.push_mono()
			output.add_text(line)
			output.pop()
			output.pop()
		else:
			_render_line(output, line, muted, font_size)
		if index < lines.size() - 1:
			output.add_text("\n")


static func _render_line(output: RichTextLabel, line: String, muted: Color, font_size: int) -> void:
	var text := line.strip_edges()
	var size := 0
	if text.begins_with("### "):
		size = font_size + 3
		text = text.substr(4)
	elif text.begins_with("## "):
		size = font_size + 6
		text = text.substr(3)
	elif text.begins_with("# "):
		size = font_size + 9
		text = text.substr(2)
	if size:
		output.push_font_size(size)
		output.push_bold()
	elif text.begins_with("> "):
		output.push_color(muted)
		output.add_text("│ ")
		text = text.substr(2)
	elif text in ["---", "***", "___"]:
		output.add_text("────────────────")
		return
	else:
		var list := RegEx.new()
		list.compile("^([-+*]|[0-9]+[.)]) +(.+)$")
		var found := list.search(text)
		if found:
			var marker := found.get_string(1)
			text = found.get_string(2)
			if text.begins_with("[ ] "):
				output.add_text("☐ ")
				text = text.substr(4)
			elif text.begins_with("[x] ") or text.begins_with("[X] "):
				output.add_text("☑ ")
				text = text.substr(4)
			else:
				output.add_text(("•" if marker in ["-", "+", "*"] else marker) + " ")
	_inline(output, text)
	if size:
		output.pop()
		output.pop()
	elif line.strip_edges().begins_with("> "):
		output.pop()


static func _inline(output: RichTextLabel, text: String) -> void:
	var pattern := RegEx.new()
	pattern.compile("(\\*\\*[^*]+\\*\\*|__[^_]+__|~~[^~]+~~|`[^`]+`|\\*[^*]+\\*|_[^_]+_)")
	var cursor := 0
	for match_result in pattern.search_all(text):
		output.add_text(text.substr(cursor, match_result.get_start() - cursor))
		var token := match_result.get_string()
		var double := token.begins_with("**") or token.begins_with("__") or token.begins_with("~~")
		if token.begins_with("~~"):
			output.push_strikethrough()
		elif double:
			output.push_bold()
		elif token.begins_with("`"):
			output.push_mono()
		else:
			output.push_italics()
		output.add_text(token.substr(2, token.length() - 4) if double else token.substr(1, token.length() - 2))
		output.pop()
		cursor = match_result.get_end()
	output.add_text(text.substr(cursor))
