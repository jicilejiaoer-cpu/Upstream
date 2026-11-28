extends Node
## The one surface shared by a map and its task scenes. See docs/task-link.md.
## A map begins a visit and later collects what was saved. A task scene reads its
## entry, submits actions and leaves. Neither side loads the other's scripts.

## A submitted action was saved. Its changes wait in the feedback queue.
signal settled
## Another save slot replaced the values on display.
signal checkpoint_loaded
## A task hosted inside the map asked to close. The host removes it.
signal left(task: String)

const Registry = preload("res://src/sim/task_registry.gd")
const Rules = preload("res://src/sim/chapter_map.gd")
const DEFAULT_ORDER := 100.0

var _visit: Dictionary = {}
var _returned: Dictionary = {}
var _serial := 0


func _ready() -> void:
	GameStore.map_feedback_available.connect(settled.emit)
	GameStore.map_checkpoint_loaded.connect(checkpoint_loaded.emit)


# ---- Map side ----------------------------------------------------------------

func tasks() -> Dictionary:
	return Registry.manifests()


## Enterable tasks registered at a map site. The default entry comes first.
func tasks_at(site: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in tasks():
		if site in tasks()[id].get("sites", []) and ResourceLoader.exists(_scene(id)):
			found.append(id)
	found.sort_custom(func(a: String, b: String) -> bool:
		var first: float = tasks()[a].get("order", DEFAULT_ORDER)
		var second: float = tasks()[b].get("order", DEFAULT_ORDER)
		return first < second or (first == second and a < b))
	return found


## What a map loads before it changes scene: the task scene first, then the
## resources that scene only reaches through its own tables.
func resources(task: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if not _scene(task).is_empty():
		paths.append(_scene(task))
		for extra: String in tasks()[task].get("preload", []):
			paths.append(Registry.resolve(task, extra))
	return paths


## Manifest-declared task pins rendered directly on the panoramic village map.
func map_pins(source_state: Dictionary = {}) -> Array[Dictionary]:
	var snap: Dictionary = display_snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var pins: Array[Dictionary] = []
	for id: String in tasks():
		var manifest: Dictionary = tasks()[id]
		var pin_data: Variant = manifest.get("map_pin")
		if not (pin_data is Dictionary) or not ResourceLoader.exists(_scene(id)):
			continue
		var pin: Dictionary = pin_data
		var point: Variant = pin.get("point", [])
		if not (point is Array) or point.size() < 2:
			continue
		var reveal_after: Variant = pin.get("reveal_after", [])
		if reveal_after is Array and not reveal_after.is_empty():
			var revealed := true
			for dep_raw: Variant in reveal_after:
				var dep := String(dep_raw)
				if not bool(snap.get("tasks", {}).get(dep, {}).get("done", false)):
					revealed = false
					break
			if not revealed:
				continue
		if bool(pin.get("reveal_on_spring", false)) and not bool(snap.get("spring", false)):
			continue
		var record: Dictionary = snap.get("tasks", {}).get(id, {}).duplicate(true)
		var done := bool(record.get("done", false))
		var avail: Array = Rules.available(snap, id) if Rules.RULES.has(id) else []
		var objectives: Array[Dictionary] = []
		for raw_obj: Variant in pin.get("objectives", []):
			if not (raw_obj is Dictionary):
				continue
			var obj: Dictionary = raw_obj
			var met := false
			if obj.has("key"):
				met = bool(record.get(String(obj["key"]), false))
			elif obj.has("requires"):
				var dep := String(obj["requires"])
				met = bool(snap.get("tasks", {}).get(dep, {}).get("done", false))
			objectives.append({
				"text": String(obj.get("text", "")),
				"done": met,
			})
		var started := false
		for key: String in record:
			var val: Variant = record[key]
			if key != "done" and ((val is bool and val) or (val is int and val > 0) or (val is String and not val.is_empty())):
				started = true
				break
		var status := "done" if done else ("active" if not avail.is_empty() else "waiting")
		if not done and String(record.get("stance", "")) == "refused":
			status = "refused"
		elif not done and not started and not avail.is_empty():
			status = "new"
		var badge := "✓" if done else ("…" if status == "waiting" else "!")
		var avatar_rel := String(pin.get("avatar", ""))
		var avatar_path := Registry.resolve(id, avatar_rel) if not avatar_rel.is_empty() else ""
		var action_label := String(pin.get("revisit_label", "回访现场")) if done else (String(pin.get("resume_label", "继续走访")) if started else String(pin.get("enter_label", "前往现场")))
		var note := ""
		if status == "refused":
			note = String(pin.get("refused_note", ""))
		elif status == "waiting":
			var advice: Variant = manifest.get("advice")
			if advice is Dictionary:
				note = String(advice.get("text", ""))
		pins.append({
			"id": id,
			"order": float(manifest.get("order", DEFAULT_ORDER)),
			"point": [float(point[0]), float(point[1])],
			"avatar": avatar_path,
			"title": String(pin.get("title", manifest.get("name", id))),
			"subtitle": String(pin.get("subtitle", "")),
			"who": String(pin.get("who", "")),
			"place": String(pin.get("place", manifest.get("place", ""))),
			"summary": String(pin.get("summary", manifest.get("brief", ""))),
			"objectives": objectives,
			"status": status,
			"badge": badge,
			"done": done,
			"available": avail,
			"record": record,
			"action_label": action_label,
			"note": note,
		})
	pins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.order < b.order or (a.order == b.order and String(a.id) < String(b.id)))
	return pins


func map_pin(task: String, source_state: Dictionary = {}) -> Dictionary:
	for pin: Dictionary in map_pins(source_state):
		if pin.id == task:
			return pin
	return {}


## Call just before showing the task scene. `site` is the place that was chosen,
## `home` the scene to return to (empty when the map keeps hosting the task) and
## `back` the caption for the task's return button.
func begin(task: String, options: Dictionary = {}) -> bool:
	if not tasks().has(task):
		return false
	var site := String(options.get("site", ""))
	_serial += 1
	_visit = {
		"task": task, "serial": _serial,
		"site": site if site in tasks()[task].get("sites", []) else "",
		"home": String(options.get("home", ProjectSettings.get_setting("application/run/main_scene"))),
		"back": String(options.get("back", "")),
	}
	return true


## Drop a visit that never reached its scene, or close a hosted one.
func end() -> void:
	_visit = {}


## The task on stage, or "" between visits.
func active() -> String:
	return "" if _visit.is_empty() or _visit.has("left") else String(_visit["task"])


## After a task scene changes back to the map: which task and site it came from.
## Empty on a fresh launch. Reading it clears it.
func take_return() -> Dictionary:
	var visit := _returned
	_returned = {}
	return visit


## Saved values, including changes whose animation has not played.
func snapshot() -> Dictionary:
	return GameStore.field_map_snapshot()


## Values as far as the map has shown them. Advances with acknowledge().
func display_snapshot() -> Dictionary:
	return snapshot() if GameStore.next_map_feedback().is_empty() else GameStore.map_display_snapshot()


func next_feedback() -> Dictionary:
	return GameStore.next_map_feedback()


func acknowledge(event: Dictionary) -> bool:
	return GameStore.acknowledge_map_feedback(event["revision"], event["index"])


# ---- Task side ---------------------------------------------------------------

## Everything a task scene is given. `standalone_task` names the task to assume
## when the scene is opened directly from the editor or a test.
func entry(standalone_task: String = "") -> Dictionary:
	if active().is_empty() and not begin(standalone_task):
		return {}
	var task: String = _visit["task"]
	if not _visit.has("resume"):
		_arrive(task)
	var read: Dictionary = GameStore.read_map_task(task)
	var progress: Dictionary = read["state"] if read.has("state") else snapshot()
	var done := {}
	for id: String in progress["tasks"]:
		done[id] = progress["tasks"][id].get("done", false)
	var record: Dictionary = progress["tasks"].get(task, {})
	var history := _published_history(progress["tasks"], tasks().get(task, {}).get("reads_history", []))
	progress.erase("tasks")
	return {
		"task": task, "site": _visit["site"], "resume": _visit["resume"], "back": _visit["back"],
		"progress": progress, "record": record, "done": done, "available": read.get("available", []), "history": history,
	}


## Only completed tasks can publish named scalar outcomes to a later chronicle.
func _published_history(records: Dictionary, requested: Array) -> Dictionary:
	var history := {}
	if requested.is_empty():
		return history
	for id: String in records:
		var record: Dictionary = records[id]
		if not record.get("done", false):
			continue
		var published: Dictionary = tasks().get(id, {}).get("publishes_history", {})
		for key: String in published:
			if key in requested:
				var value: Variant = record.get(published[key])
				if value is String or value is int or value is bool:
					history[key] = value
	return history


## Settle one action through this task's rules. True only once it is saved.
func submit(op: String, args: Dictionary = {}) -> bool:
	return not active().is_empty() and GameStore.submit_map_task(_visit["task"], op, args)


## Record where the player stands so that the map can stamp the site and a later
## visit can resume there.
func remember(site: String, pose: Dictionary = {}) -> void:
	if not _visit.is_empty():
		OldVisit.record_stop(site, pose, _visit["task"])


## Return to whichever map opened this task.
func leave() -> void:
	if active().is_empty():
		return
	var home: String = _visit["home"]
	if home.is_empty():
		var task: String = _visit["task"]
		_visit = {}
		left.emit(task)
		return
	# The scene may still remember its last stop while it exits.
	_visit["left"] = true
	_returned = {"task": _visit["task"], "site": _visit["site"]}
	if get_tree().change_scene_to_file(home) != OK:
		_returned = {}
		_visit.erase("left")


func _scene(task: String) -> String:
	return Registry.resolve(task, String(tasks().get(task, {}).get("scene", "")))


func _arrive(task: String) -> void:
	_visit["resume"] = {}
	# With no site chosen, continue where this task last stopped.
	if _visit["site"].is_empty() and OldVisit.last_task in ["", task] and OldVisit.last_site in tasks()[task].get("sites", []):
		_visit["site"] = OldVisit.last_site
		_visit["resume"] = OldVisit.walk_pose.duplicate(true)
	var stage := get_tree().current_scene
	if stage:
		stage.tree_exited.connect(_drop.bind(_visit["serial"]), CONNECT_ONE_SHOT)


func _drop(serial: int) -> void:
	if _visit.get("serial") == serial:
		_visit = {}
