extends Control
## The village ledger shares the same water, people and money as the map.

signal journal_toggled(open: bool)

const Config = preload("res://src/sim/config.gd")
const Progress = preload("res://src/sim/progress.gd")
const Table = preload("res://src/sim/roundtable.gd")
const Selectors = preload("res://src/sim/selectors.gd")
const Endings = preload("res://src/sim/endings.gd")
const Tickets = preload("res://src/ui/guest_tickets.gd")

const INK := Color("#183e33")
const MOSS := Color("#51675a")
const RUST := Color("#93462f")
const PAPER := Color("#f6f2e5")
const CREAM := Color("#fbf6e4")
const SAGE := Color("#bac8ae")
const GOLD := Color("#ead397")

var journal_open := false
var chapter_id := ""
var selected_motion := ""
var _side: VBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _serif := SystemFont.new()
var _copy: Dictionary
var _journal: Dictionary
var _chapter: Dictionary
var primary_button: Button
var choice_buttons: Dictionary = {}
var ticket_buttons: Dictionary = {}
var delegate_button: Button
var _delegating := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_serif.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])
	_copy = GameStore.content.ui["roundtable"]
	_journal = GameStore.content.ui["journal"]
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.09, 0.07, 0.63)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 0)
	add_child(spread)
	spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spread.anchor_left = 0.045
	spread.anchor_right = 0.955
	spread.anchor_top = 0.045
	spread.anchor_bottom = 0.955
	_side = _column(spread, INK, 258, false)
	_body = _column(spread, PAPER, 0, true)


func _column(parent: Control, color: Color, width: int, main: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	if main:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_left = 30 if main else 21
	style.content_margin_right = 30 if main else 21
	style.content_margin_top = 24
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	if main:
		_scroll = scroll
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	return box


func _label(box: Control, caption: String, size_pt: int = 17, color: Color = INK, serif: bool = false) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_pt)
	label.add_theme_color_override("font_color", color)
	if serif:
		label.add_theme_font_override("font", _serif)
	box.add_child(label)
	return label


func _button(box: Control, caption: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	if not primary:
		button.theme_type_variation = &"PaperButton"
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 38
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	box.add_child(button)
	return button


func _rule(box: Control, color: Color = Color("#cad0bd")) -> void:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)


func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func show_screen() -> void:
	var phase := GameStore.phase
	_delegating = false
	visible = journal_open or phase in [GameStore.Phase.FIELDWORK, GameStore.Phase.ROUND_TABLE, GameStore.Phase.MINUTES]
	if not visible:
		return
	var new_id := Table.current_chapter(GameStore.sim)
	if phase == GameStore.Phase.MINUTES:
		new_id = GameStore.sim["minutes"].back()["chapter"]
	if new_id.is_empty():
		new_id = "water"
	if new_id != chapter_id or selected_motion.is_empty():
		selected_motion = Config.MOTIONS[new_id].keys()[0]
	chapter_id = new_id
	_chapter = GameStore.content.chapters[chapter_id]
	_refresh()
	_scroll.scroll_vertical = 0


func toggle_journal() -> void:
	journal_open = not journal_open
	journal_toggled.emit(journal_open)
	show_screen()


func _refresh() -> void:
	_clear(_side)
	_clear(_body)
	choice_buttons.clear()
	ticket_buttons.clear()
	delegate_button = null
	primary_button = null
	_draw_side()
	if journal_open:
		_draw_journal()
	elif GameStore.phase == GameStore.Phase.FIELDWORK:
		_draw_fieldwork()
	elif GameStore.phase == GameStore.Phase.ROUND_TABLE:
		_draw_hearing()
	else:
		_draw_minutes()


func _class_name_for(water_class: int) -> String:
	return _copy["classShort"][water_class - 1]


