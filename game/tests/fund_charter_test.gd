extends SceneTree
## Automated end-to-end verification for Task 3 (fund_charter):
## - Full player route from village_hub cover -> panoramic map -> Wang's house -> mid-visit exit -> resume -> Camphor tree -> seal -> return -> revisit.
## - Verifies zero fund change on seal (0 -> 0, 33 -> 33, 8 -> 8), Chen dependency via manifest requires,
##   early release retry (mouse/touch/keyboard), optional reservoir_sample, no duplicate charter, and responsive framing.
## Optional: pass --screenshots (with graphical display) to capture real in-game screenshots into game/screenshots/.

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

	# 1. Start from real game entry (village_hub cover -> open panoramic map).
	change_scene_to_file(HUB)
	await _wait_scene(HUB)
	await _wait_frames(2)
	var hub = current_scene
	_check(hub.scene_file_path == HUB and hub.page == hub.Page.COVER, "Game starts at closed book cover")
	await _mouse_click(hub.screen_point("book"))
	await _wait_for(func() -> bool: return hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree(), "panoramic village map")

	# 2. Enter Wang's house fresh.
	var scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.WANG, "Fresh entry starts in Wang's house")
	_check(not scene.get_node("%CamphorTree").visible and scene.get_node("%WangHouse").visible, "Only WangHouse 3D stage is visible")
	_check(not scene.submit_pledge(), "Cannot pledge before inspecting bamboo ledger pages")
	_check(not link.snapshot().tasks.fund_charter.pledged, "Rejected early pledge keeps record unchanged")

	# Inspect both ledger pages via real 3D clicks.
	await _mouse_click(scene.screen_point("income"))
	_check(scene.checked_income, "Clicking 3D left ledger page checks Wang bamboo income")
	await _mouse_click(scene.screen_point("terms"))
	_check(scene.checked_terms, "Clicking 3D right ledger page checks delegation & compensation terms")
	await _capture("fund_charter_wang_ledger")

	# Sign pledge via 3D pledge slip click.
	await _mouse_click(scene.screen_point("pledge"))
	_check(link.snapshot().tasks.fund_charter.pledged and not link.snapshot().tasks.fund_charter.done, "Pledge saved without completing charter")
	_check(link.snapshot().tokens == 0 and link.snapshot().clarity == 20 and link.snapshot().warmth == -1, "Pledge preserves tokens, clarity and warmth")
	_check(link.entry().available.is_empty(), "Seal is held back while Chen's accounts are unfinished")
	await _capture("fund_charter_wang_pledged")

	# 3. Leave mid-visit back to panoramic village map.
	await _mouse_click(scene.get_node("%Back").get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after mid-visit")

	# 4. Re-enter after mid-visit exit (Chen still unfinished).
	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.WANG and scene.checked_income and scene.checked_terms, "Mid-visit re-entry restores pledged ledger state")
	await _mouse_click(scene.get_node("%TabCamphor").get_global_rect().get_center())
	await _wait_frames(2)
	_check(scene.stage == scene.Stage.CAMPHOR and scene.get_node("%CamphorTree").visible and not scene.get_node("%WangHouse").visible, "Switching to CamphorTree swaps visible nodes inside one scene")
	_check(scene.get_node("%SealHoldButton").disabled, "Seal button stays disabled when Chen's accounts are pending")
	await _mouse_hold(scene.screen_point("seal"), 0.25)
	_check(not scene.holding and not link.snapshot().tasks.fund_charter.done, "Holding 3D seal while Chen is unfinished cannot seal")
	await _mouse_click(scene.get_node("%Back").get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_frames(2)

	# 5. Complete Chen's accounts (skip reservoir_sample!) and resume fund_charter.
	_check(store.submit_map_task("chen_accounts", "compensation") and store.submit_map_task("chen_accounts", "work_note"), "Settle Chen's accounts")
	while not link.next_feedback().is_empty():
		link.acknowledge(link.next_feedback())

	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.CAMPHOR and "seal" in link.entry().available, "With pledged + Chen done, re-entry opens CamphorTree ready to seal")
	_check(not link.snapshot().tasks.reservoir_sample.done, "Reservoir sample remains optional before sealing")
	await _capture("fund_charter_camphor_ready")

	# Speed up real-time clock for crisp hold testing.
	Engine.time_scale = 4.0

	# 5a. Mouse early release on 3D seal -> clears progress, does NOT submit.
	await _mouse_hold(scene.screen_point("seal"), 0.12)
	_check(scene.hold_progress == 0.0 and not scene.holding and scene.early_release_count == 1, "Mouse early release clears hold progress and allows retry")
	_check(not link.snapshot().tasks.fund_charter.done, "Mouse early release does not submit seal")

	# 5b. Touch early release on 3D stamp pad -> clears progress, does NOT submit.
	await _touch_hold(scene.screen_point("stamp_pad"), 0.10)
	_check(scene.hold_progress == 0.0 and not scene.holding and scene.early_release_count == 2, "Touch early release clears hold progress and allows retry")
	_check(not link.snapshot().tasks.fund_charter.done, "Touch early release does not submit seal")

	# 5c. Keyboard full long-press (Space) -> submits seal, preserves tokens == 0, opens spring, grants 2 vetoes.
	var rev_before: int = link.snapshot().revision
	var tokens_before: int = link.snapshot().tokens
	await _key_hold(KEY_SPACE, 0.42)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	var after_seal: Dictionary = link.snapshot()
	_check(after_seal.tasks.fund_charter.done, "Full long-press completes bamboo delegation charter")
	_check(after_seal.tokens == tokens_before and after_seal.tokens == 0, "Signing charter keeps token balance equal (0 == 0)")
	_check(after_seal.spring == true and after_seal.vetoes == 2, "Existing spring and 2 ecological vetoes rules still apply")
	_check(after_seal.clarity == 20 and after_seal.warmth == 35, "Clarity (20) and warmth (35) remain unchanged")
	_check(after_seal.revision == rev_before + 1, "Sealing creates exactly one saved revision")
	_check(scene.get_node("%WangJournal").visible and scene._seal_mark.visible, "Sealed charter shows vermilion seal and Wang's field journal")
	_check("王家带头签约，竹林纳入护水管理" in scene.get_node("%JournalBadge").text, "Journal badge displays exact required Wang record")
	await _capture("fund_charter_charter_and_journal")

	# 5d. Repeated seal attempts (UI, keyboard, direct TaskLink) must be no-op.
	_check(not link.submit("seal"), "Repeated TaskLink.submit('seal') rejected")
	await _key_hold(KEY_SPACE, 0.10)
	_check(link.snapshot().revision == rev_before + 1 and link.snapshot().tokens == 0, "Repeated input never issues a second charter or changes balance")

	# 6. Return to village map after completion.
	await _mouse_click(scene.get_node("%FinishReturn").get_global_rect().get_center())
	await _wait_scene(HUB)
	await _wait_for(func() -> bool: return current_scene.page == current_scene.Page.MAP, "return to panoramic map after completion")

	# 7. Cold checkpoint reload & revisit.
	store.begin_chapter_map()
	scene = await _open_task(link, HUB)
	_check(scene.stage == scene.Stage.CAMPHOR and scene.get_node("%WangJournal").visible and scene._seal_mark.visible, "Revisit after reload immediately displays sealed charter and Wang journal")
	_check("王家带头签约，竹林纳入护水管理" in scene.get_node("%JournalBadge").text, "Revisit retains Wang journal text")
	_check(not scene.get_node("%SealHoldButton").visible and not link.submit("seal"), "Revisit offers no duplicate seal action")

	# 8. Optional reservoir_sample can still be completed afterwards.
	_check(store.submit_map_task("reservoir_sample", "sample") and store.submit_map_task("reservoir_sample", "file_record"), "Reservoir sample can be completed after Wang charter")
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 0, "Later reservoir sample preserves Wang charter and zero token balance")

	# 9. Existing balance preservation test: funded_ready fixture (tokens == 33) + Touch long-press completion.
	var funded_fixture: Dictionary = link.tasks()[TASK_ID].fixtures.funded_ready
	_write_fixture(store, funded_fixture)
	scene = await _open_task(link, HUB)
	_check(link.snapshot().tokens == 33 and scene.stage == scene.Stage.CAMPHOR, "funded_ready fixture loads with 33 existing tokens")
	Engine.time_scale = 4.0
	await _touch_hold(scene.screen_point("seal"), 0.42)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 33, "Touch long-press seals charter while preserving existing 33 balance")
	_check("33 万" in scene.get_node("%FundLabel").text, "HUD balance reflects existing 33 balance without overwrite")
	_check(not link.submit("seal") and link.snapshot().tokens == 33, "Repeated seal with existing balance changes nothing")

	# 10. Spent/arbitrary existing balance test (tokens == 8) + Mouse button long-press completion.
	var custom_balance: Dictionary = link.tasks()[TASK_ID].fixtures.ready.duplicate(true)
	custom_balance["tokens"] = 8
	_write_fixture(store, custom_balance)
	scene = await _open_task(link, HUB)
	_check(link.snapshot().tokens == 8, "Custom existing balance 8 loaded")
	Engine.time_scale = 4.0
	await _mouse_hold(scene.get_node("%SealHoldButton").get_global_rect().get_center(), 0.42)
	Engine.time_scale = 1.0
	await _wait_frames(3)
	_check(link.snapshot().tasks.fund_charter.done and link.snapshot().tokens == 8, "Mouse button long-press seals charter while preserving existing balance 8")

	# 11. Verify all manifest fixtures load cleanly.
	for fixture_name in ["partial", "ready", "funded_ready", "done", "done_funded"]:
		_write_fixture(store, link.tasks()[TASK_ID].fixtures[fixture_name])
		scene = await _open_task(link, HUB)
		_check(scene != null and scene.get_node("%Back").is_visible_in_tree(), "Fixture %s opens cleanly with visible return button" % fixture_name)

	# 12. Verify standalone F6 entry (no TaskLink.begin beforehand) works cleanly.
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
		print("PASS: fund_charter full gameplay path, 3D interactions, early-release retry, zero fund delta, existing balance preservation and fixtures")
	quit(0 if failures.is_empty() else 1)
