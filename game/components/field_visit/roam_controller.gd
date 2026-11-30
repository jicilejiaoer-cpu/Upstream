class_name FieldRoamController
extends Node
## Reusable 3rd-person roam <-> close-up focus controller for all walkable 3D tasks.
## Unifies WASD + touch-stick movement, click-to-walk AStarGrid2D pathfinding,
## right/drag orbit + wheel zoom, narrow-window camera framing, ground walk beacon,
## smooth close-up focus transitions, and screen-projected WorldPins hotspot buttons.

signal hotspot_arrived(hotspot_id: String)
signal focus_changed(focus_id: String)
signal player_moved(feet: Vector3)

const TASK_THEME := preload("res://components/field_visit/task_theme.tres")

@export var default_interact_reach := 2.85
@export var roam_fov := 50.0
@export var min_distance := 3.6
@export var max_distance := 12.0
@export var min_pitch := 0.16
@export var max_pitch := 0.92
@export var pin_show_distance := 6.5
@export var pin_label_distance := 3.2
@export var footsteps_enabled := true
@export var camera_collision_mask := 0
@export var camera_collision_margin := 0.34
@export var min_collision_distance := 1.45
@export var max_narrow_pull := 1.85

var roam_distance_fn: Callable
var occluder_update_fn: Callable

var player: Fieldworker
var camera: Camera3D
var world_pins: Control
var targets_parent: Node3D
var visit_hud: FieldInteractionHUD
var dialogue_overlay: Control

var cam_yaw := 0.0
var cam_pitch := 0.22
var cam_distance := 5.2
var roaming := true
var active_focus := ""
var input_enabled := true
var footstep_count := 0

var _height_fn: Callable
var _walkable_fn: Callable
var _astar_region := Rect2i(-24, -24, 48, 48)
var _astar_step := 0.5
var _nav_grid: AStarGrid2D
var _nav_dirty := true
var _hotspots: Dictionary = {}
var _pin_buttons: Dictionary = {}
var _pending_hotspot := ""
var _walk_ring: MeshInstance3D
var _footstep_player: AudioStreamPlayer
var _footstep_streams: Array[AudioStreamWAV] = []
var _footstep_rng := RandomNumberGenerator.new()
var _has_last_feet := false
var _last_feet := Vector2.ZERO
var _step_distance := 0.0

var _focus_eye := Vector3(0.0, 2.0, 2.0)
var _focus_look := Vector3.ZERO
var _focus_fov := 44.0

var _pointer_pressed := false
var _orbit_dragging := false
var _pointer_down_pos := Vector2.ZERO
var _touch_stick_id := -1
var _touch_stick_origin := Vector2.ZERO
var _touch_stick_axis := Vector2.ZERO
var _touch_orbit_id := -1


func setup(
	player_node: Fieldworker,
	camera_node: Camera3D,
	pins_container: Control,
	targets_node: Node3D,
	height_fn: Callable,
	walkable_fn: Callable,
	astar_region := Rect2i(-24, -24, 48, 48),
	astar_step := 0.5,
	hud: FieldInteractionHUD = null,
	dialogue: Control = null
) -> void:
	player = player_node
	camera = camera_node
	world_pins = pins_container
	targets_parent = targets_node
	_height_fn = height_fn
	_walkable_fn = walkable_fn
	_astar_region = astar_region
	_astar_step = astar_step
	_nav_dirty = true
	visit_hud = hud
	if world_pins != null and world_pins.theme == null:
		world_pins.theme = TASK_THEME
	if visit_hud != null and world_pins != null:
		visit_hud.show_aim_marker = false
	if dialogue != null:
		bind_dialogue(dialogue)
	else:
		_sync_visit_hud_visibility()

	player.automatic_input = false
	player.reduced_motion = _reduced_motion()
	player.use_heightfield(
		func(p: Vector2) -> float: return float(_height_fn.call(p.x, p.y)),
		func(_from: Vector2, to: Vector2) -> bool: return bool(_walkable_fn.call(to.x, to.y))
	)
	if not player.moved.is_connected(_on_player_moved):
		player.moved.connect(_on_player_moved)
	if not player.route_finished.is_connected(_on_route_finished):
		player.route_finished.connect(_on_route_finished)
	_ensure_footstep_audio()

	if _walk_ring == null:
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.96, 0.88, 0.66, 0.78)
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_walk_ring = FieldPropKit.ring_mesh(0.24, 0.31, rmat)
		_walk_ring.name = "WalkDestinationRing"
		_walk_ring.visible = false
		if targets_parent:
			targets_parent.add_child(_walk_ring)


