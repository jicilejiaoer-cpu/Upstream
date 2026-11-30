extends SceneTree
## The contract between the map and task scenes. Every task package must pass here
## before it merges: godot --headless --path game --script res://tests/task_link_test.gd

const Registry = preload("res://src/sim/task_registry.gd")
const Rules = preload("res://src/sim/chapter_map.gd")
const FieldPacks = preload("res://src/link/field_resource_packs.gd")
const HUB := "res://scenes/ui/village_hub.tscn"
const PROBE := """extends RefCounted
const INITIAL_RECORD := {"score": 0, "choice": "", "done": false}
static func available(state: Dictionary) -> Array:
	return [] if state["tasks"]["probe"]["done"] else ["finish"]
static func apply(tx, _op: String) -> void:
	tx.note("score", int(tx.args.get("score", 0)))
	tx.note("choice", String(tx.args.get("choice", "")))
	tx.cue("probe_finished", {"score": tx.args.get("score", 0)})
	tx.mark("done")
"""

var failures := PackedStringArray()
var scratch: DirAccess
var pack_requests := 0
var pack_response := PackedByteArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	scratch = DirAccess.create_temp("upstream-task-link")
	var folder := scratch.get_current_dir()
	var store = root.get_node("GameStore")
	var journal = root.get_node("OldVisit")
	var preferences = root.get_node("EntryPreferences")
	var link = root.get_node("TaskLink")
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	journal.save_path = folder.path_join("visits.json")
	preferences.save_path = folder.path_join("preferences.json")
	preferences.reduced_motion = true

	_check_packages(link)
	_check_stations(link)
	_check_history(link)
	_check_first_visit_preferences(folder)
	_check_boundary(link)
	_check_settlement()
	await _check_field_packs(link, folder)
	_check_visit(link, journal)
	await _check_map(link, store, preferences)
	_check_volumes(link, store, journal)

	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: task packages, map and scene boundary, typed settlement, visits, ordered feedback and campaign volumes")
	quit(0 if failures.is_empty() else 1)


func _open_device_preferences(path: String) -> Node:
	var preferences: Node = preload("res://src/store/entry_preferences.gd").new()
	preferences.save_path = path
	root.add_child(preferences)
	return preferences


func _check_first_visit_preferences(folder: String) -> void:
	var path := folder.path_join("guide-device.json")
	var master := AudioServer.get_bus_index("Master")
	var saved_db := AudioServer.get_bus_volume_db(master)
	var prefs := _open_device_preferences(path)
	_check(not prefs.first_visit_guide_dismissed and not FileAccess.file_exists(path), "A fresh device can see the guide without writing a settings file")
	prefs.free()

	var legacy := '{"master_volume":0.35,"subtitles_enabled":false,"reduced_motion":true}'
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(legacy)
	file.close()
	prefs = _open_device_preferences(path)
	_check(not prefs.first_visit_guide_dismissed and is_equal_approx(prefs.master_volume, 0.35) and not prefs.subtitles_enabled and prefs.reduced_motion, "Earlier device settings keep their values and default to showing the guide")
	_check(FileAccess.get_file_as_string(path) == legacy, "Opening older settings leaves their original bytes intact")
	prefs.set_first_visit_guide_dismissed(true)
	prefs.free()

	prefs = _open_device_preferences(path)
	_check(prefs.first_visit_guide_dismissed and is_equal_approx(prefs.master_volume, 0.35) and not prefs.subtitles_enabled and prefs.reduced_motion, "Dismissing the guide survives a fresh settings instance alongside the other preferences")
	prefs.set_reduced_motion(false)
	prefs.free()
	prefs = _open_device_preferences(path)
	_check(prefs.first_visit_guide_dismissed and not prefs.reduced_motion, "Saving an unrelated setting preserves guide dismissal")
	prefs.set_first_visit_guide_dismissed(false)
	prefs.free()

	prefs = _open_device_preferences(path)
	_check(not prefs.first_visit_guide_dismissed, "Re-enabling the guide survives the next launch")
	prefs.free()
	AudioServer.set_bus_volume_db(master, saved_db)


func _check_history(link: Node) -> void:
	var manifests: Dictionary = link.tasks()
	manifests["_journal_probe"] = {"publishes_history": {"decision": "choice", "ledger": "raw"}}
	var record := {"done": false, "choice": "protect", "raw": {"balance": 30}, "private": 24}
	var records := {"_journal_probe": record}
	var keys := ["decision", "ledger", "private"]
	_check(link._published_history(records, keys).is_empty(), "An unfinished choice is private")
	record.done = true
	var page: Dictionary = link._published_history(records, keys)
	_check(page == {"decision": "protect"}, "Only requested, published scalar outcomes reach the chronicle")
	page.decision = "change"
	_check(record.choice == "protect" and link._published_history(records, []).is_empty(), "Reading history keeps producer and consumer records isolated")
	manifests.erase("_journal_probe")


