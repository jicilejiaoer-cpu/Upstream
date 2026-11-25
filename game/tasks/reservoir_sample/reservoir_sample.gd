extends Node3D
## Task B (reservoir_sample): Walkable 3D Longwu Reservoir tea pavilion & north creek inlet.
## - Uses the shared 3rd-person Fieldworker and FieldInteractionHUD.
## - Starts from a turbid cup of tea at the old lakeside pavilion, leads to the marked
##   north creek inlet (LW-N1) to scoop a clear-vs-filled sample bottle and apply its
##   point label (`sample`), then returns to the lakeside sampling desk to cross-check
##   the creek sketch & monitoring sheet and archive (`file_record`).
## - Reads live clarity & tokens exclusively via TaskLink, leaves them untouched, and
##   restores fresh / partial / done states seamlessly.

enum FocusMode { ROAM, TEA_FARMER, TASTING_CUP, CREEK_MOUTH, INLET_SAMPLE, DESK_REVIEW }

const WorldBuilder = preload("res://tasks/reservoir_sample/world_builder.gd")
const TASK := "reservoir_sample"
const CONTENT_PATH := "res://tasks/reservoir_sample/content.json"
const INTERACT_RANGE := 2.85

# Close-up camera poses (world space, 1 unit = 1 meter)
const CAM_FARMER_EYE := Vector3(-3.84, 1.84, 0.32)
const CAM_FARMER_LOOK := Vector3(-4.68, 1.66, -1.06)
const CAM_CUP_EYE := Vector3(-3.62, 1.54, 0.16)
const CAM_CUP_LOOK := Vector3(-4.30, 1.00, -0.58)
const CAM_CREEK_EYE := Vector3(4.55, 1.88, -0.78)
const CAM_CREEK_LOOK := Vector3(6.85, 0.36, -5.40)
const CAM_INLET_EYE := Vector3(4.55, 1.36, 0.24)
const CAM_INLET_LOOK := Vector3(7.05, 0.42, 1.36)
# Desk close-up keeps sketch (left), labeled bottle + teacup (center), stamped sheet (right)
# cleanly above the compact bottom dock while framing Longwu Reservoir & hills across the top!
const CAM_DESK_EYE := Vector3(-2.75, 2.08, -0.26)
const CAM_DESK_LOOK := Vector3(-2.75, 1.02, 0.82)

const CIRCLE_OBSTACLES := [
	Vector3(-6.12, -2.18, 0.32),
	Vector3(-1.48, -2.18, 0.32),
	Vector3(-6.12, 1.18, 0.32),
	Vector3(-1.48, 1.18, 0.32),
	Vector3(-4.45, -0.65, 0.72), # Low tea table
	Vector3(-4.65, -1.08, 0.48), # Old tea farmer
	Vector3(7.72, 0.78, 0.45),   # Inlet marker post
]

var entry: Dictionary = {}
var copy: Dictionary = {}
var world_refs: Dictionary = {}
var focus_mode := FocusMode.ROAM

# Local step states (persisted steps always come from TaskLink entry.record!)
var scooped_unlabeled := false
var checked_sketch := false
var checked_sheet := false
var completed_on_arrival := false
var filing_plays := 0

# Third-person player & shared HUD components
@onready var player: Fieldworker = %PlayerWalker
@onready var visit: FieldInteractionHUD = %VisitHUD
@onready var dialogue: FieldDialogueOverlay = %DialogueOverlay
@onready var top_actions: FieldTopRightActions = %TopRightActions
var cam_yaw := -0.65
var cam_pitch := 0.24
var cam_distance := 4.8
var _focus_eye := CAM_DESK_EYE
var _focus_look := CAM_DESK_LOOK
var _focus_fov := 44.0

var _hotspots: Dictionary = {}
var _pin_buttons: Dictionary = {}
var _pending_hotspot := ""
var _walk_ring: MeshInstance3D

var _pointer_pressed := false
var _orbit_dragging := false
var _pointer_down_pos := Vector2.ZERO
var _touch_stick_id := -1
var _touch_stick_origin := Vector2.ZERO
var _touch_stick_axis := Vector2.ZERO
var _touch_id := -1

var _anim_t := 0.0
var _farmer_pose: StringName = &""
var _scoop_tween: Tween
var _bottle_inlet_base := Vector3.ZERO


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	completed_on_arrival = bool(entry.get("record", {}).get("done", false))
	world_refs = WorldBuilder.build_all(%World)
	_bottle_inlet_base = (world_refs.inlet_bottle.root as Node3D).position
	_setup_player()
	_setup_hotspots()
	_connect_ui()
	_restore_from_entry()
	_update_camera(1.0)
	_update_world_pins()
	if DisplayServer.get_name() != "headless":
		%Ambience.play()


func _setup_player() -> void:
	player.reduced_motion = EntryPreferences.reduced_motion
	player.use_heightfield(
		func(p: Vector2) -> float: return _floor_height(p.x, p.y),
		func(_from: Vector2, to: Vector2) -> bool: return _walkable(to.x, to.y)
	)
	player.moved.connect(_on_player_moved)
	player.route_finished.connect(_on_route_finished)

	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.96, 0.88, 0.66, 0.78)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_walk_ring = WorldBuilder.add_ring(self, 0.24, 0.31, rmat)
	_walk_ring.visible = false


