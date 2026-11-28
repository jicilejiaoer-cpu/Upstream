extends SceneTree
## Verify proximity selection, third-person cameras and return poses in production scenes.
## With a display, add -- --screenshots to capture the same routes at game resolution.
const ACTOR := "res://characters/fieldworker/fieldworker.tscn"
var failures := PackedStringArray()
var scratch: DirAccess
var store: Node
var link: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 800)
	scratch = DirAccess.create_temp("upstream-visit-routes")
	var folder := scratch.get_current_dir()
	store = root.get_node("GameStore")
	link = root.get_node("TaskLink")
	store.save_path = folder.path_join("campaign.json")
	store.meta_path = folder.path_join("meta.json")
	store.map_save_path = folder.path_join("chapter.json")
	root.get_node("OldVisit").save_path = folder.path_join("old.json")
	root.get_node("EntryPreferences").save_path = folder.path_join("preferences.json")
	root.get_node("EntryPreferences").reduced_motion = true
	var rig: FieldVisitRig = preload("res://components/field_visit/third_person.tscn").instantiate()
	root.add_child(rig)
	_check(rig.actor.scene_file_path == ACTOR and rig.camera.current, "Standalone shoulder rig uses the shared actor")
	rig.set_input_enabled(false)
	_check(not rig.input_enabled, "The host can suspend third-person controls")
	rig.free()
	await _wang()
	await _old_village()
	await _campaign()
	if failures.is_empty():
		print("PASS: shared field visit controls in Wang, the old village and all eight campaign households")
	for message in failures:
		push_error(message)
	quit(0 if failures.is_empty() else 1)

func _task(id: String, site := "") -> Node:
	link.end()
	_check(link.begin(id, {"site": site}), "Open task " + id)
	change_scene_to_file(link.resources(id)[0])
	await scene_changed
	await _frames()
	return current_scene

func _frames() -> void:
	for i in 4:
		await process_frame

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames()

func _capture(label: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		_check(picture.save_png("res://screenshots/field_interaction_" + label + ".png") == OK, "Save " + label)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _wang() -> void:
	var world = await _task("fund_charter")
	_check(world.player.scene_file_path == ACTOR, "Wang courtyard uses the independent actor")
	world._teleport_player(Vector2(0.0, -13.65), 0.0)
	world._update_camera(1.0)
	await _frames()
	world.visit.refresh()
	_check(world.visit.current != null and world.visit.current.action_id == &"wang_npc", "Wang is reachable on foot")
	root.content_scale_size = Vector2i(960, 600)
	root.size = Vector2i(960, 600)
	await _frames()
	var prompt: Control = world.visit.get_node("%Prompt")
	_check(world.visit.get_global_rect() == root.get_visible_rect(), "Exported HUD fills the viewport")
	_check(prompt.is_visible_in_tree() and root.get_visible_rect().encloses(prompt.get_global_rect()), "Wang prompt fits at 960 by 600")
	await _key(KEY_E)
	_check(world.focus_mode == world.FocusMode.WANG_TALK and world.dialogue.is_open(), "Wang proximity opens the shared dialogue overlay")
	await _key(KEY_ESCAPE)
	_check(world.focus_mode == world.FocusMode.ROAM, "Return to walking in the courtyard")
	root.content_scale_size = Vector2i(1280, 800)
	root.size = Vector2i(1280, 800)

func _old_village() -> void:
	var world = await _task("old_walk", "library")
	world.get_node("%Mode").pressed.emit()
	await _frames()
	_check(world.rig.fieldworker.scene_file_path == ACTOR and world.rig.fieldworker.is_visible_in_tree(), "Old village displays the same shoulder-view actor")
	world.visit.refresh()
	_check(world.visit.current != null, "Old Dongwu hall is in reach")
	await _capture("old_village")
	await _key(KEY_E)
	_check(world.rig.modal_open and world.dialogue.is_open() and world.dialogue.dialogue_text() == str(world.rig.sites[0].description), "E reads the old hall description in shared dialogue overlay")
	await _key(KEY_ESCAPE)
	_check(not world.rig.modal_open and world.rig.walking and not world.dialogue.is_open(), "Close old hall card and resume on foot")

func _campaign() -> void:
	link.end()
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var main = current_scene
	var rig = main.camera_rig
	var guide = main.ui.guide
	var household = main.ui.dialog_panel
	store.start_new_game(true, 42)
	store.advance_from_round_intro()
	store.begin_walk()
	# One test tour visits eight doors in a single turn.
	store.sim.walkLeft = 8
	rig.site_index = 1
	for house in main.valley.get_node("Houses").get_children():
		var id: String = house.household_id
		var door: FieldInteractionPoint = house.get_node("Door")
		# Xiaolin's door opens onto a narrow side lane.
		var step := Vector2(0.8, 2.5) if id == "h02" else Vector2(1.4, 0)
		var before: Dictionary = _stand_at_door(rig, door, step)
		_check(not before.is_empty(), id + " has a walkable doorstep")
		if before.is_empty():
			continue
		await _frames()
		guide.visit.refresh()
		_check(guide.visit.current == door, id + " is reachable in the camera view")
		if guide.visit.current != door:
			continue
		if id == "h02":
			_check(rig.fieldworker.scene_file_path == ACTOR and rig.fieldworker.visible, "Valley displays the same shoulder-view actor")
			_check(main.ui.get_global_rect() == root.get_visible_rect() and guide.visit.get_global_rect() == root.get_visible_rect(), "Field controls scale with the campaign viewport")
			await _capture("valley")
			await _key(KEY_P)
			_check(guide.get_node("Modal").visible and store.phase == store.Phase.WALK, "P still opens the local photo")
			await _key(KEY_ESCAPE)
		await _key(KEY_E)
		_check(store.phase == store.Phase.DIALOG and store.focus == id, id + " enters the actual household Ink knot")
		if store.phase != store.Phase.DIALOG:
			continue
		_check(household.is_visible_in_tree(), id + " opens the campaign's household interface")
		household.handle_confirm()
		var choices: Array = household._runner.get_choices()
		for index in choices.size():
			if "action: leave" in choices[index].get("tags", []):
				household._choices_box.get_child(index).pressed.emit()
				break
		await _frames()
		var after: Dictionary = rig.walk_pose()
		_check(store.phase == store.Phase.WALK and not after.is_empty(), id + " closes back to third person")
		if not after.is_empty():
			for field in ["x", "z", "yaw", "facing", "distance"]:
				_check(is_equal_approx(float(before[field]), float(after[field])), id + " restores " + field)
	_check(store.sim.walkLeft == 0, "Eight visits each consume exactly one walk")

func _stand_at_door(rig: Node, door: Node3D, step: Vector2) -> Dictionary:
	var offset := door.global_basis.z * step.x + door.global_basis.x * step.y
	var p := door.global_position + offset
	var yaw := atan2(offset.x, offset.z)
	if rig.restore_walk_pose({"x": p.x, "z": p.z, "yaw": yaw, "pitch": 0.0, "facing": yaw, "distance": 3.4}):
		return rig.walk_pose()
	return {}
