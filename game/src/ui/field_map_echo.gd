extends Control
## Brush marks are registered to the original atlas within the 2014 survey's printed border.

const ATLAS_ON_SHEET := Rect2(75.0 / 2230.0, 249.0 / 1620.0, 2080.0 / 2230.0, 1150.0 / 1620.0)
# Plain-ink plate coordinates from 游戏底图/地标与游线.geojson, also used by
# field_desk/printwork.py to engrave the market and the reservoir on this sheet.
const MARKET_ON_PLATE := Vector2(.2649467, .7804205)
const RESERVOIR_ON_PLATE := Vector2(.6816046, .5236846)
const TINT := {
	"bamboo": Color("526641"), "water": Color("387374"), "hearth": Color("99542f"),
	"hall_fund": Color("8b382b"), "school_bell": Color("88682e"), "market_lantern": Color("a04729"),
	"fund_return": Color("95692c"), "veto_seal": Color("a83e31"), "night_school": Color("9d6637"), "firefly_creek": Color("657228"), "river_pact": Color("376a62"),
	"ledger_hearth": Color("9b4e2b"), "sample_mark": Color("2f6d6c"), "camphor_seal": Color("8f3529"), "slope_ban": Color("356f64"), "hall_beam": Color("7d552c"),
}

var _fund_road := Curve2D.new()
var _anchors: Dictionary[String, Vector2] = {}
var _kind := ""
var _brief := ""
var _sheet := Rect2()
var _tickets: Array[Rect2] = []
var _fade: Tween
var _reveal := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atlas: Dictionary = GameStore.content.chapter_map
	var chapter: Dictionary[String, Vector2] = {}
	for node: Dictionary in atlas.nodes:
		if node.id == "bamboo":
			chapter.bamboo = Vector2(node.anchor[0], node.anchor[1])
	for pin: Dictionary in atlas.pins:
		# A name slip stands at the place where its task is registered.
		var places: Array = TaskLink.tasks().get(pin.id, {}).get("sites", [])
		if "lake" in places:
			chapter.water = Vector2(pin.anchor[0], pin.anchor[1])
		elif "market" in places:
			chapter.hearth = Vector2(pin.anchor[0], pin.anchor[1])
	# Chapter anchors include the guide's illustrated side column. Register the
	# two common landmarks before projecting the uphill bamboo parcel.
	var scale_on_plate := (RESERVOIR_ON_PLATE - MARKET_ON_PLATE) / (chapter.water - chapter.hearth)
	for id: String in chapter:
		var plate := MARKET_ON_PLATE + (chapter[id] - chapter.hearth) * scale_on_plate
		_anchors[id] = ATLAS_ON_SHEET.position + plate * ATLAS_ON_SHEET.size
	var field_atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_atlas.json"))
	var extent := Vector2(field_atlas.extent[0], field_atlas.extent[1])
	var landmarks := {
		"hall_fund": "hall", "school_bell": "nature", "market_lantern": "market", "fund_return": "lake",
		"veto_seal": "lake", "night_school": "school", "firefly_creek": "lake", "river_pact": "hall",
		"ledger_hearth": "market", "sample_mark": "lake", "camphor_seal": "visitor", "slope_ban": "lake", "hall_beam": "library",
	}
	for mark: String in landmarks:
		var point: Array = field_atlas.sites[landmarks[mark]].point
		var plate := Vector2(point[0], point[1]) / extent
		_anchors[mark] = ATLAS_ON_SHEET.position + plate * ATLAS_ON_SHEET.size

	_trace_fund_road(field_atlas, extent)


func _trace_fund_road(atlas: Dictionary, extent: Vector2) -> void:
	var visitor := Vector2(atlas.sites.visitor.point[0], atlas.sites.visitor.point[1])
	var reservoir := Vector2(atlas.sites.lake.point[0], atlas.sites.lake.point[1])
	var shortest := INF
	var uphill := PackedVector2Array()
	# Select the surveyed approach that ends at the dam, respecting its recorded direction.
	for route: Dictionary in atlas.routes:
		var path := PackedVector2Array()
		for p: Array in route.points:
			path.append(Vector2(p[0], p[1]))
		if path.size() < 2:
			continue
		if path[0].distance_squared_to(reservoir) < path[-1].distance_squared_to(reservoir):
			path.reverse()
		var distance := path[-1].distance_squared_to(reservoir)
		if distance < shortest:
			shortest = distance
			uphill = path
	if uphill.is_empty():
		return
	var junction := 0
	for index in range(1, uphill.size()):
		if uphill[index].distance_squared_to(visitor) < uphill[junction].distance_squared_to(visitor):
			junction = index
	_fund_road.bake_interval = .0015
	var journey := PackedVector2Array([visitor])
	journey.append_array(uphill.slice(junction))
	journey.append(reservoir)
	for p: Vector2 in journey:
		_fund_road.add_point(ATLAS_ON_SHEET.position + p / extent * ATLAS_ON_SHEET.size)


