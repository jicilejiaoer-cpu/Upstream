extends Node3D
## Task 02 (reservoir_sample): Walkable 3D Longwu Reservoir tea pavilion & north creek inlet.
## Aligned with the v2.1 shared Multi-AI Task Kit:
## FieldRoamController, FieldMeterStrip, FieldJournalDrawer, FieldHoldSealDock,
## FieldDialogueOverlay, FieldTopRightActions, FieldInteractionHUD, FieldNpcRig, FieldAudio.

enum FocusMode { ROAM, TEA_FARMER, TASTING_CUP, CREEK_MOUTH, INLET_SAMPLE, DESK_REVIEW }

const WorldBuilder = preload("res://tasks/reservoir_sample/world_builder.gd")
const TASK := "reservoir_sample"
const CONTENT_PATH := "res://tasks/reservoir_sample/content.json"
const INTERACT_RANGE := 2.85
const PAVILION_REACH := 1.15

# Close-up camera poses (world space, 1 unit = 1 meter)
const CAM_FARMER_EYE := Vector3(-3.84, 1.84, 0.32)
const CAM_FARMER_LOOK := Vector3(-4.68, 1.66, -1.06)
const CAM_CUP_EYE := Vector3(-3.62, 1.54, 0.16)
const CAM_CUP_LOOK := Vector3(-4.30, 1.00, -0.58)
const CAM_CREEK_EYE := Vector3(4.55, 1.88, -0.78)
const CAM_CREEK_LOOK := Vector3(6.85, 0.36, -5.40)
const CAM_INLET_EYE := Vector3(4.55, 1.36, 0.24)
const CAM_INLET_LOOK := Vector3(7.05, 0.42, 1.36)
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

# Third-person player & shared v2.1 HUD components
@onready var player: Fieldworker = %PlayerWalker
@onready var visit: FieldInteractionHUD = %VisitHUD
@onready var dialogue: FieldDialogueOverlay = %DialogueOverlay
@onready var top_actions: FieldTopRightActions = %TopRightActions
@onready var meter_strip: FieldMeterStrip = %MeterStrip
@onready var journal_drawer: FieldJournalDrawer = %GuideMargin
@onready var seal_dock: FieldHoldSealDock = %HoldSealDock
@onready var roam: FieldRoamController = %Roam

var cam_yaw: float:
	get: return roam.cam_yaw if roam else 0.88
	set(v):
		if roam:
			roam.cam_yaw = v

var _anim_t := 0.0
var farmer_rig: FieldNpcRig
var steward_rig: FieldNpcRig
@onready var voice := preload("res://src/audio/voice_line_player.gd").new()
var _tea_tween: Tween
var _teapot_rest: Vector3
var _scoop_tween: Tween
var _bottle_inlet_base := Vector3.ZERO
var _seal_ring: MeshInstance3D


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	completed_on_arrival = bool(entry.get("record", {}).get("done", false))
	world_refs = WorldBuilder.build_all(%World)
	voice.setup(self, FieldAudio.make_score(self, "res://assets/audio/bgm/bgm_reservoir_tea.ogg"))
	steward_rig = FieldNpcRig.new(world_refs.tea_steward, &"idle")
	_teapot_rest = world_refs.teapot.position
	farmer_rig = FieldNpcRig.new(world_refs.tea_farmer, &"idle_tea", 0.0, 0.28)
	_bottle_inlet_base = (world_refs.inlet_bottle.root as Node3D).position
	_build_desk_seal_ring()
	_setup_roam_and_hotspots()
	_connect_ui()
	_restore_from_entry()
	roam.update_camera(1.0)
	roam.update_world_pins()
	FieldAudio.play_ambience(%Ambience)


func _build_desk_seal_ring() -> void:
	var sheet := world_refs.get("monitoring_sheet") as Node3D
	if sheet == null:
		return
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.78, 0.22, 0.15, 0.90)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_seal_ring = MeshInstance3D.new()
	_seal_ring.name = "ArchiveSealRing"
	_seal_ring.material_override = rmat
	_seal_ring.position = sheet.global_position + Vector3(0.08, 0.015, 0.12)
	_seal_ring.visible = false
	%World.add_child(_seal_ring)


