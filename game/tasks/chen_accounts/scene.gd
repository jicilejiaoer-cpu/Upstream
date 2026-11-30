extends Node3D

const LocationTag = preload("res://components/field_visit/location_tag.tscn")
const DialogueOverlay = preload("res://components/field_dialogue/dialogue_overlay.tscn")
const TopRightActions = preload("res://components/field_visit/top_right_actions.tscn")
const MeterStripScene = preload("res://components/field_visit/meter_strip.tscn")
const JournalDrawerScene = preload("res://components/field_visit/journal_drawer.tscn")
const TaskTheme = preload("res://components/field_visit/task_theme.tres")
const EnvDaylight = preload("res://components/field_env/env_daylight_spring.tscn")

const TASK := "chen_accounts"
const Props = preload("props.gd")
const VoiceLines = preload("res://src/audio/voice_line_player.gd")
const FONT = preload("res://assets/fonts/village_print.otf")
const TABLE_Y := 0.96
const OPS := ["compensation", "work_note"]

var words: Dictionary
var camera: Camera3D
var cards: Dictionary = {}
var slots: Dictionary = {}
var rims: Dictionary = {}
var homes: Dictionary = {}
var actor: Dictionary
var abacus: Dictionary
var knife: Node3D
var seal: Label3D
var _seal_frame: Node3D
var _desk_lamp: OmniLight3D
var keepsake: Label3D
var dialogue: FieldDialogueOverlay
var top_actions: FieldTopRightActions
var meter_strip: FieldMeterStrip
var journal_drawer: FieldJournalDrawer
var audio: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _sfx_paper: AudioStreamPlayer
var _sfx_stamp: AudioStreamPlayer
var selected := ""
var focused_slot := "compensation"
var press_position := Vector2.ZERO
var pointer_down := false
var dragging := false
var active_touch := -1
var completed_on_arrival := false
var completion_plays := 0
var motion: Tween
@onready var voice := VoiceLines.new()
var abacus_open := false
var _reckoning_line := ""
var _bead_motion: Tween

var _current_line := ""
var _current_hint := ""
var _is_done := false
var _pose_initialized := false


func _ready() -> void:
	words = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/chen_accounts/text.json"))
	var entry: Dictionary = TaskLink.entry(TASK)
	completed_on_arrival = entry.record.done
	_current_hint = String(words.instructions)
	_build_world()
	_build_ledger()
	_build_interface()
	_restore()
	voice.setup(self, FieldAudio.make_score(self, "res://assets/audio/bgm/bgm_market_hearth.ogg"))
	if not entry.record.compensation and not entry.record.work_note:
		voice.play_line("chen_intro")
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _build_world() -> void:
	add_child(EnvDaylight.instantiate())

	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 8.6, 6.7)
	camera.look_at(Vector3(0, 0.95, -0.1))
	camera.current = true
	Props.market(self, FONT, words)
	Props.table(self)
	_desk_lamp = Props.desk_lantern(self)
	actor = Props.chen(self)
	abacus = Props.abacus(self)
	knife = Props.billhook(self)
	keepsake = Props.label(self, words.billhook, Vector3(-2.5, 1.02, 1.75), 26, FONT, true, Color("f2e4c4"))
	keepsake.outline_size = 6
	keepsake.outline_modulate = Color("282117")
	audio = AudioStreamPlayer.new()
	audio.stream = preload("abacus.wav")
	audio.volume_db = FieldAudio.SFX_DB
	add_child(audio)
	_ambience = FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB, "Ambience")
	_sfx_paper = FieldAudio.make_player(self, FieldAudio.SFX_PAPER, FieldAudio.SOFT_SFX_DB, "PaperSfx")
	_sfx_stamp = FieldAudio.make_player(self, FieldAudio.SFX_STAMP, FieldAudio.SFX_DB, "StampSfx")
	FieldAudio.play_ambience(_ambience)


