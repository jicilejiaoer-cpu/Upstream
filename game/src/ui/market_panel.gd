extends ColorRect
## Direct the party at the fork by dragging, tapping a destination, or pressing 1–3.

signal pause_requested

const Scenery = preload("res://src/ui/market_scenery.gd")
const Market = preload("res://src/sim/market_day.gd")
const Config = preload("res://src/sim/config.gd")
const ROUTES := ["bamboo", "street", "bridge"]
const SIGNS := {"bamboo": Rect2(116, 296, 186, 56), "street": Rect2(801, 184, 201, 56), "bridge": Rect2(1028, 393, 194, 56)}
const GROUNDS := {"bamboo": Rect2(56, 275, 327, 213), "street": Rect2(738, 162, 328, 223), "bridge": Rect2(937, 389, 343, 163)}
const CROWD := Rect2(482, 454, 232, 168)
const PAUSE := Rect2(1216, 30, 40, 40)
const CLOSE := Rect2(1009, 712, 222, 57)
const EARLY := Rect2(1055, 704, 180, 67)
const INK := Color("#18382f")
const CREAM := Color("#fff5d9")
const GOLD := Color("#f0c783")
const SAGE := Color("#cbdccc")
const RUST := Color("#a34932")

var is_paused: Callable
var scenery := Scenery.new()
var _frame := Control.new()
var _hud := Control.new()
var _serif := SystemFont.new()
var _sans: Font
var _copy: Dictionary
var _day: Dictionary
var _booking: Dictionary
var _previews: Dictionary
var _can_stop := false
var _hover := ""
var _pressed := ""
var _drag := false
var _touch_id := -1
var _unlock_at := 0.0
var _feedback := ""
var _feedback_until := 0.0
var _float_text := ""
var _float_place := Vector2.ZERO
var _float_at := -5.0
var _boxes: Dictionary = {}


func _ready() -> void:
	color = Color("#172d28")
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void:
		if not _drag:
			_hover = ""
			scenery.hover_route = ""
	)
	_copy = GameStore.content.ui["marketDay"]
	GameStore.market_party_directed.connect(_on_party_directed)
	_sans = get_theme_default_font()
	_serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])
	add_child(_frame)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.size = Scenery.FRAME
	_frame.add_child(scenery)
	scenery.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame.add_child(_hud)
	for surface: Control in [scenery, _hud]:
		surface.mouse_filter = MOUSE_FILTER_IGNORE
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	resized.connect(_fit)
	get_window().focus_exited.connect(func() -> void:
		_cancel_gesture()
		_touch_id = -1
	)
	_fit()


func _fit() -> void:
	var factor := minf(size.x / Scenery.FRAME.x, size.y / Scenery.FRAME.y)
	_frame.scale = Vector2.ONE * factor
	_frame.position = (size - Scenery.FRAME * factor) * 0.5


func show_day() -> void:
	_sync()
	scenery.reset(_day, _booking)
	_unlock_at = 0.0
	_feedback_until = 0.0
	_float_at = -5.0
	_hover = ""
	_pressed = ""
	_drag = false
	_touch_id = -1
	mouse_default_cursor_shape = CURSOR_ARROW
	_hud.queue_redraw()


func _sync() -> void:
	_day = GameStore.sim["marketDay"]
	_booking = Market.tally(GameStore.sim)
	_can_stop = Market.can_close_early(_day, _booking)
	_previews.clear()
	for route: String in ROUTES:
		if Market.can_route(_day, _day["routes"].size(), route):
			_previews[route] = Market.tally(GameStore.sim, route)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	scenery.paused = is_paused.is_valid() and is_paused.call()
	if scenery.paused:
		_cancel_gesture()
		_touch_id = -1
	else:
		_hud.queue_redraw()


func _point(local: Vector2) -> Vector2:
	return _frame.get_transform().affine_inverse() * local


func screen_point(point: Vector2) -> Vector2:
	return _frame.get_global_transform_with_canvas() * point


func _hit(p: Vector2) -> String:
	if PAUSE.has_point(p):
		return "pause"
	if _day["routes"].size() == _day["parties"].size():
		return "close" if CLOSE.has_point(p) else ""
	if _can_stop and EARLY.has_point(p):
		return "early"
	for route: String in ROUTES:
		if GROUNDS[route].has_point(p):
			return route
	return "party" if CROWD.has_point(p) else ""


