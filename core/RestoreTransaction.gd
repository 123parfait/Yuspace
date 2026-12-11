extends RefCounted

# Deliberately not connected to UI or startup recovery. Caller must quiesce
# business writers; apply/rollback require the existing gate to be blocked.
const Archive = preload("res://core/BackupZip.gd")
const ROOT := "user://yuspace_restore_transaction"
const VERSION := 1
const STATES := ["prepared", "applying", "validating", "committed", "rolling_back", "rolled_back"]
var fault: Callable

func _gate_blocked() -> bool:
	var tree := Engine.get_main_loop()
	if not tree is SceneTree: return false
	var gate: Node = tree.root.get_node_or_null("RecoveryGate")
	return gate != null and gate.blocked

func _fail(point: String, index := -1) -> bool:
	return fault.is_valid() and bool(fault.call(point, index))

func _hash(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func _read(path: String, maximum := Archive.MAX_FILE) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {"error": "Cannot read " + path}
	var length := f.get_length()
	if length > maximum: return {"error": "File too large: " + path}
	var bytes := f.get_buffer(length)
	if bytes.size() != length or f.get_length() != length: return {"error": "Incomplete read: " + path}
	return {"bytes": bytes}

func _write(path: String, bytes: PackedByteArray) -> bool:
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null or dir.is_link(path.get_file()) or dir.dir_exists(path.get_file()): return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(bytes)
	f.flush()
	var ok := f.get_error() == OK and f.get_length() == bytes.size()
	f.close()
	if not ok: return false
	var read := _read(path, maxi(Archive.MAX_FILE, bytes.size()))
	return not read.has("error") and read.bytes == bytes

func _journal_write(j: Dictionary) -> bool:
	if _fail("journal", int(j.completed)): return false
	if not _internal_safe(): return false
	var dir := DirAccess.open(ROOT)
	if dir == null or dir.is_link("journal.json") or dir.is_link("journal.tmp"): return false
	if not _write(ROOT + "/journal.tmp", JSON.stringify(j).to_utf8_buffer()): return false
	return dir.rename("journal.tmp", "journal.json") == OK

func _valid_digest(value: Variant) -> bool:
	if not value is String or value.length() != 64: return false
	for c in value:
		if c not in "0123456789abcdef": return false
	return true

func _valid_journal(j: Variant) -> bool:
	if not j is Dictionary or j.size() != 6 or j.get("format_version") != VERSION: return false
	if not j.get("transaction_id") is String or j.transaction_id.length() != 32: return false
	for c in j.transaction_id:
		if c not in "0123456789abcdef": return false
	if not j.get("state") is String or j.state not in STATES: return false
	if not j.get("created_at") is String or j.created_at.length() != 20: return false
	if not j.get("records") is Array or j.records.is_empty() or j.records.size() > 2 * Archive.MAX_COUNT: return false
	if not (j.get("completed") is int or j.get("completed") is float) or j.completed != floor(j.completed) or j.completed < 0 or j.completed > j.records.size(): return false
	var seen := {}
	var totals := {"old": 0, "new": 0}
	for r in j.records:
		if not r is Dictionary or r.size() != 7 or not r.get("path") is String or not r.path.begins_with("data/") or not Archive.allowed_path(r.path): return false
		if seen.has(r.path.to_lower()): return false
		seen[r.path.to_lower()] = true
		for p in ["old", "new"]:
			if not r.get(p + "_exists") is bool or not (r.get(p + "_size") is int or r.get(p + "_size") is float): return false
			var size = r[p + "_size"]
			if size != floor(size) or size < 0 or size > Archive.MAX_FILE: return false
			totals[p] += int(size)
			if totals[p] > Archive.MAX_TOTAL + Archive.MAX_FILE: return false
			if r[p + "_exists"]:
				if not _valid_digest(r.get(p + "_sha256")): return false
			elif size != 0 or r.get(p + "_sha256") != "": return false
	return seen.has("data/workspace.json") and seen.has("data/settings.json")

func read_journal() -> Dictionary:
	var user := DirAccess.open("user://")
	if user == null or user.is_link(ROOT.get_file()) or not user.dir_exists(ROOT.get_file()): return {"error": "Unsafe transaction directory."}
	var dir := DirAccess.open(ROOT)
	if dir == null or dir.is_link("journal.json"): return {"error": "Unsafe transaction journal."}
	var read := _read(ROOT + "/journal.json", 4 * 1024 * 1024)
	if read.has("error"): return read
	var text: String = read.bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != read.bytes: return {"error": "Invalid journal encoding."}
	var json := JSON.new()
	if json.parse(text) != OK or not _valid_journal(json.data): return {"error": "Invalid transaction journal."}
	return {"journal": json.data}

# Returns separate absent/error states; a symlink is never treated as absence.
func _target(path: String, create := false) -> Dictionary:
	if not path.begins_with("data/") or not Archive.allowed_path(path): return {"error": "Illegal target."}
	var pieces := path.trim_prefix("data/").split("/")
	var current := "user://"
	for i in pieces.size():
		var dir := DirAccess.open(current)
		if dir == null or dir.is_link(pieces[i]): return {"error": "Unsafe or inaccessible target."}
		if i == pieces.size() - 1:
			if dir.dir_exists(pieces[i]): return {"error": "Target is a directory."}
			return {"path": current.path_join(pieces[i]), "exists": dir.file_exists(pieces[i])}
		if not dir.dir_exists(pieces[i]):
			if dir.file_exists(pieces[i]): return {"error": "Target parent is a file."}
			if not create: return {"absent": true}
			if dir.make_dir(pieces[i]) != OK: return {"error": "Cannot create target directory."}
		current = current.path_join(pieces[i])
	return {"error": "Invalid target."}

func _internal_safe() -> bool:
	var user := DirAccess.open("user://")
	if user == null or user.is_link(ROOT.get_file()) or not user.dir_exists(ROOT.get_file()): return false
	var dir := DirAccess.open(ROOT)
	if dir == null: return false
	for part in ["stage", "rollback", "work"]:
		if dir.is_link(part) or not dir.dir_exists(part): return false
	return true

func _copy_ok(folder: String, index: int, size: int, digest: String) -> bool:
	if not _internal_safe(): return false
	var name := "%04d" % index
	var dir := DirAccess.open(ROOT + "/" + folder)
	if dir == null or dir.is_link(name) or dir.dir_exists(name): return false
	var read := _read(ROOT + "/" + folder + "/" + name)
	return not read.has("error") and read.bytes.size() == size and _hash(read.bytes) == digest

func _verify(j: Dictionary, prefix: String) -> bool:
	for i in j.records.size():
		var r: Dictionary = j.records[i]
		if r[prefix + "_exists"] and not _copy_ok("stage" if prefix == "new" else "rollback", i, int(r[prefix + "_size"]), r[prefix + "_sha256"]): return false
	return true

func prepare(manager, main: Control, archive_bytes: PackedByteArray) -> Dictionary:
	if _gate_blocked(): return {"error": "Business data is already blocked by a recovery transaction."}
	var user := DirAccess.open("user://")
	if user == null or user.is_link(ROOT.get_file()) or user.dir_exists(ROOT.get_file()) or user.file_exists(ROOT.get_file()): return {"error": "Recovery transaction already exists."}
	var incoming: Dictionary = manager.validate_backup_bytes(archive_bytes, main.layout_manager, true)
	if incoming.has("error"): return incoming
	if _fail("snapshot"): return {"error": "Injected snapshot failure."}
	var current: Dictionary = manager.snapshot(main)
	if current.has("error"): return current
	var old: Dictionary = current.files
	var settings_path := _target("data/settings.json")
	if settings_path.has("error"): return settings_path
	old.erase("data/settings.json")
	if settings_path.get("exists", false):
		var raw := _read(settings_path.path)
		if raw.has("error"): return raw
		old["data/settings.json"] = raw.bytes
	var settings := {}
	if old.has("data/settings.json"):
		var parsed = manager._parse(old["data/settings.json"])
		if not parsed is Dictionary: return {"error": "Cannot preserve current settings."}
		settings = parsed.duplicate(true)
	var target: Dictionary = incoming.contents.duplicate()
	var imported = manager._parse(target["data/settings.json"])
	settings["theme_id"] = imported.theme_id
	target["data/settings.json"] = JSON.stringify(settings).to_utf8_buffer()
	if target["data/settings.json"].size() > Archive.MAX_FILE: return {"error": "Merged settings too large."}
	var paths := old.keys()
	for path in target:
		if path not in paths: paths.append(path)
	paths.sort()
	# Publishing the marker before writing the journal is intentional: a crash
	# at any preparation point leaves startup blocked, never mixed data loaded.
	if user.make_dir(ROOT.get_file()) != OK: return {"error": "Cannot create transaction marker."}
	var gate: Node = Engine.get_main_loop().root.get_node_or_null("RecoveryGate")
	if gate == null: return {"error": "Recovery gate unavailable; marker retained."}
	gate.blocked = true
	gate.reason = "A restore transaction is pending."
	var dir := DirAccess.open(ROOT)
	for sub in ["stage", "rollback", "work"]:
		if dir == null or dir.make_dir(sub) != OK: return {"error": "Cannot create transaction directory; marker retained."}
	var j := {"transaction_id": Crypto.new().generate_random_bytes(16).hex_encode(), "format_version": VERSION, "state": "prepared", "created_at": Time.get_datetime_string_from_system(true) + "Z", "records": [], "completed": 0}
	for i in paths.size():
		var path: String = paths[i]
		if not Archive.allowed_path(path) or not path.begins_with("data/"): return {"error": "Illegal managed file; marker retained."}
		var previous: PackedByteArray = old.get(path, PackedByteArray())
		var next: PackedByteArray = target.get(path, PackedByteArray())
		var r := {"path": path, "old_exists": old.has(path), "old_size": previous.size(), "old_sha256": _hash(previous) if old.has(path) else "", "new_exists": target.has(path), "new_size": next.size(), "new_sha256": _hash(next) if target.has(path) else ""}
		j.records.append(r)
		if r.old_exists and (_fail("snapshot_write", i) or not _write(ROOT + "/rollback/%04d" % i, previous)): return {"error": "Rollback snapshot failed; marker retained."}
		if r.new_exists and (_fail("stage_write", i) or not _write(ROOT + "/stage/%04d" % i, next)): return {"error": "Staging failed; marker retained."}
	if not _valid_journal(j) or not _verify(j, "old") or not _verify(j, "new"): return {"error": "Cannot verify transaction; marker retained."}
	if _fail("after_snapshots"): return {"error": "Injected interruption after snapshots."}
	if not _journal_write(j): return {"error": "Cannot write transaction; marker retained."}
	if _fail("after_prepared"): return {"error": "Injected interruption after preparation."}
	return {"transaction_id": j.transaction_id}

func _replace(r: Dictionary, index: int, prefix: String) -> bool:
	var target := _target(r.path, r[prefix + "_exists"])
	if target.has("error"): return false
	if target.has("absent"): return not r[prefix + "_exists"]
	if not r[prefix + "_exists"]:
		return not target.exists or DirAccess.remove_absolute(ProjectSettings.globalize_path(target.path)) == OK
	var folder := "stage" if prefix == "new" else "rollback"
	if not _copy_ok(folder, index, int(r[prefix + "_size"]), r[prefix + "_sha256"]): return false
	var source := _read(ROOT + "/" + folder + "/%04d" % index)
	var temp := ROOT + "/work/%04d" % index
	if source.has("error") or not _write(temp, source.bytes): return false
	var checked := _target(r.path, true)
	if checked.has("error") or checked.get("path", "") != target.path: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(target.path)) == OK

