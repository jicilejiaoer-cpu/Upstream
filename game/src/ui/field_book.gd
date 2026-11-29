extends Control
## The hardcover, its photograph and the survey are the original Blender meshes.
## The cover pivots at its binding. Two hinged leaves open out of the page block.

signal open_requested
signal index_requested
signal restart_requested
signal opened
signal registry_ready
signal registry_closed
signal registry_stamped
signal registry_leaf_turned

enum RegisterState { HIDDEN, BROWSING, STAMPING, TURNING_LEAF }

const COPY := "res://data/field_book.json"
const SITE_PHOTOGRAPH := "res://assets/field_desk/views/%s.webp"
const OPEN_TIME := 1.65
const PAPER_HEIGHT := 4.62
const SurveyLayout = preload("res://src/ui/field_survey_layout.gd")
const Register = preload("res://src/ui/field_book_register.gd")
const ReadingSlip = preload("res://src/ui/field_reading_slip.gd")

@export var site_print: ShaderMaterial
@onready var _restart_target: Button = %RestartTarget
@onready var _index_target: Button = %IndexTarget

var opening_progress := 0.0
var _book: Node3D
var _cover: Node3D
var _jacket: MeshInstance3D
var _sheet: MeshInstance3D
var _photo: MeshInstance3D
var _pencil: Node3D
var _caption: Label3D
var _cue: Label3D
var _slip: ReadingSlip
var _slip_rule: MeshInstance3D
var _restart_tag: MeshInstance3D
var _restart_ink: Label3D
var _main_rule: MeshInstance3D
var _restart_rule: MeshInstance3D
var _copy: Dictionary
var _enabled := true
var _has_history := false
var _hover := &""
var _touch := -1
var _fold := ShaderMaterial.new()
var _font := SystemFont.new()
var _turn: Tween
var _requested := false
var _pressed := &""
var _press_point := Vector2.ZERO
var _register: Register
var _register_state := RegisterState.HIDDEN
var _register_amount := 0.0
var _register_turn := 0.0
var _stamp_applied := false

func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string(COPY))
	_book = %Desk.find_child("Notebook", true, false)
	_cover = _book.find_child("FrontCover", true, false)
	_jacket = _cover.find_child("CoverPrint", true, false)
	_book.position = Vector3.ZERO
	_book.rotation.y = deg_to_rad(-8.0)
	_jacket.position.y += .015
	for label in ["EntryTicket", "JournalTab", "SettingsTab"]:
		_cover.find_child(label, true, false).hide()
	%Desk.find_child("TeaCup", true, false).position = Vector3(3.22, .008, -3.12)
	_pencil = %Desk.find_child("CarpentersPencil", true, false)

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
	_add_pastedown(_copy.stamp)
	var photo: Node3D = _cover.find_child("ContactPrint", true, false)
	_photo = photo.find_child("ContactImage", true, false)
	_caption = _print(photo, _copy.photograph, Vector3(0, .014, .775), .0019, Color("5c5146"))
	_make_bookmarks()
	_caption.font = _slip.handwriting_font
	_caption.pixel_size = .0021
	_caption.rotate_y(deg_to_rad(-.65))
	focus_entered.connect(_show_focus)
	focus_exited.connect(_show_focus)
	_restart_target.focus_entered.connect(_show_focus)
	_restart_target.focus_exited.connect(_show_focus)
	_restart_target.pressed.connect(_request_restart)
	_index_target.focus_entered.connect(_show_focus)
	_index_target.focus_exited.connect(_show_focus)
	_index_target.pressed.connect(_request_index)
	mouse_exited.connect(_set_hover.bind(&""))
	refresh_progress(false, "", 0, 7)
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
	# In a portrait frame the camera sees past the first eleven boards.
	var edge: MeshInstance3D = planks[0]
	for direction in [-1, 1]:
		for row in range(6, 12):
			var extension := MeshInstance3D.new()
			extension.mesh = edge.mesh
			edge.get_parent().add_child(extension)
			extension.transform = edge.transform
			extension.position.z = float(direction * row) * 1.24
			extension.material_override = material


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