func _fit_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	camera.size = maxf(6.5, 9.9 * viewport.y / maxf(viewport.x, 1.0))


func _build_ledger() -> void:
	var paper := Props.material("e0d2aa", 0.25)
	var binding := Props.material("5b655d")
	Props.box(self, Vector3(0.75, 0.94, -0.35), Vector3(3.8, 0.09, 2.6), binding)
	for i in 5:
		Props.box(self, Vector3(0.75, 0.98 + i * 0.007, -0.35), Vector3(3.72, 0.008, 2.52), paper)
	Props.box(self, Vector3(0.75, 1.024, -0.35), Vector3(0.025, 0.004, 2.52), Props.material("b5a17f"))
	Props.label(self, words.ledger_title, Vector3(0.75, 1.04, -1.41), 35, FONT)
	Props.label(self, words.ledger_footer, Vector3(0.75, 1.04, 0.76), 22, FONT)
	for i in 2:
		var op: String = OPS[i]
		var x := -0.17 + i * 1.84
		slots[op] = Vector3(x, 1.055, -0.20)
		homes[op] = Vector3(x, 1.02, 1.55)
		Props.label(self, words.land if i == 0 else words.labor, Vector3(x, 1.04, -1.04), 32, FONT)
		var rim := Node3D.new()
		add_child(rim)
		rim.position = slots[op]
		var ink := Props.material("9c8a68")
		for side in [-1.0, 1.0]:
			Props.box(rim, Vector3(side * 0.80, -0.02, 0), Vector3(0.015, 0.008, 1.10), ink)
			Props.box(rim, Vector3(0, -0.02, side * 0.55), Vector3(1.60, 0.008, 0.015), ink)
		rims[op] = rim
		Props.label(self, words.land_hint if i == 0 else words.labor_hint, Vector3(x, 1.04, -0.2), 25, FONT, true, Color("968566"))
		var card := Node3D.new()
		card.name = op
		add_child(card)
		Props.box(card, Vector3.ZERO, Vector3(1.53, 0.018, 0.99), Props.material("ebddb5", 0.2))
		Props.box(card, Vector3(-0.68, 0.012, 0), Vector3(0.015, 0.004, 0.89), Props.material("9f6553"))
		Props.label(card, words[op + "_title"], Vector3(0, 0.025, -0.32), 40, FONT)
		Props.label(card, words[op + "_body"], Vector3(0, 0.025, 0.09), 29, FONT)
		var confirmed := Props.label(card, words.confirmed, Vector3(0.52, 0.03, 0.35), 20, FONT, true, Color("8e503c"))
		confirmed.name = "Confirmed"
		confirmed.visible = false
		cards[op] = card
	_seal_frame = Node3D.new()
	_seal_frame.position = Vector3(0.75, 1.06, 0.57)
	add_child(_seal_frame)
	var vermilion := Props.material("9d3b2b", 0.0)
	for side in [-1.0, 1.0]:
		Props.box(_seal_frame, Vector3(side * 0.36, 0.0, 0.0), Vector3(0.02, 0.005, 0.26), vermilion)
		Props.box(_seal_frame, Vector3(0.0, 0.0, side * 0.13), Vector3(0.74, 0.005, 0.02), vermilion)
	_seal_frame.visible = false
	seal = Props.label(self, words.stamp, Vector3(0.75, 1.07, 0.57), 30, FONT, true, Color("9d3b2b"))
	seal.visible = false


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var frame := Control.new()
	frame.name = "Overlay"
	frame.theme = TaskTheme
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top-left shared LocationTag + FieldMeterStrip (unified v2.1 stack)
	var location = LocationTag.instantiate()
	frame.add_child(location)
	location.set_location(words.chapter, words.title)

	meter_strip = MeterStripScene.instantiate() as FieldMeterStrip
	meter_strip.name = "MeterStrip"
	frame.add_child(meter_strip)

	# Bottom shared Chinese ink-wash FieldDialogueOverlay (non-blocking for desk drags & Enter keys)
	dialogue = DialogueOverlay.instantiate() as FieldDialogueOverlay
	dialogue.name = "DialogueOverlay"
	frame.add_child(dialogue)
	dialogue.choice_selected.connect(_on_dialogue_choice)

	# Top-right shared A1 icon bar + FieldJournalDrawer
	top_actions = TopRightActions.instantiate() as FieldTopRightActions
	top_actions.name = "TopRightActions"
	top_actions.show_journal = true
	top_actions.escape_handler = _handle_escape
	frame.add_child(top_actions)
	top_actions.map_requested.connect(_leave)

	journal_drawer = JournalDrawerScene.instantiate() as FieldJournalDrawer
	journal_drawer.name = "JournalDrawer"
	frame.add_child(journal_drawer)
	journal_drawer.bind_top_actions(top_actions)
	journal_drawer.set_shortcuts([{"id": "abacus", "label": words.abacus.open}])
	journal_drawer.shortcut_pressed.connect(func(_id: String) -> void:
		top_actions.set_journal_open(false)
		_open_abacus()
	)


