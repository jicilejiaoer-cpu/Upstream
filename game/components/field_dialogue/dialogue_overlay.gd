class_name FieldDialogueOverlay
extends Control
## Shared Chinese ink-wash immersive game dialogue component (燕云式 / 黑神话式).
## Extracted from 国风沉浸式游戏对话组件.html for all Upstream 3D & 2D task scenes.
##
## Features:
## - Atmospheric bottom ink-fog gradient (zero boxy container feel)
## - Centered antique-gold speaker nameplate + tapered gold hairline & diamond
## - Centered ivory serif subtitle with organic typewriter reveal (instant under reduced_motion)
## - Right-side floating ink-wash choice strips with ◇/◈ diamond & [F] keycap
## - Full keyboard (W/S/Up/Down, F/Enter/Space) + mouse + touch support
## - Subtle procedural hover & guqin-like confirm audio (silent in headless)

signal choice_selected(choice_id: String)
signal advance_requested()

const SERIF_FONT := preload("res://components/field_visit/qingshan_serif.tres")
const CHOICE_SCRIPT := preload("res://components/field_dialogue/dialogue_choice.gd")
const HISTORY_SCRIPT := preload("res://components/field_dialogue/dialogue_history.gd")
const DEFAULT_CHOICES_BOTTOM := 158.0
const CHAR_INTERVAL := 0.030
const MAX_HISTORY := 80
const CLOSING_QUOTES := ["”", "」", "』", "）", ")", "》"]
const HEAVY_PUNCT := ["。", "？", "！", "：", ".", "?", "!"]
const TRAIL_PUNCT := ["…", "—"]
const LIGHT_PUNCT := ["，", "、", "；", ",", ";"]

@onready var fog: Control = %Fog
@onready var choice_box: VBoxContainer = %ChoiceList
@onready var choice_scroll: ScrollContainer = %ChoiceScroll
@onready var subtitle_scroll: ScrollContainer = %SubtitleScroll
@onready var subtitle_region: Control = %SubtitleRegion
@onready var speaker_plate: VBoxContainer = %SpeakerPlate
@onready var speaker_label: Label = %SpeakerName
@onready var subtitle_label: Label = %SubtitleText
@onready var hint_label: Label = %HintText
@onready var continue_cue: HBoxContainer = %ContinueCue
@onready var continue_diamond: ColorRect = %ContinueDiamond
@onready var continue_label: Label = %ContinueLabel
@onready var sound: FieldDialogueSound = %DialogueSound

var minimal_mode := false
var capture_confirm_keys := true
var _serif_font: Font
var _custom_choices_bottom := -1.0
var _full_text := ""
var _shown_chars := 0
var _char_accum := 0.0
var _char_delay := CHAR_INTERVAL
var _typing := false
var _show_continue := false
var _choices: Array[FieldDialogueChoice] = []
var _active_index := -1
var _pulse_t := 0.0
var _history: Array[Dictionary] = []
var _history_button: Button
var _history_modal: CanvasLayer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_serif_font = SERIF_FONT
	speaker_label.add_theme_font_override("font", _serif_font)
	subtitle_label.add_theme_font_override("font", _serif_font)
	hint_label.add_theme_font_override("font", _serif_font)
	continue_label.add_theme_font_override("font", _serif_font)
	subtitle_region.gui_input.connect(_on_subtitle_gui_input)
	_build_history_controls()
	resized.connect(_sync_responsive_layout)
	get_viewport().size_changed.connect(_sync_responsive_layout)
	_sync_responsive_layout()


func _exit_tree() -> void:
	_set_music_duck(false)


