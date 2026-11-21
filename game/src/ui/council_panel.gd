extends Control
## Reigns-style centered Event Card (COUNCIL) that flips to Real Archive (ARCHIVE) (T10).

var _card_panel: PanelContainer
var _front_box: VBoxContainer
var _back_box: VBoxContainer

var _header_label: Label
var _title_label: Label
var _situation_label: Label
var _options_box: VBoxContainer

var _archive_tag: Label
var _archive_title: Label
var _archive_text: Label
var _archive_source: Label
var _continue_btn: Button

var _card_style_normal: StyleBoxFlat
var _card_style_hypo: StyleBoxFlat


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func show_council(card_id: String) -> void:
	var card: Dictionary = GameStore.content.cards.get(card_id, {})
	if card.is_empty():
		return
	var c_copy: Dictionary = GameStore.content.ui.get("council", {})
	_card_panel.add_theme_stylebox_override("panel", _card_style_normal)
	_card_panel.scale = Vector2.ONE
	_front_box.visible = true
	_back_box.visible = false

	_header_label.text = "%s  ·  %s  ·  %d" % [
		String(c_copy.get("header", "村委议事")),
		String(card["id"]),
		int(card.get("year", 2015)),
	]
	_title_label.text = String(card["title"])

	# Substitute {target} and {targetLine} for E06
	var sit := String(card["situation"])
	var target_var: Variant = GameStore.sim.get("lastDetected")
	var target_id: String = "h02" if target_var == null else String(target_var)
	if GameStore.content.households.has(target_id):
		var t_name := String(GameStore.content.households[target_id]["name"])
		sit = sit.replace("{target}", t_name)
	var t_lines: Dictionary = card.get("targetLines", {})
	if t_lines.has(target_id):
		sit = sit.replace("{targetLine}", String(t_lines[target_id]))
	_situation_label.text = sit

	for child in _options_box.get_children():
		child.queue_free()

	var long_term_tag := String(c_copy.get("longTermTag", "从此以后"))
	for opt: Dictionary in card.get("options", []):
		var opt_key := String(opt["key"])
		var btn := Button.new()
		btn.theme_type_variation = &"PaperButton"
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 68)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var prefix := "[%s] " % long_term_tag if bool(opt.get("longTerm", false)) else ""
		var hint := String(opt.get("hint", ""))
		btn.text = "%s. %s%s%s" % [opt_key.to_upper(), prefix, String(opt["text"]), ("\n    " + hint) if not hint.is_empty() else ""]
		btn.pressed.connect(func() -> void: GameStore.choose_card_option(opt_key))
		_options_box.add_child(btn)

	visible = true


func show_archive(card_id: String) -> void:
	var card: Dictionary = GameStore.content.cards.get(card_id, {})
	if card.is_empty():
		return
	var c_copy: Dictionary = GameStore.content.ui.get("council", {})
	var archive: Dictionary = card.get("archive", {})
	var is_hypo := bool(archive.get("hypothetical", false))

	_archive_tag.text = String(c_copy.get("hypotheticalHeader", "假设情景")) if is_hypo else String(c_copy.get("archiveHeader", "真实的青山村"))
	_archive_title.text = String(card["title"])
	_archive_text.text = String(archive.get("text", ""))
	_archive_source.text = "出处：%s" % String(archive.get("source", ""))
	_continue_btn.text = String(c_copy.get("continueBtn", "继续"))

	visible = true
	# Smooth flip animation
	_card_panel.pivot_offset = _card_panel.size * 0.5
	var tw := create_tween()
	tw.tween_property(_card_panel, "scale:x", 0.02, 0.16)
	tw.tween_callback(func() -> void:
		_card_panel.add_theme_stylebox_override("panel", _card_style_hypo if is_hypo else _card_style_normal)
		_front_box.visible = false
		_back_box.visible = true
	)
	tw.tween_property(_card_panel, "scale:x", 1.0, 0.20)
	_continue_btn.grab_focus.call_deferred()


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.12, 0.10, 0.56)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card_style_normal = StyleBoxFlat.new()
	_card_style_normal.bg_color = Color(0.958, 0.950, 0.900, 0.99)
	_card_style_normal.border_width_left = 2
	_card_style_normal.border_width_top = 3
	_card_style_normal.border_width_right = 2
	_card_style_normal.border_width_bottom = 3
	_card_style_normal.border_color = Color(0.56, 0.53, 0.41, 1.0)
	_card_style_normal.corner_radius_top_left = 4
	_card_style_normal.corner_radius_top_right = 4
	_card_style_normal.corner_radius_bottom_left = 4
	_card_style_normal.corner_radius_bottom_right = 4
	_card_style_normal.content_margin_left = 42.0
	_card_style_normal.content_margin_right = 42.0
	_card_style_normal.content_margin_top = 32.0
	_card_style_normal.content_margin_bottom = 32.0
	_card_style_normal.shadow_color = Color(0.05, 0.10, 0.08, 0.35)
	_card_style_normal.shadow_size = 24

	_card_style_hypo = _card_style_normal.duplicate()
	_card_style_hypo.bg_color = Color(0.91, 0.92, 0.89, 0.99)

	_card_panel = PanelContainer.new()
	_card_panel.anchor_left = 0.17
	_card_panel.anchor_right = 0.83
	_card_panel.anchor_top = 0.10
	_card_panel.anchor_bottom = 0.90
	_card_panel.offset_left = 0.0
	_card_panel.offset_right = 0.0
	_card_panel.offset_top = 0.0
	_card_panel.offset_bottom = 0.0
	_card_panel.add_theme_stylebox_override("panel", _card_style_normal)
	add_child(_card_panel)

	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_panel.add_child(stack)

	# Front face (COUNCIL)
	_front_box = VBoxContainer.new()
	_front_box.add_theme_constant_override("separation", 16)
	stack.add_child(_front_box)
	_front_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_header_label = Label.new()
	_header_label.add_theme_font_size_override("font_size", 15)
	_header_label.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	_front_box.add_child(_header_label)

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", serif)
	_title_label.add_theme_font_size_override("font_size", 34)
	_front_box.add_child(_title_label)

	_situation_label = Label.new()
	_situation_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_situation_label.add_theme_font_override("font", serif)
	_situation_label.add_theme_font_size_override("font_size", 21)
	_situation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_front_box.add_child(_situation_label)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 12)
	_front_box.add_child(_options_box)

	# Back face (ARCHIVE)
	_back_box = VBoxContainer.new()
	_back_box.visible = false
	_back_box.add_theme_constant_override("separation", 22)
	stack.add_child(_back_box)
	_back_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_archive_tag = Label.new()
	_archive_tag.add_theme_font_size_override("font_size", 16)
	_archive_tag.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	_back_box.add_child(_archive_tag)

	_archive_title = Label.new()
	_archive_title.add_theme_font_override("font", serif)
	_archive_title.add_theme_font_size_override("font_size", 34)
	_back_box.add_child(_archive_title)

	_archive_text = Label.new()
	_archive_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_archive_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_archive_text.add_theme_font_override("font", serif)
	_archive_text.add_theme_font_size_override("font_size", 24)
	_archive_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_back_box.add_child(_archive_text)

	_archive_source = Label.new()
	_archive_source.add_theme_font_size_override("font_size", 15)
	_archive_source.add_theme_color_override("font_color", Color(0.32, 0.42, 0.37, 1.0))
	_archive_source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_back_box.add_child(_archive_source)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	_back_box.add_child(foot)

	_continue_btn = Button.new()
	_continue_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_continue_btn.pressed.connect(func() -> void: GameStore.advance_from_archive())
	foot.add_child(_continue_btn)