func _draw_side() -> void:
	var state := GameStore.sim
	var minute_page := GameStore.phase == GameStore.Phase.MINUTES
	var mode: String = _copy["hearing"]
	if journal_open:
		mode = _journal["cover"]
	elif minute_page:
		mode = _copy["minutes"]
	elif GameStore.phase == GameStore.Phase.FIELDWORK:
		mode = _copy["fieldwork"]
	_label(_side, mode, 15, GOLD)
	_label(_side, _chapter["name"], 23 if chapter_id == "decade" else 27, CREAM, true)
	_label(_side, _chapter["subtitle"], 17, SAGE)
	var photo := TextureRect.new()
	photo.texture = load("res://assets/textures/qingshan/ref-%s.webp" % _chapter["photo"])
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.custom_minimum_size.y = 120
	_side.add_child(photo)
	var stamp: String = _chapter["year"]
	if not state["finished"]:
		stamp = GameStore.content.ui["roundLabels"][int(state["round"]) - 1]
	_label(_side, "%s   /   %s" % [stamp, _chapter["place"]], 14, SAGE)
	_rule(_side, Color("#607e6b"))
	_label(_side, String(_copy["hudWater"]) % _class_name_for(int(state["waterClass"])), 22, CREAM, true)
	_label(_side, String(_copy["hudFund"]) % float(state["fund"]), 21, CREAM, true)
	var residents := int(state["newResidents"])
	_label(_side, String(_copy["hudPeople"]) % (Config.BASE_RESIDENTS + residents), 21, CREAM, true)
	var reports: Array = state["reports"]
	var guests := 0 if reports.is_empty() else int(reports.back().get("guests", 0))
	_label(_side, "%s · %s" % [String(_copy["newcomers"]) % residents, String(_copy["hudGuests"]) % guests], 13, SAGE)
	_label(_side, String(_copy["horizon"]) % Selectors.avg_horizon(state), 15, SAGE)
	var history: Array = state["minutes"]
	var previous := history.size() - (2 if minute_page else 1)
	if previous >= 0:
		var entry: Dictionary = history[previous]
		var prev: Dictionary = GameStore.content.chapters[entry["chapter"]]
		_rule(_side, Color("#607e6b"))
		_label(_side, _copy["previous"], 14, GOLD)
		_label(_side, prev["motions"][entry["motion"]]["title"], 18, CREAM, true)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(spacer)
	var rank := int(Progress.record(state)["rank"])
	var title: String = _journal["close"] if journal_open else String(_journal["entry"]) % _journal["ranks"][rank]
	_button(_side, title, toggle_journal)


func _draw_fieldwork() -> void:
	_label(_body, _copy["fieldwork"], 15, RUST)
	_label(_body, _chapter["subtitle"], 37, INK, true)
	_label(_body, _chapter["situation"], 20, INK, true)
	_rule(_body)
	_label(_body, _chapter["fieldPrompt"], 19)
	for note: String in Config.FIELD_NOTES[chapter_id]:
		var entry: Dictionary = _chapter["notes"][note]
		choice_buttons[note] = _button(_body, entry["title"], GameStore.record_field_note.bind(chapter_id, note))
		_label(_body, entry["detail"], 16, MOSS)


func _draw_hearing() -> void:
	var state := GameStore.sim
	_label(_body, _chapter["question"], 32, INK, true)
	_label(_body, _chapter["situation"], 17)
	var note: String = state["fieldNotes"].get(chapter_id, "")
	if not note.is_empty():
		_label(_body, _chapter["notes"][note]["finding"], 16, RUST)
	else:
		var arrears: int = state["reports"].back()["arrears"].size()
		var last_bill: String = _copy["noArrears"] if arrears == 0 else String(_copy["lastArrears"]) % arrears
		_label(_body, String(_copy["signed"]) % Selectors.signed_count(state) + last_bill, 16, RUST)
	_rule(_body)
	var vote := Table.ballot(state, chapter_id, selected_motion)
	var voices := HBoxContainer.new()
	voices.add_theme_constant_override("separation", 18)
	_body.add_child(voices)
	for i in _chapter["seats"].size():
		var seat: Dictionary = _chapter["seats"][i]
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		voices.add_child(col)
		_label(col, seat["name"], 22, INK, true)
		_label(col, seat["role"], 14, MOSS)
		var speech := _label(col, seat["line"], 16)
		speech.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var yes := bool(vote["votes"][i])
		_label(col, _copy["voteYes"] if yes else _copy["voteNo"], 16, INK if yes else RUST)
	_rule(_body)
	_label(_body, _copy["motions"], 15, MOSS)
	var choices := HBoxContainer.new()
	_body.add_child(choices)
	for motion: String in Config.MOTIONS[chapter_id]:
		var title: String = _chapter["motions"][motion]["title"]
		choice_buttons[motion] = _button(choices, title, _select_motion.bind(motion), motion == selected_motion)
	_label(_body, _chapter["motions"][selected_motion]["detail"], 18, INK, true)
	var terms: Dictionary = Config.MOTIONS[chapter_id][selected_motion]
	var costs: Array[String] = []
	costs.append(String(_copy["startup"]) % terms["cost"] if terms.has("cost") else String(_copy["noStartup"]))
	for key: String in ["income", "upkeep", "load", "guestLoad"]:
		if terms.has(key):
			costs.append(String(_copy["termLabels"][key]) % terms[key])
	if terms.has("guestShare"):
		costs.append(String(_copy["guestShare"]) % float(terms["guestShare"]))
	if terms.has("capacity"):
		costs.append(String(_copy["extraCapacity"]) % int(terms["capacity"]))
	_label(_body, "  ·  ".join(costs), 15, MOSS)
	var shifts: Array[String] = []
	for id: String in terms["horizon"]:
		shifts.append(String(_copy["personEffect"]) % [GameStore.content.households[id]["name"], terms["horizon"][id]])
	_label(_body, String(_copy["effect"]) % "  /  ".join(shifts), 15, MOSS)
	var conditions: Array[String] = []
	if not vote["affordable"]:
		conditions.append(String(_copy["poor"]) % (float(vote["cost"]) - float(state["fund"])))
	if float(vote["grant"]) > 0:
		conditions.append(String(_copy["grant"]) % [vote["grant"], vote["cost"]])
	for i in terms["votes"].size():
		if vote["votes"][i]:
			continue
		var key: String = terms["votes"][i]
		match key:
			"water": conditions.append(_copy["ruleWater"])
			"reserve": conditions.append(_copy["ruleReserve"])
			"horizon": conditions.append(String(_copy["ruleHorizon"]) % Config.ENDINGS["goodHorizon"])
			_:
				if key.begins_with("field:"):
					conditions.append(String(_copy["ruleField"]) % _chapter["notes"][key.trim_prefix("field:")]["title"])
	if not conditions.is_empty():
		_label(_body, " ".join(conditions), 15, RUST)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	_body.add_child(foot)
	var tally := _label(foot, String(_copy["voteCount"]) % [vote["support"], Config.VOTES_NEEDED], 16, MOSS)
	tally.autowrap_mode = TextServer.AUTOWRAP_OFF
	tally.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary_button = _button(foot, _copy["recordVote"], GameStore.vote_on_motion.bind(chapter_id, selected_motion), true)
	primary_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	primary_button.disabled = not vote["passes"]


