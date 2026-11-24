extends RefCounted
## Procedural pose & gesture driver for articulated Task 3 3D character GLBs.
## Drives named joint pivots (Pelvis, HipL/R, KneeL/R, TorsoPivot, HeadPivot,
## BrowL/R, ShoulderL/R, ForearmL/R) smoothly while respecting reduced_motion.

var root: Node3D
var seated := false
var pose := &"idle_guarded"

var _pelvis: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _torso: Node3D
var _head: Node3D
var _brow_l: Node3D
var _brow_r: Node3D
var _sh_l: Node3D
var _sh_r: Node3D
var _fa_l: Node3D
var _fa_r: Node3D

var _pelvis_base_y := 0.86
var _brow_l_base_y := 0.154
var _brow_r_base_y := 0.154
var _phase := 0.0
var _time := 0.0
var _targets: Dictionary = {}


func _init(character_root: Node3D, is_seated := false, phase_offset := 0.0) -> void:
	root = character_root
	seated = is_seated
	_phase = phase_offset
	if not root:
		return
	_pelvis = root.find_child("Pelvis", true, false) as Node3D
	_hip_l = root.find_child("HipL", true, false) as Node3D
	_hip_r = root.find_child("HipR", true, false) as Node3D
	_knee_l = root.find_child("KneeL", true, false) as Node3D
	_knee_r = root.find_child("KneeR", true, false) as Node3D
	_torso = root.find_child("TorsoPivot", true, false) as Node3D
	_head = root.find_child("HeadPivot", true, false) as Node3D
	_brow_l = root.find_child("BrowL", true, false) as Node3D
	_brow_r = root.find_child("BrowR", true, false) as Node3D
	_sh_l = root.find_child("ShoulderL", true, false) as Node3D
	_sh_r = root.find_child("ShoulderR", true, false) as Node3D
	_fa_l = root.find_child("ForearmL", true, false) as Node3D
	_fa_r = root.find_child("ForearmR", true, false) as Node3D
	if _pelvis:
		_pelvis_base_y = _pelvis.position.y
	if _brow_l:
		_brow_l_base_y = _brow_l.position.y
	if _brow_r:
		_brow_r_base_y = _brow_r.position.y
	set_pose(&"idle_guarded", true)


func set_pose(next_pose: StringName, instant := false) -> void:
	pose = next_pose
	_targets = _pose_targets(pose)
	if instant or EntryPreferences.reduced_motion:
		_apply_instant()