func _on_dialogue_choice(choice_id: String) -> void:
	if abacus_open:
		match choice_id:
			"fert", "floor", "labor":
				_reckon(choice_id)
			"close_abacus":
				abacus_open = false
				_show_dialogue()
	elif choice_id == "leave":
		_leave()


func _open_abacus() -> void:
	if not selected.is_empty():
		cancel_note()
	abacus_open = true
	_reckoning_line = String(words.abacus.intro)
	_show_dialogue()


func _reckon(account: String) -> void:
	var calculation: Dictionary = words.abacus[account]
	var amount := int(calculation.amount)
	if _bead_motion:
		_bead_motion.kill()
	if not EntryPreferences.reduced_motion:
		_bead_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	for rod in 13:
		var digit := amount % 10
		amount = floori(amount / 10.0)
		for j in 7:
			var bead: MeshInstance3D = abacus.beads[(12 - rod) * 7 + j]
			var z := -0.37 + j * 0.105 if j < 2 else 0.02 + (j - 2) * 0.083
			if j == 1 and digit >= 5:
				z += 0.09
			elif j >= 2 and j - 2 < digit % 5:
				z -= 0.085
			if EntryPreferences.reduced_motion:
				bead.position.z = z
			else:
				_bead_motion.tween_property(bead, "position:z", z, 0.15).set_delay(0.018 * rod)
	OrientalSfxSuite.play(self, "abacus_cascade", FieldAudio.SFX_DB)
	if account in ["fert", "floor"]:
		voice.play_line("chen_abacus_" + account)
	_reckoning_line = String(calculation.line)
	_show_dialogue()


func _show_dialogue() -> void:
	if dialogue == null:
		return
	if abacus_open:
		var accounts: Array = []
		for id: String in ["fert", "floor", "labor"]:
			accounts.append({"id": id, "label": words.abacus[id].label})
		accounts.append({"id": "close_abacus", "label": words.abacus.close})
		dialogue.show_beat(words.abacus.title, _reckoning_line, accounts, {"hint": words.abacus.hint, "instant": true})
		return
	var speaker := "老陈 · 塔边市场"
	var clean_line := _current_line.trim_prefix("老陈：")
	var choices: Array = []
	if _is_done:
		choices = [{"id": "leave", "label": String(words.back), "accent": true}]
	dialogue.show_beat(speaker, clean_line, choices, {
		"hint": _current_hint,
		"show_continue": false,
		"instant": true,
		"capture_confirm_keys": false,
	})


func _set_hint(text: String) -> void:
	_current_hint = text
	_show_dialogue()


