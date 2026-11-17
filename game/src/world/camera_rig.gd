extends Node3D
## T01 预览镜头，T08 在此接入场景契约、门口镜头和飞行过渡。

@export var orbit_enabled := false
@export var min_distance := 45.0
@export var max_distance := 125.0

var _yaw := 0.71
var _pitch := 0.47
var _distance := 120.0

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	reset_view()


func reset_view() -> void:
	_yaw = 0.71
	_pitch = 0.47
	_distance = 120.0
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not orbit_enabled:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw = clampf(_yaw - event.relative.x * 0.006, -PI / 3.0, PI / 2.0)
		_pitch = clampf(_pitch + event.relative.y * 0.006, 0.3, 1.1)
		_update_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(min_distance, _distance - 5.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(max_distance, _distance + 5.0)
		_update_camera()


func _update_camera() -> void:
	rotation = Vector3(-_pitch, _yaw, 0.0)
	camera.position = Vector3(0.0, 0.0, _distance)