func tick(delta: float) -> void:
	if not root or not root.is_visible_in_tree():
		return
	_time += delta
	var reduced := EntryPreferences.reduced_motion
	var speed := 1.0 if reduced else clampf(delta * 6.5, 0.0, 1.0)
	var t := _time + _phase
	var breath := 0.0 if reduced else sin(t * 2.0)

	# Seated vs standing leg posture.
	var pelvis_y := _pelvis_base_y - (0.24 if seated else 0.0) + float(_targets.get("pelvis_dy", 0.0))
	if _pelvis:
		_pelvis.position.y = lerpf(_pelvis.position.y, pelvis_y, speed)
	var hip_x := -84.0 if seated else 0.0
	var knee_x := 84.0 if seated else 0.0
	_lerp_rot(_hip_l, Vector3(hip_x, -6.0 if seated else 0.0, 0.0), speed)
	_lerp_rot(_hip_r, Vector3(hip_x, 6.0 if seated else 0.0, 0.0), speed)
	_lerp_rot(_knee_l, Vector3(knee_x, 0.0, 0.0), speed)
	_lerp_rot(_knee_r, Vector3(knee_x, 0.0, 0.0), speed)

	# Dynamic motion overlays per pose.
	var torso_rot: Vector3 = _targets.get("torso", Vector3.ZERO) + Vector3(breath * 1.1, 0.0, 0.0)
	var head_rot: Vector3 = _targets.get("head", Vector3.ZERO)
	var sh_l_rot: Vector3 = _targets.get("sh_l", Vector3(-12, 0, -6))
	var sh_r_rot: Vector3 = _targets.get("sh_r", Vector3(-12, 0, 6))
	var fa_l_rot: Vector3 = _targets.get("fa_l", Vector3(-26, 0, 0))
	var fa_r_rot: Vector3 = _targets.get("fa_r", Vector3(-26, 0, 0))
	var brow_tilt := float(_targets.get("brow_tilt", 0.0))
	var brow_lift := float(_targets.get("brow_lift", 0.0))

	if not reduced:
		match pose:
			&"refuse_close":
				head_rot.y += sin(t * 5.2) * 14.0
				sh_r_rot.x += sin(t * 4.0) * 6.0
			&"think_nod", &"nod_relieved":
				head_rot.x += sin(t * 3.1) * 5.5
			&"stand_talk", &"explain_hand":
				sh_r_rot.x += sin(t * 3.4) * 7.5
				fa_r_rot.x += cos(t * 3.4) * 6.5
				head_rot.y += sin(t * 1.9) * 5.0
			&"applaud_nod":
				var clap := absf(sin(t * 5.4))
				sh_l_rot.y += clap * 8.0
				sh_r_rot.y -= clap * 8.0
				fa_l_rot.y += clap * 14.0
				fa_r_rot.y -= clap * 14.0
				head_rot.x += sin(t * 3.6) * 6.0
			&"celebrate_bow":
				head_rot.x += sin(t * 2.6) * 5.0
				torso_rot.x += sin(t * 2.2) * 3.0
			&"lean_watch":
				head_rot.x += sin(t * 2.2) * 2.2
			_:
				head_rot.y += sin(t * 1.1) * 2.8

	_lerp_rot(_torso, torso_rot, speed)
	_lerp_rot(_head, head_rot, speed)
	_lerp_rot(_sh_l, sh_l_rot, speed)
	_lerp_rot(_sh_r, sh_r_rot, speed)
	_lerp_rot(_fa_l, fa_l_rot, speed)
	_lerp_rot(_fa_r, fa_r_rot, speed)

	if _brow_l:
		_brow_l.rotation_degrees = _brow_l.rotation_degrees.lerp(Vector3(0.0, 0.0, -brow_tilt), speed)
		_brow_l.position.y = lerpf(_brow_l.position.y, _brow_l_base_y + brow_lift, speed)
	if _brow_r:
		_brow_r.rotation_degrees = _brow_r.rotation_degrees.lerp(Vector3(0.0, 0.0, brow_tilt), speed)
		_brow_r.position.y = lerpf(_brow_r.position.y, _brow_r_base_y + brow_lift, speed)


func _apply_instant() -> void:
	var pelvis_y := _pelvis_base_y - (0.24 if seated else 0.0) + float(_targets.get("pelvis_dy", 0.0))
	if _pelvis:
		_pelvis.position.y = pelvis_y
	var hip_x := -84.0 if seated else 0.0
	var knee_x := 84.0 if seated else 0.0
	if _hip_l:
		_hip_l.rotation_degrees = Vector3(hip_x, -6.0 if seated else 0.0, 0.0)
	if _hip_r:
		_hip_r.rotation_degrees = Vector3(hip_x, 6.0 if seated else 0.0, 0.0)
	if _knee_l:
		_knee_l.rotation_degrees = Vector3(knee_x, 0.0, 0.0)
	if _knee_r:
		_knee_r.rotation_degrees = Vector3(knee_x, 0.0, 0.0)
	if _torso:
		_torso.rotation_degrees = _targets.get("torso", Vector3.ZERO)
	if _head:
		_head.rotation_degrees = _targets.get("head", Vector3.ZERO)
	if _sh_l:
		_sh_l.rotation_degrees = _targets.get("sh_l", Vector3(-12, 0, -6))
	if _sh_r:
		_sh_r.rotation_degrees = _targets.get("sh_r", Vector3(-12, 0, 6))
	if _fa_l:
		_fa_l.rotation_degrees = _targets.get("fa_l", Vector3(-26, 0, 0))
	if _fa_r:
		_fa_r.rotation_degrees = _targets.get("fa_r", Vector3(-26, 0, 0))
	var brow_tilt := float(_targets.get("brow_tilt", 0.0))
	var brow_lift := float(_targets.get("brow_lift", 0.0))
	if _brow_l:
		_brow_l.rotation_degrees = Vector3(0.0, 0.0, -brow_tilt)
		_brow_l.position.y = _brow_l_base_y + brow_lift
	if _brow_r:
		_brow_r.rotation_degrees = Vector3(0.0, 0.0, brow_tilt)
		_brow_r.position.y = _brow_r_base_y + brow_lift