func _select_motion(motion: String) -> void:
	selected_motion = motion
	_refresh()
	choice_buttons[motion].grab_focus()


func _draw_booking() -> void:
	var state := GameStore.sim
	var booking := Selectors.season_booking(state)
	_label(_body, _copy["nextSeats"], 23, INK, true)
	var rail := HBoxContainer.new()
	rail.add_theme_constant_override("separation", 8)
	_body.add_child(rail)
	for limit: int in Config.GUEST_LIMITS:
		ticket_buttons[limit] = _button(rail, String(_copy["limit"]) % limit, _hang_tickets.bind(limit), int(state["guestLimit"]) == limit)
	var tickets := Tickets.new()
	tickets.limit = int(state["guestLimit"])
	tickets.total = Config.GUEST_LIMITS.back()
	tickets.booking = booking
	tickets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tickets.custom_minimum_size.y = 26
	_body.add_child(tickets)
	var line := String(_copy["guestPlan"]) % [booking["demand"], booking["guests"], booking["capacity"]]
	_label(_body, line, 17)
	var overflow := int(booking["overflow"])
	var detail := String(_copy["receipt"]) % [booking["localMoney"], booking["load"]]
	if overflow > 0:
		detail += "  " + String(_copy["guestOver"]) % overflow
	_label(_body, detail, 15, RUST if overflow > 0 else MOSS)


func _hang_tickets(limit: int) -> void:
	GameStore.set_guest_limit(limit)
	GameStore.sfx_requested.emit("paper")
	_refresh()
	ticket_buttons[limit].grab_focus()


