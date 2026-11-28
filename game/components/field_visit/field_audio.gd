class_name FieldAudio
extends RefCounted
## Unified loudness constants, shared sound paths, and headless-safe playback helpers
## so all tasks maintain consistent acoustic levels without duplicating common WAVs.

const AMBIENCE_DB := -16.0
const SFX_DB := -5.0
const SOFT_SFX_DB := -8.0

const AMBIENCE_BAMBOO := "res://assets/field_desk/sound/winter_bamboo.wav"
const SFX_PAPER := "res://assets/field_desk/sound/turn_sheet.wav"
const SFX_STAMP := "res://assets/field_desk/sound/registry_stamp.wav"


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func make_player(parent: Node, stream_path: String, volume_db := SFX_DB, player_name := "") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if not player_name.is_empty():
		p.name = player_name
	p.volume_db = volume_db
	if ResourceLoader.exists(stream_path):
		p.stream = load(stream_path) as AudioStream
	if parent:
		parent.add_child(p)
	return p


static func play_sfx(player: AudioStreamPlayer) -> void:
	if is_headless() or player == null or player.stream == null:
		return
	player.play()


static func play_ambience(player: AudioStreamPlayer) -> void:
	if is_headless() or player == null or player.stream == null:
		return
	if not player.playing:
		player.play()
