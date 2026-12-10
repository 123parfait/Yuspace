extends RefCounted

# Keep the previous file until a complete sibling file is ready to replace it.
static func replace(path: String, data: Dictionary) -> Error:
	return replace_bytes(path, JSON.stringify(data, "\t").to_utf8_buffer())


static func replace_bytes(path: String, bytes: PackedByteArray) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	if error == OK and file.get_length() != bytes.size():
		error = ERR_FILE_CANT_WRITE
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