func register_hotspot(id: String, anchor: Vector3, stand_xz: Vector2, label_text: String, options := {}) -> FieldInteractionPoint:
	var pt := FieldInteractionPoint.new()
	pt.name = "Target_" + id
	pt.action_id = StringName(id)
	pt.position = anchor
	var stand_y := float(_height_fn.call(stand_xz.x, stand_xz.y)) if _height_fn.is_valid() else 0.0
	pt.approach_offset = Vector3(stand_xz.x, stand_y, stand_xz.y) - anchor
	pt.reach = float(options.get("reach", default_interact_reach))
	pt.enabled = bool(options.get("enabled", true))
	if targets_parent:
		targets_parent.add_child(pt)

	var info := {
		"anchor": anchor,
		"stand": stand_xz,
		"label": label_text,
		"primary": bool(options.get("primary", false)),
		"enabled": bool(options.get("enabled", true)),
		"point": pt,
	}
	if options.has("focus_eye"):
		info["focus_eye"] = options["focus_eye"]
		info["focus_look"] = options.get("focus_look", anchor)
		info["focus_fov"] = float(options.get("focus_fov", 44.0))
	_hotspots[id] = info

	if world_pins:
		var btn := Button.new()
		btn.name = "Pin_" + id
		btn.theme_type_variation = &"WorldPinPrimary" if bool(info["primary"]) else &"WorldPin"
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 13)
		btn.text = label_text
		btn.pressed.connect(approach_hotspot.bind(id, false))
		world_pins.add_child(btn)
		_pin_buttons[id] = btn
	return pt


func set_hotspot_enabled(id: String, enabled: bool) -> void:
	if not _hotspots.has(id):
		return
	_hotspots[id]["enabled"] = enabled
	(_hotspots[id]["point"] as FieldInteractionPoint).enabled = enabled


func set_hotspot_label(id: String, label_text: String) -> void:
	if _hotspots.has(id):
		_hotspots[id]["label"] = label_text


func set_hotspot_primary(id: String, primary: bool) -> void:
	if not _hotspots.has(id):
		return
	_hotspots[id]["primary"] = primary
	if _pin_buttons.has(id):
		(_pin_buttons[id] as Button).theme_type_variation = &"WorldPinPrimary" if primary else &"WorldPin"


func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_clear_gestures()
		if player:
			player.stop()


func teleport(xz: Vector2, yaw: float) -> void:
	_pending_hotspot = ""
	_has_last_feet = false
	_step_distance = 0.0
	if _walk_ring:
		_walk_ring.hide()
	cam_yaw = yaw
	var y := float(_height_fn.call(xz.x, xz.y)) if _height_fn.is_valid() else 0.0
	if player:
		player.place(Vector3(xz.x, y, xz.y), yaw)
		_last_feet = xz
		_has_last_feet = true


func approach_hotspot(id: String, shortcut := false) -> void:
	if not _hotspots.has(id) or not bool(_hotspots[id].get("enabled", true)):
		return
	var info: Dictionary = _hotspots[id]
	var stand: Vector2 = info["stand"]
	var anchor: Vector3 = info["anchor"]
	var cur := Vector2(player.global_position.x, player.global_position.z)
	if shortcut and (_reduced_motion() or not roaming):
		teleport(stand, atan2(stand.x - anchor.x, stand.y - anchor.z))
		_arrive_at_hotspot(id)
		return
	if cur.distance_to(stand) <= 0.28:
		_arrive_at_hotspot(id)
		return
	if not roaming:
		exit_focus()
	plan_walk(stand, id)


func open_focus_direct(id: String) -> void:
	## Deterministic helper for tests and shortcuts: teleports to stand and snaps camera.
	if not _hotspots.has(id):
		return
	var info: Dictionary = _hotspots[id]
	var stand: Vector2 = info["stand"]
	var anchor: Vector3 = info["anchor"]
	teleport(stand, atan2(stand.x - anchor.x, stand.y - anchor.z))
	_arrive_at_hotspot(id)
	update_camera(1.0)


