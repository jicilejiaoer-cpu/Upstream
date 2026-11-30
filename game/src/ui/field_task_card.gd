extends Control
## Generic dark Xuan-jade Oriental scroll overlay opened from any panoramic map task pin.

const TRAVEL_COPY := preload("res://data/field_arrival.json")

signal enter_requested(task_id: String)
signal dismissed(task_id: String)

const FONT_MED := preload("res://assets/fonts/lxgw_wenkai_medium.ttf")
const FONT_REG := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")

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


func _make_hairline(alpha: float) -> ColorRect:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.847, 0.729, 0.494, alpha)
	return line


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.018, 0.036, 0.035, 0.72)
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
	_card.custom_minimum_size = Vector2(580, 0)
	var scroll_style := StyleBoxFlat.new()
	scroll_style.bg_color = Color(0.047, 0.078, 0.075, 0.94)
	scroll_style.border_color = Color(0.847, 0.729, 0.494, 0.82)
	scroll_style.border_width_top = 1
	scroll_style.border_width_bottom = 1
	scroll_style.border_width_left = 0
	scroll_style.border_width_right = 0
	scroll_style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	scroll_style.shadow_size = 34
	scroll_style.shadow_offset = Vector2(0, 10)
	scroll_style.content_margin_left = 32
	scroll_style.content_margin_right = 32
	scroll_style.content_margin_top = 6
	scroll_style.content_margin_bottom = 6
	_card.add_theme_stylebox_override("panel", scroll_style)
	center.add_child(_card)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 16)
	_card.add_child(outer_vbox)

	# Upper inner 1px matte-gold filament (completes top double-hairline)
	outer_vbox.add_child(_make_hairline(0.32))

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 14)
	outer_vbox.add_child(root_box)

	# Header: square hairline-framed portrait + antique stamp + title + status + meta
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root_box.add_child(header)

	var avatar_wrap := Control.new()
	avatar_wrap.custom_minimum_size = Vector2(86, 86)
	header.add_child(avatar_wrap)

	var portrait_frame := PanelContainer.new()
	portrait_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pf_style := StyleBoxFlat.new()
	pf_style.bg_color = Color(0.08, 0.13, 0.12, 0.80)
	pf_style.border_color = Color(0.847, 0.729, 0.494, 0.55)
	pf_style.set_border_width_all(1)
	pf_style.content_margin_left = 2
	pf_style.content_margin_right = 2
	pf_style.content_margin_top = 2
	pf_style.content_margin_bottom = 2
	portrait_frame.add_theme_stylebox_override("panel", pf_style)
	avatar_wrap.add_child(portrait_frame)

	_avatar = TextureRect.new()
	_avatar.name = "Portrait"
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_frame.add_child(_avatar)

	_badge_box = PanelContainer.new()
	_badge_box.position = Vector2(64, -4)
	_badge_box.custom_minimum_size = Vector2(24, 24)
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.66, 0.18, 0.14, 0.96)
	badge_style.border_color = Color(0.90, 0.78, 0.54, 0.88)
	badge_style.set_border_width_all(1)
	badge_style.content_margin_left = 4
	badge_style.content_margin_right = 4
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	_badge_box.add_theme_stylebox_override("panel", badge_style)
	avatar_wrap.add_child(_badge_box)

	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_override("font", FONT_MED)
	_badge_label.add_theme_font_size_override("font_size", 14)
	_badge_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	_badge_box.add_child(_badge_label)

	var head_info := VBoxContainer.new()
	head_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_info.alignment = BoxContainer.ALIGNMENT_CENTER
	head_info.add_theme_constant_override("separation", 6)
	header.add_child(head_info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	head_info.add_child(top_row)

	_title_label = Label.new()
	_title_label.name = "TaskTitle"
	_title_label.add_theme_font_override("font", FONT_MED)
	_title_label.add_theme_font_size_override("font_size", 25)
	_title_label.add_theme_color_override("font_color", Color(0.961, 0.941, 0.894, 1.0))
	top_row.add_child(_title_label)
	_title_label.owner = self
	_title_label.unique_name_in_owner = true

	_status_box = PanelContainer.new()
	_status_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st_style := StyleBoxFlat.new()
	st_style.bg_color = Color(0.10, 0.16, 0.15, 0.72)
	st_style.border_color = Color(0.847, 0.729, 0.494, 0.68)
	st_style.border_width_bottom = 1
	st_style.border_width_left = 2
	st_style.content_margin_left = 9
	st_style.content_margin_right = 9
	st_style.content_margin_top = 2
	st_style.content_margin_bottom = 2
	_status_box.add_theme_stylebox_override("panel", st_style)
	top_row.add_child(_status_box)

	_status_label = Label.new()
	_status_label.name = "TaskStatus"
	_status_label.add_theme_font_override("font", FONT_REG)
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.88, 0.76, 0.52, 1.0))
	_status_box.add_child(_status_label)
	_status_label.owner = self
	_status_label.unique_name_in_owner = true

	_meta_label = Label.new()
	_meta_label.name = "TaskMeta"
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_label.add_theme_font_override("font", FONT_REG)
	_meta_label.add_theme_font_size_override("font_size", 14)
	_meta_label.add_theme_color_override("font_color", Color(0.847, 0.729, 0.494, 0.86))
	head_info.add_child(_meta_label)

	root_box.add_child(_make_hairline(0.22))

	# Task detail summary
	var detail_heading := Label.new()
	detail_heading.text = "· 卷 宗 纪 要"
	detail_heading.add_theme_font_override("font", FONT_MED)
	detail_heading.add_theme_font_size_override("font_size", 14)
	detail_heading.add_theme_color_override("font_color", Color(0.847, 0.729, 0.494, 0.92))
	root_box.add_child(detail_heading)

	_summary_label = Label.new()
	_summary_label.name = "TaskSummary"
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.add_theme_font_override("font", FONT_REG)
	_summary_label.add_theme_font_size_override("font_size", 16)
	_summary_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85, 0.96))
	root_box.add_child(_summary_label)
	_summary_label.owner = self
	_summary_label.unique_name_in_owner = true

	# Optional note callout (refusal memory or prerequisite advice)
	_note_box = PanelContainer.new()
	_note_box.visible = false
	var note_style := StyleBoxFlat.new()
	note_style.bg_color = Color(0.20, 0.08, 0.07, 0.66)
	note_style.border_color = Color(0.86, 0.44, 0.34, 0.88)
	note_style.border_width_left = 2
	note_style.border_width_bottom = 1
	note_style.content_margin_left = 14
	note_style.content_margin_right = 14
	note_style.content_margin_top = 8
	note_style.content_margin_bottom = 8
	_note_box.add_theme_stylebox_override("panel", note_style)
	root_box.add_child(_note_box)

	_note_label = Label.new()
	_note_label.name = "TaskNote"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.add_theme_font_override("font", FONT_REG)
	_note_label.add_theme_font_size_override("font_size", 14)
	_note_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.72, 0.98))
	_note_box.add_child(_note_label)
	_note_label.owner = self
	_note_label.unique_name_in_owner = true

	# Task objectives list
	var obj_heading := Label.new()
	obj_heading.text = "· 寻 访 之 要"
	obj_heading.add_theme_font_override("font", FONT_MED)
	obj_heading.add_theme_font_size_override("font_size", 14)
	obj_heading.add_theme_color_override("font_color", Color(0.847, 0.729, 0.494, 0.92))
	root_box.add_child(obj_heading)

	_objectives_box = VBoxContainer.new()
	_objectives_box.name = "TaskObjectives"
	_objectives_box.add_theme_constant_override("separation", 8)
	root_box.add_child(_objectives_box)
	_objectives_box.owner = self
	_objectives_box.unique_name_in_owner = true

	root_box.add_child(_make_hairline(0.22))

	# Action buttons: frameless ink return + matte-gold blade long-tag enter button
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 18)
	root_box.add_child(actions)

	var back_normal := StyleBoxFlat.new()
	back_normal.draw_center = false
	back_normal.border_width_bottom = 1
	back_normal.border_color = Color(0.847, 0.729, 0.494, 0.25)
	back_normal.content_margin_left = 14
	back_normal.content_margin_right = 14
	back_normal.content_margin_top = 8
	back_normal.content_margin_bottom = 8

	var back_hover := StyleBoxFlat.new()
	back_hover.bg_color = Color(0.08, 0.14, 0.13, 0.56)
	back_hover.border_width_bottom = 1
	back_hover.border_color = Color(0.88, 0.76, 0.52, 0.85)
	back_hover.content_margin_left = 14
	back_hover.content_margin_right = 14
	back_hover.content_margin_top = 8
	back_hover.content_margin_bottom = 8

	_back_button = Button.new()
	_back_button.name = "BackMap"
	_back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_button.text = "返回村图"
	_back_button.add_theme_font_override("font", FONT_REG)
	_back_button.add_theme_font_size_override("font_size", 15)
	_back_button.add_theme_color_override("font_color", Color(0.80, 0.82, 0.78, 0.88))
	_back_button.add_theme_color_override("font_hover_color", Color(0.96, 0.92, 0.82, 1.0))
	_back_button.add_theme_color_override("font_pressed_color", Color(0.92, 0.84, 0.64, 1.0))
	_back_button.add_theme_stylebox_override("normal", back_normal)
	_back_button.add_theme_stylebox_override("hover", back_hover)
	_back_button.add_theme_stylebox_override("pressed", back_hover)
	_back_button.add_theme_stylebox_override("focus", back_hover)
	_back_button.pressed.connect(close_card.bind(true))
	actions.add_child(_back_button)
	_back_button.owner = self
	_back_button.unique_name_in_owner = true

	var enter_normal := StyleBoxFlat.new()
	enter_normal.bg_color = Color(0.11, 0.21, 0.19, 0.90)
	enter_normal.border_width_left = 3
	enter_normal.border_width_top = 1
	enter_normal.border_width_bottom = 1
	enter_normal.border_width_right = 1
	enter_normal.border_color = Color(0.847, 0.729, 0.494, 0.90)
	enter_normal.content_margin_left = 26
	enter_normal.content_margin_right = 26
	enter_normal.content_margin_top = 9
	enter_normal.content_margin_bottom = 9

	var enter_hover := StyleBoxFlat.new()
	enter_hover.bg_color = Color(0.16, 0.29, 0.26, 0.98)
	enter_hover.border_width_left = 4
	enter_hover.border_width_top = 1
	enter_hover.border_width_bottom = 1
	enter_hover.border_width_right = 1
	enter_hover.border_color = Color(0.96, 0.86, 0.60, 1.0)
	enter_hover.content_margin_left = 26
	enter_hover.content_margin_right = 26
	enter_hover.content_margin_top = 9
	enter_hover.content_margin_bottom = 9

	_enter_button = Button.new()
	_enter_button.name = "EnterTask"
	_enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_enter_button.text = "◆  前往现场  →"
	_enter_button.add_theme_font_override("font", FONT_MED)
	_enter_button.add_theme_font_size_override("font_size", 16)
	_enter_button.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_enter_button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))
	_enter_button.add_theme_color_override("font_pressed_color", Color(0.96, 0.88, 0.68, 1.0))
	_enter_button.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.84, 1.0))
	_enter_button.add_theme_stylebox_override("normal", enter_normal)
	_enter_button.add_theme_stylebox_override("hover", enter_hover)
	_enter_button.add_theme_stylebox_override("pressed", enter_hover)
	_enter_button.add_theme_stylebox_override("focus", enter_hover)
	_enter_button.pressed.connect(_confirm_enter)
	actions.add_child(_enter_button)
	_enter_button.owner = self
	_enter_button.unique_name_in_owner = true

	# Lower inner 1px matte-gold filament (completes bottom double-hairline)
	outer_vbox.add_child(_make_hairline(0.32))


