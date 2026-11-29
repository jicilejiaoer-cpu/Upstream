extends Node3D

const TASK := "longwuli_home"
const SITES := ["terrace", "poster", "office", "dinner", "school"]
const ISSUES := ["noise", "poster", "operations"]
const DISHES := ["bamboo_pork", "honey_cake", "sourdough", "spring_tea"]
const TERMS := ["quiet", "elder_seats", "volunteer"]
const NIGHTS := ["wednesday", "friday"]
const COPY := preload("res://tasks/longwuli_home/content.json")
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
var letter_pointer := NO_POINTER
var selected_night := ""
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
	seal.hold_progress_changed.connect(world.set_letter_offer)
	seal.hold_cancelled.connect(_on_letter_cancelled)
	seal.hold_completed.connect(_hire)
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sound = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-40, -24, 86, 52), 0.5, hud, dialogue)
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
	var spawn := Vector2(stand.x, stand.z + 0.85)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	elif not world.walkable(spawn.x, spawn.y):
		spawn = Vector2(stand.x, stand.z)
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _marked(field: String, index: int) -> bool:
	return (int(record[field]) & (1 << index)) != 0


func _next() -> String:
	for i in ISSUES.size():
		if not _marked("friction_mask", i):
			return SITES[i]
	return "school" if record.dinner_shared else "dinner"


func _locked() -> bool:
	return not entry.done.get("good_neighbor_pact", false)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	hud.set_location(copy.school_period if record.dinner_shared else copy.period, copy.place)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var marks := [_marked("friction_mask", 0), _marked("friction_mask", 1),
			_marked("friction_mask", 2), record.dinner_shared, record.done]
	var steps := []
	var shortcuts := []
	for i in SITES.size():
		var site: String = SITES[i]
		steps.append({"text": copy.steps[i], "done": marks[i]})
		shortcuts.append({"id": site, "label": copy.stations[site]})
	drawer.set_header(copy.title, copy.progress % marks.count(true))
	drawer.set_steps(steps)
	drawer.set_shortcuts(shortcuts)
	drawer.set_footer_note(copy.locked if _locked() else copy.directions["done" if record.done else _next()])


func _tea_source() -> String:
	return copy.spring_name_class_one if FieldMeterStrip.water_tier(int(entry.progress.clarity)) == 3 else copy.spring_name


func _beat(speaker: String, line: String, ids: Array, holding := false) -> void:
	var choices := []
	for id: String in ids:
		var label: String = copy.choices[id]
		if id == "spring_tea":
			label = label % _tea_source()
		if id in DISHES and _marked("dish_mask", DISHES.find(id)):
			label += " ✓"
		elif id in TERMS and _marked("term_mask", TERMS.find(id)):
			label += " ✓"
		elif id in NIGHTS and _marked("course_mask", NIGHTS.find(id)):
			label += " ✓"
		choices.append({"id": id, "label": label, "accent": id == "leave"})
	dialogue.show_beat(copy.speakers[speaker], line, choices, {
		"capture_confirm_keys": not holding, "show_continue": false,
	})


func _view(site: String, shot: String, fov: float) -> void:
	roam.enter_focus(site, world.focus_eye(shot), world.focus_look(shot), fov)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)


func _open_station(site: String) -> void:
	selected_night = ""
	if _locked():
		_beat("worker", copy.locked, ["back", "leave"])
		return
	match site:
		"terrace", "poster", "office":
			_issue(SITES.find(site))
		"dinner":
			if not record.frictions_resolved:
				_beat("zhou", copy.dinner_wait, ["go_next", "back"])
			elif record.dinner_shared:
				_beat("zhou", copy.dinner_archive, ["hear_history", "pact", "continue"])
			elif record.history_heard:
				_pact(copy.pact_intro)
			else:
				_table(copy.table_ready if record.dish_mask == 15 else copy.dinner_intro)
		"school":
			if not record.dinner_shared:
				_beat("jiang", copy.school_wait, ["go_next", "back"])
			elif record.done:
				_view("school", "night_class", 51.0)
				_timetable(copy.school_archive)
			else:
				_timetable(copy.letter_ready if record.course_mask == 3 else copy.school_intro)


