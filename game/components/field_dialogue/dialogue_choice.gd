class_name FieldDialogueChoice
extends Control
## Floating ink-wash choice strip (Where Winds Meet / 燕云式 style):
## - Feathered horizontal dark-jade wash (no hard boxy rectangle edges)
## - Tapered 1px top & bottom antique-gold hairlines
## - Vector diamond ornament (◇ idle -> luminous ◈ active/hover)
## - Delicate [F] PC game keycap on active/hovered choice
## - Smooth -5px horizontal sweep on focus/hover

signal hovered(choice_id: String)
signal triggered(choice_id: String)
signal touch_scrolled(distance: float)

const GOLD_PALE := Color(0.843, 0.773, 0.620, 1.0)
const GOLD_BRIGHT := Color(0.937, 0.886, 0.761, 1.0)
const IVORY_NORMAL := Color(0.941, 0.925, 0.886, 0.88)
const IVORY_ACTIVE := Color(0.992, 0.980, 0.949, 1.0)
const IVORY_DISABLED := Color(0.760, 0.745, 0.700, 0.48)

var choice_id := ""
var label_text := ""
var key_hint := "F"
var disabled := false
var active := false
var accent := false

var _font: Font
var _font_size := 15
var _compact := false
var _paragraph := TextParagraph.new()
var _text_left := 44.0
var _touch_index := -1
var _touch_start := Vector2.ZERO
var _dragged := false
var _hover_blend := 0.0
var _slide_x := 0.0
var _bg_normal: GradientTexture2D
var _bg_active: GradientTexture2D
var _bg_accent: GradientTexture2D
var _bg_disabled: GradientTexture2D
var _line_top_normal: GradientTexture2D
var _line_bot_normal: GradientTexture2D
var _line_top_active: GradientTexture2D
var _line_bot_active: GradientTexture2D


func configure(data: Dictionary, serif_font: Font) -> void:
	choice_id = String(data.get("id", ""))
	label_text = String(data.get("label", ""))
	key_hint = String(data.get("key", "F"))
	disabled = bool(data.get("disabled", false))
	accent = bool(data.get("accent", false))
	_font = serif_font
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	_ensure_textures()
	queue_redraw()


func fit_width(compact: bool, max_width: float, canvas_scale: float) -> void:
	_compact = compact
	_font_size = clampi(ceili(14.0 / canvas_scale), 15, 21) if compact else 15
	_text_left = 30.0 if compact else 44.0
	var padding := _text_left + (40.0 if compact else 52.0)
	var text_w := _font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x
	var row_width := minf(max_width, maxf(218.0 if compact else 316.0, ceilf(text_w + padding)))
	_paragraph.clear()
	_paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	_paragraph.width = maxf(1.0, row_width - padding)
	_paragraph.add_string(label_text, _font, _font_size)
	var minimum_height := clampf(ceilf(44.0 / canvas_scale), 44.0, 64.0) if compact else 40.0
	custom_minimum_size = Vector2(row_width, maxf(minimum_height, ceilf(_paragraph.get_size().y) + 10.0))
	queue_redraw()


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))


func set_active(value: bool, instant := false) -> void:
	active = value and not disabled
	if instant or _reduced_motion():
		_hover_blend = 1.0 if active else 0.0
		_slide_x = -5.0 if active else 0.0
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	_ensure_textures()
	mouse_entered.connect(_on_mouse_entered)


func _on_mouse_entered() -> void:
	if not disabled:
		hovered.emit(choice_id)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch_index >= 0:
				return
			_touch_index = event.index
			_touch_start = event.position
			_dragged = false
		elif event.index == _touch_index:
			_touch_index = -1
			if not disabled and not _dragged and Rect2(Vector2.ZERO, size).has_point(event.position):
				triggered.emit(choice_id)
		accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		if not _dragged and event.position.distance_to(_touch_start) >= 6.0:
			_dragged = true
		if _dragged:
			touch_scrolled.emit(-event.relative.y)
		accept_event()
	elif not disabled and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		triggered.emit(choice_id)


