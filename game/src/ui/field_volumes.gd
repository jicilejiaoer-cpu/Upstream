extends Control
## Cover register for opening, creating and switching persistent campaign volumes.

signal dismissed
signal changed

enum View { LIST, CONFIRM_NEW, CONFIRM_SWITCH }

var _view := View.LIST
var _selected_id := 0
var _copy: Dictionary


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/book_progress.json")).volumes
	%NewVolume.text = _copy.new_button
	%Close.text = _copy.close
	%Cancel.text = _copy.cancel
	%NewVolume.pressed.connect(_confirming.bind(0))
	%Close.pressed.connect(_close)
	%Cancel.pressed.connect(_show_list)
	%Confirm.pressed.connect(_apply)
	resized.connect(_layout)


func open() -> void:
	_selected_id = 0
	show()
	_show_list()


func _show_list() -> void:
	_view = View.LIST
	%Title.text = _copy.title
	%Message.hide()
	%Error.hide()
	for child in %Rows.get_children():
		%Rows.remove_child(child)
		child.queue_free()
	var focus_order: Array[Control] = []
	var restore_focus: Control = %NewVolume
	var volumes := TaskLink.volumes()
	for volume: Dictionary in volumes:
		var id := int(volume.id)
		var active := bool(volume.active)
		var row := Button.new()
		row.name = "Volume_%d" % id
		row.text = (_copy.active if active else _copy.switch_to) % id
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 60
		%Rows.add_child(row)
		row.disabled = active
		if not active:
			row.pressed.connect(_confirming.bind(id))
			focus_order.append(row)
			if id == _selected_id:
				restore_focus = row
		else:
			row.add_theme_stylebox_override("disabled", get_theme_stylebox("hover", "Button"))
			row.add_theme_color_override("font_disabled_color", Color("#364b39"))
	%List.show()
	%NewVolume.visible = not volumes.is_empty()
	%Close.show()
	%Cancel.hide()
	%Confirm.hide()
	focus_order.append(%Close)
	if volumes.is_empty():
		%Error.text = _copy.list_error
		%Error.show()
		restore_focus = %Close
	else:
		focus_order.append(%NewVolume)
	_focus_cycle(focus_order)
	_layout()
	restore_focus.grab_focus()


func _confirming(id: int) -> void:
	_selected_id = id
	_view = View.CONFIRM_NEW if id == 0 else View.CONFIRM_SWITCH
	%Title.text = _copy.new_title if id == 0 else _copy.switch_title % id
	%Message.text = _copy.new_note if id == 0 else _copy.switch_note
	%Confirm.text = _copy.new_confirm if id == 0 else _copy.switch_confirm
	%Message.show()
	%Error.hide()
	%List.hide()
	%NewVolume.hide()
	%Close.hide()
	%Cancel.show()
	%Confirm.show()
	_focus_cycle([%Cancel, %Confirm])
	%Cancel.grab_focus()


func _apply() -> void:
	if _view == View.LIST:
		return
	var saved := TaskLink.new_volume() if _view == View.CONFIRM_NEW else TaskLink.switch_volume(_selected_id)
	if saved:
		hide()
		changed.emit()
	else:
		%Error.text = _copy.new_error if _view == View.CONFIRM_NEW else _copy.switch_error
		%Error.show()
		%Confirm.grab_focus()


func _close() -> void:
	hide()
	dismissed.emit()


func _layout() -> void:
	if not is_node_ready():
		return
	%Sheet.custom_minimum_size.x = clampf(size.x - 32.0, 240.0, 470.0)
	var height := float(%Rows.get_child_count()) * 63.0
	%List.custom_minimum_size.y = minf(height, clampf(size.y - 220.0, 63.0, 378.0))


func _focus_cycle(items: Array[Control]) -> void:
	for i in items.size():
		var item := items[i]
		var next := item.get_path_to(items[(i + 1) % items.size()])
		var previous := item.get_path_to(items[posmod(i - 1, items.size())])
		item.focus_next = next
		item.focus_previous = previous
		item.focus_neighbor_bottom = next
		item.focus_neighbor_right = next
		item.focus_neighbor_top = previous
		item.focus_neighbor_left = previous


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _view == View.LIST:
			_close()
		else:
			_show_list()