func fit(sheet: Rect2, ticket_bounds: Array[Rect2]) -> void:
	_sheet = sheet
	_tickets = ticket_bounds
	queue_redraw()


func present(kind: String, brief: String) -> void:
	if _fade:
		_fade.kill()
	_kind = kind
	_brief = brief
	_reveal = 1.0
	visible = _anchors.has(kind)
	if visible and not EntryPreferences.reduced_motion:
		_reveal = 0.0
		_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if kind == "fund_return":
			_fade.set_trans(Tween.TRANS_LINEAR)
		_fade.tween_method(_set_reveal, 0.0, 1.0, 1.35 if kind == "fund_return" else .38)
	queue_redraw()


func _set_reveal(amount: float) -> void:
	_reveal = amount
	queue_redraw()


func _draw() -> void:
	if not _anchors.has(_kind) or not _sheet.has_area():
		return
	var origin := _sheet.position + _anchors[_kind] * _sheet.size
	var radius := clampf(minf(_sheet.size.x, _sheet.size.y) * .032, 12.0, 32.0)
	var at := _ink_position(origin, radius)
	var ink: Color = TINT[_kind]
	ink.a = _reveal
	if _kind == "fund_return":
		ink.a = minf(_reveal * 6, 1.0)
		_draw_returning_tokens(radius, ink)
	draw_set_transform(at, 0, Vector2.ONE * radius)
	match _kind:
		"bamboo":
			_bamboo(ink)
		"water":
			_water(ink)
		"hearth":
			_hearth(ink)
		"hall_fund":
			_hall_fund(ink)
		"school_bell":
			_school_bell(ink)
		"market_lantern":
			_market_lantern(ink)
		"river_pact":
			_river_pact(ink)
		"firefly_creek":
			_firefly_creek(ink)
		"night_school":
			_night_school(ink)
		"veto_seal":
			_veto_seal(ink)
		"fund_return":
			draw_arc(Vector2(0, -.13), .55, .08, PI - .08, 24, ink, .09, true)
			draw_line(Vector2(-.37, .47), Vector2(.37, .47), ink, .08, true)
		"ledger_hearth":
			_ledger_hearth(ink)
		"sample_mark":
			_sample_mark(ink)
		"camphor_seal":
			_camphor_seal(ink)
		"slope_ban":
			_slope_ban(ink)
		"hall_beam":
			_hall_beam(ink)
	draw_set_transform(Vector2.ZERO)
	if _brief.is_empty():
		return
	var font := get_theme_default_font()
	var px := roundi(clampf(_sheet.size.x * (.027 if size.x < .78 * size.y else .016), 15.0, 36.0))
	var max_width := _sheet.size.x * .39
	var text_width := minf(max_width, font.get_string_size(_brief, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var box := _caption_bounds(at, Vector2(text_width + 16.0, font.get_height(px) + 7.0), radius)
	var end := Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
	var direction := at.direction_to(end)
	var middle := end - direction * minf(12.0, radius * .50)
	draw_polyline(PackedVector2Array([at + direction * radius * .72, middle, end]), Color(ink, .84 * _reveal), 1.6, true)
	draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0.06, 0.12, 0.10, 0.18 * _reveal))
	draw_rect(box, Color(Color("f5edd6"), .96 * _reveal))
	draw_rect(box, Color(Color("b6955c"), .55 * _reveal), false, 1.0)
	draw_line(Vector2(box.position.x, box.end.y), box.end, Color(ink, .86 * _reveal), 1.8, true)
	draw_string(font, box.position + Vector2(8.0, 3.0 + font.get_ascent(px)), _brief,
		HORIZONTAL_ALIGNMENT_LEFT, text_width + 1.0, px, ink)


