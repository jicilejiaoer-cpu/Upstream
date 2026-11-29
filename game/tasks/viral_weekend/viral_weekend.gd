extends Node3D

const TASK := "viral_weekend"
const SITES := ["shore", "creek", "ajie", "contract", "gate"]
const RULES := preload("res://tasks/viral_weekend/rules.gd")
const COPY := preload("res://tasks/viral_weekend/content.json")
const NO_POINTER := -2
const MOUSE_POINTER := -1

@onready var world = $World
@onready var roam: FieldRoamController = $Roam
@onready var player: Fieldworker = $Fieldworker
@onready var hud: FieldInteractionHUD = $HudLayer/HUD/InteractionHUD
@onready var meter: FieldMeterStrip = $HudLayer/HUD/MeterStrip
@onready var dialogue: FieldDialogueOverlay = $HudLayer/HUD/DialogueOverlay
@onready var actions: FieldTopRightActions = $HudLayer/HUD/TopRightActions
@onready var drawer: FieldJournalDrawer = $HudLayer/HUD/JournalDrawer
@onready var seal: FieldHoldSealDock = $HudLayer/HUD/HoldSealDock
@onready var copy: Dictionary = COPY.data

var entry: Dictionary
var record: Dictionary
var stamp_pointer := NO_POINTER
var paper_sound: AudioStreamPlayer
var stamp_sound: AudioStreamPlayer
var ambience_sound: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.map_requested.connect(_leave)
	actions.journal_toggled.connect(_toggle_journal)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(world.set_veto_press)
	seal.hold_cancelled.connect(_on_veto_cancelled)
	seal.hold_completed.connect(_stamp)
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sound = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	ambience_sound = FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB)
	FieldAudio.play_ambience(ambience_sound)
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-32, -22, 68, 46), 0.5, hud, dialogue)
	for site: String in SITES:
		var stand: Vector3 = world.approach(site)
		roam.register_hotspot(site, world.anchor(site), Vector2(stand.x, stand.z), copy.stations[site], {
			"primary": true, "focus_eye": world.focus_eye(site), "focus_look": world.focus_look(site),
			"focus_fov": 42.0 if site == "contract" else 45.0, "reach": 2.3,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.period, copy.place)
	hud.interaction_requested.connect(func(site: StringName) -> void: roam.approach_hotspot(String(site)))
	_refresh()
	var stand: Vector3 = world.approach(_next())
	var spawn := Vector2(stand.x, stand.z + 0.85)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	elif not world.walkable(spawn.x, spawn.y):
		spawn = Vector2(stand.x, stand.z)
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _next() -> String:
	if not _seen("litter") or not _seen("sample"):
		return "shore"
	if not _seen("habitat"):
		return "creek"
	if not record.ajie_guided:
		return "ajie"
	return "gate" if record.done else "contract"


func _seen(id: String) -> bool:
	return (int(record.evidence_mask) & int(RULES.EVIDENCE[id])) != 0


func _locked() -> bool:
	return not entry.done.get("good_neighbor_pact", false)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	var storm: bool = record.compromise_accepted and not record.done
	if ambience_sound:
		ambience_sound.pitch_scale = 0.78 if storm else 1.0
		FieldAudio.set_ambience_boost(ambience_sound, 3.0 if storm else 0.0)
	var music := get_node_or_null("/root/FieldMusic")
	if music != null and music.has_method("set_mood"):
		music.call("set_mood", "rain_night" if storm else "summer_dusk")
	hud.set_location(copy.open_period if record.done else (copy.storm_period if storm else copy.period), copy.place)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var marks := [_seen("litter"), _seen("sample"), _seen("habitat"), record.ajie_guided, record.done]
	var steps := []
	var shortcuts := []
	for i in SITES.size():
		var id: String = SITES[i]
		steps.append({"text": copy.steps[i], "done": marks[i]})
		shortcuts.append({"id": id, "label": copy.stations[id]})
	drawer.set_header(copy.title, copy.progress % marks.count(true))
	drawer.set_steps(steps)
	drawer.set_shortcuts(shortcuts)
	var destination := "done" if record.done else ("storm" if storm else _next())
	drawer.set_footer_note(copy.locked if _locked() else copy.directions[destination])


func _beat(speaker: String, line: String, ids: Array, holding := false) -> void:
	var choices := []
	for id: String in ids:
		var label: String = copy.choices[id]
		if RULES.EVIDENCE.has(id) and _seen(id):
			label += " ✓"
		choices.append({"id": id, "label": label, "accent": id == "leave"})
	dialogue.show_beat(copy.speakers[speaker], line, choices, {
		"capture_confirm_keys": not holding, "show_continue": false,
	})


func _open_station(site: String) -> void:
	if _locked():
		_beat("zhou", copy.locked, ["back", "leave"])
		return
	match site:
		"shore":
			_survey(site, copy.shore_revisit if record.done else copy.shore_intro)
		"creek":
			_survey(site, copy.creek_revisit if record.done else copy.creek_intro)
		"ajie":
			if record.done and record.ajie_mode == "appointment_guide":
				_view("ajie", "guide", 45.0)
			_ajie()
		"contract":
			if record.done:
				var archive: String = copy.veto_archived if record.resolution == "cast_veto" else copy.rectify_archived
				_beat("zhou", archive, ["visit_gate", "continue", "leave"])
			elif record.compromise_accepted:
				_storm()
			elif not record.ajie_guided:
				_beat("zhou", copy.contract_wait, ["go_next", "back"])
			else:
				_beat("developer", copy.contract_table, ["read_contract", "back"])
		"gate":
			if record.done:
				_view("gate", "restored", 49.0)
				_beat("zhou", copy.gate_record, ["continue", "leave"])
			else:
				_beat("zhou", copy.gate_wait, ["go_next", "back"])


func _survey(site: String, line: String) -> void:
	var ids: Array = ["habitat"] if site == "creek" else ["litter", "sample"]
	var finished := _seen("habitat") if site == "creek" else _seen("sample") and _seen("litter")
	if finished and not record.done:
		ids.append("go_next")
	ids.append("continue" if finished else "back")
	_beat("advisor" if site == "creek" else "zhou", line, ids)


func _inspect(id: String) -> void:
	var site := "creek" if id == "habitat" else "shore"
	if site != roam.active_focus:
		return
	var was_complete: bool = record.crisis_inspected
	if not _seen(id) and not _submit("inspect_crisis", {"evidence": id}):
		return
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.evidence[id]
	if not was_complete and record.crisis_inspected:
		line += "\n" + String(copy.all_evidence)
	_survey(site, line)


func _ajie(phone := false) -> void:
	if record.ajie_guided:
		var revisit: String = copy.appointment_record if record.ajie_mode == "appointment_guide" else copy.ban_record
		_beat("ajie", revisit, ["continue", "leave"])
	elif not record.crisis_inspected:
		_beat("ajie", copy.ajie_wait, ["go_next", "back"])
	else:
		_beat("ajie", copy.phone if phone else copy.ajie_intro, ["appointment_guide", "ban_filming", "back"])


func _read_contract() -> void:
	FieldAudio.play_sfx(paper_sound)
	var ids := []
	var line: String = copy.terms
	if int(entry.progress.vetoes) > 0:
		ids.append("cast_veto")
	else:
		line += "\n" + String(copy.no_veto)
	ids.append_array(["compromise", "back"])
	_beat("developer", line, ids)


func _arm_stamp() -> void:
	seal.show()
	seal.configure(true, copy.hold_label, copy.hold_progress)
	_beat("worker", copy.hold_prompt, ["put_down"], true)


func _on_veto_cancelled(_count: int) -> void:
	world.set_veto_press(0.0)
	if roam.active_focus == "contract" and seal.visible and not record.done:
		_beat("worker", "朱砂木印还没按实，再长按一会儿叫停越界营地。", ["put_down"], true)


func _stamp() -> void:
	if roam.active_focus != "contract" or not seal.visible:
		return
	_stop_hold()
	if _submit("veto_camp", {"choice": "cast_veto"}):
		FieldAudio.play_sfx(stamp_sound)
		_receipt()


func _stop_hold() -> void:
	stamp_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	world.set_veto_press(0.0)


func _view(site: String, shot: String, fov: float) -> void:
	roam.enter_focus(site, world.focus_eye(shot), world.focus_look(shot), fov)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)


