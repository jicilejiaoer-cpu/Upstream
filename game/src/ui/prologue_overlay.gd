extends Control
## Minimalist cinematic subtitle overlay for PROLOGUE (T12).
## No permanent HUD or tutorial boxes; shows spoken lines, subtle steer cue, and climax click prompt.

var _speaker_label: Label
var _subtitle_label: Label
var _steer_hint: Label
var _continue_label: Label
var _ready_continue: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()


func start_display(prologue_data: Dictionary) -> void:
	_ready_continue = false
	_speaker_label.text = ""
	_subtitle_label.text = ""
	_steer_hint.text = String(prologue_data.get("steerHint", "← → / A D 轻拨雨滴方向"))
	_steer_hint.visible = false
	_continue_label.text = String(prologue_data.get("continuePrompt", "点击或按空格，走进二〇一五年的青山村"))
	_continue_label.visible = false
	visible = true


func on_beat_changed(_beat_id: String, steerable: bool) -> void:
	_steer_hint.visible = steerable


func on_subtitle_changed(speaker: String, text: String) -> void:
	_speaker_label.text = speaker
	_speaker_label.visible = not speaker.is_empty()
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_subtitle_label, "modulate:a", 1.0, 0.45)


func on_ready_to_continue() -> void:
	_ready_continue = true
	_steer_hint.visible = false
	_continue_label.visible = true
	_continue_label.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_continue_label, "modulate:a", 1.0, 0.6)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _ready_continue:
			GameStore.advance_from_prologue()
			accept_event()


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	_steer_hint = Label.new()
	_steer_hint.anchor_left = 0.0
	_steer_hint.anchor_right = 1.0
	_steer_hint.anchor_top = 0.05
	_steer_hint.anchor_bottom = 0.11
	_steer_hint.offset_left = 0.0
	_steer_hint.offset_right = 0.0
	_steer_hint.offset_top = 0.0
	_steer_hint.offset_bottom = 0.0
	_steer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_steer_hint.add_theme_font_size_override("font_size", 15)
	_steer_hint.add_theme_color_override("font_color", Color(0.95, 0.94, 0.86, 0.78))
	_steer_hint.add_theme_constant_override("outline_size", 3)
	_steer_hint.add_theme_color_override("font_outline_color", Color(0.06, 0.10, 0.08, 0.7))
	_steer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_steer_hint)

	var sub_box := VBoxContainer.new()
	sub_box.anchor_left = 0.12
	sub_box.anchor_right = 0.88
	sub_box.anchor_top = 0.72
	sub_box.anchor_bottom = 0.94
	sub_box.offset_left = 0.0
	sub_box.offset_right = 0.0
	sub_box.offset_top = 0.0
	sub_box.offset_bottom = 0.0
	sub_box.alignment = BoxContainer.ALIGNMENT_END
	sub_box.add_theme_constant_override("separation", 8)
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub_box)

	_speaker_label = Label.new()
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_label.add_theme_font_size_override("font_size", 16)
	_speaker_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.56, 1.0))
	_speaker_label.add_theme_constant_override("outline_size", 4)
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.06, 0.10, 0.08, 0.85))
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_box.add_child(_speaker_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_override("font", serif)
	_subtitle_label.add_theme_font_size_override("font_size", 26)
	_subtitle_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.91, 1.0))
	_subtitle_label.add_theme_constant_override("outline_size", 5)
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0.06, 0.11, 0.09, 0.88))
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_box.add_child(_subtitle_label)

	_continue_label = Label.new()
	_continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_label.add_theme_font_size_override("font_size", 17)
	_continue_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72, 0.95))
	_continue_label.add_theme_constant_override("outline_size", 3)
	_continue_label.add_theme_color_override("font_outline_color", Color(0.08, 0.12, 0.10, 0.8))
	_continue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_box.add_child(_continue_label)
