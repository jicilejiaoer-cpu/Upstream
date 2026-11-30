extends Node
## Global cross-scene seasonal pentatonic folk soundscape (Autoload: FieldMusic).
## Synthesizes zero-footprint procedural Chinese folk & ecological layers in a
## background worker thread, cross-fades across clarity/warmth/spring states,
## and applies gentle ducking when entering tasks or opening dialogue.

const SAMPLE_RATE := 22050
const LOOP_SEC := 12.0
const FADE_SEC := 1.8
const FAST_FADE_SEC := 0.35
const SILENT_DB := -64.0
const LAYER_ORDER: Array[String] = [
	"wind",
	"creek_muffled",
	"guqin",
	"creek_bright",
	"flute",
	"strings",
	"frogs_1",
	"frogs_2",
	"frogs_3",
	"rain",
	"crickets",
]

var context := "cover"
var mood := "daylight"
var dialogue_duck := false
var current_snapshot: Dictionary = {}
var layer_targets: Dictionary = {}
var effective_duck_db := 0.0

var _layers: Dictionary = {}
var _tweens: Dictionary = {}
var _worker: Thread
var _stop_worker := false
var _synth_started := false
var _override_active := false
var _last_scene_path := ""
var _scene_score_playing := false
var _score_poll := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name: String in LAYER_ORDER:
		layer_targets[name] = SILENT_DB
	if TaskLink.settled.is_connected(_on_task_state_changed) == false:
		TaskLink.settled.connect(_on_task_state_changed)
	if TaskLink.checkpoint_loaded.is_connected(_on_task_state_changed) == false:
		TaskLink.checkpoint_loaded.connect(_on_task_state_changed)
	current_snapshot = TaskLink.display_snapshot()
	_sync_scene_context.call_deferred()
	# Browser audio is unlocked by a player gesture. Avoid synthesizing tracks
	# on the single Web thread while the first cover frame is being drawn.
	set_process_input(OS.has_feature("web"))
	if not OS.has_feature("web"):
		_start_synthesis()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed():
			set_process_input(false)
			_start_synthesis()


func _exit_tree() -> void:
	_stop_worker = true
	if _worker != null and _worker.is_started():
		_worker.wait_to_finish()
	_worker = null
	for tw: Variant in _tweens.values():
		if tw is Tween and is_instance_valid(tw):
			(tw as Tween).kill()
	_tweens.clear()
	for player: Variant in _layers.values():
		if player is AudioStreamPlayer and is_instance_valid(player):
			(player as AudioStreamPlayer).stop()
	_layers.clear()


func _process(delta: float) -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var scene_path := tree.current_scene.scene_file_path
	var scene_changed := scene_path != _last_scene_path
	_score_poll += delta
	if not scene_changed and _score_poll < 0.15:
		return
	_score_poll = 0.0
	var playing := _has_location_score(tree.current_scene)
	var score_changed := playing != _scene_score_playing
	_scene_score_playing = playing
	if scene_changed:
		_last_scene_path = scene_path
		_sync_scene_context()
	elif score_changed:
		_apply_mix()


func _has_location_score(scene: Node) -> bool:
	for node in get_tree().get_nodes_in_group(&"field_task_score"):
		if node is AudioStreamPlayer and node.playing and not node.stream_paused and scene.is_ancestor_of(node):
			return true
	return false


func is_active() -> bool:
	return context != "legacy" and DisplayServer.get_name() != "headless"


func set_context(next_context: String, next_mood: String = "") -> void:
	if context == next_context and (next_mood.is_empty() or mood == next_mood):
		return
	context = next_context
	if not next_mood.is_empty():
		mood = next_mood
	_apply_mix()


func set_mood(next_mood: String) -> void:
	if mood == next_mood:
		return
	mood = next_mood
	_apply_mix()


func set_dialogue_duck(active: bool) -> void:
	if dialogue_duck == active:
		return
	dialogue_duck = active
	_apply_mix()


func sync_from_snapshot(snapshot: Dictionary, is_preview := false) -> void:
	_override_active = is_preview
	current_snapshot = snapshot.duplicate(true) if not snapshot.is_empty() else TaskLink.display_snapshot()
	_apply_mix()


func clear_preview() -> void:
	if not _override_active:
		return
	_override_active = false
	current_snapshot = TaskLink.display_snapshot()
	_apply_mix()


func _on_task_state_changed() -> void:
	if _override_active:
		return
	current_snapshot = TaskLink.display_snapshot()
	_apply_mix()


