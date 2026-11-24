extends Node3D
## Task 3 (fund_charter): Interactive Wang family visit with 3D articulated characters,
## 4 explorable room clues, multi-round branching dialogue (empathy warmth bonus & refusal),
## tactile bamboo ledger/abacus/pledge slip, and Old Camphor Tree crowd witness sealing.
## Communicates exclusively through TaskLink and swaps scenes by showing/hiding child nodes.

enum Stage { WANG, CAMPHOR }
enum WangPhase { R1_OPEN, R2_CONCERN, R2_TENSE, R3_DECISION, R3_BRINK, REFUSED, DESK_CHECK, PLEDGED }
enum CamphorPhase { LOCKED, CROWD_INQUIRY, SEAL_READY, DONE }

const CharacterRig = preload("res://tasks/fund_charter/character_rig.gd")
const TASK := "fund_charter"
const CONTENT_PATH := "res://tasks/fund_charter/content.json"
const PLEDGE_BLANK_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_blank.webp")
const PLEDGE_SIGNED_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_signed.webp")
const LEDGER_TEX := preload("res://tasks/fund_charter/assets/textures/wang_ledger_pages.webp")
const CHARTER_TEX := preload("res://tasks/fund_charter/assets/textures/charter_scroll.webp")
const JOURNAL_TEX := preload("res://tasks/fund_charter/assets/textures/wang_journal_sheet.webp")
const SEAL_STAMP_TEX := preload("res://tasks/fund_charter/assets/textures/charter_seal_stamp.webp")
const CLUE_HERBICIDE_TEX := preload("res://tasks/fund_charter/assets/textures/clue_herbicide_note.webp")
const CLUE_TUITION_TEX := preload("res://tasks/fund_charter/assets/textures/clue_tuition_slip.webp")
const CLUE_WATER_TEX := preload("res://tasks/fund_charter/assets/textures/clue_water_notice.webp")

const CLUE_IDS := ["herbicide", "tuition", "billhook", "water_notice"]
const HOLD_SECONDS := 1.15

const WANG_TALK_CAM_POS := Vector3(0.05, 2.58, 4.72)
const WANG_TALK_CAM_LOOK := Vector3(0.05, 0.28, -0.92)
const WANG_DESK_CAM_POS := Vector3(0.10, 4.14, 2.08)
const WANG_DESK_CAM_LOOK := Vector3(0.10, 0.06, -0.34)
const CAMPHOR_CROWD_CAM_POS := Vector3(0.05, 2.56, 4.55)
const CAMPHOR_CROWD_CAM_LOOK := Vector3(0.05, 0.52, -1.20)
const CAMPHOR_SEAL_CAM_POS := Vector3(0.16, 3.85, 2.75)
const CAMPHOR_SEAL_CAM_LOOK := Vector3(0.16, 0.08, -0.25)
const SEALED_CAM_POS := Vector3(0.32, 3.62, 3.88)
const SEALED_CAM_LOOK := Vector3(0.32, 0.04, -0.32)

const SEAL_REST_UNSEALED := Vector3(1.82, 0.13, 0.16)
const SEAL_REST_SEALED := Vector3(1.76, 0.0, 0.80)
const INKPAD_UNSEALED := Vector3(1.82, 0.0, 0.16)
const INKPAD_SEALED := Vector3(2.42, 0.0, 0.78)
const JOURNAL_SEALED_POS := Vector3(2.02, 0.01, -0.44)

var entry: Dictionary = {}
var copy: Dictionary = {}
var stage := Stage.WANG
var wang_phase := WangPhase.R1_OPEN
var camphor_phase := CamphorPhase.LOCKED
var desk_cam := false

var discovered_clues: Dictionary = {}
var empathy_score := 0
var patience := 0
var checked_income := false
var checked_terms := false
var hold_progress := 0.0
var holding := false
var early_release_count := 0

var wang_house_rig: CharacterRig
var worker_house_rig: CharacterRig
var wang_camphor_rig: CharacterRig
var worker_camphor_rig: CharacterRig
var villager_rig: CharacterRig
var witness_rig: CharacterRig