func _setup_roam_and_hotspots() -> void:
	roam.setup(player, %Camera3D, %WorldPins, %Targets, _floor_height, _walkable, Rect2i(-14, -8, 34, 16), 0.5, visit, dialogue)
	roam.player_moved.connect(_on_player_moved)
	roam.hotspot_arrived.connect(_activate_hotspot)

	roam.register_hotspot("tea_farmer", Vector3(-4.65, WorldBuilder.PAVILION_Y + 1.52, -1.08), Vector2(-3.42, -0.78), String(copy.world_pins.tea_farmer), {
		"primary": true, "reach": PAVILION_REACH,
		"focus_eye": CAM_FARMER_EYE, "focus_look": CAM_FARMER_LOOK, "focus_fov": 44.0,
	})
	roam.register_hotspot("tasting_cup", Vector3(-4.29, WorldBuilder.PAVILION_Y + 0.78, -0.57), Vector2(-3.38, -0.35), String(copy.world_pins.tasting_cup), {
		"reach": PAVILION_REACH,
		"focus_eye": CAM_CUP_EYE, "focus_look": CAM_CUP_LOOK, "focus_fov": 42.0,
	})
	roam.register_hotspot("desk_reservoir", Vector3(-2.75, WorldBuilder.DESK_Y + 0.26, 0.85), Vector2(-2.75, -0.18), String(copy.world_pins.desk_reservoir), {
		"reach": PAVILION_REACH,
		"focus_eye": CAM_DESK_EYE, "focus_look": CAM_DESK_LOOK, "focus_fov": 44.0,
	})
	roam.register_hotspot("creek_mouth", Vector3(6.75, 0.55, -1.55), Vector2(4.78, -0.82), String(copy.world_pins.creek_mouth), {
		"reach": INTERACT_RANGE,
		"focus_eye": CAM_CREEK_EYE, "focus_look": CAM_CREEK_LOOK, "focus_fov": 48.0,
	})
	roam.register_hotspot("inlet_sample", Vector3(6.55, 0.35, 1.82), Vector2(5.15, 1.32), String(copy.world_pins.inlet_sample), {
		"primary": true, "reach": INTERACT_RANGE,
		"focus_eye": CAM_INLET_EYE, "focus_look": CAM_INLET_LOOK, "focus_fov": 44.0,
	})


func _connect_ui() -> void:
	visit.bind_scene(player, %Targets, _current_action_labels(), String(copy.chapter), String(copy.places.pavilion))
	visit.set_help(String(copy.roam_help))
	visit.interaction_requested.connect(_on_visit_interaction)

	var back_label := String(entry.get("back", ""))
	top_actions.set_map_back_text(String(copy.back_default) if back_label.is_empty() else back_label)
	top_actions.set_journal_labels("手记", "收起", String(copy.buttons.guide_toggle), String(copy.buttons.guide_close))
	top_actions.escape_handler = _handle_escape
	top_actions.map_requested.connect(_leave_scene)
	top_actions.journal_toggled.connect(_on_journal_toggled)

	journal_drawer.bind_top_actions(top_actions)
	journal_drawer.shortcut_pressed.connect(func(sid: String) -> void:
		top_actions.set_journal_open(false)
		_click_hotspot(sid, true)
	)

	seal_dock.hold_duration = 1.05
	seal_dock.hold_progress_changed.connect(_on_seal_progress)
	seal_dock.hold_cancelled.connect(_on_seal_cancelled)
	seal_dock.hold_completed.connect(_on_seal_completed)

	dialogue.choice_selected.connect(_on_dialogue_choice)
	dialogue.advance_requested.connect(_exit_focus_to_roam)


func _on_journal_toggled(open: bool) -> void:
	roam.set_input_enabled(not open)
	_refresh_ui()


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
	return FieldMeterStrip.water_tier(clarity)