func _issue(index: int, inspect := false) -> void:
	var id: String = ISSUES[index]
	var heard := _marked("friction_mask", index)
	if inspect and not heard:
		if not _submit("resolve_frictions", {"issue": id}):
			return
		FieldAudio.play_sfx(paper_sound)
		heard = true
	var line: String = copy.heard_issues[id] if heard else copy.intro_issues[id]
	if (index == 0 and record.dinner_shared) or (index == 1 and record.history_heard) or (index == 2 and record.done):
		line = copy.resolved_issues[id]
	var ids := [id, "back"] if not heard else (["go_next", "continue"] if not record.done else ["continue", "leave"])
	_beat(["granny", "maker", "cadre"][index], line, ids)


func _table(line: String) -> void:
	var ids: Array = ["hear_history"] if record.dish_mask == 15 else DISHES.duplicate()
	ids.append("back")
	_beat("zhou", line, ids)


func _serve(id: String) -> void:
	if not _marked("dish_mask", DISHES.find(id)) and not _submit("share_dinner", {"step": "serve", "dish": id}):
		return
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.served[id]
	if id == "spring_tea":
		line = line % _tea_source()
	if record.dish_mask == 15:
		line += "\n" + String(copy.table_ready)
	_table(line)


func _history() -> void:
	_view("dinner", "feast", 48.0)
	_beat("kang", copy.history_1968, ["story_1981", "back"])


func _pact(line: String, speaker := "zhou") -> void:
	var ids := TERMS.duplicate()
	if record.dinner_shared:
		ids.append("continue")
	elif record.term_mask == 7:
		ids.append_array(["sign", "back"])
	else:
		ids.append("back")
	_beat(speaker, line, ids)


func _term(id: String) -> void:
	var index := TERMS.find(id)
	if not _marked("term_mask", index) and not _submit("share_dinner", {"step": "term", "term": id}):
		return
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.terms[id]
	if record.term_mask == 7 and not record.dinner_shared:
		line += "\n" + String(copy.sign_ready)
	_pact(line)


func _timetable(line: String) -> void:
	selected_night = ""
	var ids := NIGHTS.duplicate()
	if record.course_mask == 3:
		ids.append("read_letter")
	if record.done:
		ids.append_array(["continue", "leave"])
	else:
		ids.append("back")
	_beat("lin" if record.done else "liping", line, ids)


func _night(night: String) -> void:
	selected_night = night
	if _marked("course_mask", NIGHTS.find(night)):
		_beat("jiang" if night == "wednesday" else "maker", copy.course_records[night], ["timetable", "back"])
	else:
		_lesson(copy.course_questions[night])


func _lesson(line: String) -> void:
	_beat("jiang" if selected_night == "wednesday" else "maker", line, ["craft", "digital", "timetable"])


func _schedule(lesson: String) -> void:
	if selected_night not in NIGHTS:
		return
	var correct := "craft" if selected_night == "wednesday" else "digital"
	if lesson != correct:
		_lesson(copy.course_errors[selected_night])
		return
	var night := selected_night
	if not _submit("hire_manager", {"step": "course", "night": night, "lesson": lesson}):
		return
	FieldAudio.play_sfx(paper_sound)
	var line: String = copy.course_records[night]
	if record.course_mask == 3:
		line += "\n" + String(copy.letter_ready)
	_timetable(line)


func _letter() -> void:
	_view("school", "hire", 43.0)
	if record.done:
		_beat("lin", copy.letter_archive, ["timetable", "continue", "leave"])
		return
	FieldAudio.play_sfx(paper_sound)
	seal.show()
	seal.configure(true, copy.hold_label, copy.hold_progress)
	_beat("worker", copy.letter_prompt, ["put_down"], true)


func _stop_hold() -> void:
	letter_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	world.set_letter_offer(0.0)


func _on_letter_cancelled(_count: int) -> void:
	world.set_letter_offer(0.0)
	if roam.active_focus == "school" and seal.visible and not record.done:
		_beat("worker", "聘书还没递稳，再长按一会儿交到林经理手里。", ["put_down"], true)


