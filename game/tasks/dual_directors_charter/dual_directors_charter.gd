extends Node3D

const TASK := "dual_directors_charter"
const SITES := ["map", "charter", "bus", "trail", "watch"]
const VALLEY_SITES := ["trail", "watch"]
const DIRECTORS := ["environment", "aesthetics"]
const COPY := preload("res://tasks/dual_directors_charter/content.json")
const WATCH_SECONDS := 5.0
const PHASE_COST := preload("res://tasks/dual_directors_charter/rules.gd").COST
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
var in_valley := false
var on_bus := false
var lights_off := false
var watch_elapsed := 0.0
var _watch_started_us := -1
var _watch_stage := 0
var _note_open := false
var _director := -1
var _seal_pointer := NO_POINTER
var _paper: AudioStreamPlayer
var _stamp: AudioStreamPlayer
var _campus_sound: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	var pose: Dictionary = entry.resume
	in_valley = record.creek_arrived and bool(pose.get("valley", true))
	world.set_valley(in_valley)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.map_requested.connect(_leave)
	actions.journal_toggled.connect(_toggle_journal)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	seal.hold_progress_changed.connect(_press)
	seal.hold_cancelled.connect(_on_seal_cancelled)
	seal.hold_completed.connect(_sign)
	_paper = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	_stamp = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	_campus_sound = FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB)
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-37, -22, 78, 48), 0.5, hud, dialogue)
	for site: String in SITES:
		var stand: Vector3 = world.approach(site)
		roam.register_hotspot(site, world.anchor(site), Vector2(stand.x, stand.z), copy.stations[site], {
			"primary": true, "focus_eye": world.focus_eye(site), "focus_look": world.focus_look(site),
			"focus_fov": 45.0, "reach": 2.3,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.campus_period, copy.campus)
	hud.interaction_requested.connect(func(site: StringName) -> void: roam.approach_hotspot(String(site)))
	_set_region(in_valley)
	_refresh()
	var first := _next()
	if in_valley and not record.done:
		first = "trail"
	var stand: Vector3 = world.approach(first)
	var spawn := Vector2(stand.x, stand.z)
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)
	if record.bus_boarded and not record.creek_arrived:
		_ride()


func _next() -> String:
	if not record.phase_two_expanded:
		return "map"
	if not record.directors_signed:
		return "charter"
	return "watch" if in_valley else "bus"


func _missing() -> String:
	var weekend: bool = entry.done.get("viral_weekend", false)
	var home: bool = entry.done.get("longwuli_home", false)
	if not weekend and not home:
		return copy.locked_both
	if not weekend:
		return copy.locked_weekend
	return "" if home else copy.locked_home


func _set_region(valley: bool) -> void:
	in_valley = valley
	world.set_valley(valley)
	for site: String in SITES:
		roam.set_hotspot_enabled(site, valley == (site in VALLEY_SITES))
	if valley:
		_campus_sound.stop()
	else:
		FieldAudio.play_ambience(_campus_sound)


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	hud.set_location(copy.valley_period if in_valley else copy.campus_period, copy.valley if in_valley else copy.campus)
	hud.set_help(copy.help)
	meter.set_standard_readings(entry.progress, copy.rebate % entry.progress.nextRebate)
	var marks := [record.map_inspected, record.phase_two_expanded, record.directors_signed, record.creek_arrived, record.done]
	var steps := []
	var shortcuts := []
	for i in SITES.size():
		var site: String = SITES[i]
		steps.append({"text": copy.steps[i], "done": marks[i]})
		if in_valley == (site in VALLEY_SITES):
			shortcuts.append({"id": site, "label": copy.stations[site]})
	drawer.set_header(copy.title, copy.progress % marks.count(true))
	drawer.set_steps(steps)
	drawer.set_shortcuts(shortcuts)
	var missing := _missing()
	drawer.set_footer_note(missing if not missing.is_empty() else copy.directions["done" if record.done else _next()])


