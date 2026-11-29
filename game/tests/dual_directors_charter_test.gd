extends SceneTree
## Pass -- --capture on the desktop to save the double-stamped charter and the summer fireflies.

const TASK := "dual_directors_charter"
const HUB := "res://scenes/ui/village_hub.tscn"
const EXPAND := "expand_phase_two"
const SIGN := "sign_directors"
const WATCH := "watch_fireflies"
const INSPECT := {"step": "inspect"}
const FUND := {"step": "fund"}
const BOARD := {"step": "board"}
const ARRIVE := {"step": "arrive"}
const OBSERVE := {"step": "observe"}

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
	_check(link.begin(TASK, {"site": "school", "home": HUB}), "Joint council accepts the active task")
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
	_check(card.is_visible_in_tree() and card.get_node("%TaskTitle").text == "双总监与萤火虫校车", "Village pin opens the correct task sheet")
	_check(card.get_node("%TaskObjectives").get_child_count() == 5 and enter.is_visible_in_tree(), "Sheet shows both prerequisites, three objectives, and its entry button")
	_check(card.find_child("Portrait", true, false).texture != null, "The nature guide's portrait is present")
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
	var path := "res://screenshots/dual_directors_charter_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the joint council")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Council journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _readings(tokens: int, warmth: int, clarity: int, vetoes := 1, rebate := 8) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.tokens, state.warmth, state.clarity, state.vetoes, state.nextRebate] == [tokens, warmth, clarity, vetoes, rebate],
		"Expected %d tokens, %d warmth, %d water, %d seals and recurring income %d" % [tokens, warmth, clarity, vetoes, rebate])


func _test_rules() -> void:
	for missing: String in ["viral_weekend", "longwuli_home"]:
		var locked: Dictionary = fixtures.valley.duplicate(true)
		locked.tasks[missing].done = false
		_seed(locked)
		link.begin(TASK)
		_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "The other branch cannot bypass the missing " + missing)
		_reject(EXPAND, INSPECT)
		_reject(SIGN, {"director": "environment"})
		_reject(WATCH, OBSERVE)
		link.end()
	for site: String in ["school", "library", "nature"]:
		_check(TASK in link.tasks_at(site), "The joint council is registered at " + site)
	_seed(fixtures.ready)
	link.begin(TASK)
	_check(link.map_pin(TASK).point == [2580.0, 2050.0] and link.entry().available == [EXPAND], "The two completed branches reveal the council")
	_reject(EXPAND, FUND)
	_reject(SIGN, {"director": "aesthetics"})
	_reject(WATCH, BOARD)
	_check(link.submit(EXPAND, INSPECT), "Review the eight-hundred-mu boundary map")
	_reject(EXPAND, INSPECT)
	_check(link.submit(EXPAND, FUND), "Five tokens fund the adjacent watershed forest")
	_readings(44, 94, 88)
	_reject(EXPAND, FUND)
	_reject(SIGN, {"director": "unspecified"})
	for director: String in ["aesthetics", "environment"]:
		_reject(WATCH, BOARD)
		_check(link.submit(SIGN, {"director": director}), "Apply the " + director + " seal")
		_reject(SIGN, {"director": director})
	_check(link.entry().record.seal_mask == 3 and link.entry().record.directors_signed, "Both different seals are present")
	_reject(WATCH, ARRIVE)
	_reject(WATCH, OBSERVE)
	_check(link.submit(WATCH, BOARD), "The joint charter permits the school bus to board")
	_reject(WATCH, BOARD)
	_reject(WATCH, OBSERVE)
	_check(link.submit(WATCH, ARRIVE), "Bus reaches the outer trail")
	_reject(WATCH, ARRIVE)
	_check(link.submit(WATCH, OBSERVE), "Field observation can settle after arrival")
	_readings(52, 96, 96)
	_reject(WATCH, OBSERVE)
	link.end()
	_seed(fixtures.shortfall)
	link.begin(TASK)
	_check(link.entry().available.is_empty() and not link.entry().record.phase_two_expanded, "Four tokens do not finance the new parcels")
	_reject(EXPAND, FUND)
	_readings(4, 94, 88)
	link.end()
	var exact: Dictionary = fixtures.shortfall.duplicate(true)
	exact.tokens = 5
	_seed(exact)
	link.begin(TASK)
	_check(link.submit(EXPAND, FUND) and link.snapshot().tokens == 0, "A balance of exactly five is sufficient")
	link.end()
	var full: Dictionary = fixtures.valley.duplicate(true)
	full.clarity = 99
	full.warmth = 100
	_seed(full)
	link.begin(TASK)
	_check(link.submit(WATCH, OBSERVE), "An already thriving village can still record the observation")
	_readings(52, 100, 100)
	_reject(WATCH, OBSERVE)
	link.end()
	var unvisited_hearth: Dictionary = fixtures.valley.duplicate(true)
	unvisited_hearth.warmth = -1
	_seed(unvisited_hearth)
	link.begin(TASK)
	_check(link.submit(WATCH, OBSERVE), "Observation still settles cleanly even if warmth is -1")
	_readings(52, -1, 96)
	link.end()


