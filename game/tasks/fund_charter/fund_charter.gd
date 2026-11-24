extends Node3D
## Task 3 (fund_charter): Walkable 3D Qingshan mini-world level.
## One contiguous 3D environment:
##   - North Upper Terrace: Bamboo grove, tool shed, Wang family courtyard & open 3-bay 堂屋
##   - Middle Village Trail: Stone steps, mountain creek & stone-slab bridge
##   - South Lower Plaza: Village notice board, 10m Old Camphor Tree & covenant stone table
## Supports 3rd-person walking (WASD / arrows / click-to-walk / mobile drag), camera orbit & zoom,
## 4 scattered 3D world clues, articulated 3D NPCs, branching empathy/refusal dialogue,
## and close-up tactile 3D ledger/abacus/pledge & long-press seal interactions.

enum Stage { WANG, CAMPHOR }
enum FocusMode { ROAM, CLUE, WANG_TALK, WANG_DESK, CAMPHOR_TALK, CAMPHOR_SEAL }
enum WangPhase { R1_OPEN, R2_CONCERN, R2_TENSE, R3_DECISION, R3_BRINK, REFUSED, DESK_CHECK, PLEDGED }
enum CamphorPhase { LOCKED, CROWD_INQUIRY, SEAL_READY, DONE }

const CharacterRig = preload("res://tasks/fund_charter/character_rig.gd")
const TASK := "fund_charter"
const CONTENT_PATH := "res://tasks/fund_charter/content.json"

# Authentic Qingshan PBR world textures
const TEX_PLASTER := preload("res://assets/textures/qingshan/plaster.webp")
const NRM_PLASTER := preload("res://assets/textures/qingshan/normal-plaster.webp")
const TEX_ROOF := preload("res://assets/textures/qingshan/roof.webp")
const NRM_ROOF := preload("res://assets/textures/qingshan/normal-roof.webp")
const TEX_BRICK := preload("res://assets/textures/qingshan/brick.webp")
const NRM_BRICK := preload("res://assets/textures/qingshan/normal-brick.webp")
const TEX_STONE := preload("res://assets/textures/qingshan/stoneBlock.webp")
const NRM_STONE := preload("res://assets/textures/qingshan/normal-stoneBlock.webp")
const TEX_PAVING := preload("res://assets/textures/qingshan/paving.webp")
const TEX_TIMBER := preload("res://assets/textures/qingshan/timber.webp")
const NRM_TIMBER := preload("res://assets/textures/qingshan/normal-timber.webp")
const TEX_FOOTPATH := preload("res://assets/textures/qingshan/footpath.webp")
const NRM_FOOTPATH := preload("res://assets/textures/qingshan/normal-footpath.webp")
const TEX_FOREST := preload("res://assets/textures/qingshan/forestFloor.webp")
const TEX_EARTH := preload("res://assets/textures/qingshan/earth.webp")
const TEX_BARK := preload("res://assets/textures/qingshan/bark.webp")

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

# Close-up camera poses in world space (1 unit = 1 meter)
const WANG_TALK_EYE := Vector3(0.76, 3.16, -14.23)
const WANG_TALK_LOOK := Vector3(-0.18, 3.09, -16.12)
const WANG_DESK_EYE := Vector3(0.02, 3.44, -14.68)
const WANG_DESK_LOOK := Vector3(0.02, 2.46, -15.24)
const CAMPHOR_TALK_EYE := Vector3(-2.1, 1.77, 14.0)
const CAMPHOR_TALK_LOOK := Vector3(-0.02, 1.22, 18.18)
const CAMPHOR_SEAL_EYE := Vector3(-0.04, 1.92, 16.48)
const CAMPHOR_SEAL_LOOK := Vector3(-0.04, 0.78, 17.24)
const CAMPHOR_DONE_EYE := Vector3(-0.08, 1.96, 16.32)
const CAMPHOR_DONE_LOOK := Vector3(-0.08, 0.78, 17.26)

# Obstacles in (x, z, radius) for smooth sliding collision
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
var hold_progress := 0.0
var holding := false
var early_release_count := 0

# 3rd-person player & camera state
var player_pos := Vector3(0.0, 1.615, -3.2)
var player_yaw := 0.0
var cam_yaw := 0.0
var cam_pitch := 0.18
var cam_distance := 5.5
const WALK_SPEED := 1.55
const JOG_SPEED := 2.95
const WALK_ACCELERATION := 7.0
const WALK_BRAKING := 10.0
var _velocity := Vector2.ZERO
var _auto_walk_active := false
var _walk_path := PackedVector2Array()
var _pending_hotspot := ""
var _nearest_hotspot := ""
var _orbit_dragging := false
var _pointer_down_pos := Vector2.ZERO
var _pointer_pressed := false
var player_rig: CharacterRig
var _walk_ring: MeshInstance3D

# NPC procedural joint rigs
var wang_house_rig: CharacterRig
var wang_camphor_rig: CharacterRig
var villager_rig: CharacterRig
var witness_rig: CharacterRig

# World hotspots registry
var _hotspots: Dictionary = {}
var _pin_buttons: Dictionary = {}
var _clue_rings: Dictionary = {}
var _clue_chips: Dictionary = {}
var _choice_buttons: Dictionary = {}

var _hold_source := &""
var _touch_id := -1
var _touch_stick_id := -1
var _touch_stick_origin := Vector2.ZERO
var _touch_stick_axis := Vector2.ZERO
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


var _focus_eye := WANG_TALK_EYE
var _focus_look := WANG_TALK_LOOK
var _focus_fov := 42.0
var _charge_tick := 0.0
var _revisit := false


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	_revisit = bool(entry.get("record", {}).get("done", false))
	empathy_score = int(entry.get("record", {}).get("empathy", 0))
	_setup_world_materials()
	_setup_characters()
	_setup_props()
	_setup_hotspots()
	_connect_ui()
	_restore_from_entry()
	_update_camera(1.0)
	_update_world_pins()
	if DisplayServer.get_name() != "headless":
		%Ambience.play()


