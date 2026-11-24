extends SceneTree
## The same input path is used for regression, portrait touch checks and the recorded tour.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const Rules = preload("res://src/sim/chapter_map.gd")
const SLIDERS := {"Funds": "tokens", "Warmth": "warmth", "Clarity": "clarity"}

var scratch: DirAccess
var store
var visits
var preferences
var hub
var panel: Control
var art: Control
var captures := ""
var filming := false
var touch := false
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok


func _wait_for(predicate: Callable, description: String) -> bool:
	# Offline movie encoding can take much longer than a rendered frame. Keep
	# the timeout in game time so the same animation has the same budget.
	var elapsed := 0.0
	while not predicate.call() and elapsed < 15.0:
		await process_frame
		elapsed += root.get_process_delta_time()
	return _check(predicate.call(), "Timed out waiting for " + description)


func _hold(seconds: float) -> void:
	if filming:
		await create_timer(seconds).timeout


func _capture(name: String) -> void:
	if not captures.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(captures.path_join(name + ".png")) == OK, "Capture " + name)


func _bind_private_slot() -> void:
	scratch = DirAccess.create_temp("qingshan-map-developer")
	var dir := scratch.get_current_dir()
	store = root.get_node("GameStore")
	visits = root.get_node("OldVisit")
	preferences = root.get_node("EntryPreferences")
	store.map_save_path = dir.path_join("chapter.json")
	store.save_path = dir.path_join("campaign.json")
	store.meta_path = dir.path_join("meta.json")
	visits.save_path = dir.path_join("journal.json")
	preferences.save_path = dir.path_join("settings.json")
	preferences.set_reduced_motion(not filming)
	store.save_game()
	var chapter := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	chapter.store_string(JSON.stringify({"version": 1, "map": Rules.initial_state()}, "\t") + "\n \n")
	chapter.close()


func _files() -> Dictionary:
	var result := {}
	for file in scratch.get_files():
		result[file] = FileAccess.get_file_as_bytes(scratch.get_current_dir().path_join(file))
	return result


func _press(at: Vector2, down: bool) -> void:
	if touch:
		# Native sliders receive the mouse emulation produced by the OS input path.
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _drag(from: Vector2, to: Vector2) -> void:
	if touch:
		var transform := root.get_final_transform()
		var event := InputEventScreenDrag.new()
		event.position = transform * to
		event.relative = event.position - transform * from
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		var event := InputEventMouseMotion.new()
		event.position = to
		event.global_position = to
		event.relative = to - from
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)


func _click(point: Vector2) -> void:
	if not _check(root.get_visible_rect().has_point(point), "Clickable target is outside the screen: " + str(point)):
		return
	_press(point, true)
	await process_frame
	_press(point, false)
	await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func _fully_open_map() -> bool:
	return current_scene != null and current_scene.scene_file_path == HUB and current_scene.panorama.visible and not current_scene.book.visible


func _read_illustration() -> Array:
	return [art.tokens, art.warmth, art.clarity]


func _drawn_layers() -> Dictionary:
	return {"Funds": art.building_mix, "Warmth": art.motion.visible_people, "Clarity": art.water_mix}


func _map_pixels() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	# Exclude the controls themselves. Changes to slider labels and gauges
	# must not satisfy the visual check for a changing village landscape.
	var viewport := root.get_visible_rect()
	var scale := Vector2(frame.get_size()) / viewport.size
	var panel_area: Rect2 = panel.get_node("Panel").get_global_rect()
	var bounds := Rect2i(Vector2i.ZERO, frame.get_size())
	for area: Rect2 in [panel_area, hub.panorama.hud_rect(), hub.panorama.item_rect("enter"), hub.panorama.item_rect("archive")]:
		var padded := area.grow(16)
		var mask := Rect2i(Rect2((padded.position - viewport.position) * scale, padded.size * scale)).intersection(bounds)
		if mask.has_area():
			frame.fill_rect(mask, Color.BLACK)
	frame.resize(320, maxi(1, roundi(320.0 * frame.get_height() / frame.get_width())), Image.INTERPOLATE_BILINEAR)
	frame.convert(Image.FORMAT_RGB8)
	return frame


func _changed_pixels(before: Image, after: Image) -> int:
	var left := before.get_data()
	var right := after.get_data()
	var count := 0
	for i in range(0, left.size(), 3):
		if absi(left[i] - right[i]) + absi(left[i + 1] - right[i + 1]) + absi(left[i + 2] - right[i + 2]) > 15:
			count += 1
	return count


