extends SceneTree
## Run with -- --capture in a graphical Godot session to save both seasonal scenes.

const TASK := "spring_thunder"
const HUB := "res://scenes/ui/village_hub.tscn"
const PATROL := "patrol_xiaolin"
const LOAN := "settle_chen_loan"
const HIRE := "hire_liping"
const RETEST := "retest_water"

var failures := PackedStringArray()
var scratch: DirAccess
var store: Node
var link: Node
var scene: Node
var fixtures: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _seed(state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _enter() -> void:
	_check(link.begin(TASK, {"site": "lake", "home": HUB}), "TaskLink accepts the lake visit")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _unload() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	scene = null


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event, true)


func _open_station(action: String) -> void:
	scene.roam.approach_hotspot(action, true)
	_check(scene.dialogue.is_open(), "%s opens its dialogue on arrival" % action)
	_check(not scene.dialogue.is_typing(), "%s shows immediately under reduced motion" % action)


func _choose(choice: String) -> void:
	_check(scene.dialogue.is_open() and scene.dialogue.trigger_choice(choice), "Visible dialogue offers " + choice)


func _readings(tokens: int, warmth: int, clarity: int) -> void:
	var saved: Dictionary = link.snapshot()
	_check([saved.tokens, saved.warmth, saved.clarity] == [tokens, warmth, clarity],
		"Expected %d tokens, %d warmth, %d clarity; got %d, %d, %d" % [
			tokens, warmth, clarity, saved.tokens, saved.warmth, saved.clarity])


func _reject(op: String, args := {}) -> void:
	var before: Dictionary = link.snapshot()
	_check(not link.submit(op, args) and link.snapshot() == before, "%s %s rejected atomically" % [op, args])


func _capture(suffix: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	# Wait for the last dialogue choice to finish fading into the screenshot.
	await create_timer(0.5).timeout
	RenderingServer.force_draw(false)
	var path := "res://screenshots/spring_thunder_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Save " + path)
	print("Captured ", path)


func _check_season(winter: bool) -> void:
	var night: Node3D = scene.world.get_node("NightPeople")
	var shore: Node3D = scene.world.get_node("WinterVisit")
	_check(scene.world.winter == winter and shore.visible == winter and night.visible != winter,
		"Season restores the appropriate people and station")
	var names := ["TeaFarmer"] if winter else ["Xiaolin", "Kangbo", "Chen", "Liping"]
	var group := shore if winter else night
	for person: String in names:
		var clip := group.get_node(person).find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(clip != null and clip.speed_scale == 0.0, person + " rests in a still pose under reduced motion")


func _test_locked_and_alternatives() -> void:
	_seed({})
	await _enter()
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Fresh visit respects the ledger prerequisite")
	_check(scene.roam.camera.current and scene.actions.visible and scene.meter.visible, "Fresh visit has its camera and HUD")
	_reject(PATROL, {"choice": "report"})
	await _unload()

	# Even a fully staffed patrol cannot be settled without the signed public ledger.
	var missing: Dictionary = fixtures.winter.duplicate(true)
	missing.tasks.shanshui_ledger.done = false
	_seed(missing)
	await _enter()
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Missing ledger hides pin and blocks retest")
	_reject(RETEST)
	scene.actions.set_journal_open(true)
	_check("公账" in scene.drawer.note_label.text, "Journal explains the missing public ledger")
	await _unload()

	_seed(fixtures.ready)
	await _enter()
	_reject(PATROL)
	_reject(PATROL, {"choice": "unknown"})
	_reject(LOAN)
	_reject(HIRE)
	_reject(RETEST)
	_open_station(PATROL)
	_choose("report")
	_readings(33, 37, 20)
	_check(link.entry().record.xiaolin_choice == "report", "Reporting choice survives settlement")
	_choose("continue")
	_open_station(LOAN)
	_reject(LOAN, {"choice": "unknown"})
	_choose("buyout_force")
	_readings(31, 35, 20)
	_check(link.entry().record.chen_choice == "buyout_force", "Forced buyout is recorded")
	await _unload()

	var poor: Dictionary = fixtures.ready.duplicate(true)
	poor.tokens = 1
	_seed(poor)
	await _enter()
	_open_station(PATROL)
	_check(scene.dialogue.choice_item("advance").disabled, "Unaffordable advance is disabled in the menu")
	_reject(PATROL, {"choice": "advance"})
	_choose("report")
	_reject(LOAN)
	await _unload()
	poor = fixtures.winter.duplicate(true)
	poor.tokens = 1
	poor.tasks[TASK].liping_hired = false
	_seed(poor)
	link.begin(TASK)
	_reject(HIRE)
	_reject(RETEST)
	link.end()