func _gui_input(event: InputEvent) -> void:
	if _day.is_empty() or (is_paused.is_valid() and is_paused.call()):
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_point_to(_point(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_gesture(_point(event.position), event.pressed)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and _touch_id == -1:
			_touch_id = event.index
			_gesture(_point(event.position), true)
		elif not event.pressed and _touch_id == event.index:
			if event.canceled:
				_cancel_gesture()
			else:
				_gesture(_point(event.position), false)
			_touch_id = -1
		accept_event()
	elif event is InputEventScreenDrag and _touch_id == event.index:
		_point_to(_point(event.position))
		accept_event()


func _point_to(p: Vector2) -> void:
	_hover = _hit(p)
	scenery.pointer = p
	scenery.hover_route = _hover if _previews.has(_hover) else ""
	mouse_default_cursor_shape = CURSOR_DRAG if _drag else (CURSOR_POINTING_HAND if not _hover.is_empty() else CURSOR_ARROW)


func _gesture(p: Vector2, down: bool) -> void:
	_point_to(p)
	if down:
		_pressed = _hover
		_drag = _pressed == "party"
		scenery.dragging = _drag
		return
	var act := _pressed == _hover or _drag
	_cancel_gesture()
	if not act:
		return
	match _hover:
		"pause": pause_requested.emit()
		"close": _close()
		"early": _close(true)
		"bamboo", "street", "bridge": _direct(_hover)


func _cancel_gesture() -> void:
	_drag = false
	_pressed = ""
	scenery.dragging = false


func handle_key(event: InputEvent) -> bool:
	if not visible or (is_paused.is_valid() and is_paused.call()) or not event is InputEventKey or not event.pressed or event.echo:
		return false
	match event.keycode:
		KEY_1, KEY_KP_1: _direct("bamboo")
		KEY_2, KEY_KP_2: _direct("street")
		KEY_3, KEY_KP_3: _direct("bridge")
		KEY_G: _close(true)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: _close()
		_: return false
	return true


func _close(early: bool = false) -> void:
	if scenery.clock < _unlock_at:
		return
	if _day["routes"].size() == _day["parties"].size() or (early and _can_stop):
		GameStore.advance_council_season(_day["chapter"], int(_day["season"]), early)


func _direct(route: String) -> void:
	var index: int = _day["routes"].size()
	if scenery.clock < _unlock_at or index >= _day["parties"].size():
		return
	if not _previews.has(route):
		_feedback = _missing_seats()
		_feedback_until = scenery.clock + 2.2
		GameStore.sfx_requested.emit("knock")
		return
	GameStore.route_market_party(index, route)


func _on_party_directed(index: int, route: String) -> void:
	if not visible:
		return
	var previous := _booking
	_sync()
	scenery.move_party(index, _day, _booking)
	_unlock_at = scenery.clock + 0.56
	_float_text = _copy["goodbye"] if route == "bridge" else String(_copy["gain"]) % (float(_booking["guestMoney"]) - float(previous["guestMoney"]))
	_float_place = Scenery.PLACES[route] + Vector2(0, -38)
	_float_at = scenery.clock
	var crowded := int(_booking["overflow"]) > 0 and int(previous["overflow"]) == 0
	_feedback = _copy["crowd"] if crowded and int(GameStore.sim["waterClass"]) <= 2 else ""
	_feedback_until = scenery.clock + 2.6 if not _feedback.is_empty() else 0.0
	GameStore.sfx_requested.emit("splash" if crowded else ("knock" if route == "bridge" else "chime"))
	_hover = ""
	scenery.hover_route = ""


func _missing_seats() -> String:
	var party: Dictionary = _day["parties"][_day["routes"].size()]
	return String(_copy["needSeats"]) % [party["size"], Config.MARKET_BENCHES - int(_booking["market"]["bamboo"])]


func _text(at: Vector2, value: String, pts: int, tint: Color, serif: bool = false, width: float = -1, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_hud.draw_string(_serif if serif else _sans, at, value, align, width, pts, tint)


func _box(rect: Rect2, fill: Color, radius: int, stroke: Color = Color.TRANSPARENT) -> void:
	var k := "%s%s%s" % [fill.to_html(), radius, stroke.to_html()]
	if not _boxes.has(k):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.set_border_width_all(1 if stroke.a > 0.0 else 0)
		style.border_color = stroke
		_boxes[k] = style
	_hud.draw_style_box(_boxes[k], rect)


func _gradient(top: float, bottom: float, a: Color, b: Color) -> void:
	_hud.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(1280, top), Vector2(1280, bottom), Vector2(0, bottom)]), PackedColorArray([a, a, b, b]))