func _build_history_controls() -> void:
	_history_button = Button.new()
	_history_button.name = "HistoryButton"
	_history_button.text = "回顾 [H]"
	_history_button.tooltip_text = "回看历史台词 (快捷键 H)"
	_history_button.accessibility_name = "台词回顾"
	_history_button.focus_mode = Control.FOCUS_NONE
	_history_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_history_button.visible = false
	_history_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_history_button.offset_left = 34.0
	_history_button.offset_top = -58.0
	_history_button.offset_right = 124.0
	_history_button.offset_bottom = -28.0
	_history_button.add_theme_font_override("font", _serif_font)
	_history_button.add_theme_font_size_override("font_size", 13)
	_history_button.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84, 0.94))
	_history_button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.068, 0.140, 0.125, 0.88)
	normal.border_color = Color(0.81, 0.72, 0.50, 0.56)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.shadow_color = Color(0.02, 0.04, 0.035, 0.32)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 2)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.135, 0.245, 0.210, 0.96)
	hover.border_color = Color(0.91, 0.81, 0.56, 0.96)
	_history_button.add_theme_stylebox_override("normal", normal)
	_history_button.add_theme_stylebox_override("hover", hover)
	_history_button.add_theme_stylebox_override("pressed", hover)
	_history_button.pressed.connect(open_history)
	add_child(_history_button)

	_history_modal = HISTORY_SCRIPT.new()
	_history_modal.name = "DialogueHistory"
	_history_modal.setup(_serif_font, _can_open_history)
	add_child(_history_modal)


func _can_open_history() -> bool:
	return not _history.is_empty() and not _has_blocking_settings()


func _has_blocking_settings() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("field_quick_settings"):
		if node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _set_music_duck(active: bool) -> void:
	var music := get_node_or_null("/root/FieldMusic")
	if music != null and music.has_method("set_dialogue_duck"):
		music.set_dialogue_duck(active)


static func char_pause_multiplier(text: String, shown_index: int) -> float:
	## Natural human-speech pacing multiplier for the character just revealed at `shown_index`.
	if shown_index < 0 or shown_index >= text.length():
		return 1.0
	var ch := text.substr(shown_index, 1)
	var next_ch := text.substr(shown_index + 1, 1) if shown_index + 1 < text.length() else ""
	if next_ch in CLOSING_QUOTES and (ch in HEAVY_PUNCT or ch in TRAIL_PUNCT or ch in LIGHT_PUNCT):
		return 1.0
	var eval_ch := ch
	if ch in CLOSING_QUOTES and shown_index > 0:
		var prev_ch := text.substr(shown_index - 1, 1)
		if prev_ch in HEAVY_PUNCT or prev_ch in TRAIL_PUNCT or prev_ch in LIGHT_PUNCT:
			eval_ch = prev_ch
	if eval_ch in HEAVY_PUNCT:
		return 3.8
	if eval_ch in TRAIL_PUNCT:
		return 2.4 if next_ch == eval_ch else 3.6
	if eval_ch in LIGHT_PUNCT:
		return 2.1
	return 1.0