func _beat(speaker: String, line: String, ids: Array, minimal := false, holding := false) -> void:
	var choices := []
	for id: String in ids:
		var label: String = copy.choices[id]
		if id in DIRECTORS and _signed(DIRECTORS.find(id)):
			label += " ✓"
		choices.append({"id": id, "label": label, "accent": id == "leave"})
	dialogue.fog.visible = not minimal
	dialogue.show_beat("" if speaker.is_empty() else String(copy.speakers[speaker]), line, choices, {
		"minimal": minimal, "instant": minimal or EntryPreferences.reduced_motion,
		"capture_confirm_keys": not holding, "show_continue": false,
	})


func _view(site: String, shot: String, fov: float) -> void:
	roam.enter_focus(site, world.focus_eye(shot), world.focus_look(shot), fov)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)


func _open_station(site: String) -> void:
	var missing := _missing()
	if not missing.is_empty():
		_beat("worker", missing, ["back", "leave"])
		return
	match site:
		"map":
			if record.phase_two_expanded:
				_beat("chen", copy.map_archive, ["go_next", "continue"])
			elif record.map_inspected:
				_map_page()
			else:
				_beat("chen", copy.map_intro, ["inspect", "back"])
		"charter":
			if record.phase_two_expanded:
				_charter(copy.signed if record.directors_signed else copy.charter_intro)
			else:
				_beat("principal", copy.charter_wait, ["go_next", "back"])
		"bus":
			if record.directors_signed:
				world.set_bus_open(true)
				_beat("zhou", copy.bus_ready, ["board", "back"])
			else:
				_beat("zhou", copy.bus_wait, ["go_next", "back"])
		"trail":
			_beat("guide", copy.trail, ["walk_trail", "return_bus", "continue"])
		"watch":
			if record.done:
				_replay()
			elif record.creek_arrived:
				_watch_prompt()


func _map_page() -> void:
	var ids := []
	var line: String = copy.map_read
	var funds := int(entry.progress.tokens)
	if funds >= PHASE_COST:
		ids.append("fund")
	else:
		line += "\n" + (String(copy.shortfall) % [funds, PHASE_COST - funds])
	ids.append_array(["back", "leave"])
	_beat("chen", line, ids)


func _signed(index: int) -> bool:
	return (int(record.seal_mask) & (1 << index)) != 0


func _charter(line: String) -> void:
	var ids := DIRECTORS.duplicate()
	if record.directors_signed:
		ids.append("go_next")
	ids.append("continue")
	_beat("principal", line, ids)


func _read_role(index: int) -> void:
	_director = index
	var id: String = DIRECTORS[index]
	FieldAudio.play_sfx(_paper)
	if _signed(index):
		_beat("principal" if index == 0 else "zhang", copy.roles[id], ["charter_pages", "continue"])
		return
	seal.show()
	seal.configure(true, copy.hold_label, copy.hold_progress)
	_beat("principal" if index == 0 else "zhang", copy.roles[id], ["put_down"], false, true)


func _press(value: float) -> void:
	if _director >= 0:
		world.set_seal_press(_director, value)


func _stop_hold() -> void:
	_seal_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	_press(0.0)
	_director = -1


func _on_seal_cancelled(_count: int) -> void:
	_press(0.0)
	if seal.visible and _director >= 0 and roam.active_focus == "charter":
		_beat("principal" if _director == 0 else "zhang", "顾问印还没按稳，再长按一会儿把职责写入村规。", ["put_down"], false, true)


func _sign() -> void:
	if not seal.visible or _director < 0 or roam.active_focus != "charter":
		return
	var id: String = DIRECTORS[_director]
	_stop_hold()
	if _submit("sign_directors", {"director": id}):
		FieldAudio.play_sfx(_stamp)
		_charter(copy.signed if record.directors_signed else copy.one_seal)


func _ride() -> void:
	on_bus = true
	world.set_bus_open(false)
	FieldAudio.play_sfx(_paper)
	_view("trail" if in_valley else "bus", "ride", 48.0)
	_beat("ajie", copy.return_ride if in_valley else copy.ride, ["arrive", "cancel_ride"])


