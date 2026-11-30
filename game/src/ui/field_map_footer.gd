extends Control
## Only the individual specimens and navigation slips receive input; the rest is the printed sheet.
const Rules = preload("res://src/sim/chapter_map.gd")
const Meter = preload("res://src/ui/field_map_meter.gd")
const RECORDS := ["fund", "hearth", "water"]
const PEN := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const STOVE := preload("res://assets/field_atlas/icons/hearth.png")
const WATER := preload("res://assets/field_atlas/icons/water.png")
const INK := Color("26342d")
const OXIDE := Color("963824")
const CELADON := Color("2b6e5f")

var actions: Dictionary[String, Button] = {}
var _copy: Dictionary
var _marked := ""
var _annotation := ""
var _sample := false
var _entry_full_text := ""
var _entry_compact_text := ""
var _last_paper := Rect2()
var _last_window := Vector2.ZERO
var _explore_status := ""


func build(words: Dictionary) -> void:
	_copy = words
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in RECORDS:
		var entry := _button(id)
		var meter := Meter.new()
		meter.fund = id == "fund"
		meter.name = "Beads" if meter.fund else "Ring"
		meter.ink = Color("965d40") if id == "hearth" else CELADON
		entry.add_child(meter)
		var image := TextureRect.new()
		image.name = "Object"
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		entry.add_child(image)
		image.visible = id != "fund"
		image.texture = STOVE if id == "hearth" else WATER
		_label(entry, "Heading", _copy[id], INK)
		_label(entry, "Reading", "", Color("634c37"))
	var enter := _button("enter")
	enter.text = _copy.enter
	enter.add_theme_color_override("font_color", OXIDE)
	var archive := _button("archive")
	archive.text = _copy.archive
	archive.add_to_group("village_journal_opener")
	var explore := _button("explore_village")
	explore.text = _copy.exploration.label
	explore.accessibility_name = _copy.exploration.label
	explore.tooltip_text = _copy.exploration.hint
	explore.add_theme_color_override("font_color", CELADON)


func _button(id: String) -> Button:
	var button := Button.new()
	button.name = id.to_pascal_case()
	button.add_theme_font_override("font", PEN)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", INK)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	for key in ["hover", "pressed", "focus"]:
		var touch := StyleBoxFlat.new()
		touch.bg_color = Color("2b6e5f14")
		touch.border_width_bottom = 2
		touch.border_color = Color("b28c4ed8")
		touch.corner_radius_top_left = 4
		touch.corner_radius_top_right = 4
		button.add_theme_stylebox_override(key, touch)
	add_child(button)
	actions[id] = button
	return button


