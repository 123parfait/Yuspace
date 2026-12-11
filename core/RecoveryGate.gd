extends Node

# Never mutate a pending transaction without cross-process exclusion.
const Transaction = preload("res://core/RestoreTransaction.gd")
const SENTINEL := "yuspace_restore_transaction"
var blocked := true
var reason := ""
var transaction_state := "none"
var safety_location := ""

func _init() -> void:
	var root := DirAccess.open("user://")
	if root == null:
		reason = "The user data directory is unavailable."
		return
	if root.is_link(SENTINEL) or root.dir_exists(SENTINEL) or root.file_exists(SENTINEL):
		safety_location = ProjectSettings.globalize_path("user://" + SENTINEL)
		_diagnose()
		return
	blocked = false

func _diagnose() -> void:
	var tx := Transaction.new()
	var loaded := tx.read_journal()
	if loaded.has("error"):
		transaction_state = "unavailable"
		reason = "Transaction record is missing, damaged, or inaccessible: " + str(loaded.error)
		return
	var journal: Dictionary = loaded.journal
	transaction_state = journal.state
	if journal.state == "prepared":
		reason = "A prepared transaction has no supported persisted authorization and will not be applied automatically."
	elif journal.state in ["committed", "rolled_back"]:
		var prefix := "new" if journal.state == "committed" else "old"
		for record in journal.records:
			if not tx._matches(record, prefix):
				reason = "Transaction result does not match its recorded files."
				return
		reason = "Recorded files match the transaction, but exclusive access cannot be confirmed."
	else:
		reason = "Recovery is pending, but exclusive access cannot be confirmed."
	if not tx._verify(journal, "old"):
		reason += " The rollback snapshot is missing or damaged."
	if journal.state == "prepared" and not tx._verify(journal, "new"):
		reason += " The staging snapshot is missing or damaged."
