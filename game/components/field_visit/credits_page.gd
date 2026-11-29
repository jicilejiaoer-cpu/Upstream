extends Control
## The village desk and field settings share this offline reading sheet.

signal back_requested

const Credits = preload("res://src/content/game_credits.gd")
const PRINT_FONT := preload("res://assets/fonts/village_print.otf")

var _touch_index := -1
var _touch_start_y := 0.0
var _scroll_start := 0

@onready var scroll: ScrollContainer = %CreditsScroll


func _ready() -> void:
	# Both the notebook and the field overlay mount this scene inside a full-screen
	# Control. Restore the anchors when the Web exporter instantiates its binary scene.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	%SourcesTab.pressed.connect(_show_section.bind(false))
	%LedgerTab.pressed.connect(_show_section.bind(true))
	%BackCredits.pressed.connect(_go_back)
	# Keep tabbing inside the open sheet, including when the surrounding scene has other buttons.
	var controls: Array[Control] = [%SourcesTab, %LedgerTab, %BackCredits]
	for i in controls.size():
		controls[i].focus_next = controls[i].get_path_to(controls[(i + 1) % controls.size()])
		controls[i].focus_previous = controls[i].get_path_to(controls[posmod(i - 1, controls.size())])
	resized.connect(_fit_sheet)
	get_viewport().size_changed.connect(_fit_sheet)


func open() -> void:
	if %SourcesList.get_child_count() == 0:
		for source: Dictionary in Credits.map_sources():
			_add_source(source)
		%LedgerText.text = Credits.ledger()
	show()
	_fit_sheet()
	_show_section(false)
	%SourcesTab.grab_focus()


func _fit_sheet() -> void:
	if not is_visible_in_tree() or get_viewport() == null:
		return
	var sheet: PanelContainer = $Sheet
	var scale_factor := maxf(0.1, get_viewport().get_final_transform().get_scale().y)
	var compact := size.x * scale_factor <= 1024.0
	var target := Vector2(1056, 724) if compact else Vector2(900, 658)
	sheet.size = (size - Vector2(44, 40)).min(target)
	%LedgerText.add_theme_font_size_override("normal_font_size", clampi(ceili(14.0 / scale_factor), 18, 21))
	for item in %SourcesList.get_children():
		item.get_node("Credit").add_theme_font_size_override("font_size", clampi(ceili(14.0 / scale_factor), 18, 21))
		item.get_node("Url").add_theme_font_size_override("font_size", clampi(ceili(13.0 / scale_factor), 16, 19))
	sheet.position = ((size - sheet.size) * 0.5).round()


func _show_section(ledger: bool) -> void:
	%LedgerText.visible = ledger
	%SourcesList.visible = not ledger
	%SourcesTab.set_pressed_no_signal(not ledger)
	%LedgerTab.set_pressed_no_signal(ledger)
	scroll.scroll_vertical = 0


func _add_source(source: Dictionary) -> void:
	var item := VBoxContainer.new()
	item.name = "Source%d" % (%SourcesList.get_child_count() + 1)
	item.add_theme_constant_override("separation", 3)
	%SourcesList.add_child(item)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	item.add_child(head)
	var title := _label(str(source.use), "Use", 21, Color("243e32"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if source.has("licence"):
		var licence := _label(str(source.licence), "Licence", 16, Color("81412e"))
		licence.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(licence)
	item.add_child(_label(str(source.credit), "Credit", 18, Color("3e3b30")))
	item.add_child(_label(str(source.url), "Url", 16, Color("33594d")))
	var line := ColorRect.new()
	line.color = Color("82744b4d")
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(line)


func _label(words: String, node_name: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = words
	label.add_theme_font_override("font", PRINT_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _go_back() -> void:
	_touch_index = -1
	hide()
	back_requested.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and scroll.get_global_rect().has_point(event.position) and not scroll.get_v_scroll_bar().get_global_rect().has_point(event.position):
			_touch_index = event.index
			_touch_start_y = event.position.y
			_scroll_start = scroll.scroll_vertical
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and event.index == _touch_index:
		scroll.scroll_vertical = _scroll_start + roundi(_touch_start_y - event.position.y)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed:
		return
	var page := roundi(scroll.size.y * 0.85)
	match event.keycode:
		KEY_ESCAPE:
			_go_back()
		KEY_UP:
			scroll.scroll_vertical -= 40
		KEY_DOWN:
			scroll.scroll_vertical += 40
		KEY_PAGEUP:
			scroll.scroll_vertical -= page
		KEY_PAGEDOWN:
			scroll.scroll_vertical += page
		KEY_HOME:
			scroll.scroll_vertical = 0
		KEY_END:
			scroll.scroll_vertical = ceili(scroll.get_v_scroll_bar().max_value)
		_:
			return
	get_viewport().set_input_as_handled()