func _setup_hotspots() -> void:
	_hotspots = {
		"tea_farmer": {
			"anchor": Vector3(-4.65, WorldBuilder.PAVILION_Y + 1.52, -1.08),
			"stand": Vector2(-3.42, -0.78),
		},
		"tasting_cup": {
			"anchor": Vector3(-4.29, WorldBuilder.PAVILION_Y + 0.78, -0.57),
			"stand": Vector2(-3.38, -0.35),
		},
		"desk_reservoir": {
			"anchor": Vector3(-2.75, WorldBuilder.DESK_Y + 0.26, 0.85),
			"stand": Vector2(-2.75, -0.18),
		},
		"creek_mouth": {
			"anchor": Vector3(6.75, 0.55, -1.55),
			"stand": Vector2(4.78, -0.82),
		},
		"inlet_sample": {
			"anchor": Vector3(6.55, 0.35, 1.82),
			"stand": Vector2(5.15, 1.32),
		},
	}
	for key: String in _hotspots:
		var pt := FieldInteractionPoint.new()
		pt.action_id = key
		pt.position = _hotspots[key].anchor
		var stand: Vector2 = _hotspots[key].stand
		pt.approach_offset = Vector3(stand.x, _floor_height(stand.x, stand.y), stand.y) - pt.position
		pt.reach = INTERACT_RANGE
		%Targets.add_child(pt)
		_hotspots[key].point = pt

		var btn := Button.new()
		btn.name = "Pin_" + key
		btn.theme_type_variation = &"PaperTab"
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(_click_hotspot.bind(key))
		%WorldPins.add_child(btn)
		_pin_buttons[key] = btn


func _connect_ui() -> void:
	visit.bind_scene(player, %Targets, _current_action_labels(), String(copy.chapter), String(copy.places.pavilion))
	visit.interaction_requested.connect(_on_visit_interaction)

	var back_label := String(entry.get("back", ""))
	top_actions.set_map_back_text(String(copy.back_default) if back_label.is_empty() else back_label)
	top_actions.set_journal_labels("手记", "收起", String(copy.buttons.guide_toggle), String(copy.buttons.guide_close))
	top_actions.map_requested.connect(_leave_scene)
	top_actions.journal_toggled.connect(func(_open: bool) -> void: _refresh_ui())
	%NavInletBtn.pressed.connect(func() -> void: _click_hotspot("inlet_sample", true))
	%NavDeskBtn.pressed.connect(func() -> void: _click_hotspot("desk_reservoir", true))

	dialogue.choice_selected.connect(_on_dialogue_choice)
	dialogue.advance_requested.connect(_exit_focus_to_roam)


func _current_action_labels() -> Dictionary:
	var labels: Dictionary = copy.actions.duplicate(true)
	var rec: Dictionary = entry.get("record", {})
	if bool(rec.get("done", false)):
		for k: String in copy.actions_done:
			labels[k] = copy.actions_done[k]
	elif bool(rec.get("sampled", false)):
		for k: String in copy.actions_partial:
			labels[k] = copy.actions_partial[k]
	return labels


func _current_spot_id() -> String:
	var saved := String(entry.get("record", {}).get("spot", "")).strip_edges()
	return String(copy.spot.id) if saved.is_empty() else saved


func _water_tier(clarity: int) -> int:
	if clarity <= 30:
		return 0
	if clarity <= 60:
		return 1
	if clarity <= 85:
		return 2
	return 3


func _restore_from_entry() -> void:
	entry = TaskLink.entry(TASK)
	var rec: Dictionary = entry.get("record", {})
	var sampled := bool(rec.get("sampled", false))
	var done := bool(rec.get("done", false))

	scooped_unlabeled = false
	checked_sketch = done
	checked_sheet = done

	focus_mode = FocusMode.ROAM
	if done:
		_teleport_player(Vector2(-2.25, -0.22), 0.35)
		cam_yaw = 2.85
		cam_pitch = 0.24
	elif sampled:
		_teleport_player(Vector2(-2.15, -0.25), 0.42)
		cam_yaw = 2.75
		cam_pitch = 0.24
	else:
		_teleport_player(Vector2(-0.55, 0.35), 1.32)
		cam_yaw = 1.20
		cam_pitch = 0.24

	_sync_world_visuals()
	_refresh_ui()


