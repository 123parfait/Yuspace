extends SceneTree

const Transaction = preload("res://core/RestoreTransaction.gd")
const NOTE := "11111111111111111111111111111111"
const NEW_NOTE := "22222222222222222222222222222222"
var fail_point := ""
var fail_index := -1

func _initialize() -> void: call_deferred("run")

func inject(point: String, index: int) -> bool:
	return point == fail_point and (fail_index < 0 or index == fail_index)

func write(path: String, content: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	assert(f != null)
	f.store_string(content)
	f.close()

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var phase := OS.get_cmdline_user_args()[0]
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var manager = main.get_node("BackupDialog").manager
	assert(DirAccess.make_dir_absolute(ProjectSettings.globalize_path("user://notes")) == OK)
	var new_note_path := "user://notes/" + NEW_NOTE + ".md"
	write(new_note_path, "Backup-only note")
	var backup := ProjectSettings.globalize_path("user://example.zip")
	assert(not manager.export_backup(backup, main).has("error"))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(new_note_path)) == OK)
	var bytes := FileAccess.get_file_as_bytes(backup)
	var tx = Transaction.new()
	tx.fault = inject
	var note_path := "user://notes/" + NOTE + ".md"
	write(note_path, "Original 中文 café 🐈")
	write("user://settings.json", '{"theme_id":"builtin","device_setting":"preserve"}')
	write("user://tasks.json", '{"schema_version":1,"tasks":[]}')
	write("user://habits.json", '{"schema_version":1,"habits":{}}')
	write("user://shortcuts.json", '{"schema_version":1,"shortcuts":[]}')
	write("user://calendar_events.json", '{"schema_version":1,"events":[]}')
	write("user://unmanaged.txt", "leave me alone")
	assert(DirAccess.make_dir_absolute(ProjectSettings.globalize_path("user://themes/nordic")) == OK)
	write("user://themes/nordic/unmanaged.txt", "leave this too")
	for file in ["manifest.json", "theme.json"]:
		assert(DirAccess.copy_absolute(ProjectSettings.globalize_path("res://examples/themes/nordic/" + file), ProjectSettings.globalize_path("user://themes/nordic/" + file)) == OK)
	var old_theme := FileAccess.get_file_as_bytes("user://themes/nordic/theme.json")
	var old_settings := FileAccess.get_file_as_bytes("user://settings.json")
	var original_note := FileAccess.get_file_as_bytes(note_path)
	var old_workspace := FileAccess.get_file_as_bytes("user://workspace.json")
	if phase == "snapshot": fail_point = "snapshot"
	if phase == "stage_write": fail_point = "stage_write"
	var prepared: Dictionary = tx.prepare(manager, main, bytes)
	if phase in ["snapshot", "stage_write"]:
		assert(prepared.has("error"))
		assert(FileAccess.get_file_as_bytes(note_path) == original_note)
		assert(FileAccess.get_file_as_bytes("user://settings.json") == old_settings)
		print("PASS restore transaction: " + phase)
		quit()
		return
	assert(not prepared.has("error"), str(prepared))
	var journal: Dictionary = tx.read_journal()
	assert(not journal.has("error") and journal.journal.state == "prepared")
	assert(root.get_node("RecoveryGate").blocked)
	assert(preload("res://core/JsonFile.gd").replace("user://tasks.json", {}) == ERR_UNAVAILABLE)
	if phase == "journal":
		write("user://yuspace_restore_transaction/journal.json", "{bad")
		assert(tx.read_journal().has("error") and tx.apply().has("error") and tx.rollback().has("error"))
	elif phase in ["stage_corrupt", "rollback_corrupt"]:
		var prefix := "new" if phase == "stage_corrupt" else "old"
		var folder := "stage" if prefix == "new" else "rollback"
		for i in journal.journal.records.size():
			if journal.journal.records[i][prefix + "_exists"]:
				write("user://yuspace_restore_transaction/" + folder + "/%04d" % i, "corrupt")
				break
		assert(tx.apply().has("error"))
		assert(FileAccess.get_file_as_bytes(note_path) == original_note)
	elif phase == "invalid_path":
		journal.journal.records[0].path = "data/../../outside"
		write("user://yuspace_restore_transaction/journal.json", JSON.stringify(journal.journal))
		assert(tx.read_journal().has("error") and tx.apply().has("error"))
	elif phase == "changed":
		write(note_path, "modified since snapshot")
		assert(tx.apply().has("error"))
		assert(FileAccess.get_file_as_string(note_path) == "modified since snapshot")
	elif phase == "failure":
		fail_point = "apply"
		fail_index = 1
		var result: Dictionary = tx.apply()
		assert(result.get("state", "") == "rolled_back")
		assert(FileAccess.get_file_as_bytes(note_path) == original_note)
		assert(FileAccess.get_file_as_bytes("user://settings.json") == old_settings)
		assert(not tx.rollback().has("error"))
	elif phase == "interrupted":
		fail_point = "after_apply"
		fail_index = 0
		assert(tx.apply().has("error"))
		assert(tx.read_journal().journal.state == "applying")
		fail_point = "rollback"
		assert(tx.rollback().has("error"))
		assert(root.get_node("RecoveryGate").blocked)
		assert(tx.read_journal().journal.state == "rolling_back")
		fail_point = ""
		assert(tx.rollback().get("state", "") == "rolled_back")
		assert(FileAccess.get_file_as_bytes(note_path) == original_note)
		assert(not FileAccess.file_exists(new_note_path))
	elif phase == "rollback_damaged":
		fail_point = "after_apply"
		fail_index = 0
		assert(tx.apply().has("error"))
		for i in journal.journal.records.size():
			if journal.journal.records[i].old_exists:
				write("user://yuspace_restore_transaction/rollback/%04d" % i, "corrupt")
				break
		fail_point = ""
		assert(tx.rollback().has("error"))
		assert(root.get_node("RecoveryGate").blocked and tx.read_journal().journal.state == "applying")
	else:
		var result: Dictionary = tx.apply()
		assert(result.get("state", "") == "committed")
		assert(tx.apply().get("state", "") == "committed")
		assert(not FileAccess.file_exists(note_path))
		assert(not FileAccess.file_exists("user://tasks.json"))
		assert(not FileAccess.file_exists("user://habits.json"))
		assert(not FileAccess.file_exists("user://shortcuts.json"))
		assert(not FileAccess.file_exists("user://calendar_events.json"))
		assert(not FileAccess.file_exists("user://themes/nordic/theme.json"))
		assert(FileAccess.get_file_as_string("user://unmanaged.txt") == "leave me alone")
		assert(FileAccess.get_file_as_string("user://themes/nordic/unmanaged.txt") == "leave this too")
		assert(FileAccess.get_file_as_string(new_note_path) == "Backup-only note")
		assert(JSON.parse_string(FileAccess.get_file_as_string("user://settings.json")).device_setting == "preserve")
		assert(tx.read_journal().journal.state == "committed")
		assert(not tx.rollback().has("error"))
		assert(not tx.rollback().has("error"))
		assert(FileAccess.get_file_as_bytes(note_path) == original_note)
		assert(not FileAccess.file_exists(new_note_path))
		assert(FileAccess.get_file_as_string("user://tasks.json") == '{"schema_version":1,"tasks":[]}')
		assert(FileAccess.file_exists("user://habits.json") and FileAccess.file_exists("user://shortcuts.json") and FileAccess.file_exists("user://calendar_events.json"))
		assert(FileAccess.get_file_as_bytes("user://themes/nordic/theme.json") == old_theme)
		assert(FileAccess.get_file_as_bytes("user://settings.json") == old_settings)
		assert(FileAccess.get_file_as_bytes("user://workspace.json") == old_workspace)
	print("PASS restore transaction: " + phase)
	quit()
