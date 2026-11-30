extends SceneTree
## Trace the physical book, free village exploration and the first guided task.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const PANORAMA := "res://scenes/ui/field_panorama.tscn"
const EXHIBITS := {
	"%Gallery": "res://scenes/ui/asset_gallery.tscn",
	"%Theater": "res://scenes/ui/story_theater.tscn",
}
var failures: Array[String] = []
var arrival_id := 0


class PendingRoamingPack extends "res://src/link/field_resource_packs.gd":
	signal received(ok: bool)
	var requests := PackedStringArray()

	func prepare(id: String, report := Callable()) -> bool:
		requests.append(id)
		report.call(0.42)
		return await received


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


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
	await physics_frame
	await physics_frame
	await process_frame


func _key(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		root.push_input(event, true)
	await physics_frame
	await process_frame


func _arrived(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			if path == VILLAGE and is_instance_id_valid(arrival_id):
				continue
			await physics_frame
			await physics_frame
			await process_frame
			return true
	failures.append("Did not reach %s" % path)
	return false


func _map_visible(expected: bool) -> bool:
	var map: Control = current_scene.get_node("Panorama")
	var deadline := Time.get_ticks_msec() + 8000
	# The map fades in over the turning cover; capture only after the cover exits.
	var cover := current_scene.get_node("Book") as CanvasItem
	while Time.get_ticks_msec() < deadline:
		if map.is_visible_in_tree() == expected and cover.is_visible_in_tree() != expected:
			await process_frame
			return true
		await process_frame
	failures.append("Panorama visibility must be %s" % expected)
	return false


func _item(id: String) -> void:
	arrival_id = current_scene.arrival.get_instance_id()
	var at: Vector2 = current_scene.screen_point(id)
	if not root.get_visible_rect().has_point(at):
		failures.append("Item is off screen: %s" % id)
		return
	await _click(at)


func _contents_button(name: String) -> void:
	var records: Control = current_scene.get_node("FieldRecords")
	if not records.is_visible_in_tree():
		await _item("archive")
	var button := records.get_node(name) as Button
	if button.is_visible_in_tree():
		await _click(button.get_global_rect().get_center())
	else:
		failures.append("Missing contents action: " + name)


func _capture(name: String) -> void:
	if "--desk-capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/%s.png" % name
	_check(root.get_texture().get_image().save_png(path) == OK, "Save " + name)


func _return_to_map() -> bool:
	var back := get_first_node_in_group("village_hub_return") as Button
	if not back or not back.is_visible_in_tree():
		failures.append("Missing return button in %s" % current_scene.scene_file_path)
		return false
	await _click(back.get_global_rect().get_center())
	if not await _arrived(HUB):
		return false
	return await _map_visible(true)


func _check_pin_layout() -> void:
	var link := root.get_node("TaskLink")
	var completed := {}
	for id: String in link.tasks():
		completed[id] = {"done": true}
	var states: Array[Dictionary] = [link.snapshot(), {"spring": true, "tasks": completed}]
	var map := load(PANORAMA).instantiate() as Control
	root.add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for window: Vector2 in [Vector2(1280, 720), Vector2(390, 844), Vector2(768, 900)]:
		map.size = window
		for state in states:
			map.set_growth_snapshot(state)
			for zoom: float in [1.0, 2.4]:
				map._chart.reset()
				map._chart.zoom_by(zoom)
				var occupied: Array[Rect2] = []
				for site: String in map._sites:
					occupied.append(map._hit_rects[site])
				for task_id: String in map.visible_task_pin_ids():
					var key := "task:" + task_id
					var hit: Rect2 = map._hit_rects[key]
					for obstacle in occupied:
						_check(not hit.intersects(obstacle), "Visible pin %s overlaps at %s and zoom %.1f" % [task_id, window, zoom])
					occupied.append(hit)
					var point: Vector2 = map.screen_point(key)
					if map.chart_rect().has_point(point):
						_check(map._pick(point - map._chart.global_position) == key, "Visible %s pin picks its own task at %s" % [task_id, window])
		var footer: Control = map.get_node("Footer")
		var explore: Button = footer.actions.explore_village
		_check(Rect2(Vector2.ZERO, window).encloses(explore.get_rect()), "Roaming button fits at %s" % window)
		for neighbor: Button in [footer.actions.archive, footer.actions.enter]:
			_check(not explore.get_rect().intersects(neighbor.get_rect()), "Roaming button clears %s at %s" % [neighbor.name, window])
	map.free()


func _check_roaming_download(hub: Control) -> void:
	var link := root.get_node("TaskLink")
	var original_loader = link._field_packs
	var delayed := PendingRoamingPack.new()
	link._field_packs = delayed
	var button: Button = hub.panorama.get_node("Footer").actions.explore_village
	await _key(KEY_R)
	await _key(KEY_R)
	_check(delayed.requests == PackedStringArray(["village_exploration"]) and button.disabled and "42%" in button.text,
			"The R shortcut requests the exploration pack once and displays progress")
	delayed.received.emit(false)
	_check(current_scene == hub and not button.disabled and root.gui_get_focus_owner() == button,
			"Failure leaves the panorama open and focuses the roaming retry button")
	await _item("explore_village")
	hub.activate_item("archive")
	delayed.received.emit(true)
	_check(current_scene == hub and hub.records.visible and delayed.requests.size() == 2 and not button.disabled,
			"Clicking retry starts a new request and opening the journal cancels a late scene change")
	link._field_packs = original_loader
	hub.records.close_page()


func _exercise_routes() -> void:
	var hub = current_scene
	var map: Control = hub.get_node("Panorama")
	_check(map.scene_file_path == PANORAMA, "The opening book leads to the panorama scene")
	_check(not map.visible, "A new game opens on the closed book")
	for id in ["enter", "lake", "fund", "hearth", "water", "archive"]:
		_check(not root.get_visible_rect().has_point(hub.screen_point(id)), "A closed book has no %s hotspot" % id)
		hub.activate_item(id)
	await _click(Vector2(4, 4))
	_check(current_scene == hub and not hub.get_node("Arrival").busy and not hub.get_node("FieldMenu").visible and not hub.get_node("FieldRecords").visible,
			"The closed book must not expose village or menu routes")
	await _capture("field_book")
	var book = hub.get_node("Book")
	var cover := book.find_child("FrontCover", true, false) as Node3D
	if not cover:
		failures.append("The book must contain the hinged front cover")
		return
	var shut: float = cover.rotation.z
	await _item("book")
	var moving := false
	var deadline := Time.get_ticks_msec() + 5000
	while not map.visible and Time.get_ticks_msec() < deadline:
		if book.opening_progress > 0.05 and absf(angle_difference(cover.rotation.z, shut)) > 0.05:
			moving = true
			break
		await process_frame
	_check(moving, "The physical cover turns before revealing the map")
	if not await _map_visible(true):
		return
	_check(map.get_global_rect().is_equal_approx(root.get_visible_rect()), "The panorama fills the game viewport")
	var screen := root.get_visible_rect()
	var paper: Rect2 = map.sheet_rect()
	_check(map.get_node("Sheet").get_global_rect().is_equal_approx(paper) and paper.is_equal_approx(screen),
			"The printed survey occupies the whole window")
	var meters: Rect2 = map.hud_rect()
	_check(meters.has_area() and screen.encloses(meters) and meters.get_center().y < screen.get_center().y,
			"The three readings float at the upper edge of the survey")
	await _capture("village_hub")
	await _choose_free_exploration()
	await _check_roaming_download(hub)
	root.get_node("EntryPreferences").set_reduced_motion(true)
	await _contents_button("%MenuCover")
	if not await _map_visible(false):
		return
	await _item("book")
	if not await _map_visible(true):
		return
	var first_guide := map.get_node_or_null("FirstVisitGuide") as Control
	_check(first_guide != null and not first_guide.is_visible_in_tree(), "Closing and reopening the map honors the skipped guide")

	await _item("enter")
	if not await _arrived(VILLAGE):
		return
	var rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == "library", "First entry starts at the old Dongwu hall")
	if not await _return_to_map():
		return

	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	var visit = root.get_node("OldVisit")
	_check(catalog.sites.size() == 7, "Seven site visits are available")
	for site: Dictionary in catalog.sites:
		await _item(site.id)
		if not await _arrived(VILLAGE):
			return
		rig = current_scene.get_node("CameraRig")
		_check(rig.sites[rig.site_index].id == site.id, "Clicking %s arrives at its camera" % site.name)
		if site == catalog.sites.back():
			await _click(current_scene.get_node("%Mode").get_global_rect().get_center())
			_check(rig.walking, "Switch to walking at the final landmark")
		if not await _return_to_map():
			return
		_check(visit.is_visited(site.id), "Remember the visit to %s" % site.name)
		var stamp := current_scene.get_node("Panorama").get_node_or_null("%Signs/Visit" + String(site.id).to_pascal_case()) as Label
		_check(stamp != null and stamp.is_visible_in_tree() and stamp.text == "已访", "Show the visited stamp for %s" % site.name)

	visit.load_journal()
	_check(visit.visited.size() == 7, "All seven visits survive a checkpoint reload")
	await _item("enter")
	if not await _arrived(VILLAGE):
		return
	rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == catalog.sites.back().id and rig.walking,
			"The panorama entry restores the last landmark and walking mode")
	if not await _return_to_map():
		return

	await _contents_button("%MenuSettings")
	var menu = current_scene.get_node("FieldMenu")
	_check(menu.get_node("%Settings").is_visible_in_tree(), "The map opens preferences")
	await _click(menu.get_node("%Close").get_global_rect().get_center())
	await _contents_button("%MenuJournal")
	for entry: String in EXHIBITS:
		menu = current_scene.get_node("FieldMenu")
		if not menu.get_node(entry).is_visible_in_tree():
			failures.append("The map journal must open to its contents")
			return
		await _click(menu.get_node(entry).get_global_rect().get_center())
		if not await _arrived(EXHIBITS[entry]) or not await _return_to_map():
			return
	menu = current_scene.get_node("FieldMenu")
	_check(menu.get_node("%Journal").is_visible_in_tree(), "Exhibits reopen the journal over the panorama")
	await _click(menu.get_node("%Close").get_global_rect().get_center())
	_check(current_scene.get_node("Panorama").is_visible_in_tree(), "Closing the journal leaves the panorama visible")


