extends SceneTree
## Full acceptance & 10-point regression suite for Task 04 (shanshui_ledger).
## Covers:
## - 3 missing-one-prerequisite states (missing_chen / missing_sample / missing_charter)
## - map_pin reveal_after gating
## - wrong-slot rejection + 3-evidence placement + mid-task leave & reload recovery
## - 4 ledger verifications + HoldSealDock early-release cancel, focus-out cancel, full seal
## - 0 -> 33 and 6 -> 39 additive token settlement with clarity/warmth untouched
## - double-submit / revisit idempotency, 1280x800 & 960x600 HUD bounds, reduced_motion
## - optional real-engine screenshot capture via `-- --capture`

const TASK := "shanshui_ledger"
const SCENE := "res://tasks/shanshui_ledger/shanshui_ledger.tscn"
const HUB := "res://scenes/ui/village_hub.tscn"
const Rules = preload("res://src/sim/chapter_map.gd")

var failures := PackedStringArray()
var _scratch: DirAccess
var _capture_mode := false


func _initialize() -> void:
	_capture_mode = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)


func _seed_fixture(store: Node, fixture_name: String) -> void:
	var link := root.get_node("TaskLink")
	var fixture: Dictionary = link.tasks()[TASK].fixtures[fixture_name]
	var state := Rules.restore(fixture)
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()
	while not link.next_feedback().is_empty():
		link.acknowledge(link.next_feedback())


func _enter_scene(link: Node, home := "") -> Node:
	link.begin(TASK, {"site": "hall", "home": home})
	change_scene_to_file(SCENE)
	await process_frame
	await physics_frame
	await process_frame
	return current_scene


func _capture(name: String) -> void:
	if not _capture_mode:
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/%s.png" % name
	_check(root.get_texture().get_image().save_png(path) == OK, "Save screenshot " + name)


