extends Node3D

const TASK := "five_villages_river"
const RULES := preload("res://tasks/five_villages_river/rules.gd")
const COPY := preload("res://tasks/five_villages_river/content.json")
const CASE_ORDER := [2, 0, 3, 1, 6, 4, 7, 5]
const EPILOGUE_SECONDS := 18.0
const DROP_LANDING := 0.886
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
var village := -1
var team := ""
var case_page := 0
var book_page := 0
var book_open := false
var epilogue_playing := false
var _epilogue_active := false
var _epilogue_time := 0.0
var _epilogue_beat := 0
var _pointer := NO_POINTER
var _paper: AudioStreamPlayer
var _stamp: AudioStreamPlayer
var _drop: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.map_requested.connect(_leave)
	actions.journal_toggled.connect(_toggle_journal)
	drawer.shortcut_pressed.connect(_shortcut)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(world.set_seal_press)
	seal.hold_cancelled.connect(_on_seal_cancelled)
	seal.hold_completed.connect(_ratify)
	_paper = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	_stamp = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	_drop = FieldAudio.make_player(self, "res://tasks/five_villages_river/assets/spring_drop.wav", FieldAudio.SOFT_SFX_DB, "SpringDrop")
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-32, -20, 66, 46), 0.5, hud, dialogue)
	for site: String in copy.stations:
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
	var spawn := Vector2(stand.x, stand.z + 0.75)
	var pose: Dictionary = entry.resume
	book_page = clampi(int(pose.get("book_page", 0)), 0, 4)
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	elif not world.walkable(spawn.x, spawn.y):
		spawn = Vector2(stand.x, stand.z)
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _placed(i: int) -> bool:
	return (int(record.relic_mask) & (1 << i)) != 0


func _round_count() -> int:
	for i in RULES.VILLAGES.size():
		if not _placed(2 * i) or not _placed(2 * i + 1):
			return i
	return RULES.VILLAGES.size()


func _next() -> String:
	var i := _round_count()
	return "seal" if i >= RULES.VILLAGES.size() else RULES.VILLAGES[i]


func _locked() -> bool:
	return not entry.done.get("dual_directors_charter", false)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	hud.set_location(copy.period, copy.place)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var count := _round_count()
	var steps := []
	var shortcuts := []
	for i in 5:
		var site: String = RULES.VILLAGES[i] if i < 4 else "seal"
		steps.append({"text": copy.steps[i], "done": i < count if i < 4 else record.done})
		shortcuts.append({"id": site, "label": copy.stations[site]})
	drawer.set_header(copy.title, copy.progress % count)
	drawer.set_steps(steps)
	drawer.set_shortcuts(shortcuts)
	drawer.set_footer_note(copy.locked if _locked() else copy.directions[5 if record.done else count])


func _beat(speaker: String, line: String, ids: Array, holding := false, hint := "") -> void:
	var choices := []
	for id: String in ids:
		var relic := RULES.RELICS.find(id)
		var label: String = copy.relics[relic] if relic >= 0 else copy.choices[id]
		if relic >= 0 and _placed(relic):
			label += " ✓"
		choices.append({"id": id, "label": label, "accent": id == "leave"})
	dialogue.show_beat(speaker, line, choices, {
		"capture_confirm_keys": not holding,
		"show_continue": false, "minimal": speaker.is_empty(), "hint": hint,
	})


func _view(shot: String, fov: float) -> void:
	roam.enter_focus(roam.active_focus, world.focus_eye(shot), world.focus_look(shot), fov)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)


func _open_station(site: String) -> void:
	if _locked():
		_beat(copy.worker, copy.locked, ["back", "leave"])
		return
	village = RULES.VILLAGES.find(site)
	team = ""
	if village < 0:
		_seal_table()
		return
	world.present_village("")
	var next := _round_count()
	if village < next:
		world.present_village(site)
		_answer()
	elif village > next:
		_beat(copy.representatives[village], copy.wait_round % copy.stations[RULES.VILLAGES[next]], ["go_next", "back"])
	elif _placed(2 * village) or _placed(2 * village + 1):
		_team_selected()
	else:
		_teams(copy.questions[village])


