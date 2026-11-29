extends SceneTree
## Run against a source project or an exported PCK. Optional images go to --captures-dir PATH.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const ChapterMap = preload("res://src/sim/chapter_map.gd")

var scratch: DirAccess
var store
var visits
var preferences
var sim_before: Dictionary
var phase_before: int
var captures := ""
var failed := false


class PackRequest extends RefCounted:
	signal finished(success: bool)
	var key: String


class DelayedRecordPacks extends "res://src/link/field_resource_packs.gd":
	var requests: Array[PackRequest] = []

	func prepare(task: String, _progress := Callable()) -> bool:
		var request := PackRequest.new()
		request.key = task
		requests.append(request)
		return await request.finished


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok


func _wait_for(test: Callable, what: String) -> bool:
	var end := Time.get_ticks_msec() + 15000
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return _check(test.call(), "Timed out waiting for " + what)


func _click(point: Vector2) -> void:
	if not _check(root.get_visible_rect().has_point(point), "Unreachable target at " + str(point)):
		return
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down in [true, false]:
		_mouse_button(point, down)
	await process_frame


func _mouse_button(point: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	mouse.position = point
	mouse.global_position = point
	root.push_input(mouse, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key, true)
	await process_frame


func _capture(name: String) -> void:
	if not captures.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(captures.path_join(name + ".png")) == OK, "Save capture " + name)


func _bind_private_slot() -> void:
	scratch = DirAccess.create_temp("qingshan-field-records")
	var dir := scratch.get_current_dir()
	store = root.get_node("GameStore")
	visits = root.get_node("OldVisit")
	preferences = root.get_node("EntryPreferences")
	store.map_save_path = dir.path_join("chapter.json")
	store.save_path = dir.path_join("campaign.json")
	store.meta_path = dir.path_join("meta.json")
	visits.save_path = dir.path_join("journal.json")
	preferences.save_path = dir.path_join("settings.json")
	preferences.reduced_motion = true
	sim_before = store.sim.duplicate(true)
	phase_before = store.phase


func _files() -> Dictionary:
	var saved := {}
	for name in scratch.get_files():
		saved[name] = FileAccess.get_file_as_bytes(scratch.get_current_dir().path_join(name))
	return saved


func _unchanged(files: Dictionary, context: String) -> bool:
	return _check(store.sim == sim_before and store.phase == phase_before and _files() == files,
			context + " must preserve the live campaign and every checkpoint byte")


func _on_map() -> bool:
	return current_scene != null and current_scene.scene_file_path == HUB and current_scene.panorama.visible and not current_scene.book.visible


func _page(id: String) -> bool:
	await _click(current_scene.screen_point(id))
	var record: Control = current_scene.get_node("FieldRecords")
	return await _wait_for(func(): return record.is_visible_in_tree() and record.active_page == id, "the " + id + " page")


func _button(name: String) -> void:
	var control: Button = current_scene.get_node("FieldRecords").get_node("%" + name)
	if _check(control.is_visible_in_tree() and not control.disabled, name + " is available"):
		await _click(control.get_global_rect().get_center())


func _visible_text(panel: Control) -> String:
	var lines := PackedStringArray()
	for label: Label in panel.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			lines.append(label.text)
	for label: RichTextLabel in panel.find_children("*", "RichTextLabel", true, false):
		if label.is_visible_in_tree():
			lines.append(label.get_parsed_text())
	return "\n".join(lines).replace(" ", "").replace("　", "")


func _readings() -> Array:
	var values := []
	for id in ["Fund", "Hearth", "Water"]:
		var entry: Button = current_scene.panorama.get_node("Footer/" + id)
		var label: Label = entry.get_node("Reading")
		_check(label.is_visible_in_tree() and not entry.accessibility_name.is_empty(), "The map exposes its printed " + id + " reading")
		values.append(label.text.replace(" ", "").replace("　", ""))
	return values


func _check_meters(state: Dictionary) -> void:
	var layer: Control = current_scene.panorama.get_node("Footer")
	var values := {"Hearth/Ring": state.warmth, "Water/Ring": state.clarity, "Fund/Beads": state.tokens}
	for path: String in values:
		var gauge: Control = layer.get_node(path)
		_check(gauge.is_visible_in_tree() and gauge.value == values[path], "The visible " + path + " represents " + str(values[path]))