func _test_hud() -> void:
	_check(scene is Node3D and root.get_camera_3d() == scene.roam.camera, "3D patrol opens with roaming camera")
	for size in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit %s" % [size])
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Resource strip fits %s" % [size])
		_check(not scene.meter.get_global_rect().intersects(scene.actions.get_global_rect()), "Readings and actions are separate at %s" % [size])
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.is_visible_in_tree() and bounds.encloses(scene.drawer.get_global_rect()), "Journal opens within %s" % [size])
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes via its button")
	root.size = Vector2i(1280, 800)
	await process_frame


func _arrive_with_keyboard() -> void:
	var point := scene.roam.targets_parent.get_node("Target_" + PATROL) as FieldInteractionPoint
	var stand := point.to_global(point.approach_offset)
	var anchor := point.global_position
	scene.roam.teleport(Vector2(stand.x, stand.z), atan2(stand.x - anchor.x, stand.z - anchor.z))
	scene.roam.update_camera(1.0)
	scene.roam.visit_hud.refresh()
	_check(scene.roam.visit_hud.current == point, "Smallholder interaction is available on site")
	_key(KEY_E, true)
	_key(KEY_E, false)
	_check(scene.dialogue.is_open() and not scene.dialogue.is_typing(), "Pressing E opens the smallholder's complete line")


func _test_main_route() -> void:
	_seed(fixtures.ready)
	await _enter()
	_check(link.map_pin(TASK).get("status") == "new" and link.entry().available == [PATROL], "Ledger opens the night patrol")
	await _test_hud()
	_check_season(false)
	_arrive_with_keyboard()
	_choose("advance")
	_readings(31, 46, 20)
	_check(link.entry().record.xiaolin_choice == "advance", "Tuition advance recorded")
	_reject(PATROL, {"choice": "advance"})

	# Close the scene and recreate the map store from its on-disk checkpoint.
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(link.entry().available == [LOAN] and link.entry().record.xiaolin_choice == "advance", "Mid-patrol visit resumes at Chen's truck")
	_open_station(LOAN)
	_choose(LOAN)
	_readings(29, 48, 20)
	_check(link.entry().record.chen_settled and link.entry().record.chen_choice == "charter_fleet", "Refinancing choice recorded")
	_choose("continue")
	_open_station(HIRE)
	_choose(HIRE)
	_choose("continue")
	_check(link.entry().available == [RETEST] and link.entry().record.liping_hired, "Third household opens winter sampling")
	_readings(27, 49, 20)
	_check_season(true)

	_open_station(RETEST)
	_check(not scene.seal.visible, "Take the winter sample before stamping")
	_choose("draw_sample")
	_check(scene.world.sample_drawn, "New sample appears next to the baseline sample")
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Seal owns confirmation keys during the comparison")
	for size in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "Seal fits %s" % [size])
		for item: Control in scene.dialogue.choice_box.get_children():
			if item.is_visible_in_tree():
				_check(not item.get_global_rect().intersects(scene.seal.get_global_rect()), "Seal clears dialogue choices at %s" % [size])
	await _capture("retest")
	scene.seal.hold_button.button_down.emit()
	scene.seal._process(scene.seal.hold_duration * 0.3)
	scene.seal.hold_button.button_up.emit()
	_check(not scene.seal.holding and not link.entry().record.done, "Releasing the seal early cancels it")
	_key(KEY_SPACE, true)
	_check(scene.seal.holding, "Space starts a seal")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_key(KEY_SPACE, false)
	_check(not scene.seal.holding and not link.entry().record.done, "Losing focus cancels a keyboard seal")
	_key(KEY_SPACE, true)
	scene.seal._process(scene.seal.hold_duration + 0.01)
	_key(KEY_SPACE, false)
	_readings(27, 49, 52)
	_check(link.entry().record.done and link.entry().available.is_empty(), "Complete hold saves the final report")
	_reject(RETEST)
	var persisted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(persisted.map.tasks[TASK].done and persisted.map.clarity == 52, "Completion and water reading written to disk")

	var cues := 0
	var feedback: Dictionary = link.next_feedback()
	while not feedback.is_empty():
		if feedback.group == "cue" and feedback.key == "pesticide_banned":
			cues += 1
			_check(feedback.id == TASK and feedback.after == {"households": 43}, "Cue identifies the 43 households")
		if not link.acknowledge(feedback):
			_check(false, "Pending task feedback can be acknowledged")
			break
		feedback = link.next_feedback()
	_check(cues == 1, "Water improvement emits exactly one map cue")
	await _unload()


