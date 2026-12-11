extends SceneTree

const Tx = preload("res://core/RestoreTransaction.gd")
const ID := "11111111111111111111111111111111"
var point := ""

func _initialize() -> void: call_deferred("run")

func stop_at(name: String, index: int) -> bool:
	if name == point and (name not in ["after_apply", "after_rollback"] or index == 0):
		var f := FileAccess.open(OS.get_environment("YUSPACE_TEST_READY"), FileAccess.WRITE)
		assert(f != null)
		f.store_string(name)
		f.flush()
		f.close()
		while true: OS.delay_msec(1000)
	return false

func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var args := OS.get_cmdline_user_args()
	point = args[1]
	var tx := Tx.new()
	tx.fault = stop_at
	if args[0] == "rollback":
		assert(root.get_node("RecoveryGate").blocked)
		tx.rollback()
		push_error("Rollback did not reach the interruption point.")
		quit(1)
		return
	var main = load("res://app/Main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var manager = main.get_node("BackupDialog").manager
	var backup := ProjectSettings.globalize_path("user://test.zip")
	assert(not manager.export_backup(backup, main).has("error"))
	var notes := ProjectSettings.globalize_path("user://notes")
	assert(DirAccess.make_dir_absolute(notes) == OK)
	var f := FileAccess.open("user://notes/" + ID + ".md", FileAccess.WRITE)
	f.store_string("Unicode 原始内容 café")
	f.close()
	var result: Dictionary = tx.prepare(manager, main, FileAccess.get_file_as_bytes(backup))
	if result.has("error"): push_error(str(result)); quit(1); return
	if point in ["after_rollback", "after_rolled_back"]:
		assert(tx.apply().get("state", "") == "committed")
		tx.rollback()
	else:
		tx.apply()
	push_error("Transaction did not reach the interruption point.")
	quit(1)
