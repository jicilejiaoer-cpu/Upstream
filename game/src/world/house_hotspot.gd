extends Area3D

signal selected(id: String)

@export var household_id: String = ""

var _press_position := Vector2.ZERO
var _pressed := false
var _marked := false
var _on_foot := false
var _hovered := false
var _base_name := ""


func _ready() -> void:
	_base_name = String(GameStore.content.households[household_id]["name"])
	$Name.text = _base_name
	GameStore.phase_changed.connect(_on_phase_changed)
	GameStore.state_changed.connect(_on_state_changed)
	_on_phase_changed(GameStore.phase)
	_on_state_changed(GameStore.sim)
	mouse_entered.connect(func() -> void:
		_hovered = true
		_refresh_label_visibility()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		_refresh_label_visibility()
	)
	input_event.connect(_on_input_event)


func _on_phase_changed(phase: int) -> void:
	input_ray_pickable = (phase == GameStore.Phase.LOOK or phase == GameStore.Phase.WALK)
	_pressed = false
	_refresh_label_visibility()


func _on_state_changed(sim: Dictionary) -> void:
	if not sim.has("households") or not sim["households"].has(household_id):
		return
	var h: Dictionary = sim["households"][household_id]
	if bool(h.get("evicted", false)):
		$Name.text = _base_name + "  [封]"
		$Name.modulate = Color(0.82, 0.80, 0.76, 1.0)
	elif h["signed"] != null:
		# Red seal marker beside signed household name per spec.
		$Name.text = _base_name + "  印"
		$Name.modulate = Color(1.0, 0.96, 0.86, 1.0)
	else:
		$Name.text = _base_name
		$Name.modulate = Color(1.0, 0.985, 0.89, 1.0)


func show_marker(marked: bool, on_foot := false) -> void:
	_marked = marked
	_on_foot = on_foot
	_refresh_label_visibility()


func _refresh_label_visibility() -> void:
	var in_walk := GameStore.phase == GameStore.Phase.WALK
	$Name.visible = not _on_foot and input_ray_pickable and (_marked or _hovered or in_walk)


func _on_input_event(_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pressed = true
		_press_position = event.position
	else:
		var is_click := _pressed and _press_position.distance_to(event.position) < 6.0
		_pressed = false
		if is_click and (GameStore.phase == GameStore.Phase.LOOK or GameStore.phase == GameStore.Phase.WALK):
			selected.emit(household_id)
