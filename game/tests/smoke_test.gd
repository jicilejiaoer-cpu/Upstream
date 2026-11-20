extends SceneTree
## Exercise the real game scene, survey locations, picking and navigation.

var failures: Array[String] = []
const ContentCatalog = preload("res://src/content/content_catalog.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("Main scene could not be loaded")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	var store = root.get_node("GameStore")
	var ui = main.get_node("UI/UIRoot")
	var rig = main.get_node("Valley/CameraRig")
	_check(store.content.errors.is_empty(), "Household content passes startup validation")
	_check(store.content.households.size() == 8, "Eight households are loaded")
	_check(main.get_node("Valley/Houses").get_child_count() == 8, "Each household has a world entry")
	var invalid_records: Array = store.content.households.values().duplicate(true)
	invalid_records[0].erase("keepsake")
	invalid_records[1]["id"] = "h01"
	invalid_records[2]["draft"] = "true"
	var validation_errors := ContentCatalog.validate_households(invalid_records)
	_check("households[0].keepsake: expected non-empty text" in validation_errors, "Missing keepsake identifies the content row")
	_check("households[1].id: duplicate h01" in validation_errors, "Duplicate household IDs are rejected")
	_check("households[2].draft: expected a boolean" in validation_errors, "Draft markers are validated")
	_check(store.phase == store.Phase.TITLE, "Initial phase is TITLE")
	_check(ui.title_screen.visible, "Title screen is visible")
	_check(ui.enter_button.text == "走进山谷", "Chinese content is loaded from JSON")
	var valley = main.get_node("Valley")
	for landmark in ["school","market","library","visitor","nature","hall"]:
		_check(valley.get_node("Civic").find_child("Landmark_"+landmark+"_*",true,false) != null, "Imported " + landmark)
	_check(valley.has_node("Civic/Reservoir_Longwu") and valley.has_node("Civic/Roads_stream"), "Reservoir and streams use survey meshes")
	var water: ShaderMaterial = valley.get_node("Civic/Reservoir_Longwu").mesh.surface_get_material(0)
	_check(water.get_shader_parameter("reflect_shore") and water.get_shader_parameter("shore") != null, "Reservoir uses the local shoreline capture")
	var facade: MeshInstance3D = valley.get_node("Civic/Landmark_library_libMiddle")
	_check(facade.mesh.surface_get_material(0).albedo_texture != null, "Library retains its calibrated facade")
	_check(valley.get_node("Landscape/Groves").get_child_count() > 0, "Tree instances are tiled")
	_check(not rig.orbit_enabled, "Title camera is fixed")
	await _capture_if_requested("title")

	ui.enter_button.pressed.emit()
	await process_frame
	_check(store.phase == store.Phase.LOOK, "Enter button opens preview")
	_check(ui.preview_screen.visible and not ui.title_screen.visible, "Preview UI replaces title")
	_check(rig.orbit_enabled, "Preview camera accepts input")
	await _capture_if_requested("valley")
	var guide = ui.guide
	guide.get_node("Actions/Map").pressed.emit()
	_check(rig.modal_open and guide.map.locations.size() == 10, "Map opens with nine survey stops and the household cluster")
	await _capture_if_requested("map")
	guide.map.site_chosen.emit(4)
	_check(not rig.modal_open and rig.sites[rig.site_index].id == "library", "Map pin selects the library")
	guide.get_node("Actions/Walk").pressed.emit()
	_check(rig.walking and rig.fieldworker.visible and rig.gait.has_animation("walk"), "First-person fieldworker and walking cycle are available")
	var before: Vector3 = rig.position
	Input.action_press("walk_forward")
	for i in 4:
		await physics_frame
	Input.action_release("walk_forward")
	_check(rig.position.distance_to(before) > .01, "Walking moves along the ground")
	await _capture_if_requested("library")
	guide.get_node("Actions/Photo").pressed.emit()
	_check(rig.modal_open and guide.photo_image.texture != null, "Reference photo opens")
	var first_image: Texture2D = guide.photo_image.texture
	guide.photo.get_node("Credit/Next").pressed.emit()
	_check(guide.photo_image.texture != first_image, "Photo carousel changes the field reference")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	main._unhandled_key_input(cancel)
	_check(not rig.modal_open and store.phase == store.Phase.LOOK, "Escape closes the guide before leaving the valley")
	for i in rig.sites.size():
		rig.show_site(i)
		var feet := Vector2(rig.position.x,rig.position.z)
		_check(rig.surface.walkable(feet), "Survey stop has a walkable spawn: "+str(rig.sites[i].id))
		_check(absf(rig.position.y-rig.surface.floor_height(feet)-1.66) < .015, "Eye follows ground or deck")
	_check(not rig.surface.walkable(Vector2(1386.,-437.)), "Open reservoir is impassable")
	_check(not rig.surface.walkable(Vector2(130.47,11.0)), "Library walls block first-person movement")
	await _capture_if_requested("reservoir")
	for i in 4:
		guide.get_node("Actions/Mood").pressed.emit()
		_check(valley.mood == (i+1)%4, "Cycle the four lighting conditions")
	guide.get_node("Actions/Families").pressed.emit()
	if rig._flight and rig._flight.is_running():
		await rig._flight.finished
	_check(not rig.walking, "Household overview restores orbit mode")
	await physics_frame
	await _capture_if_requested("families")
	for id in store.content.households:
		var house = main.get_node("Valley/Houses/" + id)
		var shape: CollisionShape3D = house.get_node("CollisionShape3D")
		var screen: Vector2 = rig.camera.unproject_position(shape.global_position)
		_check(root.get_visible_rect().has_point(screen), "Household lies inside the overview: " + id)
		await _click_at(screen)
		_check(store.phase == store.Phase.DIALOG and store.focus == id, "House input opens " + id)
		_check(ui.household_panel.visible and not rig.orbit_enabled, "Reading locks camera input")
		_check(ui.household_panel.get_node("Paper/Content/Body/Person/Keepsake").text == store.content.households[id]["keepsake"], "Keepsake matches selected household " + id)
		if id == "h02":
			await _capture_if_requested("household")
		ui.household_panel.close_button.pressed.emit()
		await process_frame
		_check(store.phase == store.Phase.LOOK and store.focus.is_empty(), "Close restores valley and clears focus")
	store.inspect_household("missing")
	_check(store.phase == store.Phase.LOOK, "Unknown household cannot open a panel")
	var first_house = main.get_node("Valley/Houses/h01")
	var drag := InputEventMouseButton.new()
	drag.button_index = MOUSE_BUTTON_LEFT
	drag.position = Vector2(400, 300)
	drag.pressed = true
	first_house.input_event.emit(rig.camera, drag, Vector3.ZERO, Vector3.UP, 0)
	drag.position = Vector2(450, 300)
	drag.pressed = false
	first_house.input_event.emit(rig.camera, drag, Vector3.ZERO, Vector3.UP, 0)
	_check(store.phase == store.Phase.LOOK, "Dragging over a house does not open its panel")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for index in 40:
		rig._unhandled_input(wheel)
	_check(is_equal_approx(rig._distance, rig.min_distance), "Zoom stops at the near limit")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for index in 40:
		rig._unhandled_input(wheel)
	_check(is_equal_approx(rig._distance, rig.max_distance), "Zoom stops at the far limit")

	ui.return_button.pressed.emit()
	await process_frame
	_check(store.phase == store.Phase.TITLE and not rig.orbit_enabled, "Return button restores title")
	ui.enter_button.pressed.emit()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	store.inspect_household("h01")
	main._unhandled_key_input(escape)
	_check(store.phase == store.Phase.LOOK, "Escape closes the household panel first")
	main._unhandled_key_input(escape)
	_check(store.phase == store.Phase.TITLE, "Escape returns from preview")
	main.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: Godot foundation smoke checks")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _click_at(screen: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = screen
	move.global_position = screen
	root.push_input(move, true)
	await physics_frame
	await process_frame
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = screen
		click.global_position = screen
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(click,true)
		await physics_frame
		await process_frame


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _capture_if_requested(filename: String) -> void:
	if not "--screenshots" in OS.get_cmdline_user_args():
		return
	if DisplayServer.get_name() == "headless":
		failures.append("Screenshots require a graphical display")
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png("res://screenshots/%s.png" % filename)
	_check(error == OK, "Save %s screenshot" % filename)
