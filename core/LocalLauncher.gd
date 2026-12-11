extends RefCounted

# Only the Windows system volume is enabled: native Godot cannot reliably
# distinguish arbitrary mapped network drives from local volumes.
const DOCUMENTS := ["txt", "md", "pdf", "png", "jpg", "jpeg", "webp", "bmp"]
const BLOCKED_APPS := ["cmd.exe", "powershell.exe", "pwsh.exe", "bash.exe", "wsl.exe", "sh.exe", "python.exe", "pythonw.exe", "node.exe", "rundll32.exe", "regsvr32.exe", "mshta.exe", "cscript.exe", "wscript.exe", "conhost.exe", "schtasks.exe", "wmic.exe", "msiexec.exe"]
var approvals := {}
var document_opener: Callable = func(path: String): return OS.shell_open(path)
var process_launcher: Callable = func(path: String): return OS.create_process(path, PackedStringArray())

static func supports_platform(platform: String, is_web: bool) -> bool:
	return platform == "Windows" and not is_web

static func supported() -> bool:
	return supports_platform(OS.get_name(), OS.has_feature("web"))

static func valid_path_syntax(path: String) -> bool:
	if path.is_empty() or path != path.strip_edges() or path.length() > 4096: return false
	for c in path:
		if c.unicode_at(0) < 32 or c == "\"": return false
	var p := path.replace("\\", "/")
	if p.begins_with("//") or "://" in p: return false
	var win := p.length() >= 3 and p[0].to_upper() in "ABCDEFGHIJKLMNOPQRSTUVWXYZ" and p[1] == ":" and p[2] == "/"
	var unix := p.begins_with("/") and not p.begins_with("//")
	if not win and not unix: return false
	var rest := p.substr(3) if win else p.substr(1)
	if ":" in rest or "*" in rest or "?" in rest or "<" in rest or ">" in rest or "|" in rest: return false
	for part in rest.split("/"):
		if part == "." or part == ".." or part.ends_with(".") or part.ends_with(" "): return false
	return true

static func validate_target(kind: String, path: String) -> String:
	if not supported(): return "Local targets are unavailable on this platform."
	if not valid_path_syntax(path): return "Choose a valid absolute local path."
	var p := path.replace("\\", "/")
	var system := OS.get_environment("SystemDrive").to_upper()
	if system.length() != 2 or not p.to_upper().begins_with(system + "/"):
		return "Only paths on the local system drive are supported."
	var parts := p.substr(3).split("/", false)
	var current := p.left(3)
	for part in parts:
		var dir := DirAccess.open(current)
		if dir == null: return "The target cannot be accessed."
		if dir.is_link(part): return "Links and redirected paths are not supported."
		current = current.path_join(part)
	if kind == "folder":
		if DirAccess.open(p) == null: return "The folder is missing or inaccessible; choose it again."
		return ""
	if kind not in ["file", "application"]: return "Unsupported shortcut type."
	var extension := p.get_extension().to_lower()
	if kind == "file" and extension not in DOCUMENTS: return "This file type is not allowed."
	if kind == "application" and (extension != "exe" or p.get_file().to_lower() in BLOCKED_APPS): return "Choose a permitted executable, not a script or command interpreter."
	var file := FileAccess.open(p, FileAccess.READ)
	if file == null: return "The file is missing or inaccessible; choose it again."
	if kind == "application" and (file.get_length() < 2 or file.get_buffer(2) != PackedByteArray([77, 90])): return "The application is not a valid executable."
	return ""

func fingerprint(path: String) -> String:
	return FileAccess.get_sha256(path)

func is_approved(id: String, path: String, digest: String) -> bool:
	return not digest.is_empty() and approvals.get(id, "") == path + "\n" + digest

func approve(id: String, path: String, digest: String) -> void:
	approvals[id] = path + "\n" + digest

func open_document(kind: String, path: String) -> int:
	if kind not in ["file", "folder"] or not validate_target(kind, path).is_empty(): return ERR_UNAVAILABLE
	return document_opener.call(path)

func launch(id: String, path: String, digest: String) -> int:
	if not is_approved(id, path, digest) or not validate_target("application", path).is_empty() or fingerprint(path) != digest: return -1
	return process_launcher.call(path)
