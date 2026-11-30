extends Node3D
## Task 03 (fund_charter): Walkable 3D Qingshan mini-world level.
## Aligned with the v2.1 shared Multi-AI Task Kit:
## FieldRoamController, FieldMeterStrip, FieldJournalDrawer, FieldHoldSealDock,
## FieldDialogueOverlay, FieldTopRightActions, FieldInteractionHUD, FieldPropKit, FieldAudio.

enum Stage { WANG, CAMPHOR }
enum FocusMode { ROAM, CLUE, WANG_TALK, WANG_DESK, CAMPHOR_TALK, CAMPHOR_SEAL }
enum WangPhase { R1_OPEN, R2_CONCERN, R2_TENSE, R3_DECISION, R3_BRINK, REFUSED, DESK_CHECK, PLEDGED }
enum CamphorPhase { LOCKED, CROWD_INQUIRY, SEAL_READY, DONE }

const CharacterRig = preload("res://tasks/fund_charter/character_rig.gd")
const TASK := "fund_charter"
const CONTENT_PATH := "res://tasks/fund_charter/content.json"

# Document & clue paper textures
const PLEDGE_BLANK_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_blank.webp")
const PLEDGE_SIGNED_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_signed.webp")
const LEDGER_TEX := preload("res://tasks/fund_charter/assets/textures/wang_ledger_pages.webp")
const CHARTER_TEX := preload("res://tasks/fund_charter/assets/textures/charter_scroll.webp")
const JOURNAL_TEX := preload("res://tasks/fund_charter/assets/textures/wang_journal_sheet.webp")
const SEAL_STAMP_TEX := preload("res://tasks/fund_charter/assets/textures/charter_seal_stamp.webp")
const CLUE_HERBICIDE_TEX := preload("res://tasks/fund_charter/assets/textures/clue_herbicide_note.webp")
const CLUE_TUITION_TEX := preload("res://tasks/fund_charter/assets/textures/clue_tuition_slip.webp")
const CLUE_WATER_TEX := preload("res://tasks/fund_charter/assets/textures/clue_water_notice.webp")

const CLUE_IDS := ["herbicide", "billhook", "water_notice", "tuition"]
const HOLD_SECONDS := 1.15
const INTERACT_RANGE := 2.85

# Local transforms inside CovenantSet (scale 0.28, rot_y 180)
const SEAL_REST_UNSEALED := Vector3(1.82, 0.13, 0.16)
const SEAL_REST_SEALED := Vector3(1.76, 0.0, 0.80)
const INKPAD_UNSEALED := Vector3(1.82, 0.0, 0.16)
const INKPAD_SEALED := Vector3(2.42, 0.0, 0.78)
const JOURNAL_SEALED_POS := Vector3(2.02, 0.01, -0.44)

# Refined close-up camera poses in world space (clears right choices & avoids knee crop at camphor seal)
const WANG_TALK_EYE := Vector3(0.76, 3.16, -14.23)
const WANG_TALK_LOOK := Vector3(-0.18, 3.09, -16.12)
const WANG_DESK_EYE := Vector3(-0.18, 3.48, -14.56)
const WANG_DESK_LOOK := Vector3(0.14, 2.46, -15.22)
const CAMPHOR_TALK_EYE := Vector3(-2.35, 1.84, 14.25)
const CAMPHOR_TALK_LOOK := Vector3(0.35, 1.38, 18.15)
const CAMPHOR_SEAL_EYE := Vector3(-0.04, 2.02, 16.72)
const CAMPHOR_SEAL_LOOK := Vector3(-0.04, 0.78, 17.18)
const CAMPHOR_DONE_EYE := Vector3(-0.08, 2.04, 16.74)
const CAMPHOR_DONE_LOOK := Vector3(-0.08, 0.78, 17.18)

const OBSTACLES := [
	Vector3(0.0, -15.2, 0.92),      # Eight-Immortals Table
	Vector3(-0.36, -16.12, 0.52),   # Wang Kangyun in 堂屋
	Vector3(3.35, -14.2, 0.72),     # East Side Cabinet
	Vector3(-8.2, -9.2, 0.82),      # Bamboo Shed Crate
	Vector3(-6.0, -12.6, 0.58),     # West Chopping Stump
	Vector3(6.3, -9.1, 0.86),       # Water Vat & Washstand
	Vector3(4.8, -5.8, 0.78),       # Drying Rack
	Vector3(-5.8, 13.6, 0.82),      # Village Notice Board
	Vector3(4.2, 19.2, 2.25),       # Ancient Camphor Tree stone ring
	Vector3(0.0, 17.2, 1.04),       # Covenant Stone Table
	Vector3(-1.58, 18.12, 0.52),    # Villager Rep
	Vector3(1.48, 18.16, 0.52),     # Trust Witness
]

var entry: Dictionary = {}
var copy: Dictionary = {}
var stage := Stage.WANG
var focus_mode := FocusMode.ROAM
var wang_phase := WangPhase.R1_OPEN
var camphor_phase := CamphorPhase.LOCKED

var discovered_clues: Dictionary = {}
var empathy_score := 0
var patience := 0
var checked_income := false
var checked_terms := false

var hold_progress: float:
	get: return seal_dock.hold_progress if seal_dock else 0.0
	set(v):
		if seal_dock:
			seal_dock.hold_progress = v

var holding: bool:
	get: return seal_dock.holding if seal_dock else false

var early_release_count: int:
	get: return seal_dock.early_release_count if seal_dock else 0

var cam_yaw: float:
	get: return roam.cam_yaw if roam else 0.0
	set(v):
		if roam:
			roam.cam_yaw = v

# 3rd-person player & shared v2.1 HUD components
@onready var player: Fieldworker = %PlayerWalker
@onready var visit: FieldInteractionHUD = %VisitHUD
@onready var dialogue: FieldDialogueOverlay = %DialogueOverlay
@onready var top_actions: FieldTopRightActions = %TopRightActions
@onready var meter_strip: FieldMeterStrip = %MeterStrip
@onready var journal_drawer: FieldJournalDrawer = %JournalDrawer
@onready var seal_dock: FieldHoldSealDock = %HoldSealDock
@onready var roam: FieldRoamController = %Roam

# NPC skeletal performance rigs (shared FieldNpcRig)
var wang_house_rig: FieldNpcRig
var wang_camphor_rig: FieldNpcRig
var villager_rig: FieldNpcRig
var witness_rig: FieldNpcRig
var score: AudioStreamPlayer
var _score_stage := Stage.WANG
@onready var voice := preload("res://src/audio/voice_line_player.gd").new()

var _hotspot_cams: Dictionary = {}
var _clue_rings: Dictionary = {}
var _active_clue_id := ""
var _last_speaker := ""
var _last_line := ""
var _last_hint := ""

var _touch_id := -1
var _stamp_anim := false
var _seal_mark: MeshInstance3D
var _pledge_mesh: MeshInstance3D
var _ink_brush: Node3D
var _brush_rest_transform: Transform3D
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _abacus_cols: Array[Node3D] = []
var _abacus_phase := 0
var _clue_pulse_t := 0.0
var _charge_tick := 0.0
var _revisit := false
var _charter_reader: Control
var _charter_panel: PanelContainer
var _charter_zoom := 1.0
var _charter_zoom_label: Label
var _charter_close_btn: Button
var _charter_seal_status: Label
var _charter_text_nodes: Array[Dictionary] = []


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	_revisit = bool(entry.get("record", {}).get("done", false))
	empathy_score = int(entry.get("record", {}).get("empathy", 0))
	_setup_world_materials()
	_setup_characters()
	_setup_props()
	_setup_roam_and_hotspots()
	_build_charter_reader()
	_connect_ui()
	score = FieldAudio.make_score(self, "res://tasks/fund_charter/courtyard_music.tres")
	voice.setup(self, score)
	# Both published versions address these same player controls by their scene-unique names.
	_name_control(top_actions.journal_button, &"NotebookToggle")
	_name_control(top_actions.map_button, &"Back")
	_name_control(journal_drawer.get_child(0), &"ClueStripMargin")
	_name_control(journal_drawer.note_label, &"JournalBadge")
	_name_control(seal_dock.hold_button, &"SealHoldButton")
	_restore_from_entry()
	roam.update_camera(1.0)
	roam.update_world_pins()
	FieldAudio.play_ambience(%Ambience)


