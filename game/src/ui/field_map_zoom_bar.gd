extends PanelContainer

signal stepped(factor: float)
signal reset_requested

const Navigation := preload("res://src/ui/field_map_navigation.gd")


func setup(words: Dictionary) -> void:
	for entry in [[%ZoomOut, words.out], [%ZoomIn, words["in"]], [%ZoomReset, words.reset]]:
		entry[0].tooltip_text = entry[1]
		entry[0].accessibility_name = entry[1]
	%ZoomOut.draw.connect(_draw_mark.bind(%ZoomOut, false))
	%ZoomIn.draw.connect(_draw_mark.bind(%ZoomIn, true))
	%ZoomReset.text = words.reset
	%ZoomIn.pressed.connect(func() -> void: stepped.emit(Navigation.STEP))
	%ZoomOut.pressed.connect(func() -> void: stepped.emit(1.0 / Navigation.STEP))
	%ZoomReset.pressed.connect(func() -> void: reset_requested.emit())


func fit(chart: Rect2, window_size: Vector2) -> void:
	var factor := clampf(window_size.x / 465.0, 1.0, 3.0) if window_size.y > window_size.x else 1.0
	scale = Vector2.ONE * factor
	reset_size()
	position = (Vector2(chart.end.x - size.x * factor, chart.position.y) + Vector2(-7, 7) * factor).round()


func show_zoom(value: float) -> void:
	%ZoomIn.disabled = value >= Navigation.MAX_ZOOM - .001
	%ZoomOut.disabled = value <= 1.001
	%ZoomReset.disabled = %ZoomOut.disabled


func _draw_mark(button: Button, plus: bool) -> void:
	var center := (button.size * .5).round()
	var ink := button.get_theme_color("font_disabled_color" if button.disabled else "font_color")
	button.draw_line(center - Vector2(6, 0), center + Vector2(6, 0), ink, 1.6, true)
	if plus:
		button.draw_line(center - Vector2(0, 6), center + Vector2(0, 6), ink, 1.6, true)
