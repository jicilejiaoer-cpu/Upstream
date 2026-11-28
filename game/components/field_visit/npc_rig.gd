class_name FieldNpcRig
extends RefCounted
## Shared skeletal performance controller for rigged 3D NPC GLBs across all Upstream tasks.
## Drives Blender-authored NLA clips with smooth crossfading, deterministic phase offsets,
## and EntryPreferences.reduced_motion stillness (preserving walk/jog locomotion).

var pose: StringName = &""
var _player: AnimationPlayer
var _phase: float = 0.0
var _blend_seconds: float = 0.26


func _init(root: Node3D, default_pose: StringName = &"", phase_offset := 0.0, blend_seconds := 0.26) -> void:
	_player = root.find_child("AnimationPlayer", true, false) as AnimationPlayer if root else null
	_phase = phase_offset
	_blend_seconds = blend_seconds
	if _player == null:
		return
	for anim_name in _player.get_animation_list():
		var clip := _player.get_animation(anim_name)
		if clip:
			clip.loop_mode = Animation.LOOP_LINEAR
	if default_pose != &"" and _player.has_animation(default_pose):
		set_pose(default_pose, true)


func player() -> AnimationPlayer:
	return _player


func has_pose(clip_name: StringName) -> bool:
	return _player != null and _player.has_animation(clip_name)


func _reduced_motion() -> bool:
	if Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		var prefs := tree.root.get_node_or_null("EntryPreferences")
		return prefs != null and bool(prefs.get("reduced_motion"))
	return false


func set_pose(next: StringName, instant := false, still_seek_ratio := 0.34) -> bool:
	if _player == null or not _player.has_animation(next):
		return false
	var still := _reduced_motion() and next != &"walk" and next != &"jog"
	if pose == next and not instant:
		_player.speed_scale = 0.0 if still else 1.0
		return true
	pose = next
	var clip := _player.get_animation(next)
	clip.loop_mode = Animation.LOOP_LINEAR
	_player.play(next, 0.0 if instant or still else _blend_seconds)
	_player.speed_scale = 0.0 if still else 1.0
	if still or instant:
		var ratio := still_seek_ratio if still else fmod(_phase, 1.0)
		_player.seek(clip.length * clampf(ratio, 0.0, 1.0), true)
	return true