func _ink_position(origin: Vector2, r: float) -> Vector2:
	# A bamboo parcel may lie beneath a pinned building. Paint on the adjoining
	# visible part of the slope, without covering the original printed place name.
	for direction: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP,
			Vector2.DOWN, Vector2(-1, -.7), Vector2(1, -.7), Vector2(-1.8, 0), Vector2(1.8, 0)]:
		var point := origin + direction * r * 2
		var footprint := Rect2(point - Vector2.ONE * r, Vector2.ONE * r * 2)
		var clear := true
		for reserved in _tickets:
			if reserved.intersects(footprint):
				clear = false
				break
		if clear:
			return point
	return origin


func _caption_bounds(at: Vector2, extent: Vector2, r: float) -> Rect2:
	var inner := _sheet.grow(-6)
	# The titles and their engraved buildings are reserved. Try the open slope first.
	var choices: Array[Vector2] = [
		Vector2(-extent.x - r * 1.2, -extent.y - r), Vector2(r * 1.3, -extent.y - r),
		Vector2(r, r * 1.6), Vector2(-extent.x - r, r * 1.8),
		Vector2(-extent.x * .55, -extent.y - r * 3.7), Vector2(-extent.x * .4, r * 3.5)]
	var best := Rect2(at, extent)
	var least := INF
	for offset in choices:
		var p := (at + offset).clamp(inner.position, inner.end - extent)
		var box := Rect2(p, extent)
		var overlap := 0.0
		for reserved in _tickets:
			overlap += box.intersection(reserved).get_area()
		if overlap < least:
			least = overlap
			best = box
			if overlap <= 0.0:
				break
	return best


func _bamboo(ink: Color) -> void:
	for stem in [-.49, .05, .50]:
		var root := Vector2(stem * .66, .65)
		var tip := Vector2(stem * 1.35, -.79 - .22 * cos(stem * 4.0))
		draw_line(root, tip, ink, .057, true)
		for n in 3:
			var joint := root.lerp(tip, .22 + .24 * n)
			var sign_x := -1.0 if n == 1 else 1.0
			var leaf := joint + Vector2(.40 * sign_x, -.28)
			draw_colored_polygon(PackedVector2Array([joint, joint.lerp(leaf, .5) + Vector2(0, -.068), leaf, joint.lerp(leaf, .6)]), ink)


func _water(ink: Color) -> void:
	for row in 3:
		var wave := PackedVector2Array()
		for i in 25:
			var a := lerpf(.18, PI - .16, i / 24.0)
			wave.append(Vector2(cos(a) * (.50 + row * .28), -.42 + row * .25 + sin(a) * .23))
		draw_polyline(wave, ink, .06, true)


func _hearth(ink: Color) -> void:
	for i in 3:
		var smoke := PackedVector2Array()
		for j in 14:
			var y := j / 13.0
			smoke.append(Vector2((i - 1) * .31 + sin(y * 5.1 + i) * .11, .20 - y * (1.18 - .15 * i)))
		draw_polyline(smoke, Color(ink, ink.a * (.8 - i * .09)), .068, true)
	draw_polyline(PackedVector2Array([Vector2(-.72,.52),Vector2(-.10,.18),Vector2(.72,.53)]), ink, .093, true)
	draw_line(Vector2(.29,.36), Vector2(.29,.03), ink, .11, true)


func _hall_fund(ink: Color) -> void:
	# Traditional vermilion square seal flanked by 3 indigo ten-tokens + 3 ochre one-tokens.
	var seal_rect := Rect2(Vector2(-.42, -.42), Vector2(.84, .84))
	draw_rect(seal_rect, Color(ink, ink.a * .18), true)
	draw_rect(seal_rect, ink, false, .085)
	draw_rect(seal_rect.grow(-.11), Color(ink, ink.a * .78), false, .04)
	var indigo := Color(Color("31586a"), ink.a)
	var ochre := Color(Color("b67a34"), ink.a)
	for i in 3:
		var x := -.34 + float(i) * .34
		draw_circle(Vector2(x, -.74), .11, indigo)
		draw_circle(Vector2(x, .74), .10, ochre)


func _school_bell(ink: Color) -> void:
	# The brass bell hangs from the eave, with two short sound waves at its rim.
	draw_line(Vector2(0, -.85), Vector2(0, -.51), ink, .07, true)
	var body := PackedVector2Array([Vector2(-.48,.31), Vector2(-.34,.12), Vector2(-.29,-.25),
		Vector2(-.22,-.42), Vector2(0,-.52), Vector2(.22,-.42), Vector2(.29,-.25),
		Vector2(.34,.12), Vector2(.48,.31)])
	draw_colored_polygon(body, Color(ink, ink.a * .19))
	body.append(body[0])
	draw_polyline(body, ink, .055, true)
	draw_circle(Vector2(0,.40), .09, ink)
	for side in [-1.0, 1.0]:
		var start := PI - .42 if side < 0.0 else -.42
		draw_arc(Vector2.ZERO, .79, start, start + .84, 12, ink, .046, true)


