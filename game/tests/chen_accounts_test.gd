extends SceneTree
## End-to-end task rehearsal, using temporary save slots only.
## Add -- --screenshots to capture the fresh, partial and completed desk.

const SCENE := "res://tasks/chen_accounts/chen_accounts.tscn"
var failures := PackedStringArray()
var scratch: DirAccess
var serial := 0
var stage: Node3D
var link: Node
var store: Node
var capture := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _run() -> void:
	root.size = Vector2i(1280,800)
	capture = "--screenshots" in OS.get_cmdline_user_args()
	scratch = DirAccess.create_temp("upstream-chen-test")
	link = root.get_node("TaskLink")
	store = root.get_node("GameStore")
	var folder := scratch.get_current_dir()
	store.save_path = folder.path_join("campaign.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	root.get_node("EntryPreferences").save_path = folder.path_join("preferences.json")
	root.get_node("EntryPreferences").reduced_motion = true
	await _fresh()
	_check(stage.dialogue.scene_file_path == "res://components/field_dialogue/dialogue_overlay.tscn", "Chen desk reuses shared FieldDialogueOverlay")
	_check(stage.top_actions.scene_file_path == "res://components/field_visit/top_right_actions.tscn", "Chen desk reuses shared FieldTopRightActions")
	var chen_skeletons: Array = stage.actor.model.find_children("*", "Skeleton3D", true, false)
	_check(chen_skeletons.size() == 1 and chen_skeletons[0].get_bone_count() >= 48, "Lao Chen uses a 48-bone MakeHuman skeleton")
	_check(stage.actor.rig is FieldNpcRig and stage.actor.rig.pose == &"seated_worried", "Fresh desk starts Lao Chen in seated_worried pose via FieldNpcRig")
	_check(stage.actor.rig.has_pose(&"seated_attentive") and stage.actor.rig.has_pose(&"seated_relieved"), "Lao Chen rig includes seated_attentive and seated_relieved clips")
	var chen_pin: Dictionary = link.map_pin("chen_accounts")
	_check(chen_pin.get("id") == "chen_accounts" and chen_pin.get("badge") == "!", "chen_accounts registers a map_pin avatar on the village panorama")
	_check(stage.cards.compensation.position == stage.homes.compensation, "Fresh note starts on desk")
	await _screenshot("fresh")
	var desk_save: Dictionary = link.snapshot()
	await _click(stage.camera.unproject_position(stage.abacus.root.global_position))
	_check(stage.abacus_open and stage.abacus.beads.size() == 13 * 7, "Clicking the desk opens the 13-rod abacus")
	for account: String in ["fert", "floor", "labor"]:
		_check(stage.dialogue.trigger_choice(account), "Operate the " + account + " reckoning")
		var printed: String = {"fert": "8,280", "floor": "9,000", "labor": "11,880"}[account]
		_check(printed in stage.dialogue.dialogue_text(), "Show the 18-mu example total " + printed)
	var hundreds_upper: MeshInstance3D = stage.abacus.beads[10 * 7 + 1]
	_check(hundreds_upper.position.z > -0.2, "The upper bead represents five in the hundreds column of 11,880")
	await _screenshot("abacus")
	_check(stage.dialogue.trigger_choice("close_abacus") and not stage.abacus_open, "Return from the abacus to the ledger")
	_check(link.snapshot() == desk_save, "Reckoning alone keeps both ledger notes and the campaign balance intact")
	await _key(KEY_A)
	_check(stage.abacus_open, "The desk abacus is also keyboard accessible")
	await _key(KEY_ESCAPE)
	_check(not stage.abacus_open, "Escape returns to placing the paper notes")

	var before: Dictionary = link.snapshot()
	_check(stage.select_note("compensation"), "Select the land note")
	_check(not stage.place_note("work_note"), "Wrong column must reject the note")
	_check(link.snapshot() == before and stage.selected == "compensation", "Wrong drop changes neither save nor selection")
	_check(stage.place_note("compensation"), "Correct retry commits the first note")
	_check(stage.actor.rig.pose == &"seated_attentive", "Placing one note transitions Lao Chen to seated_attentive")
	_check(link.snapshot().warmth == -1 and not link.snapshot().tasks.chen_accounts.done, "One note cannot settle warmth")
	await _screenshot("partial")
	var partial: Dictionary = link.snapshot()
	stage._leave()
	_check(link.active().is_empty(), "Exit goes through TaskLink")
	await _reopen(true)
	_check(link.snapshot() == partial, "Partial state round-trips through disk")
	_check(stage.cards.compensation.position == stage.slots.compensation, "Re-entry restores first note position")
	# Real mouse input uses projected positions, not a duplicate implementation.
	await _click(stage.camera.unproject_position(stage.homes.work_note))
	await _click(stage.camera.unproject_position(stage.slots.work_note))
	_check(link.snapshot().tasks.chen_accounts.done, "Click then click completes the ledger")
	_check(stage.actor.rig.pose == &"seated_relieved", "Settling both notes transitions Lao Chen to seated_relieved")
	_check(link.snapshot().warmth == 35 and link.snapshot().clarity == 20 and link.snapshot().tokens == 0, "Only warmth becomes 35")
	_check(stage.completion_plays == 1 and stage.seal.visible, "Completion plays once and confirms ledger")
	await _screenshot("done")
	var done: Dictionary = link.snapshot()
	for i in 5:
		stage.select_note("work_note")
		stage.place_note("work_note")
	_check(link.snapshot() == done and stage.completion_plays == 1, "Repeated clicks cannot resettle or replay")
	await _reopen(true)
	_check(link.snapshot() == done and stage.seal.visible and stage.completion_plays == 0, "Done revisit restores without replay")
	# Reverse order, drag and release outside, then a successful mouse drag.
	print("CHECK: reverse order and drag")
	await _fresh({"clarity": 47, "tokens": 19})
	await _drag(stage.homes.work_note,Vector3(-3.3,0.96,1.8))
	_check(not link.snapshot().tasks.chen_accounts.work_note and stage.selected.is_empty(), "Outside drop returns note without writing")
	await _drag(stage.homes.work_note,stage.slots.work_note)
	_check(link.snapshot().tasks.chen_accounts.work_note and not link.snapshot().tasks.chen_accounts.compensation, "Dragging labor first works")
	await _reopen(true)
	_check(stage.cards.work_note.position == stage.slots.work_note, "Labor-first partial survives reload")
	await _touch(stage.homes.compensation,stage.slots.compensation)
	_check(link.snapshot().tasks.chen_accounts.done and link.snapshot().clarity == 47 and link.snapshot().tokens == 19, "Touch drag completes reverse order and preserves nonzero balances")
	# Keyboard-only completion and focus-loss cancellation.
	print("CHECK: keyboard")
	await _fresh()
	await _key(KEY_1)
	stage._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(stage.selected.is_empty() and not link.snapshot().tasks.chen_accounts.compensation, "Focus loss cancels an uncommitted note")
	for key in [KEY_2,KEY_RIGHT,KEY_ENTER,KEY_1,KEY_LEFT,KEY_ENTER]:
		await _key(key)
	_check(link.snapshot().tasks.chen_accounts.done, "Keyboard alone can finish both notes")
	# Declared presets are rendered from the same records as a normal visit.
	print("CHECK: fixtures")
	for fixture in ["partial","partial_work","done"]:
		await _fresh(link.tasks().chen_accounts.fixtures[fixture])
		var record: Dictionary = link.snapshot().tasks.chen_accounts
		for op in ["compensation","work_note"]:
			_check(stage.cards[op].position == (stage.slots[op] if record[op] else stage.homes[op]), "Preset restores " + fixture + "/" + op)
	# A failed save must not show a successful placement.
	await _fresh()
	store.map_save_path = folder.path_join("absent/blocked/ledger.json")
	stage.select_note("compensation")
	var show_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var written: bool = stage.place_note("compensation")
	Engine.print_error_messages = show_errors
	_check(not written and stage.selected == "compensation", "Failed disk write keeps the note available to retry")
	# Small supported window and ordinary animation settings.
	root.size = Vector2i(960,600)
	root.get_node("EntryPreferences").reduced_motion = false
	await _fresh()
	await _click(stage.camera.unproject_position(stage.homes.compensation))
	await _click(stage.camera.unproject_position(stage.slots.compensation))
	await _drag(stage.homes.work_note,stage.slots.work_note)
	_check(link.snapshot().tasks.chen_accounts.done and stage.completion_plays == 1, "Small window input and animated completion work")
	await create_timer(1.0).timeout
	_check(stage.knife.position.is_equal_approx(Vector3(-1.45,1.0,0.85)), "Hand-over animation reaches the saved display position")
	# Exercise this scene's real return route, not only the hosted-task signal.
	var final_record: Dictionary = link.snapshot().duplicate(true)
	link.begin("chen_accounts",{"site":"market"})
	stage._leave()
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path == "res://scenes/ui/village_hub.tscn", "Chen desk returns to the main village map")
	_check(link.snapshot() == final_record, "Return does not settle the account again")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: Chen desk mouse/touch/keyboard, both orders, wrong/outside drops, persistence, presets, failed write and exactly-once settlement")
	if is_instance_valid(current_scene):
		current_scene.free()
	quit(0 if failures.is_empty() else 1)


