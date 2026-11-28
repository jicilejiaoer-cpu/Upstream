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

const FALLBACK_FONT := preload("res://assets/fonts/village_print.otf")
const CHOICE_SCRIPT := preload("res://components/field_dialogue/dialogue_choice.gd")
const CHAR_INTERVAL := 0.030

@onready var fog: Control = %Fog
@onready var choice_box: VBoxContainer = %ChoiceList
@onready var choice_anchor: MarginContainer = %ChoiceAnchor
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
var _full_text := ""
var _shown_chars := 0
var _char_accum := 0.0
var _typing := false
var _show_continue := false
var _choices: Array[FieldDialogueChoice] = []
var _active_index := -1
var _pulse_t := 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_serif_font = _build_serif_font()
	speaker_label.add_theme_font_override("font", _serif_font)
	subtitle_label.add_theme_font_override("font", _serif_font)
	hint_label.add_theme_font_override("font", _serif_font)
	continue_label.add_theme_font_override("font", _serif_font)
	subtitle_region.gui_input.connect(_on_subtitle_gui_input)
	resized.connect(_sync_responsive_layout)
	_sync_responsive_layout()


func _sync_responsive_layout() -> void:
	if not is_node_ready():
		return
	var vp := get_viewport().get_visible_rect().size if get_viewport() else size
	var width := maxf(320.0, size.x if size.x > 1.0 else vp.x)
	subtitle_label.custom_minimum_size.x = minf(820.0, maxf(260.0, width - 96.0))
	hint_label.custom_minimum_size.x = minf(720.0, maxf(240.0, width - 120.0))
	if choice_anchor:
		choice_anchor.add_theme_constant_override("margin_right", 36 if width <= 1020.0 else 56)


func _build_serif_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Noto Serif SC", "Source Han Serif SC", "Songti SC", "STSong", "SimSun", "PingFang SC"])
	font.fallbacks = [FALLBACK_FONT]
	return font


func set_minimal_mode(enabled: bool) -> void:
	minimal_mode = enabled
	if speaker_plate:
		speaker_plate.visible = (not minimal_mode) and (not speaker_label.text.strip_edges().is_empty())


func set_sound_enabled(enabled: bool) -> void:
	if sound:
		sound.enabled = enabled


func set_choices_bottom_margin(pixels: float) -> void:
	if choice_anchor:
		choice_anchor.add_theme_constant_override("margin_bottom", int(roundf(pixels)))


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))


func show_beat(speaker: String, text: String, choices: Array = [], options: Dictionary = {}) -> void:
	visible = true
	_sync_responsive_layout()
	if options.has("minimal"):
		minimal_mode = bool(options.get("minimal", false))
	capture_confirm_keys = bool(options.get("capture_confirm_keys", true))
	if options.has("choices_bottom"):
		set_choices_bottom_margin(float(options.get("choices_bottom", 162.0)))

	speaker_label.text = speaker
	speaker_plate.visible = (not minimal_mode) and (not speaker.strip_edges().is_empty())

	var hint := String(options.get("hint", "")).strip_edges()
	hint_label.text = hint
	hint_label.visible = not hint.is_empty()

	_show_continue = bool(options.get("show_continue", choices.is_empty()))
	continue_label.text = String(options.get("continue_label", "按 F 或点击继续"))

	_rebuild_choices(choices)

	_full_text = text
	var instant := bool(options.get("instant", false)) or _reduced_motion()
	subtitle_label.text = _full_text
	if instant or _full_text.is_empty():
		_typing = false
		_shown_chars = _full_text.length()
		subtitle_label.visible_characters = -1
		_on_typing_finished(true)
	else:
		_typing = true
		_shown_chars = 0
		_char_accum = 0.0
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
	if play_sfx and sound:
		sound.play_hover()


func trigger_choice(choice_id: String) -> bool:
	var item := choice_item(choice_id)
	if item == null or item.disabled:
		return false
	if sound:
		sound.play_confirm()
	choice_selected.emit(choice_id)
	return true


func _clear_choices() -> void:
	for item in _choices:
		if is_instance_valid(item):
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
		choice_box.add_child(item)
		_choices.append(item)
	_active_index = _first_enabled_index()
	for i in _choices.size():
		_choices[i].set_active(i == _active_index, true)
	choice_box.visible = not _choices.is_empty()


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
		var step := int(floor(_char_accum / CHAR_INTERVAL))
		if step > 0:
			_char_accum -= float(step) * CHAR_INTERVAL
			_shown_chars = mini(_full_text.length(), _shown_chars + step)
			subtitle_label.visible_characters = _shown_chars
			if _shown_chars >= _full_text.length():
				_typing = false
				subtitle_label.visible_characters = -1
				_on_typing_finished(false)
	if continue_cue.visible and not _reduced_motion():
		_pulse_t += delta
		var wave := 0.45 + 0.55 * (0.5 + 0.5 * sin(_pulse_t * 2.8))
		continue_diamond.modulate.a = wave
	elif continue_cue.visible:
		continue_diamond.modulate.a = 0.85


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	var keycode: Key = key_ev.keycode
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
