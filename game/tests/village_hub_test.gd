extends SceneTree
## Route through the real controls, including the return trip, without starting a task.

const HUB := "res://scenes/ui/village_hub.tscn"
const ROUTES := {
	"%EnterVillage": "res://scenes/world/old_qingshan.tscn",
	"%AssetGallery": "res://scenes/ui/asset_gallery.tscn",
	"%StoryTheater": "res://scenes/ui/story_theater.tscn",
}
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = down
		root.push_input(click, true)


func _arrived(path: String) -> bool:
	for frame in 120:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			await process_frame
			return true
	failures.append("Did not reach %s" % path)
	return false


func _run() -> void:
	var store = root.get_node("GameStore")
	var scratch := DirAccess.create_temp("qingshan-route-test")
	store.save_path = scratch.get_current_dir().path_join("campaign.json")
	store.map_save_path = scratch.get_current_dir().path_join("chapter.json")
	var phase_before: int = store.phase
	var sim_before: Dictionary = store.sim.duplicate(true)

	var start: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(start)
	if "--market-day" in OS.get_cmdline_user_args():
		if await _arrived("res://scenes/main.tscn") and store.phase != store.Phase.MARKET_DAY:
			failures.append("The market demo launch argument must enter market day")
		_finish()
		return
	if not await _arrived(HUB):
		_finish()
		return

	var map = current_scene.get_node("%Map")
	var site: Dictionary = map.atlas["landmarks"][0]
	var point: Vector2 = map.sheet.position + map.sheet.size * Vector2(site.point[0], site.point[1])
	_click(map.get_global_transform() * point)
	await process_frame
	await process_frame
	var place: Control = current_scene.get_node("%Place")
	if not place.visible or current_scene.get_node("%PlaceName").text != site.name:
		failures.append("Clicking an atlas label must show its landmark")
	else:
		_click(current_scene.get_node("%Close").get_global_rect().get_center())
		if place.visible:
			failures.append("The close button must dismiss the landmark")

	for entry: String in ROUTES:
		var button: Button = current_scene.get_node(entry)
		_click(button.get_global_rect().get_center())
		if not await _arrived(ROUTES[entry]):
			break
		var back := get_first_node_in_group("village_hub_return") as Button
		if not back or not back.is_visible_in_tree():
			failures.append("Missing return button in %s" % ROUTES[entry])
			break
		_click(back.get_global_rect().get_center())
		if not await _arrived(HUB):
			break

	if store.phase != phase_before or store.sim != sim_before:
		failures.append("Touring changed simulation progress")
	if FileAccess.file_exists(store.map_save_path) or FileAccess.file_exists(store.save_path):
		failures.append("Touring created a simulation checkpoint")
	_finish()


func _finish() -> void:
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: village hub navigation")
	quit(0 if failures.is_empty() else 1)
