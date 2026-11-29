extends SceneTree
## Run graphically with -- --capture to save the branded plaque and the merchants' ceremony.

const TASK := "good_neighbor_pact"
const HUB := "res://scenes/ui/village_hub.tscn"
const SURVEY := "survey_merchants"
const DRAFT := "draft_pact"
const HANG := "hang_plaque"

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
	_check(link.begin(TASK, {"site": "visitor", "home": HUB}), "Visitor centre accepts the active task")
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
	_check(card.is_visible_in_tree() and card.get_node("%TaskTitle").text == "自然好邻居", "Village pin opens the correct task sheet")
	_check(card.get_node("%TaskObjectives").get_child_count() == 5 and enter.is_visible_in_tree(), "Sheet shows both prerequisites, three objectives, and its entry button")
	_check(card.find_child("Portrait", true, false).texture != null, "Afen's portrait is present")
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
	var path := "res://screenshots/good_neighbor_pact_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the visitor centre")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Pact journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _readings(tokens := 27, rebate := 3, clarity := 68, warmth := 75) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.tokens, state.nextRebate, state.clarity, state.warmth] == [tokens, rebate, clarity, warmth],
		"Expected tokens %d, recurring income %d, water %d and warmth %d" % [tokens, rebate, clarity, warmth])


func _test_rules() -> void:
	for missing: String in ["nature_school_bell", "craft_and_stay"]:
		var state: Dictionary = fixtures.ready_plaque.duplicate(true)
		state.tasks[missing].done = false
		_seed(state)
		link.begin(TASK)
		_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "The other branch cannot unlock the pact without " + missing)
		_reject(SURVEY, {"concern": "cost"})
		_reject(DRAFT, {"clause": "rebate", "choice": "tiered_voluntary"})
		_reject(HANG, {"step": "brand"})
		link.end()

	_seed(fixtures.ready)
	link.begin(TASK)
	var pin: Dictionary = link.map_pin(TASK)
	_check(pin.point == [2220.0, 1150.0] and pin.status == "new" and link.entry().available == [SURVEY], "Both branches reveal the visitor centre pin")
	_reject(SURVEY, {"concern": 1})
	_reject(DRAFT, {"clause": "rebate", "choice": "fixed_levy"})
	_reject(HANG, {"step": "brand"})
	for concern: String in ["free_rider", "accounts", "cost"]:
		_check(link.submit(SURVEY, {"concern": concern}), "Record concern " + concern)
		_reject(SURVEY, {"concern": concern})
	_check(link.entry().record.merchants_surveyed and link.entry().record.concern_mask == 7, "All three concerns are represented")
	var clauses := [
		["rebate", "no_ledger", "tiered_voluntary"],
		["green", "unverified", "green_checks"],
		["access", "unlisted", "map_and_accounts"],
	]
	_reject(DRAFT, {"clause": "access", "choice": "map_and_accounts"})
	for i in clauses.size():
		var row: Array = clauses[i]
		var objection := {"clause": row[0], "choice": row[1]}
		var approved := {"clause": row[0], "choice": row[2]}
		_reject(DRAFT, {"clause": row[0], "choice": "unknown"})
		_check(link.submit(DRAFT, objection), "Merchants can object to " + str(row[1]))
		_check(link.entry().record.clause_count == i and link.entry().record.objection_mask & (1 << i), "The objection is recorded without advancing the draft")
		_reject(DRAFT, objection)
		_check(link.submit(DRAFT, approved), "The merchants accept the corrected clause")
		_reject(DRAFT, approved)
		_readings()
	_check(link.entry().record.pact_drafted and link.entry().record.objection_mask == 7, "All corrections remain in the record")
	for step: String in ["seal", "wall", "door"]:
		_reject(HANG, {"step": step})
	for step: String in ["brand", "seal", "wall"]:
		_reject(HANG, {"step": "door"})
		_check(link.submit(HANG, {"step": step}), "Accept plaque step " + step)
		_reject(HANG, {"step": step})
		_readings()
	_check(link.submit(HANG, {"step": "door"}), "Hanging the numbered plaque at Afen's door concludes the ceremony")
	_readings(37, 8, 78, 81)
	_reject(HANG, {"step": "door"})
	link.end()

	# Higher upstream rebate carried over from Task 7 + Task 8 cashes out directly into Task 9 tokens.
	var high_rebate: Dictionary = fixtures.ready_plaque.duplicate(true)
	high_rebate.nextRebate = 5
	high_rebate.tasks[TASK].branded = true
	high_rebate.tasks[TASK].sealed = true
	high_rebate.tasks[TASK].wall_hung = true
	_seed(high_rebate)
	link.begin(TASK)
	_check(link.submit(HANG, {"step": "door"}), "High-rebate village settles the pact door")
	_readings(39, 10, 78, 81)
	var rebate_cue := _collect_cue(12)
	_check(not rebate_cue.is_empty(), "High-rebate cue reports the dynamic 12-token payout")
	link.end()


