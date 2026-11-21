extends Control
## Negotiation offer card panel for OFFER phase (T10).

const SimConfig = preload("res://src/sim/config.gd")
const SimNegotiate = preload("res://src/sim/negotiate.gd")
const SimSelectors = preload("res://src/sim/selectors.gd")

var _household_id: String = ""
var _selected_tier: float = 1.0
var _help_need: bool = false
var _assign_guard: bool = false
var _counter_tier: float = 0.0

var _title_label: Label
var _mode_label: Label
var _tier_buttons: Dictionary = {}
var _help_check: CheckButton
var _help_reason: Label
var _guard_check: CheckButton
var _guard_reason: Label
var _propose_btn: Button
var _cancel_btn: Button
var _offer_form: VBoxContainer
var _result_box: VBoxContainer
var _result_label: Label
var _accept_counter_btn: Button
var _back_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_for_household(id: String) -> void:
	_household_id = id
	_selected_tier = 1.0
	_help_need = false
	_assign_guard = false
	_counter_tier = 0.0
	_offer_form.visible = true
	_result_box.visible = false
	_refresh_form()
	visible = true


func _refresh_form() -> void:
	var state: Dictionary = GameStore.sim
	var rec: Dictionary = GameStore.content.households[_household_id]
	var cfg: Dictionary = SimConfig.household_config(_household_id)
	var ui_copy: Dictionary = GameStore.content.ui
	var o_copy: Dictionary = ui_copy.get("offer", {})
	var mode_names: Dictionary = ui_copy.get("modeNames", {})
	var mode: String = String(state["contractMode"])
	var signed: bool = state["households"][_household_id]["signed"] != null

	_title_label.text = "%s · %s（%.1f 亩）" % [String(o_copy.get("title", "拟定条件")), String(rec["name"]), float(cfg["area"])]
	_mode_label.text = "%s%s" % [String(o_copy.get("modePrefix", "当前流转规矩：")), String(mode_names.get(mode, mode))]
	if signed:
		_title_label.text = "%s · %s" % [o_copy["followUp"], rec["name"]]
		_mode_label.text = o_copy["existingContract"]

	# Attachments
	var help_check := SimNegotiate.can_help_need(state, _household_id)
	var help_cost: float = float(cfg["need"].get("cost", 0.0))
	_help_check.text = String(o_copy.get("helpNeedTitle", "先帮解眼前急需"))
	_help_check.disabled = not bool(help_check["ok"])
	if _help_check.disabled:
		_help_need = false
		_help_check.button_pressed = false
		_help_reason.text = String(help_check["reason"])
	else:
		_help_check.button_pressed = _help_need
		_help_reason.text = String(o_copy.get("helpNeedDesc", "立即支出 %.2f 万，视野 +1")) % help_cost

	var guard_check := SimNegotiate.can_assign_guard(state, _household_id)
	_guard_check.text = String(o_copy.get("guardTitle", "聘为本村护水员"))
	_guard_check.disabled = not bool(guard_check["ok"])
	if _guard_check.disabled:
		_assign_guard = false
		_guard_check.button_pressed = false
		_guard_reason.text = String(guard_check["reason"])
	else:
		_guard_check.button_pressed = _assign_guard
		_guard_reason.text = String(o_copy.get("guardDesc", "每回合工资 0.5 万，视野每回合 +0.5（空位：%d）")) % int(state["guardSlots"])

	# Tier buttons
	var extra_cost: float = help_cost if _help_need else 0.0
	var tier_labels := {
		0.8: String(o_copy.get("tier80", "八成补偿")),
		1.0: String(o_copy.get("tier100", "十成补偿")),
		1.2: String(o_copy.get("tier120", "十二成补偿")),
	}
	var any_affordable := false
	for tier: float in SimConfig.TIERS:
		var btn: Button = _tier_buttons[tier]
		btn.get_parent().visible = not signed
		var cost := SimSelectors.offer_cost_preview(state, _household_id, tier)
		var fmt := String(o_copy.get("buyoutFormat", "一次付 %.2f 万")) if mode == "buyout" else String(o_copy.get("perRoundFormat", "%.2f 万 / 回合"))
		var affordable := SimNegotiate.can_afford_tier(state, _household_id, tier, extra_cost)
		btn.text = "%s\n%s%s" % [tier_labels[tier], fmt % cost, "" if affordable else "\n（余额不足）"]
		btn.disabled = not affordable
		if affordable:
			any_affordable = true
		btn.button_pressed = is_equal_approx(_selected_tier, tier)
		btn.theme_type_variation = &"" if btn.button_pressed else &"PaperButton"
	_propose_btn.text = String(o_copy.get("propose", "提出条件"))
	_cancel_btn.text = String(o_copy.get("cancel", "再想想"))
	_propose_btn.disabled = not any_affordable and not _help_need and not _assign_guard
	if signed:
		_propose_btn.text = o_copy["followUpConfirm"]
		_propose_btn.disabled = not (_help_need or _assign_guard)


func _on_tier_selected(tier: float) -> void:
	_selected_tier = tier
	_refresh_form()


func _on_propose() -> void:
	var offer := GameStore.propose_offer(_selected_tier, _help_need, _assign_guard)
	var o_copy: Dictionary = GameStore.content.ui.get("offer", {})
	var kind: String = String(offer.get("kind", "refuse"))
	_offer_form.visible = false
	_result_box.visible = true
	_accept_counter_btn.visible = false
	_back_btn.text = String(o_copy.get("backDialog", "回到对话"))

	match kind:
		"supported":
			_result_label.text = o_copy["resultSupported"]
		"accept":
			_result_label.text = String(o_copy.get("resultAccept", "对方点点头，在红纸合同上按下了手印。"))
		"counter":
			_counter_tier = float(offer.get("tier", 1.2))
			var pct := int(round(_counter_tier * 100.0))
			_result_label.text = String(o_copy.get("resultCounter", "对方还价到 %d%%")) % pct
			_accept_counter_btn.text = "%s（%d%%）" % [String(o_copy.get("acceptCounter", "就这么定")), pct]
			_accept_counter_btn.visible = true
		_:
			_result_label.text = String(o_copy.get("resultRefuse", "对方暂时婉拒了条件，改日还能再谈。"))


