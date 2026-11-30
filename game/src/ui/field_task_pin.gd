extends Control
## Generic 2D ink-wash task avatar pin with red exclamation badge rendered on the village panorama.

const SERIF_FONT := preload("res://components/field_visit/qingshan_serif.tres")
const INK_DROP_DURATION := 1.45

var pin_data: Dictionary = {}
var _avatar: TextureRect
var _avatar_path := ""
var _hovered := false
var _diameter := 58.0
var _view_zoom := 1.0
var _unit := 1.0
var _pulse_time := 0.0
var _drop_t := -1.0
var _still_drop: Tween
var _badge_center := Vector2.ZERO
var _badge_radius := 12.0
var _medallion_center := Vector2.ZERO
var _anchor_local := Vector2.ZERO
var _plate_rect := Rect2()
var _title_font_px := 13
var _title_font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar = TextureRect.new()
	_avatar.name = "Avatar"
	_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_avatar)
	_title_font = SERIF_FONT


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dirty := false
	if String(pin_data.get("badge", "")) == "!" and not EntryPreferences.reduced_motion:
		_pulse_time += delta
		dirty = true
	if _drop_t >= 0.0:
		_drop_t += delta / INK_DROP_DURATION
		if _drop_t >= 1.0:
			_drop_t = -1.0
		_position_avatar()
		dirty = true
	if dirty:
		queue_redraw()


func play_ink_drop() -> void:
	clear_ink_drop()
	if EntryPreferences.reduced_motion:
		_drop_t = 0.25
		queue_redraw()
		_still_drop = create_tween()
		_still_drop.tween_interval(0.9)
		_still_drop.tween_callback(clear_ink_drop)
		return
	_drop_t = 0.0
	_position_avatar()
	queue_redraw()


func clear_ink_drop() -> void:
	if _still_drop:
		_still_drop.kill()
		_still_drop = null
	_drop_t = -1.0
	_position_avatar()
	queue_redraw()


func is_ink_dropping() -> bool:
	return _drop_t >= 0.0


func apply_pin(data: Dictionary) -> void:
	pin_data = data.duplicate(true)
	var next_path := String(data.get("avatar", ""))
	if next_path != _avatar_path:
		_avatar_path = next_path
		_avatar.texture = load(next_path) as Texture2D if not next_path.is_empty() and ResourceLoader.exists(next_path) else null
	queue_redraw()


func set_hovered(on: bool) -> void:
	if _hovered == on:
		return
	_hovered = on
	_position_avatar()
	queue_redraw()


func _display_title() -> String:
	var title := String(pin_data.get("title", ""))
	if title.is_empty():
		return ""
	return ("回访·" + title) if bool(pin_data.get("done", false)) else title


func fit_at(anchor: Vector2, unit_x: float, view_zoom: float, narrow: bool) -> Rect2:
	_unit = maxf(0.25, unit_x)
	_view_zoom = maxf(1.0, view_zoom)
	var zoom_comp := maxf(1.0, _view_zoom / 1.85)
	_diameter = ((72.0 if narrow else 60.0) * _unit) / zoom_comp
	_badge_radius = _diameter * 0.23
	_title_font_px = maxi(9, roundi(((20.0 if narrow else 14.5) * _unit) / zoom_comp))
	var title := _display_title()
	var text_w := _title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font_px).x if _title_font else _diameter
	var plate_h := float(_title_font_px) + 7.0 * _unit / zoom_comp
	var plate_w := maxf(_diameter * 1.15, text_w + 14.0 * _unit / zoom_comp)
	var stem_h := 9.0 * _unit / zoom_comp
	var pad_x := maxf(plate_w * 0.5, _diameter * 0.5 + _badge_radius * 0.65) + 4.0 * _unit / zoom_comp
	var top_h := _diameter + _badge_radius * 0.45 + plate_h + stem_h + 6.0 * _unit / zoom_comp
	var hit := Rect2(anchor.x - pad_x, anchor.y - top_h, pad_x * 2.0, top_h + 4.0 * _unit / zoom_comp)
	position = hit.position
	size = hit.size
	_anchor_local = anchor - hit.position
	var plate_bottom := _anchor_local.y - stem_h
	_plate_rect = Rect2(_anchor_local.x - plate_w * 0.5, plate_bottom - plate_h, plate_w, plate_h)
	_medallion_center = Vector2(_anchor_local.x, _plate_rect.position.y - _diameter * 0.46)
	_badge_center = _medallion_center + Vector2(_diameter * 0.36, -_diameter * 0.36)
	_position_avatar()
	queue_redraw()
	return hit


func _position_avatar() -> void:
	if not _avatar:
		return
	var zoom_comp := maxf(1.0, _view_zoom / 1.85)
	var lift := -2.2 * _unit / zoom_comp if _hovered else 0.0
	if _drop_t >= 0.0 and _drop_t < 0.28 and not EntryPreferences.reduced_motion:
		var settle := 1.0 - (_drop_t / 0.28)
		lift -= 6.5 * settle * settle * _unit / zoom_comp
	var r := _diameter * 0.5
	_avatar.position = _medallion_center + Vector2(-r, -r + lift)
	_avatar.size = Vector2(_diameter, _diameter)


