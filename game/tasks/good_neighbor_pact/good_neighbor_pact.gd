extends Node3D

const TASK := "good_neighbor_pact"
const SITES := ["ledger", "pact", "plaque", "wall", "door"]
const CONCERNS := ["cost", "accounts", "free_rider"]
const CLAUSES := preload("res://tasks/good_neighbor_pact/rules.gd").CLAUSES
const CARDS := ["clause_rebate", "clause_green", "clause_access"]
const COPY := preload("res://tasks/good_neighbor_pact/content.json")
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
var selected_clause := -1
var brand_pointer := NO_POINTER
var paper_sound: AudioStreamPlayer
var stamp_sound: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.map_requested.connect(_leave)
	actions.journal_toggled.connect(_toggle_journal)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(world.set_brand_press)
	seal.hold_cancelled.connect(_on_brand_cancelled)
	seal.hold_completed.connect(_brand)
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sound = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-30, -24, 64, 48), 0.5, hud, dialogue)
	for site: String in SITES:
		var stand: Vector3 = world.approach(site)
		roam.register_hotspot(site, world.anchor(site), Vector2(stand.x, stand.z), copy.stations[site], {
			"primary": true, "focus_eye": world.focus_eye(site), "focus_look": world.focus_look(site),
			"focus_fov": 45.0, "reach": 2.3,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.period, copy.place)
	hud.interaction_requested.connect(func(site: StringName) -> void: roam.approach_hotspot(String(site)))
	_refresh()
	var stand: Vector3 = world.approach(_next())
	var spawn := Vector2(stand.x, stand.z + 1.0)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _next() -> String:
	if not record.merchants_surveyed:
		return "ledger"
	if not record.pact_drafted:
		return "pact"
	if not record.sealed:
		return "plaque"
	return "door" if record.wall_hung else "wall"


func _missing() -> String:
	var school: bool = entry.done.get("nature_school_bell", false)
	var trade: bool = entry.done.get("craft_and_stay", false)
	if not school and not trade:
		return copy.locked_both
	if not school:
		return copy.locked_school
	return "" if trade else copy.locked_craft


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	hud.set_location(copy.autumn if record.done else copy.period, copy.place)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var marks := [record.merchants_surveyed, record.pact_drafted, record.sealed, record.wall_hung, record.door_hung]
	var steps := []
	var shortcuts := []
	for i in SITES.size():
		var id: String = SITES[i]
		steps.append({"text": copy.steps[i], "done": marks[i]})
		shortcuts.append({"id": id, "label": copy.stations[id]})
	drawer.set_header(copy.title, copy.progress % marks.count(true))
	drawer.set_steps(steps)
	drawer.set_shortcuts(shortcuts)
	var note := _missing()
	if note.is_empty():
		note = copy.directions.done if record.done else copy.directions[_next()]
	drawer.set_footer_note(note)


func _beat(speaker: String, line: String, ids: Array, holding := false) -> void:
	var choices := []
	for id: String in ids:
		var label: String = copy.choices[id]
		var disabled := false
		if id in CONCERNS and _recorded("concern_mask", CONCERNS.find(id)):
			label += " ✓"
		elif id in CARDS:
			var index := CARDS.find(id)
			if index < record.clause_count:
				label += " ✓"
			disabled = index > record.clause_count
		choices.append({"id": id, "label": label, "disabled": disabled, "accent": id == "leave"})
	dialogue.show_beat(copy.speakers[speaker], line, choices, {
		"capture_confirm_keys": not holding, "show_continue": false,
	})


func _recorded(field: String, index: int) -> bool:
	return (int(record[field]) & (1 << index)) != 0


func _open_station(site: String) -> void:
	var missing := _missing()
	if not missing.is_empty():
		_beat("zhou", missing, ["back", "leave"])
		return
	match site:
		"ledger":
			_ledger(copy.ledger_intro)
		"pact":
			if record.merchants_surveyed:
				_clause_list(copy.drafted if record.pact_drafted else copy.pact_intro)
			else:
				_beat("principal", copy.pact_wait, ["go_next", "back"])
		"plaque":
			_bench()
		"wall":
			if record.wall_hung:
				_beat("principal", copy.wall_record, ["back", "leave"])
			elif record.sealed:
				_beat("principal", copy.wall_prompt, ["mount_wall", "back"])
			else:
				_beat("principal", copy.wall_wait, ["go_next", "back"])
		"door":
			if record.done:
				_beat("afen", copy.door_record, ["back", "leave"])
			elif record.wall_hung:
				_beat("afen", copy.door_prompt, ["mount_door", "back"])
			else:
				_beat("afen", copy.door_wait, ["go_next", "back"])


func _ledger(line: String) -> void:
	var ids: Array = CONCERNS.duplicate()
	ids.append("continue" if record.merchants_surveyed else "back")
	_beat("zhou", line, ids)


func _turn_page(index: int) -> void:
	var concern: String = CONCERNS[index]
	var was_complete: bool = record.merchants_surveyed
	if not _recorded("concern_mask", index) and not _submit("survey_merchants", {"concern": concern}):
		return
	world.show_page(index)
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.pages[concern]
	if not was_complete and record.merchants_surveyed:
		line += "\n" + String(copy.heard_all)
	_ledger(line)


func _clause_list(line: String) -> void:
	selected_clause = -1
	var ids: Array = CARDS.duplicate()
	ids.append("continue" if record.pact_drafted else "back")
	_beat("principal", line, ids)


func _open_clause(index: int) -> void:
	if index > record.clause_count:
		return
	selected_clause = index
	world.show_clause(index)
	FieldAudio.play_sfx(paper_sound)
	if index < record.clause_count:
		_beat("principal", copy.accepted[index], ["clauses", "back"])
	else:
		_ask_clause(copy.questions[index])


func _ask_clause(line: String) -> void:
	var clause: Dictionary = CLAUSES[selected_clause]
	var choices := [clause.approved]
	choices.append_array(clause.objections)
	choices.append("clauses")
	_beat("zhou" if selected_clause != 1 else "principal", line, choices)


func _answer(choice: String) -> void:
	var index := selected_clause
	if index < 0 or index != record.clause_count:
		return
	var clause: Dictionary = CLAUSES[index]
	var correct: bool = choice == clause.approved
	if not correct and choice not in clause.objections:
		return
	if correct or not _recorded("objection_mask", index):
		if not _submit("draft_pact", {"clause": clause.id, "choice": choice}):
			return
	if not correct:
		_ask_clause(copy.objections[choice])
		return
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.accepted[index]
	if record.pact_drafted:
		line += "\n" + String(copy.drafted)
	_clause_list(line)


func _bench() -> void:
	if not record.pact_drafted:
		_beat("afen", copy.plaque_wait, ["go_next", "back"])
	elif record.sealed:
		_beat("afen", copy.plaque_record, ["back", "leave"])
	elif record.branded:
		_beat("afen", copy.brand_done, ["seal", "back"])
	else:
		seal.show()
		seal.configure(true, copy.brand_label, copy.branding)
		_beat("afen", copy.brand_prompt, ["back"], true)


func _on_brand_cancelled(_count: int) -> void:
	world.set_brand_press(0.0)
	if roam.active_focus == "plaque" and seal.visible and not record.branded:
		_beat("afen", "烙模还没吃透木纹，再长按一会儿把字口烙实。", ["back"], true)


func _brand() -> void:
	brand_pointer = NO_POINTER
	if roam.active_focus != "plaque" or not seal.visible:
		return
	seal.hide()
	if _submit("hang_plaque", {"step": "brand"}):
		FieldAudio.play_sfx(stamp_sound)
		_bench()


func _green_seal() -> void:
	if _submit("hang_plaque", {"step": "seal"}):
		FieldAudio.play_sfx(stamp_sound)
		_beat("afen", copy.seal_done, ["continue"])


func _mount(site: String) -> void:
	if site != roam.active_focus or not _submit("hang_plaque", {"step": site}):
		return
	if site == "wall":
		FieldAudio.play_sfx(paper_sound)
		_beat("principal", copy.wall_done, ["continue"])
	else:
		FieldAudio.play_sfx(stamp_sound)
		roam.enter_focus("door", world.focus_eye("ceremony"), world.focus_look("ceremony"), 53.0)
		if EntryPreferences.reduced_motion:
			roam.update_camera(1.0)
		_beat("wang", copy.ceremony, ["leave", "continue"])


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("worker", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	if id in CONCERNS:
		_turn_page(CONCERNS.find(id))
	elif id in CARDS:
		_open_clause(CARDS.find(id))
	else:
		match id:
			"back", "continue":
				_close()
			"go_next":
				_go_to(_next())
			"leave":
				_leave()
			"clauses":
				_clause_list(copy.drafted if record.pact_drafted else copy.pact_intro)
			"seal":
				_green_seal()
			"mount_wall":
				_mount("wall")
			"mount_door":
				_mount("door")
			_:
				_answer(id)


func _unhandled_input(event: InputEvent) -> void:
	if drawer.visible or not dialogue.is_open() or not _missing().is_empty():
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick(event.position, MOUSE_POINTER)
	elif event is InputEventScreenTouch and event.pressed:
		_pick(event.position, event.index)


func _closest(point: Vector2, targets: Array[Vector3], radius: float) -> int:
	var nearest := -1
	var best := INF
	for i in targets.size():
		var target: Vector3 = targets[i]
		if roam.camera.is_position_behind(target):
			continue
		var middle := roam.camera.unproject_position(target)
		var edge := roam.camera.unproject_position(target + roam.camera.global_basis.x * radius)
		var dist := middle.distance_to(point)
		if dist < best and dist <= maxf(20.0, edge.distance_to(middle)):
			best = dist
			nearest = i
	return nearest


func _pick(point: Vector2, pointer: int) -> void:
	var targets: Array[Vector3] = []
	match roam.active_focus:
		"ledger":
			for i in CONCERNS.size():
				targets.append(world.ledger_center(i))
			var index := _closest(point, targets, 0.13)
			if index < 0:
				return
			_turn_page(index)
		"pact":
			if not record.merchants_surveyed:
				return
			for i in CARDS.size():
				targets.append(world.clause_center(i))
			var index := _closest(point, targets, 0.16)
			if index < 0:
				return
			_open_clause(index)
		"plaque":
			if seal.visible:
				targets.append(world.plaque_center())
				if _closest(point, targets, 0.29) < 0:
					return
				if seal.start_hold(&"brand"):
					brand_pointer = pointer
			elif dialogue.choice_item("seal") != null:
				targets.append(world.seal_center())
				if _closest(point, targets, 0.13) < 0:
					return
				_green_seal()
			else:
				return
		"wall", "door":
			var site := roam.active_focus
			if dialogue.choice_item("mount_" + site) == null:
				return
			targets.append(world.wall_center() if site == "wall" else world.door_center())
			if _closest(point, targets, 0.29) < 0:
				return
			_mount(site)
		_:
			return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if brand_pointer == NO_POINTER:
		return
	var released := false
	if brand_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == brand_pointer and not event.pressed
	if released:
		seal.end_hold(&"brand")
		brand_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		brand_pointer = NO_POINTER
		world.set_brand_press(0.0)


func _handle_escape() -> bool:
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _close() -> void:
	brand_pointer = NO_POINTER
	selected_clause = -1
	seal.cancel_hold()
	seal.hide()
	world.set_brand_press(0.0)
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
	seal.cancel_hold()
	TaskLink.remember("visitor", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
