extends SceneTree
## Exercise the atlas camera through the same buttons and pointer streams as a player.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const Rules = preload("res://src/sim/chapter_map.gd")
const SITES := ["library", "school", "market", "visitor", "nature", "hall", "lake"]

var scratch: DirAccess
var store
var visits
var hub
var map
var chosen: Array[String] = []
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		failed = true
	return ok


func _wait_for(condition: Callable, message: String) -> bool:
	var deadline := Time.get_ticks_msec() + 12000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(condition.call(), message)


func _private_saves() -> void:
	scratch = DirAccess.create_temp("qingshan-survey-zoom")
	var dir := scratch.get_current_dir()
	store = root.get_node("GameStore")
	visits = root.get_node("OldVisit")
	var preferences = root.get_node("EntryPreferences")
	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	visits.save_path = dir.path_join("visits.json")
	preferences.save_path = dir.path_join("preferences.json")
	preferences.set_reduced_motion(true)
	store.save_game()
	_write_chapter(15)


func _write_chapter(warmth: int) -> void:
	var chapter := Rules.spring_preview()
	chapter.merge({"tokens": 33, "clarity": 65, "warmth": warmth}, true)
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": chapter}, "\t") + "\n")


func _files() -> Dictionary:
	var bytes := {}
	for file in scratch.get_files():
		bytes[file] = FileAccess.get_file_as_bytes(scratch.get_current_dir().path_join(file))
	return bytes


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.global_position = at
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT and down else 0
	root.push_input(event, true)


func _click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	_mouse(at, MOUSE_BUTTON_LEFT, true)
	await process_frame
	_mouse(at, MOUSE_BUTTON_LEFT, false)
	await process_frame


func _wheel(at: Vector2, button: MouseButton) -> void:
	_mouse(at, button, true)
	_mouse(at, button, false)
	await process_frame


func _drag(start: Vector2, finish: Vector2) -> void:
	_mouse(start, MOUSE_BUTTON_LEFT, true)
	var previous := start
	for i in range(1, 5):
		var event := InputEventMouseMotion.new()
		event.position = start.lerp(finish, i / 4.0)
		event.global_position = event.position
		event.relative = event.position - previous
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		previous = event.position
		root.push_input(event, true)
		await process_frame
	_mouse(finish, MOUSE_BUTTON_LEFT, false)
	await process_frame


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func _touch(index: int, at: Vector2, down: bool) -> void:
	# Send native window coordinates through Input so the engine also delivers
	# its emulated mouse stream. A pinch must never turn into a second click.
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _finger_move(index: int, start: Vector2, finish: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * finish
	event.relative = event.position - root.get_final_transform() * start
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _site_centers() -> Dictionary:
	var result := {}
	for id: String in SITES:
		result[id] = hub.screen_point(id)
	return result


func _whole_village(original: Dictionary, chart: Rect2) -> bool:
	if not _check(is_equal_approx(map.map_zoom, 1.0) and chart.is_equal_approx(map.chart_rect()), "Fit the entire village inside its original frame"):
		return false
	for id: String in SITES:
		var point: Vector2 = hub.screen_point(id)
		_check(chart.has_point(point) and point.distance_to(original[id]) <= 2.0, "Restore the original position of " + id)
	return not failed


func _controls(original: Dictionary, chart: Rect2) -> void:
	for button: String in ["ZoomIn", "ZoomOut", "ZoomReset"]:
		var control: Button = map.get_node("ZoomBar").get_node("%" + button)
		if not _check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()), button + " stays on the page"):
			return
	var bigger: Button = map.get_node("ZoomBar").get_node("%ZoomIn")
	var smaller: Button = map.get_node("ZoomBar").get_node("%ZoomOut")
	await _click(bigger.get_global_rect().get_center())
	var enlarged: float = map.map_zoom
	_check(enlarged > 1.0, "The + button enlarges the drawing")
	await _click(smaller.get_global_rect().get_center())
	_check(map.map_zoom < enlarged, "The minus button reduces the drawing")
	await _key(KEY_PLUS)
	_check(map.map_zoom > 1.0, "Keyboard + enlarges the drawing")
	enlarged = map.map_zoom
	await _key(KEY_MINUS)
	_check(map.map_zoom < enlarged, "Keyboard - reduces the drawing")
	for i in 16:
		await _key(KEY_PLUS)
	_check(is_equal_approx(map.map_zoom, 4.0), "Repeated enlargement stops at 4×")
	await _key(KEY_0)
	_whole_village(original, chart)
	await _key(KEY_MINUS)
	_check(is_equal_approx(map.map_zoom, 1.0), "The entire village is the minimum zoom")