func _make_bookmarks() -> void:
	_cue = _print(_cover, "", Vector3(1.92, .086, 1.94), .0045, Color("e8d9af"))
	_slip = ReadingSlip.new()
	_cue.font = _slip.handwriting_font
	_slip.name = "ReadingSlip"
	%Desk.add_child(_slip)
	_slip_rule = _rule(_slip, 1.10, Color("934633"))
	_slip_rule.position = Vector3(-.61, .048, 1.706)
	_restart_tag = _cover.find_child("SettingsTab", true, false) as MeshInstance3D
	_restart_tag.position = Vector3(2.71, .087, 2.18)
	_restart_tag.rotation.y = deg_to_rad(-3.0)
	_restart_tag.scale.z = 1.18
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = preload("res://assets/field_desk/panorama/rag_paper.webp")
	paper.albedo_color = Color("ece5d2")
	paper.roughness = 0.98
	_restart_tag.material_override = paper
	_restart_ink = _print(_restart_tag, _copy.restart, Vector3(0, .023, 0), .0035, Color("483a2b"))
	_restart_ink.font = _slip.handwriting_font
	_restart_ink.scale.y = 1.0 / _restart_tag.scale.z
	_main_rule = _rule(_cover, 0.99, Color("e9dba8"))
	_restart_rule = _rule(_restart_tag, .91, Color("895137"))
	_restart_rule.position = Vector3(0, .027, .150)


