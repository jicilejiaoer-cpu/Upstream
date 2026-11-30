extends Node
## Character voice-over player with manifest lookup, pre-import OGG fallback,
## headless test safety, and smooth BGM ducking.

signal speaking_started(line_id: String, speaker: String)
signal speaking_finished(line_id: String)

const MANIFEST_PATH := "res://data/voice_manifest.json"
const DUCK_DB := -5.0
const DUCK_ATTACK_SEC := 0.22
const DUCK_RELEASE_SEC := 0.35
const PREFADE_FLOOR_DB := -28.0
const DEFAULT_BGM_TARGET_DB := -13.0

var _host: Node = null
var _bgm_player: AudioStreamPlayer = null
var _ducked_player: AudioStreamPlayer = null
var _player: AudioStreamPlayer = null
var _duck_tween: Tween = null

var _manifest_loaded: bool = false
var _lines: Dictionary = {}
var _stream_cache: Dictionary = {}

var _active_line_id: String = ""
var _is_ducked: bool = false
var _bgm_restore_db: float = DEFAULT_BGM_TARGET_DB
var _suppress_finished: bool = false
var _force_audio_in_headless: bool = false


func _ready() -> void:
	_ensure_manifest()
	_ensure_player()


func setup(host: Node, bgm_player: AudioStreamPlayer = null) -> void:
	_host = host
	_ensure_manifest()
	_ensure_player()
	if host != null and get_parent() == null:
		host.add_child(self)
	set_bgm_player(bgm_player)


func set_bgm_player(bgm_player: AudioStreamPlayer) -> void:
	if _bgm_player == bgm_player:
		return
	if _is_ducked and _ducked_player != null and is_instance_valid(_ducked_player) and _ducked_player != bgm_player:
		_restore_bgm(true)
	_bgm_player = bgm_player
	if is_speaking() and _bgm_player != null and is_instance_valid(_bgm_player):
		_duck_bgm()


func play_line(line_id: String) -> float:
	_ensure_manifest()
	_ensure_player()
	if line_id.is_empty() or not _lines.has(line_id):
		stop_line()
		return 0.0

	if _is_headless_blocked():
		return 0.0

	if not _active_line_id.is_empty():
		var previous_id: String = _active_line_id
		_active_line_id = ""
		if _player != null and _player.playing:
			_suppress_finished = true
			_player.stop()
			_suppress_finished = false
		speaking_finished.emit(previous_id)

	var entry: Dictionary = _lines[line_id]
	var res_path: String = String(entry.get("file", ""))
	var speaker: String = String(entry.get("speaker", ""))
	var manifest_duration: float = float(entry.get("duration", 0.0))

	var stream: AudioStream = _load_voice_stream(res_path)
	if stream == null:
		_restore_bgm()
		return 0.0

	_active_line_id = line_id
	_player.stream = stream
	_duck_bgm()
	_player.play(0.0)
	speaking_started.emit(line_id, speaker)

	var stream_len: float = stream.get_length()
	return stream_len if stream_len > 0.0 else manifest_duration


func stop_line() -> void:
	if _player != null and _player.playing:
		_suppress_finished = true
		_player.stop()
		_suppress_finished = false
	_restore_bgm()
	if not _active_line_id.is_empty():
		var ended_id: String = _active_line_id
		_active_line_id = ""
		speaking_finished.emit(ended_id)


func is_speaking() -> bool:
	return not _active_line_id.is_empty() and _player != null and _player.playing


func current_line_id() -> String:
	return _active_line_id


func has_line(line_id: String) -> bool:
	_ensure_manifest()
	return _lines.has(line_id)


func get_line_info(line_id: String) -> Dictionary:
	_ensure_manifest()
	if not _lines.has(line_id):
		return {}
	return (_lines[line_id] as Dictionary).duplicate()


func get_line_duration(line_id: String) -> float:
	_ensure_manifest()
	if not _lines.has(line_id):
		return 0.0
	var entry: Dictionary = _lines[line_id]
	return float(entry.get("duration", 0.0))


func _is_headless_blocked() -> bool:
	return DisplayServer.get_name() == "headless" and not _force_audio_in_headless


func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var raw_json: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	if raw_json.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_json)
	if parsed is Dictionary:
		var root_dict: Dictionary = parsed
		var lines_val: Variant = root_dict.get("lines", {})
		if lines_val is Dictionary:
			_lines = lines_val


func _ensure_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = AudioStreamPlayer.new()
	if AudioServer.get_bus_index("Voice") >= 0:
		_player.bus = &"Voice"
	_player.name = "VoiceStreamPlayer"
	_player.volume_db = 0.0
	_player.finished.connect(_on_player_finished)
	add_child(_player)


func _load_voice_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _stream_cache.has(res_path):
		var cached: Variant = _stream_cache[res_path]
		if cached is AudioStream:
			return cached

	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded

	if stream == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			stream = AudioStreamOggVorbis.load_from_file(abs_path)

	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false

	if stream != null:
		_stream_cache[res_path] = stream
	return stream


func _duck_bgm() -> void:
	if _bgm_player == null or not is_instance_valid(_bgm_player):
		return
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()

	var was_prefade: bool = false
	if not _is_ducked or _ducked_player != _bgm_player:
		if _bgm_player.volume_db <= PREFADE_FLOOR_DB:
			_bgm_restore_db = DEFAULT_BGM_TARGET_DB
			was_prefade = true
		else:
			_bgm_restore_db = _bgm_player.volume_db
		_ducked_player = _bgm_player
		_is_ducked = true

	var target_db: float = _bgm_restore_db + DUCK_DB
	var fade_dur: float = 0.75 if was_prefade else DUCK_ATTACK_SEC
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		_duck_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_duck_tween.tween_property(_bgm_player, "volume_db", target_db, fade_dur)
	else:
		_bgm_player.volume_db = target_db


func _restore_bgm(immediate: bool = false) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null
	if not _is_ducked:
		return
	var target_player: AudioStreamPlayer = _ducked_player
	var restore_db: float = _bgm_restore_db
	_is_ducked = false
	_ducked_player = null
	if target_player == null or not is_instance_valid(target_player):
		return
	if not immediate and is_inside_tree() and DisplayServer.get_name() != "headless":
		_duck_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_duck_tween.tween_property(target_player, "volume_db", restore_db, DUCK_RELEASE_SEC)
	else:
		target_player.volume_db = restore_db


func _on_player_finished() -> void:
	if _suppress_finished:
		return
	_restore_bgm()
	if not _active_line_id.is_empty():
		var ended_id: String = _active_line_id
		_active_line_id = ""
		speaking_finished.emit(ended_id)


func _exit_tree() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null
	if _player != null and is_instance_valid(_player):
		if _player.playing:
			_suppress_finished = true
			_player.stop()
			_suppress_finished = false
		_player.stream = null
	_stream_cache.clear()
	_restore_bgm(true)
	_active_line_id = ""
