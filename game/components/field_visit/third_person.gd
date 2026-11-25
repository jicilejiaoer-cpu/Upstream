class_name FieldVisitRig
extends Node3D
## Instance over a floor, or supply terrain callbacks to actor.use_heightfield().
@export_range(-180.0, 180.0) var yaw_degrees := 0.0
@export_range(0.0, 55.0) var pitch_degrees := 12.0
@export_range(2.1, 7.0) var distance := 3.7
@export_range(0.0, 1.0) var shoulder := 0.55
@onready var actor: Fieldworker = $Fieldworker
@onready var camera: Camera3D = $Arm/Boom/Camera3D
var input_enabled := true
var _move_finger := -1
var _look_finger := -1
var _origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _turning := false

func _ready() -> void:
	sync_camera()

func set_input_enabled(value: bool) -> void:
	input_enabled = value
	_clear_input()
	if not value:
		actor.stop()

func _clear_input() -> void:
	_move_finger = -1
	_look_finger = -1
	_stick = Vector2.ZERO
	_turning = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_input()

func _physics_process(delta: float) -> void:
	if input_enabled:
		var axis := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back") + _stick
		actor.advance(delta, axis.limit_length().rotated(-deg_to_rad(yaw_degrees)), Input.is_key_pressed(KEY_SHIFT))
	sync_camera()

func sync_camera() -> void:
	$Arm.global_position = actor.global_position + Vector3.UP * 1.22
	$Arm.global_rotation = Vector3(-deg_to_rad(pitch_degrees), deg_to_rad(yaw_degrees), 0)
	$Arm/Boom.position.x = shoulder
	$Arm/Boom.spring_length = distance

func _turn(offset: Vector2) -> void:
	yaw_degrees = wrapf(yaw_degrees - offset.x * 0.20, -180.0, 180.0)
	pitch_degrees = clampf(pitch_degrees + offset.y * 0.16, 0.0, 55.0)
	sync_camera()

# A drag may start in the world and end over the HUD.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		_turning = false
	elif event is InputEventScreenTouch and not event.pressed:
		if event.index == _move_finger:
			_move_finger = -1
			_stick = Vector2.ZERO
		if event.index == _look_finger:
			_look_finger = -1
	elif input_enabled and event is InputEventScreenDrag:
		if event.index == _move_finger:
			_stick = ((event.position - _origin) / 70.0).limit_length()
		elif event.index == _look_finger:
			_turn(event.relative)
	elif input_enabled and _turning and event is InputEventMouseMotion:
		_turn(event.relative)

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: _turning = true
			MOUSE_BUTTON_WHEEL_UP: distance = maxf(2.1, distance - 0.35)
			MOUSE_BUTTON_WHEEL_DOWN: distance = minf(7.0, distance + 0.35)
			_: return
	elif event is InputEventScreenTouch and event.pressed:
		if event.position.x < get_viewport().get_visible_rect().size.x * 0.5:
			if _move_finger == -1:
				_move_finger = event.index
				_origin = event.position
		elif _look_finger == -1:
			_look_finger = event.index
	else:
		return
	get_viewport().set_input_as_handled()
