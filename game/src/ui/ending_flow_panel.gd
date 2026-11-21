extends Control
## Handles ROUND_INTRO, FLOW caption, YEAR_END, ENDING, LEDGER, UPSTREAM, and TEASER phases (T14).

signal teaser_site_requested(site_index: int)

const SimStep = preload("res://src/sim/step.gd")
const SimSelectors = preload("res://src/sim/selectors.gd")
const Config = preload("res://src/sim/config.gd")
const Endings = preload("res://src/sim/endings.gd")
const WaterSample = preload("res://src/ui/water_sample.gd")

var _mode: int = -1
var _timer: float = 0.0

# Sub-views
var _intro_view: Control
var _intro_title: Label
var _intro_sub: Label

var _flow_view: Control
var _flow_label: Label
var _flow_continue: Button
var _vial := WaterSample.new()

var _year_end_view: Control
var _ye_title: Label
var _ye_body: Label
var _ye_btn: Button

var _ending_view: Control
var _end_title: Label
var _end_sub: Label
var _end_desc: Label
var _end_act_done: Label

var _ledger_view: Control
var _ledger_title: Label
var _ledger_list: VBoxContainer
var _ledger_rows: Array[Dictionary] = []
var _ledger_shown: int = 0
var _ledger_step_timer: float = 0.0
var _ledger_hint: Label
var _ledger_btn: Button

var _upstream_view: Control
var _up_question: Label
var _up_card_header: Label
var _up_fact_text: Label
var _up_fact_source: Label
var _up_notice: Label
var _up_btn: Button

var _teaser_view: Control
var _teaser_act: Label
var _teaser_title: Label
var _teaser_line: Label
var _teaser_outro: Label
var _teaser_skip_btn: Button
var _teaser_cards: Array = []
var _teaser_index: int = 0
var _teaser_elapsed: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	hide_all()


func hide_all() -> void:
	_mode = -1
	visible = false
	for v in [_intro_view, _flow_view, _year_end_view, _ending_view, _ledger_view, _upstream_view, _teaser_view]:
		v.visible = false


func show_round_intro(round_num: int) -> void:
	hide_all()
	_mode = GameStore.Phase.ROUND_INTRO
	_timer = 0.0
	var ui_copy: Dictionary = GameStore.content.ui
	var labels: Array = ui_copy.get("roundLabels", [])
	var subs: Array = ui_copy.get("roundSubtitles", [])
	var idx := clampi(round_num - 1, 0, maxi(labels.size() - 1, 0))
	_intro_title.text = String(labels[idx]) if idx < labels.size() else "第 %d 回合" % round_num
	_intro_sub.text = String(subs[idx]) if idx < subs.size() else ""
	_intro_view.visible = true
	visible = true


func show_flow() -> void:
	hide_all()
	_mode = GameStore.phase
	var hud_copy: Dictionary = GameStore.content.ui.get("hud", {})
	var state := GameStore.sim
	var rep := GameStore.last_report
	var water: String = GameStore.content.ui["roundtable"]["classShort"][int(state["waterClass"]) - 1]
	_flow_label.text = String(hud_copy["flowResult"]) % [water, state["fund"], rep["residents"],
		SimSelectors.signed_count(state) - rep["defected"].size(), rep["guests"], rep["localMoney"]]
	_flow_continue.visible = _mode == GameStore.Phase.FOLLOWUP_FLOW
	_vial.hide()
	_flow_label.get_parent().show()
	if _flow_continue.visible:
		_flow_continue.text = GameStore.content.ui["roundtable"]["returnToLedger"]
		_flow_label.text += "\n" + String(hud_copy["observedLoad"]) % [rep["arrival"], rep["load"]]
		var source_index: int = state["reports"].size() - 1 - GameStore.SimConfig.DELAY_ROUNDS
		var source: Dictionary = state["reports"][source_index] if source_index >= 0 else {}
		if source.has("market"):
			_flow_label.text += "\n" + String(GameStore.content.ui["marketDay"]["sample"]) % [source["guests"], source["visitorLoad"]]
		if rep.has("market") or source.has("market"):
			_vial.prepare(rep)
			_vial.show()
			_flow_continue.hide()
			_flow_label.get_parent().hide()
	_flow_label.get_parent().anchor_top = 0.75 if _mode == GameStore.Phase.FOLLOWUP_FLOW else 0.85
	_flow_view.visible = true
	visible = true