func _setup_world_materials() -> void:
	var stream := ShaderMaterial.new()
	stream.shader = preload("res://tasks/fund_charter/creek.gdshader")
	var ridge := ShaderMaterial.new()
	ridge.shader = preload("res://tasks/fund_charter/ridges.gdshader")
	var mat_map := {
		"MatDistantHills": ridge,
		"FarTeaRidge": ridge,
		"MistRidge": ridge,
		"MatCreekWater": stream,
		"MatForestFloor": FieldPropKit.qingshan_pbr("forest", Color(0.63, 0.68, 0.55), 0.96, Vector3.ONE, false),
		"MatEarth": FieldPropKit.qingshan_pbr("earth", Color(0.92, 0.88, 0.80), 0.95, Vector3.ONE, false),
		"MatPaving": FieldPropKit.qingshan_pbr("paving", Color(0.92, 0.90, 0.86), 0.88, Vector3.ONE, false),
		"MatStoneBlock": FieldPropKit.qingshan_pbr("stone", Color(0.88, 0.87, 0.83), 0.90, Vector3.ONE, false),
		"MatFootpath": FieldPropKit.qingshan_pbr("footpath", Color(0.94, 0.90, 0.84), 0.92, Vector3.ONE, false),
		"MatPlaster": FieldPropKit.qingshan_pbr("plaster", Color(0.84, 0.83, 0.75), 0.92, Vector3.ONE, false),
		"MatBrick": FieldPropKit.qingshan_pbr("brick", Color(0.71, 0.67, 0.60), 0.90, Vector3.ONE, false),
		"MatTimber": FieldPropKit.qingshan_pbr("timber", Color(0.48, 0.46, 0.40), 0.80, Vector3.ONE, false),
		"MatRoof": FieldPropKit.qingshan_pbr("roof", Color(0.76, 0.78, 0.80), 0.84, Vector3.ONE, false),
		"MatBark": FieldPropKit.qingshan_pbr("bark", Color(0.82, 0.78, 0.72), 0.94, Vector3.ONE, false),
	}
	for mesh_node: MeshInstance3D in %MiniWorld.find_children("*", "MeshInstance3D", true, false):
		if not mesh_node.mesh:
			continue
		for s_idx in mesh_node.mesh.get_surface_count():
			var orig_mat := mesh_node.mesh.surface_get_material(s_idx)
			if orig_mat and mat_map.has(orig_mat.resource_name):
				mesh_node.set_surface_override_material(s_idx, mat_map[orig_mat.resource_name])


func _setup_characters() -> void:
	wang_house_rig = CharacterRig.new(%WangKangyun, 0.0)
	wang_camphor_rig = CharacterRig.new(%WangKangyunCamphor, 0.5)
	villager_rig = CharacterRig.new(%VillagerRep, 0.29)
	witness_rig = CharacterRig.new(%TrustWitness, 0.71)
	for performer: Node3D in [%WangKangyun, %WangKangyunCamphor, %VillagerRep, %TrustWitness]:
		CharacterLiveliness.attach(performer)


func _matte_paper_mat(tex: Texture2D, tint := Color(0.72, 0.70, 0.65), alpha := false) -> StandardMaterial3D:
	var mat := FieldPropKit.paper_mat(tex, alpha)
	mat.albedo_color = tint
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


func _setup_props() -> void:
	var ledger_mesh := %BambooLedger.find_child("LedgerPages", true, false) as MeshInstance3D
	if ledger_mesh:
		ledger_mesh.material_override = _matte_paper_mat(LEDGER_TEX, Color(0.78, 0.76, 0.72))
	var charter_mesh := %CharterScroll.find_child("CharterSheet", true, false) as MeshInstance3D
	if charter_mesh:
		charter_mesh.material_override = _matte_paper_mat(CHARTER_TEX, Color(0.68, 0.65, 0.60))
	var journal_mesh := %WangJournal.find_child("JournalSheet", true, false) as MeshInstance3D
	if journal_mesh:
		journal_mesh.material_override = _matte_paper_mat(JOURNAL_TEX, Color(0.68, 0.65, 0.60))

	var note_mesh := %ClueHerbicideBasket.find_child("NoteTag", true, false) as MeshInstance3D
	if note_mesh:
		note_mesh.material_override = FieldPropKit.paper_mat(CLUE_HERBICIDE_TEX)
	var tuition_mesh := %ClueTuitionSlip.find_child("TuitionPaper", true, false) as MeshInstance3D
	if tuition_mesh:
		tuition_mesh.material_override = FieldPropKit.paper_mat(CLUE_TUITION_TEX)
	var notice_mesh := %ClueWaterNotice.find_child("NoticePaper", true, false) as MeshInstance3D
	if notice_mesh:
		notice_mesh.material_override = FieldPropKit.paper_mat(CLUE_WATER_TEX)

	_create_clue_beacon("herbicide", %ClueHerbicideBasket, 0.48)
	_create_clue_beacon("billhook", %ClueBillhookVest, 0.48)
	_create_clue_beacon("water_notice", %ClueWaterNotice, 0.46)
	_create_clue_beacon("tuition", %ClueTuitionSlip, 0.46)

	_pledge_mesh = %PledgeSlip.find_child("PledgeSheet", true, false) as MeshInstance3D
	_ink_brush = %BrushAndTea.find_child("InkBrush", true, false) as Node3D
	if _ink_brush:
		_brush_rest_transform = _ink_brush.transform
	for i in 7:
		var col := %WoodenAbacus.find_child("Col_%d" % i, true, false) as Node3D
		if col:
			_abacus_cols.append(col)
	_seal_mark = %CharterScroll.find_child("SealMark", true, false) as MeshInstance3D
	if _seal_mark:
		_seal_mark.material_override = FieldPropKit.paper_mat(SEAL_STAMP_TEX, true)
		_seal_mark.visible = false
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.albedo_color = Color(0.74, 0.21, 0.14, 0.92)
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring_mesh = MeshInstance3D.new()
		_ring_mesh.name = "SealProgressRing"
		_ring_mesh.material_override = _ring_mat
		_ring_mesh.visible = false
		_seal_mark.get_parent().add_child(_ring_mesh)
		_ring_mesh.position = _seal_mark.position + Vector3(0, 0.008, 0)


func _create_clue_beacon(id: String, parent_node: Node3D, radius: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.92, 0.42, 0.20, 0.85)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := FieldPropKit.ring_mesh(radius - 0.07, radius, mat, 32)
	ring.name = "ClueBeacon_" + id
	ring.position = Vector3(0.0, 0.018, 0.0)
	parent_node.add_child(ring)
	_clue_rings[id] = ring


func _setup_roam_and_hotspots() -> void:
	# Pass null for dialogue so passive refusal banner on ROAM re-entry never locks walking;
	# _refresh_ui manages visit.set_active cleanly.
	roam.setup(player, %Camera3D, %WorldPins, $Targets, _floor_height, _walkable, Rect2i(-23, -37, 47, 85), 0.5, visit, null)
	# Drive roam._physics_process from fund_charter._physics_process so headless tests
	# that step scene._physics_process(dt) directly advance both player and camera.
	roam.set_physics_process(false)
	roam.player_moved.connect(_player_moved)
	roam.hotspot_arrived.connect(_activate_hotspot)

	_hotspot_cams = {
		"clue_herbicide": {"eye": Vector3(-6.35, 2.82, -9.15), "look": Vector3(-8.20, 2.24, -9.20)},
		"clue_billhook": {"eye": Vector3(-4.45, 2.90, -11.35), "look": Vector3(-5.95, 2.22, -12.58)},
		"clue_water_notice": {"eye": Vector3(4.55, 3.00, -7.35), "look": Vector3(6.08, 2.34, -8.55)},
		"clue_tuition": {"eye": Vector3(2.15, 3.22, -13.10), "look": Vector3(3.32, 2.50, -14.20)},
		"chen_board": {"eye": Vector3(-4.15, 1.88, 15.25), "look": Vector3(-5.75, 1.50, 13.65)},
	}

	var defs := {
		"clue_herbicide": [Vector3(-8.20, 2.75, -9.20), Vector2(-6.75, -9.05), false],
		"clue_billhook": [Vector3(-6.00, 2.72, -12.60), Vector2(-4.65, -12.05), false],
		"clue_water_notice": [Vector3(6.10, 2.82, -8.50), Vector2(4.75, -8.55), false],
		"clue_tuition": [Vector3(3.35, 3.00, -14.20), Vector2(1.85, -14.15), false],
		"wang_npc": [Vector3(-0.36, 3.45, -16.12), Vector2(0.0, -13.65), true],
		"wang_desk": [Vector3(0.0, 2.86, -15.20), Vector2(0.0, -13.85), false],
		"chen_board": [Vector3(-5.80, 2.55, 13.60), Vector2(-4.35, 14.55), false],
		"camphor_crowd": [Vector3(-0.38, 1.92, 18.42), Vector2(-0.15, 15.35), true],
		"camphor_table": [Vector3(0.0, 1.25, 17.20), Vector2(0.0, 15.65), false],
	}
	for key: String in defs:
		var d: Array = defs[key]
		roam.register_hotspot(key, d[0], d[1], String(copy.hotspots[key]), {
			"primary": bool(d[2]),
			"reach": INTERACT_RANGE,
		})