func _exercise() -> void:
	var actual: Dictionary = store.field_map_snapshot()
	var original_sim: Dictionary = store.sim.duplicate(true)
	var original_phase: int = store.phase
	change_scene_to_file(HUB)
	await scene_changed
	hub = current_scene
	panel = hub.developer_panel
	art = hub.panorama.get_node("%FieldIllustration")
	await _hold(1.1)
	await _click(hub.screen_point("book"))
	if not await _wait_for(_fully_open_map, "the open field map"):
		return
	await _hold(1.8)
	await _capture("village_hub")
	var original_files := _files()
	var original_art := _read_illustration()
	var camera: Rect2 = hub.panorama.sheet_rect()
	await _click(hub.screen_point("archive"))
	var records: Control = hub.get_node("FieldRecords")
	if not _check(records.visible and records.active_page == "archive", "The map contents opens before the developer controls"):
		return
	await _hold(1.4)
	await _click(records.get_node("%MenuDeveloper").get_global_rect().get_center())
	if not await _wait_for(func(): return panel.is_visible_in_tree(), "developer mode from the contents"):
		return
	var expected := {"tokens": actual.tokens, "warmth": maxi(0, actual.warmth), "clarity": actual.clarity}
	_check(_read_illustration() == [expected.tokens, expected.warmth, expected.clarity], "The unvisited village begins at zero warmth in preview")
	await _hold(1.3)
	await _capture("field_developer_initial")
	var previous_frame: Image = await _map_pixels()
	var previous_layers := _drawn_layers()
	var route := [["Funds", 100], ["Warmth", 100], ["Clarity", 100]]
	if filming:
		route = [["Funds", 33], ["Warmth", 35], ["Clarity", 65], ["Funds", 43], ["Warmth", 76], ["Clarity", 80]]
	for move: Array in route:
		var id: String = move[0]
		var target: int = move[1]
		var slider: HSlider = panel.get_node("%" + id)
		var rect := slider.get_global_rect()
		if not _check(slider.is_visible_in_tree() and root.get_visible_rect().encloses(rect), "The complete " + id + " slider stays within the screen"):
			return
		var thumb_width := float(slider.get_theme_icon("grabber").get_width())
		var track := Vector2(thumb_width * 0.5, slider.size.x - thumb_width * 0.5)
		var start := slider.get_global_transform_with_canvas() * Vector2(lerpf(track.x, track.y, slider.ratio), slider.size.y * .5)
		var ratio := inverse_lerp(slider.min_value, slider.max_value, target)
		var finish := slider.get_global_transform_with_canvas() * Vector2(lerpf(track.x, track.y, ratio), slider.size.y * .5)
		_press(start, true)
		var previous := start
		var frames := 28 if filming else 6
		for frame in frames:
			var point := start.lerp(finish, smoothstep(0, 1, float(frame + 1) / frames))
			_drag(previous, point)
			previous = point
			await process_frame
		_press(finish, false)
		await process_frame
		# A thumb rounded to device pixels can land one step to either side.
		for step in 3:
			if int(slider.value) == target:
				break
			slider.grab_focus()
			await _key(KEY_RIGHT if slider.value < target else KEY_LEFT)
		if filming:
			var leave := InputEventMouseMotion.new()
			leave.position = Vector2.ONE * 3.0
			leave.global_position = leave.position
			root.push_input(leave, true)
		expected[SLIDERS[id]] = target
		for field: String in expected:
			_check(panel.preview_state[field] == expected[field], "Moving " + id + " preserves the independent " + field + " value")
		_check(_read_illustration() == [expected.tokens, expected.warmth, expected.clarity], "The illustrated village follows " + id)
		_check(hub.panorama.sheet_rect().is_equal_approx(camera), "The village holds the same map framing while editing " + id)
		_check(_files() == original_files and store.sim == original_sim and store.phase == original_phase, "Previewing " + id + " preserves the original files and campaign")
		await _hold(1.55)
		var layers := _drawn_layers()
		for feature: String in layers:
			if feature != id or not filming:
				_check((layers[feature] != previous_layers[feature]) == (id == feature), id + " must change only its own illustrated layer: " + feature)
		previous_layers = layers
		if previous_frame != null:
			var frame: Image = await _map_pixels()
			var changed := _changed_pixels(previous_frame, frame)
			print(id, " changed ", changed, " sampled landscape pixels outside the UI")
			if not filming:
				_check(changed >= 8, "The village landscape visibly responds to " + id)
			previous_frame = frame
		if filming:
			await _capture("field_developer_%s_%d" % [id.to_snake_case(), target])
		else:
			await _capture("field_developer_" + id.to_snake_case())
	if not filming:
		var clarity: HSlider = panel.get_node("%Clarity")
		clarity.grab_focus()
		await _key(KEY_LEFT)
		_check(panel.preview_state.clarity == int(clarity.max_value - clarity.step), "Keyboard arrows adjust the focused slider")
		_check(panel.preview_state.tokens == expected.tokens and panel.preview_state.warmth == expected.warmth, "Keyboard edits preserve the other two fields")
	await _click(panel.get_node("%ExitDeveloper").get_global_rect().get_center())
	if not await _wait_for(func(): return not panel.visible, "the return to the real map"):
		return
	_check(_read_illustration() == original_art and store.field_map_snapshot() == actual and _files() == original_files,
			"Leaving preview restores the actual village, its unrecorded household status and all checkpoint bytes")
	await _hold(1.6)
	if not filming:
		await _key(KEY_F3)
		_check(panel.visible and panel.preview_state.clarity == actual.clarity, "F3 reopens the original reading")
		await _key(KEY_ESCAPE)
		_check(not panel.visible and _read_illustration() == original_art, "Escape discards the second preview")
		await _click(hub.screen_point("archive"))
		await _click(records.get_node("%SpringSample").get_global_rect().get_center())
		await _key(KEY_F3)
		_check(not panel.visible and records.sample_active and records.active_page == "sample", "F3 cannot supersede the spring ledger")
		await _key(KEY_ESCAPE)
		_check(_read_illustration() == original_art and _files() == original_files, "Closing the example restores the same real map and files")
	var arrival: Control = hub.get_node("Arrival")
	var photo: int = arrival.get_instance_id()
	await _click(hub.screen_point("library"))
	if not filming:
		await _key(KEY_F3)
		_check(not is_instance_valid(panel) or not panel.visible, "The entry photograph blocks developer mode")
	if not await _wait_for(func(): return current_scene != null and current_scene.scene_file_path == VILLAGE and not is_instance_id_valid(photo), "the first act old hall"):
		return
	var rig = current_scene.get_node("CameraRig")
	_check(rig.sites[rig.site_index].id == "library", "The illustrated hall leads to its real first act scene")
	await _hold(2.3)
	await _capture("field_developer_arrival")
	original_files["journal.json"] = FileAccess.get_file_as_bytes(visits.save_path)
	_check(_files() == original_files and store.sim == original_sim and store.phase == original_phase, "Entering the village only updates its visit journal")