func bind_dialogue(overlay: Control) -> void:
	## Automatically suppresses FieldInteractionHUD bottom prompts whenever DialogueOverlay is open.
	if dialogue_overlay != null and dialogue_overlay.visibility_changed.is_connected(_sync_visit_hud_visibility):
		dialogue_overlay.visibility_changed.disconnect(_sync_visit_hud_visibility)
	dialogue_overlay = overlay
	if dialogue_overlay != null and not dialogue_overlay.visibility_changed.is_connected(_sync_visit_hud_visibility):
		dialogue_overlay.visibility_changed.connect(_sync_visit_hud_visibility)
	_sync_visit_hud_visibility()


func _dialogue_blocks_roam() -> bool:
	if dialogue_overlay != null:
		if dialogue_overlay.visible:
			return true
		if dialogue_overlay.has_method("is_history_open") and bool(dialogue_overlay.call("is_history_open")):
			return true
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("field_quick_settings"):
			if node.has_method("is_open") and bool(node.call("is_open")):
				return true
	return false


func _sync_visit_hud_visibility() -> void:
	var dlg_open := _dialogue_blocks_roam()
	if dlg_open:
		_clear_gestures()
		_pending_hotspot = ""
		if player:
			player.stop()
		if _walk_ring:
			_walk_ring.hide()
	if visit_hud == null:
		return
	visit_hud.set_active(roaming and not dlg_open)


func enter_focus(focus_id: String, eye: Vector3, look_at_pt: Vector3, fov := 44.0) -> void:
	_clear_gestures()
	_pending_hotspot = ""
	if player:
		player.stop()
	if _walk_ring:
		_walk_ring.hide()
	roaming = false
	active_focus = focus_id
	_focus_eye = eye
	_focus_look = look_at_pt
	_focus_fov = fov
	if player:
		player.visible = false
	if world_pins:
		world_pins.visible = false
	_sync_visit_hud_visibility()
	focus_changed.emit(focus_id)


func exit_focus() -> void:
	roaming = true
	active_focus = ""
	if player:
		player.visible = true
	_sync_visit_hud_visibility()
	focus_changed.emit("")


func invalidate_nav_grid() -> void:
	_nav_dirty = true


func _ensure_nav_grid() -> AStarGrid2D:
	if _nav_grid == null:
		_nav_grid = AStarGrid2D.new()
	if _nav_dirty:
		_nav_grid.region = _astar_region
		_nav_grid.cell_size = Vector2(_astar_step, _astar_step)
		_nav_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_nav_grid.update()
		for j in range(_nav_grid.region.position.y, _nav_grid.region.end.y):
			for i in range(_nav_grid.region.position.x, _nav_grid.region.end.x):
				var solid := not bool(_walkable_fn.call(float(i) * _astar_step, float(j) * _astar_step))
				_nav_grid.set_point_solid(Vector2i(i, j), solid)
		_nav_dirty = false
	return _nav_grid


func plan_walk(target: Vector2, hotspot := "") -> bool:
	if player == null or not _walkable_fn.is_valid():
		return false
	var grid := _ensure_nav_grid()
	var inv := 1.0 / _astar_step
	var from := Vector2i((Vector2(player.global_position.x, player.global_position.z) * inv).round())
	var to := Vector2i((target * inv).round())
	if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):
		return false
	var from_was_solid := grid.is_point_solid(from)
	var to_was_solid := grid.is_point_solid(to)
	if from_was_solid:
		grid.set_point_solid(from, false)
	if to_was_solid:
		grid.set_point_solid(to, false)
	var waypoints := grid.get_point_path(from, to)
	if from_was_solid:
		grid.set_point_solid(from, true)
	if to_was_solid:
		grid.set_point_solid(to, true)
	if waypoints.is_empty():
		return false
	waypoints.remove_at(0)
	waypoints.append(target)
	player.follow_path(waypoints)
	_pending_hotspot = hotspot
	if _walk_ring:
		var ty := float(_height_fn.call(target.x, target.y)) if _height_fn.is_valid() else 0.0
		_walk_ring.position = Vector3(target.x, ty + 0.03, target.y)
		_walk_ring.show()
	return true


