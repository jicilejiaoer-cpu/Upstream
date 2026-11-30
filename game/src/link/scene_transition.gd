extends CanvasLayer
## Cross-scene rice-paper & ink-wash scroll transition with background threaded loading
## (Autoload: SceneTransition). Eliminates hard synchronous cuts for Tasks 01-13 and returns.

const CURTAIN_SHADER := preload("res://src/link/ink_curtain.gdshader")
const SERIF_FONT := preload("res://components/field_visit/qingshan_serif.tres")

const TASK_CLOSE_SEC := 0.30
const TASK_HOLD_MIN_SEC := 0.42
const TASK_OPEN_SEC := 0.34
const RETURN_CLOSE_SEC := 0.20
const RETURN_HOLD_MIN_SEC := 0.12
const RETURN_OPEN_SEC := 0.24

var busy := false
var active_title := ""
var active_eyebrow := ""
var last_progress := 0.0
var last_max_frame_gap_ms := 0.0

var _root: Control
var _curtain: ColorRect
var _curtain_mat: ShaderMaterial
var _card: VBoxContainer
var _eyebrow_label: Label
var _title_label: Label
var _rule: ColorRect
var _place_label: Label
var _progress_bar: ProgressBar
var _status_label: Label
var _time := 0.0
var _last_frame_msec := 0
var _first_task_marked := false
var _programs: Dictionary = {}
var _loaded_cache: Array[Resource] = []
var _serif_font: Font


func _ready() -> void:
	layer = 62
	process_mode = Node.PROCESS_MODE_ALWAYS
	_serif_font = SERIF_FONT
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "InkScrollTransition"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_mat = ShaderMaterial.new()
	_curtain_mat.shader = CURTAIN_SHADER
	_curtain_mat.set_shader_parameter("cover", 0.0)
	_curtain.material = _curtain_mat
	_root.add_child(_curtain)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_card = VBoxContainer.new()
	_card.name = "TitleCard"
	_card.custom_minimum_size = Vector2(560, 0)
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_theme_constant_override("separation", 12)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_card)

	_eyebrow_label = Label.new()
	_eyebrow_label.name = "Eyebrow"
	_eyebrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_eyebrow_label.add_theme_font_override("font", _serif_font)
	_eyebrow_label.add_theme_font_size_override("font_size", 16)
	_eyebrow_label.add_theme_color_override("font_color", Color("7a3c29"))
	_card.add_child(_eyebrow_label)

	_title_label = Label.new()
	_title_label.name = "Title"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override("font", _serif_font)
	_title_label.add_theme_font_size_override("font_size", 34)
	_title_label.add_theme_color_override("font_color", Color("22251d"))
	_card.add_child(_title_label)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(rule_wrap)
	_rule = ColorRect.new()
	_rule.custom_minimum_size = Vector2(180, 1.5)
	_rule.color = Color("8c5339b8")
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(_rule)

	_place_label = Label.new()
	_place_label.name = "Place"
	_place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place_label.add_theme_font_override("font", _serif_font)
	_place_label.add_theme_font_size_override("font_size", 14)
	_place_label.add_theme_color_override("font_color", Color("534c3d"))
	_card.add_child(_place_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(spacer)

	var bar_wrap := CenterContainer.new()
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(bar_wrap)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "LoadProgress"
	_progress_bar.custom_minimum_size = Vector2(220, 3)
	_progress_bar.max_value = 1.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("5e5a4a3a")
	track.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("8f3a27")
	fill.set_corner_radius_all(2)
	_progress_bar.add_theme_stylebox_override("background", track)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	bar_wrap.add_child(_progress_bar)

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_override("font", _serif_font)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color("665d4b"))
	_card.add_child(_status_label)


func _process(delta: float) -> void:
	if _root and _root.visible:
		_time += delta
		_curtain_mat.set_shader_parameter("cover", _curtain_mat.get_shader_parameter("cover"))
		_curtain_mat.set_shader_parameter("time_sec", _time)
		if busy:
			var now := Time.get_ticks_msec()
			if _last_frame_msec > 0:
				last_max_frame_gap_ms = maxf(last_max_frame_gap_ms, float(now - _last_frame_msec))
			_last_frame_msec = now


func is_visible_curtain() -> bool:
	return _root != null and _root.visible


