extends Control
## The view center is stored in fractions of the printed map, so rotating the
## device preserves the place under the center and never uncovers the paper edge.
signal view_changed
signal tapped(start: Vector2, end: Vector2)
signal pointed(at: Vector2)

const MAX_ZOOM := 4.0
const STEP := 1.35

var zoom := 1.0
var center := Vector2(.5, .5)
var _points: Dictionary[int, Vector2] = {}
var _down := Vector2.ZERO
var _previous := Vector2.ZERO
var _dragging := false
var _mouse_down := false
var _pinched := false
var _pan_tween: Tween


func _ready() -> void:
	visibility_changed.connect(cancel_gesture)
	mouse_exited.connect(func() -> void: pointed.emit(Vector2(-1, -1)))


func stop_animation() -> void:
	if _pan_tween != null and is_instance_valid(_pan_tween):
		_pan_tween.kill()
	_pan_tween = null


func cancel_gesture() -> void:
	stop_animation()
	_points.clear()
	_mouse_down = false
	_dragging = false
	_pinched = false


func reset() -> void:
	cancel_gesture()
	zoom = 1.0
	center = Vector2(.5, .5)
	view_changed.emit()


func zoom_by(factor: float) -> void:
	stop_animation()
	_move_view(size * .5, size * .5, zoom * factor)


func center_on(point: Vector2) -> void:
	stop_animation()
	var half_view := Vector2.ONE * (.5 / zoom)
	center = point.clamp(half_view, Vector2.ONE - half_view)
	view_changed.emit()


func animate_to(target_center: Vector2, target_zoom: float = -1.0, duration: float = 0.65) -> void:
	stop_animation()
	var next_zoom := clampf(target_zoom if target_zoom > 0.0 else zoom, 1.0, MAX_ZOOM)
	var half_view := Vector2.ONE * (0.5 / next_zoom)
	var next_center := target_center.clamp(half_view, Vector2.ONE - half_view)
	if EntryPreferences.reduced_motion or duration <= 0.01 or size.x <= 0.0 or size.y <= 0.0:
		zoom = next_zoom
		center = next_center
		view_changed.emit()
		return
	var start_zoom := zoom
	var start_center := center
	_pan_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_method(func(t: float) -> void:
		zoom = lerpf(start_zoom, next_zoom, t)
		var hv := Vector2.ONE * (0.5 / zoom)
		center = start_center.lerp(next_center, t).clamp(hv, Vector2.ONE - hv)
		view_changed.emit()
	, 0.0, 1.0, duration)
	_pan_tween.tween_callback(func() -> void: _pan_tween = null)


func _move_view(before: Vector2, after: Vector2, target: float) -> void:
	stop_animation()
	if size.x <= 0 or size.y <= 0:
		return
	var next_zoom := clampf(target, 1.0, MAX_ZOOM)
	var anchor := center + (before / size - Vector2(.5, .5)) / zoom
	var half_view := Vector2.ONE * (.5 / next_zoom)
	var next_center := (anchor - (after / size - Vector2(.5, .5)) / next_zoom).clamp(half_view, Vector2.ONE - half_view)
	if is_equal_approx(next_zoom, zoom) and center.is_equal_approx(next_center):
		return
	zoom = next_zoom
	center = next_center
	view_changed.emit()


func _begin(at: Vector2) -> void:
	_down = at
	_previous = at
	_dragging = false


func _pan(at: Vector2) -> void:
	# Account for the window stretch so a tap has the same tolerance on a phone.
	var travel := get_global_transform_with_canvas().basis_xform(at - _down).length()
	if not _dragging and travel < 6.0:
		return
	_dragging = true
	_move_view(_previous, at, zoom)
	_previous = at


func _touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _points.is_empty():
			_begin(event.position)
			_pinched = false
		_points[event.index] = event.position
		if _points.size() >= 2:
			_pinched = true
	elif _points.has(event.index):
		_points.erase(event.index)
		if _points.is_empty():
			if not event.canceled and not _pinched and not _dragging and (event.position - _down).length() < 14.0:
				tapped.emit(_down, event.position)
			_pinched = false
		elif _points.size() == 1:
			_begin(_points.values()[0])


func _touch_drag(event: InputEventScreenDrag) -> void:
	if not _points.has(event.index):
		return
	var before := _points[event.index]
	_points[event.index] = event.position
	if _points.size() == 1:
		_pan(event.position)
		return
	# Use the same pair for a gesture even if a third finger touches the screen.
	var pair := _points.keys()
	if event.index != pair[0] and event.index != pair[1]:
		return
	var other: Vector2 = _points[pair[1] if event.index == pair[0] else pair[0]]
	var distance := before.distance_to(other)
	if distance > 1.0:
		_move_view((before + other) * .5, (event.position + other) * .5, zoom * event.position.distance_to(other) / distance)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event)
	elif event is InputEventScreenDrag:
		_touch_drag(event)
	elif event is InputEventMagnifyGesture:
		_move_view(event.position, event.position, zoom * event.factor)
	elif event is InputEventPanGesture:
		_move_view(event.position, event.position - event.delta * 22.0, zoom)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					_move_view(event.position, event.position, zoom * pow(STEP, direction * maxf(event.factor, .1)))
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_mouse_down = true
					_begin(event.position)
				elif _mouse_down:
					_mouse_down = false
					if not _dragging and not event.canceled and event.position.distance_to(_down) < 14.0:
						tapped.emit(_down, event.position)
			_:
				return
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _mouse_down:
			_pan(event.position)
		else:
			pointed.emit(event.position)
	else:
		return
	accept_event()
