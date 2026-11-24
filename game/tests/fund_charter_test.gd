extends SceneTree
## Automated end-to-end verification for Task 3 (fund_charter):
## - Real player route from village_hub cover -> panoramic map 2D avatar + red '!' pin ->
##   quest detail & objectives sheet -> enter Wang's house -> refusal branch & return/memory ->
##   4 explorable 3D room clues -> empathy branching dialogue -> 3D ledger/abacus/pledge ->
##   mid-visit exit & resume -> Camphor Tree 4-character crowd inquiry -> early-release retry ->
##   full long-press seal (+6 empathy warmth, zero token delta) -> return to map -> revisit.
## - Also tests cautious route (baseline warmth 35, zero token delta), existing balances (33 & 8),
##   optional reservoir_sample, no duplicate charter, and all fixtures.
## Optional: pass --screenshots (with graphical display) to capture verification screenshots.

const HUB := "res://scenes/ui/village_hub.tscn"
const TASK_ID := "fund_charter"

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
	await _wait_frames(2)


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
	_check(scene.stage == scene.Stage.WANG and scene.wang_phase == scene.WangPhase.R1_OPEN, "Entering from map opens Wang's house dialogue")
	_check(scene.get_node("%WangKangyun").is_visible_in_tree() and scene.get_node("%FieldworkerNPC").is_visible_in_tree(), "3D Wang Kangyun and resident fieldworker appear in Wang's house")
	await _capture("fund_charter_wang_talk")

	# 2. Exercise the REFUSAL branch (pushy choices without exploring clues -> Wang rejects & saves refusal).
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
	_check("上回" in scene.get_node("%Dialogue").text, "Wang remembers prior refusal on re-entry")

	# 3. Explore all 4 3D room clues directly via 3D screen clicks!
	for clue_key in ["clue_herbicide", "clue_billhook", "clue_tuition", "clue_water_notice"]:
		var pt: Vector2 = scene.screen_point(clue_key)
		_check(root.get_visible_rect().has_point(pt), "3D clue %s is visible on screen" % clue_key)
		await _mouse_click(pt)
	_check(scene.discovered_clues.size() == 4, "All 4 3D room clues discovered via direct clicks")
	_check(scene.get_node("%CluePopup").visible, "Inspecting a clue displays its detail & insight card")
	await _capture("fund_charter_clue_discovered")

	# 4. Walk through the empathetic dialogue route unlocked by the clues!
	_check(scene.screen_point("r1_empathy") != Vector2(-1, -1), "Water/herbicide clues unlock Round 1 empathy option")
	await _mouse_click(scene.screen_point("r1_empathy"))
	_check(scene.screen_point("r2_tuition") != Vector2(-1, -1) and scene.screen_point("r2_billhook") != Vector2(-1, -1), "Tuition and billhook clues unlock Round 2 empathy options")
	await _mouse_click(scene.screen_point("r2_tuition"))
	_check(scene.screen_point("r3_empathy") != Vector2(-1, -1), "Clues unlock Round 3 village-solidarity empathy option")
	await _mouse_click(scene.screen_point("r3_empathy"))
	_check(scene.wang_phase == scene.WangPhase.DESK_CHECK and scene.empathy_score >= 2, "Empathy dialogue wins Wang over and opens desk ledger check")
	_check(scene.wang_house_rig.pose == &"nod_relieved", "Wang relaxes into relieved pose")
	_check(not scene.submit_pledge(), "Cannot pledge before checking both bamboo ledger pages")

	# Inspect both ledger pages via 3D clicks.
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

	# 5. Mid-visit exit back to panoramic map, then complete Chen's accounts (skip reservoir_sample!) and resume.
	await _mouse_click(scene.get_node("%Back").get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after pledge")
	_check(link.map_pin(TASK_ID).badge == "…", "Map pin switches to waiting badge while Chen's accounts are pending")

	_check(store.submit_map_task("chen_accounts", "compensation") and store.submit_map_task("chen_accounts", "work_note"), "Settle Chen's accounts")
	while not link.next_feedback().is_empty():
		link.acknowledge(link.next_feedback())

	# Re-enter via the map pin now that Chen is done!
	hub = current_scene
	hub.panorama.set_growth_snapshot(link.display_snapshot())
	await _wait_frames(2)
	_check(link.map_pin(TASK_ID).badge == "!", "Map pin restores red '!' once Camphor Tree sealing opens")
	await _mouse_click(hub.screen_point("task:" + TASK_ID))
	await _mouse_click(hub.get_node("TaskCard/%EnterTask").get_global_rect().get_center())
	await _wait_scene(link.resources(TASK_ID)[0])
	await _wait_frames(3)
	scene = current_scene
	_check(scene.stage == scene.Stage.CAMPHOR and scene.camphor_phase == scene.CamphorPhase.CROWD_INQUIRY, "Re-entry opens Old Camphor Tree crowd inquiry")
	_check(scene.get_node("%WangKangyunCamphor").is_visible_in_tree() and scene.get_node("%VillagerRep").is_visible_in_tree() and scene.get_node("%TrustWitness").is_visible_in_tree(), "All 3D witness characters appear under the Old Camphor Tree")
	_check(not link.snapshot().tasks.reservoir_sample.done, "Reservoir sample remains optional before sealing")
	await _capture("fund_charter_camphor_crowd")

	# Invite Wang Kangyun to address villagers (empathy route!).
	_check(scene.screen_point("camphor_invite_wang") != Vector2(-1, -1), "High empathy unlocks inviting Wang Kangyun to speak publicly")
	await _mouse_click(scene.screen_point("camphor_invite_wang"))
	_check(scene.camphor_phase == scene.CamphorPhase.SEAL_READY and scene.wang_camphor_rig.pose == &"stand_talk", "Wang speaks to villagers and opens sealing phase")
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
	_check("王家带头签约，竹林纳入护水管理" in scene.get_node("%JournalBadge").text, "Journal badge displays exact required Wang record")
	await _capture("fund_charter_charter_and_journal")

	# Repeated seal must be no-op.
	_check(not link.submit("seal"), "Repeated TaskLink.submit('seal') rejected")
	await _key_hold(KEY_SPACE, 0.10)
	_check(link.snapshot().revision == rev_before + 1 and link.snapshot().tokens == 0 and link.snapshot().warmth == 41, "Repeated input never issues a second charter or changes balance/warmth")

	# 7. Return to panoramic village map after completion -> pin displays '✓' and warmth == 41!
	await _mouse_click(scene.get_node("%FinishReturn").get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after completion")
	_check(link.map_pin(TASK_ID).badge == "✓" and link.display_snapshot().warmth == 41, "Completed task pin switches to check mark and map shows 41 warmth")
	await _capture("fund_charter_map_done")

	# 8. Cold checkpoint reload & revisit.
	store.begin_chapter_map()
	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.CAMPHOR and scene.get_node("%WangJournal").visible and scene._seal_mark.visible, "Revisit after reload immediately displays sealed charter and Wang journal")
	_check("王家带头签约，竹林纳入护水管理" in scene.get_node("%JournalBadge").text, "Revisit retains Wang journal text")
	_check(not scene.get_node("%SealHoldButton").visible and not link.submit("seal"), "Revisit offers no duplicate seal action")

	# 9. Optional reservoir_sample afterwards preserves charter, warmth and zero tokens.
	_check(store.submit_map_task("reservoir_sample", "sample") and store.submit_map_task("reservoir_sample", "file_record"), "Reservoir sample can be completed after Wang charter")
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 0 and link.snapshot().warmth == 41, "Later reservoir sample preserves Wang charter, warmth and zero token balance")

	# 10. Cautious route verification (no empathy bonus -> warmth stays 35, tokens preserved == 8).
	var cautious_state: Dictionary = link.tasks()[TASK_ID].fixtures.ready.duplicate(true)
	cautious_state["tokens"] = 8
	_write_fixture(store, cautious_state)
	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.CAMPHOR and scene.camphor_phase == scene.CamphorPhase.CROWD_INQUIRY, "Cautious ready fixture opens crowd inquiry")
	_check(scene.screen_point("camphor_invite_wang") == Vector2(-1, -1), "Cautious route does not unlock empathetic Wang speech option")
	await _mouse_click(scene.screen_point("camphor_worker_read"))
	Engine.time_scale = 4.0
	await _mouse_hold(scene.get_node("%SealHoldButton").get_global_rect().get_center(), 0.44)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 8 and link.snapshot().warmth == 35, "Cautious route seals with baseline warmth 35 and preserves balance 8")

	# 11. Existing balance preservation test: funded_ready fixture (tokens == 33, empathy == 2) + Touch long-press.
	var funded_fixture: Dictionary = link.tasks()[TASK_ID].fixtures.funded_ready
	_write_fixture(store, funded_fixture)
	scene = await _open_task(link, HUB)
	_check(link.snapshot().tokens == 33 and scene.stage == scene.Stage.CAMPHOR, "funded_ready fixture loads with 33 existing tokens")
	await _mouse_click(scene.screen_point("camphor_invite_wang"))
	Engine.time_scale = 4.0
	await _touch_hold(scene.screen_point("seal"), 0.44)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 33 and link.snapshot().warmth == 41, "Touch long-press seals charter with empathy warmth bonus while preserving 33 balance")
	_check("33 万" in scene.get_node("%FundLabel").text, "HUD balance reflects existing 33 balance without overwrite")

	# 12. Verify all manifest fixtures load cleanly.
	for fixture_name in ["refused", "partial", "ready", "empathy_ready", "funded_ready", "done", "done_funded"]:
		_write_fixture(store, link.tasks()[TASK_ID].fixtures[fixture_name])
		scene = await _open_task(link, HUB)
		_check(scene != null and scene.get_node("%Back").is_visible_in_tree(), "Fixture %s opens cleanly with visible return button" % fixture_name)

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
		print("PASS: fund_charter map avatar pin, quest card, 3D characters, 4 clues, refusal/empathy routes, sealing, zero fund delta and fixtures")
	quit(0 if failures.is_empty() else 1)
