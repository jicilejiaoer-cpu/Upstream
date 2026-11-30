extends Control
## Blue tens and ochre units are counted separately, in two rows just like the printed proof.
const PEN := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const TEN := preload("res://assets/field_atlas/icons/tens.png")
const ONE := preload("res://assets/field_atlas/icons/ones.png")

var fund := false
var value := -1
var tens := 0
var ones := 0
var ink := Color("2b6e5f")
var _shown_arc := 0.0
var _arc_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_reading(amount: int) -> void:
	var prev := value
	value = amount
	@warning_ignore("integer_division")
	tens = maxi(0, value) / 10
	ones = maxi(0, value) % 10
	var target_arc := clampf(float(maxi(0, value)) / 100.0, 0.0, 1.0)
	if _arc_tween:
		_arc_tween.kill()
	if not fund and value >= 0 and prev != value and is_inside_tree() and not EntryPreferences.reduced_motion:
		_arc_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_arc_tween.tween_method(_set_arc, _shown_arc, target_arc, 0.44)
	else:
		_shown_arc = target_arc
	queue_redraw()


func _set_arc(v: float) -> void:
	_shown_arc = v
	queue_redraw()


func _draw() -> void:
	if not is_visible_in_tree() or size.x <= 0 or size.y <= 0:
		return
	if fund:
		_draw_denomination(TEN, tens, size.y * .33)
		_draw_denomination(ONE, ones, size.y * .70)
		if value <= 0:
			draw_arc(Vector2(size.x * .20, size.y * .50), size.y * .14, .10, TAU - .13, 24, Color("897d6288"), 1.1, true)
		return
	var center := size * .5
	var radius := minf(size.x, size.y) * .45
	var stroke := maxf(.95, radius * .070)
	if value < 0:
		for n in 12:
			var a := -PI * .5 + TAU * n / 12.0
			draw_arc(center, radius, a, a + .27, 6, Color("7c7a6f80"), stroke, true)
		return
	draw_arc(center, radius + stroke * 1.15, 0.0, TAU, 64, Color("b59b6a44"), maxf(0.75, stroke * 0.45), true)
	draw_arc(center, radius, 0.0, TAU, 64, Color("8a806699"), stroke, true)
	if _shown_arc > 0.002:
		var end_ang := -PI * .5 + TAU * _shown_arc
		draw_arc(center, radius, -PI * .5, end_ang, 64, ink, stroke * 2.05, true)
		var tip := center + Vector2(cos(end_ang), sin(end_ang)) * radius
		draw_circle(tip, stroke * 1.35, ink, true, -1.0, true)


func _draw_denomination(image: Texture2D, count: int, y: float) -> void:
	if count == 0:
		return
	var diameter := minf(size.y * .32, size.x / maxi(4, mini(10, count)))
	if count > 10:
		draw_texture_rect(image, Rect2(0, y - diameter * .5, diameter, diameter), false)
		draw_string(PEN, Vector2(diameter, y + diameter * .36), "×%d" % count,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - diameter, maxi(8, roundi(diameter)), Color("2c3b33"))
		return
	for i in count:
		draw_texture_rect(image, Rect2(i * diameter, y - diameter * .5, diameter, diameter), false)