func _sync_responsive_layout() -> void:
	if not is_node_ready():
		return
	# canvas_items keeps the design viewport at 1280 × 800 as the actual window shrinks.
	var scale_factor := maxf(0.1, get_viewport().get_final_transform().get_scale().abs().y)
	var canvas_pixels := size * scale_factor
	var compact := canvas_pixels.x <= 1024.0 or canvas_pixels.y <= 640.0
	# Keep the centered lines clear of the bottom-left history button at every width.
	var reading_gutter := _history_button.offset_right + 12.0
	var sub_width := minf(820.0, maxf(120.0, size.x - reading_gutter * 2.0))
	subtitle_label.size.x = sub_width - subtitle_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var line_count := maxi(1, subtitle_label.get_line_count())
	var line_height := subtitle_label.get_line_height()
	var line_spacing := subtitle_label.get_theme_constant("line_spacing")
	var sub_height := line_count * line_height + (line_count - 1) * line_spacing
	subtitle_scroll.scroll_vertical_custom_step = line_height + line_spacing
	subtitle_scroll.custom_minimum_size = Vector2(sub_width, minf(sub_height, size.y * 0.17))
	subtitle_scroll.mouse_filter = Control.MOUSE_FILTER_STOP if sub_height > subtitle_scroll.custom_minimum_size.y else Control.MOUSE_FILTER_IGNORE
	hint_label.custom_minimum_size.x = minf(720.0, sub_width)

	var gap := 4 if compact else 9
	choice_box.add_theme_constant_override("separation", gap)
	var max_width := minf(size.x * (0.36 if compact else 0.46), 560.0)
	var width := 0.0
	var height := 0.0
	for item in _choices:
		item.fit_width(compact, max_width, scale_factor)
		width = maxf(width, item.custom_minimum_size.x)
		height += item.custom_minimum_size.y
	height += maxi(0, _choices.size() - 1) * gap
	var edge := roundf(size.x * (0.02 if compact else 0.0375))
	var bottom := _custom_choices_bottom if _custom_choices_bottom >= 0 else DEFAULT_CHOICES_BOTTOM
	bottom = maxf(bottom, subtitle_region.get_combined_minimum_size().y + 12.0)
	var top_limit := size.y * 0.16
	var available := maxf(52.0, size.y - bottom - top_limit)
	if height > available:
		width += choice_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	choice_scroll.offset_left = -edge - width
	choice_scroll.offset_right = -edge
	choice_scroll.offset_top = -bottom - minf(height, available)
	choice_scroll.offset_bottom = -bottom
	choice_scroll.visible = not _choices.is_empty()
	if _active_index >= 0:
		_show_active_row.call_deferred()


func set_minimal_mode(enabled: bool) -> void:
	minimal_mode = enabled
	if speaker_plate:
		speaker_plate.visible = (not minimal_mode) and (not speaker_label.text.strip_edges().is_empty())


func set_sound_enabled(enabled: bool) -> void:
	if sound:
		sound.enabled = enabled


func set_choices_bottom_margin(pixels: float) -> void:
	_custom_choices_bottom = pixels
	if is_node_ready():
		_sync_responsive_layout()


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))


func show_beat(speaker: String, text: String, choices: Array = [], options: Dictionary = {}) -> void:
	visible = true
	if options.has("minimal"):
		minimal_mode = bool(options.get("minimal", false))
	capture_confirm_keys = bool(options.get("capture_confirm_keys", true))
	if options.has("choices_bottom"):
		_custom_choices_bottom = float(options.get("choices_bottom", DEFAULT_CHOICES_BOTTOM))
	else:
		_custom_choices_bottom = -1.0

	speaker_label.text = speaker
	speaker_plate.visible = (not minimal_mode) and (not speaker.strip_edges().is_empty())

	var hint := String(options.get("hint", "")).strip_edges()
	hint_label.text = hint
	hint_label.visible = not hint.is_empty()

	_show_continue = bool(options.get("show_continue", choices.is_empty()))
	continue_label.text = String(options.get("continue_label", "按 F 或点击继续"))

	_full_text = text
	subtitle_label.text = text
	subtitle_label.visible_characters = -1
	subtitle_scroll.scroll_vertical = 0
	_rebuild_choices(choices)
	_sync_responsive_layout()

	_record_history_line(speaker, text)
	_set_music_duck(true)
	if _history_button != null:
		_history_button.visible = not _history.is_empty()
	var instant := bool(options.get("instant", false)) or _reduced_motion()
	if instant or _full_text.is_empty():
		_typing = false
		_shown_chars = _full_text.length()
		_char_delay = CHAR_INTERVAL
		subtitle_label.visible_characters = -1
		_on_typing_finished(true)
	else:
		_typing = true
		_shown_chars = 0
		_char_accum = 0.0
		_char_delay = CHAR_INTERVAL
		subtitle_label.visible_characters = 0
		continue_cue.visible = false
		# Keep choices smoothly revealed once typing completes (or immediately when interactive options exist)
		if bool(options.get("reveal_choices_immediately", true)):
			_reveal_choices(false)
		else:
			choice_box.visible = false


func hide_dialogue() -> void:
	visible = false
	_typing = false
	_clear_choices()
	_set_music_duck(false)


