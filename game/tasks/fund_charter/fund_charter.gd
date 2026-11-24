extends Node3D
## Task 3 (fund_charter): Wang family bamboo delegation visit and camphor-tree sealing.
## Communicates exclusively through TaskLink and swaps Wang's house / Camphor tree by showing/hiding nodes.

enum Stage { WANG, CAMPHOR }

const TASK := "fund_charter"
const CONTENT_PATH := "res://tasks/fund_charter/content.json"
const PLEDGE_BLANK_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_blank.webp")
const PLEDGE_SIGNED_TEX := preload("res://tasks/fund_charter/assets/textures/pledge_slip_signed.webp")
const LEDGER_TEX := preload("res://tasks/fund_charter/assets/textures/wang_ledger_pages.webp")
const CHARTER_TEX := preload("res://tasks/fund_charter/assets/textures/charter_scroll.webp")
const JOURNAL_TEX := preload("res://tasks/fund_charter/assets/textures/wang_journal_sheet.webp")
const SEAL_STAMP_TEX := preload("res://tasks/fund_charter/assets/textures/charter_seal_stamp.webp")

const HOLD_SECONDS := 1.15
const WANG_CAM_POS := Vector3(0.14, 4.05, 1.82)
const WANG_CAM_LOOK := Vector3(0.14, 0.06, -0.34)
const CAMPHOR_CAM_POS := Vector3(0.16, 4.08, 1.78)
const CAMPHOR_CAM_LOOK := Vector3(0.16, 0.06, -0.18)
const SEALED_CAM_POS := Vector3(0.50, 4.42, 1.86)
const SEALED_CAM_LOOK := Vector3(0.50, 0.06, -0.18)

const SEAL_REST_UNSEALED := Vector3(1.82, 0.13, 0.16)
const SEAL_REST_SEALED := Vector3(1.76, 0.0, 0.80)
const INKPAD_UNSEALED := Vector3(1.82, 0.0, 0.16)
const INKPAD_SEALED := Vector3(2.42, 0.0, 0.78)
const JOURNAL_SEALED_POS := Vector3(2.02, 0.01, -0.44)

var entry: Dictionary = {}
var copy: Dictionary = {}
var stage := Stage.WANG
var checked_income := false
var checked_terms := false
var hold_progress := 0.0
var holding := false
var early_release_count := 0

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
var _cam_target_pos := WANG_CAM_POS
var _cam_target_look := WANG_CAM_LOOK
var _cam_tween: Tween
var _journal_tween: Tween
var _charge_tick := 0.0
var _revisit := false


func _ready() -> void:
	copy = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)
	_revisit = bool(entry.get("record", {}).get("done", false))
	_setup_props()
	_connect_ui()
	_restore_from_entry()
	_fit_viewport()
	get_viewport().size_changed.connect(_fit_viewport)
	if DisplayServer.get_name() != "headless":
		%Ambience.play()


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
	%GoCamphor.pressed.connect(show_stage.bind(Stage.CAMPHOR))
	%BackWang.pressed.connect(show_stage.bind(Stage.WANG))
	%CheckIncome.pressed.connect(inspect_income)
	%CheckTerms.pressed.connect(inspect_terms)
	%PledgeButton.pressed.connect(submit_pledge)
	%SealHoldButton.button_down.connect(_start_hold.bind(&"button"))
	%SealHoldButton.button_up.connect(_end_hold.bind(&"button"))


func _restore_from_entry() -> void:
	var rec: Dictionary = entry.get("record", {})
	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	if pledged:
		checked_income = true
		checked_terms = true
	_apply_pledge_texture(pledged)
	if done:
		_apply_sealed_layout(true)
		show_stage(Stage.CAMPHOR, true)
		_set_beat("revisit_done")
	elif pledged and "seal" in entry.get("available", []):
		_apply_unsealed_layout()
		show_stage(Stage.CAMPHOR, true)
		_set_beat("camphor_ready")
	elif pledged:
		_apply_unsealed_layout()
		show_stage(Stage.WANG, true)
		_set_beat("pledged_wait_chen")
	else:
		_apply_unsealed_layout()
		show_stage(Stage.WANG, true)
		_set_beat("wang_intro")
	_refresh_ui()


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


