class_name FieldHoldSealDock
extends PanelContainer
## Reusable bottom-right long-press sealing/stamping dock (mouse, touch, Space/Enter).
## Positioned cleanly above FieldDialogueOverlay's floating choices without overlap.

signal hold_started()
signal hold_progress_changed(progress: float)
signal hold_cancelled(early_release_count: int)
signal hold_completed()

@export var hold_duration := 1.15
@export var capture_keyboard := true

@onready var hold_button: Button = %HoldButton
@onready var progress_bar: ProgressBar = %HoldBar

var holding := false
var hold_progress := 0.0
var early_release_count := 0
var _hold_source: StringName = &""
var _idle_text := "长按落印"
var _holding_fmt := "正在落印… %d%%"
var _can_hold := true


func _ready() -> void:
	visible = false
	hold_button.button_down.connect(start_hold.bind(&"button"))
	hold_button.button_up.connect(end_hold.bind(&"button"))


func configure(can_hold: bool, idle_text: String, holding_fmt := "正在落印… %d%%") -> void:
	_can_hold = can_hold
	_idle_text = idle_text
	_holding_fmt = holding_fmt
	if hold_button:
		hold_button.disabled = not _can_hold
		if not holding:
			hold_button.text = _idle_text
	if not _can_hold and holding:
		cancel_hold(false)


func start_hold(source: StringName = &"external") -> bool:
	if not visible or not _can_hold or holding:
		return false
	holding = true
	_hold_source = source
	hold_progress = 0.0
	if progress_bar:
		progress_bar.value = 0.0
	hold_started.emit()
	return true


func end_hold(source: StringName = &"external") -> void:
	if not holding or (_hold_source != source and source != &"any"):
		return
	if hold_progress < 1.0:
		cancel_hold(true)


func cancel_hold(announce := false) -> void:
	var was_holding := holding
	holding = false
	_hold_source = &""
	hold_progress = 0.0
	if progress_bar:
		progress_bar.value = 0.0
	if hold_button:
		hold_button.text = _idle_text
	if announce and was_holding:
		early_release_count += 1
		hold_cancelled.emit(early_release_count)


func _process(delta: float) -> void:
	if not holding:
		return
	hold_progress = clampf(hold_progress + delta / maxf(0.05, hold_duration), 0.0, 1.0)
	if progress_bar:
		progress_bar.value = hold_progress
	if hold_button:
		hold_button.text = _holding_fmt % int(round(hold_progress * 100.0))
	hold_progress_changed.emit(hold_progress)
	if hold_progress >= 1.0:
		holding = false
		_hold_source = &""
		hold_completed.emit()


func _input(event: InputEvent) -> void:
	if not visible or not _can_hold or not capture_keyboard:
		return
	if event is InputEventKey and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			start_hold(&"keyboard")
		elif not event.pressed:
			get_viewport().set_input_as_handled()
			end_hold(&"keyboard")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and holding:
		cancel_hold(false)
