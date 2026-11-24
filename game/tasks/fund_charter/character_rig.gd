extends RefCounted
## Performances are Blender-authored clips on the same skin as the actor's face,
## clothing and hands. Each character has its own playback cursor.

# Distance covered per complete Blender stride (metres, including both steps).
const WALK_STRIDE := 1.48
const JOG_STRIDE := 2.13

var pose: StringName
var _player: AnimationPlayer
var _phase: float

func _init(root: Node3D, phase_offset := 0.0) -> void:
	_player = root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(_player != null, "The charter actor needs its imported animation library")
	_phase = phase_offset
	set_pose(&"idle_guarded", true)

func set_pose(next: StringName, instant := false) -> void:
	if pose == next and not instant:
		return
	assert(_player.has_animation(next), "Missing performance: %s" % next)
	pose = next
	var clip := _player.get_animation(next)
	clip.loop_mode = Animation.LOOP_LINEAR
	var still := EntryPreferences.reduced_motion and next != &"walk" and next != &"jog"
	_player.play(next, 0.0 if instant or still else 0.26)
	_player.speed_scale = 0.0 if still else 1.0
	if still or instant:
		_player.seek(clip.length * (0.34 if still else fmod(_phase, 1.0)), true)

func set_ground_speed(metres_per_second: float) -> void:
	if metres_per_second < 0.025:
		set_pose(&"idle_walker")
		return
	# A little hysteresis prevents switching clips twice while accelerating or turning.
	var jogging := metres_per_second > (2.0 if pose == &"jog" else 2.35)
	var gait := &"jog" if jogging else &"walk"
	if gait != pose:
		var phase := 0.0
		if pose == &"walk" or pose == &"jog":
			phase = fposmod(_player.current_animation_position / _player.current_animation_length, 1.0)
		set_pose(gait)
		_player.seek(phase * _player.current_animation_length, true)
	var stride := JOG_STRIDE if jogging else WALK_STRIDE
	_player.speed_scale = metres_per_second * _player.current_animation_length / stride
