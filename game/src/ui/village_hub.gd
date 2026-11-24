extends Control
## The printed sheet, loose slips and book cover are parts of the imported Blender desk.
## Mouse/touch hit physical Areas. Focusable controls follow their projected positions.

const VIEWS := "res://assets/field_desk/views/%s.webp"
const FILM := "res://assets/field_desk/desk_open.ogv"
const CONTACT := preload("res://src/ui/desk_contact.gdshader")
const COVER_NODES := {"enter": "EntryTicket", "journal": "JournalTab", "settings": "SettingsTab", "photo": "ContactImage", "map": "FoldingMap"}

static var opening_seen := false
var _copy: Dictionary
var _sites: Dictionary = {}
var _pieces: Dictionary[String, MeshInstance3D] = {}
var _buttons: Dictionary[String, Button] = {}
var _rest: Dictionary[String, Vector3] = {}
var _selected := ""
var _hover := ""
var _pressed := ""
var _press_at := Vector2.ZERO
var _map_close := false
var _zoom := 0.0
var _cover: Node3D
var _card: Node3D
var _caption: Label3D
var _map_hint: Label3D
var _photo_ink := ShaderMaterial.new()
var _original_print: Material
var _font := SystemFont.new()
var _focus_wire: MeshInstance3D
var _pointer := Vector2.ZERO
var _parallax := Vector2.ZERO
var _menu_turn: Tween
@onready var camera: Camera3D = $DeskCamera
@onready var menu = $FieldMenu
@onready var arrival = $Arrival

func _ready() -> void:
	if "--market-day" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_desk.json"))
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	for site: Dictionary in atlas.sites:
		_sites[site.id] = site
	_font.font_names = PackedStringArray(["Songti SC","Noto Serif CJK SC","SimSun"])
	_photo_ink.shader = CONTACT
	for id: String in COVER_NODES:
		_bind_piece(id, COVER_NODES[id])
	for id: String in _sites:
		_bind_piece(id, "Ticket_" + id)
	_cover = $Tabletop.find_child("FrontCover", true, false)
	_card = $Tabletop.find_child("ContactPrint", true, false)
	_original_print = _pieces.photo.get_active_material(0)
	_caption = _label(_card, Vector3(0,.034,.770), 0.00243, Color("474638"))
	_map_hint = _label(_pieces.map, Vector3(1.0,.096,2.61), 0.0037, Color("655840"))
	_map_hint.text = _copy.map_hint
	for id: String in _sites:
		if OldVisit.is_visited(id):
			var ticket := _pieces[id]
			var half := ticket.get_aabb().size.x * .5
			var chop := _label(ticket, Vector3(half+.157,.037,0),.00265,Color("923f2d"))
			chop.text = _copy.visited
			chop.rotation.y += .10
	if not OldVisit.last_site.is_empty():
		var entry_mat := _pieces.enter.get_active_material(0).duplicate() as StandardMaterial3D
		entry_mat.albedo_texture = preload("res://assets/field_desk/continue.webp")
		_pieces.enter.material_override = entry_mat
		_buttons.enter.accessibility_name = _copy["continue"]
	_select(_default_site())
	$Opening/Skip.text = _copy.skip
	$Opening/Skip.pressed.connect(skip_opening)
	$Opening/Film.finished.connect(_dissolve_opening)
	menu.closed.connect(_close_menu)
	resized.connect(_fit_film)
	_fit_film()
	resized.connect(_pose_camera)
	var wood_light := ShaderMaterial.new()
	wood_light.shader = preload("res://src/ui/desk_wood.gdshader")
	wood_light.set_shader_parameter("baked_wood", preload("res://assets/field_desk/wood_light.webp"))
	for plank in $Tabletop.find_children("ElmPlank*", "MeshInstance3D", true, false):
		plank.material_override = wood_light
	_pose_camera()
	_buttons.enter.grab_focus()
	# Direct returns from the village or a book page retain the desk immediately.
	if not opening_seen and not EntryPreferences.reduced_motion and OldVisit.last_site.is_empty() and DisplayServer.get_name() != "headless":
		$Opening/Film.stream = load(FILM)
		if $Opening/Film.stream:
			$Opening.show()
			$Opening/Film.play()
			$Opening/Skip.grab_focus()
	opening_seen = true

func _default_site() -> String:
	return OldVisit.last_site if _sites.has(OldVisit.last_site) else "library"

