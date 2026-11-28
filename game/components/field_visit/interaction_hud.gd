class_name FieldInteractionHUD
extends Control

signal interaction_requested(action_id: StringName)
const COPY := "res://data/field_visit_ui.json"
var current: FieldInteractionPoint
var active := true
var targets_enabled := true
var show_aim_marker := true
var _actor: Node3D
var _points: Node
var _labels: Dictionary

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var copy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COPY))
	%Key.text = copy.interact_key
	var touchscreen := DisplayServer.is_touchscreen_available()
	%Key.get_parent().visible = not touchscreen
	%Help.text = copy.touch_help if touchscreen else copy.keyboard_help
	%Prompt.pressed.connect(_request)
	%Prompt.hide()
	%Aim.hide()
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var extra := 56.0 if size.x < 680.0 else 0.0
	$PromptAnchor.offset_top = -103.0 - extra
	$PromptAnchor.offset_bottom = -40.0 - extra

## All descendant FieldInteractionPoints of points_root belong to this HUD's scene.
func bind_scene(actor: Node3D, points_root: Node, labels: Dictionary, region: String, place: String) -> void:
	_actor = actor
	_points = points_root
	_labels = labels
	current = null
	set_location(region, place)
	refresh()

func set_location(region: String, place: String) -> void:
	%Location.set_location(region, place)

func set_help(value: String) -> void:
	%Help.text = value
	%HelpTag.visible = active and not value.is_empty()

func set_active(value: bool) -> void:
	active = value
	%HelpTag.visible = active and not %Help.text.is_empty()
	refresh()

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	var nearest: FieldInteractionPoint
	var best := INF
	var camera := get_viewport().get_camera_3d()
	if is_visible_in_tree() and active and targets_enabled and is_instance_valid(_actor) and is_instance_valid(_points) and camera:
		for child in get_tree().get_nodes_in_group(&"field_visit_points"):
			var point := child as FieldInteractionPoint
			if not point or not _points.is_ancestor_of(point) or not point.enabled or not point.is_visible_in_tree():
				continue
			if not _labels.has(String(point.action_id)):
				continue
			var d := _actor.global_position.distance_squared_to(point.to_global(point.approach_offset))
			if d < best and d <= point.reach * point.reach and camera.is_position_in_frustum(point.global_position):
				best = d
				nearest = point
	if nearest != current or (%Prompt.visible != (nearest != null)) or (%Aim.visible != (show_aim_marker and nearest != null)):
		current = nearest
		%Prompt.visible = current != null
		%Aim.visible = show_aim_marker and current != null
		if current:
			var label := str(_labels[String(current.action_id)])
			%Action.text = label
			%Prompt.accessibility_name = label
			%Prompt.custom_minimum_size = %ActionRow.get_combined_minimum_size() + Vector2(32, 16)
	if current and show_aim_marker:
		var point_px := camera.unproject_position(current.global_position)
		%Aim.global_position = point_px - %Aim.size * 0.5 - Vector2(0, 18)

func _request() -> void:
	refresh()
	if current:
		interaction_requested.emit(current.action_id)

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and active and current and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.physical_keycode == KEY_E or event.is_action("ui_accept"):
			get_viewport().set_input_as_handled()
			_request()
