extends Node3D
## Task 04 (shanshui_ledger) — Old Cultural Hall first public Shanshui Fund ledger.
## Built entirely on the shared Multi-AI Task Kit:
## FieldRoamController, FieldNpcRig, FieldDialogueOverlay, FieldTopRightActions,
## FieldMeterStrip, FieldJournalDrawer, FieldHoldSealDock, FieldAudio, FieldPropKit.

const TASK := "shanshui_ledger"
const CONTENT_PATH := "res://tasks/shanshui_ledger/content.json"
const ASSET_DIR := "res://tasks/shanshui_ledger/assets/"

const DESK_Y := 1.14
const SEAL_REST_POS := Vector3(1.00, 1.14, -1.44)
const SEAL_TARGET_POS := Vector3(0.79, 1.175, -1.53)

const SLOT_POSITIONS := {
	"bamboo": Vector3(-0.82, DESK_Y + 0.011, -1.81),
	"creek": Vector3(-0.34, DESK_Y + 0.011, -1.81),
	"wages": Vector3(-0.58, DESK_Y + 0.011, -1.52),
}
const TRAY_POSITIONS := {
	"wang": Vector3(-0.34, DESK_Y + 0.008, -1.27),
	"sample": Vector3(-0.02, DESK_Y + 0.008, -1.27),
	"chen": Vector3(0.30, DESK_Y + 0.008, -1.27),
}
const DOC_TEXTURES := {
	"wang": "doc_wang_charter.webp",
	"sample": "doc_sample_sheet.webp",
	"chen": "doc_chen_accounts.webp",
}

@onready var stage_hall: Node3D = $Stage/HallStage
@onready var accountant_node: Node3D = $Stage/Accountant
@onready var trust_node: Node3D = $Stage/TrustRep
@onready var villager_node: Node3D = $Stage/VillagerGuest
@onready var seal_node: Node3D = $Stage/VillageSeal
@onready var targets_node: Node3D = $Stage/Targets
@onready var desk_props: Node3D = $Stage/DeskProps
@onready var player: Fieldworker = $Fieldworker
@onready var cam: Camera3D = $Camera3D
@onready var roam: FieldRoamController = $Roam
@onready var world_pins: Control = $HudLayer/HUD/WorldPins
@onready var interaction_hud: FieldInteractionHUD = $HudLayer/HUD/InteractionHUD
@onready var meter_strip: FieldMeterStrip = $HudLayer/HUD/MeterStrip
@onready var top_actions: FieldTopRightActions = $HudLayer/HUD/TopRightActions
@onready var journal: FieldJournalDrawer = $HudLayer/HUD/JournalDrawer
@onready var seal_dock: FieldHoldSealDock = $HudLayer/HUD/HoldSealDock
@onready var dialogue: FieldDialogueOverlay = $HudLayer/HUD/DialogueOverlay

var content: Dictionary = {}
var entry: Dictionary = {}

var _accountant_rig: FieldNpcRig
var _trust_rig: FieldNpcRig
var _villager_rig: FieldNpcRig
var _ambience: AudioStreamPlayer
var _sfx_paper: AudioStreamPlayer
var _sfx_stamp: AudioStreamPlayer

var _notice_mesh: MeshInstance3D
var _ledger_mesh: MeshInstance3D
var _flow_line: MeshInstance3D
var _seal_ring: MeshInstance3D
var _doc_meshes: Dictionary = {}
var _slot_highlights: Dictionary = {}
var _check_marks: Dictionary = {}

var _placed_docs: Dictionary = {"wang": false, "sample": false, "chen": false}
var _selected_doc := ""
var _checked_items: Dictionary = {"donor": false, "account": false, "amount": false, "purpose": false}
var _seal_progress := 0.0
var _wrong_flash_timer := 0.0
var _wrong_doc := ""
var _flow_reveal := 0.0


func _ready() -> void:
	content = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	entry = TaskLink.entry(TASK)

	_apply_shared_hall_materials()
	_normalize_seal_scale()
	_build_3d_papers_and_props()
	_setup_npcs_and_audio()
	_setup_hud_and_roam()
	_restore_from_entry()
	_refresh_all()

	# Opening doorway greet when freshly entering courtyard.
	var dlg: Dictionary = content.dialogue
	if not bool(entry.get("record", {}).get("done", false)):
		dialogue.show_beat(
			String(dlg.opening_speaker),
			String(dlg.opening_text),
			[],
			{"hint": String(dlg.opening_hint), "show_continue": true, "continue_label": "按 F 或点击收起，走近礼堂"}
		)


