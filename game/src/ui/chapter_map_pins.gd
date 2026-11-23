extends Control

signal selected(id: String)
signal landmark_selected(index: int)
signal zoom_changed(factor: float)

const RED := Color("#ad4835")
const GREEN := Color("#345b50")
const MUTED := Color("#75694e")
const PAPER := Color("#fff1d3")
const ZOOM_STEPS := [0.75, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0]
const LAKE := Vector2(0.537, 0.485)
const WINDOWS := [Vector2(0.351, 0.634), Vector2(0.347, 0.627), Vector2(0.358, 0.624),
	Vector2(0.368, 0.617), Vector2(0.373, 0.609), Vector2(0.385, 0.599)]

var artwork: Texture2D
var sheet := Rect2()
var marks: Array = []
var buttons: Array[Button] = []
var anchors: PackedVector2Array = []
var atlas: Dictionary
var zoom := 1.0
var pan := Vector2.ZERO
var _down := Vector2.ZERO
var _dragged := false
var _touches := {}
var _touch_moved := false
var effect := ""
var effect_at := Vector2.ZERO
var effect_gain := true
var effect_count := 1
var tray_x := 0.0
var fraction := 0.0
var water_level := 0
var hearth_level := -1
var spring_points: Array[Vector2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	resized.connect(_layout)


func set_marks(texture: Texture2D, entries: Array) -> void:
	artwork = texture
	for button: Button in buttons:
		remove_child(button)
		button.queue_free()
	buttons.clear()
	marks = entries
	for entry: Dictionary in marks:
		var button := Button.new()
		button.text = "%s  %s" % [entry["symbol"], entry["title"]]
		button.tooltip_text = entry["hint"]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 18)
		var color: Color = MUTED if entry["locked"] else (GREEN if entry["done"] else RED)
		for key in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = PAPER if key == "normal" else Color("#fffae9")
			style.border_color = color
			style.set_border_width_all(1)
			style.border_width_left = 4
			style.set_corner_radius_all(2)
			style.content_margin_left = 11
			style.content_margin_right = 11
			style.content_margin_top = 4
			style.content_margin_bottom = 4
			style.shadow_size = 3
			style.shadow_color = Color("#273a3155")
			button.add_theme_stylebox_override(key, style)
		button.add_theme_color_override("font_color", color)
		button.pressed.connect(selected.emit.bind(String(entry["id"])))
		add_child(button)
		buttons.append(button)
	_layout()


func _layout() -> void:
	if artwork == null or size.x < 1 or size.y < 1:
		return
	var dims := artwork.get_size()
	var extent := dims * minf(size.x / dims.x, size.y / dims.y) * zoom
	var limit := ((extent - size) * 0.5).max(Vector2.ZERO)
	pan = pan.clamp(-limit, limit)
	sheet = Rect2((size - extent) * 0.5 + pan, extent)
	anchors.clear()
	for i in buttons.size():
		var pin: Dictionary = marks[i]
		var at := Vector2(pin["anchor"][0], pin["anchor"][1])
		var label_at := Vector2(pin["label"][0], pin["label"][1])
		var button: Button = buttons[i]
		button.size = button.get_combined_minimum_size().max(Vector2(0, 37))
		var center := sheet.position + label_at * sheet.size
		button.position = center - button.size * 0.5
		button.visible = Rect2(Vector2.ZERO, size).intersects(button.get_rect())
		anchors.append(sheet.position + at * sheet.size)
	queue_redraw()


func _draw() -> void:
	if artwork == null:
		return
	draw_texture_rect(artwork, sheet, false)
	draw_rect(sheet, Color("#a7956e"), false, 1.0)
	_draw_feedback()
	for i in anchors.size():
		var point: Vector2 = anchors[i]
		var center := buttons[i].get_rect().get_center()
		draw_line(point, center, PAPER, 4.0, true)
		draw_line(point, center, GREEN, 1.4, true)
		draw_circle(point, 4.5, PAPER, true, -1, true)
		draw_circle(point, 2.6, RED, true, -1, true)


func set_zoom(factor: float, at: Vector2) -> void:
	if sheet.size.x <= 0:
		return
	var uv := (at - sheet.position) / sheet.size
	zoom = clampf(factor, ZOOM_STEPS.front(), ZOOM_STEPS.back())
	_layout()
	pan += at - (sheet.position + uv * sheet.size)
	_layout()
	zoom_changed.emit(zoom)


func step_zoom(direction: int, at: Vector2) -> void:
	for i in ZOOM_STEPS.size():
		var step: float = ZOOM_STEPS[i if direction > 0 else ZOOM_STEPS.size() - 1 - i]
		if (step - zoom) * direction > 0.001:
			set_zoom(step, at)
			break


