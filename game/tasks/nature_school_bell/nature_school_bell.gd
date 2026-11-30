extends Node3D

const TASK := "nature_school_bell"
const SITES := ["model", "wetland", "board", "bell"]
const UNITS := ["gravel", "roots", "pond"]
const CELLS := ["cell_1", "cell_2", "cell_3"]
const SAMPLES := ["baseline", "today"]
const SLOTS := ["board_left", "board_right"]
const COPY := preload("res://tasks/nature_school_bell/content.json")
const PLAN_COST := preload("res://tasks/nature_school_bell/rules.gd").COST
const BELL_SOUND := "res://tasks/nature_school_bell/assets/school_bell.ogg"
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
var held := ""
var preview := ""
var bell_pointer := NO_POINTER
var bell_sound: AudioStreamPlayer
var paper_sound: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.map_requested.connect(_leave)
	actions.journal_toggled.connect(_toggle_journal)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(world.set_bell_pull)
	seal.hold_cancelled.connect(_on_bell_cancelled)
	seal.hold_completed.connect(_ring)
	bell_sound = FieldAudio.make_player(self, BELL_SOUND, FieldAudio.SFX_DB, "SchoolBell")
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-22, -9, 51, 23), 0.5, hud, dialogue)
	for site: String in SITES:
		var stand: Vector3 = world.approach(site)
		roam.register_hotspot(site, world.anchor(site), Vector2(stand.x, stand.z), copy.stations[site], {
			"primary": true, "focus_eye": world.focus_eye(site), "focus_look": world.focus_look(site),
			"focus_fov": 45.0, "reach": 2.3,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.period, copy.school)
	hud.interaction_requested.connect(func(site: StringName) -> void: roam.approach_hotspot(String(site)))
	_refresh()
	var stop: Vector3 = world.approach(_next())
	var spawn := Vector2(stop.x, stop.z + 0.95)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _next() -> String:
	if not record.school_planned or record.done:
		return "model"
	if not record.wetland_built:
		return "wetland"
	if not (record.baseline_mounted and record.today_mounted):
		return "board"
	return "bell"


func _current_period() -> String:
	if bool(record.get("wetland_built", false)) or bool(record.get("done", false)):
		return String(copy.opening)
	if bool(record.get("school_planned", false)):
		return String(copy.wetland_period)
	return String(copy.period)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	var next := _next()
	var location: String = copy.name if record.school_planned else copy.school
	hud.set_location(_current_period(), location)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var completed := [record.school_planned, record.wetland_built, record.baseline_mounted and record.today_mounted, record.done]
	var steps := []
	for i in completed.size():
		steps.append({"text": copy.steps[i], "done": completed[i]})
	drawer.set_header(copy.title, copy.progress % completed.count(true))
	drawer.set_steps(steps)
	var routes := []
	for site: String in SITES:
		var enabled: bool = record.done or site == next
		roam.set_hotspot_enabled(site, enabled)
		if enabled:
			routes.append({"id": site, "label": copy.stations[site]})
	drawer.set_shortcuts(routes)
	var note: String = copy.directions.done if record.done else copy.directions[next]
	if not entry.done.get("spring_thunder", false):
		note = copy.gate
	elif not record.school_planned and record.hotel_reviewed:
		note = copy.directions.review if "plan_school" in entry.available else copy.short
	drawer.set_footer_note(note)


func _beat(who: String, line: String, ids: Array, holding := false) -> void:
	var choices := []
	for id: String in ids:
		var disabled: bool = id == "approve_plan" and entry.progress.tokens < PLAN_COST
		choices.append({"id": id, "label": copy.choices[id], "disabled": disabled, "accent": id == "leave"})
	dialogue.show_beat(copy.speakers[who], line, choices, {"capture_confirm_keys": not holding,
		"show_continue": false})


func _open_station(site: String) -> void:
	if site == "wetland":
		hud.set_location(_current_period(), copy.ditch)
	if record.done:
		var who := "girl" if site in ["board", "bell"] else "principal"
		_beat(who, copy.revisit[site], ["listen", "back", "leave"] if site == "bell" else ["back", "leave"])
		return
	if not entry.done.get("spring_thunder", false):
		_beat("principal", copy.gate, ["back", "leave"])
		return
	if site != _next():
		_close()
		return
	match site:
		"model":
			_model()
		"wetland":
			_wetland()
		"board":
			_board()
		"bell":
			seal.show()
			seal.configure(true, copy.ring_label, copy.pulling)
			_beat("girl", copy.bell_invite, ["back"], true)


func _model() -> void:
	var line: String = copy.directions.review if record.hotel_reviewed else copy.model_intro
	_beat("architect", line, ["rammed_earth_campus", "hotel_style", "back"])


func _wetland(line := "") -> void:
	if not record.sluice_open:
		_beat("principal", copy.sluice, ["open_gate", "back"])
	elif record.wetland_cells == UNITS.size():
		_beat("principal", copy.flow_ready if line.is_empty() else line + "\n" + String(copy.flow_ready), ["flow", "back"])
	elif held.is_empty():
		var ids: Array = UNITS.slice(int(record.wetland_cells))
		ids.append("back")
		if line.is_empty():
			line = copy.cells if record.wetland_cells == 0 else copy.cells_resume % record.wetland_cells
		_beat("principal", line, ids)
	else:
		var instruction: String = copy.place % copy.unit_names[held]
		_beat("principal", instruction if line.is_empty() else line + "\n" + instruction,
			["cell_1", "cell_2", "cell_3", "put_down", "back"])


func _board(line := "") -> void:
	if held.is_empty():
		var ids := []
		for sample: String in SAMPLES:
			if not record[sample + "_mounted"]:
				ids.append(sample)
		ids.append("back")
		if line.is_empty():
			line = copy.board_intro
			if record.baseline_mounted or record.today_mounted:
				var key := "baseline" if record.baseline_mounted else "today"
				line = copy.board_resume % copy.sample_names[key]
		_beat("girl", line, ids)
	else:
		var instruction: String = copy.board_hold % copy.sample_names[held]
		_beat("girl", instruction if line.is_empty() else line + "\n" + instruction,
			["board_left", "board_right", "put_down", "back"])


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("player", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	match id:
		"back", "continue":
			_close()
		"leave":
			_leave()
		"hotel_style":
			if not record.hotel_reviewed and not _submit("plan_school", {"choice": id}):
				return
			preview = id
			world.preview_plan(preview)
			_beat("principal", copy.hotel_review, ["reconsider", "back"])
		"reconsider":
			preview = ""
			world.preview_plan(preview)
			_model()
		"rammed_earth_campus":
			preview = id
			world.preview_plan(preview)
			var line: String = copy.campus_review
			if int(entry.progress.tokens) < PLAN_COST:
				line += "\n" + String(copy.short)
			_beat("architect", line, ["approve_plan", "reconsider", "back"])
		"approve_plan":
			if preview == "rammed_earth_campus" and _submit("plan_school", {"choice": preview}):
				preview = ""
				world.preview_plan(preview)
				FieldAudio.play_sfx(paper_sound)
				_beat("principal", copy.plan_receipt, ["continue"])
		"open_gate":
			if _submit("build_wetland", {"step": "open_gate"}):
				FieldAudio.play_sfx(paper_sound)
				_wetland()
		"gravel", "roots", "pond":
			held = id
			_wetland()
		"cell_1", "cell_2", "cell_3":
			_place_unit(CELLS.find(id))
		"flow":
			if _submit("build_wetland", {"step": "flow"}):
				FieldAudio.play_sfx(paper_sound)
				_beat("principal", copy.flow_receipt, ["continue"])
		"baseline", "today":
			held = id
			_board()
		"board_left", "board_right":
			_place_sample(SLOTS.find(id))
		"put_down":
			held = ""
			if roam.active_focus == "wetland":
				_wetland()
			elif roam.active_focus == "board":
				_board()
		"listen":
			_sound_bell()


func _place_unit(index: int) -> void:
	if held not in UNITS or roam.active_focus != "wetland":
		return
	var next: int = record.wetland_cells
	if index != next or held != UNITS[next]:
		world.reject_stage(index)
		_wetland(copy.wrong_cell if index != next else copy.wrong_order % copy.unit_names[UNITS[next]])
		return
	if _submit("build_wetland", {"step": "place", "unit": held}):
		held = ""
		FieldAudio.play_sfx(paper_sound)
		_wetland(copy.filled % [index + 1, copy.cell_notes[index]])


func _place_sample(index: int) -> void:
	if held not in SAMPLES or roam.active_focus != "board":
		return
	if held != SAMPLES[index]:
		_board(copy.wrong_board)
		return
	if _submit("ring_bell", {"step": "mount", "sample": held}):
		var label: String = copy.sample_names[held]
		held = ""
		FieldAudio.play_sfx(paper_sound)
		if record.baseline_mounted and record.today_mounted:
			_beat("girl", copy.board_receipt, ["continue"])
		else:
			_board(copy.mounted % label)


func _on_bell_cancelled(_count: int) -> void:
	world.set_bell_pull(0.0)
	if roam.active_focus == "bell" and seal.visible and not record.done:
		_beat("girl", "铃绳还没拉稳，再长按一会儿让铜铃响遍山谷。", ["back"], true)


func _ring() -> void:
	bell_pointer = NO_POINTER
	if roam.active_focus != "bell" or not seal.visible:
		return
	seal.hide()
	if _submit("ring_bell", {"step": "ring"}):
		_sound_bell()
		_beat("girl", copy.bell_done, ["continue", "leave"])


func _sound_bell() -> void:
	world.ring()
	FieldAudio.play_sfx(bell_sound)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue.is_open() or drawer.visible or record.done:
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick_prop(event.position, MOUSE_POINTER)
	elif event is InputEventScreenTouch and event.pressed:
		_pick_prop(event.position, event.index)


func _hits(point: Vector2, center: Vector3, half_width: float, half_height: float) -> bool:
	var cam := roam.camera
	if cam.is_position_behind(center):
		return false
	var middle := cam.unproject_position(center)
	var right := cam.unproject_position(center + cam.global_basis.x * half_width)
	var above := cam.unproject_position(center + cam.global_basis.y * half_height)
	return absf(point.x - middle.x) <= maxf(absf(right.x - middle.x), 20.0) and absf(point.y - middle.y) <= maxf(absf(above.y - middle.y), 22.0)


func _pick_prop(point: Vector2, pointer: int) -> void:
	match roam.active_focus:
		"wetland":
			if not record.sluice_open and _hits(point, world.gate_center(), 0.32, 0.35):
				_on_choice("open_gate")
			elif held in UNITS:
				for i in UNITS.size():
					if _hits(point, world.unit_center(i), 0.52, 0.27):
						_place_unit(i)
						break
			else:
				return
		"board":
			if held not in SAMPLES:
				return
			for i in SAMPLES.size():
				if _hits(point, world.bottle_center(i), 0.27, 0.32):
					_place_sample(i)
					break
		"bell":
			if not seal.visible or not _hits(point, world.bell_center(), 0.35, 0.65):
				return
			if seal.start_hold(&"rope"):
				bell_pointer = pointer
		_:
			return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if bell_pointer == NO_POINTER:
		return
	var released := false
	if bell_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == bell_pointer and not event.pressed
	if released:
		seal.end_hold(&"rope")
		bell_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		bell_pointer = NO_POINTER
		world.set_bell_pull(0.0)


func _handle_escape() -> bool:
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _close() -> void:
	bell_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	world.set_bell_pull(0.0)
	held = ""
	preview = ""
	world.preview_plan(preview)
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
	TaskLink.remember("nature", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
