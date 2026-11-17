extends Area3D

signal selected(id: String)

@export var household_id: String = ""

var _press_position := Vector2.ZERO
var _pressed := false


func _ready() -> void:
	$Name.text = GameStore.content.households[household_id]["name"]
	GameStore.phase_changed.connect(_on_phase_changed)
	_on_phase_changed(GameStore.phase)
	mouse_entered.connect(func() -> void: $Name.show())
	mouse_exited.connect(func() -> void: $Name.hide())
	input_event.connect(_on_input_event)


func _on_phase_changed(phase: int) -> void:
	input_ray_pickable = phase == GameStore.Phase.LOOK
	_pressed = false
	$Name.hide()


func _on_input_event(_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pressed = true
		_press_position = event.position
	else:
		var is_click := _pressed and _press_position.distance_to(event.position) < 6.0
		_pressed = false
		if is_click and GameStore.phase == GameStore.Phase.LOOK:
			selected.emit(household_id)
