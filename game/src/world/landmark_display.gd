extends Node3D
## Normalize survey-scale models for a uniformly framed, rotatable exhibit.

var _yaw := 0.50
var _pitch := 0.46
var _zoom := 1.0
var _focus := Vector3.ZERO
var _bounds: AABB
var _frame_size := 5.0

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_camera)

func show_model(packed: PackedScene) -> void:
	for previous in $Model.get_children():
		$Model.remove_child(previous)
		previous.queue_free()
	$Model.transform = Transform3D.IDENTITY
	var item: Node3D = packed.instantiate()
	$Model.add_child(item)
	var visuals := item.find_children("*", "VisualInstance3D", true, false)
	if item is VisualInstance3D:
		visuals.append(item)
	var bounds := AABB()
	var first := true
	for visual: VisualInstance3D in visuals:
		var box: AABB = visual.global_transform * visual.get_aabb()
		if box.size == Vector3.ZERO:
			continue
		bounds = box if first else bounds.merge(box)
		first = false
	var scale_factor := 6.0 / maxf(bounds.size[bounds.get_longest_axis_index()], 0.01)
	var center := bounds.get_center()
	$Model.scale = Vector3.ONE * scale_factor
	$Model.position = -Vector3(center.x, bounds.position.y, center.z) * scale_factor
	_bounds = $Model.transform * bounds
	_focus = _bounds.get_center()
	_yaw = 0.50
	_pitch = 0.46
	_zoom = 1.0
	_pose_camera()
	_fit_camera()

func _pose_camera() -> void:
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	$Camera3D.position = _focus + direction * 12.0
	$Camera3D.look_at(_focus)
	$Camera3D.size = _frame_size * _zoom

func _fit_camera() -> void:
	var screen := get_viewport().get_visible_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0 or _bounds.size == Vector3.ZERO:
		return
	var width := 0.0
	var height := 0.0
	for i in 8:
		var p: Vector3 = $Camera3D.basis.inverse() * (_bounds.get_endpoint(i) - _focus)
		width = maxf(width, absf(p.x) * 2.0)
		height = maxf(height, absf(p.y) * 2.0)
	_frame_size = maxf(height, width * screen.y / screen.x) * 1.22
	$Camera3D.size = _frame_size * _zoom

func _unhandled_input(event: InputEvent) -> void:
	var drag := Vector2.ZERO
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag = event.relative
	elif event is InputEventScreenDrag:
		drag = event.relative
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(0.55, _zoom / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(1.75, _zoom * 1.12)
	elif event is InputEventMagnifyGesture:
		_zoom = clampf(_zoom / event.factor, 0.55, 1.75)
	_yaw -= drag.x * 0.006
	_pitch = clampf(_pitch + drag.y * 0.005, 0.10, 1.42)
	_pose_camera()
