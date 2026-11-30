extends SceneTree
## End-to-end automated regression test for Task B (reservoir_sample):
## - Verifies live clarity reading (20 / Ⅳ 类 on fresh start, plus custom clarity & tokens preservation)
## - Verifies empty vs filled-unlabeled vs labeled bottle distinction & rejection of premature file_record
## - Verifies sequential sample -> exit -> cold reload -> partial persistence (label & LW-N1 post intact) -> file_record
## - Verifies single-record idempotency on repeat filing & revisit, zero clarity/tokens delta
## - Verifies skipping reservoir_sample still allows chen_accounts + fund_charter to seal and open spring,
##   and reservoir_sample can still be completed afterwards
## - Verifies fresh / partial / done fixtures, legacy partial saves, failed disk write, standalone F6 launch,
##   shared Fieldworker walking + FieldInteractionHUD E-key interaction, and village_hub map_pin round-trip.
## Pass `-- --screenshots` with a graphical display to capture real-engine screenshots.

const HUB := "res://scenes/ui/village_hub.tscn"
const TASK_ID := "reservoir_sample"
const ACTOR := "res://characters/fieldworker/fieldworker.tscn"
const DIALOGUE := "res://components/field_dialogue/dialogue_overlay.tscn"
const TOP_ACTIONS := "res://components/field_visit/top_right_actions.tscn"

var failures := PackedStringArray()
var scratch: DirAccess
var store: Node
var link: Node
var visits: Node
var prefs: Node
var capture := false
var serial := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _wait_frames(count: int = 3) -> void:
	for _i in count:
		await process_frame


func _wait_for(cond: Callable, what: String, timeout_ms: int = 8000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not cond.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	var ok: bool = cond.call()
	_check(ok, "Timed out waiting for " + what)
	return ok


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev, true)
	await _wait_frames(3)


func _click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.global_position = point
		ev.pressed = down
		root.push_input(ev, true)
	await _wait_frames(3)


func _capture(label: String) -> void:
	if not capture or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var path := "res://screenshots/reservoir_sample_%s.png" % label
	_check(root.get_texture().get_image().save_png(path) == OK, "Save screenshot " + label)


func _reset_slot(fixture: Dictionary = {}) -> void:
	serial += 1
	store.map_save_path = scratch.get_current_dir().path_join("chapter-%d.json" % serial)
	store.sim.erase("chapterMap")
	if not fixture.is_empty():
		var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 1, "map": fixture}))
		file.close()
	store.begin_chapter_map()


func _open_task(home: String = "", site: String = "lake") -> Node:
	link.end()
	_check(link.begin(TASK_ID, {"home": home, "site": site}), "Begin reservoir_sample via TaskLink")
	var paths: PackedStringArray = link.resources(TASK_ID)
	_check(not paths.is_empty(), "reservoir_sample registers a scene in task.json")
	change_scene_to_file(paths[0])
	await scene_changed
	await _wait_frames(3)
	return current_scene


func _check_pavilion_label(scene: Node, expected: String) -> void:
	for id: String in ["tea_farmer", "tasting_cup", "desk_reservoir"]:
		var pin := scene.get_node("%WorldPins/Pin_" + id) as Button
		_check(pin.is_visible_in_tree() == (id == expected), "Present the %s label without competing pavilion labels at %s" % [expected, root.size])
		if id == expected:
			_check(scene.copy.world_pins[id] in pin.text, "Keep the full name on " + id)


