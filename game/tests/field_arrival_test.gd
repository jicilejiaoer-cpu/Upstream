extends SceneTree
## Pass -- --arrival-captures with a graphics display for frame-matching checks.

const FieldPacks := preload("res://src/link/field_resource_packs.gd")
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const HUB := "res://scenes/ui/village_hub.tscn"
const CHAPTER_POSE := {"x": 1.0, "z": 2.25, "yaw": 0.79}
const LEGACY_SCHOOL_POSE := {"x": -371.88, "z": 292.71, "yaw": -0.48, "pitch": 0.13}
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

	# A loadable audio clip is valid as an extra but cannot be the destination scene.
	var village_manifest: Dictionary = link.tasks()["old_walk"]
	var original_scene: String = village_manifest.scene
	village_manifest.scene = "res://tasks/chen_accounts/abacus.wav"
	arrival.travel("lake", card)
	await _until(func() -> bool: return arrival.phase == arrival.Phase.ERROR)
	village_manifest.scene = original_scene
	_check(journal.visited.is_empty() and link.active().is_empty() and current_scene.scene_file_path == HUB, "A non-scene destination keeps the current map and bookmark intact")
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

	await _continue_partial_chen_desk()
	await _check_chapter_continue("longwuli_home", "school")
	await _check_chapter_continue("viral_weekend", "lake")
	await _open_bookmark("viral_weekend", "lake", true)
	_check_village_view("lake", "Explicit lake ticket despite a chapter bookmark")
	await _open_bookmark("removed_task", "school")
	_check_village_view("school", "Bookmark for a removed task")
	await _open_bookmark("longwuli_home", "lake")
	_check_village_view("lake", "Bookmark for a task from another site")
	await _open_bookmark("", "school")
	var legacy_rig = current_scene.get_node_or_null("CameraRig")
	_check(link.active() == "old_walk" and legacy_rig != null, "A v1 bookmark without a task reopens the village")
	if legacy_rig:
		_check(legacy_rig.walking and legacy_rig.sites[legacy_rig.site_index].id == "school", "Keep a legacy walk in the original courtyard")
		var legacy_pose: Dictionary = legacy_rig.walk_pose()
		for component: String in LEGACY_SCHOOL_POSE:
			_check(legacy_pose.has(component) and is_equal_approx(legacy_pose[component], LEGACY_SCHOOL_POSE[component]), "Restore v1 walk component " + component)

	unload_current_scene()
	await process_frame
	await process_frame
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: matching photo, selected destination, chapter bookmarks and both resource-pack entry retries")
	quit(0 if failures.is_empty() else 1)