func holding_sample() -> bool:
	return _mode == GameStore.Phase.FOLLOWUP_FLOW and _vial.visible


func show_year_end() -> void:
	hide_all()
	_mode = GameStore.Phase.YEAR_END
	var e_copy: Dictionary = GameStore.content.ui.get("endings", {})
	var w_names: Dictionary = GameStore.content.ui.get("waterClassNames", {})
	var w_class := int(GameStore.sim["waterClass"])
	var w_text := String(w_names.get(str(w_class), "Ⅲ类"))
	var signed_n := SimSelectors.signed_count(GameStore.sim)
	_ye_title.text = String(e_copy.get("yearEndTitle", "二〇一七年末 · 龙坞水质公示"))
	_ye_body.text = "三年六季流转已毕。\n\n龙坞水库终期水质：%s\n纳入护水托管人家：%d / 8 户" % [w_text, signed_n]
	_ye_btn.text = String(e_copy.get("yearEndContinue", "查看结局"))
	_year_end_view.visible = true
	visible = true
	_ye_btn.grab_focus.call_deferred()


func show_ending() -> void:
	hide_all()
	_mode = GameStore.Phase.ENDING
	_timer = 0.0
	var ending_id := SimStep.ending_of(GameStore.sim)
	var e_copy: Dictionary = GameStore.content.ui.get("endings", {})
	var item: Dictionary = e_copy.get("items", {}).get(ending_id, {})
	_end_title.text = String(item.get("title", "见青山"))
	_end_sub.text = String(item.get("subtitle", ""))
	_end_desc.text = String(item.get("desc", ""))
	_end_act_done.text = String(e_copy.get("actComplete", "第一幕 · 完"))
	_end_act_done.visible = false
	_ending_view.visible = true
	visible = true


func show_ledger() -> void:
	hide_all()
	_mode = GameStore.Phase.LEDGER
	var e_copy: Dictionary = GameStore.content.ui.get("endings", {})
	var outcome: Array = GameStore.content.ui["roundtable"]["outcomes"][Endings.campaign_ending(GameStore.sim)]
	_ledger_title.text = "%s   /   %s" % [e_copy["ledgerTitle"], outcome[0]]
	_ledger_hint.text = String(e_copy.get("ledgerHint", "点击屏幕可加快展开"))
	_ledger_hint.visible = true
	_ledger_btn.text = String(e_copy.get("ledgerContinue", "继续"))
	_ledger_btn.visible = false

	for c in _ledger_list.get_children():
		c.queue_free()
	var state := GameStore.sim
	_ledger_rows = SimStep.ledger_lines(state, GameStore.content.ledger)
	var rep: Dictionary = state["reports"].back()
	var copy: Dictionary = GameStore.content.ui["roundtable"]
	for row: Dictionary in _ledger_rows:
		match row["who"]:
			"reservoir":
				row["text"] = String(copy["ledgerWater"]) % [copy["classShort"][int(state["waterClass"]) - 1], rep["cAfter"]]
			"fund":
				row["text"] = String(copy["ledgerMoney"]) % [state["fund"], rep["localMoney"], rep["arrears"].size()]
			"you":
				row["text"] = String(copy["ledgerPeople"]) % [state["minutes"].size(), Config.BASE_RESIDENTS + int(state["newResidents"]), state["newResidents"]]
	_ledger_shown = 0
	_ledger_step_timer = 0.0
	_ledger_view.visible = true
	visible = true
	_reveal_ledger_row()


func show_upstream() -> void:
	hide_all()
	_mode = GameStore.Phase.UPSTREAM
	var e_copy: Dictionary = GameStore.content.ui.get("endings", {})
	var facts: Array = GameStore.content.facts
	var fact: Dictionary = facts[int(GameStore.sim.get("seed", 1)) % maxi(facts.size(), 1)] if not facts.is_empty() else {}
	_up_question.text = String(e_copy.get("upstreamQuestion", "你喝的水，从哪里来？"))
	_up_card_header.text = String(e_copy.get("upstreamCardHeader", "真实的青山村 · 数据档案"))
	_up_fact_text.text = String(fact.get("text", ""))
	_up_fact_source.text = "出处：%s" % String(fact.get("source", ""))
	_up_notice.text = String(GameStore.content.ui.get("fictionNotice", "基于公开报道的虚构创作"))
	_up_btn.text = String(e_copy.get("upstreamContinue", "查看第二、三幕预告"))
	_upstream_view.visible = true
	visible = true
	_up_btn.grab_focus.call_deferred()