func _hire() -> void:
	if roam.active_focus != "school" or not seal.visible:
		return
	_stop_hold()
	var funds_before := int(entry.progress.tokens)
	if _submit("hire_manager", {"step": "hire"}):
		FieldAudio.play_sfx(stamp_sound)
		_view("school", "night_class", 51.0)
		_beat("lin", copy.hired % [entry.progress.warmth, int(entry.progress.tokens) - funds_before], ["timetable", "continue", "leave"])


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("worker", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	if id in ISSUES:
		_issue(ISSUES.find(id), true)
	elif id in DISHES:
		_serve(id)
	elif id in TERMS:
		_term(id)
	elif id in NIGHTS:
		_night(id)
	else:
		match id:
			"back", "continue":
				_close()
			"leave":
				_leave()
			"go_next":
				_go_to(_next())
			"hear_history":
				_history()
			"story_1981":
				_beat("kang", copy.history_1981, ["pact" if record.history_heard else "large_poster", "back"])
			"large_poster":
				if _submit("share_dinner", {"step": "listen"}):
					FieldAudio.play_sfx(paper_sound)
					_pact(copy.new_poster, "maker")
			"pact":
				_pact(copy.pact_intro)
			"sign":
				if _submit("share_dinner", {"step": "sign"}):
					FieldAudio.play_sfx(paper_sound)
					_beat("kang", copy.signed % entry.progress.warmth, ["go_next", "continue"])
			"craft", "digital":
				_schedule(id)
			"timetable", "put_down":
				if seal.visible:
					_stop_hold()
				_view("school", "school", 45.0)
				_timetable(copy.school_archive if record.done else copy.school_intro)
			"read_letter":
				_letter()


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


func _closest(point: Vector2, targets: Array[Vector3], radius: float) -> int:
	var nearest := -1
	var best := INF
	for i in targets.size():
		var target: Vector3 = targets[i]
		if roam.camera.is_position_behind(target):
			continue
		var center := roam.camera.unproject_position(target)
		var edge := roam.camera.unproject_position(target + roam.camera.global_basis.x * radius)
		var distance := point.distance_to(center)
		if distance < best and distance <= maxf(21.0, center.distance_to(edge)):
			nearest = i
			best = distance
	return nearest


func _pick(point: Vector2, pointer: int) -> void:
	var id := ""
	var site := roam.active_focus
	var targets: Array[Vector3] = []
	match site:
		"terrace", "poster", "office":
			var i := SITES.find(site)
			targets.append(world.friction_center(i))
			if _closest(point, targets, 0.26) >= 0:
				id = ISSUES[i]
		"dinner":
			if dialogue.choice_item(DISHES[0]) != null:
				for i in DISHES.size():
					targets.append(world.dish_center(i))
				var i := _closest(point, targets, 0.22)
				if i >= 0:
					id = DISHES[i]
			elif dialogue.choice_item("hear_history") != null and _closest(point, [world.cup_center()], 0.16) >= 0:
				id = "hear_history"
			elif _closest(point, [world.covenant_center()], 0.24) >= 0:
				id = "sign" if dialogue.choice_item("sign") != null else "pact"
		"school":
			if seal.visible and _closest(point, [world.letter_center()], 0.29) >= 0:
				if seal.start_hold(&"letter"):
					letter_pointer = pointer
				get_viewport().set_input_as_handled()
				return
			if dialogue.choice_item("read_letter") != null and _closest(point, [world.letter_center()], 0.27) >= 0:
				id = "read_letter"
			elif dialogue.choice_item("wednesday") != null:
				for i in NIGHTS.size():
					targets.append(world.lesson_center(i))
				var i := _closest(point, targets, 0.23)
				if i >= 0:
					id = NIGHTS[i]
	if not id.is_empty() and dialogue.trigger_choice(id):
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if letter_pointer == NO_POINTER:
		return
	var released := false
	if letter_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == letter_pointer and (not event.pressed or event.canceled)
	if released:
		seal.end_hold(&"letter")
		letter_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		letter_pointer = NO_POINTER
		world.set_letter_offer(0.0)


func _close() -> void:
	_stop_hold()
	selected_night = ""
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
	TaskLink.remember("school", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
