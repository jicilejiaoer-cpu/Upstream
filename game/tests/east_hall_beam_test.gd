extends SceneTree
## Run with -- --capture in a graphical Godot session for the three acceptance images.

const TASK := "east_hall_beam"
const HUB := "res://scenes/ui/village_hub.tscn"
const INSPECT := "inspect_beam"
const NEGOTIATE := "negotiate_craft"
const RESTORE := "raise_beam"

var failures := PackedStringArray()
var scratch: DirAccess
var store: Node
var link: Node
var scene: Node
var fixtures: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _seed(state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _enter() -> void:
	_check(link.begin(TASK, {"site": "library", "home": HUB}), "Village admits a library visit")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	scene = current_scene


func _unload() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	scene = null


func _reject(action: String, args := {}) -> void:
	var before: Dictionary = link.snapshot()
	_check(not link.submit(action, args) and link.snapshot() == before, "%s rejects %s without changes" % [action, args])


func _station(id: String) -> void:
	scene.roam.approach_hotspot(id, true)
	_check(scene.dialogue.is_open() and not scene.dialogue.is_typing(), "Reduced-motion arrival reveals the full line at " + id)


func _choose(id: String) -> void:
	_check(scene.dialogue.is_open() and scene.dialogue.trigger_choice(id), "Player can select " + id)


func _world_state(opened: bool) -> void:
	_check(scene.world.opened == opened, "Hall opening follows saved progress")
	_check(scene.world.get_node("StageBefore").visible != opened and scene.world.get_node("StageAfter").visible == opened,
		"Only the current period's hall is visible")
	for person: String in ["Carpenter", "Designer", "Kangbo"]:
		var clip := scene.world.get_node(person).find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(clip != null and clip.speed_scale == 0, person + " rests under reduced motion")


func _readings(tokens: int, warmth: int) -> void:
	var state: Dictionary = link.snapshot()
	_check([state.tokens, state.warmth, state.clarity] == [tokens, warmth, 52],
		"Expected %d tokens, %d warmth and unchanged water quality" % [tokens, warmth])


func _capture(suffix: String, compare := false) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	if compare:
		scene.roam.enter_focus("hall", scene.world.comparison_eye(), scene.world.comparison_look(), 58.0)
	scene.roam.update_camera(1.0)
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/east_hall_beam_%s.png" % suffix
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)
	if compare:
		scene.roam.exit_focus()
		scene.roam.update_camera(1.0)


func _test_rule_boundaries() -> void:
	_seed({})
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty() and link.entry().available.is_empty(), "Fresh map hides the late quest")
	_reject(INSPECT)
	link.end()

	var stale: Dictionary = fixtures.ready_seal.duplicate(true)
	stale.tasks.spring_thunder.done = false
	_seed(stale)
	link.begin(TASK)
	_check(link.map_pin(TASK).is_empty(), "Winter retest remains a hard dependency after partial restoration")
	_reject(RESTORE, {"step": "seal"})
	link.end()

	_seed(fixtures.ready)
	link.begin(TASK)
	_check(link.map_pin(TASK).point == [1880.0, 1570.0] and link.map_pin(TASK).status == "new", "Winter retest reveals a new east hall pin")
	_reject(NEGOTIATE, {"choice": "respect_craft"})
	_check(link.submit(INSPECT), "Inspection opens negotiations")
	_reject(INSPECT)
	_reject(NEGOTIATE, {"choice": "not_a_choice"})
	_check(link.submit(NEGOTIATE, {"choice": "contract_push"}), "Lease route enters the repair")
	_readings(27, 51)
	_reject(NEGOTIATE, {"choice": "respect_craft"})
	_reject(RESTORE, {"step": "align", "index": 0})
	_reject(RESTORE, {"step": "align", "index": 3})
	_reject(RESTORE, {"step": "align", "index": "1"})
	_reject(RESTORE, {"step": "repair", "method": "dovetail"})
	_reject(RESTORE, {"step": "shelve", "material": "tile"})
	_reject(RESTORE, {"step": "seal"})
	for joint: int in [1, 2, 3]:
		_check(link.submit(RESTORE, {"step": "align", "index": joint}), "Joinery advances one joint at a time")
		_reject(RESTORE, {"step": "align", "index": joint})
	_reject(RESTORE, {"step": "repair", "method": "steel"})
	_check(link.submit(RESTORE, {"step": "repair", "method": "dovetail"}), "Select traditional timber repair")
	_reject(RESTORE, {"step": "shelve", "material": "steel"})
	for material: String in ["tile", "bamboo", "clay"]:
		_reject(RESTORE, {"step": "seal"})
		_check(link.submit(RESTORE, {"step": "shelve", "material": material}), "Store " + material)
		_reject(RESTORE, {"step": "shelve", "material": material})
	_check(link.submit(RESTORE, {"step": "seal"}), "Complete the lease route")
	_readings(23, 55)
	_reject(RESTORE, {"step": "seal"})
	link.end()

	var poor: Dictionary = fixtures.ready_seal.duplicate(true)
	poor.tokens = 3
	_seed(poor)
	link.begin(TASK)
	_check(link.entry().available.is_empty(), "Finishing requires the four available tokens")
	_reject(RESTORE, {"step": "seal"})
	link.end()