func show_teaser() -> void:
	hide_all()
	_mode = GameStore.Phase.TEASER
	var copy: Dictionary = GameStore.content.ui["roundtable"]
	_teaser_cards = []
	for entry: Dictionary in GameStore.sim["minutes"]:
		var chapter: Dictionary = GameStore.content.chapters[entry["chapter"]]
		var motion: Dictionary = chapter["motions"][entry["motion"]]
		_teaser_cards.append({"actLabel": chapter["name"], "title": motion["title"], "line": motion["result"], "siteIndex": chapter["site"]})
	_teaser_index = 0
	_teaser_elapsed = 0.0
	_teaser_outro.text = copy["reviewLine"]
	_teaser_outro.visible = false
	_teaser_skip_btn.text = copy["backTitle"]
	_teaser_view.visible = true
	visible = true
	_apply_teaser_card(0)


func handle_confirm() -> bool:
	match _mode:
		GameStore.Phase.FOLLOWUP_FLOW:
			if holding_sample() and not _vial.filled:
				_vial.take_sample()
			else:
				GameStore.finish_flow_animation()
			return true
		GameStore.Phase.ROUND_INTRO:
			GameStore.advance_from_round_intro()
			return true
		GameStore.Phase.YEAR_END:
			GameStore.advance_from_year_end()
			return true
		GameStore.Phase.ENDING:
			GameStore.advance_from_ending()
			return true
		GameStore.Phase.LEDGER:
			if _ledger_shown < _ledger_rows.size():
				_reveal_ledger_row()
			else:
				GameStore.advance_from_ledger()
			return true
		GameStore.Phase.UPSTREAM:
			GameStore.advance_from_upstream()
			return true
		GameStore.Phase.TEASER:
			GameStore.finish_teaser()
			return true
	return false


func _process(delta: float) -> void:
	if not visible:
		return
	match _mode:
		GameStore.Phase.ROUND_INTRO:
			_timer += delta
			if _timer >= 1.5:
				GameStore.advance_from_round_intro()
		GameStore.Phase.ENDING:
			_timer += delta
			if _timer >= 3.8 and not _end_act_done.visible:
				_end_act_done.visible = true
			if _timer >= 6.0:
				GameStore.advance_from_ending()
		GameStore.Phase.LEDGER:
			if _ledger_shown < _ledger_rows.size():
				_ledger_step_timer += delta
				if _ledger_step_timer >= 1.2:
					_ledger_step_timer = 0.0
					_reveal_ledger_row()
		GameStore.Phase.TEASER:
			_teaser_elapsed += delta
			var card_dur := 5.5
			if _teaser_index < _teaser_cards.size():
				if _teaser_elapsed >= card_dur:
					_teaser_elapsed = 0.0
					_teaser_index += 1
					if _teaser_index < _teaser_cards.size():
						_apply_teaser_card(_teaser_index)
					else:
						_teaser_act.visible = false
						_teaser_title.visible = false
						_teaser_line.visible = false
						_teaser_outro.visible = true
			else:
				if _teaser_elapsed >= 4.0:
					GameStore.finish_teaser()


func _apply_teaser_card(idx: int) -> void:
	if idx < 0 or idx >= _teaser_cards.size():
		return
	var card: Dictionary = _teaser_cards[idx]
	_teaser_act.visible = true
	_teaser_title.visible = true
	_teaser_line.visible = true
	_teaser_act.text = String(card.get("actLabel", ""))
	_teaser_title.text = String(card.get("title", ""))
	_teaser_line.text = String(card.get("line", ""))
	teaser_site_requested.emit(int(card.get("siteIndex", 0)))


func _reveal_ledger_row() -> void:
	if _ledger_shown >= _ledger_rows.size():
		_ledger_hint.visible = false
		_ledger_btn.visible = true
		return
	var row: Dictionary = _ledger_rows[_ledger_shown]
	var who_labels: Dictionary = GameStore.content.ui.get("endings", {}).get("whoLabels", {})
	var who_name: String = String(who_labels.get(String(row["who"]), String(row["who"])))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	hbox.modulate.a = 0.0
	var left := Label.new()
	left.text = who_name
	left.custom_minimum_size = Vector2(110, 0)
	left.add_theme_font_size_override("font_size", 17)
	left.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	hbox.add_child(left)

	var right := Label.new()
	right.text = String(row["text"])
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_theme_font_size_override("font_size", 17)
	hbox.add_child(right)

	_ledger_list.add_child(hbox)
	var tw := create_tween()
	tw.tween_property(hbox, "modulate:a", 1.0, 0.5)

	_ledger_shown += 1
	if _ledger_shown >= _ledger_rows.size():
		_ledger_hint.visible = false
		_ledger_btn.visible = true
		_ledger_btn.grab_focus.call_deferred()


