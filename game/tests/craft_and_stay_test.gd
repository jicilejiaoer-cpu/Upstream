extends SceneTree
## Use -- --capture on a graphical run to save the basket and the newly lit market.
## Pass -- --layout-captures <directory> for native-size pictures of the interactive price board.

const TASK := "craft_and_stay"
const HUB := "res://scenes/ui/village_hub.tscn"
const BASKET := "co_create_basket"
const STAY := "upgrade_homestay"
const MARKET := "open_market"
const FAIR := {"step": "split", "maker": 7, "workshop": 2, "forest": 1}
const CONCRETE := {"step": "proposal", "choice": "concrete_lot"}
const ECO := {"step": "proposal", "choice": "eco_septic"}
const LIGHT := {"step": "light"}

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
	_check(link.begin(TASK, {"site": "market", "home": HUB}), "Market accepts the active task")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _unload() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	scene = null


func _reject(op: String, args: Dictionary) -> void:
	var previous: Dictionary = link.snapshot()
	_check(not link.submit(op, args) and link.snapshot() == previous, "%s rejects %s atomically" % [op, args])


func _readings(tokens: int, warmth: int, clarity := 68, rebate := 3) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.tokens, state.warmth, state.clarity, state.nextRebate] == [tokens, warmth, clarity, rebate],
		"Expected %d tokens and %d warmth, with existing water and income intact" % [tokens, warmth])


func _test_rules() -> void:
	var locked: Dictionary = fixtures.ready_market.duplicate(true)
	locked.tasks.east_hall_beam.done = false
	_seed(locked)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "An unbuilt library blocks every action including a prepared lamp")
	_reject(MARKET, LIGHT)
	link.end()

	# Task 8 can precede the school branch. Begin with only the restored library's readings.
	var only_library: Dictionary = fixtures.ready.duplicate(true)
	only_library.tokens = 23
	only_library.warmth = 61
	only_library.clarity = 52
	only_library.nextRebate = 0
	_seed(only_library)
	link.begin(TASK)
	_check(link.map_pin(TASK).point == [960.0, 2410.0] and link.map_pin(TASK).status == "new", "Library reveals the craft market pin")
	_reject(STAY, ECO)
	_reject(MARKET, LIGHT)
	_reject(BASKET, FAIR)
	for index in [1, 2, 3]:
		_reject(BASKET, {"step": "thread", "index": index + 1})
		_check(link.submit(BASKET, {"step": "thread", "index": index}), "Copper rim accepts strand %d" % index)
		_reject(BASKET, {"step": "thread", "index": index})
	for split: Dictionary in [
		{"maker": 5, "workshop": 4, "forest": 1}, {"maker": 6, "workshop": 4, "forest": 0},
		{"maker": 7, "workshop": 0, "forest": 3}, {"maker": 7, "workshop": 2, "forest": 2},
		{"maker": "7", "workshop": 2, "forest": 1}]:
		split.step = "split"
		_reject(BASKET, split)
	var custom := {"step": "split", "maker": 6, "workshop": 2, "forest": 2}
	_check(link.submit(BASKET, custom), "A second fair distribution also qualifies")
	_check(link.entry().record.maker_share == 6 and link.entry().record.forest_share == 2, "The ledger records the actual split")
	_reject(BASKET, custom)
	_readings(27, 64, 52, 1)
	_reject(STAY, {"step": "connect", "index": 1})
	_reject(STAY, {"step": "plaque"})
	_check(link.submit(STAY, CONCRETE), "Warning about concrete runoff is recorded")
	_reject(STAY, CONCRETE)
	_readings(27, 64, 52, 1)
	_check(link.submit(STAY, ECO), "Upgrade accepts a corrected eco proposal")
	_reject(STAY, CONCRETE)
	for index in [1, 2, 3]:
		_reject(STAY, {"step": "plaque"})
		_reject(STAY, {"step": "connect", "index": index + 1})
		_check(link.submit(STAY, {"step": "connect", "index": index}), "Connect treatment cell %d" % index)
		_reject(STAY, {"step": "connect", "index": index})
	_check(link.submit(STAY, {"step": "plaque"}), "Cedar plaque requires three connections")
	_readings(31, 67, 52, 1)
	_reject(STAY, {"step": "plaque"})
	_check(link.submit(MARKET, LIGHT), "Completed stalls can open before the school branch")
	_readings(31, 69, 52, 1)
	_reject(MARKET, LIGHT)
	link.end()

	# All six valid ten-share splits yield distinct Pareto trade-offs across warmth, tokens and recurring rebate.
	for row: Array in [
		[6, 3, 1, 3, 5, 0], [6, 2, 2, 3, 4, 1], [6, 1, 3, 3, 3, 2],
		[7, 2, 1, 5, 4, 0], [7, 1, 2, 5, 3, 1], [8, 1, 1, 6, 3, 0],
	]:
		var probe: Dictionary = fixtures.ready.duplicate(true)
		probe.tasks[TASK] = {"wire_count": 3}
		_seed(probe)
		link.begin(TASK)
		_check(link.submit(BASKET, {"step": "split", "maker": row[0], "workshop": row[1], "forest": row[2]}),
			"Split %d/%d/%d settles" % [row[0], row[1], row[2]])
		_readings(19 + row[4], 65 + row[3], 68, 3 + row[5])
		link.end()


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
	var path := "res://screenshots/craft_and_stay_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _tap_price_choice(id: String) -> void:
	for frame in 2:
		await process_frame
	var row: Control = scene.dialogue.choice_item(id)
	var physical := root.get_final_transform() * row.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = physical
		event.pressed = down
		root.push_input(event)
	await process_frame


