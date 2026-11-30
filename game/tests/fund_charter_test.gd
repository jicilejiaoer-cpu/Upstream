extends SceneTree
## Automated end-to-end verification for Task 3 (fund_charter) 3D Mini-World Level:
## - Real player route: village_hub cover -> panoramic map 2D avatar + red '!' pin ->
##   quest detail card -> enter 3D Bamboo Courtyard & Old Camphor Plaza mini-world.
## - Verifies 3rd-person walking (courtyard, open 堂屋, stone steps, creek bridge, camphor plaza),
##   4 distributed 3D world clues, village notice board, refusal branch & map memory,
##   empathy dialogue (+6 warmth), cautious dialogue (35 warmth), tactile 3D ledger/abacus/pledge,
##   mouse/touch/keyboard long-press seal with early-release retry, and strict zero token delta (0, 8, 33).

const HUB := "res://scenes/ui/village_hub.tscn"
const TASK_ID := "fund_charter"
const DIALOGUE := "res://components/field_dialogue/dialogue_overlay.tscn"
const TOP_ACTIONS := "res://components/field_visit/top_right_actions.tscn"

var failures := PackedStringArray()
var scratch: DirAccess
var capture_screenshots := false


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


func _wait_scene(path: String) -> bool:
	return await _wait_for(func() -> bool: return current_scene != null and current_scene.scene_file_path == path, path)


func _capture(filename: String) -> void:
	if not capture_screenshots or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/%s.png" % filename
	_check(root.get_texture().get_image().save_png(path) == OK, "Save screenshot " + filename)


func _mouse_click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = point
		ev.global_position = point
		ev.pressed = pressed
		root.push_input(ev, true)
	await _wait_frames(3)


func _mouse_hold(point: Vector2, seconds: float) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = point
	down.global_position = point
	down.pressed = true
	root.push_input(down, true)
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = point
	up.global_position = point
	up.pressed = false
	root.push_input(up, true)
	await _wait_frames(2)


func _touch_hold(point: Vector2, seconds: float) -> void:
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = point
	down.pressed = true
	root.push_input(down, true)
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await process_frame
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = point
	up.pressed = false
	root.push_input(up, true)
	await _wait_frames(2)


func _key_hold(keycode: Key, seconds: float) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.pressed = true
	root.push_input(down, true)
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.pressed = false
	root.push_input(up, true)
	await _wait_frames(2)


func _write_fixture(store: Node, state: Dictionary) -> void:
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _open_task(link: Node, home: String = HUB) -> Node:
	_check(link.begin(TASK_ID, {"home": home}), "Begin fund_charter via TaskLink")
	var resources: PackedStringArray = link.resources(TASK_ID)
	_check(not resources.is_empty(), "fund_charter registers a scene in task.json")
	change_scene_to_file(resources[0])
	await scene_changed
	await _wait_frames(3)
	return current_scene


func _finish_approach(scene: Node) -> void:
	for frame in 1800:
		if not scene.player.following_path:
			break
		scene._physics_process(1.0 / 60.0)
	await _wait_frames(2)