func _full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _frac_rect(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])

	# 1. ROUND_INTRO
	_intro_view = ColorRect.new()
	_intro_view.color = Color(0.933, 0.933, 0.886, 0.88)
	_intro_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro_view.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			GameStore.advance_from_round_intro()
	)
	add_child(_intro_view)
	_full_rect(_intro_view)
	var iv := VBoxContainer.new()
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 12)
	_intro_view.add_child(iv)
	_full_rect(iv)
	_intro_title = Label.new()
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title.add_theme_font_override("font", serif)
	_intro_title.add_theme_font_size_override("font_size", 58)
	iv.add_child(_intro_title)
	_intro_sub = Label.new()
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub.add_theme_font_size_override("font_size", 20)
	_intro_sub.add_theme_color_override("font_color", Color(0.32, 0.42, 0.37, 1.0))
	iv.add_child(_intro_sub)

	# 2. FLOW caption (non-blocking)
	_flow_view = Control.new()
	_flow_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flow_view)
	_full_rect(_flow_view)
	var fp := PanelContainer.new()
	fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fstyle := StyleBoxFlat.new()
	fstyle.bg_color = Color(0.10, 0.16, 0.14, 0.84)
	fstyle.corner_radius_top_left = 4
	fstyle.corner_radius_top_right = 4
	fstyle.corner_radius_bottom_left = 4
	fstyle.corner_radius_bottom_right = 4
	fstyle.content_margin_left = 20.0
	fstyle.content_margin_right = 20.0
	fp.add_theme_stylebox_override("panel", fstyle)
	_flow_view.add_child(fp)
	_frac_rect(fp, 0.22, 0.85, 0.78, 0.94)
	_flow_label = Label.new()
	_flow_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flow_label.add_theme_font_override("font", serif)
	_flow_label.add_theme_font_size_override("font_size", 20)
	_flow_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88, 1.0))
	fp.add_child(_flow_label)
	_flow_view.add_child(_vial)
	_frac_rect(_vial, 0.40, 0.47, 0.60, 0.73)
	_vial.sampled.connect(func() -> void:
		if holding_sample():
			fp.show()
			_flow_continue.show()
			_flow_continue.grab_focus()
	)
	_flow_continue = Button.new()
	_flow_continue.theme_type_variation = &"GuideButton"
	_flow_continue.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_flow_continue.pressed.connect(GameStore.finish_flow_animation)
	_flow_view.add_child(_flow_continue)
	_frac_rect(_flow_continue, 0.80, 0.87, 0.95, 0.93)

	# 3. YEAR_END notice board
	_year_end_view = ColorRect.new()
	_year_end_view.color = Color(0.08, 0.14, 0.12, 0.65)
	_year_end_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_year_end_view)
	_full_rect(_year_end_view)
	var yep := PanelContainer.new()
	var ystyle := StyleBoxFlat.new()
	ystyle.bg_color = Color(0.14, 0.22, 0.19, 0.97)
	ystyle.border_width_left = 6
	ystyle.border_width_top = 6
	ystyle.border_width_right = 6
	ystyle.border_width_bottom = 6
	ystyle.border_color = Color(0.48, 0.34, 0.22, 1.0)
	ystyle.content_margin_left = 40.0
	ystyle.content_margin_right = 40.0
	ystyle.content_margin_top = 34.0
	ystyle.content_margin_bottom = 34.0
	yep.add_theme_stylebox_override("panel", ystyle)
	_year_end_view.add_child(yep)
	_frac_rect(yep, 0.22, 0.20, 0.78, 0.80)
	var yv := VBoxContainer.new()
	yv.add_theme_constant_override("separation", 24)
	yep.add_child(yv)
	_ye_title = Label.new()
	_ye_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ye_title.add_theme_font_override("font", serif)
	_ye_title.add_theme_font_size_override("font_size", 32)
	_ye_title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86, 1.0))
	yv.add_child(_ye_title)
	_ye_body = Label.new()
	_ye_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ye_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ye_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ye_body.add_theme_font_override("font", serif)
	_ye_body.add_theme_font_size_override("font_size", 24)
	_ye_body.add_theme_color_override("font_color", Color(0.93, 0.94, 0.88, 1.0))
	yv.add_child(_ye_body)
	var yf := HBoxContainer.new()
	yf.alignment = BoxContainer.ALIGNMENT_CENTER
	yv.add_child(yf)
	_ye_btn = Button.new()
	_ye_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ye_btn.pressed.connect(func() -> void: GameStore.advance_from_year_end())
	yf.add_child(_ye_btn)

	# 4. ENDING cinematic title overlay
	_ending_view = Control.new()
	_ending_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_ending_view.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _timer >= 2.0:
			GameStore.advance_from_ending()
	)
	add_child(_ending_view)
	_full_rect(_ending_view)
	var eshade := ColorRect.new()
	eshade.color = Color(0.06, 0.12, 0.10, 0.34)
	eshade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_view.add_child(eshade)
	_full_rect(eshade)
	var evbox := VBoxContainer.new()
	evbox.alignment = BoxContainer.ALIGNMENT_CENTER
	evbox.add_theme_constant_override("separation", 12)
	evbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_view.add_child(evbox)
	_frac_rect(evbox, 0.15, 0.54, 0.85, 0.93)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_override("font", serif)
	_end_title.add_theme_font_size_override("font_size", 64)
	_end_title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	_end_title.add_theme_constant_override("outline_size", 6)
	_end_title.add_theme_color_override("font_outline_color", Color(0.06, 0.12, 0.10, 0.82))
	evbox.add_child(_end_title)
	_end_sub = Label.new()
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.add_theme_font_size_override("font_size", 20)
	_end_sub.add_theme_color_override("font_color", Color(0.98, 0.86, 0.62, 1.0))
	_end_sub.add_theme_constant_override("outline_size", 3)
	_end_sub.add_theme_color_override("font_outline_color", Color(0.06, 0.12, 0.10, 0.78))
	evbox.add_child(_end_sub)
	_end_desc = Label.new()
	_end_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_desc.add_theme_font_size_override("font_size", 18)
	_end_desc.add_theme_color_override("font_color", Color(0.96, 0.95, 0.89, 1.0))
	_end_desc.add_theme_constant_override("outline_size", 3)
	_end_desc.add_theme_color_override("font_outline_color", Color(0.06, 0.12, 0.10, 0.78))
	evbox.add_child(_end_desc)
	_end_act_done = Label.new()
	_end_act_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_act_done.add_theme_font_override("font", serif)
	_end_act_done.add_theme_font_size_override("font_size", 24)
	_end_act_done.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85, 1.0))
	evbox.add_child(_end_act_done)

	# 5. LEDGER full-screen Xuan paper scroll
	_ledger_view = ColorRect.new()
	_ledger_view.color = Color(0.953, 0.945, 0.891, 0.98)
	_ledger_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_ledger_view.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _ledger_shown < _ledger_rows.size():
				_ledger_step_timer = 0.0
				_reveal_ledger_row()
	)
	add_child(_ledger_view)
	_full_rect(_ledger_view)
	var lm := MarginContainer.new()
	lm.add_theme_constant_override("margin_left", 84)
	lm.add_theme_constant_override("margin_right", 84)
	lm.add_theme_constant_override("margin_top", 38)
	lm.add_theme_constant_override("margin_bottom", 34)
	_ledger_view.add_child(lm)
	_full_rect(lm)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 16)
	lm.add_child(lv)
	_ledger_title = Label.new()
	_ledger_title.add_theme_font_override("font", serif)
	_ledger_title.add_theme_font_size_override("font_size", 36)
	lv.add_child(_ledger_title)
	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(lscroll)
	_ledger_list = VBoxContainer.new()
	_ledger_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ledger_list.add_theme_constant_override("separation", 12)
	lscroll.add_child(_ledger_list)
	var lfoot := HBoxContainer.new()
	lv.add_child(lfoot)
	_ledger_hint = Label.new()
	_ledger_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ledger_hint.add_theme_font_size_override("font_size", 15)
	_ledger_hint.add_theme_color_override("font_color", Color(0.36, 0.44, 0.40, 1.0))
	lfoot.add_child(_ledger_hint)
	_ledger_btn = Button.new()
	_ledger_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ledger_btn.pressed.connect(func() -> void: GameStore.advance_from_ledger())
	lfoot.add_child(_ledger_btn)

	# 6. UPSTREAM real data card
	_upstream_view = ColorRect.new()
	_upstream_view.color = Color(0.945, 0.938, 0.885, 0.97)
	_upstream_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_upstream_view)
	_full_rect(_upstream_view)
	var uv := VBoxContainer.new()
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_theme_constant_override("separation", 28)
	_upstream_view.add_child(uv)
	_frac_rect(uv, 0.16, 0.12, 0.84, 0.88)
	_up_question = Label.new()
	_up_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_up_question.add_theme_font_override("font", serif)
	_up_question.add_theme_font_size_override("font_size", 50)
	uv.add_child(_up_question)
	var up_card := PanelContainer.new()
	up_card.theme_type_variation = &"GuidePanel"
	uv.add_child(up_card)
	var ucv := VBoxContainer.new()
	ucv.add_theme_constant_override("separation", 14)
	up_card.add_child(ucv)
	_up_card_header = Label.new()
	_up_card_header.add_theme_font_size_override("font_size", 16)
	_up_card_header.add_theme_color_override("font_color", Color(0.64, 0.27, 0.20, 1.0))
	ucv.add_child(_up_card_header)
	_up_fact_text = Label.new()
	_up_fact_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_up_fact_text.add_theme_font_override("font", serif)
	_up_fact_text.add_theme_font_size_override("font_size", 23)
	ucv.add_child(_up_fact_text)
	_up_fact_source = Label.new()
	_up_fact_source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_up_fact_source.add_theme_font_size_override("font_size", 15)
	_up_fact_source.add_theme_color_override("font_color", Color(0.32, 0.42, 0.37, 1.0))
	ucv.add_child(_up_fact_source)
	_up_notice = Label.new()
	_up_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_up_notice.add_theme_font_size_override("font_size", 15)
	uv.add_child(_up_notice)
	var ufoot := HBoxContainer.new()
	ufoot.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_child(ufoot)
	_up_btn = Button.new()
	_up_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_up_btn.pressed.connect(func() -> void: GameStore.advance_from_upstream())
	ufoot.add_child(_up_btn)

	# 7. TEASER montage overlay
	_teaser_view = Control.new()
	_teaser_view.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_teaser_view)
	_full_rect(_teaser_view)
	var tshade := ColorRect.new()
	tshade.color = Color(0.05, 0.10, 0.08, 0.42)
	tshade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teaser_view.add_child(tshade)
	_full_rect(tshade)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 10)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teaser_view.add_child(tv)
	_frac_rect(tv, 0.14, 0.56, 0.86, 0.86)
	_teaser_act = Label.new()
	_teaser_act.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teaser_act.add_theme_font_size_override("font_size", 17)
	_teaser_act.add_theme_color_override("font_color", Color(0.98, 0.84, 0.54, 1.0))
	tv.add_child(_teaser_act)
	_teaser_title = Label.new()
	_teaser_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teaser_title.add_theme_font_override("font", serif)
	_teaser_title.add_theme_font_size_override("font_size", 46)
	_teaser_title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	tv.add_child(_teaser_title)
	_teaser_line = Label.new()
	_teaser_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teaser_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_teaser_line.add_theme_font_size_override("font_size", 20)
	_teaser_line.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88, 1.0))
	tv.add_child(_teaser_line)
	_teaser_outro = Label.new()
	_teaser_outro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teaser_outro.add_theme_font_override("font", serif)
	_teaser_outro.add_theme_font_size_override("font_size", 44)
	_teaser_outro.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	tv.add_child(_teaser_outro)

	_teaser_skip_btn = Button.new()
	_teaser_skip_btn.anchor_left = 1.0
	_teaser_skip_btn.anchor_right = 1.0
	_teaser_skip_btn.anchor_top = 1.0
	_teaser_skip_btn.anchor_bottom = 1.0
	_teaser_skip_btn.offset_left = -180.0
	_teaser_skip_btn.offset_right = -36.0
	_teaser_skip_btn.offset_top = -76.0
	_teaser_skip_btn.offset_bottom = -32.0
	_teaser_skip_btn.theme_type_variation = &"GuideButton"
	_teaser_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_teaser_skip_btn.pressed.connect(func() -> void: GameStore.finish_teaser())
	_teaser_view.add_child(_teaser_skip_btn)
