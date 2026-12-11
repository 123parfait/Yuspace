extends RefCounted

const JsonFile = preload("res://core/JsonFile.gd")
const RecoveryAccess = preload("res://core/RecoveryAccess.gd")
const NOTES_DIR := "user://notes"


static func valid_id(id: String) -> bool:
	if id.length() != 32:
		return false
	for c in id:
		if c not in "0123456789abcdef":
			return false
	return true


static func path(id: String) -> String:
	return NOTES_DIR.path_join(id + ".md") if valid_id(id) else ""


static func new_id() -> String:
	if not RecoveryAccess.allowed(): return ""
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	while FileAccess.file_exists(path(id)):
		id = Crypto.new().generate_random_bytes(16).hex_encode()
	return id


static func read(id: String) -> Dictionary:
	if not RecoveryAccess.allowed(): return {"error": "Recovery is required; note access is blocked."}
	if not valid_id(id):
		return {"error": "Invalid note ID; original data was preserved."}
	var file := FileAccess.open(path(id), FileAccess.READ)
	if file == null:
		return {"error": "Cannot read note; restore access and retry."}
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	if bytes.size() != length:
		return {"error": "Cannot read the complete note; original file was preserved."}
	var content := bytes.get_string_from_utf8()
	if content.to_utf8_buffer() != bytes:
		return {"error": "Note is not valid UTF-8; original file was preserved."}
	return {"content": content}


static func write(id: String, content: String) -> Error:
	if not RecoveryAccess.allowed(): return ERR_UNAVAILABLE
	if not valid_id(id):
		return ERR_INVALID_PARAMETER
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NOTES_DIR))
	if error != OK:
		return error
	return JsonFile.replace_bytes(path(id), content.to_utf8_buffer())
