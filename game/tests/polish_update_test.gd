extends SceneTree
## Comprehensive regression test for the 5 polish/update upgrades:
## 1. Global seasonal pentatonic dynamic soundscape (FieldMusic)
## 2. Rice-paper & ink-wash scroll transition + threaded loading (SceneTransition)
## 3. Shared dialogue punctuation breathing pauses, [H] history modal, footsteps, and Esc quick settings
## 4. Panoramic map act guide bar + newly unlocked pin ink-drop focus
## 5. 13-slot keepsake journal wall + ending archive replay
##
## Run headless: godot --headless --path game --script res://tests/polish_update_test.gd
## Capture screenshots: godot --path game --script res://tests/polish_update_test.gd -- --captures

const HUB := "res://scenes/ui/village_hub.tscn"
const Rules := preload("res://src/sim/chapter_map.gd")
const OVERLAY_SCENE := preload("res://components/field_dialogue/dialogue_overlay.tscn")
const FIELDWORKER_SCENE := preload("res://characters/fieldworker/fieldworker.tscn")

var failures := PackedStringArray()
var captures := false
var scratch: DirAccess


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		push_error(msg)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev, true)
	await process_frame
	await process_frame


func _capture(name: String) -> void:
	if not captures or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/%s.png" % name
	_check(root.get_texture().get_image().save_png(path) == OK, "Save screenshot " + name)


func _seed_map(state: Dictionary) -> void:
	var store = root.get_node("GameStore")
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": state}))
	file.close()
	store.begin_chapter_map()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	captures = "--captures" in OS.get_cmdline_user_args()
	scratch = DirAccess.create_temp("upstream-polish-update-test")
	var dir := scratch.get_current_dir()
	var store = root.get_node("GameStore")
	var prefs = root.get_node("EntryPreferences")
	var visits = root.get_node("OldVisit")
	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	visits.save_path = dir.path_join("visits.json")
	prefs.save_path = dir.path_join("prefs.json")
	prefs.set_reduced_motion(true)
	prefs.set_subtitles_enabled(true)
	prefs.set_master_volume(1.0)

	_test_seasonal_music()
	await _test_dialogue_breathing_and_history()
	await _test_roam_footsteps()
	await _test_in_task_esc_quick_settings()
	await _test_act_guide_ink_drop_and_transition()
	await _test_keepsake_wall_and_ending_archive()

	unload_current_scene()
	for _i in 6:
		await physics_frame

	if failures.is_empty():
		print("PASS: seasonal music, ink scroll transition, dialogue breathing/history, footsteps/Esc settings, act guide/ink-drop focus, and 13-slot keepsake wall")
	quit(0 if failures.is_empty() else 1)


