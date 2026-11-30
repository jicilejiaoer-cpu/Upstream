extends Control
## The bound edge and the rulings stay on the paper when its contents change.

const STOCK = preload("res://assets/field_desk/panorama/rag_paper.webp")

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Layered soft paper drop shadows
	draw_rect(Rect2(Vector2(-10, 9), size + Vector2(18, 8)), Color("#0a17142e"))
	draw_rect(Rect2(Vector2(-5, 5), size + Vector2(9, 4)), Color("#0f1f1b44"))
	# Underlying stacked folio edge
	draw_rect(Rect2(Vector2(4, 4), size), Color("#c2b38e"))
	draw_texture_rect(STOCK, r, true, Color("#fcf6e6"))
	draw_rect(r, Color("#9e885d"), false, 1.0)

	# Song brocade dark-jade spine binding + gilded thread stitching
	draw_rect(Rect2(0, 0, 12, size.y), Color("#193832"))
	draw_line(Vector2(10.5, 8), Vector2(10.5, size.y - 8), Color("#d4b26f88"), 1.0, true)
	draw_rect(Rect2(12, 0, 4, size.y), Color("#2a241933"))

	# Traditional vertical double ledger margin rules
	draw_line(Vector2(25, 16), Vector2(25, size.y - 16), Color("#a85d4472"), 1.1, true)
	draw_line(Vector2(28, 16), Vector2(28, size.y - 16), Color("#b8955c44"), 0.8, true)

	# Carved double-border cinnabar seal box
	draw_rect(Rect2(364, 60, 46, 41), Color("#9e3826cc"), false, 1.6)
	draw_rect(Rect2(367, 63, 40, 35), Color("#b04c3666"), false, 1.0)

	# Brass binding eyelets with specular rim
	for y in [size.y * .19, size.y * .82]:
		draw_circle(Vector2(6, y + 1.0), 3.4, Color("#122420aa"), true, -1.0, true)
		draw_circle(Vector2(6, y), 2.8, Color("#c9a968"), true, -1.0, true)
		draw_circle(Vector2(6, y), 1.3, Color("#243b35"), true, -1.0, true)
