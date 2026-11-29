extends SceneTree
## Exercise the Web desk through Godot's own input, saves, pack handoff and scene transitions.

const DESK := "res://scenes/ui/web_field_entry.tscn"
const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE := "res://scenes/world/old_qingshan.tscn"
const FieldPacks = preload("res://src/link/field_resource_packs.gd")

var failed := false
var link: Node
var visits: Node
var directory: DirAccess


class MapTransfer extends FieldPacks:
	signal settled(success: bool)
	var requests: Array[String] = []

	func prepare(task: String, progress := Callable()) -> bool:
		requests.append(task)
		progress.call(0.4)
		return await settled


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok


func _wait_scene(path: String) -> bool:
	var until := Time.get_ticks_msec() + 12000
	while not current_scene or current_scene.scene_file_path != path:
		if Time.get_ticks_msec() >= until:
			return _check(false, "Timed out waiting for " + path)
		await process_frame
	await process_frame
	return true


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	if not _check(button.is_visible_in_tree() and root.get_visible_rect().has_point(point), "Button is reachable: " + str(button.name)):
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func _escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func _volume_and_bookmark() -> bool:
	var desk := current_scene
	_check(desk.get_node("Desk/Stop").text == visits.site_name("market"), "Old v1 bookmark is legible on the selected volume")
	await _click(desk.get_node("VolumeButton"))
	await _click(desk.get_node("VolumePanel/%NewVolume"))
	await _click(desk.get_node("VolumePanel/%Confirm"))
	_check(link.volumes().size() == 2 and link.volumes()[1].active and visits.last_site.is_empty(), "New volume has an independent bookmark")
	await _click(desk.get_node("VolumeButton"))
	await _click(desk.find_child("Volume_1", true, false))
	await _click(desk.get_node("VolumePanel/%Confirm"))
	_check(link.volumes()[0].active and visits.last_site == "market", "Switching back restores the original volume")
	await _click(desk.get_node("Desk/OpenBook"))
	if not await _wait_scene(VILLAGE):
		return false
	_check(link.active() == "old_walk", "Original bookmark continues into the old village")
	link.leave()
	if not await _wait_scene(HUB):
		return false
	_check(current_scene.get_node_or_null("Book") == null and current_scene.panorama.visible, "Returning from a walk opens the atlas without a second desk")
	current_scene.activate_item("close")
	return await _wait_scene(DESK)


func _failed_turn_and_retry() -> bool:
	var desk := current_scene
	var transfer := MapTransfer.new()
	var original: FieldPacks = link._field_packs
	link._field_packs = transfer
	await _click(desk.get_node("Desk/Restart"))
	_check(desk.get_node("Desk/Keep").has_focus(), "Restart focuses the choice to keep the current bookmark")
	await _escape()
	_check(visits.last_site == "market" and not desk.get_node("Desk/Confirm").visible, "Escape keeps the old bookmark")
	await _click(desk.get_node("Desk/Restart"))
	await _click(desk.get_node("Desk/Confirm"))
	_check(desk.get_node("%Progress").value == 40 and desk.get_node("%Cancel").has_focus(), "Pending map transfer reports progress and accepts cancel")
	await _click(desk.get_node("%Cancel"))
	transfer.settled.emit(true)
	await process_frame
	_check(current_scene == desk and visits.last_site == "market" and desk.get_node("Desk/OpenBook").visible, "A cancelled map transfer cannot clear or reopen the selected book")
	await _click(desk.get_node("Desk/Restart"))
	await _click(desk.get_node("Desk/Confirm"))
	transfer.settled.emit(false)
	await process_frame
	_check(visits.last_site == "market" and desk.get_node("%Retry").has_focus() and not desk.get_node("%Status").text.is_empty(), "Failed transfer preserves bookmark and offers retry")
	await _click(desk.get_node("%Retry"))
	transfer.settled.emit(true)
	link._field_packs = original
	if not await _wait_scene(HUB):
		return false
	_check(transfer.requests == ["village_map", "village_map", "village_map"], "Each explicit turn requests only the map")
	_check(visits.has_opened and visits.last_site.is_empty() and visits.visited.is_empty(), "Successful retry clears only the current old-village journal")
	return true


func _run() -> void:
	root.size = Vector2i(960, 600)
	link = root.get_node("TaskLink")
	visits = root.get_node("OldVisit")
	directory = DirAccess.create_temp("qingshan-web-desk")
	var path := directory.get_current_dir()
	var prefs := root.get_node("EntryPreferences")
	prefs.save_path = path.path_join("preferences.json")
	prefs.set_reduced_motion(true)
	var legacy := path.path_join("visits.json")
	var fixture := FileAccess.open(legacy, FileAccess.WRITE)
	fixture.store_string(JSON.stringify({"version": 1, "last_site": "market", "visited": ["market"], "walk": {"x": 28.0, "z": 34.0}}))
	fixture.close()
	_check(link.configure_volume_storage(path.path_join("chapter.json"), legacy), "Isolate the Web journal from player saves")
	change_scene_to_file(DESK)
	if await _wait_scene(DESK) and await _volume_and_bookmark():
		await _failed_turn_and_retry()
	if not failed:
		print("PASS: Web desk volumes, old bookmark, map return, cancellation and retry")
	quit(int(failed))
