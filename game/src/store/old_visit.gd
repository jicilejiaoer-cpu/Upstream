extends Node
## The old-village travel journal is independent of campaign and map-task saves.

const CheckpointFile = preload("res://src/store/checkpoint_file.gd")
const CATALOG := "res://data/old_sites.json"
const FIRST_SITE := "library"
const VERSION := 2

var volume_write_check: Callable
var has_opened := false
var visited := PackedStringArray()
var last_site := ""
var last_task := ""
var walk_pose: Dictionary = {}
var save_path := "user://old_qingshan_visits.json":
	set(value):
		save_path = value
		if is_node_ready():
			load_journal()

var _site_names: Dictionary[String, String] = {}
var _saved_v2 := false

func _ready() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	for site: Dictionary in catalog.sites:
		_site_names[site.id] = site.name
	load_journal()


func load_journal() -> void:
	has_opened = false
	visited = PackedStringArray()
	last_site = ""
	last_task = ""
	walk_pose = {}
	_saved_v2 = false
	if not FileAccess.file_exists(save_path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(save_path)) != OK or not parser.data is Dictionary:
		return
	var record: Dictionary = parser.data
	if record.get("visited") is Array:
		for id in record.visited:
			if id is String and id in _site_names and not is_visited(id):
				visited.append(id)
	var last: Variant = record.get("last_site")
	if last is String and last in _site_names:
		last_site = last
		if not is_visited(last):
			visited.append(last)
		if record.get("walk") is Dictionary:
			walk_pose = record.walk
		if record.get("task") is String:
			last_task = record.task
	elif not visited.is_empty():
		last_site = visited[-1]
	# Older journals only had footsteps. A valid arrival is proof the map was opened.
	var opened: Variant = record.get("has_opened")
	var version: Variant = record.get("version")
	_saved_v2 = (version is float or version is int) and version == VERSION and opened is bool
	has_opened = not visited.is_empty() or (_saved_v2 and opened)


func site_count() -> int:
	return _site_names.size()


func site_name(id: String) -> String:
	return _site_names.get(id, "")


## Opening the cover can save the map before the first village visit.
func mark_opened() -> bool:
	if has_opened and _saved_v2:
		return true
	return _save(visited, last_site, walk_pose, last_task)


## Called after the player confirms. Even a map-only journal can be reopened later.
func start_new_journal() -> bool:
	return _save(PackedStringArray(), "", {}, "")


func is_visited(id: String) -> bool:
	return id in visited


func should_restore_view(site_id: String) -> bool:
	return site_id.is_empty() and not last_site.is_empty() and not walk_pose.is_empty()


## `task` is the task whose scene recorded the stop. Only that task resumes the pose.
func record_stop(site_id: String, pose: Dictionary, task: String = "") -> void:
	if site_id not in _site_names:
		return
	if _saved_v2 and last_site == site_id and walk_pose == pose and last_task == task:
		return
	var stops := visited.duplicate()
	if site_id not in stops:
		stops.append(site_id)
	_save(stops, site_id, pose, task)


func _save(stops: PackedStringArray, last: String, pose: Dictionary, task: String) -> bool:
	if volume_write_check.is_valid() and not volume_write_check.call(save_path):
		return false
	var record := {"version": VERSION, "has_opened": true, "visited": Array(stops), "last_site": last, "walk": pose, "task": task}
	if not CheckpointFile.write(save_path, record):
		return false
	has_opened = true
	visited = stops
	last_site = last
	last_task = task
	walk_pose = pose.duplicate(true)
	_saved_v2 = true
	return true
