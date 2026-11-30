extends RefCounted
## The foldout and the living survey share all four edges. Spare space on tall
## phones and ultrawide displays is paper, so no printed geographic edge is lost.
static func sheet_rect(view_size: Vector2) -> Rect2:
	var width := minf(view_size.x, view_size.y * 2.23)
	var height := minf(view_size.y, width / .86)
	var print_size := Vector2(width, height)
	return Rect2((view_size - print_size) * .5, print_size)

## Place the actual portrait and caption near their geographic point. A closest
## free rectangle starts at either its original coordinate or an obstacle edge.
static func pin_position(preferred: Rect2, plate: Rect2, obstacles: Array[Rect2], gap: float) -> Vector2:
	var last := (plate.end - preferred.size).max(plate.position)
	var first := preferred.position.clamp(plate.position, last)
	var xs := PackedFloat32Array([first.x])
	var ys := PackedFloat32Array([first.y])
	var blocked: Array[Rect2] = []
	var fits := true
	for obstacle in obstacles:
		var rect := obstacle.grow(gap)
		blocked.append(rect)
		if rect.intersects(Rect2(first, preferred.size)):
			fits = false
		for x: float in [rect.position.x - preferred.size.x, rect.end.x]:
			if x >= plate.position.x and x <= last.x:
				xs.append(x)
		for y: float in [rect.position.y - preferred.size.y, rect.end.y]:
			if y >= plate.position.y and y <= last.y:
				ys.append(y)
	if fits:
		return first
	var closest := first
	var best_distance := INF
	for x in xs:
		for y in ys:
			var candidate := Rect2(Vector2(x, y), preferred.size)
			var distance := preferred.position.distance_squared_to(candidate.position)
			if distance >= best_distance:
				continue
			var clear := true
			for rect in blocked:
				# Unpadded ink bounds still retain the gap at a shared float edge.
				if candidate.intersects(rect.grow(-0.05)):
					clear = false
					break
			if clear:
				closest = candidate.position
				best_distance = distance
	return closest