func _anchored_drag(original: Dictionary, chart: Rect2) -> void:
	var start: Vector2 = original.library
	var neighbor: Vector2 = original.visitor
	await _wheel(start, MOUSE_BUTTON_WHEEL_UP)
	var enlarged: float = map.map_zoom
	var after: Vector2 = hub.screen_point("library")
	var relative: Vector2 = hub.screen_point("visitor") - after
	_check(enlarged > 1 and after.distance_to(start) < 3.0, "The landmark under the wheel stays under the pointer")
	_check(relative.distance_to((neighbor - start) * enlarged) < 3.0, "Neighboring landmarks move with the enlarged drawing")
	await _wheel(start, MOUSE_BUTTON_WHEEL_DOWN)
	_check(map.map_zoom < enlarged, "Wheel down reduces the drawing at the pointer")
	await _wheel(start, MOUSE_BUTTON_WHEEL_UP)
	await _wheel(start, MOUSE_BUTTON_WHEEL_UP)
	var delta := Vector2(chart.size.x * .055, -chart.size.y * .055)
	var before: Vector2 = hub.screen_point("library")
	await _drag(before, before + delta)
	var shift: Vector2 = hub.screen_point("library") - before
	_check(shift.dot(delta.normalized()) > delta.length() * .65 and chart.is_equal_approx(map.chart_rect()), "Dragging a landmark moves the drawing inside a stationary frame")
	_check(chosen.is_empty() and not hub.arrival.busy, "Releasing a drag started on a landmark cannot select it")
	await _click(map.get_node("ZoomBar").get_node("%ZoomReset").get_global_rect().get_center())
	_whole_village(original, chart)


func _pinch(original: Dictionary, chart: Rect2) -> void:
	# One stationary finger starts directly on a live landmark and releases last.
	# Treating it as an independent tap would open the village on either release.
	var fixed: Vector2 = original.library
	var gap := Vector2(minf(chart.size.x * .07, chart.size.y * .15), 0)
	await _touch(0, fixed, true)
	await _touch(1, fixed + gap, true)
	await _finger_move(1, fixed + gap, fixed + gap * 1.45)
	await _finger_move(1, fixed + gap * 1.45, fixed + gap * 2.0)
	var wider: float = map.map_zoom
	_check(wider > 1.35, "Spreading two fingers magnifies the map")
	await _finger_move(1, fixed + gap * 2.0, fixed + gap * 1.6)
	_check(map.map_zoom < wider and map.map_zoom > 1.0, "Bringing the fingers together reduces magnification")
	await _touch(1, fixed + gap * 1.6, false)
	await _touch(0, fixed, false)
	_check(chosen.is_empty() and not hub.arrival.busy and visits.visited.is_empty(), "Both fingers release without opening a landmark")
	await _key(KEY_0)
	_whole_village(original, chart)


func _house_frame() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _compare_houses(cold: Image, preview: Image, warm: Image, panel_rect: Rect2) -> void:
	# Sample the occupied area of each historic courtyard. Do not count the
	# changing gauge, the developer panel, or a hand-picked pigment formula.
	var art = map.get_node("%FieldIllustration")
	var xy := Vector2(cold.get_size()) / root.get_visible_rect().size
	var bounds := Rect2i(Vector2i.ZERO, cold.get_size())
	var responsive := 0
	var matching := 0
	var houses := 0
	for home: Dictionary in art.atlas.houses:
		if not home.early:
			continue
		var ground: Vector2 = art.world_point(home.point)
		var size: Vector2 = Vector2(home.width, 17) * art.unit_scale()
		var local := Rect2(ground - size * Vector2(.5, 1), size)
		var area: Rect2 = art.get_global_transform_with_canvas() * local
		if panel_rect.intersects(area) or not map.chart_rect().encloses(area):
			continue
		var pixels := Rect2i(Rect2(area.position * xy, area.size * xy)).intersection(bounds)
		if pixels.get_area() < 4:
			continue
		houses += 1
		var differs := 0
		var reproduced := 0
		for x in range(pixels.position.x, pixels.end.x):
			for y in range(pixels.position.y, pixels.end.y):
				if warm.get_pixel(x, y).is_equal_approx(cold.get_pixel(x, y)):
					continue
				differs += 1
				if warm.get_pixel(x, y).is_equal_approx(preview.get_pixel(x, y)):
					reproduced += 1
		if differs >= maxi(2, ceili(pixels.get_area() * .12)):
			responsive += 1
			if reproduced >= differs * .85:
				matching += 1
	print("Historic courtyards sampled: ", houses, ", responding to warmth: ", responsive, ", reproduced in preview: ", matching)
	_check(houses > 0 and responsive >= maxi(3, ceili(houses * .18)), "A warmth-only change visibly reaches multiple historic houses")
	_check(responsive > 0 and matching >= responsive * .85, "Matching official and developer readings render matching historic houses")


