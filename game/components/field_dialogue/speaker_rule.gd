class_name FieldSpeakerRule
extends Control
## Tapered antique-gold hairline rule with a centered luminous diamond ornament.

var _line_tex: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(260.0, 12.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.50, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.843, 0.773, 0.620, 0.0),
		Color(0.843, 0.773, 0.620, 0.36),
		Color(0.937, 0.886, 0.761, 0.64),
		Color(0.843, 0.773, 0.620, 0.36),
		Color(0.843, 0.773, 0.620, 0.0),
	])
	_line_tex = GradientTexture2D.new()
	_line_tex.gradient = grad
	_line_tex.fill = GradientTexture2D.FILL_LINEAR
	_line_tex.fill_from = Vector2(0.0, 0.5)
	_line_tex.fill_to = Vector2(1.0, 0.5)
	_line_tex.width = 128
	_line_tex.height = 2
	queue_redraw()


func _draw() -> void:
	if _line_tex == null:
		return
	var cy := roundf(size.y * 0.5)
	var cx := roundf(size.x * 0.5)
	draw_texture_rect(_line_tex, Rect2(0.0, cy - 0.5, size.x, 1.0), false)

	# Subtle warm golden glow behind center diamond
	draw_circle(Vector2(cx, cy), 6.0, Color(0.937, 0.886, 0.761, 0.16))
	draw_circle(Vector2(cx, cy), 3.6, Color(0.937, 0.886, 0.761, 0.32))

	# Crisp 45-degree rotated bright antique-gold diamond
	var r := 2.8
	var pts := PackedVector2Array([
		Vector2(cx, cy - r),
		Vector2(cx + r, cy),
		Vector2(cx, cy + r),
		Vector2(cx - r, cy),
	])
	draw_colored_polygon(pts, Color(0.937, 0.886, 0.761, 0.96))
