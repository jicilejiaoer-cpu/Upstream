extends TextureRect
## An illustration at rest. Dragging the specimen reveals its original 3D model.

var _art := ""
var _viewport: SubViewport
var _pivot: Node3D
var _down := Vector2.ZERO
var _tracking := false
var _touch_id := -1
var _yaw := 0.0
var _record_version := 0
var _preparing := false
var _vel_yaw := 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if _tracking or _touch_id >= 0 or not is_instance_valid(_pivot) or EntryPreferences.reduced_motion:
		if absf(_vel_yaw) < 0.001:
			set_process(false)
		return
	if absf(_vel_yaw) > 0.002:
		_yaw += _vel_yaw * delta
		_pivot.rotation.y = _yaw
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vel_yaw = lerpf(_vel_yaw, 0.0, clampf(delta * 6.5, 0.0, 1.0))
	else:
		_vel_yaw = 0.0
		set_process(false)


func set_record(art: String, description: String, hint: String) -> void:
	release_object()
	_art = art
	var path := "res://assets/field_records/%s.png" % art
	texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	accessibility_name = description
	tooltip_text = hint


func release_object() -> void:
	_record_version += 1
	_preparing = false
	_art = ""
	if is_instance_valid(_viewport):
		texture = null
		_viewport.queue_free()
	_viewport = null
	_pivot = null
	_tracking = false
	_touch_id = -1
	_yaw = 0.0
	_vel_yaw = 0.0
	set_process(false)


func _show_model() -> bool:
	if is_instance_valid(_pivot):
		return true
	var path := "res://assets/field_records/%s.glb" % _art
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var model := packed.instantiate() as Node3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		model.free()
		return false
	_viewport = SubViewport.new()
	_viewport.world_3d = World3D.new()
	_viewport.transparent_bg = true
	_viewport.size = Vector2i(460, 440)
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_pivot.add_child(model)
	var bound: AABB
	var have_bounds := false
	for item in meshes:
		var mesh := item as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		bound = bound.merge(box) if have_bounds else box
		have_bounds = true
	model.position -= bound.get_center()
	_pivot.scale = Vector3.ONE * 2.0 / maxf(.001, bound.size.length())
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e8efe9")
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.04
	_viewport.world_3d.environment = environment
	var light := DirectionalLight3D.new()
	_viewport.add_child(light)
	light.rotation_degrees = Vector3(-46, -28, 0)
	light.light_color = Color("#fff2dc")
	light.light_energy = 1.05
	var rim := DirectionalLight3D.new()
	_viewport.add_child(rim)
	rim.rotation_degrees = Vector3(-24, 148, 0)
	rim.light_color = Color("#b4d8d6")
	rim.light_energy = 0.46
	var bounce := DirectionalLight3D.new()
	_viewport.add_child(bounce)
	bounce.rotation_degrees = Vector3(38, 20, 0)
	bounce.light_color = Color("#f0dec0")
	bounce.light_energy = 0.18
	var cam := Camera3D.new()
	_viewport.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.12
	cam.position = Vector3(4.3, 6.4, 7.8).normalized() * 5
	cam.look_at(Vector3.ZERO)
	texture = _viewport.get_texture()
	return true


func _turn(amount: float) -> void:
	if _art.is_empty():
		return
	_yaw += amount
	if not is_instance_valid(_pivot):
		if _preparing:
			return
		_preparing = true
		var version := _record_version
		var ready := await TaskLink.prepare_field_resources("record_objects")
		if version != _record_version:
			return
		_preparing = false
		if not ready or not is_visible_in_tree() or not _show_model():
			_yaw = 0.0
			_tracking = false
			_touch_id = -1
			return
	_pivot.rotation.y = _yaw
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		_tracking = event.pressed
		_down = event.position
		if event.pressed:
			_turn(0.0)
		accept_event()
	elif event is InputEventMouseMotion and _tracking:
		var step: float = (event.position.x - _down.x) * .016
		_turn(step)
		_vel_yaw = clampf(step * 28.0, -4.5, 4.5)
		if not EntryPreferences.reduced_motion:
			set_process(true)
		_down = event.position
		accept_event()
	elif event is InputEventScreenTouch and (event.index == _touch_id or _touch_id < 0):
		_touch_id = event.index if event.pressed else -1
		_down = event.position
		if event.pressed:
			_turn(0.0)
		accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_id:
		_turn((event.position.x - _down.x) * .016)
		_down = event.position
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		_turn(PI / 5)
		accept_event()
