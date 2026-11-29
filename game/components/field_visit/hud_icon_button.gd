class_name FieldHudIconButton
extends Button
## Frameless sculpted Chinese-ink HUD icon button (Scheme A1) with a crisp
## ivory-gold micro-caption, subtle ink ambient halo, and hover/active feedback.

const DEFAULT_FONT := preload("res://components/field_visit/qingshan_serif.tres")
const COLOR_CAPTION := Color(0.969, 0.933, 0.820, 0.98)
const COLOR_CAPTION_ACTIVE := Color(1.0, 0.972, 0.865, 1.0)
const COLOR_SHADOW := Color(0.032, 0.062, 0.054, 0.90)
const COLOR_AURA := Color(0.89, 0.785, 0.53, 1.0)
const COLOR_FOCUS := Color(0.89, 0.77, 0.50, 0.92)

static var _ink_halo_tex: GradientTexture2D
static var _gold_aura_tex: GradientTexture2D

@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		queue_redraw()

@export var caption: String = "":
	set(value):
		caption = value
		queue_redraw()

@export var active_caption: String = "":
	set(value):
		active_caption = value
		queue_redraw()

@export var icon_size := 58.0:
	set(value):
		icon_size = maxf(24.0, value)
		_sync_min_size()
		queue_redraw()

@export var caption_font_size := 14:
	set(value):
		caption_font_size = maxi(10, value)
		_sync_min_size()
		queue_redraw()

@export var show_caption := true:
	set(value):
		show_caption = value
		_sync_min_size()
		queue_redraw()

var _hover_t := 0.0
var _press_t := 0.0
var _active_t := 0.0
var _hovered := false


func _ready() -> void:
	flat = true
	text = ""
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var empty := StyleBoxEmpty.new()
	for style_name in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(style_name, empty)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	_sync_min_size()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	toggled.connect(_on_toggled)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_active_t = 1.0 if (toggle_mode and button_pressed) else 0.0


func _sync_min_size() -> void:
	var w := maxf(icon_size + 12.0, 68.0)
	var h := icon_size + (24.0 if show_caption else 8.0)
	custom_minimum_size = Vector2(w, h)


static func _ensure_radial_textures() -> void:
	if _ink_halo_tex == null:
		var g_ink := Gradient.new()
		g_ink.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g_ink.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
		g_ink.colors = PackedColorArray([
			Color(0.048, 0.098, 0.084, 0.34),
			Color(0.048, 0.098, 0.084, 0.18),
			Color(0.048, 0.098, 0.084, 0.05),
			Color(0.048, 0.098, 0.084, 0.0),
		])
		_ink_halo_tex = GradientTexture2D.new()
		_ink_halo_tex.gradient = g_ink
		_ink_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_ink_halo_tex.fill_from = Vector2(0.5, 0.5)
		_ink_halo_tex.fill_to = Vector2(0.5, 0.0)
		_ink_halo_tex.width = 96
		_ink_halo_tex.height = 96
	if _gold_aura_tex == null:
		var g_gold := Gradient.new()
		g_gold.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g_gold.offsets = PackedFloat32Array([0.0, 0.45, 0.80, 1.0])
		g_gold.colors = PackedColorArray([
			Color(0.92, 0.81, 0.55, 0.42),
			Color(0.88, 0.76, 0.48, 0.18),
			Color(0.84, 0.72, 0.44, 0.04),
			Color(0.84, 0.72, 0.44, 0.0),
		])
		_gold_aura_tex = GradientTexture2D.new()
		_gold_aura_tex.gradient = g_gold
		_gold_aura_tex.fill = GradientTexture2D.FILL_RADIAL
		_gold_aura_tex.fill_from = Vector2(0.5, 0.5)
		_gold_aura_tex.fill_to = Vector2(0.5, 0.0)
		_gold_aura_tex.width = 96
		_gold_aura_tex.height = 96


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	if prefs != null and "reduced_motion" in prefs:
		return bool(prefs.get("reduced_motion"))
	return false


func _on_mouse_entered() -> void:
	_hovered = true
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	queue_redraw()


func _on_toggled(_pressed: bool) -> void:
	queue_redraw()


func display_caption() -> String:
	if toggle_mode and button_pressed and not active_caption.is_empty():
		return active_caption
	return caption


func _process(delta: float) -> void:
	var target_hover := 1.0 if (_hovered and not disabled) else 0.0
	var target_press := 1.0 if (is_pressed() and not disabled) else 0.0
	var target_active := 1.0 if (toggle_mode and button_pressed) else 0.0
	var prev_h := _hover_t
	var prev_p := _press_t
	var prev_a := _active_t

	if _reduced_motion():
		_hover_t = target_hover
		_press_t = target_press
		_active_t = target_active
	else:
		var k := clampf(delta * 14.0, 0.0, 1.0)
		_hover_t = lerpf(_hover_t, target_hover, k)
		_press_t = lerpf(_press_t, target_press, clampf(delta * 20.0, 0.0, 1.0))
		_active_t = lerpf(_active_t, target_active, k)
		if absf(_hover_t - target_hover) < 0.004:
			_hover_t = target_hover
		if absf(_press_t - target_press) < 0.004:
			_press_t = target_press
		if absf(_active_t - target_active) < 0.004:
			_active_t = target_active

	if not is_equal_approx(_hover_t, prev_h) or not is_equal_approx(_press_t, prev_p) or not is_equal_approx(_active_t, prev_a):
		queue_redraw()