func _rule(parent: Node3D, width: float, ink: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = Vector3(width, .002, .012)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = ink
	var line := MeshInstance3D.new()
	line.mesh = shape
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
	return line


func refresh_progress(opened_before: bool, site_name: String, visited_count: int, total: int, site_id: String = "") -> void:
	_has_history = opened_before or visited_count > 0 or not site_name.is_empty()
	_cue.text = _copy.open
	accessibility_name = _copy["continue"] if _has_history else _copy.open
	if visited_count > 0 or not site_name.is_empty():
		var count_note: String = _copy.complete if total > 0 and visited_count >= total else _copy.count % [visited_count, total]
		accessibility_description = "%s　 · 　%s" % [_copy.site_note % site_name, count_note] if not site_name.is_empty() else count_note
	else:
		accessibility_description = _copy.map_note if _has_history else ""
	_slip.configure(site_name, visited_count, total)
	_set_photograph(site_id if visited_count > 0 else "", site_name)
	_cue.position = Vector3(1.15, .086, 2.18) if _has_history else Vector3(1.92, .086, 1.94)
	_main_rule.position = _cue.position + Vector3(0, .004, .185)
	_restart_tag.visible = _has_history
	_restart_target.visible = _has_history
	_restart_target.accessibility_name = _copy.restart
	_index_target.visible = _has_history
	_index_target.accessibility_name = _copy.open
	focus_next = get_path_to(_index_target) if _has_history else NodePath(".")
	focus_previous = get_path_to(_restart_target) if _has_history else NodePath(".")
	_resize_pose()
	set_input_enabled(_enabled)


func _set_photograph(site_id: String, site_name: String) -> void:
	var texture: Texture2D
	if not site_name.is_empty() and site_id.is_valid_identifier():
		var path := SITE_PHOTOGRAPH % site_id
		if ResourceLoader.exists(path, "Texture2D"):
			texture = load(path) as Texture2D
	site_print.set_shader_parameter("photograph", texture)
	_photo.material_override = site_print if texture else null
	_caption.text = _copy.site_photograph % site_name if texture else _copy.photograph


func set_input_enabled(value: bool) -> void:
	_enabled = value
	_pressed = &""
	_touch = -1
	_hover = &""
	focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
	_restart_target.focus_mode = Control.FOCUS_ALL if value and _has_history else Control.FOCUS_NONE
	_index_target.focus_mode = _restart_target.focus_mode
	_show_focus()


func link_cover_action(action: Button) -> void:
	# The projected book, its two bookmarks, and the volume index share one Tab ring.
	var last: Control = _restart_target if _has_history else self
	last.focus_next = last.get_path_to(action)
	action.focus_previous = action.get_path_to(last)
	action.focus_next = action.get_path_to(self)
	focus_previous = get_path_to(action)


func focus_default() -> void:
	if _enabled and is_visible_in_tree():
		grab_focus()


func focus_restart() -> void:
	if _enabled and _has_history and is_visible_in_tree():
		_restart_target.grab_focus()
	else:
		focus_default()


func _sync_visibility() -> void:
	%Stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if not is_visible_in_tree():
		_touch = -1
		_pressed = &""
		if has_focus():
			release_focus()
		if _turn:
			_turn.kill()


func _resize_pose() -> void:
	if not is_instance_valid(_sheet):
		return
	if _register_state == RegisterState.TURNING_LEAF:
		_turn_registry_page(_register_turn)
	elif _register_state != RegisterState.HIDDEN:
		_pose_registry(_register_amount)
	else:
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
	var portrait := aspect < .95
	var closed_look := Vector3(.12, .20, -.14)
	if _has_history:
		closed_look = Vector3(.63, .20, 2.12) if portrait else Vector3(1.54, .20, -.03)
	var look := closed_look.lerp(Vector3(-.92, .36, -.06), spread)
	look = look.lerp(Vector3(final_offset.x, _sheet.position.y, final_offset.y), push)
	var target := _book.to_global(look)
	var offset := Vector3(.36, 11.75, 5.3).lerp(Vector3(-.22, 12.0, 3.15), spread)
	offset = offset.lerp(Vector3.UP * 12.0, push)
	var cam: Camera3D = %Camera
	cam.position = target + offset
	var up := Vector3.FORWARD.lerp(_book.global_basis * Vector3.FORWARD, push).normalized()
	cam.look_at(target, up)
	var closed_size := maxf(6.38, 5.02 / aspect)
	if _has_history:
		closed_size = maxf(10.30, 6.25 / aspect) if portrait else maxf(6.55, 8.12 / aspect)
	var spread_size := maxf(6.86, 8.8 / aspect)
	cam.size = lerpf(lerpf(closed_size, spread_size, spread), final_size, push)
	_position_slip(smoothstep(0.0, .32, t))
	_place_restart_focus()


func _position_slip(away: float) -> void:
	var portrait := size.x < .95 * size.y
	var pencil_beside_slip := _has_history and not portrait
	_pencil.position = Vector3(5.95, .124, 1.83) if pencil_beside_slip else Vector3(3.35, .124, 2.84)
	_pencil.rotation.y = deg_to_rad(64.0 if pencil_beside_slip else -23.0)
	_slip.visible = _has_history and away < .995
	if not _slip.visible:
		return
	var rest := Vector3(2.04, .019, 5.01) if portrait else Vector3(3.70, .019, .08)
	var slide := Vector3(3.5, .012, 2.55 if portrait else .36)
	var yaw := deg_to_rad(7.0)
	_slip.global_transform = _book.global_transform * Transform3D(Basis(Vector3.UP, yaw + .1 * away), rest + slide * away)


func _place_restart_focus() -> void:
	if _restart_tag != null and _has_history:
		var rect := _projected_rect(_restart_tag)
		_restart_target.position = rect.position
		_restart_target.size = rect.size
		_index_target.position = _project(_cue.global_position) - rect.size * .5
		_index_target.size = rect.size


func reset_cover() -> void:
	if _turn:
		_turn.kill()
	_turn = null
	_requested = false
	_register_state = RegisterState.HIDDEN
	if _register:
		_register.set_active(false)
	_touch = -1
	_pressed = &""
	set_opening_progress(0.0)
	_set_hover(&"")


func play_open(reduced_motion: bool) -> void:
	if _register_state == RegisterState.BROWSING:
		_leave_register(reduced_motion)
		return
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
	_register_state = RegisterState.HIDDEN
	if _register:
		_register.set_active(false)
	set_opening_progress(1.0)
	opened.emit()


func _ensure_register() -> void:
	if not _register:
		_register = Register.new()
		_register.name = "BoundRegister"
		_book.add_child(_register)
		_register.setup(_cover, _font, _slip.handwriting_font)


func set_registry_record(location_line: String, has_visits: bool, scope_line: String = "") -> void:
	_ensure_register()
	_register.set_record(location_line, has_visits, scope_line)


func set_registry_error(message: String) -> void:
	_ensure_register()
	_register.set_error(message)


func set_registry_focus(id: String) -> void:
	if _register:
		_register.focus_action(id)


func registry_point(id: String) -> Vector2:
	if not _register or id not in ["keep", "start"]:
		return Vector2(-1, -1)
	return get_global_transform_with_canvas() * _project(_register.action_position(id))


func registry_hit(local_point: Vector2) -> String:
	if _register_state != RegisterState.BROWSING or _register_amount < 1.0:
		return ""
	for id in ["keep", "start"]:
		var polygon := PackedVector2Array()
		for p in _register.bounds(id):
			polygon.append(_project(p))
		if Geometry2D.is_point_in_polygon(local_point, polygon):
			return id
	var stamp := PackedVector2Array()
	for p in _register.seal_bounds():
		stamp.append(_project(p))
	return "start" if Geometry2D.is_point_in_polygon(local_point, Geometry2D.convex_hull(stamp)) else ""


func show_registry(reduced_motion: bool) -> void:
	if _register_state != RegisterState.HIDDEN:
		return
	_ensure_register()
	_register.reset()
	_register.set_active(true)
	_register_state = RegisterState.BROWSING
	_requested = true
	_show_focus()
	_turn = create_tween()
	if reduced_motion:
		_pose_registry(1.0)
	else:
		_turn.tween_method(_pose_registry, 0.0, 1.0, .65)
	_turn.tween_callback(registry_ready.emit)


func close_registry(reduced_motion: bool) -> void:
	if _register_state != RegisterState.BROWSING:
		return
	if _turn:
		_turn.kill()
	_turn = create_tween()
	if not reduced_motion:
		_turn.tween_method(_pose_registry, _register_amount, 0.0, .55 * _register_amount)
	_turn.tween_callback(_finish_registry_close)


func _finish_registry_close() -> void:
	_register.set_active(false)
	_register_state = RegisterState.HIDDEN
	_requested = false
	set_opening_progress(0.0)
	_show_focus()
	registry_closed.emit()


func _registry_camera() -> Transform3D:
	var target := _book.to_global(Vector3(-1.88, .29, -.02))
	var offset := _book.global_basis * Vector3(.10, 13.5, 2.35)
	var up := _book.global_basis * Vector3.FORWARD
	return Transform3D(Basis.IDENTITY, target + offset).looking_at(target, up)


func _registry_camera_size() -> float:
	return maxf(6.50, 7.99 / maxf(size.aspect(), .05))


func _pose_registry(t: float) -> void:
	_register_amount = t
	_register.fit_text(size.x < .95 * size.y)
	set_opening_progress(0.0)
	_position_slip(smoothstep(0.0, .50, t))
	_sheet.hide()
	var f := smoothstep(0.0, 1.0, t)
	_cover.rotation.z = (PI - .012) * f
	var cam: Camera3D = %Camera
	cam.global_transform = cam.global_transform.interpolate_with(_registry_camera(), f)
	cam.size = lerpf(cam.size, _registry_camera_size(), f)


func _leave_register(reduced_motion: bool) -> void:
	if _turn:
		_turn.kill()
	_requested = true
	_register.focus_action("")
	_register_state = RegisterState.STAMPING
	_stamp_applied = false
	_turn = create_tween()
	if reduced_motion:
		_turn.tween_callback(_stamp_registry.bind(1.0))
		_turn.tween_callback(_turn_registry_page.bind(1.0))
	else:
		_turn.tween_method(_stamp_registry, 0.0, 1.0, .71)
		_turn.tween_method(_turn_registry_page, 0.0, 1.0, 1.18)
	_turn.tween_callback(_finish)


func _stamp_registry(t: float) -> void:
	_register.stamp(t)
	if t >= .61 and not _stamp_applied:
		_stamp_applied = true
		registry_stamped.emit()


func _turn_registry_page(t: float) -> void:
	if _register_state != RegisterState.TURNING_LEAF:
		_register_state = RegisterState.TURNING_LEAF
		registry_leaf_turned.emit()
	_register_turn = t
	var unfold := smoothstep(.28, 1.0, t)
	set_opening_progress(lerpf(.31, 1.0, unfold))
	_sheet.visible = t > .01
	_cover.rotation.z = lerpf(PI - .012, deg_to_rad(183.0), unfold)
	_register.turn_leaf(t)
	_register.set_active(t < .83)
	var cam: Camera3D = %Camera
	var blend := smoothstep(.12, .85, t)
	cam.global_transform = _registry_camera().interpolate_with(cam.global_transform, blend)
	cam.size = lerpf(_registry_camera_size(), cam.size, blend)


func screen_point() -> Vector2:
	if _has_history:
		return get_global_transform_with_canvas() * _project(_slip.global_position)
	return index_point()


func index_point() -> Vector2:
	return get_global_transform_with_canvas() * _project(_cue.global_position)


func restart_point() -> Vector2:
	if not _has_history:
		return Vector2(-1, -1)
	return get_global_transform_with_canvas() * _project(_restart_ink.global_position)


func _project(where: Vector3) -> Vector2:
	return %Camera.unproject_position(where) * size / Vector2(%Stage.size)


func _outline(mesh: MeshInstance3D) -> PackedVector2Array:
	var bounds := mesh.get_aabb()
	var polygon := PackedVector2Array()
	for corner in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]:
		var p := bounds.position + Vector3(bounds.size.x * corner.x, bounds.size.y, bounds.size.z * corner.y)
		polygon.append(_project(mesh.to_global(p)))
	return polygon