func _cue() -> Dictionary:
	var cue := {}
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.id == TASK:
			_check(cue.is_empty() and event.key == "fireflies_returned" and event.after == {}, "Fireflies produce a single registered cue")
			cue = event
		if not link.acknowledge(event):
			_check(false, "Field report can be acknowledged")
			break
		event = link.next_feedback()
	_check(not cue.is_empty(), "The village receives the creek report")
	return cue


func _map_return(cue: Dictionary) -> void:
	var before: Dictionary = link.snapshot()
	scene.actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty() and before == link.snapshot(), "Return to the real village map without repeating a settlement")
	var panorama := current_scene.get_node("Panorama")
	if not cue.is_empty():
		_check(current_scene._react(cue), "Village responds to the reported fireflies")
		var echo := panorama.get_node("%FieldEcho") as Control
		_check(echo.is_visible_in_tree() and "同步萤光重现" in echo.accessibility_description, "The creek glows on the village sheet")
	var open := get_first_node_in_group("village_journal_opener") as Button
	_check(open != null and open.is_visible_in_tree(), "Village journal is accessible")
	if not open:
		return
	open.pressed.emit()
	current_scene.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	menu.get_node("%Keepsakes").pressed.emit()
	var list := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for i in list.item_count:
		if list.get_item_text(i) == "双顾问联署章程":
			found = true
			list.select(i)
			list.item_selected.emit(i)
			break
	var description := menu.get_node("%KeepsakeText") as Label
	_check(found and description.is_visible_in_tree() and description.text == link.tasks()[TASK].keepsake.summary, "The village archive preserves the two professional mandates")


func _press_space() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = pressed
		root.push_input(key, true)


func _wait_seconds(start: int, seconds: float) -> void:
	# The game measures the silence with a monotonic clock, independent of engine time scale.
	while Time.get_ticks_usec() - start < int(seconds * 1000000):
		await process_frame


func _seal(index: int, cancel_first := false) -> void:
	_click(scene.world.seal_center(index))
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "The physical seal opens its mandate and hold dock")
	if cancel_first:
		_check(scene.seal.start_hold(&"keyboard"), "Begin the first signature")
		scene.seal._process(scene.seal.hold_duration * 0.2)
		scene.seal.end_hold(&"keyboard")
		_check(link.entry().record.seal_mask == 0 and not scene.seal.holding, "A short press leaves the charter unsealed")
	_check(scene.seal.start_hold(&"keyboard"), "A distinct signatory can press this seal")
	scene.seal._process(scene.seal.hold_duration + 0.02)
	await process_frame


