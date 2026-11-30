extends Control
## Generic quest detail and objectives sheet opened from any panoramic map task pin.

const TRAVEL_COPY := preload("res://data/field_arrival.json")

signal enter_requested(task_id: String)
signal dismissed(task_id: String)

var _task_id := ""
var _card: PanelContainer
var _avatar: TextureRect
var _badge_label: Label
var _badge_box: PanelContainer
var _status_label: Label
var _status_box: PanelContainer
var _title_label: Label
var _meta_label: Label
var _summary_label: Label
var _note_box: PanelContainer
var _note_label: Label
var _objectives_box: VBoxContainer
var _back_button: Button
var _enter_button: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.07, 0.06, 0.56)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "Sheet"
	_card.custom_minimum_size = Vector2(560, 0)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f5edd9")
	paper.border_color = Color("6d553c")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(6)
	paper.shadow_color = Color(0.08, 0.07, 0.05, 0.40)
	paper.shadow_size = 18
	paper.shadow_offset = Vector2(0, 6)
	paper.content_margin_left = 26
	paper.content_margin_right = 26
	paper.content_margin_top = 22
	paper.content_margin_bottom = 22
	_card.add_theme_stylebox_override("panel", paper)
	center.add_child(_card)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 14)
	_card.add_child(root_box)

	# Header: 2D ink-wash avatar + status stamp + title + NPC/location.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root_box.add_child(header)

	var avatar_wrap := Control.new()
	avatar_wrap.custom_minimum_size = Vector2(88, 88)
	header.add_child(avatar_wrap)

	_avatar = TextureRect.new()
	_avatar.name = "Portrait"
	_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_wrap.add_child(_avatar)

	_badge_box = PanelContainer.new()
	_badge_box.position = Vector2(62, 0)
	_badge_box.custom_minimum_size = Vector2(26, 26)
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color("c12d20")
	badge_style.border_color = Color("f7eed9")
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(13)
	badge_style.content_margin_left = 4
	badge_style.content_margin_right = 4
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	_badge_box.add_theme_stylebox_override("panel", badge_style)
	avatar_wrap.add_child(_badge_box)

	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_size_override("font_size", 15)
	_badge_label.add_theme_color_override("font_color", Color("fdf6e5"))
	_badge_box.add_child(_badge_label)

	var head_info := VBoxContainer.new()
	head_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_info.add_theme_constant_override("separation", 4)
	header.add_child(head_info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	head_info.add_child(top_row)

	_title_label = Label.new()
	_title_label.name = "TaskTitle"
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", Color("242018"))
	top_row.add_child(_title_label)
	_title_label.owner = self
	_title_label.unique_name_in_owner = true

	_status_box = PanelContainer.new()
	_status_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st_style := StyleBoxFlat.new()
	st_style.bg_color = Color("e8d9bd")
	st_style.border_color = Color("9c442f")
	st_style.set_border_width_all(1)
	st_style.set_corner_radius_all(3)
	st_style.content_margin_left = 8
	st_style.content_margin_right = 8
	st_style.content_margin_top = 2
	st_style.content_margin_bottom = 2
	_status_box.add_theme_stylebox_override("panel", st_style)
	top_row.add_child(_status_box)

	_status_label = Label.new()
	_status_label.name = "TaskStatus"
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("963222"))
	_status_box.add_child(_status_label)
	_status_label.owner = self
	_status_label.unique_name_in_owner = true

	_meta_label = Label.new()
	_meta_label.name = "TaskMeta"
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_label.add_theme_font_size_override("font_size", 14)
	_meta_label.add_theme_color_override("font_color", Color("5f4b37"))
	head_info.add_child(_meta_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color("7b644a66")
	root_box.add_child(divider)

	# Task detail summary.
	var detail_heading := Label.new()
	detail_heading.text = "任务详情"
	detail_heading.add_theme_font_size_override("font_size", 15)
	detail_heading.add_theme_color_override("font_color", Color("7a3c29"))
	root_box.add_child(detail_heading)

	_summary_label = Label.new()
	_summary_label.name = "TaskSummary"
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.add_theme_font_size_override("font_size", 16)
	_summary_label.add_theme_color_override("font_color", Color("2b261d"))
	root_box.add_child(_summary_label)
	_summary_label.owner = self
	_summary_label.unique_name_in_owner = true

	# Optional note callout (refusal memory or prerequisite advice).
	_note_box = PanelContainer.new()
	_note_box.visible = false
	var note_style := StyleBoxFlat.new()
	note_style.bg_color = Color("eadbc0")
	note_style.border_color = Color("a64e32")
	note_style.border_width_left = 3
	note_style.border_width_top = 1
	note_style.border_width_right = 1
	note_style.border_width_bottom = 1
	note_style.content_margin_left = 12
	note_style.content_margin_right = 12
	note_style.content_margin_top = 8
	note_style.content_margin_bottom = 8
	_note_box.add_theme_stylebox_override("panel", note_style)
	root_box.add_child(_note_box)

	_note_label = Label.new()
	_note_label.name = "TaskNote"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.add_theme_font_size_override("font_size", 14)
	_note_label.add_theme_color_override("font_color", Color("742f1e"))
	_note_box.add_child(_note_label)
	_note_label.owner = self
	_note_label.unique_name_in_owner = true

	# Task objectives list.
	var obj_heading := Label.new()
	obj_heading.text = "任务目标"
	obj_heading.add_theme_font_size_override("font_size", 15)
	obj_heading.add_theme_color_override("font_color", Color("7a3c29"))
	root_box.add_child(obj_heading)

	_objectives_box = VBoxContainer.new()
	_objectives_box.name = "TaskObjectives"
	_objectives_box.add_theme_constant_override("separation", 6)
	root_box.add_child(_objectives_box)
	_objectives_box.owner = self
	_objectives_box.unique_name_in_owner = true

	var divider2 := ColorRect.new()
	divider2.custom_minimum_size = Vector2(0, 1)
	divider2.color = Color("7b644a4d")
	root_box.add_child(divider2)

	# Action buttons.
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	root_box.add_child(actions)

	_back_button = Button.new()
	_back_button.name = "BackMap"
	_back_button.text = "返回村图"
	_back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_button.add_theme_font_size_override("font_size", 15)
	_back_button.add_theme_color_override("font_color", Color("2b261d"))
	_back_button.add_theme_color_override("font_hover_color", Color("8f2e1e"))
	_back_button.add_theme_color_override("font_pressed_color", Color("8f2e1e"))
	var back_normal := StyleBoxFlat.new()
	back_normal.bg_color = Color("e8ddc0")
	back_normal.border_color = Color("8c7456")
	back_normal.set_border_width_all(1)
	back_normal.set_corner_radius_all(4)
	back_normal.content_margin_left = 16
	back_normal.content_margin_right = 16
	back_normal.content_margin_top = 8
	back_normal.content_margin_bottom = 8
	var back_hover := back_normal.duplicate() as StyleBoxFlat
	back_hover.bg_color = Color("dfd1ad")
	back_hover.border_color = Color("9c442f")
	_back_button.add_theme_stylebox_override("normal", back_normal)
	_back_button.add_theme_stylebox_override("hover", back_hover)
	_back_button.add_theme_stylebox_override("pressed", back_hover)
	_back_button.pressed.connect(close_card.bind(true))
	actions.add_child(_back_button)
	_back_button.owner = self
	_back_button.unique_name_in_owner = true

	_enter_button = Button.new()
	_enter_button.name = "EnterTask"
	_enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_enter_button.theme_type_variation = &"MapAction"
	_enter_button.add_theme_font_size_override("font_size", 15)
	_enter_button.text = "前往现场"
	_enter_button.pressed.connect(_confirm_enter)
	actions.add_child(_enter_button)
	_enter_button.owner = self
	_enter_button.unique_name_in_owner = true


func open_pin(pin: Dictionary) -> void:
	if pin.is_empty():
		return
	_task_id = String(pin.get("id", ""))
	var width := clampf(get_viewport_rect().size.x - 48.0, 320.0, 600.0)
	_card.custom_minimum_size = Vector2(width, 0.0)

	var avatar_path := String(pin.get("avatar", ""))
	_avatar.texture = load(avatar_path) as Texture2D if not avatar_path.is_empty() and ResourceLoader.exists(avatar_path) else null

	var badge := String(pin.get("badge", "!"))
	_badge_label.text = badge
	var b_style := (_badge_box.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	b_style.bg_color = Color("366a49") if badge == "✓" else (Color("9f6a29") if badge == "…" else Color("c12d20"))
	_badge_box.add_theme_stylebox_override("panel", b_style)

	_title_label.text = String(pin.get("title", ""))
	var status := String(pin.get("status", "new"))
	var status_map := {
		"new": ["待走访", Color("963222")],
		"refused": ["曾遭婉拒", Color("a62c1e")],
		"waiting": ["待前序办妥", Color("8b5a1e")],
		"active": ["可继续推进", Color("963222")],
		"done": ["已办妥 · 回访", Color("2d6240")],
	}
	var st_pair: Array = status_map.get(status, ["进行中", Color("5f4b37")])
	_status_label.text = String(st_pair[0])
	_status_label.add_theme_color_override("font_color", st_pair[1])
	var st_style := (_status_box.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	st_style.border_color = st_pair[1]
	_status_box.add_theme_stylebox_override("panel", st_style)

	var meta_parts := PackedStringArray()
	for key: String in ["subtitle", "who", "place"]:
		var txt := String(pin.get(key, ""))
		if not txt.is_empty():
			meta_parts.append(txt)
	_meta_label.text = " · ".join(meta_parts)
	_summary_label.text = String(pin.get("summary", ""))

	var note := String(pin.get("note", ""))
	_note_box.visible = not note.is_empty()
	_note_label.text = note

	for child in _objectives_box.get_children():
		child.queue_free()
	for raw_obj: Variant in pin.get("objectives", []):
		if not (raw_obj is Dictionary):
			continue
		var obj: Dictionary = raw_obj
		var done := bool(obj.get("done", false))
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = ("%s  %s" % ["✓" if done else "○", String(obj.get("text", ""))])
		row.add_theme_font_size_override("font_size", 15)
		row.add_theme_color_override("font_color", Color("3d684b") if done else Color("2b261d"))
		_objectives_box.add_child(row)

	_enter_button.text = String(pin.get("action_label", "前往现场"))
	show()
	_enter_button.grab_focus()


func start_entry() -> bool:
	if not visible or _enter_button.disabled:
		return false
	_enter_button.disabled = true
	_back_button.disabled = true
	return true


func show_entry_error() -> void:
	_note_label.text = TRAVEL_COPY.data.pack_error
	_note_box.show()
	_back_button.disabled = false
	_enter_button.disabled = false
	_enter_button.text = TRAVEL_COPY.data.retry
	_enter_button.grab_focus()


func close_card(emit_dismiss := true) -> void:
	if not visible or _enter_button.disabled:
		return
	var id := _task_id
	hide()
	if emit_dismiss:
		dismissed.emit(id)


func _confirm_enter() -> void:
	if _task_id.is_empty():
		return
	enter_requested.emit(_task_id)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		close_card(true)
	elif event is InputEventScreenTouch and event.pressed:
		get_viewport().set_input_as_handled()
		close_card(true)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_card(true)
