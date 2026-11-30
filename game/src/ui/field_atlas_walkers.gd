extends Control
## Each person starts at the location on the proof and walks back and forth along its surveyed road.

var _plate := Rect2()
var _extent := Vector2.ONE
var _roads: Array[Curve2D] = []
var _art: Array[Texture2D] = []
var _people: Array = []
var _clock := 0.0
var _interval := 0.0
var _ripple := -1.0
var _water_point := Vector2.ZERO
var visible_people := 0


func prepare(data: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extent = Vector2(data.extent[0], data.extent[1])
	_people = data.walkers
	var reservoir: Array = data.sites.lake.point
	_water_point = Vector2(reservoir[0], reservoir[1]) + Vector2(90, -72)
	for i in 6:
		_art.append(load("res://assets/field_atlas/walkers/%d.webp" % i))
	for person: Dictionary in _people:
		var road := Curve2D.new()
		for xy: Array in person.path:
			road.add_point(Vector2(xy[0], xy[1]))
		_roads.append(road)
	visibility_changed.connect(_sync)
	EntryPreferences.reduced_motion_changed.connect(_motion_changed)
	_sync()


func fit(plate: Rect2) -> void:
	_plate = plate
	queue_redraw()


func set_warmth(warmth: int) -> void:
	if warmth <= 35:
		visible_people = roundi(lerpf(0.0, 4.0, clampf(warmth / 35.0, 0, 1)))
	else:
		visible_people = roundi(lerpf(4.0, float(_people.size()), clampf((warmth - 35) / 41.0, 0, 1)))
	_sync()
	queue_redraw()


func show_ripple() -> void:
	if not EntryPreferences.reduced_motion and is_visible_in_tree():
		_ripple = 0.0
		_sync()


func _motion_changed(reduce: bool) -> void:
	if reduce:
		_ripple = -1.0
	_sync()
	queue_redraw()


func _sync() -> void:
	set_process(is_visible_in_tree() and not EntryPreferences.reduced_motion and (visible_people > 0 or _ripple >= 0))


func _process(delta: float) -> void:
	_clock += delta
	if _ripple >= 0:
		_ripple += delta
		if _ripple > 1.7:
			_ripple = -1.0
			_sync()
	_interval += delta
	if _interval >= 1.0 / 24.0:
		_interval = fmod(_interval, 1.0 / 24.0)
		queue_redraw()


func _draw() -> void:
	if not _plate.has_area():
		return
	var scale_to_page := _plate.size / Vector2(1478, 704)
	for i in visible_people:
		var person: Dictionary = _people[i]
		var road := _roads[i]
		var length := road.get_baked_length()
		var t := 0.0 if EntryPreferences.reduced_motion else fmod(_clock * (4.5 + i % 4), maxf(1.0, length * 2.0))
		var xy := road.sample_baked(pingpong(t, length))
		var foot := _plate.position + xy / _extent * _plate.size
		var size_limit := Vector2(person.width, person.height)
		var image := _art[person.kind]
		var box := image.get_size() * minf(size_limit.x / image.get_width(), size_limit.y / image.get_height()) * scale_to_page
		var mirror := bool(person.flip) != (t > length)
		var bob := 0.0 if EntryPreferences.reduced_motion else sin(_clock * 5.2 + i) * box.y * .034
		# Grounded contact shadow anchors each villager to the terrain scroll
		draw_set_transform(foot + Vector2(0, 1.0 * scale_to_page.y), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, box.x * 0.36, Color(0.10, 0.16, 0.13, 0.24), true, -1.0, true)
		draw_set_transform(foot + Vector2(0, bob), 0.0, Vector2(-1.0 if mirror else 1.0, 1))
		draw_texture_rect(image, Rect2(Vector2(-box.x * .5, -box.y), box), false)
	draw_set_transform(Vector2.ZERO)
	# Subtle Song-scroll mountain birds gliding over the upper valley when village life returns
	if not EntryPreferences.reduced_motion and visible_people >= 3:
		for b in 3:
			var bx := fposmod(_clock * (0.016 + b * 0.003) + b * 0.27, 1.16) - 0.08
			var by := 0.14 + b * 0.045 + sin(_clock * 0.7 + b * 2.1) * 0.018
			var bp := _plate.position + Vector2(bx, by) * _plate.size
			var wing := sin(_clock * 5.4 + b * 1.9) * 3.0 * scale_to_page.y
			var span := 5.2 * scale_to_page.x
			var bird_col := Color(0.16, 0.26, 0.24, 0.52)
			draw_polyline(PackedVector2Array([
				bp + Vector2(-span, -wing),
				bp + Vector2(-span * 0.35, -absf(wing) * 0.5),
				bp,
				bp + Vector2(span * 0.35, -absf(wing) * 0.5),
				bp + Vector2(span, -wing),
			]), bird_col, maxf(0.9, 1.15 * scale_to_page.x), true)
	if _ripple >= 0:
		var at := _plate.position + _water_point / _extent * _plate.size
		var pulse := _ripple / 1.7
		draw_set_transform(at, -.21, scale_to_page * Vector2(1.0, .40))
		for i in 2:
			var phase := clampf(pulse * 1.22 - i * .20, 0, 1)
			draw_arc(Vector2.ZERO, lerpf(3, 19, phase), .18, TAU -.36, 36,
				Color(.33, .49, .46, sin(phase * PI) * .74), 1.18, true)
		draw_set_transform(Vector2.ZERO)
