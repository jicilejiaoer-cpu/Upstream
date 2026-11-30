extends SceneTree
## Pass -- --capture on the desktop to save the completed watershed table and the decade chronicle.

const TASK := "five_villages_river"
const HUB := "res://scenes/ui/village_hub.tscn"
const CONVENE := "convene_villages"
const SEAL := "seal_shanshui_v2"
const DELEGATIONS := [
	["wangweishan", "chen_wang_lin", "cleaver", "slope_deed"],
	["hushan", "jiang_zhang_principal", "ruler", "water_bottles"],
	["cibi", "afen_zhou_ajie", "cedar_plaque", "veto_seal"],
	["qingbo", "kang_liping_manager", "copper_basket", "cohabit_pact"],
]
const TITLES := {
	"true_upstream": "青山自己养活了自己", "clear_guardian": "碧水长守，炊烟渐暖", "lesson_in_waves": "警钟与重来",
}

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
	_check(link.begin(TASK, {"site": "hall", "home": HUB}), "New cultural hall accepts the active task")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _enter_from_map() -> void:
	change_scene_to_file(HUB)
	await scene_changed
	await process_frame
	await _open_map_card()


func _open_map_card() -> void:
	var hub := current_scene
	if hub.page == hub.Page.COVER:
		hub.activate_item("book")
	for tick in 60:
		if hub.page == hub.Page.MAP:
			break
		await physics_frame
	for tick in 180:
		if not hub.arrival.busy:
			break
		await physics_frame
	hub.activate_item("task:" + TASK)
	var card := hub.get_node("TaskCard")
	var enter := card.get_node("%EnterTask") as Button
	_check(card.is_visible_in_tree() and card.get_node("%TaskTitle").text == "五村同饮一江水", "Village pin opens the correct task sheet")
	_check(card.get_node("%TaskObjectives").get_child_count() == 3 and enter.is_visible_in_tree(), "Sheet shows the prerequisite, both objectives, and its entry button")
	_check(card.find_child("Portrait", true, false).texture != null, "The wooden seal portrait is present")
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


func _screen_point(point: Vector3) -> Vector2:
	scene.roam.update_camera(1.0)
	var projected: Vector2 = scene.roam.camera.unproject_position(point)
	_check(root.get_visible_rect().has_point(projected), "Clickable object is framed on screen")
	return projected


func _point(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _click(point: Vector3) -> void:
	var position := _screen_point(point)
	_point(position, true)
	_point(position, false)


func _capture(suffix: String) -> void:
	if DisplayServer.get_name() == "headless" or "--capture" not in OS.get_cmdline_user_args():
		return
	scene.roam.update_camera(1.0)
	await create_timer(0.5).timeout
	RenderingServer.force_draw(false)
	var path := "res://screenshots/five_villages_river_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _hud() -> void:
	_check(scene.roam.camera.current, "Roaming camera is active at the five-village hall")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Actions fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Readings fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls do not overlap")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Village journal fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes")


func _offering(row: Array, index: int) -> Dictionary:
	return {"village": row[0], "team": row[1], "relic": row[index + 2]}


func _preserved(state: Dictionary) -> Dictionary:
	# A signature may change this task and the save revision. All other state is immutable here.
	var other := state.duplicate(true)
	other.erase("revision")
	other.tasks.erase(TASK)
	return other


func _cue(ending: String) -> Dictionary:
	var cue := {}
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.id == TASK:
			_check(cue.is_empty() and event.key == "five_villages_signed" and event.after == {"ending": ending}, "The covenant announces its own ending exactly once")
			cue = event
		if not link.acknowledge(event):
			_check(false, "A saved field event can be acknowledged")
			break
		event = link.next_feedback()
	_check(not cue.is_empty(), "Signing delivers the covenant to the village map")
	return cue


func _assert_frozen(before: Dictionary, tier: String) -> void:
	var record: Dictionary = link.entry().record
	_check(record.done and record.ending_tier == tier and record.relic_mask == 255, "The sealed book records " + tier)
	_check([record.ending_clarity, record.ending_warmth, record.ending_tokens, record.ending_vetoes, record.ending_rebate] ==
		[before.clarity, before.warmth, before.tokens, before.vetoes, before.nextRebate], "The book preserves all five final readings")
	_check(_preserved(link.snapshot()) == _preserved(before), "All village readings, economic nodes, and earlier task records survive the finale")


