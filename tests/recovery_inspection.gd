extends SceneTree
const JsonFile = preload("res://core/JsonFile.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	assert(OS.get_user_data_dir().get_file().begins_with("YuspaceCalendarRangeTest-"))
	var gate = root.get_node("RecoveryGate")
	var expected := OS.get_cmdline_user_args()[0]
	assert(gate.blocked and gate.transaction_state == expected, "Unexpected recovery state: " + gate.transaction_state + " " + gate.reason)
	assert(not gate.reason.is_empty() and not gate.safety_location.is_empty())
	assert(root.get_node("TaskStore").load_blocked and root.get_node("HabitStore").load_blocked and root.get_node("ShortcutStore").load_blocked)
	assert(not root.get_node("CalendarEvents").load_error.is_empty())
	assert(JsonFile.replace("user://tasks.json", {}) == ERR_UNAVAILABLE)
	print("PASS interrupted transaction remains blocked: " + expected)
	quit()
