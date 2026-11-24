extends Control
## Keyboard and pointer input for the two choices printed on the 3D register leaves.

signal cancelled
signal confirmed

enum State { CLOSED, OPENING, READY, CLOSING }
var _state := State.CLOSED
var _book: Control
var _copy: Dictionary
var _pressed := ""
var _down := Vector2.ZERO
var _touch := -1
var _write_error := false


func configure(words: Dictionary, book: Control) -> void:
	_book = book
	_copy = words
	%KeepJournal.accessibility_name = words.keep
	%StartNew.accessibility_name = words.start
	%KeepJournal.pressed.connect(_close)
	%StartNew.pressed.connect(_confirm)
	%KeepJournal.focus_entered.connect(_focus.bind("keep"))
	%StartNew.focus_entered.connect(_focus.bind("start"))
	_book.registry_ready.connect(_on_ready)
	_book.registry_closed.connect(_on_closed)
	resized.connect(_place_targets.call_deferred)


func ask(last_place: String, count: int, total: int) -> void:
	_state = State.OPENING
	_write_error = false
	_pressed = ""
	_touch = -1
	var has_visits := not last_place.is_empty()
	var where: String = _copy.location % [last_place, count, total] if has_visits else _copy.map_bookmark
	var scope: String = _copy.reset if has_visits else _copy.map_only
	accessibility_name = _copy.title
	accessibility_description = where + "　" + scope
	_book.set_registry_record(where, has_visits, scope)
	_book.set_registry_error("")
	%KeepJournal.disabled = true
	%StartNew.disabled = true
	show()
	_book.show_registry(EntryPreferences.reduced_motion)


func _on_ready() -> void:
	if _state != State.OPENING:
		return
	_state = State.READY
	_place_targets()
	%KeepJournal.disabled = false
	%StartNew.disabled = false
	%KeepJournal.grab_focus()


func is_settled() -> bool:
	return _state == State.READY


func has_write_error() -> bool:
	return _write_error


func show_write_error() -> void:
	_write_error = true
	_book.set_registry_error(_copy.error)
	accessibility_description = _copy.error
	%KeepJournal.grab_focus()


func finish() -> void:
	_state = State.CLOSED
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	hide()


func _place_targets() -> void:
	if not is_settled():
		return
	for button: Button in [%KeepJournal, %StartNew]:
		var id := "keep" if button == %KeepJournal else "start"
		var center: Vector2 = _book.registry_point(id)
		button.size = Vector2(90, 48)
		button.global_position = center - button.size * .5


func _focus(id: String) -> void:
	if is_settled():
		_book.set_registry_focus(id)


func _close() -> void:
	if _state != State.READY and _state != State.OPENING:
		return
	_state = State.CLOSING
	%KeepJournal.disabled = true
	%StartNew.disabled = true
	_book.close_registry(EntryPreferences.reduced_motion)


func _on_closed() -> void:
	if _state == State.CLOSING:
		finish()
		cancelled.emit()


func _confirm() -> void:
	if is_settled():
		confirmed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _pointer(point: Vector2, down: bool) -> void:
	var id: String = _book.registry_hit(point)
	if down:
		_pressed = id
		_down = point
	else:
		var selected := not id.is_empty() and id == _pressed and point.distance_to(_down) < 18
		_pressed = ""
		if selected:
			if id == "keep":
				_close()
			elif id == "start":
				_confirm()


func _gui_input(event: InputEvent) -> void:
	if not is_settled():
		return
	if event is InputEventMouseMotion:
		var hit: String = _book.registry_hit(event.position)
		mouse_default_cursor_shape = Control.CURSOR_ARROW if hit.is_empty() else Control.CURSOR_POINTING_HAND
		_focus(hit if not hit.is_empty() else ("start" if %StartNew.has_focus() else "keep"))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(event.position, event.pressed)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			_touch = event.index
			_pointer(event.position, true)
		elif not event.pressed and event.index == _touch:
			_touch = -1
			_pointer(event.position, false)
		accept_event()