func _label(parent: Node3D, where: Vector3, pixel: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.font_size = 44
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = ink
	label.rotation.x = -PI/2
	label.position = where
	parent.add_child(label)
	return label

func _bind_piece(id: String, node_name: String) -> void:
	var piece := $Tabletop.find_child(node_name, true, false) as MeshInstance3D
	_pieces[id] = piece
	_rest[id] = piece.position
	var bounds := piece.get_aabb()
	var area := Area3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	shape.size.y = .025
	var center := bounds.get_center()
	center.y = bounds.end.y
	if _sites.has(id):
		# The paper caption and the small architectural drawing above it share a stop.
		shape.size.x = maxf(shape.size.x, .91)
		shape.size.z += .43
		center.z -= .215
	if id == "map":
		shape.size.y = .014
		center.y = -.005
	collider.shape = shape
	collider.position = center
	area.add_child(collider)
	piece.add_child(area)
	area.set_meta(&"desk_item", id)

	var button := Button.new()
	button.name = id.to_pascal_case()
	button.accessibility_name = _sites[id].name if _sites.has(id) else str(_copy.get(id, _copy.enter))
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.modulate.a = 0
	button.focus_mode = Control.FOCUS_ALL
	button.size = Vector2(32,26)
	if id == "journal":
		button.add_to_group("village_journal_opener")
	$FocusTargets.add_child(button)
	button.focus_entered.connect(_focus_piece.bind(id))
	button.pressed.connect(activate_item.bind(id))
	_buttons[id] = button

func screen_point(id: String) -> Vector2:
	var piece := _pieces[id]
	if id == "map":
		return camera.unproject_position(_map_hint.global_position)
	return camera.unproject_position(piece.to_global(piece.get_aabb().get_center()))

func _image_rect(id: String) -> Rect2:
	var piece := _pieces[id]
	var bounds := piece.get_aabb()
	var rect := Rect2(camera.unproject_position(piece.to_global(bounds.position)),Vector2.ZERO)
	for i in 8:
		rect = rect.expand(camera.unproject_position(piece.to_global(bounds.get_endpoint(i))))
	return rect

func _blocked() -> bool:
	return menu.visible or arrival.busy or $Opening.visible

func _point_at(id: String) -> void:
	if _blocked():
		return
	_hover = id
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	if _sites.has(id):
		_select(id)
	_mark_focus(id)

func _point_out(id: String) -> void:
	if _hover != id:
		return
	_hover = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_mark_focus("")

func _focus_piece(id: String) -> void:
	if _blocked():
		return
	if _sites.has(id):
		_select(id)
	_mark_focus(id)

func _pick(point: Vector2) -> String:
	var origin := camera.project_ray_origin(point)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(point) * camera.far)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	return "" if hit.is_empty() else str(hit.collider.get_meta(&"desk_item", ""))

