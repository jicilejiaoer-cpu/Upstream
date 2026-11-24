extends Control
## The hardcover, its photograph and the survey are the original Blender meshes.
## The cover pivots at its binding. Two hinged leaves open out of the page block.

signal open_requested
signal opened

const COPY := "res://data/field_book.json"
const OPEN_TIME := 1.65
const PAPER_HEIGHT := 4.62
const SurveyLayout = preload("res://src/ui/field_survey_layout.gd")

var opening_progress := 0.0
var _book: Node3D
var _cover: Node3D
var _jacket: MeshInstance3D
var _sheet: MeshInstance3D
var _cue: Label3D
var _fold := ShaderMaterial.new()
var _font := SystemFont.new()
var _turn: Tween
var _requested := false
var _pressed := false
var _press_point := Vector2.ZERO

func _ready() -> void:
	var copy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COPY))
	_book = %Desk.find_child("Notebook", true, false)
	_cover = _book.find_child("FrontCover", true, false)
	_jacket = _cover.find_child("CoverPrint", true, false)
	_book.position = Vector3.ZERO
	_book.rotation.y = deg_to_rad(-8.0)
	_jacket.position.y += .015
	for label in ["EntryTicket", "JournalTab", "SettingsTab"]:
		_cover.find_child(label, true, false).hide()
	%Desk.find_child("TeaCup", true, false).position = Vector3(3.22, .008, -3.12)
	var pencil: Node3D = %Desk.find_child("CarpentersPencil", true, false)
	pencil.position = Vector3(3.35, .124, 2.84)
	pencil.rotation.y = deg_to_rad(-23.0)

	var survey: Node3D = %Desk.find_child("Survey", true, false)
	_sheet = survey.find_child("FoldingMap", true, false)
	_fold.shader = preload("res://src/ui/field_book_fold.gdshader")
	_fold.set_shader_parameter("survey", preload("res://assets/field_desk/panorama/field_survey.webp"))
	_sheet.reparent(_book, false)
	_sheet.position = Vector3(0, .274, 0)
	_sheet.rotation = Vector3.ZERO
	_sheet.material_override = _fold
	_sheet.custom_aabb = AABB(Vector3(-4.25, -.2, -3.2), Vector3(8.5, 3.4, 6.4))
	survey.hide()
	_dress_table()
	_font.font_names = PackedStringArray(["Songti SC", "Noto Serif CJK SC", "SimSun"])
	_add_pastedown(copy.stamp)
	var photo: Node3D = _cover.find_child("ContactPrint", true, false)
	_print(photo, copy.photograph, Vector3(0, .014, .775), .0019, Color("5c5146"))
	_cue = _print(_cover, copy.open, Vector3(1.92, .081, 1.94), .0044, Color("ddcda0"))
	accessibility_name = copy.open
	focus_entered.connect(_update_cue.bind(true))
	focus_exited.connect(_update_cue.bind(false))
	mouse_exited.connect(_update_cue.bind(false))
	resized.connect(_resize_pose)
	visibility_changed.connect(_sync_visibility)
	reset_cover()
	_sync_visibility()


func _dress_table() -> void:
	var planks := %Desk.find_children("ElmPlank*", "MeshInstance3D", true, false)
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/ui/field_book_wood.gdshader")
	var stock: StandardMaterial3D = planks[0].get_active_material(0)
	material.set_shader_parameter("grain", stock.albedo_texture)
	for plank: MeshInstance3D in planks:
		plank.material_override = material


func _add_pastedown(stamp_text: String) -> void:
	# Cut a matching lining from a leaf of the imported paper stack and glue it
	# to the inside face. It travels with the board throughout the turn.
	var lining := %Desk.find_child("Loose sheet 0", true, false) as MeshInstance3D
	lining.reparent(_cover, false)
	lining.position = Vector3(1.91, -.056, 0)
	lining.rotation = Vector3(0, 0, PI)
	lining.scale = Vector3(.451, .30, .932)
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://src/ui/field_book_paper.gdshader")
	lining.material_override = paper
	var flyleaf := %Desk.find_child("Loose sheet 1", true, false) as MeshInstance3D
	flyleaf.reparent(_book, false)
	flyleaf.position = Vector3(0, .260, 0)
	flyleaf.rotation = Vector3.ZERO
	flyleaf.scale = Vector3(.44, .24, .925)
	flyleaf.material_override = paper
	var chop := _print(_cover, stamp_text, Vector3(2.86, -.067, 1.96), .0040, Color("a65c47"))
	chop.basis = Basis(Vector3.BACK, PI) * chop.basis