func _draw_hud() -> void:
	if _day.is_empty():
		return
	_gradient(0, 173, Color("#17271eee"), Color("#19251e00"))
	var state := GameStore.sim
	var chapter: Dictionary = GameStore.content.chapters[_day["chapter"]]
	var hour := mini(2, floori(3.0 * _day["routes"].size() / maxi(1, _day["parties"].size())))
	_text(Vector2(40, 39), String(_copy["place"]) % [chapter["name"], _copy["hours"][hour]], 16, GOLD)
	_text(Vector2(38, 100), _copy["name"], 49, CREAM, true)
	var water: String = GameStore.content.ui["roundtable"]["classShort"][int(state["waterClass"]) - 1]
	_stat(Vector2(696, 39), "water", water)
	_stat(Vector2(846, 39), "fund", String(_copy["money"]) % state["fund"])
	_stat(Vector2(1041, 39), "residents", String(_copy["people"]) % (Config.BASE_RESIDENTS + int(state["newResidents"])))
	_box(PAUSE, Color("#203c33d9"), 20, Color("#eee2bb8a"))
	_hud.draw_rect(Rect2(1231, 43, 3, 13), CREAM)
	_hud.draw_rect(Rect2(1238, 43, 3, 13), CREAM)
	for i in ROUTES.size():
		_sign(ROUTES[i], i)
	var active: bool = _day["routes"].size() < _day["parties"].size()
	if active:
		_dialogue()
	var float_age := scenery.clock - _float_at
	if not _float_text.is_empty() and float_age <= 1.65:
		var from := _float_place + Vector2(0, -30 * float_age)
		var alpha := clampf((1.65 - float_age) * 2.2, 0.0, 1.0)
		_hud.draw_string_outline(_sans, from - Vector2(65, 0), _float_text, HORIZONTAL_ALIGNMENT_CENTER, 130, 24, 6, Color(0.12, 0.21, 0.15, alpha))
		_text(from - Vector2(65, 0), _float_text, 24, Color(1.0, 0.90, 0.62, alpha), false, 130, HORIZONTAL_ALIGNMENT_CENTER)
	_dashboard(active)


func _stat(at: Vector2, kind: String, value: String) -> void:
	var icon := at + Vector2(8, 10)
	match kind:
		"water":
			_hud.draw_colored_polygon(PackedVector2Array([icon + Vector2(0, -10), icon + Vector2(-6, 0), icon + Vector2(6, 0)]), Color("#98d8c8"))
			_hud.draw_circle(icon + Vector2(0, 1), 6, Color("#98d8c8"), true, -1, true)
		"fund":
			_hud.draw_circle(icon, 8.5, GOLD, true, -1, true)
			_hud.draw_rect(Rect2(icon - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), INK)
		"residents":
			for offset: Vector2 in [Vector2(-3, 0), Vector2(4, -3)]:
				_hud.draw_circle(icon + offset - Vector2(0, 3), 3.4, SAGE, true, -1, true)
				_hud.draw_arc(icon + offset + Vector2(0, 5), 5.3, -PI, 0, 12, SAGE, 2.5, true)
	_text(at + Vector2(27, 2), _copy[kind], 15, SAGE)
	_text(at + Vector2(26, 34), value, 25, CREAM, true)


func _sign(route: String, i: int) -> void:
	var rect: Rect2 = SIGNS[route]
	var active := _hover == route
	var full: bool = route == "bamboo" and not _previews.has(route) and _day["routes"].size() < _day["parties"].size()
	var paint: Color = [Color("#254c44"), Color("#873e30"), Color("#4c5444")][i]
	if full:
		paint = Color("#5a564c")
	var base := rect.get_center() + Vector2(0, rect.size.y * 0.5)
	_hud.draw_colored_polygon(PackedVector2Array([base + Vector2(-7, -1), base + Vector2(7, -1), base + Vector2(0, 8)]), GOLD if active else paint)
	_box(Rect2(rect.position + Vector2(2, 4), rect.size), Color("#37281d66"), 6)
	_box(rect, paint, 6, GOLD if active else Color("#eddab491"))
	var key := rect.position + Vector2(11, 10)
	_box(Rect2(key, Vector2(23, 23)), GOLD if active else Color("#f2e0b9"), 3)
	_text(key + Vector2(0, 17), str(i + 1), 16, INK, false, 23, HORIZONTAL_ALIGNMENT_CENTER)
	_text(rect.position + Vector2(43, 25), _copy["venues"][route], 21, CREAM, true)
	var detail: String
	match route:
		"bamboo": detail = String(_copy["bambooSeats"]) % (Config.MARKET_BENCHES - int(_booking["market"]["bamboo"]))
		"street": detail = _copy["streetTakes"]
		_: detail = _copy["bridgeTakes"]
	_text(rect.position + Vector2(15, 46), detail, 14, Color("#f3ead3"))


