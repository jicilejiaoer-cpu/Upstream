extends SceneTree
## End-to-end test covering the 3D Qingshan foundation AND the full playable 6-round game loop.

var failures: Array[String] = []
const ContentCatalog = preload("res://src/content/content_catalog.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scratch := DirAccess.create_temp("upstream-smoke")
	var store = root.get_node("GameStore")
	store.save_path = scratch.get_current_dir().path_join("save.json")
	store.meta_path = scratch.get_current_dir().path_join("meta.json")
	store.prologue_completed = false
	# A first-release checkpoint carries the earned experience from its household facts.
	var legacy: Dictionary = store.SimStep.initial_state(31)
	legacy["round"] = 2
	legacy["fund"] = 12.75
	legacy["households"]["h02"]["knowledge"] = 1
	legacy["households"]["h02"]["needResolved"] = true
	for key in ["fieldNotes", "minutes", "marketDay", "seasonWalkCapacity", "newResidents", "guestLimit", "policyUpkeep", "policyIncome", "policyLoad", "guestShare", "guestLoad", "extraCapacity", "maintainedLoadCut", "unfundedLoad"]:
		legacy.erase(key)
	var old_file := FileAccess.open(store.save_path, FileAccess.WRITE)
	old_file.store_string(JSON.stringify({"version":1, "sim":legacy}))
	old_file.close()
	_check(store.load_game() and store.sim["walkLeft"] == 4 and store.sim["fund"] == 12.75 and store.sim["newResidents"] == 0, "Original checkpoint migrates without resetting household progress or cash")
	store.clear_save()
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("Main scene could not be loaded")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame

	var ui = main.get_node("UI/UIRoot")
	var rig = main.get_node("Valley/CameraRig")
	var valley = main.get_node("Valley")
	if "--market-screenshots" in OS.get_cmdline_user_args() or "--market-tour" in OS.get_cmdline_user_args():
		await _play_market(ui, store)
		if "--market-screenshots" in OS.get_cmdline_user_args():
			await _close_early(ui, store)
		main.queue_free()
		await process_frame
		_finish()
		return

	# 1. Content startup validation & T05 invalid op rejection check
	_check(store.content.errors.is_empty(), "All content tables pass startup validation: %s" % str(store.content.errors))
	_check(store.content.households.size() == 8, "Eight households are loaded")
	_check(store.content.cards.size() == 5, "Five Act 1 event cards are loaded")
	_check(store.content.facts.size() >= 5, "Real Qingshan fact cards are loaded")
	_check(valley.get_node("Houses").get_child_count() == 8, "Each household has a 3D world hotspot")

	var invalid_records: Array = store.content.households.values().duplicate(true)
	invalid_records[0].erase("keepsake")
	invalid_records[1]["id"] = "h01"
	invalid_records[2]["draft"] = "true"
	var validation_errors := ContentCatalog.validate_households(invalid_records)
	_check("households[0].keepsake: expected non-empty text" in validation_errors, "Missing keepsake identifies row")
	_check("households[1].id: duplicate h01" in validation_errors, "Duplicate household ID rejected")
	_check("households[2].draft: expected a boolean" in validation_errors, "Draft marker type validated")

	var bad_cards: Array = store.content.cards.values().duplicate(true)
	bad_cards[0]["options"][0]["effects"] = [{"op": "typoEffectOp", "value": 1}]
	var card_errors := ContentCatalog.validate_cards(bad_cards)
	var caught_bad_op := false
	for err in card_errors:
		if "typoEffectOp" in err:
			caught_bad_op = true
	_check(caught_bad_op, "T05: invalid effect op is caught with location")

	# 2. 3D Qingshan survey scene integrity
	_check(store.phase == store.Phase.TITLE, "Initial phase is TITLE")
	_check(ui.title_screen.visible, "Title screen is visible")
	_check(ui.enter_button.text == "走进山谷", "Chinese title button loaded from ui.json")
	for landmark in ["school", "market", "library", "visitor", "nature", "hall"]:
		_check(valley.get_node("Civic").find_child("Landmark_" + landmark + "_*", true, false) != null, "Imported " + landmark)
	_check(valley.has_node("Civic/Reservoir_Longwu") and valley.has_node("Civic/Roads_stream"), "Reservoir and streams present")
	var water: ShaderMaterial = valley.get_node("Civic/Reservoir_Longwu").mesh.surface_get_material(0)
	_check(water.get_shader_parameter("reflect_shore") and water.get_shader_parameter("shore") != null, "Reservoir uses shoreline capture")
	var facade: MeshInstance3D = valley.get_node("Civic/Landmark_library_libMiddle")
	_check(facade.mesh.surface_get_material(0).albedo_texture != null, "Library retains calibrated facade")
	_check(valley.get_node("Landscape/Groves").get_child_count() > 0, "Tree instances are tiled")
	_check(not rig.orbit_enabled, "Title camera is fixed")
	await _capture_if_requested("title")

	# 3. Title -> Prologue -> Round 1 Intro -> LOOK
	ui.enter_button.pressed.emit()
	var director = valley.prologue_director
	director.set_process(false)
	await process_frame
	_check(store.phase == store.Phase.PROLOGUE, "Enter button launches Prologue")
	_check(ui.prologue_overlay.visible and valley.prologue_director.active, "Prologue 3D director and overlay active")
	var wide_eye: Vector3 = rig.camera.global_position
	var drop: Node3D = director.get_node("PrologueRaindrop")
	var water_y: float = valley.reservoir.get_aabb().position.y
	var waterfront: Node3D = valley.get_node("Waterfront/WestBank")
	var entrance := waterfront.to_global(Vector3(0,10.,2.))
	var central_frame := Rect2(.31,.24,.38,.46)
	_check(central_frame.has_point(rig.camera.unproject_position(entrance)/root.get_visible_rect().size), "The opening frames the reservoir hall across the bay")
	_check(wide_eye.y > water_y + 50.0 and not drop.visible, "Arrival opens above Longwu before the raindrop appears")
	director._process(.8)
	await _capture_if_requested("arrival_reservoir")
	director._process(3.6)
	var skim: Vector3 = rig.camera.global_position
	_check(skim.y > water_y and skim.y < water_y + 6.0 and wide_eye.distance_to(skim) > 80.0, "Camera descends and advances over the water")
	_check(central_frame.has_point(rig.camera.unproject_position(entrance)/root.get_visible_rect().size), "Water-level approach holds the entrance in frame")
	await _capture_if_requested("arrival_water")
	director._process(1.7)
	await _capture_if_requested("reservoir_pavilion")
	director._process(2.2)
	_check(rig.camera.rotation_degrees.z < -5.0 and rig.camera.global_position.y > skim.y, "Camera climbs and banks toward the village")
	director._process(1.2)
	await _capture_if_requested("arrival_roofs")
	director._process(4.3)
	_check(float(main.post_process_mat.get_shader_parameter("mist_cut")) > 0.0, "Arrival enters mist before the cut")
	store.set_phase(store.Phase.TITLE)
	_check(not director.active and is_zero_approx(float(main.post_process_mat.get_shader_parameter("mist_cut"))), "Returning to title releases the flight and clears its mist")
	ui.enter_button.pressed.emit()
	_check(rig.camera.global_position.distance_to(wide_eye) < 1.0, "Re-entering the valley restarts the shot")
	director._process(float(store.content.prologue.beats[0].duration))
	_check(drop.visible and valley.mood == 3 and valley.eco_visuals.visible, "Flight hands off to the rainy prologue")
	var drop_uv: Vector2 = rig.camera.unproject_position(drop.global_position) / root.get_visible_rect().size
	_check(Rect2(0.2, 0.2, 0.6, 0.6).has_point(drop_uv), "First raindrop is framed inside the shot")
	director.skip_current_beat()
	director._process(1.2)
	director.set_process(true)
	await process_frame
	await process_frame
	await _capture_if_requested("prologue")
	store.advance_from_prologue()
	await process_frame
	_check(store.phase == store.Phase.ROUND_INTRO, "Prologue transitions into ROUND_INTRO")
	store.set_phase(store.Phase.TITLE)
	_check(ui.skip_prologue_button.visible, "Completing the prologue unlocks the title skip")
	ui.skip_prologue_button.pressed.emit()
	_check(store.phase == store.Phase.ROUND_INTRO and not director.active, "Title skip bypasses the arrival flight")
	store.advance_from_round_intro()
	await process_frame
	_check(store.phase == store.Phase.LOOK, "ROUND_INTRO transitions into LOOK")
	_check(ui.preview_screen.visible and not ui.title_screen.visible, "Valley HUD visible in LOOK")
	_check(rig.orbit_enabled, "LOOK camera accepts input")
	await _capture_if_requested("valley")
	await _capture_if_requested("village_status")

	# 4. Survey navigation, map, walking, photos, moods, zoom limits in LOOK
	var guide = ui.guide
	guide.get_node("Actions/Map").pressed.emit()
	_check(rig.modal_open and guide.map.locations.size() == 10, "Map opens with 9 stops + 8-household cluster")
	await _capture_if_requested("map")
	guide.map.site_chosen.emit(4)
	_check(not rig.modal_open and rig.sites[rig.site_index].id == "library", "Map pin selects library")
	guide.get_node("Actions/Walk").pressed.emit()
	_check(rig.walking and rig.fieldworker is Fieldworker and rig.fieldworker.visible, "Village walk shows the shared third-person fieldworker")
	var before: Vector3 = rig.position
	Input.action_press("walk_forward")
	for _i in 4:
		await physics_frame
	Input.action_release("walk_forward")
	_check(rig.position.distance_to(before) > 0.01, "Walking moves along ground")
	await _capture_if_requested("library")
	guide.get_node("Actions/Photo").pressed.emit()
	_check(rig.modal_open and guide.photo_image.texture != null, "Reference photo opens")
	var first_image: Texture2D = guide.photo_image.texture
	guide.photo.get_node("Credit/Next").pressed.emit()
	_check(guide.photo_image.texture != first_image, "Photo carousel advances")
	guide.close_modal()
	for i in rig.sites.size():
		rig.show_site(i)
		var feet := Vector2(rig.position.x, rig.position.z)
		_check(rig.surface.walkable(feet), "Walkable stop: " + str(rig.sites[i].id))
		_check(absf(rig.position.y - rig.surface.floor_height(feet) - 1.66) < 0.015, "Eye follows ground/deck")
	_check(not rig.surface.walkable(Vector2(1386.0, -437.0)), "Open reservoir is impassable")
	for point in [[0,99,false],[-36,151,true],[0,24,true],[0,-7,false],[0,16,false]]:
		var location := waterfront.to_global(Vector3(point[0],0,point[1]))
		_check(rig.surface.walkable(Vector2(location.x,location.z)) == point[2], "Waterfront walking surface at " + str(point))
	var deck_eye: Vector3 = rig.fieldworker.global_position + Vector3.UP * rig.EYE_HEIGHT
	rig.show_reservoir_water()
	_check(rig.camera.global_position.distance_to(deck_eye) < .03, "Sampling and walking share the deck grade")
	rig.release_external_drive()
	rig.walking = true
	rig.show_site(rig.site_index)
	_check(not rig.surface.walkable(Vector2(130.47, 11.0)), "Library walls block movement")
	await _capture_if_requested("reservoir")
	for i in 4:
		guide.get_node("Actions/Mood").pressed.emit()
		_check(valley.mood == (i + 1) % 4, "Cycle four lighting moods")

	# 5. WALK mode, 3D house picking, drag anti-misclick, Data Mode, Ink Dialog & Offer negotiation
	store.begin_walk()
	if rig._flight and rig._flight.is_running():
		await rig._flight.finished
	await physics_frame
	_check(store.phase == store.Phase.WALK and not rig.walking, "WALK mode focuses household cluster in orbit")
	await _capture_if_requested("families")

	# Hold D data mode check
	store.set_data_mode(true)
	await process_frame
	_check(store.data_mode and ui.hud_overlays._data_layer.visible, "Data mode overlay displays on Hold D")
	await _capture_if_requested("data_mode")
	store.set_data_mode(false)
	await process_frame

	# Drag over house must not open dialog
	var first_house = valley.get_node("Houses/h01")
	var drag := InputEventMouseButton.new()
	drag.button_index = MOUSE_BUTTON_LEFT
	drag.position = Vector2(400, 300)
	drag.pressed = true
	first_house.input_event.emit(rig.camera, drag, Vector3.ZERO, Vector3.UP, 0)
	drag.position = Vector2(450, 300)
	drag.pressed = false
	first_house.input_event.emit(rig.camera, drag, Vector3.ZERO, Vector3.UP, 0)
	_check(store.phase == store.Phase.WALK, "Dragging over a house does not trigger visit")

	# Verify all 8 households lie inside overview
	for id: String in store.content.households:
		var h_node = valley.get_node("Houses/" + id)
		var shape: CollisionShape3D = h_node.get_node("CollisionShape3D")
		var scr: Vector2 = rig.camera.unproject_position(shape.global_position)
		_check(root.get_visible_rect().has_point(scr), "Household lies inside cluster view: " + id)

	# Click h02 (Xiaolin) via real screen input -> DIALOG -> ask -> OFFER -> helpNeed + sign!
	var h02_shape: CollisionShape3D = valley.get_node("Houses/h02/CollisionShape3D")
	var h02_screen: Vector2 = rig.camera.unproject_position(h02_shape.global_position)
	await _click_at(h02_screen)
	if rig._flight and rig._flight.is_running():
		await rig._flight.finished
	_check(store.phase == store.Phase.DIALOG and store.focus == "h02", "Clicking h02 flies to door and opens DIALOG")
	_check(ui.dialog_panel.visible and not rig.orbit_enabled, "DIALOG locks orbit camera")
	_check(int(store.sim["walkLeft"]) == 2, "Knocking spends 1 walk point")
	ui.dialog_panel._skip_typewriter()
	await _capture_if_requested("household")

	# Ask Xiaolin via Ink choice 0 -> knowledge becomes 1
	ui.dialog_panel._on_choice_pressed(0)
	await process_frame
	_check(int(store.sim["households"]["h02"]["knowledge"]) == 1, "Ink ask action raises knowledge to 1")

	# Open OFFER, toggle helpNeed, propose 120% -> accept!
	store.open_offer()
	await process_frame
	_check(store.phase == store.Phase.OFFER and ui.offer_panel.visible, "OFFER panel opens")
	await _capture_if_requested("offer")
	var offer_res: Dictionary = store.propose_offer(1.2, true, false)
	_check(offer_res.get("kind") == "accept", "Xiaolin accepts 120% after helpNeed")
	_check(store.sim["households"]["h02"]["signed"] != null, "Xiaolin marked signed")
	store.leave_household()
	await process_frame
	_check(store.phase == store.Phase.WALK, "Leaving household returns to WALK")

	# Zoom bounds check
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for _i in 45:
		rig._unhandled_input(wheel)
	_check(is_equal_approx(rig._distance, rig.min_distance), "Zoom stops at near limit")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for _i in 45:
		rig._unhandled_input(wheel)
	_check(is_equal_approx(rig._distance, rig.max_distance), "Zoom stops at far limit")

	# 6. Complete full 6-round Act 1 loop -> Council/Archive -> Flow -> Interlude -> YearEnd -> Ending -> Ledger -> Upstream -> Teaser -> Title!
	# Visit Kangbo (h01) listen & sign, Chen (h03) help & sign
	store.visit_household("h01")
	store.perform_dialog_action("resolveNeed")
	store.open_offer()
	store.propose_offer(1.0, false, false)
	store.leave_household()

	store.visit_household("h03")
	store.perform_dialog_action("ask")
	store.open_offer()
	store.propose_offer(1.2, true, false)
	store.leave_household()

	# R1 Council (E01) -> Archive -> Flow
	store.return_to_council()
	await process_frame
	_check(store.phase == store.Phase.COUNCIL and store.active_card_id == "E01", "R1 council draws E01")
	await _capture_if_requested("council")
	store.choose_card_option("c")
	await process_frame
	_check(store.phase == store.Phase.ARCHIVE, "Choosing card option flips to ARCHIVE")
	if "--screenshots" in OS.get_cmdline_user_args():
		await create_timer(0.45).timeout
	await _capture_if_requested("archive")
	store.advance_from_archive()
	await process_frame
	_check(store.phase == store.Phase.FLOW, "ARCHIVE advances to FLOW")
	store.finish_flow_animation()
	await process_frame
	_check(store.phase == store.Phase.ROUND_INTRO and int(store.sim["round"]) == 2, "R1 FLOW advances to R2 ROUND_INTRO")
	_check(store.has_save(), "Auto-save created at start of R2")

	# Verify save/reload persistence (T06)
	var saved_round: int = int(store.sim["round"])
	var saved_fund: float = float(store.sim["fund"])
	_check(store.continue_saved_game(), "Saved game reloads cleanly")
	_check(int(store.sim["round"]) == saved_round and is_equal_approx(float(store.sim["fund"]), saved_fund), "Reloaded state matches auto-save")

	# Run R2..R6 cleanly (including R3 -> INTERLUDE)
	var saw_interlude := false
	for round_num in range(2, 7):
		store.advance_from_round_intro()
		await process_frame
		store.begin_walk()
		if round_num == 2:
			_check(int(store.sim["walkLeft"]) == 4, "Earned fourth visit starts next round")
			ui.hud_overlays._journal_btn.pressed.emit()
			_check(ui.roundtable_panel.visible and ui.roundtable_panel.journal_open, "Map opens playable field notebook")
			ui.roundtable_panel.ticket_buttons[12].pressed.emit()
			_check(int(store.sim["guestLimit"]) == 12, "Hanging twelve guest tickets changes the season plan")
			await process_frame
			await _capture_if_requested("field_journal")
			ui.roundtable_panel.toggle_journal()
		# Sign remaining households gradually
		if round_num == 2:
			for hid in ["h04", "h06", "h07"]:
				if store.visit_household(hid):
					if hid == "h06":
						store.perform_dialog_action("resolveNeed")
					else:
						store.perform_dialog_action("ask")
					store.open_offer()
					store.propose_offer(1.2, hid == "h07", false)
					store.leave_household()
		elif round_num == 4:
			for hid in ["h05", "h08"]:
				if store.visit_household(hid):
					store.perform_dialog_action("ask")
					store.open_offer()
					store.propose_offer(1.2, false, true)
					store.leave_household()

		store.return_to_council()
		await process_frame
		if store.phase == store.Phase.COUNCIL:
			var pick := "b" if store.active_card_id == "E02" else ("a" if store.active_card_id in ["E04", "E05"] else "c")
			store.choose_card_option(pick)
			await process_frame
			store.advance_from_archive()
			await process_frame
		_check(store.phase == store.Phase.FLOW, "Round %d reaches FLOW" % round_num)
		store.finish_flow_animation()
		await process_frame
		if round_num == 3:
			_check(store.phase == store.Phase.INTERLUDE, "R3 FLOW enters INTERLUDE")
			saw_interlude = true
			for _k in 4:
				ui.interlude_panel._reveal_next_line()
			await process_frame
			await _capture_if_requested("interlude")
			store.choose_interlude("stay")
			await process_frame
			_check(store.phase == store.Phase.ROUND_INTRO and int(store.sim["round"]) == 4, "INTERLUDE advances to R4")

	_check(saw_interlude, "Interlude executed after R3")
	_check(store.phase == store.Phase.YEAR_END, "R6 FLOW advances to YEAR_END")
	store.advance_from_year_end()
	await process_frame
	_check(store.phase == store.Phase.ENDING, "YEAR_END advances to ENDING")
	if rig._flight and rig._flight.is_running():
		await rig._flight.finished
	await _capture_if_requested("ending")
	store.advance_from_ending()
	await process_frame
	var table = ui.roundtable_panel
	for chapter: String in store.SimConfig.CHAPTERS:
		if chapter != "water":
			_check(store.phase == store.Phase.FIELDWORK, "Chapter opens with fieldwork: " + chapter)
			var note: String = {"people":"beam", "future":"route", "decade":"canal"}[chapter]
			table.choice_buttons[note].pressed.emit()
		_check(store.phase == store.Phase.ROUND_TABLE and table.visible, "Roundtable opens: " + chapter)
		var motion: String = {"water":"baskets", "people":"market", "future":"shuttle", "decade":"irrigate"}[chapter]
		table.choice_buttons[motion].pressed.emit()
		if table.primary_button.disabled:
			table.choice_buttons[store.SimConfig.MOTIONS[chapter].keys()[0]].pressed.emit()
		await process_frame
		await _capture_if_requested("roundtable_" + chapter)
		if chapter == "people":
			_check(table.primary_button.size.x > 120, "Vote button has a readable horizontal label")
			await _click_at(table.primary_button.get_global_rect().get_center())
		else:
			table.primary_button.pressed.emit()
		_check(store.phase == store.Phase.MINUTES, "Vote filed once: " + chapter)
		for season in store.SimConfig.FOLLOWUP_SEASONS:
			if chapter == "people" and season == 1:
				table.primary_button.pressed.emit()
				_check(store.phase == store.Phase.MARKET_DAY and ui.market_panel.visible, "Campaign opens the same hands-on market")
				var day: Dictionary = store.sim["marketDay"]
				if not day["parties"].is_empty():
					store.route_market_party(0, "street")
				var saved_routes: Array = store.sim["marketDay"]["routes"].duplicate()
				store.set_phase(store.Phase.TITLE)
				_check(store.continue_saved_game() and store.phase == store.Phase.MARKET_DAY and store.sim["marketDay"]["routes"] == saved_routes, "Mid-market checkpoint restores the queue and takings exactly")
				for j in range(saved_routes.size(), day["parties"].size()):
					store.route_market_party(j, "bridge")
				store.advance_council_season(chapter, season)
			else:
				table.delegate_button.pressed.emit()
				table.ticket_buttons[24 if season == 0 else 12].pressed.emit()
				if chapter == "people" and season == 0:
					await process_frame
					await _capture_if_requested("visitor_tickets")
				table.delegate_button.pressed.emit()
			_check(store.phase == store.Phase.FOLLOWUP_FLOW, "Visit the reservoir after each seasonal decision")
			if chapter == "people" and season == 2:
				await process_frame
				await _capture_if_requested("water_followup")
			ui.ending_flow._flow_continue.pressed.emit()
			if season == 0:
				store.set_phase(store.Phase.TITLE)
				_check(store.continue_saved_game() and store.phase == store.Phase.MINUTES, "Save resumes the resolution: " + chapter)
				_check(int(store.sim["minutes"].back()["seasons"]) == 1, "Reload preserves single settled season")
		if chapter == "decade":
			await process_frame
			await _capture_if_requested("valley_outcome")
		table.primary_button.pressed.emit()
	_check(store.sim["minutes"].size() == 4 and store.sim["reports"].size() == 18, "Four decisions and eighteen distinct half-years")
	_check(store.phase == store.Phase.LEDGER, "Final follow-up opens household ledger")
	for _i in 12:
		ui.ending_flow._reveal_ledger_row()
	await process_frame
	await _capture_if_requested("ledger")
	store.advance_from_ledger()
	await process_frame
	_check(store.phase == store.Phase.UPSTREAM, "LEDGER advances to UPSTREAM")
	await _capture_if_requested("upstream")
	store.advance_from_upstream()
	await process_frame
	_check(store.phase == store.Phase.TEASER, "UPSTREAM advances to TEASER")
	store.finish_teaser()
	await process_frame
	_check(store.phase == store.Phase.TITLE and store.prologue_completed, "TEASER returns to TITLE with prologue skip unlocked")

	# Pause menu Escape check
	store.start_new_game(true, 42)
	store.advance_from_round_intro()
	await process_frame
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	main._unhandled_key_input(esc)
	_check(ui.hud_overlays.is_pause_open(), "Escape opens pause menu during play")
	main._unhandled_key_input(esc)
	_check(not ui.hud_overlays.is_pause_open(), "Second Escape closes pause menu")

	var main_save := FileAccess.get_file_as_string(store.save_path)
	store.set_phase(store.Phase.TITLE)
	await _play_market(ui, store)
	_check(main_save == FileAccess.get_file_as_string(store.save_path), "Demo votes and settlements preserve the main save")
	store.finish_flow_animation()
	main._unhandled_key_input(esc)
	await process_frame
	for item: Button in ui.hud_overlays._pause_layer.find_children("*", "Button", true, false):
		if item.text == store.content.ui["menu"]["toTitle"]:
			await _click_at(item.get_global_rect().get_center())
			break
	_check(store.phase == store.Phase.TITLE, "Real pause-menu click leaves the demo from inside the ledger")
	_check(store.continue_saved_game() and store.phase == store.Phase.ROUND_INTRO and store.sim["round"] == 1, "Return to the original save after demo")

	# Clean test save so user starts fresh
	store.clear_save()
	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("PASS: Full 3D game & foundation smoke checks")
		quit(0)
	else:
		for failure in failures:
			push_error("FAIL: " + failure)
		quit(1)


func _play_market(ui: Control, store: Node) -> void:
	var filming := "--market-tour" in OS.get_cmdline_user_args()
	await process_frame
	await process_frame
	if filming:
		store.start_market_demo()
	else:
		await _click_at(ui.demo_button.get_global_rect().get_center())
	_check(store.phase == store.Phase.MARKET_DAY and store.sim["reports"].size() == 9, "Market opens at the fork with nine samples already in the reservoir history")
	if store.phase != store.Phase.MARKET_DAY:
		return
	var board = ui.market_panel
	var day: Dictionary = store.sim["marketDay"]
	_check(day["parties"].size() == 6, "Twenty-four people arrive in six visible parties")
	var fork: Vector2 = board.screen_point(board.scenery.FORK)
	var street: Vector2 = board.screen_point(board.scenery.PLACES["street"])
	if filming:
		await create_timer(1.15).timeout
	var move := InputEventMouseMotion.new()
	move.position = fork
	move.global_position = fork
	root.push_input(move, true)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = fork
	press.global_position = fork
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(press, true)
	await process_frame
	if filming:
		for step in range(1, 9):
			move = InputEventMouseMotion.new()
			move.position = fork.lerp(street, step / 8.0)
			move.global_position = move.position
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move, true)
			await process_frame
	move = InputEventMouseMotion.new()
	move.position = street
	move.global_position = street
	move.relative = street - fork
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	_check(board.scenery.dragging and board.scenery.hover_route == "street", "Dragging to the noodle stall at %s lights that path (press %s, hover %s, pointer %s)" % [street, board._pressed, board._hover, board.scenery.pointer])
	await process_frame
	await _capture_if_requested("creek_market")
	if filming:
		await create_timer(0.85).timeout
	press = press.duplicate()
	press.position = street
	press.global_position = street
	press.pressed = false
	press.button_mask = 0
	root.push_input(press, true)
	_check(store.sim["marketDay"]["routes"] == ["street"], "A real drop routes the first party once")
	await create_timer(1.75 if filming else 0.75).timeout
	await _click_at(board.screen_point(board.SIGNS["bamboo"].get_center()))
	_check(store.sim["marketDay"]["routes"] == ["street", "bamboo"], "The second party can be directed by tapping a sign")
	await create_timer(1.65 if filming else 0.75).timeout
	await _capture_if_requested("creek_market_busy")
	for i in range(2, day["parties"].size()):
		var key := InputEventKey.new()
		key.keycode = KEY_3 if i == 2 or i == 5 else KEY_2
		key.pressed = true
		root.push_input(key, true)
		await create_timer(1.55 if filming else 0.68).timeout
	_check(store.sim["marketDay"]["routes"].size() == day["parties"].size(), "Keyboard directs the remaining groups")
	await _click_at(board.screen_point(board.CLOSE.get_center()))
	_check(store.phase == store.Phase.FOLLOWUP_FLOW and store.last_report.has("market"), "Closing the fair posts one real seasonal receipt")
	await _take_sample(ui, store)


