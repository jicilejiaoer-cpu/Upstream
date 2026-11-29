extends Control
## The Web desk uses three prints of the game's own FieldBook at rest. The slip,
## register, volume selection and scene handoff remain live Godot controls.

const Start = preload("res://src/ui/field_web_start.gd")
const HUB := "res://scenes/ui/village_hub.tscn"
const COVER := preload("res://assets/field_entry/cover.webp")
const BOOKMARK := preload("res://assets/field_entry/bookmark.webp")
const REGISTER := preload("res://assets/field_entry/register.webp")
const DESK_SIZE := Vector2(1280, 800)
# Coordinates on the printed 1280 × 800 desk.
const BOOK := Rect2(342, 60, 532, 680)
const SLIP := Rect2(731, 202, 356, 494)
const INDEX := Rect2(180, 55, 510, 637)
const RESTART := Rect2(427, 566, 181, 115)
const KEEP := Rect2(234, 532, 326, 133)
const CONFIRM := Rect2(690, 499, 394, 166)

var _book_words: Dictionary
var _progress_words: Dictionary
var _slip_words: Dictionary
var _targets: Dictionary[String, Button] = {}
var _register := false
var _history := false
var _request := 0
var _intent := ""


func _ready() -> void:
	Start.uses_light_desk = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book_words = _read("field_book")
	_progress_words = _read("book_progress")
	_slip_words = _read("field_register")
	for id: String in ["OpenBook", "OpenMap", "Restart", "Keep", "Confirm"]:
		var button := Button.new()
		button.name = id
		button.flat = true
		for style in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.focus_entered.connect(_highlight.bind(id))
		button.mouse_entered.connect(_highlight.bind(id))
		button.mouse_exited.connect(_highlight_focus)
		button.pressed.connect(_choose.bind(id))
		$Desk.add_child(button)
		_targets[id] = button
	$VolumeButton.pressed.connect(_volumes)
	$VolumeButton.focus_entered.connect(_highlight.bind(""))
	$VolumePanel.dismissed.connect(_leave_volumes)
	$VolumePanel.changed.connect(_leave_volumes)
	%Cancel.pressed.connect(_cancel)
	%Retry.pressed.connect(func() -> void: _travel(_intent))
	resized.connect(_layout)
	_layout()
	_show_desk(false)
	if not TaskLink.take_return().is_empty():
		_travel("return")
	elif Start.developer_requested() or ProjectSettings.get_setting("field_records/start_on_map", false) or "--market-day" in OS.get_cmdline_user_args():
		_travel("direct")
	else:
		Start.mark_drawn(self, "qingshan-cover-ready")


func _read(book: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % book))


func _layout() -> void:
	var zoom := minf(size.x / 1100.0, size.y / DESK_SIZE.y)
	$Desk.scale = Vector2.ONE * zoom
	$Desk.position = ((size - DESK_SIZE * zoom) * 0.5).round()


func _show_desk(register: bool) -> void:
	_register = register
	_history = OldVisit.has_opened or not OldVisit.visited.is_empty() or not OldVisit.last_site.is_empty()
	$LoadPanel.hide()
	$Desk.modulate = Color.WHITE
	$Desk/Print.texture = REGISTER if register else (BOOKMARK if _history else COVER)
	$VolumeButton.visible = not register
	var order: Array[Button] = []
	for button: Button in _targets.values():
		button.hide()
	if register:
		order.append(_target("Keep", KEEP, _progress_words.keep))
		order.append(_target("Confirm", CONFIRM, _progress_words.start))
	else:
		order.append(_target("OpenBook", SLIP if _history else BOOK, _book_words["continue"] if _history else _book_words.open))
		if _history:
			order.append(_target("OpenMap", INDEX, _book_words.open))
			order.append(_target("Restart", RESTART, _book_words.restart))
		var volumes: Dictionary = _progress_words.volumes
		$VolumeButton.text = volumes.title
		for volume: Dictionary in TaskLink.volumes():
			if volume.active:
				$VolumeButton.text = volumes.cover % int(volume.id)
				break
		order.append($VolumeButton)
	$Desk/Stop.visible = _history
	$Desk/Count.visible = not register and _history
	$Desk/Scope.visible = register
	var site_name := OldVisit.site_name(OldVisit.last_site)
	var count := OldVisit.visited.size()
	var total := OldVisit.site_count()
	if register:
		$Desk/Stop.position = Vector2(238, 450)
		$Desk/Stop.size = Vector2(348, 83)
		$Desk/Stop.text = _progress_words.map_bookmark if site_name.is_empty() else _progress_words.location % [site_name, count, total]
		$Desk/Scope.text = _progress_words.map_only if site_name.is_empty() else _progress_words.reset
	else:
		$Desk/Stop.position = Vector2(768, 395)
		$Desk/Stop.size = Vector2(309, 54)
		$Desk/Stop.text = _slip_words.map_name if site_name.is_empty() else site_name
		$Desk/Count.text = _slip_words.count % [count, total]
		if count == total and total > 0:
			$Desk/Count.text += "　" + _slip_words.completed
	for i in order.size():
		var next := order[i].get_path_to(order[(i + 1) % order.size()])
		var previous := order[i].get_path_to(order[posmod(i - 1, order.size())])
		order[i].focus_next = next
		order[i].focus_previous = previous
		order[i].focus_neighbor_right = next
		order[i].focus_neighbor_left = previous
	order[0].grab_focus()
	_highlight_focus()