func _sync_scene_context() -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var scene := tree.current_scene
	var path := scene.scene_file_path
	_override_active = false
	dialogue_duck = false
	if path.ends_with("scenes/main.tscn"):
		context = "legacy"
		mood = "daylight"
	elif path.ends_with("web_field_entry.tscn"):
		context = "cover"
		mood = "daylight"
	elif path.ends_with("village_hub.tscn"):
		var page_val: Variant = scene.get("page")
		context = "cover" if (page_val is int and int(page_val) == 0) else "map"
		mood = "daylight"
		current_snapshot = TaskLink.display_snapshot()
	elif path.ends_with("story_theater.tscn") or path.ends_with("asset_gallery.tscn"):
		context = "exhibit"
		mood = "rain_night" if path.ends_with("story_theater.tscn") else "daylight"
		current_snapshot = TaskLink.display_snapshot()
	else:
		context = "task"
		mood = _detect_scene_mood(scene)
		current_snapshot = TaskLink.snapshot()
	_apply_mix()


func _detect_scene_mood(scene: Node) -> String:
	if scene == null:
		return "daylight"
	var stack: Array[Node] = [scene]
	var visited := 0
	while not stack.is_empty() and visited < 220:
		var node: Node = stack.pop_back()
		visited += 1
		var file_path := node.scene_file_path.to_lower()
		var n := String(node.name).to_lower()
		if "rainy_night" in file_path or "rainynight" in n or "rainy_night" in n:
			return "rain_night"
		if "summer_dusk" in file_path or "summerdusk" in n or "summer_dusk" in n:
			return "summer_dusk"
		for child in node.get_children():
			stack.append(child)
	return "daylight"


func compute_layer_targets(snapshot: Dictionary, ctx: String, env_mood: String, dlg_duck: bool) -> Dictionary:
	var out: Dictionary = {}
	for name: String in LAYER_ORDER:
		out[name] = SILENT_DB
	if ctx == "legacy":
		return out

	var clarity := clampf(float(snapshot.get("clarity", 20)), 0.0, 100.0)
	var warmth := float(snapshot.get("warmth", -1))
	var spring := bool(snapshot.get("spring", false))
	var clear_t := clampf((clarity - 20.0) / 66.0, 0.0, 1.0)
	var warm_t := clampf(maxf(0.0, warmth) / 100.0, 0.0, 1.0)
	var is_rain_night := env_mood == "rain_night"
	var is_summer_dusk := env_mood == "summer_dusk"

	var duck := 0.0
	match ctx:
		"cover":
			duck = -6.5
		"task":
			duck = -5.5
		"exhibit":
			duck = -8.5
		_:
			duck = 0.0
	if dlg_duck:
		duck -= 2.5

	if ctx == "cover":
		out["wind"] = -18.5 + duck
		out["creek_muffled"] = lerpf(-22.0, -34.0, clear_t) + duck
		out["guqin"] = -20.5 + duck
		return out

	# Base wind & creek evolution from winter IV-class water to clear spring creek.
	out["wind"] = lerpf(-19.0, -25.5, clear_t) + duck
	out["creek_muffled"] = lerpf(-20.0, -38.0, clear_t) + duck
	if spring or clarity >= 35.0:
		out["creek_bright"] = lerpf(-29.0, -17.0, clear_t) + duck

	# Pentatonic Guqin anchors every season: sparse in winter, warmer as village revives.
	out["guqin"] = lerpf(-17.5, -15.5, warm_t) + duck

	# Bamboo flute enters once spring opens or clarity crosses III-class midpoint.
	if (spring or clarity >= 45.0) and not is_rain_night:
		out["flute"] = lerpf(-23.5, -17.0, clear_t) + duck

	# Folk strings bloom at II/I-class clarity with warming village hearth.
	if clarity >= 61.0 and warmth >= 35.0 and not is_rain_night:
		out["strings"] = lerpf(-25.5, -18.5, warm_t) + duck

	# Three frog chorus layers expand as ecological clarity & warmth mature.
	if clarity >= 61.0 and not is_rain_night:
		out["frogs_1"] = lerpf(-25.0, -20.5, clear_t) + duck
	if clarity >= 72.0 and warmth >= 45.0 and not is_rain_night:
		out["frogs_2"] = -23.0 + duck
	if (clarity >= 86.0 and warmth >= 55.0) or (is_summer_dusk and clarity >= 61.0):
		out["frogs_3"] = -24.0 + duck

	# Rain and summer crickets react to task mood and lush late-game evenings.
	if is_rain_night:
		out["rain"] = -17.5 + duck
		out["crickets"] = -22.5 + duck
	elif is_summer_dusk:
		out["crickets"] = -19.0 + duck
	elif clarity >= 80.0 and warmth >= 65.0:
		out["crickets"] = -23.5 + duck

	return out