func _teams(line: String) -> void:
	var ids := [RULES.TEAMS[1], RULES.TEAMS[3], RULES.TEAMS[0], RULES.TEAMS[2], "back"]
	_beat(copy.representatives[village], line, ids)


func _team_selected() -> void:
	world.present_village(RULES.VILLAGES[village])
	team = RULES.TEAMS[village]
	case_page = 0 if village < 2 else 1
	_case(copy.select_relics[village])


func _case(line: String) -> void:
	var ids := []
	for i in range(4 * case_page, 4 * case_page + 4):
		ids.append(RULES.RELICS[CASE_ORDER[i]])
	ids.append_array(["turn_case", "back"])
	_beat(copy.representatives[village], line, ids, false, copy.case_page % (case_page + 1))


func _select_relic(id: String) -> void:
	var i := RULES.RELICS.find(id)
	if village < 0 or team != RULES.TEAMS[village] or i < 0:
		return
	if (i >> 1) != village:
		_case(copy.wrong_relic[village])
		return
	if _placed(i):
		_case(copy.placed % copy.relics[i])
		return
	if not _submit("convene_villages", {"village": RULES.VILLAGES[village], "team": team, "relic": id}):
		return
	FieldAudio.play_sfx(_paper)
	if _round_count() > village:
		FieldAudio.play_sfx(_drop)
		if record.villages_convened:
			_view("basin", 52.0)
		_answer()
	else:
		_case(copy.first_relic)


func _answer() -> void:
	_beat(copy.choices[RULES.TEAMS[village]], copy.answers[village], ["go_next", "continue"])


func _seal_table() -> void:
	if record.done:
		_beat(copy.worker, copy.archive, ["read_book", "epilogue", "look_basin", "continue", "leave"])
	elif record.villages_convened:
		world.show_seal_ceremony(true)
		seal.show()
		seal.configure(true, copy.hold_label, copy.hold_progress)
		_beat(copy.worker, copy.seal_ready, ["look_basin", "back"], true)
	else:
		_beat(copy.worker, copy.waiting_seal, ["go_next", "back"])


func _stop_hold() -> void:
	_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	world.set_seal_press(0.0)


func _on_seal_cancelled(_count: int) -> void:
	world.set_seal_press(0.0)
	if seal.visible and roam.active_focus == "seal" and not record.done:
		_beat(copy.worker, "五村大印还没按实，请与五村代表一同长按落印。", ["look_basin", "back"], true)


func _ratify() -> void:
	if roam.active_focus != "seal" or not seal.visible:
		return
	_stop_hold()
	if _submit("seal_shanshui_v2", {}):
		FieldAudio.play_sfx(_stamp)
		book_page = 0
		_open_book()


func _ending() -> Dictionary:
	return copy.endings[record.ending_tier]


func _history(house: int) -> String:
	var history: Dictionary = entry.get("history", {})
	var key := ""
	match house:
		0: key = "wang_stance"
		1: key = "xiaolin_choice"
		2: key = "chen_choice"
		4:
			var share := int(history.get("maker_share", 0))
			return copy.history.maker_share % share if share > 0 else ""
		5: key = "beam_approach"
		6: key = "camp_resolution"
		7: key = "ajie_mode"
		_: return ""
	return String(copy.history[key].get(String(history.get(key, "")), ""))