func _restore() -> void:
	var entry: Dictionary = TaskLink.entry(TASK)
	var count := 0
	for op: String in OPS:
		var placed: bool = entry.record[op]
		cards[op].position = slots[op] if placed else homes[op]
		cards[op].rotation_degrees.y = 0.0 if placed else (-4.0 if op == "compensation" else 3.0)
		cards[op].get_node("Confirmed").visible = placed
		count += int(placed)
	_is_done = bool(entry.record.done)
	seal.visible = _is_done
	if _seal_frame:
		_seal_frame.visible = _is_done
	if _desk_lamp:
		_desk_lamp.light_energy = 0.92 if _is_done else 0.38
	var rig: FieldNpcRig = actor.get("rig") as FieldNpcRig
	if _is_done:
		_current_line = String(words.revisit if completed_on_arrival else words.complete)
		_current_hint = "两笔账已核平归档，按 F 或点击「%s」返回村图。" % String(words.back)
		if rig:
			rig.set_pose(&"seated_relieved", not _pose_initialized)
		knife.position = Vector3(-1.45, 1.0, 0.85)
		keepsake.text = words.keepsake
	else:
		_current_line = String(words.fresh if count == 0 else words["partial_compensation" if entry.record.compensation else "partial_work_note"])
		if rig:
			rig.set_pose(&"seated_attentive" if count > 0 else &"seated_worried", not _pose_initialized)
	_pose_initialized = true
	top_actions.set_map_back_text(String(words.back if _is_done else words.back_partial))
	var status_chip: String = "账帖 %d/2" % count
	meter_strip.set_standard_readings(entry.progress, status_chip)
	journal_drawer.set_header(String(words.title), "%d / 2" % count)
	journal_drawer.set_steps([
		{"done": bool(entry.record.compensation), "text": "核平林地栏：流转保底补偿"},
		{"done": bool(entry.record.work_note), "text": "核平用工栏：人工除草务工帖"},
	])
	journal_drawer.set_footer_note(String(words.subtitle) if not _is_done else "保底与工钱两笔分清，此核算底页将作为礼堂立公账的三证之一。")
	_show_dialogue()
	_highlight()


func select_note(op: String) -> bool:
	if op not in TaskLink.entry(TASK).available:
		_set_hint(String(words.saved))
		return false
	selected = op
	FieldAudio.play_sfx(_sfx_paper)
	_set_hint(String(words.selected) % String(words[op + "_title"]))
	cards[op].position.y = 1.13
	_highlight()
	return true


func place_note(slot: String) -> bool:
	if selected.is_empty():
		_set_hint(String(words.empty))
		return false
	if slot != selected:
		FieldAudio.play_sfx(_sfx_paper)
		_set_hint(String(words.wrong))
		cards[selected].position = homes[selected] + Vector3(0, 0.10, 0)
		return false
	if not TaskLink.submit(selected):
		_set_hint(String(words.failed))
		return false
	voice.play_line("chen_comp_settled" if selected == "compensation" else "chen_work_settled")
	selected = ""
	_current_hint = String(words.instructions)
	FieldAudio.play_sfx(_sfx_paper)
	_restore()
	if TaskLink.entry(TASK).record.done:
		_celebrate()
	return true


func cancel_note() -> void:
	selected = ""
	pointer_down = false
	dragging = false
	_current_hint = String(words.instructions)
	_restore()


func _highlight() -> void:
	for op: String in OPS:
		rims[op].scale = Vector3.ONE * (1.035 if not selected.is_empty() and op == focused_slot else 1.0)


