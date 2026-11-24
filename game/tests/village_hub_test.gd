extends SceneTree
## Exercise the desk's 3D hit targets and the full round trip without advancing a task.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const EXHIBITS := {
	"%Gallery": "res://scenes/ui/asset_gallery.tscn",
	"%Theater": "res://scenes/ui/story_theater.tscn",
}
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = down
		root.push_input(click, true)
	# Queue a complete click before Godot drains its 3D pick queue. The desktop
	# cursor may live outside this test window, especially during parallel checks.
	await physics_frame
	await physics_frame
	await process_frame


func _arrived(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			await physics_frame
			await physics_frame
			await process_frame
			return true
	failures.append("Did not reach %s" % path)
	return false


func _desk_item(id: String) -> void:
	var at: Vector2 = current_scene.screen_point(id)
	if not root.get_visible_rect().has_point(at):
		failures.append("Desk item is off screen: %s" % id)
		return
	await _click(at)


func _back_to_desk() -> bool:
	var back := get_first_node_in_group("village_hub_return") as Button
	if not back or not back.is_visible_in_tree():
		failures.append("Missing return button in %s" % current_scene.scene_file_path)
		return false
	await _click(back.get_global_rect().get_center())
	return await _arrived(HUB)


func _journal() -> Control:
	return current_scene.find_child("FieldMenu", true, false) as Control


func _exercise_desk() -> void:
	var desk = current_scene
	var original_size: float = desk.camera.size
	await _desk_item("map")
	await process_frame
	if desk.camera.size >= original_size:
		failures.append("Clicking the folded sheet must bring the camera closer")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	for site: Dictionary in catalog.sites:
		var point: Vector2 = desk.screen_point(site.id)
		if not root.get_visible_rect().has_point(point) or desk._pick(point) != site.id:
			failures.append("Cannot pick the physical label for %s in the map view" % site.name)
	await _desk_item("map")
	if not is_equal_approx(original_size, desk.camera.size):
		failures.append("Clicking the map again must restore the original camera")
	await _desk_item("settings")
	var menu := _journal()
	if not menu or not menu.get_node("%Settings").is_visible_in_tree():
		failures.append("Clicking the settings object should open preferences")
		return
	await _click(menu.get_node("%Close").get_global_rect().get_center())
	await _desk_item("lake")
	if not await _arrived(VILLAGE):
		return
	var rig = current_scene.get_node("CameraRig")
	if rig.sites[rig.site_index].id != "lake":
		failures.append("The selected map pin must choose the arrival camera")
	await _click(current_scene.get_node("%Mode").get_global_rect().get_center())
	if not await _back_to_desk():
		return
	await _desk_item("enter")
	if not await _arrived(VILLAGE):
		return
	rig = current_scene.get_node("CameraRig")
	if rig.sites[rig.site_index].id != "lake" or not rig.walking:
		failures.append("The entry object must resume the previous landmark and walk")
	if not await _back_to_desk():
		return

	await _desk_item("journal")
	for entry: String in EXHIBITS:
		menu = _journal()
		if not menu or not menu.get_node(entry).is_visible_in_tree():
			failures.append("The village journal must open to its contents")
			return
		await _click(menu.get_node(entry).get_global_rect().get_center())
		if not await _arrived(EXHIBITS[entry]) or not await _back_to_desk():
			return
	menu = _journal()
	if not menu.get_node("%Journal").is_visible_in_tree():
		failures.append("Exhibits must return to the village journal")
	else:
		await _click(menu.get_node("%Close").get_global_rect().get_center())


func _run() -> void:
	var store = root.get_node("GameStore")
	var scratch := DirAccess.create_temp("qingshan-route-test")
	var path := scratch.get_current_dir()
	root.get_node("OldVisit").save_path = path.path_join("visits.json")
	var preferences = root.get_node("EntryPreferences")
	preferences.save_path = path.path_join("prefs.json")
	preferences.set_reduced_motion(true)
	store.save_path = path.path_join("campaign.json")
	store.map_save_path = path.path_join("chapter.json")
	var phase_before: int = store.phase
	var sim_before: Dictionary = store.sim.duplicate(true)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if "--market-day" in OS.get_cmdline_user_args():
		if await _arrived("res://scenes/main.tscn") and store.phase != store.Phase.MARKET_DAY:
			failures.append("The market demo launch argument must enter market day")
	elif await _arrived(HUB):
		if "--desk-capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://screenshots/village_hub.png")
		await _exercise_desk()
		if store.phase != phase_before or store.sim != sim_before:
			failures.append("Touring changed simulation progress")
		if FileAccess.file_exists(store.map_save_path) or FileAccess.file_exists(store.save_path):
			failures.append("Touring created a simulation checkpoint")
	unload_current_scene()
	for frame in 6:
		await process_frame
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: village hub navigation")
	quit(0 if failures.is_empty() else 1)