func _draw() -> void:
	if size.x <= 0.0 or pin_data.is_empty():
		return
	var zoom_comp := maxf(1.0, _view_zoom / 1.85)
	var lift := -2.2 * _unit / zoom_comp if _hovered else 0.0
	if _drop_t >= 0.0 and _drop_t < 0.28 and not EntryPreferences.reduced_motion:
		var settle := 1.0 - (_drop_t / 0.28)
		lift -= 6.5 * settle * settle * _unit / zoom_comp
	var mc := _medallion_center + Vector2(0.0, lift)
	var r := _diameter * 0.5
	var stroke := maxf(0.9, 1.35 * _unit / zoom_comp)

	# Vermilion ink-seal landing ripples when a newly unlocked pin appears or is spotlighted.
	if _drop_t >= 0.0:
		var t1 := clampf(_drop_t / 0.78, 0.0, 1.0)
		var ease1 := 1.0 - pow(1.0 - t1, 2.4)
		var alpha1 := (1.0 - t1) * 0.74
		draw_arc(mc, lerpf(r * 0.85, r * 2.15, ease1), 0.0, TAU, 44, Color(0.757, 0.185, 0.125, alpha1), maxf(1.0, stroke * lerpf(2.4, 0.7, t1)), true)
		draw_arc(_anchor_local, lerpf(4.0, 26.0, ease1) * _unit / zoom_comp, 0.0, TAU, 32, Color(0.757, 0.185, 0.125, alpha1 * 0.9), maxf(0.9, stroke * 1.6), true)
		if _drop_t > 0.18:
			var t2 := clampf((_drop_t - 0.18) / 0.82, 0.0, 1.0)
			var ease2 := 1.0 - pow(1.0 - t2, 2.0)
			var alpha2 := (1.0 - t2) * 0.46
			draw_arc(mc, lerpf(r * 0.95, r * 2.55, ease2), 0.0, TAU, 44, Color(0.560, 0.208, 0.160, alpha2), maxf(0.8, stroke * 1.25), true)
			draw_circle(mc, lerpf(r * 1.02, r * 1.45, ease2), Color(0.780, 0.220, 0.145, alpha2 * 0.20), true, -1.0, true)

	# Geographic anchor tack and delicate ink leader line.
	draw_line(_anchor_local, Vector2(_anchor_local.x, _plate_rect.end.y), Color("704b34d8"), stroke, true)
	draw_circle(_anchor_local, maxf(2.0, 3.2 * _unit / zoom_comp), Color("a83a27"), true, -1.0, true)
	draw_arc(_anchor_local, maxf(3.2, 5.2 * _unit / zoom_comp), 0.0, TAU, 20, Color("a83a2768"), stroke * 0.8, true)

	# Soft paper drop shadow beneath medallion.
	draw_circle(mc + Vector2(1.4, 2.8) * _unit / zoom_comp, r * 1.01, Color(0.18, 0.14, 0.09, 0.24), true, -1.0, true)

	# Hover glow halo around the ink-wash portrait.
	if _hovered:
		draw_arc(mc, r + 3.2 * _unit / zoom_comp, 0.0, TAU, 36, Color("b83825cc"), stroke * 1.6, true)
	draw_arc(mc, r + 0.5 * _unit / zoom_comp, 0.0, TAU, 36, Color("5a4431cc"), stroke, true)

	# Aged-paper nameplate tag directly beneath portrait.
	var is_done := bool(pin_data.get("done", false))
	var bg := Color("f3ead3f2") if _hovered else (Color("e7eadfe8") if is_done else Color("ece1c4eb"))
	var border := Color("a93c28") if _hovered else (Color("486d54") if is_done else Color("775c40"))
	draw_rect(_plate_rect, bg, true)
	draw_rect(_plate_rect, border, false, stroke)
	var title := _display_title()
	if _title_font and not title.is_empty():
		var tw := _title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font_px).x
		var baseline := Vector2(
			_plate_rect.position.x + (_plate_rect.size.x - tw) * 0.5,
			_plate_rect.position.y + (_plate_rect.size.y + _title_font.get_ascent(_title_font_px) - _title_font.get_descent(_title_font_px)) * 0.5
		)
		draw_string(_title_font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font_px, Color("2d4736") if is_done else Color("29231b"))

	# Top-right quest status badge (iconic vermilion red "!" for active/new tasks).
	var badge := String(pin_data.get("badge", "!"))
	var pulse := 1.0 + 0.075 * sin(_pulse_time * 3.4) if badge == "!" and not EntryPreferences.reduced_motion else 1.0
	var br := _badge_radius * pulse
	var bc := _badge_center + Vector2(0.0, lift)
	var fill := Color("c12d20")
	if badge == "✓":
		fill = Color("366a49")
	elif badge == "…":
		fill = Color("9f6a29")
	if badge == "!" and not EntryPreferences.reduced_motion:
		var halo_a := 0.20 + 0.16 * (0.5 + 0.5 * sin(_pulse_time * 3.4))
		draw_circle(bc, br * 1.32, Color(0.78, 0.21, 0.14, halo_a), true, -1.0, true)
	draw_circle(bc + Vector2(0.8, 1.5) * _unit / zoom_comp, br, Color(0.16, 0.08, 0.05, 0.28), true, -1.0, true)
	draw_circle(bc, br, fill, true, -1.0, true)
	draw_arc(bc, br, 0.0, TAU, 24, Color("f7eed9"), maxf(1.2, 1.8 * _unit / zoom_comp), true)

	if _title_font and not badge.is_empty():
		var b_px := maxi(10, roundi(br * 1.44))
		var bw := _title_font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, b_px).x
		var b_pos := Vector2(
			bc.x - bw * 0.5,
			bc.y + (_title_font.get_ascent(b_px) - _title_font.get_descent(b_px)) * 0.56
		)
		draw_string(_title_font, b_pos, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, b_px, Color("fdf6e5"))