func _walk_from_journal(op: String) -> void:
	var start: Vector3 = scene.roam.player.global_position
	scene.actions.set_journal_open(true)
	var button: Button = scene.drawer.shortcut_button(op)
	_check(button != null and button.is_visible_in_tree(), "Journal offers " + op)
	if not button:
		return
	button.pressed.emit()
	for tick in 360:
		await physics_frame
		if scene.dialogue.is_open():
			break
	_check(not scene.drawer.visible and scene.dialogue.is_open(), "Journal route reaches " + op)
	_check(start.distance_to(scene.roam.player.global_position) > 0.3, "Player walks to " + op)
	scene.dialogue.finish_typing()


func _test_normal_walk() -> void:
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	_seed(fixtures.ready)
	await _enter()
	await _walk_from_journal(PATROL)
	scene.roam.update_camera(1.0)
	await _capture("patrol")
	_choose("advance")
	_choose("continue")
	await _walk_from_journal(LOAN)
	_choose(LOAN)
	_choose("continue")
	await _walk_from_journal(HIRE)
	_choose(HIRE)
	_choose("continue")
	var sun := scene.world.find_child("Sunlight", true, false) as DirectionalLight3D
	_check(sun != null, "The daylight preset lights the winter shore")
	if sun:
		await process_frame
		await process_frame
		var dawn := sun.light_energy
		for tick in 75:
			await physics_frame
		_check(scene.world.winter and sun.light_energy > dawn, "Rainy night brightens into winter daylight")
	await _unload()
	prefs.reduced_motion = true


func _test_fixtures() -> void:
	for key in ["partial", "winter", "done"]:
		_seed(fixtures[key])
		await _enter()
		_check_season(key != "partial")
		match key:
			"partial":
				_check(link.entry().available == [LOAN], "Partial fixture restores the loan stop")
				_open_station(LOAN)
				_check(scene.dialogue.choice_item(LOAN) != null, "Partial fixture offers Chen's refinancing")
			"winter":
				_check(link.entry().available == [RETEST], "Winter fixture restores sampling")
				_open_station(RETEST)
				_check(scene.dialogue.choice_item("draw_sample") != null, "Winter fixture offers the sample cup")
			"done":
				var before: Dictionary = link.snapshot()
				_check(link.map_pin(TASK).get("done") and link.entry().available.is_empty(), "Finished report is a revisit on the map")
				_open_station(RETEST)
				_check(not scene.seal.visible and scene.dialogue.choice_item("draw_sample") == null, "Revisit shows the finished report")
				scene.actions.map_button.pressed.emit()
				for frame in 8:
					await process_frame
					if current_scene != null and current_scene.scene_file_path == HUB:
						break
				_check(current_scene != null and current_scene.scene_file_path == HUB, "Map button returns to the village")
				_check(link.active().is_empty() and link.snapshot() == before, "Revisit returns without a second settlement")
		await _unload()


func _run() -> void:
	store = root.get_node("GameStore")
	link = root.get_node("TaskLink")
	scratch = DirAccess.create_temp("upstream-spring-thunder")
	var folder := scratch.get_current_dir()
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	var prefs := root.get_node("EntryPreferences")
	prefs.save_path = folder.path_join("preferences.json")
	prefs.reduced_motion = true
	fixtures = link.tasks().get(TASK, {}).get("fixtures", {})
	if link.resources(TASK).is_empty() or not fixtures.has_all(["ready", "partial", "winter", "done"]):
		push_error("Missing spring_thunder scene or test fixtures")
		quit(1)
		return
	await _test_locked_and_alternatives()
	await _test_main_route()
	await _test_normal_walk()
	await _test_fixtures()
	# Let the village map's audio players finish releasing the ambient stream.
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: spring_thunder choices, prerequisites, save recovery, winter sampling, 43-household cue and map return")
	quit(0 if failures.is_empty() else 1)