func _apply_shared_hall_materials() -> void:
	var bindings := {
		"HallBrick": FieldPropKit.qingshan_pbr("brick", Color(0.95, 0.88, 0.84), 0.91, Vector3(0.42, 0.42, 0.42), true),
		"HallPlaster": FieldPropKit.qingshan_pbr("plaster", Color(0.94, 0.91, 0.85), 0.94, Vector3(0.35, 0.35, 0.35), true),
		"HallRoof": FieldPropKit.qingshan_pbr("roof", Color(0.76, 0.78, 0.80), 0.88, Vector3(0.55, 0.55, 0.55), true),
		"HallStone": FieldPropKit.qingshan_pbr("stone", Color(0.86, 0.85, 0.82), 0.92, Vector3(0.48, 0.48, 0.48), true),
		"HallTimber": FieldPropKit.qingshan_pbr("timber", Color(0.76, 0.64, 0.52), 0.86, Vector3(0.55, 0.55, 0.55), true),
		"HallDeskWood": FieldPropKit.qingshan_pbr("timber", Color(0.82, 0.68, 0.52), 0.80, Vector3(0.75, 0.75, 0.75), true),
		"CourtyardApron": FieldPropKit.qingshan_pbr("paving", Color(0.92, 0.88, 0.82), 0.94, Vector3(0.42, 0.42, 0.42), true),
		"HillsideGround": FieldPropKit.qingshan_pbr("forest", Color(0.82, 0.88, 0.74), 0.96, Vector3(0.22, 0.22, 0.22), true),
	}
	for mesh_name: String in bindings:
		var mi := stage_hall.find_child(mesh_name, true, false) as MeshInstance3D
		if mi:
			mi.material_override = bindings[mesh_name]
			if mesh_name == "CourtyardApron":
				mi.position.y += 0.025


func _normalize_seal_scale() -> void:
	if seal_node == null:
		return
	var combined := AABB()
	var has_mesh := false
	for child in seal_node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var b := mi.get_aabb()
		combined = b if not has_mesh else combined.merge(b)
		has_mesh = true
	if has_mesh and combined.size.y > 0.001:
		var s := 0.145 / combined.size.y
		seal_node.scale = Vector3(s, s, s)
	seal_node.position = SEAL_REST_POS


func _make_paper_plane(size: Vector2, tex_name: String, vertical := false) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var tex := load(ASSET_DIR + tex_name) as Texture2D
	mi.material_override = FieldPropKit.paper_mat(tex)
	if not vertical:
		mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	return mi


func _build_3d_papers_and_props() -> void:
	# 1. Hall Signboard 「文化礼堂」 on white concrete parapet above porch
	var sign_mi := _make_paper_plane(Vector2(3.18, 0.80), "hall_signboard.webp", true)
	sign_mi.name = "HallSignboard"
	sign_mi.position = Vector3(0.0, 3.68, 0.445)
	desk_props.add_child(sign_mi)

	# 2. Doorway Noticeboard Sheet (swaps notice_before -> notice_after when done)
	_notice_mesh = _make_paper_plane(Vector2(1.76, 1.06), "notice_before.webp", true)
	_notice_mesh.name = "NoticeboardPlate"
	_notice_mesh.position = Vector3(4.15, 1.48, 2.015)
	desk_props.add_child(_notice_mesh)

	# 3. Hand-drawn Longwu Upstream Watershed Sketch on left of ledger desk
	var sketch := _make_paper_plane(Vector2(0.98, 0.68), "watershed_sketch.webp", false)
	sketch.name = "WatershedSketch"
	sketch.position = Vector3(-0.58, DESK_Y + 0.004, -1.68)
	desk_props.add_child(sketch)

	# 4. Subtle slot selection rings on the 3 watershed zones
	for slot_id: String in SLOT_POSITIONS:
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.84, 0.30, 0.20, 0.55)
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var ring := FieldPropKit.ring_mesh(0.11, 0.132, smat, 28)
		ring.name = "SlotHighlight_" + slot_id
		ring.position = SLOT_POSITIONS[slot_id] + Vector3(0.0, 0.002, 0.0)
		ring.visible = false
		desk_props.add_child(ring)
		_slot_highlights[slot_id] = ring

	# 5. Three physical evidence documents
	for doc_id: String in DOC_TEXTURES:
		var doc_mi := _make_paper_plane(Vector2(0.24, 0.30), String(DOC_TEXTURES[doc_id]), false)
		doc_mi.name = "Doc_" + doc_id
		doc_mi.position = TRAY_POSITIONS[doc_id]
		desk_props.add_child(doc_mi)
		_doc_meshes[doc_id] = doc_mi

	# 6. Glowing watershed evidence-link path (Bamboo -> Creek -> Wages)
	_flow_line = _build_flow_ribbon()
	_flow_line.name = "WatershedFlowRibbon"
	_flow_line.visible = false
	desk_props.add_child(_flow_line)

	# 7. Open Public Ledger spread resting on LedgerCoverBase (right side of desk)
	_ledger_mesh = _make_paper_plane(Vector2(0.72, 0.50), "ledger_open_blank.webp", false)
	_ledger_mesh.name = "LedgerSpread"
	_ledger_mesh.position = Vector3(0.56, DESK_Y + 0.027, -1.70)
	desk_props.add_child(_ledger_mesh)

	# 8. Four green check-stamp dots alongside ledger verification rows
	var check_ids := ["donor", "account", "amount", "purpose"]
	for i in check_ids.size():
		var cid: String = check_ids[i]
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(0.18, 0.48, 0.28, 1.0)
		var dot := FieldPropKit.ring_mesh(0.0, 0.014, cmat, 16)
		dot.name = "LedgerCheck_" + cid
		dot.position = Vector3(0.87, DESK_Y + 0.030, -1.845 + float(i) * 0.070)
		dot.visible = false
		desk_props.add_child(dot)
		_check_marks[cid] = dot

	# 9. Vermilion 3D hold-progress ring over ledger seal target
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.78, 0.20, 0.14, 0.90)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_seal_ring = MeshInstance3D.new()
	_seal_ring.name = "SealProgressRing"
	_seal_ring.material_override = rmat
	_seal_ring.position = Vector3(SEAL_TARGET_POS.x, DESK_Y + 0.032, SEAL_TARGET_POS.z)
	_seal_ring.visible = false
	desk_props.add_child(_seal_ring)


