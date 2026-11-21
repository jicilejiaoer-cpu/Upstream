extends Control
## The painted fork uses one coordinate space for feet, finger paths and the street signs.

const LANDSCAPE = preload("res://assets/textures/qingshan/creek-market.webp")
const PEOPLE = preload("res://assets/textures/qingshan/market-visitors.webp")
const FRAME := Vector2(1280, 800)
const FORK := Vector2(592, 588)
const ENTRY := Vector2(435, 768)
const PLACES := {"bamboo": Vector2(264, 454), "street": Vector2(826, 332), "bridge": Vector2(1083, 476)}
const CAST := {
	"family": [0, 3, 2, 3], "sketch": [2, 1, 2], "hikers": [1, 2, 1, 0, 1],
	"weavers": [0, 2], "friends": [2, 0, 3, 1], "riders": [1, 0, 2, 1, 0, 2],
}
const FORMATION := [Vector2(0, 10), Vector2(-53, -6), Vector2(54, -4), Vector2(-23, -33), Vector2(25, -40), Vector2(83, -24)]
const DEPARTURE_TIME := 1.75

var day: Dictionary = {}
var booking: Dictionary = {}
var clock := 0.0
var hover_route := ""
var dragging := false
var pointer := FORK
var paused := false
var _departures: Dictionary = {}
var _arrived := -2.0
var _frightened := -100.0
var _initially_quiet := false
var _light := 0.0
var _actors: Array[Dictionary] = []


func reset(current_day: Dictionary, current_booking: Dictionary) -> void:
	day = current_day
	booking = current_booking
	clock = 0.0
	_arrived = -2.0
	_departures.clear()
	_frightened = -100.0
	_initially_quiet = int(GameStore.sim["waterClass"]) <= 2 and int(booking["overflow"]) == 0
	_light = _day_progress()
	dragging = false
	hover_route = ""
	paused = false
	queue_redraw()


func move_party(index: int, current_day: Dictionary, current_booking: Dictionary) -> void:
	if int(booking["overflow"]) == 0 and int(current_booking["overflow"]) > 0:
		_frightened = clock
	_departures[index] = clock
	_arrived = clock
	day = current_day
	booking = current_booking


func _process(delta: float) -> void:
	if is_visible_in_tree() and not paused:
		clock += delta
		_light = move_toward(_light, _day_progress(), delta * 0.53)
		queue_redraw()


func _day_progress() -> float:
	return float(day["routes"].size()) / maxi(1, day["parties"].size()) if not day.is_empty() else 0.0


func _draw() -> void:
	if day.is_empty():
		return
	draw_texture_rect(LANDSCAPE, Rect2(Vector2.ZERO, FRAME), false)
	_draw_creek()
	_draw_leaves()
	var index: int = day["routes"].size()
	var open: bool = index < day["parties"].size()
	if open:
		_draw_trail()
		var breath := sin(clock * 2.8) * 2.2
		draw_set_transform(FORK, 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, 77 + breath, 0, TAU, 56, Color("#ffe8a9ca"), 3.5, true)
		draw_arc(Vector2.ZERO, 84 + breath, 0, TAU, 56, Color("#74472772"), 1.8, true)
		draw_set_transform(Vector2.ZERO)
	_actors.clear()
	var seats := {"bamboo": 0, "street": 0}
	for i in index:
		var route: String = day["routes"][i]
		_add_departed(i, route, int(seats.get(route, 0)))
		if seats.has(route):
			seats[route] += int(day["parties"][i]["size"])
	if open:
		var arriving := smoothstep(0.0, 0.68, clock - _arrived)
		var center := ENTRY.lerp(FORK, arriving)
		_add_party(index, center, arriving < 0.99, false)
		if index + 1 < day["parties"].size():
			_add_party(index + 1, ENTRY + Vector2(-20, 7), false, false)
	_actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["p"].y < b["p"].y)
	for actor: Dictionary in _actors:
		_draw_person(actor)
	_draw_egret()
	draw_rect(Rect2(Vector2.ZERO, FRAME), Color(0.72, 0.34, 0.13, smoothstep(0.42, 1.0, _light) * 0.15))


