class_name FieldDialogueFog
extends Control
## Atmospheric bottom ink-fog gradient (replaces boxy opaque dialogue frames).
## Matches the 4-stop vertical ink fade from 国风沉浸式游戏对话组件.html.

var _tex: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	grad.colors = PackedColorArray([
		Color(0.027, 0.043, 0.035, 0.0),
		Color(0.027, 0.043, 0.035, 0.26),
		Color(0.024, 0.039, 0.031, 0.66),
		Color(0.020, 0.031, 0.027, 0.90),
	])
	_tex = GradientTexture2D.new()
	_tex.gradient = grad
	_tex.fill = GradientTexture2D.FILL_LINEAR
	_tex.fill_from = Vector2(0.0, 0.0)
	_tex.fill_to = Vector2(0.0, 1.0)
	_tex.width = 4
	_tex.height = 128
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