func _restore_from_entry() -> void:
	entry = TaskLink.entry(TASK)
	var rec: Dictionary = entry.get("record", {})
	var sampled := bool(rec.get("sampled", false))
	var done := bool(rec.get("done", false))

	scooped_unlabeled = false
	checked_sketch = done
	checked_sheet = done

	focus_mode = FocusMode.ROAM
	roam.exit_focus()
	if done:
		_teleport_player(Vector2(-2.25, -0.22), 2.85)
	elif sampled:
		_teleport_player(Vector2(-2.15, -0.25), 2.75)
	else:
		_teleport_player(Vector2(-0.35, 0.35), 0.88)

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
		var steam: CPUParticles3D = world_refs.tea_steam
		steam.visible = not EntryPreferences.reduced_motion and not FieldAudio.is_headless()
		steam.emitting = steam.visible

	(world_refs.spot_sign_mounted as Node3D).visible = sampled
	(world_refs.inlet_beacon as Node3D).visible = not sampled

	var desk_state := "labeled" if sampled else "empty"
	WorldBuilder.set_bottle_visual(world_refs.desk_bottle, desk_state, "")

	var inlet_state := "labeled" if sampled else ("filled_unlabeled" if scooped_unlabeled else "empty")
	var inlet_tag := (String(copy.sheet_overlay.bottle_labeled) % spot_id) if sampled else (String(copy.sheet_overlay.bottle_filled_unlabeled) if scooped_unlabeled else String(copy.sheet_overlay.bottle_empty))
	WorldBuilder.set_bottle_visual(world_refs.inlet_bottle, inlet_state, inlet_tag)
	(world_refs.inlet_bottle.root as Node3D).visible = (focus_mode == FocusMode.INLET_SAMPLE)
	player.visible = (focus_mode == FocusMode.ROAM)

	var sheet_mesh: MeshInstance3D = world_refs.monitoring_sheet
	sheet_mesh.material_override = world_refs.sheet_mat_filed if done else world_refs.sheet_mat_blank
	var tier := _water_tier(clarity)
	var cls_name := String(copy.meters.water_classes[tier])
	var w_name := String(copy.meters.water_names[tier])
	(world_refs.sheet_reading as Label3D).text = String(copy.sheet_overlay.reading_fmt) % [clarity, cls_name, w_name]

	(world_refs.sketch_ring as Node3D).visible = checked_sketch or done
	(world_refs.sheet_ring as Node3D).visible = checked_sheet or done

	var desired_pose := &"talk_tea" if focus_mode == FocusMode.TEA_FARMER else (&"nod_tea" if done else &"idle_tea")
	if steward_rig:
		steward_rig.set_pose(&"talk" if focus_mode == FocusMode.TASTING_CUP else &"idle")
	if farmer_rig:
		farmer_rig.set_pose(desired_pose, farmer_rig.pose == &"", 0.28 if desired_pose == &"talk_tea" else 0.16)

	if not seal_dock.holding and _seal_ring:
		FieldPropKit.update_progress_ring(_seal_ring, 0.0)


func _teleport_player(xz: Vector2, yaw: float) -> void:
	roam.teleport(xz, yaw)


func _update_camera(blend: float) -> void:
	roam.update_camera(blend)


func _floor_height(x: float, z: float) -> float:
	if x >= -6.25 and x <= -1.08 and z >= -2.35 and z <= 1.40:
		return WorldBuilder.PAVILION_Y
	if x > -1.08 and x <= -0.22 and z >= -0.95 and z <= 1.10:
		return lerpf(WorldBuilder.PAVILION_Y, 0.0, clampf((x + 1.08) / 0.86, 0.0, 1.0))
	if x >= 5.10 and x <= 8.35 and z >= -2.25 and z <= -0.85:
		return 0.17
	if x >= 4.45 and x <= 6.35 and z >= 0.85 and z <= 2.45:
		return lerpf(0.0, -0.24, clampf((z - 0.85) / 1.45, 0.0, 1.0))
	return 0.0


func _walkable(x: float, z: float) -> bool:
	if x < -5.85 or x > 8.65 or z < -3.15:
		return false
	var on_steps := (x >= 4.65 and x <= 6.15 and z >= 0.80 and z <= 2.12)
	if not on_steps and z > 1.48:
		return false
	var in_pav := (x >= -6.25 and x <= -1.08 and z >= -2.35 and z <= 1.40)
	if in_pav:
		if x >= -3.82 and x <= -1.68 and z >= 0.22 and z <= 1.45:
			return false
	else:
		if x >= -6.45 and x <= -0.92 and z >= -2.55 and z <= 1.60:
			var on_east_steps := (x > -1.15 and x <= -0.20 and z >= -0.85 and z <= 1.00)
			if not on_east_steps:
				return false
	if x > 5.58 and x < 7.92:
		var on_bridge := (z >= -2.02 and z <= -1.06)
		if not on_bridge:
			return false
	for obs: Vector3 in CIRCLE_OBSTACLES:
		if Vector2(x - obs.x, z - obs.y).length_squared() < obs.z * obs.z:
			return false
	return true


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
	top_actions.set_journal_open(false)
	seal_dock.cancel_hold(false)
	seal_dock.visible = false
	roam.approach_hotspot(id, shortcut)


