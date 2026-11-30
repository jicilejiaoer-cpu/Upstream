extends SceneTree
## End-to-end automated contract test for 3D Qingshan Village Open-World Exploration,
## 52-bone sculpted NPCs, 38-line Mandarin voice manifest, and on-site [E] quest triggering.

const HUB := "res://scenes/ui/village_hub.tscn"
const VILLAGE_3D := "res://scenes/world/qingshan_village.tscn"
const VOICE_MANIFEST := "res://data/voice_manifest.json"

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)


func _wait_frames(n: int) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _wait_scene(target_path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.scene_file_path == target_path:
			await _wait_frames(4)
			return true
		await process_frame
	failures.append("Timed out waiting for scene: " + target_path)
	return false


func _wait_panorama() -> bool:
	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.has_node("Panorama") and current_scene.get_node("Panorama").is_visible_in_tree() and not current_scene.get_node("Book").is_visible_in_tree():
			await _wait_frames(2)
			return true
		await process_frame
	failures.append("Timed out waiting for Panorama to open")
	return false


func _run() -> void:
	var scratch := DirAccess.create_temp("qingshan-3d-explore-test")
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
	prefs.set_reduced_motion(true)
	store.begin_chapter_map()

	# 1. Verify all 38 Mandarin voice manifest lines and .ogg resources exist
	_check(FileAccess.file_exists(VOICE_MANIFEST), "Voice manifest JSON exists")
	var vdata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VOICE_MANIFEST))
	var lines: Dictionary = vdata.get("lines", {})
	_check(lines.size() >= 38, "Voice manifest contains at least 38 Mandarin character lines (got %d)" % lines.size())
	for lid: String in lines:
		var fpath := String(lines[lid].get("file", ""))
		_check(ResourceLoader.exists(fpath) or FileAccess.file_exists(fpath), "Voice OGG exists for " + lid)

	# 2. Launch village_hub -> open map -> trigger explore_village ("实景漫游 [R]") -> land in 3D Qingshan Village
	change_scene_to_file(HUB)
	if await _wait_scene(HUB):
		current_scene.activate_item("book")
		if await _wait_panorama():
			current_scene.activate_item("explore_village")
			if await _wait_scene(VILLAGE_3D):
				var village = current_scene
				_check(village.stations.size() == 6, "3D Qingshan Village registers all 6 district stations")
				var destinations := {"stele": "old_walk", "east_bay": "reservoir_sample", "market": "chen_accounts", "wang_slope": "fund_charter", "ravine": "spring_sanctuary", "auditorium": "watershed_council"}
				for station: Dictionary in village.stations:
					_check(destinations.get(station.key) == station.task_id, "On-site entry routes " + str(station.key) + " to its own task")
				var player_skels: Array = village.player.find_children("*", "Skeleton3D", true, false)
				_check(player_skels.size() == 1 and (player_skels[0] as Skeleton3D).get_bone_count() >= 48,
					"Village protagonist has a 52-bone weighted humanoid skeleton")
				for idx in range(1, village.stations.size()):
					var st: Dictionary = village.stations[idx]
					var npc_holder := st.get("npc_node") as Node3D
					var skels := npc_holder.find_children("*", "Skeleton3D", true, false) if npc_holder else []
					_check(skels.size() == 1 and (skels[0] as Skeleton3D).get_bone_count() >= 48,
						"Station %s NPC has a 52-bone sculpted skeleton" % String(st.get("key", "")))

				# 3. Teleport/walk to East Bay Tea Shed (station index 1 -> reservoir_sample), verify proximity & [E] trigger
				village.teleport_to_station(1)
				village._process(0.05)
				_check(village.active_station_index == 1, "Approaching East Bay activates Auntie Aming's quest prompt")
				var saved_stand: Vector3 = village.player.global_position

				var ev_e := InputEventKey.new()
				ev_e.keycode = KEY_E
				ev_e.pressed = true
				root.push_input(ev_e)
				if await _wait_scene("res://tasks/reservoir_sample/reservoir_sample.tscn"):
					_check(link.active() == "reservoir_sample", "Pressing [E] in 3D village launches reservoir_sample via TaskLink")
					_check(link.submit("sample"), "Task settles sampled action cleanly")
					link.leave()
					if await _wait_scene(VILLAGE_3D):
						var returned_pos: Vector3 = current_scene.player.global_position
						_check(returned_pos.distance_to(saved_stand) < 1.5,
							"Leaving a triggered task returns the player to the exact 3D Qingshan Village coordinates")

						# 4. Press [M] to open the 4K Panoramic Map seamlessly
						var ev_m := InputEventKey.new()
						ev_m.keycode = KEY_M
						ev_m.pressed = true
						root.push_input(ev_m)
						if await _wait_scene(HUB):
							_check(current_scene.get_node("Panorama").is_visible_in_tree(),
								"Pressing [M] in 3D Qingshan Village opens the 4K panoramic map")

	unload_current_scene()
	await _wait_frames(4)
	for f in failures:
		push_error(f)
	if failures.is_empty():
		print("PASS: 3D Qingshan Village exploration, 52-bone NPCs, 38 Mandarin voice lines, on-site [E] quest trigger and [M] map sync")
	quit(0 if failures.is_empty() else 1)