func update_camera(blend: float) -> void:
	if camera == null or player == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var narrow_pull := 1.0 if aspect >= 1.45 else clampf(1.45 / maxf(aspect, 0.55), 1.0, max_narrow_pull)
	var desired_eye: Vector3
	var desired_look: Vector3
	var desired_fov: float
	var pivot: Vector3
	if roaming:
		desired_look = player.global_position + Vector3(0.0, 1.44, -0.55).rotated(Vector3.UP, cam_yaw)
		var dist := float(roam_distance_fn.call(player.global_position, cam_distance, narrow_pull)) if roam_distance_fn.is_valid() else (cam_distance * narrow_pull)
		var horiz := cos(cam_pitch) * dist
		var offset := Vector3(sin(cam_yaw) * horiz, sin(cam_pitch) * dist, cos(cam_yaw) * horiz)
		desired_eye = desired_look + offset
		if _height_fn.is_valid():
			desired_eye.y = maxf(desired_eye.y, float(_height_fn.call(desired_eye.x, desired_eye.z)) + 0.45)
		desired_fov = roam_fov
		pivot = player.global_position + Vector3(0.0, 1.42, 0.0)
	else:
		desired_look = _focus_look
		desired_eye = _focus_look + (_focus_eye - _focus_look) * narrow_pull
		desired_fov = _focus_fov
		pivot = _focus_look

	var collided := false
	if camera_collision_mask != 0:
		var resolved := _resolve_camera_collision(pivot, desired_eye, min_collision_distance if roaming else 0.85)
		if resolved.distance_squared_to(desired_eye) > 0.0004:
			desired_eye = resolved
			collided = true

	var target_xform := Transform3D(Basis.IDENTITY, desired_eye).looking_at(desired_look, Vector3.UP)
	if blend >= 0.99 or _reduced_motion():
		camera.global_transform = target_xform
		camera.fov = desired_fov
	else:
		var move_blend := maxf(blend, 0.48) if collided else blend
		camera.global_transform = camera.global_transform.interpolate_with(target_xform, move_blend)
		if collided and camera_collision_mask != 0:
			var clamped_pos := _resolve_camera_collision(pivot, camera.global_position, min_collision_distance if roaming else 0.85)
			if clamped_pos.distance_squared_to(camera.global_position) > 0.0004:
				camera.global_transform = Transform3D(Basis.IDENTITY, clamped_pos).looking_at(desired_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, desired_fov, blend)
	if occluder_update_fn.is_valid():
		occluder_update_fn.call(camera.global_position, player.global_position, active_focus)


func _resolve_camera_collision(pivot: Vector3, desired_eye: Vector3, min_dist: float) -> Vector3:
	if camera == null or camera.get_world_3d() == null:
		return desired_eye
	var ray_vec := desired_eye - pivot
	var total_len := ray_vec.length()
	if total_len <= min_dist:
		return desired_eye
	var dir := ray_vec / total_len
	var right := dir.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(dir).normalized()
	var space := camera.get_world_3d().direct_space_state
	var best_dist := total_len
	var probes := [
		Vector3.ZERO,
		right * 0.22,
		-right * 0.22,
		up * 0.20,
		-up * 0.12,
	]
	for off: Vector3 in probes:
		var query := PhysicsRayQueryParameters3D.create(pivot + off * 0.35, desired_eye + off, camera_collision_mask)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_dist := (Vector3(hit.position) - pivot).dot(dir)
			if hit_dist > 0.0:
				best_dist = minf(best_dist, maxf(min_dist, hit_dist - camera_collision_margin))
	return pivot + dir * best_dist


func _is_journal_blocking() -> bool:
	if world_pins == null or world_pins.get_parent() == null:
		return false
	for sibling in world_pins.get_parent().get_children():
		if sibling is FieldJournalDrawer and (sibling as Control).visible:
			return true
		if sibling.has_method("is_journal_open") and bool(sibling.call("is_journal_open")):
			return true
	return false


