class_name FieldDialogueHistory
extends CanvasLayer
## Chinese ink-wash dialogue history modal triggered by [H] or the corner button.
## Hosted as a child CanvasLayer of FieldDialogueOverlay so players can still press [H]
## to recall a skipped line even immediately after a dialogue closes.

signal opened
signal closed

const MAX_SCROLL_STEP := 64.0

var _font: Font
var _entries: Array[Dictionary] = []
var _root: Control
var _panel: PanelContainer
var _count_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _close_button: Button
var _is_open := false
var _can_open_cb: Callable


func setup(serif_font: Font, can_open_cb: Callable = Callable()) -> void:
	layer = 48
	_font = serif_font
	_can_open_cb = can_open_cb
	_build_ui()


func _build_ui() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "DialogueHistoryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.07, 0.06, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(_on_shade_input)
	_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "HistoryScroll"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.068, 0.132, 0.118, 0.96)
	style.border_color = Color(0.84, 0.75, 0.54, 0.68)
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0.02, 0.04, 0.035, 0.54)
	style.shadow_size = 20
	style.shadow_offset = Vector2(0, 7)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_panel.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	col.add_child(header)

	var title := Label.new()
	title.name = "HistoryTitle"
	title.text = "台词回顾"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.920, 0.855, 0.710, 1.0))
	header.add_child(title)

	_count_label = Label.new()
	_count_label.name = "HistoryCount"
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count_label.add_theme_font_override("font", _font)
	_count_label.add_theme_font_size_override("font_size", 13)
	_count_label.add_theme_color_override("font_color", Color(0.843, 0.773, 0.620, 0.72))
	header.add_child(_count_label)

	_close_button = Button.new()
	_close_button.name = "HistoryClose"
	_close_button.text = "收起 [H]"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_override("font", _font)
	_close_button.add_theme_font_size_override("font_size", 13)
	_close_button.add_theme_color_override("font_color", Color(0.937, 0.886, 0.761, 0.95))
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.095, 0.185, 0.162, 0.92)
	btn_normal.border_color = Color(0.81, 0.72, 0.50, 0.60)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(4)
	btn_normal.content_margin_left = 10
	btn_normal.content_margin_right = 10
	btn_normal.content_margin_top = 4
	btn_normal.content_margin_bottom = 4
	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.155, 0.275, 0.235, 0.98)
	btn_hover.border_color = Color(0.92, 0.82, 0.58, 0.95)
	_close_button.add_theme_stylebox_override("normal", btn_normal)
	_close_button.add_theme_stylebox_override("hover", btn_hover)
	_close_button.add_theme_stylebox_override("pressed", btn_hover)
	_close_button.pressed.connect(close_panel)
	header.add_child(_close_button)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.843, 0.773, 0.620, 0.32)
	col.add_child(rule)

	_scroll = ScrollContainer.new()
	_scroll.name = "HistoryEntries"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vbar := _scroll.get_v_scroll_bar()
	if vbar != null:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.055, 0.095, 0.085, 0.55)
		track.set_corner_radius_all(3)
		track.content_margin_left = 3
		track.content_margin_right = 3
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color(0.81, 0.72, 0.50, 0.45)
		grabber.set_corner_radius_all(3)
		var grabber_hi := StyleBoxFlat.new()
		grabber_hi.bg_color = Color(0.88, 0.79, 0.56, 0.72)
		grabber_hi.set_corner_radius_all(3)
		vbar.add_theme_stylebox_override("scroll", track)
		vbar.add_theme_stylebox_override("grabber", grabber)
		vbar.add_theme_stylebox_override("grabber_highlight", grabber_hi)
		vbar.add_theme_stylebox_override("grabber_pressed", grabber_hi)
	col.add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 2)
	_scroll.add_child(pad)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	pad.add_child(_list)


func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries.duplicate(true)
	if _is_open:
		_rebuild_entries()


func is_open() -> bool:
	return _is_open


func open_panel() -> void:
	if _entries.is_empty():
		return
	if _root == null:
		_build_ui()
	_fit_panel()
	_rebuild_entries()
	_is_open = true
	_root.visible = true
	_scroll_to_bottom.call_deferred()
	opened.emit()


func close_panel() -> void:
	if not _is_open:
		return
	_is_open = false
	if _root != null:
		_root.visible = false
	closed.emit()