func _connect_ui() -> void:
	visit.bind_scene(player, $Targets, copy.actions, copy.chapter, copy.stages.wang)
	visit.set_help(String(copy.roam_help))
	visit.interaction_requested.connect(func(aid: StringName) -> void: _click_hotspot(String(aid), false))

	var back_label := String(copy.back_default) if String(entry.get("back", "")).is_empty() else String(entry.back)
	top_actions.set_map_back_text(back_label)
	top_actions.set_journal_labels("手记", "收起", String(copy.notebook), String(copy.close_notebook))
	top_actions.escape_handler = _handle_escape
	top_actions.journal_toggled.connect(func(_open: bool) -> void: _refresh_ui())
	top_actions.map_requested.connect(_leave_task)

	journal_drawer.bind_top_actions(top_actions)
	journal_drawer.shortcut_pressed.connect(_on_journal_shortcut)

	seal_dock.hold_duration = HOLD_SECONDS
	seal_dock.hold_started.connect(_on_seal_started)
	seal_dock.hold_progress_changed.connect(_on_seal_progress)
	seal_dock.hold_cancelled.connect(_on_seal_cancelled)
	seal_dock.hold_completed.connect(_complete_seal)

	dialogue.choice_selected.connect(choose_dialogue)
	dialogue.advance_requested.connect(_on_dialogue_advance)


func _on_journal_shortcut(sid: String) -> void:
	top_actions.set_journal_open(false)
	if sid == "stage_wang":
		show_stage(Stage.WANG)
	elif sid == "stage_camphor":
		show_stage(Stage.CAMPHOR)
	else:
		_click_hotspot(sid, true)


func _on_dialogue_advance() -> void:
	if focus_mode == FocusMode.CLUE:
		_exit_focus_to_roam()


func _restore_from_entry() -> void:
	var rec: Dictionary = entry.get("record", {})
	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	var stance := String(rec.get("stance", ""))
	empathy_score = int(rec.get("empathy", 0))
	if pledged:
		checked_income = true
		checked_terms = true
		wang_phase = WangPhase.PLEDGED
	else:
		wang_phase = WangPhase.R1_OPEN
	_apply_pledge_texture(pledged)
	_sync_npc_locations(pledged, done)

	if done:
		camphor_phase = CamphorPhase.DONE
		_apply_sealed_layout(true)
		_teleport_player(Vector2(0.0, 15.2), PI)
		stage = Stage.CAMPHOR
		focus_mode = FocusMode.CAMPHOR_SEAL
		roam.enter_focus("camphor_done", CAMPHOR_DONE_EYE, CAMPHOR_DONE_LOOK, 38.0)
		_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
		_apply_camphor_poses(&"celebrate_bow", &"applaud_nod", &"check_charter", true)
	elif pledged and "seal" in entry.get("available", []):
		camphor_phase = CamphorPhase.CROWD_INQUIRY
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, 12.2), PI)
		stage = Stage.CAMPHOR
		focus_mode = FocusMode.ROAM
		roam.exit_focus()
		_set_beat("roam_plaza")
		_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter", true)
	elif pledged:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, -5.5), 0.0)
		stage = Stage.WANG
		focus_mode = FocusMode.ROAM
		roam.exit_focus()
		_set_beat("pledged_wait_chen")
		_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter", true)
	else:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, -3.4), 0.0)
		stage = Stage.WANG
		focus_mode = FocusMode.ROAM
		roam.exit_focus()
		if stance == "refused":
			_set_beat("wang_r1_revisit_refused")
			wang_house_rig.set_pose(&"lean_skeptical", true)
		else:
			_set_beat("roam_courtyard")
			wang_house_rig.set_pose(&"idle_guarded", true)
		_apply_camphor_poses(&"idle_guarded", &"watch_curious", &"check_charter", true)
	_refresh_ui()


func _sync_npc_locations(pledged: bool, done: bool) -> void:
	var at_camphor := pledged or done
	var changed: bool = (%WangKangyunCamphor.visible != at_camphor)
	%WangKangyun.visible = not at_camphor
	%WangKangyunCamphor.visible = at_camphor
	if changed and roam:
		roam.invalidate_nav_grid()


func _teleport_player(xz: Vector2, yaw: float) -> void:
	roam.teleport(xz, yaw)


func _update_camera(blend: float) -> void:
	roam.update_camera(blend)


func _plan_walk(target: Vector2, hotspot := "") -> void:
	roam.plan_walk(target, hotspot)


func show_stage(target: Stage, instant := false) -> void:
	if _charter_reader:
		_charter_reader.visible = false
	top_actions.set_journal_open(false)
	seal_dock.cancel_hold(false)
	_active_clue_id = ""
	entry = TaskLink.entry(TASK)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	stage = target
	focus_mode = FocusMode.ROAM
	roam.exit_focus()
	if stage == Stage.WANG:
		_teleport_player(Vector2(0.0, -4.2), 0.0)
		_set_beat("pledged_wait_chen" if (pledged and not done) else "roam_courtyard")
	else:
		_teleport_player(Vector2(0.0, 12.6), PI)
		if done:
			focus_mode = FocusMode.CAMPHOR_SEAL
			roam.enter_focus("camphor_done", CAMPHOR_DONE_EYE, CAMPHOR_DONE_LOOK, 38.0)
			_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
		else:
			_set_beat("roam_plaza")
	if instant:
		roam.update_camera(1.0)
	else:
		FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()


func _exit_focus_to_roam() -> void:
	if _charter_reader:
		_charter_reader.visible = false
	seal_dock.cancel_hold(false)
	_active_clue_id = ""
	focus_mode = FocusMode.ROAM
	roam.exit_focus()
	stage = Stage.CAMPHOR if player.global_position.z >= 5.0 else Stage.WANG
	var done := bool(entry.get("record", {}).get("done", false))
	if not done:
		_set_beat("roam_plaza" if stage == Stage.CAMPHOR else "roam_courtyard")
	_refresh_ui()


func _floor_height(x: float, z: float) -> float:
	if z <= -2.0:
		if absf(x) <= 5.1 and z <= -12.4 and z >= -17.9:
			return 1.685
		return 1.615
	if z <= 2.2:
		return lerpf(1.615, 0.815, clampf((z + 2.0) / 4.2, 0.0, 1.0))
	if z <= 6.2:
		return 0.815
	if z < 10.0:
		return lerpf(0.815, 0.015, clampf((z - 6.2) / 3.8, 0.0, 1.0))
	return 0.015


func _walkable(x: float, z: float) -> bool:
	if z <= -2.0:
		if z < -17.6 or x < -9.4 or x > 7.35:
			return false
		if z < -12.15 and z > -12.95 and absf(x) > 2.05 and absf(x) < 5.35:
			return false
		if z <= -12.4 and absf(x) > 4.85 and absf(x) < 5.55:
			return false
		if z > -2.45 and absf(x) > 1.65:
			return false
	elif z < 10.0:
		if absf(x) > 1.32:
			return false
	else:
		if z > 23.3 or absf(x) > 10.8:
			return false

	for obs: Vector3 in OBSTACLES:
		if Vector2(x - obs.x, z - obs.y).length_squared() < obs.z * obs.z:
			return false
	if %WangKangyunCamphor.visible:
		if Vector2(x - (-0.38), z - 18.42).length_squared() < 0.52 * 0.52:
			return false
	return true


func _player_moved(feet: Vector3) -> void:
	if focus_mode == FocusMode.ROAM and dialogue.is_open():
		_last_line = ""
		dialogue.hide_dialogue()
	var new_stage := Stage.CAMPHOR if feet.z >= 5.0 else Stage.WANG
	if new_stage == stage:
		return
	stage = new_stage
	if focus_mode == FocusMode.ROAM and not bool(entry.get("record", {}).get("done", false)):
		_set_beat("roam_plaza" if stage == Stage.CAMPHOR else "roam_courtyard")
	_refresh_ui()


func _is_hotspot_available(id: String) -> bool:
	var rec: Dictionary = entry.get("record", {})
	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	match id:
		"wang_npc":
			return not pledged and not done
		"wang_desk":
			return wang_phase in [WangPhase.DESK_CHECK, WangPhase.PLEDGED] or pledged
		"camphor_crowd":
			return not done and camphor_phase != CamphorPhase.SEAL_READY
		"camphor_table":
			return pledged or done
	return true


func _click_hotspot(id: String, from_notebook := false) -> void:
	if not _is_hotspot_available(id):
		return
	top_actions.set_journal_open(false)
	_active_clue_id = ""
	if focus_mode != FocusMode.ROAM:
		focus_mode = FocusMode.ROAM
	roam.approach_hotspot(id, from_notebook)
	_refresh_ui()


