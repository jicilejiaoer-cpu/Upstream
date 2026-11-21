extends Node
## Procedural layered ambient & pentatonic Chinese folk music mixer per docs/spec.md (T15).
## Remains completely silent until unlock_and_start() is invoked after user clicks Start.

const SAMPLE_RATE: int = 22050
const LOOP_SEC: float = 8.0
const FADE_SEC: float = 2.0
const SILENT_DB: float = -64.0

var _started: bool = false
var _layers: Dictionary = {}
var _target_db: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	GameStore.world_view_changed.connect(_on_world_view_changed)
	GameStore.phase_changed.connect(_on_phase_changed)
	GameStore.mute_changed.connect(_on_mute_changed)
	GameStore.sfx_requested.connect(play_sfx)


func unlock_and_start() -> void:
	if _started:
		return
	_started = true
	if DisplayServer.get_name() == "headless":
		return
	_build_layers()
	_build_sfx()
	_on_mute_changed(GameStore.muted)
	_apply_mix(GameStore.world_view(), GameStore.phase)


func play_sfx(kind: String) -> void:
	if not _started or GameStore.muted or DisplayServer.get_name() == "headless":
		return
	if _sfx_streams.has(kind):
		_sfx_player.stream = _sfx_streams[kind]
		_sfx_player.volume_db = -6.0
		_sfx_player.play()


func _on_mute_changed(is_muted: bool) -> void:
	AudioServer.set_bus_mute(0, is_muted)


func _on_phase_changed(phase: int) -> void:
	if phase != GameStore.Phase.BOOT and phase != GameStore.Phase.TITLE and GameStore.audio_unlocked and not _started:
		unlock_and_start()
	if _started:
		_apply_mix(GameStore.world_view(), phase)


func _on_world_view_changed(view: Dictionary) -> void:
	if _started:
		_apply_mix(view, GameStore.phase)


func _apply_mix(view: Dictionary, phase: int) -> void:
	if _layers.is_empty():
		return
	var in_title := (phase == GameStore.Phase.BOOT or phase == GameStore.Phase.TITLE)
	var in_prologue := (phase == GameStore.Phase.PROLOGUE)
	var in_night := bool(view.get("night", false)) or phase == GameStore.Phase.INTERLUDE
	var c: float = float(view.get("c", 60.0))
	var k: float = clampf((c - 15.0) / 60.0, 0.0, 1.0)
	var avg_h: float = float(view.get("avgHorizon", 1.5))
	var w_class: int = int(view.get("waterClass", 4))
	var frogs: int = int(view.get("frogLayers", 0))

	if in_title:
		for name: String in _layers:
			_fade_layer(name, SILENT_DB)
		return

	_fade_layer("wind", -18.0 if not in_night else -22.0)
	_fade_layer("rain", -14.0 if (in_prologue or in_night) else SILENT_DB)
	_fade_layer("creek_muffled", lerpf(-34.0, -16.0, k) if not in_night else -26.0)
	_fade_layer("creek_bright", lerpf(-16.0, -40.0, k) if not in_night else SILENT_DB)
	_fade_layer("guqin", -16.0 if not in_prologue else -20.0)
	_fade_layer("flute", -17.0 if (not in_prologue and not in_night and avg_h >= 2.0) else SILENT_DB)
	_fade_layer("strings", -19.0 if (not in_prologue and not in_night and w_class <= 2) else SILENT_DB)
	_fade_layer("frogs_1", -21.0 if (not in_prologue and frogs >= 1) else SILENT_DB)
	_fade_layer("frogs_2", -23.0 if (not in_prologue and frogs >= 2) else SILENT_DB)
	_fade_layer("frogs_3", -24.0 if (not in_prologue and frogs >= 3) else SILENT_DB)
	_fade_layer("crickets", -17.0 if in_night else SILENT_DB)


