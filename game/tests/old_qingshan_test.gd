extends SceneTree
## Exercise all seven stops against the shipped terrain, models and survey constraints.
## Add -- --old-screenshot with a graphics display to capture the first arrival.

const WORLD := "res://scenes/world/old_qingshan.tscn"
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file(WORLD)
	await scene_changed
	var world := current_scene
	var rig = world.get_node("CameraRig")
	var ids := PackedStringArray()
	for site: Dictionary in rig.sites:
		ids.append(site.id)
	_check(ids.size() == 7 and ids[0] == "library", "First arrival must open at the old Dongwu hall")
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
		_check(rig.site_index == index and world.get_node("%Site").text == site.name, "Wrong stop at " + str(site.id))
		world.get_node("%Mode").pressed.emit()
		var start: Vector3 = rig.position
		var feet := Vector2(start.x, start.z)
		_check(rig.walking and rig.surface.walkable(feet), "Blocked landing: " + str(site.id))
		_check(absf(start.y - rig.surface.floor_height(feet) - rig.EYE_HEIGHT) < .02, "Floating landing: " + str(site.id))
		Input.action_press("walk_forward")
		await physics_frame
		await physics_frame
		Input.action_release("walk_forward")
		_check(Vector2(rig.position.x, rig.position.z).distance_to(feet) > .01, "Could not walk from " + str(site.id))
		world.get_node("%Mode").pressed.emit()
		world.get_node("%Next").pressed.emit()
	_check(rig.site_index == 0, "Tour must cycle back to the first site")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: seven old-village models, viewpoints and walkable arrivals")
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
