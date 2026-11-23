extends RefCounted
## All map coordinates use metres, with south along +Z, as in the source survey.

const DEM = preload("res://assets/models/qingshan/heightmap.res")
const CELL := 40.0
const RADIUS := 0.28

var _height: PackedFloat32Array = DEM.map_data.duplicate()
var _bounds: Rect2
var _cells: Dictionary = {}


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/qingshan_walk.json"))
	_configure_sites(data)
	var b: Array = data.bounds
	_bounds = Rect2(b[0], b[1], b[2]-b[0], b[3]-b[1])
	for wall: Array in data.walls:
		if wall[0] is Array:
			_insert_polygon("wall", wall, 0, RADIUS)
		else:
			var p := Vector2(wall[0], wall[1])
			var radius: float = wall[2] + RADIUS
			_insert({"kind":"post", "p":p, "r2":radius*radius}, Rect2(p, Vector2.ZERO).grow(radius))
	for lake: Array in data.lakes:
		_insert_polygon("lake", lake, 0, 0)
	for pad: Array in data.pads:
		_insert_polygon("pad", pad[0], pad[1], pad[2])
	for road: Array in data.roads:
		var line: Array = road[1]
		var width: float = road[0]*0.5 + 0.13
		for i in range(1, line.size()):
			var a := Vector2(line[i-1][0], line[i-1][1])
			var end := Vector2(line[i][0], line[i][1])
			_insert({"kind":"road", "a":a, "b":end, "width":width}, Rect2(a, Vector2.ZERO).expand(end).grow(width))


## Adapt the survey to the buildings and shore visible in this version of the village.
func _configure_sites(data: Dictionary) -> void:
	var shore: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/longwu_waterfront.json"))
	for row: Array in shore.heightRows:
		var start := int(row[0])
		var centimetres: Array = row[1]
		for i in centimetres.size():
			_height[start+i] = float(centimetres[i]) * .01
	# The baked replacement indices refer to the same survey used to build the new shore.
	for key: String in ["walls","pads"]:
		var removed: Array = shore.oldWalls if key == "walls" else shore.oldPads
		for i in range(removed.size()-1,-1,-1):
			data[key].remove_at(int(removed[i]))
		data[key].append_array(shore[key])
	data.lakes.append(shore.water)
	_insert_polygon("bank", shore.gradedBank, 128.82, 0.)


func terrain_height(p: Vector2) -> float:
	var uv := ((p-_bounds.position)/_bounds.size).clamp(Vector2.ZERO, Vector2.ONE)
	var at := uv * Vector2(DEM.map_width-1, DEM.map_depth-1)
	var ix := mini(floori(at.x), DEM.map_width-2)
	var iz := mini(floori(at.y), DEM.map_depth-2)
	var k := iz*DEM.map_width+ix
	return lerpf(lerpf(_height[k], _height[k+1], at.x-ix),
		lerpf(_height[k+DEM.map_width], _height[k+DEM.map_width+1], at.x-ix), at.y-iz)


func floor_height(p: Vector2) -> float:
	var ground := terrain_height(p)
	var surface := ground
	for part: Dictionary in _near(p):
		match part.kind:
			"road":
				if Geometry2D.get_closest_point_to_segment(p, part.a, part.b).distance_to(p) <= part.width:
					surface = maxf(surface, ground + .16)
			"pad":
				if Geometry2D.is_point_in_polygon(p, part.poly):
					surface = maxf(surface, part.level)
				elif part.margin > 0.0:
					var factor := clampf(1.0 - _edge_distance(p, part.poly)/float(part.margin), 0.0, 1.0)
					surface = maxf(surface, lerpf(ground, part.level, factor))
	return surface


func walkable(p: Vector2) -> bool:
	if not _bounds.grow(-40).has_point(p):
		return false
	var wet := false
	var dry_land := false
	var deck := false
	for part: Dictionary in _near(p):
		match part.kind:
			"wall":
				if Geometry2D.is_point_in_polygon(p, part.poly) or _edge_distance(p, part.poly) < RADIUS:
					return false
			"post":
				if p.distance_squared_to(part.p) < part.r2:
					return false
			"bank":
				dry_land = Geometry2D.is_point_in_polygon(p, part.poly) and terrain_height(p) > part.level + .12
			"lake":
				wet = wet or Geometry2D.is_point_in_polygon(p, part.poly)
			"pad":
				deck = deck or Geometry2D.is_point_in_polygon(p, part.poly)
	return not wet or deck or dry_land


func can_step(from: Vector2, to: Vector2) -> bool:
	return walkable(to) and floor_height(to) - floor_height(from) <= .33 + .8*from.distance_to(to)


func _near(p: Vector2) -> Array:
	return _cells.get(Vector2i((p/CELL).floor()), [])


func _insert_polygon(kind: String, points: Array, level: float, margin: float) -> void:
	var poly := PackedVector2Array()
	for pair: Array in points:
		poly.append(Vector2(pair[0], pair[1]))
	var area := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		area = area.expand(p)
	_insert({"kind":kind, "poly":poly, "level":level, "margin":margin}, area.grow(margin))


func _insert(part: Dictionary, area: Rect2) -> void:
	var first := Vector2i((area.position/CELL).floor())
	var last := Vector2i((area.end/CELL).floor())
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var cell := Vector2i(x,z)
			if not _cells.has(cell):
				_cells[cell] = []
			_cells[cell].append(part)


func _edge_distance(p: Vector2, polygon: PackedVector2Array) -> float:
	var closest := INF
	for i in polygon.size():
		var point := Geometry2D.get_closest_point_to_segment(p,polygon[i-1],polygon[i])
		closest = minf(closest,p.distance_squared_to(point))
	return sqrt(closest)
