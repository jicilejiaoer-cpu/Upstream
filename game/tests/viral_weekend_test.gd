extends SceneTree
## Pass -- --capture on the desktop to save the stamped contract and the habitat protection stakes.

const TASK := "viral_weekend"
const HUB := "res://scenes/ui/village_hub.tscn"
const INSPECT := "inspect_crisis"
const GUIDE := "guide_ajie"
const CONTRACT := "veto_camp"
const APPOINT := {"choice": "appointment_guide"}
const BAN := {"choice": "ban_filming"}
const VETO := {"choice": "cast_veto"}
const COMPROMISE := {"choice": "compromise"}
const RECTIFY := {"choice": "compromise_rectify"}
const Sim = preload("res://src/sim/chapter_map.gd")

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
	_check(link.begin(TASK, {"site": "lake", "home": HUB}), "Lakeside accepts the active task")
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
	_check(card.is_visible_in_tree() and card.get_node("%TaskTitle").text == "爆红周末的刹车", "Village pin opens the correct task sheet")
	_check(card.get_node("%TaskObjectives").get_child_count() == 4 and enter.is_visible_in_tree(), "Sheet shows the prerequisite, three objectives, and its entry button")
	_check(card.find_child("Portrait", true, false).texture != null, "Ajie's portrait is present")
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
	var path := "res://screenshots/viral_weekend_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the lakeside road")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Survey journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _readings(clarity: int, warmth: int, tokens: int, vetoes: int, rebate := 8) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.clarity, state.warmth, state.tokens, state.vetoes, state.nextRebate] == [clarity, warmth, tokens, vetoes, rebate],
		"Water %d, warmth %d, tokens %d, seals %d and recurring income %d" % [clarity, warmth, tokens, vetoes, rebate])


func _take_cue(expected_remaining: int) -> Dictionary:
	var cue := {}
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.id == TASK:
			_check(cue.is_empty() and expected_remaining >= 0 and event.key == "ecological_veto_stamped"
				and event.after == {"vetoes_left": expected_remaining}, "Only stamping emits the remaining seal count, once")
			cue = event
		if not link.acknowledge(event):
			_check(false, "All crisis events can be acknowledged")
			break
		event = link.next_feedback()
	_check(cue.is_empty() == (expected_remaining < 0), "Emergency dredging has no stamp cue and veto has one")
	return cue


