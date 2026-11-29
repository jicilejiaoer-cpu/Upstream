extends SceneTree

const HUB := "res://scenes/ui/village_hub.tscn"
const DESKTOP := Vector2i(1280, 800)
const COMPACT := Vector2i(960, 600)
const Credits := preload("res://src/content/game_credits.gd")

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


func _tab_to(target: Control) -> bool:
	for step in 16:
		if root.gui_get_focus_owner() == target:
			return true
		_press_key(KEY_TAB)
	return false


func _check_reading_area(page: Control, scroll: ScrollContainer) -> void:
	var to_pixels := root.get_final_transform()
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	var sheet := to_pixels * (page.get_node("Sheet") as Control).get_global_rect()
	var reading_area := to_pixels * scroll.get_global_rect()
	var context := "%s window, %s canvas" % [root.size, root.get_visible_rect().size]
	_check(sheet.has_area() and viewport.encloses(sheet) and sheet.get_center().distance_to(viewport.get_center()) <= 1.0,
			"Credits sheet fits centrally in the %s" % context)
	_check(reading_area.has_area() and sheet.encloses(reading_area), "The reading area stays on the sheet in the %s" % context)
	for node in ["%SourcesTab", "%LedgerTab", "%BackCredits"]:
		var button := page.get_node(node) as Button
		_check(sheet.encloses(to_pixels * button.get_global_rect()), "%s stays on the sheet in the %s" % [node, context])


func _check_credits(menu: Control) -> void:
	var source_path := ProjectSettings.globalize_path("res://").path_join("../CREDITS.md")
	var original := FileAccess.get_file_as_bytes(source_path)
	_check(not original.is_empty() and Credits.ledger().to_utf8_buffer() == original, "Offline credits reproduce every byte of the repository ledger")
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_atlas.json"))
	var sources: Array = atlas.sources
	_check(sources.size() == 6 and Credits.map_sources() == sources, "The six map attributions come from the atlas register")

	var entry := menu.get_node_or_null("%Credits") as Button
	if entry == null or not _tab_to(entry):
		_check(false, "Keyboard navigation from the preferences reaches the credits entry")
		return
	_press_key(KEY_ENTER)
	await process_frame
	var page := menu.find_child("CreditsPage", true, false) as Control
	if page == null or not page.is_visible_in_tree():
		_check(false, "Enter opens credits in the active settings menu")
		return
	var source_list := page.get_node("%SourcesList") as Control
	var ledger := page.get_node("%LedgerText") as RichTextLabel
	var scroll := page.get_node("%CreditsScroll") as ScrollContainer
	_check_reading_area(page, scroll)
	_check(source_list.is_visible_in_tree() and not ledger.is_visible_in_tree(), "The first credits page displays the map sources")
	_check(source_list.get_child_count() == sources.size(), "Each map source has its own attribution entry")
	for i in mini(sources.size(), source_list.get_child_count()):
		var source: Dictionary = sources[i]
		var card := source_list.get_child(i)
		for key in ["use", "credit", "url", "licence"]:
			var label := card.find_child(key.capitalize(), true, false) as Label
			if source.has(key):
				_check(label != null and label.is_visible_in_tree() and label.text == source[key],
						"The map page prints %s for %s" % [key, source.credit])
			else:
				_check(label == null or label.text.is_empty(), "Only published licence names appear on the map page")
	if source_list.get_child_count() > 0:
		_press_key(KEY_END)
		await process_frame
		var last_url := source_list.get_child(-1).find_child("Url", true, false) as Label
		_check(last_url != null and scroll.get_global_rect().encloses(last_url.get_global_rect()),
				"Keyboard scrolling brings the final source URL fully into view")
	_check(_tab_to(page.get_node("%LedgerTab")), "The full ledger is available from the keyboard")
	_press_key(KEY_ENTER)
	for frame in 3:
		await process_frame
	_check_reading_area(page, scroll)
	_check(ledger.is_visible_in_tree() and not source_list.is_visible_in_tree() and ledger.text.to_utf8_buffer() == original,
			"The complete ledger is readable in game with all source links and the final section")
	_press_key(KEY_END)
	await process_frame
	var bar := scroll.get_v_scroll_bar()
	_check(bar.max_value > bar.page and scroll.scroll_vertical >= bar.max_value - bar.page - 1,
			"End reveals the final lines of the offline ledger")
	_press_key(KEY_HOME)
	await process_frame
	_check(scroll.scroll_vertical == 0, "Home returns to the start of the ledger")
	_check(_tab_to(page.get_node("%BackCredits")), "Tab reaches the return button from the ledger")
	_press_key(KEY_ENTER)
	await process_frame
	_check(not page.is_visible_in_tree() and entry.is_visible_in_tree() and root.gui_get_focus_owner() == entry,
			"The return button restores focus to the credits entry in settings")
	_press_key(KEY_ENTER)
	await process_frame
	_press_key(KEY_ESCAPE)
	await process_frame
	_check(not page.is_visible_in_tree() and menu.is_visible_in_tree() and root.gui_get_focus_owner() == entry,
			"Escape from credits returns one level and restores keyboard focus")


func _run() -> void:
	# Standalone Godot scripts start with a 64×64 physical window in headless mode.
	root.size = DESKTOP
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
	# Desktop 960 scales the 1280 canvas; small Web canvases may also use native units.
	for layout in [[DESKTOP, DESKTOP], [COMPACT, DESKTOP], [COMPACT, COMPACT]]:
		root.content_scale_size = layout[1]
		root.size = layout[0]
		for frame in 3:
			await process_frame
		_check(root.size == layout[0] and root.get_visible_rect().size == Vector2(layout[1]), "Use the requested physical and logical window sizes")
		if DisplayServer.get_name() != "headless":
			_check(DisplayServer.window_get_size() == layout[0], "Use the requested physical display window")
		await _check_credits(menu)
	root.content_scale_size = DESKTOP
	root.size = DESKTOP
	await process_frame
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
		print("PASS: field notebook, preferences, offline credits and exhibit return routes")
	quit(0 if failures.is_empty() else 1)
