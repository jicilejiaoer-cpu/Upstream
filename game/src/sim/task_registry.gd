extends RefCounted
## A task registers itself by adding res://tasks/<id>/task.json. Nothing shared is edited.

const ROOT := "res://tasks"

static var _tasks: Dictionary = {}
static var _problems := PackedStringArray()
static var _scanned := false


static func manifests() -> Dictionary:
	if _scanned:
		return _tasks
	_scanned = true
	var ids := DirAccess.get_directories_at(ROOT)
	ids.sort()
	for id in ids:
		var path := "%s/%s/task.json" % [ROOT, id]
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if not data is Dictionary or data.get("id") != id:
			_problems.append("%s: expected a manifest whose id is \"%s\"" % [path, id])
			continue
		_tasks[id] = data
	return _tasks


## Paths in a manifest are either res:// paths or relative to the task's own folder.
static func resolve(id: String, path: String) -> String:
	return path if path.is_empty() or path.begins_with("res://") else "%s/%s/%s" % [ROOT, id, path]


static func rules() -> Dictionary:
	var found := {}
	for id: String in manifests():
		var path := resolve(id, String(_tasks[id].get("rules", "")))
		if path.is_empty():
			continue
		var script := load(path) as Script if ResourceLoader.exists(path) else null
		var record: Variant = script.get_script_constant_map().get("INITIAL_RECORD") if script else null
		if not record is Dictionary or record.get("done") != false:
			_problems.append("%s: rules need INITIAL_RECORD with done = false, available() and apply()" % path)
			continue
		found[id] = script
	return found


static func problems() -> PackedStringArray:
	manifests()
	return _problems
