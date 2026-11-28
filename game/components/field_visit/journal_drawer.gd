class_name FieldJournalDrawer
extends MarginContainer
## Standardized top-right collapsible aged-paper field-note drawer paired with FieldTopRightActions.
## Displays task title, subtitle/counter, checklist steps (✓ / ○), live notes, and shortcut tabs.

signal shortcut_pressed(shortcut_id: String)

@onready var title_label: Label = %DrawerTitle
@onready var subtitle_label: Label = %DrawerSubtitle
@onready var steps_box: VBoxContainer = %StepsList
@onready var note_label: Label = %DrawerNote
@onready var shortcuts_box: GridContainer = %ShortcutGrid

var _shortcut_buttons: Dictionary = {}


func _ready() -> void:
	visible = false


func bind_top_actions(top_actions: FieldTopRightActions) -> void:
	if top_actions == null:
		return
	visible = top_actions.is_journal_open()
	if not top_actions.journal_toggled.is_connected(_on_journal_toggled):
		top_actions.journal_toggled.connect(_on_journal_toggled)


func _on_journal_toggled(open: bool) -> void:
	visible = open


func set_header(title: String, subtitle := "") -> void:
	if title_label:
		title_label.text = title
	if subtitle_label:
		subtitle_label.text = subtitle
		subtitle_label.visible = not subtitle.strip_edges().is_empty()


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


func set_footer_note(text: String) -> void:
	if note_label == null:
		return
	note_label.text = text
	note_label.visible = not text.strip_edges().is_empty()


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


func shortcut_button(shortcut_id: String) -> Button:
	return _shortcut_buttons.get(shortcut_id) as Button