func _check_stations(link: Node) -> void:
	var catalog: Dictionary = link.tasks()
	var example := Rules.spring_preview()
	_check(example.spring and example.tokens == 6 and example.tasks == Rules.initial_state().tasks and example.revision == 0, "The read-only spring ledger has example funds and no completed visits")
	var by_station := {}
	for id: String in catalog:
		if not catalog[id].has("exploration_station"):
			continue
		var station := String(catalog[id].exploration_station)
		_check(not station.is_empty() and not by_station.has(station), "Each village station has a unique owner: " + station)
		by_station[station] = id
		_check(link.task_at_station(station) == id, "3D travel selects the declared task: " + id)
	_check(link.task_at_station("").is_empty() and link.task_at_station("unregistered").is_empty(), "Unknown stations cannot launch another task")
	if not by_station.is_empty():
		var station: String = by_station.keys()[0]
		catalog["_duplicate_station_probe"] = {"exploration_station": station}
		_check(link.task_at_station(station).is_empty(), "An ambiguous station never launches an unrelated field")
		catalog.erase("_duplicate_station_probe")


func _check_packages(link: Node) -> void:
	for problem in Registry.problems():
		_check(false, problem)
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_atlas.json"))
	for id: String in link.tasks():
		var task: Dictionary = link.tasks()[id]
		for path in link.resources(id):
			_check(ResourceLoader.exists(path), "%s: missing %s" % [id, path])
		_check(not task.has("preload") or task.has("scene"), "%s: preload needs a scene" % id)
		for site in task.get("sites", []):
			_check(atlas.sites.has(site), "%s: site %s is not on the village atlas" % [id, site])
		if task.has("restored_site"):
			_check(task.restored_site in task.get("sites", []), "%s: restored_site must belong to this task" % id)
		if task.has("map_pin"):
			var pin: Variant = task.get("map_pin")
			_check(pin is Dictionary and task.has("scene"), "%s: map_pin needs a dictionary and a scene" % id)
			if pin is Dictionary:
				var pt: Variant = pin.get("point", [])
				_check(pt is Array and pt.size() >= 2 and float(pt[0]) >= 0.0 and float(pt[0]) <= float(atlas.extent[0]) and float(pt[1]) >= 0.0 and float(pt[1]) <= float(atlas.extent[1]), "%s: map_pin.point must lie inside the village atlas extent" % id)
				var avatar_rel := String(pin.get("avatar", ""))
				var avatar_path := Registry.resolve(id, avatar_rel)
				_check(not avatar_rel.is_empty() and ResourceLoader.exists(avatar_path), "%s: map_pin.avatar missing (%s)" % [id, avatar_rel])
				if ResourceLoader.exists(avatar_path):
					var tex := load(avatar_path) as Texture2D
					_check(tex != null and tex.get_width() <= 512 and tex.get_height() <= 512, "%s: map_pin.avatar must be a Texture2D <= 512x512 (%s)" % [id, avatar_rel])
				_check(not String(pin.get("title", "")).is_empty(), "%s: map_pin.title must not be empty" % id)
				if pin.has("reveal_after"):
					var rev: Variant = pin.get("reveal_after")
					_check(rev is Array, "%s: map_pin.reveal_after must be an array of task IDs" % id)
					if rev is Array:
						for dep_raw: Variant in rev:
							var dep := String(dep_raw)
							_check(dep != id and Rules.RULES.has(dep), "%s: map_pin.reveal_after references invalid task %s" % [id, dep])
				if pin.has("reveal_on_spring"):
					_check(pin.get("reveal_on_spring") is bool, "%s: map_pin.reveal_on_spring must be a bool" % id)
				for obj: Variant in pin.get("objectives", []):
					_check(obj is Dictionary and not String(obj.get("text", "")).is_empty(), "%s: each map_pin objective needs text" % id)
					if obj is Dictionary and obj.has("requires"):
						_check(Rules.RULES.has(String(obj.requires)), "%s: map_pin objective requires unknown task %s" % [id, obj.requires])
		_check_no_duplicate_shared_textures(id)
		for op: String in task.get("requires", {}):
			_check(not task.has("rules") or ("\"%s\"" % op) in FileAccess.get_file_as_string(Registry.resolve(id, task.rules)), "%s: requires holds back \"%s\", an action its rules never offer" % [id, op])
			for other in task.requires[op]:
				_check(Rules.RULES.has(other), "%s: %s requires the unknown task %s" % [id, op, other])
		if not task.has("rules"):
			_check(not task.has("requires") and not task.has("fixtures"), "%s: requires and fixtures need rules" % id)
			continue
		var script: Script = Rules.RULES.get(id)
		if script == null:
			continue
		var record: Dictionary = script.get_script_constant_map()["INITIAL_RECORD"]
		_check(record.get("done") == false, "%s: INITIAL_RECORD must start with done = false" % id)
		for key: String in record:
			_check(typeof(record[key]) in [TYPE_BOOL, TYPE_INT, TYPE_STRING], "%s.%s: records hold flags, whole numbers or text" % [id, key])
		var methods := script.get_script_method_list().map(func(method: Dictionary) -> String: return method.name)
		_check("available" in methods and "apply" in methods, "%s: rules need available() and apply()" % id)
		for name: String in task.get("fixtures", {}):
			var fixture: Dictionary = task.fixtures[name]
			for other: String in fixture.get("tasks", {}):
				var known: Dictionary = Rules.initial_state()["tasks"].get(other, {})
				for key: String in fixture.tasks[other]:
					var actual: Variant = fixture.tasks[other][key]
					var expected_type := typeof(known.get(key))
					var type_ok := typeof(actual) == expected_type or (expected_type == TYPE_INT and actual is float and is_equal_approx(actual, floor(actual)))
					_check(known.has(key) and type_ok, "%s fixture %s: %s.%s is not a saved field" % [id, name, other, key])
			_check(Rules.restore(fixture)["tasks"].has(id), "%s fixture %s must restore" % [id, name])
	_check_map_pin_layout(link, atlas)