func _pbr_mat(albedo: Texture2D, normal: Texture2D = null, tint := Color.WHITE, rough := 0.90, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = albedo
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = uv_scale
	if normal:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = 0.75
	return m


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
		"MatForestFloor": _pbr_mat(TEX_FOREST, null, Color(0.63, 0.68, 0.55), 0.96),
		"MatEarth": _pbr_mat(TEX_EARTH, null, Color(0.92, 0.88, 0.80), 0.95),
		"MatPaving": _pbr_mat(TEX_PAVING, null, Color(0.92, 0.90, 0.86), 0.88),
		"MatStoneBlock": _pbr_mat(TEX_STONE, NRM_STONE, Color(0.88, 0.87, 0.83), 0.90),
		"MatFootpath": _pbr_mat(TEX_FOOTPATH, NRM_FOOTPATH, Color(0.94, 0.90, 0.84), 0.92),
		"MatPlaster": _pbr_mat(TEX_PLASTER, NRM_PLASTER, Color(0.84, 0.83, 0.75), 0.92),
		"MatBrick": _pbr_mat(TEX_BRICK, NRM_BRICK, Color(0.71, 0.67, 0.60), 0.90),
		"MatTimber": _pbr_mat(TEX_TIMBER, NRM_TIMBER, Color(0.48, 0.46, 0.40), 0.80),
		"MatRoof": _pbr_mat(TEX_ROOF, NRM_ROOF, Color(0.76, 0.78, 0.80), 0.84),
		"MatBark": _pbr_mat(TEX_BARK, null, Color(0.82, 0.78, 0.72), 0.94),
	}
	for mesh_node: MeshInstance3D in %MiniWorld.find_children("*", "MeshInstance3D", true, false):
		if not mesh_node.mesh:
			continue
		for s_idx in mesh_node.mesh.get_surface_count():
			var orig_mat := mesh_node.mesh.surface_get_material(s_idx)
			if orig_mat and mat_map.has(orig_mat.resource_name):
				mesh_node.set_surface_override_material(s_idx, mat_map[orig_mat.resource_name])


func _setup_characters() -> void:
	player_rig = CharacterRig.new(%PlayerWalker, 0.0)
	player_rig.set_pose(&"idle_walker", true)
	wang_house_rig = CharacterRig.new(%WangKangyun, 0.0)
	wang_camphor_rig = CharacterRig.new(%WangKangyunCamphor, 0.5)
	villager_rig = CharacterRig.new(%VillagerRep, 0.29)
	witness_rig = CharacterRig.new(%TrustWitness, 0.71)

	# Ground walk destination indicator ring
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.95, 0.88, 0.68, 0.75)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_walk_ring = _build_ring_mesh(0.26, 0.33, rmat)
	_walk_ring.visible = false
	add_child(_walk_ring)


func _build_ring_mesh(inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var a0 := (float(i) / 32.0) * TAU
		var a1 := (float(i + 1) / 32.0) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p2 := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p3 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		for pt in [p0, p1, p2, p0, p2, p3]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(pt)
	var inst := MeshInstance3D.new()
	inst.mesh = tool.commit()
	inst.material_override = mat
	return inst


func _paper_material(tex: Texture2D, alpha := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.93, 0.91, 0.87, 1.0)
	mat.roughness = 0.98
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _setup_props() -> void:
	var ledger_mesh := %BambooLedger.find_child("LedgerPages", true, false) as MeshInstance3D
	if ledger_mesh:
		ledger_mesh.material_override = _paper_material(LEDGER_TEX)
	var charter_mesh := %CharterScroll.find_child("CharterSheet", true, false) as MeshInstance3D
	if charter_mesh:
		charter_mesh.material_override = _paper_material(CHARTER_TEX)
	var journal_mesh := %WangJournal.find_child("JournalSheet", true, false) as MeshInstance3D
	if journal_mesh:
		journal_mesh.material_override = _paper_material(JOURNAL_TEX)

	var note_mesh := %ClueHerbicideBasket.find_child("NoteTag", true, false) as MeshInstance3D
	if note_mesh:
		note_mesh.material_override = _paper_material(CLUE_HERBICIDE_TEX)
	var tuition_mesh := %ClueTuitionSlip.find_child("TuitionPaper", true, false) as MeshInstance3D
	if tuition_mesh:
		tuition_mesh.material_override = _paper_material(CLUE_TUITION_TEX)
	var notice_mesh := %ClueWaterNotice.find_child("NoticePaper", true, false) as MeshInstance3D
	if notice_mesh:
		notice_mesh.material_override = _paper_material(CLUE_WATER_TEX)

	_create_clue_beacon("herbicide", %ClueHerbicideBasket, 0.44)
	_create_clue_beacon("billhook", %ClueBillhookVest, 0.44)
	_create_clue_beacon("water_notice", %ClueWaterNotice, 0.42)
	_create_clue_beacon("tuition", %ClueTuitionSlip, 0.42)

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
		_seal_mark.material_override = _paper_material(SEAL_STAMP_TEX, true)
		_seal_mark.visible = false
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.albedo_color = Color(0.68, 0.19, 0.13, 0.92)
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
	mat.albedo_color = Color(0.78, 0.26, 0.18, 0.76)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := _build_ring_mesh(radius - 0.04, radius, mat)
	ring.name = "ClueBeacon_" + id
	ring.position = Vector3(0.0, 0.015, 0.0)
	parent_node.add_child(ring)
	_clue_rings[id] = ring


func _setup_hotspots() -> void:
	_hotspots = {
		"clue_herbicide": {
			"anchor": Vector3(-8.20, 2.75, -9.20),
			"stand": Vector2(-6.75, -9.05),
			"cam_eye": Vector3(-6.35, 2.82, -9.15),
			"cam_look": Vector3(-8.20, 2.24, -9.20),
		},
		"clue_billhook": {
			"anchor": Vector3(-6.00, 2.72, -12.60),
			"stand": Vector2(-4.65, -12.05),
			"cam_eye": Vector3(-4.45, 2.90, -11.35),
			"cam_look": Vector3(-5.95, 2.22, -12.58),
		},
		"clue_water_notice": {
			"anchor": Vector3(6.10, 2.82, -8.50),
			"stand": Vector2(4.75, -8.55),
			"cam_eye": Vector3(4.55, 3.00, -7.35),
			"cam_look": Vector3(6.08, 2.34, -8.55),
		},
		"clue_tuition": {
			"anchor": Vector3(3.35, 3.00, -14.20),
			"stand": Vector2(1.85, -14.15),
			"cam_eye": Vector3(2.15, 3.22, -13.10),
			"cam_look": Vector3(3.32, 2.50, -14.20),
		},
		"wang_npc": {
			"anchor": Vector3(-0.36, 3.45, -16.12),
			"stand": Vector2(0.0, -13.65),
		},
		"wang_desk": {
			"anchor": Vector3(0.0, 2.86, -15.20),
			"stand": Vector2(0.0, -13.85),
		},
		"chen_board": {
			"anchor": Vector3(-5.80, 2.55, 13.60),
			"stand": Vector2(-4.35, 14.55),
			"cam_eye": Vector3(-4.15, 1.88, 15.25),
			"cam_look": Vector3(-5.75, 1.50, 13.65),
		},
		"camphor_crowd": {
			"anchor": Vector3(-0.38, 1.92, 18.42),
			"stand": Vector2(-0.15, 15.35),
		},
		"camphor_table": {
			"anchor": Vector3(0.0, 1.25, 17.20),
			"stand": Vector2(0.0, 15.65),
		},
	}
	for key: String in _hotspots:
		var btn := Button.new()
		btn.name = "Pin_" + key
		btn.theme_type_variation = &"PaperTab"
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(_click_hotspot.bind(key))
		%WorldPins.add_child(btn)
		_pin_buttons[key] = btn


func _connect_ui() -> void:
	%NotebookToggle.toggled.connect(func(_open: bool) -> void: _refresh_ui())
	%Title.text = copy.title
	%TabWang.text = copy.stages.wang
	%TabCamphor.text = copy.stages.camphor
	%Back.text = copy.back_default if String(entry.get("back", "")).is_empty() else String(entry.back)
	%FinishReturn.text = %Back.text
	%BackWang.text = copy.buttons.back_wang
	%GoCamphor.text = copy.buttons.go_camphor
	%StepBackWang.text = copy.buttons.step_back_roam
	%StepBackCamphor.text = copy.buttons.step_back_roam
	%Back.pressed.connect(TaskLink.leave)
	%FinishReturn.pressed.connect(TaskLink.leave)
	%TabWang.pressed.connect(show_stage.bind(Stage.WANG))
	%TabCamphor.pressed.connect(show_stage.bind(Stage.CAMPHOR))
	%GoCamphor.pressed.connect(show_stage.bind(Stage.CAMPHOR))
	%BackWang.pressed.connect(show_stage.bind(Stage.WANG))
	%StepBackWang.pressed.connect(_exit_focus_to_roam)
	%StepBackCamphor.pressed.connect(_exit_focus_to_roam)
	%InteractPrompt.pressed.connect(_interact_nearest)
	%CheckIncome.pressed.connect(inspect_income)
	%CheckTerms.pressed.connect(inspect_terms)
	%PledgeButton.pressed.connect(submit_pledge)
	%SealHoldButton.button_down.connect(_start_hold.bind(&"button"))
	%SealHoldButton.button_up.connect(_end_hold.bind(&"button"))
	%CluePopupClose.pressed.connect(_exit_focus_to_roam)

	for id: String in CLUE_IDS:
		var chip := Button.new()
		chip.name = "ClueChip_" + id
		chip.theme_type_variation = &"PaperTab"
		chip.add_theme_font_size_override("font_size", 13)
		chip.pressed.connect(_click_hotspot.bind("clue_" + id, true))
		%ClueChips.add_child(chip)
		_clue_chips[id] = chip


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
		_focus_eye = CAMPHOR_DONE_EYE
		_focus_look = CAMPHOR_DONE_LOOK
		_focus_fov = 40.0
		_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
		_apply_camphor_poses(&"celebrate_bow", &"applaud_nod", &"check_charter", true)
	elif pledged and "seal" in entry.get("available", []):
		camphor_phase = CamphorPhase.CROWD_INQUIRY
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, 12.2), PI)
		stage = Stage.CAMPHOR
		focus_mode = FocusMode.ROAM
		_set_beat("roam_plaza")
		_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter", true)
	elif pledged:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, -5.5), 0.0)
		stage = Stage.WANG
		focus_mode = FocusMode.ROAM
		_set_beat("pledged_wait_chen")
		_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter", true)
	else:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		_teleport_player(Vector2(0.0, -3.4), 0.0)
		stage = Stage.WANG
		focus_mode = FocusMode.ROAM
		if stance == "refused":
			_set_beat("wang_r1_revisit_refused")
			wang_house_rig.set_pose(&"lean_skeptical", true)
		else:
			_set_beat("roam_courtyard")
			wang_house_rig.set_pose(&"idle_guarded", true)
		_apply_camphor_poses(&"idle_guarded", &"watch_curious", &"check_charter", true)
	_refresh_ui()


