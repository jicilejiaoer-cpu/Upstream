extends SceneTree
## A graphical run with -- --capture saves the wetland assembly and courtyard bell images.

const TASK := "nature_school_bell"
const HUB := "res://scenes/ui/village_hub.tscn"
const PLAN := "plan_school"
const BUILD := "build_wetland"
const RING := "ring_bell"
const CAMPUS := {"choice": "rammed_earth_campus"}
const HOTEL := {"choice": "hotel_style"}

var scratch: DirAccess
var store: Node
var link: Node
var scene: Node
var fixtures: Dictionary
var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _seed(state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _enter() -> void:
	_check(link.begin(TASK, {"site": "nature", "home": HUB}), "School opens from the nature site")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _unload() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	scene = null


func _readings(tokens: int, rebate: int, clarity: int, warmth: int) -> void:
	var s: Dictionary = link.snapshot()
	_check([s.tokens, s.nextRebate, s.clarity, s.warmth] == [tokens, rebate, clarity, warmth],
		"Expected %d tokens, %d recurring income, %d clarity and %d warmth" % [tokens, rebate, clarity, warmth])


func _reject(op: String, args: Dictionary) -> void:
	var before: Dictionary = link.snapshot()
	_check(not link.submit(op, args) and link.snapshot() == before, "%s rejects %s without settlement" % [op, args])


func _choice(id: String) -> void:
	_check(scene.dialogue.is_open() and scene.dialogue.trigger_choice(id), "Dialogue offers " + id)


func _station(id: String) -> void:
	scene.roam.approach_hotspot(id, true)
	_check(scene.dialogue.is_open() and not scene.dialogue.is_typing(), "Reduced-motion arrival at " + id)


func _capture(suffix: String) -> void:
	if DisplayServer.get_name() == "headless" or "--capture" not in OS.get_cmdline_user_args():
		return
	scene.roam.update_camera(1.0)
	await create_timer(0.35).timeout
	RenderingServer.force_draw(false)
	var path := "res://screenshots/nature_school_bell_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _point_at(point: Vector3, pressed: bool) -> void:
	scene.roam.update_camera(1.0)
	var event := InputEventMouseButton.new()
	event.position = scene.roam.camera.unproject_position(point)
	_check(root.get_visible_rect().has_point(event.position), "Interactive object projects inside the viewport")
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _click_world(point: Vector3) -> void:
	_point_at(point, true)
	_point_at(point, false)


func _test_rules() -> void:
	var locked: Dictionary = fixtures.ready_bell.duplicate(true)
	locked.tasks.spring_thunder.done = false
	_seed(locked)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Winter survey gates the school even after an interrupted visit")
	_reject(RING, {"step": "ring"})
	link.end()

	var poor: Dictionary = fixtures.ready.duplicate(true)
	poor.tokens = 3
	_seed(poor)
	link.begin(TASK)
	_reject(PLAN, CAMPUS)
	_check(link.submit(PLAN, HOTEL) and link.entry().record.hotel_reviewed, "Reviewing the hotel is free")
	_reject(PLAN, HOTEL)
	_reject(PLAN, CAMPUS)
	_check(link.entry().available.is_empty(), "No affordable plan remains")
	link.end()

	# The school is a parallel branch. Spending and quarterly income must add to the live ledger.
	var after_library: Dictionary = fixtures.ready.duplicate(true)
	after_library.tasks.east_hall_beam = {"done": true}
	after_library.tokens = 23
	after_library.warmth = 61
	after_library.nextRebate = 5
	_seed(after_library)
	link.begin(TASK)
	_reject(PLAN, {"choice": "mall"})
	_reject(BUILD, {"step": "open_gate"})
	_check(link.submit(PLAN, CAMPUS), "School can follow the restored library")
	_readings(19, 8, 52, 61)
	_reject(PLAN, CAMPUS)
	_reject(BUILD, {"step": "place", "unit": "gravel"})
	_check(link.submit(BUILD, {"step": "open_gate"}), "Intake gate opens")
	_reject(BUILD, {"step": "open_gate"})
	_reject(BUILD, {"step": "place", "unit": "roots"})
	for unit: String in ["gravel", "roots", "pond"]:
		_reject(BUILD, {"step": "flow"})
		_check(link.submit(BUILD, {"step": "place", "unit": unit}), "Install " + unit)
		_reject(BUILD, {"step": "place", "unit": unit})
	_reject(RING, {"step": "ring"})
	_check(link.submit(BUILD, {"step": "flow"}), "All three pools allow the outlet to run")
	_reject(BUILD, {"step": "flow"})
	_reject(RING, {"step": "mount", "sample": "other"})
	for sample: String in ["today", "baseline"]:
		_reject(RING, {"step": "ring"})
		_check(link.submit(RING, {"step": "mount", "sample": sample}), "Mount " + sample)
		_reject(RING, {"step": "mount", "sample": sample})
	_check(link.submit(RING, {"step": "ring"}), "Class starts after both water records are visible")
	_readings(19, 8, 68, 65)
	_reject(RING, {"step": "ring"})
	link.end()


func _hud() -> void:
	_check(scene.roam.camera.current, "Fieldworker uses the shared roaming camera")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Meters fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "HUD groups remain separate")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "School journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes via its button")