func _fade_layer(layer_name: String, db: float) -> void:
	if not _layers.has(layer_name):
		return
	if is_equal_approx(float(_target_db.get(layer_name, SILENT_DB)), db):
		return
	_target_db[layer_name] = db
	var player: AudioStreamPlayer = _layers[layer_name]
	var tw := create_tween()
	tw.tween_property(player, "volume_db", db, FADE_SEC)


func _build_layers() -> void:
	var specs := {
		"wind": _gen_wind(),
		"rain": _gen_rain(),
		"creek_muffled": _gen_creek(false),
		"creek_bright": _gen_creek(true),
		"guqin": _gen_guqin(),
		"flute": _gen_flute(),
		"strings": _gen_strings(),
		"frogs_1": _gen_frogs(290.0, 1.7),
		"frogs_2": _gen_frogs(395.0, 2.3),
		"frogs_3": _gen_frogs(510.0, 1.3),
		"crickets": _gen_crickets(),
	}
	for layer_name: String in specs:
		var player := AudioStreamPlayer.new()
		player.stream = specs[layer_name]
		player.volume_db = SILENT_DB
		add_child(player)
		player.play()
		_layers[layer_name] = player
		_target_db[layer_name] = SILENT_DB


func _build_sfx() -> void:
	_sfx_streams["knock"] = _gen_knock()
	_sfx_streams["seal"] = _gen_seal()
	_sfx_streams["card_flip"] = _gen_paper(0.22, 1800.0)
	_sfx_streams["paper"] = _gen_paper(0.16, 2400.0)
	_sfx_streams["splash"] = _gen_splash()
	_sfx_streams["chime"] = _gen_chime()
	_sfx_streams["gong"] = _gen_market_gong()


func _gen_market_gong() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE * 1.25))
	for i in samples.size():
		var t := i / float(SAMPLE_RATE)
		var rim := sin(TAU * 475 * t) * exp(-5 * t) + 0.46 * sin(TAU * 707 * t) * exp(-8 * t)
		var bronze := sin(TAU * 189 * t + 0.28 * sin(TAU * 6 * t)) * exp(-3.5 * t)
		samples[i] = minf(1.0, t * 160) * (0.42 * bronze + 0.24 * rim)
	return _make_wav(samples, false)


func _make_wav(samples: PackedFloat32Array, loop: bool = true) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _gen_wind() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var sway := 0.55 + 0.45 * sin(TAU * t / LOOP_SEC)
		lp = lp * 0.96 + rng.randf_range(-1.0, 1.0) * 0.04
		out[i] = lp * 0.55 * sway
	return _make_wav(out, true)


func _gen_rain() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for i in n:
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.68 + white * 0.32
		out[i] = (white * 0.25 + lp * 0.45) * 0.25
	return _make_wav(out, true)