func _record_history_line(speaker: String, text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	var clean_speaker := speaker.strip_edges()
	if not _history.is_empty():
		var last: Dictionary = _history[_history.size() - 1]
		if not bool(last.get("is_choice", false)) and String(last.get("speaker", "")) == clean_speaker and String(last.get("text", "")) == clean:
			return
	_history.append({"speaker": clean_speaker, "text": clean, "is_choice": false})
	if _history.size() > MAX_HISTORY:
		_history.remove_at(0)
	if _history_modal != null:
		_history_modal.set_entries(_history)


func _record_history_choice(label: String) -> void:
	var clean := label.strip_edges()
	if clean.is_empty():
		return
	_history.append({"speaker": "抉择", "text": clean, "is_choice": true})
	if _history.size() > MAX_HISTORY:
		_history.remove_at(0)
	if _history_modal != null:
		_history_modal.set_entries(_history)


func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func clear_history() -> void:
	_history.clear()
	if _history_button != null:
		_history_button.visible = false
	if _history_modal != null:
		_history_modal.close_panel()
		_history_modal.set_entries(_history)


func open_history() -> void:
	if _history_modal != null and not _history.is_empty():
		_history_modal.open_panel()


func close_history() -> void:
	if _history_modal != null:
		_history_modal.close_panel()


func toggle_history() -> void:
	if _history_modal != null and not _history.is_empty():
		_history_modal.toggle_panel()


func is_history_open() -> bool:
	return _history_modal != null and _history_modal.is_open()


func history_button() -> Button:
	return _history_button


func is_open() -> bool:
	return visible


func is_typing() -> bool:
	return _typing


func finish_typing() -> void:
	if not _typing:
		return
	_typing = false
	_shown_chars = _full_text.length()
	subtitle_label.visible_characters = -1
	_on_typing_finished(false)


func speaker_text() -> String:
	return speaker_label.text if speaker_label else ""


func dialogue_text() -> String:
	return _full_text


func hint_text() -> String:
	return hint_label.text if hint_label else ""


func choice_item(choice_id: String) -> FieldDialogueChoice:
	for item in _choices:
		if item.choice_id == choice_id:
			return item
	return null


func active_choice_id() -> String:
	if _active_index >= 0 and _active_index < _choices.size():
		return _choices[_active_index].choice_id
	return ""


func set_active_choice(index: int, play_sfx := false) -> void:
	if _choices.is_empty():
		_active_index = -1
		return
	var wrapped := posmod(index, _choices.size())
	if _choices[wrapped].disabled:
		return
	if _active_index == wrapped:
		return
	_active_index = wrapped
	for i in _choices.size():
		_choices[i].set_active(i == _active_index)
	choice_scroll.ensure_control_visible(_choices[_active_index])
	if play_sfx and sound:
		sound.play_hover()


func trigger_choice(choice_id: String) -> bool:
	var item := choice_item(choice_id)
	if item == null or item.disabled:
		return false
	_record_history_choice(item.label_text)
	if sound:
		sound.play_confirm()
	choice_selected.emit(choice_id)
	return true


func _clear_choices() -> void:
	for item in _choices:
		if is_instance_valid(item):
			choice_box.remove_child(item)
			item.queue_free()
	_choices.clear()
	_active_index = -1


func _rebuild_choices(choices: Array) -> void:
	_clear_choices()
	for raw in choices:
		if not (raw is Dictionary):
			continue
		var item: FieldDialogueChoice = CHOICE_SCRIPT.new()
		item.configure(raw, _serif_font)
		item.hovered.connect(_on_choice_hovered)
		item.triggered.connect(_on_choice_triggered)
		item.touch_scrolled.connect(_scroll_choices)
		choice_box.add_child(item)
		_choices.append(item)
	_active_index = _first_enabled_index()
	for i in _choices.size():
		_choices[i].set_active(i == _active_index, true)
	choice_box.visible = not _choices.is_empty()


func _show_active_row() -> void:
	if is_inside_tree() and _active_index >= 0:
		choice_scroll.ensure_control_visible(_choices[_active_index])


func _scroll_choices(distance: float) -> void:
	choice_scroll.scroll_vertical += roundi(distance)


func _first_enabled_index() -> int:
	for i in _choices.size():
		if not _choices[i].disabled:
			return i
	return -1


func _step_enabled_choice(delta_dir: int) -> void:
	if _choices.is_empty():
		return
	var start := _active_index if _active_index >= 0 else 0
	for step in range(1, _choices.size() + 1):
		var idx := posmod(start + delta_dir * step, _choices.size())
		if not _choices[idx].disabled:
			set_active_choice(idx, true)
			return


func _reveal_choices(instant: bool) -> void:
	choice_box.visible = not _choices.is_empty()
	if _choices.is_empty():
		return
	if instant or _reduced_motion():
		for item in _choices:
			item.modulate.a = 1.0
		return
	for i in _choices.size():
		var item := _choices[i]
		item.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.04 + float(i) * 0.065)
		tw.tween_property(item, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE)


