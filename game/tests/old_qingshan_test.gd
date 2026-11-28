extends SceneTree
## Exercise all seven stops against the shipped terrain, models and survey constraints.
## Add -- --old-screenshot with a graphics display to capture the first arrival.

const WORLD := "res://scenes/world/old_qingshan.tscn"
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scratch := DirAccess.create_temp("old-qingshan-journal")
	var journal = root.get_node("OldVisit")
	journal.save_path = scratch.get_current_dir().path_join("visits.json")
	_check(journal.visited.is_empty() and journal.last_site == "", "A fresh journal must have no visits")
	change_scene_to_file(WORLD)
	await scene_changed
	var world := current_scene
	var rig = world.get_node("CameraRig")
	_check(world.dialogue.scene_file_path == "res://components/field_dialogue/dialogue_overlay.tscn", "Old village reuses shared FieldDialogueOverlay")
	_check(world.top_actions.scene_file_path == "res://components/field_visit/top_right_actions.tscn", "Old village reuses shared FieldTopRightActions")
	var ids := PackedStringArray()
	for site: Dictionary in rig.sites:
		ids.append(site.id)
	_check(ids.size() == 7 and ids[0] == "library", "First arrival must open at the old Dongwu hall")
	_check(rig.site_index == 0 and journal.visited == PackedStringArray(["library"]), "First F6 arrival must record only the Dongwu hall")
	_check(not world.has_node("Waterfront"), "Modern reservoir exhibition hall must be absent")
	for part: MeshInstance3D in world.get_node("Civic").get_children():
		if String(part.name).begins_with("Landmark_") or String(part.name).begins_with("Details_"):
			_check(not part.visible, "Modern landmark is visible: " + String(part.name))
	if "--old-screenshot" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://screenshots/old_qingshan.png") == OK, "Could not save arrival screenshot")
	for index in rig.sites.size():
		var site: Dictionary = rig.sites[index]
		var model := world.get_node_or_null("Landmarks/" + site.id) as Node3D
		_check(model != null and model.scene_file_path == site.model, "Missing scenery: " + str(site.id))
		_check(rig.site_index == index and world.visit.get_node("%Location").get_node("%Place").text == site.name, "Wrong stop at " + str(site.id))
		world.get_node("%Mode").pressed.emit()
		world.visit.refresh()
		_check(world.visit.current != null and world.visit.current.action_id == StringName(site.id), "Readable landmark at " + str(site.id))
		world.visit.get_node("%Prompt").pressed.emit()
		_check(rig.modal_open and world.dialogue.is_open() and world.dialogue.dialogue_text() == site.description, "Correct description at " + str(site.id))
		world.dialogue.trigger_choice("close")
		var start: Vector3 = rig.position
		var feet := Vector2(start.x, start.z)
		_check(rig.walking and rig.surface.walkable(feet), "Blocked landing: " + str(site.id))
		_check(absf(start.y - rig.surface.floor_height(feet) - rig.EYE_HEIGHT) < .02, "Floating landing: " + str(site.id))
		Input.action_press("walk_forward")
		for tick in 6:
			await physics_frame
		Input.action_release("walk_forward")
		_check(Vector2(rig.position.x, rig.position.z).distance_to(feet) > .01, "Could not walk from " + str(site.id))
		world.get_node("%Mode").pressed.emit()
		world.get_node("%Next").pressed.emit()
	_check(rig.site_index == 0, "Tour must cycle back to the first site")
	_check(journal.visited == ids, "Touring all sites must deduplicate the real arrivals")
	await _verify_resume(journal)
	await _verify_damaged_save(journal)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: seven old-village models, site selection, on-foot arrivals and disk resume")
	quit(0 if failures.is_empty() else 1)


func _verify_resume(journal: Node) -> void:
	root.get_node("TaskLink").begin("old_walk", {"site": "nature"})
	_check(journal.last_site == "library", "Selecting a pin must not count as arrival")
	change_scene_to_file(WORLD)
	await scene_changed
	var rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == "nature" and not rig.walking, "Pin must open the selected default camera")
	current_scene.get_node("%Mode").pressed.emit()
	Input.action_press("walk_forward")
	await physics_frame
	await physics_frame
	Input.action_release("walk_forward")
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(32, -8)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	rig._unhandled_input(drag)
	var pose: Dictionary = rig.walk_pose()
	await _leave_scene()
	journal.load_journal()
	_check(journal.visited.size() == 7 and journal.last_site == "nature", "Disk reload must preserve the visited sites and last stop")
	_check(journal.should_restore_view("") and not journal.should_restore_view("nature"), "Explicit selection must use the authored arrival camera")
	change_scene_to_file(WORLD)
	await scene_changed
	rig = current_scene.get_node("CameraRig")
	var restored: Dictionary = rig.walk_pose()
	_check(not restored.is_empty(), "Continue must resume walking")
	for key in pose:
		_check(is_equal_approx(float(restored.get(key, INF)), float(pose[key])), "Resume lost walking pose " + str(key))
	root.get_node("TaskLink").begin("old_walk", {"site": "nature"})
	change_scene_to_file(WORLD)
	await scene_changed
	rig = current_scene.get_node("CameraRig")
	_check(not rig.walking and rig.sites[rig.site_index].id == "nature", "An explicitly selected repeat stop uses its orbit view")
	# Reach a different landmark on foot without touching a navigation control.
	rig.toggle_walk()
	var lake: Dictionary = rig.sites[-1]
	rig.restore_walk_pose({"x":lake.walk[0], "z":lake.walk[1], "yaw":0.0, "pitch":0.0})
	current_scene._process(2.1)
	_check(journal.last_site == "lake", "Walking up to another landmark must remember it")
	await _leave_scene()


func _verify_damaged_save(journal: Node) -> void:
	var file := FileAccess.open(journal.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"visited":["visitor", "visitor", "missing", 7], "last_site":"missing", "walk":{}}))
	file.close()
	journal.load_journal()
	_check(journal.visited == PackedStringArray(["visitor"]) and journal.last_site == "visitor", "Invalid IDs must fall back to the last known visit")
	file = FileAccess.open(journal.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"last_site":"library", "walk":{"x":130.47, "z":11.0, "yaw":0.0, "pitch":0.0}}))
	file.close()
	journal.load_journal()
	change_scene_to_file(WORLD)
	await scene_changed
	var rig = current_scene.get_node("CameraRig")
	var stop: Array = rig.sites[0].walk
	_check(rig.walking and Vector2(rig.position.x, rig.position.z).distance_to(Vector2(stop[0], stop[1])) < .02, "Coordinates inside a wall must fall back to the safe landing")
	await _leave_scene()
	file = FileAccess.open(journal.save_path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	journal.load_journal()
	var link = root.get_node("TaskLink")
	link.begin("old_walk", {"site": "missing"})
	_check(journal.visited.is_empty() and link.entry().site.is_empty(), "Broken saves and unknown sites leave the scene at its first-act hall")


func _leave_scene() -> void:
	current_scene.queue_free()
	await process_frame
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