func _sync_world_visuals() -> void:
	var prog: Dictionary = entry.get("progress", {})
	var rec: Dictionary = entry.get("record", {})
	var clarity := int(prog.get("clarity", 20))
	var sampled := bool(rec.get("sampled", false))
	var done := bool(rec.get("done", false))
	var spot_id := _current_spot_id()

	WorldBuilder.apply_water_clarity(world_refs, clarity)
	for cm: ShaderMaterial in world_refs.get("creek_flow_mats", []):
		cm.set_shader_parameter("time_scale", 0.0 if EntryPreferences.reduced_motion else 1.0)
	if world_refs.has("tea_steam"):
		(world_refs.tea_steam as CPUParticles3D).emitting = not EntryPreferences.reduced_motion and DisplayServer.get_name() != "headless"

	# Permanent marker signboard at LW-N1 inlet post (persists across partial & done revisits!)
	(world_refs.spot_sign_mounted as Node3D).visible = sampled
	(world_refs.inlet_beacon as Node3D).visible = not sampled

	# Desk bottle: clearly distinguishes empty vs sampled+labeled via physical water/cork/paper label (no floating text clutter over top bar!)
	var desk_state := "labeled" if sampled else "empty"
	WorldBuilder.set_bottle_visual(world_refs.desk_bottle, desk_state, "")

	# Inlet close-up bottle: empty -> filled_unlabeled -> labeled
	var inlet_state := "labeled" if sampled else ("filled_unlabeled" if scooped_unlabeled else "empty")
	var inlet_tag := (String(copy.sheet_overlay.bottle_labeled) % spot_id) if sampled else (String(copy.sheet_overlay.bottle_filled_unlabeled) if scooped_unlabeled else String(copy.sheet_overlay.bottle_empty))
	WorldBuilder.set_bottle_visual(world_refs.inlet_bottle, inlet_state, inlet_tag)
	(world_refs.inlet_bottle.root as Node3D).visible = (focus_mode == FocusMode.INLET_SAMPLE)
	# Hide the 3rd-person body during first-person close-ups so it never blocks the camera!
	player.visible = (focus_mode == FocusMode.ROAM)

	# Monitoring sheet texture + dynamic live clarity text!
	var sheet_mesh: MeshInstance3D = world_refs.monitoring_sheet
	sheet_mesh.material_override = world_refs.sheet_mat_filed if done else world_refs.sheet_mat_blank
	var tier := _water_tier(clarity)
	var cls_name := String(copy.meters.water_classes[tier])
	var w_name := String(copy.meters.water_names[tier])
	(world_refs.sheet_reading as Label3D).text = String(copy.sheet_overlay.reading_fmt) % [clarity, cls_name, w_name]

	(world_refs.sketch_ring as Node3D).visible = checked_sketch or done
	(world_refs.sheet_ring as Node3D).visible = checked_sheet or done

	var desired_pose := &"talk_tea" if focus_mode == FocusMode.TEA_FARMER else (&"nod_tea" if done else &"idle_tea")
	_set_farmer_pose(desired_pose, _farmer_pose == &"")


func _set_farmer_pose(next_pose: StringName, instant := false) -> void:
	var anim: AnimationPlayer = world_refs.get("farmer_anim") as AnimationPlayer
	if anim == null or not anim.has_animation(next_pose):
		return
	var still := EntryPreferences.reduced_motion
	if _farmer_pose == next_pose and not instant:
		anim.speed_scale = 0.0 if still else 1.0
		return
	_farmer_pose = next_pose
	var clip := anim.get_animation(next_pose)
	clip.loop_mode = Animation.LOOP_LINEAR
	anim.play(next_pose, 0.0 if instant or still else 0.28)
	anim.speed_scale = 0.0 if still else 1.0
	if still or instant:
		anim.seek(clip.length * (0.28 if next_pose == &"talk_tea" else 0.16), true)


func _teleport_player(xz: Vector2, yaw: float) -> void:
	_pending_hotspot = ""
	_walk_ring.hide()
	player.place(Vector3(xz.x, _floor_height(xz.x, xz.y), xz.y), yaw)


func _floor_height(x: float, z: float) -> float:
	# Tea pavilion raised stone plinth
	if x >= -6.25 and x <= -1.08 and z >= -2.35 and z <= 1.40:
		return WorldBuilder.PAVILION_Y
	# East entrance stone steps leading up into pavilion
	if x > -1.08 and x <= -0.22 and z >= -0.95 and z <= 1.10:
		return lerpf(WorldBuilder.PAVILION_Y, 0.0, clampf((x + 1.08) / 0.86, 0.0, 1.0))
	# Stone culvert bridge over north creek
	if x >= 5.10 and x <= 8.35 and z >= -2.25 and z <= -0.85:
		return 0.17
	# Wet stone water-fetching steps descending toward north inlet LW-N1
	if x >= 4.45 and x <= 6.35 and z >= 0.85 and z <= 2.45:
		return lerpf(0.0, -0.24, clampf((z - 0.85) / 1.45, 0.0, 1.0))
	return 0.0


func _walkable(x: float, z: float) -> bool:
	if x < -5.85 or x > 8.65 or z < -3.15:
		return false
	# Keep shore railing / water edge safe except down the stone fetching steps!
	var on_steps := (x >= 4.65 and x <= 6.15 and z >= 0.80 and z <= 2.12)
	if not on_steps and z > 1.48:
		return false
	# Pavilion plinth edge drop-off: enter/exit via east steps only
	var in_pav := (x >= -6.25 and x <= -1.08 and z >= -2.35 and z <= 1.40)
	if in_pav:
		# Don't walk onto the sampling desk footprint
		if x >= -3.82 and x <= -1.68 and z >= 0.22 and z <= 1.45:
			return false
	else:
		# Cannot clip through pavilion west/north/south plinth drop
		if x >= -6.45 and x <= -0.92 and z >= -2.55 and z <= 1.60:
			var on_east_steps := (x > -1.15 and x <= -0.20 and z >= -0.85 and z <= 1.00)
			if not on_east_steps:
				return false
	# North creek channel is water — passable only across the stone culvert bridge!
	if x > 5.58 and x < 7.92:
		var on_bridge := (z >= -2.02 and z <= -1.06)
		if not on_bridge:
			return false
	# Circular furniture / post / NPC obstacles
	for obs: Vector3 in CIRCLE_OBSTACLES:
		if Vector2(x - obs.x, z - obs.y).length_squared() < obs.z * obs.z:
			return false
	return true


