extends AcceptDialog

const BackupManager = preload("res://core/BackupManager.gd")
const DialogLayout = preload("res://ui/dialogs/DialogLayout.gd")
var manager := BackupManager.new()
var main: Control
var last_path := ""
@onready var message: Label = $BodyScroll/Content/Scroll/Message
@onready var export_picker: FileDialog = $ExportPicker
@onready var import_picker: FileDialog = $ImportPicker
@onready var open_folder: Button = $BodyScroll/Content/Actions/OpenFolder

func _ready() -> void:
	$BodyScroll/Content/Actions/Export.pressed.connect(_choose_export)
	$BodyScroll/Content/Actions/Validate.pressed.connect(func(): import_picker.popup_centered_ratio(0.75))
	open_folder.pressed.connect(_open_folder)
	export_picker.file_selected.connect(_export)
	import_picker.file_selected.connect(_validate)
	var desktop := OS.get_name() in ["Windows", "macOS", "Linux"] and not OS.has_feature("web")
	$BodyScroll/Content/Actions/Export.disabled = not desktop
	$BodyScroll/Content/Actions/Validate.disabled = not desktop

func open_for(owner: Control) -> void:
	main = owner
	message.text = "Restore is not available until transactional recovery is implemented."
	DialogLayout.open(self, Vector2i(600, 400))

func _choose_export() -> void:
	var stamp := Time.get_datetime_dict_from_system()
	export_picker.current_file = "YUSPACE-backup-%04d-%02d-%02d-%02d%02d%02d.zip" % [stamp.year, stamp.month, stamp.day, stamp.hour, stamp.minute, stamp.second]
	export_picker.popup_centered_ratio(0.75)

func _export(path: String) -> void:
	if not is_instance_valid(main): return
	var result: Dictionary = manager.export_backup(path, main)
	if result.has("error"):
		message.text = "Export failed: " + result.error
		return
	last_path = result.path
	open_folder.disabled = false
	message.text = "Backup created: %s\n%d bytes" % [result.path, result.size]
	if not result.warnings.is_empty(): message.text += "\nReview: " + "\n".join(result.warnings)

func _validate(path: String) -> void:
	if not is_instance_valid(main): return
	var result: Dictionary = manager.validate_backup(path, main.layout_manager)
	if result.has("error"):
		message.text = "Validation failed: " + result.error
		return
	var prefix := "Checks passed" if not result.warnings.is_empty() else "Valid backup"
	message.text = "%s - %s - App %s - Format %d\nNotes: %d - Tasks: %d - Habits: %d - Shortcuts: %d - Themes: %d\nTotal: %d bytes\nRestore is not available in this version." % [prefix, result.created_at, result.application_version, result.backup_format_version, result.notes, result.tasks, result.habits, result.shortcuts, result.themes, result.total_bytes]
	if not result.warnings.is_empty(): message.text += "\nReview: " + "\n".join(result.warnings)
	message.text += "\nFiles: " + ", ".join(result.files)

func _open_folder() -> void:
	if last_path.is_empty(): return
	var error := OS.shell_open(last_path.get_base_dir())
	if error != OK: message.text = "Cannot open folder: " + error_string(error)
