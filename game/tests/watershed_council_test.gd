extends SceneTree

const TASK := "watershed_council"
const HUB := "res://scenes/ui/village_hub.tscn"
const Council := preload("res://tasks/watershed_council/rules.gd")

var failures := PackedStringArray()
var scratch: DirAccess
var link: Node
var store: Node
var hall: Node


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


func _open() -> void:
	_check(link.begin(TASK, {"site": "hall", "home": HUB}), "Begin council from the village")
	change_scene_to_file(link.resources(TASK)[0])
	await scene_changed
	await process_frame
	hall = current_scene


func _close() -> void:
	link.end()
	unload_current_scene()
	await process_frame
	hall = null


func _choose(text: String) -> void:
	for option: Dictionary in hall._choices:
		if text in String(option.label):
			_check(hall.get_node("%Dialogue").trigger_choice(option.id), "Choose " + text)
			return
	_check(false, "Council does not offer " + text)


func _campaign(state: Dictionary) -> Dictionary:
	var result := state.duplicate(true)
	result.erase("revision")
	result.tasks.erase(TASK)
	return result


func _run() -> void:
	link = root.get_node("TaskLink")
	store = root.get_node("GameStore")
	scratch = DirAccess.create_temp("upstream-council")
	var folder := scratch.get_current_dir()
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	var prefs := root.get_node("EntryPreferences")
	prefs.save_path = folder.path_join("preferences.json")
	prefs.reduced_motion = true

	_seed({})
	await _open()
	_check(hall.get_node("%Camera3D").current and hall.get_node("%MeterStrip").visible, "Fresh hall has camera and readings")
	_check(not hall.get_node("%Dialogue").is_typing(), "Reduced-motion dialogue is immediate")
	_check(hall._npc_shen_anim != null and hall._npc_shen_anim.speed_scale == 0, "Reduced-motion elder is still")
	_choose("加密")
	_check(not link.submit("seed_grant") and link.entry().record.motion_algae == "monitor_pilot", "Algae deliberation survives while funding is locked")
	_check("善水第一笔公账" in hall._narrative and link.map_pin(TASK).is_empty(), "Missing public ledger is explained")
	var actions: FieldTopRightActions = hall.get_node("%TopRightActions")
	actions.journal_button.button_pressed = true
	_check(hall.get_node("%JournalDrawer").visible and "公账" in hall.get_node("%JournalDrawer").note_label.text, "Journal opens with missing prerequisite")
	actions.journal_button.button_pressed = false
	_check(not hall.get_node("%JournalDrawer").visible, "Journal closes")
	await _close()

	for step: Array in [["chen_accounts", "compensation"], ["chen_accounts", "work_note"], ["reservoir_sample", "sample"], ["reservoir_sample", "file_record"], ["fund_charter", "pledge"], ["fund_charter", "seal"], ["shanshui_ledger", "place_evidence"]]:
		_check(store.submit_map_task(step[0], step[1]), "Mainline settles %s / %s" % step)
	_check(link.snapshot().tokens == 0 and not store.submit_map_task(TASK, "seed_grant"), "A signed charter and placed evidence still cannot fund the sandbox")
	_check(store.submit_map_task("shanshui_ledger", "seal_ledger") and link.snapshot().tokens == 33, "Sealing the public ledger funds 33 once")
	var state: Dictionary = link.snapshot()
	var campaign := _campaign(state)
	store.begin_chapter_map()
	await _open()
	var pin: Dictionary = link.map_pin(TASK, state)
	_check(not pin.is_empty() and link.task_at_station("auditorium") == TASK, "Funded council gets its village pin and walking-map station")
	_check(pin.get("point") == [1590.0, 1060.0], "Council uses its dedicated registered pin position")
	for other: Dictionary in link.map_pins(state):
		if other.id != TASK:
			_check(other.point != pin.get("point"), "Council and %s have distinct pin anchors" % other.id)
	_choose("对录公账")
	var projected := Council.projection(link.entry().record)
	_check(link.snapshot().tokens == 33 and projected.tokens == 33 and not link.submit("seed_grant"), "Public 33 stays 33 when copied to the sandbox and retried")
	var visible_tokens: int = hall._token_nodes.filter(func(token: Node3D) -> bool: return token.visible).size()
	_check(visible_tokens == 33, "33 visible porcelain tokens on the tray")
	hall.get_node("%NavSeal").pressed.emit()
	_check(hall.get_node("%Dialogue").visible and hall.get_node("%MeterStrip").visible, "Brass seal close-up has its controls")
	hall.select_agenda("camping")
	_choose("否决")
	hall.select_agenda("firefly")
	_choose("九点熄灯")
	hall.select_agenda("sandbox")
	for building: String in ["bamboo", "school", "workshop", "teahouse"]:
		_choose(hall.sandbox_nodes[building].blade)
		_check(hall._mini_builds[building].visible, "Construction lights " + building)
	projected = Council.projection(link.entry().record)
	_check(projected.tokens == 27 and projected.vetoes == 1 and projected.nextRebate == 12, "Votes and four buildings change simulated cash, veto and rebate")
	_check(_campaign(link.snapshot()) == campaign, "The actual treasury, world nodes, prior tasks and ecology remain intact")

	for size in [Vector2i(960, 600), Vector2i(1280, 800)]:
		root.size = size
		await process_frame
		var available := root.get_visible_rect()
		for control: Control in [hall.get_node("%TopRightActions"), hall.get_node("%MeterStrip")]:
			_check(available.encloses(control.get_global_rect()), "Hall controls fit at %s" % size)
	hall.set_camera_tab("sandbox")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://screenshots/watershed_council_sandbox.png") == OK, "Save council screenshot")
	hall.get_node("%NavVista").pressed.emit()
	_check(hall.get_node("%ContemplateOverlay").visible and not hall.get_node("%Dialogue").visible, "Clean cinematic view opens")
	_check(hall.get_node("%TopRightActions").handle_escape(), "Esc returns to council deliberation")
	hall.select_agenda("conclude")
	_choose("钤盖")
	_check(link.entry().record.ending == "mirror_harmony" and not link.submit("conclude_council"), "Ten-year ending settles once")
	await _close()

	var fixtures: Dictionary = link.tasks()[TASK].fixtures
	for id: String in fixtures:
		_seed(fixtures[id])
		await _open()
		var legacy: Dictionary = fixtures[id].tasks[TASK]
		_check(link.entry().record.seed_grant and bool(link.entry().record.done) == bool(legacy.get("done", false)), "Restore old vote flags: " + id)
		_check(not link.submit("seed_grant") and link.snapshot().tokens == 33, "A saved grant cannot be added twice: " + id)
		await _close()
	# A v8 save could have accepted a six-token vote before any public-ledger scene.
	var early: Dictionary = fixtures.partial.duplicate(true)
	early.tasks.erase("shanshui_ledger")
	early.tokens = 6
	_seed(early)
	await _open()
	_check(link.entry().record.seed_grant and link.entry().available.is_empty() and link.snapshot().tokens == 6, "Preserve the original save and block further votes until its ledger is opened")
	_check("善水第一笔公账" in hall._narrative, "An old early grant gets the same ledger guidance")
	hall.get_node("%TopRightActions").map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and link.active().is_empty(), "Map icon returns to village")
	unload_current_scene()
	# Give the village audio thread time to release its streaming voices.
	for tick in 8:
		await physics_frame
	if failures.is_empty():
		print("PASS: watershed_council voting, prerequisite, 33-token physical tray, ten-year projection, save compatibility and return")
	quit(0 if failures.is_empty() else 1)