func _world(cells: int, flowing: bool, opened: bool) -> void:
	_check(scene.world.settled_cells == cells and scene.world.flowing == flowing and scene.world.opened == opened,
		"School grounds restore their wetland and bell states")
	var planned: bool = link.entry().record.school_planned
	_check(scene.world.get_node("SchoolAfter").visible == planned and scene.world.get_node("SchoolBefore").visible != planned,
		"One period of the school campus is visible")
	_check(scene.world.get_node("WetlandAfter").visible == flowing and scene.world.get_node("WetlandBefore").visible != flowing,
		"One period of the watercourse is visible")
	_check(scene.world.get_node("OutdoorClass").visible == opened, "Pupils gather at the courtyard table for the first class")
	for person: String in ["Principal", "Architect", "Guide"]:
		var animator := scene.world.get_node(person).find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(animator != null and animator.speed_scale == 0.0, "Reduced motion holds a still pose for " + person)


func _seal() -> void:
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Bell has its own hold input")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "Bell control fits " + str(size))
		for item: Control in scene.dialogue.choice_box.get_children():
			if item.is_visible_in_tree():
				_check(not scene.seal.get_global_rect().intersects(item.get_global_rect()), "Bell clears dialogue choices")
	scene.seal.hold_button.button_down.emit()
	scene.seal._process(scene.seal.hold_duration * 0.25)
	scene.seal.hold_button.button_up.emit()
	_check(not scene.seal.holding and not link.entry().record.done, "Releasing the bell rope early cancels")
	_check(scene.seal.start_hold(&"keyboard"), "Keyboard can take the bell rope")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.seal.holding and not link.entry().record.done, "Lost focus cancels the pull")
	_point_at(scene.world.bell_center(), true)
	_check(scene.seal.holding, "Taking the physical bell rope starts the hold")
	scene.seal._process(scene.seal.hold_duration + 0.01)
	_point_at(scene.world.bell_center(), false)
	await process_frame
	_check(link.entry().record.done and link.entry().available.is_empty(), "Pulling through starts class")


func _walk_from_journal(id: String) -> void:
	scene.actions.journal_button.button_pressed = true
	var button: Button = scene.drawer.shortcut_button(id)
	_check(button != null and button.is_visible_in_tree(), "Journal offers a route to " + id)
	if button == null:
		return
	button.pressed.emit()
	for tick in 1200:
		await physics_frame
		if scene.roam.active_focus == id and scene.dialogue.is_open():
			break
	_check(scene.roam.active_focus == id and scene.dialogue.is_open() and not scene.drawer.visible, "Fieldworker walks to " + id)
	scene.dialogue.finish_typing()


func _test_courtyard_path() -> void:
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	_seed(fixtures.ready)
	await _enter()
	await _walk_from_journal("model")
	_choice("rammed_earth_campus")
	scene.dialogue.finish_typing()
	_choice("approve_plan")
	scene.dialogue.finish_typing()
	_choice("continue")
	var start: Vector3 = scene.roam.player.global_position
	await _walk_from_journal("wetland")
	_check(start.distance_to(scene.roam.player.global_position) > 2.0, "Continuous walk connects the campus and wetland")
	_check(current_scene == scene, "Travelling to the field keeps the same scene")
	await _unload()
	prefs.reduced_motion = true