func _test_rules() -> void:
	var locked: Dictionary = fixtures.contract.duplicate(true)
	locked.tasks.good_neighbor_pact.done = false
	_seed(locked)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "A lakeside crisis is gated by the upstream pact")
	_reject(CONTRACT, VETO)
	link.end()
	_seed(fixtures.ready)
	link.begin(TASK)
	_check(link.map_pin(TASK).point == [3940.0, 1450.0] and link.entry().available == [INSPECT], "Signing the pact reveals the shoreline task")
	_reject(CONTRACT, COMPROMISE)
	_reject(GUIDE, BAN)
	_reject(INSPECT, {"evidence": "unknown"})
	for evidence: String in ["habitat", "sample", "litter"]:
		_check(link.submit(INSPECT, {"evidence": evidence}), "Inspect " + evidence)
		_reject(INSPECT, {"evidence": evidence})
	_check(link.entry().record.crisis_inspected and link.entry().record.evidence_mask == 7, "All three observations are preserved")
	_reject(GUIDE, {"choice": 0})
	_check(link.submit(GUIDE, APPOINT), "Appointment guides earn local trust")
	_readings(78, 86, 37, 2)
	_reject(GUIDE, BAN)
	_reject(CONTRACT, RECTIFY)
	_check(link.submit(CONTRACT, VETO), "The unused ecological stamp halts development")
	_readings(88, 86, 37, 1)
	_check(Sim.tier(link.snapshot().clarity) == 3 and link.entry().record.veto_stamped, "Veto crosses 86 and earns the stamped document")
	_reject(CONTRACT, VETO)
	_take_cue(1)
	link.end()

	for seals: int in [2, 0]:
		var ready: Dictionary = fixtures.contract.duplicate(true)
		ready.vetoes = seals
		ready.tokens = 12
		_seed(ready)
		link.begin(TASK)
		if seals == 0:
			_reject(CONTRACT, VETO)
		_reject(CONTRACT, RECTIFY)
		_check(link.submit(CONTRACT, COMPROMISE), "Record the impending storm, including when no seal remains")
		_readings(72, 86, 12, seals, 5)
		_check(link.entry().record.storm_applied, "Storm penalty is marked immediately on compromise")
		_reject(CONTRACT, COMPROMISE)
		_reject(CONTRACT, VETO)
		_check(link.submit(CONTRACT, RECTIFY), "Exactly twelve tokens fund emergency clean-up")
		_readings(76, 86, 0, seals, 5)
		_check(Sim.tier(link.snapshot().clarity) == 2 and not link.entry().record.veto_stamped, "Cleanup alone stays below the first-class threshold")
		_reject(CONTRACT, RECTIFY)
		_take_cue(-1)
		link.end()
	# Legacy mid-storm saves lack storm_applied and must apply the net penalty on rectify.
	var legacy_storm: Dictionary = fixtures.storm.duplicate(true)
	legacy_storm.clarity = 78
	legacy_storm.nextRebate = 8
	legacy_storm.tasks[TASK].erase("storm_applied")
	_seed(legacy_storm)
	link.begin(TASK)
	_check(not link.entry().record.storm_applied, "Legacy storm save restores with storm_applied = false")
	_check(link.submit(CONTRACT, RECTIFY), "Legacy storm save completes emergency clean-up")
	_readings(76, 86, 25, 2, 5)
	_check(link.entry().record.storm_applied and link.entry().record.done, "Legacy storm save reconciles storm penalty and finishes")
	link.end()
	var poor: Dictionary = fixtures.storm.duplicate(true)
	poor.tokens = 11
	_seed(poor)
	link.begin(TASK)
	_check(link.entry().available.is_empty(), "The pending storm has insufficient emergency funding")
	_reject(CONTRACT, RECTIFY)
	_reject(CONTRACT, VETO)
	_readings(72, 86, 11, 2, 5)
	link.end()
	var last_seal: Dictionary = fixtures.contract.duplicate(true)
	last_seal.vetoes = 1
	last_seal.tokens = 0
	_seed(last_seal)
	link.begin(TASK)
	_check(link.submit(CONTRACT, VETO), "Even an empty fund may cast the last remaining seal")
	_take_cue(0)
	_readings(88, 86, 0, 0)
	link.end()


func _stamp() -> void:
	_choose("cast_veto")
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "The public hold control receives the seal input")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "Seal dock fits " + str(size))
		for item: Control in scene.dialogue.choice_box.get_children():
			if item.is_visible_in_tree():
				_check(not item.get_global_rect().intersects(scene.seal.get_global_rect()), "Seal and dialogue remain separately usable")
	_point(scene.world.contract_center(), true)
	_check(scene.seal.holding, "Players can press the contract itself")
	scene.seal._process(scene.seal.hold_duration * 0.2)
	_point(scene.world.contract_center(), false)
	_readings(78, 86, 37, 2)
	_check(not scene.seal.holding and not link.entry().record.done, "An early release does not spend a seal")
	_check(scene.seal.start_hold(&"keyboard"), "Keyboard can hold the original wooden seal")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.seal.holding and not link.entry().record.done, "Losing focus cancels stamping")
	_point(scene.world.contract_center(), true)
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_point(scene.world.contract_center(), false)
	await process_frame


func _check_map(cue: Dictionary, expected_stamp: bool) -> void:
	var panorama := current_scene.get_node("Panorama")
	if expected_stamp and not cue.is_empty():
		_check(current_scene._react(cue), "The village recognizes the cast veto")
		var echo := panorama.get_node("%FieldEcho") as Control
		_check(echo.is_visible_in_tree() and "生态红线落印" in echo.accessibility_description, "The cast veto leaves its mark above Shifuti Creek")
	var opener := get_first_node_in_group("village_journal_opener") as Button
	_check(opener != null and opener.is_visible_in_tree(), "The village journal opens")
	if not opener:
		return
	opener.pressed.emit()
	current_scene.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	menu.get_node("%Keepsakes").pressed.emit()
	var list := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for i in list.item_count:
		if list.get_item_text(i) == "生态否决契据":
			found = true
			list.select(i)
			list.item_selected.emit(i)
			var words := menu.get_node("%KeepsakeText") as Label
			_check(words.is_visible_in_tree() and words.text == link.tasks()[TASK].keepsake.summary, "Stamped contract can be read in the village journal")
			break
	_check(found == expected_stamp, "Only the veto route archives the stamped contract")


