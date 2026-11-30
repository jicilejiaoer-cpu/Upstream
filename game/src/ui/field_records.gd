extends Control
## A leaf clipped to the full village survey. The spring example owns a private ledger.

signal dismissed(previous: String)
signal navigate(id: String)
signal sample_updated(snapshot: Dictionary, event: String, note: String)

const Rules := preload("res://src/sim/chapter_map.gd")
const LEAF_SIZE := Vector2(450, 592)
const BAND_SIZE := Vector2(630, 74)

var active_page := ""
var sample_state: Dictionary = {}
var sample_active := false
var sample_finished := false
var _words: Dictionary
var _chapter: Dictionary
var _action: Tween
var _showing: Tween

func _ready() -> void:
	_words = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_records.json"))
	_chapter = JSON.parse_string(FileAccess.get_file_as_string("res://data/chapter_map.json"))["copy"]
	for pair in [[%MenuJournal, "journal"], [%MenuSettings, "settings"], [%MenuDeveloper, "developer"], [%MenuCover, "close"]]:
		var entry: Array = _words.archive[pair[1]]
		pair[0].get_node("Title").text = entry[0]
		pair[0].get_node("Caption").text = entry[1]
		pair[0].accessibility_name = entry[0]
		pair[0].accessibility_description = entry[1]
		pair[0].pressed.connect(_navigate.bind(pair[1]))
	%SpringSample.pressed.connect(_start_sample)
	%Replay.pressed.connect(_start_sample)
	%EndSample.pressed.connect(close_page)
	%BackMap.pressed.connect(close_page)
	resized.connect(_place)
	_place()


func open_page(id: String, state: Dictionary) -> void:
	if id not in ["archive", "fund", "hearth", "water"]:
		return
	active_page = id
	_reset_sample()
	show()
	$Shade.show()
	$Leaf.show()
	%SampleBand.hide()
	%ArchiveRows.visible = id == "archive"
	%Evidence.visible = id != "archive"
	var data: Dictionary = _words[id]
	%Eyebrow.text = data.eyebrow
	%PageTitle.text = data.title
	%Stamp.text = data.mark
	%NextTier.text = ""
	if id == "archive":
		%NextTier.text = _words.visited % [OldVisit.visited.size(), OldVisit.site_count()]
		if not OldVisit.last_site.is_empty():
			%NextTier.text += _words.last % OldVisit.site_name(OldVisit.last_site)
	else:
		_fill_reading(id, state, data)
	%SpringSample.text = _words.sampleLink
	%BackMap.text = "←　" + String(_words.back)
	_place()
	if _showing:
		_showing.kill()
	if not EntryPreferences.reduced_motion:
		var end: Vector2 = $Leaf.position
		$Leaf.position.x += minf(48.0, size.x * .038)
		$Leaf.modulate.a = 0.0
		_showing = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_showing.tween_property($Leaf, "position", end, .22)
		_showing.tween_property($Leaf, "modulate:a", 1.0, .18)
	else:
		$Leaf.modulate.a = 1.0
	if id == "archive":
		_focus_loop([%MenuJournal, %MenuSettings, %MenuDeveloper, %MenuCover, %SpringSample, %BackMap])
	else:
		_focus_loop([%BackMap, %Specimen, %SpringSample])


func _fill_reading(id: String, state: Dictionary, data: Dictionary) -> void:
	%FieldName.text = data.field
	%Subject.text = data.subject
	var art := id
	if id == "fund":
		var chartered := bool(state.spring) or int(state.tokens) > 0
		art = "fund" if chartered else "fund_pending"
		%Reading.text = _chapter.pieces % state.tokens if chartered else data.pending
		%ScaleNote.text = ""
		%Notes.text = data.detail if chartered else data.detailPending
		%NextTier.text = data.note % state.nextRebate if chartered else ""
	else:
		var water := id == "water"
		var value := int(state.clarity if water else state.warmth)
		var level := Rules.tier(value)
		var names: Array = _chapter.waterNames if water else _chapter.hearthNames
		if level < 0:
			art = "hearth_unrecorded"
			%Reading.text = data.pending
			%ScaleNote.text = ""
			%Notes.text = data.detailPending
		else:
			if water and level > 0:
				art = "water_clear"
			%Reading.text = str(_chapter.waterClasses[level]) + " · " + str(names[level]) if water else str(names[level])
			%ScaleNote.text = str(_words.waterScore if water else _words.hearthScore) + "　%d / 100" % value
			%Notes.text = str(data.detail) + ("\n" + str(data.sampleOnly) if water else "")
			%NextTier.text = _words.next % [Rules.THRESHOLDS[level + 1], names[level + 1]] if level < names.size() - 1 else _words.top
	%Specimen.set_record(art, _words.inspectKeys % data.title, _words.inspect)


func open_developer() -> void:
	if visible and active_page == "archive":
		_navigate("developer")


func _navigate(id: String) -> void:
	active_page = ""
	%Specimen.release_object()
	hide()
	navigate.emit(id)