func _check_no_duplicate_shared_textures(task_id: String) -> void:
	const FORBIDDEN_DUPES := [
		"sky.webp", "plaster.webp", "roof.webp", "timber.webp", "stoneBlock.webp",
		"normal-plaster.webp", "normal-roof.webp", "normal-timber.webp", "normal-stoneBlock.webp",
	]
	var files: Array[String] = []
	_collect_files("res://tasks/" + task_id, files)
	for path: String in files:
		var base := path.get_file()
		_check(base not in FORBIDDEN_DUPES, "%s: duplicates core shared texture %s; reuse FieldPropKit.qingshan_pbr() or res://assets/textures/qingshan/%s" % [task_id, base, base])


func _collect_files(folder: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		into.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		_collect_files(folder.path_join(child), into)


func _check_map_pin_layout(link: Node, atlas: Dictionary) -> void:
	var plate: Array = atlas.plate
	var extent: Array = atlas.extent
	var to_sheet := func(pt: Array) -> Vector2:
		return Vector2(
			float(plate[0]) + (float(pt[0]) / float(extent[0])) * float(plate[2]),
			float(plate[1]) + (float(pt[1]) / float(extent[1])) * float(plate[3])
		)
	var site_boxes: Array[Dictionary] = []
	for sk: String in atlas.sites:
		var s: Dictionary = atlas.sites[sk]
		var sc: Vector2 = to_sheet.call(s.point)
		var sw := float(s.width)
		var ox := float(s.offset[0])
		var oy := float(s.offset[1])
		site_boxes.append({"name": sk + " landmark", "rect": Rect2(sc.x - sw * 0.42, sc.y - 18.0, sw * 0.84, 36.0)})
		site_boxes.append({"name": sk + " label", "rect": Rect2(sc.x + ox - 38.0, sc.y + oy - 12.0, 76.0, 24.0)})

	# Check pin collisions in both fresh state and late-game all-done+spring state.
	var all_done_tasks := {}
	for id: String in Rules.RULES:
		all_done_tasks[id] = {"done": true}
	var states := [
		{"label": "fresh", "state": Rules.initial_state()},
		{"label": "all_done", "state": {"spring": true, "warmth": 60, "tasks": all_done_tasks}},
	]
	for scenario: Dictionary in states:
		var visible_pins: Array[Dictionary] = link.map_pins(scenario.state)
		var rects: Array[Dictionary] = []
		for pin: Dictionary in visible_pins:
			var sc: Vector2 = to_sheet.call(pin.point)
			var r := Rect2(sc.x - 44.0, sc.y - 92.0, 88.0, 96.0)
			for sb: Dictionary in site_boxes:
				_check(not r.intersects(sb.rect), "map_pin %s (%s) overlaps village %s; pick coordinates from docs/cue-and-map-registry.md" % [pin.id, scenario.label, sb.name])
			for prev: Dictionary in rects:
				_check(not r.grow(-4.0).intersects(prev.rect.grow(-4.0)), "map_pin %s overlaps map_pin %s in %s state; pick non-overlapping coordinates from docs/cue-and-map-registry.md" % [pin.id, prev.id, scenario.label])
			rects.append({"id": pin.id, "rect": r})


## A task scene may talk to TaskLink only. A map may not name a task scene.
func _fetch_pack(_relative: String, _size: int, destination: String, progress: Callable) -> bool:
	pack_requests += 1
	await process_frame
	var file := FileAccess.open(destination, FileAccess.WRITE)
	file.store_buffer(pack_response)
	file.close()
	progress.call(1.0)
	return true


func _join_pack(link: Node, results: Array) -> void:
	results.append(await link.prepare_village_resources())


func _check_field_packs(link: Node, folder: String) -> void:
	var original = link._field_packs
	var manifest := folder.path_join("field.json")
	var cache := folder.path_join("cache")
	link._field_packs = FieldPacks.new(manifest, cache, _fetch_pack)
	_check(await link.prepare_field_resources("old_walk") and await link.prepare_village_resources(), "A full build needs no field downloads")
	var marker := "res://field_pack_contract_probe.txt"
	var source := folder.path_join("marker.txt")
	var file := FileAccess.open(source, FileAccess.WRITE)
	file.store_string("mounted field resources")
	file.close()
	var pack := folder.path_join("source.pck")
	var writer := PCKPacker.new()
	_check(writer.pck_start(pack) == OK and writer.add_file(marker, source) == OK and writer.flush() == OK, "Build a real field pack")
	var bytes := FileAccess.get_file_as_bytes(pack)
	var digest := FileAccess.get_sha256(pack)
	var row := {"file": "packs/field-test.pck", "size": bytes.size(), "sha256": digest}
	var tasks := {"field": row, "village_exhibits": row, "other_size": row.merged({"size": bytes.size() + 1}, true)}
	tasks["bad_hash"] = row.merged({"sha256": "missing"}, true)
	tasks["fractional_size"] = row.merged({"size": 0.5}, true)
	for bad in ["https://elsewhere/field.pck", "//elsewhere/field.pck", "packs/../field.pck", "packs/a%2f.pck", "packs/field.pck?x=1"]:
		tasks[bad] = row.merged({"file": bad}, true)
	file = FileAccess.open(manifest, FileAccess.WRITE)
	var dependencies := {"shared_field": ["field"], "invalid_prerequisite": ["field", "missing"]}
	file.store_string(JSON.stringify({"version": 1, "tasks": tasks, "dependencies": dependencies}))
	file.close()
	link._field_packs = FieldPacks.new(manifest, cache, _fetch_pack)
	for bad: String in tasks:
		if bad not in ["field", "village_exhibits", "other_size"]:
			_check(not await link.prepare_field_resources(bad), "Reject invalid field pack metadata: " + bad)
	_check(await link.prepare_field_resources("bundled") and pack_requests == 0, "Unbundled entries alone may request a pack")
	_check(not await link.prepare_field_resources("invalid_prerequisite") and pack_requests == 0,
			"A missing prerequisite is rejected before any transfer")
	pack_response = bytes.duplicate()
	pack_response[0] ^= 1
	_check(not await link.prepare_field_resources("field") and not FileAccess.file_exists(marker), "Reject a corrupt response before mounting")
	pack_response = bytes
	_check(not await link.prepare_field_resources("other_size") and not FileAccess.file_exists(marker), "Reject a truncated response before mounting")
	var callbacks := []
	var joined := []
	_join_pack.call_deferred(link, joined)
	var mounted: bool = await link.prepare_field_resources("field", func(fraction: float) -> void: callbacks.append(fraction))
	await process_frame
	_check(mounted and joined == [true] and pack_requests == 3, "Concurrent field and exhibit arrivals share a single retry")
	_check(callbacks.front() == 0.0 and callbacks.back() == 1.0 and callbacks.size() > 2,
			"The transition receives transfer progress followed by confirmed mount completion")
	_check(FileAccess.get_file_as_string(marker) == "mounted field resources", "Mounted resources are available at their original paths")
	_check(await link.prepare_village_resources() and not await link.prepare_field_resources("other_size") and pack_requests == 3,
			"Re-entry reuses a verified pack while checking its declared size")
	link._field_packs = FieldPacks.new(manifest, cache, _fetch_pack)
	_check(await link.prepare_field_resources("shared_field") and pack_requests == 3, "A fresh loader mounts the shared field prerequisite from verified disk cache")
	file = FileAccess.open(cache.path_join(digest + ".pck"), FileAccess.WRITE)
	file.store_8(0)
	file.close()
	link._field_packs = FieldPacks.new(manifest, cache, _fetch_pack)
	_check(await link.prepare_field_resources("field") and pack_requests == 4, "A damaged cache entry is replaced by a verified download")
	file = FileAccess.open(manifest, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	link._field_packs = FieldPacks.new(manifest, cache, _fetch_pack)
	_check(not await link.prepare_field_resources("field") and pack_requests == 4, "An unreadable manifest fails without fetching")
	link._field_packs = original


func _check_boundary(link: Node) -> void:
	var to_map := RegEx.create_from_string("\\bOldVisit\\b|GameStore\\.\\w*(map_|_map)\\w*|res://(src|scenes)/ui/(village_hub|field_|chapter_map)")
	var own_exit := RegEx.create_from_string("change_scene_to_(file|packed)|reload_current_scene")
	var task_scripts := {}
	_collect_scripts("res://tasks", task_scripts)
	var named := PackedStringArray(["res://tasks/"])
	for id: String in link.tasks():
		if not link.resources(id).is_empty():
			named.append(link.resources(id)[0])
			_scene_scripts(link.resources(id)[0], task_scripts, {})
	for path: String in task_scripts:
		var source := FileAccess.get_file_as_string(path)
		var found := to_map.search(source)
		_check(found == null, "%s reaches past TaskLink with \"%s\". A task scene uses only TaskLink.entry(), submit(), remember() and leave(). See docs/task-link.md section 3" % [path, found.get_string() if found else ""])
		found = own_exit.search(source)
		_check(found == null, "%s calls %s. A task keeps one scene and returns with TaskLink.leave(). Swap places by showing and hiding nodes" % [path, found.get_string() if found else ""])
	for id: String in Rules.RULES:
		var rules := FileAccess.get_file_as_string(Registry.resolve(id, link.tasks()[id].rules))
		for other: String in link.tasks():
			_check(other == id or ("\"%s\"" % other) not in rules, "tasks/%s rules name the task %s. Rules stay inside their own record. Put the order in task.json as \"requires\": {\"<action>\": [\"%s\"]}" % [id, other, other])
	var map_scripts := {}
	_scene_scripts(HUB, map_scripts, {})
	_scene_scripts("res://scenes/world/qingshan_village.tscn", map_scripts, {})
	var to_store := RegEx.create_from_string("GameStore\\.\\w*(map_|_map)\\w*")
	for path: String in map_scripts:
		var source := FileAccess.get_file_as_string(path)
		for scene in named:
			_check(scene not in source, "%s names a task file: %s. A map asks TaskLink.tasks_at(site) and TaskLink.resources(task) instead. See docs/task-link.md section 4" % [path, scene])
		for id: String in link.tasks():
			_check(("\"%s\"" % id) not in source, "%s names the task %s. A map treats every task alike: look tasks up with TaskLink.tasks_at(site), read snapshot().tasks, and match a cue name in _react()" % [path, id])
		_check(to_store.search(source) == null, "%s reads the chapter save directly. A map uses TaskLink.snapshot() and TaskLink.display_snapshot()" % path)


func _collect_scripts(folder: String, into: Dictionary) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			into[folder.path_join(file)] = true
	for child in DirAccess.get_directories_at(folder):
		_collect_scripts(folder.path_join(child), into)


func _scene_scripts(scene: String, into: Dictionary, seen: Dictionary) -> void:
	seen[scene] = true
	for entry in ResourceLoader.get_dependencies(scene):
		var path: String = entry.split("::")[-1]
		if path.get_extension() == "gd":
			into[path] = true
		elif path.get_extension() == "tscn" and not seen.has(path):
			_scene_scripts(path, into, seen)


func _check_settlement() -> void:
	var probe := GDScript.new()
	probe.source_code = PROBE
	probe.reload()
	Rules.RULES["probe"] = probe
	var sim := {"chapterMap": Rules.initial_state()}
	var events := Rules.settle(sim, "probe", "finish", {"score": 7, "choice": "b"})
	var written := events.map(func(event: Dictionary) -> String: return "%s/%s" % [event.group, event.key])
	_check(written == ["task/score", "task/choice", "cue/probe_finished", "task/done"], "Arguments, typed notes and cues keep the order the rules wrote")
	_check(events[2].after == {"score": 7} and sim.chapterMap.revision == 1, "A cue carries its data inside one saved revision")
	var saved: Dictionary = Rules.restore(JSON.parse_string(JSON.stringify(sim.chapterMap)))
	_check(saved.tasks.probe == {"score": 7, "choice": "b", "done": true} and typeof(saved.tasks.probe.score) == TYPE_INT, "Typed records survive a save file")
	_check(Rules.restore({"tasks": {"probe": {"score": "many", "choice": 3, "done": 1}}}).tasks.probe == {"score": 0, "choice": "", "done": false}, "Fields of the wrong type restore to their defaults")
	_check(not Rules.apply(sim, "probe", "finish", {"score": 9}), "A finished task offers nothing more")
	var wrong := Rules.Settlement.new(sim.chapterMap, "probe")
	wrong.note("score", "seven")
	var stray := Rules.Settlement.new(sim.chapterMap, "probe")
	stray.note("chen_accounts", true)
	_check(not wrong.valid and not stray.valid, "A note of another type or outside the task's own record fails the settlement")
	# Writing into the state behind tx's back, here another task's record, voids the action.
	probe.source_code = PROBE.replace("tx.mark(\"done\")", "tx.mark(\"done\")\n\ttx.state[\"tasks\"][\"chen_accounts\"][\"done\"] = true")
	probe.reload()
	var fresh := {"chapterMap": Rules.initial_state()}
	var show_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var rejected := Rules.settle(fresh, "probe", "finish", {"score": 1})
	Engine.print_error_messages = show_errors
	_check(rejected.is_empty() and fresh.chapterMap == Rules.initial_state(), "Rules that write to tx.state directly settle nothing")
	Rules.RULES.erase("probe")


func _check_visit(link: Node, journal: Node) -> void:
	var settled := [0]
	var closed := []
	link.settled.connect(func() -> void: settled[0] += 1)
	link.left.connect(closed.append)
	_check(not link.begin("nowhere") and link.entry("nowhere").is_empty() and not link.submit("pledge"), "An unknown task has no entry and settles nothing")
	_check(link.tasks_at("market")[0] == "old_walk" and link.tasks_at("nowhere").is_empty(), "A site offers the tasks that have a scene, the default first")
	_check(link.resources("old_walk").size() > 1 and link.resources("old_walk")[0].ends_with("old_qingshan.tscn") and link.resources("nowhere").is_empty(), "The scene leads its preload list")

	# One action waits for another task without either rule script naming the other.
	link.begin("fund_charter", {"home": ""})
	var first: Dictionary = link.entry()
	_check(first.task == "fund_charter" and "pledge" in first.available and "seal" not in first.available and first.progress.tokens == 0, "Entry carries the task, its actions and the values on arrival")
	var pins: Array[Dictionary] = link.map_pins()
	var charter_pin: Dictionary = link.map_pin("fund_charter")
	_check(not pins.is_empty() and charter_pin.get("id") == "fund_charter" and charter_pin.get("badge") == "!", "Manifest map_pins expose pending task pins with exclamation badges")
	var meta: Dictionary = link.task_meta("spring_thunder")
	_check(meta.get("act_name") == "第二幕" and "惊蛰" in String(meta.get("eyebrow", "")) and meta.get("title") == "春雷夜巡", "task_meta derives act, year, and title from manifest without hardcoding IDs")
	var hall_prep_meta: Dictionary = link.task_meta("east_hall_beam", Rules.initial_state())
	var hall_done_meta: Dictionary = link.task_meta("east_hall_beam", {"tasks": {"east_hall_beam": {"beam_repaired": true, "done": true}}})
	_check(hall_prep_meta.get("year_tag") == "回到 2017 年秋" and hall_done_meta.get("year_tag") == "2018 年 6 月",
			"east_hall_beam entry period shows 2017 autumn flashback before repair and 2018 June after repair")
	var school_prep_meta: Dictionary = link.task_meta("nature_school_bell", Rules.initial_state())
	var school_wetland_meta: Dictionary = link.task_meta("nature_school_bell", {"tasks": {"nature_school_bell": {"school_planned": true}}})
	var school_open_meta: Dictionary = link.task_meta("nature_school_bell", {"tasks": {"nature_school_bell": {"school_planned": true, "wetland_built": true}}})
	_check(school_prep_meta.get("year_tag") == "2018 年秋" and school_wetland_meta.get("year_tag") == "2019 年夏" and school_open_meta.get("year_tag") == "2019 年秋",
			"nature_school_bell period transitions cleanly from 2018 autumn to 2019 summer and 2019 autumn")
	var guide: Dictionary = link.act_guide(Rules.initial_state())
	_check(guide.get("act_name") == "第一幕" and int(guide.get("total_in_act", 0)) == 3 and int(guide.get("done_in_act", 0)) == 0 and not String(guide.get("next_pin_id", "")).is_empty(), "act_guide summarizes current act progress and next pending pin")
	_check_primary_entry(link, journal)
	var gallery: Dictionary = link.keepsake_gallery(Rules.initial_state())
	_check(int(gallery.get("total_count", 0)) == 13 and int(gallery.get("unlocked_count", -1)) == 0 and not bool(gallery.get("ending", {}).get("unlocked", true)), "keepsake_gallery exposes all 13 keepsake wall slots and locked ending archive on fresh state")
	# Verify reveal_after and reveal_on_spring pin gating dynamically.
	Registry._tasks["_probe_reveal"] = {
		"id": "_probe_reveal",
		"scene": "res://tasks/fund_charter/fund_charter.tscn",
		"map_pin": {
			"point": [500, 500],
			"avatar": "res://tasks/fund_charter/assets/portraits/wang_kangyun_avatar.webp",
			"title": "探针",
			"reveal_after": ["chen_accounts"],
			"reveal_on_spring": true,
		},
	}
	_check(link.map_pin("_probe_reveal", Rules.initial_state()).is_empty(), "A gated map_pin stays hidden before reveal_after and spring")
	_check(link.map_pin("_probe_reveal", {"spring": false, "tasks": {"chen_accounts": {"done": true}}}).is_empty(), "reveal_on_spring keeps a pin hidden until spring opens")
	_check(link.map_pin("_probe_reveal", {"spring": true, "tasks": {"chen_accounts": {"done": true}}}).get("id") == "_probe_reveal", "A gated map_pin appears once reveal_after tasks are done and spring is open")
	Registry._tasks.erase("_probe_reveal")
	_check(not first.has("state") and not first.progress.has("tasks") and first.done.size() == Rules.RULES.size() and first.done.get("chen_accounts") == false, "Other tasks are visible only as done or not")
	_check(link.submit("pledge") and link.entry().available.is_empty() and link.entry().record.pledged, "The seal is held back by the manifest")
	link.begin("chen_accounts", {"home": ""})
	var before: Dictionary = link.entry()
	_check(link.submit("compensation") and not link.submit("compensation") and link.submit("work_note"), "Each action settles once")
	_check(before.progress.warmth == -1 and link.entry().progress.warmth == 35 and link.entry().done.chen_accounts, "The first entry keeps the original values. A later read is current")
	_check(settled[0] == 3, "Every saved action announces itself once")
	_check(link.display_snapshot().warmth == -1 and link.snapshot().warmth == 35, "The map shows saved changes only as it acknowledges them")
	var order := PackedStringArray()
	while not link.next_feedback().is_empty():
		var event: Dictionary = link.next_feedback()
		order.append("%s.%d/%s" % [event.id, event.index, event.key])
		_check(link.acknowledge(event), "Acknowledge the head of the queue")
	_check(order == PackedStringArray(["fund_charter.0/pledged", "chen_accounts.0/compensation", "chen_accounts.0/work_note", "chen_accounts.1/warmth", "chen_accounts.2/done", "chen_accounts.3/chen_accounts_settled"]), "Feedback keeps submission and rule order")
	_check(link.display_snapshot() == link.snapshot(), "A drained queue shows the saved values")
	link.leave()
	_check(closed == ["chen_accounts"] and link.active().is_empty(), "A hosted task asks its host to close it")
	link.begin("fund_charter", {"home": ""})
	_check(link.entry().available == ["seal"] and link.submit("seal") and link.snapshot().spring and link.snapshot().vetoes == 2 and link.snapshot().tokens == 0, "The held action opens once the other task is done without altering funds")
	link.end()
	while not link.next_feedback().is_empty():
		link.acknowledge(link.next_feedback())

	# The journal belongs to the map. A scene reaches it only through remember().
	var pose := {"x": 311.7, "z": -97.05, "yaw": 0.2, "pitch": 0.0}
	link.begin("old_walk", {"site": "nature", "back": "回到村图"})
	var arrival: Dictionary = link.entry()
	_check(arrival.site == "nature" and arrival.resume.is_empty() and arrival.back == "回到村图" and arrival.available.is_empty(), "A chosen site opens at its own view")
	link.remember("nature", pose)
	_check(journal.last_site == "nature" and journal.last_task == "old_walk" and journal.is_visited("nature"), "A remembered stop reaches the map's journal")
	link.begin("old_walk")
	_check(link.entry().site == "nature" and link.entry().resume == pose, "Entering without a site resumes the last stop")
	link.begin("old_walk", {"site": "lake"})
	_check(link.entry().site == "lake" and link.entry().resume.is_empty(), "Choosing another site ignores the saved pose")
	link.begin("chen_accounts")
	_check(link.entry().site.is_empty() and link.entry().resume.is_empty(), "One task never resumes another task's pose")
	link.end()


func _check_primary_entry(link: Node, journal: Node) -> void:
	var saved_task: String = journal.last_task
	var saved_site: String = journal.last_site
	journal.last_task = ""
	journal.last_site = ""
	var fresh: Dictionary = link.primary_entry(Rules.initial_state())
	_check(fresh.get("mode") == "enter_walk" and String(fresh.get("label", "")).is_empty(), "Fresh state keeps default village entry")

	journal.last_task = "old_walk"
	journal.last_site = "market"
	var walk_resume: Dictionary = link.primary_entry(Rules.initial_state())
	_check(walk_resume.get("mode") == "resume_walk" and "继续·" in String(walk_resume.get("label", "")), "Old village walk without story progress resumes last landmark")

	journal.last_task = "chen_accounts"
	journal.last_site = "market"
	var mid_task: Dictionary = link.primary_entry({"tasks": {"chen_accounts": {"compensation": true}}})
	_check(mid_task.get("mode") == "resume_task" and mid_task.get("task_id") == "chen_accounts" and "继续·" in String(mid_task.get("label", "")), "Unfinished story task shows in-place continue label")

	# Act 2 completed (spring_thunder done at lake) -> Act 3 (east_hall_beam)
	journal.last_task = "spring_thunder"
	journal.last_site = "lake"
	var act2_done := {
		"spring": true,
		"tasks": {
			"chen_accounts": {"done": true},
			"reservoir_sample": {"done": true},
			"fund_charter": {"done": true},
			"shanshui_ledger": {"done": true},
			"spring_thunder": {"done": true},
		},
	}
	var to_act3: Dictionary = link.primary_entry(act2_done)
	_check(to_act3.get("mode") == "next_task" and to_act3.get("task_id") == "east_hall_beam"
			and "前往下一章·破礼堂的新大梁" in String(to_act3.get("label", "")) and bool(to_act3.get("last_task_completed", false)),
			"Finishing Act 2 routes primary entry directly to Act 3 (east_hall_beam) instead of completed spring_thunder")

	# Act 3 mid-act (east_hall_beam done -> nature_school_bell)
	journal.last_task = "east_hall_beam"
	journal.last_site = "library"
	var act3_mid := act2_done.duplicate(true)
	act3_mid.tasks["east_hall_beam"] = {"done": true}
	var mid_act3: Dictionary = link.primary_entry(act3_mid)
	_check(mid_act3.get("mode") == "next_task" and mid_act3.get("task_id") == "nature_school_bell"
			and "前往·废弃小学的上课铃" in String(mid_act3.get("label", "")),
			"Mid-act primary entry points to the next pending quest pin")

	# All 13 tasks completed -> explicitly labeled revisit
	var all_done_tasks := {}
	for id: String in link.tasks():
		if link.tasks()[id].get("map_pin") is Dictionary:
			all_done_tasks[id] = {"done": true}
	journal.last_task = "five_villages_river"
	journal.last_site = "hall"
	var finished: Dictionary = link.primary_entry({"spring": true, "tasks": all_done_tasks})
	_check(finished.get("mode") == "revisit_task" and "回访·" in String(finished.get("label", "")), "Completed campaign labels primary entry explicitly as revisit")

	journal.last_task = saved_task
	journal.last_site = saved_site


func _check_map(link: Node, store: Node, preferences: Node) -> void:
	# Spring is open. Seed startup tokens (issued in Task 4) so investments queue four map changes.
	var funded: Dictionary = store.chapter_map_snapshot()
	funded["tokens"] = 6
	var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": funded}))
	file.close()
	store.begin_chapter_map()
	_check(store.submit_map_task("bamboo", "level_1") and not link.next_feedback().is_empty(), "Changes queue while no map is open")
	link.begin("old_walk", {"site": "lake", "home": HUB})
	link.entry()
	link.leave()
	await scene_changed
	await process_frame
	var hub = current_scene
	_check(hub.scene_file_path == HUB and hub.page == hub.Page.MAP and hub.get_node("Panorama").is_visible_in_tree(), "Leaving a task lands on the open map")
	_check(link.take_return().is_empty() and link.active().is_empty(), "The map collects the return once")
	_check(link.next_feedback().is_empty() and link.display_snapshot().clarity == 45, "With reduced motion the map shows every waiting change at once")

	preferences.reduced_motion = false
	Engine.time_scale = 8.0
	_check(store.submit_map_task("school", "level_1"), "A task settles while the map is open")
	_check(hub._echo != null and link.display_snapshot().tokens == 2 and link.display_snapshot().clarity == 45, "The map plays one change at a time")
	var stop := Time.get_ticks_msec() + 20000
	while (hub._echo != null or not link.next_feedback().is_empty()) and Time.get_ticks_msec() < stop:
		await process_frame
	Engine.time_scale = 1.0
	_check(hub._echo == null and link.display_snapshot() == link.snapshot() and link.snapshot().clarity == 55, "The map catches up with the saved values")
	unload_current_scene()
	# Let the audio mixer release the stopped ambience even on uncapped headless frames.
	for frame in 6:
		await physics_frame


func _check_volumes(link: Node, store: Node, journal: Node) -> void:
	for method in ["volumes", "new_volume", "switch_volume", "configure_volume_storage"]:
		if not link.has_method(method):
			_check(false, "Missing campaign volume method: " + method)
			return
	var original_map: String = store.map_save_path
	var original_journal: String = journal.save_path
	var finished: Dictionary = link.tasks().five_villages_river.fixtures.done
	var file := FileAccess.open(original_map, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "map": finished}, "\t") + "\n  \n")
	file.close()
	var pose := {"x": 1.25, "z": 2.75, "yaw": 0.45}
	journal.record_stop("hall", pose, "five_villages_river")
	file = FileAccess.open(original_journal, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n  \t\n")
	file.close()
	var chapter_bytes := FileAccess.get_file_as_bytes(original_map)
	var journal_bytes := FileAccess.get_file_as_bytes(original_journal)
	_check(link.configure_volume_storage(original_map, original_journal), "Adopt pre-volume files in place")
	store.begin_chapter_map()
	_check_volume_rows(link, [1], 1)
	var first_state: Dictionary = link.snapshot()
	var first_gallery: Dictionary = link.keepsake_gallery()
	_check(first_gallery.ending.tier == "true_upstream" and first_gallery.unlocked_count > 0,
			"The existing ending and keepsakes are available in volume one")
	var loads := [0]
	link.checkpoint_loaded.connect(func() -> void: loads[0] += 1)
	link.remember_map_view("village", {"camera": {"x": 4.0}})
	var view: Dictionary = link.map_view("village")
	view.camera.x = 99.0
	_check(link.map_view("village").camera.x == 4.0, "Changing a returned camera pose leaves the stored map pose intact")
	if not link.new_volume():
		_check(false, "Create the second campaign volume")
		return
	_check_volume_rows(link, [1, 2], 2)
	_check(link.map_view("village").is_empty(), "Opening a different volume clears the transient roaming viewpoint")
	_check(store.map_save_path != original_map and journal.save_path != original_journal,
			"Each volume owns its chapter checkpoint and walking journal")
	_check(link.snapshot() == Rules.initial_state() and journal.has_opened and journal.visited.is_empty()
			and journal.last_task.is_empty() and journal.walk_pose.is_empty(), "The new volume opens on a fresh map")
	var new_gallery: Dictionary = link.keepsake_gallery()
	_check(new_gallery.unlocked_count == 0 and not new_gallery.ending.unlocked, "An unopened chapter grants no inherited keepsakes or ending")
	_check(link.switch_volume(2) and not link.switch_volume(0) and not link.switch_volume(99) and loads[0] == 1,
			"Reselecting the current volume or requesting an unknown one does not reload it")
	link.begin("reservoir_sample", {"home": ""})
	link.entry()
	_check(link.submit("sample"), "Save new progress in the second volume")
	link.remember("lake", {"x": -4.0, "z": 2.0, "yaw": 0.1})
	_check(not link.new_volume() and not link.switch_volume(1) and link.active() == "reservoir_sample",
			"An ongoing visit stays bound to its volume")
	link.end()
	var sampled: Dictionary = link.snapshot()
	var event: Dictionary = link.next_feedback()
	_check(not event.is_empty(), "The second volume has its own pending feedback")
	var staging := original_map.get_basename() + ".volumes/index.json.%d.tmp" % OS.get_process_id()
	if DirAccess.make_dir_absolute(staging) != OK:
		_check(false, "Create the write-failure fixture for the volume index")
		return
	var errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var switched: bool = link.switch_volume(1)
	var created: bool = link.new_volume()
	Engine.print_error_messages = errors
	DirAccess.remove_absolute(staging)
	_check(not switched and not created and loads[0] == 1, "A failed index write cannot move the player to a different volume")
	_check_volume_rows(link, [1, 2], 2)
	_check(link.snapshot() == sampled and journal.last_site == "lake" and link.next_feedback() == event,
			"Failed switches keep the in-memory task state, bookmark and queued feedback")
	_check(link.switch_volume(1) and loads[0] == 2, "Switch back to the original volume")
	_check_volume_rows(link, [1, 2], 1)
	_check(link.snapshot() == first_state and link.keepsake_gallery() == first_gallery and link.next_feedback().is_empty(),
			"Returning restores the sealed ending and choices without displaying the other volume's events")
	_check(journal.last_site == "hall" and journal.last_task == "five_villages_river" and journal.walk_pose == pose,
			"Returning restores the exact original task bookmark")
	_check(FileAccess.get_file_as_bytes(original_map) == chapter_bytes and FileAccess.get_file_as_bytes(original_journal) == journal_bytes,
			"Migration, creating, failing and switching all preserve the original two files byte for byte")
	_check(link.switch_volume(2) and link.snapshot() == sampled and journal.last_task == "reservoir_sample",
			"The new playthrough can itself be resumed")
	file = FileAccess.open(original_map, FileAccess.WRITE)
	file.store_string("{damaged")
	file.close()
	_check(not link.switch_volume(1) and link.snapshot() == sampled
			and FileAccess.get_file_as_string(original_map) == "{damaged", "Refuse an unreadable target without resetting either playthrough")
	var index_path := original_map.get_basename() + ".volumes/index.json"
	file = FileAccess.open(index_path, FileAccess.WRITE)
	file.store_string("{damaged")
	file.close()
	_check(link.volumes().is_empty() and not link.new_volume() and not link.switch_volume(2)
			and FileAccess.get_file_as_string(index_path) == "{damaged", "A damaged catalog cannot be replaced by a fresh one")


func _check_volume_rows(link: Node, ids: Array, selected: int) -> void:
	var listed: Array = []
	var active: Array = []
	for row: Dictionary in link.volumes():
		_check(row.get("id") is int and row.get("active") is bool, "Volume identifiers and selection flags are typed")
		listed.append(row.get("id"))
		if row.get("active", false):
			active.append(row.get("id"))
	listed.sort()
	_check(listed == ids and active == [selected], "The volume list must contain %s with volume %d selected" % [ids, selected])


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