func _activate_hotspot(id: String) -> void:
	if id.begins_with("clue_"):
		var clue_id := id.trim_prefix("clue_")
		var c: Dictionary = _hotspot_cams[id]
		focus_mode = FocusMode.CLUE
		roam.enter_focus(id, c.eye, c.look, 40.0)
		inspect_clue(clue_id)
		return

	match id:
		"chen_board":
			var c: Dictionary = _hotspot_cams[id]
			focus_mode = FocusMode.CLUE
			_active_clue_id = "chen_board"
			roam.enter_focus(id, c.eye, c.look, 42.0)
			var chen_done := bool(entry.get("done", {}).get("chen_accounts", false))
			var b: Dictionary = copy.clues.chen_board
			_last_speaker = String(b.title)
			_last_line = String(b.detail_done if chen_done else b.detail_wait)
			_last_hint = String(b.insight)
			FieldAudio.play_sfx(%SfxPaper)
			_refresh_ui()
		"wang_npc":
			if wang_phase == WangPhase.R1_OPEN:
				voice.play_line("wang_house_intro")
			_active_clue_id = ""
			if wang_phase == WangPhase.DESK_CHECK:
				_open_wang_desk()
			else:
				focus_mode = FocusMode.WANG_TALK
				roam.enter_focus("wang_npc", WANG_TALK_EYE, WANG_TALK_LOOK, 42.0)
				_refresh_wang_beat_and_poses(false)
				_refresh_ui()
		"wang_desk":
			_open_wang_desk()
		"camphor_crowd":
			_active_clue_id = ""
			entry = TaskLink.entry(TASK)
			var pledged := bool(entry.get("record", {}).get("pledged", false))
			var can_seal: bool = "seal" in entry.get("available", [])
			focus_mode = FocusMode.CAMPHOR_TALK
			roam.enter_focus("camphor_crowd", CAMPHOR_TALK_EYE, CAMPHOR_TALK_LOOK, 44.0)
			if not pledged:
				camphor_phase = CamphorPhase.LOCKED
				_set_beat("camphor_need_pledge")
				_apply_camphor_poses(&"idle_guarded", &"watch_curious", &"check_charter")
			elif not can_seal:
				camphor_phase = CamphorPhase.LOCKED
				_set_beat("camphor_wait_chen")
				_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter")
			else:
				camphor_phase = CamphorPhase.CROWD_INQUIRY
				voice.play_line("wang_camphor_intro")
				_set_beat("camphor_crowd_inquiry")
				_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter")
			_refresh_ui()
		"camphor_table":
			_open_camphor_table()


func _open_wang_desk() -> void:
	_active_clue_id = ""
	focus_mode = FocusMode.WANG_DESK
	roam.enter_focus("wang_desk", WANG_DESK_EYE, WANG_DESK_LOOK, 40.0)
	if bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("pledged_ready" if "seal" in entry.get("available", []) else "pledged_wait_chen")
	else:
		_refresh_wang_beat_and_poses(false)
	FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()


func _open_camphor_table() -> void:
	_active_clue_id = ""
	entry = TaskLink.entry(TASK)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	var can_seal: bool = "seal" in entry.get("available", [])
	if done:
		camphor_phase = CamphorPhase.DONE
		focus_mode = FocusMode.CAMPHOR_SEAL
		roam.enter_focus("camphor_done", CAMPHOR_DONE_EYE, CAMPHOR_DONE_LOOK, 38.0)
		_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
	elif can_seal and camphor_phase == CamphorPhase.CROWD_INQUIRY:
		_activate_hotspot("camphor_crowd")
		return
	else:
		focus_mode = FocusMode.CAMPHOR_SEAL
		roam.enter_focus("camphor_seal", CAMPHOR_SEAL_EYE, CAMPHOR_SEAL_LOOK, 38.0)
		if not pledged:
			_set_beat("camphor_need_pledge")
		elif not can_seal:
			_set_beat("camphor_wait_chen")
		else:
			_set_beat("camphor_ready")
	FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()


func _apply_camphor_poses(wang_p: StringName, villager_p: StringName, witness_p: StringName, instant := false) -> void:
	if wang_camphor_rig:
		wang_camphor_rig.set_pose(wang_p, instant)
	if villager_rig:
		villager_rig.set_pose(villager_p, instant)
	if witness_rig:
		witness_rig.set_pose(witness_p, instant)


func _refresh_wang_beat_and_poses(instant := false) -> void:
	match wang_phase:
		WangPhase.R1_OPEN:
			var refused_before := String(entry.get("record", {}).get("stance", "")) == "refused"
			_set_beat("wang_r1_revisit_refused" if refused_before else "wang_r1_open")
			wang_house_rig.set_pose(&"lean_skeptical" if refused_before else &"idle_guarded", instant)
		WangPhase.R2_CONCERN:
			_set_beat("wang_r2_concern")
			wang_house_rig.set_pose(&"think_nod", instant)
		WangPhase.R2_TENSE:
			_set_beat("wang_r2_tense")
			wang_house_rig.set_pose(&"lean_skeptical", instant)
		WangPhase.R3_DECISION:
			_set_beat("wang_r3_decision")
			wang_house_rig.set_pose(&"think_nod" if empathy_score < 2 else &"nod_relieved", instant)
		WangPhase.R3_BRINK:
			_set_beat("wang_r3_brink")
			wang_house_rig.set_pose(&"lean_skeptical", instant)
		WangPhase.REFUSED:
			_set_beat("wang_refused")
			wang_house_rig.set_pose(&"refuse_close", instant)
		WangPhase.DESK_CHECK:
			if checked_income and checked_terms:
				_set_beat("wang_terms_checked")
			elif checked_income:
				_set_beat("wang_income_checked")
			else:
				_set_beat("wang_desk_ready_empathy" if empathy_score >= 2 else "wang_desk_ready_cautious")
			wang_house_rig.set_pose(&"nod_relieved" if empathy_score >= 2 else &"point_ledger", instant)


func inspect_clue(id: String) -> void:
	if not copy.clues.has(id):
		return
	var clue: Dictionary = copy.clues[id]
	var newly_found := not discovered_clues.has(id)
	discovered_clues[id] = true
	if newly_found and id in ["tuition", "water_notice"] and discovered_clues.has("tuition") and discovered_clues.has("water_notice"):
		voice.play_line("wang_clue_soften")
	_active_clue_id = id
	if _clue_rings.has(id):
		_clue_rings[id].visible = false
	_last_speaker = String(clue.title)
	_last_line = String(clue.detail)
	_last_hint = String(clue.insight)
	FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()


func choose_dialogue(choice_id: String) -> void:
	_active_clue_id = ""
	if choice_id == "step_roam":
		_exit_focus_to_roam()
		return
	if choice_id == "check_income":
		inspect_income()
		return
	if choice_id == "check_terms":
		inspect_terms()
		return
	if choice_id == "submit_pledge":
		submit_pledge()
		return
	if choice_id == "go_camphor":
		show_stage(Stage.CAMPHOR)
		return
	if choice_id == "back_wang":
		show_stage(Stage.WANG)
		return
	if choice_id == "finish_return":
		_leave_task()
		return
	if choice_id == "read_charter":
		open_charter_reader()
		return
	if focus_mode == FocusMode.WANG_TALK:
		match choice_id:
			"r1_empathy":
				empathy_score = mini(3, empathy_score + 1)
				patience += 1
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				wang_house_rig.set_pose(&"think_nod")
			"r1_ledger":
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				wang_house_rig.set_pose(&"point_ledger")
			"r1_push":
				patience -= 1
				wang_phase = WangPhase.R2_TENSE
				_set_beat("wang_r2_tense")
				wang_house_rig.set_pose(&"lean_skeptical")
			"r2_tuition", "r2_billhook":
				empathy_score = mini(3, empathy_score + 1)
				patience += 1
				wang_phase = WangPhase.R3_DECISION
				_set_beat("wang_r3_decision")
				wang_house_rig.set_pose(&"nod_relieved")
			"r2_terms":
				wang_phase = WangPhase.R3_DECISION
				_set_beat("wang_r3_decision")
				wang_house_rig.set_pose(&"think_nod")
			"r2_push":
				patience -= 1
				if patience <= -2:
					_trigger_refusal()
					return
				wang_phase = WangPhase.R3_BRINK
				_set_beat("wang_r3_brink")
				wang_house_rig.set_pose(&"lean_skeptical")
			"r3_empathy":
				empathy_score = mini(3, empathy_score + 1)
				wang_phase = WangPhase.DESK_CHECK
				_open_wang_desk()
				return
			"r3_cautious":
				wang_phase = WangPhase.DESK_CHECK
				_open_wang_desk()
				return
			"r3_apologize":
				patience = 0
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				wang_house_rig.set_pose(&"idle_guarded")
			"r3_insist":
				_trigger_refusal()
				return
			"refuse_retry":
				patience = 0
				wang_phase = WangPhase.R1_OPEN
				_exit_focus_to_roam()
				return
			"refuse_leave":
				_leave_task()
				return
	elif focus_mode == FocusMode.CAMPHOR_TALK:
		match choice_id:
			"camphor_invite_wang":
				empathy_score = maxi(empathy_score, 3)
				camphor_phase = CamphorPhase.SEAL_READY
				focus_mode = FocusMode.CAMPHOR_SEAL
				roam.enter_focus("camphor_seal", CAMPHOR_SEAL_EYE, CAMPHOR_SEAL_LOOK, 38.0)
				_set_beat("camphor_wang_speaks")
				_apply_camphor_poses(&"stand_talk", &"applaud_nod", &"check_charter")
			"camphor_worker_read":
				camphor_phase = CamphorPhase.SEAL_READY
				focus_mode = FocusMode.CAMPHOR_SEAL
				roam.enter_focus("camphor_seal", CAMPHOR_SEAL_EYE, CAMPHOR_SEAL_LOOK, 38.0)
				_set_beat("camphor_worker_reads")
				_apply_camphor_poses(&"lean_watch", &"watch_curious", &"check_charter")
	_refresh_ui()


