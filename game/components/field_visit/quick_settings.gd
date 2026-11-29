class_name FieldQuickSettings
extends CanvasLayer
## In-task Esc quick settings overlay and unified 5-layer Esc exit stack:
## 1. FieldQuickSettings (controls guide -> close settings)
## 2. FieldDialogueHistory (handled in FieldDialogueHistory._input)
## 3. FieldJournalDrawer (via FieldTopRightActions.is_journal_open)
## 4. FieldHoldSealDock active hold cancel / scene escape_handler focus exit
## 5. Clean idle roam -> open FieldQuickSettings

signal opened
signal closed

const CREDITS_PAGE := preload("res://components/field_visit/credits_page.tscn")
const SERIF_FONT := preload("res://components/field_visit/qingshan_serif.tres")

const CONTROLS_GUIDE := (
	"村中漫步　　　W A S D 或方向键（按住 Shift 快走）\n"
	+ "寻路前往　　　左键点击地面或热点签\n"
	+ "环顾缩放　　　拖动鼠标环顾 · 滚动滚轮拉近拉远\n"
	+ "走近互动　　　E 或左键点击现场目标\n"
	+ "对话推进　　　W / S 切换选项 · F 或左键确认\n"
	+ "台词回顾　　　H 随时翻阅本场历史台词\n"
	+ "落印签约　　　长按空格键或长按落印按钮\n"
	+ "退出返回　　　Esc 依次收起手记与特写，漫游时呼出设置"
)

var _owner_actions: Node
var _font: Font
var _root: Control
var _panel: PanelContainer
var _settings_page: VBoxContainer
var _guide_page: VBoxContainer
var _volume_slider: HSlider
var _volume_value: Label
var _subtitles_btn: Button
var _motion_btn: Button
var _credits_btn: Button
var _credits_page: Control
var _help_btn: Button
var _back_settings_btn: Button
var _leave_btn: Button
var _resume_btn: Button
var _is_open := false
var _showing_guide := false


func setup(owner_actions: Node) -> void:
	_owner_actions = owner_actions
	layer = 56
	add_to_group("field_quick_settings")
	_font = SERIF_FONT
	_build_ui()


func _make_focus_style() -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("963222")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(4)
	focus.expand_margin_left = 2.0
	focus.expand_margin_top = 2.0
	focus.expand_margin_right = 2.0
	focus.expand_margin_bottom = 2.0
	return focus