func _continue_partial_chen_desk() -> void:
	var link := root.get_node("TaskLink")
	var journal := root.get_node("OldVisit")
	var store := root.get_node("GameStore")
	var transition := root.get_node("SceneTransition")
	current_scene.top_actions.map_button.pressed.emit()
	await scene_changed
	await _until(func() -> bool: return not transition.busy)
	var hub = current_scene
	var manifest: Dictionary = link.tasks()["chen_accounts"]
	var desk_scene: String = link.resources("chen_accounts")[0]
	var card := hub.get_node("TaskCard") as Control
	var original_loader = link._field_packs
	root.get_node("EntryPreferences").set_reduced_motion(false)
	var scratch := DirAccess.create_temp("qingshan-arrival-pack-test")
	var card_pack := _pack_probe(scratch.get_current_dir().path_join("card"))
	var card_probe: Dictionary = card_pack.probe
	link._field_packs = card_pack.loader
	manifest.preload.append(card_pack.extra)
	_check(not ResourceLoader.exists(card_pack.extra), "The card has a declared resource available only in the pack")
	hub.activate_item("task:chen_accounts")
	var before := _save_files()
	_check(card.is_visible_in_tree(), "Chen's task card opens from the village map")
	card.get_node("%EnterTask").pressed.emit()
	card.get_node("%EnterTask").pressed.emit()
	await _until(func() -> bool: return not card_probe.requests.is_empty())
	_check(transition.last_progress > 0 and transition.is_visible_curtain(), "Download progress appears on the task scroll")
	card.close_card()
	await _until(func() -> bool: return not transition.busy)
	_check(card_probe.requests == ["packs/chen.pck"], "Double-clicking the task card starts one request for the selected field")
	_check(card.visible and card.get_node("%EnterTask").text == "重试" and card.get_node("%TaskNote").is_visible_in_tree(), "A failed download keeps Chen's card and focuses its retry action")
	_check(root.gui_get_focus_owner() == card.get_node("%EnterTask") and link.active().is_empty() and _save_files() == before, "A failed task-card download preserves focus, the bookmark, settings, and campaign")
	card_probe.online = true
	card.get_node("%EnterTask").pressed.emit()
	await scene_changed
	await _until(func() -> bool: return not transition.busy)
	var desk = current_scene
	_check(ResourceLoader.exists(card_pack.extra) and desk.scene_file_path == desk_scene, "The pin enters with the resource supplied by the newly mounted pack")
	manifest.preload.erase(card_pack.extra)
	_check(desk.select_note("compensation") and desk.place_note("compensation"), "Place only the compensation slip before leaving Chen's desk")
	desk.top_actions.map_button.pressed.emit()
	await scene_changed
	await _until(func() -> bool: return not transition.busy)
	journal.load_journal()
	store.begin_chapter_map()
	var saved := FileAccess.get_file_as_bytes(store.map_save_path)
	_check(journal.last_site == "market" and journal.last_task == "chen_accounts", "The actual unfinished desk records the market bookmark")
	hub = current_scene
	hub.activate_item("close")
	_check(hub.book.is_visible_in_tree(), "The player returns to the book cover before continuing")
	var hub_id: int = hub.get_instance_id()
	var arrival = hub.arrival
	var receipt: int = arrival.get_instance_id()
	root.get_node("EntryPreferences").set_reduced_motion(true)
	var cover_pack := _pack_probe(scratch.get_current_dir().path_join("cover"))
	var cover_probe: Dictionary = cover_pack.probe
	link._field_packs = cover_pack.loader
	manifest.preload.append(cover_pack.extra)
	_check(not ResourceLoader.exists(cover_pack.extra), "The bookmarked chapter requires a resource absent from the base pack")
	before = _save_files()
	hub.activate_item("book")
	hub.activate_item("book")
	await _until(func() -> bool: return not cover_probe.requests.is_empty())
	_check(arrival.get_node("%Progress").is_visible_in_tree() and arrival.get_node("%Progress").value > 0, "Cover download progress appears on the selected destination photograph")
	await _until(func() -> bool: return arrival.phase == arrival.Phase.ERROR)
	_check(cover_probe.requests == ["packs/chen.pck"], "The cover requests Chen's bookmarked field once, even though the market also hosts the village walk")
	_check(hub.book.is_visible_in_tree() and arrival.get_node("%Action").text == "返回封面" and link.active().is_empty(), "The failed resume restores the original cover with an actionable error")
	arrival.get_node("%Action").pressed.emit()
	_check(not arrival.busy and _save_files() == before, "A failed cover download preserves the handwritten bookmarks and settings byte for byte")
	cover_probe.online = true
	hub.activate_item("book")
	await _until(func() -> bool: return not is_instance_id_valid(hub_id) or arrival.phase == arrival.Phase.ERROR)
	if not is_instance_id_valid(hub_id):
		await _wait_until_gone(receipt)
	link._field_packs = original_loader
	_check(cover_probe.requests.size() == 2 and card_probe.requests.size() == 2, "Both retries fetch again and mount the verified pack")
	var reopened: bool = current_scene != null and current_scene.scene_file_path == desk_scene and link.active() == "chen_accounts" and ResourceLoader.exists(cover_pack.extra)
	manifest.preload.erase(cover_pack.extra)
	_check(reopened, "Cover Continue reopens Chen's unfinished desk with its abacus audio preloaded")
	if reopened:
		desk = current_scene
		_check(desk.cards.compensation.position == desk.slots.compensation and desk.cards.work_note.position == desk.homes.work_note, "The compensation slip stays posted and the labor slip awaits placement")
		_check(not desk.completed_on_arrival and desk.completion_plays == 0 and not desk.seal.visible, "Resuming neither stamps the ledger nor replays its reward")
		_check(FileAccess.get_file_as_bytes(store.map_save_path) == saved, "Returning through the cover preserves Chen's partial checkpoint byte for byte")