func _apply_mix() -> void:
	var targets := compute_layer_targets(current_snapshot, context, mood, dialogue_duck)
	if _scene_score_playing:
		for instrument in ["guqin", "flute", "strings"]:
			targets[instrument] = SILENT_DB
	match context:
		"cover":
			effective_duck_db = -6.5
		"task":
			effective_duck_db = -5.5
		"exhibit":
			effective_duck_db = -8.5
		_:
			effective_duck_db = 0.0
	if dialogue_duck and context != "legacy":
		effective_duck_db -= 2.5

	var fade_time := FAST_FADE_SEC if EntryPreferences.reduced_motion else FADE_SEC
	for name: String in LAYER_ORDER:
		var db := float(targets.get(name, SILENT_DB))
		layer_targets[name] = db
		_fade_layer(name, db, fade_time)


func _fade_layer(layer_name: String, db: float, duration: float) -> void:
	if not _layers.has(layer_name):
		return
	var player: AudioStreamPlayer = _layers[layer_name]
	if not is_instance_valid(player):
		return
	if _tweens.has(layer_name):
		var prev: Variant = _tweens[layer_name]
		if prev is Tween and is_instance_valid(prev):
			(prev as Tween).kill()
	if duration <= 0.01 or DisplayServer.get_name() == "headless":
		player.volume_db = db
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "volume_db", db, duration)
	_tweens[layer_name] = tw


func _start_synthesis() -> void:
	if _synth_started or DisplayServer.get_name() == "headless":
		return
	_synth_started = true
	if OS.has_feature("web"):
		_synth_web_staged.call_deferred()
		return
	_worker = Thread.new()
	var err := _worker.start(_synth_worker_main)
	if err != OK:
		_worker = null
		_synth_web_staged.call_deferred()


func _synth_worker_main() -> void:
	for name: String in LAYER_ORDER:
		if _stop_worker:
			return
		var stream := _generate_layer_stream(name)
		if _stop_worker:
			return
		call_deferred("_attach_layer", name, stream)


func _synth_web_staged() -> void:
	for name: String in LAYER_ORDER:
		if _stop_worker or not is_inside_tree():
			return
		var stream := _generate_layer_stream(name)
		_attach_layer(name, stream)
		await get_tree().process_frame


func _attach_layer(layer_name: String, stream: AudioStreamWAV) -> void:
	if _stop_worker or not is_inside_tree() or stream == null:
		return
	if _layers.has(layer_name):
		return
	var player := AudioStreamPlayer.new()
	player.name = "Layer_" + layer_name
	player.stream = stream
	player.volume_db = SILENT_DB
	add_child(player)
	player.play()
	_layers[layer_name] = player
	var target_db := float(layer_targets.get(layer_name, SILENT_DB))
	if target_db > SILENT_DB + 0.5:
		var fade_time := FAST_FADE_SEC if EntryPreferences.reduced_motion else FADE_SEC
		_fade_layer(layer_name, target_db, fade_time)


static func _generate_layer_stream(layer_name: String) -> AudioStreamWAV:
	match layer_name:
		"wind":
			return _gen_wind()
		"rain":
			return _gen_rain()
		"creek_muffled":
			return _gen_creek(false)
		"creek_bright":
			return _gen_creek(true)
		"guqin":
			return _gen_guqin()
		"flute":
			return _gen_flute()
		"strings":
			return _gen_strings()
		"frogs_1":
			return _gen_frogs(285.0, 2.0, 0.25)
		"frogs_2":
			return _gen_frogs(392.0, 3.0, 1.15)
		"frogs_3":
			return _gen_frogs(515.0, 2.4, 0.70)
		"crickets":
			return _gen_crickets()
	return null


static func _make_loop_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	# Crossfade loop seam over 0.12s so ambient loops stay completely click-free.
	var n := samples.size()
	var xf := mini(int(SAMPLE_RATE * 0.12), n / 6)
	for i in xf:
		var u := float(i) / float(xf)
		var tail_idx := n - xf + i
		var blended := samples[i] * u + samples[tail_idx] * (1.0 - u)
		samples[i] = blended
		samples[tail_idx] = blended

	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


static func _gen_wind() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var sway := 0.56 + 0.34 * sin(TAU * t / LOOP_SEC) + 0.10 * sin(TAU * 2.0 * t / LOOP_SEC)
		lp = lp * 0.965 + rng.randf_range(-1.0, 1.0) * 0.035
		lp2 = lp2 * 0.92 + lp * 0.08
		out[i] = lp2 * 0.72 * sway
	return _make_loop_wav(out)


