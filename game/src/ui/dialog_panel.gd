extends Control
## Bottom dialogue card driven by StoryRunner (Ink) for DIALOG phase (T10).

const SimConfig = preload("res://src/sim/config.gd")
const Negotiate = preload("res://src/sim/negotiate.gd")
const HorizonPeaksScript = preload("res://src/ui/horizon_peaks.gd")

var _runner: RefCounted
var _full_text: String = ""
var _shown_chars: float = 0.0
var _typing: bool = false
var _household_id: String = ""

var _name_label: Label
var _who_label: Label
var _meta_label: Label
var _horizon_title: Label
var _horizon_peaks: Control
var _horizon_caption: Label
var _keepsake_label: Label
var _need_label: Label
var _text_label: RichTextLabel
var _choices_box: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_for_household(id: String) -> void:
	_household_id = id
	_runner = GameStore.create_story_runner()
	_runner.start(id + "_visit")
	_refresh_left_panel()
	_display_story_step()
	visible = true


func refresh_after_offer() -> void:
	if _household_id.is_empty():
		return
	_refresh_left_panel()
	if _runner != null and _runner.get_choices().is_empty():
		_runner.start(_household_id + "_visit")
		_display_story_step()


func _process(delta: float) -> void:
	if not visible or not _typing:
		return
	_shown_chars += delta * 42.0
	if int(_shown_chars) >= _full_text.length():
		_text_label.visible_characters = -1
		_typing = false
		_set_choices_enabled(true)
	else:
		_text_label.visible_characters = int(_shown_chars)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _typing:
			_skip_typewriter()
			accept_event()


func handle_confirm() -> bool:
	if not visible:
		return false
	if _typing:
		_skip_typewriter()
		return true
	return false


func _skip_typewriter() -> void:
	_typing = false
	_text_label.visible_characters = -1
	_set_choices_enabled(true)


func _display_story_step() -> void:
	var lines: Array = _runner.get_lines()
	_full_text = "\n\n".join(lines)
	_text_label.text = _full_text
	_shown_chars = 0.0
	if _full_text.is_empty():
		_typing = false
		_text_label.visible_characters = -1
	else:
		_typing = true
		_text_label.visible_characters = 0
	_rebuild_choices()


func _rebuild_choices() -> void:
	for c in _choices_box.get_children():
		c.queue_free()
	var choices: Array = _runner.get_choices()
	var h: Dictionary = GameStore.sim["households"].get(_household_id, {})
	var signed := h.get("signed") != null
	var can_support: bool = Negotiate.can_help_need(GameStore.sim, _household_id)["ok"] or Negotiate.can_assign_guard(GameStore.sim, _household_id)["ok"]
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var tags: Array = ch.get("tags", [])
		var is_offer := "action: offer" in tags
		var btn := Button.new()
		btn.text = String(ch["text"])
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if not is_offer and not ("action: leave" in tags):
			btn.theme_type_variation = &"PaperButton"
		elif "action: leave" in tags:
			btn.theme_type_variation = &"PaperButton"
		if is_offer and signed:
			btn.text = GameStore.content.ui["offer"]["followUp"]
		if is_offer and (bool(h["evicted"]) or (signed and not can_support)):
			btn.disabled = true
			btn.tooltip_text = String(GameStore.content.ui.get("offer", {}).get("alreadySigned", "已签约"))
		btn.pressed.connect(_on_choice_pressed.bind(i))
		_choices_box.add_child(btn)
	if not _typing:
		_set_choices_enabled(true)


func _set_choices_enabled(enabled: bool) -> void:
	for btn in _choices_box.get_children():
		if btn is Button:
			if btn.tooltip_text.is_empty():
				btn.disabled = not enabled


func _on_choice_pressed(index: int) -> void:
	if _typing:
		_skip_typewriter()
		return
	var res: Dictionary = _runner.choose(index)
	var actions: Array = res.get("actions", [])
	for act: String in actions:
		GameStore.perform_dialog_action(act)
		if act == "offer" or act == "leave":
			return
	_refresh_left_panel()
	if res.get("done", false):
		GameStore.leave_household()
	else:
		_display_story_step()