func _target(id: String, rect: Rect2, label: String) -> Button:
	var button := _targets[id]
	button.accessibility_name = label
	button.position = rect.position
	button.size = rect.size
	button.show()
	return button


func _highlight_focus() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	_highlight(str(focus.name) if focus else "")


func _highlight(id: String) -> void:
	var segment := Rect2()
	match id:
		"OpenBook":
			segment = Rect2(755, 642, 255, 0) if _history else Rect2(524, 642, 124, 10)
		"OpenMap": segment = Rect2(259, 622, 120, 10)
		"Restart": segment = Rect2(466, 643, 99, 7)
		"Keep": segment = Rect2(326, 630, 150, 0)
		"Confirm": segment = Rect2(780, 625, 174, 0)
	$Desk/Underline.points = PackedVector2Array([segment.position, segment.end]) if segment.size.x > 0 else PackedVector2Array()


func _choose(id: String) -> void:
	match id:
		"Keep":
			_show_desk(false)
			_targets.Restart.grab_focus()
		"Restart": _show_desk(true)
		"Confirm": _travel("restart")
		"OpenMap": _travel("open")
		"OpenBook": _travel("resume" if _history and not OldVisit.last_site.is_empty() else "open")


func _volumes() -> void:
	$Desk.hide()
	$VolumeButton.hide()
	$VolumePanel.open()


func _leave_volumes() -> void:
	$Desk.show()
	_show_desk(false)
	$VolumeButton.grab_focus()


func _travel(intent: String) -> void:
	_intent = intent
	_request += 1
	var request := _request
	for button: Button in _targets.values():
		button.hide()
	$Desk/Underline.clear_points()
	$Desk.modulate = Color(0.69, 0.68, 0.65)
	$VolumeButton.hide()
	$LoadPanel.show()
	%Retry.hide()
	%Progress.show()
	%Progress.value = 0
	%Status.text = "正在展开村图"
	%Cancel.grab_focus()
	var received := await TaskLink.prepare_field_resources("village_map", _progress.bind(request))
	if not is_inside_tree() or request != _request:
		return
	var scene: PackedScene = load(HUB) if received else null
	if not scene:
		_failed("村图未能载入。")
		return
	if intent == "restart":
		if not OldVisit.start_new_journal():
			_failed(_progress_words.error)
			return
		intent = "open"
	Start.turn = intent
	if get_tree().change_scene_to_packed(scene) != OK:
		Start.turn = ""
		_failed("村图未能打开。")


func _progress(fraction: float, request: int) -> void:
	if is_inside_tree() and request == _request:
		%Progress.value = fraction * 100.0


func _failed(note: String) -> void:
	%Status.text = note
	%Progress.hide()
	%Retry.show()
	%Retry.grab_focus()


func _cancel() -> void:
	_request += 1
	_show_desk(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and ($LoadPanel.visible or _register):
		get_viewport().set_input_as_handled()
		_cancel()