func _market_lantern(ink: Color) -> void:
	var shell := PackedVector2Array([Vector2(-.34, -.48), Vector2(-.54, -.19),
		Vector2(-.54, .11), Vector2(-.32, .42), Vector2(.32, .42),
		Vector2(.54, .11), Vector2(.54, -.19), Vector2(.34, -.48), Vector2(-.34, -.48)])
	draw_colored_polygon(shell.slice(0, 8), Color(Color("e9b85a"), ink.a * .85))
	draw_polyline(shell, ink, .07, true)
	draw_line(Vector2(0, -.84), Vector2(0, -.48), ink, .05, true)
	for x in [-.18, .18]:
		draw_line(Vector2(x, -.43), Vector2(x, .37), ink, .04, true)
	draw_line(Vector2(0, .42), Vector2(0, .78), ink, .07, true)


func _draw_returning_tokens(radius: float, ink: Color) -> void:
	if _fund_road.point_count < 2:
		return
	var road := PackedVector2Array()
	for p: Vector2 in _fund_road.get_baked_points():
		road.append(_sheet.position + p * _sheet.size)
	draw_polyline(road, Color(ink, ink.a * .62), maxf(radius * .075, 1.25), true)
	var length := _fund_road.get_baked_length()
	var coin_radius := maxf(3.0, radius * .24)
	for i in 10:
		var travel := clampf((_reveal - .032 * i) / .70, 0, 1)
		if EntryPreferences.reduced_motion:
			travel = (i + 1.0) / 10.0
		elif travel <= 0.0 or (travel >= 1.0 and i < 9):
			continue
		var p := _sheet.position + _fund_road.sample_baked(length * travel) * _sheet.size
		draw_circle(p, coin_radius, Color(Color("f0cb72"), ink.a), true, -1, true)
		draw_arc(p, coin_radius, 0, TAU, 16, ink, maxf(1.0, coin_radius * .22), true)
		draw_rect(Rect2(p - Vector2.ONE * coin_radius * .24, Vector2.ONE * coin_radius * .48), ink)


func _veto_seal(ink: Color) -> void:
	var border := Rect2(-.68, -.68, 1.36, 1.36)
	draw_rect(border, Color(ink, .15 * ink.a))
	draw_rect(border, ink, false, .09)
	draw_rect(border.grow(-.12), ink, false, .035)
	# Hand-cut strokes of 否 on the village seal.
	draw_line(Vector2(-.36, -.35), Vector2(.36, -.35), ink, .07, true)
	draw_line(Vector2(.12, -.32), Vector2(-.32, -.02), ink, .07, true)
	draw_line(Vector2(.01, -.24), Vector2(.01, .03), ink, .067, true)
	draw_line(Vector2(.15, -.19), Vector2(.32, -.04), ink, .062, true)
	draw_rect(Rect2(-.24, .11, .48, .25), ink, false, .068)


func _night_school(ink: Color) -> void:
	# Two lit windows under the broad timber umbrella of the school courtyard.
	draw_polyline(PackedVector2Array([Vector2(-.91, -.13), Vector2(-.34, -.29),
		Vector2(0, -.57), Vector2(.34, -.29), Vector2(.91, -.13)]), ink, .075, true)
	draw_line(Vector2(0, -.48), Vector2(0, .47), ink, .065, true)
	for x in [-.40, .40]:
		var window := Rect2(x - .18, .02, .36, .30)
		draw_rect(window, Color(Color("e8b75b"), .90 * ink.a))
		draw_rect(window, ink, false, .044)
		draw_line(Vector2(x, .02), Vector2(x, .32), ink, .035, true)
	draw_line(Vector2(-.68, .47), Vector2(.68, .47), ink, .07, true)


