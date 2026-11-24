extends Node3D

signal view_changed(site: int, walking: bool)
signal ground_view_changed(walking: bool)

const WalkSurface = preload("res://src/world/qingshan/walk_surface.gd")
const EYE_HEIGHT := 1.66
const FAMILY_VIEW := [-459.0, 66.5, 291.0, 210.0, 38.0, 0.36]

@export var orbit_enabled := false:
	set(value):
		orbit_enabled = value
		if not value:
			_stop_flight()
			clear_touch()
@export_file("*.json") var sites_path := "res://data/qingshan_sites.json"
@export var walk_surface_script: Script = WalkSurface
@export var min_distance := 12.0
@export var max_distance := 3900.0

var sites: Array
var site_index := 0
var walking := false
var modal_open := false:
	set(value):
		modal_open = value
		if value:
			_stop_flight()
			clear_touch()
var surface: WalkSurface
var _flight: Tween
var _yaw := 0.0
var _pitch := 0.0
var _distance := 0.0
var _fingers := {}
var _touch_id := -1
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_axis := Vector2.ZERO
var _external_drive := false
@onready var camera: Camera3D = $Camera3D
@onready var arrival_player: AnimationPlayer = get_node_or_null("ArrivalFlight")
@onready var fieldworker: Node3D = $Fieldworker
@onready var gait: AnimationPlayer = fieldworker.find_child("AnimationPlayer",true,false)


func _ready() -> void:
	surface = walk_surface_script.new()
	sites = JSON.parse_string(FileAccess.get_file_as_string(sites_path)).sites
	if arrival_player:
		arrival_player.assigned_animation = &"fly_in"
	reset_view()


func reset_view() -> void:
	_external_drive = false
	walking = false
	modal_open = false
	clear_touch()
	show_site(0)


func fly_to_families() -> void:
	_external_drive = false
	walking = false
	fly_to_site(sites.size())


func fly_to_household_door(house_node: Node3D) -> void:
	if house_node == null:
		return
	_stop_flight()
	_external_drive = false
	walking = false
	clear_touch()
	var size: Vector3 = house_node.get_meta("house_size", Vector3(14.0, 8.0, 14.0))
	var house_pos := house_node.global_position
	var front_dir := Vector3(sin(house_node.rotation.y), 0.0, cos(house_node.rotation.y)).normalized()
	if front_dir.length_squared() < 0.01:
		front_dir = Vector3.BACK
	var dist := maxf(14.0, maxf(size.x, size.z) * 0.72 + 7.5)
	var target_focus := house_pos + Vector3(0.0, clampf(size.y * 0.42, 2.5, 5.0), 0.0)
	var end_yaw := atan2(front_dir.x, front_dir.z)
	var end_pitch := 0.24
	_fly_orbit_to(target_focus, end_yaw, end_pitch, dist, 1.15)


func fly_to_interlude_door(h02_node: Node3D) -> void:
	if h02_node == null:
		return
	_stop_flight()
	_external_drive = true
	walking = false
	fieldworker.visible = false
	var hpos := h02_node.global_position
	var front := Vector3(sin(h02_node.rotation.y), 0.0, cos(h02_node.rotation.y)).normalized()
	var eye_xz := Vector2(hpos.x + front.x * 16.0, hpos.z + front.z * 16.0)
	var eye_y: float = surface.floor_height(eye_xz) + 1.72
	var eye := Vector3(eye_xz.x, eye_y, eye_xz.y)
	var look := hpos + Vector3(0.0, 3.0, 0.0)
	set_external_camera_pose(eye, look, 58.0)


func fly_to_flow_overview() -> void:
	_external_drive = false
	walking = false
	_fly_orbit_to(Vector3(-255.0, 68.0, 145.0), -0.68, 0.34, 520.0, 1.1)