func _walk_pavilion_targets(scene: Node) -> void:
	var original_size := root.content_scale_size
	var original_window := root.size
	var start: Vector3 = scene.player.position
	var yaw: float = scene.cam_yaw
	for viewport_size: Vector2i in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.content_scale_size = viewport_size
		root.size = viewport_size
		scene._teleport_player(Vector2(start.x, start.z), yaw)
		scene._update_camera(1.0)
		await physics_frame
		await _wait_frames()
		_check_pavilion_label(scene, "tea_farmer")
		_check(scene.visit.current == null, "No table operation is offered at the pavilion steps")
		for id: String in ["tea_farmer", "tasting_cup", "desk_reservoir"]:
			var point := scene.get_node("%Targets/Target_" + id) as FieldInteractionPoint
			var stand := point.to_global(point.approach_offset)
			scene._teleport_player(Vector2(stand.x, stand.z), yaw)
			scene._update_camera(1.0)
			await physics_frame
			await _wait_frames()
			_check_pavilion_label(scene, id)
			_check(scene.visit.current == point and scene.copy.actions[id] == scene.visit.get_node("%Action").text, "The nearby label and key prompt both identify " + id)
			var pin := scene.get_node("%WorldPins/Pin_" + id) as Button
			var subject: Vector2 = scene.roam.camera.unproject_position(point.global_position)
			_check(not pin.get_global_rect().has_point(subject), "Keep the real " + id + " visible below its caption")
			if viewport_size.x == 960:
				await _click(pin.get_global_rect().get_center())
			else:
				await _key(KEY_E)
			_check(scene.roam.active_focus == id and scene.dialogue.is_open(), "Open " + id + " using its visible input")
			await _key(KEY_ESCAPE)
			_check(scene.roam.roaming, "Return to the same pavilion for the next interaction")
			if id == "tasting_cup" and viewport_size.x == 960:
				scene.cam_yaw = yaw
				scene._update_camera(1.0)
				await _wait_frames()
				await _click(scene.roam.camera.unproject_position(point.global_position))
				_check(scene.roam.active_focus == id, "Tap the physical cup below its label")
				await _key(KEY_ESCAPE)
	root.content_scale_size = original_size
	root.size = original_window
	scene._teleport_player(Vector2(start.x, start.z), yaw)
	scene._update_camera(1.0)
	await _wait_frames()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	capture = "--screenshots" in OS.get_cmdline_user_args()
	scratch = DirAccess.create_temp("upstream-reservoir-sample-test")
	var folder := scratch.get_current_dir()
	store = root.get_node("GameStore")
	link = root.get_node("TaskLink")
	visits = root.get_node("OldVisit")
	prefs = root.get_node("EntryPreferences")

	store.save_path = folder.path_join("campaign.json")
	store.meta_path = folder.path_join("meta.json")
	visits.save_path = folder.path_join("visits.json")
	prefs.save_path = folder.path_join("prefs.json")
	prefs.reduced_motion = true

	# ---- 1. Fresh state: live clarity 20/Ⅳ类, shared Fieldworker + HUD, empty bottle, file_record blocked ----
	_reset_slot()
	var scene = await _open_task()
	_check(scene.player.scene_file_path == ACTOR, "Scene reuses shared Fieldworker actor")
	_check(scene.dialogue.scene_file_path == DIALOGUE, "Scene reuses shared FieldDialogueOverlay component")
	_check(scene.top_actions.scene_file_path == TOP_ACTIONS, "Scene reuses shared FieldTopRightActions A1 icon bar")
	_check(scene.top_actions.journal_button.display_caption() == "手记" and scene.top_actions.map_button.display_caption() == "村图", "Top-right A1 buttons show 手记 and 村图 captions")
	scene.top_actions.set_journal_open(true)
	await _wait_frames(2)
	_check(scene.get_node("%GuideMargin").visible and scene.top_actions.journal_button.display_caption() == "收起", "Toggling shared journal book logo opens guide card and flips caption to 收起")
	scene.top_actions.set_journal_open(false)
	await _wait_frames(2)
	_check(not scene.get_node("%GuideMargin").visible and scene.top_actions.journal_button.display_caption() == "手记", "Closing shared journal book logo hides guide card cleanly")
	_check(not scene.dialogue.is_open(), "Shared dialogue overlay stays hidden while roaming")
	_check(scene.meter_strip is FieldMeterStrip and scene.journal_drawer is FieldJournalDrawer and scene.seal_dock is FieldHoldSealDock, "Scene uses shared v2.1 FieldMeterStrip, FieldJournalDrawer and FieldHoldSealDock")
	var fresh_meter: String = scene.meter_strip.summary_text()
	_check("水质 20／Ⅳ 类" in fresh_meter and "烟火 待访" in fresh_meter and "筹码 0" in fresh_meter, "Fresh launch reads clarity 20/Ⅳ类, warmth and tokens 0 via FieldMeterStrip (%s)" % fresh_meter)
	_check("20／Ⅳ 类" in scene.world_refs.sheet_reading.text, "3D monitoring sheet displays live clarity 20/Ⅳ类")
	_check(not scene.world_refs.desk_bottle.water_body.visible and not scene.world_refs.desk_bottle.label_node.visible, "Fresh desk bottle is visibly empty and unlabeled")
	_check(scene.world_refs.desk_bottle.cork_loose.visible and not scene.world_refs.desk_bottle.cork_seated.visible, "Fresh empty bottle has loose cork beside it")
	_check(not scene.world_refs.spot_sign_mounted.visible, "Inlet LW-N1 post is unmarked before sampling")
	await _capture("fresh_roam")
	await _walk_pavilion_targets(scene)

	# Verify physical 3rd-person walking & proximity E-key interaction on the shared FieldInteractionHUD!
	var start_pos: Vector3 = scene.player.global_position
	for _step in 8:
		scene.player.travel_by(Vector2(-0.28, -0.06), 0.05)
	_check(scene.player.global_position.x < start_pos.x - 1.0, "Fieldworker walks smoothly up the pavilion steps")
	scene._teleport_player(Vector2(-2.75, -0.18), PI)
	scene.cam_yaw = PI
	scene._update_camera(1.0)
	await _wait_frames(3)
	scene.visit.refresh()
	_check(scene.visit.current != null and scene.visit.current.action_id == &"desk_reservoir", "FieldInteractionHUD detects desk_reservoir in reach")
	await _key(KEY_E)
	_check(scene.focus_mode == scene.FocusMode.DESK_REVIEW, "Pressing E enters desk review close-up")
	_check(scene.dialogue.is_open() and scene.dialogue.choice_item("file_record").disabled, "Archive choice is disabled before sampling")
	_check(not scene.submit_file_record() and not link.submit("file_record"), "Premature file_record is rejected by both UI and rules")
	_check(not link.snapshot().tasks.reservoir_sample.sampled and not link.snapshot().tasks.reservoir_sample.done, "Premature filing writes nothing")
	await _capture("fresh_desk_empty")

	# Talk with old tea farmer & inspect tasting cup and upstream creek flow
	var farmer_anim: AnimationPlayer = scene.world_refs.get("farmer_anim") as AnimationPlayer
	_check(scene.farmer_rig is FieldNpcRig, "Tea farmer uses shared FieldNpcRig skeletal controller")
	_check(farmer_anim != null and farmer_anim.has_animation(&"idle_tea") and farmer_anim.has_animation(&"talk_tea") and farmer_anim.has_animation(&"nod_tea"), "Rigged 3D tea farmer GLB includes idle_tea, talk_tea and nod_tea animations")
	_check(scene.get_node("%World").find_child("BambooGrove", true, false) != null and scene.get_node("%World").find_child("NorthBambooHillside", true, false) != null, "Reservoir scene uses sculpted Blender bamboo_grove.glb hillside & lanceolate foliage")
	scene.open_focus_direct("tea_farmer")
	await _wait_frames(3)
	_check("茶" in scene.dialogue.dialogue_text() and "北溪入库口" in scene.dialogue.dialogue_text(), "Tea farmer introduces the turbid tea and north creek inlet")
	_check(scene.dialogue.active_choice_id() == "talk_primary", "Shared dialogue overlay focuses primary floating choice")
	await _capture("tea_farmer_talk")
	scene.open_focus_direct("tasting_cup")
	await _wait_frames(2)
	_check("白瓷" in scene.dialogue.speaker_text(), "Tasting cup close-up explains the cup question")
	var tea_save: Dictionary = link.snapshot()
	_check(scene.dialogue.trigger_choice("pour_tea"), "Ask the tea steward to pour from the earthen pot")
	_check("阿茗婶" in scene.dialogue.speaker_text() and is_equal_approx(scene.world_refs.tasting_cup.get_node("TeaSurface").position.y, 0.092), "Reduced-motion tea service fills the porcelain cup immediately")
	_check(scene.steward_rig.has_pose(&"talk") and link.snapshot() == tea_save, "The tea conversation preserves the campaign state")
	await _capture("pour_tea")
	scene.open_focus_direct("creek_mouth")
	await _wait_frames(2)
	_check("上游" in scene.dialogue.speaker_text(), "Upstream creek mouth clearly shows inflow direction")
	_check(scene.dialogue.trigger_choice("trace_culvert") and "三号竹沟" in scene.dialogue.dialogue_text(), "Trace the runoff from the No. 3 bamboo ditch to this inlet")

	# ---- 2. Go to north inlet LW-N1: scoop water -> apply label (`sample`) -> exit -> cold reload (partial) ----
	scene.open_focus_direct("inlet_sample")
	await _wait_frames(2)
	_check(scene.world_refs.inlet_bottle.root.visible and not scene.world_refs.inlet_bottle.water_body.visible, "Inlet close-up begins with empty bottle")
	_check(scene.dialogue.choice_item("stick_label").disabled and not scene.apply_label_and_submit(), "Cannot apply label before scooping water")

	_check(scene.scoop_water(), "Scooping fills the bottle at the inlet")
	_check(scene.world_refs.inlet_bottle.water_body.visible and scene.world_refs.inlet_bottle.cork_seated.visible and not scene.world_refs.inlet_bottle.label_node.visible, "Filled bottle visibly shows water & seated cork before labeling")
	_check(not link.snapshot().tasks.reservoir_sample.sampled, "Scooping alone waits for point label before committing sample")

	var rev_before_sample: int = link.snapshot().revision
	_check(scene.apply_label_and_submit(), "Applying LW-N1 label submits TaskLink.submit('sample')")
	_check(link.snapshot().tasks.reservoir_sample.sampled and not link.snapshot().tasks.reservoir_sample.done, "Sample saved without completing archive")
	_check(link.snapshot().tasks.reservoir_sample.spot == "LW-N1", "Spot LW-N1 is saved in record")
	_check(link.snapshot().revision == rev_before_sample + 1, "Sample commits exactly one revision")
	_check(link.snapshot().clarity == 20 and link.snapshot().tokens == 0, "Sampling preserves clarity (20) and tokens (0)")
	_check(scene.world_refs.inlet_bottle.label_node.visible and scene.world_refs.spot_sign_mounted.visible, "Bottle label and inlet LW-N1 signpost appear immediately")
	await _capture("inlet_sampled")

	# Exit mid-task, clear memory cache, and re-enter from disk!
	scene._leave_scene()
	_check(link.active().is_empty(), "Mid-task leave closes via TaskLink")
	store.sim.erase("chapterMap")
	store.begin_chapter_map()
	scene = await _open_task()
	_check(link.snapshot().tasks.reservoir_sample.sampled and not link.snapshot().tasks.reservoir_sample.done, "Partial sampled state survives cold reload")
	_check(link.snapshot().tasks.reservoir_sample.spot == "LW-N1", "Spot LW-N1 survives cold reload")
	_check(scene.world_refs.desk_bottle.water_body.visible and scene.world_refs.desk_bottle.label_node.visible and scene.world_refs.desk_bottle.cork_seated.visible, "Re-entry restores filled & labeled bottle on desk")
	_check(scene.world_refs.spot_sign_mounted.visible, "Re-entry keeps LW-N1 signpost mounted at the inlet")
	_check(not scene.apply_label_and_submit() and not link.submit("sample"), "Repeated sample submit is rejected")

	scene._teleport_player(Vector2(-0.35, 0.35), 0.88)
	scene._update_camera(1.0)
	await physics_frame
	await _wait_frames()
	_check_pavilion_label(scene, "desk_reservoir")

	# Cross-check creek sketch and monitoring sheet at desk, then file_record!
	scene.open_focus_direct("desk_reservoir")
	await _wait_frames(3)
	_check(scene.dialogue.choice_item("file_record").disabled, "File choice waits until both creek sketch and sheet are inspected")
	await _capture("partial_desk")
	var sampled_save: Dictionary = link.snapshot()
	_check(scene.dialogue.trigger_choice("titration"), "Compare the reference vials at the sampling desk")
	_check("1.42 mg/L" in scene.dialogue.dialogue_text() and "0.64 mg/L" in scene.dialogue.dialogue_text(), "Show both dated nitrogen observations")
	var winter: Material = scene.world_refs.comparison_samples[0].material_override
	var spring: Material = scene.world_refs.comparison_samples[1].material_override
	_check(winter.albedo_color != spring.albedo_color and link.snapshot() == sampled_save, "The winter and spring vials develop different colors without changing live water quality")
	await _capture("reference_vials")

	await _click(scene.screen_point("sketch"))
	_check(scene.checked_sketch and scene.world_refs.sketch_ring.visible, "Clicking 3D creek sketch verifies inflow & LW-N1 spot")
	await _click(scene.screen_point("sheet"))
	_check(scene.checked_sheet and scene.world_refs.sheet_ring.visible, "Clicking 3D monitoring sheet verifies readings")
	_check(not scene.dialogue.choice_item("file_record").disabled and scene.seal_dock.visible, "File choice and HoldSealDock unlock after inspecting both sketch and sheet")

	# Verify HoldSealDock early release safely cancels without filing
	scene.seal_dock.hold_duration = 0.20
	_check(scene.seal_dock.start_hold(&"button"), "HoldSealDock starts holding on desk archive")
	scene.seal_dock._process(0.06)
	scene.seal_dock.end_hold(&"button")
	_check(not link.snapshot().tasks.reservoir_sample.done, "Early release on HoldSealDock cancels without filing")

	var rev_before_file: int = link.snapshot().revision
	_check(scene.dialogue.active_choice_id() == "file_record", "Unlocked archive choice becomes active for F-key confirm")
	await _key(KEY_F)
	var after_done: Dictionary = link.snapshot()
	_check(after_done.tasks.reservoir_sample.done and after_done.tasks.reservoir_sample.sampled, "Task marked done after filing")
	_check(after_done.clarity == 20 and after_done.tokens == 0 and after_done.warmth == -1, "Filing keeps clarity, tokens and warmth completely unchanged")
	_check(after_done.revision == rev_before_file + 1 and scene.filing_plays == 1, "Filing commits exactly one record revision")
	_check(scene.world_refs.monitoring_sheet.material_override == scene.world_refs.sheet_mat_filed, "3D monitoring sheet switches to stamped filed edition")
	_check("调查记录：1 条" in scene.meter_strip.summary_text(), "HUD shows single archived observation record")
	await _capture("desk_sample_and_sketch")

	# ---- 3. Repeat filing & revisit idempotency ----
	for _i in 4:
		_check(not scene.submit_file_record() and not link.submit("file_record"), "Repeated archive attempt rejected")
	_check(link.snapshot() == after_done and scene.filing_plays == 1, "Repeated archive leaves save and record count identical")

	# Cold reload revisit (done state)
	scene._leave_scene()
	store.sim.erase("chapterMap")
	store.begin_chapter_map()
	scene = await _open_task()
	_check(link.snapshot() == after_done and scene.filing_plays == 0, "Done revisit restores cleanly without re-filing")
	_check(scene.world_refs.desk_bottle.label_node.visible and scene.world_refs.spot_sign_mounted.visible, "Done revisit retains labeled bottle and same LW-N1 inlet signpost")
	scene.open_focus_direct("desk_reservoir")
	await _wait_frames(2)
	_check("同一条调查记录" in scene.dialogue.speaker_text() and scene.dialogue.choice_item("file_record").disabled, "Done desk revisit shows same single record with no duplicate submit")
	scene.open_focus_direct("inlet_sample")
	await _wait_frames(2)
	_check("重访同一水口" in scene.dialogue.speaker_text() and scene.world_refs.spot_sign_mounted.visible, "Done inlet revisit lets player recognize the same LW-N1 inlet")
	await _capture("done_revisit_inlet")

	# ---- 4. Custom non-zero clarity & tokens preserved + skipping reservoir_sample still opens spring ----
	_reset_slot({"clarity": 52, "tokens": 9})
	scene = await _open_task()
	_check("水质 52／Ⅲ 类" in scene.meter_strip.summary_text() and "筹码 9" in scene.meter_strip.summary_text(), "Custom clarity (52/Ⅲ类) and tokens (9) display accurately")
	# Skip reservoir_sample completely and finish chen_accounts + fund_charter to open spring!
	scene._leave_scene()
	_check(store.submit_map_task("chen_accounts", "compensation") and store.submit_map_task("chen_accounts", "work_note"), "Settle Chen accounts with reservoir_sample untouched")
	_check(store.submit_map_task("fund_charter", "pledge") and store.submit_map_task("fund_charter", "seal"), "Skip reservoir_sample and still seal charter & open spring")
	_check(link.snapshot().spring == true and not link.snapshot().tasks.reservoir_sample.done, "Spring opens while reservoir_sample remains skipped")
	# Complete optional reservoir_sample AFTER spring opens, preserving clarity=52, tokens=9, spring=true
	scene = await _open_task()
	scene.open_focus_direct("inlet_sample")
	_check(scene.scoop_water() and scene.apply_label_and_submit(), "Can still sample after spring opens")
	scene.open_focus_direct("desk_reservoir")
	_check(scene.inspect_sketch() and scene.inspect_sheet() and scene.submit_file_record(), "Can still file record after spring opens")
	_check(link.snapshot().clarity == 52 and link.snapshot().tokens == 9 and link.snapshot().spring == true, "Post-spring survey preserves clarity (52), tokens (9), and spring state")

	# ---- 5. Declared fixtures (fresh, partial, done) + legacy partial save without spot field ----
	var task_fixtures: Dictionary = link.tasks()[TASK_ID].fixtures
	for fname in ["fresh", "partial", "done"]:
		_reset_slot({} if fname == "fresh" else task_fixtures[fname])
		scene = await _open_task()
		var rec: Dictionary = link.snapshot().tasks.reservoir_sample
		_check(scene.world_refs.desk_bottle.label_node.visible == rec.sampled, "Fixture %s bottle state matches sampled" % fname)
		_check(scene.world_refs.spot_sign_mounted.visible == rec.sampled, "Fixture %s inlet signpost matches sampled" % fname)
		_check((scene.world_refs.monitoring_sheet.material_override == scene.world_refs.sheet_mat_filed) == rec.done, "Fixture %s sheet state matches done" % fname)

	# Legacy partial save missing `spot` must gracefully fall back to LW-N1
	_reset_slot({"clarity": 27, "tasks": {"reservoir_sample": {"sampled": true}}})
	scene = await _open_task()
	_check(scene._current_spot_id() == "LW-N1" and scene.world_refs.desk_bottle.label_node.visible and "27／Ⅳ 类" in scene.meter_strip.summary_text(), "Legacy partial save restores LW-N1 label and clarity 27/Ⅳ类")

	# ---- 6. Failed disk write must not fake completion ----
	_reset_slot()
	scene = await _open_task()
	store.map_save_path = folder.path_join("nonexistent/blocked/chapter.json")
	scene.open_focus_direct("inlet_sample")
	scene.scoop_water()
	var prev_err := Engine.print_error_messages
	Engine.print_error_messages = false
	var wrote_sample: bool = scene.apply_label_and_submit()
	Engine.print_error_messages = prev_err
	_check(not wrote_sample and not scene.world_refs.spot_sign_mounted.visible and scene.scooped_unlabeled, "Failed disk write keeps scooped state for retry without faking success")

	# ---- 7. Real village_hub map_pin entry & TaskLink.leave() return + standalone F6 launch ----
	_reset_slot()
	visits.save_path = folder.path_join("visits-hub.json")
	visits.start_new_journal()
	change_scene_to_file(HUB)
	await _wait_for(func() -> bool: return current_scene != null and current_scene.scene_file_path == HUB, "village hub")
	await _wait_frames(2)
	var hub = current_scene
	await _click(hub.screen_point("book"))
	await _wait_for(func() -> bool: return hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree(), "village panorama")
	var pin_pt: Vector2 = hub.screen_point("task:" + TASK_ID)
	_check(root.get_visible_rect().has_point(pin_pt), "reservoir_sample map_pin is reachable on village panorama")
	await _capture("map_pin")
	await _click(pin_pt)
	_check(hub.get_node("TaskCard").is_visible_in_tree() and "一盏茶的来水" in hub.get_node("TaskCard/%TaskTitle").text, "Clicking tea farmer pin opens task card")
	await _capture("quest_card")
	await _click(hub.get_node("TaskCard/%EnterTask").get_global_rect().get_center())
	if await _wait_for(func() -> bool: return current_scene != null and current_scene.scene_file_path == link.resources(TASK_ID)[0], "reservoir_sample scene from hub"):
		await _wait_frames(2)
		current_scene._leave_scene()
		await _wait_for(func() -> bool: return current_scene != null and current_scene.scene_file_path == HUB and current_scene.page == current_scene.Page.MAP, "return to village map via TaskLink.leave()")

	# Standalone F6 launch
	link.end()
	change_scene_to_file(link.resources(TASK_ID)[0])
	await scene_changed
	await _wait_frames(2)
	_check(current_scene != null and current_scene.entry.task == TASK_ID and "水质 20／Ⅳ 类" in current_scene.meter_strip.summary_text(), "Standalone F6 launch initializes TaskLink.entry('reservoir_sample')")

	unload_current_scene()
	for _f in 6:
		await physics_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: reservoir_sample clarity 20/IV, empty-vs-labeled bottle, sample->reload->file_record, idempotent revisit, optional skip->spring, fixtures and hub round-trip")
	quit(0 if failures.is_empty() else 1)