func _storm() -> void:
	_view("contract", "storm", 45.0)
	var funds := int(entry.progress.tokens)
	var line: String = copy.storm
	var ids := []
	if funds >= RULES.CLEANUP_COST:
		ids.append("compromise_rectify")
	else:
		line += "\n" + (String(copy.shortfall) % [funds, RULES.CLEANUP_COST - funds])
	ids.append_array(["back", "leave"])
	_beat("advisor", line, ids)


func _receipt() -> void:
	var water := int(entry.progress.clarity)
	var grade := FieldMeterStrip.water_class(water).replace(" ", "")
	if record.resolution == "cast_veto":
		_beat("zhou", copy.veto_receipt % [entry.progress.vetoes, water, grade], ["visit_gate", "continue", "leave"])
	else:
		_view("contract", "restored", 49.0)
		var line: String = copy.rectify_receipt % [water, grade]
		if water < 86:
			line += String(copy.lower_grade) % (86 - water)
		_beat("advisor", line, ["visit_gate", "continue", "leave"])


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("worker", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	if RULES.EVIDENCE.has(id):
		_inspect(id)
		return
	match id:
		"back", "continue":
			_close()
		"leave":
			_leave()
		"go_next":
			_go_to(_next())
		"visit_gate":
			_go_to("gate")
		"appointment_guide", "ban_filming":
			if _submit("guide_ajie", {"choice": id}):
				FieldAudio.play_sfx(paper_sound)
				_beat("ajie", copy[id], ["go_next", "continue"])
		"read_contract":
			_read_contract()
		"cast_veto":
			_arm_stamp()
		"put_down":
			_stop_hold()
			_read_contract()
		"compromise":
			if _submit("veto_camp", {"choice": id}):
				FieldAudio.play_sfx(paper_sound)
				_storm()
		"compromise_rectify":
			if _submit("veto_camp", {"choice": id}):
				FieldAudio.play_sfx(stamp_sound)
				_receipt()


func _handle_escape() -> bool:
	if seal.visible:
		dialogue.trigger_choice("put_down")
		return true
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if drawer.visible or not dialogue.is_open() or _locked():
		return
	if seal.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		dialogue.trigger_choice("put_down")
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick(event.position, MOUSE_POINTER)
	elif event is InputEventScreenTouch and event.pressed:
		_pick(event.position, event.index)


func _hit(point: Vector2, target: Vector3, radius: float) -> bool:
	if roam.camera.is_position_behind(target):
		return false
	var center := roam.camera.unproject_position(target)
	var edge := roam.camera.unproject_position(target + roam.camera.global_basis.x * radius)
	return point.distance_to(center) <= maxf(23.0, center.distance_to(edge))


func _pick(point: Vector2, pointer: int) -> void:
	var id := ""
	match roam.active_focus:
		"shore":
			if _hit(point, world.litter_center(), 0.35):
				id = "litter"
			elif _hit(point, world.sample_center(), 0.24):
				id = "sample"
		"creek":
			if _hit(point, world.habitat_center(), 0.38):
				id = "habitat"
		"ajie":
			if _hit(point, world.phone_center(), 0.16):
				_ajie(true)
				get_viewport().set_input_as_handled()
		"contract":
			if seal.visible and _hit(point, world.contract_center(), 0.32):
				if seal.start_hold(&"contract"):
					stamp_pointer = pointer
				get_viewport().set_input_as_handled()
			elif dialogue.choice_item("read_contract") != null and _hit(point, world.contract_center(), 0.32):
				id = "read_contract"
			elif dialogue.choice_item("cast_veto") != null and _hit(point, world.stamp_center(), 0.16):
				id = "cast_veto"
			elif dialogue.choice_item("compromise_rectify") != null and _hit(point, world.storm_center(), 0.42):
				id = "compromise_rectify"
		"gate":
			if record.done and _hit(point, world.gate_center(), 0.44):
				_beat("zhou", copy.gate_record, ["continue", "leave"])
				get_viewport().set_input_as_handled()
	if not id.is_empty() and dialogue.trigger_choice(id):
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if stamp_pointer == NO_POINTER:
		return
	var released := false
	if stamp_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == stamp_pointer and (not event.pressed or event.canceled)
	if released:
		seal.end_hold(&"contract")
		stamp_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		stamp_pointer = NO_POINTER
		world.set_veto_press(0.0)


func _close() -> void:
	_stop_hold()
	dialogue.hide_dialogue()
	roam.exit_focus()
	_refresh()


func _toggle_journal(open: bool) -> void:
	if open and dialogue.is_open():
		_close()
	roam.set_input_enabled(not open)
	hud.set_active(not open and roam.roaming)


func _go_to(site: String) -> void:
	actions.set_journal_open(false)
	if dialogue.is_open():
		_close()
	roam.approach_hotspot(site, true)


func _leave() -> void:
	_stop_hold()
	TaskLink.remember("lake", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
