extends Node3D

@onready var camera_rig: Node3D = $Valley/CameraRig
@onready var ui: Control = $UI/UIRoot


func _ready() -> void:
	var guide = ui.guide
	guide.current_camera = camera_rig.camera
	guide.site_requested.connect(camera_rig.fly_to_site)
	camera_rig.ground_view_changed.connect(guide.show_custom_view)
	guide.walk_requested.connect(camera_rig.toggle_walk)
	guide.ground_requested.connect(_go_to_map_point)
	guide.overhead_requested.connect(func() -> void:
		camera_rig.show_overhead()
		guide.show_custom_view(false,true))
	guide.mood_requested.connect(func() -> void:
		$Valley.set_mood($Valley.mood+1)
		guide.set_mood($Valley.mood))
	guide.modal_changed.connect(func(open: bool) -> void:
		camera_rig.modal_open = open
		ui.return_button.visible = not open and not guide.hud_hidden)
	guide.hud_changed.connect(func(hidden: bool) -> void: ui.return_button.visible = not hidden)
	camera_rig.view_changed.connect(guide.set_view)
	ui.enter_requested.connect(_enter_preview)
	ui.return_requested.connect(_return_to_title)
	ui.close_household_requested.connect(_enter_preview)
	$Valley.household_selected.connect(GameStore.inspect_household)
	GameStore.phase_changed.connect(_on_phase_changed)
	GameStore.set_phase(GameStore.Phase.TITLE)
	_on_phase_changed(GameStore.phase)
	ui.show_phase(GameStore.phase)


func _unhandled_key_input(event: InputEvent) -> void:
	if GameStore.phase == GameStore.Phase.LOOK and ui.guide.handle_shortcut(event):
		get_viewport().set_input_as_handled()
		return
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
		ui.guide.set_hud_hidden(false)
		camera_rig.reset_view()
		$Valley.set_mood(0)
		ui.guide.set_mood(0)


func _go_to_map_point(p: Vector2) -> void:
	if camera_rig.go_to_point(p):
		ui.guide.close_modal()
		ui.guide.show_custom_view(camera_rig.walking)
	else:
		ui.guide.map_hint.text = ui.guide.copy.no_ground
