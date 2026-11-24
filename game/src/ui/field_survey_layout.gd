extends RefCounted
## The final open-book frame and the panorama project the chart into the same rectangle.

static func footer_height(view_size: Vector2) -> float:
	return clampf(view_size.x * 0.14, 66.0, 170.0) if has_site_index(view_size) else 76.0


static func has_site_index(view_size: Vector2) -> bool:
	return view_size.x < view_size.y * 0.78


static func index_row_height(view_size: Vector2) -> float:
	return maxf(40.0, view_size.x * 0.10)


static func sheet_rect(view_size: Vector2) -> Rect2:
	var available := view_size.y - footer_height(view_size)
	if has_site_index(view_size):
		available -= 4.0 * index_row_height(view_size) + 26.0
	var min_aspect := 1.15 if has_site_index(view_size) else 1.0
	var height := maxf(1.0, minf(available, view_size.x / min_aspect))
	var width := minf(view_size.x, 2.16 * height)
	var top := 0.0 if has_site_index(view_size) else (available - height) * 0.5
	return Rect2(Vector2((view_size.x - width) * 0.5, top), Vector2(width, height))