func fly_to_ending_shot(ending_id: String) -> void:
	_external_drive = false
	walking = false
	match ending_id:
		"green":
			show_reservoir_water()
		"island":
			# Clear but quiet reservoir and distant village.
			var bay: Array = sites.back().orbit
			_fly_orbit_to(Vector3(bay[0],bay[1],bay[2]), bay[5], deg_to_rad(bay[4]), bay[3], 1.4)
		"crisis":
			# Low gloomy view toward village road & murky water
			_fly_orbit_to(Vector3(-455.0, 65.0, 295.0), 0.42, 0.26, 175.0, 1.4)
		_:
			# Half-cleared valley view
			_fly_orbit_to(Vector3(-238.0, 66.775, 122.0), -0.72, 0.30, 560.0, 1.4)


func show_reservoir_water() -> void:
	var stop: Array = sites.back().walk
	var deck := Vector2(stop[0], stop[1])
	var eye := Vector3(deck.x, surface.floor_height(deck) + EYE_HEIGHT, deck.y)
	var bank := Vector3(stop[2], eye.y + 2.0, stop[3])
	set_external_camera_pose(eye, bank, 58.0)


func _take_external_camera() -> void:
	_stop_flight()
	_external_drive = true
	walking = false
	fieldworker.visible = false
	rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.near = 0.2


func show_arrival_frame(fraction: float) -> void:
	if not arrival_player:
		return
	_take_external_camera()
	# The prologue clock owns playback, including cuts, replay and skip.
	arrival_player.seek(fraction * arrival_player.current_animation_length, true)


func set_external_camera_pose(cam_pos: Vector3, look_target: Vector3, fov_deg: float = 52.0) -> void:
	_take_external_camera()
	position = cam_pos
	camera.fov = fov_deg
	if cam_pos.distance_squared_to(look_target) > 0.01:
		camera.look_at(look_target, Vector3.UP)


func release_external_drive() -> void:
	_external_drive = false


func _fly_orbit_to(target: Vector3, end_yaw: float, end_pitch: float, end_distance: float, duration: float = 1.05) -> void:
	_stop_flight()
	var start := position
	var start_yaw := _yaw
	var start_pitch := _pitch
	var start_distance := _distance
	var lift := minf(90.0, start.distance_to(target) * 0.08)
	var move := func(t: float) -> void:
		position = start.lerp(target, t) + Vector3.UP * lift * sin(PI * t)
		_yaw = lerp_angle(start_yaw, end_yaw, t)
		_pitch = lerpf(start_pitch, end_pitch, t)
		_distance = lerpf(start_distance, end_distance, t)
		_update_camera()
	move.call(0.0)
	_flight = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_method(move, 0.0, 1.0, duration)


func show_site(index: int) -> void:
	_stop_flight()
	site_index = clampi(index, 0, sites.size())
	clear_touch()
	if site_index == sites.size():
		walking = false
		_set_orbit(FAMILY_VIEW)
	elif walking:
		var stop: Array = sites[site_index].walk
		var p := Vector2(stop[0],stop[1])
		position = Vector3(p.x, surface.floor_height(p)+EYE_HEIGHT, p.y)
		_yaw = atan2(p.x-float(stop[2]),p.y-float(stop[3]))
		_pitch = stop[4]
		_update_camera()
	else:
		_set_orbit(sites[site_index].orbit)
	view_changed.emit(site_index, walking)


func fly_to_site(index: int) -> void:
	if walking:
		show_site(index)
		return
	var start := position
	var start_yaw := _yaw
	var start_pitch := _pitch
	var start_distance := _distance
	show_site(index)
	var target := position
	var end_yaw := _yaw
	var end_pitch := _pitch
	var end_distance := _distance
	var lift := minf(120.,start.distance_to(target)*.09)
	var move := func(t: float) -> void:
		position = start.lerp(target,t) + Vector3.UP*lift*sin(PI*t)
		_yaw = lerp_angle(start_yaw,end_yaw,t)
		_pitch = lerpf(start_pitch,end_pitch,t)
		_distance = lerpf(start_distance,end_distance,t)
		_update_camera()
	move.call(0.)
	_flight = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_method(move,0.,1.,1.05)


func _stop_flight() -> void:
	if _flight and _flight.is_valid():
		_flight.kill()