func _add_party(index: int, center: Vector2, walking: bool, rear: bool) -> void:
	var party: Dictionary = day["parties"][index]
	for n in int(party["size"]):
		var p: Vector2 = center + _offset(n, int(party["size"]))
		_actor(party, n, index, p, walking, rear, false)


func _offset(n: int, count: int) -> Vector2:
	return (FORMATION[n] as Vector2) + (Vector2(19, 0) if count == 2 else Vector2.ZERO)


func _add_departed(index: int, route: String, used: int) -> void:
	var party: Dictionary = day["parties"][index]
	var elapsed := clock - float(_departures.get(index, -10.0))
	for n in int(party["size"]):
		var t := clampf((elapsed - n * 0.045) / DEPARTURE_TIME, 0.0, 1.0)
		var slot := used + n
		if t >= 1.0 and (route == "bridge" or (route == "street" and slot >= 12)):
			continue
		var from: Vector2 = FORK + _offset(n, int(party["size"]))
		var to: Vector2 = PLACES[route]
		match route:
			"bamboo": to += Vector2((slot % 4 - 1.5) * 29.0, floori(slot / 4.0) * 20 - 6)
			"street": to += Vector2((slot % 4 - 1.5) * 28.0 + floori(slot / 4.0) * 29, -floori(slot / 4.0) * 16)
			"bridge": to = Vector2(1325 + n * 13, 548 + n * 3)
		var p := _walk_path(from, to, route, smoothstep(0.0, 1.0, t))
		_actor(party, n, index, p, t < 1.0, t < 0.96 or n % 3 > 0, route == "bamboo")


func _walk_path(from: Vector2, to: Vector2, route: String, t: float) -> Vector2:
	if route == "bridge":
		return from.bezier_interpolate(Vector2(850, 530), Vector2(856, 369), to, t)
	if route == "street":
		return from.bezier_interpolate(Vector2(639, 496), Vector2(685, 398), to, t)
	return from.bezier_interpolate(Vector2(500, 553), Vector2(391, 504), to, t)


func _actor(party: Dictionary, n: int, index: int, p: Vector2, moving: bool, rear: bool, left: bool) -> void:
	var cast: Array = CAST[party["kind"]]
	_actors.append({"p": p, "sprite": cast[n % cast.size()], "id": index * 7 + n, "walk": moving, "rear": rear, "left": left})


func _draw_person(actor: Dictionary) -> void:
	var foot: Vector2 = actor["p"]
	var id := int(actor["id"])
	var depth := clampf(inverse_lerp(283.0, 726.0, foot.y), 0.0, 1.0)
	var height := lerpf(53, 125, depth) * (1.0 + (id % 3 - 1) * 0.035)
	var beat := clock * (10.0 if actor["walk"] else 2.1) + id * 1.7
	var bob := absf(sin(beat)) * (3.7 if actor["walk"] else 0.65)
	draw_set_transform(foot + Vector2(4.5, 0), -0.12, Vector2(1, 0.29))
	draw_circle(Vector2.ZERO, height * 0.175, Color("#48382d58"), true, -1, true)
	draw_set_transform(foot - Vector2(0, bob), sin(beat) * (0.036 if actor["walk"] else 0.008),
		Vector2(-1 if actor["left"] else 1, 1))
	var sprite := int(actor["sprite"])
	var region := Rect2(sprite * 384, 512 if actor["rear"] else 0, 384, 512)
	draw_texture_rect_region(PEOPLE, Rect2(-height * 0.375, -height * 0.968, height * 0.75, height), region)
	draw_set_transform(Vector2.ZERO)