func update_world_pins() -> void:
	if world_pins == null or camera == null or player == null:
		return
	var show_pins := roaming and input_enabled and not _dialogue_blocks_roam() and not _is_journal_blocking()
	world_pins.visible = show_pins
	if not show_pins:
		return
	var vp_rect := get_viewport().get_visible_rect()
	var safe_rect := Rect2(20.0, 64.0, vp_rect.size.x - 40.0, vp_rect.size.y - 120.0)
	var tl_exclude := Rect2(0.0, 0.0, minf(520.0, vp_rect.size.x * 0.54), 146.0)
	var tr_exclude := Rect2(vp_rect.size.x - 208.0, 0.0, 208.0, 108.0)
	var bl_exclude := Rect2(0.0, vp_rect.size.y - 72.0, minf(420.0, vp_rect.size.x * 0.44), 72.0)
	var has_prompt := visit_hud != null and visit_hud.current != null
	var bc_exclude := Rect2(vp_rect.size.x * 0.5 - 150.0, vp_rect.size.y - 112.0, 300.0, 112.0)
	var active_aim := String(visit_hud.current.action_id) if has_prompt else ""
	var player_xz := Vector2(player.global_position.x, player.global_position.z)
	for id: String in _hotspots:
		var btn: Button = _pin_buttons.get(id)
		if btn == null:
			continue
		var info: Dictionary = _hotspots[id]
		if not bool(info.get("enabled", true)):
			btn.visible = false
			continue
		var anchor: Vector3 = info["anchor"]
		if camera.is_position_behind(anchor) or camera.global_position.distance_to(anchor) > 26.0:
			btn.visible = false
			continue
		var scr := camera.unproject_position(anchor)
		if not safe_rect.has_point(scr):
			btn.visible = false
			continue
		var dist := player_xz.distance_to(info["stand"])
		var primary := bool(info.get("primary", false))
		if dist > pin_show_distance and not primary:
			btn.visible = false
			continue
		var is_current := active_aim == id
		var want_var := &"WorldPinPrimary" if primary else &"WorldPin"
		if btn.theme_type_variation != want_var:
			btn.theme_type_variation = want_var
		var raw_label := String(info["label"])
		if primary:
			btn.text = raw_label if raw_label.begins_with("◆") else ("◆ " + raw_label)
		elif is_current or dist < pin_label_distance:
			btn.text = raw_label if (raw_label.begins_with("◇") or raw_label.begins_with("◆")) else ("◇ " + raw_label)
		else:
			btn.text = "◇"
		btn.modulate = Color(1.08, 1.04, 0.94, 1.0) if is_current else Color.WHITE
		btn.reset_size()
		btn.position = scr - btn.size * 0.5
		var btn_rect := Rect2(btn.position, btn.size)
		if btn_rect.intersects(tl_exclude) or btn_rect.intersects(tr_exclude) or btn_rect.intersects(bl_exclude) or (has_prompt and btn_rect.intersects(bc_exclude)):
			btn.visible = false
			continue
		btn.visible = true


func screen_point(hotspot_id: String) -> Vector2:
	if _pin_buttons.has(hotspot_id):
		var btn: Button = _pin_buttons[hotspot_id]
		if btn.is_visible_in_tree():
			return btn.get_global_rect().get_center()
	return Vector2(-1.0, -1.0)


func _arrive_at_hotspot(id: String) -> void:
	_pending_hotspot = ""
	if player:
		player.stop()
		player.face_point(_hotspots[id]["anchor"])
	if _walk_ring:
		_walk_ring.hide()
	var info: Dictionary = _hotspots[id]
	if info.has("focus_eye"):
		enter_focus(id, info["focus_eye"], info["focus_look"], float(info.get("focus_fov", 44.0)))
	hotspot_arrived.emit(id)


func _on_route_finished(reached: bool) -> void:
	if _walk_ring:
		_walk_ring.hide()
	var dest := _pending_hotspot
	_pending_hotspot = ""
	if reached and not dest.is_empty():
		_arrive_at_hotspot(dest)


func _on_player_moved(feet: Vector3) -> void:
	var xz := Vector2(feet.x, feet.z)
	if _has_last_feet and roaming and footsteps_enabled:
		var delta_dist := xz.distance_to(_last_feet)
		if delta_dist > 0.0005 and delta_dist < 0.9:
			_step_distance += delta_dist
			var jogging := player != null and player.pose == &"jog"
			var stride := 0.96 if jogging else 0.72
			if _step_distance >= stride:
				_step_distance = fmod(_step_distance, stride)
				_play_footstep(jogging)
	_last_feet = xz
	_has_last_feet = true
	player_moved.emit(feet)


func _ensure_footstep_audio() -> void:
	if _footstep_player != null:
		return
	_footstep_rng.randomize()
	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.name = "FootstepAudio"
	_footstep_player.volume_db = FieldAudio.FOOTSTEP_DB
	add_child(_footstep_player)
	if not FieldAudio.is_headless():
		_footstep_streams = FieldAudio.footstep_streams()