func _celebrate() -> void:
	completion_plays += 1
	OrientalSfxSuite.play(self, "lantern_ignite", FieldAudio.SOFT_SFX_DB)
	FieldAudio.play_sfx(audio)
	FieldAudio.play_sfx(_sfx_stamp)
	if EntryPreferences.reduced_motion:
		return
	knife.position = Vector3(-2.5, 1.0, -0.65)
	seal.scale = Vector3.ONE * 1.45
	if _seal_frame:
		_seal_frame.scale = Vector3.ONE * 1.45
	motion = create_tween().set_parallel(true)
	motion.tween_property(seal, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _seal_frame:
		motion.tween_property(_seal_frame, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _desk_lamp:
		_desk_lamp.light_energy = 0.38
		motion.tween_property(_desk_lamp, "light_energy", 0.92, 0.65).set_trans(Tween.TRANS_SINE)
	motion.tween_property(knife, "position", Vector3(-1.45, 1.0, 0.85), 0.9).set_trans(Tween.TRANS_SINE)
	for i in abacus.beads.size():
		var bead: MeshInstance3D = abacus.beads[i]
		motion.tween_property(bead, "position:z", bead.position.z + (0.025 if i % 2 else -0.025), 0.15).set_delay(float(i % 9) * 0.04)


func _point_on_table(pixel: Vector2) -> Variant:
	return Plane(Vector3.UP, TABLE_Y).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))


func _hit(pixel: Vector2, positions: Dictionary) -> String:
	var point: Variant = _point_on_table(pixel)
	if point == null:
		return ""
	for op: String in OPS:
		var location: Vector3 = positions[op]
		if absf(point.x - location.x) < 0.84 and absf(point.z - location.z) < 0.59:
			return op
	return ""


func _press(pixel: Vector2) -> void:
	if abacus_open:
		return
	var point: Variant = _point_on_table(pixel)
	if point != null:
		var local: Vector3 = abacus.root.to_local(point)
		if absf(local.x) <= 0.73 and absf(local.z) <= 0.53:
			_open_abacus()
			return
	var slot := _hit(pixel, slots)
	if not selected.is_empty() and not slot.is_empty():
		place_note(slot)
		return
	var op := _hit(pixel, homes)
	if not op.is_empty():
		if not selected.is_empty():
			cancel_note()
		if select_note(op):
			pointer_down = true
			press_position = pixel
			dragging = false


func _move(pixel: Vector2) -> void:
	if not pointer_down or selected.is_empty():
		return
	if pixel.distance_to(press_position) > 8:
		dragging = true
	if dragging:
		var point: Variant = _point_on_table(pixel)
		if point != null:
			cards[selected].position = Vector3(clampf(point.x, -3.3, 3.3), 1.18, clampf(point.z, -1.8, 2.1))
		var slot := _hit(pixel, slots)
		if not slot.is_empty():
			focused_slot = slot
			_highlight()


func _release(pixel: Vector2) -> void:
	if pointer_down and dragging and not selected.is_empty():
		var slot := _hit(pixel, slots)
		if slot.is_empty():
			cancel_note()
			_set_hint(String(words.outside))
		else:
			place_note(slot)
	pointer_down = false
	dragging = false


func _input(event: InputEvent) -> void:
	# Capture an active drag even over the footer, so release never strands a card.
	if event is InputEventMouseMotion and pointer_down:
		_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and pointer_down:
		_release(event.position)
	elif event is InputEventScreenDrag and event.index == active_touch:
		_move(event.position)
	elif event is InputEventScreenTouch and not event.pressed and event.index == active_touch:
		_release(event.position)
		active_touch = -1


func _unhandled_input(event: InputEvent) -> void:
	if abacus_open or top_actions.is_journal_open() or dialogue.is_history_open():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press(event.position)
	elif event is InputEventScreenTouch and event.pressed and active_touch == -1:
		active_touch = event.index
		_press(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A:
				_open_abacus()
			KEY_1, KEY_2:
				cancel_note()
				select_note(OPS[0 if event.keycode == KEY_1 else 1])
			KEY_LEFT, KEY_RIGHT:
				focused_slot = OPS[0 if event.keycode == KEY_LEFT else 1]
				_highlight()
			KEY_ENTER, KEY_KP_ENTER:
				place_note(focused_slot)


func _handle_escape() -> bool:
	if abacus_open:
		abacus_open = false
		_show_dialogue()
		return true
	if not selected.is_empty():
		cancel_note()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(dialogue):
		active_touch = -1
		cancel_note()


func _leave() -> void:
	TaskLink.remember("market")
	TaskLink.leave()