func _check_sample_layout(records: Control) -> void:
	var map: Control = current_scene.panorama
	var band := records.get_node("%SampleBand") as Control
	var prompt := band.get_global_rect()
	_check(band.is_visible_in_tree() and root.get_visible_rect().encloses(prompt), "The spring notice stays on screen")
	for id in ["fund", "hearth", "water"]:
		var gauge: Rect2 = map.item_rect(id)
		_check(gauge.has_area() and not prompt.intersects(gauge), "The spring notice leaves the " + id + " reading unobstructed")
	for id in ["Enter", "Archive"]:
		_check(not map.get_node("Footer/" + id).is_visible_in_tree(), "The sample withdraws the " + id + " navigation")


func _check_winter_layout() -> void:
	var map: Control = current_scene.panorama
	var screen := root.get_visible_rect()
	_check(map.sheet_rect().is_equal_approx(screen), "Winter paper fills the window at this aspect ratio")
	var hud: Rect2 = map.hud_rect()
	_check(hud.has_area() and screen.encloses(hud) and hud.get_center().y < screen.get_center().y, "The readings fit on the upper map edge")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	var controls: Array[Rect2] = []
	for id in ["enter", "archive", "fund", "hearth", "water"]:
		var button: Rect2 = map.item_rect(id)
		controls.append(button)
		_check(button.has_area() and screen.encloses(button), "The " + id + " action stays within the paper")
	_check(catalog.sites.size() == 7, "The winter map carries seven old sites")
	for site: Dictionary in catalog.sites:
		var center: Vector2 = current_scene.screen_point(site.id)
		_check(screen.has_point(center) and not controls.any(func(rect: Rect2) -> bool: return rect.has_point(center)),
				"The winter landmark remains reachable on the printed map: " + str(site.name))


func _inspect_specimen(records: Control) -> void:
	var specimen: TextureRect = records.get_node("%Specimen")
	if not _check(specimen.texture != null, "The printed specimen has an illustration"):
		return
	var asset := specimen.texture.resource_path.get_basename() + ".glb"
	var start := specimen.get_global_rect().get_center()
	_mouse_button(start, true)
	var drag := InputEventMouseMotion.new()
	drag.position = start + Vector2(38, 0)
	drag.global_position = drag.position
	drag.relative = drag.position - start
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	_mouse_button(drag.position, false)
	await process_frame
	var turned := false
	for node: Node3D in specimen.find_children("*", "Node3D", true, false):
		if node.scene_file_path == asset and absf(node.get_parent_node_3d().rotation.y) > 0.1:
			turned = true
	_check(turned and specimen.texture is ViewportTexture, "Dragging the illustration turns its three-dimensional original: " + asset)


func _touch_turn(start: Vector2, amount: float) -> void:
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.pressed = down
		touch.position = start if down else start + Vector2(amount, 0.0)
		root.push_input(touch, true)
		if down:
			var drag := InputEventScreenDrag.new()
			drag.index = 0
			drag.relative = Vector2(amount, 0.0)
			drag.position = start + drag.relative
			root.push_input(drag, true)
	await process_frame