func _build_flow_ribbon() -> MeshInstance3D:
	# Route watershed link slightly below placed sheets (DESK_Y + 0.008) so it bridges the gaps without covering text.
	var pts: Array[Vector3] = [
		Vector3(-0.70, DESK_Y + 0.008, -1.81),
		Vector3(-0.58, DESK_Y + 0.008, -1.82),
		Vector3(-0.46, DESK_Y + 0.008, -1.81),
		Vector3(-0.34, DESK_Y + 0.008, -1.66),
		Vector3(-0.46, DESK_Y + 0.008, -1.56),
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := 0.009
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := (b - a).normalized()
		var side := Vector3(-seg.z, 0.0, seg.x) * half_w
		for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = tool.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.76, 0.23, 0.16, 0.88)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


func _setup_npcs_and_audio() -> void:
	_accountant_rig = FieldNpcRig.new(accountant_node, &"seated_idle", 0.12)
	_trust_rig = FieldNpcRig.new(trust_node, &"idle", 0.42)
	_villager_rig = FieldNpcRig.new(villager_node, &"idle", 0.71)

	_ambience = FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB, "Ambience")
	_sfx_paper = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB, "PaperSfx")
	_sfx_stamp = FieldAudio.make_player(self, FieldAudio.SFX_STAMP, FieldAudio.SFX_DB, "StampSfx")
	FieldAudio.play_ambience(_ambience)


func _setup_hud_and_roam() -> void:
	top_actions.set_map_back_text(String(entry.get("back", "")))
	top_actions.escape_handler = _handle_escape
	top_actions.map_requested.connect(_leave_task)
	journal.bind_top_actions(top_actions)
	journal.shortcut_pressed.connect(func(sid: String) -> void:
		top_actions.set_journal_open(false)
		roam.approach_hotspot(sid, true)
	)

	dialogue.choice_selected.connect(_on_choice)
	dialogue.advance_requested.connect(_on_dialogue_advance)

	seal_dock.hold_duration = 1.05
	seal_dock.hold_progress_changed.connect(_on_seal_progress)
	seal_dock.hold_cancelled.connect(_on_seal_cancelled)
	seal_dock.hold_completed.connect(_on_seal_completed)

	roam.setup(player, cam, world_pins, targets_node, _ground_y, _is_walkable, Rect2i(-16, -14, 32, 32), 0.5, interaction_hud, dialogue)
	roam.hotspot_arrived.connect(_on_hotspot_arrived)
	roam.focus_changed.connect(_on_focus_changed)

	roam.register_hotspot("desk", Vector3(0.0, 1.38, -1.68), Vector2(0.0, -0.58), "礼堂公账桌", {
		"primary": true,
		"focus_eye": Vector3(0.02, 2.48, -1.16),
		"focus_look": Vector3(0.02, 0.96, -1.62),
		"focus_fov": 42.0,
	})
	roam.register_hotspot("noticeboard", Vector3(4.15, 2.28, 2.02), Vector2(4.15, 3.35), "村务宣传栏", {
		"primary": true,
		"focus_eye": Vector3(4.15, 1.58, 3.92),
		"focus_look": Vector3(4.15, 1.50, 2.02),
		"focus_fov": 40.0,
	})
	roam.register_hotspot("villager", Vector3(-1.85, 1.94, 2.08), Vector2(-0.85, 2.85), "门外竹农", {
		"focus_eye": Vector3(-0.35, 1.62, 3.35),
		"focus_look": Vector3(-1.75, 1.48, 2.08),
		"focus_fov": 42.0,
	})
	roam.register_hotspot("trust_rep", Vector3(1.62, 2.18, -1.86), Vector2(1.42, -0.62), "万向信托见证代表", {
		"focus_eye": Vector3(0.88, 1.88, -0.42),
		"focus_look": Vector3(1.58, 1.72, -1.82),
		"focus_fov": 42.0,
	})

	interaction_hud.bind_scene(
		player,
		targets_node,
		{
			"desk": "走近礼堂公账桌",
			"noticeboard": "查看门外宣传栏",
			"villager": "听门外竹农说话",
			"trust_rep": "向信托见证代表询问",
		},
		String(content.chapter),
		String(content.site_title)
	)
	interaction_hud.set_help(String(content.roam_help))
	interaction_hud.interaction_requested.connect(func(aid: StringName) -> void:
		roam.approach_hotspot(String(aid), false)
	)

	roam.teleport(Vector2(0.0, 4.45), 0.0)
	roam.update_camera(1.0)


