class_name FieldJournalDrawer
extends MarginContainer
## Standardized top-right collapsible aged-paper field-note drawer paired with FieldTopRightActions.
## Displays task title, subtitle/counter, checklist steps (✓ / ○), live notes, and shortcut tabs.

signal shortcut_pressed(shortcut_id: String)

@onready var header_row: HBoxContainer = %HeaderRow
@onready var title_label: Label = %DrawerTitle
@onready var subtitle_label: Label = %DrawerSubtitle
@onready var drawer_scroll: ScrollContainer = %DrawerScroll
@onready var scroll_col: VBoxContainer = %ScrollCol
@onready var steps_box: VBoxContainer = %StepsList
@onready var note_label: Label = %DrawerNote
@onready var shortcuts_box: GridContainer = %ShortcutGrid

var _shortcut_buttons: Dictionary = {}


func _ready() -> void:
	visible = false
	visibility_changed.connect(_schedule_fit)
	if get_viewport() and not get_viewport().size_changed.is_connected(_schedule_fit):
		get_viewport().size_changed.connect(_schedule_fit)


func _schedule_fit() -> void:
	if is_inside_tree():
		_fit_height.call_deferred()


func _fit_height() -> void:
	if not is_node_ready() or not is_inside_tree() or drawer_scroll == null or scroll_col == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var width := minf(402.0, maxf(290.0, vp.x * 0.42))
	offset_left = -(width + 34.0)
	var max_drawer_h := maxf(180.0, vp.y - offset_top - 36.0)
	var header_h := header_row.get_combined_minimum_size().y if header_row else 24.0
	var shortcuts_h := (shortcuts_box.get_combined_minimum_size().y + 8.0) if (shortcuts_box and shortcuts_box.visible) else 0.0
	var chrome_h := header_h + shortcuts_h + 58.0
	var content_h := scroll_col.get_combined_minimum_size().y
	var max_scroll_h := maxf(48.0, max_drawer_h - chrome_h)
	drawer_scroll.custom_minimum_size.y = minf(content_h, max_scroll_h)
	offset_bottom = offset_top + minf(max_drawer_h, content_h + chrome_h)


func bind_top_actions(top_actions: FieldTopRightActions) -> void:
	if top_actions == null:
		return
	visible = top_actions.is_journal_open()
	if not top_actions.journal_toggled.is_connected(_on_journal_toggled):
		top_actions.journal_toggled.connect(_on_journal_toggled)
	_schedule_fit()


func _on_journal_toggled(open: bool) -> void:
	visible = open
	if open:
		_schedule_fit()


func set_header(title: String, subtitle := "") -> void:
	if title_label:
		title_label.text = title
	if subtitle_label:
		subtitle_label.text = subtitle
		subtitle_label.visible = not subtitle.strip_edges().is_empty()
	_schedule_fit()


func set_steps(steps: Array) -> void:
	if steps_box == null:
		return
	for child in steps_box.get_children():
		child.queue_free()
	for raw in steps:
		if not (raw is Dictionary):
			continue
		var done := bool(raw.get("done", false))
		var lbl := Label.new()
		lbl.text = "%s %s" % ["✓" if done else "○", String(raw.get("text", ""))]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.20, 0.36, 0.24, 1.0) if done else Color(0.20, 0.22, 0.17, 1.0))
		steps_box.add_child(lbl)
	_schedule_fit()


func set_footer_note(text: String) -> void:
	if note_label == null:
		return
	note_label.text = text
	note_label.visible = not text.strip_edges().is_empty()
	_schedule_fit()


func set_shortcuts(items: Array, columns := 2) -> void:
	if shortcuts_box == null:
		return
	shortcuts_box.columns = maxi(1, columns)
	for child in shortcuts_box.get_children():
		child.queue_free()
	_shortcut_buttons.clear()
	for raw in items:
		if not (raw is Dictionary):
			continue
		var sid := String(raw.get("id", ""))
		var btn := Button.new()
		btn.name = "Shortcut_" + sid
		btn.text = String(raw.get("label", sid))
		btn.disabled = bool(raw.get("disabled", false))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.theme_type_variation = &"PaperTab"
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func() -> void: shortcut_pressed.emit(sid))
		shortcuts_box.add_child(btn)
		_shortcut_buttons[sid] = btn
	shortcuts_box.visible = not _shortcut_buttons.is_empty()
	_schedule_fit()


func shortcut_button(shortcut_id: String) -> Button:
	return _shortcut_buttons.get(shortcut_id) as Button
