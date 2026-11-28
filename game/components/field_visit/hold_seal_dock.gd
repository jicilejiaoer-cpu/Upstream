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
@export var auto_avoid_dialogue := true

const DEFAULT_BOTTOM := 218.0
const DOCK_HEIGHT := 78.0

@onready var hold_button: Button = %HoldButton
@onready var progress_bar: ProgressBar = %HoldBar

var holding := false
var hold_progress := 0.0
var early_release_count := 0
var _hold_source: StringName = &""
var _idle_text := "长按落印"
var _holding_fmt := "正在落印… %d%%"
var _can_hold := true
var _pulse_tween: Tween


func _ready() -> void:
	visible = false
	if hold_button:
		hold_button.focus_mode = Control.FOCUS_NONE
		hold_button.button_down.connect(start_hold.bind(&"button"))
		hold_button.button_up.connect(end_hold.bind(&"button"))
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if visible:
		_sync_dock_position.call_deferred()
	elif holding:
		cancel_hold(false)


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))


func _find_dialogue_overlay() -> FieldDialogueOverlay:
	var p := get_parent()
	if p == null:
		return null
	for sibling in p.get_children():
		if sibling is FieldDialogueOverlay:
			return sibling as FieldDialogueOverlay
	return null


func _sync_dock_position() -> void:
	if not is_inside_tree() or not visible:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.y <= 0.0:
		return
	var bottom_margin := DEFAULT_BOTTOM
	if auto_avoid_dialogue:
		var dlg := _find_dialogue_overlay()
		if dlg != null and dlg.visible and dlg.choice_box != null and dlg.choice_box.visible and dlg.choice_box.get_child_count() > 0:
			var choice_rect := dlg.choice_box.get_global_rect()
			if choice_rect.size.y > 1.0:
				var default_top := vp.y - DEFAULT_BOTTOM - DOCK_HEIGHT
				var default_bot := vp.y - DEFAULT_BOTTOM
				var default_rect := Rect2(vp.x - 356.0, default_top, 320.0, DOCK_HEIGHT)
				if default_rect.intersects(choice_rect.grow(8.0)):
					var choice_top_from_bottom := vp.y - choice_rect.position.y
					var lifted := choice_top_from_bottom + 14.0
					var max_bottom := maxf(DEFAULT_BOTTOM, vp.y - DOCK_HEIGHT - 104.0)
					bottom_margin = clampf(lifted, DEFAULT_BOTTOM, max_bottom)
	offset_bottom = -bottom_margin
	offset_top = -(bottom_margin + DOCK_HEIGHT)
	var right_margin := 24.0 if vp.x <= 1020.0 else 36.0
	var width := minf(320.0, maxf(240.0, vp.x - right_margin * 2.0))
	offset_right = -right_margin
	offset_left = -(right_margin + width)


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
		progress_bar.modulate = Color.WHITE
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
		progress_bar.modulate = Color.WHITE
	if hold_button:
		hold_button.text = _idle_text
	if announce and was_holding:
		early_release_count += 1
		hold_cancelled.emit(early_release_count)


func _process(delta: float) -> void:
	if visible:
		_sync_dock_position()
	if not holding:
		return
	hold_progress = clampf(hold_progress + delta / maxf(0.05, hold_duration), 0.0, 1.0)
	if progress_bar:
		progress_bar.value = hold_progress
		if not _reduced_motion():
			var glow := 1.0 + 0.22 * hold_progress
			progress_bar.modulate = Color(glow, 1.0 + 0.04 * hold_progress, 1.0 - 0.08 * hold_progress, 1.0)
	if hold_button:
		hold_button.text = _holding_fmt % int(round(hold_progress * 100.0))
	hold_progress_changed.emit(hold_progress)
	if hold_progress >= 1.0:
		holding = false
		_hold_source = &""
		if progress_bar:
			progress_bar.modulate = Color.WHITE
		if not _reduced_motion() and is_inside_tree():
			if _pulse_tween:
				_pulse_tween.kill()
			modulate = Color(1.18, 1.08, 0.94, 1.0)
			_pulse_tween = create_tween().set_trans(Tween.TRANS_SINE)
			_pulse_tween.tween_property(self, "modulate", Color.WHITE, 0.30)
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
