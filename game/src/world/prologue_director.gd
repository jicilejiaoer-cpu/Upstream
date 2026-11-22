extends Node3D
## 3D Prologue Director: "一滴雨 · 甜笋与苦茶" (T12).
## Follows a 3D raindrop across Qingshan's mountains, bamboo slope, creek, Longwu Reservoir,
## and Xiaolin's courtyard, allowing lateral steering during bamboo & creek beats.

signal beat_changed(beat_id: String, steerable: bool)
signal subtitle_changed(speaker: String, text: String)
signal ink_splash_changed(progress: float)
signal mist_cut_changed(opacity: float)
signal prologue_ready_to_continue

const MAX_OFFSET_M: float = 3.0

var active: bool = false
var ready_to_continue: bool = false

var _beats: Array = []
var _beat_index: int = 0
var _beat_elapsed: float = 0.0
var _shown_line_indices: Dictionary = {}
var _lateral_offset: float = 0.0
var _drag_active: bool = false

var _path := Curve3D.new()
var _path_len: float = 1.0
var _droplet: MeshInstance3D
var _droplet_mat: StandardMaterial3D
var _surface: RefCounted
var _camera_rig: Node3D


func setup(surface: RefCounted, camera_rig: Node3D) -> void:
	_surface = surface
	_camera_rig = camera_rig
	_build_droplet()
	_build_prologue_path()


func start_prologue(prologue_data: Dictionary) -> void:
	_beats = prologue_data.get("beats", [])
	_lateral_offset = 0.0
	_drag_active = false
	ready_to_continue = false
	active = not _beats.is_empty()
	_set_droplet_contamination(0.0)
	ink_splash_changed.emit(0.0)
	if active:
		_enter_beat(0)


func _enter_beat(index: int) -> void:
	_beat_index = index
	_beat_elapsed = 0.0
	_shown_line_indices.clear()
	var beat: Dictionary = _beats[index]
	var beat_id := String(beat["id"])
	mist_cut_changed.emit(0.0)
	beat_changed.emit(beat_id, bool(beat.get("steerable", false)))
	subtitle_changed.emit("", "")
	_update_visuals(beat_id, 0.0)


func stop_prologue() -> void:
	active = false
	ready_to_continue = false
	_droplet.visible = false
	mist_cut_changed.emit(0.0)
	ink_splash_changed.emit(0.0)


func skip_current_beat() -> void:
	if not active:
		return
	if ready_to_continue:
		GameStore.advance_from_prologue()
		return
	if _beat_index < _beats.size() - 1:
		_enter_beat(_beat_index + 1)
	else:
		_beat_elapsed = float(_beats[_beat_index].get("duration", 6.0))


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag_active = event.pressed
	elif event is InputEventMouseMotion and _drag_active:
		if _is_current_steerable():
			_lateral_offset = clampf(_lateral_offset + event.relative.x * 0.025, -MAX_OFFSET_M, MAX_OFFSET_M)


func _process(delta: float) -> void:
	if not active or _beats.is_empty():
		return
	var beat: Dictionary = _beats[_beat_index]
	var beat_id: String = String(beat["id"])
	var dur: float = maxf(1.0, float(beat.get("duration", 8.0)))
	var steerable: bool = bool(beat.get("steerable", false))

	if steerable:
		var steer: float = Input.get_axis("walk_left", "walk_right")
		if is_zero_approx(steer):
			steer = Input.get_axis("ui_left", "ui_right")
		_lateral_offset = clampf(_lateral_offset + steer * delta * 3.6, -MAX_OFFSET_M, MAX_OFFSET_M)
	else:
		_lateral_offset = lerpf(_lateral_offset, 0.0, minf(1.0, delta * 3.0))

	_beat_elapsed += delta
	var t := clampf(_beat_elapsed / dur, 0.0, 1.0)

	# Trigger timed subtitles for this beat
	var lines: Array = beat.get("lines", [])
	for li in lines.size():
		if _shown_line_indices.has(li):
			continue
		var line: Dictionary = lines[li]
		if _beat_elapsed >= float(line.get("at", 0.0)):
			_shown_line_indices[li] = true
			subtitle_changed.emit(String(line.get("speaker", "")), String(line.get("text", "")))

	# Drive 3D droplet & camera pose by beat
	_update_visuals(beat_id, t)

	if _beat_elapsed >= dur:
		if _beat_index < _beats.size() - 1:
			_enter_beat(_beat_index + 1)
		elif not ready_to_continue:
			ready_to_continue = true
			prologue_ready_to_continue.emit()


func _is_current_steerable() -> bool:
	if not active or _beats.is_empty():
		return false
	return bool(_beats[_beat_index].get("steerable", false))