static func _gen_rain() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var gentle := 0.85 + 0.15 * sin(TAU * t / LOOP_SEC)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + white * 0.28
		out[i] = (white * 0.18 + lp * 0.44) * 0.22 * gentle
	return _make_loop_wav(out)


static func _gen_creek(bright: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var prev := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 303 if bright else 304
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var mod := 0.74 + 0.26 * sin(TAU * 2.0 * t / LOOP_SEC + sin(TAU * 4.0 * t / LOOP_SEC) * 0.35)
		var white := rng.randf_range(-1.0, 1.0)
		if bright:
			lp = lp * 0.74 + white * 0.26
			var hp := lp - prev * 0.76
			prev = lp
			out[i] = hp * 0.32 * mod + sin(TAU * 739.99 * t + sin(TAU * 3.0 * t) * 3.5) * 0.010 * mod
		else:
			lp = lp * 0.94 + white * 0.06
			out[i] = lp * 0.48 * mod
	return _make_loop_wav(out)


static func _gen_guqin() -> AudioStreamWAV:
	# Sparse D-major pentatonic guqin harmonics (D3, A3, D4, E4, F#4, A4) across 12s.
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var plucks := [
		[0.2, 146.83, 0.14],
		[2.3, 220.00, 0.11],
		[4.6, 293.66, 0.12],
		[6.4, 329.63, 0.10],
		[8.5, 369.99, 0.09],
		[10.2, 220.00, 0.11],
	]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var drone_sway := 0.72 + 0.28 * sin(TAU * t / LOOP_SEC)
		var val := (sin(TAU * 146.83 * t) * 0.055 + sin(TAU * 220.0 * t) * 0.028) * drone_sway
		for p in plucks:
			var dt := fposmod(t - float(p[0]), LOOP_SEC)
			if dt < 4.5:
				var env := exp(-dt * 1.35) * minf(1.0, dt * 55.0)
				var f := float(p[1])
				var amp := float(p[2])
				val += (sin(TAU * f * dt) + 0.32 * sin(TAU * f * 2.0 * dt) + 0.10 * sin(TAU * f * 3.0 * dt)) * env * amp
		out[i] = clampf(val, -0.78, 0.78)
	return _make_loop_wav(out)


static func _gen_flute() -> AudioStreamWAV:
	# Airy pentatonic bamboo dizi phrase (D5, E5, F#5, A5, B5) with natural breathing gaps.
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [
		[0.8, 1.7, 587.33],
		[2.7, 1.2, 659.25],
		[4.2, 1.6, 739.99],
		[6.6, 1.9, 880.00],
		[8.8, 1.4, 739.99],
		[10.3, 1.2, 587.33],
	]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var val := 0.0
		for note in notes:
			var start := float(note[0])
			var dur := float(note[1])
			if t >= start and t < start + dur:
				var u := (t - start) / dur
				var env := sin(PI * u) * minf(1.0, u * 5.0)
				var vib := 1.0 + 0.0038 * sin(TAU * 5.0 * t)
				var f := float(note[2]) * vib
				val += (sin(TAU * f * t) * 0.72 + sin(TAU * f * 2.0 * t) * 0.14) * env * 0.135
		out[i] = val
	return _make_loop_wav(out)


static func _gen_strings() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs := [293.66, 369.99, 440.0, 587.33]
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var swell := 0.62 + 0.38 * sin(TAU * t / LOOP_SEC)
		var val := 0.0
		for f: float in freqs:
			val += sin(TAU * f * t) * 0.055 + sin(TAU * (f * 1.0025) * t) * 0.032
		out[i] = val * swell
	return _make_loop_wav(out)


static func _gen_frogs(base_freq: float, period: float, phase_offset: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var cycle := fposmod(t + phase_offset, period)
		var val := 0.0
		if cycle < 0.18:
			var env := sin(PI * cycle / 0.18) * (0.5 + 0.5 * sin(TAU * 36.0 * cycle))
			val = sin(TAU * (base_freq + 75.0 * cycle) * cycle) * env * 0.15
		out[i] = val
	return _make_loop_wav(out)


static func _gen_crickets() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * LOOP_SEC)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := maxf(0.0, sin(TAU * 2.5 * t)) * maxf(0.0, sin(TAU * 28.0 * t))
		out[i] = sin(TAU * 4250.0 * t) * pulse * 0.062
	return _make_loop_wav(out)