func _fresh(fixture: Dictionary = {}) -> void:
	serial += 1
	store.map_save_path = scratch.get_current_dir().path_join("chapter-%d.json" % serial)
	if not fixture.is_empty():
		var file := FileAccess.open(store.map_save_path,FileAccess.WRITE)
		file.store_string(JSON.stringify({"version":1,"map":fixture}))
		file.close()
	await _reopen(false)


func _reopen(from_disk: bool) -> void:
	if is_instance_valid(stage):
		stage.free()
	link.end()
	if from_disk:
		store.sim.erase("chapterMap")
	link.begin("chen_accounts",{"home":"","site":"market"})
	stage = load(SCENE).instantiate()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame


func _click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _drag(source: Vector3, destination: Vector3) -> void:
	var start: Vector2 = stage.camera.unproject_position(source)
	var finish: Vector2 = stage.camera.unproject_position(destination)
	var press := InputEventMouseButton.new()
	press.position = start
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	await process_frame
	var move := InputEventMouseMotion.new()
	move.position = finish
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	await process_frame
	press = InputEventMouseButton.new()
	press.position = finish
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = false
	root.push_input(press, true)
	await process_frame


func _touch(source: Vector3, destination: Vector3) -> void:
	var press := InputEventScreenTouch.new()
	press.position = stage.camera.unproject_position(source)
	press.index = 0
	press.pressed = true
	root.push_input(press, true)
	await process_frame
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = stage.camera.unproject_position(destination)
	root.push_input(drag, true)
	await process_frame
	press = InputEventScreenTouch.new()
	press.index = 0
	press.position = drag.position
	press.pressed = false
	root.push_input(press, true)
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame


func _screenshot(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	root.get_texture().get_image().save_png("res://screenshots/chen_accounts_%s.png" % label)
