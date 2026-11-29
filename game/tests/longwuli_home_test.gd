extends SceneTree
## Pass -- --capture on a graphical run to save the shared dinner and the academy at night.

const TASK := "longwuli_home"
const HUB := "res://scenes/ui/village_hub.tscn"
const ISSUES := "resolve_frictions"
const DINNER := "share_dinner"
const HIRE := "hire_manager"
const WED := {"step": "course", "night": "wednesday", "lesson": "craft"}
const FRI := {"step": "course", "night": "friday", "lesson": "digital"}
const APPOINT := {"step": "hire"}

var scratch: DirAccess
var link: Node
var store: Node
var scene: Node
var fixtures: Dictionary
var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
		push_error(description)


func _seed(state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _enter() -> void:
	_check(link.begin(TASK, {"site": "school", "home": HUB}), "Academy accepts the active task")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _enter_from_map() -> void:
	change_scene_to_file(HUB)
	await scene_changed
	await process_frame
	var hub := current_scene
	hub.activate_item("book")
	for tick in 60:
		if hub.page == hub.Page.MAP:
			break
		await physics_frame
	hub.activate_item("task:" + TASK)
	var card := hub.get_node("TaskCard")
	var enter := card.get_node("%EnterTask") as Button
	_check(card.is_visible_in_tree() and card.get_node("%TaskTitle").text == "龙坞里的晚饭", "Village pin opens the correct task sheet")
	_check(card.get_node("%TaskObjectives").get_child_count() == 4 and enter.is_visible_in_tree(), "Sheet shows one prerequisite, three objectives, and its entry button")
	_check(card.find_child("Portrait", true, false).texture != null, "Kangbo's portrait is present")
	enter.pressed.emit()
	await scene_changed
	await process_frame
	scene = current_scene
	_check(scene.scene_file_path == link.resources(TASK)[0], "Visitor enters from the village task sheet")


func _unload() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	scene = null


func _reject(op: String, args: Dictionary) -> void:
	var previous: Dictionary = link.snapshot()
	_check(not link.submit(op, args) and link.snapshot() == previous, "%s rejects %s atomically" % [op, args])


func _station(id: String) -> void:
	scene.roam.approach_hotspot(id, true)
	_check(scene.dialogue.is_open() and not scene.dialogue.is_typing(), "Arrival opens " + id + " with reduced motion")


func _choose(id: String) -> void:
	_check(scene.dialogue.is_open() and scene.dialogue.trigger_choice(id), "Visible dialogue offers " + id)


func _point(point: Vector3, pressed: bool) -> void:
	scene.roam.update_camera(1.0)
	var event := InputEventMouseButton.new()
	event.position = scene.roam.camera.unproject_position(point)
	_check(root.get_visible_rect().has_point(event.position), "Clickable object is framed on screen")
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _click(point: Vector3) -> void:
	_point(point, true)
	_point(point, false)


func _capture(suffix: String) -> void:
	if DisplayServer.get_name() == "headless" or "--capture" not in OS.get_cmdline_user_args():
		return
	scene.roam.update_camera(1.0)
	await create_timer(0.5).timeout
	RenderingServer.force_draw(false)
	var path := "res://screenshots/longwuli_home_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the long dinner table")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Academy journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _readings(warmth: int, tokens: int, water := 88, seals := 1) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.warmth, state.tokens, state.clarity, state.vetoes, state.nextRebate] == [warmth, tokens, water, seals, 8],
		"Expected %d warmth, %d tokens, %d water and %d seals, with recurring income intact" % [warmth, tokens, water, seals])


func _dinner_rules() -> void:
	_reject(DINNER, {"step": "sign"})
	_reject(HIRE, APPOINT)
	_reject(ISSUES, {"issue": "unknown"})
	for issue: String in ["operations", "poster", "noise"]:
		_check(link.submit(ISSUES, {"issue": issue}), "Resolve " + issue)
		_reject(ISSUES, {"issue": issue})
	_check(link.entry().record.friction_mask == 7 and link.entry().record.frictions_resolved, "All three daily frictions have been heard")
	_reject(DINNER, {"step": "serve", "dish": 3})
	for dish: String in ["spring_tea", "sourdough", "honey_cake", "bamboo_pork"]:
		_reject(DINNER, {"step": "listen"})
		_check(link.submit(DINNER, {"step": "serve", "dish": dish}), "Serve " + dish)
		_reject(DINNER, {"step": "serve", "dish": dish})
	_reject(DINNER, {"step": "term", "term": "quiet"})
	_check(link.submit(DINNER, {"step": "listen"}), "Kangbo can tell his stories over a complete meal")
	_reject(DINNER, {"step": "listen"})
	for term: String in ["volunteer", "quiet", "elder_seats"]:
		_reject(DINNER, {"step": "sign"})
		_check(link.submit(DINNER, {"step": "term", "term": term}), "Adopt covenant clause " + term)
		_reject(DINNER, {"step": "term", "term": term})
	_check(link.submit(DINNER, {"step": "sign"}), "All three adopted terms earn dinner's five warmth")
	_reject(DINNER, {"step": "sign"})


