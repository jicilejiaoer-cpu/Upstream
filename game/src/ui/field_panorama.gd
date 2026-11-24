extends Control
## The survey has its own orthographic world, independent of the book and its camera.

signal chosen(id: String)

const SurveyLayout = preload("res://src/ui/field_survey_layout.gd")
const DESK := "res://assets/field_desk/writing_desk.glb"
const SURVEY_PRINT = preload("res://assets/field_desk/panorama/field_survey.webp")
const PAPER_WIDTH := 8.33
const PAPER_HEIGHT := 6.13

@onready var _screen: SubViewportContainer = $Screen
@onready var _viewport: SubViewport = $Screen/Viewport
@onready var _camera: Camera3D = $Screen/Viewport/Stage/Camera
@onready var _survey: Node3D = $Screen/Viewport/Stage/Survey
var _sites: Dictionary = {}
var _tickets: Dictionary[String, MeshInstance3D] = {}
var _focus: Dictionary[String, Button] = {}
var _index: Dictionary[String, Button] = {}
var _stamps: Dictionary[String, Label] = {}
var _actions: Dictionary[String, Button] = {}
var _copy: Dictionary
var _compact := false
var _hover := ""
var _pressed := ""
var _touch := -1
var _down := Vector2.ZERO
var _blank := StyleBoxEmpty.new()
var _underline := StyleBoxFlat.new()


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_panorama.json"))
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	for site: Dictionary in atlas.sites:
		_sites[site.id] = site
	_actions = {"enter": %Enter, "journal": %Journal, "settings": %Settings, "close": %Close}
	for id: String in _actions:
		_actions[id].text = _copy[id]
		_actions[id].pressed.connect(_choose.bind(id, _actions[id]))
	_underline.bg_color = Color("aa583219")
	_underline.border_color = Color("91442f")
	_underline.border_width_bottom = 2
	_build_survey()
	resized.connect(_layout)
	_viewport.size_changed.connect(_place_signs.call_deferred)
	visibility_changed.connect(_refresh_visibility)
	mouse_exited.connect(_highlight.bind(""))
	_layout()
	_refresh_visibility()


func _build_survey() -> void:
	# Retain only the artist-authored map, its seven curved slips, and their brass pins.
	var source := (load(DESK) as PackedScene).instantiate()
	var original := source.find_child("Survey", true, false)
	for child in original.get_children():
		var id := String(child.name)
		if id == "FoldingMap" or id.begins_with("Ticket_") or id.begins_with("Pin "):
			child.owner = null
			original.remove_child(child)
			_survey.add_child(child)
	source.free()
	var sheet := _survey.get_node("FoldingMap") as MeshInstance3D
	var print_mat := StandardMaterial3D.new()
	print_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	print_mat.albedo_texture = SURVEY_PRINT
	sheet.material_override = print_mat
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color("52493666")
	for id: String in _sites:
		var slip := _survey.get_node("Ticket_" + id) as MeshInstance3D
		_tickets[id] = slip
		var bounds := slip.get_aabb()
		var ink := slip.get_active_material(0).duplicate() as StandardMaterial3D
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		slip.material_override = ink
		var shadow := MeshInstance3D.new()
		shadow.mesh = slip.mesh
		shadow.material_override = shadow_mat
		shadow.position = slip.position + Vector3(0.013, -0.009, 0.02)
		_survey.add_child(shadow)
		var area := Area3D.new()
		area.set_meta(&"site", id)
		var shape := BoxShape3D.new()
		# Both the slip and the architectural drawing directly above it lead to the site.
		shape.size = Vector3(maxf(bounds.size.x, 0.90), 0.07, bounds.size.z + 0.39)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = bounds.get_center() - Vector3(0, 0, 0.19)
		area.add_child(collision)
		slip.add_child(area)
		_add_controls(id)


func _add_controls(id: String) -> void:
	var sign := Button.new()
	sign.name = "Focus" + id.to_pascal_case()
	sign.accessibility_name = _sites[id].name
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state in ["normal", "hover", "pressed"]:
		sign.add_theme_stylebox_override(state, _blank)
	sign.add_theme_stylebox_override("focus", _underline)
	$Signs.add_child(sign)
	sign.pressed.connect(_choose.bind(id, sign))
	_focus[id] = sign
	var link := Button.new()
	link.text = _sites[id].name
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	$Index.add_child(link)
	link.pressed.connect(_choose.bind(id, link))
	_index[id] = link


func show_map() -> void:
	show()
	_refresh_visibility()
	%Enter.grab_focus()


func _refresh_visibility() -> void:
	var active := is_visible_in_tree()
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if not active:
		_pressed = ""
		_touch = -1
		_highlight("")
		return
	%Enter.text = _copy["continue"] if not OldVisit.last_site.is_empty() else _copy.enter
	for id: String in _sites:
		var visited := OldVisit.is_visited(id)
		if visited and not _stamps.has(id):
			_add_stamp(id)
		if _stamps.has(id):
			_stamps[id].visible = visited
			_index[id].get_node("Visit").visible = visited
		var name_and_status: String = _sites[id].name
		if visited:
			name_and_status += "　" + String(_copy.visited)
		_focus[id].accessibility_name = name_and_status
		_index[id].accessibility_name = name_and_status
	_layout()


