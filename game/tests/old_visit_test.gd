extends SceneTree
## Exercise the travel save without booting the village or writing player data.

const Journal = preload("res://src/store/old_visit.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scratch := DirAccess.create_temp("qingshan-old-visit")
	var path := scratch.get_current_dir().path_join("journal.json")
	var journal := Journal.new()
	journal.save_path = path
	root.add_child(journal)
	_check(not journal.has_opened and not FileAccess.file_exists(path), "Opening a new slot does not write a journal")
	_check(journal.site_count() == 7 and journal.site_name("library") == "东坞旧礼堂" and journal.site_name("missing") == "", "Names and count come from the tour catalog")
	# A failed first open must not promote the in-memory cover to a resumable book.
	journal.save_path = scratch.get_current_dir().path_join("absent/journal.json")
	var show_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var first_open := journal.mark_opened()
	Engine.print_error_messages = show_errors
	_check(not first_open and not journal.has_opened and not FileAccess.file_exists(journal.save_path), "A failed first open keeps the slot unopened")
	journal.save_path = path
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{truncated")
	file.close()
	journal.load_journal()
	_check(not journal.has_opened and journal.visited.is_empty(), "A damaged journal opens at the cover")
	journal.begin_visit("nature")
	_check(journal.mark_opened() and journal.mark_opened(), "Opening a journal is idempotent")
	_check(journal.has_opened and journal.pending_site == "nature", "Opening the map preserves the pending route")
	journal.load_journal()
	_check(journal.has_opened and journal.visited.is_empty() and journal.last_site.is_empty(), "A map-only visit survives a restart")

	var pose := {"x": 82.0, "z": 16.0, "yaw": 0.5, "pitch": 0.2}
	var legacy := {"version": 1, "visited": ["market", "missing", "market"], "last_site": "school", "walk": pose}
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	journal.load_journal()
	var stops := PackedStringArray(["market", "school"])
	_check(journal.has_opened and journal.visited == stops and journal.walk_pose == pose, "Valid v1 visits imply a previously opened map")
	journal.begin_visit("hall")
	_verify_failed_writes(journal, path, stops, pose)
	_check(journal.mark_opened(), "The v1 journal can upgrade after write access is restored")
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(record.version == 2 and record.has_opened and record.visited == Array(stops) and record.walk == pose, "Migration writes the original progress into v2")
	journal.record_stop("library", {})
	journal.record_stop("library", {})
	journal.load_journal()
	_check(journal.has_opened and journal.visited == PackedStringArray(["market", "school", "library"]) and journal.last_site == "library", "Arrivals append once and retain earlier visits")
	journal.record_stop("school", pose)
	journal.begin_visit("lake")
	_check(journal.start_new_journal(), "A confirmed new journal saves successfully")
	_check(journal.has_opened and journal.pending_site.is_empty() and journal.visited.is_empty() and journal.last_site.is_empty() and journal.walk_pose.is_empty(), "A new journal clears the previous route and all visits")
	_check(journal.start_new_journal(), "Repeated new-journal requests remain empty")
	journal.load_journal()
	_check(journal.has_opened and journal.visited.is_empty() and journal.take_destination() == Journal.FIRST_SITE and journal.walk_pose.is_empty(), "A fresh map-only journal survives restart without the former walking pose")
	journal.free()
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: map-only journal, restart, v1 upgrade, reset and failed writes")
	quit(0 if failures.is_empty() else 1)


func _verify_failed_writes(journal: Journal, path: String, stops: PackedStringArray, pose: Dictionary) -> void:
	# Block the atomic writer's temporary file while the original slot remains readable.
	var blocked := "%s.%d.tmp" % [path, OS.get_process_id()]
	_check(DirAccess.make_dir_absolute(blocked) == OK, "Could not set up a blocked checkpoint")
	var before := FileAccess.get_file_as_bytes(path)
	var show_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var opened := journal.mark_opened()
	journal.record_stop("lake", {})
	var restarted := journal.start_new_journal()
	Engine.print_error_messages = show_errors
	_check(not opened and not restarted, "Write failures must reach the caller")
	_check(journal.has_opened and journal.visited == stops and journal.last_site == "school" and journal.walk_pose == pose and journal.pending_site == "hall", "A failed write must preserve every in-memory field")
	_check(FileAccess.get_file_as_bytes(path) == before, "A failed write must leave the previous checkpoint intact")
	_check(DirAccess.remove_absolute(blocked) == OK, "Could not unblock the checkpoint")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
