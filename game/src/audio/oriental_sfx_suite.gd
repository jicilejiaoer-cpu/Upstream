class_name OrientalSfxSuite
extends Node
## Shared 3A Oriental Foley, Spatial Ambience & Tactile UI Soundscape Manager.
## Strictly self-contained under `res://src/audio/` and `res://assets/audio/sfx/`
## so both Map scenes and TaskLink task scenes can attach it without boundary coupling.

const SFX_BANK := {
	"hover": "res://assets/audio/sfx/ui_silk_hover.wav",
	"click": "res://assets/audio/sfx/ui_bamboo_click.wav",
	"jade_pin": "res://assets/audio/sfx/ui_jade_pin.wav",
	"scroll_unfurl": "res://assets/audio/sfx/ui_scroll_unfurl.wav",
	"curtain_xuan": "res://assets/audio/sfx/curtain_xuan_ink.wav",
	"echo_chime": "res://assets/audio/sfx/map_echo_chime.wav",
	"water_scoop": "res://assets/audio/sfx/water_scoop_jar.wav",
	"titration_clink": "res://assets/audio/sfx/glass_titration_clink.wav",
	"tea_pour": "res://assets/audio/sfx/tea_pour_porcelain.wav",
	"culvert_echo": "res://assets/audio/sfx/culvert_water_echo.wav",
	"abacus_cascade": "res://assets/audio/sfx/abacus_bead_cascade.wav",
	"lantern_ignite": "res://assets/audio/sfx/lantern_silk_ignite.wav",
	"sandtable_place": "res://assets/audio/sfx/wood_sandtable_place.wav",
	"bronze_gavel": "res://assets/audio/sfx/bronze_veto_gavel.wav",
	"celadon_tokens": "res://assets/audio/sfx/celadon_tokens_clink.wav",
	"step_stone_0": "res://assets/audio/sfx/step_stone_0.wav",
	"step_stone_1": "res://assets/audio/sfx/step_stone_1.wav",
	"step_wood_0": "res://assets/audio/sfx/step_wood_0.wav",
	"step_wood_1": "res://assets/audio/sfx/step_wood_1.wav",
	"step_earth_0": "res://assets/audio/sfx/step_earth_0.wav",
	"step_earth_1": "res://assets/audio/sfx/step_earth_1.wav",
}

const AMB_BANK := {
	"creek_water": "res://assets/audio/sfx/amb_creek_water_loop.ogg",
	"night_crickets": "res://assets/audio/sfx/amb_night_crickets_loop.ogg",
	"morning_birds": "res://assets/audio/sfx/amb_morning_birds_loop.ogg",
}

const META_WIRED := &"_oriental_sfx_wired"
const META_SUITE := &"_oriental_sfx_suite_node"

var _ui_hover_player: AudioStreamPlayer
var _ui_click_player: AudioStreamPlayer
var _poly_pool: Array[AudioStreamPlayer] = []
var _pool_cursor := 0
var _last_hover_msec := 0
var _rng := RandomNumberGenerator.new()
var _host_root: Node = null


static func safe_bus(preferred: String) -> StringName:
	if AudioServer.get_bus_index(preferred) >= 0:
		return StringName(preferred)
	return &"Master"


static func attach_scene(host: Node) -> OrientalSfxSuite:
	if host == null or DisplayServer.get_name() == "headless":
		return null
	if host.has_meta(META_SUITE):
		var existing := host.get_meta(META_SUITE) as OrientalSfxSuite
		if is_instance_valid(existing):
			return existing
	var suite := OrientalSfxSuite.new()
	suite.name = "OrientalSfxSuite"
	suite._host_root = host
	host.set_meta(META_SUITE, suite)
	host.add_child(suite)
	return suite


static func play(host: Node, sfx_key: String, vol_db := -9.5, pitch := 1.0, bus_name := "SFX") -> void:
	if host == null or DisplayServer.get_name() == "headless" or not SFX_BANK.has(sfx_key):
		return
	var suite := attach_scene(host)
	if suite != null:
		suite.play_key(sfx_key, vol_db, pitch, bus_name)


static func stream(key: String) -> AudioStream:
	var path := String(SFX_BANK.get(key, AMB_BANK.get(key, "")))
	return load(path) as AudioStream if not path.is_empty() else null


