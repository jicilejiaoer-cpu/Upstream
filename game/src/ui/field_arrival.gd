extends Control
## Hold the destination photograph above both scenes until the task scene has drawn.

const VIEW := "res://assets/field_desk/views/%s.webp"
const OPEN_SECONDS := 1.05

enum Phase { IDLE, OPEN, LOAD, REVEAL, ERROR }

var phase := Phase.IDLE
var busy: bool:
	get: return phase != Phase.IDLE

var _copy: Dictionary
var _origin := Rect2()
var _skip := false
var _restore_cover: Callable
var _last_focus: Control
var _loaded: Array[Resource] = []
var _programs: Dictionary = {}


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_arrival.json"))
	%Action.pressed.connect(_interact)


func travel(site_id: String, from_rect: Rect2, restore_cover := Callable()) -> void:
	if busy:
		return
	_restore_cover = restore_cover
	_last_focus = get_viewport().gui_get_focus_owner()
	var target := site_id
	if target.is_empty():
		target = OldVisit.last_site if not OldVisit.last_site.is_empty() else OldVisit.FIRST_SITE

	phase = Phase.OPEN
	z_index = 100
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_origin = Rect2(from_rect.position - global_position, from_rect.size)
	show()
	grab_focus()
	_skip = EntryPreferences.reduced_motion
	%Action.visible = not _skip
	%Action.text = _copy.skip
	%Progress.hide()
	$Receipt.show()
	$Print.texture = null
	$Print.modulate = Color.WHITE
	# The map knows places. Which scene stands there comes from the task manifests.
	var tasks := TaskLink.tasks_at(target)
	if tasks.is_empty() or not ResourceLoader.exists(VIEW % target):
		_load_failed()
		return
	var task: String = tasks[0]
	var entry_site := target
	if site_id.is_empty():
		if OldVisit.last_task in tasks:
			task = OldVisit.last_task
		# An empty site lets TaskLink restore the matching pose, including old
		# journals without a task ID. An obsolete bookmark gets a fresh arrival.
		if OldVisit.last_task in ["", task] and target == OldVisit.last_site:
			entry_site = ""

	%Caption.text = _copy.travel % OldVisit.site_name(target)
	if not await TaskLink.prepare_field_resources("arrival_photo_" + target):
		_load_failed(_copy.pack_error)
		return
	$Print.texture = load(VIEW % target) as Texture2D
	if $Print.texture == null:
		_load_failed()
		return
	var start := Time.get_ticks_msec()
	while not _skip:
		var t := clampf((Time.get_ticks_msec() - start) / (1000.0 * OPEN_SECONDS), 0.0, 1.0)
		_open_print(t)
		if t >= 1.0:
			break
		await get_tree().process_frame
	_open_print(1.0)
	if OldVisit.should_restore_view(entry_site):
		# A saved walk can face anywhere. A darkened plate dissolves into that view.
		$Print.modulate = Color(0.48, 0.48, 0.48)
	phase = Phase.LOAD
	%Action.hide()
	%Caption.text = _copy.loading
	%Progress.show()
	%Progress.value = 0
	# On a single-threaded host resource loading can block this frame.
	# Present the complete destination plate before requesting any 3D resources.
	await _drawn()
	if not await TaskLink.prepare_field_resources(task, _show_pack_progress):
		_load_failed(_copy.pack_error)
		return
	var packed := await _load_destination(TaskLink.resources(task))
	if packed == null:
		_load_failed()
		return

	var hub := get_parent()
	var tree := get_tree()
	var layer := CanvasLayer.new()
	layer.layer = 32
	tree.root.add_child(layer)
	reparent(layer, false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$Receipt.hide()
	_open_print(1.0)
	await _drawn()
	var began := TaskLink.begin(task, {"site": entry_site, "home": hub.scene_file_path})
	if not began or tree.change_scene_to_packed(packed) != OK:
		if began:
			TaskLink.end()
		reparent(hub, false)
		layer.queue_free()
		_load_failed()
		return
	await tree.scene_changed
	await _drawn()
	phase = Phase.REVEAL
	if not _skip:
		var reveal := create_tween()
		reveal.tween_property(self, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
		await reveal.finished
	layer.queue_free()


func _drawn() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _open_print(t: float) -> void:
	var start := _origin if _origin.has_area() else Rect2(size * 0.29, size * 0.42)
	var progress := smoothstep(0.0, 1.0, t)
	$Print.self_modulate.a = smoothstep(0.0, 0.15, t)
	$Print.position = start.position.lerp(Vector2.ZERO, progress)
	$Print.size = start.size.lerp(size, progress)
	$Print.material.set_shader_parameter("paper_mix", 1.0 - smoothstep(0.06, 0.82, t))
	$Backing.modulate.a = progress


func _show_pack_progress(fraction: float) -> void:
	%Progress.value = 0.75 * clampf(fraction, 0.0, 1.0)


func _load_destination(paths: PackedStringArray) -> PackedScene:
	# A manifest lists the scene first, then what its tables load outside the tscn dependency graph.
	_loaded.clear()
	if paths.is_empty():
		return null
	for path in paths:
		if not ResourceLoader.exists(path):
			return null
		# Prepare shader and script resources on the main thread before handing
		# their scenes and meshes to the background loader.
		_prepare_programs(path)
	var start: float = %Progress.value
	for path in paths:
		if ResourceLoader.load_threaded_request(path) != OK:
			return null
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			%Progress.value = lerpf(start, 1.0, (_loaded.size() + float(progress[0])) / paths.size())
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path, progress)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			return null
		var resource := ResourceLoader.load_threaded_get(path)
		if resource == null or (_loaded.is_empty() and not resource is PackedScene):
			return null
		_loaded.append(resource)
	%Progress.value = 1.0
	return _loaded[0] as PackedScene


func _prepare_programs(scene_path: String) -> void:
	for entry in ResourceLoader.get_dependencies(scene_path):
		var path: String = entry.split("::")[-1]
		match path.get_extension():
			"gd", "gdshader":
				if not _programs.has(path):
					_programs[path] = load(path)
			"glb", "scn", "tscn":
				_prepare_programs(path)


func _load_failed(message := "") -> void:
	_loaded.clear()
	_programs.clear()
	phase = Phase.ERROR
	$Backing.modulate.a = 0.65
	$Print.modulate = Color.WHITE
	$Print.texture = null
	%Progress.hide()
	%Caption.text = _copy.error if message.is_empty() else message
	if _restore_cover.is_valid():
		_restore_cover.call()
		_last_focus = get_viewport().gui_get_focus_owner()
		%Action.text = _copy.return_cover
	else:
		%Action.text = _copy["return"]
	%Action.show()
	$Receipt.show()
	%Action.grab_focus()


func _interact() -> void:
	if phase == Phase.ERROR:
		phase = Phase.IDLE
		hide()
		if is_instance_valid(_last_focus):
			_last_focus.grab_focus()
	elif phase == Phase.OPEN:
		_skip = true


func _input(event: InputEvent) -> void:
	if not busy or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo and (event.is_action("ui_cancel") or event.is_action("ui_accept") or event.keycode == KEY_SPACE):
		_interact()
