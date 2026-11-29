extends Node3D

const TASK := "craft_and_stay"
const SITES := ["basket", "homestay", "market"]
const WIRES := ["wire_1", "wire_2", "wire_3"]
const PIPES := ["tank_1", "tank_2", "tank_3"]
const TRANSFERS := {
	"to_maker": ["workshop", "maker"], "to_workshop": ["maker", "workshop"],
	"to_forest": ["workshop", "forest"], "from_forest": ["forest", "workshop"],
}
const COPY := preload("res://tasks/craft_and_stay/content.json")
const RULES := preload("res://tasks/craft_and_stay/rules.gd")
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
var shares := {"maker": 4, "workshop": 5, "forest": 1}
var lamp_pointer := NO_POINTER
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
	seal.hold_progress_changed.connect(world.set_lamp_pull)
	seal.hold_cancelled.connect(_on_lamp_cancelled)
	seal.hold_completed.connect(_light_market)
	paper_sound = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB)
	stamp_sound = FieldAudio.make_player(self, FieldAudio.SFX_STAMP)
	FieldAudio.play_ambience(FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB))
	roam.setup(player, $Camera3D, $HudLayer/HUD/WorldPins, $Targets, world.ground_height,
			world.walkable, Rect2i(-30, -28, 69, 48), 0.5, hud, dialogue)
	for site: String in SITES:
		var stand: Vector3 = world.approach(site)
		roam.register_hotspot(site, world.anchor(site), Vector2(stand.x, stand.z), copy.stations[site], {
			"primary": true, "focus_eye": world.focus_eye(site), "focus_look": world.focus_look(site),
			"focus_fov": 44.0, "reach": 2.3,
		})
	roam.hotspot_arrived.connect(_open_station)
	hud.bind_scene(player, $Targets, copy.stations, copy.season, copy.place)
	hud.interaction_requested.connect(func(site: StringName) -> void: roam.approach_hotspot(String(site)))
	_refresh()
	var stand: Vector3 = world.approach(_next())
	var spawn := Vector2(stand.x, stand.z + 1.05)
	var pose: Dictionary = entry.resume
	var saved := Vector2(float(pose.get("x", spawn.x)), float(pose.get("z", spawn.y)))
	if world.walkable(saved.x, saved.y):
		spawn = saved
	roam.teleport(spawn, float(pose.get("yaw", 0.0)))
	roam.update_camera(1.0)


func _next() -> String:
	if not record.basket_created:
		return "basket"
	return "market" if record.homestay_eco else "homestay"


func _refresh(animate := false) -> void:
	entry = TaskLink.entry(TASK)
	record = entry.record
	world.set_progress(record, animate)
	if record.basket_created:
		shares = {"maker": record.maker_share, "workshop": record.workshop_share, "forest": record.forest_share}
	world.set_shares(shares.maker, shares.workshop, shares.forest)
	hud.set_location(copy.open_season if record.done else copy.season, copy.place)
	hud.set_help(copy.help)
	var rebate := int(entry.progress.get("nextRebate", 0))
	meter.set_standard_readings(entry.progress, copy.rebate % rebate if rebate > 0 else "")
	var marks := [record.basket_created, record.homestay_eco, record.done]
	var steps := []
	var routes := []
	for i in SITES.size():
		var id: String = SITES[i]
		steps.append({"text": copy.steps[i], "done": marks[i]})
		routes.append({"id": id, "label": copy.stations[id]})
	drawer.set_header(copy.title, copy.progress % marks.count(true))
	drawer.set_steps(steps)
	drawer.set_shortcuts(routes)
	var note: String = copy.directions.done if record.done else copy.directions[_next()]
	drawer.set_footer_note(note if entry.done.get("east_hall_beam", false) else copy.locked)


func _beat(who: String, line: String, ids: Array, holding := false, instant := false) -> void:
	var choices := []
	for id: String in ids:
		var disabled := false
		if id in TRANSFERS:
			disabled = int(shares[TRANSFERS[id][0]]) == 0
		elif id in WIRES:
			disabled = WIRES.find(id) < record.wire_count
		elif id in PIPES:
			disabled = PIPES.find(id) < record.filter_count
		choices.append({"id": id, "label": copy.choices[id], "disabled": disabled, "accent": id == "leave"})
	dialogue.show_beat(copy.speakers[who], line, choices, {
		"capture_confirm_keys": not holding,
		"show_continue": false, "instant": instant,
	})