func _build_ui() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "QuickSettingsRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.07, 0.06, 0.64)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(_on_shade_input)
	_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "QuickSettingsSheet"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f5edd9")
	paper.border_color = Color("6d553c")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(6)
	paper.shadow_color = Color(0.08, 0.07, 0.05, 0.4)
	paper.shadow_size = 18
	paper.shadow_offset = Vector2(0, 6)
	paper.content_margin_left = 26
	paper.content_margin_right = 26
	paper.content_margin_top = 22
	paper.content_margin_bottom = 22
	_panel.add_theme_stylebox_override("panel", paper)
	center.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	col.add_child(header)

	var title := Label.new()
	title.name = "SettingsTitle"
	title.text = "走访设置"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("242018"))
	header.add_child(title)

	var hint := Label.new()
	hint.text = "声画偏好与操作说明 · Esc 收起"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", _font)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("6f5b44"))
	header.add_child(hint)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color("7b644a66")
	col.add_child(rule)

	# --- Page 1: Audio & visual preferences ---
	_settings_page = VBoxContainer.new()
	_settings_page.name = "PreferencesPage"
	_settings_page.add_theme_constant_override("separation", 12)
	col.add_child(_settings_page)

	var vol_row := HBoxContainer.new()
	_settings_page.add_child(vol_row)
	var vol_lbl := _make_label("总音量", 16, Color("2b261d"))
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(vol_lbl)
	_volume_value = _make_label("100%", 15, Color("8f2e1e"))
	_volume_value.name = "VolumeLevel"
	vol_row.add_child(_volume_value)

	_volume_slider = HSlider.new()
	_volume_slider.name = "VolumeSlider"
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 1.0
	_volume_slider.custom_minimum_size = Vector2(0, 26)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("cfc6ad")
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	track.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("28473b")
	fill.content_margin_top = 3.0
	fill.content_margin_bottom = 3.0
	fill.set_corner_radius_all(2)
	_volume_slider.add_theme_stylebox_override("slider", track)
	_volume_slider.add_theme_stylebox_override("grabber_area", fill)
	_volume_slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_settings_page.add_child(_volume_slider)

	var sub_row := HBoxContainer.new()
	_settings_page.add_child(sub_row)
	var sub_lbl := _make_label("故事字幕", 16, Color("2b261d"))
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_row.add_child(sub_lbl)
	_subtitles_btn = _make_toggle_button("SubtitlesToggle")
	_subtitles_btn.pressed.connect(_on_toggle_subtitles)
	sub_row.add_child(_subtitles_btn)

	var mot_row := HBoxContainer.new()
	_settings_page.add_child(mot_row)
	var mot_lbl := _make_label("减弱镜头运动", 16, Color("2b261d"))
	mot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot_row.add_child(mot_lbl)
	_motion_btn = _make_toggle_button("MotionToggle")
	_motion_btn.pressed.connect(_on_toggle_motion)
	mot_row.add_child(_motion_btn)

	var help_row := HBoxContainer.new()
	_settings_page.add_child(help_row)
	_help_btn = _make_toggle_button("ControlsButton")
	_help_btn.text = "查看操作键位   ›"
	_help_btn.pressed.connect(func() -> void: _set_guide_visible(true))
	help_row.add_child(_help_btn)
	_credits_btn = _make_toggle_button("CreditsButton")
	_credits_btn.text = "制作与许可"
	_credits_btn.pressed.connect(func() -> void:
		_panel.hide()
		_credits_page.open()
	)
	help_row.add_child(_credits_btn)
	_credits_page = CREDITS_PAGE.instantiate()
	_root.add_child(_credits_page)
	_credits_page.back_requested.connect(func() -> void:
		_panel.show()
		_credits_btn.grab_focus()
	)

	# --- Page 2: Keybindings guide ---
	_guide_page = VBoxContainer.new()
	_guide_page.name = "ControlsPage"
	_guide_page.visible = false
	_guide_page.add_theme_constant_override("separation", 12)
	col.add_child(_guide_page)

	var guide_title := _make_label("走访操作说明", 15, Color("8f2e1e"))
	_guide_page.add_child(guide_title)

	var guide_body := _make_label(CONTROLS_GUIDE, 14, Color("2b261d"))
	guide_body.name = "ControlsGuideText"
	guide_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_body.add_theme_constant_override("line_spacing", 7)
	_guide_page.add_child(guide_body)

	_back_settings_btn = _make_toggle_button("BackPreferences")
	_back_settings_btn.text = "‹   返回声画设置"
	_back_settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back_settings_btn.pressed.connect(func() -> void: _set_guide_visible(false))
	_guide_page.add_child(_back_settings_btn)

	var rule2 := ColorRect.new()
	rule2.custom_minimum_size = Vector2(0, 1)
	rule2.color = Color("7b644a4d")
	col.add_child(rule2)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	col.add_child(footer)

	_leave_btn = _make_toggle_button("LeaveToMap")
	_leave_btn.text = "回到村图"
	_leave_btn.add_theme_color_override("font_color", Color("8f2e1e"))
	_leave_btn.add_theme_color_override("font_hover_color", Color("a8321e"))
	_leave_btn.add_theme_color_override("font_focus_color", Color("8f2e1e"))
	_leave_btn.pressed.connect(_on_leave_pressed)
	footer.add_child(_leave_btn)

	_resume_btn = _make_toggle_button("ResumeTask")
	_resume_btn.text = "继续走访"
	var primary := StyleBoxFlat.new()
	primary.bg_color = Color(0.082, 0.165, 0.145, 0.98)
	primary.border_color = Color(0.81, 0.72, 0.5, 0.72)
	primary.set_border_width_all(1)
	primary.set_corner_radius_all(4)
	primary.content_margin_left = 18
	primary.content_margin_right = 18
	primary.content_margin_top = 7
	primary.content_margin_bottom = 7
	var primary_hover := primary.duplicate() as StyleBoxFlat
	primary_hover.bg_color = Color(0.135, 0.245, 0.21, 1.0)
	primary_hover.border_color = Color(0.91, 0.81, 0.56, 0.98)
	_resume_btn.add_theme_stylebox_override("normal", primary)
	_resume_btn.add_theme_stylebox_override("hover", primary_hover)
	_resume_btn.add_theme_stylebox_override("pressed", primary_hover)
	_resume_btn.add_theme_stylebox_override("focus", _make_focus_style())
	_resume_btn.add_theme_color_override("font_color", Color("f8f1de"))
	_resume_btn.add_theme_color_override("font_hover_color", Color("fffbe8"))
	_resume_btn.add_theme_color_override("font_focus_color", Color("fffbe8"))
	_resume_btn.pressed.connect(close_panel)
	footer.add_child(_resume_btn)