func _plan_walk(target: Vector2, hotspot := "") -> void:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-14, -8, 34, 16)
	grid.cell_size = Vector2(0.5, 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for j in range(grid.region.position.y, grid.region.end.y):
		for i in range(grid.region.position.x, grid.region.end.x):
			if not _walkable(float(i) * 0.5, float(j) * 0.5):
				grid.set_point_solid(Vector2i(i, j))
	var from := Vector2i((Vector2(player.global_position.x, player.global_position.z) * 2.0).round())
	var to := Vector2i((target * 2.0).round())
	if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):
		return
	grid.set_point_solid(from, false)
	grid.set_point_solid(to, false)
	var waypoints := grid.get_point_path(from, to)
	if waypoints.is_empty():
		return
	waypoints.remove_at(0)
	waypoints.append(target)
	player.follow_path(waypoints)
	_pending_hotspot = hotspot
	_walk_ring.position = Vector3(target.x, _floor_height(target.x, target.y) + 0.035, target.y)
	_walk_ring.show()


func _on_route_finished(reached: bool) -> void:
	_walk_ring.hide()
	var dest := _pending_hotspot
	_pending_hotspot = ""
	if reached and not dest.is_empty():
		_activate_hotspot(dest)


func _on_player_moved(_feet: Vector3) -> void:
	_update_location_tag()


func _update_location_tag() -> void:
	var place := String(copy.places.pavilion)
	if focus_mode == FocusMode.DESK_REVIEW:
		place = String(copy.places.desk)
	elif focus_mode in [FocusMode.INLET_SAMPLE, FocusMode.CREEK_MOUTH] or player.global_position.x >= 3.2:
		place = String(copy.places.inlet)
	visit.set_location(String(copy.chapter), place)


func _on_visit_interaction(action_id: StringName) -> void:
	_click_hotspot(String(action_id), false)


func _click_hotspot(id: String, shortcut := false) -> void:
	if not _hotspots.has(id):
		return
	top_actions.set_journal_open(false)
	var info: Dictionary = _hotspots[id]
	var stand: Vector2 = info.stand
	var cur := Vector2(player.global_position.x, player.global_position.z)
	if shortcut and EntryPreferences.reduced_motion:
		var look_pt: Vector3 = info.anchor
		_teleport_player(stand, atan2(stand.x - look_pt.x, stand.y - look_pt.z))
		_activate_hotspot(id)
		return
	if cur.distance_to(stand) <= 0.35 or (shortcut and focus_mode != FocusMode.ROAM):
		if cur.distance_to(stand) > 0.35:
			var look_pt: Vector3 = info.anchor
			_teleport_player(stand, atan2(stand.x - look_pt.x, stand.y - look_pt.z))
		_activate_hotspot(id)
		return
	focus_mode = FocusMode.ROAM
	_plan_walk(stand, id)
	_refresh_ui()


func _activate_hotspot(id: String) -> void:
	_pending_hotspot = ""
	player.stop()
	_walk_ring.hide()
	var info: Dictionary = _hotspots[id]
	player.face_point(info.anchor)
	entry = TaskLink.entry(TASK)

	match id:
		"tea_farmer":
			focus_mode = FocusMode.TEA_FARMER
			_focus_eye = CAM_FARMER_EYE
			_focus_look = CAM_FARMER_LOOK
			_focus_fov = 44.0
			_play_sfx(%SfxPaper)
		"tasting_cup":
			focus_mode = FocusMode.TASTING_CUP
			_focus_eye = CAM_CUP_EYE
			_focus_look = CAM_CUP_LOOK
			_focus_fov = 42.0
			_play_sfx(%SfxPaper)
		"creek_mouth":
			focus_mode = FocusMode.CREEK_MOUTH
			_focus_eye = CAM_CREEK_EYE
			_focus_look = CAM_CREEK_LOOK
			_focus_fov = 48.0
			_play_sfx(%SfxPaper)
		"inlet_sample":
			focus_mode = FocusMode.INLET_SAMPLE
			_focus_eye = CAM_INLET_EYE
			_focus_look = CAM_INLET_LOOK
			_focus_fov = 44.0
			_play_sfx(%SfxPaper)
		"desk_reservoir":
			focus_mode = FocusMode.DESK_REVIEW
			_focus_eye = CAM_DESK_EYE
			_focus_look = CAM_DESK_LOOK
			_focus_fov = 44.0
			_play_sfx(%SfxPaper)
	_sync_world_visuals()
	_refresh_ui()