func _sync_npc_locations(pledged: bool, done: bool) -> void:
	# Wang Kangyun stands in his open 堂屋 before pledging, then walks down to the Camphor Plaza once pledged!
	var at_camphor := pledged or done
	%WangKangyun.visible = not at_camphor
	%WangKangyunCamphor.visible = at_camphor


func _teleport_player(xz: Vector2, yaw: float) -> void:
	_velocity = Vector2.ZERO
	_auto_walk_active = false
	_pending_hotspot = ""
	if _walk_ring:
		_walk_ring.visible = false
	player_pos = Vector3(xz.x, _floor_height(xz.x, xz.y), xz.y)
	player_yaw = yaw
	cam_yaw = yaw
	# Remember: fieldworker_npc.glb faces +Z at rot.y = 0, so to face direction (-sin(yaw), -cos(yaw)), add PI!
	%PlayerWalker.position = player_pos
	%PlayerWalker.rotation.y = player_yaw + PI
	if player_rig:
		player_rig.set_pose(&"idle_walker", true)


func show_stage(target: Stage, instant := false) -> void:
	%NotebookToggle.button_pressed = false
	if holding:
		_cancel_hold(false)
	%CluePopup.hide()
	entry = TaskLink.entry(TASK)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	stage = target
	focus_mode = FocusMode.ROAM
	if stage == Stage.WANG:
		_teleport_player(Vector2(0.0, -4.2), 0.0)
		_set_beat("pledged_wait_chen" if (pledged and not done) else "roam_courtyard")
	else:
		_teleport_player(Vector2(0.0, 12.6), PI)
		if done:
			focus_mode = FocusMode.CAMPHOR_SEAL
			_focus_eye = CAMPHOR_DONE_EYE
			_focus_look = CAMPHOR_DONE_LOOK
			_focus_fov = 40.0
			_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
		else:
			_set_beat("roam_plaza")
	if instant:
		_update_camera(1.0)
	if not instant:
		_play_sfx(%SfxPaper)
	_refresh_ui()


func _exit_focus_to_roam() -> void:
	if holding:
		_cancel_hold(false)
	%CluePopup.hide()
	focus_mode = FocusMode.ROAM
	stage = Stage.CAMPHOR if player_pos.z >= 5.0 else Stage.WANG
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
	# Zone bounds
	if z <= -2.0:
		if z < -17.6 or x < -9.4 or x > 7.35:
			return false
		# Farmhouse side-bay front walls (z around -12.55, leaving central 4.4m 敞厅 doorway open!)
		if z < -12.15 and z > -12.95 and absf(x) > 2.05 and absf(x) < 5.35:
			return false
		# Farmhouse east & west gable walls
		if z <= -12.4 and absf(x) > 4.85 and absf(x) < 5.55:
			return false
		# South courtyard wall at z = -2.0 (open gate x in [-1.65, +1.65])
		if z > -2.45 and absf(x) > 1.65:
			return false
	elif z < 10.0:
		# Stone steps & creek bridge corridor
		if absf(x) > 1.32:
			return false
	else:
		if z > 23.3 or absf(x) > 10.8:
			return false

	# Circular prop/NPC obstacles
	for obs: Vector3 in OBSTACLES:
		if Vector2(x - obs.x, z - obs.y).length_squared() < obs.z * obs.z:
			return false
	if %WangKangyunCamphor.visible:
		if Vector2(x - (-0.38), z - 18.42).length_squared() < 0.52 * 0.52:
			return false
	return true


