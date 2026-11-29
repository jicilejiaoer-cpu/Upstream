extends SceneTree

const Rules = preload("res://src/sim/chapter_map.gd")
const Art = preload("res://src/ui/chapter_map_art.gd")
const Store = preload("res://src/store/game_store.gd")
const TASK := "res://scenes/map_tasks/chen_accounts.tscn"
var failures: Array[String] = []
var played: Array[String] = []

class FailedWriteStore:
	extends "res://src/store/game_store.gd"
	func _write_checkpoint(_path: String, _payload: Dictionary) -> bool:
		return false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)


func _capture(filename: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://screenshots/" + filename + ".png") == OK, filename)


func _wait_for_map(map, store) -> void:
	var captured := {}
	for frame in 2400:
		var next: Dictionary = store.next_map_feedback()
		if next.is_empty():
			return
		var effect: String = map.pins.effect
		if next["id"] == "bamboo" and effect in ["clarity", "warmth"] and not captured.has(effect) and map.pins.fraction > 0.25:
			captured[effect] = true
			var meter: Button = map.hud.water if effect == "clarity" else map.hud.hearth
			_check(("%d → %d" % [next["before"], next["after"]]) in meter.text, "Meter shows the queued change: " + effect)
			await _capture("chapter_map_" + effect + "_feedback")
		await process_frame
	_check(false, "Map must drain the presentation queue")


func _check_growth_rules() -> void:
	# Each row starts one step before purchase, with exactly the two required tokens.
	# Node, previous level, water, warmth, current rebate, expected water, warmth and total rebate.
	for row in [
		["bamboo", 0, 20, 35, 0, 45, 45, 0], ["bamboo", 1, 31, 35, 0, 46, 50, 2],
		["school", 0, 20, 35, 0, 30, 45, 2], ["workshop", 0, 20, 31, 0, 25, 51, 2],
		["tea_house", 0, 61, 35, 0, 71, 50, 2], ["tea_house", 1, 71, 61, 4, 86, 76, 5],
	]:
		var state := Rules.initial_state()
		state.merge({"spring": true, "tokens": 2, "clarity": row[2], "warmth": row[3], "nextRebate": row[4]}, true)
		state["nodes"][row[0]] = row[1]
		var sim := {"chapterMap": state}
		var op := "level_%d" % (int(row[1]) + 1)
		_check(Rules.apply(sim, row[0], op), "%s accepts %s at threshold" % [row[0], op])
		var result: Dictionary = sim["chapterMap"]
		_check([result["tokens"], result["nodes"][row[0]], result["clarity"], result["warmth"], result["nextRebate"]]
			== [0, int(row[1]) + 1, row[5], row[6], row[7]], "%s %s matches upstream" % [row[0], op])
		_check(Rules.available(result, row[0]).is_empty() and not Rules.apply(sim, row[0], op), "No funds or level remaining")


func _check_checkpoint_contract(directory: String, saved_path: String, committed: Dictionary) -> void:
	var cold := Store.new()
	cold.map_save_path = saved_path
	_check(cold.read_map_task("bamboo")["state"] == committed and cold.next_map_feedback().is_empty(), "Cold start restores without replay")
	_check(cold.submit_map_task("school", "level_1") and not cold.next_map_feedback().is_empty(), "Store works without map scene")
	var legacy_path := directory.path_join("legacy.json")
	var file := FileAccess.open(legacy_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": {"clarity": 27, "tasks": {"reservoir_sample": {"sampled": true}}}}))
	file.close()
	cold.map_save_path = legacy_path
	var old := cold.read_map_task("reservoir_sample")
	_check(old["state"]["clarity"] == 27 and old["state"]["revision"] == 0 and old["state"]["nextRebate"] == 0, "Legacy checkpoint defaults")
	_check(old["record"]["sampled"] and not old["record"]["done"] and old["available"] == ["file_record"], "Partial legacy visit preserved")
	_check(cold.next_map_feedback().is_empty() and cold.map_display_snapshot() == old["state"], "Switching slot clears pending playback")
	cold.free()
	var failed := FailedWriteStore.new()
	failed.map_save_path = legacy_path
	var before := failed.read_map_task("reservoir_sample")
	var file_before := FileAccess.get_sha256(legacy_path)
	var accepted := failed.submit_map_task("reservoir_sample", "file_record")
	_check(not accepted and failed.read_map_task("reservoir_sample") == before and failed.next_map_feedback().is_empty(), "Write failure publishes nothing")
	_check(FileAccess.get_sha256(legacy_path) == file_before, "Failed write preserves checkpoint")
	failed.free()


func _run() -> void:
	var scratch := DirAccess.create_temp("upstream-chapter-map-test")
	var store = root.get_node("GameStore")
	store.map_save_path = scratch.get_current_dir().path_join("map.json")
	store.save_path = scratch.get_current_dir().path_join("campaign.json")
	store.meta_path = scratch.get_current_dir().path_join("meta.json")
	_check(store.content.errors.is_empty(), "Content tables load")
	for pair in [[-1,-1], [0,0], [30,0], [31,1], [60,1], [61,2], [85,2], [86,3], [100,3]]:
		_check(Rules.tier(pair[0]) == pair[1], "Tier boundary %d" % pair[0])
	_check_growth_rules()
	_check(Rules.restore({}) == Rules.initial_state(), "Missing save fields get defaults")
	_check(not store.submit_map_task("unknown", "seal"), "Unknown task rejected")
	_check(not store.submit_map_task("chen_accounts", "bogus"), "Unknown operation rejected")
	var campaign := FileAccess.open(store.save_path, FileAccess.WRITE)
	campaign.store_string("independent campaign checkpoint")
	campaign.close()

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var entry: Button = current_scene.get_node("UI/UIRoot/Title/TitleBox/Entry/ChapterMap")
	_click(entry.get_global_rect().get_center())
	await scene_changed
	var map = current_scene
	await process_frame
	map.feedback_played.connect(func(e: Dictionary) -> void: played.append("%d.%d/%s" % [e["revision"], e["index"], e["key"]]))
	_check(map.pins.artwork.resource_path.ends_with("/ink.png"), "Original ink edition by default")
	for i in 3:
		var edition: Dictionary = map.atlas["editions"][i]
		_check(FileAccess.get_sha256(edition["texture"]) == edition["sha256"], "Original PNG " + String(edition["id"]))
		map.get_node("AtlasTools/Edition").select(i)
		map.get_node("AtlasTools/Edition").item_selected.emit(i)
		_check(map.pins.artwork.get_size() == Vector2(4224, 2140), "Full print edition")
	map.get_node("AtlasTools/Edition").select(0)
	map.get_node("AtlasTools/Edition").item_selected.emit(0)
	map.get_node("AtlasTools/In").pressed.emit()
	_check(is_equal_approx(map.pins.zoom, 1.25), "Atlas zoom step")
	map.get_node("AtlasTools/Full").pressed.emit()
	var wetland_pos: Vector2 = map.pins.sheet.position + Vector2(0.89, 0.79) * map.pins.sheet.size
	_click(map.pins.global_position + wetland_pos)
	_check(map.shade.visible and map.get_node("%Heading").text == "田间小微湿地", "Original sixth landmark opens from the index")
	map.get_node("%Close").pressed.emit()
	_check(map.pins.buttons.size() == 3, "Title opens three map pins")
	await _capture("chapter_map")
	for i in 3:
		_click(map.pins.buttons[i].get_global_rect().get_center())
		_check(map.shade.visible and not map.get_node("%Body").text.is_empty(), "Tap real map pin %d" % i)
		var scene_art := Art.texture("scenes", store.content.map_tasks[map.selected_id]["art"])
		_check(map.get_node("%Illustration").visible == (scene_art != null), "Brief adapts to available art")
		_check(map.get_node("%Heading").text == store.content.map_tasks[map.selected_id]["name"], "Task brief title %d" % i)
		if i == 0:
			await _capture("chapter_map_task")
		map.get_node("%Close").pressed.emit()
	map.hud.water.pressed.emit()
	_check("20 / 100" in map.get_node("%Body").text, "Water meter reveals exact value")
	map.get_node("%Close").pressed.emit()
	var untouched: Dictionary = store.chapter_map_snapshot()
	map.hud.toggle.pressed.emit()
	_check(map.preview and map.pins.buttons.size() == 4, "Open spring preview")
	_check(map.hud.hearth.text.ends_with("暖灯") and map.hud.fund.text.ends_with("6 枚") and map.hud.seal.text.ends_with("2 次"), "Spring HUD")
	_check(map.pins.marks[3]["locked"] and not map.pins.marks[2]["locked"], "Tea house locked, workshop ready")
	await _capture("chapter_map_spring")
	for i in 4:
		map.pins.buttons[i].pressed.emit()
		_check(map.shade.visible and not map.get_node("%Outcome").text.is_empty(), "Spring node details %d" % i)
		_check(not map.get_node("%Enter").visible, "Forecast never offers a write")
		map.get_node("%Close").pressed.emit()
	map.hud.toggle.pressed.emit()
	_check(store.chapter_map_snapshot() == untouched and not FileAccess.file_exists(store.map_save_path), "Preview has no side effects")
	# Verify drop-in naming without writing a picture to the art team's directory.
	var probe := GradientTexture1D.new()
	probe.take_over_path("res://assets/chapter_map/icons/map_test_probe.webp")
	_check(Art.texture("icons", "map_test_probe") == probe, "Optional WebP is discovered by filename")

	# A real PackedScene in the resource cache exercises the same automatic mounting path as a teammate's file.
	var fixture: PackedScene
	if not ResourceLoader.exists(TASK):
		fixture = load("res://scenes/map_tasks/task_shell.tscn").duplicate()
		fixture.take_over_path(TASK)
	map.pins.buttons[0].pressed.emit()
	_check(map.get_node("%Enter").visible, "Recognize task without patching shared registry")
	map.get_node("%Enter").pressed.emit()
	_check(map.host.visible and map.active_task != null and map.hud.visible, "Mount task inside shared HUD")
	Engine.time_scale = 5.0
	var entry_data: Dictionary = store.read_map_task("chen_accounts")
	entry_data["state"]["tokens"] = 99
	_check(store.chapter_map_snapshot()["tokens"] == 0 and entry_data["available"].size() == 2, "Isolated task entry read")
	_check(store.submit_map_task("fund_charter", "pledge"), "C can start before A")
	_check(not store.acknowledge_map_feedback(99, 99), "Out-of-order acknowledgement rejected")
	_check(map.feedback_tween == null and not store.next_map_feedback().is_empty(), "Hidden map holds queued feedback")
	if map.active_task:
		map.active_task.emit_signal("return_requested")
	_check(not map.host.visible and map.pins.visible, "Task returns to map")

	_check(not store.submit_map_task("fund_charter", "seal"), "Early seal is rejected")
	_check(store.submit_map_task("chen_accounts", "work_note"), "A can place work note first")
	store.begin_chapter_map()
	_check(store.chapter_map_snapshot()["tasks"]["chen_accounts"]["work_note"], "Partial A restores")
	_check(not store.submit_map_task("chen_accounts", "work_note"), "Repeated partial action ignored")
	_check(store.submit_map_task("chen_accounts", "compensation") and store.chapter_map_snapshot()["warmth"] == 35, "A closes only after both pieces")
	_check(store.submit_map_task("fund_charter", "seal"), "Open spring with optional B untouched")
	_check(not map.spring_view and store.chapter_map_snapshot()["spring"], "Atomic reward precedes its map animation")
	await _wait_for_map(map, store)
	_check(played == ["1.0/pledged", "2.0/work_note", "3.0/compensation", "3.1/warmth", "3.2/done",
		"3.3/chen_accounts_settled", "4.0/done", "4.1/vetoes", "4.2/spring", "4.3/charter_sealed"],
		"Animation order across calls and within each settlement")
	_check(map.spring_view and not map.preview and store.chapter_map_snapshot()["tokens"] == 0, "Real spring state keeps tokens unchanged")
	_check(not store.submit_map_task("fund_charter", "seal"), "Double seal cannot repeat settlement")
	store.begin_chapter_map()
	_check(store.chapter_map_snapshot()["vetoes"] == 2 and not store.submit_map_task("fund_charter", "seal"), "Resume and revisit C")
	_check(not store.submit_map_task("reservoir_sample", "file_record"), "B requires labelled sample first")
	_check(store.submit_map_task("reservoir_sample", "sample"), "Independent B sample")
	store.begin_chapter_map()
	_check(store.submit_map_task("reservoir_sample", "file_record"), "B resumes and files entry after spring")
	_check(not store.submit_map_task("reservoir_sample", "file_record") and store.chapter_map_snapshot()["clarity"] == 20, "One observation with no water gain")
	await _wait_for_map(map, store)
	# Seed spring startup tokens (registered in Task 4) before testing spring node investments.
	var funded_state: Dictionary = store.chapter_map_snapshot()
	funded_state["tokens"] = 6
	var funded_file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	funded_file.store_string(JSON.stringify({"version": 1, "map": funded_state}))
	funded_file.close()
	store.begin_chapter_map()
	_check(not store.submit_map_task("tea_house", "level_1"), "Tea house requires clarity 61")
	map.pins.buttons[0].pressed.emit()
	_check(map.get_node("%Enter").visible, "Real spring offers bamboo investment")
	map.get_node("%Enter").pressed.emit()
	var upgraded: Dictionary = store.read_map_task("bamboo")["state"]
	_check(upgraded["tokens"] == 4 and upgraded["clarity"] == 45 and upgraded["warmth"] == 45, "Upstream bamboo level one")
	_check(not store.submit_map_task("bamboo", "level_1"), "Repeat investment cannot deduct twice")
	await _wait_for_map(map, store)
	_check(played.slice(-4) == ["7.0/tokens","7.1/level","7.2/clarity","7.3/warmth"], "Fund, node, water and lantern animate in rule order")
	_check(map.state == upgraded and map.hud.water.tooltip_text == "45 / 100", "Map catches up with committed values")
	var tx = Rules.Settlement.new(upgraded, "bamboo")
	tx.add_progress("warmth", -100)
	tx.add_progress("clarity", 100)
	tx.add_progress("clarity", 1)
	_check(tx.events.size() == 2 and tx.events[0]["key"] == "warmth" and tx.events[1]["key"] == "clarity", "Rule authors control field order; capped no-op omitted")
	_check(tx.state["warmth"] == 0 and tx.state["clarity"] == 100 and upgraded["warmth"] == 45, "Clamped isolated settlement")
	Engine.time_scale = 1.0
	var spent := {"chapterMap": store.chapter_map_snapshot()}
	spent["chapterMap"]["tokens"] = 2
	_check(not Rules.apply(spent, "fund_charter", "seal") and spent["chapterMap"]["tokens"] == 2, "Revisit preserves spent balance")
	_check(FileAccess.get_file_as_string(store.save_path) == "independent campaign checkpoint", "Campaign save preserved")
	_check_checkpoint_contract(scratch.get_current_dir(), store.map_save_path, upgraded)
	map.hud.back.pressed.emit()
	await scene_changed
	await process_frame
	_check(current_scene.has_node("UI/UIRoot/Title/TitleBox/Entry/ChapterMap"), "Return to title")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: original atlas, independent tasks, ordered map animations, six upgrades and checkpoints")
	quit(0 if failures.is_empty() else 1)
