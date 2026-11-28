extends SceneTree
## Pass -- --arrival-captures with a graphics display for frame-matching checks.

const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const HUB := "res://scenes/ui/village_hub.tscn"
var failures := PackedStringArray()
var captures := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var journal = root.get_node("OldVisit")
	var link = root.get_node("TaskLink")
	var preferences = root.get_node("EntryPreferences")
	var scratch := DirAccess.create_temp("qingshan-arrival-test")
	var store = root.get_node("GameStore")
	store.save_path = scratch.get_current_dir().path_join("campaign.json")
	store.map_save_path = scratch.get_current_dir().path_join("chapter.json")
	store.meta_path = scratch.get_current_dir().path_join("meta.json")
	journal.save_path = scratch.get_current_dir().path_join("visits.json")
	preferences.save_path = scratch.get_current_dir().path_join("preferences.json")
	preferences.reduced_motion = true
	captures = "--arrival-captures" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"

	change_scene_to_file(HUB)
	await scene_changed
	current_scene.activate_item("book")
	await _until(func() -> bool: return current_scene.get_node("Panorama").is_visible_in_tree())
	var arrival = current_scene.get_node("Arrival")
	var lake: Vector2 = current_scene.screen_point("lake")
	var card := Rect2(lake - Vector2(30, 18), Vector2(60, 36))
	# Failure leaves the panorama and last destination intact and permits retry.
	arrival.travel("unknown", card)
	_check(arrival.phase == arrival.Phase.ERROR and link.active().is_empty(), "Unknown destination")
	arrival.get_node("%Action").pressed.emit()
	_check(not arrival.busy and not arrival.visible, "Dismiss a failed journey")
	var extras: Array = link.tasks()["old_walk"].preload
	extras.append("res://assets/models/old_qingshan/missing.scn")
	preferences.reduced_motion = true
	arrival.travel("lake", card)
	await _until(func() -> bool: return arrival.phase == arrival.Phase.ERROR)
	_check(journal.visited.is_empty() and link.active().is_empty() and current_scene.scene_file_path == HUB, "Failed load keeps the panorama")
	extras.pop_back()
	arrival.get_node("%Action").pressed.emit()

	preferences.reduced_motion = false
	var start := Time.get_ticks_msec()
	current_scene.activate_item("lake")
	var origin: Rect2 = arrival.get_node("Print").get_rect()
	_check(arrival.phase == arrival.Phase.OPEN and origin.has_point(current_scene.screen_point("lake")), "Journey starts on the selected ticket")
	await _until(func() -> bool: return Time.get_ticks_msec() - start > 420)
	if captures:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://screenshots/field_arrival.png") == OK, "Save the map-to-village transition")
	await _until(func() -> bool: return arrival.phase == arrival.Phase.LOAD)
	var photo: TextureRect = arrival.get_node("Print")
	_check(photo.position.is_zero_approx() and photo.size.is_equal_approx(arrival.size), "Photo covers viewport before loading")
	var reference: Image
	if captures:
		await RenderingServer.frame_post_draw
		reference = root.get_texture().get_image()
	await _until(func() -> bool: return current_scene != null and current_scene.scene_file_path == VILLAGE)
	_check(is_instance_valid(arrival) and arrival.is_visible_in_tree(), "Cover survives the scene swap")
	_check(current_scene.get_node("CameraRig").sites[current_scene.get_node("CameraRig").site_index].id == "lake", "Arrive at the chosen site")
	await _wait_until_gone(arrival.get_instance_id())
	if captures:
		current_scene.get_node("Overlay").hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var real := root.get_texture().get_image()
		var difference := _image_difference(reference, real)
		print("Plate to first view mean channel difference: ", difference)
		_check(difference < 0.05, "Destination plate must match live camera")
	print("Animated arrival and reveal: %d ms" % (Time.get_ticks_msec() - start))

	current_scene.top_actions.map_button.pressed.emit()
	await scene_changed
	_check(current_scene.get_node("Panorama").is_visible_in_tree(), "The village returns directly to the panorama")
	arrival = current_scene.get_node("Arrival")
	current_scene.activate_item("market")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await process_frame
	await process_frame
	_check(arrival.phase != arrival.Phase.OPEN, "Escape skips the camera movement")
	await _wait_until_gone(arrival.get_instance_id())
	_check(journal.last_site == "market", "Skip still honors destination")

	current_scene.top_actions.map_button.pressed.emit()
	await scene_changed
	_check(current_scene.get_node("Panorama").is_visible_in_tree(), "Skipping a trip preserves the return map")
	arrival = current_scene.get_node("Arrival")
	preferences.reduced_motion = true
	current_scene.activate_item("enter")
	_check(arrival.phase == arrival.Phase.LOAD, "Reduced motion bypasses the push-in")
	await _wait_until_gone(arrival.get_instance_id())
	_check(journal.last_site == "market", "Continue uses the last destination")

	unload_current_scene()
	await process_frame
	await process_frame
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: matching photo, selected destination, retry, skip, reduced motion and continue")
	quit(0 if failures.is_empty() else 1)


func _wait_until_gone(id: int) -> void:
	await _until(func() -> bool: return not is_instance_id_valid(id))


func _until(predicate: Callable) -> void:
	var stop := Time.get_ticks_msec() + 20000
	while not predicate.call() and Time.get_ticks_msec() < stop:
		await process_frame
	_check(predicate.call(), "Timed out waiting for arrival")


func _image_difference(a: Image, b: Image) -> float:
	# Compare away from the loading receipt and the animated reservoir ripples.
	var error := 0.0
	var count := 0
	for y in range(12, a.get_height() / 2, 11):
		for x in range(12, a.get_width() - 12, 11):
			var before := a.get_pixel(x, y)
			var after := b.get_pixel(x, y)
			error += (absf(before.r - after.r) + absf(before.g - after.g) + absf(before.b - after.b)) / 3.0
			count += 1
	return error / count


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