func _open_station(site: String) -> void:
	if not entry.done.get("east_hall_beam", false):
		_beat("designer", copy.locked, ["back", "leave"])
		return
	match site:
		"basket":
			_basket()
		"homestay":
			_homestay()
		"market":
			_market()


func _basket(warning := "") -> void:
	if record.basket_created:
		_beat("liping", copy.basket_record + "\n" + _price_tag(), ["back", "leave"])
	elif record.wire_count == WIRES.size():
		_split(warning)
	else:
		var count: int = record.wire_count
		var line: String = copy.weave if count == 0 else ""
		var hint: String = copy.weave_count % [count, copy.holes[count]]
		if not warning.is_empty():
			line = warning
		_beat("liping", hint if line.is_empty() else line + "\n" + hint,
			["wire_1", "wire_2", "wire_3", "back"])


func _price_tag() -> String:
	var rewards: Dictionary = RULES.split_rewards(int(shares.maker), int(shares.workshop), int(shares.forest))
	if not rewards.is_empty():
		return copy.split_preview % [
			shares.maker, rewards.warmth,
			shares.workshop, rewards.tokens,
			shares.forest, rewards.rebate,
		]
	return copy.split_state % [shares.maker, shares.workshop, shares.forest]


func _split(warning := "", instant := false) -> void:
	var line: String = copy.split_rule if warning.is_empty() else warning
	_beat("designer", _price_tag() + "\n" + line,
		["to_maker", "to_workshop", "to_forest", "from_forest", "approve_split", "back"], false, instant)


func _homestay(warning := "") -> void:
	if record.homestay_eco:
		_beat("afen", copy.house_record, ["back", "leave"])
	elif not record.basket_created:
		_beat("afen", copy.house_wait, ["go_next", "back"])
	elif not record.eco_selected:
		_beat("afen", copy.house_review if record.concrete_reviewed else copy.house_intro,
			["eco_septic", "concrete_lot", "back"])
	elif record.filter_count == PIPES.size():
		_beat("afen", copy.plaque_ready, ["plaque", "back"])
	else:
		var count: int = record.filter_count
		var line: String = copy.pipe_next % [count, copy.pipes[count]]
		if not warning.is_empty():
			line = warning + "\n" + line
		elif count == 0:
			line = copy.eco_start + "\n" + line
		_beat("afen", line, ["tank_1", "tank_2", "tank_3", "back"])


func _market() -> void:
	if not record.homestay_eco:
		_beat("zhou", copy.market_wait, ["go_next", "back"])
		return
	var ids := ["look_basket", "look_tea", "look_goods"]
	if record.done:
		_overlook_market()
		ids.append_array(["back", "leave"])
	else:
		ids.append_array(["take_lamp", "back"])
	_beat("zhou", copy.market_record if record.done else copy.market_ready, ids)


func _submit(op: String, args: Dictionary) -> bool:
	if op not in entry.available or not TaskLink.submit(op, args):
		_refresh()
		_beat("worker", copy.retry, ["back"])
		return false
	_refresh(true)
	return true


func _thread(index: int) -> void:
	if index != record.wire_count:
		_basket(copy.wrong_hole)
	elif _submit("co_create_basket", {"step": "thread", "index": index + 1}):
		FieldAudio.play_sfx(paper_sound)
		_basket(copy.split_intro if record.wire_count == WIRES.size() else "")


func _transfer(id: String) -> void:
	var from: String = TRANSFERS[id][0]
	var to: String = TRANSFERS[id][1]
	if record.basket_created or shares[from] <= 0:
		return
	shares[from] -= 1
	shares[to] += 1
	world.set_shares(shares.maker, shares.workshop, shares.forest)
	_split("", true)
	var idx := ["to_maker", "to_workshop", "to_forest", "from_forest"].find(id)
	if shares[from] > 0:
		dialogue.set_active_choice(idx)


func _approve_split() -> void:
	if shares.maker <= 5 or shares.workshop == 0 or shares.forest == 0:
		_split(copy.split_invalid, true)
		return
	if _submit("co_create_basket", {"step": "split", "maker": shares.maker, "workshop": shares.workshop, "forest": shares.forest}):
		FieldAudio.play_sfx(stamp_sound)
		_beat("liping", copy.basket_receipt + "\n" + _price_tag(), ["continue"])


