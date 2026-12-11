extends Node

const MAIN = preload("res://app/Main.tscn")

func _ready() -> void:
	if RecoveryGate.blocked:
		$RecoveryError.show()
		$RecoveryError/Margin/Content/Detail.text = "Transaction state: " + RecoveryGate.transaction_state + "\n" + RecoveryGate.reason + "\n\nSafety copies: " + RecoveryGate.safety_location + "\n\nBusiness data was not loaded. Consistency cannot be confirmed while another process may be writing. Preserve the transaction directory and safety copies, close YUSPACE, and seek recovery assistance."
	else:
		get_tree().change_scene_to_packed.call_deferred(MAIN)
