extends Control

signal inspect_requested(key: String)
signal switch_requested
signal back_requested

const ChapterRules = preload("res://src/sim/chapter_map.gd")
const Art = preload("res://src/ui/chapter_map_art.gd")
const WATER := ["water_turbid", "water_clearing", "water_celadon", "water_mirror"]
const HEARTH := ["lantern_cold", "lantern_warm", "lantern_bustling", "lantern_home"]
const INK := Color("#2a453c")
const SECONDARY := Color("#695d46")

var copy: Dictionary
var water: Button
var hearth: Button
var fund: Button
var seal: Button
var season: Label
var progress: Label
var toggle: Button
var back: Button
var rebate: Label
var bead_row: HBoxContainer
var bead_count: Label
var beads: Array[TextureRect] = []
var feedback_widgets: Dictionary


func _ready() -> void:
	copy = GameStore.content.chapter_map["copy"]
	var top := _band(false)
	water = _metric(top, "water")
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 0)
	top.add_child(middle)
	season = _label(middle, 26, INK)
	progress = _label(middle, 15, SECONDARY)
	hearth = _metric(top, "hearth")
	var bottom := _band(true)
	back = _button(bottom, copy["back"])
	back.pressed.connect(back_requested.emit)
	bottom.add_child(VSeparator.new())
	seal = _metric(bottom, "seal")
	_spacer(bottom)
	fund = _metric(bottom, "fund")
	bead_row = HBoxContainer.new()
	bead_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bead_row.add_theme_constant_override("separation", 0)
	bottom.add_child(bead_row)
	var token := Art.texture("icons", "celadon_token")
	if token:
		for i in 6:
			var bead := TextureRect.new()
			bead.texture = token
			bead.custom_minimum_size = Vector2(21, 29)
			bead.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bead.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bead.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bead_row.add_child(bead)
			beads.append(bead)
	else:
		bead_count = _label(bead_row, 20, Color("#638277"))
	rebate = _label(bottom, 15, Color("#8d4737"))
	_spacer(bottom)
	toggle = _button(bottom, copy["viewSpring"])
	toggle.theme_type_variation = &"MapAction"
	toggle.pressed.connect(switch_requested.emit)
	feedback_widgets = {"clarity": water, "sample": water, "warmth": hearth, "tokens": fund,
		"vetoes": seal, "stamp": seal, "nextRebate": rebate, "spring": season}


func _band(at_bottom: bool) -> HBoxContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if at_bottom else Control.PRESET_TOP_WIDE)
	if at_bottom:
		panel.offset_top = -78
	else:
		panel.offset_bottom = 82
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f9efdb")
	style.border_color = Color("#b9a584")
	style.border_width_top = 1 if at_bottom else 0
	style.border_width_bottom = 0 if at_bottom else 1
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	return row


func _spacer(row: HBoxContainer) -> void:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)


func _label(parent: Container, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(row: HBoxContainer, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	return button


func _metric(row: HBoxContainer, key: String) -> Button:
	var button := _button(row, "")
	button.name = key.capitalize()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", 44)
	button.add_theme_constant_override("h_separation", 9)
	button.add_theme_font_size_override("font_size", 18)
	if key in ["water", "hearth"]:
		button.custom_minimum_size.x = 210
	button.pressed.connect(inspect_requested.emit.bind(key))
	return button


func present(state: Dictionary, spring_view: bool, preview: bool) -> void:
	var water_level := ChapterRules.tier(state["clarity"])
	var hearth_level := ChapterRules.tier(state["warmth"])
	var water_name := "%s · %s" % [copy["waterClasses"][water_level], copy["waterNames"][water_level]]
	var hearth_name: String = copy["unvisited"] if hearth_level < 0 else copy["hearthNames"][hearth_level]
	water.icon = Art.texture("icons", WATER[water_level])
	water.text = "%s\n%s" % [copy["water"], water_name]
	water.tooltip_text = copy["score"] % state["clarity"]
	hearth.icon = Art.texture("icons", HEARTH[maxi(0, hearth_level)])
	hearth.text = "%s\n%s" % [copy["hearth"], hearth_name]
	hearth.tooltip_text = copy["firstRecord"] if hearth_level < 0 else copy["score"] % state["warmth"]
	season.text = copy["spring"] if spring_view else copy["chapter"]
	var tasks: Dictionary = state["tasks"]
	var done := 0
	for task: Dictionary in tasks.values():
		if task["done"]:
			done += 1
	progress.text = copy["visits"] % [done, tasks.size()]
	if spring_view:
		progress.text = copy["preview"] if preview else copy["springNodes"]
	fund.icon = Art.texture("icons", "celadon_token")
	fund.text = "%s\n%s" % [copy["fund"], copy["pieces"] % state["tokens"] if state["spring"] else copy["fundPending"]]
	fund.tooltip_text = copy["fundDetail"]
	seal.icon = Art.texture("icons", "seal_stamp")
	seal.text = "%s\n%s" % [copy["seal"], copy["seals"] % state["vetoes"]]
	seal.tooltip_text = copy["sealDetail"]
	for i in beads.size():
		beads[i].modulate = Color.WHITE if i < state["tokens"] else Color(0.50, 0.46, 0.40, 0.26)
	if bead_count:
		var filled := clampi(int(state["tokens"]), 0, 6)
		bead_count.text = String(copy["beadFull"]).repeat(filled) + String(copy["beadEmpty"]).repeat(6 - filled)
	rebate.visible = spring_view
	rebate.text = copy["rebate"] % int(state.get("nextRebate", 0))
	toggle.text = copy["viewChapter"] if spring_view else (copy["toSpring"] if state["spring"] else copy["viewSpring"])
	toggle.tooltip_text = copy["previewHint"] if preview or not state["spring"] else ""


func show_change(event: Dictionary) -> void:
	if event["group"] != "progress":
		return
	var field: String = event["key"]
	var widget: Button
	var name_key: String
	match field:
		"clarity":
			widget = water
			name_key = "water"
		"warmth":
			widget = hearth
			name_key = "hearth"
		"tokens":
			widget = fund
			name_key = "fund"
		"vetoes":
			widget = seal
			name_key = "seal"
		_:
			return
	var old: String = copy["unvisited"] if event["before"] == -1 else str(event["before"])
	widget.text = "%s\n%s" % [copy[name_key], String(copy["changing"]) % [old, event["after"]]]


func highlight(field: String, fraction: float) -> void:
	var widget: Control = feedback_widgets.get(field)
	if widget:
		widget.modulate = Color.WHITE.lerp(Color("#e3a555"), sin(fraction * PI) * 0.8)