func open_focus_direct(id: String) -> void:
	## Deterministic helper for tests & screenshots: places the actor at the hotspot stand and opens its close-up.
	if not _hotspots.has(id):
		return
	var info: Dictionary = _hotspots[id]
	var stand: Vector2 = info.stand
	var look_pt: Vector3 = info.anchor
	_teleport_player(stand, atan2(stand.x - look_pt.x, stand.y - look_pt.z))
	_activate_hotspot(id)
	_update_camera(1.0)


func _exit_focus_to_roam() -> void:
	focus_mode = FocusMode.ROAM
	_sync_world_visuals()
	_refresh_ui()


func _on_talk_primary() -> void:
	var sampled := bool(entry.get("record", {}).get("sampled", false))
	if focus_mode == FocusMode.CREEK_MOUTH:
		_click_hotspot("inlet_sample", true)
	elif sampled:
		_click_hotspot("desk_reservoir", true)
	else:
		_click_hotspot("inlet_sample", true)


func scoop_water() -> bool:
	entry = TaskLink.entry(TASK)
	if bool(entry.get("record", {}).get("sampled", false)):
		return false
	if scooped_unlabeled:
		return true
	scooped_unlabeled = true
	_play_sfx(%SfxScoop)
	_sync_world_visuals()
	if not EntryPreferences.reduced_motion:
		if _scoop_tween:
			_scoop_tween.kill()
		var bottle_node: Node3D = world_refs.inlet_bottle.root
		bottle_node.position = _bottle_inlet_base + Vector3(0.0, -0.22, 0.08)
		bottle_node.rotation_degrees.x = 26.0
		_scoop_tween = create_tween().set_parallel(true)
		_scoop_tween.tween_property(bottle_node, "position", _bottle_inlet_base, 0.55).set_trans(Tween.TRANS_SINE)
		_scoop_tween.tween_property(bottle_node, "rotation_degrees:x", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	_refresh_ui()
	return true


func apply_label_and_submit() -> bool:
	entry = TaskLink.entry(TASK)
	if "sample" not in entry.get("available", []):
		return false
	if not scooped_unlabeled:
		return false
	var spot_id := String(copy.spot.id)
	if not TaskLink.submit("sample", {"spot": spot_id}):
		_set_beat("save_failed")
		return false
	entry = TaskLink.entry(TASK)
	scooped_unlabeled = false
	_play_sfx(%SfxLabel)
	_sync_world_visuals()
	_refresh_ui()
	return true


func inspect_sketch() -> bool:
	if focus_mode != FocusMode.DESK_REVIEW:
		return false
	checked_sketch = true
	_play_sfx(%SfxPaper)
	_sync_world_visuals()
	_refresh_ui()
	return true


func inspect_sheet() -> bool:
	if focus_mode != FocusMode.DESK_REVIEW:
		return false
	checked_sheet = true
	_play_sfx(%SfxPaper)
	_sync_world_visuals()
	_refresh_ui()
	return true


func submit_file_record() -> bool:
	entry = TaskLink.entry(TASK)
	var rec: Dictionary = entry.get("record", {})
	if not bool(rec.get("sampled", false)):
		return false
	if not (checked_sketch and checked_sheet):
		return false
	if "file_record" not in entry.get("available", []):
		return false
	if not TaskLink.submit("file_record"):
		_set_beat("save_failed")
		return false
	entry = TaskLink.entry(TASK)
	completed_on_arrival = false
	filing_plays += 1
	_play_sfx(%SfxStamp)
	_sync_world_visuals()
	_refresh_ui()
	return true


func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"talk_primary":
			_on_talk_primary()
		"go_inlet":
			_click_hotspot("inlet_sample", true)
		"go_desk":
			_click_hotspot("desk_reservoir", true)
		"scoop_water":
			scoop_water()
		"stick_label":
			apply_label_and_submit()
		"check_sketch":
			inspect_sketch()
		"check_sheet":
			inspect_sheet()
		"file_record":
			submit_file_record()
		"back_roam":
			_exit_focus_to_roam()


func _build_dialogue_choices(sampled: bool, done: bool, avail: Array) -> Array:
	var choices: Array = []
	match focus_mode:
		FocusMode.TEA_FARMER, FocusMode.TASTING_CUP, FocusMode.CREEK_MOUTH:
			var primary_label := String(copy.buttons.go_inlet) if (focus_mode == FocusMode.CREEK_MOUTH or not sampled) else String(copy.buttons.go_desk)
			choices.append({"id": "talk_primary", "label": primary_label})
			choices.append({"id": "back_roam", "label": String(copy.buttons.back_roam)})
		FocusMode.INLET_SAMPLE:
			if not sampled:
				choices.append({
					"id": "scoop_water",
					"label": String(copy.buttons.scoop_done) if scooped_unlabeled else String(copy.buttons.scoop_water),
					"disabled": scooped_unlabeled,
				})
				choices.append({
					"id": "stick_label",
					"label": String(copy.buttons.stick_label),
					"disabled": (not scooped_unlabeled) or ("sample" not in avail),
					"accent": scooped_unlabeled and ("sample" in avail),
				})
			else:
				choices.append({"id": "go_desk", "label": String(copy.buttons.go_desk)})
			choices.append({"id": "back_roam", "label": String(copy.buttons.back_roam)})
		FocusMode.DESK_REVIEW:
			if sampled and not done:
				choices.append({
					"id": "check_sketch",
					"label": String(copy.buttons.check_sketch_done) if checked_sketch else String(copy.buttons.check_sketch),
					"disabled": checked_sketch,
				})
				choices.append({
					"id": "check_sheet",
					"label": String(copy.buttons.check_sheet_done) if checked_sheet else String(copy.buttons.check_sheet),
					"disabled": checked_sheet,
				})
			var file_disabled := true
			var file_label := String(copy.buttons.file_record)
			if done:
				file_disabled = true
				file_label = String(copy.buttons.filed_done)
			elif not sampled:
				file_disabled = true
				file_label = String(copy.buttons.file_need_sample)
			elif not (checked_sketch and checked_sheet):
				file_disabled = true
				file_label = String(copy.buttons.file_need_checks)
			else:
				file_disabled = "file_record" not in avail
				file_label = String(copy.buttons.file_record)
			choices.append({
				"id": "file_record",
				"label": file_label,
				"disabled": file_disabled,
				"accent": not file_disabled,
			})
			if not sampled or done:
				choices.append({"id": "go_inlet", "label": String(copy.buttons.go_inlet)})
			choices.append({"id": "back_roam", "label": String(copy.buttons.back_roam)})
	return choices


func _current_beat_key(sampled: bool, done: bool) -> String:
	match focus_mode:
		FocusMode.ROAM:
			return "roam_done" if done else ("roam_partial" if sampled else "roam_fresh")
		FocusMode.TEA_FARMER:
			return "tea_farmer_done" if done else ("tea_farmer_partial" if sampled else "tea_farmer_fresh")
		FocusMode.TASTING_CUP:
			return "tasting_cup"
		FocusMode.CREEK_MOUTH:
			return "creek_mouth"
		FocusMode.INLET_SAMPLE:
			if done:
				return "inlet_revisit"
			if sampled:
				return "inlet_sampled"
			if scooped_unlabeled:
				return "inlet_scooped"
			return "inlet_fresh"
		FocusMode.DESK_REVIEW:
			if done:
				return "desk_revisit" if completed_on_arrival else "desk_filed_now"
			if not sampled:
				return "desk_empty"
			if checked_sketch and checked_sheet:
				return "desk_ready_file"
			return "desk_partial"
	return "roam_fresh"


func _refresh_ui() -> void:
	entry = TaskLink.entry(TASK)
	var prog: Dictionary = entry.get("progress", {})
	var rec: Dictionary = entry.get("record", {})
	var avail: Array = entry.get("available", [])

	var clarity := int(prog.get("clarity", 20))
	var tokens := int(prog.get("tokens", 0))
	var sampled := bool(rec.get("sampled", false))
	var done := bool(rec.get("done", false))
	var spot_id := _current_spot_id()
	var tier := _water_tier(clarity)
	var cls_str := String(copy.meters.water_classes[tier])

	# Top-left live readings from TaskLink
	%WaterLabel.text = String(copy.meters.water_fmt) % [clarity, cls_str]
	%TokensLabel.text = String(copy.meters.tokens_fmt) % tokens
	if done:
		%RecordLabel.text = String(copy.meters.record_done) % spot_id
	elif sampled:
		%RecordLabel.text = String(copy.meters.record_partial) % spot_id
	else:
		%RecordLabel.text = String(copy.meters.record_none)

	# Field note checklist toggle
	var guide_open: bool = top_actions.is_journal_open()
	top_actions.set_journal_labels("手记", "收起", String(copy.buttons.guide_toggle), String(copy.buttons.guide_close))
	%GuideMargin.visible = guide_open
	%GuideTitle.text = String(copy.title)
	%Step1Label.text = ("%s 1. 前往北溪入库口（%s）取水并贴上点位瓶签" % ["✓" if sampled else "○", spot_id])
	%Step2Label.text = ("%s 2. 回茶棚取样桌对照溪沟草图与监测单归档" % ["✓" if done else "○"])
	%SpotDetailLabel.text = "来水：%s\n当前读数：%d／%s · 筹码 %d（归档保持原值）" % [String(copy.spot.direction), clarity, cls_str, tokens]

	# Shared FieldInteractionHUD active only in ROAM mode
	visit.bind_scene(player, %Targets, _current_action_labels(), String(copy.chapter), String(copy.places.pavilion))
	_update_location_tag()
	visit.set_active(focus_mode == FocusMode.ROAM and not guide_open)
	%WorldPins.visible = (focus_mode == FocusMode.ROAM and not guide_open)

	# Shared immersive Chinese ink-wash FieldDialogueOverlay active during focused scenes
	if focus_mode == FocusMode.ROAM:
		dialogue.hide_dialogue()
		return
	var choices := _build_dialogue_choices(sampled, done, avail)
	_set_beat(_current_beat_key(sampled, done), choices)


func _set_beat(key: String, choices: Array = []) -> void:
	var beat: Dictionary = copy.beats.get(key, {})
	if beat.is_empty():
		return
	var prog: Dictionary = entry.get("progress", {})
	var clarity := int(prog.get("clarity", 20))
	var tokens := int(prog.get("tokens", 0))
	var cls_str := String(copy.meters.water_classes[_water_tier(clarity)])
	var line := String(beat.get("line", ""))
	if key == "desk_filed_now":
		line = line % [clarity, cls_str, clarity, cls_str, tokens]
	elif key == "desk_revisit":
		line = line % [clarity, cls_str, tokens]
	elif "%d" in line and "%s" in line:
		line = line % [clarity, cls_str]
	var speaker := String(beat.get("speaker", ""))
	var hint := String(beat.get("hint", ""))
	var final_choices := choices
	if final_choices.is_empty():
		var rec: Dictionary = entry.get("record", {})
		final_choices = _build_dialogue_choices(bool(rec.get("sampled", false)), bool(rec.get("done", false)), entry.get("available", []))
	var choices_bottom := 152.0 if focus_mode == FocusMode.DESK_REVIEW else 168.0
	dialogue.show_beat(speaker, line, final_choices, {
		"hint": hint,
		"choices_bottom": choices_bottom,
	})


func _physics_process(delta: float) -> void:
	if focus_mode == FocusMode.ROAM and not top_actions.is_journal_open():
		var keys := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		var axis := (keys + _touch_stick_axis).limit_length()
		var direction := axis.rotated(-cam_yaw)
		player.advance(delta, direction, Input.is_key_pressed(KEY_SHIFT))
	else:
		player.stop()

	_update_camera(clampf(delta * 8.0, 0.0, 1.0) if not EntryPreferences.reduced_motion else 1.0)
	_update_world_pins()
	_animate_ambient(delta)


func _animate_ambient(delta: float) -> void:
	if EntryPreferences.reduced_motion:
		return
	_anim_t += delta
	if world_refs.has("boat"):
		var boat: Node3D = world_refs.boat
		boat.position.y = WorldBuilder.WATER_Y + 0.06 + sin(_anim_t * 1.2) * 0.025
		boat.rotation_degrees.z = sin(_anim_t * 0.9) * 1.4
	if world_refs.has("inlet_beacon") and (world_refs.inlet_beacon as Node3D).visible:
		var pulse := 1.0 + sin(_anim_t * 3.2) * 0.08
		(world_refs.inlet_beacon as Node3D).scale = Vector3(pulse, 1.0, pulse)


func _update_camera(blend: float) -> void:
	var cam: Camera3D = %Camera3D
	var target_pos: Vector3
	var target_look: Vector3
	var target_fov := 50.0
	if focus_mode == FocusMode.ROAM:
		var pivot := player.global_position + Vector3(0.0, 1.42, 0.0)
		var offset := Vector3(
			sin(cam_yaw) * cos(cam_pitch) * cam_distance,
			sin(cam_pitch) * cam_distance + 0.45,
			cos(cam_yaw) * cos(cam_pitch) * cam_distance
		)
		target_pos = pivot + offset
		target_pos.y = maxf(target_pos.y, 0.65)
		target_look = pivot + Vector3(0.0, -0.08, 0.0)
		target_fov = 50.0
	else:
		target_pos = _focus_eye
		target_look = _focus_look
		target_fov = _focus_fov

	if blend >= 0.99:
		cam.global_position = target_pos
		cam.fov = target_fov
		cam.look_at(target_look, Vector3.UP)
	else:
		cam.global_position = cam.global_position.lerp(target_pos, blend)
		cam.fov = lerpf(cam.fov, target_fov, blend)
		var desired := Transform3D(Basis(), cam.global_position).looking_at(target_look, Vector3.UP)
		cam.global_basis = cam.global_basis.orthonormalized().slerp(desired.basis.orthonormalized(), blend)


func _update_world_pins() -> void:
	var cam: Camera3D = %Camera3D
	var vp := get_viewport().get_visible_rect()
	var sampled := bool(entry.get("record", {}).get("sampled", false))
	var done := bool(entry.get("record", {}).get("done", false))
	for key: String in _pin_buttons:
		var btn: Button = _pin_buttons[key]
		if focus_mode != FocusMode.ROAM or top_actions.is_journal_open():
			btn.visible = false
			continue
		var anchor: Vector3 = _hotspots[key].anchor + Vector3(0.0, 0.56 if key == "tea_farmer" else 0.38, 0.0)
		if cam.is_position_behind(anchor):
			btn.visible = false
			continue
		var scr := cam.unproject_position(anchor)
		if scr.x < 40.0 or scr.x > vp.size.x - 40.0 or scr.y < 86.0 or scr.y > vp.size.y - 115.0:
			btn.visible = false
			continue
		var dist := player.global_position.distance_to(_hotspots[key].anchor)
		var primary := (not sampled and key in ["tea_farmer", "inlet_sample"]) or (sampled and not done and key == "desk_reservoir") or (done and key in ["desk_reservoir", "inlet_sample"])
		btn.text = String(copy.world_pins[key]) if (primary or dist < 5.5) else "◇"
		btn.reset_size()
		btn.position = scr - btn.size * 0.5
		btn.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if top_actions.is_journal_open():
				top_actions.set_journal_open(false)
			elif focus_mode != FocusMode.ROAM:
				_exit_focus_to_roam()
			else:
				_leave_scene()
			return

	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if focus_mode == FocusMode.ROAM:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				cam_distance = clampf(cam_distance / 1.12, 2.8, 9.5)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				cam_distance = clampf(cam_distance * 1.12, 2.8, 9.5)
				return
			if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				if event.pressed:
					_pointer_pressed = true
					_orbit_dragging = false
					_pointer_down_pos = event.position
				elif _pointer_pressed:
					_pointer_pressed = false
					if not _orbit_dragging and event.button_index == MOUSE_BUTTON_LEFT:
						_handle_roam_tap(event.position)
				return
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_focused_click(event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if focus_mode == FocusMode.ROAM and (_pointer_pressed or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0):
			if event.position.distance_to(_pointer_down_pos) > 6.0 or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
				_orbit_dragging = true
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0044, 0.14, 0.85)
	elif event is InputEventScreenTouch:
		if focus_mode == FocusMode.ROAM:
			if event.pressed:
				if event.position.x < get_viewport().get_visible_rect().size.x * 0.40 and _touch_stick_id == -1:
					_touch_stick_id = event.index
					_touch_stick_origin = event.position
				elif _touch_id == -1:
					_touch_id = event.index
					_pointer_down_pos = event.position
					_orbit_dragging = false
			else:
				if event.index == _touch_stick_id:
					_touch_stick_id = -1
					_touch_stick_axis = Vector2.ZERO
				elif event.index == _touch_id:
					_touch_id = -1
					if not _orbit_dragging:
						_handle_roam_tap(event.position)
		elif event.pressed and _touch_id == -1:
			_touch_id = event.index
			_handle_focused_click(event.position)
		elif not event.pressed and event.index == _touch_id:
			_touch_id = -1
	elif event is InputEventScreenDrag and focus_mode == FocusMode.ROAM:
		if event.index == _touch_stick_id:
			_touch_stick_axis = ((event.position - _touch_stick_origin) / 56.0).limit_length()
		elif event.index == _touch_id:
			if event.position.distance_to(_pointer_down_pos) > 8.0:
				_orbit_dragging = true
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0044, 0.14, 0.85)