func _choose_free_exploration() -> void:
	var hub = current_scene
	var guide: Control = hub.panorama.get_node_or_null("FirstVisitGuide")
	if guide == null or not guide.is_visible_in_tree():
		failures.append("A first-time visitor sees the guide on the map")
		return
	await _item("water")
	if not hub.records.is_visible_in_tree() or hub.records.active_page != "water":
		failures.append("The guide leaves map readings directly accessible")
		return
	await _click(hub.records.get_node("%BackMap").get_global_rect().get_center())
	if not guide.is_visible_in_tree():
		await _item("first_visit_guide")
	var skip := guide.find_child("GuideSkip", true, false) as Button
	if skip == null:
		failures.append("The first-visit guide offers free exploration")
		return
	await _click(skip.get_global_rect().get_center())
	var prefs = root.get_node("EntryPreferences")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(prefs.save_path))
	_check(not guide.is_visible_in_tree() and saved.get("first_visit_guide_dismissed") == true,
			"Free exploration closes the guide and persists the player's preference")
	await _item("first_visit_guide")
	_check(guide.is_visible_in_tree(), "The map can reopen the skipped guide")
	await _key(KEY_ESCAPE)
	_check(not guide.is_visible_in_tree() and hub.panorama.is_visible_in_tree() and not hub.task_card.visible,
			"Escape closes only the guide, leaving every village destination available")