func _dialogue() -> void:
	var i: int = _day["routes"].size()
	var party: Dictionary = _day["parties"][i]
	var speaker: Array = _copy["families"][party["kind"]]
	var rect := Rect2(424, 368, 344, 74)
	var tail := Vector2(585, rect.end.y)
	_hud.draw_colored_polygon(PackedVector2Array([tail - Vector2(12, 3), tail + Vector2(9, -3), tail + Vector2(0, 12)]), Color("#fff3d7"))
	_box(rect, Color("#fff3d7"), 10, Color("#b99662"))
	_text(rect.position + Vector2(17, 24), String(_copy["party"]) % [i + 1, _day["parties"].size(), speaker[0], party["size"]], 16, Color("#754330"))
	_text(rect.position + Vector2(17, 56), speaker[1], 20, INK, true)


func _dashboard(active: bool) -> void:
	_gradient(651, 689, Color("#19382e00"), Color("#19382eee"))
	_hud.draw_rect(Rect2(0, 689, 1280, 111), Color("#19382efa"))
	_hud.draw_line(Vector2(39, 689), Vector2(1241, 689), Color("#d5b77899"), 1)
	var count := int(_booking["guests"])
	var capacity := int(_booking["capacity"])
	var guests_color := Color("#efa480") if count > capacity else SAGE
	_meter(40, _copy["admitted"], String(_copy["admittedValue"]) % [count, capacity], float(count) / capacity, guests_color)
	var target := float(_day["target"])
	_meter(330, _copy["pledge"], String(_copy["pledgeValue"]) % [_booking["guestMoney"], target], float(_booking["guestMoney"]) / maxf(0.01, target), GOLD)
	var heading: String
	var detail: String
	if active:
		var i: int = _day["routes"].size()
		heading = _copy["instruction"] if i == 0 else String(_copy["objective"]) % [target, capacity]
		if _can_stop:
			heading = _copy["seatsFull"] if count >= capacity else _copy["canStop"]
		if i + 1 < _day["parties"].size():
			var next: Dictionary = _day["parties"][i + 1]
			detail = String(_copy["next"]) % [_copy["families"][next["kind"]][0], next["size"]]
		else:
			detail = _copy["last"]
		if _previews.has(_hover):
			var preview: Dictionary = _previews[_hover]
			heading = String(_copy["preview"]) % [_copy["venues"][_hover], float(preview["guestMoney"]) - float(_booking["guestMoney"]), float(preview["load"]) - float(_booking["load"])]
			if _hover == "bridge":
				detail = _copy["refuse"]
			elif int(preview["overflow"]) > 0:
				detail = String(_copy["over"]) % preview["overflow"]
			elif _day["parties"][i]["wish"] == _hover:
				detail = _copy["streetWish"] if _hover == "street" else _copy["bambooWish"]
			else:
				detail = String(_copy["room"]) % (capacity - int(preview["guests"]))
		elif _hover == "bamboo":
			heading = _missing_seats()
		if scenery.clock < _feedback_until:
			heading = _feedback
		_text(Vector2(661, 731), heading, 17 if _can_stop else 19, CREAM)
		_text(Vector2(662, 765), detail, 15, SAGE)
		if _can_stop:
			var unserved := int(_booking["demand"]) - count - int(_booking["market"]["bridge"])
			_box(EARLY, Color("#b05135") if _hover == "early" else RUST, 6, GOLD)
			_text(EARLY.position + Vector2(0, 27), _copy["closeEarly"], 19, CREAM, true, EARLY.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			_text(EARLY.position + Vector2(0, 52), String(_copy["remaining"]) % unserved, 14, CREAM, false, EARLY.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		elif not _previews.has(_hover):
			_text(Vector2(1036, 765), _copy["shortcuts"], 14, GOLD)
	else:
		heading = _copy["dayClosed"]
		if _day["parties"].is_empty():
			heading = _copy["empty"]
			detail = _copy["waterLater"]
		elif count > capacity:
			detail = String(_copy["full"]) % (count - capacity)
		elif _booking["market"]["keptWord"]:
			detail = _copy["kept"]
		else:
			detail = String(_copy["short"]) % (target - float(_booking["guestMoney"]))
		_text(Vector2(661, 731), heading, 20, CREAM, true)
		_text(Vector2(662, 763), detail, 16, SAGE)
		_box(CLOSE, Color("#b05135") if _hover == "close" else RUST, 7, GOLD)
		_text(CLOSE.position + Vector2(0, 36), _copy["close"], 24, CREAM, true, CLOSE.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _meter(x: float, caption: String, value: String, ratio: float, tint: Color) -> void:
	_text(Vector2(x, 724), caption, 17, SAGE)
	_text(Vector2(x, 758), value, 24, CREAM, true)
	_box(Rect2(x, 773, 235, 4), Color("#52695c"), 2)
	if ratio > 0.0:
		_box(Rect2(x, 773, 235 * minf(1, ratio), 4), tint, 2)
