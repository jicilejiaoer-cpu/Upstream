extends Node3D

const TASK := "spring_thunder"
const OPS := ["patrol_xiaolin", "settle_chen_loan", "hire_liping", "retest_water"]
const COPY := preload("res://tasks/spring_thunder/content.json")
const PAYMENT := preload("res://tasks/spring_thunder/rules.gd").PAYMENT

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
var sampled := false
var paper_sfx: AudioStreamPlayer
var stamp_sfx: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	drawer.bind_top_actions(actions)
	actions.set_map_back_text(entry.back)
	actions.escape_handler = _handle_escape
	actions.journal_toggled.connect(_toggle_journal)
	actions.map_requested.connect(_leave)
	drawer.shortcut_pressed.connect(_go_to)
	dialogue.choice_selected.connect(_on_choice)
	dialogue.advance_requested.connect(_resume_walk)
	seal.hold_progress_changed.connect(world.set_seal_progress)
	seal.hold_cancelled.connect(_on_seal_cancelled)
	seal.hold_completed.connect(_stamp)
	paper_sfx = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sfx = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, _height, _walkable,
			Rect2i(-16, -9, 39, 20), 0.5, hud, dialogue)
	var labels := {}
	for i in OPS.size():
		var stand: Vector3 = world.approach(i)
		var label: String = copy.stations[i].label
		labels[OPS[i]] = label
		roam.register_hotspot(OPS[i], stand + Vector3(0, 1.15, -1.25), Vector2(stand.x, stand.z), label, {
			"primary": true, "focus_eye": world.focus_eye(i), "focus_look": world.focus_look(i),
			"focus_fov": 42.0, "reach": 2.25,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, labels, copy.night, copy.night_place)
	hud.interaction_requested.connect(func(_id: StringName) -> void: _interact())
	_refresh()
	var stand: Vector3 = world.approach(_station())
	var spawn := Vector2(stand.x, stand.z + 1.25)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if _walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)
	roam.update_world_pins()


func _station() -> int:
	var record: Dictionary = entry.record
	if record.liping_hired:
		return 3
	if record.chen_settled:
		return 2
	return 0 if record.xiaolin_choice == "" else 1


func _refresh(animate_season := false) -> void:
	entry = TaskLink.entry(TASK)
	var current := _station()
	var winter := current == 3
	var done: bool = entry.record.done
	world.set_winter(winter, animate_season)
	world.set_sample_drawn(done or sampled)
	world.set_retest_stamped(done)
	$Fieldworker/Torch.visible = not winter
	var music := get_node_or_null("/root/FieldMusic")
	if music != null and music.has_method("set_mood"):
		music.call("set_mood", "daylight" if winter else "rain_night")
	hud.set_location(copy.winter if winter else copy.night, copy.winter_place if winter else copy.night_place)
	hud.set_help(copy.winter_guide if winter else copy.guide)
	meter.set_standard_readings(entry.progress, copy.finished if done else "")
	var steps := []
	for i in OPS.size():
		steps.append({"text": copy.stations[i].step, "done": i < current or done})
		roam.set_hotspot_enabled(OPS[i], i == current)
	drawer.set_header(copy.title, copy.finished if done else copy.stations[current].label)
	drawer.set_steps(steps)
	drawer.set_shortcuts([{"id": OPS[current], "label": copy.stations[current].label}], 1)
	var note: String = copy.season_note if winter else copy.roam_next % copy.stations[current].label
	if not entry.done.get("shanshui_ledger", false):
		note = copy.locked
	elif entry.available.is_empty() and not done:
		note = copy.short
	drawer.set_footer_note(note)


func _interact() -> void:
	hud.refresh()
	if roam.roaming and not drawer.visible and hud.current:
		roam.approach_hotspot(String(hud.current.action_id))