func _on_typing_finished(instant: bool) -> void:
	if not _choices.is_empty():
		continue_cue.visible = false
		if not choice_box.visible:
			_reveal_choices(instant)
	else:
		continue_cue.visible = _show_continue


func _on_choice_hovered(choice_id: String) -> void:
	for i in _choices.size():
		if _choices[i].choice_id == choice_id and not _choices[i].disabled:
			set_active_choice(i, true)
			return


func _on_choice_triggered(choice_id: String) -> void:
	if _typing:
		finish_typing()
	trigger_choice(choice_id)


func _on_subtitle_gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		clicked = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		clicked = (event as InputEventScreenTouch).pressed
	if not clicked:
		return
	if _typing:
		accept_event()
		finish_typing()
	elif _choices.is_empty() and _show_continue:
		accept_event()
		if sound:
			sound.play_confirm()
		advance_requested.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if _typing:
		_char_accum += delta
		while _typing and _char_accum >= _char_delay:
			_char_accum -= _char_delay
			_shown_chars = mini(_full_text.length(), _shown_chars + 1)
			subtitle_label.visible_characters = _shown_chars
			if _shown_chars >= _full_text.length():
				_typing = false
				subtitle_label.visible_characters = -1
				_on_typing_finished(false)
			else:
				_char_delay = CHAR_INTERVAL * char_pause_multiplier(_full_text, _shown_chars - 1)
	if continue_cue.visible and not _reduced_motion():
		_pulse_t += delta
		var wave := 0.45 + 0.55 * (0.5 + 0.5 * sin(_pulse_t * 2.8))
		continue_diamond.modulate.a = wave
	elif continue_cue.visible:
		continue_diamond.modulate.a = 0.85


func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_history_open() or _has_blocking_settings():
		return
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	var keycode: Key = key_ev.keycode
	if keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and subtitle_scroll.get_v_scroll_bar().visible:
		var direction := -1 if keycode == KEY_PAGEUP else 1
		subtitle_scroll.scroll_vertical += direction * roundi(subtitle_scroll.size.y - subtitle_label.get_line_height())
		get_viewport().set_input_as_handled()
		return
	var has_enabled := _first_enabled_index() >= 0
	if has_enabled and keycode in [KEY_UP, KEY_W]:
		get_viewport().set_input_as_handled()
		_step_enabled_choice(-1)
	elif has_enabled and keycode in [KEY_DOWN, KEY_S]:
		get_viewport().set_input_as_handled()
		_step_enabled_choice(1)
	elif keycode == KEY_F or (capture_confirm_keys and keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		var can_trigger_choice := _active_index >= 0 and _active_index < _choices.size() and not _choices[_active_index].disabled
		if not _typing and not can_trigger_choice and not _show_continue:
			return
		get_viewport().set_input_as_handled()
		if _typing:
			finish_typing()
		elif can_trigger_choice:
			trigger_choice(_choices[_active_index].choice_id)
		elif _show_continue:
			if sound:
				sound.play_confirm()
			advance_requested.emit()
