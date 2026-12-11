extends Node

signal theme_changed

const BASE_THEME = preload("res://assets/themes/DesktopTheme.tres")
const PICKER_THEME = preload("res://assets/themes/PickerPopupTheme.tres")
const DEFAULT_PATH := "res://assets/themes/default_theme.json"
const THEMES_PATH := "user://themes"
const MAX_FILE_SIZE := 65536
const APP_VERSION := [0, 1, 0]
const SETTINGS_PATH := "user://settings.json"
const JsonFile = preload("res://core/JsonFile.gd")
var defaults: Dictionary
var values: Dictionary
var current_theme: Theme
var current_id := "builtin"
var widget_color_overridden := false
var theme_overrides: Dictionary = {}
var settings: Dictionary = {}
var settings_error := ""

func widget_appearance(type_id: String) -> Dictionary:
	var appearance: Dictionary = values.widget.duplicate()
	if not widget_color_overridden:
		appearance.color = defaults.builtin_widget_colors.get(type_id, appearance.color)
	appearance["text"] = values.colors.text
	appearance["secondary_text"] = values.colors.secondary_text
	appearance["accent"] = values.colors.accent
	if current_id == "builtin":
		appearance.merge(defaults.get("builtin_widget_appearances", {}).get(type_id, {}), true)
	for key in ["text", "secondary_text", "accent"]:
		if theme_overrides.get("widget", {}).has(key):
			appearance[key] = theme_overrides.widget[key]
	appearance.merge(theme_overrides.get("widgets", {}).get(type_id, {}), true)
	return appearance


func contrast_ratio(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func readable_color(preferred: Color, background: Color, minimum := 4.5) -> Color:
	if contrast_ratio(preferred, background) >= minimum:
		return preferred
	var dark := Color("#17232c")
	var light := Color("#f6f7f9")
	return dark if contrast_ratio(dark, background) >= contrast_ratio(light, background) else light


func picker_theme() -> Theme:
	var result := current_theme.duplicate() as Theme
	for type in PICKER_THEME.get_type_list():
		for state in PICKER_THEME.get_stylebox_list(type):
			var style := PICKER_THEME.get_stylebox(state, type).duplicate() as StyleBoxFlat
			var key := "dialog_surface" if type == "PopupPanel" else "input_surface"
			if state == "hover":
				style.bg_color = Color(values.controls.hover)
			elif state in ["pressed", "hover_pressed"]:
				style.bg_color = Color(values.controls.pressed)
			else:
				style.bg_color = Color(values.colors[key])
			result.set_stylebox(state, type, style)
	return result


func _ready() -> void:
	defaults = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_PATH))
	apply_builtin()
	if RecoveryGate.blocked:
		settings_error = "Recovery is required; settings access is blocked."
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(THEMES_PATH))
	_load_settings()


func apply_builtin() -> void:
	values = defaults.duplicate(true)
	current_theme = BASE_THEME
	current_id = "builtin"
	widget_color_overridden = false
	theme_overrides = {}
	theme_changed.emit()


func apply_theme(id: String) -> bool:
	if RecoveryGate.blocked: return false
	if id.is_empty() or id.length() > 64:
		apply_builtin()
		return false
	for c in id:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			apply_builtin()
			return false
	var path := THEMES_PATH.path_join(id)
	var manifest = _read_json(path.path_join("manifest.json"))
	var data = _read_json(path.path_join("theme.json"))
	if not _valid_manifest(manifest, id) or not _valid_values(data):
		push_warning("Invalid or incompatible theme: " + id)
		apply_builtin()
		return false
	var merged := defaults.duplicate(true)
	for section in data:
		if section != "widgets":
			merged[section].merge(data[section], true)
	values = merged
	current_theme = _build_theme(merged, data)
	current_id = id
	widget_color_overridden = data.get("widget", {}).has("color")
	theme_overrides = data.duplicate(true)
	theme_changed.emit()
	return true


func _load_settings() -> void:
	if RecoveryGate.blocked: return
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var data = _read_json(SETTINGS_PATH)
	if not data is Dictionary or not data.get("theme_id", "builtin") is String:
		settings_error = "Cannot read settings.json. Original file has been preserved."
		push_warning(settings_error)
		return
	settings = data
	var saved: String = settings.get("theme_id", "builtin")
	if saved != "builtin" and not apply_theme(saved):
		push_warning("Saved theme is unavailable; using the built-in theme.")