func show_preview(eyebrow: String, title: String, place: String = "", progress := 0.65) -> void:
	## Deterministic visual preview helper for tests and screenshots.
	_set_copy(eyebrow, title, place, "正在展卷… %d%%" % roundi(progress * 100.0))
	_progress_bar.value = clampf(progress, 0.0, 1.0)
	_root.visible = true
	_curtain_mat.set_shader_parameter("cover", 1.0)
	_card.modulate.a = 1.0


func hide_preview() -> void:
	if busy:
		return
	_root.visible = false
	_curtain_mat.set_shader_parameter("cover", 0.0)


func enter_task(task_id: String, home_scene: String, back_label := "回到村图", on_fail := Callable(), site := "") -> bool:
	if busy:
		return false
	var paths := TaskLink.resources(task_id)
	if paths.is_empty():
		return false
	var meta: Dictionary = TaskLink.task_meta(task_id)
	var eyebrow := String(meta.get("eyebrow", ""))
	var title := String(meta.get("title", task_id))
	var place := String(meta.get("place", ""))
	_run_transition(paths, eyebrow, title, place, on_fail, task_id, {"home": home_scene, "back": back_label, "site": site})
	return true


func return_to_hub(home_scene: String, on_fail: Callable = Callable()) -> bool:
	if busy:
		return false
	if home_scene.is_empty() or not ResourceLoader.exists(home_scene):
		return false
	_run_transition(PackedStringArray([home_scene]), "浙江余杭 · 青山村", "重回青山全景图", "展开山水走访图", on_fail)
	return true


func _set_copy(eyebrow: String, title: String, place: String, status: String) -> void:
	active_eyebrow = eyebrow
	active_title = title
	_eyebrow_label.text = eyebrow
	_eyebrow_label.visible = not eyebrow.is_empty()
	_title_label.text = title
	_place_label.text = place
	_place_label.visible = not place.is_empty()
	_status_label.text = status


func _run_transition(paths: PackedStringArray, eyebrow: String, title: String, place: String,
		on_fail: Callable, task_id := "", entry_options := {}) -> void:
	busy = true
	last_progress = 0.0
	last_max_frame_gap_ms = 0.0
	_last_frame_msec = Time.get_ticks_msec()
	var tree := get_tree()
	var fast := DisplayServer.get_name() == "headless" or EntryPreferences.reduced_motion
	var is_return := task_id.is_empty()
	_set_copy(eyebrow, title, place, "正在展卷…")
	_progress_bar.value = 0.0
	_root.visible = true
	if fast:
		_set_cover(1.0)
		_card.modulate.a = 1.0
	else:
		var close_sec := RETURN_CLOSE_SEC if is_return else TASK_CLOSE_SEC
		_set_cover(0.0)
		_card.modulate.a = 0.0
		var tw_in := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw_in.tween_method(_set_cover, 0.0, 1.0, close_sec)
		tw_in.tween_property(_card, "modulate:a", 1.0, close_sec * 0.85)
		await tw_in.finished
		await _wait_drawn()

	var hold_start := Time.get_ticks_msec()
	var packed: PackedScene
	if is_return or await TaskLink.prepare_field_resources(task_id, _show_pack_progress):
		if fast:
			packed = _load_immediate(paths)
		else:
			packed = await _load_threaded_all(paths)

	var changed := false
	if packed != null:
		if not fast:
			_show_progress(0.96, "正在展开现场…")
			await _wait_drawn()
			var hold_min := RETURN_HOLD_MIN_SEC if is_return else TASK_HOLD_MIN_SEC
			var elapsed := (Time.get_ticks_msec() - hold_start) / 1000.0
			if elapsed < hold_min:
				await tree.create_timer(hold_min - elapsed).timeout
		if is_return or TaskLink.begin(task_id, entry_options):
			changed = tree.change_scene_to_packed(packed) == OK
			if not changed and not is_return:
				TaskLink.end()
		if changed:
			_progress_bar.value = 1.0
			last_progress = 1.0
			_status_label.text = "卷轴已展"

	if fast:
		_root.hide()
	else:
		if changed:
			await tree.scene_changed
			await _wait_drawn()
		var open_sec := RETURN_OPEN_SEC if is_return else TASK_OPEN_SEC
		await _fade_out(open_sec if changed else 0.22)
	_loaded_cache.clear()
	_last_frame_msec = 0
	busy = false
	if changed and not is_return:
		_mark_web_task_ready()
	if not changed and on_fail.is_valid():
		on_fail.call()