func _trigger_refusal() -> void:
	wang_phase = WangPhase.REFUSED
	FieldAudio.play_sfx(%SfxCancel)
	TaskLink.submit("refuse")
	entry = TaskLink.entry(TASK)
	_set_beat("wang_refused")
	wang_house_rig.set_pose(&"refuse_close")
	_refresh_ui()


func _apply_pledge_texture(signed: bool) -> void:
	if _pledge_mesh:
		_pledge_mesh.material_override = _matte_paper_mat(PLEDGE_SIGNED_TEX if signed else PLEDGE_BLANK_TEX, Color(0.78, 0.76, 0.72))


func _apply_unsealed_layout() -> void:
	if _seal_mark:
		_seal_mark.visible = false
	%CinnabarInkpad.position = INKPAD_UNSEALED
	%CharterSeal.position = SEAL_REST_UNSEALED
	%CharterSeal.rotation_degrees = Vector3(-4.0, 12.0, 3.0)
	%WangJournal.visible = false


func _apply_sealed_layout(instant: bool) -> void:
	if _seal_mark:
		_seal_mark.visible = true
	if _ring_mesh:
		_ring_mesh.visible = false
	%WangJournal.visible = true
	if instant or EntryPreferences.reduced_motion:
		%CinnabarInkpad.position = INKPAD_SEALED
		%CharterSeal.position = SEAL_REST_SEALED
		%CharterSeal.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		%WangJournal.position = JOURNAL_SEALED_POS
		return
	%WangJournal.position = JOURNAL_SEALED_POS + Vector3(1.5, 0.12, 0.0)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(%CinnabarInkpad, "position", INKPAD_SEALED, 0.52)
	tw.tween_property(%CharterSeal, "position", SEAL_REST_SEALED, 0.55)
	tw.tween_property(%CharterSeal, "rotation_degrees", Vector3(0.0, 18.0, 0.0), 0.55)
	tw.tween_property(%WangJournal, "position", JOURNAL_SEALED_POS, 0.62)


func inspect_income() -> void:
	checked_income = true
	_clack_abacus()
	wang_house_rig.set_pose(&"point_ledger")
	if wang_phase == WangPhase.DESK_CHECK and not bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("wang_terms_checked" if checked_terms else "wang_income_checked")
	_refresh_ui()


func inspect_terms() -> void:
	checked_terms = true
	FieldAudio.play_sfx(%SfxPaper)
	_clack_abacus()
	wang_house_rig.set_pose(&"think_nod")
	if wang_phase == WangPhase.DESK_CHECK and not bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("wang_terms_checked" if checked_income else "wang_income_checked")
	_refresh_ui()


func submit_pledge() -> bool:
	entry = TaskLink.entry(TASK)
	if bool(entry.get("record", {}).get("pledged", false)):
		return false
	if wang_phase != WangPhase.DESK_CHECK:
		return false
	if not (checked_income and checked_terms):
		_set_beat("wang_need_checks")
		FieldAudio.play_sfx(%SfxCancel)
		return false
	if not ("pledge" in entry.get("available", [])):
		return false
	var stance_str := "empathetic" if empathy_score >= 2 else "cautious"
	if not TaskLink.submit("pledge", {"empathy": empathy_score, "stance": stance_str}):
		return false
	entry = TaskLink.entry(TASK)
	wang_phase = WangPhase.PLEDGED
	_apply_pledge_texture(true)
	_sync_npc_locations(true, false)
	_animate_brush_sign()
	voice.play_line("wang_pledge_agreed")
	FieldAudio.play_sfx(%SfxBrush)
	_set_beat("pledged_ready" if "seal" in entry.get("available", []) else "pledged_wait_chen")
	_refresh_ui()
	return true


func _animate_brush_sign() -> void:
	if not _ink_brush or EntryPreferences.reduced_motion:
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var lifted := _brush_rest_transform
	lifted.origin += Vector3(-0.08, 0.24, 0.35)
	tw.tween_property(_ink_brush, "transform", lifted, 0.18)
	tw.tween_property(_ink_brush, "transform", _brush_rest_transform, 0.28)


func _clack_abacus() -> void:
	FieldAudio.play_sfx(%SfxAbacus)
	_abacus_phase = (_abacus_phase + 1) % 4
	for i in _abacus_cols.size():
		var col := _abacus_cols[i]
		for bi in [1, 2, 3]:
			var bead := col.get_node_or_null("Bead_%d_%d" % [i, bi]) as Node3D
			if not bead:
				continue
			var shift := 0.055 if ((i + bi + _abacus_phase) % 2 == 0) else 0.0
			var base_z := -0.215 if bi == 1 else (0.055 if bi == 2 else 0.115)
			var dest_z := base_z + (shift if bi == 1 else -shift)
			if EntryPreferences.reduced_motion:
				bead.position.z = dest_z
			else:
				create_tween().tween_property(bead, "position:z", dest_z, 0.14).set_trans(Tween.TRANS_QUAD)


func _on_seal_started() -> void:
	_charge_tick = 0.0
	FieldAudio.play_sfx(%SfxCharge)
	_apply_camphor_poses(&"lean_watch", &"lean_watch", &"check_charter")
	_set_beat("camphor_holding")
	_refresh_ui()


func _on_seal_progress(p: float) -> void:
	_pose_seal_hold(p)
	if _ring_mesh:
		FieldPropKit.update_progress_ring(_ring_mesh, p, 0.205, 0.242)
	_charge_tick += get_process_delta_time()
	if _charge_tick >= 0.38 and p < 0.92:
		_charge_tick = 0.0
		FieldAudio.play_sfx(%SfxCharge)


func _on_seal_cancelled(_count: int) -> void:
	if _ring_mesh:
		FieldPropKit.update_progress_ring(_ring_mesh, 0.0)
	if not bool(entry.get("record", {}).get("done", false)):
		_pose_seal_hold(0.0)
	FieldAudio.play_sfx(%SfxCancel)
	_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter")
	_set_beat("camphor_early_release")
	_refresh_ui()


func _physics_process(delta: float) -> void:
	if focus_mode == FocusMode.CLUE:
		var wake := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		if wake.length_squared() > 0.01:
			_exit_focus_to_roam()
	roam._physics_process(delta)


func _process(delta: float) -> void:
	if not EntryPreferences.reduced_motion:
		_clue_pulse_t += delta
		var pulse := 1.0 + 0.06 * sin(_clue_pulse_t * 3.0)
		for cid: String in _clue_rings:
			var r: MeshInstance3D = _clue_rings[cid]
			if r.visible:
				r.scale = Vector3(pulse, 1.0, pulse)


func _seal_pad_world() -> Vector3:
	if _seal_mark:
		return _seal_mark.global_position
	return %CharterScroll.to_global(Vector3(0.97, 0.024, 0.74))


func _pose_seal_hold(t: float) -> void:
	var pad: Vector3 = %CovenantSet.to_local(_seal_pad_world())
	if t <= 0.001:
		%CharterSeal.position = SEAL_REST_UNSEALED
		%CharterSeal.rotation_degrees = Vector3(-4.0, 12.0, 3.0)
		return
	var reach := smoothstep(0.0, 0.36, t)
	var press := smoothstep(0.36, 1.0, t)
	var lift := sin(reach * PI) * 0.55 + (1.0 - press) * reach * 0.42
	var tremor := Vector3.ZERO
	if not EntryPreferences.reduced_motion and press > 0.15 and press < 0.96:
		var amp := 0.010 * sin(press * PI)
		tremor = Vector3(sin(t * 74.0) * amp, 0.0, cos(t * 68.0) * amp)
	var pos := SEAL_REST_UNSEALED.lerp(Vector3(pad.x, pad.y, pad.z), reach)
	pos.y = lerpf(SEAL_REST_UNSEALED.y, pad.y + 0.006, press) + lift
	%CharterSeal.position = pos + tremor
	%CharterSeal.rotation_degrees = Vector3(-4.0 * (1.0 - reach), lerpf(12.0, 1.5, reach), 3.0 * (1.0 - reach))


