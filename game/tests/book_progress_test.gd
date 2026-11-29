extends SceneTree
## Exercises cover decisions with real visits and launches a fresh Godot process against the same files.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const ChapterMap = preload("res://src/sim/chapter_map.gd")

var visits
var preferences
var store
var directory := ""
var failed := false
var capture_enabled := false
var cold_project := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok


func _bind_files(path: String) -> void:
	directory = path
	visits = root.get_node("OldVisit")
	preferences = root.get_node("EntryPreferences")
	store = root.get_node("GameStore")
	visits.save_path = path.path_join("visits.json")
	preferences.save_path = path.path_join("preferences.json")
	store.save_path = path.path_join("campaign.json")
	store.map_save_path = path.path_join("chapter.json")
	store.meta_path = path.path_join("meta.json")
	var link = root.get_node("TaskLink")
	if link.has_method("configure_volume_storage"):
		_check(link.configure_volume_storage(store.map_save_path, visits.save_path), "Bind campaign volumes to the isolated journal")


func _seed_other_saves() -> Dictionary:
	preferences.set_master_volume(0.43)
	preferences.set_subtitles_enabled(false)
	preferences.set_reduced_motion(true)
	store.save_game()
	var chapter := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	chapter.store_string(JSON.stringify({"version": 1, "map": ChapterMap.initial_state()}, "\t"))
	chapter.close()
	store.mark_prologue_completed()
	var original := {}
	for path: String in [preferences.save_path, store.save_path, store.map_save_path, store.meta_path]:
		# Preserve formatting as well as values: a rewrite with equivalent JSON is observable.
		_append_whitespace(path)
		original[path] = FileAccess.get_file_as_bytes(path)
	return original


