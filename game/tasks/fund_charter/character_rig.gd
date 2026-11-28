extends FieldNpcRig
## Task-local alias backed by the shared FieldNpcRig component.


func _init(root: Node3D, phase_offset := 0.0) -> void:
	super(root, &"idle_guarded", phase_offset, 0.26)
	assert(_player != null, "The charter actor needs its imported animation library")


func set_pose(next: StringName, instant := false, still_seek_ratio := 0.34) -> bool:
	assert(has_pose(next), "Missing performance: %s" % next)
	return super(next, instant, still_seek_ratio)