func _complete_seal() -> void:
	if _stamp_anim:
		return
	_stamp_anim = true
	if not TaskLink.submit("seal", {"empathy": empathy_score}):
		_stamp_anim = false
		seal_dock.cancel_hold(true)
		return
	entry = TaskLink.entry(TASK)
	camphor_phase = CamphorPhase.DONE
	_revisit = false
	voice.play_line("wang_seal_complete")
	FieldAudio.play_sfx(%SfxStamp)
	if _seal_mark:
		_seal_mark.visible = true
	if _ring_mesh:
		FieldPropKit.update_progress_ring(_ring_mesh, 0.0)
	_apply_sealed_layout(false)
	roam.enter_focus("camphor_done", CAMPHOR_DONE_EYE, CAMPHOR_DONE_LOOK, 38.0)
	_apply_camphor_poses(&"celebrate_bow", &"applaud_nod", &"check_charter")
	_set_beat("sealed_done_empathy" if empathy_score >= 2 else "sealed_done_cautious")
	_stamp_anim = false
	_refresh_ui()


func _build_dialogue_choices(pledged: bool, done: bool, avail: Array) -> Array:
	var options: Array = []
	if focus_mode == FocusMode.CLUE:
		options.append({"id": "step_roam", "label": "继续漫步"})
		return options
	if focus_mode == FocusMode.WANG_TALK:
		match wang_phase:
			WangPhase.R1_OPEN:
				if discovered_clues.has("water_notice") or discovered_clues.has("herbicide"):
					options.append({"id": "r1_empathy", "accent": true, "label": "水缸边压着告示，药桶上写着「少打半遍」——您早就心疼这口水"})
				options.append({"id": "r1_ledger", "label": "咱们先摊开近三年收支账，把细账一笔笔核清再谈"})
				options.append({"id": "r1_push", "label": "水库都Ⅳ类了，梅雨前再不停药又要浑一夏，您得先带个头"})
				options.append({"id": "step_roam", "label": String(copy.buttons.roam_first)})
			WangPhase.R2_CONCERN, WangPhase.R2_TENSE:
				if discovered_clues.has("tuition"):
					options.append({"id": "r2_tuition", "accent": true, "label": "东窗柜上压着孙女的学费单——保底按年到账，开春那一千六绝不断档"})
				if discovered_clues.has("billhook"):
					options.append({"id": "r2_billhook", "accent": true, "label": "看您西廊那把缠布砍刀就懂——只托经营权，林权证永远留在王家"})
				options.append({"id": "r2_terms", "label": "契纸写明只托经营权，按年付不低于原收益的生态补偿"})
				options.append({"id": "r2_push", "label": "慈善信托立项卡着月底，头一户不破冰，今年这笔护水款就得退回城里"})
				options.append({"id": "step_roam", "label": String(copy.buttons.roam_first)})
			WangPhase.R3_DECISION:
				if discovered_clues.has("herbicide") or discovered_clues.has("water_notice"):
					options.append({"id": "r3_empathy", "accent": true, "label": "劈草工钱由村里另行排工，立契也搬到老樟树下当着全村人公开盖印"})
				options.append({"id": "r3_cautious", "label": "先到八仙桌核清账本与条款，把试点意向单落下来"})
			WangPhase.R3_BRINK:
				options.append({"id": "r3_apologize", "accent": true, "label": "对不住，是我太急着赶进度了。咱们坐下来，把难处和账本再细看一遍"})
				options.append({"id": "r3_insist", "label": "眼看就要过季，再拖下去谁都难办，今天先把意向单签了吧"})
			WangPhase.REFUSED:
				options.append({"id": "refuse_retry", "accent": true, "label": String(copy.buttons.retry_after_refusal)})
				options.append({"id": "refuse_leave", "label": String(copy.buttons.leave_after_refusal)})
	elif focus_mode == FocusMode.WANG_DESK:
		options.append({
			"id": "check_income",
			"label": String(copy.buttons.check_income_done if checked_income else copy.buttons.check_income),
			"disabled": pledged,
		})
		options.append({
			"id": "check_terms",
			"label": String(copy.buttons.check_terms_done if checked_terms else copy.buttons.check_terms),
			"disabled": pledged,
		})
		if not pledged:
			options.append({
				"id": "submit_pledge",
				"label": String(copy.buttons.pledge),
				"disabled": not (checked_income and checked_terms and "pledge" in avail),
				"accent": true,
			})
		else:
			options.append({
				"id": "go_camphor",
				"label": String(copy.buttons.go_camphor),
				"accent": true,
			})
		options.append({"id": "step_roam", "label": String(copy.buttons.step_back_roam)})
	elif focus_mode == FocusMode.CAMPHOR_TALK and camphor_phase == CamphorPhase.CROWD_INQUIRY:
		if empathy_score >= 2:
			options.append({"id": "camphor_invite_wang", "accent": true, "label": "请王老哥亲自站出来，跟乡亲们说说为何肯签这第一印"})
		options.append({"id": "camphor_worker_read", "label": "由我当众宣读经营权委托与保底条款，随后石桌落印"})
		options.append({"id": "step_roam", "label": String(copy.buttons.step_back_roam)})
	elif focus_mode == FocusMode.CAMPHOR_TALK and camphor_phase == CamphorPhase.LOCKED:
		options.append({"id": "step_roam", "label": String(copy.buttons.step_back_roam)})
	elif focus_mode == FocusMode.CAMPHOR_SEAL:
		options.append({"id": "read_charter", "label": String(copy.buttons.read_charter)})
		if done:
			var back_label := String(copy.back_default) if String(entry.get("back", "")).is_empty() else String(entry.back)
			options.append({"id": "back_wang", "label": String(copy.buttons.back_wang)})
			options.append({"id": "step_roam", "label": String(copy.buttons.step_back_roam)})
			options.append({"id": "finish_return", "label": back_label, "accent": true})
		else:
			options.append({"id": "step_roam", "label": String(copy.buttons.step_back_roam)})
	return options


# Keep published named controls connected to the actual shared UI, including its recreated choices.
func _name_control(control: Control, published_name: StringName) -> void:
	if control == null:
		return
	var previous := get_node_or_null(NodePath("%" + String(published_name)))
	if previous == control:
		return
	if previous != null and previous.is_queued_for_deletion():
		previous.get_parent().remove_child(previous)
	control.name = published_name
	control.owner = self
	control.unique_name_in_owner = true