func _add_stamp(id: String) -> void:
	var stamp := Label.new()
	stamp.name = "Visit" + id.to_pascal_case()
	stamp.text = _copy.visited
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.rotation = -0.055
	stamp.add_theme_color_override("font_color", Color("8b382b"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("e1d4b5ec")
	box.border_color = Color("9c4532")
	box.set_border_width_all(1)
	box.content_margin_left = 3
	box.content_margin_right = 3
	stamp.add_theme_stylebox_override("normal", box)
	$Signs.add_child(stamp)
	_stamps[id] = stamp
	var index_stamp := stamp.duplicate() as Label
	index_stamp.name = "Visit"
	var index_border := box.duplicate() as StyleBoxFlat
	index_border.set_border_width_all(2)
	index_stamp.add_theme_stylebox_override("normal", index_border)
	_index[id].add_child(index_stamp)
	index_stamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	index_stamp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	index_stamp.offset_right = -12


func sheet_rect() -> Rect2:
	var rect := SurveyLayout.sheet_rect(size)
	return Rect2(global_position + rect.position, rect.size)


func _layout() -> void:
	if not is_node_ready():
		return
	var rect := sheet_rect()
	_screen.position = rect.position - global_position
	_screen.size = rect.size
	_survey.scale.x = rect.size.aspect() * PAPER_HEIGHT / PAPER_WIDTH
	_compact = SurveyLayout.has_site_index(size)
	$Footer.position = Vector2(0, size.y - SurveyLayout.footer_height(size))
	$Footer.size = Vector2(size.x, SurveyLayout.footer_height(size))
	var text_size := int(clampf(size.x * 0.034, 16.0, 44.0)) if _compact else 19
	var inset := minf(size.x * 0.035, 36.0)
	$Footer/Actions.offset_left = inset
	$Footer/Actions.offset_right = -inset
	for button: Button in _actions.values():
		button.add_theme_font_size_override("font_size", text_size)
		button.custom_minimum_size.y = SurveyLayout.index_row_height(size) if _compact else 44.0
	$Index.visible = _compact
	if _compact:
		for button: Button in _index.values():
			button.add_theme_font_size_override("font_size", text_size)
			button.custom_minimum_size.y = SurveyLayout.index_row_height(size)
			var stamp := button.get_node_or_null("Visit") as Label
			if stamp:
				stamp.add_theme_font_size_override("font_size", roundi(text_size * 0.77))
		$Index.size = Vector2(size.x - 2.0 * inset, $Index.get_combined_minimum_size().y)
		var space: float = $Footer.position.y - rect.size.y
		$Index.position = Vector2(inset, rect.size.y + maxf(4.0, (space - $Index.size.y) * 0.48))
	for id: String in _focus:
		_focus[id].focus_mode = Control.FOCUS_NONE if _compact else Control.FOCUS_ALL
	_place_signs()
	_link_focus()


func _place_signs() -> void:
	for id: String in _focus:
		var rect := item_rect(id)
		_focus[id].position = rect.position - global_position
		_focus[id].size = rect.size
		if _stamps.has(id):
			var stamp := _stamps[id]
			stamp.add_theme_font_size_override("font_size", roundi(clampf(rect.size.y * 0.59, 10.0, 22.0)))
			stamp.reset_size()
			stamp.position = _focus[id].position + Vector2(rect.size.x - 2.0, -stamp.size.y * 0.50)


func _link_focus() -> void:
	var order: Array[Button] = [%Enter]
	for id: String in _sites:
		order.append(_index[id] if _compact else _focus[id])
	order.append_array([%Journal, %Settings, %Close])
	for i in order.size():
		var b := order[i]
		b.focus_next = b.get_path_to(order[(i + 1) % order.size()])
		b.focus_previous = b.get_path_to(order[posmod(i - 1, order.size())])


func item_rect(id: String) -> Rect2:
	if _actions.has(id):
		return _actions[id].get_global_rect()
	if not _tickets.has(id):
		return Rect2()
	var ticket := _tickets[id]
	var bounds := ticket.get_aabb()
	var rect := Rect2(_camera.unproject_position(ticket.to_global(bounds.position)), Vector2.ZERO)
	for i in 8:
		rect = rect.expand(_camera.unproject_position(ticket.to_global(bounds.get_endpoint(i))))
	return Rect2(_screen.global_position + rect.position, rect.size)


func screen_point(id: String) -> Vector2:
	return item_rect(id).get_center()


func _pick(point: Vector2) -> String:
	var local := point - _screen.position
	if not Rect2(Vector2.ZERO, _screen.size).has_point(local):
		return ""
	var ray_from := _camera.project_ray_origin(local)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + _camera.project_ray_normal(local) * _camera.far)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return str(hit.collider.get_meta(&"site")) if not hit.is_empty() else ""


func _highlight(id: String) -> void:
	if _hover == id:
		return
	if _focus.has(_hover):
		_focus[_hover].add_theme_stylebox_override("normal", _blank)
	_hover = id
	if _focus.has(id):
		_focus[id].add_theme_stylebox_override("normal", _underline)
	mouse_default_cursor_shape = Control.CURSOR_ARROW if id.is_empty() else Control.CURSOR_POINTING_HAND


func _choose(id: String, opener: Button) -> void:
	opener.grab_focus()
	chosen.emit(id)


func _pointer(point: Vector2, pressed: bool) -> void:
	var id := _pick(point)
	if pressed:
		_pressed = id
		_down = point
	elif id != "" and id == _pressed and point.distance_to(_down) < 14.0:
		_pressed = ""
		_choose(id, _index[id] if _compact else _focus[id])
	else:
		_pressed = ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_highlight(_pick(event.position))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(event.position, event.pressed)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			_touch = event.index
			_pointer(event.position, true)
		elif not event.pressed and event.index == _touch:
			_touch = -1
			_pointer(event.position, false)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		get_viewport().set_input_as_handled()
		chosen.emit("close")
