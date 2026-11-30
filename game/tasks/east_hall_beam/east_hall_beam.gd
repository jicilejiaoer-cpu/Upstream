extends Node3D

const TASK := "east_hall_beam"
const STATIONS := ["carpenter", "blueprint", "workbench", "shelf"]
const NOTE_IDS := ["note_gate", "note_feet", "note_seats"]
const MATERIALS := ["bamboo", "clay", "tile"]
const SLOTS := {"slot_fibre": "bamboo", "slot_earth": "clay", "slot_roof": "tile"}
const JOINT_OFFSETS := [-2, 1, -1]
const NO_POINTER := -2
const MOUSE_POINTER := -1
const COPY := preload("res://tasks/east_hall_beam/content.json")

@onready var world = $World
@onready var roam: FieldRoamController = $Roam
@onready var player: Fieldworker = $Fieldworker
@onready var hud: FieldInteractionHUD = $HudLayer/HUD/InteractionHUD
@onready var meter: FieldMeterStrip = $HudLayer/HUD/MeterStrip
@onready var actions: FieldTopRightActions = $HudLayer/HUD/TopRightActions
@onready var drawer: FieldJournalDrawer = $HudLayer/HUD/JournalDrawer
@onready var dialogue: FieldDialogueOverlay = $HudLayer/HUD/DialogueOverlay
@onready var seal: FieldHoldSealDock = $HudLayer/HUD/HoldSealDock
@onready var copy: Dictionary = COPY.data