func _print(parent: Node3D, words: String, at: Vector3, pixel: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.text = words
	label.font_size = 52
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = ink
	label.double_sided = false
	label.rotation.x = -PI * 0.5
	label.position = at
	parent.add_child(label)
	return label


func _sync_visibility() -> void:
	%Stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if not is_visible_in_tree():
		_pressed = false
		if has_focus():
			release_focus()
		if _turn:
			_turn.kill()


func _resize_pose() -> void:
	if is_instance_valid(_sheet):
		set_opening_progress(opening_progress)


func set_opening_progress(fraction: float) -> void:
	opening_progress = clampf(fraction, 0.0, 1.0)
	var t := opening_progress
	_cover.rotation.z = deg_to_rad(183.0) * smoothstep(0.0, .63, t)
	_sheet.visible = t > .028
	_fold.set_shader_parameter("right_fold", lerpf(PI - .003, 0.0, smoothstep(.34, .77, t)))
	_fold.set_shader_parameter("left_fold", lerpf(PI - .003, 0.0, smoothstep(.46, .88, t)))
	_fold.set_shader_parameter("flat_print", smoothstep(.82, 1.0, t))

	# At the hand-off the full survey occupies exactly the same screen rectangle
	# as the living map. The toolbar lives in the remaining strip below it.
	var h := maxf(size.y, 1.0)
	var aspect := maxf(size.x, 1.0) / h
	var final_rect := SurveyLayout.sheet_rect(size)
	var units_per_pixel := PAPER_HEIGHT / final_rect.size.y
	var final_size := h * units_per_pixel
	var final_offset := (size * .5 - final_rect.get_center()) * units_per_pixel
	var full_width := final_rect.size.x * units_per_pixel
	var sheet_width := lerpf(minf(full_width, 10.5), full_width, smoothstep(.58, .98, t))
	var depth_scale := lerpf(sheet_width / 8.33, .02, smoothstep(.84, 1.0, t))
	_sheet.scale = Vector3(sheet_width / 8.33, depth_scale, PAPER_HEIGHT / 6.13)
	# Lift the unfolding sheet above the pastedown at the spine's highest point.
	_sheet.position.y = lerpf(.285, .365, smoothstep(.37, .78, t))
	var spread := smoothstep(.14, .49, t)
	var push := smoothstep(.46, 1.0, t)
	var look := Vector3(.12, .20, -.14).lerp(Vector3(-.92, .36, -.06), spread)
	look = look.lerp(Vector3(final_offset.x, _sheet.position.y, final_offset.y), push)
	var target := _book.to_global(look)
	var offset := Vector3(.36, 11.75, 5.3).lerp(Vector3(-.22, 12.0, 3.15), spread)
	offset = offset.lerp(Vector3.UP * 12.0, push)
	var cam: Camera3D = %Camera
	cam.position = target + offset
	var up := Vector3.FORWARD.lerp(_book.global_basis * Vector3.FORWARD, push).normalized()
	cam.look_at(target, up)
	var closed_size := maxf(6.38, 5.02 / aspect)
	var spread_size := maxf(6.86, 8.8 / aspect)
	cam.size = lerpf(lerpf(closed_size, spread_size, spread), final_size, push)


func reset_cover() -> void:
	if _turn:
		_turn.kill()
	_turn = null
	_requested = false
	_pressed = false
	set_opening_progress(0.0)
	_update_cue(false)


func play_open(reduced_motion: bool) -> void:
	if not is_visible_in_tree() or opening_progress >= 1.0 or (_turn and _turn.is_running()):
		return
	_requested = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_turn = create_tween()
	if reduced_motion:
		_turn.tween_interval(.10)
	else:
		_turn.tween_method(set_opening_progress, opening_progress, 1.0, OPEN_TIME * (1.0 - opening_progress))
	_turn.tween_callback(_finish)


func _finish() -> void:
	set_opening_progress(1.0)
	opened.emit()


func screen_point() -> Vector2:
	return get_global_transform_with_canvas() * _project(_jacket.to_global(_jacket.get_aabb().get_center()))


func _project(where: Vector3) -> Vector2:
	return %Camera.unproject_position(where) * size / Vector2(%Stage.size)


func _on_cover(point: Vector2) -> bool:
	var bounds := _jacket.get_aabb()
	var polygon := PackedVector2Array()
	for xz in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]:
		var p := bounds.position + Vector3(bounds.size.x * xz.x, bounds.size.y, bounds.size.z * xz.y)
		polygon.append(_project(_jacket.to_global(p)))
	return Geometry2D.is_point_in_polygon(point, polygon)


func _update_cue(highlight: bool) -> void:
	_cue.modulate = Color("ffedb6") if highlight else Color("ddcda0")
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if highlight and not _requested else Control.CURSOR_ARROW


func _request() -> void:
	if not _requested:
		_requested = true
		open_requested.emit()


func _gui_input(event: InputEvent) -> void:
	if _requested or not is_visible_in_tree() or not _jacket:
		return
	if event is InputEventMouseMotion:
		_update_cue(_on_cover(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press(event.pressed, event.position)
	elif event is InputEventScreenTouch:
		_press(event.pressed, event.position)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		_request()


func _press(down: bool, point: Vector2) -> void:
	if down:
		_pressed = _on_cover(point)
		_press_point = point
	elif _pressed:
		_pressed = false
		if _on_cover(point) and point.distance_to(_press_point) < 16.0:
			accept_event()
			_request()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and not _requested and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_request()