func _on_accept_counter() -> void:
	var res := GameStore.accept_counter(_counter_tier)
	var o_copy: Dictionary = GameStore.content.ui.get("offer", {})
	_accept_counter_btn.visible = false
	if String(res.get("kind", "")) == "accept":
		_result_label.text = String(o_copy.get("resultAccept", "对方点点头，在红纸合同上按下了手印。"))
	else:
		_result_label.text = String(o_copy.get("resultRefuse", "条件暂未达成。"))


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.14, 0.12, 0.42)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.14
	panel.anchor_right = 0.86
	panel.anchor_top = 0.22
	panel.anchor_bottom = 0.86
	panel.offset_left = 0.0
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.958, 0.950, 0.900, 0.99)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.60, 0.57, 0.45, 1.0)
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	style.content_margin_top = 24.0
	style.content_margin_bottom = 24.0
	style.shadow_color = Color(0.08, 0.14, 0.12, 0.32)
	style.shadow_size = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 16)
	panel.add_child(root_box)

	var head := HBoxContainer.new()
	root_box.add_child(head)
	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_override("font", serif)
	_title_label.add_theme_font_size_override("font_size", 28)
	head.add_child(_title_label)

	_mode_label = Label.new()
	_mode_label.add_theme_font_size_override("font_size", 16)
	_mode_label.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	head.add_child(_mode_label)

	# Offer form
	_offer_form = VBoxContainer.new()
	_offer_form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_offer_form.add_theme_constant_override("separation", 16)
	root_box.add_child(_offer_form)

	var tiers_row := HBoxContainer.new()
	tiers_row.add_theme_constant_override("separation", 16)
	tiers_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_offer_form.add_child(tiers_row)

	for tier: float in SimConfig.TIERS:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_tier_selected.bind(tier))
		tiers_row.add_child(btn)
		_tier_buttons[tier] = btn

	var addons := VBoxContainer.new()
	addons.add_theme_constant_override("separation", 8)
	_offer_form.add_child(addons)

	var help_row := HBoxContainer.new()
	help_row.add_theme_constant_override("separation", 14)
	addons.add_child(help_row)
	_help_check = CheckButton.new()
	_help_check.theme_type_variation = &"PaperButton"
	_help_check.add_theme_color_override("font_color", Color(0.14, 0.24, 0.20, 1.0))
	_help_check.add_theme_color_override("font_hover_color", Color(0.14, 0.24, 0.20, 1.0))
	_help_check.add_theme_color_override("font_pressed_color", Color(0.64, 0.27, 0.20, 1.0))
	_help_check.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.44, 0.85))
	_help_check.toggled.connect(func(on: bool) -> void:
		_help_need = on
		_refresh_form()
	)
	help_row.add_child(_help_check)
	_help_reason = Label.new()
	_help_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_reason.add_theme_font_size_override("font_size", 15)
	_help_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_row.add_child(_help_reason)

	var guard_row := HBoxContainer.new()
	guard_row.add_theme_constant_override("separation", 14)
	addons.add_child(guard_row)
	_guard_check = CheckButton.new()
	_guard_check.theme_type_variation = &"PaperButton"
	_guard_check.add_theme_color_override("font_color", Color(0.14, 0.24, 0.20, 1.0))
	_guard_check.add_theme_color_override("font_hover_color", Color(0.14, 0.24, 0.20, 1.0))
	_guard_check.add_theme_color_override("font_pressed_color", Color(0.64, 0.27, 0.20, 1.0))
	_guard_check.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.44, 0.85))
	_guard_check.toggled.connect(func(on: bool) -> void:
		_assign_guard = on
		_refresh_form()
	)
	guard_row.add_child(_guard_check)
	_guard_reason = Label.new()
	_guard_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guard_reason.add_theme_font_size_override("font_size", 15)
	_guard_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guard_row.add_child(_guard_reason)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 16)
	_offer_form.add_child(actions)

	_cancel_btn = Button.new()
	_cancel_btn.theme_type_variation = &"PaperButton"
	_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cancel_btn.pressed.connect(func() -> void: GameStore.close_offer())
	actions.add_child(_cancel_btn)

	_propose_btn = Button.new()
	_propose_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_propose_btn.pressed.connect(_on_propose)
	actions.add_child(_propose_btn)

	# Result view
	_result_box = VBoxContainer.new()
	_result_box.visible = false
	_result_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_box.add_theme_constant_override("separation", 24)
	root_box.add_child(_result_box)

	_result_label = Label.new()
	_result_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result_label.add_theme_font_override("font", serif)
	_result_label.add_theme_font_size_override("font_size", 24)
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_box.add_child(_result_label)

	var res_actions := HBoxContainer.new()
	res_actions.alignment = BoxContainer.ALIGNMENT_END
	res_actions.add_theme_constant_override("separation", 16)
	_result_box.add_child(res_actions)

	_accept_counter_btn = Button.new()
	_accept_counter_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_accept_counter_btn.pressed.connect(_on_accept_counter)
	res_actions.add_child(_accept_counter_btn)

	_back_btn = Button.new()
	_back_btn.theme_type_variation = &"PaperButton"
	_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_btn.pressed.connect(func() -> void: GameStore.close_offer())
	res_actions.add_child(_back_btn)