func _draw_trail() -> void:
	if hover_route.is_empty() and not dragging:
		return
	var end: Vector2 = pointer if hover_route.is_empty() else PLACES[hover_route]
	var route := hover_route
	var start := FORK + Vector2(0, 8)
	for i in range(1, 15):
		var t := fmod((i + clock * 1.85) / 15.0, 1.0)
		var p := start.lerp(end, t) if route.is_empty() else _walk_path(start, end, route, t)
		draw_circle(p + Vector2(0, 1.5), 4.0, Color("#715034ad"), true, -1, true)
		draw_circle(p, 3.6, Color("#ffe3a0"), true, -1, true)
	draw_set_transform(end, 0, Vector2(1.0, 0.38))
	draw_arc(Vector2.ZERO, 24 + sin(clock * 5) * 3, 0, TAU, 32, Color("#fff2c7"), 3, true)
	draw_set_transform(Vector2.ZERO)


func _draw_creek() -> void:
	var overflow := int(booking["overflow"])
	# Two exposed pools on either side of the wooden bridge.
	for i in 13:
		var period := fmod(clock * 0.26 + i * 0.37, 1.0)
		var p := Vector2(1181 + sin(i * 4.2) * 55, 342 + fmod(i * 26.5 + clock * 4, 58))
		if i % 2 == 0:
			p = Vector2(1110 + sin(i * 1.8) * 62, 601 + fmod(i * 17.0 + clock * 4, 62))
		var tint := Color("#fff4c7") if overflow == 0 else Color("#ad823e")
		tint.a = sin(period * PI) * (0.50 if overflow == 0 else 0.82)
		draw_set_transform(p, -0.09, Vector2(1, 0.30))
		draw_arc(Vector2.ZERO, 2.5 + period * (12 if overflow == 0 else 20), 0, TAU, 22, tint, 1.8, true)
	draw_set_transform(Vector2.ZERO)
	if int(GameStore.sim["waterClass"]) <= 2 and overflow == 0:
		for i in 4:
			var p := Vector2(1112 + cos(clock * 0.56 + i * 1.6) * 44, 627 + sin(clock * 0.49 + i * 1.7) * 13)
			draw_set_transform(p, sin(clock * 0.56 + i) * 0.28, Vector2(1, 0.38))
			draw_circle(Vector2.ZERO, 4, Color("#416a58b0"))
			draw_colored_polygon(PackedVector2Array([Vector2(-2, 0), Vector2(-8, -4), Vector2(-8, 4)]), Color("#416a58b0"))
		draw_set_transform(Vector2.ZERO)


func _draw_leaves() -> void:
	for i in 7:
		var p := Vector2(fmod(148 + i * 178 + clock * (4 + i), 1280), fmod(i * 121 + clock * (10 + i), 682))
		draw_set_transform(p, clock * 0.6 + i, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, 0), Vector2(1, -1.9), Vector2(4, 0), Vector2(-1, 1.8)]), Color("#e8b65db3"))
	draw_set_transform(Vector2.ZERO)


func _draw_egret() -> void:
	if not _initially_quiet:
		return
	var fled := _frightened >= 0
	var flight := clock - _frightened if fled else 0.0
	if fled and flight > 2.6:
		return
	var p := Vector2(1169, 366)
	if fled:
		p += Vector2(flight * 88.0, -flight * 71.0)
	draw_set_transform(p, 0, Vector2.ONE)
	var feathers := Color("#fff8dd")
	if not fled:
		draw_line(Vector2(-3, -4), Vector2(-6, 4), Color("#554e3d"), 1.3, true)
		draw_line(Vector2(1, -4), Vector2(3, 4), Color("#554e3d"), 1.3, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-15, -6), Vector2(-6, -11), Vector2(4, -10), Vector2(6, -6), Vector2(-4, -3)]), feathers)
	var head := Vector2(7, -19 + sin(clock * 1.4) * 1.4)
	draw_polyline(PackedVector2Array([Vector2(2, -7), Vector2(7, -11), Vector2(4, -15), head]), feathers, 3.2, true)
	draw_circle(head, 2.6, feathers, true, -1, true)
	draw_line(head + Vector2(2, 0), head + Vector2(9, 1), Color("#db9c49"), 1.7, true)
	if fled:
		draw_set_transform(p + Vector2(-3, -8), sin(clock * 15) * 0.95, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, 1), Vector2(-17, -15), Vector2(-8, -13), Vector2(4, 0)]), feathers)
	draw_set_transform(Vector2.ZERO)
