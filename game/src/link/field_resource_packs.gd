extends RefCounted
## Mount the content-addressed field pack named by the exported Web manifest.

const MANIFEST := "res://web_field_packs.json"
const CACHE := "user://field-packs"

var _manifest: String
var _cache: String
var _fetch: Callable
var _read := false
var _valid := false
var _tasks: Dictionary = {}
var _dependencies: Dictionary = {}
var _mounted: Dictionary = {}
var _pending: Dictionary = {}
var _streamed_digests: Dictionary = {}
var _file_pattern := RegEx.create_from_string("^packs/[A-Za-z0-9][A-Za-z0-9_.-]*\\.pck\\z")
var _hash_pattern := RegEx.create_from_string("^[0-9a-f]{64}\\z")


class Transfer extends RefCounted:
	signal finished(success: bool)
	var listeners: Array[Callable] = []
	var fraction := 0.0
	var size: int

	func subscribe(callback: Callable) -> void:
		if callback.is_valid():
			if callback not in listeners:
				listeners.append(callback)
			callback.call(fraction)

	func report(value: float) -> void:
		fraction = clampf(value, fraction, 1.0)
		for callback in listeners:
			if callback.is_valid():
				callback.call(fraction)


class BrowserPromise extends RefCounted:
	signal settled(value: Variant)

	func resolve(promise: JavaScriptObject) -> Variant:
		# Keep the bridge callbacks alive until the promise settles.
		var accepted := JavaScriptBridge.create_callback(func(args: Array): settled.emit(args[0]))
		var rejected := JavaScriptBridge.create_callback(func(_args: Array): settled.emit(null))
		promise.then(accepted, rejected)
		return await settled


func _init(manifest_path := MANIFEST, cache_dir := CACHE, fetch := Callable()) -> void:
	_manifest = manifest_path
	_cache = cache_dir
	_fetch = fetch if fetch.is_valid() else _fetch_web


func prepare(task: String, progress := Callable()) -> bool:
	if not _read:
		_read_manifest()
	if not _valid:
		return false
	var required: Variant = _dependencies.get(task, [])
	if not required is Array:
		return false
	var chain: Array = required.duplicate()
	if _tasks.has(task):
		chain.append(task)
	if chain.is_empty():
		if progress.is_valid():
			progress.call(1.0)
		return true
	var total := 0
	for id in chain:
		if not id is String or not _valid_row(_tasks.get(id)):
			return false
		total += int(_tasks[id].size)
	var finished := 0
	for id: String in chain:
		var row: Dictionary = _tasks[id]
		var report := Callable()
		if progress.is_valid():
			report = func(fraction: float) -> void: progress.call((finished + fraction * float(row.size)) / total)
		if not await _mount(row, report):
			return false
		finished += int(row.size)
	return true


func _mount(row: Dictionary, progress: Callable) -> bool:
	var digest: String = row.sha256
	var size := int(row.size)
	if _mounted.has(digest):
		if _mounted[digest] != size:
			return false
		if progress.is_valid():
			progress.call(1.0)
		return true
	if _pending.has(digest):
		var existing: Transfer = _pending[digest]
		if existing.size != size:
			return false
		existing.subscribe(progress)
		return await existing.finished
	var transfer := Transfer.new()
	transfer.size = size
	_pending[digest] = transfer
	transfer.subscribe(progress)
	var success := await _install(row.file, size, digest, transfer)
	_pending.erase(digest)
	if success:
		_mounted[digest] = size
		transfer.report(1.0)
	transfer.finished.emit(success)
	return success


func _read_manifest() -> void:
	_read = true
	if not FileAccess.file_exists(_manifest):
		_valid = true
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_manifest)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if data.get("version") == 1 and data.get("tasks") is Dictionary and data.get("dependencies", {}) is Dictionary:
		_tasks = data.tasks
		_dependencies = data.get("dependencies", {})
		_valid = true


func _valid_row(row: Variant) -> bool:
	if not row is Dictionary:
		return false
	var file: Variant = row.get("file")
	var digest: Variant = row.get("sha256")
	var size: Variant = row.get("size")
	return (file is String and not file.contains("..") and _file_pattern.search(file) != null
			and digest is String and _hash_pattern.search(digest) != null
			and (size is float or size is int) and size > 0 and size == floor(size) and size <= 9007199254740991)


func _verified(path: String, size: int, digest: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() != size:
		return false
	file.close()
	if _streamed_digests.has(path):
		var streamed: String = _streamed_digests[path]
		_streamed_digests.erase(path)
		return streamed == digest
	return FileAccess.get_sha256(path) == digest


func _yield_frame() -> void:
	var loop := Engine.get_main_loop() as SceneTree
	if loop != null and DisplayServer.get_name() != "headless":
		await loop.process_frame


func _install(relative_file: String, size: int, digest: String, transfer: Transfer) -> bool:
	if DirAccess.make_dir_recursive_absolute(_cache) != OK:
		return false
	var path := _cache.path_join(digest + ".pck")
	if _verified(path, size, digest):
		transfer.report(0.96)
		await _yield_frame()
		if ProjectSettings.load_resource_pack(path, false):
			return true
	var part := path + ".part"
	# An interrupted previous session can leave a partial file for this digest.
	if FileAccess.file_exists(part) and DirAccess.remove_absolute(part) != OK:
		return false
	_streamed_digests.erase(part)
	var report := func(value: float) -> void: transfer.report(clampf(value, 0.0, 1.0) * 0.94)
	var fetched: bool = await _fetch.call(relative_file, size, part, report)
	# Verify and atomically rename before yielding a frame so Web IDBFS never syncs a transient .part file.
	if not fetched or not _verified(part, size, digest) or DirAccess.rename_absolute(part, path) != OK:
		_streamed_digests.erase(part)
		if FileAccess.file_exists(part):
			DirAccess.remove_absolute(part)
		return false
	transfer.report(0.98)
	await _yield_frame()
	if ProjectSettings.load_resource_pack(path, false):
		return true
	DirAccess.remove_absolute(path)
	return false


func _fetch_web(relative_file: String, size: int, part: String, report: Callable) -> bool:
	if not OS.has_feature("web"):
		return false
	var window := JavaScriptBridge.get_interface("window")
	var url: JavaScriptObject = JavaScriptBridge.create_object("URL", relative_file, window.location.href)
	var options: JavaScriptObject = JavaScriptBridge.create_object("Object")
	options.mode = "same-origin"
	options.cache = "no-store"
	options.signal = JavaScriptBridge.get_interface("AbortSignal").timeout(120000)
	var pending := BrowserPromise.new()
	var response: Variant = await pending.resolve(window.fetch(url.href, options))
	if response == null or not response.ok or response.body == null:
		return false
	var reader = response.body.getReader()
	var file := FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		reader.cancel()
		return false
	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK:
		reader.cancel()
		return false
	var received := 0
	while true:
		var chunk: Variant = await pending.resolve(reader.read())
		if chunk == null:
			return false
		if chunk.done:
			file.flush()
			if received == size and file.get_error() == OK:
				_streamed_digests[part] = hasher.finish().hex_encode()
				return true
			return false
		var bytes := JavaScriptBridge.js_buffer_to_packed_byte_array(chunk.value)
		received += bytes.size()
		if received > size or not file.store_buffer(bytes):
			reader.cancel()
			return false
		hasher.update(bytes)
		report.call(float(received) / size)
	return false