static func footstep_stream(surface: String, variant: int) -> AudioStream:
	var v := posmod(variant, 2)
	match surface:
		"stone":
			return stream("step_stone_%d" % v)
		"wood", "pier":
			return stream("step_wood_%d" % v)
		_:
			return stream("step_earth_%d" % v)


static func add_ambience_loop(host: Node, amb_key: String, target_db := -19.5, fade_sec := 1.3) -> AudioStreamPlayer:
	if host == null or DisplayServer.get_name() == "headless" or not AMB_BANK.has(amb_key):
		return null
	var p := AudioStreamPlayer.new()
	p.name = "Amb_" + amb_key
	var st := stream(amb_key).duplicate()
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	p.stream = st
	p.bus = safe_bus("Ambience")
	p.volume_db = -38.0
	p.finished.connect(p.play.bind(0.0))
	host.add_child(p)
	p.play()
	if fade_sec > 0.05:
		host.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(p, "volume_db", target_db, fade_sec)
	else:
		p.volume_db = target_db
	return p


static func add_spatial_3d_loop(parent_3d: Node3D, amb_key: String, pos: Vector3, unit_sz := 14.0, max_dist := 48.0, vol_db := -9.0) -> AudioStreamPlayer3D:
	if parent_3d == null or DisplayServer.get_name() == "headless" or not AMB_BANK.has(amb_key):
		return null
	var p3 := AudioStreamPlayer3D.new()
	p3.name = "Spatial3D_" + amb_key
	var st := stream(amb_key).duplicate()
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	p3.stream = st
	p3.bus = safe_bus("Ambience")
	p3.position = pos
	p3.unit_size = unit_sz
	p3.max_distance = max_dist
	p3.volume_db = vol_db
	p3.panning_strength = 0.85
	p3.finished.connect(p3.play.bind(0.0))
	parent_3d.add_child(p3)
	p3.play()
	return p3


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_rng.seed = 20261130
	_ui_hover_player = AudioStreamPlayer.new()
	_ui_hover_player.stream = stream("hover")
	_ui_hover_player.bus = safe_bus("UI")
	_ui_hover_player.volume_db = -17.5
	add_child(_ui_hover_player)

	_ui_click_player = AudioStreamPlayer.new()
	_ui_click_player.stream = stream("click")
	_ui_click_player.bus = safe_bus("UI")
	_ui_click_player.volume_db = -12.5
	add_child(_ui_click_player)

	for i in 6:
		var pp := AudioStreamPlayer.new()
		pp.bus = safe_bus("SFX")
		add_child(pp)
		_poly_pool.append(pp)

	if _host_root != null:
		_wire_subtree(_host_root)
	get_tree().node_added.connect(_on_tree_node_added)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)


func _on_tree_node_added(n: Node) -> void:
	if _host_root != null and is_instance_valid(_host_root) and (_host_root == n or _host_root.is_ancestor_of(n)):
		_wire_single(n)


func _wire_subtree(root_n: Node) -> void:
	_wire_single(root_n)
	for ch in root_n.get_children():
		_wire_subtree(ch)


func _wire_single(n: Node) -> void:
	if n is BaseButton and not n.has_meta(META_WIRED):
		n.set_meta(META_WIRED, true)
		var btn := n as BaseButton
		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled and btn.is_visible_in_tree():
				_play_hover()
		)
		btn.pressed.connect(func() -> void:
			_play_click()
		)


func _play_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_msec < 65 or not is_inside_tree() or _ui_hover_player == null:
		return
	_last_hover_msec = now
	_ui_hover_player.pitch_scale = _rng.randf_range(0.95, 1.06)
	_ui_hover_player.play()


func _play_click() -> void:
	if not is_inside_tree() or _ui_click_player == null:
		return
	_ui_click_player.pitch_scale = _rng.randf_range(0.96, 1.05)
	_ui_click_player.play()


func play_key(sfx_key: String, vol_db := -9.5, pitch := 1.0, bus_name := "SFX") -> void:
	if not is_inside_tree() or _poly_pool.is_empty() or not SFX_BANK.has(sfx_key):
		return
	var p := _poly_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _poly_pool.size()
	p.stop()
	p.stream = stream(sfx_key)
	p.bus = safe_bus(bus_name)
	p.volume_db = vol_db
	p.pitch_scale = pitch * _rng.randf_range(0.97, 1.03)
	p.play()
