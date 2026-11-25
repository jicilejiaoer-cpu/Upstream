extends Control
## Map mark for the location tab; the open circle marks a usable object in world space.
@export var world_point := false
const IVORY := Color("#fff4d6")
const BRASS := Color("#d6bb83")
const INK := Color("#203b32")

func _draw() -> void:
	var mid := size * 0.5
	if world_point:
		draw_line(mid + Vector2(0, 6), mid + Vector2(0, 19), INK, 4, true)
		draw_line(mid + Vector2(0, 6), mid + Vector2(0, 19), IVORY, 2, true)
		draw_circle(mid, 8.0, INK, true, -1, true)
		draw_arc(mid, 6.0, 0, TAU, 32, IVORY, 2, true)
		draw_circle(mid, 2.0, BRASS, true, -1, true)
		return
	draw_arc(mid, 19, 0, TAU, 72, BRASS, 1.2, true)
	draw_polyline(PackedVector2Array([mid+Vector2(-14,4),mid+Vector2(-5,-7),mid+Vector2(0,-2),mid+Vector2(5,-9),mid+Vector2(14,3)]), IVORY, 1.5, true)
	for line in [6, 10]:
		draw_polyline(PackedVector2Array([mid+Vector2(-10,line),mid+Vector2(-3,line-1),mid+Vector2(4,line+1),mid+Vector2(10,line)]), BRASS, 1.2, true)