func _test_rules() -> void:
	var locked: Dictionary = fixtures.convened.duplicate(true)
	locked.tasks.dual_directors_charter.done = false
	_seed(locked)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "The finale stays hidden until the charter is complete")
	_reject(CONVENE, _offering(DELEGATIONS[0], 0))
	_reject(SEAL, {})
	link.end()
	for variant: Array in [
		["ready_true", 96, 96, "true_upstream"], ["ready_guardian", 96, 60, "clear_guardian"],
		["ready_lesson", 84, 60, "lesson_in_waves"], ["convened", 86, 85, "true_upstream"],
		["convened", 86, 84, "clear_guardian"], ["convened", 85, 100, "lesson_in_waves"],
	]:
		var save: Dictionary = fixtures[variant[0]].duplicate(true)
		save.clarity = variant[1]
		save.warmth = variant[2]
		save.nodes = {"bamboo": 1, "school": 2, "workshop": 1, "tea_house": 2}
		_seed(save)
		link.begin(TASK)
		var before: Dictionary = link.snapshot()
		if not link.entry().record.villages_convened:
			_reject(CONVENE, {})
			_reject(CONVENE, {"village": null, "team": [], "relic": false})
			for i in DELEGATIONS.size():
				var row: Array = DELEGATIONS[i]
				var other: Array = DELEGATIONS[(i + 1) % 4]
				_reject(SEAL, {})
				_reject(CONVENE, {"village": row[0], "team": other[1], "relic": row[2]})
				_reject(CONVENE, {"village": row[0], "team": row[1], "relic": other[2]})
				_reject(CONVENE, _offering(other, 0))
				for index: int in [1, 0]:
					var offer := _offering(row, index)
					_check(link.submit(CONVENE, offer), "The correct witnesses place " + str(offer.relic))
					_reject(CONVENE, offer)
			_check(link.entry().record.villages_convened and link.entry().record.relic_mask == 255, "All eight different objects reach the wooden basin")
		_check(link.entry().available == [SEAL], "Only the five-village seal remains")
		_reject(SEAL, {"ending": "true_upstream"})
		_check(link.submit(SEAL), "The representatives jointly seal the watershed covenant")
		_assert_frozen(before, variant[3])
		_reject(SEAL, {})
		_reject(CONVENE, _offering(DELEGATIONS[3], 1))
		_cue(variant[3])
		link.end()


func _visible_text(control: Node) -> String:
	var parts := PackedStringArray()
	for label in control.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			parts.append(label.text)
	return " ".join(parts)


func _shortcut(id: String) -> void:
	var button: Button = scene.drawer.shortcut_button(id)
	_check(button != null and button.is_visible_in_tree(), "Chronicle has a visible " + id + " control")
	if button and button.is_visible_in_tree():
		button.pressed.emit()


func _read_book(ending: String, capture := false) -> void:
	for previous in scene.book_page:
		_shortcut("prev_page")
		await process_frame
	var cover := _visible_text(scene.drawer)
	_check(scene.drawer.visible and TITLES[ending] in cover and "十年回响志" in cover, "The chronicle opens at its tier-specific cover")
	var rec: Dictionary = link.entry().record
	for value: int in [rec.ending_clarity, rec.ending_warmth, rec.ending_tokens, rec.ending_vetoes, rec.ending_rebate]:
		_check(str(value) in cover, "The cover prints the saved reading " + str(value))
	if capture:
		await _capture("chronicle")
	var households := ""
	for page in 4:
		_shortcut("next_page")
		await process_frame
		_check(root.get_visible_rect().encloses(scene.drawer.get_global_rect()), "The household page and its navigation remain in view")
		households += " " + _visible_text(scene.drawer)
	for name: String in ["康伯", "小林家", "陈家", "阿芬", "丽萍", "老蒋", "周嫂", "阿杰"]:
		_check(name in households, "The bound volume includes the household of " + name)
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/five_villages_river/content.json"))
	for key: String in link.entry().history:
		var value: Variant = link.entry().history[key]
		var phrase := str(words.history[key]) % value if key == "maker_share" else str(words.history[key].get(value, ""))
		_check(not phrase.is_empty() and phrase in households, "The households remember this saved choice: " + key)
	_shortcut("prev_page")
	await process_frame
	_shortcut("close_book")


func _press_seal(cancel: bool) -> void:
	_check(scene.seal.is_visible_in_tree() and not scene.dialogue.capture_confirm_keys, "The dialogue yields confirm keys to the public seal")
	var point := _screen_point(scene.world.seal_center())
	_point(point, true)
	_check(scene.seal.holding, "Pressing the actual wooden seal starts the hold")
	scene.seal._process(scene.seal.hold_duration * 0.25 if cancel else scene.seal.hold_duration + 0.05)
	_point(point, false)
	await process_frame