func _check_delayed_art(loader: DelayedRecordPacks) -> void:
	var specimen := current_scene.get_node("FieldRecords/%Specimen") as TextureRect
	if not await _page("fund"):
		return
	var photo := specimen.texture
	_check(photo != null and loader.requests.is_empty(), "The record opens with its illustration before any model request")
	await _click(specimen.get_global_rect().get_center())
	if not _check(loader.requests.size() == 1 and loader.requests[0].key == "record_objects", "Inspecting the object requests its shared pack"):
		return
	loader.requests[0].finished.emit(false)
	_check(specimen.texture == photo, "A failed download leaves the illustrated record readable")
	await _touch_turn(specimen.get_global_rect().get_center(), 38.0)
	specimen.grab_focus()
	await _key(KEY_ENTER)
	if not _check(loader.requests.size() == 2 and specimen.texture == photo, "Touch retries once and the pending keyboard turn keeps the photograph"):
		return
	loader.requests[1].finished.emit(true)
	var models := specimen.find_children("*", "Node3D", true, false)
	var expected := photo.resource_path.get_basename() + ".glb"
	var touch_amount := 38.0 / specimen.get_global_transform().get_scale().x * .016
	var correct_angle := false
	for model: Node3D in models:
		if model.scene_file_path == expected:
			correct_angle = absf(model.get_parent_node_3d().rotation.y - touch_amount - PI / 5) < 0.001
	_check(specimen.texture is ViewportTexture and correct_angle, "The first touch drag and keyboard turn both reach the mounted model")
	await _key(KEY_ESCAPE)
	await _page("water")
	specimen.grab_focus()
	await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	await _page("water")
	var reopened := specimen.texture
	specimen.grab_focus()
	await _key(KEY_ENTER)
	if not _check(loader.requests.size() == 4, "Closing and reopening the same record starts independent view requests"):
		return
	loader.requests[2].finished.emit(true)
	_check(specimen.texture == reopened and not specimen.texture is ViewportTexture, "A previous request cannot replace the newly opened photograph")
	await _key(KEY_ENTER)
	_check(loader.requests.size() == 4, "An obsolete completion cannot restart or cancel the current request")
	loader.requests[3].finished.emit(true)
	_check(specimen.texture is ViewportTexture, "The current page can still reveal its own model")
	await _key(KEY_ESCAPE)
	await _page("hearth")
	await _click(specimen.get_global_rect().get_center())
	await _key(KEY_ESCAPE)
	if _check(loader.requests.size() == 5, "A final request is pending when the page closes"):
		loader.requests[4].finished.emit(true)
		_check(not specimen.texture is ViewportTexture and specimen.find_children("*", "SubViewport", true, false).is_empty(),
				"A hidden record does not create a model when its request finishes")


func _check_details(expected: Dictionary, photograph: bool) -> bool:
	var records: Control = current_scene.get_node("FieldRecords")
	var files := _files()
	for id: String in expected:
		if not await _page(id):
			return false
		_check(str(expected[id]) in _visible_text(records), id + " reads this chapter's value: " + str(expected[id]))
		current_scene.activate_item("enter")
		_check(not current_scene.arrival.busy and records.active_page == id, "An open record keeps the village behind it")
		if photograph:
			await _capture("record_" + id)
		await _inspect_specimen(records)
		if photograph and id == "water":
			await _capture("water_model")
		if id == "hearth":
			await _key(KEY_ESCAPE)
		else:
			await _button("BackMap")
		_check(_on_map() and not records.visible, "Return from " + id + " to the map")
		_unchanged(files, "Reading " + id)
	return true


func _start_sample() -> bool:
	if not await _page("archive"):
		return false
	await _button("SpringSample")
	var records: Control = current_scene.get_node("FieldRecords")
	return await _wait_for(func(): return records.visible and records.active_page == "sample" and records.sample_active,
			"the spring example")


func _sample_values(records: Control) -> Array:
	var state: Dictionary = records.sample_state
	return [state.tokens, state.nodes.bamboo, state.clarity, state.warmth]


func _exercise_sample(files: Dictionary, actual: Dictionary) -> bool:
	var records: Control = current_scene.get_node("FieldRecords")
	var real_readings := _readings()
	_check_meters(actual)
	preferences.reduced_motion = false
	if not await _start_sample():
		return false
	_check(_sample_values(records) == [6, 0, 20, 35], "The sample opens with six tokens, unplanted bamboo, cloudy water and warm lights")
	_check_meters(records.sample_state)
	_check_sample_layout(records)
	await _capture("spring_before")
	if not await _wait_for(func(): return records.sample_state.tokens == 4, "the sample to spend two tokens"):
		return false
	await _key(KEY_ESCAPE)
	if not _check(not records.sample_active and not records.visible and _on_map(), "Escape from a running sample returns to the real map"):
		return false
	_unchanged(files, "Cancelling the sample")
	_check(_readings() == real_readings, "Cancelling restores the printed readings on the real map")
	if not await _start_sample():
		return false
	var steps := {"start": [6, 0, 20, 35], "payment": [4, 0, 20, 35], "bamboo": [4, 1, 20, 35],
			"water": [4, 1, 45, 35], "hearth": [4, 1, 45, 45]}
	for step: String in steps:
		var expected: Array = steps[step]
		if not await _wait_for(func(): return _sample_values(records) == expected, "the spring example step " + str(expected)):
			return false
		_unchanged(files, "Spring example " + str(expected))
		_check_meters(records.sample_state)
		if not captures.is_empty() and step != "start":
			await create_timer(0.35).timeout
			await _capture("spring_" + step)
	if not await _wait_for(func(): return records.sample_finished, "the completed, read-only spring page"):
		return false
	_check_sample_layout(records)
	await _capture("spring_after")
	current_scene.activate_item("enter")
	current_scene.activate_item("fund")
	_check(not current_scene.arrival.busy and records.active_page == "sample", "The finished example waits for the reader")
	await _button("EndSample")
	_check(_on_map() and not records.visible and not records.sample_active, "End sample closes its paper")
	_check(root.gui_get_focus_owner() == get_first_node_in_group("village_journal_opener"), "Ending the sample restores focus to the map contents")
	_check(store.field_map_snapshot() == actual, "The real chapter returns after the sample")
	_check(_readings() == real_readings, "Finishing restores all three printed map readings")
	_check_meters(actual)
	preferences.reduced_motion = true
	return _unchanged(files, "Ending the sample")