func _draw() -> void:
	_ensure_radial_textures()
	var center_x := size.x * 0.5
	var icon_center_y := icon_size * 0.5 + 2.0
	var lift := -3.0 * _hover_t + 1.5 * _press_t - 1.5 * _active_t
	var scale_f := 1.0 + 0.075 * _hover_t - 0.045 * _press_t + 0.03 * _active_t
	var icon_center := Vector2(center_x, icon_center_y + lift)

	# Seamless misty ink gradient behind icon + caption (no hard circular rings!)
	var halo_sz := Vector2(icon_size * 1.48, icon_size * 1.56)
	draw_texture_rect(_ink_halo_tex, Rect2(Vector2(center_x, icon_center_y + 7.0) - halo_sz * 0.5, halo_sz), false)

	# Smooth antique-gold radiance bloom when hovered or toggle-active
	var glow := maxf(_hover_t * 0.75, _active_t)
	if glow > 0.01:
		var aura_sz := Vector2.ONE * (icon_size * 1.42)
		draw_texture_rect(_gold_aura_tex, Rect2(icon_center - aura_sz * 0.5, aura_sz), false, Color(1.0, 1.0, 1.0, glow))

	# Sculpted transparent game icon
	if icon_texture != null:
		var draw_sz := Vector2.ONE * (icon_size * scale_f)
		var rect := Rect2(icon_center - draw_sz * 0.5, draw_sz)
		var tint := Color(1.0, 1.0, 1.0, 0.45 if disabled else 1.0)
		if _hover_t > 0.01 or _active_t > 0.01:
			var boost := 1.0 + 0.07 * maxf(_hover_t, _active_t)
			tint = Color(boost, boost, boost * 0.99, tint.a)
		draw_texture_rect(icon_texture, rect, false, tint)

	# Crisp ivory-gold micro-caption underneath
	var label_text := display_caption()
	if show_caption and not label_text.is_empty():
		var font := get_theme_default_font()
		if font == null:
			font = DEFAULT_FONT
		var text_w := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, caption_font_size).x
		var baseline_y := icon_size + float(caption_font_size) + 2.0
		var pos := Vector2(center_x - text_w * 0.5, baseline_y)
		var text_col := COLOR_CAPTION.lerp(COLOR_CAPTION_ACTIVE, maxf(_hover_t, _active_t))
		if disabled:
			text_col.a *= 0.48
		# Multi-offset dark ink outline shadow for effortless readability over light or dark scenes
		var shadow_col := Color(COLOR_SHADOW.r, COLOR_SHADOW.g, COLOR_SHADOW.b, COLOR_SHADOW.a * (0.5 if disabled else 1.0))
		for offset in [Vector2(-1, 1), Vector2(1, 1), Vector2(0, 1), Vector2(0, 2)]:
			draw_string(font, pos + offset, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_font_size, shadow_col)
		draw_string(font, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_font_size, text_col)

		# Subtle antique-gold diamond pip beneath caption when toggle button is open
		if _active_t > 0.02:
			var py := baseline_y + 5.0
			var d := 3.0 * _active_t
			var pip := PackedVector2Array([
				Vector2(center_x, py - d),
				Vector2(center_x + d, py),
				Vector2(center_x, py + d),
				Vector2(center_x - d, py),
			])
			draw_colored_polygon(pip, Color(COLOR_AURA.r, COLOR_AURA.g, COLOR_AURA.b, 0.95 * _active_t))

	# Accessible antique-gold corner brackets on keyboard focus
	if has_focus():
		var pad := 2.0
		var leg := 8.0
		var r := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
		draw_line(r.position, r.position + Vector2(leg, 0), COLOR_FOCUS, 1.5, true)
		draw_line(r.position, r.position + Vector2(0, leg), COLOR_FOCUS, 1.5, true)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - leg, r.position.y), COLOR_FOCUS, 1.5, true)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + leg), COLOR_FOCUS, 1.5, true)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + leg, r.end.y), COLOR_FOCUS, 1.5, true)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - leg), COLOR_FOCUS, 1.5, true)
		draw_line(r.end, r.end - Vector2(leg, 0), COLOR_FOCUS, 1.5, true)
		draw_line(r.end, r.end - Vector2(0, leg), COLOR_FOCUS, 1.5, true)