var _hold_source := &""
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
var _clue_rings: Dictionary = {}
var _clue_chips: Dictionary = {}
var _clue_pulse_t := 0.0
var _cam_target_pos := WANG_TALK_CAM_POS
var _cam_target_look := WANG_TALK_CAM_LOOK
var _cam_tween: Tween
var _journal_tween: Tween
var _charge_tick := 0.0
var _revisit := false
var _choice_buttons: Dictionary = {}


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	_revisit = bool(entry.get("record", {}).get("done", false))
	empathy_score = int(entry.get("record", {}).get("empathy", 0))
	_setup_characters()
	_setup_props()
	_connect_ui()
	_restore_from_entry()
	_fit_viewport()
	get_viewport().size_changed.connect(_fit_viewport)
	if DisplayServer.get_name() != "headless":
		%Ambience.play()


func _setup_characters() -> void:
	wang_house_rig = CharacterRig.new(%WangKangyun, true, 0.0)
	worker_house_rig = CharacterRig.new(%FieldworkerNPC, true, 1.3)
	wang_camphor_rig = CharacterRig.new(%WangKangyunCamphor, false, 0.4)
	worker_camphor_rig = CharacterRig.new(%FieldworkerCamphor, false, 1.7)
	villager_rig = CharacterRig.new(%VillagerRep, false, 2.5)
	witness_rig = CharacterRig.new(%TrustWitness, false, 3.1)