func _mark_web_task_ready() -> void:
	if not OS.has_feature("web"):
		return
	await RenderingServer.frame_post_draw
	var perf := JavaScriptBridge.get_interface("performance")
	if perf == null:
		return
	perf.mark("qingshan-task-ready")
	if not _first_task_marked:
		_first_task_marked = true
		perf.mark("qingshan-first-task-ready")


func _show_pack_progress(fraction: float) -> void:
	_show_progress(0.75 * clampf(fraction, 0.0, 1.0))


func _show_progress(fraction: float, custom_status := "") -> void:
	last_progress = clampf(fraction, last_progress, 1.0)
	_progress_bar.value = last_progress
	_status_label.text = ("正在展卷… %d%%" % roundi(last_progress * 100.0)) if custom_status.is_empty() else custom_status


func _load_immediate(paths: PackedStringArray) -> PackedScene:
	_loaded_cache.clear()
	for path in paths:
		if not ResourceLoader.exists(path):
			return null
		var resource := load(path)
		if resource == null or (_loaded_cache.is_empty() and not resource is PackedScene):
			return null
		_loaded_cache.append(resource)
	return _loaded_cache[0] as PackedScene


func _fade_out(duration: float) -> void:
	var tw_out := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_out.tween_property(_card, "modulate:a", 0.0, duration * 0.55)
	tw_out.tween_method(_set_cover, 1.0, 0.0, duration)
	await tw_out.finished
	_root.visible = false


func _set_cover(amount: float) -> void:
	if _curtain_mat:
		_curtain_mat.set_shader_parameter("cover", amount)


func _wait_drawn() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _load_threaded_all(paths: PackedStringArray) -> PackedScene:
	_loaded_cache.clear()
	var seen := {}
	var programs_to_load := PackedStringArray()
	for path in paths:
		if not ResourceLoader.exists(path):
			return null
		_collect_programs(path, seen, programs_to_load)

	var prog_start := last_progress
	var prog_end := maxf(prog_start, 0.86)
	var slice_start := Time.get_ticks_msec()
	for idx in programs_to_load.size():
		var program_path := programs_to_load[idx]
		if not _programs.has(program_path) and ResourceLoader.exists(program_path):
			_programs[program_path] = load(program_path)
		if Time.get_ticks_msec() - slice_start >= 12 or idx == programs_to_load.size() - 1:
			_show_progress(lerpf(prog_start, prog_end, float(idx + 1) / float(maxi(1, programs_to_load.size()))))
			await get_tree().process_frame
			slice_start = Time.get_ticks_msec()

	var start := last_progress
	var total := float(maxi(1, paths.size()))
	for idx in paths.size():
		var path := paths[idx]
		if OS.has_feature("web"):
			await get_tree().process_frame
		var req_err := ResourceLoader.load_threaded_request(path)
		if req_err != OK:
			var fallback := load(path)
			if fallback == null:
				return null
			_loaded_cache.append(fallback)
			_show_progress(lerpf(start, 0.95, float(idx + 1) / total))
			continue
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var p := float(progress[0]) if not progress.is_empty() else 0.0
			var overall := clampf((float(idx) + p) / total, 0.0, 0.99)
			_show_progress(lerpf(start, 0.95, overall))
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path, progress)
		var res := ResourceLoader.load_threaded_get(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED or res == null:
			res = load(path)
		if res == null:
			return null
		_loaded_cache.append(res)
		_show_progress(lerpf(start, 0.95, float(idx + 1) / total))
	return _loaded_cache[0] as PackedScene


func _collect_programs(scene_path: String, seen: Dictionary, into: PackedStringArray) -> void:
	if seen.has(scene_path):
		return
	seen[scene_path] = true
	for entry in ResourceLoader.get_dependencies(scene_path):
		var path: String = entry.split("::")[-1]
		match path.get_extension():
			"gd", "gdshader":
				if not _programs.has(path) and path not in into:
					into.append(path)
			"glb", "scn", "tscn":
				_collect_programs(path, seen, into)