func _project_readout(label: Label3D, camera: Camera3D) -> Rect2:
	var box := label.get_aabb()
	var rect := Rect2(camera.unproject_position(label.to_global(box.get_endpoint(0))), Vector2.ZERO)
	for i in range(1, 8):
		rect = rect.expand(camera.unproject_position(label.to_global(box.get_endpoint(i))))
	return rect


func _check_share_sign() -> void:
	var original_scale := root.content_scale_size
	var choice_ids := ["to_maker", "to_workshop", "to_forest", "from_forest", "approve_split", "back"]
	var args := OS.get_cmdline_user_args()
	var capture := args.find("--layout-captures")
	for pair in [[960, 1280], [960, 960], [1280, 1280]]:
		var physical := Vector2i(pair[0], pair[0] * 5 / 8)
		var logical := Vector2i(pair[1], pair[1] * 5 / 8)
		root.content_scale_size = logical
		root.size = physical
		for frame in 4:
			await process_frame
		scene.roam.update_camera(1.0)
		var bounds := root.get_visible_rect()
		_check(bounds.size.is_equal_approx(Vector2(logical)), "Check the wooden share sign in the requested logical canvas")
		if DisplayServer.get_name() != "headless":
			_check(DisplayServer.window_get_size() == physical, "Check the wooden share sign in a real %s window" % physical)
		var words := ["手艺  7 份", "工坊  2 份", "护林  1 份"]
		var subtitle: Control = scene.dialogue.get_node("%SubtitleScroll")
		var history_button: Button = scene.dialogue.history_button()
		_check(not history_button.is_visible_in_tree() or not history_button.get_global_rect().intersects(subtitle.get_global_rect()),
				"The dialogue-history button leaves both share-ticket lines readable at %s physical, %s logical" % [physical, logical])
		var covered: Array[Rect2] = []
		for id: String in choice_ids:
			covered.append(scene.dialogue.choice_item(id).get_global_rect())
		for control: Control in [scene.dialogue.subtitle_label, scene.dialogue.speaker_plate, scene.dialogue.hint_label, scene.meter, scene.actions]:
			if control.is_visible_in_tree():
				covered.append(control.get_global_rect())
		for i in words.size():
			var label: Label3D = scene.world._prices[i]
			var readout := _project_readout(label, scene.roam.camera)
			_check(label.is_visible_in_tree() and label.text == words[i] and readout.has_area() and bounds.encloses(readout),
					"Show the physical sign reading %s at %s" % [words[i], physical])
			for cover in covered:
				_check(not cover.intersects(readout), "Leave the sign reading %s clear at %s physical, %s logical" % [words[i], physical, logical])
		if capture >= 0 and capture + 1 < args.size() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var name := "basket-%dx%d-logical-%d.png" % [physical.x, physical.y, logical.x]
			_check(image.get_size() == physical and image.save_png(args[capture + 1].path_join(name)) == OK, "Capture the native-size price board: " + name)
	root.content_scale_size = original_scale
	root.size = Vector2i(1280, 800)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the village workshop")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Workshop journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _world(wires: int, cells: int, eco: bool, opened: bool) -> void:
	_check(scene.world.wire_count == wires and scene.world.filter_count == cells, "Physical strands and treatment route restore from the ledger")
	_check(scene.world.homestay_eco == eco and scene.world.opened == opened, "Homestay and market match progress")
	for person in ["Liping", "Afen", "ZhouSao", "Designer"]:
		var animation := scene.world.get_node(person).find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(animation != null and animation.speed_scale == 0.0, "Reduced motion holds " + person)