func _paper_material(tex: Texture2D, alpha := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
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

	_create_clue_beacon("herbicide", %ClueHerbicideBasket, 0.48)
	_create_clue_beacon("billhook", %ClueBillhookVest, 0.46)
	_create_clue_beacon("tuition", %ClueTuitionSlip, 0.46)
	_create_clue_beacon("water_notice", %ClueWaterNotice, 0.44)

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
	mat.albedo_color = Color(0.76, 0.27, 0.18, 0.72)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := radius - 0.032
	for i in 32:
		var a0 := (float(i) / 32.0) * TAU
		var a1 := (float(i + 1) / 32.0) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p2 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var p3 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		for pt in [p0, p1, p2, p0, p2, p3]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(pt)
	var ring := MeshInstance3D.new()
	ring.name = "ClueBeacon_" + id
	ring.mesh = tool.commit()
	ring.material_override = mat
	ring.position = Vector3(0.0, 0.012, 0.0)
	parent_node.add_child(ring)
	_clue_rings[id] = ring


func _connect_ui() -> void:
	%Title.text = copy.title
	%TabWang.text = copy.stages.wang
	%TabCamphor.text = copy.stages.camphor
	%Back.text = copy.back_default if String(entry.get("back", "")).is_empty() else String(entry.back)
	%FinishReturn.text = %Back.text
	%BackWang.text = copy.buttons.back_wang
	%GoCamphor.text = copy.buttons.go_camphor
	%Back.pressed.connect(TaskLink.leave)
	%FinishReturn.pressed.connect(TaskLink.leave)
	%TabWang.pressed.connect(show_stage.bind(Stage.WANG))
	%TabCamphor.pressed.connect(show_stage.bind(Stage.CAMPHOR))
	%CamToggle.pressed.connect(toggle_wang_camera)
	%GoCamphor.pressed.connect(show_stage.bind(Stage.CAMPHOR))
	%BackWang.pressed.connect(show_stage.bind(Stage.WANG))
	%CheckIncome.pressed.connect(inspect_income)
	%CheckTerms.pressed.connect(inspect_terms)
	%PledgeButton.pressed.connect(submit_pledge)
	%SealHoldButton.button_down.connect(_start_hold.bind(&"button"))
	%SealHoldButton.button_up.connect(_end_hold.bind(&"button"))
	%CluePopupClose.pressed.connect(func() -> void: %CluePopup.hide())

	for id: String in CLUE_IDS:
		var chip := Button.new()
		chip.name = "ClueChip_" + id
		chip.theme_type_variation = &"PaperTab"
		chip.add_theme_font_size_override("font_size", 13)
		chip.pressed.connect(inspect_clue.bind(id))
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
	if done:
		camphor_phase = CamphorPhase.DONE
		_apply_sealed_layout(true)
		show_stage(Stage.CAMPHOR, true)
		_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
		_apply_camphor_poses(&"celebrate_bow", &"comfort_gesture", &"applaud_nod", &"check_charter", true)
	elif pledged and "seal" in entry.get("available", []):
		camphor_phase = CamphorPhase.CROWD_INQUIRY
		_apply_unsealed_layout()
		show_stage(Stage.CAMPHOR, true)
	elif pledged:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		show_stage(Stage.WANG, true)
		_set_beat("pledged_wait_chen")
		_apply_wang_poses(&"nod_relieved" if empathy_score >= 2 else &"think_nod", &"explain_hand", true)
	else:
		camphor_phase = CamphorPhase.LOCKED
		_apply_unsealed_layout()
		desk_cam = false
		show_stage(Stage.WANG, true)
		if stance == "refused":
			_set_beat("wang_r1_revisit_refused")
			_apply_wang_poses(&"lean_skeptical", &"comfort_gesture", true)
		else:
			_set_beat("wang_r1_open")
			_apply_wang_poses(&"idle_guarded", &"explain_hand", true)
	_refresh_ui()


func _apply_wang_poses(wang_pose: StringName, worker_pose: StringName, instant := false) -> void:
	if wang_house_rig:
		wang_house_rig.set_pose(wang_pose, instant)
	if worker_house_rig:
		worker_house_rig.set_pose(worker_pose, instant)


func _apply_camphor_poses(wang_p: StringName, worker_p: StringName, villager_p: StringName, witness_p: StringName, instant := false) -> void:
	if wang_camphor_rig:
		wang_camphor_rig.set_pose(wang_p, instant)
	if worker_camphor_rig:
		worker_camphor_rig.set_pose(worker_p, instant)
	if villager_rig:
		villager_rig.set_pose(villager_p, instant)
	if witness_rig:
		witness_rig.set_pose(witness_p, instant)


func _apply_pledge_texture(signed: bool) -> void:
	if not _pledge_mesh:
		return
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
	if _journal_tween:
		_journal_tween.kill()
	%WangJournal.position = JOURNAL_SEALED_POS + Vector3(1.5, 0.12, 0.0)
	_journal_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_journal_tween.tween_property(%CinnabarInkpad, "position", INKPAD_SEALED, 0.52)
	_journal_tween.tween_property(%CharterSeal, "position", SEAL_REST_SEALED, 0.55)
	_journal_tween.tween_property(%CharterSeal, "rotation_degrees", Vector3(0.0, 18.0, 0.0), 0.55)
	_journal_tween.tween_property(%WangJournal, "position", JOURNAL_SEALED_POS, 0.62)


func toggle_wang_camera() -> void:
	if stage != Stage.WANG:
		return
	desk_cam = not desk_cam
	if desk_cam:
		_move_camera(WANG_DESK_CAM_POS, WANG_DESK_CAM_LOOK, false)
	else:
		_move_camera(WANG_TALK_CAM_POS, WANG_TALK_CAM_LOOK, false)
	_refresh_ui()


func show_stage(target: Stage, instant := false) -> void:
	if holding:
		_cancel_hold(false)
	stage = target
	%WangHouse.visible = (stage == Stage.WANG)
	%CamphorTree.visible = (stage == Stage.CAMPHOR)
	var env: Environment = $WorldEnvironment.environment
	if env:
		env.background_color = Color(0.20, 0.17, 0.13, 1.0) if stage == Stage.WANG else Color(0.76, 0.80, 0.77, 1.0)
	%CluePopup.hide()
	entry = TaskLink.entry(TASK)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	var can_seal: bool = "seal" in entry.get("available", [])
	if stage == Stage.WANG:
		if desk_cam:
			_move_camera(WANG_DESK_CAM_POS, WANG_DESK_CAM_LOOK, instant)
		else:
			_move_camera(WANG_TALK_CAM_POS, WANG_TALK_CAM_LOOK, instant)
		if done:
			wang_phase = WangPhase.PLEDGED
			_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
			_apply_wang_poses(&"nod_relieved", &"comfort_gesture", instant)
		elif pledged:
			wang_phase = WangPhase.PLEDGED
			_set_beat("pledged_ready" if can_seal else "pledged_wait_chen")
			_apply_wang_poses(&"nod_relieved" if empathy_score >= 2 else &"think_nod", &"explain_hand", instant)
		else:
			_refresh_wang_beat_and_poses(instant)
	else:
		if done:
			camphor_phase = CamphorPhase.DONE
			_move_camera(SEALED_CAM_POS, SEALED_CAM_LOOK, instant)
			if _revisit:
				_set_beat("revisit_done_empathy" if empathy_score >= 2 else "revisit_done_cautious")
			else:
				_set_beat("sealed_done_empathy" if empathy_score >= 2 else "sealed_done_cautious")
			_apply_camphor_poses(&"celebrate_bow", &"comfort_gesture", &"applaud_nod", &"check_charter", instant)
		elif not pledged:
			camphor_phase = CamphorPhase.LOCKED
			_move_camera(CAMPHOR_CROWD_CAM_POS, CAMPHOR_CROWD_CAM_LOOK, instant)
			_set_beat("camphor_need_pledge")
			_apply_camphor_poses(&"idle_guarded", &"explain_hand", &"watch_curious", &"check_charter", instant)
		elif not can_seal:
			camphor_phase = CamphorPhase.LOCKED
			_move_camera(CAMPHOR_CROWD_CAM_POS, CAMPHOR_CROWD_CAM_LOOK, instant)
			_set_beat("camphor_wait_chen")
			_apply_camphor_poses(&"think_nod", &"explain_hand", &"watch_curious", &"check_charter", instant)
		else:
			if camphor_phase == CamphorPhase.LOCKED:
				camphor_phase = CamphorPhase.CROWD_INQUIRY
			if camphor_phase == CamphorPhase.CROWD_INQUIRY:
				_move_camera(CAMPHOR_CROWD_CAM_POS, CAMPHOR_CROWD_CAM_LOOK, instant)
				_set_beat("camphor_crowd_inquiry")
				_apply_camphor_poses(&"think_nod", &"explain_hand", &"watch_curious", &"check_charter", instant)
			else:
				_move_camera(CAMPHOR_SEAL_CAM_POS, CAMPHOR_SEAL_CAM_LOOK, instant)
				_set_beat("camphor_ready")
				_apply_camphor_poses(&"lean_watch", &"lean_watch", &"watch_curious", &"check_charter", instant)
	if not instant:
		_play_sfx(%SfxPaper)
	_refresh_ui()


func _refresh_wang_beat_and_poses(instant := false) -> void:
	match wang_phase:
		WangPhase.R1_OPEN:
			var refused_before := String(entry.get("record", {}).get("stance", "")) == "refused"
			_set_beat("wang_r1_revisit_refused" if refused_before else "wang_r1_open")
			_apply_wang_poses(&"lean_skeptical" if refused_before else &"idle_guarded", &"explain_hand", instant)
		WangPhase.R2_CONCERN:
			_set_beat("wang_r2_concern")
			_apply_wang_poses(&"think_nod", &"explain_hand", instant)
		WangPhase.R2_TENSE:
			_set_beat("wang_r2_tense")
			_apply_wang_poses(&"lean_skeptical", &"comfort_gesture", instant)
		WangPhase.R3_DECISION:
			_set_beat("wang_r3_decision")
			_apply_wang_poses(&"think_nod" if empathy_score < 2 else &"nod_relieved", &"explain_hand", instant)
		WangPhase.R3_BRINK:
			_set_beat("wang_r3_brink")
			_apply_wang_poses(&"lean_skeptical", &"comfort_gesture", instant)
		WangPhase.REFUSED:
			_set_beat("wang_refused")
			_apply_wang_poses(&"refuse_close", &"comfort_gesture", instant)
		WangPhase.DESK_CHECK:
			if checked_income and checked_terms:
				_set_beat("wang_terms_checked")
			elif checked_income:
				_set_beat("wang_income_checked")
			else:
				_set_beat("wang_desk_ready_empathy" if empathy_score >= 2 else "wang_desk_ready_cautious")
			_apply_wang_poses(&"nod_relieved" if empathy_score >= 2 else &"point_ledger", &"explain_hand", instant)


func inspect_clue(id: String) -> void:
	if stage != Stage.WANG or not copy.clues.has(id):
		return
	var clue: Dictionary = copy.clues[id]
	var first_time := not discovered_clues.has(id)
	discovered_clues[id] = true
	if _clue_rings.has(id):
		_clue_rings[id].visible = false
	%CluePopupTitle.text = String(clue.title)
	%CluePopupDetail.text = String(clue.detail)
	%CluePopupInsight.text = String(clue.insight)
	%CluePopup.show()
	_play_sfx(%SfxPaper)
	if first_time and wang_phase in [WangPhase.R1_OPEN, WangPhase.R2_CONCERN, WangPhase.R2_TENSE, WangPhase.R3_DECISION, WangPhase.R3_BRINK]:
		_apply_wang_poses(&"think_nod" if wang_phase != WangPhase.R2_TENSE else &"idle_guarded", &"explain_hand", false)
	_refresh_ui()


func choose_dialogue(choice_id: String) -> void:
	_play_sfx(%SfxPaper)
	%CluePopup.hide()
	if stage == Stage.WANG:
		match choice_id:
			"r1_empathy":
				empathy_score = mini(3, empathy_score + 1)
				patience += 1
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				_apply_wang_poses(&"think_nod", &"explain_hand")
			"r1_ledger":
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				_apply_wang_poses(&"point_ledger", &"explain_hand")
			"r1_push":
				patience -= 1
				wang_phase = WangPhase.R2_TENSE
				_set_beat("wang_r2_tense")
				_apply_wang_poses(&"lean_skeptical", &"comfort_gesture")
			"r2_tuition", "r2_billhook":
				empathy_score = mini(3, empathy_score + 1)
				patience += 1
				wang_phase = WangPhase.R3_DECISION
				_set_beat("wang_r3_decision")
				_apply_wang_poses(&"nod_relieved", &"explain_hand")
			"r2_terms":
				wang_phase = WangPhase.R3_DECISION
				_set_beat("wang_r3_decision")
				_apply_wang_poses(&"think_nod", &"explain_hand")
			"r2_push":
				patience -= 1
				if patience <= -2:
					_trigger_refusal()
					return
				wang_phase = WangPhase.R3_BRINK
				_set_beat("wang_r3_brink")
				_apply_wang_poses(&"lean_skeptical", &"comfort_gesture")
			"r3_empathy":
				empathy_score = mini(3, empathy_score + 1)
				wang_phase = WangPhase.DESK_CHECK
				desk_cam = true
				_move_camera(WANG_DESK_CAM_POS, WANG_DESK_CAM_LOOK, false)
				_set_beat("wang_desk_ready_empathy")
				_apply_wang_poses(&"nod_relieved", &"comfort_gesture")
			"r3_cautious":
				wang_phase = WangPhase.DESK_CHECK
				desk_cam = true
				_move_camera(WANG_DESK_CAM_POS, WANG_DESK_CAM_LOOK, false)
				_set_beat("wang_desk_ready_empathy" if empathy_score >= 2 else "wang_desk_ready_cautious")
				_apply_wang_poses(&"point_ledger", &"explain_hand")
			"r3_apologize":
				patience = 0
				wang_phase = WangPhase.R2_CONCERN
				_set_beat("wang_r2_concern")
				_apply_wang_poses(&"idle_guarded", &"comfort_gesture")
			"r3_insist":
				_trigger_refusal()
				return
			"refuse_retry":
				patience = 0
				wang_phase = WangPhase.R1_OPEN
				desk_cam = false
				_move_camera(WANG_TALK_CAM_POS, WANG_TALK_CAM_LOOK, false)
				_set_beat("wang_r1_revisit_refused")
				_apply_wang_poses(&"idle_guarded", &"comfort_gesture")
			"refuse_leave":
				TaskLink.leave()
				return
	else:
		match choice_id:
			"camphor_invite_wang":
				empathy_score = maxi(empathy_score, 3)
				camphor_phase = CamphorPhase.SEAL_READY
				_move_camera(CAMPHOR_SEAL_CAM_POS, CAMPHOR_SEAL_CAM_LOOK, false)
				_set_beat("camphor_wang_speaks")
				_apply_camphor_poses(&"stand_talk", &"comfort_gesture", &"applaud_nod", &"check_charter")
			"camphor_worker_read":
				camphor_phase = CamphorPhase.SEAL_READY
				_move_camera(CAMPHOR_SEAL_CAM_POS, CAMPHOR_SEAL_CAM_LOOK, false)
				_set_beat("camphor_worker_reads")
				_apply_camphor_poses(&"lean_watch", &"explain_hand", &"watch_curious", &"check_charter")
	_refresh_ui()


func _trigger_refusal() -> void:
	wang_phase = WangPhase.REFUSED
	desk_cam = false
	_move_camera(WANG_TALK_CAM_POS, WANG_TALK_CAM_LOOK, false)
	_play_sfx(%SfxCancel)
	TaskLink.submit("refuse")
	entry = TaskLink.entry(TASK)
	_set_beat("wang_refused")
	_apply_wang_poses(&"refuse_close", &"comfort_gesture")
	_refresh_ui()


func _move_camera(pos: Vector3, look: Vector3, instant: bool) -> void:
	_cam_target_pos = pos
	_cam_target_look = look
	_apply_camera_pose(instant)


func _fit_viewport() -> void:
	_apply_camera_pose(true)


func _apply_camera_pose(instant: bool) -> void:
	if not is_node_ready():
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var zoom := 1.0 if aspect >= 1.55 else clampf(1.55 / maxf(aspect, 0.55), 1.0, 2.05)
	var adjusted_pos := _cam_target_look + (_cam_target_pos - _cam_target_look) * zoom
	var target_xform := Transform3D(Basis.IDENTITY, adjusted_pos).looking_at(_cam_target_look, Vector3.UP)
	if _cam_tween:
		_cam_tween.kill()
		_cam_tween = null
	if instant or EntryPreferences.reduced_motion:
		%Camera3D.global_transform = target_xform
	else:
		_cam_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_cam_tween.tween_property(%Camera3D, "global_transform", target_xform, 0.45)


func inspect_income() -> void:
	if stage != Stage.WANG:
		return
	checked_income = true
	_clack_abacus()
	_apply_wang_poses(&"point_ledger", &"explain_hand")
	if wang_phase == WangPhase.DESK_CHECK and not bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("wang_terms_checked" if checked_terms else "wang_income_checked")
	_refresh_ui()


func inspect_terms() -> void:
	if stage != Stage.WANG:
		return
	checked_terms = true
	_play_sfx(%SfxPaper)
	_clack_abacus()
	_apply_wang_poses(&"think_nod", &"explain_hand")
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
	_animate_brush_sign()
	_play_sfx(%SfxBrush)
	_apply_wang_poses(&"nod_relieved" if empathy_score >= 2 else &"think_nod", &"comfort_gesture")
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
	if stage != Stage.CAMPHOR or _stamp_anim or camphor_phase != CamphorPhase.SEAL_READY:
		return
	entry = TaskLink.entry(TASK)
	if bool(entry.get("record", {}).get("done", false)):
		return
	if not ("seal" in entry.get("available", [])):
		if not bool(entry.get("record", {}).get("pledged", false)):
			_set_beat("camphor_need_pledge")
		else:
			_set_beat("camphor_wait_chen")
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
	_apply_camphor_poses(&"lean_watch", &"lean_watch", &"lean_watch", &"check_charter")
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
		_apply_camphor_poses(&"think_nod", &"comfort_gesture", &"watch_curious", &"check_charter")
		_set_beat("camphor_early_release")
	_refresh_ui()


func _process(delta: float) -> void:
	if stage == Stage.WANG:
		if wang_house_rig:
			wang_house_rig.tick(delta)
		if worker_house_rig:
			worker_house_rig.tick(delta)
		if not EntryPreferences.reduced_motion:
			_clue_pulse_t += delta
			var a := 0.42 + 0.34 * (0.5 + 0.5 * sin(_clue_pulse_t * 3.0))
			for id: String in _clue_rings:
				var ring: MeshInstance3D = _clue_rings[id]
				if ring.visible and ring.material_override is StandardMaterial3D:
					(ring.material_override as StandardMaterial3D).albedo_color.a = a
	else:
		if wang_camphor_rig:
			wang_camphor_rig.tick(delta)
		if worker_camphor_rig:
			worker_camphor_rig.tick(delta)
		if villager_rig:
			villager_rig.tick(delta)
		if witness_rig:
			witness_rig.tick(delta)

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


func _seal_pad_world() -> Vector3:
	if _seal_mark:
		return _seal_mark.global_position
	return %CharterScroll.to_global(Vector3(0.97, 0.024, 0.74))


func _pose_seal_hold(t: float) -> void:
	var pad: Vector3 = %CamphorTree.to_local(_seal_pad_world())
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
	_move_camera(SEALED_CAM_POS, SEALED_CAM_LOOK, false)
	_apply_camphor_poses(&"celebrate_bow", &"comfort_gesture", &"applaud_nod", &"check_charter")
	_set_beat("sealed_done_empathy" if empathy_score >= 2 else "sealed_done_cautious")
	_stamp_anim = false
	_refresh_ui()


func _rebuild_choices() -> void:
	for child in %ChoiceBox.get_children():
		child.queue_free()
	_choice_buttons.clear()
	var options: Array[Dictionary] = []
	if stage == Stage.WANG:
		match wang_phase:
			WangPhase.R1_OPEN:
				if discovered_clues.has("water_notice") or discovered_clues.has("herbicide"):
					options.append({"id": "r1_empathy", "empathy": true, "text": "【洞察】您茶盏下压着水质告示，药桶也写了少打半遍——您心里早就护着这口水"})
				options.append({"id": "r1_ledger", "empathy": false, "text": "先摊开竹林近三年收支账，我们把细账算清再谈"})
				options.append({"id": "r1_push", "empathy": false, "text": "水库都Ⅳ类了，这是全村环保大事，您带头签字配合一下吧"})
			WangPhase.R2_CONCERN, WangPhase.R2_TENSE:
				if discovered_clues.has("tuition"):
					options.append({"id": "r2_tuition", "empathy": true, "text": "【洞察】开春要交孙女 1600 元寄宿学费，契约按年发保底补偿先兜住现钱"})
				if discovered_clues.has("billhook"):
					options.append({"id": "r2_billhook", "empathy": true, "text": "【洞察】看您那把旧砍刀就知竹山是命根——只托经营权，林权证仍在王家"})
				options.append({"id": "r2_terms", "empathy": false, "text": "条款写明了林地承包经营权委托，按年给不低于原收益的生态补偿"})
				options.append({"id": "r2_push", "empathy": false, "text": "别总盯着眼下这点小钱，大局为重，先把意向单签了"})
			WangPhase.R3_DECISION:
				if discovered_clues.has("herbicide") or discovered_clues.has("water_notice"):
					options.append({"id": "r3_empathy", "empathy": true, "text": "【洞察】停药除草有老陈落实工钱，咱到老樟树下当着乡亲和公益信托一起立契"})
				options.append({"id": "r3_cautious", "empathy": false, "text": "我们先把桌上账本和条款核清，您先按规矩留一份试点意向单"})
			WangPhase.R3_BRINK:
				options.append({"id": "r3_apologize", "empathy": true, "text": "对不住，是我太急了。您先喝口茶，咱们把屋里难处和账本再细看一遍"})
				options.append({"id": "r3_insist", "empathy": false, "text": "别的村都这么推，您就别再拖着了，今天把意向签了吧"})
			WangPhase.REFUSED:
				options.append({"id": "refuse_retry", "empathy": true, "text": copy.buttons.retry_after_refusal})
				options.append({"id": "refuse_leave", "empathy": false, "text": copy.buttons.leave_after_refusal})
	elif stage == Stage.CAMPHOR and camphor_phase == CamphorPhase.CROWD_INQUIRY:
		if empathy_score >= 2:
			options.append({"id": "camphor_invite_wang", "empathy": true, "text": "【推心置腹】请王康云叔自己跟乡亲们说说，为何愿意带头签下第一印"})
		options.append({"id": "camphor_worker_read", "empathy": false, "text": "由驻村人员宣读委托经营权与保底补偿条款，随后落印"})

	%ChoiceBox.visible = not options.is_empty()
	for opt: Dictionary in options:
		var btn := Button.new()
		btn.name = "Choice_" + String(opt.id)
		btn.text = String(opt.text)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 14)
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

	var clarity := int(prog.get("clarity", 20))
	var warmth := int(prog.get("warmth", -1))
	var tokens := int(prog.get("tokens", 0))
	var vetoes := int(prog.get("vetoes", 0))
	var water_tier := 0 if clarity <= 30 else (1 if clarity <= 60 else (2 if clarity <= 85 else 3))
	%WaterLabel.text = copy.meters.water % [clarity, copy.meters.water_classes[water_tier]]
	%WarmthLabel.text = copy.meters.warmth_pending if warmth < 0 else (copy.meters.warmth % warmth)
	%FundLabel.text = copy.meters.fund % tokens
	%VetoesLabel.text = copy.meters.vetoes % vetoes

	%TabWang.disabled = (stage == Stage.WANG)
	%TabCamphor.disabled = (stage == Stage.CAMPHOR)
	%CamToggle.visible = (stage == Stage.WANG)
	%CamToggle.text = copy.camera_toggle.desk if desk_cam else copy.camera_toggle.talk

	%ClueStripMargin.visible = (stage == Stage.WANG)
	%ClueCount.text = "屋中线索 %d/4：" % discovered_clues.size()
	for id: String in CLUE_IDS:
		var chip: Button = _clue_chips[id]
		var found := discovered_clues.has(id)
		chip.text = ("%s %s" % ["✓" if found else "○", String(copy.clues[id].label)])
		if _clue_rings.has(id):
			_clue_rings[id].visible = (not found and stage == Stage.WANG and not bool(rec.get("done", false)))

	var emp_text := "体谅之心：推心置腹（签约烟火 +6）" if empathy_score >= 2 else ("体谅之心：渐生信任（%d/2）" % empathy_score if empathy_score == 1 else ("体谅之心：话不投机" if wang_phase == WangPhase.REFUSED else "体谅之心：初访戒备"))
	%EmpathyText.text = emp_text

	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	%JournalBadge.visible = done
	if done:
		%JournalBadge.text = copy.journal_banner

	_rebuild_choices()

	%WangActions.visible = (stage == Stage.WANG and wang_phase in [WangPhase.DESK_CHECK, WangPhase.PLEDGED])
	%CamphorActions.visible = (stage == Stage.CAMPHOR and camphor_phase != CamphorPhase.CROWD_INQUIRY)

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

	if done:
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
	if event is InputEventKey:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if %CluePopup.visible:
				%CluePopup.hide()
			elif holding:
				_cancel_hold(true)
			else:
				TaskLink.leave()
			return
		if stage == Stage.CAMPHOR and camphor_phase == CamphorPhase.SEAL_READY and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
			if event.pressed and not event.echo:
				get_viewport().set_input_as_handled()
				_start_hold(&"keyboard")
			elif not event.pressed:
				get_viewport().set_input_as_handled()
				_end_hold(&"keyboard")
			return
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_handle_world_press(event.position, &"mouse")
		else:
			_end_hold(&"mouse")
	elif event is InputEventScreenTouch:
		if event.pressed and _touch_id == -1:
			_touch_id = event.index
			_handle_world_press(event.position, &"touch")
		elif not event.pressed and _touch_id == event.index:
			_touch_id = -1
			_end_hold(&"touch")