func _refresh_ui() -> void:
	if score != null and stage != _score_stage:
		_score_stage = stage
		if score.playing:
			var music := score.get_stream_playback() as AudioStreamPlaybackInteractive
			if music:
				music.switch_to_clip(stage)
	entry = TaskLink.entry(TASK)
	var prog: Dictionary = entry.get("progress", {})
	var rec: Dictionary = entry.get("record", {})
	var avail: Array = entry.get("available", [])
	var done_map: Dictionary = entry.get("done", {})

	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	var tokens := int(prog.get("tokens", 0))

	var notebook_open: bool = top_actions.is_journal_open()
	top_actions.set_journal_labels("手记", "收起", String(copy.notebook), String(copy.close_notebook))
	var eyebrow := String(copy.chapter if stage == Stage.WANG else copy.chapter_camphor)
	visit.set_location(eyebrow, copy.stages.wang if stage == Stage.WANG else copy.stages.camphor)
	visit.visible = true
	visit.set_active(focus_mode == FocusMode.ROAM and not notebook_open)
	roam.set_input_enabled(not notebook_open)

	for key: String in ["clue_herbicide", "clue_billhook", "clue_water_notice", "clue_tuition", "wang_npc", "wang_desk", "chen_board", "camphor_crowd", "camphor_table"]:
		roam.set_hotspot_enabled(key, _is_hotspot_available(key))

	var extra_tag := "已立委托契" if done else ("已留试点意向" if pledged else "")
	meter_strip.set_standard_readings(prog, extra_tag, {"tokens_fmt": String(copy.meters.tokens_with_balance) % tokens})
	for label in meter_strip.row.get_children():
		if label is Label and label.text.begins_with("筹码 "):
			_name_control(label, &"FundLabel")
			break
	_name_control(dialogue.subtitle_label, &"CluePopupDetail" if focus_mode == FocusMode.CLUE else &"Dialogue")

	var emp_text := "推心置腹（签约烟火 +6）" if empathy_score >= 2 else ("渐生信任（%d/2）" % empathy_score if empathy_score == 1 else ("话不投机" if wang_phase == WangPhase.REFUSED else "初访戒备"))
	journal_drawer.set_header("院落实情 %d/4" % discovered_clues.size(), emp_text)
	var steps: Array = []
	for id: String in CLUE_IDS:
		var found := discovered_clues.has(id)
		steps.append({"done": found, "text": String(copy.clues[id].label)})
		if _clue_rings.has(id):
			_clue_rings[id].visible = (not found and not done)
	steps.append({"done": pledged, "text": "在八仙桌核清竹林账册并留记意向"})
	steps.append({"done": done, "text": "在村口老樟树下长按落印签委托契"})
	journal_drawer.set_steps(steps)
	if done:
		journal_drawer.set_footer_note(String(copy.journal_banner))
	elif pledged and "seal" not in avail:
		journal_drawer.set_footer_note("王家意向已留存，待老陈核平保底与除草工钱即可在老樟树下盖印。")
	else:
		journal_drawer.set_footer_note("先查院落四处实情再谈，或直接点击下方快捷入口直达。")
	var shortcuts: Array = []
	for id: String in CLUE_IDS:
		var found := discovered_clues.has(id)
		shortcuts.append({"id": "clue_" + id, "label": ("%s %s" % ["✓" if found else "○", String(copy.clues[id].label)])})
	shortcuts.append({"id": "stage_wang", "label": String(copy.stages.wang)})
	shortcuts.append({"id": "stage_camphor", "label": String(copy.stages.camphor)})
	journal_drawer.set_shortcuts(shortcuts, 2)
	_name_control(journal_drawer.shortcut_button("stage_wang"), &"TabWang")

	_sync_npc_locations(pledged, done)

	var reader_open := is_charter_reader_open()
	var show_seal_dock := (focus_mode == FocusMode.CAMPHOR_SEAL and not done and not reader_open)
	seal_dock.visible = show_seal_dock
	seal_dock.hold_button.visible = show_seal_dock
	if show_seal_dock:
		var can_seal: bool = "seal" in avail and camphor_phase == CamphorPhase.SEAL_READY
		var idle_txt := String(copy.buttons.seal_hold) if can_seal else (String(copy.buttons.seal_need_pledge) if not pledged else String(copy.buttons.seal_waiting))
		seal_dock.configure(can_seal, idle_txt, String(copy.buttons.seal_holding))

	var hint_out := _last_hint
	if done and focus_mode == FocusMode.CAMPHOR_SEAL:
		var opt_note: String = copy.reservoir_done_note if bool(done_map.get("reservoir_sample", false)) else copy.reservoir_optional_note
		var bonus_note: String = ("\n" + String(copy.empathy_bonus_note)) if int(rec.get("empathy", 0)) >= 2 else ""
		hint_out = (copy.charter_material_note % tokens) + bonus_note + "\n" + opt_note

	if focus_mode == FocusMode.ROAM:
		var refused_entry := (String(rec.get("stance", "")) == "refused" and not pledged and not done and not _last_line.is_empty() and "上回" in _last_line)
		if refused_entry and not notebook_open:
			dialogue.show_beat(_last_speaker, _last_line, [], {
				"hint": String(copy.roam_help),
				"show_continue": false,
				"instant": true,
				"capture_confirm_keys": false,
			})
		else:
			dialogue.hide_dialogue()
		return

	if reader_open:
		dialogue.hide_dialogue()
		return

	var choices := _build_dialogue_choices(pledged, done, avail)
	var hold_keys_owned := (focus_mode == FocusMode.CAMPHOR_SEAL)
	dialogue.show_beat(_last_speaker, _last_line, choices, {
		"hint": hint_out,
		"capture_confirm_keys": not hold_keys_owned,
	})
	if focus_mode == FocusMode.CLUE:
		_name_control(dialogue.choice_item("step_roam"), &"CluePopupClose")
	if done:
		_name_control(dialogue.choice_item("finish_return"), &"FinishReturn")


func _set_beat(key: String) -> void:
	var beat: Dictionary = copy.beats.get(key, {})
	if beat.is_empty():
		return
	_last_speaker = String(beat.get("speaker", ""))
	var line := String(beat.get("line", ""))
	if "%d" in line:
		line = line % int(entry.get("progress", {}).get("tokens", 0))
	_last_line = line
	_last_hint = String(beat.get("hint", ""))


func _handle_escape() -> bool:
	if is_charter_reader_open():
		close_charter_reader()
		return true
	if focus_mode != FocusMode.ROAM:
		_exit_focus_to_roam()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if is_charter_reader_open():
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
					set_charter_zoom(_charter_zoom + 0.15)
					get_viewport().set_input_as_handled()
				KEY_MINUS, KEY_KP_SUBTRACT:
					set_charter_zoom(_charter_zoom - 0.15)
					get_viewport().set_input_as_handled()
				KEY_0, KEY_KP_0:
					set_charter_zoom(1.0)
					get_viewport().set_input_as_handled()
		return
	if focus_mode == FocusMode.ROAM:
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_focused_press(event.position, &"mouse")
			else:
				seal_dock.end_hold(&"mouse")
	elif event is InputEventScreenTouch:
		if event.pressed and _touch_id == -1:
			_touch_id = event.index
			_handle_focused_press(event.position, &"touch")
		elif not event.pressed and _touch_id == event.index:
			_touch_id = -1
			seal_dock.end_hold(&"touch")


func _handle_focused_press(point: Vector2, source: StringName) -> void:
	var hit := _hit_3d_tabletop(point)
	if focus_mode == FocusMode.WANG_DESK:
		match hit:
			&"income":
				inspect_income()
			&"terms":
				inspect_terms()
			&"abacus":
				_clack_abacus()
			&"pledge":
				if bool(entry.get("record", {}).get("pledged", false)):
					show_stage(Stage.CAMPHOR)
				else:
					submit_pledge()
	elif focus_mode == FocusMode.CAMPHOR_SEAL:
		if hit == &"seal" and camphor_phase == CamphorPhase.SEAL_READY:
			seal_dock.start_hold(source)
		elif hit == &"charter":
			open_charter_reader()


func _project_quad(node: Node3D, half_w: float, half_d: float, offset: Vector3) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for c in [
		Vector3(-half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, half_d),
		Vector3(-half_w, 0.0, half_d),
	]:
		poly.append(%Camera3D.unproject_position(node.to_global(offset + c)))
	return poly


func _hit_3d_tabletop(point: Vector2) -> StringName:
	if focus_mode == FocusMode.WANG_DESK:
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(-0.63, 0.14, 0.0))):
			return &"income"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(0.63, 0.14, 0.0))):
			return &"terms"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%PledgeSlip, 0.60, 0.80, Vector3(0.0, 0.02, 0.0))):
			return &"pledge"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%WoodenAbacus, 0.64, 0.38, Vector3(0.0, 0.06, 0.0))):
			return &"abacus"
	elif focus_mode == FocusMode.CAMPHOR_SEAL:
		if Geometry2D.is_point_in_polygon(point, _project_quad(%CharterSeal, 0.38, 0.38, Vector3(0.0, 0.25, 0.0))):
			return &"seal"
		if _seal_mark and Geometry2D.is_point_in_polygon(point, _project_quad(_seal_mark, 0.38, 0.38, Vector3.ZERO)):
			return &"seal"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%CharterScroll, 1.55, 1.05, Vector3(0.0, 0.03, 0.0))):
			return &"charter"
	return &""