func _exercise() -> void:
	change_scene_to_file(HUB)
	await scene_changed
	await _click(current_scene.screen_point("book"))
	if not await _wait_for(_on_map, "the panoramic map"):
		return
	var files := _files()
	_check_winter_layout()
	_check(files.size() == 1 and files.has("journal.json"), "Opening the book creates just its reading bookmark")
	_check(store.field_map_snapshot() == ChapterMap.initial_state(), "An empty slot reads the winter defaults")
	_check(_readings() == ["待立契", "待访", "20"], "The winter map shows the unopened fund, unvisited households and first water reading")
	var link := root.get_node("TaskLink")
	var native_packs = link._field_packs
	var delayed := DelayedRecordPacks.new()
	link._field_packs = delayed
	await _check_delayed_art(delayed)
	link._field_packs = native_packs
	if failed:
		return
	if not await _check_details({"fund": "待入账", "hearth": "待走访", "water": "20/100"}, true):
		return
	await _capture("field_map")
	if not await _page("archive"):
		return
	await _capture("field_contents")
	await _key(KEY_ESCAPE)
	_unchanged(files, "Opening and cancelling the map contents")

	# Model a returning user with a chapter on disk but no chapter loaded into GameStore.sim.
	var actual := ChapterMap.spring_preview()
	actual.merge({"tokens": 8, "clarity": 61, "warmth": 27}, true)
	var checkpoint := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	checkpoint.store_string(JSON.stringify({"version": 1, "map": actual}, "\t") + "\n   \n")
	checkpoint.close()
	files = _files()
	change_scene_to_file(HUB)
	await scene_changed
	await _click(current_scene.screen_point("book"))
	if not await _wait_for(_on_map, "the map of the returning chapter"):
		return
	_check(store.field_map_snapshot() == actual, "The map can read a saved chapter before its tasks run")
	if not await _check_details({"fund": "8枚", "hearth": "27/100", "water": "61/100"}, false):
		return
	if not await _exercise_sample(files, actual):
		return
	if not await _check_details({"fund": "8枚", "hearth": "27/100", "water": "61/100"}, false):
		return
	var photo: int = current_scene.arrival.get_instance_id()
	await _click(current_scene.screen_point("enter"))
	if not await _wait_for(func(): return current_scene != null and current_scene.scene_file_path == VILLAGE and not is_instance_id_valid(photo), "the first act's old hall"):
		return
	var rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == "library" and not rig.walking, "The field records preserve the first act entry")
	await _capture("first_act")
	await _click(current_scene.top_actions.map_button.get_global_rect().get_center())
	if not await _wait_for(_on_map, "the full map after a visit"):
		return
	_check(visits.is_visited("library"), "A real visit leaves its own bookmark")
	files["journal.json"] = FileAccess.get_file_as_bytes(visits.save_path)
	_unchanged(files, "Visiting the old hall")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--captures-dir")
	if index >= 0:
		if not _check(index + 1 < args.size() and DisplayServer.get_name() != "headless", "--captures-dir requires a directory and a graphical display"):
			quit(1)
			return
		captures = args[index + 1]
		if not _check(DirAccess.make_dir_recursive_absolute(captures) == OK, "Create capture directory"):
			quit(1)
			return
	_bind_private_slot()
	await _exercise()
	unload_current_scene()
	for frame in 6:
		await physics_frame
	if not failed:
		print("PASS: real chapter records, contents, isolated spring playback and playable first act")
	quit(1 if failed else 0)