func close_page() -> void:
	if not visible:
		return
	var previous := active_page
	active_page = ""
	_reset_sample()
	%Specimen.release_object()
	hide()
	dismissed.emit(previous)


func _reset_sample() -> void:
	if _action:
		_action.kill()
	_action = null
	sample_active = false
	sample_finished = false
	sample_state = {}


func _start_sample() -> void:
	_reset_sample()
	%Specimen.release_object()
	active_page = "sample"
	sample_active = true
	$Shade.hide()
	$Leaf.hide()
	%SampleBand.show()
	%Replay.hide()
	if not EntryPreferences.reduced_motion:
		%SampleBand.modulate.a = 0.0
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(%SampleBand, "modulate:a", 1.0, 0.20)
	else:
		%SampleBand.modulate.a = 1.0
	%SampleTitle.text = _words.sampleTag
	%SampleLine.text = _words.sampleStart
	%EndSample.text = _words.sampleExit
	%Replay.text = _words.sampleReplay
	_place()
	_focus_loop([%EndSample])
	sample_state = Rules.spring_preview()
	var example := {"chapterMap": sample_state.duplicate(true)}
	var events := Rules.settle(example, "bamboo", "level_1")
	sample_updated.emit(sample_state.duplicate(true), "", "")
	if EntryPreferences.reduced_motion:
		for item in events:
			Rules.Settlement.project(sample_state, item)
		_end_sample()
		return
	_action = create_tween()
	_action.tween_interval(1.55)
	for item in events:
		_action.tween_callback(_next_sample.bind(item))
		_action.tween_interval(1.50)
	_action.tween_callback(_end_sample)


func _next_sample(item: Dictionary) -> void:
	Rules.Settlement.project(sample_state, item)
	var note := ""
	match item.key:
		"tokens": note = _words.tokens % [int(item.before) - int(item.after), item.after]
		"level": note = _words.level
		"clarity": note = _words.clarity % [item.before, item.after]
		"warmth": note = _words.warmth % [item.before, item.after]
	%SampleLine.text = note
	sample_updated.emit(sample_state.duplicate(true), item.key, note)


func _end_sample() -> void:
	sample_finished = true
	%SampleLine.text = _words.result % [sample_state.tokens, sample_state.clarity, sample_state.warmth]
	sample_updated.emit(sample_state.duplicate(true), "", "")
	%Replay.show()
	_focus_loop([%EndSample, %Replay])


func _focus_loop(buttons: Array) -> void:
	for i in buttons.size():
		var item: Control = buttons[i]
		var following: NodePath = item.get_path_to(buttons[(i + 1) % buttons.size()])
		var previous: NodePath = item.get_path_to(buttons[posmod(i - 1, buttons.size())])
		item.focus_next = following
		item.focus_previous = previous
		item.focus_neighbor_bottom = following
		item.focus_neighbor_top = previous
	buttons[0].grab_focus()


func _place() -> void:
	if not is_node_ready() or size.x <= 0 or size.y <= 0:
		return
	var tall := size.x < size.y * .9
	var margin := minf(size.x * .042, 46)
	var fit := minf((size.x - 2 * margin) / LEAF_SIZE.x, (size.y - 36) / LEAF_SIZE.y)
	if not tall:
		fit = minf(fit, maxf(.80, minf(1.15, size.x * .44 / LEAF_SIZE.x)))
	$Leaf.scale = Vector2.ONE * fit
	$Leaf.position = Vector2(size.x - LEAF_SIZE.x * fit - margin, (size.y - LEAF_SIZE.y * fit) * .48).round()
	# Read the example inside the blank margin between the legend and the printed scale.
	# The floating growth readouts and all seven landmark slips stay visible.
	var sheet: Rect2 = get_parent().panorama.sheet_rect() if get_parent().is_node_ready() else Rect2(Vector2.ZERO, size)
	%SampleBand.size = BAND_SIZE
	var preview_area := Rect2(sheet.position + sheet.size * Vector2(.39, .872), sheet.size * Vector2(.455, .117))
	if tall:
		var available := size.y - sheet.end.y
		preview_area = Rect2(Vector2(size.x * .032, minf(sheet.end.y + 10, size.y * .85)),
				Vector2(size.x * .936, maxf(size.y * .095, available * .45)))
	var band_scale := minf(preview_area.size.x / BAND_SIZE.x, preview_area.size.y / BAND_SIZE.y)
	%SampleBand.scale = Vector2.ONE * band_scale
	%SampleBand.position = (preview_area.get_center() - BAND_SIZE * band_scale * .5).round()
	%SampleTitle.position = Vector2(14, 2)
	%SampleTitle.size = Vector2(352, 24)
	%SampleLine.position = Vector2(14, 31)
	%SampleLine.size = Vector2(415, 33)
	%Replay.position = Vector2(435, 15)
	%Replay.size = Vector2(76, 43)
	%EndSample.position = Vector2(523, 15)
	%EndSample.size = Vector2(99, 43)



func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_page()


func _gui_input(event: InputEvent) -> void:
	if not visible or sample_active:
		return
	var down: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if down and not $Leaf.get_global_rect().has_point(event.position):
		accept_event()
		close_page()