func _restore_from_entry() -> void:
	var rec: Dictionary = entry.get("record", {})
	var placed := bool(rec.get("evidence_placed", false)) or bool(rec.get("done", false))
	for doc_id: String in _placed_docs:
		_placed_docs[doc_id] = placed
	if bool(rec.get("done", false)):
		for cid: String in _checked_items:
			_checked_items[cid] = true
		_flow_reveal = 1.0
	elif placed:
		_flow_reveal = 1.0


func current_missing_prereqs() -> Array[Dictionary]:
	var done_map: Dictionary = entry.get("done", {})
	var missing: Array[Dictionary] = []
	for item: Dictionary in content.prereqs:
		if not bool(done_map.get(String(item.id), false)):
			missing.append(item)
	return missing


func _is_all_prereqs_ready() -> bool:
	return current_missing_prereqs().is_empty()


func _all_docs_placed_locally() -> bool:
	return _placed_docs["wang"] and _placed_docs["sample"] and _placed_docs["chen"]


func _all_ledger_checked() -> bool:
	for cid: String in _checked_items:
		if not bool(_checked_items[cid]):
			return false
	return true


func _refresh_all() -> void:
	entry = TaskLink.entry(TASK)
	var rec: Dictionary = entry.get("record", {})
	var done := bool(rec.get("done", false))
	var placed := bool(rec.get("evidence_placed", false)) or done
	var missing := current_missing_prereqs()

	# 1. Left-top MeterStrip
	var extra_tag := ""
	if done:
		extra_tag = String(content.meter_done_tag)
	elif not missing.is_empty():
		extra_tag = String(content.meter_waiting_tag)
	elif placed:
		extra_tag = String(content.meter_partial_tag)
	meter_strip.set_standard_readings(entry.get("progress", {}), extra_tag)

	# 2. Right-top JournalDrawer
	var sub := String(content.subtitle_done) if done else (
		String(content.subtitle_waiting) if not missing.is_empty() else (
			String(content.subtitle_ledger) if placed else String(content.subtitle_ready)
		)
	)
	journal.set_header(String(content.journal_title), sub)
	var steps: Array = []
	for item: Dictionary in content.prereqs:
		var ok := bool(entry.get("done", {}).get(String(item.id), false))
		var prefix := "" if ok else "尚缺："
		steps.append({"done": ok, "text": prefix + String(item.label)})
	steps.append({"done": placed, "text": "在公账桌拼合三次走访实证（3/3）"})
	steps.append({"done": done, "text": "核对四项公账条目并长按盖收讫印（+33 筹码）"})
	journal.set_steps(steps)
	if not missing.is_empty():
		var names: PackedStringArray = []
		for m in missing:
			names.append(String(m.short))
		journal.set_footer_note("礼堂立账须三证齐备，尚缺：%s。" % "、".join(names))
	elif done:
		journal.set_footer_note("33 万元首期启动捐赠已入善水基金专户，随时可回访翻阅。")
	else:
		journal.set_footer_note("点击下方快捷入口可直达公账桌或门外宣传栏。")
	journal.set_shortcuts([
		{"id": "desk", "label": "礼堂公账桌"},
		{"id": "noticeboard", "label": "门外宣传栏"},
		{"id": "villager", "label": "门外竹农"},
		{"id": "trust_rep", "label": "信托代表"},
	], 2)

	# 3. 3D props visual state
	_sync_3d_desk_visuals()
	_sync_npc_poses(done, placed)