func _returning_chapter() -> void:
	var chapter := Rules.spring_preview()
	chapter.merge({"tokens": 137, "warmth": 63, "clarity": 87}, true)
	store.map_save_path = scratch.get_current_dir().path_join("returning.json")
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": chapter}, "\t") + "\n  \n")
	file.close()
	var original_files := _files()
	var original_sim: Dictionary = store.sim.duplicate(true)
	change_scene_to_file(HUB)
	await scene_changed
	hub = current_scene
	panel = hub.developer_panel
	art = hub.panorama.get_node("%FieldIllustration")
	await _click(hub.screen_point("index"))
	if not await _wait_for(_fully_open_map, "the saved chapter's survey"):
		return
	await _key(KEY_F3)
	var funds: HSlider = panel.get_node("%Funds")
	_check(panel.visible and funds.value == 137 and _read_illustration() == [137, 63, 87], "Developer mode reads an existing chapter even above 100 tokens")
	funds.grab_focus()
	await _key(KEY_LEFT)
	_check(panel.preview_state.tokens == 136, "A committed balance can be explored one token at a time")
	await _click(panel.get_node("%ResetPreview").get_global_rect().get_center())
	_check(panel.visible and _read_illustration() == [137, 63, 87], "Reset restores the three original values within the panel")
	await _key(KEY_F3)
	_check(not panel.visible and store.field_map_snapshot() == chapter and _files() == original_files and store.sim == original_sim,
			"Closing with F3 restores the saved chapter and preserves all original bytes")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	filming = "--film" in args
	touch = "--touch" in args
	var output := args.find("--captures-dir")
	if output >= 0:
		if not _check(output + 1 < args.size() and DisplayServer.get_name() != "headless", "Capturing requires a directory and a real renderer"):
			quit(1)
			return
		captures = args[output + 1]
		DirAccess.make_dir_recursive_absolute(captures)
	_bind_private_slot()
	await _exercise()
	if not failed and not filming:
		await _returning_chapter()
	unload_current_scene()
	for frame in 6:
		await physics_frame
	if not failed:
		print("PASS: independent developer sliders, saved state restoration, and first act entry")
	quit(1 if failed else 0)