func _check_walking(scene: Node) -> void:
	var actor: Node3D = scene.get_node("%PlayerWalker")
	var skeleton: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
	var animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var left := skeleton.find_bone("Foot.L")
	var right := skeleton.find_bone("Foot.R")
	var wrist := skeleton.find_bone("Hand.L")
	_check(left >= 0 and right >= 0 and wrist >= 0, "Imported stride drives both feet and the opposite arm")
	if left < 0 or right < 0 or wrist < 0:
		return
	var dt := 1.0 / 60.0
	# Use the normal input path with reduced motion enabled. Advancing the engine
	# clip explicitly makes the measurements independent of headless frame rate.
	scene._teleport_player(Vector2(0, -4.0), 0)
	Input.action_press("walk_forward")
	var peak_lift := Vector2.ZERO
	var first_plant := Vector3.ZERO
	var planted_distance := 0.0
	var plant_samples := 0
	var legs: Array[float] = []
	var hands: Array[float] = []
	for frame in 121:
		scene._physics_process(dt)
		animation.advance(dt)
		var foot_l := skeleton.global_transform * skeleton.get_bone_global_pose(left).origin
		var foot_r := skeleton.global_transform * skeleton.get_bone_global_pose(right).origin
		var hand_l := skeleton.global_transform * skeleton.get_bone_global_pose(wrist).origin
		if frame < 61:
			continue
		peak_lift.x = maxf(peak_lift.x, foot_l.y - foot_r.y)
		peak_lift.y = maxf(peak_lift.y, foot_r.y - foot_l.y)
		legs.append(foot_l.z - foot_r.z)
		hands.append(hand_l.z - scene.player.global_position.z)
		var phase := animation.current_animation_position / animation.current_animation_length
		if phase >= 0.15 and phase <= 0.32:
			if plant_samples == 0:
				first_plant = foot_l
			planted_distance = maxf(planted_distance, first_plant.distance_to(foot_l))
			plant_samples += 1
	_check(scene.player.pose == &"walk" and peak_lift.x > 0.09 and peak_lift.y > 0.09,
		"With reduced motion on, both feet still lift alternately during real movement")
	_check(plant_samples >= 6 and planted_distance < 0.055, "The planted ankle stays in place as the walker travels over it")
	var back := legs.find(legs.max())
	var ahead := legs.find(legs.min())
	_check(hands[ahead] > hands[back] + 0.15, "The left wrist swings back when the left leg reaches forward")
	Input.action_release("walk_forward")
	for frame in 30:
		scene._physics_process(dt)
		animation.advance(dt)
	var stopped_at: Vector3 = scene.player.global_position
	scene._physics_process(dt)
	_check(scene.player.pose == &"idle" and scene.player.global_position.is_equal_approx(stopped_at),
		"Releasing movement settles into a stationary idle")
	# Cross the speed boundary at a known phase; switching lead legs would pop.
	scene.player.set_ground_speed(1.55)
	animation.seek(animation.current_animation_length * 0.67, true)
	scene.player.set_ground_speed(2.95)
	_check(scene.player.pose == &"jog" and is_equal_approx(animation.current_animation_position / animation.current_animation_length, 0.67),
		"Shift-speed jogging carries the current stride phase across the blend")
	# Half deflection on the existing touch stick should produce a shorter
	# distance over time and a proportionally slower stride.
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = Vector2(100, 220)
	touch.pressed = true
	root.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = touch.position + Vector2(26, 0)
	drag.relative = Vector2(26, 0)
	root.push_input(drag, true)
	var touch_start: Vector3 = scene.player.global_position
	for frame in 60:
		scene._physics_process(dt)
		animation.advance(dt)
	var distance: float = scene.player.global_position.distance_to(touch_start)
	_check(distance > 0.65 and distance < 0.85 and scene.player.pose == &"walk"
		and animation.speed_scale < 0.60, "Half-strength touch walking reduces both pace and cadence")
	touch.pressed = false
	root.push_input(touch, true)
	scene.show_stage(scene.Stage.WANG,true)