func _sync_3d_desk_visuals() -> void:
	var rec: Dictionary = entry.get("record", {})
	var done := bool(rec.get("done", false))
	var placed_saved := bool(rec.get("evidence_placed", false)) or done
	var done_map: Dictionary = entry.get("done", {})

	# Noticeboard & Ledger textures
	var notice_tex := load(ASSET_DIR + ("notice_after.webp" if done else "notice_before.webp")) as Texture2D
	_notice_mesh.material_override = FieldPropKit.paper_mat(notice_tex)
	var ledger_tex := load(ASSET_DIR + ("ledger_open_sealed.webp" if done else "ledger_open_blank.webp")) as Texture2D
	_ledger_mesh.material_override = FieldPropKit.paper_mat(ledger_tex)

	# 3 Evidence sheets (hide unowned docs when prereq missing)
	for doc_id: String in _doc_meshes:
		var mi: MeshInstance3D = _doc_meshes[doc_id]
		var doc_cfg: Dictionary = content.docs[doc_id]
		var owned := bool(done_map.get(String(doc_cfg.req), false)) or placed_saved
		mi.visible = owned
		if not owned:
			continue
		var is_placed := bool(_placed_docs[doc_id]) or placed_saved
		var target_pos: Vector3 = SLOT_POSITIONS[String(doc_cfg.slot)] if is_placed else TRAY_POSITIONS[doc_id]
		if _selected_doc == doc_id and not is_placed:
			target_pos.y += 0.028
		mi.position = target_pos
		mi.rotation_degrees = Vector3(-90.0, 0.0 if is_placed else (-4.0 if doc_id == "wang" else (3.5 if doc_id == "chen" else 0.0)), 0.0)

	# Slot highlight rings when selecting a document
	for slot_id: String in _slot_highlights:
		var ring: MeshInstance3D = _slot_highlights[slot_id]
		ring.visible = (roam.active_focus == "desk") and (not _selected_doc.is_empty())

	# Flow ribbon connecting the 3 placed evidences
	_flow_line.visible = placed_saved or _all_docs_placed_locally()

	# Check dots on the 4 ledger rows
	for cid: String in _check_marks:
		var dot: MeshInstance3D = _check_marks[cid]
		dot.visible = bool(_checked_items[cid]) or done

	# Seal position
	if not seal_dock.holding:
		seal_node.position = SEAL_REST_POS
		FieldPropKit.update_progress_ring(_seal_ring, 0.0)


func _sync_npc_poses(done: bool, placed: bool) -> void:
	if _accountant_rig:
		_accountant_rig.set_pose(&"seated_nod" if done else (&"seated_talk" if roam.active_focus == "desk" else &"seated_idle"))
	if _trust_rig:
		_trust_rig.set_pose(&"nod" if done else (&"talk" if roam.active_focus == "trust_rep" else &"idle"))
	if _villager_rig:
		_villager_rig.set_pose(&"nod" if done else (&"listen" if placed else &"idle"))


func open_desk() -> void:
	roam.open_focus_direct("desk")


func _on_focus_changed(focus_id: String) -> void:
	if focus_id != "desk":
		_selected_doc = ""
		seal_dock.cancel_hold(false)
		seal_dock.visible = false
	_sync_3d_desk_visuals()
	_sync_npc_poses(bool(entry.get("record", {}).get("done", false)), bool(entry.get("record", {}).get("evidence_placed", false)))


func _on_hotspot_arrived(hotspot_id: String) -> void:
	var dlg: Dictionary = content.dialogue
	var done := bool(entry.get("record", {}).get("done", false))
	match hotspot_id:
		"desk":
			_present_desk_step()
		"noticeboard":
			var sp := String(dlg.notice_after_speaker if done else dlg.notice_before_speaker)
			var txt := String(dlg.notice_after_text if done else dlg.notice_before_text)
			dialogue.show_beat(sp, txt, [
				{"id": "goto_desk", "label": "转身前往礼堂公账桌", "accent": true},
				{"id": "exit_focus", "label": "退回院中"},
			])
		"villager":
			if _villager_rig:
				_villager_rig.set_pose(&"talk")
			var sp := String(dlg.villager_after_speaker if done else dlg.villager_before_speaker)
			var txt := String(dlg.villager_after_text if done else dlg.villager_before_text)
			dialogue.show_beat(sp, txt, [
				{"id": "goto_desk", "label": "走进礼堂公账桌", "accent": not done},
				{"id": "close_dlg", "label": "先四处看看"},
			])
		"trust_rep":
			if _trust_rig:
				_trust_rig.set_pose(&"talk")
			var sp := String(dlg.trust_after_speaker if done else dlg.trust_before_speaker)
			var txt := String(dlg.trust_after_text if done else dlg.trust_before_text)
			dialogue.show_beat(sp, txt, [
				{"id": "goto_desk", "label": "回到公账桌核验", "accent": not done},
				{"id": "close_dlg", "label": "暂且告辞"},
			])