func _observe(reduced: bool, expected_clarity: int, photograph := false) -> void:
	var colony: Node = scene.world.get_node("StoneStepValley/FireflyColony")
	_check(not link.entry().record.done and not scene.lights_off, "Each visit starts with the guide's lamp on")
	_press_space()
	var start := Time.get_ticks_usec()
	_check(scene.lights_off and scene.world.lights_off, "Space turns off the lamps")
	scene._process(20.0)
	_check(not link.entry().record.done and scene.watch_elapsed < 1.0, "Injecting simulated frame time cannot fast-forward the five real seconds")
	await _wait_seconds(start, 1.0)
	_check(not colony.swarm.visible and float(colony.glow.get_shader_parameter("reveal")) < 0.0, "The bank remains dark before three real seconds")
	if DisplayServer.get_name() != "headless":
		_check(colony.creek.playing, "The darkened creek can be heard")
	await _wait_seconds(start, 3.35)
	_check(colony.swarm.visible and not link.entry().record.done and scene.watch_elapsed >= 3.0, "The first glow starts after three seconds, before the settlement")
	_check(bool(colony.glow.get_shader_parameter("still")) == reduced, "Reduced motion holds a steady glow")
	await _wait_seconds(start, 4.55)
	_check(not link.entry().record.done, "The first four and a half seconds earn no reward")
	await _wait_seconds(start, 5.15)
	for frame in 15:
		if link.entry().record.done and scene.drawer.visible:
			break
		await process_frame
	_check(link.entry().record.done and scene.drawer.visible, "Five seconds of uninterrupted darkness open the field journal")
	_check(scene.world.watch_complete and colony.swarm.visible and colony.swarm.amount >= 100 and is_equal_approx(colony.glow.get_shader_parameter("reveal"), 1.0), "The whole firefly colony fills the valley")
	var page := ""
	for label in scene.drawer.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			page += " " + str(label.text)
	var expected_grade := "Ⅰ" if expected_clarity >= 86 else "Ⅱ"
	_check(str(expected_clarity) in page and expected_grade in page, "The automatic field note displays the actual water reading of " + str(expected_clarity))
	if photograph:
		scene.actions.journal_button.button_pressed = false
		await process_frame
		_check(not scene.drawer.visible, "The creek can be viewed without the journal overlay")
		await _capture("swarm")


func _close() -> void:
	_choose("continue" if scene.dialogue.choice_item("continue") != null else "back")


func _main_route() -> void:
	_seed(fixtures.ready)
	await _enter_from_map()
	await _hud()
	_check(not scene.world.valley_active, "The joint council starts under the school eaves")
	for person: String in ["Chen", "EnvironmentAdvisor", "AestheticAdvisor", "ZhouSao", "Ajie"]:
		var actor: Node = scene.world.get_node("CouncilYard/People/" + person)
		var motion := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(motion != null and motion.speed_scale == 0.0, "Reduced motion holds " + person)
	_station("map")
	_click(scene.world.map_center())
	_check(link.entry().record.map_inspected, "Read Chen's watershed map on the council table")
	_choose("fund")
	_readings(44, 94, 88)
	_close()
	_station("charter")
	await _seal(0, true)
	_check(link.entry().record.seal_mask == 1 and not link.entry().record.directors_signed, "The ecology seal alone authorizes no bus trip")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(scene.world.seal_mask == 1, "One seal survives closing and reopening the visit")
	_station("charter")
	await _seal(1)
	_check(scene.world.seal_mask == 3 and link.entry().record.directors_signed, "Both professional mandates are signed")
	_close()
	_station("charter")
	await _capture("charter")
	_close()
	_station("bus")
	_choose("board")
	_check(link.entry().record.bus_boarded and not link.entry().record.creek_arrived, "Bus boarding is recorded separately from arrival")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(scene.on_bus and scene.dialogue.choice_item("arrive") != null, "Reopening a boarded journey restores the bus interior")
	_choose("arrive")
	_check(link.entry().record.creek_arrived and scene.world.valley_active, "Taking the bus switches the same visit into the creek valley")
	_close()
	_station("watch")
	_press_space()
	var began := Time.get_ticks_usec()
	await _wait_seconds(began, 3.12)
	_check(not link.entry().record.done, "An interrupted watch produces no report")
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.lights_off and scene.watch_elapsed == 0.0, "Window focus loss restores the lamps and clears the waiting time")
	if not scene.dialogue.is_open():
		_station("watch")
	_press_space()
	_check(scene.lights_off, "The guide can begin again after interruption")
	_press_space()
	_check(not scene.lights_off and not link.entry().record.done, "Turning the light back on resets the observation")
	_press_space()
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(scene.world.valley_active and not scene.lights_off and scene.watch_elapsed == 0.0, "Loading the creek restores the route without carrying over any silent seconds")
	_station("watch")
	await _observe(true, 96, true)
	_readings(52, 96, 96)
	_reject(WATCH, OBSERVE)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(saved.map.tasks[TASK].done and saved.map.tasks[TASK].seal_mask == 3 and saved.map.clarity == 96,
		"The field report and both seals persist together")
	await _map_return(_cue())
	await _unload()