func _connect_pipe(index: int) -> void:
	if index != record.filter_count:
		_homestay(copy.wrong_pipe)
	elif _submit("upgrade_homestay", {"step": "connect", "index": index + 1}):
		FieldAudio.play_sfx(paper_sound)
		_homestay()


func _give_plaque() -> void:
	if _submit("upgrade_homestay", {"step": "plaque"}):
		FieldAudio.play_sfx(stamp_sound)
		_beat("afen", copy.house_receipt, ["continue"])


func _on_choice(id: String) -> void:
	if id in WIRES:
		_thread(WIRES.find(id))
	elif id in TRANSFERS:
		_transfer(id)
	elif id in PIPES:
		_connect_pipe(PIPES.find(id))
	elif id in copy.stall_notes:
		var speaker := "zhou" if id == "look_goods" else ("afen" if id == "look_tea" else "liping")
		_beat(speaker, copy.stall_notes[id], ["back_to_market", "back"])
	else:
		match id:
			"back", "continue":
				_close()
			"leave":
				_leave()
			"go_next":
				_go_to(_next())
			"approve_split":
				_approve_split()
			"concrete_lot":
				if not record.concrete_reviewed and not _submit("upgrade_homestay", {"step": "proposal", "choice": id}):
					return
				_beat("afen", copy.concrete_warning, ["reconsider", "back"])
			"reconsider":
				_homestay()
			"eco_septic":
				if _submit("upgrade_homestay", {"step": "proposal", "choice": id}):
					_homestay()
			"plaque":
				_give_plaque()
			"back_to_market":
				_market()
			"take_lamp":
				seal.show()
				seal.configure(true, copy.lamp_label, copy.lamp_progress)
				_beat("zhou", copy.lamp_ready, ["back"], true)


func _on_lamp_cancelled(_count: int) -> void:
	world.set_lamp_pull(0.0)
	if roam.active_focus == "market" and seal.visible and not record.done:
		_beat("zhou", "拉手还没按稳，再长按片刻把竹纸主灯全部点亮。", ["back"], true)


func _light_market() -> void:
	lamp_pointer = NO_POINTER
	if roam.active_focus != "market" or not seal.visible:
		return
	seal.hide()
	if _submit("open_market", {"step": "light"}):
		FieldAudio.play_sfx(stamp_sound)
		_overlook_market()
		_beat("afen", copy.market_receipt, ["continue", "leave"])


func _overlook_market() -> void:
	roam.enter_focus("market", world.focus_eye("market_open"), world.focus_look("market_open"), 58.0)
	if EntryPreferences.reduced_motion:
		roam.update_camera(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if drawer.visible or not dialogue.is_open() or record.done:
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
		"basket":
			if dialogue.choice_item("wire_1") == null:
				return
			for i in WIRES.size():
				targets.append(world.wire_center(i))
			var index := _closest(point, targets, 0.07)
			if index < 0:
				return
			_thread(index)
		"homestay":
			if dialogue.choice_item("plaque") != null:
				targets.append(world.plaque_center())
				if _closest(point, targets, 0.22) < 0:
					return
				_give_plaque()
			elif dialogue.choice_item("tank_1") != null:
				for i in PIPES.size():
					targets.append(world.tank_center(i))
				var index := _closest(point, targets, 0.32)
				if index < 0:
					return
				_connect_pipe(index)
			else:
				return
		"market":
			targets.append(world.lamp_center())
			if not seal.visible or _closest(point, targets, 0.40) < 0:
				return
			if seal.start_hold(&"lamp"):
				lamp_pointer = pointer
		_:
			return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if lamp_pointer == NO_POINTER:
		return
	var released := false
	if lamp_pointer == MOUSE_POINTER and event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = event.index == lamp_pointer and not event.pressed
	if released:
		seal.end_hold(&"lamp")
		lamp_pointer = NO_POINTER
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		lamp_pointer = NO_POINTER
		world.set_lamp_pull(0.0)


func _handle_escape() -> bool:
	if not roam.roaming or dialogue.is_open():
		_close()
		return true
	return false


func _close() -> void:
	lamp_pointer = NO_POINTER
	seal.cancel_hold()
	seal.hide()
	world.set_lamp_pull(0.0)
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
	TaskLink.remember("market", {"x": player.position.x, "z": player.position.z, "yaw": roam.cam_yaw})
	TaskLink.leave()