func _brand() -> void:
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Branding iron takes the hold input")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "The iron fits " + str(size))
		for choice: Control in scene.dialogue.choice_box.get_children():
			if choice.is_visible_in_tree():
				_check(not scene.seal.get_global_rect().intersects(choice.get_global_rect()), "Branding control clears the dialogue")
	_point(scene.world.plaque_center(), true)
	_check(scene.seal.holding, "Pressing on cedar starts the branding iron")
	scene.seal._process(scene.seal.hold_duration * 0.2)
	_point(scene.world.plaque_center(), false)
	_check(not scene.seal.holding and not link.entry().record.branded, "Lifting the iron too soon leaves the wood blank")
	_check(scene.seal.start_hold(&"keyboard"), "Keyboard can hold the iron")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.seal.holding and not link.entry().record.branded, "Changing windows cancels the iron")
	_point(scene.world.plaque_center(), true)
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_point(scene.world.plaque_center(), false)
	await process_frame
	_check(link.entry().record.branded and not link.entry().record.sealed, "NO.001 is branded before the green seal is applied")


func _witnesses(expected: int) -> void:
	var wall: Node3D = scene.world.get_node("Wall/HouseholdPrints")
	_check(scene.world.witness_count == expected and wall.is_visible_in_tree() == (expected == 60), "The visitors' wall displays all sixty handprints after signing")
	for person: String in ["ZhouSao", "Afen", "WangKangyun", "Principal"]:
		var actor: Node = scene.world.get_node("People/" + person)
		var animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(animation != null and animation.speed_scale == 0.0, "Reduced motion holds " + person)


func _bench_ink(branded: bool, sealed: bool) -> void:
	var plaque := scene.world.get_node("WorkbenchPlaque") as Node3D
	var inscription := plaque.find_child("BurntInscription", true, false) as Node3D
	var stamp := plaque.find_child("GreenSeal", true, false) as Node3D
	_check(inscription != null and inscription.is_visible_in_tree() == branded, "The inscription appears on the timber after branding")
	_check(stamp != null and stamp.is_visible_in_tree() == sealed, "The seal appears on the numbered plaque when applied")


func _collect_cue(expected_tokens := 10) -> Dictionary:
	var cue := {}
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.id == TASK and event.key == "neighbor_pact_hung":
			_check(cue.is_empty() and event.after == {"merchants": 60, "tokens": expected_tokens}, "One cue carries all sixty signatories and exact token payout")
			cue = event
		if not link.acknowledge(event):
			_check(false, "Pact events are consumable")
			break
		event = link.next_feedback()
	_check(not cue.is_empty(), "Ceremony generated its village map cue")
	return cue


func _check_map(cue: Dictionary) -> void:
	var panorama := current_scene.get_node("Panorama")
	_check(panorama.get_node("%FieldIllustration").site_label("visitor") == "青山访客中心", "The village marks the new visitor centre")
	var ink: ShaderMaterial = panorama._tickets["visitor"].material_override
	_check(is_equal_approx(ink.get_shader_parameter("restoration"), 1.0), "Visitor centre roof is restored")
	if not cue.is_empty():
		_check(current_scene._react(cue), "The village responds to this visit's sixty-household cue")
		var echo := panorama.get_node("%FieldEcho") as Control
		var footer := panorama.get_node("Footer")
		_check(footer._annotation == "+10 枚", "Default payout annotates the fund meter with +10 枚")
		_check(echo.is_visible_in_tree() and "筹码回流善水池" in echo.accessibility_description, "Merchants' local income flows upstream to the fund")
		var road: Curve2D = echo._fund_road
		_check(road.point_count > 2 and road.get_point_position(road.point_count - 1).is_equal_approx(echo._anchors["fund_return"]), "The token route follows the village road to the reservoir")
		var higher := cue.duplicate(true)
		higher.after = {"merchants": 60, "tokens": 12}
		_check(current_scene._react(higher) and footer._annotation == "+12 枚", "Dynamic payout payload updates the fund badge to +12 枚")
		var legacy := cue.duplicate(true)
		legacy.after = {"merchants": 60}
		_check(current_scene._react(legacy) and footer._annotation == "+10 枚", "Legacy cue without tokens falls back to +10 枚")
	var opener := get_first_node_in_group("village_journal_opener") as Button
	_check(opener != null and opener.is_visible_in_tree(), "Visitor can open the village journal")
	if not opener:
		return
	opener.pressed.emit()
	current_scene.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	menu.get_node("%Keepsakes").pressed.emit()
	var list := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for i in list.item_count:
		if list.get_item_text(i) == "首块自然好邻居杉木牌":
			list.select(i)
			list.item_selected.emit(i)
			found = true
			break
	var words := menu.get_node("%KeepsakeText") as Label
	_check(found and words.is_visible_in_tree() and words.text == link.tasks()[TASK].keepsake.summary, "The archive holds Afen's numbered cedar plaque")