func _return(cue: Dictionary, expected_stamp: bool) -> void:
	var before: Dictionary = link.snapshot()
	scene.actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty() and before == link.snapshot(), "Return to the real village map without another settlement")
	_check_map(cue, expected_stamp)
	await _unload()


func _main_route() -> void:
	_seed(fixtures.ready)
	await _enter_from_map()
	await _hud()
	for person: String in ["ZhouSao", "Advisor", "Ajie", "Developer"]:
		var actor := scene.world.get_node("People/" + person) as Node3D
		var animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(animation != null and animation.speed_scale == 0.0, "Reduced motion holds " + person)
	_station("shore")
	_click(scene.world.sample_center())
	_check(link.entry().record.evidence_mask == 2, "Touch LW-N1 to read turbidity")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("shore")
	_choose("litter")
	_check(link.entry().record.evidence_mask == 3, "The shoreline sample survives reentry")
	_choose("continue")
	_station("creek")
	_click(scene.world.habitat_center())
	_check(link.entry().record.crisis_inspected, "Site visit includes the damaged larval bank")
	_choose("continue")
	_station("ajie")
	_choose("appointment_guide")
	_readings(78, 86, 37, 2)
	_choose("continue")
	_station("contract")
	_click(scene.world.contract_center())
	await _stamp()
	_readings(88, 86, 37, 1)
	_check("88／Ⅰ类" in scene.dialogue.subtitle_label.text.replace(" ", ""), "Veto receipt identifies the new first-class reading")
	var record: Dictionary = link.entry().record
	_check(record.done and record.veto_stamped and record.resolution == "cast_veto", "The cast veto is the final contractual resolution")
	_check(scene.world.vetoed and scene.world.restored and scene.world.appointment, "World opens protected guided access")
	var imprint := scene.world.get_node("ContractDocument").find_child("VetoImprint", true, false) as Node3D
	_check(imprint != null and imprint.is_visible_in_tree(), "Seal impression is visible on the physical contract")
	await _capture("contract")
	_choose("continue")
	_station("gate")
	_check(scene.world.get_node("BookingGate").is_visible_in_tree() and scene.world.get_node("HabitatStakes").is_visible_in_tree(), "The appointment gate and habitat stakes are in place")
	await _capture("habitat")
	_reject(CONTRACT, VETO)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(saved.map.tasks[TASK].veto_stamped and saved.map.vetoes == 1 and saved.map.clarity == 88, "The stamp and the new water reading are saved together")
	await _return(_take_cue(1), true)


func _storm_route() -> void:
	var tradeoff: Dictionary = fixtures.ready.duplicate(true)
	tradeoff.tasks[TASK] = {"evidence_mask": 7, "crisis_inspected": true}
	_seed(tradeoff)
	await _enter()
	_station("ajie")
	_choose("ban_filming")
	_readings(78, 77, 37, 2)
	_check(link.entry().record.ajie_mode == "ban_filming" and not scene.world.appointment, "Confiscating the gimbal loses goodwill and removes Ajie's guide role")
	_choose("continue")
	_station("contract")
	_choose("read_contract")
	_choose("compromise")
	_check(link.entry().record.compromise_accepted and link.entry().record.storm_applied and scene.world.storm_active, "Agreeing to compromise triggers the storm")
	_readings(72, 77, 37, 2, 5)
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(scene.world.storm_active and scene.world.get_node("Storm").is_visible_in_tree(), "The alarm and storm are still present on return")
	_station("contract")
	_check(scene.dialogue.choice_item("cast_veto") == null, "A veto cannot replace agreed remediation")
	_click(scene.world.storm_center())
	_readings(76, 77, 25, 2, 5)
	_check("76／Ⅱ类" in scene.dialogue.subtitle_label.text.replace(" ", ""), "The clean-up receipt describes 76 as second class")
	_check(not scene.world.storm_active and not scene.world.vetoed and scene.world.restored, "The rain clears after repair without stamping the contract")
	_check(link.entry().record.resolution == "compromise_rectify" and not link.entry().record.veto_stamped, "Compromise preserves a different final record")
	_choose("continue")
	_station("gate")
	_check(scene.world.get_node("Restoration").is_visible_in_tree() and Sim.tier(link.snapshot().clarity) == 2, "Revegetated bank reopens at 76, below first class")
	await _return(_take_cue(-1), false)

	_seed(fixtures.no_veto)
	await _enter()
	_station("contract")
	_choose("read_contract")
	var seal_choice = scene.dialogue.choice_item("cast_veto")
	_check(seal_choice == null or not scene.dialogue.trigger_choice("cast_veto"), "No remaining seal cannot arm the press")
	_choose("compromise")
	_choose("compromise_rectify")
	_readings(76, 77, 25, 0, 5)
	_take_cue(-1)
	await _unload()

	var shortfall: Dictionary = fixtures.storm.duplicate(true)
	shortfall.tokens = 11
	_seed(shortfall)
	await _enter()
	_station("contract")
	_check("还差 1" in scene.dialogue.subtitle_label.text and scene.dialogue.choice_item("compromise_rectify") == null,
		"Insufficient funds explain the missing token and leave the emergency payment unavailable")
	_readings(72, 86, 11, 2, 5)
	await _unload()