func _check_guided_entry(path: String) -> void:
	var link = root.get_node("TaskLink")
	var store = root.get_node("GameStore")
	var visits = root.get_node("OldVisit")
	var prefs = root.get_node("EntryPreferences")
	if not prefs.has_method("set_first_visit_guide_dismissed"):
		failures.append("The device preferences must remember the first-visit guide")
		return
	visits.save_path = path.path_join("skipped-device-visits.json")
	store.map_save_path = path.path_join("skipped-device-chapter.json")
	store.begin_chapter_map()
	if not await _open_map_with_keyboard():
		return
	var guide: Control = current_scene.panorama.get_node_or_null("FirstVisitGuide")
	if guide == null:
		failures.append("The map has a first-visit guide")
		return
	_check(not guide.is_visible_in_tree(), "The device's skip preference is honored even on a second fresh campaign")

	prefs.set_first_visit_guide_dismissed(false)
	visits.save_path = path.path_join("guided-visits.json")
	store.map_save_path = path.path_join("returning-chapter.json")
	# Older partial chapter saves may have an action recorded without a revision counter.
	var partial: Dictionary = link.tasks().chen_accounts.fixtures.partial
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": partial}))
	file.close()
	store.begin_chapter_map()
	if not await _open_map_with_keyboard():
		return
	guide = current_scene.panorama.get_node("FirstVisitGuide")
	_check(not guide.is_visible_in_tree(), "An existing chapter with unfinished business suppresses automatic guidance")
	await _item("first_visit_guide")
	_check(guide.is_visible_in_tree(), "A returning player can explicitly read the same guidance")
	await _key(KEY_ESCAPE)

	prefs.set_first_visit_guide_dismissed(false)
	visits.save_path = path.path_join("new-player-visits.json")
	store.map_save_path = path.path_join("new-player-chapter.json")
	store.begin_chapter_map()
	if not await _open_map_with_keyboard():
		return
	var hub = current_scene
	guide = hub.panorama.get_node("FirstVisitGuide")
	var go := guide.find_child("GuideGo", true, false) as Button
	_check(guide.is_visible_in_tree() and go != null and go.has_focus(), "Keyboard entry focuses the first walk on the new guide")
	var pin: Dictionary = link.map_pin("chen_accounts")
	var reason: String = guide.get_node("%Reason").text
	_check(guide.get_node("%Title").text == pin.title and guide.get_node("%Place").text == pin.place
			and not reason.is_empty() and reason in String(pin.summary), "The guide gives Old Chen's location and a reason for the visit")
	await _key(KEY_ENTER)
	var card = hub.task_card
	var enter := card.get_node("%EnterTask") as Button
	if not card.is_visible_in_tree() or not enter.has_focus():
		failures.append("Enter on the guide opens and focuses the first task's ordinary task card")
		return
	_check(enter.text == pin.action_label, "The card offers the first visit to Old Chen")
	await _key(KEY_ENTER)
	if await _arrived(link.resources("chen_accounts")[0]):
		_check(link.active() == "chen_accounts" and "compensation" in link.entry().available,
				"Confirming the card enters the playable accounting task with its first action available")

	await _check_act_transition_primary_button(path)


