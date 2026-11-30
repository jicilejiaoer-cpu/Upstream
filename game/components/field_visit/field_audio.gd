class_name FieldAudio
extends RefCounted
## Unified loudness constants, shared sound paths, and headless-safe playback helpers
## so all tasks maintain consistent acoustic levels without duplicating common WAVs.

const AMBIENCE_DB := -16.0
const SFX_DB := -5.0
const SOFT_SFX_DB := -8.0
const FOOTSTEP_DB := -21.0

const AMBIENCE_BAMBOO := "res://assets/field_desk/sound/winter_bamboo.wav"
const SFX_PAPER := "res://assets/field_desk/sound/turn_sheet.wav"
const SFX_STAMP := "res://assets/field_desk/sound/registry_stamp.wav"

static var _footstep_cache: Array[AudioStreamWAV] = []


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func make_player(parent: Node, stream_path: String, volume_db := SFX_DB, player_name := "") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if not player_name.is_empty():
		p.name = player_name
	p.volume_db = volume_db
	p.set_meta(&"base_volume_db", volume_db)
	if ResourceLoader.exists(stream_path):
		p.stream = load(stream_path) as AudioStream
	if parent:
		parent.add_child(p)
	return p


## A location soundtrack uses one Music-bus player so voice ducking also covers clip transitions.
static func make_score(parent: Node, stream_path: String) -> AudioStreamPlayer:
	var score := make_player(parent, stream_path, -13.0, "LocationScore")
	score.bus = OrientalSfxSuite.safe_bus("Music")
	score.add_to_group(&"field_task_score")
	if score.stream is AudioStreamInteractive:
		score.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if score.stream != null and not is_headless():
		score.play()
	return score


static func play_sfx(player: AudioStreamPlayer) -> void:
	if is_headless() or player == null or player.stream == null:
		return
	player.play()


static func _music_active() -> bool:
	var loop := Engine.get_main_loop() as SceneTree
	var music := loop.root.get_node_or_null("FieldMusic") if loop != null else null
	return music != null and music.has_method("is_active") and bool(music.call("is_active"))


static func _balanced_ambience_db(player: AudioStreamPlayer, boost_db := 0.0) -> float:
	if not player.has_meta(&"base_volume_db"):
		player.set_meta(&"base_volume_db", player.volume_db)
	var base := float(player.get_meta(&"base_volume_db")) + boost_db
	if not _music_active():
		return base
	var path := player.stream.resource_path if player.stream != null else ""
	if path == AMBIENCE_BAMBOO:
		return minf(base, AMBIENCE_DB - 12.0)
	return base - 5.0


static func set_ambience_boost(player: AudioStreamPlayer, boost_db := 0.0) -> void:
	if player == null:
		return
	player.volume_db = _balanced_ambience_db(player, boost_db)


static func play_ambience(player: AudioStreamPlayer, boost_db := 0.0) -> void:
	if is_headless() or player == null or player.stream == null:
		return
	player.volume_db = _balanced_ambience_db(player, boost_db)
	if not player.playing:
		player.play()


static func footstep_streams() -> Array[AudioStreamWAV]:
	if _footstep_cache.is_empty():
		for variant in 4:
			_footstep_cache.append(_synth_footstep(variant))
	return _footstep_cache


static func _synth_footstep(variant: int) -> AudioStreamWAV:
	const RATE := 22050
	var dur := 0.068 + float(variant % 2) * 0.008
	var count := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + variant * 97
	var lp := 0.0
	var prev := 0.0
	var body_freq := 112.0 + float(variant) * 11.0
	for i in count:
		var t := float(i) / float(RATE)
		var u := t / dur
		var attack := clampf(t / 0.006, 0.0, 1.0)
		var decay := exp(-t * 44.0)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.62 + white * 0.38
		var grit := (lp - prev * 0.55) * exp(-t * 58.0) * 0.36
		prev = lp
		var thud := sin(TAU * (body_freq * (1.0 - 0.35 * u)) * t) * decay * 0.34
		var sample := clampf((thud + grit) * attack * 0.65, -0.85, 0.85)
		data.encode_s16(i * 2, clampi(int(roundf(sample * 32767.0)), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