func _matches(r: Dictionary, prefix: String) -> bool:
	var target := _target(r.path)
	if target.has("error"): return false
	if target.has("absent") or not target.get("exists", false): return not r[prefix + "_exists"]
	if not r[prefix + "_exists"]: return false
	var read := _read(target.path)
	return not read.has("error") and read.bytes.size() == r[prefix + "_size"] and _hash(read.bytes) == r[prefix + "_sha256"]

func apply() -> Dictionary:
	if not _gate_blocked(): return {"error": "Recovery gate must block business access."}
	var read := read_journal()
	if read.has("error"): return read
	var j: Dictionary = read.journal
	if j.state == "committed":
		for r in j.records:
			if not _matches(r, "new"): return {"error": "Committed data no longer matches the transaction."}
		return {"state": "committed"}
	if j.state != "prepared": return {"error": "Transaction is not prepared."}
	if not _verify(j, "old") or not _verify(j, "new"): return {"error": "Transaction snapshot or staging is damaged."}
	for r in j.records:
		if not _matches(r, "old"): return {"error": "Original data changed after snapshot."}
	j.state = "applying"
	if not _journal_write(j): return {"error": "Cannot begin transaction."}
	if _fail("after_applying"): return {"error": "Injected interruption after applying state."}
	for i in j.records.size():
		if _fail("apply", i) or not _replace(j.records[i], i, "new"): return _rollback(j)
		if _fail("after_apply", i): return {"error": "Injected interruption after replacement."}
		j.completed = i + 1
		if not _journal_write(j): return _rollback(j)
	if _fail("after_all_applied"): return {"error": "Injected interruption after all replacements."}
	j.state = "validating"
	if not _journal_write(j): return _rollback(j)
	if _fail("after_validating"): return {"error": "Injected interruption before validation."}
	for r in j.records:
		if not _matches(r, "new"): return _rollback(j)
	j.state = "committed"
	if not _journal_write(j): return _rollback(j)
	if _fail("after_committed"): return {"error": "Injected interruption after commit."}
	return {"state": "committed"}

func rollback() -> Dictionary:
	if not _gate_blocked(): return {"error": "Recovery gate must block business access."}
	var read := read_journal()
	if read.has("error"): return read
	return _rollback(read.journal)

func _rollback(j: Dictionary) -> Dictionary:
	if not _verify(j, "old"): return {"error": "Rollback snapshot is damaged; gate remains blocked."}
	j.state = "rolling_back"
	j.completed = 0
	if not _journal_write(j): return {"error": "Cannot record rollback; gate remains blocked."}
	for i in j.records.size():
		if _fail("rollback", i) or not _replace(j.records[i], i, "old"): return {"error": "Rollback failed; gate remains blocked."}
		if _fail("after_rollback", i): return {"error": "Injected interruption during rollback."}
		j.completed = i + 1
		if not _journal_write(j): return {"error": "Cannot record rollback; gate remains blocked."}
	for r in j.records:
		if not _matches(r, "old"): return {"error": "Rollback verification failed; gate remains blocked."}
	j.state = "rolled_back"
	if not _journal_write(j): return {"error": "Cannot commit rollback; gate remains blocked."}
	if _fail("after_rolled_back"): return {"error": "Injected interruption after rollback."}
	return {"state": "rolled_back"}