func _draw_minutes() -> void:
	var state := GameStore.sim
	var entry: Dictionary = state["minutes"].back()
	var motion: Dictionary = _chapter["motions"][entry["motion"]]
	var seasons := int(entry["seasons"])
	_label(_body, String(_copy["decision"]) % motion["title"], 33, INK, true)
	_label(_body, motion["result"], 18)
	if seasons == 0:
		var progress := Progress.record(state)
		_label(_body, String(_journal["xpGain"]) % [Config.EXPERIENCE["motion"], _journal["ranks"][progress["rank"]], progress["xp"]], 15, RUST)
	_rule(_body)
	_label(_body, _copy["seasonTitle"], 20, INK, true)
	_label(_body, _copy["seasonIntro"], 15, MOSS)
	var shortage := 0.0
	for i in seasons:
		var report: Dictionary = state["reports"][int(entry["firstReport"]) + i]
		var text := String(_copy["seasonRow"]) % [_copy["seasons"][i], _class_name_for(int(report["classAfter"])), report["cAfter"], report["guests"], report["localMoney"], report["residents"]]
		if not report["arrears"].is_empty():
			text += "  ·  " + String(_copy["debt"]) % report["arrears"].size()
		_label(_body, text, 16)
		if i == seasons - 1 and report.has("market"):
			var receipt: Dictionary = report["market"]
			var market_copy: Dictionary = GameStore.content.ui["marketDay"]
			_label(_body, String(market_copy["receipt"]) % [receipt["takings"], receipt["bamboo"], receipt["street"], receipt["bridge"]], 15, MOSS)
			if receipt.has("earned"):
				_label(_body, String(market_copy["earned"]) % receipt["earned"], 15, RUST)
		if i == seasons - 1 and int(report["moved"]) != 0:
			var migration := "movedOut" if int(report["moved"]) < 0 else ("firstMove" if int(report["residents"]) == Config.BASE_RESIDENTS + 1 else "movedIn")
			_label(_body, _copy[migration], 15, RUST)
		shortage += float(report["upkeepShortfall"])
	if seasons > 0:
		var arrival_index := int(entry["firstReport"]) + seasons - 1 - Config.DELAY_ROUNDS
		if arrival_index >= 0:
			var source: Dictionary = state["reports"][arrival_index]
			if source.has("market"):
				_label(_body, String(GameStore.content.ui["marketDay"]["sample"]) % [source["guests"], source["visitorLoad"]], 15, MOSS)
	if shortage > Config.EPSILON:
		_label(_body, String(_copy["shortfall"]) % shortage, 14, RUST)
	if seasons < Config.FOLLOWUP_SEASONS:
		var market_copy: Dictionary = GameStore.content.ui["marketDay"]
		primary_button = _button(_body, market_copy["open"], GameStore.open_market_day.bind(chapter_id, seasons), true)
		if _delegating:
			_draw_booking()
			delegate_button = _button(_body, String(market_copy["autoSettle"]) % state["guestLimit"], GameStore.advance_council_season.bind(chapter_id, seasons))
		else:
			delegate_button = _button(_body, market_copy["delegate"], func() -> void:
				_delegating = true
				_refresh()
			)
	else:
		var before: Dictionary = entry["before"]
		var after: Dictionary = entry["after"]
		_label(_body, String(_copy["accountChange"]) % [before["fund"], after["fund"], before["horizon"], after["horizon"]], 18, INK, true)
		_label(_body, String(_copy["peopleChange"]) % [before["residents"], after["residents"]] + "     " + String(_copy["waterChange"]) % [_class_name_for(int(before["waterClass"])), _class_name_for(int(after["waterClass"]))], 17)
		var final_chapter: bool = chapter_id == Config.CHAPTERS.back()
		if final_chapter:
			var ending: Array = _copy["outcomes"][Endings.campaign_ending(state)]
			_label(_body, ending[0], 26, INK, true)
			_label(_body, ending[1], 16, MOSS)
		primary_button = _button(_body, _copy["finish"] if final_chapter else _copy["next"], GameStore.close_minutes, true)


func _draw_journal() -> void:
	var state := GameStore.sim
	var progress := Progress.record(state)
	var rank := int(progress["rank"])
	_label(_body, _journal["title"], 32, INK, true)
	_label(_body, String(_journal["rankLine"]) % [_journal["ranks"][rank], progress["xp"]], 21, RUST)
	var next: String = _journal["complete"] if rank == Config.RANK_THRESHOLDS.size() - 1 else String(_journal["next"]) % [int(Config.RANK_THRESHOLDS[rank + 1]) - int(progress["xp"]), _journal["ranks"][rank + 1]]
	_label(_body, next, 16)
	var counts: Array[String] = []
	for kind: String in Config.EXPERIENCE:
		counts.append(String(_journal["tally"]) % [_journal["sources"][kind], progress["counts"][kind], Config.EXPERIENCE[kind]])
	_label(_body, "    /    ".join(counts), 15, MOSS)
	_rule(_body)
	if GameStore.can_set_guest_limit():
		_draw_booking()
		_label(_body, _copy["futureLine"], 15, MOSS)
	_rule(_body)
	if rank >= 2:
		var samples := Progress.water_forecast(state)
		_label(_body, _journal["forecastTitle"], 19, INK, true)
		_label(_body, String(_journal["forecast"]) % [samples[0], _class_name_for(Selectors.water_class_of(samples[0])), samples[1], _class_name_for(Selectors.water_class_of(samples[1]))], 16)
	_label(_body, _journal["routeTitle"], 19, INK, true)
	for i in Config.RANK_THRESHOLDS.size():
		_label(_body, String(_journal["threshold"]) % [Config.RANK_THRESHOLDS[i], _journal["ranks"][i]] + "    " + String(_journal["abilities"][i]), 16, INK if i <= rank else MOSS)
