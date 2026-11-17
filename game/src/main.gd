extends Node3D

@onready var camera_rig: Node3D = $Valley/CameraRig
@onready var ui: Control = $UI/UIRoot


func _ready() -> void:
	ui.enter_requested.connect(_enter_preview)
	ui.return_requested.connect(_return_to_title)
	ui.close_household_requested.connect(_enter_preview)
	$Valley.household_selected.connect(GameStore.inspect_household)
	GameStore.phase_changed.connect(_on_phase_changed)
	GameStore.set_phase(GameStore.Phase.TITLE)
	_on_phase_changed(GameStore.phase)
	ui.show_phase(GameStore.phase)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if GameStore.phase == GameStore.Phase.DIALOG:
			_enter_preview()
		elif GameStore.phase == GameStore.Phase.LOOK:
			_return_to_title()
		get_viewport().set_input_as_handled()


func _enter_preview() -> void:
	# T06/T12 接管后进入 PROLOGUE，当前入口用于基座验收。
	GameStore.set_phase(GameStore.Phase.LOOK)


func _return_to_title() -> void:
	GameStore.set_phase(GameStore.Phase.TITLE)


func _on_phase_changed(phase: int) -> void:
	camera_rig.orbit_enabled = phase == GameStore.Phase.LOOK
	if phase == GameStore.Phase.TITLE:
		camera_rig.reset_view()
