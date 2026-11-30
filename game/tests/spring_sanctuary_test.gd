extends SceneTree

const TASK := "spring_sanctuary"
const HUB := "res://scenes/ui/village_hub.tscn"
const WAYPOINTS := {"NavMist": "vista_mist", "NavCreek": "vista_creek", "NavRidge": "vista_ridge", "NavFirefly": "vista_firefly"}

var failures := PackedStringArray()
var scratch: DirAccess
var store: Node
var link: Node
var trail: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _seed(state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _open() -> void:
	_check(link.begin(TASK, {"site": "nature", "home": HUB}), "Begin visit at the nature trail")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	trail = current_scene


func _close() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	trail = null


func _campaign(state: Dictionary) -> Dictionary:
	var result := state.duplicate(true)
	result.erase("revision")
	result.tasks.erase(TASK)
	return result


func _run() -> void:
	link = root.get_node("TaskLink")
	store = root.get_node("GameStore")
	scratch = DirAccess.create_temp("upstream-sanctuary")
	var folder := scratch.get_current_dir()
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	var prefs := root.get_node("EntryPreferences")
	prefs.save_path = folder.path_join("preferences.json")
	prefs.reduced_motion = true
	_seed({})
	await _open()
	var original := _campaign(link.snapshot())
	var guide := trail.get_node("%Dialogue") as FieldDialogueOverlay
	var actions := trail.get_node("%TopRightActions") as FieldTopRightActions
	_check(trail.get_node("%Camera3D").current and trail.get_node("%MeterStrip").visible and not guide.is_typing(), "Trail opens with camera, shared HUD and immediate guide")
	_check(trail._npc_lin_anim != null and trail._npc_lin_anim.speed_scale == 0, "Guide stays in a still pose under reduced motion")
	_check(link.map_pin(TASK).is_empty() and link.task_at_station("ravine") == TASK, "Trail station exists and its village pin waits for the spring patrol")
	var revealed: Dictionary = link.snapshot()
	revealed.tasks.spring_thunder.done = true
	var pin: Dictionary = link.map_pin(TASK, revealed)
	_check(pin.get("point") == [2400.0, 720.0], "Spring patrol reveals the dedicated trail pin")
	for other: Dictionary in link.map_pins(revealed):
		if other.id != TASK:
			_check(other.point != pin.get("point"), "Trail and %s have distinct pin anchors" % other.id)
	prefs.set_subtitles_enabled(false)
	_check(not guide.visible, "Subtitle preference hides the walking guide")
	prefs.set_subtitles_enabled(true)
	_check(guide.visible, "Subtitle preference restores the walking guide")
	actions.journal_button.button_pressed = true
	_check(trail.get_node("%JournalDrawer").visible and "0/4" in trail.get_node("%JournalDrawer").note_label.text, "Journal shows the fresh trail")
	actions.journal_button.button_pressed = false
	_check(not trail.get_node("%JournalDrawer").visible, "Journal closes")

	for size in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		for control: Control in [actions, trail.get_node("%MeterStrip"), trail.get_node("%NavMist")]:
			_check(root.get_visible_rect().encloses(control.get_global_rect()), "Walking controls fit at %s" % size)

	for key: String in WAYPOINTS:
		var vista: String = WAYPOINTS[key]
		trail.get_node("%" + key).pressed.emit()
		_check(trail.active_vista == vista and trail.get_node("%ContemplationLayer").visible, "Enter " + vista)
		trail.get_node("%BtnBioVista").pressed.emit()
		_check(link.entry().record[vista.replace("vista_", "bio_")] and trail._vista_bio_mode, "Record field study at " + vista)
		trail.get_node("%BtnBioVista").pressed.emit()
		_check(not trail._vista_bio_mode, "Return from study to poem at " + vista)
		trail.get_node("%BtnStampVista").pressed.emit()
		_check(link.entry().record[vista] and not link.submit(vista) and trail.get_node("%BtnStampVista").disabled, "Stamp once at " + vista)
		if vista == "vista_firefly" and "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://screenshots/spring_sanctuary_firefly.png") == OK, "Save firefly screenshot")
		_check(actions.handle_escape(), "Leave cinematic view at " + vista)
	_check(link.entry().record.done and _campaign(link.snapshot()) == original, "Four stamps finish the notebook without changing the main campaign")
	await _close()
	store.begin_chapter_map()
	await _open()
	_check(trail._bio_count() == 4 and link.entry().available.is_empty(), "Visits, four studies and stamps survive disk reload")
	await _close()

	var fixtures: Dictionary = link.tasks()[TASK].fixtures
	for id: String in fixtures:
		_seed(fixtures[id])
		await _open()
		var record: Dictionary = link.entry().record
		_check(record.vista_mist and record.vista_creek and bool(record.done) == (id == "done"), "Older stamp fixture reopens: " + id)
		_check(trail._bio_count() == 0 and not link.submit("vista_mist"), "Old stamps persist with initially empty study pages")
		trail.inspect_bio_indicator("vista_mist")
		_check(link.entry().record.bio_mist and trail.get_node("%BioRoamOverlay").visible, "An unrecorded study can be added on revisit")
		await _close()

	await _open()
	trail.get_node("%TopRightActions").map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty(), "Map icon returns the player to the village")
	unload_current_scene()
	# Give the village audio thread time to release its streaming voices.
	for tick in 8:
		await physics_frame
	if failures.is_empty():
		print("PASS: spring_sanctuary four vistas, eight persistent observations and stamps, save compatibility, HUD and return")
	quit(0 if failures.is_empty() else 1)