func toggle_panel() -> void:
	if _is_open:
		close_panel()
	else:
		open_panel()


func panel_rect() -> Rect2:
	return _panel.get_global_rect() if _panel != null else Rect2()


func _fit_panel() -> void:
	if _panel == null:
		return
	var vp := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 800)
	var w := clampf(vp.x - 84.0, 320.0, 720.0)
	var h := clampf(vp.y - 104.0, 260.0, 480.0)
	_panel.custom_minimum_size = Vector2(w, h)


func _rebuild_entries() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		child.queue_free()
	var line_count := 0
	for entry: Dictionary in _entries:
		if not bool(entry.get("is_choice", false)):
			line_count += 1
	_count_label.text = "共 %d 句 · 滚轮或上下键翻阅 · Esc / H 收起" % line_count

	for idx in _entries.size():
		var entry: Dictionary = _entries[idx]
		var is_choice := bool(entry.get("is_choice", false))
		var row := VBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 3)
		_list.add_child(row)

		var speaker := String(entry.get("speaker", "")).strip_edges()
		if is_choice:
			var choice_lbl := Label.new()
			choice_lbl.text = "◈  %s" % String(entry.get("text", ""))
			choice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			choice_lbl.add_theme_font_override("font", _font)
			choice_lbl.add_theme_font_size_override("font_size", 14)
			choice_lbl.add_theme_color_override("font_color", Color(0.875, 0.560, 0.440, 0.96))
			row.add_child(choice_lbl)
		else:
			if not speaker.is_empty():
				var spk := Label.new()
				spk.text = speaker
				spk.add_theme_font_override("font", _font)
				spk.add_theme_font_size_override("font_size", 13)
				spk.add_theme_color_override("font_color", Color(0.865, 0.790, 0.625, 0.95))
				row.add_child(spk)
			var body := Label.new()
			body.text = String(entry.get("text", ""))
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_override("font", _font)
			body.add_theme_font_size_override("font_size", 15)
			body.add_theme_constant_override("line_spacing", 4)
			body.add_theme_color_override("font_color", Color(0.953, 0.937, 0.902, 0.94))
			row.add_child(body)

		if idx < _entries.size() - 1:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(0, 1)
			sep.color = Color(0.843, 0.773, 0.620, 0.14)
			_list.add_child(sep)


func _scroll_to_bottom() -> void:
	if not is_instance_valid(_scroll):
		return
	var bar := _scroll.get_v_scroll_bar()
	if bar != null:
		_scroll.scroll_vertical = int(bar.max_value)


func _on_shade_input(event: InputEvent) -> void:
	if not _is_open:
		return
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		clicked = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		clicked = (event as InputEventScreenTouch).pressed
	if clicked:
		get_viewport().set_input_as_handled()
		close_panel()


func _has_blocking_settings() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("field_quick_settings"):
		if node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not _is_open or _has_blocking_settings() or not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed:
		return
	if key_ev.echo:
		if key_ev.keycode in [KEY_UP, KEY_W]:
			_scroll.scroll_vertical = maxi(0, _scroll.scroll_vertical - int(MAX_SCROLL_STEP))
			get_viewport().set_input_as_handled()
		elif key_ev.keycode in [KEY_DOWN, KEY_S]:
			_scroll.scroll_vertical += int(MAX_SCROLL_STEP)
			get_viewport().set_input_as_handled()
		return
	if key_ev.keycode == KEY_H or key_ev.is_action_pressed("ui_cancel") or key_ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close_panel()
	elif key_ev.keycode in [KEY_UP, KEY_W]:
		get_viewport().set_input_as_handled()
		_scroll.scroll_vertical = maxi(0, _scroll.scroll_vertical - int(MAX_SCROLL_STEP))
	elif key_ev.keycode in [KEY_DOWN, KEY_S]:
		get_viewport().set_input_as_handled()
		_scroll.scroll_vertical += int(MAX_SCROLL_STEP)
	elif key_ev.keycode in [KEY_F, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _is_open or _entries.is_empty() or not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo or key_ev.ctrl_pressed or key_ev.meta_pressed or key_ev.alt_pressed:
		return
	if key_ev.keycode != KEY_H:
		return
	if _can_open_cb.is_valid() and not bool(_can_open_cb.call()):
		return
	var focus_owner := get_viewport().gui_get_focus_owner() if get_viewport() else null
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	get_viewport().set_input_as_handled()
	open_panel()