func _course_rules() -> void:
	_reject(HIRE, APPOINT)
	_reject(HIRE, {"step": "course", "night": "friday", "lesson": "craft"})
	_reject(HIRE, {"step": "course", "night": "wednesday", "lesson": "digital"})
	_reject(HIRE, {"step": "course", "night": "unknown", "lesson": "digital"})
	_check(link.submit(HIRE, FRI), "Friday digital teaching can be scheduled before Wednesday")
	_reject(HIRE, FRI)
	_reject(HIRE, APPOINT)
	_check(link.submit(HIRE, WED), "Wednesday joinery and weaving complete reciprocal teaching")
	_check(link.submit(HIRE, APPOINT), "The academy can deliver the appointment")
	_reject(HIRE, APPOINT)


func _test_rules() -> void:
	var locked: Dictionary = fixtures.courses.duplicate(true)
	locked.tasks.good_neighbor_pact.done = false
	_seed(locked)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Even an open reservoir cannot unlock the academy without the pact")
	_reject(HIRE, APPOINT)
	link.end()
	_seed(fixtures.before_weekend)
	link.begin(TASK)
	_check(link.map_pin(TASK).point == [1980.0, 2330.0] and link.entry().available == [ISSUES], "Pact alone reveals Longwuli before the viral weekend")
	_dinner_rules()
	_readings(86, 37, 78, 2)
	_course_rules()
	_readings(89, 49, 78, 2)
	link.end()
	link.begin("viral_weekend")
	for evidence: String in ["litter", "sample", "habitat"]:
		_check(link.submit("inspect_crisis", {"evidence": evidence}), "Parallel creek survey accepts " + evidence)
	_check(link.submit("guide_ajie", {"choice": "appointment_guide"}) and link.submit("veto_camp", {"choice": "cast_veto"}), "Reservoir crisis can follow the completed academy")
	_readings(94, 49)
	link.end()
	var near_limit: Dictionary = fixtures.ready.duplicate(true)
	near_limit.warmth = 99
	_seed(near_limit)
	link.begin(TASK)
	_dinner_rules()
	_readings(100, 37)
	_course_rules()
	_readings(100, 49)
	link.end()


func _cue() -> Dictionary:
	var cue := {}
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.id == TASK:
			_check(cue.is_empty() and event.key == "new_villagers_settled", "The appointment has exactly one map cue")
			cue = event
		if not link.acknowledge(event):
			_check(false, "Academy feedback can be acknowledged")
			break
		event = link.next_feedback()
	_check(not cue.is_empty(), "Night school opening is reported to the village")
	return cue


func _check_map(cue: Dictionary) -> void:
	var panorama := current_scene.get_node("Panorama")
	_check(panorama.get_node("%FieldIllustration").site_label("school") == "青山学堂", "School site on the atlas is now 青山学堂")
	var ink: ShaderMaterial = panorama._tickets["school"].material_override
	_check(is_equal_approx(ink.get_shader_parameter("restoration"), 1.0), "School restoration is painted on the sheet")
	if not cue.is_empty():
		_check(current_scene._react(cue), "Village responds to the appointed manager")
		var echo := panorama.get_node("%FieldEcho") as Control
		_check(echo.is_visible_in_tree() and "共点夜灯" in echo.accessibility_description, "The wooden umbrella lights up in the village")
	var open := get_first_node_in_group("village_journal_opener") as Button
	_check(open != null and open.is_visible_in_tree(), "Village journal can be opened")
	if not open:
		return
	open.pressed.emit()
	current_scene.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	menu.get_node("%Keepsakes").pressed.emit()
	var list := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for i in list.item_count:
		if list.get_item_text(i) == "龙坞里共居公约":
			found = true
			list.select(i)
			list.item_selected.emit(i)
			break
	var excerpt := menu.get_node("%KeepsakeText") as Label
	_check(found and excerpt.is_visible_in_tree() and excerpt.text == link.tasks()[TASK].keepsake.summary, "The signed covenant is legible in the journal")