func _label(button: Button, id: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.add_theme_font_override("font", PEN)
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	button.add_child(label)
	return label


func set_entry_text(resume: bool) -> void:
	_entry_full_text = String(_copy["continue"] if resume else _copy.enter)
	_entry_compact_text = ""
	actions.enter.text = _entry_full_text
	actions.enter.accessibility_name = _entry_full_text
	actions.enter.tooltip_text = ""
	if _last_window.x > 0.0:
		fit(_last_paper, _last_window)


func set_entry_action(entry_info: Dictionary) -> void:
	var full := String(entry_info.get("label", ""))
	if full.is_empty():
		full = String(_copy.enter)
	_entry_full_text = full
	_entry_compact_text = String(entry_info.get("compact_label", ""))
	actions.enter.text = _entry_full_text
	actions.enter.accessibility_name = _entry_full_text
	actions.enter.tooltip_text = String(entry_info.get("tooltip", ""))
	if _last_window.x > 0.0:
		fit(_last_paper, _last_window)


func show_exploration_progress(progress: float, failed := false) -> void:
	var explore := actions.explore_village
	var words: Dictionary = _copy.exploration
	explore.disabled = progress >= 0.0 and not failed
	_explore_status = words.retry if failed else (String(words.loading) % roundi(progress * 100.0) if explore.disabled else "")
	explore.tooltip_text = words.error if failed else words.hint
	explore.accessibility_description = explore.tooltip_text
	if _last_window.x > 0.0:
		fit(_last_paper, _last_window)


func set_sample_active(on: bool) -> void:
	_sample = on
	for id in ["enter", "archive", "explore_village"]:
		if actions.has(id):
			actions[id].visible = not on


func present(state: Dictionary, preview: bool) -> void:
	var levels: Dictionary = GameStore.content.chapter_map.copy
	var water_tier := Rules.tier(state.clarity)
	var hearth_tier := Rules.tier(state.warmth)
	var chartered := preview or bool(state.spring) or int(state.tokens) > 0
	var water_stage := str(levels.waterClasses[water_tier]).replace(" ", "") + " · " + str(levels.waterNames[water_tier])
	var rebate := int(state.get("nextRebate", 0))
	var fund_detail := str(levels.fundDetail)
	if chartered and rebate > 0:
		fund_detail += "　" + (str(levels.rebate) % rebate)
	_record("fund", str(state.tokens) if chartered else levels.fundPending,
		state.tokens if chartered else -1, fund_detail)
	_record("hearth", _copy.unseen if hearth_tier < 0 else str(state.warmth),
		state.warmth, levels.unvisited if hearth_tier < 0 else "%s　%s" % [levels.hearthNames[hearth_tier], levels.score % state.warmth])
	_record("water", str(state.clarity),
		state.clarity, "%s　%s" % [water_stage, levels.score % state.clarity])


func _record(id: String, value: String, amount: int, detail: String) -> void:
	var button := actions[id]
	button.get_node("Reading").text = value
	button.accessibility_name = "%s　%s" % [_copy[id], value]
	button.accessibility_description = detail
	button.tooltip_text = detail
	button.get_node("Beads" if id == "fund" else "Ring").set_reading(amount)
	var object := button.get_node("Object") as TextureRect
	object.modulate.a = .46 if id == "hearth" and amount < 0 else .96
	_fit_reading(button)


func fit(paper: Rect2, window: Vector2) -> void:
	_last_paper = paper
	_last_window = window
	var tall := window.aspect() < .91
	var sx := paper.size.x / 1586.0
	var sy := paper.size.y / 992.0
	var u := sx * (1.92 if tall else 1.0)
	var starts := [582.0, 784.0, 965.0]
	var widths := [175.0, 155.0, 165.0]
	for i in RECORDS.size():
		var entry := actions[RECORDS[i]]
		var y := paper.position.y + 72.0 * sy
		var x: float = paper.position.x + starts[i] * sx
		if tall:
			# The old paper extends above the title. Its empty margin holds the readings.
			x = paper.position.x + paper.size.x * (.064 + i * .310)
			y = maxf(23.0 * u, paper.position.y * .56)
		entry.position = Vector2(x, y - 25.0 * u).round()
		entry.size = Vector2(widths[i] * u, 50.0 * u)
		_fit_record(entry, u)
	var nav_u := sx * (2.0 if tall else 1.0)
	var enter := actions.enter
	var archive := actions.archive
	var explore := actions.explore_village
	explore.text = _explore_status if not _explore_status.is_empty() else (_copy.exploration.compact if tall else _copy.exploration.label)
	var font_px := maxi(12, roundi(22 * nav_u))
	explore.add_theme_font_size_override("font_size", font_px)
	var explore_w := PEN.get_string_size(explore.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	explore.size = Vector2(maxf(126.0 * nav_u, ceilf(explore_w) + 20.0 * nav_u), 45.0 * nav_u)
	archive.add_theme_font_size_override("font_size", font_px)
	var archive_text_w := PEN.get_string_size(archive.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	archive.size = Vector2(maxf(126.0 * nav_u, ceilf(archive_text_w) + 20.0 * nav_u), 45.0 * nav_u)

	var desired_text := _entry_full_text if not _entry_full_text.is_empty() else enter.text
	var enter_font_px := font_px
	if tall:
		var gap := 15.0 * nav_u
		var max_row_w := maxf(220.0, window.x - 24.0 * nav_u)
		var max_enter_w := maxf(140.0 * nav_u, max_row_w - archive.size.x - explore.size.x - 2.0 * gap)
		var text_w := PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		if text_w + 22.0 * nav_u > max_enter_w and not _entry_compact_text.is_empty():
			desired_text = _entry_compact_text
			text_w = PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		while text_w + 16.0 * nav_u > max_enter_w and enter_font_px > 12:
			enter_font_px -= 1
			text_w = PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		enter.text = desired_text
		enter.add_theme_font_size_override("font_size", enter_font_px)
		enter.size = Vector2(clampf(ceilf(text_w) + 22.0 * nav_u, 176.0 * nav_u, max_enter_w), 45.0 * nav_u)
		var lower := minf(window.y - archive.size.y * .62, (paper.end.y + window.y) * .5)
		var start := (window.x - explore.size.x - archive.size.x - enter.size.x - 2.0 * gap) * .5
		explore.position = Vector2(start, lower - explore.size.y * .5).round()
		var left := start + explore.size.x + gap
		archive.position = Vector2(left, lower - archive.size.y * .5).round()
		enter.position = Vector2(left + archive.size.x + gap, lower - enter.size.y * .5).round()
	else:
		# Keep clear of the printed 500m scale bar starting around paper x=1368.
		var right_limit := paper.position.x + 1352.0 * sx
		var archive_left := paper.position.x + 812.0 * sx - archive.size.x * .5
		var gap := 22.0 * sx
		var min_enter_left := archive_left + archive.size.x + gap
		var max_enter_w := maxf(176.0 * nav_u, right_limit - min_enter_left)
		var text_w := PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		if text_w + 24.0 * nav_u > max_enter_w and not _entry_compact_text.is_empty():
			desired_text = _entry_compact_text
			text_w = PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		while text_w + 18.0 * nav_u > max_enter_w and enter_font_px > 12:
			enter_font_px -= 1
			text_w = PEN.get_string_size(desired_text, HORIZONTAL_ALIGNMENT_LEFT, -1, enter_font_px).x
		enter.text = desired_text
		enter.add_theme_font_size_override("font_size", enter_font_px)
		enter.size = Vector2(clampf(ceilf(text_w) + 26.0 * nav_u, 176.0 * nav_u, max_enter_w), 45.0 * nav_u)
		var row_y := paper.position.y + 927.0 * sy
		archive.position = Vector2(archive_left, row_y - archive.size.y * .5).round()
		explore.position = Vector2(archive_left - gap - explore.size.x, row_y - explore.size.y * .5).round()
		var default_enter_left := paper.position.x + 993.0 * sx - enter.size.x * .5
		var enter_left := clampf(default_enter_left, min_enter_left, right_limit - enter.size.x)
		enter.position = Vector2(enter_left, row_y - enter.size.y * .5).round()
	queue_redraw()


func _fit_record(entry: Button, u: float) -> void:
	var fund := entry == actions.fund
	var diameter := 44.0 * u
	var left := 70.0 * u if fund else 56.0 * u
	var meter := entry.get_node("Beads" if fund else "Ring") as Control
	meter.size = Vector2(64.0 * u, 43.0 * u) if fund else Vector2.ONE * diameter
	meter.position = Vector2(0, (entry.size.y - meter.size.y) * .5)
	var image := entry.get_node("Object") as TextureRect
	image.size = Vector2(27.0, 22.0) * u
	image.position = meter.position + (meter.size - image.size) * .5
	var title := entry.get_node("Heading") as Label
	var reading := entry.get_node("Reading") as Label
	var px := maxi(12,roundi(24.0 * u))
	title.add_theme_font_size_override("font_size", px)
	reading.add_theme_font_size_override("font_size", px)
	var w := PEN.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	title.position = Vector2(left, 0)
	title.size = Vector2(w + 1, entry.size.y)
	reading.position = Vector2(left + w + 6.0 * u, 0)
	_fit_reading(entry)


func _fit_reading(entry: Button) -> void:
	var reading := entry.get_node("Reading") as Label
	reading.size = Vector2(maxf(1.0, entry.size.x - reading.position.x), entry.size.y)


func hud_rect() -> Rect2:
	var bounds := actions.fund.get_global_rect()
	return bounds.merge(actions.hearth.get_global_rect()).merge(actions.water.get_global_rect())


func highlight_record(id: String, brief: String = "") -> void:
	_marked = id
	_annotation = brief
	queue_redraw()


func _draw() -> void:
	if _marked not in RECORDS:
		return
	var button := actions[_marked]
	var scale_factor := button.size.y / 49.0
	if _marked == "fund":
		if _annotation.is_empty():
			return
		var px := roundi(12.0 * scale_factor)
		var at := button.position + Vector2(button.size.x * .12, button.size.y + px * .48)
		draw_string(get_theme_default_font(), at, _annotation, HORIZONTAL_ALIGNMENT_LEFT, -1, px, OXIDE)
	else:
		var ring := button.get_node("Ring") as Control
		var radius := ring.size.x * .53
		draw_arc(button.position + ring.position + ring.size * .5, radius, .14, TAU - .26, 56,
			Color("97734d80"), maxf(1.0, scale_factor), true)
