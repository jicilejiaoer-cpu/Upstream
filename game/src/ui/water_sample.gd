extends BaseButton
## Lift a sample from the reservoir. Its colour follows the water that actually arrived.

signal sampled

var filled := false
var _level := 0.0
var _clock := 0.0
var _label := ""
var _result := ""
var _water := Color.WHITE
var _filling: Tween


func _ready() -> void:
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	pressed.connect(take_sample)


func prepare(report: Dictionary) -> void:
	if _filling:
		_filling.kill()
	_filling = null
	_level = 0.0
	_clock = 0.0
	filled = false
	var copy: Dictionary = GameStore.content.ui["marketDay"]
	var grade: String = GameStore.content.ui["roundtable"]["classShort"][int(report["classAfter"]) - 1]
	_label = copy["scoop"]
	_result = String(copy["bottle"]) % [grade, report["cAfter"]]
	_water = Color("#67ceb6").lerp(Color("#b99a55"), smoothstep(16, 68, float(report["cAfter"])))
	queue_redraw()


func take_sample() -> void:
	if filled or (_filling and _filling.is_running()):
		return
	GameStore.sfx_requested.emit("splash")
	_filling = create_tween()
	_filling.tween_property(self, "_level", 1.0, 0.68).set_trans(Tween.TRANS_SINE)
	_filling.tween_callback(func() -> void:
		filled = true
		_label = _result
		sampled.emit()
	)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_clock += delta
		queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.49)
	draw_set_transform(center + Vector2(0, 21), 0, Vector2(1, 0.22))
	var wave := fmod(_clock * 0.5, 1.0)
	draw_arc(Vector2.ZERO, 20 + 31 * wave, 0, TAU, 48, Color(0.88, 1.0, 0.86, 0.68 * (1.0 - wave)), 2.4, true)
	draw_set_transform(center - Vector2(0, _level * 18 + sin(_clock * 2) * 1.6), -0.14 + sin(_level * PI) * 0.63, Vector2.ONE)
	var glass := PackedVector2Array([Vector2(-7,-32), Vector2(7,-32), Vector2(7,-22), Vector2(17,-13), Vector2(17,19), Vector2(12,24), Vector2(-12,24), Vector2(-17,19), Vector2(-17,-13), Vector2(-7,-22)])
	draw_colored_polygon(glass, Color("#d2f4e959"))
	if _level > 0.02:
		var surface := lerpf(16, -12, _level)
		draw_colored_polygon(PackedVector2Array([Vector2(-15,surface), Vector2(15,surface+1), Vector2(15,18), Vector2(11,22), Vector2(-11,22), Vector2(-15,18)]), _water)
	glass.append(glass[0])
	draw_polyline(glass, Color("#fbffed"), 2.4, true)
	draw_line(Vector2(-11,-7), Vector2(-11,9), Color("#ffffffd6"), 2.0, true)
	draw_rect(Rect2(-8,-36,16,6), Color("#cca775"))
	draw_set_transform(Vector2.ZERO)
	var font := get_theme_default_font()
	var label_width := font.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30
	var plate := Rect2((size.x - label_width) / 2, size.y - 33, label_width, 32)
	draw_rect(plate, Color("#1b392fdf"))
	draw_string(font, plate.position + Vector2(0, 22), _label, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 17, Color("#fff2d4"))
