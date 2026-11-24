extends RefCounted
## Replace a complete JSON checkpoint only after the temporary file has been written.

static func write(path: String, payload: Dictionary) -> bool:
	var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not open checkpoint: " + error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(payload, "", true, true))
	f.flush()
	var error := f.get_error()
	f.close()
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(path))
	if error != OK:
		push_error("Could not write checkpoint: " + error_string(error))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	return error == OK