func full_map() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_layout()
	zoom_changed.emit(zoom)


func _pick_landmark(at: Vector2) -> void:
	if not sheet.has_point(at) or atlas.is_empty():
		return
	var source := Vector2(atlas["hitSpace"][0], atlas["hitSpace"][1])
	var point := (at - sheet.position) / sheet.size * source
	for i in atlas["landmarks"].size():
		var site: Dictionary = atlas["landmarks"][i]
		for key in ["label", "scene", "aside"]:
			var box: Array = site.get(key, [])
			if box.size() == 4 and Rect2(box[0], box[1], box[2], box[3]).has_point(point):
				landmark_selected.emit(i)
				return


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = event.position
				_dragged = false
			elif not _dragged:
				_pick_landmark(event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.position.distance_to(_down) > 4:
			_dragged = true
		if _dragged:
			pan += event.relative
			_layout()
	elif event is InputEventMagnifyGesture:
		set_zoom(zoom * event.factor, event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _touches.is_empty():
				_down = event.position
				_touch_moved = false
			else:
				_touch_moved = true
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
			if _touches.is_empty() and not _touch_moved:
				_pick_landmark(event.position)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var old: Vector2 = _touches[event.index]
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var other: Vector2 = _touches.values()[1 if _touches.keys()[0] == event.index else 0]
			set_zoom(zoom * other.distance_to(event.position) / maxf(other.distance_to(old), 1), other.lerp(old, 0.5))
		_touch_moved = _touch_moved or event.position.distance_to(_down) > 4
		if _touch_moved:
			pan += (event.position - old) / _touches.size()
			_layout()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_PLUS, KEY_EQUAL: step_zoom(1, size * 0.5)
			KEY_MINUS: step_zoom(-1, size * 0.5)
			KEY_0: full_map()
			KEY_LEFT: pan.x += 48
			KEY_RIGHT: pan.x -= 48
			KEY_UP: pan.y += 48
			KEY_DOWN: pan.y -= 48
			_: return
		_layout()
		accept_event()


func animate_fraction(value: float) -> void:
	fraction = value
	queue_redraw()


func _draw_feedback() -> void:
	var lake := sheet.position + LAKE * sheet.size
	var scale_factor := sheet.size.x / 1280.0
	var lit := clampi(hearth_level * 2, 0, WINDOWS.size())
	for i in WINDOWS.size():
		var point: Vector2 = sheet.position + WINDOWS[i] * sheet.size
		if i < lit:
			draw_circle(point, 2.4 * scale_factor, Color("#eab967"), true, -1, true)
		if effect == "warmth":
			var glow := clampf(1.0 - absf(fraction * 1.6 - i * 0.12 - 0.35) * 3.0, 0, 1)
			var color := Color("#ecaa3d") if effect_gain else Color("#706e66")
			draw_circle(point, (4 + 6 * glow) * scale_factor, Color(color, glow * 0.75), true, -1, true)
	if water_level > 0:
		draw_arc(lake, (4 + water_level * 1.7) * scale_factor, 0.2, 2.8, 24, Color("#488f9299"), 2 * scale_factor, true)
	if effect.is_empty():
		return
	var center := sheet.position + effect_at * sheet.size
	var alpha := sin(fraction * PI)
	var radius := (8 + 28 * fraction) * scale_factor
	match effect:
		"clarity", "sample":
			var color := Color("#368f99") if effect_gain else Color("#a37c46")
			for i in 3:
				draw_arc(lake, radius + i * 6 * scale_factor, 0, TAU, 48, Color(color, alpha * (1 - i * 0.21)), 2.2 * scale_factor, true)
		"tokens", "nextRebate":
			var tray := Vector2(tray_x, size.y - 4)
			for i in effect_count:
				var t := clampf(fraction * 1.45 - i * 0.45 / maxi(1, effect_count - 1), 0, 1)
				if not effect_gain:
					t = 1.0 - t
				var point := center.lerp(tray, t) - Vector2(0, sin(t * PI) * 60)
				draw_circle(point, 5.5, Color(Color("#76ad98"), alpha), true, -1, true)
		"vetoes", "stamp":
			draw_rect(Rect2(center - Vector2.ONE * radius * 0.5, Vector2.ONE * radius), Color(RED, alpha), false, 4, true)
		"spring":
			for point: Vector2 in spring_points:
				draw_arc(sheet.position + point * sheet.size, radius, 0, TAU, 36, Color(GREEN, alpha), 2.5, true)
		_:
			draw_arc(center, radius, 0, TAU, 36, Color(GREEN, alpha), 2, true)