func _activate_hotspot(id: String) -> void:
	entry = TaskLink.entry(TASK)
	match id:
		"tea_farmer":
			focus_mode = FocusMode.TEA_FARMER
		"tasting_cup":
			focus_mode = FocusMode.TASTING_CUP
			if not entry.record.sampled:
				voice.play_line("res_intro")
		"creek_mouth":
			focus_mode = FocusMode.CREEK_MOUTH
		"inlet_sample":
			focus_mode = FocusMode.INLET_SAMPLE
		"desk_reservoir":
			focus_mode = FocusMode.DESK_REVIEW
			FieldAudio.play_sfx(%SfxPaper)
	_sync_world_visuals()
	_refresh_ui()


func open_focus_direct(id: String) -> void:
	roam.open_focus_direct(id)


func _exit_focus_to_roam() -> void:
	seal_dock.cancel_hold(false)
	seal_dock.visible = false
	focus_mode = FocusMode.ROAM
	roam.exit_focus()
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
	OrientalSfxSuite.play(self, "water_scoop", FieldAudio.SFX_DB)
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
	voice.play_line("res_sampled")
	FieldAudio.play_sfx(%SfxLabel)
	_sync_world_visuals()
	_refresh_ui()
	return true


func inspect_sketch() -> bool:
	if focus_mode != FocusMode.DESK_REVIEW:
		return false
	checked_sketch = true
	FieldAudio.play_sfx(%SfxPaper)
	_sync_world_visuals()
	_refresh_ui()
	return true


func inspect_sheet() -> bool:
	if focus_mode != FocusMode.DESK_REVIEW:
		return false
	checked_sheet = true
	FieldAudio.play_sfx(%SfxPaper)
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
	voice.play_line("res_archived")
	seal_dock.cancel_hold(false)
	seal_dock.visible = false
	if _seal_ring:
		FieldPropKit.update_progress_ring(_seal_ring, 0.0)
	FieldAudio.play_sfx(%SfxStamp)
	_sync_world_visuals()
	_refresh_ui()
	return true


func _on_seal_progress(p: float) -> void:
	if _seal_ring:
		FieldPropKit.update_progress_ring(_seal_ring, p, 0.052, 0.070)


func _on_seal_cancelled(_count: int) -> void:
	if _seal_ring:
		FieldPropKit.update_progress_ring(_seal_ring, 0.0)
	dialogue.show_beat(
		"茶棚取样案头 · 落印未成",
		"抬手早了些，朱砂印还没吃进监测单。按稳长按按钮或空格键，等印环闭合即归档。",
		_build_dialogue_choices(true, false, entry.get("available", [])),
		{"capture_confirm_keys": false}
	)


func _on_seal_completed() -> void:
	submit_file_record()


func _compare_samples() -> void:
	if focus_mode != FocusMode.DESK_REVIEW or not bool(entry.record.sampled):
		return
	var colors := [Color("a3662d"), Color("d3c77a")]
	for i in colors.size():
		var liquid: MeshInstance3D = world_refs.comparison_samples[i]
		(liquid.material_override as StandardMaterial3D).albedo_color = colors[i]
	OrientalSfxSuite.play(self, "titration_clink", FieldAudio.SOFT_SFX_DB)
	voice.play_line("res_titration")
	_set_beat("titration", [], seal_dock.visible)


func _pour_tea() -> void:
	var pot: Node3D = world_refs.teapot
	var surface: MeshInstance3D = world_refs.tasting_cup.get_node("TeaSurface")
	if _tea_tween:
		_tea_tween.kill()
	pot.position = _teapot_rest
	pot.rotation.z = 0.0
	if EntryPreferences.reduced_motion:
		surface.position.y = 0.092
	else:
		surface.position.y = 0.075
		_tea_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_tea_tween.tween_property(pot, "position", _teapot_rest + Vector3(0.16, 0.19, 0.18), 0.35)
		_tea_tween.tween_property(pot, "rotation:z", -0.6, 0.20)
		_tea_tween.tween_property(surface, "position:y", 0.092, 0.45)
		_tea_tween.tween_property(pot, "rotation:z", 0.0, 0.18)
		_tea_tween.tween_property(pot, "position", _teapot_rest, 0.30)
	OrientalSfxSuite.play(self, "tea_pour", FieldAudio.SFX_DB)
	voice.play_line("res_tea_check")
	_set_beat("pour_tea")


func _on_dialogue_choice(choice_id: String) -> void:
	match choice_id:
		"talk_primary":
			_on_talk_primary()
		"pour_tea":
			_pour_tea()
		"titration":
			_compare_samples()
		"trace_culvert":
			OrientalSfxSuite.play(self, "culvert_echo", FieldAudio.SOFT_SFX_DB)
			voice.play_line("res_culvert")
			_set_beat("trace_culvert")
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
		"leave_map":
			_leave_scene()
		"back_roam":
			_exit_focus_to_roam()