func _handle_roam_tap(screen_pt: Vector2) -> void:
	var cam: Camera3D = %Camera3D
	for key: String in _hotspots:
		var anchor: Vector3 = _hotspots[key].anchor
		if not cam.is_position_behind(anchor):
			if cam.unproject_position(anchor).distance_to(screen_pt) < 44.0:
				_click_hotspot(key)
				return
	var origin: Vector3 = cam.project_ray_origin(screen_pt)
	var dir: Vector3 = cam.project_ray_normal(screen_pt)
	var t := 0.8
	while t < 40.0:
		var p := origin + dir * t
		if p.y <= _floor_height(p.x, p.z) + 0.06:
			if _walkable(p.x, p.z):
				_plan_walk(Vector2(p.x, p.z))
			return
		t += 0.25


func _handle_focused_click(point: Vector2) -> void:
	var cam: Camera3D = %Camera3D
	if focus_mode == FocusMode.DESK_REVIEW:
		var sketch: Node3D = world_refs.creek_sketch
		var sheet: Node3D = world_refs.monitoring_sheet
		if Geometry2D.is_point_in_polygon(point, _project_quad(sketch, 0.36, 0.27)):
			inspect_sketch()
		elif Geometry2D.is_point_in_polygon(point, _project_quad(sheet, 0.24, 0.30)):
			inspect_sheet()
	elif focus_mode == FocusMode.INLET_SAMPLE:
		var bottle: Node3D = world_refs.inlet_bottle.root
		if not cam.is_position_behind(bottle.global_position):
			if cam.unproject_position(bottle.global_position + Vector3(0.0, 0.15, 0.0)).distance_to(point) < 95.0:
				if not bool(entry.get("record", {}).get("sampled", false)):
					if not scooped_unlabeled:
						scoop_water()
					else:
						apply_label_and_submit()