func _table(expected: int) -> void:
	_check(scene.world.dish_mask == expected, "Shared table reflects the served dishes")
	var names := ["BambooPork", "HoneyCakes", "Sourdough", "SpringTea"]
	for i in names.size():
		var food := scene.world.get_node("Dishes/" + str(names[i])) as Node3D
		_check(food.is_visible_in_tree() == ((expected & (1 << i)) != 0), "Visible serving matches " + str(names[i]))


func _offer() -> void:
	_choose("read_letter")
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Appointment letter owns the hold control")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "The appointment dock fits " + str(size))
		for item: Control in scene.dialogue.choice_box.get_children():
			if item.is_visible_in_tree():
				_check(not scene.seal.get_global_rect().intersects(item.get_global_rect()), "Appointment and dialogue controls do not overlap")
	_point(scene.world.letter_center(), true)
	_check(scene.seal.holding, "Hold the actual letter to offer it")
	scene.seal._process(scene.seal.hold_duration * 0.25)
	_point(scene.world.letter_center(), false)
	_check(not scene.seal.holding and not link.entry().record.done, "Early release keeps the appointment pending")
	_check(scene.seal.start_hold(&"keyboard"), "Keyboard can hold the letter")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.seal.holding and not link.entry().record.done, "Losing focus does not sign the contract")
	_readings(91, 37)
	_point(scene.world.letter_center(), true)
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_point(scene.world.letter_center(), false)
	await process_frame


func _close_observation() -> void:
	_choose("back" if scene.dialogue.choice_item("back") != null else "continue")


func _main_route() -> void:
	_seed(fixtures.ready)
	await _enter_from_map()
	await _hud()
	for name: String in ["Kangbo", "Jiang", "Liping", "Maker", "Manager"]:
		var resident: Node = scene.world.get_node("People/" + name)
		var motion := resident.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(motion != null and motion.speed_scale == 0, "Reduced motion holds " + name)
	_table(0)
	_station("poster")
	_click(scene.world.friction_center(1))
	_check(link.entry().record.friction_mask == 2, "Inspect the inaccessible poster on the wall")
	_close_observation()
	_station("terrace")
	_choose("noise")
	_close_observation()
	_station("office")
	_choose("operations")
	_check(link.entry().record.frictions_resolved, "Three visits cover noise, accessibility and overworked village staff")
	_close_observation()
	_station("dinner")
	_click(scene.world.dish_center(0))
	_choose("sourdough")
	_table(5)
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_table(5)
	_station("dinner")
	_choose("honey_cake")
	_choose("spring_tea")
	_check("Ⅰ类泉水" in scene.dialogue.subtitle_label.text, "First-class spring tea is served on the restored water route")
	_table(15)
	_choose("hear_history")
	_check("1968" in scene.dialogue.subtitle_label.text and "礼堂" in scene.dialogue.subtitle_label.text, "Kangbo dates the old hall to 1968")
	await _capture("dinner")
	_choose("story_1981")
	_check("1981" in scene.dialogue.subtitle_label.text and "水库" in scene.dialogue.subtitle_label.text, "Kangbo separately dates the reservoir to 1981")
	_choose("large_poster")
	_check(link.entry().record.history_heard, "Maker agrees to put the history into a legible bilingual poster")
	_choose("quiet")
	_choose("elder_seats")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("dinner")
	_check(link.entry().record.term_mask == 3 and not link.entry().record.dinner_shared, "The unsigned charter preserves two adopted terms")
	_choose("volunteer")
	_choose("sign")
	_check(scene.world.dinner_shared and link.entry().record.dinner_shared, "A common dinner and covenant are signed")
	_readings(91, 37)
	_close_observation()
	_station("school")
	_choose("friday")
	_choose("craft")
	_check(link.entry().record.course_mask == 0, "Woodcraft placed on the wrong evening gives feedback without filling the timetable")
	if scene.dialogue.choice_item("digital") == null:
		_choose("friday")
	_choose("digital")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("school")
	_check(link.entry().record.course_mask == 2, "The Friday course survives reentry")
	_choose("wednesday")
	_choose("craft")
	_check(link.entry().record.course_mask == 3 and scene.world.course_mask == 3, "Both directions of teaching are scheduled")
	await _offer()
	_check(scene.world.hired and link.entry().record.done and link.entry().available.is_empty(), "Manager accepts the appointment under the academy umbrella")
	_check(scene.world.get_node("SchoolLights").is_visible_in_tree(), "School lighting is on at night")
	_readings(94, 49)
	await _capture("night_class")
	_reject(HIRE, APPOINT)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(saved.map.tasks[TASK].done and saved.map.tasks[TASK].term_mask == 7 and saved.map.tasks[TASK].course_mask == 3, "The complete charter and timetable are saved")
	var cue := _cue()
	var before: Dictionary = link.snapshot()
	scene.actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty() and before == link.snapshot(), "Map return preserves the completed academy")
	_check_map(cue)
	await _unload()