func _developer(original_files: Dictionary) -> void:
	var base: Dictionary = store.field_map_snapshot()
	var cold := await _house_frame()
	await _key(KEY_F3)
	var panel: Control = hub.developer_panel
	if not _check(panel.visible, "F3 opens the map developer controls"):
		return
	var panel_rect := panel.get_node("Panel").get_global_rect() as Rect2
	var point := Vector2.ZERO
	for id: String in SITES:
		if not panel_rect.grow(10).has_point(hub.screen_point(id)):
			point = hub.screen_point(id)
			break
	if not _check(point != Vector2.ZERO, "A landmark remains available for surveying beside the developer panel"):
		return
	await _wheel(point, MOUSE_BUTTON_WHEEL_UP)
	_check(map.map_zoom > 1.0, "The developer can enlarge the map beside the panel")
	var zoom: float = map.map_zoom
	var slider: HSlider = panel.get_node("%Warmth")
	slider.grab_focus()
	await _key(KEY_END)
	_check(panel.preview_state.warmth == 100 and panel.preview_state.tokens == base.tokens and panel.preview_state.clarity == base.clarity, "The warmth slider holds the survey's actual funds and water fixed")
	_check(is_equal_approx(map.map_zoom, zoom) and not hub.arrival.busy, "Changing a reading preserves magnification and stays on the survey")
	await _click(point)
	_check(panel.visible and not hub.arrival.busy and current_scene == hub, "Selecting the magnified landmark in preview stays on the map")
	await _key(KEY_0)
	_check(is_equal_approx(map.map_zoom, 1.0), "The developer can fit the village back on the page")
	var preview := await _house_frame()
	await _key(KEY_F3)
	_check(not panel.visible and store.field_map_snapshot() == base and _files() == original_files, "Map gestures and developer readings preserve the original save bytes")
	if cold != null:
		_write_chapter(100)
		store.begin_chapter_map()
		var warm := await _house_frame()
		_compare_houses(cold, preview, warm, panel_rect)


func _enter_after_pan(id: String) -> void:
	var chart: Rect2 = map.chart_rect()
	var initial: Rect2 = map.item_rect(id)
	var start := initial.get_center()
	await _wheel(start, MOUSE_BUTTON_WHEEL_UP)
	await _wheel(start, MOUSE_BUTTON_WHEEL_UP)
	var delta := Vector2(chart.size.x * .095, -chart.size.y * .085)
	await _drag(start, start + delta)
	var hit: Rect2 = map.item_rect(id)
	var at := hit.get_center()
	if not _check(chart.has_point(at) and not initial.has_point(at) and not hub.arrival.busy, "The enlarged and panned landmark moves: " + id):
		return
	var photo: int = hub.arrival.get_instance_id()
	if "--touch-entry" in OS.get_cmdline_user_args():
		await _touch(0, at, true)
		await _touch(0, at, false)
	else:
		await _click(at)
	if not _check(chosen == [id], "The moved landmark produces exactly one selection for " + id):
		return
	if not await _wait_for(func(): return current_scene != null and current_scene.scene_file_path == VILLAGE and not is_instance_id_valid(photo), "Clicking the moved landmark enters the first act at " + id):
		return
	var camera = current_scene.get_node("CameraRig")
	_check(camera.sites[camera.site_index].id == id and visits.last_site == id, "The first-act camera shows " + id)


func _map_ready() -> bool:
	return current_scene != null and current_scene.scene_file_path == HUB and current_scene.panorama.visible and not current_scene.book.visible


func _all_landmarks() -> void:
	for id: String in SITES:
		chosen.clear()
		await _enter_after_pan(id)
		if failed or id == SITES.back():
			return
		var back := get_first_node_in_group("village_hub_return") as Button
		if not _check(back != null and back.is_visible_in_tree(), "The village has a return route"):
			return
		await _click(back.get_global_rect().get_center())
		if not await _wait_for(_map_ready, "The return route reopens the full field map"):
			return
		hub = current_scene
		map = hub.panorama
		map.chosen.connect(func(site: String): chosen.append(site))
		await physics_frame
		await process_frame


func _run() -> void:
	_private_saves()
	change_scene_to_file(HUB)
	await scene_changed
	hub = current_scene
	map = hub.panorama
	if not _check(map.has_signal("chosen"), "The live panorama and its landmark controls load"):
		quit(1)
		return
	map.chosen.connect(func(id: String): chosen.append(id))
	await _click(hub.screen_point("book"))
	if await _wait_for(_map_ready, "The cover opens onto the field survey"):
		# The visible atlas has received both its first layout and its physics update.
		await physics_frame
		await process_frame
		var chart: Rect2 = map.chart_rect()
		var original := _site_centers()
		var original_files := _files()
		await _controls(original, chart)
		if not failed:
			await _anchored_drag(original, chart)
		if not failed:
			await _pinch(original, chart)
		if not failed:
			await _developer(original_files)
		if not failed:
			await _all_landmarks()
	unload_current_scene()
	for frame in 5:
		await physics_frame
	if not failed:
		print("PASS: survey zoom, anchored gestures, house warmth, and landmark arrival")
	quit(1 if failed else 0)