func _save_files() -> Dictionary:
	var store := root.get_node("GameStore")
	var saved := {}
	for path: String in [store.map_save_path, store.save_path, store.meta_path, root.get_node("OldVisit").save_path, root.get_node("EntryPreferences").save_path]:
		saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	return saved


func _pack_probe(folder: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(folder)
	var pack := folder.path_join("field.pck")
	var source := folder.path_join("source.tres")
	var extra := "res://arrival_pack_%s.tres" % folder.get_file()
	var output := FileAccess.open(source, FileAccess.WRITE)
	output.store_string('[gd_resource type="Gradient" format=3]\n[resource]\n')
	output.close()
	var packer := PCKPacker.new()
	_check(packer.pck_start(pack) == OK and packer.add_file(extra, source) == OK and packer.flush() == OK, "Create an actual pack for the retry")
	var manifest := folder.path_join("manifest.json")
	var row := {"file": "packs/chen.pck", "size": FileAccess.get_file_as_bytes(pack).size(), "sha256": FileAccess.get_sha256(pack)}
	var walk := row.duplicate()
	walk.file = "packs/walk.pck"
	output = FileAccess.open(manifest, FileAccess.WRITE)
	output.store_string(JSON.stringify({"version": 1, "tasks": {"chen_accounts": row, "old_walk": walk}}))
	output.close()
	var probe := {"online": false, "requests": []}
	var fetch := func(filename: String, _size: int, part: String, report: Callable) -> bool:
		probe.requests.append(filename)
		report.call(0.5)
		await process_frame
		await process_frame
		return probe.online and DirAccess.copy_absolute(pack, part) == OK
	return {"loader": FieldPacks.new(manifest, folder.path_join("cache"), fetch), "probe": probe, "extra": extra}


func _check_chapter_continue(task: String, site: String) -> void:
	var link = root.get_node("TaskLink")
	var store = root.get_node("GameStore")
	var partial: Dictionary = link.tasks()[task].fixtures.partial
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": partial}))
	file.close()
	var checkpoint := FileAccess.get_file_as_bytes(store.map_save_path)
	store.begin_chapter_map()
	await _open_bookmark(task, site)
	_check(FileAccess.get_file_as_bytes(store.map_save_path) == checkpoint, "Continue must preserve the chapter checkpoint for " + task)
	var matched: bool = current_scene != null and current_scene.scene_file_path == link.resources(task)[0] and link.active() == task
	_check(matched, "Cover Continue must reopen " + task + " at " + site)
	if not matched:
		return
	var scene = current_scene
	for field: String in partial.tasks[task]:
		_check(scene.record.get(field) == partial.tasks[task][field], "Restore " + task + "." + field)
	var feet := Vector2(scene.player.position.x, scene.player.position.z)
	_check(feet.is_equal_approx(Vector2(CHAPTER_POSE.x, CHAPTER_POSE.z)) and is_equal_approx(scene.roam.cam_yaw, CHAPTER_POSE.yaw),
			"Restore the walker's position and heading in " + task)


func _open_bookmark(task: String, site: String, explicit_ticket := false) -> void:
	unload_current_scene()
	await process_frame
	var journal = root.get_node("OldVisit")
	if task.is_empty():
		var file := FileAccess.open(journal.save_path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 1, "visited": [site], "last_site": site, "walk": LEGACY_SCHOOL_POSE}))
		file.close()
	else:
		journal.record_stop(site, CHAPTER_POSE, task)
	journal.load_journal()
	change_scene_to_file(HUB)
	await scene_changed
	var hub = current_scene
	_check(hub.book.is_visible_in_tree(), "Load the cover before following the bookmark")
	var photograph: int = hub.arrival.get_instance_id()
	if explicit_ticket:
		hub.activate_item("index")
		await _until(func() -> bool: return hub.panorama.is_visible_in_tree() and not hub.book.visible)
		hub.activate_item(site)
	else:
		hub.activate_item("book")
	await _wait_until_gone(photograph)


func _check_village_view(site: String, route: String) -> void:
	var link = root.get_node("TaskLink")
	var matched: bool = current_scene != null and current_scene.scene_file_path == VILLAGE and link.active() == "old_walk"
	_check(matched, route + " must open the village walk")
	if matched:
		var rig = current_scene.get_node("CameraRig")
		_check(rig.sites[rig.site_index].id == site and not rig.walking, route + " must use the site's own viewpoint")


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
