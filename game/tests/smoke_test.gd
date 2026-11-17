extends SceneTree
## 使用真实主场景验收 GLB、中文文案、标题/预览切换和镜头边界。

var failures: Array[String] = []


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