func _gen_creek(bright: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var prev: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 303 if bright else 304
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var mod := 0.72 + 0.28 * sin(TAU * 2.0 * t / LOOP_SEC + sin(TAU * 5.0 * t / LOOP_SEC) * 0.4)
		var white := rng.randf_range(-1.0, 1.0)
		if bright:
			lp = lp * 0.72 + white * 0.28
			var hp := lp - prev * 0.75
			prev = lp
			out[i] = hp * 0.35 * mod + sin(TAU * 720.0 * t + sin(TAU * 4.0 * t) * 4.0) * 0.015 * mod
		else:
			lp = lp * 0.93 + white * 0.07
			out[i] = lp * 0.50 * mod
	return _make_wav(out, true)


func _gen_guqin() -> AudioStreamWAV:
	# D-major pentatonic drone + gentle periodic harmonic plucks (D3, A3, D4, E4)
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var plucks := [[0.0, 146.83], [2.0, 220.0], [4.0, 293.66], [6.0, 329.63]]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var val: float = sin(TAU * 146.83 * t) * 0.09 + sin(TAU * 220.0 * t) * 0.045
		for p in plucks:
			var dt := fposmod(t - float(p[0]), LOOP_SEC)
			var env := exp(-dt * 1.45) * minf(1.0, dt * 60.0)
			var f: float = float(p[1])
			val += (sin(TAU * f * dt) + 0.35 * sin(TAU * f * 2.0 * dt) + 0.12 * sin(TAU * f * 3.0 * dt)) * env * 0.14
		out[i] = clampf(val, -0.8, 0.8)
	return _make_wav(out, true)


func _gen_flute() -> AudioStreamWAV:
	# Airy pentatonic bamboo flute phrase (D5, E5, F#5, A5, B5)
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [
		[0.4, 1.5, 587.33],
		[2.1, 1.1, 659.25],
		[3.5, 1.4, 739.99],
		[5.2, 1.8, 880.00],
	]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for note in notes:
			var start: float = float(note[0])
			var dur: float = float(note[1])
			if t >= start and t < start + dur:
				var u := (t - start) / dur
				var env := sin(PI * u) * minf(1.0, u * 6.0)
				var vib := 1.0 + 0.004 * sin(TAU * 5.2 * t)
				var f: float = float(note[2]) * vib
				val += (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.18) * env * 0.16
		out[i] = val
	return _make_wav(out, true)


func _gen_strings() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs := [293.66, 369.99, 440.0, 587.33]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var swell := 0.65 + 0.35 * sin(TAU * t / LOOP_SEC)
		var val: float = 0.0
		for f: float in freqs:
			val += sin(TAU * f * t) * 0.065 + sin(TAU * (f * 1.003) * t) * 0.04
		out[i] = val * swell
	return _make_wav(out, true)


func _gen_frogs(base_freq: float, period: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var cycle := fposmod(t, period)
		var val: float = 0.0
		if cycle < 0.18:
			var env := sin(PI * cycle / 0.18) * (0.5 + 0.5 * sin(TAU * 36.0 * cycle))
			val = sin(TAU * (base_freq + 80.0 * cycle) * cycle) * env * 0.18
		out[i] = val
	return _make_wav(out, true)


func _gen_crickets() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := maxf(0.0, sin(TAU * 2.5 * t)) * maxf(0.0, sin(TAU * 28.0 * t))
		out[i] = sin(TAU * 4250.0 * t) * pulse * 0.075
	return _make_wav(out, true)


func _gen_knock() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for hit in [0.0, 0.19]:
			var dt := t - float(hit)
			if dt >= 0.0 and dt < 0.12:
				var env := exp(-dt * 42.0)
				val += (sin(TAU * 165.0 * dt) + 0.5 * sin(TAU * 310.0 * dt)) * env * 0.45
		out[i] = clampf(val, -0.9, 0.9)
	return _make_wav(out, false)


func _gen_seal() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 24.0)
		out[i] = (sin(TAU * 95.0 * t) * 0.55 + sin(TAU * 210.0 * t) * 0.25) * env
	return _make_wav(out, false)


func _gen_paper(dur: float, tone: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tone)
	var prev: float = 0.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * t / dur) * exp(-t * 4.5)
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev * 0.8
		prev = w
		out[i] = hp * env * 0.24
	return _make_wav(out, false)


func _gen_splash() -> AudioStreamWAV:
	var dur := 0.45
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 8.0)
		var drop := sin(TAU * (380.0 + 950.0 * t) * t) * exp(-t * 16.0) * 0.35
		out[i] = clampf(drop + rng.randf_range(-1.0, 1.0) * env * 0.14, -0.9, 0.9)
	return _make_wav(out, false)


func _gen_chime() -> AudioStreamWAV:
	var dur := 0.85
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 4.2) * minf(1.0, t * 80.0)
		out[i] = (sin(TAU * 587.33 * t) * 0.28 + sin(TAU * 880.0 * t) * 0.18 + sin(TAU * 1174.66 * t) * 0.10) * env
	return _make_wav(out, false)