func _walk(site: String) -> void:
	var start: Vector3 = scene.roam.player.global_position
	scene.actions.journal_button.button_pressed = true
	var route: Button = scene.drawer.shortcut_button(site)
	_check(route != null and route.is_visible_in_tree(), "The journal has a route to " + site)
	if not route:
		return
	route.pressed.emit()
	for tick in 1800:
		await physics_frame
		if scene.roam.active_focus == site and scene.dialogue.is_open():
			break
	_check(scene.roam.active_focus == site and scene.dialogue.is_open(), "A continuous path reaches " + site)
	_check(start.distance_to(scene.roam.player.global_position) > 0.3, "Resident walks to " + site)
	scene.dialogue.finish_typing()
	_close_observation()


func _revisit() -> void:
	_seed({})
	await _enter()
	_station("terrace")
	_check(link.map_pin(TASK).is_empty() and scene.dialogue.choice_item("noise") == null, "The academy waits for the visitor-centre pact")
	await _unload()
	for key: String in ["partial", "table", "signing", "courses"]:
		_seed(fixtures[key])
		await _enter()
		var record: Dictionary = link.entry().record
		match key:
			"partial":
				_check(record.friction_mask == 2 and link.entry().available == [ISSUES], "Resume a single neighbour visit")
			"table":
				_table(5)
			"signing":
				_check(record.term_mask == 3 and link.entry().available == [DINNER], "Resume an unsigned covenant")
			"courses":
				_check(record.course_mask == 1 and link.entry().available == [HIRE], "Resume the Wednesday night course")
		await _unload()
	var before_weekend: Dictionary = fixtures.table.duplicate(true)
	before_weekend.clarity = 78
	before_weekend.tasks.erase("viral_weekend")
	_seed(before_weekend)
	await _enter()
	_station("dinner")
	_choose("spring_tea")
	var description: String = scene.dialogue.subtitle_label.text
	_check("泉水" in description and "Ⅰ类" not in description, "The earlier dinner does not declare first-class water before lake protection")
	await _unload()
	var almost_full: Dictionary = fixtures.signing.duplicate(true)
	almost_full.warmth = 99
	_seed(almost_full)
	await _enter()
	_station("dinner")
	_choose("volunteer")
	_choose("sign")
	_readings(100, 37)
	_check("100" in scene.dialogue.subtitle_label.text, "Dinner receipt reports the capped warmth")
	_close_observation()
	_station("school")
	_choose("wednesday")
	_choose("craft")
	_choose("friday")
	_choose("digital")
	_choose("read_letter")
	_check(scene.seal.start_hold(&"keyboard"), "A village at maximum warmth may appoint its manager")
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_readings(100, 49)
	_check("100" in scene.dialogue.subtitle_label.text and "12" in scene.dialogue.subtitle_label.text, "Hiring receipt preserves the cap while awarding all twelve tokens")
	await _unload()
	_seed(fixtures.done)
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	await _enter()
	var before: Dictionary = link.snapshot()
	_check(scene.world.hired and link.map_pin(TASK).status == "done", "Residents can revisit the active school at night")
	for site: String in ["terrace", "poster", "office", "dinner", "school"]:
		await _walk(site)
	_check(link.snapshot() == before, "Revisiting all five stations preserves the residents' income")
	await _unload()
	prefs.reduced_motion = true


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-longwuli-home")
	var folder := scratch.get_current_dir()
	store = root.get_node("GameStore")
	link = root.get_node("TaskLink")
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	var prefs := root.get_node("EntryPreferences")
	prefs.save_path = folder.path_join("preferences.json")
	prefs.reduced_motion = true
	fixtures = link.tasks().get(TASK, {}).get("fixtures", {})
	if not fixtures.has_all(["ready", "before_weekend", "partial", "table", "signing", "courses", "done"]):
		push_error("Missing Longwuli fixtures")
		quit(1)
		return
	_test_rules()
	await _main_route()
	await _revisit()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: parallel branches, neighbours, four dishes, village history, covenant, reciprocal classes, manager and academy lamps")
	quit(0 if failures.is_empty() else 1)
