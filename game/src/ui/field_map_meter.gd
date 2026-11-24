extends Control
## Blue tens and ochre units are counted separately, in two rows just like the printed proof.
const PEN := preload("res://assets/field_desk/register/visit_hand.ttf")
const TEN := preload("res://assets/field_atlas/icons/tens.png")
const ONE := preload("res://assets/field_atlas/icons/ones.png")

var fund := false
var value := -1
var tens := 0
var ones := 0
var ink := Color("697d63")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_reading(amount: int) -> void:
	value = amount
	@warning_ignore("integer_division")
	tens = maxi(0, value) / 10
	ones = maxi(0, value) % 10
	queue_redraw()


func _draw() -> void:
	if not is_visible_in_tree() or size.x <= 0 or size.y <= 0:
		return
	if fund:
		_draw_denomination(TEN, tens, size.y * .33)
		_draw_denomination(ONE, ones, size.y * .70)
		if value <= 0:
			draw_arc(Vector2(size.x * .20, size.y*.50), size.y*.14, .10, TAU-.13, 24, Color("897d6288"), 1.0, true)
		return
	var center := size * .5
	var radius := minf(size.x, size.y) * .45
	var stroke := maxf(.85, radius * .065)
	if value < 0:
		for n in 12:
			var a := -PI * .5 + TAU * n / 12.0
			draw_arc(center, radius, a, a + .27, 6, Color("7c7a6f80"), stroke, true)
		return
	draw_arc(center, radius, 0.0, TAU, 64, Color("8f866ca6"), stroke, true)
	if value > 0:
		draw_arc(center, radius, -PI * .5, -PI * .5 + TAU * clampi(value, 0, 100) / 100.0, 64, ink, stroke * 1.9, true)


func _draw_denomination(image: Texture2D, count: int, y: float) -> void:
	if count == 0:
		return
	var diameter := minf(size.y * .32, size.x / maxi(4, mini(10, count)))
	if count > 10:
		draw_texture_rect(image, Rect2(0, y-diameter*.5, diameter, diameter), false)
		draw_string(PEN, Vector2(diameter, y + diameter*.36), "×%d" % count,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - diameter, maxi(8,roundi(diameter)), Color("525946"))
		return
	for i in count:
		draw_texture_rect(image, Rect2(i*diameter, y-diameter*.5, diameter, diameter), false)