func _process(delta: float) -> void:
	var target_blend := 1.0 if active else 0.0
	var target_slide := -5.0 if active else 0.0
	if _reduced_motion():
		if _hover_blend != target_blend or _slide_x != target_slide:
			_hover_blend = target_blend
			_slide_x = target_slide
			queue_redraw()
		return
	var changed := false
	if not is_equal_approx(_hover_blend, target_blend):
		_hover_blend = move_toward(_hover_blend, target_blend, delta * 6.5)
		changed = true
	if not is_equal_approx(_slide_x, target_slide):
		_slide_x = lerpf(_slide_x, target_slide, clampf(delta * 14.0, 0.0, 1.0))
		if absf(_slide_x - target_slide) < 0.08:
			_slide_x = target_slide
		changed = true
	if changed:
		queue_redraw()


func _ensure_textures() -> void:
	if _bg_normal != null:
		return
	_bg_normal = _h_grad(
		PackedFloat32Array([0.0, 0.08, 0.17, 0.78, 1.0]),
		PackedColorArray([
			Color(0.050, 0.105, 0.094, 0.0),
			Color(0.058, 0.122, 0.108, 0.64),
			Color(0.062, 0.130, 0.116, 0.84),
			Color(0.058, 0.122, 0.108, 0.64),
			Color(0.050, 0.105, 0.094, 0.0),
		])
	)
	_bg_active = _h_grad(
		PackedFloat32Array([0.0, 0.07, 0.15, 0.74, 1.0]),
		PackedColorArray([
			Color(0.108, 0.198, 0.172, 0.0),
			Color(0.118, 0.215, 0.186, 0.78),
			Color(0.125, 0.230, 0.198, 0.92),
			Color(0.096, 0.180, 0.156, 0.76),
			Color(0.050, 0.105, 0.094, 0.0),
		])
	)
	_bg_accent = _h_grad(
		PackedFloat32Array([0.0, 0.07, 0.16, 0.74, 1.0]),
		PackedColorArray([
			Color(0.180, 0.102, 0.086, 0.0),
			Color(0.240, 0.118, 0.094, 0.72),
			Color(0.290, 0.129, 0.098, 0.88),
			Color(0.195, 0.105, 0.085, 0.70),
			Color(0.047, 0.063, 0.055, 0.0),
		])
	)
	_bg_disabled = _h_grad(
		PackedFloat32Array([0.0, 0.10, 0.20, 0.78, 1.0]),
		PackedColorArray([
			Color(0.055, 0.065, 0.060, 0.0),
			Color(0.065, 0.075, 0.070, 0.42),
			Color(0.065, 0.075, 0.070, 0.52),
			Color(0.065, 0.075, 0.070, 0.36),
			Color(0.055, 0.065, 0.060, 0.0),
		])
	)
	_line_top_normal = _h_grad(
		PackedFloat32Array([0.0, 0.18, 0.70, 1.0]),
		PackedColorArray([
			Color(0.843, 0.773, 0.620, 0.0),
			Color(0.843, 0.773, 0.620, 0.24),
			Color(0.843, 0.773, 0.620, 0.14),
			Color(0.843, 0.773, 0.620, 0.0),
		])
	)
	_line_bot_normal = _h_grad(
		PackedFloat32Array([0.0, 0.18, 0.70, 1.0]),
		PackedColorArray([
			Color(0.843, 0.773, 0.620, 0.0),
			Color(0.843, 0.773, 0.620, 0.16),
			Color(0.843, 0.773, 0.620, 0.08),
			Color(0.843, 0.773, 0.620, 0.0),
		])
	)
	_line_top_active = _h_grad(
		PackedFloat32Array([0.0, 0.18, 0.72, 1.0]),
		PackedColorArray([
			Color(0.937, 0.886, 0.761, 0.0),
			Color(0.937, 0.886, 0.761, 0.62),
			Color(0.843, 0.773, 0.620, 0.28),
			Color(0.843, 0.773, 0.620, 0.0),
		])
	)
	_line_bot_active = _h_grad(
		PackedFloat32Array([0.0, 0.18, 0.72, 1.0]),
		PackedColorArray([
			Color(0.937, 0.886, 0.761, 0.0),
			Color(0.937, 0.886, 0.761, 0.44),
			Color(0.843, 0.773, 0.620, 0.18),
			Color(0.843, 0.773, 0.620, 0.0),
		])
	)