func _test_main_route() -> void:
	_seed(fixtures.ready)
	await _enter_from_map()
	await _hud()
	_witnesses(0)
	_station("ledger")
	_click(scene.world.ledger_center(1))
	_check(link.entry().record.concern_mask == 2, "Accountability page opens by touching Zhou's ledger")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("ledger")
	_choose("cost")
	_choose("free_rider")
	_check(link.entry().record.merchants_surveyed, "Return visit resumes the other two ledger pages")
	_choose("continue")
	_station("pact")
	_click(scene.world.clause_center(0))
	_choose("fixed_levy")
	_check(link.entry().record.objection_mask == 1 and link.entry().record.clause_count == 0, "Smallholders object to compulsory levies")
	_choose("no_ledger")
	_choose("tiered_voluntary")
	_choose("clause_green")
	_choose("unverified")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("pact")
	_choose("clause_green")
	_check(link.entry().record.clause_count == 1 and link.entry().record.objection_mask == 3, "The quarterly inspection can be renegotiated after reentry")
	_choose("green_checks")
	_choose("clause_access")
	_choose("unlisted")
	_choose("map_and_accounts")
	_choose("continue")
	_station("plaque")
	_bench_ink(false, false)
	await _brand()
	_bench_ink(true, false)
	_click(scene.world.seal_center())
	_check(link.entry().record.sealed and not link.entry().record.wall_hung, "Cedar carries the water fund's green seal")
	_bench_ink(true, true)
	await _capture("plaque")
	_choose("continue")
	_station("wall")
	_click(scene.world.wall_center())
	_check(link.entry().record.wall_hung and not link.entry().record.door_hung, "A demonstration plaque is hung at the visitor centre")
	_readings()
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_station("door")
	_click(scene.world.door_center())
	_check(link.entry().record.done and link.entry().available.is_empty() and scene.world.opened, "The tea house door completes the pact and reveals the signatories")
	_witnesses(60)
	_check(scene.world.get_node("WallPlaque").is_visible_in_tree() and scene.world.get_node("DoorPlaque").is_visible_in_tree(), "Identifiable plaques remain on the visitor wall and Afen's lintel")
	_readings(37, 8, 78, 81)
	await _capture("visitor")
	_reject(HANG, {"step": "door"})
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(file.map.tasks[TASK].wall_hung and file.map.tasks[TASK].door_hung and file.map.tasks[TASK].objection_mask == 7, "Both locations and every renegotiation are saved")
	var cue := _collect_cue()
	var previous: Dictionary = link.snapshot()
	scene.actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty() and link.snapshot() == previous, "Return to the village after the ceremony")
	_check_map(cue)
	await _unload()


func _walk_to(site: String) -> void:
	var start: Vector3 = scene.roam.player.global_position
	scene.actions.journal_button.button_pressed = true
	var shortcut: Button = scene.drawer.shortcut_button(site)
	_check(shortcut != null and shortcut.is_visible_in_tree(), "Journal offers directions to " + site)
	if shortcut == null:
		return
	shortcut.pressed.emit()
	for tick in 1800:
		await physics_frame
		if scene.roam.active_focus == site and scene.dialogue.is_open():
			break
	_check(scene.roam.active_focus == site and scene.dialogue.is_open(), "A continuous footpath reaches " + site)
	_check(start.distance_to(scene.roam.player.global_position) > 0.3, "Resident walks to " + site)
	scene.dialogue.finish_typing()
	_choose("continue" if site in ["ledger", "pact"] else "back")


func _test_fixtures_and_walks() -> void:
	_seed({})
	await _enter()
	_station("ledger")
	_check(link.map_pin(TASK).is_empty() and scene.dialogue.choice_item("accounts") == null, "Fresh village cannot sign a pact")
	await _unload()
	for key: String in ["partial", "objection", "ready_plaque"]:
		_seed(fixtures[key])
		await _enter()
		var ready: Array = link.entry().available
		match key:
			"partial":
				_check(ready == [SURVEY] and link.entry().record.concern_mask == 2, "Fixture resumes the red ledger")
			"objection":
				_check(ready == [DRAFT] and link.entry().record.objection_mask == 2, "Fixture resumes merchants' green clause objection")
			"ready_plaque":
				_check(ready == [HANG] and not link.entry().record.branded, "Fixture leaves the iron ready at the bench")
		await _unload()
	_seed(fixtures.done)
	var preferences := root.get_node("EntryPreferences")
	preferences.reduced_motion = false
	await _enter()
	_check(link.entry().available.is_empty() and scene.world.opened and link.map_pin(TASK).status == "done", "Completed village can revisit all five stations")
	var before: Dictionary = link.snapshot()
	for site: String in ["pact", "ledger", "plaque", "door", "wall"]:
		await _walk_to(site)
		_check(link.snapshot() == before, "Revisiting " + site + " preserves the completed record and income")
	await _unload()
	preferences.reduced_motion = true


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-neighbor-pact")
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
	if not fixtures.has_all(["ready", "partial", "objection", "ready_plaque", "done"]):
		push_error("Missing pact fixtures")
		quit(1)
		return
	_test_rules()
	await _test_main_route()
	await _test_fixtures_and_walks()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: both branches, merchant concerns, objections, green pact, numbered plaques, sixty signatories and upstream income")
	quit(0 if failures.is_empty() else 1)
