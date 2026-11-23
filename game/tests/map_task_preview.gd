extends SceneTree
## Standalone fieldwork rehearsal. All checkpoint files live in a temporary directory.

const IDS := ["chen_accounts", "reservoir_sample", "fund_charter"]
const CASES := ["fresh", "partial", "ready", "done"]
var scratch: DirAccess


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in IDS or args[1] not in CASES:
		printerr("Expected: <chen_accounts|reservoir_sample|fund_charter> <fresh|partial|ready|done>")
		quit(2)
		return
	scratch = DirAccess.create_temp("upstream-task-preview")
	if not scratch:
		quit(1)
		return
	var store = root.get_node("GameStore")
	store.map_save_path = scratch.get_current_dir().path_join("chapter.json")
	store.begin_chapter_map()
	var id := args[0]
	var stage := args[1]
	if stage != "fresh":
		match id:
			"chen_accounts":
				store.submit_map_task(id, "compensation")
				if stage == "done":
					store.submit_map_task(id, "work_note")
			"reservoir_sample":
				store.submit_map_task(id, "sample")
				if stage == "done":
					store.submit_map_task(id, "file_record")
			"fund_charter":
				store.submit_map_task(id, "pledge")
				if stage in ["ready", "done"]:
					store.submit_map_task("chen_accounts", "compensation")
					store.submit_map_task("chen_accounts", "work_note")
				if stage == "done":
					store.submit_map_task(id, "seal")
	# Fixture preparation is already in the past when the fieldwork rehearsal begins.
	var event: Dictionary = store.next_map_feedback()
	while not event.is_empty():
		store.acknowledge_map_feedback(event["revision"], event["index"])
		event = store.next_map_feedback()
	var map = load("res://scenes/ui/chapter_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	if map.spring_view:
		map.hud.toggle.pressed.emit()
	for i in map.pins.marks.size():
		if map.pins.marks[i]["id"] == id:
			map.pins.buttons[i].pressed.emit()
			return
