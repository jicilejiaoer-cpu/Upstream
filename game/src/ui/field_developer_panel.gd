extends Control
## The sliders work on a detached chapter snapshot. The hub owns returning to the live map.
signal changed(snapshot: Dictionary)
signal dismissed

const STOCK := preload("res://assets/field_desk/panorama/rag_paper.webp")
const PANEL_WIDTH := 340.0
var preview_state: Dictionary = {}
var _initial: Dictionary = {}
var _sliders: Dictionary[String, HSlider] = {}
var _numbers: Dictionary[String, Label] = {}


func _ready() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_records.json")).developer
	%Title.text = words.title
	%Hint.text = words.hint
	%ResetPreview.text = words.reset
	%ExitDeveloper.text = words.exit
	_sliders = {"tokens": %Funds, "warmth": %Warmth, "clarity": %Clarity}
	for key: String in _sliders:
		var slider := _sliders[key]
		var row := slider.get_parent()
		row.get_node("Caption").text = words[key]
		_numbers[key] = row.get_node("Value")
		slider.accessibility_name = words[key]
		slider.accessibility_description = words[key + "Hint"]
		slider.tooltip_text = words[key + "Hint"]
		slider.value_changed.connect(_value_changed.bind(key))
	%ResetPreview.pressed.connect(_reset_preview)
	%ExitDeveloper.pressed.connect(close_panel)
	var order: Array[Control] = [%Funds, %Warmth, %Clarity, %ResetPreview, %ExitDeveloper]
	for i in order.size():
		var next := order[i].get_path_to(order[(i + 1) % order.size()])
		var prev := order[i].get_path_to(order[posmod(i - 1, order.size())])
		order[i].focus_next = next
		order[i].focus_previous = prev
		order[i].focus_neighbor_bottom = next
		order[i].focus_neighbor_top = prev
	resized.connect(_place)
	$Panel.draw.connect(_draw_paper)
	_place()


func open_for(snapshot: Dictionary) -> void:
	_initial = snapshot.duplicate(true)
	# The developer scale starts at zero even if the player's first household is unvisited.
	_initial.warmth = maxi(0, int(_initial.warmth))
	%Funds.max_value = maxf(100.0, float(_initial.tokens))
	show()
	_reset_preview()
	_place()
	%Funds.grab_focus()


func _reset_preview() -> void:
	preview_state = _initial.duplicate(true)
	for key: String in _sliders:
		_sliders[key].set_value_no_signal(preview_state[key])
		_numbers[key].text = str(preview_state[key])
	changed.emit(preview_state.duplicate(true))


func _value_changed(value: float, key: String) -> void:
	if not visible:
		return
	preview_state[key] = roundi(value)
	_numbers[key].text = str(preview_state[key])
	changed.emit(preview_state.duplicate(true))


func close_panel() -> void:
	if visible:
		hide()
		preview_state.clear()
		_initial.clear()
		dismissed.emit()


func _place() -> void:
	if not is_node_ready():
		return
	var panel: Control = $Panel
	var zoom := clampf(size.x / 440.0, 1.0, 3.4) if size.y > size.x else 1.0
	panel.scale = Vector2.ONE * zoom
	var margin := clampf(size.x * 0.018, 8.0, 25.0)
	panel.size = Vector2(minf(PANEL_WIDTH, (size.x - margin * 2.0) / zoom), panel.get_combined_minimum_size().y)
	panel.position = (size - panel.size * zoom - Vector2.ONE * margin).floor()
	panel.queue_redraw()


func _draw_paper() -> void:
	var panel: Control = $Panel
	var page := Rect2(Vector2.ZERO, panel.size)
	panel.draw_rect(Rect2(Vector2(-3, 5), page.size + Vector2(6, 4)), Color("09171436"))
	panel.draw_rect(Rect2(Vector2(2, 3), page.size), Color("28241944"))
	panel.draw_texture_rect(STOCK, page, true, Color("fcf6e6"))
	panel.draw_rect(page, Color("a68b58"), false, 1.0)
	panel.draw_line(Vector2(9, 4), Vector2(9, page.size.y - 4), Color("a8564066"), 1.0, true)
	panel.draw_line(Vector2(11.5, 4), Vector2(11.5, page.size.y - 4), Color("b8965c40"), 0.8, true)