func _plan_walk(target: Vector2, hotspot := "") -> void:
	# The house entrance and the stone bridge are narrower than the yards.
	# A grid route can pass through them even when the straight line cannot.
	var paths := AStarGrid2D.new()
	paths.region = Rect2i(-23, -37, 47, 85)
	paths.cell_size = Vector2(0.5, 0.5)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	paths.update()
	for j in range(paths.region.position.y, paths.region.end.y):
		for i in range(paths.region.position.x, paths.region.end.x):
			if not _walkable(i * 0.5, j * 0.5):
				paths.set_point_solid(Vector2i(i, j))
	var from := Vector2i((Vector2(player_pos.x, player_pos.z) * 2.0).round())
	var to := Vector2i((target * 2.0).round())
	if not paths.is_in_boundsv(from) or not paths.is_in_boundsv(to):
		return
	paths.set_point_solid(from, false)
	paths.set_point_solid(to, false)
	_walk_path = paths.get_point_path(from, to)
	if _walk_path.is_empty():
		return
	_walk_path.remove_at(0)
	_walk_path.append(target)
	_pending_hotspot = hotspot
	_auto_walk_active = true
	_walk_ring.position = Vector3(target.x, _floor_height(target.x, target.y) + 0.03, target.y)
	_walk_ring.visible = true


func _step_player(move_xz: Vector2, delta: float) -> bool:
	var cur := Vector2(player_pos.x, player_pos.z)
	var next := cur
	if _walkable(cur.x + move_xz.x, cur.y + move_xz.y):
		next = cur + move_xz
	elif _walkable(cur.x + move_xz.x, cur.y):
		next = Vector2(cur.x + move_xz.x, cur.y)
	elif _walkable(cur.x, cur.y + move_xz.y):
		next = Vector2(cur.x, cur.y + move_xz.y)
	var moved := not next.is_equal_approx(cur)
	if moved:
		player_pos.x = next.x
		player_pos.z = next.y
		player_pos.y = lerpf(player_pos.y, _floor_height(next.x, next.y), 1.0 - exp(-20.0 * delta))
		var target_yaw := atan2(cur.x - next.x, cur.y - next.y)
		player_yaw = lerp_angle(player_yaw, target_yaw, 1.0 - exp(-14.0 * delta))
		%PlayerWalker.position = player_pos
		%PlayerWalker.rotation.y = player_yaw + PI
		var new_stage := Stage.CAMPHOR if player_pos.z >= 5.0 else Stage.WANG
		if new_stage != stage:
			stage = new_stage
			if focus_mode == FocusMode.ROAM and not bool(entry.get("record", {}).get("done", false)):
				_set_beat("roam_plaza" if stage == Stage.CAMPHOR else "roam_courtyard")
			_refresh_ui()
	return moved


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
	if not _hotspots.has(id) or not _is_hotspot_available(id):
		return
	%NotebookToggle.button_pressed = false
	var info: Dictionary = _hotspots[id]
	var stand: Vector2 = info.stand
	var cur := Vector2(player_pos.x, player_pos.z)
	# World interactions approach on foot. The notebook also offers an accessible
	# shortcut for players who explicitly select a clue with reduced motion on.
	if from_notebook and EntryPreferences.reduced_motion:
		var look_pt: Vector3 = info.anchor
		_teleport_player(stand, atan2(stand.x - look_pt.x, stand.y - look_pt.z))
		_activate_hotspot(id)
		return
	if cur.distance_to(stand) < 0.18:
		_activate_hotspot(id)
		return
	focus_mode = FocusMode.ROAM
	%CluePopup.hide()
	_plan_walk(stand, id)
	_refresh_ui()


func _activate_hotspot(id: String) -> void:
	_velocity = Vector2.ZERO
	_auto_walk_active = false
	_pending_hotspot = ""
	if _walk_ring:
		_walk_ring.visible = false
	if player_rig:
		player_rig.set_pose(&"idle_walker")
	var info: Dictionary = _hotspots[id]
	var look_pt: Vector3 = info.anchor
	player_yaw = atan2(player_pos.x - look_pt.x, player_pos.z - look_pt.z)
	%PlayerWalker.rotation.y = player_yaw + PI

	if id.begins_with("clue_"):
		var clue_id := id.trim_prefix("clue_")
		focus_mode = FocusMode.CLUE
		_focus_eye = info.cam_eye
		_focus_look = info.cam_look
		_focus_fov = 40.0
		inspect_clue(clue_id)
		return

	match id:
		"chen_board":
			focus_mode = FocusMode.CLUE
			_focus_eye = info.cam_eye
			_focus_look = info.cam_look
			_focus_fov = 42.0
			var chen_done := bool(entry.get("done", {}).get("chen_accounts", false))
			var b: Dictionary = copy.clues.chen_board
			%CluePopupTitle.text = String(b.title)
			%CluePopupDetail.text = String(b.detail_done if chen_done else b.detail_wait)
			%CluePopupInsight.text = String(b.insight)
			%CluePopup.show()
			_play_sfx(%SfxPaper)
			_refresh_ui()
		"wang_npc":
			%CluePopup.hide()
			if wang_phase == WangPhase.DESK_CHECK:
				_open_wang_desk()
			else:
				focus_mode = FocusMode.WANG_TALK
				_focus_eye = WANG_TALK_EYE
				_focus_look = WANG_TALK_LOOK
				_focus_fov = 42.0
				_refresh_wang_beat_and_poses(false)
				_play_sfx(%SfxPaper)
				_refresh_ui()
		"wang_desk":
			_open_wang_desk()
		"camphor_crowd":
			%CluePopup.hide()
			entry = TaskLink.entry(TASK)
			var pledged := bool(entry.get("record", {}).get("pledged", false))
			var can_seal: bool = "seal" in entry.get("available", [])
			focus_mode = FocusMode.CAMPHOR_TALK
			_focus_eye = CAMPHOR_TALK_EYE
			_focus_look = CAMPHOR_TALK_LOOK
			_focus_fov = 44.0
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
				_set_beat("camphor_crowd_inquiry")
				_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter")
			_play_sfx(%SfxPaper)
			_refresh_ui()
		"camphor_table":
			_open_camphor_table()


