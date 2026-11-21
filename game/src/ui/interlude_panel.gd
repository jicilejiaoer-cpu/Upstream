extends Control
## Nocturnal Interlude panel: "小林之夜 · 提灯还是摸黑" (T13).
## Driven by interlude.ink (interlude_signed / interlude_unsigned). Fades out silently after choice.

var _runner: RefCounted
var _lines: Array[String] = []
var _revealed: int = 0
var _line_timer: float = 0.0
var _choosing: bool = false

var _title_label: Label
var _subtitle_label: Label
var _keepsake_box: Label
var _liping_label: Label
var _monologue_box: VBoxContainer
var _choices_box: HBoxContainer
var _fade_rect: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_interlude() -> void:
	var h02: Dictionary = GameStore.sim["households"]["h02"]
	var h05: Dictionary = GameStore.sim["households"]["h05"]
	var is_signed := h02.get("signed") != null
	var liping_guard := bool(h05.get("guard", false))

	var copy: Dictionary = GameStore.content.ui.get("interlude", {})
	_title_label.text = String(copy.get("title", "插章 · 小林之夜 · 提灯还是摸黑"))
	_subtitle_label.text = String(copy.get("subtitle", "二〇一六 · 春分夜"))

	var items: Array = copy.get("keepsakes", [])
	var k_lines: Array[String] = ["【%s】" % String(copy.get("keepsakeHeader", "桌上与墙角"))]
	for item in items:
		k_lines.append("· " + String(item))
	_keepsake_box.text = "\n".join(k_lines)

	_liping_label.visible = liping_guard
	if liping_guard:
		_liping_label.text = String(copy.get("lipingLine", ""))

	_runner = GameStore.create_story_runner()
	_runner.start("interlude_signed" if is_signed else "interlude_unsigned")
	_lines = []
	for line in _runner.get_lines():
		_lines.append(String(line))
	_revealed = 0
	_line_timer = 0.0
	_choosing = false
	_fade_rect.color.a = 0.0
	_fade_rect.visible = false

	for child in _monologue_box.get_children():
		child.queue_free()
	for child in _choices_box.get_children():
		child.queue_free()
	_choices_box.visible = false

	visible = true
	_reveal_next_line()


func _process(delta: float) -> void:
	if not visible or _choosing:
		return
	if _revealed < _lines.size():
		_line_timer += delta
		if _line_timer >= 2.2:
			_line_timer = 0.0
			_reveal_next_line()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _revealed < _lines.size():
			_line_timer = 0.0
			_reveal_next_line()
			accept_event()


func handle_confirm() -> bool:
	if not visible:
		return false
	if _revealed < _lines.size():
		_line_timer = 0.0
		_reveal_next_line()
		return true
	return false


func _reveal_next_line() -> void:
	if _revealed >= _lines.size():
		_show_choices()
		return
	var lbl := Label.new()
	lbl.text = _lines[_revealed]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84, 1.0))
	lbl.modulate.a = 0.0
	_monologue_box.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.65)
	_revealed += 1
	if _revealed >= _lines.size():
		_show_choices()


func _show_choices() -> void:
	if not _choices_box.get_children().is_empty():
		return
	var choices: Array = _runner.get_choices()
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = String(ch["text"])
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if i == 1:
			btn.theme_type_variation = &"GuideButton"
		btn.pressed.connect(_on_choice_pressed.bind(i))
		_choices_box.add_child(btn)
	_choices_box.visible = true
	_choices_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_choices_box, "modulate:a", 1.0, 0.6)


func _on_choice_pressed(index: int) -> void:
	if _choosing:
		return
	_choosing = true
	var res: Dictionary = _runner.choose(index)
	var choice_code := "go"
	for act: String in res.get("actions", []):
		if act.begins_with("interlude:"):
			choice_code = act.substr(10).strip_edges()
	# Spec: 选完不显示任何评价文字，直接淡出。
	_fade_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.9)
	tw.tween_callback(func() -> void:
		GameStore.choose_interlude(choice_code)
	)


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	var vignette := ColorRect.new()
	vignette.color = Color(0.03, 0.05, 0.09, 0.66)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 54)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 18)
	margin.add_child(root_box)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color(0.88, 0.78, 0.54, 0.92))
	root_box.add_child(_subtitle_label)

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", serif)
	_title_label.add_theme_font_size_override("font_size", 36)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.87, 1.0))
	root_box.add_child(_title_label)

	_keepsake_box = Label.new()
	_keepsake_box.add_theme_font_size_override("font_size", 15)
	_keepsake_box.add_theme_color_override("font_color", Color(0.85, 0.86, 0.78, 0.88))
	root_box.add_child(_keepsake_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(spacer)

	_monologue_box = VBoxContainer.new()
	_monologue_box.add_theme_constant_override("separation", 12)
	root_box.add_child(_monologue_box)

	_liping_label = Label.new()
	_liping_label.visible = false
	_liping_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_liping_label.add_theme_font_override("font", serif)
	_liping_label.add_theme_font_size_override("font_size", 19)
	_liping_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.56, 1.0))
	root_box.add_child(_liping_label)

	_choices_box = HBoxContainer.new()
	_choices_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices_box.add_theme_constant_override("separation", 28)
	root_box.add_child(_choices_box)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.03, 0.05, 0.0)
	_fade_rect.visible = false
	add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