func _map_and_revisit(cue: Dictionary) -> void:
	var state: Dictionary = link.snapshot()
	scene.actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	var hub := current_scene
	_check(hub.scene_file_path == HUB and hub.page == hub.Page.MAP and link.active().is_empty(), "Leaving the epilogue restores free village exploration")
	if not cue.is_empty():
		_check(hub._react(cue), "The real map responds to the completed covenant")
		var echo := hub.get_node("Panorama").get_node("%FieldEcho") as Control
		_check(echo.is_visible_in_tree() and "黄湖五村 · 善水共治公约" in echo.accessibility_description, "The hall carries its five-village river signature")
	var open := get_first_node_in_group("village_journal_opener") as Button
	_check(open != null and open.is_visible_in_tree(), "The village keepsake archive is accessible")
	if open:
		open.pressed.emit()
		hub.get_node("FieldRecords").get_node("%MenuJournal").pressed.emit()
		var menu := hub.get_node("FieldMenu")
		menu.get_node("%Keepsakes").pressed.emit()
		var list := menu.get_node("%KeepsakeList") as OptionButton
		var found := false
		for i in list.item_count:
			if list.get_item_text(i) == "黄湖五村同饮共治公约":
				found = true
				list.select(i)
				list.item_selected.emit(i)
				break
		_check(found and menu.get_node("%KeepsakeText").text == link.tasks()[TASK].keepsake.summary, "The covenant is available from the village archive")
		menu.get_node("%Close").pressed.emit()
		if hub.get_node("FieldRecords").visible:
			hub.get_node("FieldRecords").get_node("%BackMap").pressed.emit()
	_check(link.map_pin(TASK).status == "done" and link.map_pin(TASK).action_label == "重翻十年回响志", "The village offers to revisit the chronicle")
	await _open_map_card()
	_station("seal")
	_choose("read_book")
	_check(scene.book_page == 3, "The bound volume reopens at the visitor’s bookmarked spread")
	await _read_book("true_upstream")
	_check(link.snapshot() == state and link.next_feedback().is_empty(), "Reopening all pages leaves the final save untouched")
	await _unload()


func _check_actor_heights(stage_label: String) -> void:
	var w = scene.world
	for id: String in w.actor_ids():
		var actor: Node3D = w._actors[id]
		var expected_y: float = w.surface_height(actor.position.x, actor.position.z)
		var foot_y: float = w.actor_foot_y(id)
		_check(absf(foot_y - expected_y) <= 0.015,
				"%s: %s foot_y=%.3f must sit flush on surface_y=%.3f at (%.2f, %.2f)" % [stage_label, id, foot_y, expected_y, actor.position.x, actor.position.z])
		_check(absf(actor.rotation.x) < 0.02 and absf(actor.rotation.z) < 0.02,
				"%s: %s must stand upright without pitch/roll tilt" % [stage_label, id])
	# Verify home delegates sit on the raised orange terrace (y ~= 0.20) rather than sunken at y=0.
	if stage_label == "idle":
		for deg_id: String in w.DELEGATES:
			var fy: float = w.actor_foot_y(deg_id)
			_check(fy >= 0.18, "Idle delegate %s must stand on top of raised terrace (foot_y=%.3f)" % [deg_id, fy])