func _append_whitespace(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n  \t\n")
	file.close()


func _wait_for(predicate: Callable, description: String) -> bool:
	var end := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < end:
		if predicate.call():
			await physics_frame
			await process_frame
			return true
		await process_frame
	return _check(false, "Timed out waiting for " + description)


func _on_map() -> bool:
	return current_scene != null and current_scene.scene_file_path == HUB and current_scene.panorama.visible and not current_scene.book.visible


func _in_village() -> bool:
	return current_scene != null and current_scene.scene_file_path == VILLAGE


func _on_cover() -> bool:
	return current_scene != null and current_scene.scene_file_path == HUB and current_scene.book.visible and not current_scene.panorama.visible


func _click(point: Vector2) -> void:
	if not _check(root.get_visible_rect().has_point(point), "Unreachable cover or map target at " + str(point)):
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await physics_frame
	await process_frame


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


func _primary_to_map() -> bool:
	await _click(current_scene.screen_point("book"))
	return await _wait_for(_on_map, "the remembered map")


func _arrive(item: String, destination: String) -> bool:
	# The photograph is reparented above both scenes. It still intercepts input
	# after the village becomes current, until its final reveal has drawn.
	var photograph: int = current_scene.arrival.get_instance_id()
	await _click(current_scene.screen_point(item))
	return await _wait_for(func(): return _in_village() and not is_instance_id_valid(photograph), destination)


func _close_map() -> void:
	await _click(current_scene.screen_point("archive"))
	var records: Control = current_scene.get_node("FieldRecords")
	if await _wait_for(func(): return records.visible and records.active_page == "archive", "the field map contents"):
		await _click(records.get_node("%MenuCover").get_global_rect().get_center())


func _browse_without_moving_bookmark() -> bool:
	var slip: Vector2 = current_scene.screen_point("book")
	var index: Vector2 = current_scene.screen_point("index")
	if not _check(root.get_visible_rect().has_point(slip) and slip.x > index.x, "The continue slip is to the right of the cover index"):
		return false
	_append_whitespace(visits.save_path)
	var original := FileAccess.get_file_as_bytes(visits.save_path)
	var last: String = visits.last_site
	var pose: Dictionary = visits.walk_pose.duplicate()
	await _click(index)
	if not await _wait_for(_on_map, "the cover index to reach the map"):
		return false
	await _close_map()
	if not await _wait_for(_on_cover, "the map to close without moving the bookmark"):
		return false
	return _check(visits.last_site == last and visits.walk_pose == pose and FileAccess.get_file_as_bytes(visits.save_path) == original,
			"Opening the cover index preserves the village bookmark, walking pose and all original journal bytes")


func _back_to_cover() -> bool:
	await _click(current_scene.top_actions.map_button.get_global_rect().get_center())
	if not await _wait_for(_on_map, "the map after a village visit"):
		return false
	await _close_map()
	return await _wait_for(_on_cover, "the closed cover")


func _capture(name: String) -> void:
	if capture_enabled:
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://screenshots/%s.png" % name
		_check(root.get_texture().get_image().save_png(path) == OK, "Save " + name)


func _bookmark(action: String, note: String) -> void:
	var book: Control = current_scene.get_node("Book")
	_check(book.accessibility_name == action, "Primary action should be %s; got %s" % [action, book.accessibility_name])
	_check(note.is_empty() or note in book.accessibility_description, "Missing bookmark %s in %s" % [note, book.accessibility_description])


func _compare_pose(saved: Dictionary, actual: Dictionary) -> void:
	for component in ["x", "z", "yaw", "pitch"]:
		_check(saved.has(component) and actual.has(component) and absf(saved[component] - actual[component]) < 0.002,
				"Restored walking pose differs at " + component)


func _resume_village(site: String, pose: Dictionary) -> bool:
	if not await _arrive("book", "direct reading resumption in the village"):
		return false
	var rig = current_scene.get_node("CameraRig")
	_check(rig.walking and rig.sites[rig.site_index].id == site, "Resume at " + site + " in walking mode")
	_compare_pose(pose, rig.walk_pose())
	return true


func _cold_launch(stage: String) -> void:
	var output := []
	var args := PackedStringArray(["--headless"])
	args.append_array(cold_project)
	args.append_array(["--script", get_script().resource_path, "--", "--cold-check", directory, stage])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var log := "\n".join(output).replace("\r\n", "\n")
	var passed := ("PASS: cold " + stage) in log.split("\n")
	var has_error := "ERROR:" in log or "Parse Error:" in log or "Compile Error:" in log
	_check(code == 0 and passed and not has_error, "Cold " + stage + " failed:\n" + log)


func _select_cold_project(args: PackedStringArray) -> bool:
	# Godot consumes --main-pack before exposing command-line arguments to GDScript.
	var pack_index := args.find("--cold-pack")
	if pack_index >= 0:
		if not _check(pack_index + 1 < args.size() and FileAccess.file_exists(args[pack_index + 1]), "--cold-pack needs the PCK file path"):
			return false
		cold_project = PackedStringArray(["--main-pack", args[pack_index + 1]])
		return true
	var project := ProjectSettings.globalize_path("res://")
	if not _check(not project.is_empty(), "For a packaged test pass the same PCK after -- --cold-pack"):
		return false
	cold_project = PackedStringArray(["--path", project])
	return true


func _cold_check(stage: String) -> void:
	preferences.reduced_motion = true
	change_scene_to_file(HUB)
	if not await _wait_for(_on_cover, "a fresh process to open the cover"):
		return
	if stage == "volume_two":
		_check(_active_volume() == 2 and visits.last_site == "lake", "Cold start reopens the selected volume and its own bookmark")
		_bookmark("继续阅读", visits.site_name("lake"))
	elif stage == "map":
		_check(visits.has_opened and visits.last_site.is_empty() and visits.visited.is_empty() and visits.walk_pose.is_empty(),
				"Reload an opened journal with no visits or pose")
		_bookmark("继续阅读", "青山村走访图")
		await _primary_to_map()
	else:
		_check(visits.visited.size() == 1 and visits.last_site == "market", "Reload the partial journal")
		_bookmark("继续阅读", visits.site_name("market"))
		await _resume_village("market", visits.walk_pose.duplicate())


func _open_register(prompt: Control) -> bool:
	var cover: Node3D = current_scene.book.find_child("FrontCover", true, false)
	if not _check(cover != null and absf(cover.rotation.z) < 0.01, "The register starts inside a closed book"):
		return false
	await _click(current_scene.screen_point("restart"))
	if not preferences.reduced_motion:
		if not await _wait_for(func(): return cover.rotation.z > 0.01 and cover.rotation.z < 1.0, "the cover to turn on its hinge"):
			return false
	if not await _wait_for(func(): return prompt.is_visible_in_tree() and prompt.is_settled(), "the register to open and settle"):
		return false
	if not _check(cover.rotation.z > 1.0, "The physical front cover must be open above the register"):
		return false
	var keep: Button = prompt.get_node("%KeepJournal")
	var stamp: Button = prompt.get_node("%StartNew")
	var left := keep.get_global_rect()
	var right := stamp.get_global_rect()
	var viewport := root.get_visible_rect()
	return _check(root.gui_get_focus_owner() == keep and not keep.disabled and not stamp.disabled,
			"The open register defaults to keeping the journal") and _check(
			left.has_area() and right.has_area() and viewport.encloses(left) and viewport.encloses(right)
			and left.get_center().x < right.get_center().x and not left.intersects(right),
			"The left register entry and right wooden stamp have separate on-screen targets")


func _register_closed(prompt: Control) -> bool:
	if not await _wait_for(func(): return _on_cover() and not prompt.visible, "the register to close"):
		return false
	return _check(root.gui_get_focus_owner() == current_scene.book.get_node("%RestartTarget"),
			"Closing the register returns focus to the cover")


func _press_wooden_stamp() -> bool:
	var book: Control = current_scene.book
	var leaf: Node3D = book.find_child("RegisterLeaf", true, false)
	if not _check(leaf != null, "The register has a bound leaf to stamp"):
		return false
	var stamp: Node3D
	for item: Node in leaf.get_children():
		if item.scene_file_path.ends_with("village_seal.glb"):
			stamp = item as Node3D
	if not _check(stamp != null and stamp.is_visible_in_tree(), "The wooden hand stamp rests on the open leaf"):
		return false
	var camera: Camera3D = book.get_node("%Camera")
	var handle := camera.unproject_position(stamp.to_global(Vector3(0, 0.4, 0)))
	var point := book.get_global_transform_with_canvas() * (handle * book.size / camera.get_viewport().get_visible_rect().size)
	var start := stamp.position
	await _click(point)
	if not await _wait_for(func(): return stamp.position.y > start.y + 0.1, "the clicked wooden stamp to lift"):
		return false
	return await _wait_for(func(): return leaf.get_parent().rotation.z > 0.5, "the stamped page to turn")


func _cancel_and_restart() -> bool:
	var prompt: Control = current_scene.get_node("RestartPrompt")
	_append_whitespace(visits.save_path)
	var before := FileAccess.get_file_as_bytes(visits.save_path)
	var last: String = visits.last_site
	var pose: Dictionary = visits.walk_pose.duplicate()
	# Exercise the physical opening with normal motion as well as the short transition.
	preferences.reduced_motion = false
	for action in ["paper", "escape", "enter"]:
		if not await _open_register(prompt):
			return false
		if action == "paper":
			await _capture("field_book_restart")
			await _click(prompt.get_node("%KeepJournal").get_global_rect().get_center())
		else:
			await _key(KEY_ESCAPE if action == "escape" else KEY_ENTER)
		if not await _register_closed(prompt):
			return false
		_check(FileAccess.get_file_as_bytes(visits.save_path) == before, "Cancel must not rewrite the journal")
		_check(visits.visited.size() == visits.site_count(), "Cancel must keep all visits in memory")
		preferences.reduced_motion = true

	if not await _open_register(prompt):
		return false
	# Block the checkpoint's staging file until the wooden stamp has finished moving.
	var staging := "%s.%d.tmp" % [visits.save_path, OS.get_process_id()]
	if not _check(DirAccess.make_dir_absolute(staging) == OK, "Set up a failed journal write"):
		return false
	var print_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	await _click(prompt.get_node("%StartNew").get_global_rect().get_center())
	var reported := await _wait_for(func(): return prompt.is_settled() and prompt.has_write_error(),
			"the stamped register to display the write error")
	Engine.print_error_messages = print_errors
	DirAccess.remove_absolute(staging)
	if not _check(reported, "A blocked write must leave the register open to recover"):
		return false
	var leaf: Node3D = current_scene.book.find_child("RegisterLeaf", true, false)
	var written_on_paper := false
	for ink: Label3D in leaf.find_children("*", "Label3D", false, false):
		if ink.is_visible_in_tree() and not ink.text.is_empty() and ink.text == prompt.accessibility_description:
			written_on_paper = true
	_check(written_on_paper, "The right register leaf displays the same write error as the accessible description")
	_check(root.gui_get_focus_owner() == prompt.get_node("%KeepJournal"), "Failure offers the intact journal by default")
	_check(FileAccess.get_file_as_bytes(visits.save_path) == before and visits.last_site == last and visits.walk_pose == pose,
			"A failed restart preserves the old file and in-memory bookmark")
	await _key(KEY_ENTER)
	if not await _register_closed(prompt) or not await _resume_village(last, pose) or not await _back_to_cover():
		return false
	prompt = current_scene.get_node("RestartPrompt")
	preferences.reduced_motion = false
	if not await _open_register(prompt):
		return false
	if not await _press_wooden_stamp():
		return false
	if not await _wait_for(_on_map, "the stamped journal to open on its map"):
		return false
	preferences.reduced_motion = true
	_check(visits.has_opened and visits.visited.is_empty() and visits.last_site.is_empty() and visits.walk_pose.is_empty(),
			"Confirmed restart clears only the visited sites and walking bookmark")
	return true


func _exercise_progress() -> void:
	change_scene_to_file(HUB)
	if not await _wait_for(_on_cover, "the first cover"):
		return
	_bookmark("打开首页", "")
	await _capture("field_book")
	_check(not root.get_visible_rect().has_point(current_scene.screen_point("restart")), "Fresh covers have no restart target")
	current_scene.activate_item("restart")
	_check(not current_scene.get_node("RestartPrompt").visible, "Fresh covers do not prompt for deletion")
	if not await _primary_to_map():
		return
	_check(FileAccess.file_exists(visits.save_path) and visits.has_opened and visits.visited.is_empty(), "Opening alone persists progress")
	await _close_map()
	_bookmark("继续阅读", "青山村走访图")
	_cold_launch("map")
	if not await _primary_to_map():
		return
	preferences.reduced_motion = false
	if not await _arrive("market", "the market after the photograph clears"):
		return
	preferences.reduced_motion = true
	var rig = current_scene.get_node("CameraRig")
	await _click(current_scene.get_node("%Mode").get_global_rect().get_center())
	var landing: Dictionary = rig.walk_pose()
	var look := InputEventMouseMotion.new()
	look.position = root.get_visible_rect().get_center()
	look.global_position = look.position
	look.relative = Vector2(60, -16)
	look.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(look, true)
	Input.action_press("walk_forward")
	for frame in 12:
		await physics_frame
	Input.action_release("walk_forward")
	var pose: Dictionary = rig.walk_pose()
	_check(Vector2(pose.x, pose.z).distance_to(Vector2(landing.x, landing.z)) > 0.05, "Walk beyond the preset landing")
	_check(absf(pose.yaw - landing.yaw) > 0.05 and absf(pose.pitch - landing.pitch) > 0.01, "Turn away from the default view")
	if not await _back_to_cover():
		return
	_bookmark("继续阅读", visits.site_name("market"))
	_check("1 / 7" in current_scene.book.accessibility_description, "The partial bookmark includes the count")
	_compare_pose(pose, visits.walk_pose)
	if not await _browse_without_moving_bookmark():
		return
	await _capture("field_book_return")
	_cold_launch("partial")
	if not await _resume_village("market", pose):
		return
	for stop in visits.site_count() - 1:
		current_scene.get_node("%Next").pressed.emit()
	_check(visits.visited.size() == 7, "Visit the other six landmarks with the village controls")
	rig = current_scene.get_node("CameraRig")
	var last: String = rig.sites[rig.site_index].id
	pose = rig.walk_pose()
	if not await _back_to_cover():
		return
	_bookmark("继续阅读", "七处已访齐")
	if not await _resume_village(last, pose) or not await _back_to_cover():
		return
	if not await _cancel_and_restart():
		return
	_cold_launch("map")
	if not await _arrive("enter", "the first village entry after reset"):
		return
	rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == "library" and not rig.walking, "Restart begins at the Dongwu hall preset")


