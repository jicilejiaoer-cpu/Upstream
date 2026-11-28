extends Node3D
## A single GPU emitter feeds camera-facing lights along the creek bed.

@onready var swarm: GPUParticles3D = $Swarm
@onready var glow: ShaderMaterial = swarm.draw_pass_1.material
@onready var creek: AudioStreamPlayer = $Creek

var _in_dark := false


func _ready() -> void:
	# Each scene controls its own reveal and can share the same shader program.
	swarm.draw_pass_1 = swarm.draw_pass_1.duplicate()
	glow = glow.duplicate()
	swarm.draw_pass_1.material = glow
	EntryPreferences.reduced_motion_changed.connect(_set_still)
	_set_still(EntryPreferences.reduced_motion)
	visibility_changed.connect(_sync_sound)


func set_watch(elapsed: float, lights_off: bool, complete: bool) -> void:
	_in_dark = lights_off or complete
	var reveal := -1.0
	if complete:
		reveal = 1.0
	elif lights_off and elapsed >= 3.0:
		reveal = pow(clampf((elapsed - 3.0) / 2.0, 0.0, 1.0), 2.2)
	glow.set_shader_parameter("reveal", reveal)
	swarm.visible = reveal >= 0.0
	_sync_sound()


func _set_still(enabled: bool) -> void:
	glow.set_shader_parameter("still", enabled)


func _sync_sound() -> void:
	var audible := _in_dark and is_visible_in_tree()
	if audible:
		FieldAudio.play_ambience(creek)
	elif creek.playing:
		creek.stop()
