extends SceneTree

const HUB := "res://scenes/ui/village_hub.tscn"

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _capture(name: String) -> void:
	if "--screenshots" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/field_desk_%s.png" % name
	_check(root.get_texture().get_image().save_png(path) == OK, "Save " + name)


func _press_key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _open_contents() -> Control:
	var records: Control = current_scene.get_node("FieldRecords")
	if not records.visible:
		var opener := get_first_node_in_group("village_journal_opener") as Button
		opener.grab_focus()
		_press_key(KEY_ENTER)
	return records


func _run() -> void:
	var settings = root.get_node("EntryPreferences")
	var temporary := DirAccess.create_temp("qingshan-notebook-test")
	settings.save_path = temporary.get_current_dir().path_join("settings.json")
	root.get_node("OldVisit").save_path = temporary.get_current_dir().path_join("visits.json")
	var store = root.get_node("GameStore")
	store.save_path = temporary.get_current_dir().path_join("campaign.json")
	store.map_save_path = temporary.get_current_dir().path_join("chapter.json")
	store.meta_path = temporary.get_current_dir().path_join("meta.json")
	settings.set_reduced_motion(true)
	settings.set_subtitles_enabled(true)
	settings.set_master_volume(1.0)
	change_scene_to_file(HUB)
	await scene_changed
	var panorama: Control = current_scene.get_node("Panorama")
	var menu = current_scene.get_node("FieldMenu")
	_check(not menu.visible and not panorama.visible, "The first screen contains the closed book")
	current_scene.activate_item("book")
	var timeout := Time.get_ticks_msec() + 8000
	while not panorama.visible and Time.get_ticks_msec() < timeout:
		await process_frame
	if not panorama.visible:
		push_error("Opening the book must reveal the panorama")
		quit(1)
		return
	await process_frame
	settings.set_reduced_motion(false)
	var records := _open_contents()
	var opener: Button = records.get_node("%MenuJournal")
	opener.grab_focus()
	_press_key(KEY_ENTER)
	await _capture("journal")
	_check(root.gui_get_focus_owner() == menu.get_node("%Gallery"), "Journal focuses the first entry")
	_press_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == menu.get_node("%Theater"), "Tab reaches the second entry")
	_press_key(KEY_ESCAPE)
	await process_frame
	_check(not menu.visible and records.visible and root.gui_get_focus_owner() == opener, "Escape returns to the journal entry in the contents")
	records.get_node("%MenuSettings").grab_focus()
	_press_key(KEY_ENTER)
	await _capture("settings")
	menu.get_node("%Volume").value = 42
	_press_key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == menu.get_node("%Volume"), "Arrow keys adjust the focused volume slider")
	menu.get_node("%Subtitles").pressed.emit()
	menu.get_node("%Motion").pressed.emit()
	var master := AudioServer.get_bus_index(&"Master")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(master), 0.43), "The slider controls the audio mix")
	_check(settings.reduced_motion and not settings.subtitles_enabled, "Preference switches respond")
	var reloaded = settings.get_script().new()
	reloaded.save_path = settings.save_path
	root.add_child(reloaded)
	_check(reloaded.reduced_motion and not reloaded.subtitles_enabled and is_equal_approx(reloaded.master_volume, 0.43), "Preferences survive reopening")
	reloaded.queue_free()
	menu.get_node("%Help").pressed.emit()
	_check(menu.get_node("%Controls").is_visible_in_tree(), "The controls page opens")
	menu.get_node("%BackSettings").pressed.emit()
	_check(root.gui_get_focus_owner() == menu.get_node("%Help"), "Returning from controls restores focus")
	var click := InputEventMouseButton.new()
	click.position = Vector2(8, 8)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	_check(not menu.visible, "Clicking outside closes the book")
	for entry in ["%Gallery", "%Theater"]:
		records = _open_contents()
		records.get_node("%MenuJournal").grab_focus()
		_press_key(KEY_ENTER)
		menu.get_node(entry).pressed.emit()
		await scene_changed
		var back = current_scene.get_node("%Back")
		_check(back.text == "返回村志", "An exhibit opened from the book returns to the book")
		if entry == "%Theater":
			_check(not current_scene.get_node("Screen/Subtitles").visible, "The story applies saved subtitle preferences")
		back.pressed.emit()
		await scene_changed
		menu = current_scene.get_node("FieldMenu")
		await process_frame
		_check(menu.visible and root.gui_get_focus_owner() == menu.get_node(entry), "Return restores the journal and its selected entry")
		menu.close()
		await process_frame
		records = current_scene.get_node("FieldRecords")
		_check(records.visible and records.active_page == "archive", "Closing the journal restores the contents")
		_check(root.gui_get_focus_owner() == records.get_node("%MenuJournal"), "Closing after an exhibit restores its contents entry")
		_press_key(KEY_ESCAPE)
		_check(current_scene.get_node("Panorama").is_visible_in_tree() and not records.visible, "Escape returns to the paper map")
	change_scene_to_file("res://scenes/ui/story_theater.tscn")
	await scene_changed
	_check(current_scene.get_node("%Back").text == "返回主地图", "Direct launches return to the map")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: field notebook, preferences and exhibit return routes")
	quit(0 if failures.is_empty() else 1)