func _active_volume() -> int:
	for row: Dictionary in root.get_node("TaskLink").volumes():
		if row.active:
			return row.id
	return 0


func _click_volume_action(panel: Control, action: String) -> bool:
	var button := panel.find_child(action, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Reach volume control " + action):
		return false
	await _click(button.get_global_rect().get_center())
	return true


func _exercise_volumes() -> void:
	if not _check(root.get_node("TaskLink").has_method("volumes"), "The cover needs a volume registry"):
		return
	if not await _back_to_cover():
		return
	var original_task: String = visits.last_task
	var original_site: String = visits.last_site
	var original_bytes := FileAccess.get_file_as_bytes(visits.save_path)
	var original_path: String = visits.save_path
	var index_path: String = store.map_save_path.get_basename() + ".volumes/index.json"
	var hub = current_scene
	var panel: Control = hub.get_node_or_null("VolumePanel")
	if not _check(panel != null, "The cover provides campaign volume management"):
		return
	await _click(hub.screen_point("volumes"))
	if not await _wait_for(func(): return panel.visible, "the volume index to open"):
		return
	if not await _click_volume_action(panel, "NewVolume") or not await _click_volume_action(panel, "Cancel"):
		return
	_check(_active_volume() == 1 and root.get_node("TaskLink").volumes().size() == 1,
			"Cancel leaves the original as the only campaign")
	if not await _click_volume_action(panel, "NewVolume") or not await _click_volume_action(panel, "Confirm"):
		return
	if not await _wait_for(func(): return not panel.visible and _on_cover(), "return to the cover of volume two"):
		return
	_check(_active_volume() == 2 and visits.last_site.is_empty(), "The new volume opens with a fresh bookmark")
	if not await _primary_to_map() or not await _arrive("lake", "the new volume's lake") or not await _back_to_cover():
		return
	_cold_launch("volume_two")
	hub = current_scene
	panel = hub.get_node("VolumePanel")
	await _click(hub.screen_point("volumes"))
	if not await _click_volume_action(panel, "Volume_1"):
		return
	var blocked_write := "%s.%d.tmp" % [index_path, OS.get_process_id()]
	if not _check(DirAccess.make_dir_absolute(blocked_write) == OK, "Block a switch from the cover"):
		return
	var errors := Engine.print_error_messages
	Engine.print_error_messages = false
	await _click_volume_action(panel, "Confirm")
	Engine.print_error_messages = errors
	DirAccess.remove_absolute(blocked_write)
	_check(_active_volume() == 2 and panel.get_node("%Error").is_visible_in_tree() and visits.last_site == "lake",
			"Failed confirmation reports a recoverable error and keeps the second bookmark")
	if not await _click_volume_action(panel, "Confirm"):
		return
	if not await _wait_for(func(): return not panel.visible and _on_cover(), "return to the cover of volume one"):
		return
	_bookmark("继续阅读", visits.site_name(original_site))
	_check(_active_volume() == 1 and visits.last_task == original_task and visits.last_site == original_site
			and FileAccess.get_file_as_bytes(original_path) == original_bytes, "Switching from the cover restores the original bookmark and preserves its bytes")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var cold := args.find("--cold-check")
	var scratch: DirAccess
	var stage := ""
	if cold >= 0:
		stage = args[cold + 2]
		_bind_files(args[cold + 1])
		await _cold_check(stage)
	elif _select_cold_project(args):
		scratch = DirAccess.create_temp("qingshan-cover-progress")
		_bind_files(scratch.get_current_dir())
		capture_enabled = "--captures" in args and DisplayServer.get_name() != "headless"
		var original := _seed_other_saves()
		await _exercise_progress()
		if not failed:
			await _exercise_volumes()
		for path: String in original:
			_check(FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == original[path],
					"Book routes, restart and volume switches must preserve every byte of " + path.get_file())
	unload_current_scene()
	for frame in 6:
		await physics_frame
	if not failed:
		print("PASS: cold " + stage if cold >= 0 else "PASS: cover progression, cold starts, isolated restart and campaign volumes")
	quit(1 if failed else 0)