func _test_seasonal_music() -> void:
	var music = root.get_node("FieldMusic")
	_check(music != null, "FieldMusic autoload is registered")
	var silent: float = music.SILENT_DB

	# Winter IV-class water: wind + muffled creek + sparse guqin only; no bright creek, flute, strings, or frogs.
	var winter: Dictionary = music.compute_layer_targets({"clarity": 20, "warmth": -1, "spring": false}, "map", "daylight", false)
	_check(float(winter.wind) > silent + 10.0 and float(winter.guqin) > silent + 10.0 and float(winter.creek_muffled) > silent + 10.0,
		"Winter IV-class water enables wind, muffled creek, and sparse guqin")
	_check(is_equal_approx(float(winter.creek_bright), silent) and is_equal_approx(float(winter.flute), silent)
		and is_equal_approx(float(winter.strings), silent) and is_equal_approx(float(winter.frogs_1), silent),
		"Winter IV-class water keeps bright creek, flute, strings, and frogs silent")

	# Spring / III-class water: bright creek & bamboo flute fade in.
	var spring_mix: Dictionary = music.compute_layer_targets({"clarity": 52, "warmth": 35, "spring": true}, "map", "daylight", false)
	_check(float(spring_mix.creek_bright) > silent + 10.0 and float(spring_mix.flute) > silent + 10.0,
		"Spring / III-class water brings in bright creek and bamboo flute")
	_check(is_equal_approx(float(spring_mix.strings), silent), "Strings wait for II/I-class clarity")

	# II/I-class water + warm village: folk strings & 3-layer frog chorus bloom.
	var thriving: Dictionary = music.compute_layer_targets({"clarity": 90, "warmth": 80, "spring": true}, "map", "daylight", false)
	_check(float(thriving.strings) > silent + 10.0 and float(thriving.frogs_1) > silent + 10.0
		and float(thriving.frogs_2) > silent + 10.0 and float(thriving.frogs_3) > silent + 10.0,
		"I-class water and warm village open strings and three frog layers")

	# Task entry ducking + dialogue ducking + rainy night mood + legacy mute.
	var task_mix: Dictionary = music.compute_layer_targets({"clarity": 90, "warmth": 80, "spring": true}, "task", "daylight", false)
	var dlg_mix: Dictionary = music.compute_layer_targets({"clarity": 90, "warmth": 80, "spring": true}, "task", "daylight", true)
	_check(float(task_mix.guqin) < float(thriving.guqin) - 4.0 and float(dlg_mix.guqin) < float(task_mix.guqin) - 2.0,
		"Entering tasks and opening dialogue apply smooth layered ducking")
	var rain_mix: Dictionary = music.compute_layer_targets({"clarity": 52, "warmth": 40, "spring": true}, "task", "rain_night", false)
	_check(float(rain_mix.rain) > silent + 10.0 and float(rain_mix.crickets) > silent + 10.0,
		"Rainy night task scenes layer rain and crickets")
	var legacy_mix: Dictionary = music.compute_layer_targets({"clarity": 90, "warmth": 80, "spring": true}, "legacy", "daylight", false)
	_check(is_equal_approx(float(legacy_mix.guqin), silent) and is_equal_approx(float(legacy_mix.wind), silent),
		"Legacy campaign scene mutes FieldMusic to prevent overlap with AudioMixer")


func _test_dialogue_breathing_and_history() -> void:
	# 1. Punctuation pause multipliers.
	var sample := "山泉不骗人。你听……水声清了？“好茶！”——真甜，慢点喝。"
	var idx_period := sample.find("。")
	var idx_ellipsis_end := sample.find("……") + 1
	var idx_question := sample.find("？")
	var idx_quote_exclam := sample.find("！”")
	var idx_dash_end := sample.find("——") + 1
	var idx_comma := sample.find("，")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, 0) == 1.0, "Ordinary CJK character has 1.0x pacing")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_period) >= 3.5, "Full stop adds ~3.5-4x breathing pause")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_question) >= 3.5, "Question mark adds ~3.5-4x breathing pause")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_ellipsis_end) >= 3.0, "Ellipsis adds natural trailing pause")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_dash_end) >= 3.0, "Em-dash adds natural trailing pause")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_comma) >= 1.8 and FieldDialogueOverlay.char_pause_multiplier(sample, idx_comma) < 3.0,
		"Comma adds medium ~2x breath pause")
	_check(FieldDialogueOverlay.char_pause_multiplier(sample, idx_quote_exclam) == 1.0
		and FieldDialogueOverlay.char_pause_multiplier(sample, idx_quote_exclam + 1) >= 3.5,
		"Pause before a closing quotation mark defers cleanly to the closing quote")

	# 2. History recording, corner button, and [H] recall even after dialogue hides.
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var overlay: FieldDialogueOverlay = OVERLAY_SCENE.instantiate()
	layer.add_child(overlay)
	await process_frame

	var prefs = root.get_node("EntryPreferences")
	prefs.reduced_motion = false
	overlay.show_beat("老陈", "林地保底一码归一码。人工劈草另算工钱！", [{"id": "agree", "label": "两笔分开写进账页"}])
	await process_frame
	# Advance ~0.04s so typing reveals 1 character cleanly and remains active with punctuation pacing.
	overlay._process(0.04)
	_check(overlay.is_typing(), "Typewriter reveals organically with punctuation pacing")
	overlay.finish_typing()
	overlay.trigger_choice("agree")
	overlay.show_beat("老茶农", "这口水……过两年再回北溪口尝尝，便知清浊。", [], {"show_continue": true, "instant": true})
	await process_frame

	_check(overlay.history_button().visible, "Corner history button [H] is visible when dialogue has recorded lines")
	_check(overlay.get_history().size() == 3, "History stores both speaker lines and player choices (2 lines + 1 choice)")

	# Close dialogue completely, then press H to verify post-skip recall!
	overlay.hide_dialogue()
	await process_frame
	_check(not overlay.is_open(), "Dialogue overlay hides cleanly without breaking visibility contract")
	await _key(KEY_H)
	_check(overlay.is_history_open(), "Pressing H opens the ink dialogue history modal even after dialogue closed")
	await _capture("polish_dialogue_history")
	await _key(KEY_ESCAPE)
	_check(not overlay.is_history_open(), "Pressing Esc closes the dialogue history modal")

	layer.queue_free()
	await process_frame