func _render_page() -> void:
	var ending := _ending()
	var line: String
	if book_page == 0:
		drawer.set_header(copy.book, copy.cover)
		var water := int(record.ending_clarity)
		var readings: String = copy.reading % [water, FieldMeterStrip.water_class(water), record.ending_warmth,
				record.ending_tokens, record.ending_vetoes, record.ending_rebate]
		line = String(ending.title) + "\n\n" + String(ending.opening) + "\n\n" + readings
	else:
		drawer.set_header(copy.book, copy.page % book_page)
		var paragraphs := PackedStringArray()
		for house in range((book_page - 1) * 2, book_page * 2):
			var text := String(copy.households[house]) + "　" + String(ending.lines[house])
			var detail := _history(house)
			if not detail.is_empty():
				text += "\n" + detail
			paragraphs.append(text)
		line = "\n\n".join(paragraphs)
	drawer.set_steps([])
	drawer.set_footer_note(line)
	var ids := []
	if book_page > 0:
		ids.append("prev_page")
	if book_page < 4:
		ids.append("next_page")
	ids.append_array(["epilogue", "close_book"])
	var shortcuts := []
	for id: String in ids:
		shortcuts.append({"id": id, "label": copy.choices[id]})
	drawer.set_shortcuts(shortcuts)


func _open_book() -> void:
	if not record.done:
		return
	_end_epilogue()
	world.show_seal_ceremony(false)
	book_open = true
	roam.enter_focus("seal", world.focus_eye("ledger"), world.focus_look("ledger"), 48.0)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)
	dialogue.hide_dialogue()
	_render_page()
	actions.set_journal_open(true)
	FieldAudio.play_sfx(_paper)


func _turn_page(direction: int) -> void:
	if book_open:
		book_page = clampi(book_page + direction, 0, 4)
		_render_page()
		_bookmark()
		FieldAudio.play_sfx(_paper)


func _begin_epilogue() -> void:
	if not record.done:
		return
	if book_open:
		book_open = false
		actions.set_journal_open(false)
	_stop_hold()
	_refresh()
	_epilogue_active = true
	epilogue_playing = true
	_epilogue_time = 0.0
	_epilogue_beat = 0
	world.show_seal_ceremony(false)
	meter.hide()
	hud.hide()
	roam.set_physics_process(false)
	roam.enter_focus("seal", world.epilogue_eye(0.0), world.epilogue_look(0.0), 52.0)
	if EntryPreferences.reduced_motion:
		_finish_epilogue()
	else:
		_epilogue_frame(0.0)
		_beat("", copy.voyage, ["skip_epilogue"])


func _epilogue_frame(t: float) -> void:
	world.set_epilogue(t)
	roam.camera.global_position = world.epilogue_eye(t)
	roam.camera.look_at(world.epilogue_look(t), Vector3.UP)
	roam.camera.fov = 52.0


func _process(delta: float) -> void:
	if not epilogue_playing:
		return
	if EntryPreferences.reduced_motion:
		_finish_epilogue()
		return
	var previous := _epilogue_time
	_epilogue_time += delta
	var landing := EPILOGUE_SECONDS * DROP_LANDING
	if previous < landing and _epilogue_time >= landing:
		FieldAudio.play_sfx(_drop)
	if _epilogue_time >= EPILOGUE_SECONDS:
		_finish_epilogue()
	else:
		var t := _epilogue_time / EPILOGUE_SECONDS
		if t >= 0.68 and _epilogue_beat < 2:
			_epilogue_beat = 2
			_beat("", "春雨顺北坡毛竹滑落龙坞水面，十年清流一路向东。", ["skip_epilogue"])
		elif t >= 0.34 and _epilogue_beat < 1:
			_epilogue_beat = 1
			_beat("", "掠过竹顶菜市、木伞学堂与融设计图书馆，两岸青瓦灯火相望。", ["skip_epilogue"])
		_epilogue_frame(t)


func _finish_epilogue() -> void:
	if not _epilogue_active:
		return
	epilogue_playing = false
	_epilogue_frame(1.0)
	_beat(copy.kang, copy.last_line, ["read_book", "continue", "leave"])