func show_stage(target: Stage, instant := false) -> void:
	if holding:
		_cancel_hold(false)
	stage = target
	%WangHouse.visible = (stage == Stage.WANG)
	%CamphorTree.visible = (stage == Stage.CAMPHOR)
	var done := bool(entry.get("record", {}).get("done", false))
	var pledged := bool(entry.get("record", {}).get("pledged", false))
	if stage == Stage.WANG:
		_move_camera(WANG_CAM_POS, WANG_CAM_LOOK, instant)
		if done:
			_set_beat("revisit_done")
		elif pledged:
			_set_beat("pledged_ready" if "seal" in entry.get("available", []) else "pledged_wait_chen")
		elif checked_income and checked_terms:
			_set_beat("wang_terms_checked")
		elif checked_income:
			_set_beat("wang_income_checked")
		else:
			_set_beat("wang_intro")
	else:
		if done:
			_move_camera(SEALED_CAM_POS, SEALED_CAM_LOOK, instant)
			_set_beat("revisit_done" if _revisit else "sealed_done")
		else:
			_move_camera(CAMPHOR_CAM_POS, CAMPHOR_CAM_LOOK, instant)
			if not pledged:
				_set_beat("camphor_need_pledge")
			elif "seal" in entry.get("available", []):
				_set_beat("camphor_ready")
			else:
				_set_beat("camphor_wait_chen")
	if not instant:
		_play_sfx(%SfxPaper)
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
	# Pull camera cleanly back on tall/narrow Web or mobile windows so full desk stays visible.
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
		_cam_tween.tween_property(%Camera3D, "global_transform", target_xform, 0.42)


func inspect_income() -> void:
	if stage != Stage.WANG:
		return
	checked_income = true
	_clack_abacus()
	if not bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("wang_terms_checked" if checked_terms else "wang_income_checked")
	_refresh_ui()


func inspect_terms() -> void:
	if stage != Stage.WANG:
		return
	checked_terms = true
	_play_sfx(%SfxPaper)
	_clack_abacus()
	if not bool(entry.get("record", {}).get("pledged", false)):
		_set_beat("wang_terms_checked" if checked_income else "wang_income_checked")
	_refresh_ui()


func submit_pledge() -> bool:
	entry = TaskLink.entry(TASK)
	if bool(entry.get("record", {}).get("pledged", false)):
		return false
	if not (checked_income and checked_terms):
		_set_beat("wang_need_checks")
		_play_sfx(%SfxCancel)
		return false
	if not ("pledge" in entry.get("available", [])):
		return false
	if not TaskLink.submit("pledge"):
		return false
	entry = TaskLink.entry(TASK)
	_apply_pledge_texture(true)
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
	if stage != Stage.CAMPHOR or _stamp_anim:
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
		_set_beat("camphor_early_release")
	_refresh_ui()


func _process(delta: float) -> void:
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
	if not TaskLink.submit("seal"):
		_stamp_anim = false
		_cancel_hold(true)
		return
	entry = TaskLink.entry(TASK)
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
	_set_beat("sealed_done")
	_stamp_anim = false
	_refresh_ui()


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

	var pledged := bool(rec.get("pledged", false))
	var done := bool(rec.get("done", false))
	%JournalBadge.visible = done
	if done:
		%JournalBadge.text = copy.journal_banner

	%WangActions.visible = (stage == Stage.WANG)
	%CamphorActions.visible = (stage == Stage.CAMPHOR)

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
		var can_seal := "seal" in avail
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
		%Hint.text = (copy.charter_material_note % tokens) + "\n" + opt_note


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
			if holding:
				_cancel_hold(true)
			else:
				TaskLink.leave()
			return
		if stage == Stage.CAMPHOR and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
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
	else:
		if hit == &"seal":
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
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(-0.63, 0.14, 0.0))):
			return &"income"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%BambooLedger, 0.62, 0.88, Vector3(0.63, 0.14, 0.0))):
			return &"terms"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%PledgeSlip, 0.60, 0.80, Vector3(0.0, 0.02, 0.0))):
			return &"pledge"
		if Geometry2D.is_point_in_polygon(point, _project_quad(%WoodenAbacus, 0.64, 0.38, Vector3(0.0, 0.06, 0.0))):
			return &"abacus"
	else:
		if Geometry2D.is_point_in_polygon(point, _project_quad(%CharterSeal, 0.34, 0.34, Vector3(0.0, 0.25, 0.0))):
			return &"seal"
		if _seal_mark and Geometry2D.is_point_in_polygon(point, _project_quad(_seal_mark, 0.34, 0.34, Vector3.ZERO)):
			return &"seal"
	return &""


## Helper for automated tests to click/hold exact 3D props on screen.
func screen_point(target: String) -> Vector2:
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
