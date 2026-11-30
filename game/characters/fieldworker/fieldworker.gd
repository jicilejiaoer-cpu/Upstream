class_name Fieldworker
extends CharacterBody3D
## A reusable task protagonist. Input and waypoint coordinates use world X/Z.
## With automatic_input disabled the host calls advance() once per physics tick.

signal moved(feet: Vector3)
signal route_finished(reached: bool)

@export var automatic_input := true
@export var view_yaw := 0.0
@export var reduced_motion := false
@export var walk_speed := 1.55
@export var jog_speed := 2.95

const ACCELERATION := 7.0
const BRAKING := 10.0
@export var walk_stride := 1.48
@export var jog_stride := 2.13
@export var appearance_scene: PackedScene
const ARRIVAL_RADIUS := 0.038

var pose: StringName = &"idle"
var following_path: bool:
	get: return not _path.is_empty()

var _path := PackedVector2Array()
var _height_at: Callable
var _can_step: Callable
@onready var _animation: AnimationPlayer = $Appearance.find_child("AnimationPlayer", true, false)

func _ready() -> void:
	if appearance_scene != null:
		var original := $Appearance as Node3D
		var appearance := appearance_scene.instantiate() as Node3D
		appearance.transform = original.transform
		original.free()
		appearance.name = "Appearance"
		add_child(appearance)
		_animation = appearance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: StringName in [&"idle", &"walk", &"jog"]:
		_animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_animation.play(&"idle")
	_animation.speed_scale = 0.0 if reduced_motion else 1.0

## Optional alternative to physics colliders. Both callbacks take world coordinates.
## height_at(xz) returns metres; can_step(from_xz, to_xz) returns a bool.
func use_heightfield(height_at: Callable, can_step: Callable) -> void:
	_height_at = height_at
	_can_step = can_step

func _physics_process(delta: float) -> void:
	if automatic_input:
		var axis := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		advance(delta, axis.rotated(-view_yaw), Input.is_key_pressed(KEY_SHIFT))

func place(feet: Vector3, yaw: float) -> void:
	stop()
	global_position = feet
	global_rotation.y = yaw
	_animation.play(&"idle")
	_animation.seek(0, true)

func face_point(point: Vector3) -> void:
	var offset := point - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.000001:
		global_rotation.y = atan2(-offset.x, -offset.z)

func follow_path(points: PackedVector2Array) -> void:
	stop()
	_path = points.duplicate()

func _finish_route(reached: bool) -> void:
	if not following_path:
		return
	_path.clear()
	route_finished.emit(reached)

func stop() -> void:
	velocity = Vector3.ZERO
	_finish_route(false)
	set_ground_speed(0.0)

## Advance with an analog stick or scripted world direction. Manual input cancels a route.
func advance(delta: float, direction := Vector2.ZERO, jogging := false) -> void:
	if delta <= 0.0:
		return
	var start := Vector2(global_position.x, global_position.z)
	var planar := Vector2(velocity.x, velocity.z)
	var step: Vector2
	if direction.length_squared() > 0.001:
		_finish_route(false)
		var target := direction.limit_length() * (jog_speed if jogging else walk_speed)
		step = planar.move_toward(target, ACCELERATION * delta) * delta
	elif following_path:
		while _path.size() > 1 and start.distance_to(_path[0]) <= ARRIVAL_RADIUS:
			_path.remove_at(0)
		var distance := _path[0] - start
		var desired_speed := walk_speed
		if _path.size() == 1:
			desired_speed = minf(walk_speed, sqrt(2.0 * BRAKING * distance.length()))
		var speed := move_toward(planar.length(), desired_speed, ACCELERATION * delta)
		step = distance.limit_length(speed * delta)
	else:
		step = planar.move_toward(Vector2.ZERO, BRAKING * delta) * delta
	var did_move := travel_by(step, delta)
	if following_path:
		var here := Vector2(global_position.x, global_position.z)
		if here.distance_to(_path[0]) <= ARRIVAL_RADIUS:
			if _path.size() == 1:
				velocity.x = 0.0
				velocity.z = 0.0
				_finish_route(true)
			else:
				_path.remove_at(0)
		elif not did_move:
			velocity.x = 0.0
			velocity.z = 0.0
			_finish_route(false)

## Take a world-space step with ground checks, facing and distance-matched gait.
func travel_by(step: Vector2, delta: float) -> bool:
	if delta <= 0.0:
		return false
	var start := Vector2(global_position.x, global_position.z)
	if _height_at.is_valid():
		var end := start + step
		if _can_step.is_valid() and not _can_step.call(start, end):
			end = start + Vector2(step.x, 0.0)
			if is_zero_approx(step.x) or not _can_step.call(start, end):
				end = start + Vector2(0.0, step.y)
				if not _can_step.call(start, end):
					end = start
		global_position = Vector3(end.x, lerpf(global_position.y, _height_at.call(end), 1.0-exp(-20.0*delta)), end.y)
	else:
		velocity.x = step.x / delta
		velocity.z = step.y / delta
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
		move_and_slide()
	var actual := Vector2(global_position.x, global_position.z) - start
	velocity.x = actual.x / delta
	velocity.z = actual.y / delta
	set_ground_speed(actual.length() / delta)
	if actual.is_zero_approx():
		return false
	global_rotation.y = lerp_angle(global_rotation.y, atan2(-actual.x, -actual.y), 1.0-exp(-14.0*delta))
	moved.emit(global_position)
	return true

func set_ground_speed(speed: float) -> void:
	var jogging := speed > (2.0 if pose == &"jog" else 2.35)
	var next := &"idle" if speed < 0.025 else (&"jog" if jogging else &"walk")
	if next != pose:
		var phase := 0.0
		if pose != &"idle" and next != &"idle":
			phase = fposmod(_animation.current_animation_position / _animation.current_animation_length, 1.0)
		pose = next
		_animation.play(pose, 0.20)
		if pose != &"idle":
			_animation.seek(phase * _animation.current_animation_length, true)
	if pose == &"idle":
		_animation.speed_scale = 0.0 if reduced_motion else 1.0
	else:
		_animation.speed_scale = speed * _animation.current_animation_length / (jog_stride if jogging else walk_stride)