func _play_footstep(jogging: bool) -> void:
	footstep_count += 1
	if FieldAudio.is_headless() or _footstep_player == null or _footstep_streams.is_empty():
		return
	var stream: AudioStreamWAV = _footstep_streams[_footstep_rng.randi_range(0, _footstep_streams.size() - 1)]
	_footstep_player.stream = stream
	_footstep_player.pitch_scale = _footstep_rng.randf_range(0.92, 1.08)
	_footstep_player.volume_db = FieldAudio.FOOTSTEP_DB + (2.0 if jogging else 0.0) + _footstep_rng.randf_range(-1.4, 0.9)
	_footstep_player.play()


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if roaming and input_enabled and not _dialogue_blocks_roam():
		var keys := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		var axis := (keys + _touch_stick_axis).limit_length().rotated(-cam_yaw)
		player.reduced_motion = _reduced_motion()
		player.advance(delta, axis, Input.is_key_pressed(KEY_SHIFT))
	else:
		player.stop()
	var blend := 1.0 if _reduced_motion() else clampf(1.0 - exp(-9.0 * delta), 0.0, 1.0)
	update_camera(blend)
	update_world_pins()


func _unhandled_input(event: InputEvent) -> void:
	if not roaming or not input_enabled or _dialogue_blocks_roam() or camera == null:
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_distance = clampf(cam_distance / 1.14, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_distance = clampf(cam_distance * 1.14, min_distance, max_distance)
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if event.pressed:
				_pointer_pressed = true
				_orbit_dragging = false
				_pointer_down_pos = event.position
			elif _pointer_pressed:
				_pointer_pressed = false
				if not _orbit_dragging and event.button_index == MOUSE_BUTTON_LEFT:
					_handle_roam_tap(event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _pointer_pressed or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
			if event.position.distance_to(_pointer_down_pos) > 6.0 or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
				_orbit_dragging = true
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0045, min_pitch, max_pitch)
	elif event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.38 and _touch_stick_id == -1:
				_touch_stick_id = event.index
				_touch_stick_origin = event.position
			elif _touch_orbit_id == -1:
				_touch_orbit_id = event.index
				_pointer_down_pos = event.position
				_orbit_dragging = false
		else:
			if event.index == _touch_stick_id:
				_touch_stick_id = -1
				_touch_stick_axis = Vector2.ZERO
			elif event.index == _touch_orbit_id:
				_touch_orbit_id = -1
				if not _orbit_dragging:
					_handle_roam_tap(event.position)
	elif event is InputEventScreenDrag:
		if event.index == _touch_stick_id:
			_touch_stick_axis = ((event.position - _touch_stick_origin) / 52.0).limit_length()
		elif event.index == _touch_orbit_id and event.position.distance_to(_pointer_down_pos) > 8.0:
			_orbit_dragging = true
			cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
			cam_pitch = clampf(cam_pitch + event.relative.y * 0.0045, min_pitch, max_pitch)


func _handle_roam_tap(screen_pt: Vector2) -> void:
	for id: String in _hotspots:
		var info: Dictionary = _hotspots[id]
		if not bool(info.get("enabled", true)):
			continue
		var anchor: Vector3 = info["anchor"]
		if not camera.is_position_behind(anchor) and camera.unproject_position(anchor).distance_to(screen_pt) < 42.0:
			approach_hotspot(id, false)
			return
	if not _height_fn.is_valid() or not _walkable_fn.is_valid():
		return
	var origin := camera.project_ray_origin(screen_pt)
	var dir := camera.project_ray_normal(screen_pt)
	var t := 1.0
	while t < 48.0:
		var p := origin + dir * t
		if p.y <= float(_height_fn.call(p.x, p.z)) + 0.05:
			if bool(_walkable_fn.call(p.x, p.z)):
				plan_walk(Vector2(p.x, p.z))
			return
		t += 0.35


func _clear_gestures() -> void:
	_pointer_pressed = false
	_orbit_dragging = false
	_touch_stick_id = -1
	_touch_stick_axis = Vector2.ZERO
	_touch_orbit_id = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_gestures()


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/EntryPreferences")
	return prefs != null and bool(prefs.get("reduced_motion"))