func _open_wang_desk() -> void:
	%CluePopup.hide()
	focus_mode = FocusMode.WANG_DESK
	_focus_eye = WANG_DESK_EYE
	_focus_look = WANG_DESK_LOOK
	_focus_fov = 40.0
	if bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("pledged_ready" if "seal" in entry.get("available", []) else "pledged_wait_chen")
	else:
		_refresh_wang_beat_and_poses(false)
	_play_sfx(%SfxPaper)
	_refresh_ui()


func _open_camphor_table() -> void:
	%CluePopup.hide()
	entry = TaskLink.entry(TASK)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	var can_seal: bool = "seal" in entry.get("available", [])
	if done:
		camphor_phase = CamphorPhase.DONE
		focus_mode = FocusMode.CAMPHOR_SEAL
		_focus_eye = CAMPHOR_DONE_EYE
		_focus_look = CAMPHOR_DONE_LOOK
		_focus_fov = 40.0
		_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
	elif can_seal and camphor_phase == CamphorPhase.CROWD_INQUIRY:
		# First answer the villagers' public inquiry right behind the table!
		_activate_hotspot("camphor_crowd")
		return
	else:
		focus_mode = FocusMode.CAMPHOR_SEAL
		_focus_eye = CAMPHOR_SEAL_EYE
		_focus_look = CAMPHOR_SEAL_LOOK
		_focus_fov = 40.0
		if not pledged:
			_set_beat("camphor_need_pledge")
		elif not can_seal:
			_set_beat("camphor_wait_chen")
		else:
			_set_beat("camphor_ready")
	_play_sfx(%SfxPaper)
	_refresh_ui()


func _interact_nearest() -> void:
	if not _nearest_hotspot.is_empty():
		_click_hotspot(_nearest_hotspot)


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
	discovered_clues[id] = true
	if _clue_rings.has(id):
		_clue_rings[id].visible = false
	%CluePopupTitle.text = String(clue.title)
	%CluePopupDetail.text = String(clue.detail)
	%CluePopupInsight.text = String(clue.insight)
	%CluePopup.show()
	_play_sfx(%SfxPaper)
	_refresh_ui()


func choose_dialogue(choice_id: String) -> void:
	_play_sfx(%SfxPaper)
	%CluePopup.hide()
	if choice_id == "step_roam":
		_exit_focus_to_roam()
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
				TaskLink.leave()
				return
	elif focus_mode == FocusMode.CAMPHOR_TALK:
		match choice_id:
			"camphor_invite_wang":
				empathy_score = maxi(empathy_score, 3)
				camphor_phase = CamphorPhase.SEAL_READY
				focus_mode = FocusMode.CAMPHOR_SEAL
				_focus_eye = CAMPHOR_SEAL_EYE
				_focus_look = CAMPHOR_SEAL_LOOK
				_focus_fov = 40.0
				_set_beat("camphor_wang_speaks")
				_apply_camphor_poses(&"stand_talk", &"applaud_nod", &"check_charter")
			"camphor_worker_read":
				camphor_phase = CamphorPhase.SEAL_READY
				focus_mode = FocusMode.CAMPHOR_SEAL
				_focus_eye = CAMPHOR_SEAL_EYE
				_focus_look = CAMPHOR_SEAL_LOOK
				_focus_fov = 40.0
				_set_beat("camphor_worker_reads")
				_apply_camphor_poses(&"lean_watch", &"watch_curious", &"check_charter")
	_refresh_ui()


func _trigger_refusal() -> void:
	wang_phase = WangPhase.REFUSED
	_play_sfx(%SfxCancel)
	TaskLink.submit("refuse")
	entry = TaskLink.entry(TASK)
	_set_beat("wang_refused")
	wang_house_rig.set_pose(&"refuse_close")
	_refresh_ui()


func _apply_pledge_texture(signed: bool) -> void:
	if _pledge_mesh:
		_pledge_mesh.material_override = _paper_material(PLEDGE_SIGNED_TEX if signed else PLEDGE_BLANK_TEX)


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
	_play_sfx(%SfxPaper)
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
		_play_sfx(%SfxCancel)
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
	_play_sfx(%SfxBrush)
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
	_play_sfx(%SfxAbacus)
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


func _start_hold(source: StringName) -> void:
	if _stamp_anim or focus_mode != FocusMode.CAMPHOR_SEAL or camphor_phase != CamphorPhase.SEAL_READY:
		return
	entry = TaskLink.entry(TASK)
	if bool(entry.get("record", {}).get("done", false)) or not ("seal" in entry.get("available", [])):
		_play_sfx(%SfxCancel)
		_refresh_ui()
		return
	if holding:
		return
	holding = true
	_hold_source = source
	hold_progress = 0.0
	_charge_tick = 0.0
	_play_sfx(%SfxCharge)
	_apply_camphor_poses(&"lean_watch", &"lean_watch", &"check_charter")
	_set_beat("camphor_holding")
	_refresh_ui()


func _end_hold(source: StringName) -> void:
	if not holding or (_hold_source != source and source != &"any"):
		return
	if hold_progress < 1.0:
		_cancel_hold(true)


func _cancel_hold(announce: bool) -> void:
	holding = false
	_hold_source = &""
	hold_progress = 0.0
	if _ring_mesh:
		_ring_mesh.visible = false
	%HoldBar.value = 0.0
	if not bool(entry.get("record", {}).get("done", false)):
		_pose_seal_hold(0.0)
	if announce:
		early_release_count += 1
		_play_sfx(%SfxCancel)
		_apply_camphor_poses(&"think_nod", &"watch_curious", &"check_charter")
		_set_beat("camphor_early_release")
	_refresh_ui()


func _physics_process(delta: float) -> void:
	if focus_mode == FocusMode.CLUE:
		var wake := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		if wake.length_squared() > 0.01:
			_exit_focus_to_roam()

	if focus_mode != FocusMode.ROAM:
		return
	var start := Vector2(player_pos.x, player_pos.z)
	var keys := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var manual := (keys + _touch_stick_axis).limit_length()
	if manual.length_squared() > 0.001:
		_auto_walk_active = false
		_pending_hotspot = ""
		_walk_ring.hide()
		var speed := JOG_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
		var target := manual.rotated(-cam_yaw) * speed
		_velocity = _velocity.move_toward(target, WALK_ACCELERATION * delta)
		_step_player(_velocity * delta, delta)
	elif _auto_walk_active:
		var diff := _walk_path[0] - start
		# Keep momentum through intermediate waypoints. Brake only at the last one.
		var speed := WALK_SPEED
		if _walk_path.size() == 1:
			speed = minf(speed, sqrt(2.0 * WALK_BRAKING * diff.length()))
		var approach := move_toward(_velocity.length(), speed, WALK_ACCELERATION * delta)
		_velocity = diff.normalized() * approach
		var moved := _step_player(diff.limit_length(approach * delta), delta)
		if Vector2(player_pos.x, player_pos.z).distance_to(_walk_path[0]) < 0.038:
			_walk_path.remove_at(0)
		if _walk_path.is_empty() or (not moved and diff.length() > 0.038):
			_auto_walk_active = false
			_walk_ring.hide()
			_velocity = Vector2.ZERO
			if _walk_path.is_empty() and not _pending_hotspot.is_empty():
				_activate_hotspot(_pending_hotspot)
	else:
		_velocity = _velocity.move_toward(Vector2.ZERO, WALK_BRAKING * delta)
		if not _velocity.is_zero_approx():
			_step_player(_velocity * delta, delta)

	if focus_mode == FocusMode.ROAM:
		var displacement := Vector2(player_pos.x, player_pos.z) - start
		player_rig.set_ground_speed(displacement.length() / delta)


