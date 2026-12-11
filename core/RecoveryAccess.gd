extends RefCounted

static func allowed() -> bool:
	var loop := Engine.get_main_loop()
	if not loop is SceneTree: return false
	var gate: Node = loop.root.get_node_or_null("RecoveryGate")
	return gate != null and not bool(gate.get("blocked"))