func _make_label(text: String, px: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_toggle_button(btn_name: String) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color("2b261d"))
	btn.add_theme_color_override("font_hover_color", Color("8f2e1e"))
	btn.add_theme_color_override("font_pressed_color", Color("8f2e1e"))
	btn.add_theme_color_override("font_focus_color", Color("2b261d"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("e8ddc0")
	normal.border_color = Color("8c7456")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("dfd1ad")
	hover.border_color = Color("9c442f")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", _make_focus_style())
	return btn


func is_open() -> bool:
	return _is_open


func open_panel() -> void:
	if _root == null:
		_build_ui()
	var vp := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 800)
	_panel.custom_minimum_size = Vector2(clampf(vp.x - 64.0, 320.0, 510.0), 0.0)
	_credits_page.hide()
	_panel.show()
	_set_guide_visible(false)
	_refresh_preferences()
	var link := get_node_or_null("/root/TaskLink")
	_leave_btn.visible = link != null and link.has_method("active") and not String(link.call("active")).is_empty()
	_is_open = true
	_root.visible = true
	_resume_btn.grab_focus()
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


func _set_guide_visible(show_guide: bool) -> void:
	_showing_guide = show_guide
	_settings_page.visible = not show_guide
	_guide_page.visible = show_guide
	if show_guide:
		_back_settings_btn.grab_focus()
	elif _is_open:
		_help_btn.grab_focus()


func _refresh_preferences() -> void:
	var prefs := get_node_or_null("/root/EntryPreferences")
	if prefs == null:
		return
	var pct := roundi(float(prefs.get("master_volume")) * 100.0)
	_volume_slider.set_value_no_signal(pct)
	_volume_value.text = "%d%%" % pct
	_subtitles_btn.text = "开启" if bool(prefs.get("subtitles_enabled")) else "关闭"
	_motion_btn.text = "开启" if bool(prefs.get("reduced_motion")) else "关闭"


func _on_volume_changed(val: float) -> void:
	var prefs := get_node_or_null("/root/EntryPreferences")
	if prefs != null and prefs.has_method("set_master_volume"):
		prefs.call("set_master_volume", val / 100.0)
	_volume_value.text = "%d%%" % roundi(val)


func _on_toggle_subtitles() -> void:
	var prefs := get_node_or_null("/root/EntryPreferences")
	if prefs != null and prefs.has_method("set_subtitles_enabled"):
		prefs.call("set_subtitles_enabled", not bool(prefs.get("subtitles_enabled")))
	_refresh_preferences()


func _on_toggle_motion() -> void:
	var prefs := get_node_or_null("/root/EntryPreferences")
	if prefs != null and prefs.has_method("set_reduced_motion"):
		prefs.call("set_reduced_motion", not bool(prefs.get("reduced_motion")))
	_refresh_preferences()


func _on_leave_pressed() -> void:
	close_panel()
	if _owner_actions != null and _owner_actions.has_signal("map_requested"):
		_owner_actions.emit_signal("map_requested")
	else:
		var link := get_node_or_null("/root/TaskLink")
		if link != null and link.has_method("leave"):
			link.call("leave")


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


func _input(event: InputEvent) -> void:
	if not _is_open or _credits_page.visible or not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	if key_ev.is_action_pressed("ui_cancel") or key_ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _showing_guide:
			_set_guide_visible(false)
		else:
			close_panel()


func _unhandled_input(event: InputEvent) -> void:
	if _is_open or not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	if not (key_ev.is_action_pressed("ui_cancel") or key_ev.keycode == KEY_ESCAPE):
		return
	if _owner_actions != null and not _owner_actions.is_visible_in_tree():
		return

	# Layer 2 guard: DialogueHistory handles its own Esc in _input().
	if _has_open_dialogue_history():
		return

	# Layer 3: Close JournalDrawer first.
	if _owner_actions != null and _owner_actions.has_method("is_journal_open") and bool(_owner_actions.call("is_journal_open")):
		if _owner_actions.has_method("set_journal_open"):
			_owner_actions.call("set_journal_open", false)
			get_viewport().set_input_as_handled()
		return

	# Layer 4a: Cancel an active hold-to-seal press before leaving focus.
	if _cancel_active_hold_seal():
		get_viewport().set_input_as_handled()
		return

	# Layer 4b: Delegate scene-specific close-up / focus / sub-modal exit.
	if _owner_actions != null and _owner_actions.has_method("has_escape_handler") and bool(_owner_actions.call("has_escape_handler")):
		if bool(_owner_actions.call("handle_escape")):
			get_viewport().set_input_as_handled()
			return
		# Scene confirmed clean idle state -> Layer 5 opens QuickSettings.
		get_viewport().set_input_as_handled()
		open_panel()
		return

	# Layer 4c/5 fallback for scenes that did not register an explicit escape_handler.
	if not _can_open_on_escape():
		return
	get_viewport().set_input_as_handled()
	open_panel()


func _scene_nodes() -> Array[Node]:
	var result: Array[Node] = []
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return result
	var stack: Array[Node] = [tree.current_scene]
	var visited := 0
	while not stack.is_empty() and visited < 360:
		var node: Node = stack.pop_back()
		visited += 1
		result.append(node)
		for child in node.get_children():
			stack.append(child)
	return result


func _has_open_dialogue_history() -> bool:
	for node in _scene_nodes():
		if node is FieldDialogueOverlay and (node as FieldDialogueOverlay).is_history_open():
			return true
	return false


func _cancel_active_hold_seal() -> bool:
	for node in _scene_nodes():
		if node is FieldHoldSealDock:
			var dock := node as FieldHoldSealDock
			if dock.visible and dock.holding:
				dock.cancel_hold(true)
				return true
	return false


func _can_open_on_escape() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var scene := tree.current_scene
	if scene.get("epilogue_playing") == true or scene.get("book_open") == true:
		return false
	var selected: Variant = scene.get("selected")
	if selected is String and not String(selected).is_empty():
		return false
	var rig: Variant = scene.get("rig")
	if rig is Object and rig.get("modal_open") == true:
		return false
	for node in _scene_nodes():
		if node is FieldDialogueOverlay:
			var dlg := node as FieldDialogueOverlay
			if dlg.is_open() or dlg.is_history_open():
				return false
		elif node is FieldHoldSealDock:
			if (node as Control).visible:
				return false
		elif node is FieldRoamController:
			if not (node as FieldRoamController).roaming:
				return false
	return true