func _move_pointer(point: Vector2) -> void:
	_pointer = (point / get_viewport_rect().size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	var next := _pick(point)
	if next != _hover:
		_point_out(_hover)
		if not next.is_empty():
			_point_at(next)

func _click_piece(event: InputEventMouseButton) -> void:
	var id := _pick(event.position)
	if event.pressed:
		_pressed = id
		_press_at = event.position
	else:
		var activate := not id.is_empty() and id == _pressed and event.position.distance_to(_press_at) < 14
		_pressed = ""
		if activate:
			activate_item(id)

func _select(id: String) -> void:
	if id == _selected or not _sites.has(id):
		return
	_selected = id
	if id == "library":
		_pieces.photo.material_override = _original_print
	else:
		_photo_ink.set_shader_parameter("photograph", load(VIEWS % id))
		_pieces.photo.material_override = _photo_ink
	_caption.text = _sites[id].name
	_buttons.photo.accessibility_name = _sites[id].name

func activate_item(id: String) -> void:
	if _blocked() or not _pieces.has(id):
		return
	$Sound.turn_page()
	match id:
		"journal", "settings":
			_buttons[id].grab_focus()
			_mark_focus("")
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			if id == "journal":
				_turn_cover(.24)
				menu.open_journal()
			else:
				menu.open_settings()
		"map":
			_set_map_zoom(not _map_close)
		_:
			var target := id
			var origin := _image_rect("photo")
			if id == "enter":
				target = ""
				_select(_default_site())
			elif id == "photo":
				target = _selected
			else:
				_select(id)
				origin = _image_rect(id).grow(15.0)
			_mark_focus("")
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			arrival.travel(target, origin)

func _mark_focus(id: String) -> void:
	if _focus_wire:
		_focus_wire.hide()
	if id.is_empty() or id == "map" or not _pieces.has(id):
		return
	if not _focus_wire:
		_focus_wire = MeshInstance3D.new()
		add_child(_focus_wire)
	var piece := _pieces[id]
	var ext := piece.get_aabb()
	var y := ext.end.y+.012
	var left := ext.position.x-.025
	var right := ext.end.x+.025
	var top := ext.position.z-.025
	var bottom := ext.end.z+.025
	var pen := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("b78552")
	pen.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
	for pt in [Vector3(left,y,top),Vector3(right,y,top),Vector3(right,y,bottom),Vector3(left,y,bottom),Vector3(left,y,top)]:
		pen.surface_add_vertex(pt)
	pen.surface_end()
	_focus_wire.mesh = pen
	_focus_wire.global_transform = piece.global_transform
	_focus_wire.show()

func _turn_cover(angle: float) -> void:
	if _menu_turn:
		_menu_turn.kill()
	if EntryPreferences.reduced_motion:
		_cover.rotation.z = 0
		return
	_menu_turn = create_tween().set_trans(Tween.TRANS_SINE)
	_menu_turn.tween_property(_cover, "rotation:z", angle, .27)

func _close_menu() -> void:
	_turn_cover(0)
	_hover = ""

func skip_opening() -> void:
	if $Opening.visible:
		$Opening/Film.stop()
		_finish_opening()

func _fit_film() -> void:
	var frame_size := Vector2(1280, 800)
	var ratio := minf(size.x / frame_size.x, size.y / frame_size.y)
	var film_size := frame_size * ratio
	for view: Control in [$Opening/Film, $FilmTail]:
		view.position = (size - film_size) * .5
		view.size = film_size

func _dissolve_opening() -> void:
	$FilmTail.show()
	_finish_opening()
	var fade := create_tween()
	fade.tween_property($FilmTail, "modulate:a", 0.0, .32)
	fade.tween_callback($FilmTail.hide)

func _finish_opening() -> void:
	$Opening.hide()
	if not menu.visible:
		_buttons.enter.grab_focus()

func _set_map_zoom(close: bool) -> void:
	_map_close = close
	_map_hint.text = _copy.table_hint if close else _copy.map_hint
	_buttons.map.accessibility_name = _copy.table if close else _copy.map

func _pose_camera() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.y <= 0 or not camera:
		return
	var target := Vector3(1.76 * _zoom, 0, _zoom * _parallax.y * .38)
	var offset := Vector3(_parallax.x*.155,14.0,3.2+_parallax.y*.10)
	camera.position = target + offset
	camera.look_at(target)
	var aspect := viewport_size.x / viewport_size.y
	camera.size = maxf(lerpf(8.0,6.05,_zoom),lerpf(12.8,9.0,_zoom)/aspect)
	for id: String in _buttons:
		var b := _buttons[id]
		b.position = screen_point(id) - b.size*.5

func _process(delta: float) -> void:
	if not _map_hint:
		return
	var factor := 1.0 if EntryPreferences.reduced_motion else 1.0-exp(-7.0*delta)
	var goal := 1.0 if _map_close else 0.0
	var pan := Vector2.ZERO if EntryPreferences.reduced_motion or _blocked() else _pointer
	var next_zoom := lerpf(_zoom,goal,factor)
	var next_pan := _parallax.lerp(pan,factor)
	if absf(next_zoom-_zoom)>.00001 or next_pan.distance_squared_to(_parallax)>.00000001 or (_menu_turn and _menu_turn.is_running()):
		_zoom = next_zoom
		_parallax = next_pan
		_pose_camera()
	if not _blocked():
		for id: String in _sites:
			var raised := .034 if _hover==id and not EntryPreferences.reduced_motion else 0.0
			_pieces[id].position.y = lerpf(_pieces[id].position.y,_rest[id].y+raised,factor)
		var tilt := .035 if _hover=="photo" and not EntryPreferences.reduced_motion else 0.0
		_card.rotation.x = lerpf(_card.rotation.x,tilt,factor)

func _unhandled_input(event: InputEvent) -> void:
	if _blocked():
		if $Opening.visible and event.is_action_pressed("ui_cancel"):
			skip_opening()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_move_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_click_piece(event)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_set_map_zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP)
		get_viewport().set_input_as_handled()
	elif _map_close and event.is_action_pressed("ui_cancel"):
		_set_map_zoom(false)
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