func _test_main_route() -> void:
	_seed(fixtures.ready)
	await _enter()
	_check(not link.snapshot().tasks.get("east_hall_beam", {}).get("done", false) and link.entry().available == [PLAN], "Task 7 can be played before Task 6")
	_check(link.map_pin(TASK).point == [2900.0,1550.0] and link.map_pin(TASK).status == "new", "Registered pin appears after the winter survey")
	await _hud()
	_world(0, false, false)
	_station("model")
	_choice("hotel_style")
	_check(link.entry().record.hotel_reviewed and not link.entry().record.school_planned, "Hotel runoff concerns are recorded without plan approval")
	_readings(27, 0, 52, 49)
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(link.entry().record.hotel_reviewed and link.entry().available == [PLAN], "Rejected plan survives leaving the school")
	_station("model")
	if scene.dialogue.choice_item("reconsider") != null:
		_choice("reconsider")
	_choice("rammed_earth_campus")
	_choice("approve_plan")
	_readings(23, 3, 52, 49)
	_check("2019 年夏" in scene.hud.get_node("%Location/%Region").text, "Nature School HUD advances to 2019 summer after campus plan approval (got '%s')" % scene.hud.get_node("%Location/%Region").text)
	_check(scene.world._today_label.text == "待取尾水", "Board bottle label stays pending before wetland flows")
	_choice("continue")
	_station("wetland")
	_check("2019 年夏" in scene.hud.get_node("%Location/%Region").text, "Wetland station HUD shows 2019 summer while constructing wetland")
	_click_world(scene.world.gate_center())
	_check(link.entry().record.sluice_open, "Lifting the physical gate opens the diversion")
	_choice("roots")
	for i in 3:
		var point: Vector2 = scene.roam.camera.unproject_position(scene.world.unit_center(i))
		_check(root.get_visible_rect().has_point(point), "Every filter cell remains in view for assembly")
		for option: Control in scene.dialogue.choice_box.get_children():
			if option.is_visible_in_tree():
				_check(not option.get_global_rect().has_point(point), "Filter cell is reachable beside dialogue choices")
	_choice("cell_1")
	_check(link.entry().record.wetland_cells == 0, "Reeds cannot replace the inlet gravel")
	_choice("put_down")
	_choice("gravel")
	_choice("cell_1")
	_world(1, false, false)
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_world(1, false, false)
	_station("wetland")
	_choice("roots")
	_click_world(scene.world.unit_center(1))
	_check(link.entry().record.wetland_cells == 2, "Click the second pool to place the root bed")
	_choice("pond")
	_choice("cell_3")
	_world(3, false, false)
	await _capture("wetland")
	_readings(23, 3, 52, 49)
	_choice("flow")
	_readings(23, 3, 68, 49)
	_world(3, true, false)
	_check("2019 年秋" in scene.hud.get_node("%Location/%Region").text, "Nature School HUD advances to 2019 autumn as soon as wetland flows (got '%s')" % scene.hud.get_node("%Location/%Region").text)
	_check(scene.world._today_label.text == "今日尾水", "Board bottle label updates to today's tailwater after wetland flows")
	_choice("continue")
	_station("board")
	_check("2019 年秋" in scene.hud.get_node("%Location/%Region").text, "Observation board HUD matches 2019 autumn water record")
	_choice("baseline")
	_choice("board_right")
	_check(not link.entry().record.baseline_mounted, "Historical water record cannot be put in today's slot")
	_choice("board_left")
	_choice("today")
	_click_world(scene.world.bottle_center(1))
	_check(scene.world.board_mask == 3, "Paired samples are visible on the lesson board")
	_choice("continue")
	_station("bell")
	await _seal()
	_readings(23, 3, 68, 53)
	_world(3, true, true)
	await _capture("bell")
	_reject(RING, {"step": "ring"})
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(disk.map.tasks[TASK].done and disk.map.nextRebate == 3, "First class and recurring income are saved")
	var count := 0
	var e: Dictionary = link.next_feedback()
	while not e.is_empty():
		if e.group == "cue" and e.key == "nature_school_opened":
			count += 1
			_check(e.id == TASK, "School opening cue identifies its task")
		if not link.acknowledge(e):
			_check(false, "School feedback must be consumable")
			break
		e = link.next_feedback()
	_check(count == 1, "One school-opening cue is queued")
	await _unload()


func _test_fixtures() -> void:
	for preset: String in ["fresh","review","partial","ready_bell","done"]:
		_seed(fixtures.get(preset, {}))
		await _enter()
		match preset:
			"fresh":
				_check(link.entry().available.is_empty() and link.map_pin(TASK).is_empty(), "Fresh state hides the quest")
				_station("model")
				_check(scene.dialogue.choice_item("approve_plan") == null, "Locked visit offers no expenditure")
			"review":
				_check(link.entry().record.hotel_reviewed and not link.entry().record.school_planned, "Consultation with the adviser is remembered")
			"partial":
				_world(1, false, false)
			"ready_bell":
				_world(3, true, false)
				_station("bell")
				_check(scene.seal.visible and scene.world.board_mask == 3, "Finished board restores the bell rope")
			"done":
				_world(3, true, true)
				var before: Dictionary = link.snapshot()
				_station("bell")
				_choice("listen")
				_check(not scene.seal.visible and link.map_pin(TASK).status == "done", "Listen on a return visit without charging the ledger")
				scene.actions.map_button.pressed.emit()
				await scene_changed
				await process_frame
				_check(current_scene.scene_file_path == HUB and link.active().is_empty() and link.snapshot() == before, "Return to village preserves the completed school")
				var panorama = current_scene.get_node("Panorama")
				_check(panorama.get_node("%FieldIllustration").site_label("nature") == "青山自然学校", "Village landmark changes to the nature school")
				var ink: ShaderMaterial = panorama._tickets["nature"].material_override
				_check(is_equal_approx(ink.get_shader_parameter("restoration"), 1.0), "Village draws the reopened school")
				_check(current_scene._react({"group": "cue", "key": "nature_school_opened", "id": TASK}), "Village recognizes the school bell")
				var echo := panorama.get_node("%FieldEcho") as Control
				_check(echo.is_visible_in_tree() and "第一堂水源课" in echo.accessibility_description, "Bell echo announces the first water lesson")
		await _unload()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-nature-school")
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
	if not fixtures.has_all(["ready","review","partial","ready_bell","done"]):
		push_error("Missing nature school fixtures")
		quit(1)
		return
	_test_rules()
	await _test_courtyard_path()
	await _test_main_route()
	await _test_fixtures()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: nature school independent entrance, plan review, ledger rebate, wetland order, comparison board, courtyard bell and revisit")
	quit(0 if failures.is_empty() else 1)
