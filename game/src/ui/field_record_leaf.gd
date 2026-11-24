extends Control
## The bound edge and the rulings stay on the paper when its contents change.

const STOCK = preload("res://assets/field_desk/panorama/rag_paper.webp")

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(Vector2(-7, 5), size + Vector2(13, 4)), Color("#2a2c2377"))
	draw_rect(Rect2(Vector2(4, 4), size), Color("#b8a983"))
	draw_texture_rect(STOCK, r, true, Color("#fff9e9"))
	draw_rect(r, Color("#857a60"), false, 1.0)
	draw_rect(Rect2(0, 0, 10, size.y), Color("#526454"))
	draw_rect(Rect2(10, 0, 4, size.y), Color("#594c394d"))
	draw_line(Vector2(25, 15), Vector2(25, size.y - 15), Color("#ac735b65"), 1.0, true)
	draw_rect(Rect2(364, 60, 46, 41), Color("#965840bb"), false, 1.5)
	draw_rect(Rect2(367, 63, 40, 35), Color("#a0634955"), false, 1.0)
	for y in [size.y * .19, size.y * .82]:
		draw_circle(Vector2(6, y + 1), 3, Color("#514634"))
		draw_circle(Vector2(6, y), 2, Color("#baaa78"))