func inspect_theme(path: String, expected_id := "") -> Dictionary:
	if RecoveryGate.blocked: return {"error": "Recovery is required."}
	var manifest = _read_json(path.path_join("manifest.json"))
	var data = _read_json(path.path_join("theme.json"))
	if not manifest is Dictionary or not manifest.get("id") is String:
		return {"error": "Missing or invalid manifest.json."}
	var id: String = manifest.id
	if not _safe_id(id) or id == "builtin" or (not expected_id.is_empty() and id != expected_id):
		return {"error": "Invalid theme ID or directory name."}
	if not _valid_manifest(manifest, id):
		return {"error": "Invalid manifest or incompatible version."}
	if not _valid_values(data):
		return {"error": "Invalid theme.json or unsupported field."}
	var merged := defaults.duplicate(true)
	for section in data:
		if section != "widgets":
			merged[section].merge(data[section], true)
	return {"id": id, "manifest": manifest, "values": merged, "overrides": data}


func _safe_id(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	for c in id:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			return false
	return true


func list_themes() -> Array[Dictionary]:
	if RecoveryGate.blocked: return []
	var result: Array[Dictionary] = [{"id": "builtin", "manifest": {"name": "YUSPACE Default",
		"author": "YUSPACE", "version": "0.1.0", "description": "The built-in dark theme."},
		"values": defaults.duplicate(true)}]
	var dir := DirAccess.open(THEMES_PATH)
	if dir == null:
		return result
	var names := dir.get_directories()
	names.sort()
	for name in names:
		if name.begins_with("."):
			continue
		var entry := inspect_theme(THEMES_PATH.path_join(name), name)
		if entry.has("error"):
			entry["id"] = name
		result.append(entry)
	return result


func select_theme(id: String) -> String:
	if not settings_error.is_empty():
		return settings_error
	var entry := {}
	if id != "builtin":
		entry = inspect_theme(THEMES_PATH.path_join(id), id) if _safe_id(id) else {"error": "Invalid theme ID."}
		if entry.has("error"):
			return entry.error
	var updated := settings.duplicate(true)
	updated["theme_id"] = id
	var error := JsonFile.replace(SETTINGS_PATH, updated)
	if error != OK:
		return "Could not save settings: " + error_string(error)
	settings = updated
	if id == "builtin":
		apply_builtin()
	else:
		values = entry.values
		current_theme = _build_theme(entry.values, entry.overrides)
		current_id = id
		widget_color_overridden = entry.overrides.get("widget", {}).has("color")
		theme_overrides = entry.overrides.duplicate(true)
		theme_changed.emit()
	return ""


func import_theme(source: String) -> String:
	if RecoveryGate.blocked: return "Recovery is required."
	var source_dir := DirAccess.open(source)
	if source_dir == null:
		return "Cannot open the selected folder."
	if source_dir.is_link("manifest.json") or source_dir.is_link("theme.json"):
		return "Theme data files cannot be links."
	for name in source_dir.get_files():
		if name not in ["manifest.json", "theme.json", "preview.png", "README.md"] or source_dir.is_link(name):
			return "The folder contains a disallowed file or link: " + name
	if not source_dir.get_directories().is_empty():
		return "Theme folders cannot contain subfolders."
	var entry := inspect_theme(source)
	if entry.has("error"):
		return entry.error
	var dest := THEMES_PATH.path_join(entry.id)
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dest)) or FileAccess.file_exists(dest):
		return "A theme with this ID already exists."
	# Only validated JSON data is installed, via a unique temporary directory.
	var staging := THEMES_PATH.path_join(".import-" + Crypto.new().generate_random_bytes(12).hex_encode())
	var root := DirAccess.open(THEMES_PATH)
	if root == null or root.make_dir(staging.get_file()) != OK:
		return "Cannot create a temporary theme directory."
	var error := OK
	for name in ["manifest.json", "theme.json"]:
		error = DirAccess.copy_absolute(ProjectSettings.globalize_path(source.path_join(name)), ProjectSettings.globalize_path(staging.path_join(name)))
		if error != OK:
			break
	if error == OK:
		var check := inspect_theme(staging, entry.id)
		if check.has("error"):
			error = ERR_INVALID_DATA
	if error == OK and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dest)) and not FileAccess.file_exists(dest):
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(staging), ProjectSettings.globalize_path(dest))
	else:
		if error == OK:
			error = ERR_ALREADY_EXISTS
	if error != OK:
		for name in ["manifest.json", "theme.json"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(staging.path_join(name)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(staging))
		return "Could not install theme: " + error_string(error)
	return ""


func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_SIZE:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return null
	return json.data


func _version(value: Variant) -> Array:
	if not value is String:
		return []
	var parts: PackedStringArray = value.split(".")
	if parts.size() != 3:
		return []
	var result := []
	for part in parts:
		if part.is_empty() or part.length() > 6:
			return []
		for c in part:
			if c not in "0123456789":
				return []
		result.append(int(part))
	return result


func _valid_manifest(data: Variant, id: String) -> bool:
	if not data is Dictionary or data.get("schema_version") != 1 or data.get("id") != id:
		return false
	for field in ["name", "author", "description"]:
		if not data.get(field) is String or data[field].length() > 512 or (field != "description" and data[field].is_empty()):
			return false
	var min_version := _version(data.get("min_app_version"))
	if min_version.is_empty() or _version(data.get("version")).is_empty():
		return false
	for i in 3:
		if min_version[i] != APP_VERSION[i]:
			return min_version[i] < APP_VERSION[i]
	return true


func _valid_values(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for section in data:
		if section == "widgets":
			if not data[section] is Dictionary or data[section].size() > 128:
				return false
			for id in data[section]:
				if not id is String or not _safe_id(id) or not _valid_widget_values(data[section][id]):
					return false
			continue
		if section == "widget":
			if not _valid_widget_values(data[section]):
				return false
			continue
		if section in ["builtin_widget_colors", "builtin_widget_appearances"] or not defaults.has(section) or not data[section] is Dictionary:
			return false
		for key in data[section]:
			if not defaults[section].has(key):
				return false
			var value = data[section][key]
			if section in ["colors", "controls"] or (section == "widget" and key == "color"):
				if not value is String or value.length() != 7 or not value.begins_with("#") or not Color.html_is_valid(value):
					return false
			else:
				if not (value is int or value is float) or not is_finite(value):
					return false
				var minimum := 0.2 if key == "opacity" else (10.0 if section == "font_sizes" else 0.0)
				var maximum := 1.0 if key == "opacity" else (48.0 if section == "font_sizes" else (30.0 if section == "radii" or key == "radius" else 48.0))
				if value < minimum or value > maximum or (key != "opacity" and value != floor(value)):
					return false
	return true


func _valid_widget_values(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in data:
		var value = data[key]
		if key in ["color", "text", "secondary_text", "accent"]:
			if not value is String or value.length() != 7 or not value.begins_with("#") or not Color.html_is_valid(value):
				return false
		elif key == "opacity":
			if not (value is int or value is float) or not is_finite(value) or value < 0.2 or value > 1.0:
				return false
		elif key == "radius":
			if not (value is int or value is float) or not is_finite(value) or value < 0 or value > 30 or value != floor(value):
				return false
		else:
			return false
	return true


func _build_theme(config: Dictionary, overrides: Dictionary) -> Theme:
	var result: Theme = BASE_THEME.duplicate()
	for type in BASE_THEME.get_type_list():
		for name in BASE_THEME.get_stylebox_list(type):
			var style := BASE_THEME.get_stylebox(name, type)
			if not style is StyleBoxFlat:
				continue
			var copy: StyleBoxFlat = style.duplicate()
			var color_key := ""
			if type in ["AcceptDialog", "Window"] or (type in ["PopupPanel", "PopupMenu"] and name == "panel"):
				color_key = "dialog_surface"
				if overrides.get("radii", {}).has("dialog"):
					copy.set_corner_radius_all(int(config.radii.dialog))
				if overrides.get("spacing", {}).has("dialog_padding") and type in ["AcceptDialog", "Window"]:
					copy.set_content_margin_all(config.spacing.dialog_padding)
			elif type == "PanelContainer" or (type.ends_with("ScrollBar") and name.begins_with("scroll")):
				color_key = "app_background"
			elif type in ["Button", "OptionButton", "LineEdit", "TextEdit", "CheckBox", "CheckButton", "SecondaryButton", "IconButton"]:
				color_key = "input_surface"
				if overrides.get("radii", {}).has("control"):
					copy.set_corner_radius_all(int(config.radii.control))
			if name in ["hover", "hover_pressed"] and color_key == "input_surface":
				if overrides.get("controls", {}).has("hover"):
					copy.bg_color = Color(config.controls.hover)
			elif name == "pressed" and color_key == "input_surface":
				if overrides.get("controls", {}).has("pressed"):
					copy.bg_color = Color(config.controls.pressed)
			elif name in ["disabled", "read_only"] and color_key == "input_surface":
				if overrides.get("controls", {}).has("disabled"):
					copy.bg_color = Color(config.controls.disabled)
			elif color_key != "" and overrides.get("colors", {}).has(color_key):
				copy.bg_color = Color(config.colors[color_key])
			if overrides.get("colors", {}).has("border"):
				copy.border_color = Color(config.colors.border)
			if name == "focus" and overrides.get("colors", {}).has("accent"):
				copy.border_color = Color(config.colors.accent)
			if type == "PrimaryButton" and name == "normal" and overrides.get("colors", {}).has("accent"):
				copy.bg_color = Color(config.colors.accent)
			result.set_stylebox(name, type, copy)
	if overrides.get("font_sizes", {}).has("body"):
		result.default_font_size = int(config.font_sizes.body)
	if overrides.get("font_sizes", {}).has("section"):
		result.set_font_size("font_size", "SectionHeading", int(config.font_sizes.section))
	if overrides.get("font_sizes", {}).has("dialog"):
		result.set_font_size("font_size", "DialogHeading", int(config.font_sizes.dialog))
	if overrides.get("colors", {}).has("accent"):
		result.set_color("accent", "ToggleSwitch", Color(config.colors.accent))
	for type in BASE_THEME.get_type_list():
		for name in BASE_THEME.get_color_list(type):
			var key := "secondary_text" if type == "MutedLabel" or name in ["font_placeholder_color", "font_uneditable_color"] else "text"
			if name in ["caret_color", "selection_color"]:
				key = "accent"
			if (name.begins_with("font_") or name == "title_color" or name == "caret_color") and overrides.get("colors", {}).has(key):
				result.set_color(name, type, Color(config.colors[key]))
	# Cover native controls that have no explicit entries in the base theme.
	var input := Color(config.colors.input_surface)
	var text := Color(config.colors.text)
	var accent := Color(config.colors.accent)
	var list_panel: StyleBoxFlat = BASE_THEME.get_stylebox("normal", "LineEdit").duplicate()
	list_panel.bg_color = input
	list_panel.border_color = Color(config.colors.border)
	result.set_stylebox("panel", "ItemList", list_panel)
	var selected := list_panel.duplicate() as StyleBoxFlat
	selected.bg_color = Color(config.controls.pressed)
	result.set_stylebox("selected", "ItemList", selected)
	result.set_stylebox("selected_focus", "ItemList", selected)
	result.set_color("font_color", "ItemList", readable_color(text, input))
	result.set_color("font_selected_color", "ItemList", readable_color(text, selected.bg_color))
	result.set_color("font_hovered_color", "ItemList", readable_color(text, input))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := result.get_stylebox(state, "PrimaryButton") as StyleBoxFlat
		if style == null:
			continue
		var copy := style.duplicate() as StyleBoxFlat
		if state == "disabled":
			copy.bg_color = Color(config.controls.disabled)
		else:
			copy.bg_color = accent if state == "normal" else (accent.lightened(0.1) if state == "hover" else accent.darkened(0.12))
		result.set_stylebox(state, "PrimaryButton", copy)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		result.set_color(key, "PrimaryButton", readable_color(text, copy.bg_color))
	result.set_color("font_focus_color", "PrimaryButton", result.get_color("font_color", "PrimaryButton"))
	for type in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var button_style := result.get_stylebox(state, type)
			if button_style is StyleBoxFlat:
				var font_key: String = "font_color" if state == "normal" else "font_" + state + "_color"
				result.set_color(font_key, type, readable_color(text, button_style.bg_color))
		result.set_color("font_focus_color", type, result.get_color("font_color", type))
	result.set_color("font_color", "PopupMenu", text)
	result.set_color("font_hover_color", "PopupMenu", readable_color(text, Color(config.controls.hover)))
	result.set_color("title_outline_modulate", "Window", Color(config.colors.dialog_surface))
	# Godot's embedded close icon is otherwise inherited from the dark default theme.
	var icon := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	icon.fill(Color.TRANSPARENT)
	for i in range(4, 12):
		icon.set_pixel(i, i, text)
		icon.set_pixel(15 - i, i, text)
	var texture := ImageTexture.create_from_image(icon)
	result.set_icon("close", "Window", texture)
	result.set_icon("close_pressed", "Window", texture)
	return result
