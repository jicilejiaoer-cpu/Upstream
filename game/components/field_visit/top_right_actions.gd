class_name FieldTopRightActions
extends Control
## Shared top-right HUD action bar (Scheme A1) for 3D field tasks:
## - Journal toggle: miniature Upstream hardcover book logo (`手记` / `收起`)
## - Village map return: folded Jiangnan ink-wash panorama map icon (`村图`)
## - Embedded FieldQuickSettings providing the unified 5-layer Esc stack across all scenes.

signal journal_toggled(open: bool)
signal map_requested

const QUICK_SETTINGS_SCRIPT := preload("res://components/field_visit/quick_settings.gd")

@export var show_journal := true:
	set(value):
		show_journal = value
		_sync_visibility()

@export var show_map := true:
	set(value):
		show_map = value
		_sync_visibility()

@export var journal_caption := "手记":
	set(value):
		journal_caption = value
		_sync_captions()

@export var journal_open_caption := "收起":
	set(value):
		journal_open_caption = value
		_sync_captions()

@export var map_caption := "村图":
	set(value):
		map_caption = value
		_sync_captions()

@onready var journal_button: FieldHudIconButton = %JournalButton
@onready var map_button: FieldHudIconButton = %MapButton
var quick_settings: CanvasLayer
## Optional Layer-4 Esc handler registered by the hosting scene (`func() -> bool`).
## Return true when Esc closed a focus view, dialogue, or sub-modal; return false
## when in clean idle state so Layer-5 opens FieldQuickSettings.
var escape_handler: Callable = Callable()

var _journal_sfx: AudioStreamPlayer
var _ready_ms := 0
var _last_journal_sfx_ms := 0


func _ready() -> void:
	_ready_ms = Time.get_ticks_msec()
	journal_button.toggled.connect(_on_journal_toggled)
	map_button.pressed.connect(_on_map_pressed)
	_journal_sfx = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB - 3.0, "JournalPageSfx")
	quick_settings = QUICK_SETTINGS_SCRIPT.new()
	quick_settings.name = "QuickSettings"
	quick_settings.setup(self)
	add_child(quick_settings)
	_sync_visibility()
	_sync_captions()
	_sync_tooltips()


func has_escape_handler() -> bool:
	return escape_handler.is_valid()


func handle_escape() -> bool:
	return escape_handler.is_valid() and bool(escape_handler.call())


func open_quick_settings() -> void:
	if quick_settings != null and quick_settings.has_method("open_panel"):
		quick_settings.call("open_panel")


func is_quick_settings_open() -> bool:
	return quick_settings != null and quick_settings.has_method("is_open") and bool(quick_settings.call("is_open"))


func _sync_visibility() -> void:
	if not is_node_ready():
		return
	journal_button.visible = show_journal
	map_button.visible = show_map


func _sync_captions() -> void:
	if not is_node_ready():
		return
	journal_button.caption = journal_caption
	journal_button.active_caption = journal_open_caption
	map_button.caption = map_caption


func _sync_tooltips() -> void:
	if not is_node_ready():
		return
	var open := journal_button.button_pressed
	var j_tip := "收起调查手记 (Esc)" if open else "打开调查手记"
	journal_button.tooltip_text = j_tip
	journal_button.accessibility_name = j_tip
	if map_button.tooltip_text.is_empty():
		map_button.tooltip_text = "回到村图"
	if map_button.accessibility_name.is_empty():
		map_button.accessibility_name = map_button.tooltip_text


func set_journal_open(open: bool) -> void:
	if not is_node_ready():
		return
	if journal_button.button_pressed != open:
		journal_button.button_pressed = open
	_sync_tooltips()


func is_journal_open() -> bool:
	return is_node_ready() and journal_button.button_pressed


func set_journal_labels(closed_label: String, open_label: String, closed_tooltip: String = "", open_tooltip: String = "") -> void:
	journal_caption = closed_label
	journal_open_caption = open_label
	if is_node_ready():
		var open := journal_button.button_pressed
		var tip := open_tooltip if open else closed_tooltip
		if not tip.is_empty():
			journal_button.tooltip_text = tip
			journal_button.accessibility_name = tip


func set_map_back_text(full_label: String, short_caption: String = "") -> void:
	var clean := full_label.strip_edges()
	if not short_caption.is_empty():
		map_caption = short_caption
	elif not clean.is_empty() and clean.length() <= 2:
		map_caption = clean
	if is_node_ready():
		var tip := "回到村图" if clean.is_empty() else clean
		map_button.tooltip_text = tip
		map_button.accessibility_name = tip


func _on_journal_toggled(open: bool) -> void:
	_sync_tooltips()
	var now := Time.get_ticks_msec()
	if now - _ready_ms > 250 and now - _last_journal_sfx_ms > 180:
		_last_journal_sfx_ms = now
		FieldAudio.play_sfx(_journal_sfx)
	journal_toggled.emit(open)


func _on_map_pressed() -> void:
	map_requested.emit()