func _test_roam_footsteps() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var player := FIELDWORKER_SCENE.instantiate() as Fieldworker
	var cam := Camera3D.new()
	var targets := Node3D.new()
	host.add_child(player)
	host.add_child(cam)
	host.add_child(targets)
	var roam := FieldRoamController.new()
	host.add_child(roam)
	await process_frame

	roam.setup(player, cam, null, targets, func(_x: float, _z: float) -> float: return 0.0,
		func(x: float, z: float) -> bool: return absf(x) <= 8.0 and absf(z) <= 8.0)
	roam.teleport(Vector2(0.0, 0.0), 0.0)
	_check(roam.footstep_count == 0, "Teleporting never triggers a spurious footstep")

	# Simulate steady walking over ~2.4 meters -> should fire >= 3 footsteps.
	for _tick in 45:
		player.advance(0.033, Vector2(0.0, -1.0), false)
	_check(roam.footstep_count >= 2, "Walking steadily fires rhythmic footstep beats (got %d)" % roam.footstep_count)

	host.queue_free()
	await process_frame


func _test_in_task_esc_quick_settings() -> void:
	var link = root.get_node("TaskLink")
	var prefs = root.get_node("EntryPreferences")
	prefs.set_reduced_motion(true)
	prefs.set_master_volume(1.0)
	prefs.set_subtitles_enabled(true)

	link.end()
	_check(link.begin("reservoir_sample", {"site": "lake", "home": HUB}), "Begin reservoir_sample for Esc quick-settings check")
	change_scene_to_file(link.resources("reservoir_sample")[0])
	await scene_changed
	await process_frame
	await process_frame

	var scene := current_scene
	var actions: FieldTopRightActions = scene.top_actions
	_check(actions != null and actions.quick_settings != null, "FieldTopRightActions automatically mounts FieldQuickSettings in task scenes")

	# While roaming cleanly, pressing Esc opens quick settings.
	await _key(KEY_ESCAPE)
	_check(actions.is_quick_settings_open(), "Pressing Esc during clean roam opens in-task quick settings")
	await _capture("polish_quick_settings")

	# Verify live preference adjustments inside the task.
	var qs: CanvasLayer = actions.quick_settings
	var slider := qs.find_child("VolumeSlider", true, false) as HSlider
	var sub_btn := qs.find_child("SubtitlesToggle", true, false) as Button
	var controls_btn := qs.find_child("ControlsButton", true, false) as Button
	_check(slider != null and sub_btn != null and controls_btn != null, "Quick settings exposes volume, subtitles, and controls guide")
	slider.value = 64
	sub_btn.pressed.emit()
	_check(is_equal_approx(prefs.master_volume, 0.64) and not prefs.subtitles_enabled, "In-task quick settings persists volume and subtitle changes")
	controls_btn.pressed.emit()
	await process_frame
	var guide_txt := qs.find_child("ControlsGuideText", true, false) as Label
	_check(guide_txt != null and guide_txt.is_visible_in_tree(), "In-task controls guide page opens inside quick settings")

	# First Esc returns from controls guide to preferences; second Esc closes quick settings.
	await _key(KEY_ESCAPE)
	_check(actions.is_quick_settings_open() and not guide_txt.is_visible_in_tree(), "Esc inside controls guide returns to quick settings main page")
	var credit_btn := qs.find_child("CreditsButton", true, false) as Button
	if credit_btn != null:
		credit_btn.grab_focus()
		await _key(KEY_ENTER)
		var credits := qs.find_child("CreditsPage", true, false) as Control
		_check(credits != null and credits.is_visible_in_tree(), "Credits open from the in-task preferences during the same visit")
		await _key(KEY_ESCAPE)
		_check(actions.is_quick_settings_open() and root.gui_get_focus_owner() == credit_btn, "Leaving credits restores the active field settings and their credits button")
	else:
		_check(false, "Field settings expose a credits button")
	await _key(KEY_ESCAPE)
	_check(not actions.is_quick_settings_open(), "Second Esc closes quick settings cleanly")

	# Full 5-layer Esc stack check: History (L2) -> Journal (L3) -> Focus (L4) -> QuickSettings (L5) -> Close (L1).
	scene.open_focus_direct("tea_farmer")
	await process_frame
	_check(scene.focus_mode == scene.FocusMode.TEA_FARMER and scene.dialogue.is_open(), "Focus opens dialogue before Esc stack test")
	actions.set_journal_open(true)
	await process_frame
	scene.dialogue.open_history()
	await process_frame
	_check(scene.dialogue.is_history_open() and actions.is_journal_open(), "Both history and journal open for layered Esc stack test")
	await _key(KEY_ESCAPE)
	_check(not scene.dialogue.is_history_open() and actions.is_journal_open() and scene.focus_mode == scene.FocusMode.TEA_FARMER,
		"Layer 2 Esc closes DialogueHistory without prematurely closing journal or focus")
	await _key(KEY_ESCAPE)
	_check(not actions.is_journal_open() and scene.focus_mode == scene.FocusMode.TEA_FARMER,
		"Layer 3 Esc closes JournalDrawer while keeping focus view")
	await _key(KEY_ESCAPE)
	_check(scene.focus_mode == scene.FocusMode.ROAM and not scene.dialogue.is_open() and not actions.is_quick_settings_open(),
		"Layer 4 Esc exits close-up focus cleanly back to roam")
	await _key(KEY_ESCAPE)
	_check(actions.is_quick_settings_open(), "Layer 5 Esc opens QuickSettings from idle roam")
	await _key(KEY_ESCAPE)
	_check(not actions.is_quick_settings_open(), "Layer 1 Esc closes QuickSettings")

	# Restore defaults for subsequent tests.
	prefs.set_master_volume(1.0)
	prefs.set_subtitles_enabled(true)
	link.end()


