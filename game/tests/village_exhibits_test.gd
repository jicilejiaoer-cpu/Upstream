extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _capture(filename: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://screenshots/%s.png" % filename) == OK, filename)

func _run() -> void:
	var store = root.get_node("GameStore")
	var initial: Dictionary = store.sim.duplicate(true)
	var phase: int = store.phase
	change_scene_to_file("res://scenes/ui/story_theater.tscn")
	await scene_changed
	var theater = current_scene
	var director = theater.get_node("Valley").prologue_director
	var clip_buttons: Array[Node] = theater.get_node("%Clips").get_children()
	_check(clip_buttons.size() == 3, "All three story clips are selectable")
	for i in clip_buttons.size():
		clip_buttons[i].pressed.emit()
		var start: Vector3 = theater.get_node("Valley").rig.camera.global_position
		director._process(1.3)
		_check(not theater.get_node("%Subtitle").text.is_empty(), "Clip %d timed subtitles" % i)
		_check(start.distance_to(theater.get_node("Valley").rig.camera.global_position) > 0.01, "Clip %d camera movement" % i)
		theater.get_node("%Playback").pressed.emit()
		_check(not director.can_process(), "Clip %d pauses" % i)
		if i == 0:
			await _capture("story_theater")
		theater.get_node("%Playback").pressed.emit()
		_check(director.can_process(), "Clip %d resumes" % i)
		for shot in theater._clips[i].beats:
			director._process(60.0)
		_check(director.ready_to_continue and not director.can_process(), "Clip %d holds its last frame" % i)
		theater.get_node("%Replay").pressed.emit()
		_check(director.can_process() and not director.ready_to_continue, "Clip %d replays" % i)
	change_scene_to_file("res://scenes/ui/asset_gallery.tscn")
	await scene_changed
	var gallery = current_scene
	var sites: Array[Node] = gallery.get_node("%Sites").get_children()
	_check(sites.size() == 7, "Seven landmarks in the gallery")
	for i in sites.size():
		sites[i].pressed.emit()
		var source: Dictionary = gallery._old_sites[i]
		var model = gallery.get_node("%Display/Model").get_child(0)
		_check(model.scene_file_path == source.model, "Historic model matches %s" % source.name)
		if i == 0:
			await _capture("asset_gallery")
		gallery.get_node("%Modern").pressed.emit()
		var rig = gallery._valley.rig
		_check(rig.sites[rig.site_index].id == source.id, "Modern camera matches %s" % source.id)
		gallery.get_node("%PhotoButton").pressed.emit()
		var first: Texture2D = gallery.get_node("%Photo").texture
		gallery.get_node("%Next").pressed.emit()
		_check(first != null and gallery.get_node("%Photo").texture != first, "Two reference photos for %s" % source.id)
		gallery.get_node("%Historic").pressed.emit()
		_check(not gallery.get_node("%Photos").visible, "Era switch closes photos")
	_check(store.phase == phase and store.sim == initial, "Exhibits leave the campaign untouched")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: village exhibits")
	quit(0 if failures.is_empty() else 1)