func _run() -> void:
	_scratch = DirAccess.create_temp("upstream-shanshui-ledger")
	var dir := _scratch.get_current_dir()
	var store := root.get_node("GameStore")
	var visit := root.get_node("OldVisit")
	var prefs := root.get_node("EntryPreferences")
	var link := root.get_node("TaskLink")
	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	visit.save_path = dir.path_join("visits.json")
	prefs.save_path = dir.path_join("prefs.json")
	prefs.reduced_motion = true

	# 1. Verify all 3 "missing one prerequisite" states block settlement & name the missing doc.
	var missing_cases := [
		{"fixture": "missing_chen", "missing_id": "chen_accounts", "keyword": "老陈"},
		{"fixture": "missing_sample", "missing_id": "reservoir_sample", "keyword": "LW-N1"},
		{"fixture": "missing_charter", "missing_id": "fund_charter", "keyword": "王家"},
	]
	for mc: Dictionary in missing_cases:
		_seed_fixture(store, mc.fixture)
		_check(link.map_pin(TASK).is_empty(), "%s: map_pin must stay hidden until all 3 prereqs done" % mc.fixture)
		var st := await _enter_scene(link)
		var ent: Dictionary = link.entry()
		_check(ent.available.is_empty(), "%s: available must be empty" % mc.fixture)
		_check(not link.submit("place_evidence") and not link.submit("seal_ledger"), "%s: blocked ops reject" % mc.fixture)
		var missing: Array = st.current_missing_prereqs()
		_check(missing.size() >= 1, "%s: reports missing prereqs" % mc.fixture)
		st.open_desk()
		await process_frame
		var dlg := st.find_child("DialogueOverlay", true, false) as FieldDialogueOverlay
		var jrn := st.find_child("JournalDrawer", true, false) as FieldJournalDrawer
		_check(mc.keyword in dlg.dialogue_text(), "%s: desk dialogue names missing doc (%s)" % [mc.fixture, mc.keyword])
		_check(mc.keyword in jrn.note_label.text, "%s: journal note names missing doc (%s)" % [mc.fixture, mc.keyword])
		link.end()
		unload_current_scene()
		await process_frame

	# 2. All 3 prereqs ready (tokens = 0): map_pin revealed, HUD bounds, courtyard screenshot, evidence placement.
	_seed_fixture(store, "ready")
	var pin: Dictionary = link.map_pin(TASK)
	_check(pin.get("id") == TASK and pin.get("badge") == "!", "ready: map_pin reveals with ! badge")

	root.size = Vector2i(1280, 800)
	var stage := await _enter_scene(link)
	var top_actions := stage.find_child("TopRightActions", true, false) as FieldTopRightActions
	var journal := stage.find_child("JournalDrawer", true, false) as FieldJournalDrawer
	var dialogue := stage.find_child("DialogueOverlay", true, false) as FieldDialogueOverlay
	var meter := stage.find_child("MeterStrip", true, false) as FieldMeterStrip
	var dock := stage.find_child("HoldSealDock", true, false) as FieldHoldSealDock
	_check(top_actions != null and journal != null and dialogue != null and meter != null and dock != null,
		"Scene wires all unified kit HUD components")

	await _capture("shanshui_ledger_courtyard")

	for vp_size in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.size = vp_size
		await process_frame
		_check(root.get_visible_rect().encloses(meter.get_global_rect()), "MeterStrip fits in %s" % [vp_size])
		_check(root.get_visible_rect().encloses(top_actions.get_global_rect()), "TopRightActions fits in %s" % [vp_size])
	root.size = Vector2i(1280, 800)
	await process_frame

	top_actions.set_journal_open(true)
	await process_frame
	_check(journal.visible, "Journal opens when top-right icon toggled")
	top_actions.set_journal_open(false)
	await process_frame
	_check(not journal.visible, "Journal closes cleanly")

	stage.open_desk()
	await process_frame
	# Wrong-slot placement rejected safely.
	_check(not stage.try_place_doc("wang", "creek"), "Wrong slot placement is rejected")
	_check(not bool(link.snapshot().tasks[TASK].evidence_placed), "Wrong drop does not settle")
	# Correct 3 placements settle place_evidence.
	_check(stage.try_place_doc("wang", "bamboo"), "Place Wang charter on bamboo slot")
	_check(stage.try_place_doc("sample", "creek"), "Place LW-N1 sample on creek slot")
	_check(stage.try_place_doc("chen", "wages"), "Place Chen accounts on wages slot")
	await process_frame
	await _capture("shanshui_ledger_desk_evidence")

	var snap_mid: Dictionary = link.snapshot()
	_check(snap_mid.tasks[TASK].evidence_placed and snap_mid.tasks[TASK].items_checked == 3 and not snap_mid.tasks[TASK].done,
		"place_evidence persists evidence_placed=true and items_checked=3")
	_check(snap_mid.tokens == 0 and snap_mid.clarity == 20 and snap_mid.warmth == 41,
		"place_evidence leaves tokens/clarity/warmth unchanged")

	# 3. Interrupt before sealing, reload scene, verify recovery + 4 checks + HoldSealDock cancel/focus-out/complete.
	link.end()
	unload_current_scene()
	await process_frame

	stage = await _enter_scene(link)
	_check(link.entry().available == ["seal_ledger"], "Reload after place_evidence resumes at seal_ledger")
	stage.open_desk()
	await process_frame
	dock = stage.find_child("HoldSealDock", true, false) as FieldHoldSealDock
	_check(not dock.visible, "HoldSealDock stays hidden until 4 ledger items checked")
	for cid in ["donor", "account", "amount", "purpose"]:
		stage.check_ledger_item(cid)
	await process_frame
	_check(dock.visible, "HoldSealDock appears after all 4 ledger items verified")

	# Early release & focus loss must not settle.
	dock.hold_duration = 0.20
	_check(dock.start_hold(&"button"), "Start seal hold")
	dock._process(0.06)
	dock.end_hold(&"button")
	_check(link.snapshot().tokens == 0 and not link.snapshot().tasks[TASK].done, "Early release cancels seal without settling")
	_check(dock.start_hold(&"keyboard"), "Start keyboard seal hold")
	dock._process(0.06)
	dock.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not dock.holding and link.snapshot().tokens == 0, "Focus out safely cancels hold")

	# Full hold settles +33 tokens!
	_check(dock.start_hold(&"button"), "Restart seal hold to completion")
	dock._process(0.12)
	dock._process(0.12)
	await process_frame
	await _capture("shanshui_ledger_sealed")

	var snap_done: Dictionary = link.snapshot()
	_check(snap_done.tasks[TASK].done and snap_done.tokens == 33, "0 -> 33 tokens settled cleanly")
	_check(snap_done.clarity == 20 and snap_done.warmth == 41, "clarity and warmth stay strictly unchanged after seal_ledger")
	_check(not link.submit("seal_ledger") and link.snapshot().tokens == 33, "Repeat submit / double-click produces zero duplicate settlement")

	# 4. Existing non-zero balance (6 -> 39) additive check.
	link.end()
	unload_current_scene()
	await process_frame
	_seed_fixture(store, "ready_funded")
	link.begin(TASK, {"home": ""})
	_check(link.snapshot().tokens == 6, "ready_funded starts at 6 tokens")
	_check(link.submit("place_evidence") and link.submit("seal_ledger"), "Funded run settles both steps")
	var snap_funded: Dictionary = link.snapshot()
	_check(snap_funded.tokens == 39 and snap_funded.clarity == 20 and snap_funded.warmth == 41,
		"Additive settlement turns 6 tokens into 39 without touching clarity/warmth")
	link.end()

	# 5. Revisit done fixture + clean exit to village_hub + verify shanshui_funded echo & updated 330k ledger copy.
	_seed_fixture(store, "done")
	stage = await _enter_scene(link, HUB)
	_check(link.entry().available.is_empty() and link.entry().record.done, "Revisit done fixture restores finished ledger")
	top_actions = stage.find_child("TopRightActions", true, false) as FieldTopRightActions
	top_actions.map_button.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path == HUB, "Top-right map icon returns cleanly to village_hub")
	if current_scene != null and current_scene.scene_file_path == HUB:
		var reacted: bool = current_scene._react({"group": "cue", "key": "shanshui_funded", "id": TASK, "after": {"tokens": 33}})
		_check(reacted, "village_hub._react handles shanshui_funded cue echo")
		var echo_node := current_scene.get_node("Panorama").find_child("FieldEcho", true, false)
		_check(echo_node != null and echo_node.visible, "village_hub shows hall_fund FieldEcho on shanshui_funded")
		var rec_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_records.json"))
		_check("叁拾叁万" in String(rec_json.fund.detailPending) and "33" in String(rec_json.fund.detailPending),
			"field_records.json reflects 330k Shanshui Fund ledger copy")

	unload_current_scene()
	for _i in 6:
		await physics_frame
	for f in failures:
		push_error(f)
	if failures.is_empty():
		print("PASS: shanshui_ledger 3x missing-prereq, reveal_after, 3-doc placement, reload resume, 4-item audit, hold-seal, 0->33 & 6->39 additive settlement, idempotent revisit, and hub round-trip")
	quit(0 if failures.is_empty() else 1)