func _build_charter_reader() -> void:
	_charter_reader = Control.new()
	_charter_reader.name = "CharterReaderOverlay"
	_charter_reader.visible = false
	_charter_reader.mouse_filter = Control.MOUSE_FILTER_STOP
	_charter_reader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	%Overlay.add_child(_charter_reader)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.06, 0.05, 0.68)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			get_viewport().set_input_as_handled()
			close_charter_reader())
	_charter_reader.add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charter_reader.add_child(center)

	_charter_panel = PanelContainer.new()
	_charter_panel.name = "CharterSheetPanel"
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f4ecd8")
	paper.border_color = Color("7b5a3c")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(6)
	paper.shadow_color = Color(0.06, 0.05, 0.03, 0.48)
	paper.shadow_size = 20
	paper.shadow_offset = Vector2(0, 8)
	paper.content_margin_left = 26
	paper.content_margin_right = 26
	paper.content_margin_top = 20
	paper.content_margin_bottom = 20
	_charter_panel.add_theme_stylebox_override("panel", paper)
	center.add_child(_charter_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 12)
	_charter_panel.add_child(root_box)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_box.add_child(top_bar)

	var eyebrow := Label.new()
	eyebrow.text = "浙江余杭 · 黄湖镇青山村　｜　善水竹契 · 第〇〇一号"
	eyebrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eyebrow.add_theme_color_override("font_color", Color("6f4a2d"))
	eyebrow.add_theme_font_size_override("font_size", 13)
	top_bar.add_child(eyebrow)

	var zoom_out := _reader_tool_button("ZoomOut", "缩小 -")
	zoom_out.pressed.connect(func() -> void: set_charter_zoom(_charter_zoom - 0.15))
	top_bar.add_child(zoom_out)

	_charter_zoom_label = Label.new()
	_charter_zoom_label.name = "ZoomReadout"
	_charter_zoom_label.text = "100%"
	_charter_zoom_label.custom_minimum_size = Vector2(52, 0)
	_charter_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_charter_zoom_label.add_theme_color_override("font_color", Color("332b21"))
	_charter_zoom_label.add_theme_font_size_override("font_size", 14)
	top_bar.add_child(_charter_zoom_label)

	var zoom_in := _reader_tool_button("ZoomIn", "放大 +")
	zoom_in.pressed.connect(func() -> void: set_charter_zoom(_charter_zoom + 0.15))
	top_bar.add_child(zoom_in)

	var zoom_reset := _reader_tool_button("ZoomReset", "重置")
	zoom_reset.pressed.connect(func() -> void: set_charter_zoom(1.0))
	top_bar.add_child(zoom_reset)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1.5)
	divider.color = Color("8c6848a0")
	root_box.add_child(divider)

	var scroll := ScrollContainer.new()
	scroll.name = "ClauseScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(scroll)

	var doc_box := VBoxContainer.new()
	doc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doc_box.add_theme_constant_override("separation", 10)
	scroll.add_child(doc_box)

	_add_charter_label(doc_box, "龙坞水源地竹林经营权委托契", 24, Color("201b14"), HORIZONTAL_ALIGNMENT_CENTER)
	_add_charter_label(doc_box, "委托方：青山村王家（王康云户）　　受托方：青山村善水基金", 15, Color("47392a"), HORIZONTAL_ALIGNMENT_CENTER)

	var clauses := [
		["一、竹林经营权委托", "委托方王家自愿将龙坞水库上游承包毛竹林之林地承包经营权，在约定期限内委托受托方善水基金统一开展护水管理，全面停用除草剂与化肥。林权证与承包权仍归王家留存，不买卖、不转出林权。"],
		["二、生态保底补偿约定", "受托方每年依约向委托方支付生态保底补偿，补偿标准不低于王家原先自营竹林之年均净收益（核定三年年均 3,120 元），保住开春家用与孙女寄宿学费不断档。"],
		["三、人工除草工钱单列结算", "停用除草剂后之林地人工劈草与生态抚育，由善水基金与村里统筹排工，人工除草工钱单独列账结算，不从保底补偿中扣减，亦不转嫁委托户自担。"],
		["四、生态底线与查账凭据", "本契须由老樟树下村民代表与公益信托方见证并加盖「生态底线印」生效。委托契一式留存，与老陈核算单、龙坞北溪水样一并作为旧礼堂善水基金立账凭据；落印当日资金余额不变。"],
	]
	for item: Array in clauses:
		_add_charter_label(doc_box, String(item[0]), 17, Color("8a3021"), HORIZONTAL_ALIGNMENT_LEFT)
		_add_charter_label(doc_box, String(item[1]), 16, Color("242019"), HORIZONTAL_ALIGNMENT_LEFT)

	var rule2 := ColorRect.new()
	rule2.custom_minimum_size = Vector2(0, 1)
	rule2.color = Color("8c684870")
	doc_box.add_child(rule2)

	_add_charter_label(doc_box, "带头签约户主：王康云（王家）　　驻村工作方：青山驻村团队\n见证：村民代表 · 公益信托方　｜　2015 年春 · 村口老樟树下", 14, Color("4c3f30"), HORIZONTAL_ALIGNMENT_LEFT)
	_charter_seal_status = _add_charter_label(doc_box, "【 盖印处 · 待落生态底线印 】", 15, Color("9a2c1e"), HORIZONTAL_ALIGNMENT_RIGHT)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	root_box.add_child(footer)

	_charter_close_btn = Button.new()
	_charter_close_btn.name = "CloseCharterReader"
	_charter_close_btn.text = "合上契书，回到石桌盖印"
	_charter_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_charter_close_btn.theme_type_variation = &"MapAction"
	_charter_close_btn.add_theme_font_size_override("font_size", 15)
	_charter_close_btn.pressed.connect(close_charter_reader)
	footer.add_child(_charter_close_btn)

	if get_viewport() != null and not get_viewport().size_changed.is_connected(_fit_charter_reader):
		get_viewport().size_changed.connect(_fit_charter_reader)
	_fit_charter_reader()


func _reader_tool_button(btn_name: String, text: String) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color("2b241c"))
	btn.add_theme_color_override("font_hover_color", Color("8f2e1e"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("e8ddc0")
	sb.border_color = Color("8c7456")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color("dfd1ad")
	hov.border_color = Color("9c442f")
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn


func _add_charter_label(parent: Control, text: String, base_px: int, color: Color, align: HorizontalAlignment) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.custom_minimum_size.x = 10.0
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", base_px)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	_charter_text_nodes.append({"node": lbl, "base": base_px})
	return lbl


func _fit_charter_reader() -> void:
	if _charter_panel == null or get_viewport() == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var w := clampf(vp.x - 48.0, 320.0, minf(760.0, vp.x * 0.88))
	var h := clampf(vp.y - 48.0, 320.0, minf(680.0, vp.y * 0.86))
	_charter_panel.custom_minimum_size = Vector2(w, h)


func is_charter_reader_open() -> bool:
	return _charter_reader != null and _charter_reader.visible


func charter_zoom() -> float:
	return _charter_zoom


func set_charter_zoom(scale_val: float) -> void:
	_charter_zoom = clampf(snappedf(scale_val, 0.05), 1.0, 1.7)
	if _charter_zoom_label:
		_charter_zoom_label.text = "%d%%" % roundi(_charter_zoom * 100.0)
	for item: Dictionary in _charter_text_nodes:
		var lbl: Label = item.node
		lbl.add_theme_font_size_override("font_size", roundi(float(item.base) * _charter_zoom))


func open_charter_reader() -> void:
	if _charter_reader == null:
		return
	seal_dock.cancel_hold(false)
	var done := bool(entry.get("record", {}).get("done", false))
	if _charter_seal_status:
		_charter_seal_status.text = "【 生态底线印 · 已落印生效 】" if done else "【 盖印处 · 待落生态底线印 】"
	if _charter_close_btn:
		_charter_close_btn.text = "合上契书，回到石桌" if done else "合上契书，回到石桌盖印"
	_fit_charter_reader()
	set_charter_zoom(_charter_zoom)
	_charter_reader.visible = true
	FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()
	if _charter_close_btn:
		_charter_close_btn.grab_focus()


func close_charter_reader() -> void:
	if not is_charter_reader_open():
		return
	_charter_reader.visible = false
	FieldAudio.play_sfx(%SfxPaper)
	_refresh_ui()


## Helper for automated tests to click world pins, clue shortcuts, choices, and 3D tabletop props.
func screen_point(target: String) -> Vector2:
	var dlg_choice := dialogue.choice_item(target) if dialogue else null
	if dlg_choice != null and dlg_choice.is_visible_in_tree():
		return dlg_choice.get_global_rect().get_center()
	var pin_pt := roam.screen_point(target)
	if pin_pt != Vector2(-1.0, -1.0):
		return pin_pt
	if target.begins_with("clue_") or target in ["stage_wang", "stage_camphor"]:
		var btn := journal_drawer.shortcut_button(target) if journal_drawer else null
		if btn != null and btn.is_visible_in_tree():
			return btn.get_global_rect().get_center()
	match target:
		"income":
			return %Camera3D.unproject_position(%BambooLedger.to_global(Vector3(-0.63, 0.14, 0.0)))
		"terms":
			return %Camera3D.unproject_position(%BambooLedger.to_global(Vector3(0.63, 0.14, 0.0)))
		"pledge":
			return %Camera3D.unproject_position(%PledgeSlip.to_global(Vector3(0.0, 0.02, 0.0)))
		"abacus":
			return %Camera3D.unproject_position(%WoodenAbacus.to_global(Vector3(0.0, 0.06, 0.0)))
		"seal":
			return %Camera3D.unproject_position(%CharterSeal.to_global(Vector3(0.0, 0.25, 0.0)))
		"stamp_pad":
			return %Camera3D.unproject_position(_seal_pad_world())
		"charter":
			return %Camera3D.unproject_position(%CharterScroll.to_global(Vector3(-0.35, 0.03, 0.0)))
	return Vector2(-1, -1)


func _leave_task() -> void:
	seal_dock.cancel_hold(false)
	TaskLink.remember("visitor")
	TaskLink.leave()