func _refresh_left_panel() -> void:
	if _household_id.is_empty():
		return
	var record: Dictionary = GameStore.content.households[_household_id]
	var cfg: Dictionary = SimConfig.household_config(_household_id)
	var h: Dictionary = GameStore.sim["households"][_household_id]
	var ui_copy: Dictionary = GameStore.content.ui
	var d_copy: Dictionary = ui_copy.get("dialog", {})
	var mode_names: Dictionary = ui_copy.get("modeNames", {})

	_name_label.text = String(record["name"])
	_who_label.text = String(record["who"])

	var badges: Array[String] = []
	badges.append(String(d_copy.get("areaFormat", "竹林 %.1f 亩")) % float(cfg["area"]))
	if bool(h["evicted"]):
		badges.append(String(d_copy.get("evictedBadge", "集体封山")))
	elif h["signed"] != null:
		var m_name: String = String(mode_names.get(String(h["signed"]["mode"]), "信托托管"))
		var pct := int(round(float(h["signed"]["tier"]) * 100.0))
		badges.append(String(d_copy.get("signedBadge", "已签约 · %s · %d%%")) % [m_name, pct])
	if bool(h["guard"]):
		badges.append(String(d_copy.get("guardBadge", "护水员")))
	if bool(h["needResolved"]):
		badges.append(String(d_copy.get("needResolvedBadge", "急需已解")))
	_meta_label.text = "  ·  ".join(badges)

	var know: int = int(h["knowledge"])
	var hor: float = float(h["horizon"])
	_horizon_title.text = String(d_copy.get("horizonLabel", "视野 · 望见几重山"))
	_horizon_peaks.knowledge = know
	_horizon_peaks.horizon = hor
	if know == 0:
		_horizon_caption.text = String(d_copy.get("horizonUnknown", "初来乍到，尚看不清他的心思"))
	elif know == 1:
		var lo := clampf(hor - 1.0, 0.5, 5.0)
		var hi := clampf(hor + 1.0, 0.5, 5.0)
		_horizon_caption.text = String(d_copy.get("horizonHazy", "隐约可辨（约 %.1f—%.1f 年）")) % [lo, hi]
	else:
		_horizon_caption.text = String(d_copy.get("horizonExact", "澄明可见（%.1f 年）")) % hor

	_keepsake_label.text = "%s：%s" % [String(ui_copy.get("keepsakeLabel", "随身信物")), String(record["keepsake"])]

	if know >= 1 or bool(h["needResolved"]):
		var cost_suffix := ""
		if String(cfg["need"]["kind"]) == "money" and not bool(h["needResolved"]):
			cost_suffix = "（需 %.1f 万元）" % float(cfg["need"]["cost"])
		_need_label.text = "%s：%s%s" % [String(ui_copy.get("needLabel", "眼前急需")), String(record["needText"]), cost_suffix]
	else:
		_need_label.text = "%s：%s" % [String(ui_copy.get("needLabel", "眼前急需")), String(d_copy.get("needUnknown", "先聊两句，听听他家眼下的难处"))]


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	var box := PanelContainer.new()
	box.name = "DialogPaper"
	box.anchor_left = 0.04
	box.anchor_right = 0.96
	box.anchor_top = 0.63
	box.anchor_bottom = 0.965
	box.offset_left = 0.0
	box.offset_right = 0.0
	box.offset_top = 0.0
	box.offset_bottom = 0.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.953, 0.945, 0.891, 0.97)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.58, 0.56, 0.44, 1.0)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	style.shadow_color = Color(0.08, 0.14, 0.12, 0.25)
	style.shadow_size = 16
	box.add_theme_stylebox_override("panel", style)
	add_child(box)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 30)
	box.add_child(hbox)

	# Left column: identity + horizon peaks + keepsake
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.add_theme_constant_override("separation", 5)
	hbox.add_child(left)

	_name_label = Label.new()
	_name_label.add_theme_font_override("font", serif)
	_name_label.add_theme_font_size_override("font_size", 32)
	left.add_child(_name_label)

	_meta_label = Label.new()
	_meta_label.add_theme_font_size_override("font_size", 14)
	_meta_label.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_meta_label)

	_who_label = Label.new()
	_who_label.add_theme_font_size_override("font_size", 15)
	_who_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_who_label)

	_horizon_title = Label.new()
	_horizon_title.add_theme_font_size_override("font_size", 13)
	_horizon_title.add_theme_color_override("font_color", Color(0.32, 0.42, 0.38, 1.0))
	left.add_child(_horizon_title)

	_horizon_peaks = HorizonPeaksScript.new()
	left.add_child(_horizon_peaks)

	_horizon_caption = Label.new()
	_horizon_caption.add_theme_font_size_override("font_size", 14)
	left.add_child(_horizon_caption)

	_keepsake_label = Label.new()
	_keepsake_label.add_theme_font_size_override("font_size", 14)
	_keepsake_label.add_theme_color_override("font_color", Color(0.36, 0.34, 0.26, 1.0))
	_keepsake_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_keepsake_label)

	# Divider
	var sep := VSeparator.new()
	hbox.add_child(sep)

	# Right column: Ink story text + need + choices
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	hbox.add_child(right)

	_text_label = RichTextLabel.new()
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.fit_content = false
	_text_label.scroll_active = true
	_text_label.add_theme_font_override("normal_font", serif)
	_text_label.add_theme_font_size_override("normal_font_size", 21)
	_text_label.add_theme_color_override("default_color", Color(0.14, 0.27, 0.23, 1.0))
	right.add_child(_text_label)

	_need_label = Label.new()
	_need_label.add_theme_font_size_override("font_size", 15)
	_need_label.add_theme_color_override("font_color", Color(0.58, 0.25, 0.18, 1.0))
	_need_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_need_label)

	_choices_box = HBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 12)
	_choices_box.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(_choices_box)