func _check_act_transition_primary_button(path: String) -> void:
	var link = root.get_node("TaskLink")
	var store = root.get_node("GameStore")
	var visits = root.get_node("OldVisit")
	var prefs = root.get_node("EntryPreferences")
	var transition = root.get_node("SceneTransition")
	prefs.set_reduced_motion(true)
	visits.save_path = path.path_join("act3-visits.json")
	store.map_save_path = path.path_join("act3-chapter.json")
	var act2_done := {
		"version": 1,
		"map": {
			"spring": true,
			"tokens": 33,
			"clarity": 60,
			"warmth": 60,
			"tasks": {
				"chen_accounts": {"done": true},
				"reservoir_sample": {"done": true},
				"fund_charter": {"done": true},
				"shanshui_ledger": {"done": true},
				"spring_thunder": {"done": true},
			},
		},
	}
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(act2_done))
	file.close()
	store.begin_chapter_map()
	visits.record_stop("lake", {}, "spring_thunder")
	visits.load_journal()
	change_scene_to_file(HUB)
	if not await _arrived(HUB):
		return
	var hub = current_scene
	await _item("book")
	if not await _map_visible(true):
		return
	var footer = hub.panorama.get_node("Footer")
	var enter_btn: Button = footer.actions.enter
	var archive_btn: Button = footer.actions.archive
	_check("前往下一章·破礼堂的新大梁" in enter_btn.text, "Bottom primary button explicitly targets Act 3 (破礼堂的新大梁): got '%s'" % enter_btn.text)
	_check(not enter_btn.get_global_rect().intersects(archive_btn.get_global_rect()), "Expanded primary button must not overlap archive button")
	_check(root.get_visible_rect().encloses(enter_btn.get_global_rect()), "Expanded primary button stays within viewport bounds")
	# Click the bottom primary button and ensure it enters east_hall_beam rather than completed spring_thunder.
	await _item("enter")
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == link.resources("east_hall_beam")[0] and not transition.busy:
			break
	_check(current_scene != null and current_scene.scene_file_path == link.resources("east_hall_beam")[0] and link.active() == "east_hall_beam",
			"Clicking bottom primary button after Act 2 enters east_hall_beam, not completed spring_thunder")


func _open_map_with_keyboard() -> bool:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if not await _arrived(HUB):
		return false
	_check(current_scene.book.is_visible_in_tree(), "Start from the normal closed cover")
	await _key(KEY_ENTER)
	return await _map_visible(true)


func _run() -> void:
	var store = root.get_node("GameStore")
	var scratch := DirAccess.create_temp("qingshan-route-test")
	var path := scratch.get_current_dir()
	root.get_node("OldVisit").save_path = path.path_join("visits.json")
	var preferences = root.get_node("EntryPreferences")
	preferences.save_path = path.path_join("prefs.json")
	if preferences.has_method("set_first_visit_guide_dismissed"):
		preferences.set_first_visit_guide_dismissed(false)
	preferences.set_reduced_motion(false)
	store.save_path = path.path_join("campaign.json")
	store.map_save_path = path.path_join("chapter.json")
	store.meta_path = path.path_join("meta.json")
	var phase_before: int = store.phase
	var sim_before: Dictionary = store.sim.duplicate(true)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if "--market-day" in OS.get_cmdline_user_args():
		if await _arrived("res://scenes/main.tscn") and store.phase != store.Phase.MARKET_DAY:
			failures.append("The market demo launch argument must enter market day")
	elif await _arrived(HUB):
		await _exercise_routes()
		_check(store.phase == phase_before and store.sim == sim_before, "Touring preserves simulation progress")
		_check(not FileAccess.file_exists(store.map_save_path) and not FileAccess.file_exists(store.save_path),
				"Touring must not create a campaign or task checkpoint")
		await _check_guided_entry(path)
		_check_pin_layout()
	unload_current_scene()
	# Let the audio mixer release the stopped ambience even on uncapped headless frames.
	for frame in 6:
		await physics_frame
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: book, full-screen panorama, seven village routes and first guided task")
	quit(0 if failures.is_empty() else 1)