func _run() -> void:
	capture_screenshots = "--screenshots" in OS.get_cmdline_user_args()
	scratch = DirAccess.create_temp("upstream-fund-charter-test")
	var dir := scratch.get_current_dir()
	var store = root.get_node("GameStore")
	var visits = root.get_node("OldVisit")
	var prefs = root.get_node("EntryPreferences")
	var link = root.get_node("TaskLink")

	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	visits.save_path = dir.path_join("visits.json")
	prefs.save_path = dir.path_join("prefs.json")
	prefs.reduced_motion = true

	# 1. Start from real game entry: cover -> panoramic map -> 2D ink avatar + red '!' pin -> quest detail card -> enter.
	change_scene_to_file(HUB)
	await _wait_scene(HUB)
	await _wait_frames(2)
	var hub = current_scene
	_check(hub.scene_file_path == HUB and hub.page == hub.Page.COVER, "Game starts at closed book cover")
	await _mouse_click(hub.screen_point("book"))
	await _wait_for(func() -> bool: return hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree(), "panoramic village map")

	var pin_pt: Vector2 = hub.screen_point("task:" + TASK_ID)
	_check(root.get_visible_rect().has_point(pin_pt), "Task 3 2D ink avatar + red '!' pin is reachable on the panoramic map")
	await _capture("fund_charter_map_pin")

	await _mouse_click(pin_pt)
	var card: Control = hub.get_node("TaskCard")
	_check(card.is_visible_in_tree(), "Clicking avatar pin opens quest detail and objectives sheet")
	_check("竹坡第一印" in card.get_node("%TaskTitle").text, "Quest card displays task title")
	_check(card.get_node("%TaskObjectives").get_child_count() >= 3, "Quest card lists live task objectives")
	await _capture("fund_charter_quest_card")

	await _mouse_click(card.get_node("%EnterTask").get_global_rect().get_center())
	await _wait_scene(link.resources(TASK_ID)[0])
	await _wait_frames(3)
	var scene = current_scene
	_check(scene.focus_mode == scene.FocusMode.ROAM and scene.stage == scene.Stage.WANG, "Entering opens in 3rd-person ROAM mode at Wang's courtyard")
	_check(scene.dialogue.scene_file_path == DIALOGUE, "fund_charter reuses shared FieldDialogueOverlay component")
	_check(scene.top_actions.scene_file_path == TOP_ACTIONS, "fund_charter reuses shared FieldTopRightActions A1 icon bar")
	_check(scene.wang_house_rig is FieldNpcRig, "fund_charter NPCs use shared FieldNpcRig controller")
	_check(not scene.dialogue.is_open(), "Shared dialogue overlay stays hidden while roaming courtyard")
	_check(scene.get_node("%PlayerWalker").is_visible_in_tree() and scene.get_node("%MiniWorld").is_visible_in_tree(), "3D player walker and full bamboo courtyard mini-world are active")
	await _capture("fund_charter_courtyard_roam")

	for node_name in ["PlayerWalker", "WangKangyun", "VillagerRep", "TrustWitness"]:
		var actor: Node3D = scene.get_node("%" + node_name)
		var skeletons := actor.find_children("*", "Skeleton3D", true, false)
		_check(skeletons.size() == 1 and skeletons[0].get_bone_count() >= 48, node_name + " has a weighted humanoid skeleton")
		var animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(animation != null and animation.has_animation("walk") and animation.has_animation("jog" if node_name == "PlayerWalker" else "refuse_close"), node_name + " has walk and performance clips")
	_check(not scene.journal_drawer.is_visible_in_tree(), "Exploration begins with the notebook closed")
	_check_walking(scene)
	# With animations enabled a tap must route out through the gate and across the bridge.
	prefs.reduced_motion = false
	scene._teleport_player(Vector2(6.0,-8.0),0.0)
	scene._plan_walk(Vector2(-3.0,13.5))
	var crossed_bridge := false
	for step in 1200:
		if not scene.player.following_path:
			break
		scene._physics_process(1.0/60.0)
		if absf(scene.player.global_position.z-4.2) < 0.2 and absf(scene.player.global_position.x) < 1.32:
			crossed_bridge = true
	_check(crossed_bridge and Vector2(scene.player.global_position.x,scene.player.global_position.z).distance_to(Vector2(-3,13.5))<0.16, "Point navigation from side yard uses the gate and crosses the physical bridge")
	prefs.reduced_motion = true
	scene.show_stage(scene.Stage.WANG,true)

	# Verify physical 3D walking from courtyard gate north toward 堂屋 and south across the stone creek bridge!
	var start_z: float = scene.player.global_position.z
	for _step in 12:
		scene.player.travel_by(Vector2(0.0, -0.35), 0.05)
	_check(scene.player.global_position.z < start_z - 3.0, "Player physically walks across Wang's 3D courtyard")
	await _wait_frames(2)

	# 2. Walk up to Wang Kangyun in the open 堂屋 and test the REFUSAL branch.
	await _mouse_click(scene.screen_point("wang_npc"))
	_check(scene.player.following_path, "Tapping Wang in the world starts an approach with reduced motion enabled")
	await _finish_approach(scene)
	_check(scene.focus_mode == scene.FocusMode.WANG_TALK, "Approaching Wang Kangyun enters in-world 堂屋 conversation")
	await _capture("fund_charter_wang_talk")

	await _mouse_click(scene.screen_point("r1_push"))
	_check(scene.wang_phase == scene.WangPhase.R2_TENSE, "Pushy opening makes Wang skeptical")
	await _mouse_click(scene.screen_point("r2_push"))
	_check(scene.wang_phase == scene.WangPhase.REFUSED, "Repeated pushy dialogue triggers Wang Kangyun's refusal")
	_check(scene.wang_house_rig.pose == &"refuse_close", "Wang Kangyun animates into refuse_close pose on rejection")
	_check(link.snapshot().tasks.fund_charter.stance == "refused" and link.snapshot().tasks.fund_charter.refusals == 1, "Refusal state persists to save without soft-locking")
	_check(not link.snapshot().tasks.fund_charter.pledged, "Refusal leaves pledged false")
	await _capture("fund_charter_refused")

	# Leave after refusal back to panoramic map -> verify quest card reflects refusal memory -> re-enter.
	await _mouse_click(scene.screen_point("refuse_leave"))
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to map after refusal")
	hub = current_scene
	await _mouse_click(hub.screen_point("task:" + TASK_ID))
	card = hub.get_node("TaskCard")
	_check("婉拒" in card.get_node("%TaskStatus").text and not card.get_node("%TaskNote").text.is_empty(), "Map quest card remembers Wang's refusal")
	await _mouse_click(card.get_node("%EnterTask").get_global_rect().get_center())
	await _wait_scene(link.resources(TASK_ID)[0])
	await _wait_frames(3)
	scene = current_scene
	_check("上回" in scene.dialogue.dialogue_text(), "Wang remembers prior refusal on re-entry")

	# 3. Explore all 4 distributed 3D clues across the bamboo shed, west porch, water vat, and 堂屋 east cabinet!
	for clue_key in ["clue_herbicide", "clue_billhook", "clue_water_notice", "clue_tuition"]:
		if scene.screen_point(clue_key) == Vector2(-1, -1):
			await _mouse_click(scene.top_actions.journal_button.get_global_rect().get_center())
		var pt: Vector2 = scene.screen_point(clue_key)
		_check(root.get_visible_rect().has_point(pt), "World clue %s is reachable" % clue_key)
		await _mouse_click(pt)
		await _finish_approach(scene)
		if clue_key == "clue_herbicide":
			await _capture("fund_charter_clue_discovered")
		await _mouse_click(scene.screen_point("step_roam"))
	_check(scene.discovered_clues.size() == 4, "All 4 distributed 3D world clues discovered")
	_check(scene.focus_mode == scene.FocusMode.ROAM, "Closing clue inspection returns smoothly to 3rd-person roam")

	# The tuition slip faces the cabinet. Use the in-game location tab to return to the courtyard entrance.
	await _mouse_click(scene.top_actions.journal_button.get_global_rect().get_center())
	await _mouse_click(scene.journal_drawer.shortcut_button("stage_wang").get_global_rect().get_center())
	await _wait_frames(2)
	_check(scene.screen_point("wang_npc") != Vector2(-1,-1), "Wang is in sight from the courtyard entrance")
	await _mouse_click(scene.screen_point("wang_npc"))
	_check(scene.player.following_path, "Tapping Wang in the world starts an approach with reduced motion enabled")
	await _finish_approach(scene)
	_check(scene.screen_point("r1_empathy") != Vector2(-1, -1), "Water/herbicide clues unlock Round 1 empathy option")
	await _mouse_click(scene.screen_point("r1_empathy"))
	_check(scene.screen_point("r2_tuition") != Vector2(-1, -1) and scene.screen_point("r2_billhook") != Vector2(-1, -1), "Tuition and billhook clues unlock Round 2 empathy options")
	await _mouse_click(scene.screen_point("r2_tuition"))
	_check(scene.screen_point("r3_empathy") != Vector2(-1, -1), "Clues unlock Round 3 village-solidarity empathy option")
	await _mouse_click(scene.screen_point("r3_empathy"))
	_check(scene.wang_phase == scene.WangPhase.DESK_CHECK and scene.focus_mode == scene.FocusMode.WANG_DESK and scene.empathy_score >= 2, "Empathy dialogue wins Wang over and focuses on the Eight-Immortals Table")
	_check(not scene.submit_pledge(), "Cannot pledge before checking both bamboo ledger pages")

	# Inspect both ledger pages on the Eight-Immortals Table via 3D clicks.
	await _mouse_click(scene.screen_point("income"))
	_check(scene.checked_income, "Clicking 3D left ledger page checks Wang bamboo income")
	await _mouse_click(scene.screen_point("terms"))
	_check(scene.checked_terms, "Clicking 3D right ledger page checks delegation & compensation terms")
	await _capture("fund_charter_wang_ledger")

	# Sign pledge via 3D pledge slip click.
	await _mouse_click(scene.screen_point("pledge"))
	_check(link.snapshot().tasks.fund_charter.pledged and not link.snapshot().tasks.fund_charter.done, "Pledge saved without completing charter")
	_check(link.snapshot().tasks.fund_charter.empathy >= 2 and link.snapshot().tasks.fund_charter.stance == "empathetic", "Empathy stance saved with pledge")
	_check(link.snapshot().tokens == 0 and link.snapshot().clarity == 20 and link.snapshot().warmth == -1, "Pledge preserves tokens, clarity and warmth")
	_check(link.entry().available.is_empty(), "Seal is held back while Chen's accounts are unfinished")
	await _capture("fund_charter_wang_pledged")

	# Verify physical walk down the stone steps & creek bridge from Wang's courtyard to the Old Camphor Plaza!
	scene._teleport_player(Vector2(0.0, -2.2), PI)
	scene._exit_focus_to_roam()
	for _step in 45:
		scene.player.travel_by(Vector2(0.0, 0.32), 0.05)
	_check(scene.player.global_position.z > 10.5 and scene.stage == scene.Stage.CAMPHOR, "Player can walk continuously across the stone creek bridge into the Old Camphor Plaza")
	await _wait_frames(2)
	await _capture("fund_charter_plaza_roam")

	# Check the village notice board while Chen's accounts are still pending.
	scene._click_hotspot("chen_board")
	await _finish_approach(scene)
	await _wait_frames(2)
	_check(scene.focus_mode == scene.FocusMode.CLUE and "尚待核准" in scene.dialogue.dialogue_text(), "Village notice board reflects pending Chen confirmation")
	scene._exit_focus_to_roam()

	# 5. Mid-visit exit back to panoramic map, complete Chen's accounts (skip reservoir_sample!), and resume.
	await _mouse_click(scene.top_actions.map_button.get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after pledge")
	_check(link.map_pin(TASK_ID).badge == "…", "Map pin switches to waiting badge while Chen's accounts are pending")

	_check(store.submit_map_task("chen_accounts", "compensation") and store.submit_map_task("chen_accounts", "work_note"), "Settle Chen's accounts")
	while not link.next_feedback().is_empty():
		link.acknowledge(link.next_feedback())

	hub = current_scene
	hub.panorama.set_growth_snapshot(link.display_snapshot())
	await _wait_frames(2)
	_check(link.map_pin(TASK_ID).badge == "!", "Map pin restores red '!' once Camphor Tree sealing opens")
	await _mouse_click(hub.screen_point("task:" + TASK_ID))
	await _mouse_click(hub.get_node("TaskCard/%EnterTask").get_global_rect().get_center())
	await _wait_scene(link.resources(TASK_ID)[0])
	await _wait_frames(3)
	scene = current_scene
	_check(scene.stage == scene.Stage.CAMPHOR and scene.focus_mode == scene.FocusMode.ROAM, "Re-entry spawns player at the Old Camphor Plaza entrance")
	_check(scene.get_node("%WangKangyunCamphor").is_visible_in_tree() and scene.get_node("%VillagerRep").is_visible_in_tree() and scene.get_node("%TrustWitness").is_visible_in_tree(), "Wang Kangyun, Villager Rep and Trust Witness stand under the Old Camphor Tree")
	_check(not link.snapshot().tasks.reservoir_sample.done, "Reservoir sample remains optional before sealing")

	# Approach the crowd under the Old Camphor Tree!
	await _mouse_click(scene.screen_point("camphor_crowd"))
	await _finish_approach(scene)
	_check(scene.focus_mode == scene.FocusMode.CAMPHOR_TALK and scene.camphor_phase == scene.CamphorPhase.CROWD_INQUIRY, "Approaching Camphor crowd triggers public witness inquiry")
	await _capture("fund_charter_camphor_crowd")

	_check(scene.screen_point("camphor_invite_wang") != Vector2(-1, -1), "High empathy unlocks inviting Wang Kangyun to speak publicly")
	await _mouse_click(scene.screen_point("camphor_invite_wang"))
	_check(scene.focus_mode == scene.FocusMode.CAMPHOR_SEAL and scene.camphor_phase == scene.CamphorPhase.SEAL_READY and scene.wang_camphor_rig.pose == &"stand_talk", "Wang speaks to villagers and opens stone-table sealing")
	# Verify matte paper anti-glare & zoomable contract reader before stamping (both near-square and widescreen).
	var charter_mesh := scene.get_node("%CharterScroll").find_child("CharterSheet", true, false) as MeshInstance3D
	var charter_mat := charter_mesh.material_override as StandardMaterial3D if charter_mesh else null
	_check(charter_mat != null and charter_mat.specular_mode == BaseMaterial3D.SPECULAR_DISABLED and charter_mat.albedo_color.r <= 0.72,
			"Charter scroll uses low-glare matte paper material")
	var orig_vp: Vector2i = root.size
	for vp_size: Vector2i in [Vector2i(960, 900), Vector2i(1280, 800)]:
		root.size = vp_size
		await _wait_frames(2)
		scene.roam.update_camera(1.0)
		await _mouse_click(scene.screen_point("charter"))
		await _wait_frames(2)
		_check(scene.is_charter_reader_open(), "Clicking 3D charter scroll opens readable text overlay at %s" % str(vp_size))
		var panel: Control = scene._charter_panel
		_check(panel != null and root.get_visible_rect().encloses(panel.get_global_rect()), "Charter reader fits cleanly within viewport at %s" % str(vp_size))
		var zoom_in := panel.find_child("ZoomIn", true, false) as Button
		var zoom_out := panel.find_child("ZoomOut", true, false) as Button
		_check(zoom_in != null and zoom_out != null, "Charter reader provides zoom controls")
		if zoom_in and zoom_out:
			zoom_in.pressed.emit()
			zoom_in.pressed.emit()
			await _wait_frames(1)
			_check(scene.charter_zoom() > 1.25 and root.get_visible_rect().encloses(panel.get_global_rect()),
					"Zooming charter text keeps panel inside viewport at %s" % str(vp_size))
			zoom_out.pressed.emit()
			zoom_out.pressed.emit()
		var reader_text := ""
		for lbl in panel.find_children("*", "Label", true, false):
			reader_text += (lbl as Label).text
		_check("经营权" in reader_text and "保底补偿" in reader_text and "人工除草工钱" in reader_text,
				"Charter reader exposes management rights, minimum guarantee, and separate weeding wages")
		var close_btn := panel.find_child("CloseCharterReader", true, false) as Button
		_check(close_btn != null and "盖印" in close_btn.text, "Pre-stamp reader returns explicitly to stamping")
		if close_btn:
			close_btn.pressed.emit()
		await _wait_frames(2)
		_check(not scene.is_charter_reader_open() and scene.focus_mode == scene.FocusMode.CAMPHOR_SEAL and scene.seal_dock.visible,
				"Closing charter reader returns cleanly to stone-table stamping at %s" % str(vp_size))
	root.size = orig_vp
	await _wait_frames(2)
	await _capture("fund_charter_camphor_ready")

	# 6. Test early release retry (mouse & touch) and full long-press sealing (keyboard Space).
	Engine.time_scale = 4.0
	await _mouse_hold(scene.screen_point("seal"), 0.12)
	_check(scene.hold_progress == 0.0 and not scene.holding and scene.early_release_count == 1, "Mouse early release clears hold progress and allows retry")
	_check(not link.snapshot().tasks.fund_charter.done, "Mouse early release does not submit seal")

	await _touch_hold(scene.screen_point("stamp_pad"), 0.10)
	_check(scene.hold_progress == 0.0 and not scene.holding and scene.early_release_count == 2, "Touch early release clears hold progress and allows retry")
	_check(not link.snapshot().tasks.fund_charter.done, "Touch early release does not submit seal")

	var rev_before: int = link.snapshot().revision
	var tokens_before: int = link.snapshot().tokens
	await _key_hold(KEY_SPACE, 0.44)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	var after_seal: Dictionary = link.snapshot()
	_check(after_seal.tasks.fund_charter.done, "Full long-press completes bamboo delegation charter")
	_check(after_seal.tokens == tokens_before and after_seal.tokens == 0, "Signing charter keeps token balance equal (0 == 0)")
	_check(after_seal.spring == true and after_seal.vetoes == 2, "Existing spring and 2 ecological vetoes rules still apply")
	_check(after_seal.clarity == 20 and after_seal.warmth == 41, "Empathy route grants +6 extra warmth (35 -> 41) without altering clarity")
	_check(after_seal.revision == rev_before + 1, "Sealing creates exactly one saved revision")
	_check(scene.get_node("%WangJournal").visible and scene._seal_mark.visible, "Sealed charter shows vermilion seal and Wang's field journal")
	_check("王家带头签约，竹林纳入护水管理" in scene.journal_drawer.note_label.text, "Journal drawer displays exact required Wang record")
	await _capture("fund_charter_charter_and_journal")

	# Repeated seal must be no-op.
	_check(not link.submit("seal"), "Repeated TaskLink.submit('seal') rejected")
	await _key_hold(KEY_SPACE, 0.10)
	_check(link.snapshot().revision == rev_before + 1 and link.snapshot().tokens == 0 and link.snapshot().warmth == 41, "Repeated input never issues a second charter or changes balance/warmth")

	# 7. Return to panoramic village map after completion -> pin displays '✓' and warmth == 41!
	await _mouse_click(scene.screen_point("finish_return"))
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after completion")
	_check(link.map_pin(TASK_ID).badge == "✓" and link.display_snapshot().warmth == 41, "Completed task pin switches to check mark and map shows 41 warmth")
	await _capture("fund_charter_map_done")

	# 8. Cold checkpoint reload & revisit.
	store.begin_chapter_map()
	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.CAMPHOR and scene.get_node("%WangJournal").visible and scene._seal_mark.visible, "Revisit after reload immediately displays sealed charter and Wang journal")
	_check("王家带头签约，竹林纳入护水管理" in scene.journal_drawer.note_label.text, "Revisit retains Wang journal text")
	_check(not scene.seal_dock.visible and not link.submit("seal"), "Revisit offers no duplicate seal action")

	# 9. Optional reservoir_sample afterwards preserves charter, warmth and zero tokens.
	_check(store.submit_map_task("reservoir_sample", "sample") and store.submit_map_task("reservoir_sample", "file_record"), "Reservoir sample can be completed after Wang charter")
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 0 and link.snapshot().warmth == 41, "Later reservoir sample preserves Wang charter, warmth and zero token balance")

	# 10. Cautious route verification (no empathy bonus -> warmth stays 35, tokens preserved == 8).
	var cautious_state: Dictionary = link.tasks()[TASK_ID].fixtures.ready.duplicate(true)
	cautious_state["tokens"] = 8
	_write_fixture(store, cautious_state)
	scene = await _open_task(link, HUB)
	scene._click_hotspot("camphor_crowd")
	await _finish_approach(scene)
	await _wait_frames(2)
	_check(scene.screen_point("camphor_invite_wang") == Vector2(-1, -1), "Cautious route does not unlock empathetic Wang speech option")
	await _mouse_click(scene.screen_point("camphor_worker_read"))
	Engine.time_scale = 4.0
	await _mouse_hold(scene.seal_dock.hold_button.get_global_rect().get_center(), 0.44)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 8 and link.snapshot().warmth == 35, "Cautious route seals with baseline warmth 35 and preserves balance 8")

	# 11. Existing balance preservation test: funded_ready fixture (tokens == 33, empathy == 2) + Touch long-press.
	var funded_fixture: Dictionary = link.tasks()[TASK_ID].fixtures.funded_ready
	_write_fixture(store, funded_fixture)
	scene = await _open_task(link, HUB)
	scene._click_hotspot("camphor_crowd")
	await _finish_approach(scene)
	await _wait_frames(2)
	await _mouse_click(scene.screen_point("camphor_invite_wang"))
	Engine.time_scale = 4.0
	await _touch_hold(scene.screen_point("seal"), 0.44)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 33 and link.snapshot().warmth == 41, "Touch long-press seals charter with empathy warmth bonus while preserving 33 balance")
	_check("筹码 33" in scene.meter_strip.summary_text(), "HUD FieldMeterStrip reflects existing 33 tokens without overwrite")

	# 12. Verify all manifest fixtures load cleanly.
	for fixture_name in ["refused", "partial", "ready", "empathy_ready", "funded_ready", "done", "done_funded"]:
		_write_fixture(store, link.tasks()[TASK_ID].fixtures[fixture_name])
		scene = await _open_task(link, HUB)
		_check(scene != null and scene.top_actions.map_button.is_visible_in_tree(), "Fixture %s opens cleanly with visible return button" % fixture_name)

	# 13. Verify standalone F6 entry works cleanly.
	link.end()
	change_scene_to_file(link.resources(TASK_ID)[0])
	await scene_changed
	await _wait_frames(2)
	_check(current_scene != null and current_scene.entry.task == TASK_ID, "Standalone direct scene launch initializes TaskLink.entry('fund_charter')")

	unload_current_scene()
	for _f in 6:
		await physics_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: fund_charter 3D mini-world roam, 4 courtyard clues, creek bridge, camphor plaza, refusal/empathy routes, zero fund delta and fixtures")
	quit(0 if failures.is_empty() else 1)