func _projected_rect(mesh: MeshInstance3D) -> Rect2:
	var poly := _outline(mesh)
	var rect := Rect2(poly[0], Vector2.ZERO)
	for pt in poly:
		rect = rect.expand(pt)
	return rect


func _hit(point: Vector2) -> StringName:
	if _slip.visible:
		var paper := PackedVector2Array()
		for p in [Vector3(-1.5, .02, -2.2), Vector3(1.5, .02, -2.2), Vector3(1.5, .02, 2.2), Vector3(-1.5, .02, 2.2)]:
			paper.append(_project(_slip.to_global(p)))
		if Geometry2D.is_point_in_polygon(point, paper) and not Geometry2D.is_point_in_polygon(point, _outline(_jacket)):
			return &"open"
	if _has_history and Geometry2D.is_point_in_polygon(point, _outline(_restart_tag)):
		return &"restart"
	if Geometry2D.is_point_in_polygon(point, _outline(_jacket)):
		return &"index" if _has_history else &"open"
	return &""


func _set_hover(target: StringName) -> void:
	_hover = target
	_show_focus()


func _show_focus() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_restart_target) or not is_instance_valid(_main_rule):
		return
	var highlight := _hover
	if highlight == &"":
		if _restart_target.has_focus():
			highlight = &"restart"
		elif _index_target.has_focus():
			highlight = &"index"
		elif has_focus():
			highlight = &"open"
	var closed := _enabled and not _requested and opening_progress <= 0.0
	_main_rule.visible = closed and (highlight == &"index" or (highlight == &"open" and not _has_history))
	_slip_rule.visible = closed and _has_history and highlight == &"open"
	_restart_rule.visible = closed and highlight == &"restart"
	_cue.modulate = Color("fff0bf") if _main_rule.visible else Color("e8d9af")
	_restart_ink.modulate = Color("823f2d") if _restart_rule.visible else Color("483a2b")
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if closed and _hover != &"" else Control.CURSOR_ARROW


func _request() -> void:
	if _enabled and not _requested:
		_requested = true
		_show_focus()
		open_requested.emit()


func _request_restart() -> void:
	if _enabled and _has_history and not _requested:
		focus_restart()
		restart_requested.emit()


func _request_index() -> void:
	if _enabled and _has_history and not _requested:
		_requested = true
		_show_focus()
		index_requested.emit()


func _gui_input(event: InputEvent) -> void:
	if not _enabled or _requested or not is_visible_in_tree() or not _jacket:
		return
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_set_hover(_hit(event.position))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		_press(event.pressed, event.position)
	elif event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			_touch = event.index
			_press(true, event.position)
		elif not event.pressed and _touch == event.index:
			_touch = -1
			_press(false, event.position)
	elif has_focus() and event.is_action_pressed("ui_accept"):
		accept_event()
		_request()


func _press(down: bool, point: Vector2) -> void:
	var target := _hit(point)
	if down:
		_pressed = target
		_press_point = point
		return
	var same := target == _pressed and point.distance_to(_press_point) < 16.0
	_pressed = &""
	if same and target != &"":
		accept_event()
		if target == &"restart":
			_request_restart()
		elif target == &"index":
			_request_index()
		else:
			_request()