func _handle_world_press(point: Vector2, source: StringName) -> void:
	var hit := _hit_3d(point)
	if stage == Stage.WANG:
		match hit:
			&"clue_herbicide":
				inspect_clue("herbicide")
			&"clue_billhook":
				inspect_clue("billhook")
			&"clue_tuition":
				inspect_clue("tuition")
			&"clue_water_notice":
				inspect_clue("water_notice")
			&"income":
				inspect_income()
			&"terms":
				inspect_terms()
			&"abacus":
				_clack_abacus()
			&"pledge":
				if bool(entry.get("record", {}).get("pledged", false)):
					show_stage(Stage.CAMPHOR)
				elif wang_phase == WangPhase.DESK_CHECK:
					submit_pledge()
	else:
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


func _hit_3d(point: Vector2) -> StringName:
	if stage == Stage.WANG:
		if Geometry2D.is_point_in_polygon(point, _project_quad(%ClueHerbicideBasket, 0.45, 0.45, Vector3(0.0, 0.16, 0.0))):
			return &"clue_herbicide"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%ClueBillhookVest, 0.48, 0.42, Vector3(0.0, 0.08, 0.0))):
			return &"clue_billhook"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%ClueTuitionSlip, 0.45, 0.52, Vector3(0.0, 0.03, 0.0))):
			return &"clue_tuition"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%ClueWaterNotice, 0.42, 0.48, Vector3(0.0, 0.03, 0.0))):
			return &"clue_water_notice"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(-0.63, 0.14, 0.0))):
			return &"income"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(0.63, 0.14, 0.0))):
			return &"terms"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%PledgeSlip, 0.60, 0.80, Vector3(0.0, 0.02, 0.0))):
			return &"pledge"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%WoodenAbacus, 0.64, 0.38, Vector3(0.0, 0.06, 0.0))):
			return &"abacus"
	else:
		if Geometry2D.is_point_in_polygon(point, _project_quad(%CharterSeal, 0.36, 0.36, Vector3(0.0, 0.25, 0.0))):
			return &"seal"
		if _seal_mark and Geometry2D.is_point_in_polygon(point, _project_quad(_seal_mark, 0.36, 0.36, Vector3.ZERO)):
			return &"seal"
	return &""


## Helper for automated tests to click/hold exact 3D props and dialogue choices on screen.
func screen_point(target: String) -> Vector2:
	if _choice_buttons.has(target) and is_instance_valid(_choice_buttons[target]):
		return (_choice_buttons[target] as Button).get_global_rect().get_center()
	match target:
		"clue_herbicide":
			return %Camera3D.unproject_position(%ClueHerbicideBasket.to_global(Vector3(0.0, 0.16, 0.0)))
		"clue_billhook":
			return %Camera3D.unproject_position(%ClueBillhookVest.to_global(Vector3(0.0, 0.08, 0.0)))
		"clue_tuition":
			return %Camera3D.unproject_position(%ClueTuitionSlip.to_global(Vector3(0.0, 0.03, 0.0)))
		"clue_water_notice":
			return %Camera3D.unproject_position(%ClueWaterNotice.to_global(Vector3(0.0, 0.03, 0.0)))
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