func _arrive() -> void:
	if not on_bus:
		return
	if not in_valley and not record.creek_arrived and not _submit("watch_fireflies", {"step": "arrive"}):
		return
	FieldAudio.play_sfx(_paper)
	_close()
	_set_region(not in_valley)
	_refresh()
	var site := "trail" if in_valley else "bus"
	roam.open_focus_direct(site)
	world.set_bus_open(true)


func _watch_prompt() -> void:
	_view("watch", "watch", 45.0)
	_beat("guide", copy.watch_lit, ["toggle_lights", "back"], true)


func _toggle_lights() -> void:
	if not in_valley or roam.active_focus != "watch" or not record.creek_arrived or record.done:
		return
	if lights_off:
		_reset_watch()
		_watch_prompt()
		return
	lights_off = true
	_watch_started_us = Time.get_ticks_usec()
	_watch_stage = 0
	watch_elapsed = 0.0
	world.set_watch(0.0, true, false)
	_view("watch", "swarm", 51.0)
	meter.hide()
	hud.hide()
	_beat("", copy.watch_quiet, ["toggle_lights", "back"], true)
	dialogue.choice_box.hide()


func _reset_watch() -> void:
	lights_off = false
	watch_elapsed = 0.0
	_watch_started_us = -1
	_watch_stage = 0
	if dialogue and dialogue.subtitle_label:
		dialogue.subtitle_label.modulate.a = 1.0
	world.set_watch(0.0, false, false)
	meter.show()
	hud.show()


func _process(_delta: float) -> void:
	if _watch_started_us < 0:
		return
	if not in_valley or roam.active_focus != "watch" or drawer.visible or not dialogue.is_open():
		_reset_watch()
		return
	watch_elapsed = minf(WATCH_SECONDS, float(Time.get_ticks_usec() - _watch_started_us) / 1_000_000.0)
	world.set_watch(watch_elapsed, true, false)
	if not EntryPreferences.reduced_motion and dialogue.subtitle_label:
		if watch_elapsed >= 3.0 and _watch_stage < 2:
			_watch_stage = 2
			dialogue.subtitle_label.text = "溪边一点微光亮起来了……"
			dialogue.subtitle_label.visible_characters = -1
		elif watch_elapsed >= 1.6 and _watch_stage < 1:
			_watch_stage = 1
			dialogue.subtitle_label.text = "溪风掠过青苔泥岸，把黑暗还给山谷……"
			dialogue.subtitle_label.visible_characters = -1
		dialogue.subtitle_label.modulate.a = lerpf(0.88, 0.52, clampf(watch_elapsed / 3.0, 0.0, 1.0)) if watch_elapsed < 3.0 else lerpf(0.52, 0.90, clampf((watch_elapsed - 3.0) / 1.5, 0.0, 1.0))
	if watch_elapsed < WATCH_SECONDS:
		return
	_watch_started_us = -1
	if dialogue.subtitle_label:
		dialogue.subtitle_label.modulate.a = 1.0
	if not _submit("watch_fireflies", {"step": "observe"}):
		_reset_watch()
		return
	_replay()
	_open_note()


func _replay() -> void:
	_watch_started_us = -1
	lights_off = true
	watch_elapsed = WATCH_SECONDS
	meter.hide()
	hud.hide()
	_view("watch", "swarm", 51.0)
	world.set_watch(watch_elapsed, true, true)
	_beat("", "", ["open_note", "continue", "leave"], true)


