extends CanvasLayer
## Cross-scene rice-paper & ink-wash scroll transition with background threaded loading
## (Autoload: SceneTransition). Eliminates hard synchronous cuts for Tasks 01-13 and returns.

const CURTAIN_SHADER := preload("res://src/link/ink_curtain.gdshader")
const FALLBACK_FONT := preload("res://assets/fonts/village_print.otf")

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
var _programs: Dictionary = {}
var _loaded_cache: Array[Resource] = []
var _serif_font: Font


func _ready() -> void:
	layer = 62
	process_mode = Node.PROCESS_MODE_ALWAYS
	_serif_font = _build_serif_font()
	_build_ui()


func _build_serif_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Noto Serif SC", "Source Han Serif SC", "Songti SC", "STSong", "SimSun", "PingFang SC"])
	font.fallbacks = [FALLBACK_FONT]
	return font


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
		_curtain_mat.set_shader_parameter("time_sec", _time)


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


func enter_task(task_id: String, home_scene: String, back_label := "回到村图") -> bool:
	if busy:
		return false
	var paths := TaskLink.resources(task_id)
	if paths.is_empty() or not ResourceLoader.exists(paths[0]):
		return false
	if not TaskLink.begin(task_id, {"home": home_scene, "back": back_label}):
		return false
	var meta: Dictionary = TaskLink.task_meta(task_id)
	var eyebrow := String(meta.get("eyebrow", ""))
	var title := String(meta.get("title", task_id))
	var place := String(meta.get("place", ""))
	_run_transition(paths, eyebrow, title, place, false, func() -> void: TaskLink.end())
	return true


func return_to_hub(home_scene: String, on_fail: Callable = Callable()) -> bool:
	if busy:
		return false
	if home_scene.is_empty() or not ResourceLoader.exists(home_scene):
		return false
	_run_transition(PackedStringArray([home_scene]), "浙江余杭 · 青山村", "重回青山全景图", "展开山水走访图", true, on_fail)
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


func _run_transition(paths: PackedStringArray, eyebrow: String, title: String, place: String, is_return: bool, on_fail: Callable) -> void:
	busy = true
	last_progress = 0.0
	var tree := get_tree()
	var headless := DisplayServer.get_name() == "headless"
	var fast := headless or EntryPreferences.reduced_motion

	# Fast path for reduced motion / headless tests: keep scene swap immediate & deterministic.
	if fast:
		_set_copy(eyebrow, title, place, "正在展卷…")
		var packed := load(paths[0]) as PackedScene
		if packed == null:
			busy = false
			if on_fail.is_valid():
				on_fail.call()
			return
		var err := tree.change_scene_to_packed(packed)
		last_progress = 1.0
		busy = false
		if err != OK and on_fail.is_valid():
			on_fail.call()
		return

	var close_sec := RETURN_CLOSE_SEC if is_return else TASK_CLOSE_SEC
	var hold_min := RETURN_HOLD_MIN_SEC if is_return else TASK_HOLD_MIN_SEC
	var open_sec := RETURN_OPEN_SEC if is_return else TASK_OPEN_SEC

	_set_copy(eyebrow, title, place, "正在展卷…")
	_progress_bar.value = 0.0
	_card.modulate.a = 0.0
	_curtain_mat.set_shader_parameter("cover", 0.0)
	_root.visible = true

	var tw_in := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_in.tween_method(_set_cover, 0.0, 1.0, close_sec)
	tw_in.tween_property(_card, "modulate:a", 1.0, close_sec * 0.85)
	await tw_in.finished
	await _wait_drawn()

	var hold_start := Time.get_ticks_msec()
	var packed_scene := await _load_threaded_all(paths)
	if packed_scene == null:
		await _fade_out(0.22)
		busy = false
		if on_fail.is_valid():
			on_fail.call()
		return

	var elapsed := (Time.get_ticks_msec() - hold_start) / 1000.0
	if elapsed < hold_min:
		await tree.create_timer(hold_min - elapsed).timeout

	_progress_bar.value = 1.0
	last_progress = 1.0
	_status_label.text = "卷轴已展"
	var change_err := tree.change_scene_to_packed(packed_scene)
	if change_err != OK:
		await _fade_out(0.22)
		busy = false
		if on_fail.is_valid():
			on_fail.call()
		return

	await tree.scene_changed
	await _wait_drawn()
	await _fade_out(open_sec)
	_loaded_cache.clear()
	busy = false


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
	for path in paths:
		if not ResourceLoader.exists(path):
			return null
		_prepare_programs(path, seen)

	var total := float(maxi(1, paths.size()))
	for idx in paths.size():
		var path := paths[idx]
		var req_err := ResourceLoader.load_threaded_request(path)
		if req_err != OK:
			var fallback := load(path)
			if fallback == null:
				return null
			_loaded_cache.append(fallback)
			continue
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var p := float(progress[0]) if not progress.is_empty() else 0.0
			var overall := clampf((float(idx) + p) / total, 0.0, 0.99)
			_progress_bar.value = overall
			last_progress = overall
			_status_label.text = "正在展卷… %d%%" % roundi(overall * 100.0)
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path, progress)
		var res := ResourceLoader.load_threaded_get(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED or res == null:
			res = load(path)
		if res == null:
			return null
		_loaded_cache.append(res)
	return _loaded_cache[0] as PackedScene


func _prepare_programs(scene_path: String, seen: Dictionary) -> void:
	if seen.has(scene_path):
		return
	seen[scene_path] = true
	for entry in ResourceLoader.get_dependencies(scene_path):
		var path: String = entry.split("::")[-1]
		match path.get_extension():
			"gd", "gdshader":
				if not _programs.has(path) and ResourceLoader.exists(path):
					_programs[path] = load(path)
			"glb", "scn", "tscn":
				_prepare_programs(path, seen)