func _end_epilogue() -> void:
	if _epilogue_active:
		_epilogue_active = false
		epilogue_playing = false
		world.end_epilogue()
		roam.set_physics_process(true)
		hud.show()
		meter.show()


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat(copy.worker, copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	if id in RULES.TEAMS:
		if village < 0:
			return
		if id == RULES.TEAMS[village]:
			_team_selected()
		else:
			_teams(copy.wrong_team[village])
		return
	if id in RULES.RELICS:
		_select_relic(id)
		return
	match id:
		"back", "continue": _close()
		"leave": _leave()
		"go_next": _shortcut(_next())
		"turn_case":
			case_page = 1 - case_page
			_case(copy.select_relics[village])
		"look_basin":
			_stop_hold()
			world.show_seal_ceremony(false)
			_view("basin", 52.0)
			_beat(copy.worker, copy.basin_story, ["read_book" if record.done else "take_seal", "continue"])
		"take_seal":
			_view("seal", 45.0)
			_seal_table()
		"read_book": _open_book()
		"epilogue": _begin_epilogue()
		"skip_epilogue": _finish_epilogue()


func _handle_escape() -> bool:
	if epilogue_playing:
		_finish_epilogue()
		return true
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if drawer.visible or not dialogue.is_open() or _locked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if epilogue_playing and event.keycode in [KEY_F, KEY_ENTER, KEY_SPACE]:
			_finish_epilogue()
			get_viewport().set_input_as_handled()
		elif seal.visible and event.keycode == KEY_F:
			dialogue.trigger_choice(dialogue.active_choice_id())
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
	return point.distance_to(center) <= maxf(22.0, center.distance_to(edge))


func _pick(point: Vector2, pointer: int) -> void:
	if seal.visible:
		if _hit(point, world.seal_center(), 0.30) and seal.start_hold(&"seal"):
			_pointer = pointer
			get_viewport().set_input_as_handled()
		return
	if village >= 0 and not _epilogue_active:
		for local in 2:
			var i := village * 2 + local
			if _placed(i) and _hit(point, world.relic_center(RULES.VILLAGES[village], local), 0.20):
				var line: String = copy.placed % copy.relics[i]
				if _round_count() > village:
					_beat(copy.choices[RULES.TEAMS[village]], String(copy.relics[i]) + "\n" + String(copy.answers[village]), ["go_next", "continue"])
				elif not team.is_empty():
					_case(line)
				get_viewport().set_input_as_handled()
				break


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if book_open and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: _turn_page(-1)
			KEY_RIGHT: _turn_page(1)
			_: return
		get_viewport().set_input_as_handled()
		return
	if _pointer == NO_POINTER:
		return
	var released := false
	if _pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == _pointer and (not event.pressed or event.canceled)
	if released:
		seal.end_hold(&"seal")
		_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_pointer = NO_POINTER
		world.set_seal_press(0.0)


func _close() -> void:
	_stop_hold()
	_end_epilogue()
	world.show_seal_ceremony(false)
	dialogue.hide_dialogue()
	roam.exit_focus()
	village = -1
	team = ""
	_refresh()


func _toggle_journal(open: bool) -> void:
	if book_open:
		if not open:
			book_open = false
			_refresh()
			_seal_table()
		return
	if open and dialogue.is_open():
		_close()
	roam.set_input_enabled(not open)
	hud.set_active(not open and roam.roaming)


func _shortcut(id: String) -> void:
	if book_open:
		match id:
			"next_page": _turn_page(1)
			"prev_page": _turn_page(-1)
			"epilogue": _begin_epilogue()
			"close_book": actions.set_journal_open(false)
		return
	if not copy.stations.has(id):
		return
	actions.set_journal_open(false)
	if dialogue.is_open():
		_close()
	roam.approach_hotspot(id, true)


func _bookmark() -> void:
	TaskLink.remember("hall", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw, "book_page": book_page})


func _leave() -> void:
	_stop_hold()
	_end_epilogue()
	_bookmark()
	TaskLink.leave()