func _open_station(id: String) -> void:
	var index := _station()
	if id != OPS[index]:
		roam.exit_focus()
		return
	var station: Dictionary = copy.stations[index]
	world.set_station_pose(index, &"nod" if entry.record.done else &"talk")
	if entry.record.done:
		_receipt("done", ["leave", "back"])
	elif not entry.done.get("shanshui_ledger", false):
		_beat(station.speaker, copy.locked, ["leave", "back"])
	elif id not in entry.available:
		_beat(station.speaker, copy.short, ["leave", "back"])
	else:
		var choices: Array = [
			["advance", "report", "back"],
			["settle_chen_loan", "buyout_force", "back"],
			["hire_liping", "back"],
			["draw_sample", "back"],
		][index]
		_beat(station.speaker, station.text, choices)


func _beat(speaker: String, line: String, ids: Array, stamping := false) -> void:
	var choices := []
	for id: String in ids:
		choices.append({"id": id, "label": copy.choices[id],
			"disabled": id == "advance" and int(entry.progress.tokens) < PAYMENT,
			"accent": id == "leave"})
	dialogue.show_beat(speaker, line, choices, {"capture_confirm_keys": not stamping,
		"show_continue": false})


func _receipt(key: String, ids: Array) -> void:
	var lines: Array = copy.receipts[key]
	_beat(lines[0], lines[1], ids)


func _on_choice(choice: String) -> void:
	match choice:
		"back", "continue":
			_resume_walk()
		"leave":
			_leave()
		"draw_sample":
			if roam.active_focus != "retest_water" or "retest_water" not in entry.available:
				return
			sampled = true
			world.set_sample_drawn(true)
			FieldAudio.play_sfx(paper_sfx)
			seal.show()
			seal.configure(true, copy.seal)
			var lines: Array = copy.receipts.compare
			_beat(lines[0], lines[1], ["back"], true)
		"advance", "report":
			_submit("patrol_xiaolin", {"choice": choice}, choice)
		"settle_chen_loan", "buyout_force":
			var mode := "charter_fleet" if choice == "settle_chen_loan" else choice
			_submit("settle_chen_loan", {"choice": mode}, choice)
		"hire_liping":
			_submit("hire_liping", {}, choice)


func _submit(op: String, args: Dictionary, receipt: String) -> void:
	if op != roam.active_focus or op not in entry.available:
		return
	if not TaskLink.submit(op, args):
		entry = TaskLink.entry(TASK)
		_beat(copy.title, copy.retry, ["back"])
		return
	entry = TaskLink.entry(TASK)
	world.set_station_pose(_station(), &"nod")
	if op == "retest_water":
		world.set_retest_stamped(true)
	FieldAudio.play_sfx(stamp_sfx if op == "retest_water" else paper_sfx)
	meter.set_standard_readings(entry.progress, copy.finished if entry.record.done else "")
	_receipt(receipt, ["leave", "back"] if entry.record.done else ["continue"])


func _on_seal_cancelled(_count: int) -> void:
	world.set_seal_progress(0.0)
	_beat("老茶农", "手抬早了些，朱印还没吃进复测单。按稳长按按钮或空格键，等印环合拢再松手。", ["back"], true)


func _stamp() -> void:
	if sampled and seal.visible:
		seal.hide()
		world.set_seal_progress(0.0)
		_submit("retest_water", {}, "done")


func _handle_escape() -> bool:
	if not roam.roaming or dialogue.is_open():
		_resume_walk()
		return true
	return false


func _resume_walk() -> void:
	seal.cancel_hold()
	seal.hide()
	world.set_seal_progress(0.0)
	world.set_station_pose(_station(), &"idle")
	sampled = false
	dialogue.hide_dialogue()
	roam.exit_focus()
	_refresh(true)


func _toggle_journal(open: bool) -> void:
	if open and dialogue.is_open():
		_resume_walk()
	roam.set_input_enabled(not open)
	hud.set_active(not open and roam.roaming)


func _go_to(id: String) -> void:
	actions.set_journal_open(false)
	roam.approach_hotspot(id, true)


func _leave() -> void:
	seal.cancel_hold()
	TaskLink.remember("lake", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()


func _height(_x: float, _z: float) -> float:
	return 0.0


func _walkable(x: float, z: float) -> bool:
	return x >= -8.0 and x <= 11.0 and z >= -4.5 and z <= 5.0