func _walk_to(site: String) -> void:
	scene.actions.journal_button.button_pressed = true
	var shortcut: Button = scene.drawer.shortcut_button(site)
	_check(shortcut != null and shortcut.is_visible_in_tree(), "Journal offers a route to " + site)
	if not shortcut:
		return
	shortcut.pressed.emit()
	for tick in 1800:
		await physics_frame
		if scene.roam.active_focus == site and scene.dialogue.is_open():
			break
	_check(scene.roam.active_focus == site and scene.dialogue.is_open(), "The fieldworker reaches " + site)
	scene.dialogue.finish_typing()


func _test_normal_watch() -> void:
	_seed(fixtures.rectified)
	link.begin(TASK)
	_check(link.submit(EXPAND, INSPECT) and link.submit(EXPAND, FUND), "Alternative cleanup route still qualifies for expansion")
	_check(link.submit(SIGN, {"director": "aesthetics"}) and link.submit(SIGN, {"director": "environment"}),
		"Design and environment can sign the alternate route in reverse order")
	_check(link.submit(WATCH, BOARD) and link.submit(WATCH, ARRIVE), "Visitors travel from the alternate state")
	link.end()
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	await _enter()
	await _walk_to("watch")
	await _observe(false, 84)
	_readings(37, 87, 84, 0, 5)
	_reject(WATCH, OBSERVE)
	_cue()
	await _unload()
	prefs.reduced_motion = true


func _fixtures_and_revisit() -> void:
	_seed({})
	await _enter()
	_station("map")
	_check(scene.dialogue.choice_item("inspect") == null and link.map_pin(TASK).is_empty(), "Fresh village cannot sign or expand")
	await _unload()
	for key: String in ["shortfall", "one_seal", "signed", "on_bus", "valley", "done"]:
		_seed(fixtures[key])
		await _enter()
		var rec: Dictionary = link.entry().record
		match key:
			"shortfall":
				_station("map")
				_check(not rec.phase_two_expanded and scene.dialogue.choice_item("fund") == null, "Insufficient funding leaves only the explanation")
				_readings(4, 94, 88)
			"one_seal":
				_check(scene.world.seal_mask == 1 and link.entry().available == [SIGN], "A partial charter still needs its other advisor")
			"signed":
				_check(rec.directors_signed and not rec.bus_boarded and link.entry().available == [WATCH], "The bus is ready for the joint study trip")
			"on_bus":
				_check(rec.bus_boarded and not rec.creek_arrived and not scene.world.valley_active, "The boarded bus is resumable")
			"valley":
				_check(scene.world.valley_active and not scene.world.watch_complete, "The guide remains on the outer no-light trail")
			"done":
				var before: Dictionary = link.snapshot()
				_check(link.map_pin(TASK).status == "done" and link.entry().available.is_empty(), "The completed charter becomes a revisit")
				_station("watch")
				_check(before == link.snapshot() and scene.world.valley_active, "Returning to see the creek is free of new settlements")
				_close()
				var colony: Node = scene.world.get_node("StoneStepValley/FireflyColony")
				_check(not colony.swarm.visible and not colony.creek.playing, "Stepping away silences the creek presentation")
				_station("trail")
				_choose("return_bus")
				_choose("arrive")
				_check(not scene.world.valley_active and link.snapshot() == before, "The returning school bus reaches the council without spending or paying again")
		await _unload()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-dual-directors")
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
	if not fixtures.has_all(["ready", "rectified", "shortfall", "one_seal", "signed", "on_bus", "valley", "done"]):
		push_error("Missing dual-director fixtures")
		quit(1)
		return
	_test_rules()
	await _main_route()
	await _test_normal_watch()
	await _fixtures_and_revisit()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: converging branches, phase-two funding, both seals, school bus, five real seconds, fireflies, journal and village return")
	quit(0 if failures.is_empty() else 1)