func _project_quad(node: Node3D, half_w: float, half_d: float) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for c in [
		Vector3(-half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, half_d),
		Vector3(-half_w, 0.0, half_d),
	]:
		poly.append(%Camera3D.unproject_position(node.to_global(c)))
	return poly


func screen_point(target: String) -> Vector2:
	match target:
		"sketch":
			return %Camera3D.unproject_position((world_refs.creek_sketch as Node3D).global_position)
		"sheet":
			return %Camera3D.unproject_position((world_refs.monitoring_sheet as Node3D).global_position)
		"desk_bottle":
			return %Camera3D.unproject_position((world_refs.desk_bottle.root as Node3D).global_position + Vector3(0.0, 0.14, 0.0))
		"inlet_bottle":
			return %Camera3D.unproject_position((world_refs.inlet_bottle.root as Node3D).global_position + Vector3(0.0, 0.15, 0.0))
	if _pin_buttons.has(target) and (_pin_buttons[target] as Button).is_visible_in_tree():
		return (_pin_buttons[target] as Button).get_global_rect().get_center()
	return Vector2(-1.0, -1.0)


func _play_sfx(sfx: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if sfx and sfx.stream:
		sfx.play()


func _leave_scene() -> void:
	TaskLink.remember("lake")
	TaskLink.leave()
