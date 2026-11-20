extends Control

signal site_chosen(index: int)
signal ground_chosen(position: Vector2)

const MAP := preload("res://assets/textures/qingshan/map.jpg")
const METRES := Vector2(4320,3520)
const PIN_RADIUS := 11.
var locations := PackedVector2Array()
var current := 0
var camera_xz := Vector2.ZERO
var _pins := PackedVector2Array()
var _map_rect := Rect2()


func _draw() -> void:
	var width := minf(size.x, size.y*MAP.get_width()/float(MAP.get_height()))
	var drawn := Vector2(width, width*MAP.get_height()/float(MAP.get_width()))
	_map_rect = Rect2((size-drawn)*.5,drawn)
	draw_texture_rect(MAP,_map_rect,false)
	_pins.clear()
	var font := get_theme_default_font()
	for i in locations.size():
		var at := _to_map(locations[i])
		var pin := at
		# Keep closely spaced sites legible while their leaders retain the survey position.
		for attempt in range(33):
			var distance_to_other := INF
			for other in _pins:
				distance_to_other = minf(distance_to_other, pin.distance_to(other))
			if distance_to_other >= PIN_RADIUS*2.35:
				break
			var ring := 1+floori(attempt/8.)
			pin = at + Vector2.from_angle(attempt*PI/4.)*ring*PIN_RADIUS*2.25
		_pins.append(pin)
		draw_line(at,pin,Color("#ede8d4"),1.7,true)
		draw_circle(at,2.3,Color("#ede8d4"),true,-1,true)
		var selected := i == current
		draw_circle(pin,PIN_RADIUS+1.5,Color("#344b43"),true,-1,true)
		draw_circle(pin,PIN_RADIUS,Color("#a34934") if selected else Color("#f4f0df"),true,-1,true)
		draw_string(font,pin+Vector2(-11,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,22,12,Color.WHITE if selected else Color("#264139"))
	var eye := _to_map(camera_xz)
	if _map_rect.has_point(eye):
		draw_circle(eye,4.5,Color("#273e35"))
		draw_circle(eye,3.,Color("#ffc668"))


func _to_map(p: Vector2) -> Vector2:
	return _map_rect.position+(p/METRES+Vector2(.5,.5))*_map_rect.size


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not _map_rect.has_point(event.position):
			return
		accept_event()
		for i in _pins.size():
			if event.position.distance_to(_pins[i]) <= PIN_RADIUS+4.:
				site_chosen.emit(i)
				return
		ground_chosen.emit(((event.position-_map_rect.position)/_map_rect.size-Vector2(.5,.5))*METRES)
