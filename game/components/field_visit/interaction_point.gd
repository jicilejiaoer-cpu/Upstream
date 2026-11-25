class_name FieldInteractionPoint
extends Marker3D
## Put the marker on the usable object. Reach is measured from the actor's feet.
@export var action_id: StringName
@export_range(0.2, 12.0, 0.1, "or_greater") var reach := 2.8
## Offset from the visual mark to the place where the actor stands.
@export var approach_offset := Vector3.ZERO
@export var enabled := true

func _enter_tree() -> void:
	add_to_group(&"field_visit_points")
