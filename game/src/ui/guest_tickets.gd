extends Control
## One printed ticket per bookable guest. Red tickets lie beyond village capacity.

var booking: Dictionary
var limit: int
var total: int


func _draw() -> void:
	var pitch := size.x / total
	for i in total:
		var ticket := Rect2(Vector2(i * pitch + 1.5, 3), Vector2(pitch - 3, size.y - 6))
		var color := Color("#e5e1d1")
		if i < int(booking["guests"]):
			color = Color("#45765b") if i < int(booking["capacity"]) else Color("#aa5035")
		elif i < limit:
			color = Color("#c6d2b7")
		draw_rect(ticket, color)
		draw_circle(Vector2(ticket.get_center().x, ticket.position.y), 2.8, Color("#f6f2e5"))
		draw_circle(Vector2(ticket.get_center().x, ticket.end.y), 2.8, Color("#f6f2e5"))
	var edge := minf(float(booking["capacity"]), total) * pitch
	draw_line(Vector2(edge, 0), Vector2(edge, size.y), Color("#8e632d"), 2)