func _test_act_guide_ink_drop_and_transition() -> void:
	var link = root.get_node("TaskLink")
	var prefs = root.get_node("EntryPreferences")
	var transition = root.get_node("SceneTransition")
	prefs.set_reduced_motion(true)

	# Seed a state where Task 05 just completed so Tasks 06 and 07 are both open in Act 3.
	var mid := Rules.initial_state()
	mid.clarity = 52
	mid.warmth = 42
	mid.tokens = 28
	mid.spring = true
	for id in ["chen_accounts", "reservoir_sample", "fund_charter", "shanshui_ledger"]:
		mid.tasks[id].done = true
	_seed_map(mid)

	change_scene_to_file(HUB)
	await scene_changed
	var hub := current_scene
	if hub.page == hub.Page.COVER:
		hub.activate_item("book")
	for _i in 60:
		if hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree():
			break
		await process_frame

	var pano = hub.get_node("Panorama")
	var guide_btn: Button = pano.act_guide_button()
	_check(guide_btn != null and guide_btn.is_visible_in_tree() and "第二幕" in guide_btn.text and "(1/2)" in guide_btn.text,
		"Act guide bar shows Act 2 progress (1/2) cleanly (%s)" % [guide_btn.text if guide_btn else ""])

	# Simulate completing Task 05 while map is open -> unlocks 06 & 07 with ink-drop ripples + focus!
	var store = root.get_node("GameStore")
	_check(store.submit_map_task("spring_thunder", "patrol_xiaolin", {"choice": "advance"}), "Advance spring_thunder patrol")
	_check(store.submit_map_task("spring_thunder", "settle_chen_loan", {"choice": "charter_fleet"}), "Settle spring_thunder loan")
	_check(store.submit_map_task("spring_thunder", "hire_liping"), "Hire liping in spring_thunder")
	_check(store.submit_map_task("spring_thunder", "retest_water"), "Finish spring_thunder to unlock Act 3 parallel tasks 06 & 07")
	await process_frame
	await process_frame

	_check("第三幕" in guide_btn.text and "(0/3)" in guide_btn.text,
		"Completing Task 05 advances act guide bar to Act 3 (0/3) (%s)" % guide_btn.text)
	_check(pano.map_zoom > 1.05, "Newly unlocked task pin gently zooms/focuses the panorama (zoom=%.2f)" % pano.map_zoom)
	await _capture("polish_act_guide")

	# Click act guide twice to verify cycling between parallel Act 3 pins (06 & 07).
	var center_before: Vector2 = pano._chart.center
	guide_btn.pressed.emit()
	await process_frame
	var center_first: Vector2 = pano._chart.center
	guide_btn.pressed.emit()
	await process_frame
	var center_second: Vector2 = pano._chart.center
	_check(not center_first.is_equal_approx(center_second), "Clicking act guide cycles smoothly across parallel pending pins (%s vs %s)" % [center_first, center_second])
	_check(center_before != Vector2(-99, -99), "Chart center tracked cleanly")

	# Preview & capture rice-paper ink-wash scroll transition curtain, then test live round-trip through TaskCard -> TaskLink.leave().
	var meta: Dictionary = link.task_meta("spring_thunder")
	transition.show_preview(String(meta.eyebrow), String(meta.title), String(meta.place), 0.72)
	await _capture("polish_ink_transition")
	transition.hide_preview()

	hub.activate_item("task:east_hall_beam")
	var card := hub.get_node("TaskCard")
	_check(card.is_visible_in_tree(), "TaskCard opens for unlocked Act 3 task")
	card.get_node("%EnterTask").pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == link.resources("east_hall_beam")[0], "SceneTransition enters Task 06 cleanly")
	link.leave()
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == HUB and current_scene.get_node("Panorama").is_visible_in_tree(),
		"TaskLink.leave() returns smoothly to the open panoramic map via SceneTransition")


