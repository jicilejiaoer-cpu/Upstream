extends RefCounted
## The first volume uses the original pair of files. Later pairs have private directories.
## The index is published only once the selected pair can be opened.

const Checkpoint = preload("res://src/store/checkpoint_file.gd")
const ChapterMap = preload("res://src/sim/chapter_map.gd")
const FIRST := {"version": 1, "ids": [1], "active": 1}
const MAX_ID := 2147483647

var legacy_map: String
var legacy_visits: String
var folder: String
var index_path: String


func _init(map_path: String, visits_path: String) -> void:
	legacy_map = map_path
	legacy_visits = visits_path
	folder = map_path.get_basename() + ".volumes"
	index_path = folder.path_join("index.json")


func map_path(id: int) -> String:
	return legacy_map if id == 1 else folder.path_join(str(id)).path_join("chapter.json")


func visits_path(id: int) -> String:
	return legacy_visits if id == 1 else folder.path_join(str(id)).path_join("visits.json")


func _read(path: String) -> Dictionary:
	var json := JSON.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file and json.parse(file.get_as_text()) == OK and json.data is Dictionary:
		return json.data
	return {}


func index(discover := true) -> Dictionary:
	if not FileAccess.file_exists(index_path):
		if DirAccess.dir_exists_absolute(index_path) or FileAccess.file_exists(folder):
			return {}
		if DirAccess.dir_exists_absolute(folder):
			# A missing index next to another volume is not a first launch.
			for child in DirAccess.get_directories_at(folder):
				if child.is_valid_int():
					return {}
		return FIRST.duplicate(true)
	var data := _read(index_path)
	if data.get("version") != 1 or not data.get("ids") is Array:
		return {}
	var ids: Array[int] = []
	for item: Variant in data.ids:
		if not _valid_id(item) or (not ids.is_empty() and int(item) <= ids.back()):
			return {}
		ids.append(int(item))
	if ids.is_empty() or ids[0] != 1 or not _valid_id(data.get("active")) or int(data.active) not in ids:
		return {}
	if discover:
		# Each published volume retains its own directory. Concurrent atomic index
		# replacements may change the selected volume but cannot hide the other books.
		for child in DirAccess.get_directories_at(folder):
			var id := child.to_int()
			if id < 2 or id > MAX_ID or str(id) != child or id in ids:
				continue
			if not DirAccess.dir_exists_absolute(_pending(id)) and FileAccess.file_exists(map_path(id)) and FileAccess.file_exists(visits_path(id)):
				ids.append(id)
		ids.sort()
	return {"version": 1, "ids": ids, "active": int(data.active)}


func _pending(id: int) -> String:
	return folder.path_join(str(id)).path_join(".preparing")


func _finish_publication(catalog: Dictionary) -> bool:
	# An interrupted creator may already have committed the pointer. Removing
	# its preparation marker before another selection makes discovery durable.
	for id: int in catalog.ids:
		if id > 1 and DirAccess.dir_exists_absolute(_pending(id)):
			if DirAccess.remove_absolute(_pending(id)) != OK:
				return false
	return true


func _valid_id(value: Variant) -> bool:
	return (value is int or value is float) and value >= 1 and value <= MAX_ID and value == floor(value)


func readable(id: int) -> bool:
	var chapter := map_path(id)
	if FileAccess.file_exists(chapter):
		var data := _read(chapter)
		if data.get("version") != 1 or not data.get("map") is Dictionary:
			return false
	elif id != 1 or DirAccess.dir_exists_absolute(chapter):
		return false
	var visits := visits_path(id)
	if not FileAccess.file_exists(visits):
		return id == 1 and not DirAccess.dir_exists_absolute(visits)
	var journal := _read(visits)
	if journal.get("version", 1) == 1:
		return journal.get("visited") is Array
	return journal.get("version") == 2 and journal.get("has_opened") is bool and journal.get("visited") is Array


func select(id: int) -> bool:
	var catalog := index()
	if catalog.is_empty() or id not in catalog.ids or not readable(id):
		return false
	if int(catalog.active) == id:
		return true
	if not _finish_publication(catalog):
		return false
	catalog.active = id
	return Checkpoint.write(index_path, catalog)


func create() -> int:
	var catalog := index()
	if catalog.is_empty() or not _finish_publication(catalog):
		return 0
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return 0
	# Establish the old selection before writing a new pair. A crash while staging
	# leaves the original index usable. Unlisted directories can be skipped safely.
	if not FileAccess.file_exists(index_path) and not Checkpoint.write(index_path, catalog):
		return 0
	var id := int(catalog.ids.back()) + 1
	while id <= MAX_ID:
		var reserved := DirAccess.make_dir_absolute(folder.path_join(str(id)))
		if reserved == OK:
			break
		if not DirAccess.dir_exists_absolute(folder.path_join(str(id))) and not FileAccess.file_exists(folder.path_join(str(id))):
			return 0
		id += 1
	if id > MAX_ID:
		return 0
	if DirAccess.make_dir_absolute(_pending(id)) != OK:
		DirAccess.remove_absolute(folder.path_join(str(id)))
		return 0
	var opened := {"version": 2, "has_opened": true, "visited": [], "last_site": "", "walk": {}, "task": ""}
	var chapter := {"version": 1, "map": ChapterMap.initial_state()}
	if Checkpoint.write(map_path(id), chapter) and Checkpoint.write(visits_path(id), opened) and readable(id):
		# Re-read before committing so a competing completed creation is preserved.
		catalog = index()
		if not catalog.is_empty():
			catalog.ids.append(id)
			catalog.ids.sort()
			catalog.active = id
			if Checkpoint.write(index_path, catalog):
				DirAccess.remove_absolute(_pending(id))
				return id
	# This attempt exclusively created the directory; old or unlisted volumes
	# never pass through this cleanup.
	for path: String in [map_path(id), visits_path(id)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(_pending(id))
	DirAccess.remove_absolute(folder.path_join(str(id)))
	return 0
