class_name FieldDialogueSound
extends Node
## Subtle procedural ink-game UI SFX matching 国风沉浸式游戏对话组件.html:
## - play_hover(): soft descending sine chime (520 -> 380 Hz, 75 ms)
## - play_confirm(): delicate guqin-like harmonic pluck (329.63 + 659.25 Hz, 320 ms)

const SAMPLE_RATE := 22050

var enabled := true
var _hover_player: AudioStreamPlayer
var _confirm_player: AudioStreamPlayer


func _ready() -> void:
	_hover_player = AudioStreamPlayer.new()
	_hover_player.volume_db = -10.0
	_hover_player.stream = _synth_hover()
	add_child(_hover_player)

	_confirm_player = AudioStreamPlayer.new()
	_confirm_player.volume_db = -8.0
	_confirm_player.stream = _synth_confirm()
	add_child(_confirm_player)


func play_hover() -> void:
	if not enabled or DisplayServer.get_name() == "headless":
		return
	if _hover_player and _hover_player.stream:
		_hover_player.play()


func play_confirm() -> void:
	if not enabled or DisplayServer.get_name() == "headless":
		return
	if _confirm_player and _confirm_player.stream:
		_confirm_player.play()


static func _synth_hover() -> AudioStreamWAV:
	var duration := 0.08
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := clampf(t / 0.065, 0.0, 1.0)
		var freq := 520.0 * pow(380.0 / 520.0, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		var attack := clampf(t / 0.010, 0.0, 1.0)
		var decay := exp(-t * 48.0)
		var sample := sin(phase) * attack * decay * 0.28
		var pcm := clampi(int(roundf(sample * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _synth_confirm() -> AudioStreamWAV:
	var duration := 0.34
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var attack := clampf(t / 0.012, 0.0, 1.0)
		var env1 := exp(-t * 11.5)
		var env2 := exp(-t * 15.0)
		# Soft triangle fundamental (E4 = 329.63 Hz) + sine octave (E5 = 659.25 Hz)
		var p1 := fposmod(t * 329.63, 1.0)
		var tri := 1.0 - 4.0 * absf(p1 - 0.5)
		var overtone := sin(TAU * 659.25 * t)
		var sample := (tri * 0.34 * env1 + overtone * 0.14 * env2) * attack
		var pcm := clampi(int(roundf(sample * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
