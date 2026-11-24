extends Node
## The old-village travel journal is independent of campaign and map-task saves.

const CheckpointFile = preload("res://src/store/checkpoint_file.gd")
const CATALOG := "res://data/old_sites.json"
const FIRST_SITE := "library"

var pending_site := ""
var visited := PackedStringArray()
var last_site := ""
var walk_pose: Dictionary = {}
var save_path := "user://old_qingshan_visits.json":
	set(value):
		save_path = value
		if is_node_ready():
			load_journal()

var _site_ids := PackedStringArray()
var _saved := false

func _ready() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	for site: Dictionary in catalog.sites:
		_site_ids.append(site.id)
	load_journal()


func load_journal() -> void:
	pending_site = ""
	visited.clear()
	last_site = ""
	walk_pose = {}
	_saved = false
	if not FileAccess.file_exists(save_path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(save_path)) != OK or not parser.data is Dictionary:
		return
	var record: Dictionary = parser.data
	if record.get("visited") is Array:
		for id in record.visited:
			if id is String and id in _site_ids and not is_visited(id):
				visited.append(id)
	var last: Variant = record.get("last_site")
	if last is String and last in _site_ids:
		last_site = last
		if not is_visited(last):
			visited.append(last)
		if record.get("walk") is Dictionary:
			walk_pose = record.walk
	elif not visited.is_empty():
		last_site = visited[-1]
	_saved = true


func begin_visit(site_id: String) -> void:
	pending_site = site_id if site_id in _site_ids else ""


func is_visited(id: String) -> bool:
	return id in visited


func should_restore_view(site_id: String) -> bool:
	return site_id.is_empty() and not last_site.is_empty() and not walk_pose.is_empty()


func take_destination() -> String:
	var destination := pending_site if pending_site in _site_ids else last_site
	pending_site = ""
	return destination if destination in _site_ids else FIRST_SITE


func record_stop(site_id: String, pose: Dictionary) -> void:
	if site_id not in _site_ids:
		return
	if _saved and last_site == site_id and walk_pose == pose:
		return
	last_site = site_id
	if not is_visited(site_id):
		visited.append(site_id)
	walk_pose = pose
	_saved = CheckpointFile.write(save_path, {"version": 1, "visited": Array(visited), "last_site": last_site, "walk": walk_pose})