func _main_route() -> void:
	_seed(fixtures.ready_true)
	await _enter_from_map()
	await _hud()
	_check_actor_heights("idle")
	var before: Dictionary = link.snapshot()
	_check(TASK in link.tasks_at("hall") and link.map_pin(TASK).point == [1160.0, 1210.0], "The new hall receives the marked village pin")
	_station("qingbo")
	_check(scene.dialogue.choice_item(DELEGATIONS[3][1]) == null, "A later delegation waits its turn")
	_choose("back")
	for i in DELEGATIONS.size():
		var row: Array = DELEGATIONS[i]
		_station(row[0])
		_check_actor_heights("present_" + String(row[0]))
		if i == 0:
			_choose(DELEGATIONS[2][1])
			_check(link.entry().record.relic_mask == 0, "Wrong villagers cannot speak for the first delegation")
		_choose(row[1])
		if i == 0:
			_choose("turn_case")
			_choose("cedar_plaque")
			_check(link.entry().record.relic_mask == 0, "The wrong object leaves the wooden basin unchanged")
			_choose("turn_case")
		_choose(row[3])
		if i == 0:
			var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
			_check(disk.map.tasks[TASK].relic_mask == 2, "The first object is written to disk before the scene closes")
			await _unload()
			store.begin_chapter_map()
			await _enter()
			_check(link.entry().record.relic_mask == 2 and not link.entry().record.villages_convened, "The first physical object survives reopening the disk save")
			_station(row[0])
		_choose(row[2])
		_check(link.entry().record.relic_mask == (1 << (2 * i + 2)) - 1, "Both objects now rest at the river node for " + str(row[0]))
		for bit in 8:
			_check(scene.world.relics[bit].visible == ((link.entry().record.relic_mask & (1 << bit)) != 0), "The wooden table only displays accepted objects")
		if i < 3:
			_click(scene.world.relic_center(row[0], 0))
			_check(scene.dialogue.choice_item("continue") != null, "Re-examine the real exhibit after its witnesses finish speaking")
		if i == 3:
			for route: String in ["Wangweishan", "Hushan", "Cibi", "Qingbo", "Qingshan"]:
				var light := scene.world.basin.find_child("Light" + route, true, false) as MeshInstance3D
				_check(light != null and light.visible, "The relief's inlaid watercourse reaches " + route)
			_check(scene.world.relic_mask == 255 and not scene.world.seal_mark.visible, "The entire watershed is on display before the joint signature")
			await _capture("basin")
		_choose("continue")
	_station("seal")
	_check_actor_heights("seal_ceremony")
	await _press_seal(true)
	_check(not link.entry().record.done, "Lifting the wooden stamp early leaves the ending unsigned")
	await _press_seal(false)
	_check(scene.world.sealed and scene.world.seal_mark.visible, "The red public imprint appears on the joint charter")
	_assert_frozen(before, "true_upstream")
	await _read_book("true_upstream", true)
	if scene.dialogue.choice_item("epilogue") == null:
		_station("seal")
	_choose("epilogue")
	await process_frame
	_check("这口水，甜回来了。" in scene.dialogue.dialogue_text(), "Reduced motion reaches Kangbo's final line without a moving camera")
	_choose("continue")
	await _map_and_revisit(_cue("true_upstream"))


func _other_endings() -> void:
	root.size = Vector2i(960, 600)
	await process_frame
	for pair: Array in [["ready_guardian", "clear_guardian"], ["ready_lesson", "lesson_in_waves"]]:
		_seed(fixtures[pair[0]])
		link.begin(TASK)
		for row: Array in DELEGATIONS:
			for i in 2:
				_check(link.submit(CONVENE, _offering(row, i)), "Prepare the neighboring village's display")
		link.end()
		store.begin_chapter_map()
		await _enter()
		_station("seal")
		await _press_seal(false)
		await _read_book(pair[1])
		_cue(pair[1])
		await _unload()
	_seed(fixtures.partial)
	await _enter()
	_station("hushan")
	_check(link.entry().record.relic_mask == 7 and scene.dialogue.choice_item("water_bottles") != null, "The partial preset resumes inside the second display case")
	_choose("water_bottles")
	_check(link.entry().record.relic_mask == 15, "One missing water sample completes Hushan's pair")
	await _unload()
	# The free-roaming village can keep changing after the book has been bound.
	var later: Dictionary = fixtures.done.duplicate(true)
	later.clarity = 81
	later.warmth = 62
	later.tokens = 19
	later.vetoes = 0
	later.nextRebate = 3
	_seed(later)
	await _enter()
	_check(link.entry().record.ending_clarity == 96 and link.entry().progress.clarity == 81, "A later map reading does not rewrite the original chronicle")
	_station("seal")
	_choose("read_book")
	await _read_book("true_upstream")
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	_choose("epilogue")
	var starting_eye: Vector3 = scene.roam.camera.global_position
	scene._process(6.0)
	_check(scene.epilogue_playing and scene.world.epilogue_active and scene.world.epilogue_progress > 0.0, "The standard epilogue travels across the landscape")
	_check(starting_eye.distance_to(scene.roam.camera.global_position) > 1.0, "The moving camera leaves the cultural hall")
	scene.dialogue.finish_typing()
	_choose("skip_epilogue")
	_check(not scene.epilogue_playing and is_equal_approx(scene.world.epilogue_progress, 1.0), "Skipping the flight lands at the reservoir tea stall")
	_check("这口水，甜回来了。" in scene.dialogue.dialogue_text(), "The skippable finale keeps Kangbo's closing line")
	prefs.reduced_motion = true
	await _unload()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-five-villages")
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
	if not fixtures.has_all(["ready_true", "ready_guardian", "ready_lesson", "partial", "convened", "done"]):
		push_error("Missing five-village test fixtures")
		quit(1)
		return
	_test_rules()
	await _main_route()
	await _other_endings()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: four delegations, eight objects, three immutable endings, signed covenant, household chronicle, epilogue and free village revisit")
	quit(0 if failures.is_empty() else 1)
