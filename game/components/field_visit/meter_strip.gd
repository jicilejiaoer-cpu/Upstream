class_name FieldMeterStrip
extends PanelContainer
## Unified top-left dark-jade live reading bar seated directly under LocationTag (34, 106).
## Formats standard TaskLink progress readings (clarity/class, warmth, tokens, vetoes)
## and custom task status chips with consistent Qingshan typography and colors.

const COLOR_WATER := Color(0.97, 0.94, 0.85, 1.0)
const COLOR_WARMTH := Color(0.93, 0.91, 0.82, 1.0)
const COLOR_TOKENS := Color(0.93, 0.76, 0.52, 1.0)
const COLOR_VETO := Color(0.84, 0.89, 0.80, 1.0)
const COLOR_SEP := Color(0.74, 0.70, 0.58, 0.65)
const WATER_CLASSES := ["Ⅳ 类", "Ⅲ 类", "Ⅱ 类", "Ⅰ 类"]

@onready var row: HBoxContainer = %MeterRow

var _last_summary := ""
var _pulse_tween: Tween


func _ready() -> void:
	if get_viewport() and not get_viewport().size_changed.is_connected(_sync_density):
		get_viewport().size_changed.connect(_sync_density)
	_sync_density()


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))


func _is_compact() -> bool:
	return get_viewport() != null and get_viewport().get_visible_rect().size.x <= 1020.0


func _sync_density() -> void:
	if row == null:
		return
	var compact := _is_compact()
	row.add_theme_constant_override("separation", 7 if compact else 10)
	var px := 12 if compact else 13
	for child in row.get_children():
		if child is Label:
			child.add_theme_font_size_override("font_size", px)
	reset_size()


static func water_tier(clarity: int) -> int:
	if clarity <= 30:
		return 0
	if clarity <= 60:
		return 1
	if clarity <= 85:
		return 2
	return 3


static func water_class(clarity: int) -> String:
	return WATER_CLASSES[water_tier(clarity)]


func set_entries(items: Array) -> void:
	if row == null:
		return
	var prev_summary := _last_summary
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var compact := _is_compact()
	row.add_theme_constant_override("separation", 7 if compact else 10)
	var px := 12 if compact else 13
	var added := 0
	for raw in items:
		if not (raw is Dictionary):
			continue
		var text := String(raw.get("text", "")).strip_edges()
		if text.is_empty():
			continue
		if added > 0:
			var sep := Label.new()
			sep.text = "/"
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.add_theme_font_size_override("font_size", px)
			sep.add_theme_color_override("font_color", COLOR_SEP)
			row.add_child(sep)
		var lbl := Label.new()
		lbl.text = text
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", px)
		lbl.add_theme_color_override("font_color", raw.get("color", COLOR_WATER))
		row.add_child(lbl)
		added += 1
	reset_size()
	var next_summary := summary_text()
	_last_summary = next_summary
	if not prev_summary.is_empty() and next_summary != prev_summary and not _reduced_motion() and is_inside_tree():
		if _pulse_tween:
			_pulse_tween.kill()
		modulate = Color(1.18, 1.12, 0.94, 1.0)
		_pulse_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(self, "modulate", Color.WHITE, 0.36)


func set_standard_readings(progress: Dictionary, extra_text := "", options := {}) -> void:
	var clarity := int(progress.get("clarity", 20))
	var warmth := int(progress.get("warmth", -1))
	var tokens := int(progress.get("tokens", 0))
	var vetoes := int(progress.get("vetoes", 0))
	var items: Array = []
	items.append({"text": "水质 %d／%s" % [clarity, water_class(clarity)], "color": COLOR_WATER})
	if bool(options.get("show_warmth", true)):
		items.append({
			"text": "烟火 待访" if warmth < 0 else ("烟火 %d" % warmth),
			"color": COLOR_WARMTH,
		})
	items.append({
		"text": (String(options.get("tokens_fmt", "筹码 %d")) % tokens),
		"color": COLOR_TOKENS,
	})
	var default_vetoes := vetoes > 0 or bool(progress.get("spring", false))
	if bool(options.get("show_vetoes", default_vetoes)):
		items.append({"text": "否决印 %d 次" % vetoes, "color": COLOR_VETO})
	if not extra_text.strip_edges().is_empty():
		items.append({
			"text": extra_text,
			"color": options.get("extra_color", Color(0.89, 0.77, 0.54, 1.0)),
		})
	set_entries(items)


func summary_text() -> String:
	if row == null:
		return ""
	var parts: PackedStringArray = []
	for child in row.get_children():
		if child is Label and child.text != "/":
			parts.append(child.text)
	return " / ".join(parts)