var entry: Dictionary
var record: Dictionary
var met_carpenter := false
var notes_read: Array[String] = []
var joint_offset := 0
var held_sample := ""
var ruler_pointer := NO_POINTER
var drag_start := 0.0
var drag_offset := 0
var paper_sound: AudioStreamPlayer
var stamp_sound: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.journal_toggled.connect(_toggle_journal)
	actions.map_requested.connect(_leave)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(world.set_seal_charge)
	seal.hold_cancelled.connect(_on_seal_cancelled)
	seal.hold_completed.connect(_stamp)
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sound = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))

	roam.camera_collision_mask = world.CAMERA_COLLISION_LAYER
	roam.camera_collision_margin = 0.36
	roam.min_collision_distance = 1.55
	roam.max_narrow_pull = 1.24
	roam.roam_distance_fn = _roam_distance
	roam.occluder_update_fn = _update_occluders
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-14, -21, 29, 46), 0.5, hud, dialogue)
	for id: String in STATIONS:
		var stand: Vector3 = world.approach(id)
		roam.register_hotspot(id, world.anchor(id), Vector2(stand.x, stand.z), copy.stations[id], {
			"primary": true, "focus_eye": world.focus_eye(id), "focus_look": world.focus_look(id),
			"focus_fov": 46.0, "reach": 2.2,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.region, copy.place)
	hud.interaction_requested.connect(func(id: StringName) -> void: roam.approach_hotspot(String(id)))
	_refresh()
	var stand: Vector3 = world.approach(_suggested())
	var spawn := Vector2(stand.x, stand.z + 0.85)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _roam_distance(player_pos: Vector3, base_dist: float, narrow_pull: float) -> float:
	# Pull the follow camera closer indoors so walls and the doorway balcony beam stay behind the lens.
	var outdoor_mix := smoothstep(4.6, 7.6, player_pos.z)
	var indoor_dist := clampf(base_dist * 0.66, 2.75, 3.65)
	var outdoor_dist := base_dist * narrow_pull
	return lerpf(indoor_dist, outdoor_dist, outdoor_mix)


func _update_occluders(cam_pos: Vector3, player_pos: Vector3, active_focus: String) -> void:
	var target_id := active_focus if (not active_focus.is_empty() and active_focus in STATIONS) else _suggested()
	var target_pos: Vector3 = world.anchor(target_id) if target_id in STATIONS else Vector3.INF
	world.update_camera_occluders(cam_pos, player_pos, active_focus, target_pos)


func _suggested() -> String:
	if record.done:
		return "carpenter"
	if not record.beam_inspected:
		return "blueprint" if met_carpenter else "carpenter"
	if not record.craft_agreed:
		return "carpenter"
	return "shelf" if record.beam_repaired else "workbench"


func _shelf_mask() -> int:
	var mask := 0
	for i in MATERIALS.size():
		if record[MATERIALS[i] + "_shelved"]:
			mask |= 1 << i
	return mask


func _current_region() -> String:
	if bool(record.get("done", false)):
		return String(copy.opened_region)
	if bool(record.get("beam_repaired", false)):
		return String(copy.repaired_region)
	return String(copy.region)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	var was_opened: bool = world.opened
	var opened: bool = record.done
	world.set_opened(opened, animate)
	if was_opened != opened:
		roam.invalidate_nav_grid()
	world.set_materials(_shelf_mask())
	var count: int = record.joints_aligned
	joint_offset = JOINT_OFFSETS[count] if count < JOINT_OFFSETS.size() else 0
	world.show_ruler(mini(count, 2), joint_offset, count)
	hud.set_location(_current_region(), copy.library if opened else copy.place)
	hud.set_help(copy.guide)
	meter.set_standard_readings(entry.progress, "")
	var checks := [record.beam_inspected, record.craft_agreed, record.beam_repaired, opened]
	var steps := []
	for i in checks.size():
		steps.append({"text": copy.steps[i], "done": checks[i]})
	drawer.set_header(copy.title, copy.progress % checks.count(true))
	drawer.set_steps(steps)
	var next := _suggested()
	var routes := []
	for id: String in STATIONS:
		var enabled := opened or id == next
		roam.set_hotspot_enabled(id, enabled)
		if enabled:
			routes.append({"id": id, "label": copy.stations[id]})
	drawer.set_shortcuts(routes)
	var note: String = copy.notes.opened if opened else copy.notes[next]
	if not entry.done.get("spring_thunder", false):
		note = copy.locked
	elif not opened and entry.available.is_empty():
		note = copy.short
	drawer.set_footer_note(note)


func _beat(speaker: String, line: String, ids: Array, stamping := false, instant := false) -> void:
	var choices := []
	for id: String in ids:
		var label: String = copy.choices[id]
		if id in notes_read:
			label += " ✓"
		choices.append({"id": id, "label": label,
			"disabled": id in notes_read or (id == "survey_beam" and notes_read.size() < NOTE_IDS.size()),
			"accent": id == "leave"})
	dialogue.show_beat(copy.names[speaker], line, choices, {"capture_confirm_keys": not stamping,
		"show_continue": false, "instant": instant})
	world.set_actor_pose(speaker, &"talk")


func _open_station(id: String) -> void:
	if record.done:
		_beat("carpenter" if id == "carpenter" else "designer", copy.revisit[id], ["back", "leave"])
		return
	if not entry.done.get("spring_thunder", false):
		_beat("carpenter", copy.locked, ["back", "leave"])
		return
	if id != _suggested():
		_close()
		return
	match id:
		"carpenter":
			if not record.beam_inspected:
				_beat("carpenter", copy.intro, ["blueprint", "back"])
			else:
				_beat("carpenter", copy.negotiate, ["respect_craft", "contract_push", "back"])
		"blueprint":
			_blueprint()
		"workbench":
			if record.joints_aligned == 0:
				_workbench(copy.respect_work if record.approach == "respect_craft" else copy.contract_work)
			else:
				_workbench()
		"shelf":
			_shelf()


func _blueprint(line := "") -> void:
	var choices: Array = NOTE_IDS.duplicate()
	choices.append_array(["survey_beam", "back"])
	_beat("designer", copy.blueprint if line.is_empty() else line, choices)


func _workbench(line := "", instant := false) -> void:
	if record.joints_aligned == JOINT_OFFSETS.size():
		_beat("designer", copy.repair if line.is_empty() else line, ["dovetail", "steel", "back"])
		return
	var guide: String = copy.even
	if joint_offset < 0:
		guide = copy.left_of % absi(joint_offset)
	elif joint_offset > 0:
		guide = copy.right_of % joint_offset
	var instruction: String = copy.align_prompt % [int(record.joints_aligned) + 1, guide]
	if not line.is_empty():
		instruction = line + "\n" + instruction
	_beat("player", instruction, ["left", "right", "align", "back"], false, instant)


func _shelf(line := "") -> void:
	if _shelf_mask() == 7:
		var can_stamp: bool = "raise_beam" in entry.available
		seal.visible = can_stamp
		seal.configure(can_stamp, copy.seal)
		_beat("designer", copy.accepted if can_stamp else copy.short,
			["back"] if can_stamp else ["back", "leave"], can_stamp)
	elif held_sample.is_empty():
		var choices := []
		for id: String in MATERIALS:
			if not record[id + "_shelved"]:
				choices.append(id)
		choices.append("back")
		_beat("designer", copy.samples if line.is_empty() else line, choices)
	else:
		var guide: String = copy.holding % copy.material_names[held_sample]
		_beat("designer", guide if line.is_empty() else line + "\n" + guide,
			["slot_fibre", "slot_earth", "slot_roof", "put_down", "back"])


func _submit(op: String, args := {}) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("player", copy.retry, ["back"])
		return false
	_refresh(true)
	FieldAudio.play_sfx(stamp_sound if record.done else paper_sound)
	return true


func _on_choice(id: String) -> void:
	match id:
		"back", "continue":
			_close()
		"leave":
			_leave()
		"blueprint":
			met_carpenter = true
			_go_to("blueprint")
		"note_gate", "note_feet", "note_seats":
			if id not in notes_read:
				notes_read.append(id)
			FieldAudio.play_sfx(paper_sound)
			_blueprint(copy.annotations[id])
		"survey_beam":
			if notes_read.size() == NOTE_IDS.size() and _submit("inspect_beam"):
				roam.enter_focus("blueprint", world.focus_eye("beam"), world.focus_look("beam"), 52.0)
				_beat("designer", copy.survey, ["continue"])
		"respect_craft", "contract_push":
			if _submit("negotiate_craft", {"choice": id}):
				_beat("carpenter", copy.respect_receipt if id == "respect_craft" else copy.contract_receipt, ["continue"])
		"left", "right":
			_move_ruler(-1 if id == "left" else 1)
		"align":
			if joint_offset != 0:
				_workbench(copy.misaligned)
			elif _submit("raise_beam", {"step": "align", "index": int(record.joints_aligned) + 1}):
				_workbench()
		"steel":
			_workbench(copy.steel)
		"dovetail":
			if _submit("raise_beam", {"step": "repair", "method": id}):
				_beat("designer", copy.repaired, ["continue"])
		"bamboo", "clay", "tile":
			held_sample = id
			FieldAudio.play_sfx(paper_sound)
			_shelf()
		"put_down":
			held_sample = ""
			_shelf()
		"slot_fibre", "slot_earth", "slot_roof":
			if held_sample != SLOTS[id]:
				_shelf(copy.wrong_slot)
			elif _submit("raise_beam", {"step": "shelve", "material": held_sample}):
				var label: String = copy.material_names[held_sample]
				held_sample = ""
				_shelf(copy.shelved % label)


func _move_ruler(direction: int) -> void:
	if roam.active_focus != "workbench" or not dialogue.is_open() or record.joints_aligned >= JOINT_OFFSETS.size():
		return
	joint_offset = clampi(joint_offset + direction, -2, 2)
	world.show_ruler(record.joints_aligned, joint_offset, record.joints_aligned)
	paper_sound.pitch_scale = 0.84 if direction < 0 else 0.96
	FieldAudio.play_sfx(paper_sound)
	paper_sound.pitch_scale = 1.0
	_workbench("", true)
	var active := 2 if joint_offset == 0 else (0 if direction < 0 else 1)
	dialogue.set_active_choice(active)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue.is_open() or drawer.visible or record.done:
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick_prop(event.position, MOUSE_POINTER)
	elif event is InputEventScreenTouch and event.pressed:
		_pick_prop(event.position, event.index)


func _pick_prop(point: Vector2, pointer: int) -> void:
	var cam := roam.camera
	if roam.active_focus == "workbench" and record.joints_aligned < JOINT_OFFSETS.size():
		var middle: Vector3 = world.ruler_center()
		var left := cam.unproject_position(middle + Vector3.LEFT * 0.46)
		var right := cam.unproject_position(middle + Vector3.RIGHT * 0.46)
		if Geometry2D.get_closest_point_to_segment(point, left, right).distance_to(point) <= 24.0:
			ruler_pointer = pointer
			drag_start = point.x
			drag_offset = joint_offset
			get_viewport().set_input_as_handled()
	elif roam.active_focus == "shelf" and not held_sample.is_empty():
		for i in MATERIALS.size():
			var center: Vector3 = world.slot_center(i)
			var top := cam.unproject_position(center + Vector3(-0.27, 0.19, 0))
			var bottom := cam.unproject_position(center + Vector3(0.27, -0.19, 0))
			if Rect2(top, bottom - top).abs().has_point(point):
				_on_choice(["slot_fibre", "slot_earth", "slot_roof"][i])
				get_viewport().set_input_as_handled()
				return


func _input(event: InputEvent) -> void:
	if ruler_pointer == NO_POINTER:
		return
	if ruler_pointer == MOUSE_POINTER:
		if event is InputEventMouseMotion:
			_drag_ruler(event.position.x)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			ruler_pointer = NO_POINTER
	elif event is InputEventScreenDrag and event.index == ruler_pointer:
		_drag_ruler(event.position.x)
	elif event is InputEventScreenTouch and event.index == ruler_pointer and not event.pressed:
		ruler_pointer = NO_POINTER


func _drag_ruler(x: float) -> void:
	var units := roundi((x - drag_start) / 26.0)
	var target := clampi(drag_offset + units, -2, 2)
	if target != joint_offset:
		_move_ruler(target - joint_offset)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		ruler_pointer = NO_POINTER


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if roam.active_focus == "workbench" and not record.done and record.joints_aligned < JOINT_OFFSETS.size():
		if event.keycode in [KEY_LEFT, KEY_RIGHT]:
			get_viewport().set_input_as_handled()
			_move_ruler(-1 if event.keycode == KEY_LEFT else 1)


func _on_seal_cancelled(_count: int) -> void:
	world.set_seal_charge(0.0)
	if roam.active_focus == "shelf" and seal.visible and not record.done:
		_beat("carpenter", "落印未稳，再长按片刻把东坞礼堂的暖灯点亮。", ["back"], true)


func _stamp() -> void:
	if roam.active_focus != "shelf" or not seal.visible:
		return
	world.set_seal_charge(0.0)
	seal.hide()
	if _submit("raise_beam", {"step": "seal"}):
		roam.enter_focus("shelf", world.comparison_eye(), world.comparison_look(), 54.0)
		if EntryPreferences.reduced_motion:
			roam.update_camera(1.0)
		_beat("carpenter", copy.open_receipt, ["continue", "leave"])


func _handle_escape() -> bool:
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _close() -> void:
	ruler_pointer = NO_POINTER
	world.set_seal_charge(0.0)
	world.reset_actor_poses()
	seal.cancel_hold()
	seal.hide()
	held_sample = ""
	dialogue.hide_dialogue()
	roam.exit_focus()
	_refresh()


func _toggle_journal(open: bool) -> void:
	if open and dialogue.is_open():
		_close()
	roam.set_input_enabled(not open)
	hud.set_active(not open and roam.roaming)


func _go_to(id: String) -> void:
	actions.set_journal_open(false)
	if dialogue.is_open():
		_close()
	roam.approach_hotspot(id, true)


func _leave() -> void:
	seal.cancel_hold()
	TaskLink.remember("library", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