func _take_sample(ui: Control, store: Node) -> void:
	var flow = ui.ending_flow
	_check(flow.holding_sample() and not flow._flow_continue.visible, "Foot of the reservoir waits for the player to lift the bottle")
	if not flow.holding_sample():
		return
	var count: int = store.sim["reports"].size()
	ui.get_parent().get_parent().valley.eco_visuals.flow_finished.emit()
	_check(store.phase == store.Phase.FOLLOWUP_FLOW, "The four-second camera timer leaves the bottle in place")
	await _click_at(flow._vial.get_global_rect().get_center())
	await create_timer(0.78).timeout
	_check(flow._vial.filled and flow._flow_continue.visible and store.sim["reports"].size() == count, "Pointer fills the bottle and reveals that sample without settling again")


func _close_early(ui: Control, store: Node) -> void:
	store.set_phase(store.Phase.TITLE)
	store.start_market_demo()
	var board = ui.market_panel
	store.advance_council_season("people", 0, true)
	_check(store.phase == store.Phase.MARKET_DAY, "Gong cannot post an unopened till")
	for route: String in ["street", "bamboo", "bamboo"]:
		for down in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.index = 0
			touch.position = board.screen_point(board.SIGNS[route].get_center())
			touch.pressed = down
			root.push_input(touch, true)
			await process_frame
		await create_timer(0.72).timeout
	_check(store.sim["marketDay"]["routes"] == ["street", "bamboo", "bamboo"], "Touch taps admit exactly three parties")
	await _capture_if_requested("creek_market_close")
	await _click_at(board.screen_point(board.EARLY.get_center()))
	_check(store.phase == store.Phase.FOLLOWUP_FLOW and store.last_report.has("market"), "Visible early-close button posts a seasonal receipt")
	if store.last_report.has("market"):
		_check(store.last_report["guests"] == 11 and store.last_report["market"]["bridge"] == 13 and store.last_report["market"]["earned"] == 1, "A single gong sends all thirteen waiting people home and records the pledge")
		await _take_sample(ui, store)
		await _click_at(ui.ending_flow._flow_continue.get_global_rect().get_center())
		_check(store.phase == store.Phase.MINUTES, "The reservoir return button opens the minutes at the current window size")
		for season in [1, 2]:
			store.advance_council_season("people", season)
			if season == 1:
				store.finish_flow_animation()
		await _take_sample(ui, store)
		_check(store.last_report["classAfter"] == 2 and "11" in ui.ending_flow._flow_label.text, "One year later the sample identifies these eleven guests")
		await _capture_if_requested("creek_market_sample")


func _click_at(screen: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = screen
	move.global_position = screen
	root.push_input(move, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = screen
		click.global_position = screen
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(click, true)
	await physics_frame
	await process_frame


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _capture_if_requested(filename: String) -> void:
	var chapters_only := "--chapter-screenshots" in OS.get_cmdline_user_args()
	var market_image := filename.begins_with("creek_market")
	var chapter_image := market_image or filename.begins_with("roundtable_") or filename in ["village_status", "visitor_tickets", "field_journal", "valley_outcome", "water_followup"]
	if not "--screenshots" in OS.get_cmdline_user_args() and not (chapters_only and chapter_image) and not ("--market-screenshots" in OS.get_cmdline_user_args() and market_image):
		return
	if DisplayServer.get_name() == "headless":
		failures.append("Screenshots require a graphical display")
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png("res://screenshots/%s.png" % filename)
	_check(error == OK, "Save %s screenshot" % filename)