func toggle_walk() -> void:
	if site_index == sites.size():
		# The survey's fields trail starts beside the eight fictional households.
		site_index = 1
	walking = not walking
	show_site(site_index)


## Save horizontal coordinates only. The current survey supplies the walking height.
func walk_pose() -> Dictionary:
	if not walking:
		return {}
	return {"x": position.x, "z": position.z, "yaw": _yaw, "pitch": _pitch}


func restore_walk_pose(pose: Dictionary) -> bool:
	for key in ["x", "z", "yaw", "pitch"]:
		var value: Variant = pose.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return false
	var feet := Vector2(pose.x, pose.z)
	if not surface.walkable(feet):
		return false
	walking = true
	position = Vector3(feet.x, surface.floor_height(feet) + EYE_HEIGHT, feet.y)
	_yaw = wrapf(float(pose.yaw), -PI, PI)
	_pitch = clampf(float(pose.pitch), -1.3, 1.3)
	_update_camera()
	return true


func _set_orbit(pose: Array) -> void:
	position = Vector3(pose[0],pose[1],pose[2])
	_distance = pose[3]
	_pitch = deg_to_rad(pose[4])
	_yaw = pose[5]
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not orbit_enabled or modal_open or _external_drive:
		return
	if event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn(event.relative)
		elif not walking and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_pan(event.relative)
	elif event is InputEventMouseButton and event.pressed and not walking:
		if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			_walk_from_screen(event.position)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_stop_flight()
			_distance = maxf(min_distance, _distance / 1.22)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_stop_flight()
			_distance = minf(max_distance, _distance * 1.22)
		_update_camera()
	elif event is InputEventScreenTouch:
		if not walking:
			if event.pressed:
				_fingers[event.index] = event.position
			else:
				_fingers.erase(event.index)
			return
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * .42:
				_stick_id = event.index
				_stick_origin = event.position
			else:
				_touch_id = event.index
		elif event.index == _stick_id:
			_stick_id = -1
			_stick_axis = Vector2.ZERO
		elif event.index == _touch_id:
			_touch_id = -1
	elif event is InputEventScreenDrag:
		if not walking and _fingers.has(event.index):
			var previous: Vector2 = _fingers[event.index]
			_fingers[event.index] = event.position
			if _fingers.size() == 1:
				_turn(event.relative)
			else:
				for finger in _fingers:
					if finger != event.index:
						var other: Vector2 = _fingers[finger]
						_stop_flight()
						_distance = clampf(_distance * previous.distance_to(other) / maxf(1.,event.position.distance_to(other)), min_distance, max_distance)
						_update_camera()
						break
		elif event.index == _stick_id:
			_stick_axis = ((event.position-_stick_origin)/55.).limit_length()
		elif event.index == _touch_id:
			_turn(event.relative)
	elif event is InputEventMagnifyGesture and not walking:
		_stop_flight()
		_distance = clampf(_distance / event.factor, min_distance, max_distance)
		_update_camera()


func _turn(delta: Vector2) -> void:
	_stop_flight()
	_yaw = wrapf(_yaw-delta.x*.0045, -PI, PI)
	if walking:
		_pitch = clampf(_pitch-delta.y*.0045, -1.3, 1.3)
	else:
		_pitch = clampf(_pitch+delta.y*.0045, .10, 1.49)
	_update_camera()


func _pan(delta: Vector2) -> void:
	_stop_flight()
	var shift := Vector2(-delta.x,-delta.y).rotated(-_yaw) * (_distance*.0014)
	position.x = clampf(position.x+shift.x, -2050., 2050.)
	position.z = clampf(position.z+shift.y, -1650., 1650.)
	position.y = surface.terrain_height(Vector2(position.x,position.z))+4.
	_update_camera()


