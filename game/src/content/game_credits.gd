extends RefCounted
## The export carries the repository ledger and the atlas supplies its own attributions.

const PACKED_LEDGER := "res://release/CREDITS.md"
const REPOSITORY_LEDGER := "res://../CREDITS.md"
const FIELD_ATLAS := "res://data/field_atlas.json"


static func ledger() -> String:
	var path := PACKED_LEDGER
	if OS.has_feature("editor") and not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(REPOSITORY_LEDGER)
	return _read_text(path)


static func map_sources() -> Array:
	var text := _read_text(FIELD_ATLAS)
	if text.is_empty():
		return []
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("%s:%d: %s" % [FIELD_ATLAS, json.get_error_line(), json.get_error_message()])
		return []
	if not json.data is Dictionary or not json.data.get("sources") is Array:
		push_error("%s is missing its sources array" % FIELD_ATLAS)
		return []
	return json.data.sources


static func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot read %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return ""
	var content := file.get_as_text()
	if content.is_empty():
		push_error("Empty credits source: %s" % path)
	return content
