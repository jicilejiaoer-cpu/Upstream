extends SceneTree
## 使用真实主场景验收 GLB、中文文案、标题/预览切换和镜头边界。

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
	_check(main.find_child("test_house_1", true, false) != null, "The bundled GLB house is imported")
	_check(main.find_child("test_creek", true, false) != null, "The bundled GLB creek is imported")
	_check(not rig.orbit_enabled, "Title camera is fixed")
	await _capture_if_requested("title")

	ui.enter_button.pressed.emit()
	await process_frame
	_check(store.phase == store.Phase.LOOK, "Enter button opens preview")
	_check(ui.preview_screen.visible and not ui.title_screen.visible, "Preview UI replaces title")
	_check(rig.orbit_enabled, "Preview camera accepts input")
	await _capture_if_requested("valley")
	# 通过节点的输入信号检查全部八户到 GameStore、UI 的真实连接。
	for id in store.content.households:
		var house = main.get_node("Valley/Houses/" + id)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = Vector2(400, 300)
		click.pressed = true
		house.input_event.emit(rig.camera, click, Vector3.ZERO, Vector3.UP, 0)
		click.pressed = false
		house.input_event.emit(rig.camera, click, Vector3.ZERO, Vector3.UP, 0)
		await process_frame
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
	_check(is_equal_approx(rig.camera.position.z, rig.min_distance), "Zoom stops at the near limit")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for index in 40:
		rig._unhandled_input(wheel)
	_check(is_equal_approx(rig.camera.position.z, rig.max_distance), "Zoom stops at the far limit")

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