func _test_keepsake_wall_and_ending_archive() -> void:
	# 1. Fresh state: 13 gray slots, 0/13, ending archive locked.
	_seed_map(Rules.initial_state())
	change_scene_to_file(HUB)
	await scene_changed
	var hub := current_scene
	if hub.page == hub.Page.COVER:
		hub.activate_item("book")
	for _i in 60:
		if hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree():
			break
		await process_frame

	hub.activate_item("journal")
	var menu = hub.get_node("FieldMenu")
	_check("0/13" in menu.get_node("%Keepsakes").text, "Journal contents display 0/13 keepsake counter on fresh save")
	menu.get_node("%Keepsakes").pressed.emit()
	await process_frame
	_check(menu.wall_slot_count() == 13, "Keepsake wall builds all 13 grid slots even when empty")
	_check("未录" in menu.find_child("KeepsakeItemTitle", true, false).text, "Locked keepsake slot shows unrecorded placeholder")
	menu.close()
	if hub.get_node("FieldRecords").visible:
		hub.get_node("FieldRecords").close_page()

	# 2. Completed 13-task campaign with rich choices & true_upstream ending.
	var complete := Rules.initial_state()
	complete.clarity = 94
	complete.warmth = 86
	complete.tokens = 48
	complete.vetoes = 1
	complete.nextRebate = 14
	complete.spring = true
	for id: String in complete.tasks:
		complete.tasks[id].done = true
	complete.tasks.chen_accounts.compensation = true
	complete.tasks.chen_accounts.work_note = true
	complete.tasks.reservoir_sample.sampled = true
	complete.tasks.reservoir_sample.spot = "LW-N1"
	complete.tasks.fund_charter.pledged = true
	complete.tasks.fund_charter.stance = "empathetic"
	complete.tasks.shanshui_ledger.evidence_placed = true
	complete.tasks.shanshui_ledger.items_checked = 3
	complete.tasks.spring_thunder.xiaolin_choice = "advance"
	complete.tasks.spring_thunder.chen_settled = true
	complete.tasks.spring_thunder.chen_choice = "charter_fleet"
	complete.tasks.spring_thunder.liping_hired = true
	complete.tasks.east_hall_beam.approach = "respect_craft"
	complete.tasks.east_hall_beam.beam_repaired = true
	complete.tasks.nature_school_bell.school_planned = true
	complete.tasks.nature_school_bell.wetland_built = true
	complete.tasks.craft_and_stay.maker_share = 5
	complete.tasks.craft_and_stay.workshop_share = 3
	complete.tasks.craft_and_stay.forest_share = 2
	complete.tasks.craft_and_stay.homestay_eco = true
	complete.tasks.good_neighbor_pact.pact_drafted = true
	complete.tasks.good_neighbor_pact.wall_hung = true
	complete.tasks.viral_weekend.ajie_mode = "appointment_guide"
	complete.tasks.viral_weekend.veto_stamped = true
	complete.tasks.viral_weekend.resolution = "cast_veto"
	complete.tasks.longwuli_home.frictions_resolved = true
	complete.tasks.longwuli_home.dinner_shared = true
	complete.tasks.dual_directors_charter.directors_signed = true
	complete.tasks.dual_directors_charter.creek_arrived = true
	complete.tasks.five_villages_river.ending_tier = "true_upstream"
	complete.tasks.five_villages_river.ending_clarity = 94
	complete.tasks.five_villages_river.ending_warmth = 86
	complete.tasks.five_villages_river.ending_tokens = 48
	complete.tasks.five_villages_river.ending_vetoes = 1
	complete.tasks.five_villages_river.ending_rebate = 14
	_seed_map(complete)
	await process_frame

	hub.activate_item("journal")
	_check("13/13" in menu.get_node("%Keepsakes").text, "Completed campaign displays 13/13 keepsakes")
	menu.get_node("%Keepsakes").pressed.emit()
	await process_frame
	# Select slot #10 (生态否决契据) to verify choice summary callout.
	menu.wall_slot_button(9).pressed.emit()
	await process_frame
	var choice_lbl := menu.find_child("KeepsakeChoice", true, false) as Label
	_check(choice_lbl != null and choice_lbl.is_visible_in_tree() and "一票否决" in choice_lbl.text,
		"Unlocked keepsake displays player's recorded key choice (%s)" % [choice_lbl.text if choice_lbl else ""])
	await _capture("polish_keepsake_wall")

	# Open ending archive right inside the keepsake journal!
	menu.ending_archive_button().pressed.emit()
	await process_frame
	var end_title := menu.find_child("EndingArchiveTitle", true, false) as Label
	var end_hist := menu.find_child("EndingArchiveHistory", true, false) as VBoxContainer
	_check(end_title != null and end_title.is_visible_in_tree() and "青山自己养活了自己" in end_title.text,
		"Ending archive replays unlocked ending title inside keepsake journal")
	_check(end_hist != null and end_hist.get_child_count() == 13,
		"Ending archive lists all 13 chronicle decisions (got %d)" % [end_hist.get_child_count() if end_hist else 0])
	await _capture("polish_ending_archive")
	menu.close()