func _open_note() -> void:
	if not record.done:
		return
	_note_open = true
	var water := int(entry.progress.clarity)
	var line: String = copy.note_first % water if FieldMeterStrip.water_tier(water) == 3 else copy.note % [water, FieldMeterStrip.water_class(water)]
	drawer.set_header(copy.note_title, copy.note_date)
	drawer.set_steps([])
	drawer.set_footer_note(line)
	drawer.set_shortcuts([{"id": "watch_replay", "label": copy.choices.watch_replay}])
	dialogue.choice_box.hide()
	dialogue.set_process_unhandled_input(false)
	FieldAudio.play_sfx(_paper)
	actions.set_journal_open(true)


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("worker", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _on_choice(id: String) -> void:
	match id:
		"back", "continue", "cancel_ride":
			_close()
		"leave":
			_leave()
		"go_next":
			_go_to(_next())
		"inspect":
			if _submit("expand_phase_two", {"step": "inspect"}):
				FieldAudio.play_sfx(_paper)
				_map_page()
		"fund":
			if _submit("expand_phase_two", {"step": "fund"}):
				FieldAudio.play_sfx(_stamp)
				_beat("chen", copy.funded, ["go_next", "continue"])
		"charter_pages", "put_down":
			_stop_hold()
			_charter(copy.signed if record.directors_signed else copy.charter_intro)
		"environment", "aesthetics":
			_read_role(DIRECTORS.find(id))
		"board":
			if record.bus_boarded or _submit("watch_fireflies", {"step": "board"}):
				_ride()
		"return_bus":
			_ride()
		"arrive":
			_arrive()
		"walk_trail":
			_go_to("watch")
		"toggle_lights":
			_toggle_lights()
		"open_note":
			_open_note()


func _handle_escape() -> bool:
	if seal.visible:
		dialogue.trigger_choice("put_down")
		return true
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if drawer.visible or not dialogue.is_open() or not _missing().is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if seal.visible and event.keycode == KEY_F:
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
	return point.distance_to(center) <= maxf(21.0, center.distance_to(edge))


func _pick(point: Vector2, pointer: int) -> void:
	var id := ""
	match roam.active_focus:
		"map":
			if _hit(point, world.map_center(), 0.39):
				id = "inspect"
		"charter":
			if seal.visible:
				if _hit(point, world.seal_center(_director), 0.25):
					if seal.start_hold(&"director"):
						_seal_pointer = pointer
					get_viewport().set_input_as_handled()
				return
			for i in DIRECTORS.size():
				if _hit(point, world.seal_center(i), 0.18):
					id = DIRECTORS[i]
					break
		"bus", "trail":
			if not on_bus and _hit(point, world.bus_center(), 0.46):
				id = "return_bus" if in_valley else "board"
		"watch":
			if not record.done:
				id = "toggle_lights"
	if not id.is_empty() and dialogue.trigger_choice(id):
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not drawer.visible and roam.active_focus == "watch" and dialogue.is_open() and not record.done:
		if event.pressed and not event.echo:
			_toggle_lights()
		get_viewport().set_input_as_handled()
		return
	if _seal_pointer == NO_POINTER:
		return
	var released := false
	if _seal_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == _seal_pointer and (not event.pressed or event.canceled)
	if released:
		seal.end_hold(&"director")
		_seal_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		_seal_pointer = NO_POINTER
		_press(0.0)
		if _watch_started_us >= 0:
			_reset_watch()
			_watch_prompt()


func _close() -> void:
	_stop_hold()
	_reset_watch()
	on_bus = false
	world.set_bus_open(false)
	dialogue.hide_dialogue()
	roam.exit_focus()
	_refresh()


func _toggle_journal(open: bool) -> void:
	if _note_open:
		if not open:
			_note_open = false
			dialogue.set_process_unhandled_input(true)
			_refresh()
			_replay()
		return
	if open and dialogue.is_open():
		_close()
	roam.set_input_enabled(not open)
	hud.set_active(not open and roam.roaming)


func _go_to(site: String) -> void:
	if site == "watch_replay":
		actions.set_journal_open(false)
		return
	if site not in SITES or (site in VALLEY_SITES) != in_valley:
		return
	actions.set_journal_open(false)
	if dialogue.is_open():
		_close()
	roam.approach_hotspot(site, true)


func _leave() -> void:
	_stop_hold()
	_reset_watch()
	var site := String(entry.site)
	TaskLink.remember(site if site in ["school", "library", "nature"] else "school", {
		"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw, "valley": in_valley,
	})
	TaskLink.leave()