func _process(delta: float) -> void:
	# Hide player mesh during tight tabletop / over-shoulder shots so she never blocks text
	%PlayerWalker.visible = (focus_mode == FocusMode.ROAM)
	_update_camera(delta)
	_update_world_pins()

	if not holding:
		return
	hold_progress = clampf(hold_progress + delta / HOLD_SECONDS, 0.0, 1.0)
	%HoldBar.value = hold_progress
	%SealHoldButton.text = copy.buttons.seal_holding % int(round(hold_progress * 100.0))
	_pose_seal_hold(hold_progress)
	_update_progress_ring(hold_progress)
	_charge_tick += delta
	if _charge_tick >= 0.38 and hold_progress < 0.92:
		_charge_tick = 0.0
		_play_sfx(%SfxCharge)
	if hold_progress >= 1.0:
		_complete_seal()


func _update_camera(delta: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var narrow_pull := 1.0 if aspect >= 1.45 else clampf(1.45 / maxf(aspect, 0.55), 1.0, 1.85)
	var desired_eye: Vector3
	var desired_look: Vector3
	var desired_fov: float
	if focus_mode == FocusMode.ROAM:
		desired_look = player_pos + Vector3(0.0, 1.46, -0.65).rotated(Vector3.UP, cam_yaw)
		var dist := cam_distance * narrow_pull
		var horiz := cos(cam_pitch) * dist
		var offset := Vector3(sin(cam_yaw) * horiz, sin(cam_pitch) * dist, cos(cam_yaw) * horiz)
		desired_eye = desired_look + offset
		desired_fov = 50.0
	else:
		desired_look = _focus_look
		desired_eye = _focus_look + (_focus_eye - _focus_look) * narrow_pull
		desired_fov = _focus_fov

	var target_xform := Transform3D(Basis.IDENTITY, desired_eye).looking_at(desired_look, Vector3.UP)
	if delta >= 0.99 or EntryPreferences.reduced_motion:
		%Camera3D.global_transform = target_xform
		%Camera3D.fov = desired_fov
	else:
		var k := 1.0 - exp(-9.5 * delta)
		%Camera3D.global_transform = %Camera3D.global_transform.interpolate_with(target_xform, k)
		%Camera3D.fov = lerpf(%Camera3D.fov, desired_fov, k)


func _update_world_pins() -> void:
	var show_pins := (focus_mode == FocusMode.ROAM)
	%WorldPins.visible = show_pins
	if not show_pins:
		%InteractPrompt.visible = false
		return

	var vp_rect := get_viewport().get_visible_rect()
	var safe_rect := Rect2(20, 63, vp_rect.size.x - 40, vp_rect.size.y - 125)
	var player_xz := Vector2(player_pos.x, player_pos.z)
	var best_id := ""
	var best_dist := INTERACT_RANGE
	var cam: Camera3D = %Camera3D

	for key: String in _hotspots:
		var btn: Button = _pin_buttons[key]
		if not _is_hotspot_available(key):
			btn.visible = false
			continue
		var info: Dictionary = _hotspots[key]
		var stand_dist := player_xz.distance_to(info.stand)
		if stand_dist < best_dist:
			best_dist = stand_dist
			best_id = key
		var world_pt: Vector3 = info.anchor
		var dist_3d: float = cam.global_position.distance_to(world_pt)
		var behind: bool = cam.is_position_behind(world_pt)
		if behind or dist_3d > 24.0:
			btn.visible = false
			continue
		var scr: Vector2 = cam.unproject_position(world_pt)
		if not safe_rect.has_point(scr):
			btn.visible = false
			continue

		var distance := stand_dist
		var primary := key in ["wang_npc", "camphor_crowd"]
		if distance > 5.0 and not primary:
			btn.visible = false
			continue
		btn.text = String(copy.hotspots[key]) if primary or distance < 2.4 else "◇"

		btn.reset_size()
		btn.position = scr - btn.size * 0.5
		btn.visible = true



	_nearest_hotspot = best_id
	if not best_id.is_empty():
		%InteractPrompt.text = copy.interaction % String(copy.hotspots.get(best_id, best_id))
		%InteractPrompt.visible = true
	else:
		%InteractPrompt.visible = false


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


func _update_progress_ring(fraction: float) -> void:
	if not _ring_mesh:
		return
	if fraction <= 0.01:
		_ring_mesh.visible = false
		return
	_ring_mesh.visible = true
	var steps := maxi(3, int(round(48.0 * fraction)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := 0.205
	var outer := 0.242
	for i in steps:
		var a0 := -PI * 0.5 + (float(i) / 48.0) * TAU
		var a1 := -PI * 0.5 + (float(i + 1) / 48.0) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p2 := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p3 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		for pt in [p0, p1, p2, p0, p2, p3]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(pt)
	_ring_mesh.mesh = tool.commit()


func _complete_seal() -> void:
	holding = false
	_hold_source = &""
	_stamp_anim = true
	if not TaskLink.submit("seal", {"empathy": empathy_score}):
		_stamp_anim = false
		_cancel_hold(true)
		return
	entry = TaskLink.entry(TASK)
	camphor_phase = CamphorPhase.DONE
	_revisit = false
	hold_progress = 1.0
	%HoldBar.value = 1.0
	_play_sfx(%SfxStamp)
	if _seal_mark:
		_seal_mark.visible = true
	if _ring_mesh:
		_ring_mesh.visible = false
	_apply_sealed_layout(false)
	_focus_eye = CAMPHOR_DONE_EYE
	_focus_look = CAMPHOR_DONE_LOOK
	_focus_fov = 40.0
	_apply_camphor_poses(&"celebrate_bow", &"applaud_nod", &"check_charter")
	_set_beat("sealed_done_empathy" if empathy_score >= 2 else "sealed_done_cautious")
	_stamp_anim = false
	_refresh_ui()


func _rebuild_choices() -> void:
	for child in %ChoiceBox.get_children():
		child.queue_free()
	_choice_buttons.clear()
	var options: Array[Dictionary] = []
	if focus_mode == FocusMode.WANG_TALK:
		match wang_phase:
			WangPhase.R1_OPEN:
				if discovered_clues.has("water_notice") or discovered_clues.has("herbicide"):
					options.append({"id": "r1_empathy", "empathy": true, "text": "【洞察】我看院角水缸压着告示、竹棚药桶写了少打半遍——您本心早就护着这口水"})
				options.append({"id": "r1_ledger", "empathy": false, "text": "先摊开竹林近三年收支账，我们把细账算清再谈"})
				options.append({"id": "r1_push", "empathy": false, "text": "水库都Ⅳ类了，这是全村环保大事，您带头签字配合一下吧"})
				options.append({"id": "step_roam", "empathy": false, "text": copy.buttons.roam_first})
			WangPhase.R2_CONCERN, WangPhase.R2_TENSE:
				if discovered_clues.has("tuition"):
					options.append({"id": "r2_tuition", "empathy": true, "text": "【洞察】东窗木柜压着孙女 1600 元开学学费单，契约按年发保底补偿先兜住现钱"})
				if discovered_clues.has("billhook"):
					options.append({"id": "r2_billhook", "empathy": true, "text": "【洞察】西廊那把旧砍刀说明您视竹山如命——只托经营权，林权证仍在王家"})
				options.append({"id": "r2_terms", "empathy": false, "text": "条款写明了林地承包经营权委托，按年给不低于原收益的生态补偿"})
				options.append({"id": "r2_push", "empathy": false, "text": "别总盯着眼下这点小钱，大局为重，先把意向单签了"})
				options.append({"id": "step_roam", "empathy": false, "text": copy.buttons.roam_first})
			WangPhase.R3_DECISION:
				if discovered_clues.has("herbicide") or discovered_clues.has("water_notice"):
					options.append({"id": "r3_empathy", "empathy": true, "text": "【洞察】除草工钱由村里公告落实，咱走下石桥到老樟树下当着乡亲和信托一起立契"})
				options.append({"id": "r3_cautious", "empathy": false, "text": "那我们去八仙桌前把账本和条款核清，您先留一份试点意向单"})
			WangPhase.R3_BRINK:
				options.append({"id": "r3_apologize", "empathy": true, "text": "对不住，是我太急了。您先消消气，咱们把难处和账本再细看一遍"})
				options.append({"id": "r3_insist", "empathy": false, "text": "别的村都这么推，您就别再拖着了，今天把意向签了吧"})
			WangPhase.REFUSED:
				options.append({"id": "refuse_retry", "empathy": true, "text": copy.buttons.retry_after_refusal})
				options.append({"id": "refuse_leave", "empathy": false, "text": copy.buttons.leave_after_refusal})
	elif focus_mode == FocusMode.CAMPHOR_TALK and camphor_phase == CamphorPhase.CROWD_INQUIRY:
		if empathy_score >= 2:
			options.append({"id": "camphor_invite_wang", "empathy": true, "text": "【推心置腹】请王康云叔自己跟乡亲们说说，为何愿意带头签下第一印"})
		options.append({"id": "camphor_worker_read", "empathy": false, "text": "由驻村人员宣读委托经营权与保底补偿条款，随后到石桌落印"})
		options.append({"id": "step_roam", "empathy": false, "text": copy.buttons.step_back_roam})
	elif focus_mode == FocusMode.CAMPHOR_TALK and camphor_phase == CamphorPhase.LOCKED:
		options.append({"id": "step_roam", "empathy": false, "text": copy.buttons.step_back_roam})

	%ChoiceBox.visible = not options.is_empty()
	for opt: Dictionary in options:
		var btn := Button.new()
		btn.name = "Choice_" + String(opt.id)
		btn.text = String(opt.text)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 13)
		btn.theme_type_variation = &"SealButton" if bool(opt.empathy) else &"PaperTab"
		btn.pressed.connect(choose_dialogue.bind(String(opt.id)))
		%ChoiceBox.add_child(btn)
		_choice_buttons[String(opt.id)] = btn


func _refresh_ui() -> void:
	entry = TaskLink.entry(TASK)
	var prog: Dictionary = entry.get("progress", {})
	var rec: Dictionary = entry.get("record", {})
	var avail: Array = entry.get("available", [])
	var done_map: Dictionary = entry.get("done", {})

	var notebook_open: bool = %NotebookToggle.button_pressed
	%NotebookToggle.text = copy.close_notebook if notebook_open else copy.notebook
	%ClueStripMargin.visible = notebook_open
	%TabWang.get_parent().visible = notebook_open
	%WaterLabel.get_parent().visible = notebook_open and get_viewport().get_visible_rect().size.x > 820
	%Dialogue.get_parent().get_parent().get_parent().visible = focus_mode != FocusMode.ROAM and focus_mode != FocusMode.CLUE
	var clarity := int(prog.get("clarity", 20))
	var warmth := int(prog.get("warmth", -1))
	var tokens := int(prog.get("tokens", 0))
	var vetoes := int(prog.get("vetoes", 0))
	var water_tier := 0 if clarity <= 30 else (1 if clarity <= 60 else (2 if clarity <= 85 else 3))
	%WaterLabel.text = copy.meters.water % [clarity, copy.meters.water_classes[water_tier]]
	%WarmthLabel.text = copy.meters.warmth_pending if warmth < 0 else (copy.meters.warmth % warmth)
	%FundLabel.text = copy.meters.fund % tokens
	%VetoesLabel.text = copy.meters.vetoes % vetoes


	%ClueCount.text = "院落实情 %d/4：" % discovered_clues.size()
	for id: String in CLUE_IDS:
		var chip: Button = _clue_chips[id]
		var found := discovered_clues.has(id)
		chip.text = ("%s %s" % ["✓" if found else "○", String(copy.clues[id].label)])
		if _clue_rings.has(id):
			_clue_rings[id].visible = (not found and not bool(rec.get("done", false)))

	var emp_text := "体谅之心：推心置腹（签约烟火 +6）" if empathy_score >= 2 else ("体谅之心：渐生信任（%d/2）" % empathy_score if empathy_score == 1 else ("体谅之心：话不投机" if wang_phase == WangPhase.REFUSED else "体谅之心：初访戒备"))
	%EmpathyText.text = emp_text

	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	_sync_npc_locations(pledged, done)
	%JournalBadge.visible = done
	if done:
		%JournalBadge.text = copy.journal_banner

	_rebuild_choices()

	%WangActions.visible = (focus_mode == FocusMode.WANG_DESK)
	%CamphorActions.visible = (focus_mode == FocusMode.CAMPHOR_SEAL)
	%ActionCol.visible = (%ChoiceBox.visible or %WangActions.visible or %CamphorActions.visible)

	%CheckIncome.text = copy.buttons.check_income_done if checked_income else copy.buttons.check_income
	%CheckTerms.text = copy.buttons.check_terms_done if checked_terms else copy.buttons.check_terms
	%CheckIncome.disabled = pledged
	%CheckTerms.disabled = pledged

	%PledgeButton.visible = not pledged
	%PledgeButton.text = copy.buttons.pledge
	%PledgeButton.disabled = not (checked_income and checked_terms and "pledge" in avail)
	%GoCamphor.visible = pledged
	%GoCamphor.text = copy.buttons.go_camphor

	%SealHoldButton.visible = not done
	%StepBackCamphor.visible = not done
	%HoldBar.visible = not done
	%PostSealRow.visible = done
	if not done:
		var can_seal: bool = "seal" in avail and camphor_phase == CamphorPhase.SEAL_READY
		%SealHoldButton.disabled = not can_seal
		if holding:
			%SealHoldButton.text = copy.buttons.seal_holding % int(round(hold_progress * 100.0))
		elif can_seal:
			%SealHoldButton.text = copy.buttons.seal_hold
		elif not pledged:
			%SealHoldButton.text = copy.buttons.seal_need_pledge
		else:
			%SealHoldButton.text = copy.buttons.seal_waiting
		%HoldBar.value = hold_progress

	if focus_mode == FocusMode.ROAM and not done:
		%Hint.text = copy.roam_help
	elif done and focus_mode == FocusMode.CAMPHOR_SEAL:
		var opt_note: String = copy.reservoir_done_note if bool(done_map.get("reservoir_sample", false)) else copy.reservoir_optional_note
		var bonus_note: String = ("\n" + String(copy.empathy_bonus_note)) if int(rec.get("empathy", 0)) >= 2 else ""
		%Hint.text = (copy.charter_material_note % tokens) + bonus_note + "\n" + opt_note


func _set_beat(key: String) -> void:
	var beat: Dictionary = copy.beats.get(key, {})
	if beat.is_empty():
		return
	%Speaker.text = String(beat.get("speaker", ""))
	var line := String(beat.get("line", ""))
	if "%d" in line:
		line = line % int(entry.get("progress", {}).get("tokens", 0))
	%Dialogue.text = line
	%Hint.text = String(beat.get("hint", ""))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if %NotebookToggle.button_pressed:
				%NotebookToggle.button_pressed = false
			elif holding:
				_cancel_hold(true)
			elif focus_mode != FocusMode.ROAM:
				_exit_focus_to_roam()
			else:
				TaskLink.leave()
			return
		if focus_mode == FocusMode.ROAM and (event.keycode == KEY_E or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			if not _nearest_hotspot.is_empty():
				get_viewport().set_input_as_handled()
				_interact_nearest()
				return

	if event is InputEventKey and focus_mode == FocusMode.CAMPHOR_SEAL and camphor_phase == CamphorPhase.SEAL_READY:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if event.pressed and not event.echo:
				get_viewport().set_input_as_handled()
				_start_hold(&"keyboard")
			elif not event.pressed:
				get_viewport().set_input_as_handled()
				_end_hold(&"keyboard")
			return

	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if focus_mode == FocusMode.ROAM:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				cam_distance = clampf(cam_distance / 1.14, 4.2, 13.5)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				cam_distance = clampf(cam_distance * 1.14, 4.2, 13.5)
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
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_focused_press(event.position, &"mouse")
			else:
				_end_hold(&"mouse")
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if focus_mode == FocusMode.ROAM and (_pointer_pressed or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0):
			if event.position.distance_to(_pointer_down_pos) > 6.0 or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
				_orbit_dragging = true
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0045, 0.18, 0.92)
	elif event is InputEventScreenTouch:
		if focus_mode == FocusMode.ROAM:
			if event.pressed:
				if event.position.x < get_viewport().get_visible_rect().size.x * 0.38 and _touch_stick_id == -1:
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
		else:
			if event.pressed and _touch_id == -1:
				_touch_id = event.index
				_handle_focused_press(event.position, &"touch")
			elif not event.pressed and _touch_id == event.index:
				_touch_id = -1
				_end_hold(&"touch")
	elif event is InputEventScreenDrag and focus_mode == FocusMode.ROAM:
		if event.index == _touch_stick_id:
			_touch_stick_axis = ((event.position - _touch_stick_origin) / 52.0).limit_length()
		elif event.index == _touch_id:
			if event.position.distance_to(_pointer_down_pos) > 8.0:
				_orbit_dragging = true
				cam_yaw = wrapf(cam_yaw - event.relative.x * 0.0052, -PI, PI)
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0045, 0.18, 0.92)


func _handle_roam_tap(screen_pt: Vector2) -> void:
	var cam: Camera3D = %Camera3D
	# 1. Check if user tapped directly on a 3D hotspot object in the world
	for key: String in _hotspots:
		if not _is_hotspot_available(key):
			continue
		var anchor: Vector3 = _hotspots[key].anchor
		if not cam.is_position_behind(anchor):
			if cam.unproject_position(anchor).distance_to(screen_pt) < 42.0:
				_click_hotspot(key)
				return
	# 2. Ray-march onto our heightfield ground to click-to-walk!
	var origin: Vector3 = cam.project_ray_origin(screen_pt)
	var dir: Vector3 = cam.project_ray_normal(screen_pt)
	var t := 1.0
	while t < 48.0:
		var p := origin + dir * t
		if p.y <= _floor_height(p.x, p.z) + 0.05:
			if _walkable(p.x, p.z):
				_plan_walk(Vector2(p.x, p.z))
			return
		t += 0.35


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
			_start_hold(source)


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
	return &""


## Helper for automated tests to click world pins, clue chips, choices, and 3D tabletop props.
func screen_point(target: String) -> Vector2:
	if _choice_buttons.has(target) and is_instance_valid(_choice_buttons[target]):
		return (_choice_buttons[target] as Button).get_global_rect().get_center()
	if target.begins_with("clue_"):
		var cid := target.trim_prefix("clue_")
		if _pin_buttons.has(target) and (_pin_buttons[target] as Button).is_visible_in_tree():
			return (_pin_buttons[target] as Button).get_global_rect().get_center()
		if _clue_chips.has(cid) and (_clue_chips[cid] as Button).is_visible_in_tree():
			return (_clue_chips[cid] as Button).get_global_rect().get_center()
	if _pin_buttons.has(target) and (_pin_buttons[target] as Button).is_visible_in_tree():
		return (_pin_buttons[target] as Button).get_global_rect().get_center()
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
	return Vector2(-1, -1)


func _play_sfx(player: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if player and player.stream:
		player.play()