func _test_lamp() -> void:
	_choose("take_lamp")
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Only the lamp interprets the long press")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "Lamp control fits " + str(size))
		for choice: Control in scene.dialogue.choice_box.get_children():
			if choice.is_visible_in_tree():
				_check(not scene.seal.get_global_rect().intersects(choice.get_global_rect()), "Lamp clears dialogue at " + str(size))
	scene.seal.hold_button.button_down.emit()
	scene.seal._process(scene.seal.hold_duration * 0.25)
	scene.seal.hold_button.button_up.emit()
	_check(not scene.seal.holding and not link.entry().record.done, "Short pull cannot open the market")
	_check(scene.seal.start_hold(&"keyboard"), "Keyboard can lift the lamp")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not scene.seal.holding and not link.entry().record.done, "Lost focus cancels the lamp")
	_point(scene.world.lamp_center(), true)
	_check(scene.seal.holding, "Pressing the physical lantern begins the hold")
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_point(scene.world.lamp_center(), false)
	await process_frame
	_check(link.entry().record.done and link.entry().available.is_empty(), "Holding the lantern starts the market")


func _test_main_route() -> void:
	_seed(fixtures.ready)
	await _enter()
	await _hud()
	_world(0, 0, false, false)
	_station("basket")
	_choose("wire_3")
	_check(link.entry().record.wire_count == 0, "Trying the far rim first leaves the original weave intact")
	_click(scene.world.wire_center(0))
	_check(link.entry().record.wire_count == 1, "Thread the first copper strand in the basket")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_world(1, 0, false, false)
	_station("basket")
	_choose("wire_2")
	_choose("wire_3")
	_world(3, 0, false, false)
	_choose("approve_split")
	_check(not link.entry().record.basket_created, "Rejected pricing gives the maker a chance to correct the split")
	for i in 3:
		await _tap_price_choice("to_maker")
	await _check_share_sign()
	await _capture("basket")
	_choose("approve_split")
	_readings(23, 70)
	var record: Dictionary = link.entry().record
	_check([record.maker_share, record.workshop_share, record.forest_share] == [7, 2, 1], "Signed share ticket saves the three beneficiaries")
	_choose("continue")
	_station("homestay")
	_choose("concrete_lot")
	_check(link.entry().record.concrete_reviewed and not link.entry().record.eco_selected, "Concrete proposal stops at remediation")
	_readings(23, 70)
	_choose("reconsider")
	_choose("eco_septic")
	_choose("tank_3")
	_check(link.entry().record.filter_count == 0, "Connecting the outlet before the inlet leaves the water route unchanged")
	_click(scene.world.tank_center(0))
	_check(link.entry().record.filter_count == 1, "First connection is visible and saved")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_world(3, 1, false, false)
	_station("homestay")
	_choose("tank_2")
	_choose("tank_3")
	_choose("plaque")
	_readings(27, 73)
	_choose("continue")
	_world(3, 3, true, false)
	_station("market")
	await _test_lamp()
	_readings(27, 75)
	_world(3, 3, true, true)
	await _capture("courtyard")
	_reject(MARKET, LIGHT)
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(disk.map.tasks[TASK].done and disk.map.tasks[TASK].concrete_reviewed and disk.map.tasks[TASK].maker_share == 7, "Opening and the entire corrected route persist")
	var cues := 0
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.key == "craft_market_opened" and event.id == TASK:
			cues += 1
		if not link.acknowledge(event):
			_check(false, "Market feedback must be consumable")
			break
		event = link.next_feedback()
	_check(cues == 1, "Marketplace lights generate a single map cue")
	await _unload()