func _build_dialogue_choices(sampled: bool, done: bool, avail: Array) -> Array:
	var choices: Array = []
	match focus_mode:
		FocusMode.TEA_FARMER, FocusMode.TASTING_CUP, FocusMode.CREEK_MOUTH:
			var primary_label := String(copy.buttons.go_inlet) if (focus_mode == FocusMode.CREEK_MOUTH or not sampled) else String(copy.buttons.go_desk)
			choices.append({"id": "talk_primary", "label": primary_label})
			if focus_mode == FocusMode.TASTING_CUP:
				choices.append({"id": "pour_tea", "label": copy.buttons.pour_tea})
			elif focus_mode == FocusMode.CREEK_MOUTH:
				choices.append({"id": "trace_culvert", "label": copy.buttons.trace_culvert})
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
			if sampled:
				choices.append({"id": "titration", "label": copy.buttons.titration})
			if done:
				choices.append({"id": "leave_map", "label": "返回全景村图", "accent": true})
			elif not sampled:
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
	var cls_str := String(copy.meters.water_classes[_water_tier(clarity)])

	var record_tag := String(copy.meters.record_done) % spot_id if done else (
		String(copy.meters.record_partial) % spot_id if sampled else String(copy.meters.record_none)
	)
	meter_strip.set_standard_readings(prog, record_tag)

	var guide_open: bool = top_actions.is_journal_open()
	top_actions.set_journal_labels("手记", "收起", String(copy.buttons.guide_toggle), String(copy.buttons.guide_close))
	journal_drawer.set_header(String(copy.title), "已归档" if done else ("待归档" if sampled else "待取样"))
	journal_drawer.set_steps([
		{"done": sampled, "text": "前往北溪入库口（%s）取水并贴上点位瓶签" % spot_id},
		{"done": done, "text": "回茶棚取样桌对照溪沟草图与监测单归档"},
	])
	journal_drawer.set_footer_note("来水：%s\n当前读数：%d／%s · 筹码 %d（归档保持原值）" % [String(copy.spot.direction), clarity, cls_str, tokens])
	journal_drawer.set_shortcuts([
		{"id": "inlet_sample", "label": "前往北溪入库口"},
		{"id": "desk_reservoir", "label": "回到茶棚取样桌"},
	], 2)

	# Update primary guidance highlights on WorldPins
	for k: String in ["tea_farmer", "tasting_cup", "desk_reservoir", "creek_mouth", "inlet_sample"]:
		var is_primary := (not sampled and k in ["tea_farmer", "inlet_sample"]) or (sampled and not done and k == "desk_reservoir") or (done and k in ["desk_reservoir", "inlet_sample"])
		roam.set_hotspot_primary(k, is_primary)

	visit.bind_scene(player, %Targets, _current_action_labels(), String(copy.chapter), String(copy.places.pavilion))
	_update_location_tag()
	visit.set_active(focus_mode == FocusMode.ROAM and not guide_open)

	var ready_to_seal := (focus_mode == FocusMode.DESK_REVIEW and sampled and not done and checked_sketch and checked_sheet and "file_record" in avail)
	seal_dock.visible = ready_to_seal
	if ready_to_seal:
		seal_dock.configure(true, "长按落印 · 归档监测单", "正在落印… %d%%")
	else:
		seal_dock.cancel_hold(false)

	if focus_mode == FocusMode.ROAM:
		dialogue.hide_dialogue()
		return
	var choices := _build_dialogue_choices(sampled, done, avail)
	_set_beat(_current_beat_key(sampled, done), choices, ready_to_seal)


func _set_beat(key: String, choices: Array = [], holding_ready := false) -> void:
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
	dialogue.show_beat(speaker, line, final_choices, {
		"hint": hint,
		"capture_confirm_keys": not holding_ready,
	})


func _physics_process(delta: float) -> void:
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


func _handle_escape() -> bool:
	if focus_mode != FocusMode.ROAM:
		_exit_focus_to_roam()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if focus_mode == FocusMode.ROAM:
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_focused_click(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_focused_click(event.position)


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
	return roam.screen_point(target)


func _leave_scene() -> void:
	seal_dock.cancel_hold(false)
	TaskLink.remember("lake")
	TaskLink.leave()
