class_name HorizonPeaks
extends Control
## Draws 5 mountain silhouettes representing a household's horizon (0.5..5.0 years).
## Knowledge 0: hidden; Knowledge 1: hazy range (+/-1y); Knowledge 2: crisp exact peaks.

var horizon: float = 1.0:
	set(v):
		horizon = v
		queue_redraw()

var knowledge: int = 0:
	set(v):
		knowledge = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(210, 38)


func _draw() -> void:
	if knowledge <= 0:
		return
	var peak_w: float = 34.0
	var gap: float = 7.0
	var base_y: float = size.y - 4.0
	var top_y: float = 5.0
	var mid_h := base_y - top_y
	var low_bound := clampf(horizon - 1.0, 0.5, 5.0)
	var high_bound := clampf(horizon + 1.0, 0.5, 5.0)

	for i in 5:
		var x0 := float(i) * (peak_w + gap)
		var apex := Vector2(x0 + peak_w * 0.5, top_y + (2.0 if i % 2 == 1 else 0.0))
		var left := Vector2(x0, base_y)
		var right := Vector2(x0 + peak_w, base_y)
		var poly := PackedVector2Array([left, apex, right])

		# Subtle ink outline for empty mountain slot
		var empty_col := Color(0.18, 0.30, 0.26, 0.14)
		draw_colored_polygon(poly, empty_col)
		draw_polyline(PackedVector2Array([left, apex, right, left]), Color(0.18, 0.30, 0.26, 0.35), 1.3, true)

		if knowledge == 1:
			# Hazy mist range: solid below low_bound, translucent misty band up to high_bound
			var idx_f := float(i + 1)
			if idx_f <= low_bound + 0.01:
				draw_colored_polygon(poly, Color(0.16, 0.36, 0.30, 0.55))
			elif float(i) < high_bound:
				draw_colored_polygon(poly, Color(0.32, 0.50, 0.45, 0.28))
		else:
			# Exact crisp peaks: full = 1 year, half = 0.5 year
			var fill := clampf(horizon - float(i), 0.0, 1.0)
			if fill >= 0.75:
				draw_colored_polygon(poly, Color(0.15, 0.34, 0.28, 0.92))
			elif fill >= 0.25:
				var mid := Vector2(x0 + peak_w * 0.5, base_y)
				var half_poly := PackedVector2Array([left, apex, mid])
				draw_colored_polygon(half_poly, Color(0.15, 0.34, 0.28, 0.88))
		# Soft mist band at base for knowledge == 1
		if knowledge == 1:
			draw_rect(Rect2(x0, base_y - mid_h * 0.28, peak_w, mid_h * 0.28), Color(0.95, 0.94, 0.89, 0.45))
