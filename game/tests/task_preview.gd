extends SceneTree
## Rehearse one task scene from a prepared save, without touching the real ones:
##   godot --path game --script res://tests/task_preview.gd -- <task> [fixture] [site]
## Fixtures come from the task's own task.json. Leaving the task opens the village
## map, which plays whatever the task settled.

var scratch: DirAccess


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var link = root.get_node("TaskLink")
	var id: String = args[0] if args.size() > 0 else ""
	var fixture: String = args[1] if args.size() > 1 else "fresh"
	var fixtures: Dictionary = link.tasks().get(id, {}).get("fixtures", {})
	if link.resources(id).is_empty() or (fixture != "fresh" and not fixtures.has(fixture)):
		printerr("Expected: <task> [fixture] [site]. Tasks with a scene:")
		for known: String in link.tasks():
			if not link.resources(known).is_empty():
				printerr("  %s  fresh %s" % [known, " ".join(link.tasks()[known].get("fixtures", {}).keys())])
		quit(2)
		return
	scratch = DirAccess.create_temp("upstream-task-preview")
	var folder := scratch.get_current_dir()
	var store = root.get_node("GameStore")
	store.save_path = folder.path_join("campaign.json")
	store.map_save_path = folder.path_join("chapter.json")
	store.meta_path = folder.path_join("meta.json")
	root.get_node("OldVisit").save_path = folder.path_join("visits.json")
	if fixture != "fresh":
		var file := FileAccess.open(store.map_save_path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 1, "map": fixtures[fixture]}))
		file.close()
	link.begin(id, {"site": args[2] if args.size() > 2 else ""})
	change_scene_to_file(link.resources(id)[0])