func _present_desk_step(custom_text := "", custom_speaker := "") -> void:
	entry = TaskLink.entry(TASK)
	var dlg: Dictionary = content.dialogue
	var rec: Dictionary = entry.get("record", {})
	var done := bool(rec.get("done", false))
	var placed := bool(rec.get("evidence_placed", false))
	var missing := current_missing_prereqs()

	# Case 1: Already completed (revisit mode)
	if done:
		seal_dock.visible = false
		var choices: Array = [
			{"id": "read_wang", "label": "翻看：王家竹林委托契"},
			{"id": "read_sample", "label": "翻看：LW-N1 水样监测单"},
			{"id": "read_chen", "label": "翻看：老陈生计核算账页"},
			{"id": "exit_focus", "label": "离开公账桌"},
			{"id": "leave_map", "label": "返回全景村图", "accent": true},
		]
		dialogue.show_beat(
			String(dlg.revisit_speaker) if custom_speaker.is_empty() else custom_speaker,
			String(dlg.revisit_text) if custom_text.is_empty() else custom_text,
			choices
		)
		return

	# Case 2: Missing one or more prerequisites — graceful degradation!
	if not missing.is_empty():
		seal_dock.visible = false
		var names: PackedStringArray = []
		for m in missing:
			names.append("「%s」" % String(m.label))
		var msg := String(dlg.missing_prefix) + "、".join(names) + String(dlg.missing_suffix)
		dialogue.show_beat(String(dlg.missing_speaker), msg, [
			{"id": "exit_focus", "label": "先退回礼堂参观"},
			{"id": "leave_map", "label": "返回全景村图补办前置凭据", "accent": true},
		])
		return

	# Case 3: Step 1 — Place the 3 field evidences onto the watershed sketch
	if not placed:
		seal_dock.visible = false
		var choices: Array = []
		if _selected_doc.is_empty():
			for doc_id in ["wang", "sample", "chen"]:
				var cfg: Dictionary = content.docs[doc_id]
				if not bool(_placed_docs[doc_id]):
					choices.append({"id": "pick_" + doc_id, "label": "拿起「%s」" % String(cfg.title), "accent": choices.is_empty()})
				else:
					choices.append({"id": "read_" + doc_id, "label": "✓ 已归位：%s（读批注）" % String(cfg.title)})
			choices.append({"id": "exit_focus", "label": "暂退一步"})
			var sp := String(dlg.desk_evidence_speaker) if custom_speaker.is_empty() else custom_speaker
			var txt := String(dlg.desk_evidence_text) if custom_text.is_empty() else custom_text
			dialogue.show_beat(sp, txt, choices, {"hint": "也可直接点击桌沿的 3D 纸单与草图虚线槽位进行摆放"})
		else:
			var picked_cfg: Dictionary = content.docs[_selected_doc]
			choices = [
				{"id": "drop_bamboo", "label": "摆到「① 上游北坡竹林区」"},
				{"id": "drop_creek", "label": "压在「② 北溪入库口 · LW-N1」"},
				{"id": "drop_wages", "label": "夹入「③ 护林生计与除草工价卷」"},
				{"id": "read_" + _selected_doc, "label": "先读这份材料的批注"},
				{"id": "cancel_pick", "label": "放回桌沿重选"},
			]
			dialogue.show_beat(
				String(dlg.desk_evidence_speaker),
				"手中正拿着「%s」，要把这份走访凭据放到汇水草图的哪一处？" % String(picked_cfg.title),
				choices
			)
		return

	# Case 4: Step 2 — Check 4 ledger entries, then long-press seal!
	var all_checked := _all_ledger_checked()
	var choices: Array = []
	for item: Dictionary in content.ledger_checks:
		var cid := String(item.id)
		var ok := bool(_checked_items[cid])
		choices.append({
			"id": "chk_" + cid,
			"label": ("%s  ✓" % String(item.short)) if ok else String(item.short),
			"accent": (not ok) and choices.filter(func(c: Dictionary) -> bool: return bool(c.get("accent", false))).is_empty(),
		})
	choices.append({"id": "exit_focus", "label": "退回礼堂"})

	if all_checked and "seal_ledger" in entry.get("available", []):
		seal_dock.visible = true
		seal_dock.configure(true, "长按加盖「收讫入账」印", "正在落印… %d%%")
		dialogue.show_beat(
			String(dlg.ready_seal_speaker) if custom_speaker.is_empty() else custom_speaker,
			String(dlg.ready_seal_text) if custom_text.is_empty() else custom_text,
			[{"id": "exit_focus", "label": "退回礼堂"}],
			{"capture_confirm_keys": false}
		)
	else:
		seal_dock.visible = false
		dialogue.show_beat(
			String(dlg.desk_ledger_speaker) if custom_speaker.is_empty() else custom_speaker,
			String(dlg.desk_ledger_text) if custom_text.is_empty() else custom_text,
			choices
		)


func try_place_doc(doc_id: String, slot_id: String) -> bool:
	if not content.docs.has(doc_id) or not _is_all_prereqs_ready():
		return false
	if bool(entry.get("record", {}).get("evidence_placed", false)):
		return false
	var cfg: Dictionary = content.docs[doc_id]
	if String(cfg.slot) != slot_id:
		_wrong_doc = doc_id
		_wrong_flash_timer = 0.45
		_selected_doc = ""
		FieldAudio.play_sfx(_sfx_paper)
		_sync_3d_desk_visuals()
		_present_desk_step(String(content.dialogue.wrong_slot_text), String(content.dialogue.wrong_slot_speaker))
		return false

	_placed_docs[doc_id] = true
	_selected_doc = ""
	if _wrong_doc == doc_id:
		_wrong_flash_timer = 0.0
		_wrong_doc = ""
	FieldAudio.play_sfx(_sfx_paper)
	_sync_3d_desk_visuals()

	if _all_docs_placed_locally():
		if TaskLink.submit("place_evidence"):
			_flow_reveal = 1.0
			_refresh_all()
			_present_desk_step(String(content.dialogue.evidence_linked_text), String(content.dialogue.evidence_linked_speaker))
		return true

	_present_desk_step(
		"「%s」已稳稳放进「%s」。%s" % [String(cfg.title), String(cfg.slot_label), String(cfg.note)],
		String(content.dialogue.desk_evidence_speaker)
	)
	return true