func _update_visuals(beat_id: String, t: float) -> void:
	match beat_id:
		"arrival":
			_droplet.visible = false
			_camera_rig.show_arrival_frame(t)
			mist_cut_changed.emit(smoothstep(0.955, 1.0, t))
		"fall":
			mist_cut_changed.emit(1.0 - smoothstep(0.0, 0.10, t))
			_droplet.visible = true
			_set_droplet_contamination(0.0)
			var pos := Vector3(lerpf(-535.0, -475.0, t), lerpf(210.0, 88.0, t * t), lerpf(255.0, 290.0, t))
			_droplet.global_position = pos
			# Hold the drop below centre as the village emerges behind it.
			_camera_rig.set_external_camera_pose(pos + Vector3(-8.0, 5.5, 11.0), pos + Vector3(2.7, 1.4, -1.5), 54.0)
		"bamboo":
			_droplet.visible = true
			# Turns toxic fluorescent yellow-green as it hits fertilizer near Xiaolin's plot
			_set_droplet_contamination(smoothstep(0.55, 0.85, t))
			var s_dist := lerpf(0.0, _path_len * 0.22, t)
			_place_along_path(s_dist, 5.5, 10.5)
		"creek":
			_droplet.visible = true
			_set_droplet_contamination(1.0)
			var s_dist := lerpf(_path_len * 0.22, _path_len * 0.85, t)
			_place_along_path(s_dist, 7.5, 16.0)
		"reservoir":
			_droplet.visible = true
			_set_droplet_contamination(1.0)
			var dam_start := Vector3(1355.0, 134.0, -425.0)
			var dam_end := Vector3(1455.0, 131.0, -385.0)
			var pos := dam_start.lerp(dam_end, t)
			_droplet.global_position = pos
			var cam := Vector3(lerpf(1335.0, 1405.0, t), lerpf(142.0, 136.0, t), lerpf(-440.0, -408.0, t))
			_camera_rig.set_external_camera_pose(cam, Vector3(1475.0, 129.0, -390.0), 48.0)
		"teacup":
			_droplet.visible = false
			# Dramatic close look at Xiaolin/Kangbo's courtyard, culminating in tea splash!
			var house_pt := Vector3(-455.0, 63.5, 295.0)
			var cam := Vector3(lerpf(-436.0, -445.0, t), lerpf(67.0, 64.2, t), lerpf(316.0, 307.0, t))
			_camera_rig.set_external_camera_pose(cam, house_pt, lerpf(44.0, 34.0, t))
			if t > 0.78:
				ink_splash_changed.emit(smoothstep(0.78, 1.0, t))
		"pullback":
			_droplet.visible = false
			# Ink recedes into dense misty valley overview
			var splash := 1.0 - smoothstep(0.0, 0.45, t)
			ink_splash_changed.emit(splash)
			var cam := Vector3(lerpf(-420.0, -610.0, t), lerpf(120.0, 265.0, t), lerpf(340.0, 560.0, t))
			_camera_rig.set_external_camera_pose(cam, Vector3(-238.0, 66.0, 122.0), 44.0)


func _place_along_path(dist: float, cam_height: float, cam_back: float) -> void:
	var p := _path.sample_baked(clampf(dist, 0.0, _path_len))
	var ahead := _path.sample_baked(clampf(dist + 18.0, 0.0, _path_len))
	var forward := (ahead - p)
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.RIGHT
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var drop_pos := p + right * _lateral_offset
	drop_pos.y = maxf(drop_pos.y, _surface.terrain_height(Vector2(drop_pos.x, drop_pos.z)) + 12.0)
	_droplet.global_position = drop_pos
	var cam_pos := drop_pos - forward * cam_back + Vector3.UP * cam_height
	cam_pos.y = maxf(cam_pos.y, _surface.terrain_height(Vector2(cam_pos.x, cam_pos.z)) + 14.0)
	_camera_rig.set_external_camera_pose(cam_pos, drop_pos + forward * 24.0 + Vector3.DOWN * 3.5, 56.0)


func _build_droplet() -> void:
	_droplet = MeshInstance3D.new()
	_droplet.name = "PrologueRaindrop"
	var mesh := SphereMesh.new()
	mesh.radius = 0.65
	mesh.height = 1.6
	_droplet.mesh = mesh
	_droplet_mat = StandardMaterial3D.new()
	_droplet_mat.albedo_color = Color(0.68, 0.92, 0.98, 0.92)
	_droplet_mat.roughness = 0.08
	_droplet_mat.metallic = 0.15
	_droplet_mat.emission_enabled = true
	_droplet_mat.emission = Color(0.55, 0.88, 0.96)
	_droplet_mat.emission_energy_multiplier = 0.85
	_droplet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_droplet.material_override = _droplet_mat
	_droplet.visible = false
	add_child(_droplet)


func _set_droplet_contamination(k: float) -> void:
	if _droplet_mat == null:
		return
	var clean := Color(0.68, 0.92, 0.98, 0.92)
	var toxic := Color(0.78, 0.95, 0.18, 0.95)
	_droplet_mat.albedo_color = clean.lerp(toxic, k)
	_droplet_mat.emission = Color(0.52, 0.86, 0.95).lerp(Color(0.75, 0.96, 0.15), k)
	_droplet_mat.emission_energy_multiplier = lerpf(0.8, 1.85, k)


func _build_prologue_path() -> void:
	var pts := [
		Vector2(-470.0, 292.0),
		Vector2(-455.0, 305.0),
		Vector2(-415.0, 340.0),
		Vector2(-345.0, 368.0),
		Vector2(-280.0, 290.0),
		Vector2(-190.0, 140.0),
		Vector2(-95.0, -45.0),
		Vector2(80.0, -185.0),
		Vector2(360.0, -310.0),
		Vector2(780.0, -405.0),
		Vector2(1260.0, -425.0),
		Vector2(1420.0, -400.0),
	]
	_path.clear_points()
	for pt: Vector2 in pts:
		var y: float = _surface.terrain_height(pt) + 3.5
		if pt.x > 1250.0:
			y = maxf(y, 132.0)
		_path.add_point(Vector3(pt.x, y, pt.y))
	_path.bake_interval = 8.0
	_path_len = maxf(1.0, _path.get_baked_length())
