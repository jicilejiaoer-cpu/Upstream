extends RefCounted
## The foldout and the living survey share all four edges. Spare space on tall
## phones and ultrawide displays is paper, so no printed geographic edge is lost.
static func sheet_rect(view_size: Vector2) -> Rect2:
	var width := minf(view_size.x, view_size.y * 2.23)
	var height := minf(view_size.y, width / .86)
	var print_size := Vector2(width, height)
	return Rect2((view_size - print_size) * .5, print_size)