func _walk(site: String) -> void:
	var start: Vector3 = scene.roam.player.global_position
	scene.actions.journal_button.button_pressed = true
	var route: Button = scene.drawer.shortcut_button(site)
	_check(route != null and route.is_visible_in_tree(), "The journal offers the " + site + " trail")
	if not route:
		return
	route.pressed.emit()
	for tick in 1800:
		await physics_frame
		if scene.roam.active_focus == site and scene.dialogue.is_open():
			break
	_check(scene.roam.active_focus == site and scene.dialogue.is_open(), "Walk the real habitat trail to " + site)
	_check(start.distance_to(scene.roam.player.global_position) > 0.3, "The fieldworker walks to " + site)
	scene.dialogue.finish_typing()
	if scene.dialogue.choice_item("back") != null:
		_choose("back")
	else:
		_choose("continue")


func _revisit() -> void:
	_seed({})
	await _enter()
	_station("shore")
	_check(link.map_pin(TASK).is_empty() and scene.dialogue.choice_item("litter") == null, "A fresh journal is blocked at the lakeside")
	await _unload()
	_seed(fixtures.partial)
	await _enter()
	_check(link.entry().record.evidence_mask == 2 and link.entry().available == [INSPECT], "Partial field journal retains LW-N1")
	await _unload()
	for key: String in ["done", "rectified"]:
		_seed(fixtures[key])
		await _enter()
		var before: Dictionary = link.snapshot()
		_check(link.map_pin(TASK).status == "done" and link.entry().available.is_empty(), "Archive revisits either completed outcome")
		_station("ajie")
		scene.roam.update_camera(1.0)
		var head: Vector3 = scene.world.get_node("People/Ajie").global_position + Vector3.UP * 1.5
		var camera: Camera3D = scene.roam.camera
		_check(not camera.is_position_behind(head) and root.get_visible_rect().has_point(camera.unproject_position(head)),
			"Ajie is visible in his current role when revisited")
		_choose("continue")
		_station("gate")
		_check(scene.world.restored and scene.world.vetoed == (key == "done"), "The reserve remembers its route")
		_check(before == link.snapshot(), "Revisiting the gate cannot pay or spend anything")
		await _unload()
	_seed(fixtures.done)
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	await _enter()
	var before: Dictionary = link.snapshot()
	for site: String in ["shore", "creek", "ajie", "contract", "gate"]:
		await _walk(site)
	_check(before == link.snapshot(), "All five return visits preserve the stamp and the water level")
	await _unload()
	prefs.reduced_motion = true


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-viral-weekend")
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
	if not fixtures.has_all(["ready", "partial", "contract", "no_veto", "storm", "done", "rectified"]):
		push_error("Missing viral weekend fixtures")
		quit(1)
		return
	_test_rules()
	await _main_route()
	await _storm_route()
	await _revisit()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: crisis survey, both Ajie decisions, seal and storm routes, habitat stakes, archives and lake return")
	quit(0 if failures.is_empty() else 1)