func _lerp_rot(node: Node3D, target_deg: Vector3, speed: float) -> void:
	if node:
		node.rotation_degrees = node.rotation_degrees.lerp(target_deg, speed)


func _pose_targets(name: StringName) -> Dictionary:
	# Note: Character faces +Z. Negative X swings hanging limbs FORWARD toward +Z;
	# positive X leans TorsoPivot/HeadPivot FORWARD/DOWN toward the desk.
	match name:
		&"idle_guarded":
			return {
				"torso": Vector3(4.0, 0.0, 0.0),
				"head": Vector3(6.0, 2.0, 0.0),
				"sh_l": Vector3(-34.0, 14.0, -8.0),
				"sh_r": Vector3(-32.0, -14.0, 8.0),
				"fa_l": Vector3(-56.0, 22.0, 0.0),
				"fa_r": Vector3(-52.0, -22.0, 0.0),
				"brow_tilt": 8.0,
				"brow_lift": -0.002,
			}
		&"lean_skeptical":
			return {
				"torso": Vector3(-8.0, 4.0, 0.0),
				"head": Vector3(-4.0, -8.0, 3.0),
				"sh_l": Vector3(-38.0, 24.0, -12.0),
				"sh_r": Vector3(-38.0, -24.0, 12.0),
				"fa_l": Vector3(-78.0, 36.0, 0.0),
				"fa_r": Vector3(-78.0, -36.0, 0.0),
				"brow_tilt": 16.0,
				"brow_lift": -0.005,
			}
		&"refuse_close":
			return {
				"torso": Vector3(-12.0, -5.0, 0.0),
				"head": Vector3(-5.0, 0.0, 0.0),
				"sh_l": Vector3(-28.0, 18.0, -10.0),
				"sh_r": Vector3(-66.0, -12.0, 14.0),
				"fa_l": Vector3(-44.0, 16.0, 0.0),
				"fa_r": Vector3(-48.0, -10.0, 0.0),
				"brow_tilt": 20.0,
				"brow_lift": -0.006,
			}
		&"point_ledger":
			return {
				"torso": Vector3(13.0, -4.0, 0.0),
				"head": Vector3(18.0, -4.0, 0.0),
				"sh_l": Vector3(-48.0, 10.0, -8.0),
				"sh_r": Vector3(-62.0, -8.0, 6.0),
				"fa_l": Vector3(-38.0, 12.0, 0.0),
				"fa_r": Vector3(-28.0, -6.0, 0.0),
				"brow_tilt": 4.0,
				"brow_lift": 0.0,
			}
		&"think_nod":
			return {
				"torso": Vector3(8.0, 0.0, 0.0),
				"head": Vector3(10.0, 3.0, 0.0),
				"sh_l": Vector3(-36.0, 10.0, -6.0),
				"sh_r": Vector3(-54.0, -16.0, 8.0),
				"fa_l": Vector3(-42.0, 14.0, 0.0),
				"fa_r": Vector3(-76.0, -24.0, 0.0),
				"brow_tilt": 2.0,
				"brow_lift": 0.002,
			}
		&"nod_relieved":
			return {
				"torso": Vector3(10.0, 0.0, 0.0),
				"head": Vector3(8.0, 0.0, 0.0),
				"sh_l": Vector3(-42.0, 8.0, -12.0),
				"sh_r": Vector3(-48.0, -8.0, 12.0),
				"fa_l": Vector3(-40.0, 10.0, 0.0),
				"fa_r": Vector3(-44.0, -10.0, 0.0),
				"brow_tilt": -6.0,
				"brow_lift": 0.007,
			}
		&"stand_talk":
			return {
				"torso": Vector3(6.0, 4.0, 0.0),
				"head": Vector3(2.0, 8.0, 0.0),
				"sh_l": Vector3(-24.0, 6.0, -8.0),
				"sh_r": Vector3(-62.0, -10.0, 14.0),
				"fa_l": Vector3(-36.0, 8.0, 0.0),
				"fa_r": Vector3(-48.0, -12.0, 0.0),
				"brow_tilt": -5.0,
				"brow_lift": 0.006,
			}
		&"lean_watch":
			return {
				"torso": Vector3(16.0, 0.0, 0.0),
				"head": Vector3(24.0, 0.0, 0.0),
				"sh_l": Vector3(-32.0, 8.0, -8.0),
				"sh_r": Vector3(-32.0, -8.0, 8.0),
				"fa_l": Vector3(-36.0, 10.0, 0.0),
				"fa_r": Vector3(-36.0, -10.0, 0.0),
				"brow_tilt": -2.0,
				"brow_lift": 0.004,
			}
		&"celebrate_bow":
			return {
				"torso": Vector3(14.0, 0.0, 0.0),
				"head": Vector3(12.0, 0.0, 0.0),
				"sh_l": Vector3(-44.0, 18.0, -8.0),
				"sh_r": Vector3(-44.0, -18.0, 8.0),
				"fa_l": Vector3(-66.0, 26.0, 0.0),
				"fa_r": Vector3(-66.0, -26.0, 0.0),
				"brow_tilt": -8.0,
				"brow_lift": 0.008,
			}
		&"explain_hand":
			return {
				"torso": Vector3(6.0, -6.0, 0.0),
				"head": Vector3(4.0, -10.0, 0.0),
				"sh_l": Vector3(-42.0, 8.0, -6.0),
				"sh_r": Vector3(-56.0, -10.0, 10.0),
				"fa_l": Vector3(-64.0, 14.0, 0.0),
				"fa_r": Vector3(-42.0, -8.0, 0.0),
				"brow_tilt": -3.0,
				"brow_lift": 0.004,
			}
		&"comfort_gesture":
			return {
				"torso": Vector3(8.0, -8.0, 0.0),
				"head": Vector3(10.0, -10.0, -3.0),
				"sh_l": Vector3(-38.0, 10.0, -6.0),
				"sh_r": Vector3(-46.0, -16.0, 8.0),
				"fa_l": Vector3(-58.0, 14.0, 0.0),
				"fa_r": Vector3(-54.0, -14.0, 0.0),
				"brow_tilt": 6.0,
				"brow_lift": 0.002,
			}
		&"watch_curious":
			return {
				"torso": Vector3(8.0, 6.0, 0.0),
				"head": Vector3(6.0, 10.0, 2.0),
				"sh_l": Vector3(-24.0, 12.0, -8.0),
				"sh_r": Vector3(-34.0, -14.0, 8.0),
				"fa_l": Vector3(-44.0, 16.0, 0.0),
				"fa_r": Vector3(-62.0, -18.0, 0.0),
				"brow_tilt": 7.0,
				"brow_lift": 0.002,
			}
		&"applaud_nod":
			return {
				"torso": Vector3(6.0, 0.0, 0.0),
				"head": Vector3(6.0, 0.0, 0.0),
				"sh_l": Vector3(-46.0, 20.0, -6.0),
				"sh_r": Vector3(-46.0, -20.0, 6.0),
				"fa_l": Vector3(-68.0, 24.0, 0.0),
				"fa_r": Vector3(-68.0, -24.0, 0.0),
				"brow_tilt": -6.0,
				"brow_lift": 0.007,
			}
		&"check_charter":
			return {
				"torso": Vector3(9.0, -4.0, 0.0),
				"head": Vector3(16.0, -6.0, 0.0),
				"sh_l": Vector3(-46.0, 10.0, -6.0),
				"sh_r": Vector3(-28.0, -6.0, 6.0),
				"fa_l": Vector3(-66.0, 12.0, 0.0),
				"fa_r": Vector3(-34.0, -6.0, 0.0),
				"brow_tilt": -2.0,
				"brow_lift": 0.003,
			}
	return {}