func check_ledger_item(item_id: String) -> void:
	if not _checked_items.has(item_id):
		return
	_checked_items[item_id] = true
	FieldAudio.play_sfx(_sfx_paper)
	_sync_3d_desk_visuals()
	var detail := ""
	for item: Dictionary in content.ledger_checks:
		if String(item.id) == item_id:
			detail = String(item.detail)
			break
	if _all_ledger_checked():
		_present_desk_step(detail + "\n四项核心要素全部核验无误，请长按加盖朱红「收讫入账」印。", String(content.dialogue.ready_seal_speaker))
	else:
		_present_desk_step(detail, String(content.dialogue.desk_ledger_speaker))


func _on_choice(choice_id: String) -> void:
	if choice_id == "exit_focus":
		seal_dock.visible = false
		dialogue.hide_dialogue()
		roam.exit_focus()
		return
	if choice_id == "close_dlg":
		dialogue.hide_dialogue()
		roam.exit_focus()
		return
	if choice_id == "goto_desk":
		dialogue.hide_dialogue()
		roam.approach_hotspot("desk", true)
		return
	if choice_id == "goto_notice":
		dialogue.hide_dialogue()
		roam.approach_hotspot("noticeboard", true)
		return
	if choice_id == "leave_map":
		_leave_task()
		return
	if choice_id == "cancel_pick":
		_selected_doc = ""
		_sync_3d_desk_visuals()
		_present_desk_step()
		return
	if choice_id.begins_with("pick_"):
		_selected_doc = choice_id.substr(5)
		FieldAudio.play_sfx(_sfx_paper)
		_sync_3d_desk_visuals()
		_present_desk_step()
		return
	if choice_id.begins_with("drop_"):
		var slot_id := choice_id.substr(5)
		if not _selected_doc.is_empty():
			try_place_doc(_selected_doc, slot_id)
		return
	if choice_id.begins_with("read_"):
		var doc_id := choice_id.substr(5)
		if content.docs.has(doc_id):
			var cfg: Dictionary = content.docs[doc_id]
			_present_desk_step("【%s】%s" % [String(cfg.title), String(cfg.note)], String(content.dialogue.desk_evidence_speaker))
		return
	if choice_id.begins_with("chk_"):
		check_ledger_item(choice_id.substr(4))
		return


func _on_dialogue_advance() -> void:
	if roam.roaming:
		dialogue.hide_dialogue()


func _on_seal_progress(p: float) -> void:
	_seal_progress = p
	var lift_pos := SEAL_REST_POS.lerp(SEAL_TARGET_POS + Vector3(0.0, 0.12, 0.0), clampf(p * 1.4, 0.0, 1.0))
	if p > 0.72:
		var press_t := clampf((p - 0.72) / 0.28, 0.0, 1.0)
		lift_pos.y = lerpf(SEAL_TARGET_POS.y + 0.12, SEAL_TARGET_POS.y, press_t)
	seal_node.position = lift_pos
	FieldPropKit.update_progress_ring(_seal_ring, p, 0.065, 0.088)


func _on_seal_cancelled(_count: int) -> void:
	_seal_progress = 0.0
	seal_node.position = SEAL_REST_POS
	FieldPropKit.update_progress_ring(_seal_ring, 0.0)
	_present_desk_step(String(content.dialogue.seal_cancelled_text), String(content.dialogue.seal_cancelled_speaker))


func _on_seal_completed() -> void:
	_seal_progress = 0.0
	FieldPropKit.update_progress_ring(_seal_ring, 0.0)
	seal_node.position = SEAL_REST_POS
	if not TaskLink.submit("seal_ledger"):
		return
	FieldAudio.play_sfx(_sfx_stamp)
	seal_dock.visible = false
	_refresh_all()
	dialogue.show_beat(
		String(content.dialogue.sealed_speaker),
		String(content.dialogue.sealed_text),
		[
			{"id": "goto_notice", "label": "出门看宣传栏第 1 期公示榜"},
			{"id": "exit_focus", "label": "留在礼堂四处看看"},
			{"id": "leave_map", "label": "返回全景村图（+33 筹码）", "accent": true},
		]
	)