static func _h_grad(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 2
	return tex


func _draw() -> void:
	var rect := Rect2(Vector2(_slide_x, 0.0), size)
	var b := _hover_blend

	# 1. Feathered ink-wash backdrop
	if disabled:
		draw_texture_rect(_bg_disabled, rect, false)
	else:
		draw_texture_rect(_bg_normal, rect, false)
		if b > 0.01:
			var hi_tex := _bg_accent if accent else _bg_active
			draw_texture_rect(hi_tex, rect, false, Color(1.0, 1.0, 1.0, b))
		elif accent:
			draw_texture_rect(_bg_accent, rect, false, Color(1.0, 1.0, 1.0, 0.35))

	# 2. Tapered top & bottom ink-gold hairlines
	var top_rect := Rect2(rect.position.x, 0.0, rect.size.x, 1.0)
	var bot_rect := Rect2(rect.position.x, rect.size.y - 1.0, rect.size.x, 1.0)
	var line_alpha := 0.45 if disabled else 1.0
	draw_texture_rect(_line_top_normal, top_rect, false, Color(1.0, 1.0, 1.0, line_alpha))
	draw_texture_rect(_line_bot_normal, bot_rect, false, Color(1.0, 1.0, 1.0, line_alpha))
	if not disabled and b > 0.01:
		draw_texture_rect(_line_top_active, top_rect, false, Color(1.0, 1.0, 1.0, b))
		draw_texture_rect(_line_bot_active, bot_rect, false, Color(1.0, 1.0, 1.0, b))

	# 3. Left diamond ornament (◇ normal -> glowing ◈ active)
	var d_center := Vector2(rect.position.x + _text_left - 14.0, rect.size.y * 0.5)
	var d_r := 5.0
	if not disabled and b > 0.05:
		draw_circle(d_center, 8.5, Color(0.937, 0.886, 0.761, 0.16 * b))
	var d_stroke := Color(GOLD_PALE.r, GOLD_PALE.g, GOLD_PALE.b, 0.38 if disabled else lerpf(0.84, 1.0, b))
	var d_pts := PackedVector2Array([
		d_center + Vector2(0.0, -d_r),
		d_center + Vector2(d_r, 0.0),
		d_center + Vector2(0.0, d_r),
		d_center + Vector2(-d_r, 0.0),
		d_center + Vector2(0.0, -d_r),
	])
	draw_polyline(d_pts, d_stroke, 1.15, true)
	if not disabled and b > 0.02:
		var c_r := lerpf(1.2, 2.7, b)
		var c_pts := PackedVector2Array([
			d_center + Vector2(0.0, -c_r),
			d_center + Vector2(c_r, 0.0),
			d_center + Vector2(0.0, c_r),
			d_center + Vector2(-c_r, 0.0),
		])
		draw_colored_polygon(c_pts, Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, b))

	# 4. Serif choice label with dark cinematic drop shadow
	if _font != null and not label_text.is_empty():
		var origin := Vector2(rect.position.x + _text_left, (rect.size.y - _paragraph.get_size().y) * 0.5)
		var text_col := IVORY_DISABLED if disabled else IVORY_NORMAL.lerp(IVORY_ACTIVE, b)
		_paragraph.draw(get_canvas_item(), origin + Vector2(0, 1.5), Color(0.0, 0.0, 0.0, 0.72 if disabled else 0.90))
		_paragraph.draw(get_canvas_item(), origin, text_col)

	# 5. Delicate PC game keycap [F] shown on active/hovered choice
	if not disabled and not key_hint.is_empty() and b > 0.04 and _font != null:
		var key_sz := 19.0
		var kx := rect.position.x + rect.size.x - (32.0 if _compact else 42.0)
		var ky := (rect.size.y - key_sz) * 0.5
		var krect := Rect2(kx, ky, key_sz, key_sz)
		draw_rect(krect, Color(0.031, 0.047, 0.039, 0.62 * b), true)
		draw_rect(krect, Color(0.937, 0.886, 0.761, 0.55 * b), false, 1.0)
		var k_size := 11
		var k_w := _font.get_string_size(key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, k_size).x
		var k_y := ky + (key_sz + _font.get_ascent(k_size) - _font.get_descent(k_size)) * 0.5
		draw_string(_font, Vector2(kx + (key_sz - k_w) * 0.5, k_y), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, k_size, Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.96 * b))