func open_pin(pin: Dictionary) -> void:
	if pin.is_empty():
		return
	_task_id = String(pin.get("id", ""))
	var width := clampf(get_viewport_rect().size.x - 48.0, 340.0, 620.0)
	_card.custom_minimum_size = Vector2(width, 0.0)

	var avatar_path := String(pin.get("avatar", ""))
	_avatar.texture = load(avatar_path) as Texture2D if not avatar_path.is_empty() and ResourceLoader.exists(avatar_path) else null

	var badge := String(pin.get("badge", "!"))
	_badge_label.text = badge
	var b_style := (_badge_box.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	b_style.bg_color = Color(0.18, 0.42, 0.30, 0.95) if badge == "✓" else (Color(0.56, 0.38, 0.14, 0.95) if badge == "…" else Color(0.66, 0.18, 0.14, 0.96))
	_badge_box.add_theme_stylebox_override("panel", b_style)

	_title_label.text = String(pin.get("title", ""))
	var status := String(pin.get("status", "new"))
	var status_map := {
		"new": ["待走访", Color(0.92, 0.56, 0.46)],
		"refused": ["曾遭婉拒", Color(0.94, 0.48, 0.40)],
		"waiting": ["待前序办妥", Color(0.88, 0.74, 0.46)],
		"active": ["可继续推进", Color(0.90, 0.78, 0.52)],
		"done": ["已办妥 · 回访", Color(0.62, 0.86, 0.74)],
	}
	var st_pair: Array = status_map.get(status, ["进行中", Color(0.847, 0.729, 0.494)])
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
	_meta_label.text = "  ·  ".join(meta_parts)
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
		row.text = ("%s   %s" % ["◆" if done else "◇", String(obj.get("text", ""))])
		row.add_theme_font_override("font", FONT_REG)
		row.add_theme_font_size_override("font_size", 15)
		row.add_theme_color_override("font_color", Color(0.62, 0.86, 0.74, 0.96) if done else Color(0.93, 0.91, 0.86, 0.95))
		_objectives_box.add_child(row)

	_back_button.disabled = false
	_enter_button.disabled = false
	_enter_button.text = String(pin.get("action_label", "前往现场"))
	show()
	if not EntryPreferences.reduced_motion:
		modulate.a = 0.0
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(self, "modulate:a", 1.0, 0.18)
	else:
		modulate.a = 1.0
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