func _firefly_creek(ink: Color) -> void:
	# Three rising lights reflect in a short double brushstroke of stream water.
	for center: Vector2 in [Vector2(-.57, -.12), Vector2(.03, -.55), Vector2(.58, -.26)]:
		draw_circle(center, .18, Color(ink, ink.a * .22), true, -1, true)
		draw_circle(center, .08, ink, true, -1, true)
	for offset in [0.0, .23]:
		var stroke := PackedVector2Array()
		for j in 24:
			var x := lerpf(-.77, .77, j / 23.0)
			stroke.append(Vector2(x, .23 + offset + sin(x * 4.3 + offset) * .09))
		draw_polyline(stroke, ink, .052, true)


func _river_pact(ink: Color) -> void:
	var confluence := Vector2(.04, .21)
	var sources := [Vector2(-.68, -.42), Vector2(-.52, .05), Vector2(-.03, -.78),
			Vector2(.65, -.49), Vector2(.79, -.04)]
	for source: Vector2 in sources:
		var elbow := Vector2(source.x * .60, source.y + .34)
		draw_polyline(PackedVector2Array([source, elbow, confluence]), ink, .062, true)
		draw_circle(source, .082, Color(Color("a65136"), ink.a), true, -1, true)
	draw_polyline(PackedVector2Array([confluence, Vector2(-.12, .49), Vector2(.17, .78)]), ink, .11, true)


func _ledger_hearth(ink: Color) -> void:
	# Open village ledger pages warmed by a vermilion seal dot above.
	draw_rect(Rect2(-.62, -.12, .56, .66), Color(Color("efe1be"), ink.a * .75))
	draw_rect(Rect2(.06, -.12, .56, .66), Color(Color("efe1be"), ink.a * .75))
	draw_rect(Rect2(-.62, -.12, .56, .66), ink, false, .065)
	draw_rect(Rect2(.06, -.12, .56, .66), ink, false, .065)
	for y in [.08, .26, .42]:
		draw_line(Vector2(-.48, y), Vector2(-.20, y), Color(ink, ink.a * .78), .04, true)
		draw_line(Vector2(.20, y), Vector2(.48, y), Color(ink, ink.a * .78), .04, true)
	draw_circle(Vector2(0, -.46), .16, Color(Color("a83e31"), ink.a * .85), true, -1, true)


func _sample_mark(ink: Color) -> void:
	# LW-N1 shore stake and clear water sampling bottle over ripples.
	draw_rect(Rect2(-.18, -.58, .36, .16), ink, false, .055)
	draw_rect(Rect2(-.30, -.42, .60, .62), Color(Color("a6d2cf"), ink.a * .45))
	draw_rect(Rect2(-.30, -.42, .60, .62), ink, false, .065)
	draw_line(Vector2(-.26, -.08), Vector2(.26, -.08), ink, .05, true)
	draw_arc(Vector2(0, .34), .58, .22, PI - .22, 18, ink, .055, true)


func _camphor_seal(ink: Color) -> void:
	# Vermilion entrustment seal crowned with two camphor leaves.
	var seal := Rect2(-.44, -.26, .88, .88)
	draw_rect(seal, Color(ink, ink.a * .18))
	draw_rect(seal, ink, false, .085)
	draw_line(Vector2(-.24, .06), Vector2(.24, .06), ink, .06, true)
	draw_line(Vector2(0, -.12), Vector2(0, .42), ink, .06, true)
	var leaf := Color(Color("4c6b42"), ink.a)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -.32), Vector2(-.42, -.58), Vector2(-.18, -.78), Vector2(0, -.54)]), leaf)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -.32), Vector2(.42, -.58), Vector2(.18, -.78), Vector2(0, -.54)]), leaf)


func _slope_ban(ink: Color) -> void:
	# Clear watershed rings with a diagonal slash against runoff.
	draw_arc(Vector2.ZERO, .58, 0, TAU, 24, ink, .075, true)
	draw_line(Vector2(-.40, -.40), Vector2(.40, .40), Color(Color("9d3a2c"), ink.a), .08, true)
	draw_arc(Vector2(0, .18), .30, .20, PI - .20, 14, ink, .05, true)


func _hall_beam(ink: Color) -> void:
	# Raised timber truss beam with three warm library pendants.
	draw_polyline(PackedVector2Array([Vector2(-.82, .05), Vector2(0, -.58), Vector2(.82, .05)]), ink, .085, true)
	draw_line(Vector2(-.68, .05), Vector2(.68, .05), ink, .075, true)
	for x in [-.38, 0.0, .38]:
		draw_line(Vector2(x, .05), Vector2(x, .34), ink, .045, true)
		draw_circle(Vector2(x, .42), .10, Color(Color("e8b75b"), ink.a * .92), true, -1, true)