func _check_market_map() -> void:
	var pano = current_scene.get_node("Panorama")
	_check(pano.get_node("%FieldIllustration").site_label("market") == "塔边菜市场", "Village map labels the newly open market")
	var ink: ShaderMaterial = pano._tickets["market"].material_override
	_check(is_equal_approx(ink.get_shader_parameter("restoration"), 1.0), "Village map displays the restored bamboo roof")
	_check(current_scene._react({"group": "cue", "key": "craft_market_opened", "id": TASK}), "Map handles the opening cue")
	var echo := pano.get_node("%FieldEcho") as Control
	_check(echo.is_visible_in_tree() and "生活集开灯" in echo.accessibility_description, "Lantern echo appears at the market")
	var opener := get_first_node_in_group("village_journal_opener") as Button
	_check(opener != null and opener.is_visible_in_tree(), "Map provides a journal entry point")
	if not opener:
		return
	opener.pressed.emit()
	current_scene.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	menu.get_node("%Keepsakes").pressed.emit()
	var pages := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for i in pages.item_count:
		if pages.get_item_text(i) == "空白杉木牌":
			pages.select(i)
			pages.item_selected.emit(i)
			found = true
			break
	var words := menu.get_node("%KeepsakeText") as Label
	_check(found and words.is_visible_in_tree() and words.text == link.tasks()[TASK].keepsake.summary, "Shopkeepers' cedar plaque is readable in the village archive")


func _test_free_roam() -> void:
	var preferences := root.get_node("EntryPreferences")
	preferences.reduced_motion = false
	_seed(fixtures.ready)
	await _enter()
	var previous: Dictionary = link.snapshot()
	for place: String in ["homestay", "market", "basket"]:
		var start: Vector3 = scene.roam.player.global_position
		scene.actions.journal_button.button_pressed = true
		var shortcut: Button = scene.drawer.shortcut_button(place)
		_check(shortcut != null and shortcut.is_visible_in_tree(), "Journal offers an exploratory visit to " + place)
		if not shortcut:
			break
		shortcut.pressed.emit()
		# The longest route loops around the treatment pools and crosses the eastern footbridge.
		for tick in 1800:
			await physics_frame
			if scene.roam.active_focus == place and scene.dialogue.is_open():
				break
		_check(scene.roam.active_focus == place and scene.dialogue.is_open(), "Walkable path reaches " + place)
		_check(start.distance_to(scene.roam.player.global_position) > 0.3, "Resident physically walks to " + place)
		_check(current_scene == scene and link.snapshot() == previous, "Observing a station neither changes scenes nor settles income")
		scene.dialogue.finish_typing()
		_choose("back")
	await _unload()
	preferences.reduced_motion = true


func _test_fixtures() -> void:
	for preset: String in ["fresh", "partial", "correction", "ready_market", "done"]:
		_seed(fixtures.get(preset, {}))
		await _enter()
		match preset:
			"fresh":
				_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Fresh map hides the craft pin")
				_station("basket")
				_check(scene.dialogue.choice_item("wire_1") == null, "Fresh visit explains the locked material library")
			"partial":
				_world(1, 0, false, false)
			"correction":
				_world(3, 0, false, false)
				_check(link.entry().record.concrete_reviewed, "Return to a recorded greywater warning")
			"ready_market":
				_world(3, 3, true, false)
				_check(link.entry().available == [MARKET], "Prepared merchants await the lamp")
			"done":
				_world(3, 3, true, true)
				var previous: Dictionary = link.snapshot()
				_station("market")
				_check(link.map_pin(TASK).status == "done" and not scene.seal.visible, "Market can be revisited without another opening")
				for stall: String in ["look_basket", "look_tea", "look_goods"]:
					_choose(stall)
					_choose("back_to_market")
				_check(link.snapshot() == previous, "Visiting all three market stalls preserves the first season's income")
				scene.actions.map_button.pressed.emit()
				await scene_changed
				await process_frame
				_check(current_scene.scene_file_path == HUB and link.active().is_empty() and link.snapshot() == previous, "Return to village without duplicate earnings")
				_check_market_map()
		await _unload()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-craft-market")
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
	if not fixtures.has_all(["ready", "partial", "correction", "ready_market", "done"]):
		push_error("Missing craft and homestay fixtures")
		quit(1)
		return
	_test_rules()
	await _test_free_roam()
	await _test_main_route()
	await _test_fixtures()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: copper basket, artisan share, corrective treatment, cedar plaque, market lights, earnings and village return")
	quit(0 if failures.is_empty() else 1)