func _physics_process(delta: float) -> void:
	if not orbit_enabled or modal_open or _external_drive:
		clear_touch()
		return
	if not walking:
		return
	var keys := Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
	var axis := (keys+_stick_axis).limit_length().rotated(-_yaw)
	if axis.length_squared() < .0001:
		_pose_walker(false)
		return
	var move := axis * delta * (5.8 if Input.is_key_pressed(KEY_SHIFT) else 2.7)
	var p := Vector2(position.x,position.z)
	var start := p
	if surface.can_step(p, p+move):
		p += move
	else:
		for slide in [Vector2(move.x,0), Vector2(0,move.y)]:
			if surface.can_step(p, p+slide):
				p += slide
	position = Vector3(p.x, lerpf(position.y,surface.floor_height(p)+EYE_HEIGHT,1.-exp(-18.*delta)), p.y)
	_pose_walker(p.distance_squared_to(start) > .00001)


func clear_touch() -> void:
	_fingers.clear()
	_touch_id = -1
	_stick_id = -1
	_stick_axis = Vector2.ZERO


func _update_camera() -> void:
	camera.fov = 65.0 if walking else 44.0
	camera.near = .10 if walking else clampf(_distance*.0016, .15, 2.3)
	rotation = Vector3(_pitch if walking else -_pitch, _yaw, 0.)
	camera.position = Vector3.ZERO if walking else Vector3(0.,0.,_distance)
	if not walking:
		var eye := camera.global_position
		var min_y := surface.terrain_height(Vector2(eye.x,eye.z))+3.0
		if eye.y < min_y:
			camera.global_position.y = min_y
			camera.look_at(global_position)
		else:
			camera.rotation = Vector3.ZERO
	else:
		camera.rotation = Vector3.ZERO
		var lean := smoothstep(.52,1.39,-_pitch)
		var forward := Vector3(-sin(_yaw),0,-cos(_yaw))
		camera.global_position += (forward*.29-Vector3.UP*.072)*lean
	fieldworker.visible = walking
	if walking:
		_pose_walker(false)


func _pose_walker(moving: bool) -> void:
	fieldworker.global_position = position-Vector3.UP*EYE_HEIGHT
	fieldworker.rotation.y = _yaw
	var clip := &"walk" if moving else &"idle"
	if gait.assigned_animation != clip:
		gait.play(clip,.13)
	gait.speed_scale = 1.55 if moving and Input.is_key_pressed(KEY_SHIFT) else 1.

func show_overhead() -> void:
	_stop_flight()
	walking = false
	site_index = 0
	_set_orbit([-65.,66.,-20.,3800.,89.5,0.])
	view_changed.emit(site_index,walking)


func go_to_point(p: Vector2) -> bool:
	_stop_flight()
	if walking and not surface.walkable(p):
		var found := false
		for radius in range(1,49,2):
			for j in 16:
				var trial := p+Vector2.from_angle(TAU*j/16.)*radius
				if surface.walkable(trial):
					p = trial
					found = true
					break
			if found:
				break
		if not found:
			return false
	var closest := INF
	for i in sites.size():
		var pose: Array = sites[i].orbit
		var distance := p.distance_squared_to(Vector2(pose[0],pose[2]))
		if distance < closest:
			closest = distance
			site_index = i
	position = Vector3(p.x,surface.floor_height(p)+(EYE_HEIGHT if walking else 4.),p.y)
	if not walking:
		_distance = clampf(_distance,60.,380.)
		_pitch = maxf(_pitch,.44)
	_update_camera()
	view_changed.emit(site_index,walking)
	return true

func _walk_from_screen(screen: Vector2) -> void:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var near_t := 0.0
	var t := 3.0
	while t < 5500.0:
		var sample := origin+ray*t
		var xz := Vector2(sample.x,sample.z)
		if sample.y <= surface.terrain_height(xz):
			for i in 9:
				var mid := (near_t+t)*.5
				sample = origin+ray*mid
				if sample.y > surface.terrain_height(Vector2(sample.x,sample.z)):
					near_t = mid
				else:
					t = mid
			sample = origin+ray*t
			walking = true
			if go_to_point(Vector2(sample.x,sample.z)):
				_pitch = .04
				_update_camera()
				ground_view_changed.emit(true)
			else:
				walking = false
			return
		near_t = t
		t += clampf(t*.025,3.,30.)