func _handle_escape() -> bool:
	if not _selected_doc.is_empty():
		_selected_doc = ""
		_sync_3d_desk_visuals()
		_present_desk_step()
		return true
	if not roam.roaming:
		seal_dock.cancel_hold(false)
		seal_dock.visible = false
		dialogue.hide_dialogue()
		roam.exit_focus()
		return true
	if dialogue.is_open():
		dialogue.hide_dialogue()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	# Direct 3D mouse/touch clicking on desk papers & slots while focused on desk.
	if roam.active_focus != "desk":
		return
	var clicked := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		clicked = true
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		clicked = true
		pos = event.position
	if not clicked:
		return
	_handle_desk_3d_pick(pos)


func _handle_desk_3d_pick(screen_pos: Vector2) -> void:
	var rec: Dictionary = entry.get("record", {})
	if bool(rec.get("done", false)) or not _is_all_prereqs_ready():
		return
	var hit := _ray_plane_y(screen_pos, DESK_Y + 0.01)
	if not hit.has("point"):
		return
	var p: Vector3 = hit.point
	if not bool(rec.get("evidence_placed", false)):
		# Check clicking a slot when holding a selected document
		if not _selected_doc.is_empty():
			for slot_id: String in SLOT_POSITIONS:
				var sp: Vector3 = SLOT_POSITIONS[slot_id]
				if absf(p.x - sp.x) <= 0.19 and absf(p.z - sp.z) <= 0.16:
					try_place_doc(_selected_doc, slot_id)
					return
		# Check clicking one of the 3 documents (in tray or already placed)
		for doc_id: String in _doc_meshes:
			var mi: MeshInstance3D = _doc_meshes[doc_id]
			if not mi.visible:
				continue
			if absf(p.x - mi.position.x) <= 0.14 and absf(p.z - mi.position.z) <= 0.17:
				if bool(_placed_docs[doc_id]):
					var cfg: Dictionary = content.docs[doc_id]
					_present_desk_step("【%s】%s" % [String(cfg.title), String(cfg.note)], String(content.dialogue.desk_evidence_speaker))
				else:
					_selected_doc = doc_id
					FieldAudio.play_sfx(_sfx_paper)
					_sync_3d_desk_visuals()
					_present_desk_step()
				return
	else:
		# Clicking one of the 4 rows on the right page of the open ledger
		if p.x >= 0.56 and p.x <= 0.92 and p.z >= -1.89 and p.z <= -1.58:
			var row_idx := clampi(int(floor((p.z - (-1.88)) / 0.072)), 0, 3)
			var ids := ["donor", "account", "amount", "purpose"]
			check_ledger_item(ids[row_idx])


func _ray_plane_y(screen_pos: Vector2, plane_y: float) -> Dictionary:
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return {}
	var t := (plane_y - origin.y) / dir.y
	if t <= 0.0:
		return {}
	return {"point": origin + dir * t}


func _process(delta: float) -> void:
	if _wrong_flash_timer > 0.0 and _doc_meshes.has(_wrong_doc):
		_wrong_flash_timer = maxf(0.0, _wrong_flash_timer - delta)
		var mi: MeshInstance3D = _doc_meshes[_wrong_doc]
		var base_pos: Vector3 = TRAY_POSITIONS[_wrong_doc]
		if _wrong_flash_timer > 0.0 and not EntryPreferences.reduced_motion:
			mi.position = base_pos + Vector3(sin(_wrong_flash_timer * 42.0) * 0.025, 0.012, 0.0)
		else:
			mi.position = base_pos
			if EntryPreferences.reduced_motion:
				_wrong_flash_timer = 0.0


func _leave_task() -> void:
	TaskLink.remember("hall")
	TaskLink.leave()


func _ground_y(x: float, z: float) -> float:
	if z <= 0.15:
		return 0.36
	if z < 1.45 and absf(x) <= 2.35:
		return 0.36 * clampf((1.45 - z) / 1.30, 0.0, 1.0)
	return 0.0


func _is_walkable(x: float, z: float) -> bool:
	# Outside courtyard apron
	if z >= 1.45:
		if absf(x) > 6.3 or z > 7.4:
			return false
		# Porch columns
		if Vector2(x, z).distance_to(Vector2(-2.32, 2.05)) < 0.50:
			return false
		if Vector2(x, z).distance_to(Vector2(2.32, 2.05)) < 0.50:
			return false
		# Noticeboard footprint
		if x >= 2.95 and x <= 5.35 and z >= 1.40 and z <= 2.55:
			return false
		# Doorway villager
		if Vector2(x, z).distance_to(Vector2(-1.85, 2.08)) < 0.62:
			return false
		return true
	# Entrance stone steps & open doorway throat
	if z >= -0.35:
		return absf(x) <= 1.25
	# Hall interior floor
	if absf(x) > 5.6 or z < -5.4:
		return false
	# Public ledger desk + seated accountant + trust witness block
	if x >= -1.52 and x <= 2.05 and z >= -2.95 and z <= -0.92:
		return false
	# Interior side wooden benches
	if absf(x) >= 2.45 and absf(x) <= 4.65 and ((z >= -2.45 and z <= -1.75) or (z >= -4.65 and z <= -3.95)):
		return false
	return true
