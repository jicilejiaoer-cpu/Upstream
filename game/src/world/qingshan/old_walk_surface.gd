extends "res://src/world/qingshan/walk_surface.gd"
## The shipped survey includes the modern building footprints and waterfront stairs.
## Replace those footprints with the level yards and buildings of the first act.

const SITE_FILE := "res://data/old_sites.json"

func _configure_sites(data: Dictionary) -> void:
	# Indices in qingshan_walk.json, in survey order. Interleaved homes and trees stay solid.
	var removed := [0, 13, 16, 17, 18, 21, 30, 31, 38, 39, 40, 41, 44, 47, 48, 49, 50]
	removed.append_array([57, 58, 59, 60, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 99, 100, 101])
	removed.reverse()
	for index: int in removed:
		data.walls.remove_at(index)
	data.pads.clear()
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SITE_FILE))
	var clearings := vegetation_clearings(catalog.sites)
	# Posts are trees as well as street fittings. Remove them where growth was cleared.
	data.walls = data.walls.filter(func(wall: Array) -> bool:
		if wall[0] is Array:
			return true
		var point := Vector2(wall[0], wall[1])
		for clearing: Dictionary in clearings:
			if clearing.bounds.has_point(point) and Geometry2D.is_point_in_polygon(point, clearing.polygon):
				return false
		return true
	)
	for site: Dictionary in catalog.sites:
		var yard: Array = site.yard
		if not yard.is_empty():
			data.pads.append([footprint(site, [0, 0, yard[0], yard[1]]), site.origin[1], 2.5])
		for tread: Array in site.get("treads", []):
			data.pads.append([footprint(site, tread), float(site.origin[1]) + float(tread[4]), 0.05])
		for block: Array in site.blocks:
			data.walls.append(footprint(site, block))


static func footprint(site: Dictionary, rect: Array) -> Array:
	var center := Vector2(site.origin[0], site.origin[2])
	var poly: Array = []
	for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var local := Vector2(rect[0], rect[1]) + Vector2(rect[2], rect[3]) * corner * 0.5
		var point := center + local.rotated(-deg_to_rad(site.bearing))
		poly.append([point.x, point.y])
	return poly


static func vegetation_clearings(sites: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for site: Dictionary in sites:
		var polygon := PackedVector2Array()
		for coord: Array in footprint(site, site.clearing):
			polygon.append(Vector2(coord[0], coord[1]))
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			bounds = bounds.expand(point)
		result.append({"bounds": bounds, "polygon": polygon})
	return result