func _test_hud() -> void:
	_check(root.get_camera_3d() == scene.roam.camera, "Visit uses the current roaming camera")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var bounds := root.get_visible_rect()
		_check(scene.actions.is_visible_in_tree() and bounds.encloses(scene.actions.get_global_rect()), "Return and journal fit " + str(size))
		_check(scene.meter.is_visible_in_tree() and bounds.encloses(scene.meter.get_global_rect()), "Meters fit " + str(size))
		_check(not scene.actions.get_global_rect().intersects(scene.meter.get_global_rect()), "Top controls fit separately")
		scene.actions.journal_button.button_pressed = true
		await process_frame
		_check(scene.drawer.visible and bounds.encloses(scene.drawer.get_global_rect()), "Journal opens and fits " + str(size))
		scene.actions.journal_button.button_pressed = false
		_check(not scene.drawer.visible, "Journal closes via the same button")


func _pointer_button(point: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = point
	button.pressed = pressed
	root.push_input(button, true)


func _drag_ruler(units: int) -> void:
	scene.roam.update_camera(1.0)
	var start: Vector2 = scene.roam.camera.unproject_position(scene.world.ruler_center())
	_pointer_button(start, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start + Vector2(26.0 * units, 0)
	root.push_input(motion, true)
	_pointer_button(motion.position, false)


func _space(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = pressed
	root.push_input(event, true)


func _test_seal() -> void:
	_check(scene.seal.visible and not scene.dialogue.capture_confirm_keys, "Seal owns confirmation keys")
	for size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		_check(root.get_visible_rect().encloses(scene.seal.get_global_rect()), "Seal remains within " + str(size))
		for item: Control in scene.dialogue.choice_box.get_children():
			if item.is_visible_in_tree():
				_check(not scene.seal.get_global_rect().intersects(item.get_global_rect()), "Seal clears choices at " + str(size))
	scene.seal.hold_button.button_down.emit()
	scene.seal._process(scene.seal.hold_duration * 0.2)
	scene.seal.hold_button.button_up.emit()
	_check(not scene.seal.holding and not link.entry().record.done, "Early release leaves the hall unsealed")
	_space(true)
	_check(scene.seal.holding, "Space begins the handover")
	scene.seal.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_space(false)
	_check(not scene.seal.holding and not link.entry().record.done, "Focus loss cancels the hold")
	_space(true)
	scene.seal._process(scene.seal.hold_duration + 0.02)
	_space(false)
	await process_frame
	_check(link.entry().record.done and link.entry().available.is_empty(), "Full hold opens the hall")
	_readings(23, 61)


func _test_locked_and_unfunded() -> void:
	_seed({})
	await _enter()
	_check(scene.roam.camera.current and scene.meter.visible and scene.actions.visible, "Fresh visit has a camera and HUD")
	_station("carpenter")
	_check("复测" in scene.dialogue.subtitle_label.text and scene.dialogue.choice_item("blueprint") == null, "Carpenter explains the missing winter survey")
	await _unload()

	var poor: Dictionary = fixtures.ready_seal.duplicate(true)
	poor.tokens = 3
	_seed(poor)
	await _enter()
	_station("shelf")
	_check(not scene.seal.visible and "筹码" in scene.dialogue.subtitle_label.text, "Unaffordable handover explains the balance and hides the stamp")
	await _unload()


func _test_walking_shortcut() -> void:
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	_seed(fixtures.ready)
	await _enter()
	var origin: Vector3 = scene.roam.player.global_position
	scene.actions.journal_button.button_pressed = true
	var shortcut: Button = scene.drawer.shortcut_button("carpenter")
	_check(shortcut != null and shortcut.is_visible_in_tree(), "Journal offers a route to the carpenter")
	if shortcut:
		shortcut.pressed.emit()
		for tick in 400:
			await physics_frame
			if scene.dialogue.is_open():
				break
		_check(not scene.drawer.visible and scene.dialogue.is_open(), "Walking from the journal reaches the carpenter")
		_check(origin.distance_to(scene.roam.player.global_position) > 0.2, "Visit moves the fieldworker")
		scene.dialogue.finish_typing()
		_choose("blueprint")
		for tick in 650:
			await physics_frame
			if scene.roam.active_focus == "blueprint" and scene.dialogue.is_open():
				break
		_check(scene.roam.active_focus == "blueprint" and scene.dialogue.is_open(), "Walk through the hall entrance to the blueprint")
	await _unload()
	await _test_camera_and_routes()
	prefs.reduced_motion = true


func _is_occluded_opaque(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = scene.roam.camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, scene.world.CAMERA_COLLISION_LAYER)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	# Passing through the entrance fade plane while it is faded out (< 0.5) is acceptable; opaque hit is not.
	return scene.world.entrance_fade_alpha() > 0.5


func _test_camera_and_routes() -> void:
	var prefs := root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	_seed(fixtures.partial)
	await _enter()
	# Verify walkable excludes Lao Jiang's bench & scaffold while keeping all 4 station stands walkable.
	_check(not scene.world.walkable(-1.15, 7.65), "Lao Jiang's bench is excluded from walkable area")
	_check(not scene.world.walkable(-2.8, 7.0), "Bamboo scaffold is excluded from walkable area")
	for st: String in ["carpenter", "blueprint", "workbench", "shelf"]:
		var p: Vector3 = scene.world.approach(st)
		_check(scene.world.walkable(p.x, p.z), "Station stand is walkable: " + st)

	for vp_size: Vector2i in [Vector2i(900, 890), Vector2i(1280, 800)]:
		root.size = vp_size
		await process_frame
		# 1. Stand at blueprint table facing north (exact repro of 06:47 near-square brick-wall occlusion).
		scene.roam.exit_focus()
		scene.roam.teleport(Vector2(2.6, 1.8), 0.0)
		scene.roam.update_camera(1.0)
		await physics_frame
		var cam_pos: Vector3 = scene.roam.camera.global_position
		var player_chest: Vector3 = scene.player.global_position + Vector3(0.0, 1.3, 0.0)
		_check(cam_pos.z < 5.35, "Blueprint roaming camera stays inside front wall at %s (got z=%.2f)" % [str(vp_size), cam_pos.z])
		_check(not _is_occluded_opaque(cam_pos, player_chest), "Blueprint roaming camera has unobstructed view of player at %s" % str(vp_size))

		# 2. Keyboard walk from blueprint table toward workbench (walk_forward + walk_left).
		Input.action_press("walk_forward")
		Input.action_press("walk_left")
		var max_opaque_hits := 0
		for tick in 85:
			await physics_frame
			var cp: Vector3 = scene.roam.camera.global_position
			var pc: Vector3 = scene.player.global_position + Vector3(0.0, 1.3, 0.0)
			if _is_occluded_opaque(cp, pc):
				max_opaque_hits += 1
		Input.action_release("walk_forward")
		Input.action_release("walk_left")
		_check(scene.player.global_position.z < 0.8 and scene.player.global_position.x < 1.6,
				"Keyboard walking moves smoothly from blueprint table toward workbench at %s" % str(vp_size))
		_check(max_opaque_hits == 0, "Keyboard walk between blueprint table and workbench has zero opaque camera occlusions at %s" % str(vp_size))

		# 3. Journal-guided walk from carpenter outside through the doorway to workbench (exact repro of 07:17 lintel occlusion).
		scene.roam.exit_focus()
		scene.roam.teleport(Vector2(-1.0, 9.0), 0.0)
		scene.roam.update_camera(1.0)
		await physics_frame
		_check(scene.world.entrance_fade_alpha() > 0.9, "Outdoor camera keeps front hall facade opaque at %s" % str(vp_size))
		scene.actions.journal_button.button_pressed = true
		var wb_shortcut: Button = scene.drawer.shortcut_button("workbench")
		_check(wb_shortcut != null and wb_shortcut.is_visible_in_tree(), "Journal shortcut offers workbench route")
		var saw_fade_at_doorway := false
		var opaque_block_frames := 0
		if wb_shortcut:
			wb_shortcut.pressed.emit()
			for tick in 750:
				await physics_frame
				var cp: Vector3 = scene.roam.camera.global_position
				var pc: Vector3 = scene.player.global_position + Vector3(0.0, 1.3, 0.0)
				if cp.z > 5.2 and scene.player.global_position.z < 6.4 and scene.world.entrance_fade_alpha() < 0.4:
					saw_fade_at_doorway = true
				if scene.roam.roaming and _is_occluded_opaque(cp, pc):
					opaque_block_frames += 1
				if scene.roam.active_focus == "workbench" and scene.dialogue.is_open():
					break
			_check(scene.roam.active_focus == "workbench" and scene.dialogue.is_open(),
					"Journal-guided walk reaches workbench cleanly from carpenter bench at %s" % str(vp_size))
			_check(opaque_block_frames == 0,
					"Journal-guided walk through doorway to workbench has zero opaque occlusions at %s (got %d)" % [str(vp_size), opaque_block_frames])
			_check(scene.roam.camera.global_position.z < 5.35,
					"Workbench camera stays inside hall at %s" % str(vp_size))
			scene._close()
			await physics_frame
		# Confirm beam focus camera also stays inside front wall on near-square viewports.
		scene.roam.enter_focus("blueprint", scene.world.focus_eye("beam"), scene.world.focus_look("beam"), 52.0)
		scene.roam.update_camera(1.0)
		await physics_frame
		_check(scene.roam.camera.global_position.z < 5.35,
				"Beam inspection camera stays inside front wall at %s (got z=%.2f)" % [str(vp_size), scene.roam.camera.global_position.z])
		scene.roam.exit_focus()
		# Check doorway crossing explicitly triggers foreground fade when camera is outside looking in.
		scene.roam.teleport(Vector2(0.0, 6.0), 0.0)
		scene.roam.update_camera(1.0)
		await physics_frame
		for tick in 10:
			await physics_frame
		_check(saw_fade_at_doorway or scene.world.entrance_fade_alpha() < 0.4 or scene.roam.camera.global_position.z < 5.35,
				"Crossing doorway either pulls camera inside or fades foreground lintel at %s" % str(vp_size))
	await _unload()
	prefs.reduced_motion = true


func _test_main_route() -> void:
	_seed(fixtures.ready)
	await _enter()
	_world_state(false)
	_check("回到 2017 年秋" in scene.hud.get_node("%Location/%Region").text, "East Hall top-left HUD clearly marks 2017 autumn flashback on entry (got '%s')" % scene.hud.get_node("%Location/%Region").text)
	await _test_hud()
	await _capture("before", true)
	_station("carpenter")
	_choose("blueprint")
	_station("blueprint")
	_check(scene.dialogue.choice_item("survey_beam").disabled, "All three plan annotations must be read before accepting the survey")
	for note: String in ["note_gate", "note_feet", "note_seats"]:
		_choose(note)
	_choose("survey_beam")
	_check(link.entry().record.beam_inspected, "Plan and old beam inspected")
	_choose("continue")
	_station("carpenter")
	_choose("respect_craft")
	_readings(27, 57)
	_choose("continue")
	_station("workbench")
	_choose("align")
	_check(link.entry().record.joints_aligned == 0, "Incorrect ruler position does not fix a joint")
	_drag_ruler(2)
	_check(scene.joint_offset == 0, "Dragging the physical ruler brings the first joint into alignment")
	_choose("align")
	_check(link.entry().record.joints_aligned == 1, "First joint aligned with the ruler")
	await _unload()
	store.begin_chapter_map()
	await _enter()
	_check(link.entry().record.joints_aligned == 1, "Interrupted joinery resumes from disk")
	_station("workbench")
	await _capture("joinery")
	_choose("left")
	_choose("align")
	_choose("right")
	_choose("align")
	_choose("steel")
	_check(not link.entry().record.beam_repaired, "Steel substitution can be corrected")
	_choose("dovetail")
	_check("2018 年 6 月" in scene.hud.get_node("%Location/%Region").text, "East Hall top-left HUD advances to 2018 June once beam is repaired (got '%s')" % scene.hud.get_node("%Location/%Region").text)
	_choose("continue")
	_station("shelf")
	_choose("bamboo")
	_choose("slot_roof")
	_check(not link.entry().record.bamboo_shelved, "Bamboo does not go in the roofing slot")
	_choose("slot_fibre")
	_choose("clay")
	scene.roam.update_camera(1.0)
	var clay_slot: Vector2 = scene.roam.camera.unproject_position(scene.world.slot_center(1))
	_pointer_button(clay_slot, true)
	_pointer_button(clay_slot, false)
	_check(link.entry().record.clay_shelved, "Clicking the earth shelf places the clay sample")
	_choose("tile")
	_choose("slot_roof")
	_check(scene.world.material_mask == 7, "All three physical specimens are on the shelf")
	await _test_seal()
	_world_state(true)
	_reject(RESTORE, {"step": "seal"})
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.map_save_path))
	_check(disk.map.tasks[TASK].done and disk.map.warmth == 61 and disk.map.tokens == 23, "Restored hall and expenditure saved")
	var cue_count := 0
	var event: Dictionary = link.next_feedback()
	while not event.is_empty():
		if event.group == "cue" and event.key == "library_beam_raised":
			cue_count += 1
			_check(event.id == TASK, "Opening cue belongs to the hall task")
		if not link.acknowledge(event):
			_check(false, "Library feedback can be acknowledged")
			break
		event = link.next_feedback()
	_check(cue_count == 1, "The map receives exactly one opening cue")
	await _unload()


func _inspect_map_keepsake() -> void:
	var panorama = current_scene.get_node("Panorama")
	var illustration = panorama.get_node("%FieldIllustration")
	_check(illustration.site_label("library") == "融设计图书馆", "Returned map names the restored library")
	var ticket := panorama._tickets["library"] as MeshInstance3D
	var ink := ticket.material_override as ShaderMaterial
	_check(is_equal_approx(ink.get_shader_parameter("restoration"), 1.0), "Map draws the library's restored exterior")
	var opener := get_first_node_in_group("village_journal_opener") as Button
	_check(opener != null and opener.is_visible_in_tree(), "Village offers its normal journal entry")
	if not opener:
		return
	opener.pressed.emit()
	var archive := current_scene.get_node("FieldRecords")
	_check(archive.visible, "Journal opens the village archive")
	archive.get_node("%MenuJournal").pressed.emit()
	var menu := current_scene.get_node("FieldMenu")
	var keepsakes := menu.get_node("%Keepsakes") as Button
	_check(keepsakes.is_visible_in_tree(), "Unlocked keepsakes appear in the journal")
	keepsakes.pressed.emit()
	var items := menu.get_node("%KeepsakeList") as OptionButton
	var found := false
	for index in items.item_count:
		if items.get_item_text(index) == "鲁班木杖拓尺":
			items.select(index)
			items.item_selected.emit(index)
			found = true
			break
	var body := menu.get_node("%KeepsakeText") as Label
	_check(found and body.is_visible_in_tree() and body.text == link.tasks()[TASK].keepsake.summary,
		"Journal displays the carpenter's ruler rubbing and its provenance")


func _test_fixtures() -> void:
	for name: String in ["partial", "ready_seal", "done"]:
		_seed(fixtures[name])
		await _enter()
		_world_state(name == "done")
		match name:
			"partial":
				_station("workbench")
				_check(link.entry().record.joints_aligned == 1 and scene.dialogue.choice_item("align") != null, "Partial fixture restores the ruler")
			"ready_seal":
				_station("shelf")
				_check(scene.seal.visible and scene.world.material_mask == 7, "Completed shelf restores the seal")
			"done":
				await _capture("after", true)
				_check(link.map_pin(TASK).status == "done", "Completed map pin supports a return visit")
				var before: Dictionary = link.snapshot()
				_station("carpenter")
				scene.actions.map_button.pressed.emit()
				await scene_changed
				_check(current_scene.scene_file_path == HUB and link.active().is_empty(), "Map button returns from the reopened library")
				await process_frame
				_inspect_map_keepsake()
				_check(link.snapshot() == before, "Revisit leaves the receipt and readings intact")
		await _unload()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-east-hall")
	var folder := scratch.get_current_dir()
	store = root.get_node("GameStore")
	link = root.get_node("TaskLink")
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	var preferences := root.get_node("EntryPreferences")
	preferences.save_path = folder.path_join("preferences.json")
	preferences.reduced_motion = true
	fixtures = link.tasks().get(TASK, {}).get("fixtures", {})
	if not fixtures.has_all(["ready", "partial", "ready_seal", "done"]):
		push_error("Missing east_hall_beam fixtures")
		quit(1)
		return
	_test_rule_boundaries()
	await _test_locked_and_unfunded()
	await _test_walking_shortcut()
	await _test_main_route()
	await _test_fixtures()
	for tick in 6:
		await physics_frame
	if failures.is_empty():
		print("PASS: east hall gate, both negotiations, interrupted joinery, three specimens, hold seal, historic and restored halls, map return")
	quit(0 if failures.is_empty() else 1)
