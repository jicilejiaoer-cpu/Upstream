extends Node3D
## Task 4: 青山四景 · 寻幽赏景 — Autonomous 3D Exploration, Bio-Indicator Species Macro Notes & 2.39:1 Frameless Contemplation.
## Communicates exclusively through TaskLink (entry, submit, remember, leave).

enum PlayMode { ROAM, CONTEMPLATE }
enum ViewStyle { THIRD_PERSON, FIRST_PERSON }
enum MoodOverride { AUTO, DAYLIGHT, TWILIGHT }

const TASK := "spring_sanctuary"
const COPY := preload("res://tasks/spring_sanctuary/content.json")
const SITE_ID := "nature"

# Audio assets
const BGM_SANCTUARY := preload("res://assets/audio/bgm/bgm_firefly_sanctuary.ogg")
const AMBIENCE_WIND := preload("res://assets/field_desk/sound/winter_bamboo.wav")
const SFX_TURN := preload("res://assets/field_desk/sound/turn_sheet.wav")
const SFX_STAMP := preload("res://assets/field_desk/sound/registry_stamp.wav")
const FONT_REG := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const FONT_MED := preload("res://assets/fonts/lxgw_wenkai_medium.ttf")

# Visual & PBR textures from Qingshan shared asset library
const SHADER_SKY := preload("res://src/world/qingshan/sky.gdshader")
const TEX_SKY := preload("res://assets/textures/qingshan/sky.webp")
const TEX_FOOTPATH := preload("res://assets/textures/qingshan/footpath.webp")
const NRM_FOOTPATH := preload("res://assets/textures/qingshan/normal-footpath.webp")
const TEX_FOREST := preload("res://assets/textures/qingshan/forestFloor.webp")
const TEX_EARTH := preload("res://assets/textures/qingshan/earth.webp")

# Self-contained Sanctuary shaders
const SHADER_GROUND := preload("res://tasks/spring_sanctuary/sanctuary_ground.gdshader")
const SHADER_WATER := preload("res://tasks/spring_sanctuary/sanctuary_water.gdshader")
const SHADER_FOLIAGE := preload("res://tasks/spring_sanctuary/sanctuary_foliage.gdshader")
const SHADER_RIDGES := preload("res://tasks/spring_sanctuary/sanctuary_ridges.gdshader")
const SHADER_GODRAYS := preload("res://tasks/spring_sanctuary/sanctuary_godrays.gdshader")

const VISTA_ORDER := ["vista_mist", "vista_creek", "vista_ridge", "vista_firefly"]
const INTERACT_RANGE := 3.9

const VISTA_LAYOUT := {
	"vista_mist": {
		"bio_spot": Vector3(-0.35, -0.10, -17.10),
		"beacon": Vector3(-1.30, 0.27, -16.65),
		"stand": Vector3(-1.30, 0.25, -15.20),
		"stand_yaw": 0.0,
		"eye_a": Vector3(1.15, 2.08, -10.60),
		"eye_b": Vector3(0.65, 1.78, -12.00),
		"look_a": Vector3(0.15, 0.42, -18.40),
		"look_b": Vector3(0.45, 0.58, -19.80),
		"fov": 48.0,
		"wants_dusk": false,
	},
	"vista_creek": {
		"bio_spot": Vector3(-13.10, 0.22, -1.85),
		"beacon": Vector3(-13.20, 0.74, -1.20),
		"stand": Vector3(-11.35, 0.52, -1.20),
		"stand_yaw": 1.57,
		"eye_a": Vector3(-7.40, 2.28, 4.40),
		"eye_b": Vector3(-8.45, 1.98, 3.20),
		"look_a": Vector3(-13.50, 1.75, -2.40),
		"look_b": Vector3(-14.20, 1.95, -3.10),
		"fov": 46.0,
		"wants_dusk": false,
	},
	"vista_ridge": {
		"bio_spot": Vector3(11.10, 2.68, -3.15),
		"beacon": Vector3(12.35, 2.91, -2.00),
		"stand": Vector3(11.80, 2.89, -2.00),
		"stand_yaw": 0.42,
		"eye_a": Vector3(20.20, 5.45, 4.40),
		"eye_b": Vector3(18.80, 4.95, 3.10),
		"look_a": Vector3(10.60, 3.85, -3.60),
		"look_b": Vector3(8.50, 3.45, -5.20),
		"fov": 46.0,
		"wants_dusk": false,
	},
	"vista_firefly": {
		"bio_spot": Vector3(2.10, 0.92, 15.65),
		"beacon": Vector3(1.50, 0.48, 14.20),
		"stand": Vector3(1.25, 0.46, 12.90),
		"stand_yaw": 3.08,
		"eye_a": Vector3(-3.80, 2.15, 8.20),
		"eye_b": Vector3(-2.65, 1.88, 9.45),
		"look_a": Vector3(3.40, 3.55, 18.20),
		"look_b": Vector3(3.80, 3.80, 18.50),
		"fov": 47.0,
		"wants_dusk": true,
	},
}

const OBSTACLES := [
	Vector3(1.15, 1.35, 0.48),
	Vector3(-1.45, 0.95, 0.48),
	Vector3(13.80, -2.00, 0.86),
	Vector3(12.02, -3.78, 0.36),
	Vector3(15.58, -3.78, 0.36),
	Vector3(15.58, -0.22, 0.36),
	Vector3(12.02, -0.22, 0.36),
	Vector3(2.40, 17.60, 1.65),
	Vector3(-1.20, 13.60, 0.44),
	Vector3(4.60, 14.20, 0.44),
	Vector3(0.20, 17.20, 0.44),
	Vector3(-6.80, -11.40, 0.65),
	Vector3(4.60, -11.80, 0.65),
]

var vistas: Dictionary
@onready var copy: Dictionary = COPY.data
var entry: Dictionary = {}
var play_mode: PlayMode = PlayMode.ROAM
var view_style: ViewStyle = ViewStyle.THIRD_PERSON
var mood_override: MoodOverride = MoodOverride.AUTO
var active_vista := "vista_mist"
var nearest_vista := "vista_mist"
var _pending_walk_vista := ""

# Macro Bio-Indicator Observation State
var _speaker := ""
var _guide_line := ""
var _bio_observed := {
	"vista_mist": false,
	"vista_creek": false,
	"vista_ridge": false,
	"vista_firefly": false,
}
var _vista_bio_mode := false
var _roam_bio_vista := ""
var _roam_bio_origin := Vector2.ZERO
var _bio_markers_3d: Dictionary = {}
var _ink_rows: Dictionary = {}
var _sfx_chime: AudioStreamPlayer

# Camera & player navigation state
@onready var player: Fieldworker = %PlayerWalker
var cam_yaw := -0.18
var cam_pitch := 0.20
var cam_distance := 5.2
var _cam_eye := Vector3(0.0, 2.6, 7.2)
var _cam_look := Vector3(0.0, 1.2, 1.8)
var _cam_fov := 46.0
var _contemplate_elapsed := 0.0

# Pointer & walk-ring state
var _pointer_pressed := false
var _orbit_dragging := false
var _pointer_down_pos := Vector2.ZERO
var _mouse_norm := Vector2.ZERO
var _walk_ring: MeshInstance3D
var _walk_ring_timer := 0.0

# Dynamic shaders, botanical foliage, lighting & ecology nodes
var _sky_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _ground_mats: Array[ShaderMaterial] = []
var _foliage_mats: Array[ShaderMaterial] = []
var _ridge_mats: Array[ShaderMaterial] = []
var _godray_mat: ShaderMaterial
var _lantern_mat: StandardMaterial3D
var _lantern_lights: Array[OmniLight3D] = []
var _lantern_halos: Array[StandardMaterial3D] = []
var _willow_frond_tex: ImageTexture
var _bamboo_spray_tex: ImageTexture
var _camphor_spray_tex: ImageTexture
var _fireflies_near_gold: CPUParticles3D
var _fireflies_far_jade: CPUParticles3D
var _fireflies_creek: CPUParticles3D
var _firefly_near_mat: StandardMaterial3D
var _firefly_far_mat: StandardMaterial3D
var _firefly_creek_mat: StandardMaterial3D
var _firefly_glade_light: OmniLight3D
var _cascade_mist_upper: CPUParticles3D
var _cascade_mist_lower: CPUParticles3D
var _bay_mist_fx: CPUParticles3D
var _ridge_pollen_fx: CPUParticles3D
var _ridge_tea_steam_fx: CPUParticles3D
var _bamboo_leaves_fx: CPUParticles3D
var _egrets: Array[Node3D] = []
var _water_ripples: Array[MeshInstance3D] = []
var _beacon_rings: Dictionary = {}
var _pin_buttons: Dictionary = {}
var _dusk_blend := 0.0
var _busy_stamp := false

# Audio & synchronized footstep players
var _bgm: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _sfx_paper: AudioStreamPlayer
var _sfx_stamp: AudioStreamPlayer
var _sfx_footstep: AudioStreamPlayer
var _amb_creek: AudioStreamPlayer
var _amb_crickets: AudioStreamPlayer
var _step_stone_wav: AudioStreamWAV
var _step_moss_wav: AudioStreamWAV
var _step_pier_wav: AudioStreamWAV
var _last_foot_xz := Vector2(-0.2, 1.8)
var _has_last_foot := false
var _footstep_accum := 0.0
var _footstep_left := false


func _text(key: String) -> String:
	return copy.ui[key]


func _ready() -> void:
	vistas = VISTA_LAYOUT.duplicate(true)
	for id: String in vistas:
		vistas[id].merge(copy.vistas[id])
	for label_path: String in copy.labels:
		get_node(label_path).text = copy.labels[label_path]
	entry = TaskLink.entry(TASK)
	_setup_environment()
	_setup_world_materials()
	_setup_botanical_canopies()
	_setup_waypoints()
	_setup_ecology_details()
	_setup_bio_macro_markers()
	_setup_frameless_hud()
	_setup_player()
	_setup_audio()
	_setup_npc_and_voice()
	_connect_ui()
	_restore_arrival_pose()
	_sync_state(true)
	_update_letterbox()
	get_viewport().size_changed.connect(_update_letterbox)
	_update_atmosphere(1.0, true)
	_update_camera(1.0, true)
	_update_floating_pins()
	_play_voice_hook("sanctuary_intro")


func _smoothstepf(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _creek_center_x(z: float) -> float:
	return -13.2 - 0.36 * z + 1.55 * sin(z * 0.24 + 0.3)


func _terrain_height(x: float, z: float) -> float:
	var h := 0.32 + 0.10 * sin(x * 0.13) * cos(z * 0.13) + 0.06 * cos((x + z) * 0.19)

	var bay_mask := 1.0 - _smoothstepf(-15.5, -9.8, z - 0.9 * sin(x * 0.14))
	h = h * (1.0 - bay_mask) + (-0.82) * bay_mask

	var dx_r := (x - 14.2) / 9.2
	var dz_r := (z - (-2.0)) / 9.8
	var d_ridge := sqrt(dx_r * dx_r + dz_r * dz_r)
	var ridge_mound := (1.0 - _smoothstepf(0.34, 1.18, d_ridge)) * 2.34
	if x >= 3.0 and x <= 12.2 and z >= -5.5 and z <= 2.5:
		var ramp_t := _smoothstepf(3.5, 11.2, x) * (1.0 - _smoothstepf(1.2, 3.6, absf(z + 1.8)))
		ridge_mound = maxf(ridge_mound, ramp_t * 2.30)
	h += ridge_mound

	var d_pav := Vector2(x - 13.8, z - (-2.0)).length()
	if d_pav < 4.2:
		var flat_w := 1.0 - _smoothstepf(2.9, 4.2, d_pav)
		h = h * (1.0 - flat_w) + 2.62 * flat_w

	if z >= -13.5 and z <= 18.0:
		var cx := _creek_center_x(z)
		var dc := absf(x - cx)
		var creek_w := 2.15 + 0.35 * _smoothstepf(-4.0, -12.5, z)
		var carve := 1.0 - _smoothstepf(creek_w * 0.45, creek_w * 1.35, dc)
		var bed_base := -0.34 + 0.042 * (z + 4.0)
		var ledge := 0.11 * tanh(sin((z - 2.0) * 0.75) * 3.0)
		var bank_blend := _smoothstepf(-13.5, -10.5, z)
		h = h * (1.0 - carve * bank_blend) + (bed_base + ledge) * (carve * bank_blend)

	var d_south := Vector2((x - 1.5) / 9.5, (z - 15.2) / 7.8).length()
	if d_south < 1.1:
		var sw := 1.0 - _smoothstepf(0.55, 1.1, d_south)
		var target_s := 0.44 + 0.22 * _smoothstepf(3.2, 0.0, Vector2(x - 2.4, z - 17.6).length())
		h = h * (1.0 - sw * 0.75) + target_s * (sw * 0.75)

	var edge_rise := 0.0
	if x < -17.5 and z > -9.0:
		edge_rise += _smoothstepf(-17.5, -25.0, x) * 2.4 * _smoothstepf(-10.0, -5.0, z)
	if z > 19.5:
		edge_rise += _smoothstepf(19.5, 25.5, z) * 2.2
	if x > 18.5 and z > -8.0:
		edge_rise += _smoothstepf(18.5, 25.5, x) * 1.9
	return h + edge_rise


func walkable_height_at(xz: Vector2) -> float:
	var x := xz.x
	var z := xz.y
	var h := _terrain_height(x, z)
	if z >= -18.25 and z <= -10.65:
		var pier_half_w := 1.78 if z <= -15.85 else 1.05
		if absf(x - (-1.30)) <= pier_half_w:
			var pier_y := 0.25 if z <= -11.55 else lerpf(h, 0.25, _smoothstepf(-10.65, -11.55, z))
			h = maxf(h, pier_y)
	if x >= -16.95 and x <= -9.45 and absf(z - (-1.20)) <= 0.92:
		if x >= -15.85 and x <= -10.55:
			var tm := (x - (-15.85)) / 5.30
			h = maxf(h, 0.54 + 0.26 * sin(tm * PI))
		else:
			h = maxf(h, 0.46)
	if absf(x - 13.80) <= 2.22 and absf(z - (-2.00)) <= 2.22:
		h = maxf(h, 2.89)
	return h


func can_walk_step(_from_xz: Vector2, to_xz: Vector2) -> bool:
	var x := to_xz.x
	var z := to_xz.y
	if absf(x) > 22.2 or z < -18.15 or z > 21.5:
		return false
	var on_pier := (z >= -18.20 and z <= -10.65 and absf(x - (-1.30)) <= (1.72 if z <= -15.85 else 1.00))
	if not on_pier and _terrain_height(x, z) < -0.04:
		var on_bridge := (x >= -16.90 and x <= -9.50 and absf(z - (-1.20)) <= 0.86)
		if not on_bridge:
			return false
	if absf(x - 13.80) <= 2.05 and absf(z - (-2.00)) <= 2.05:
		if x > 15.32 or absf(z - (-2.00)) > 1.52:
			return false
	for obs: Vector3 in OBSTACLES:
		if to_xz.distance_to(Vector2(obs.x, obs.y)) < obs.z:
			return false
	return true


# ---- Environment, PBR Materials & Botanical Canopy ----

func _setup_environment() -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SHADER_SKY
	_sky_mat.set_shader_parameter("panorama", TEX_SKY)
	_sky_mat.set_shader_parameter("zenith_color", Color(0.15, 0.44, 0.63))
	_sky_mat.set_shader_parameter("horizon_color", Color(0.74, 0.86, 0.83))
	_sky_mat.set_shader_parameter("mist", 0.16)
	_sky_mat.set_shader_parameter("sunset", 0.0)
	_sky_mat.set_shader_parameter("dusk", 0.0)

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.68
	env.ambient_light_color = Color(0.75, 0.85, 0.83)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.84
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.84, 0.81)
	env.fog_density = 0.0060
	env.fog_sky_affect = 0.24
	%WorldEnv.environment = env

	%SunLight.light_energy = 0.62
	%SunLight.light_color = Color(1.0, 0.95, 0.85)


func _make_pbr(kind: String, tint: Color, rough: float) -> StandardMaterial3D:
	var material := FieldPropKit.qingshan_pbr(kind, tint, rough, Vector3.ONE, false)
	material.normal_scale = 0.78
	return material


func _make_ground_shader(albedo: Texture2D, normal: Texture2D, tint: Color, moss: float, rough: float, uv_sc: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_GROUND
	m.set_shader_parameter("albedo_tex", albedo)
	if normal:
		m.set_shader_parameter("normal_tex", normal)
		m.set_shader_parameter("use_normal", true)
	m.set_shader_parameter("tint_color", tint)
	m.set_shader_parameter("moss_amount", moss)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("uv_scale", uv_sc)
	_ground_mats.append(m)
	return m


func _make_foliage_shader(base_c: Color, tip_c: Color, wind: float, sss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_FOLIAGE
	m.set_shader_parameter("base_color", base_c)
	m.set_shader_parameter("tip_color", tip_c)
	m.set_shader_parameter("wind_strength", 0.0 if EntryPreferences.reduced_motion else wind)
	m.set_shader_parameter("sss_strength", sss)
	m.set_shader_parameter("use_alpha_tex", false)
	_foliage_mats.append(m)
	return m


func _make_alpha_foliage_shader(tex: Texture2D, base_c: Color, tip_c: Color, wind: float, droop: float, sss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_FOLIAGE
	m.set_shader_parameter("base_color", base_c)
	m.set_shader_parameter("tip_color", tip_c)
	m.set_shader_parameter("wind_strength", 0.0 if EntryPreferences.reduced_motion else wind)
	m.set_shader_parameter("droop_sway", 0.0 if EntryPreferences.reduced_motion else droop)
	m.set_shader_parameter("sss_strength", sss)
	m.set_shader_parameter("use_alpha_tex", true)
	m.set_shader_parameter("leaf_tex", tex)
	m.set_shader_parameter("alpha_scissor", 0.34)
	_foliage_mats.append(m)
	return m


func _make_ridge_shader(pine_c: Color, azur_c: Color, haze_c: Color, mist_b: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_RIDGES
	m.set_shader_parameter("pine", pine_c)
	m.set_shader_parameter("azurite", azur_c)
	m.set_shader_parameter("haze", haze_c)
	m.set_shader_parameter("mist_band", mist_b)
	_ridge_mats.append(m)
	return m


func _setup_world_materials() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = SHADER_WATER

	_lantern_mat = StandardMaterial3D.new()
	_lantern_mat.albedo_color = Color(0.94, 0.76, 0.46)
	_lantern_mat.roughness = 0.42
	_lantern_mat.emission_enabled = true
	_lantern_mat.emission = Color(1.0, 0.76, 0.36)
	_lantern_mat.emission_energy_multiplier = 0.25

	var celadon_mat := StandardMaterial3D.new()
	celadon_mat.albedo_color = Color(0.62, 0.78, 0.71)
	celadon_mat.roughness = 0.18
	celadon_mat.metallic = 0.06
	celadon_mat.clearcoat_enabled = true
	celadon_mat.clearcoat = 0.45

	var mat_table := {
		"MatForestFloor": _make_ground_shader(TEX_FOREST, null, Color(0.68, 0.80, 0.60), 0.40, 0.92, 1.0),
		"MatEarth":       _make_ground_shader(TEX_EARTH, null, Color(0.92, 0.86, 0.76), 0.18, 0.94, 1.0),
		"MatFootpath":    _make_ground_shader(TEX_FOOTPATH, NRM_FOOTPATH, Color(0.95, 0.91, 0.83), 0.20, 0.88, 1.0),
		"MatStoneBlock":  _make_pbr("stone", Color(0.86, 0.89, 0.85), 0.85),
		"MatTimber":      _make_pbr("timber", Color(0.58, 0.49, 0.39), 0.78),
		"MatRoof":        _make_pbr("roof", Color(0.64, 0.73, 0.77), 0.80),
		"MatBark":        _make_pbr("bark", Color(0.80, 0.75, 0.66), 0.92),
		"MatBambooCulm":  _make_foliage_shader(Color(0.17, 0.32, 0.18), Color(0.31, 0.45, 0.22), 0.028, 0.24),
		"SplitBamboo":    _make_foliage_shader(Color(0.34, 0.42, 0.24), Color(0.48, 0.52, 0.30), 0.012, 0.18),
		"MatCreekWater":  _water_mat,
		"MatCeladon":     celadon_mat,
		"MatLanternGlow": _lantern_mat,
		"MatRidgeNear":   _make_ridge_shader(Color(0.14, 0.27, 0.19, 1.0), Color(0.15, 0.28, 0.33), Color(0.64, 0.74, 0.75, 1.0), 0.38),
		"MatRidgeMid":    _make_ridge_shader(Color(0.17, 0.30, 0.24, 1.0), Color(0.18, 0.32, 0.38), Color(0.69, 0.79, 0.80, 1.0), 0.50),
		"MatRidgeFar":    _make_ridge_shader(Color(0.20, 0.33, 0.29, 1.0), Color(0.22, 0.36, 0.43), Color(0.73, 0.82, 0.83, 1.0), 0.62),
		"Leaf_0":         _make_foliage_shader(Color(0.13, 0.27, 0.15), Color(0.32, 0.46, 0.20), 0.055, 0.34),
		"Leaf_1":         _make_foliage_shader(Color(0.10, 0.24, 0.15), Color(0.27, 0.41, 0.21), 0.048, 0.30),
		"Leaf_2":         _make_foliage_shader(Color(0.17, 0.33, 0.16), Color(0.38, 0.52, 0.23), 0.064, 0.38),
		"Leaf_3":         _make_foliage_shader(Color(0.14, 0.29, 0.16), Color(0.32, 0.47, 0.22), 0.046, 0.32),
		"Leaf_4":         _make_foliage_shader(Color(0.12, 0.26, 0.15), Color(0.30, 0.44, 0.20), 0.055, 0.33),
	}

	for mesh_node: MeshInstance3D in %SanctuaryWorld.find_children("*", "MeshInstance3D", true, false):
		if not mesh_node.mesh:
			continue
		if mesh_node.name.begins_with("SanctuaryRidge") or mesh_node.name.begins_with("SanctuaryWater") or mesh_node.name in ["SanctuaryTerrain", "SanctuaryCreekBed", "SanctuaryFootpaths", "CreekBoulderMoss"]:
			mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s_idx in mesh_node.mesh.get_surface_count():
			var orig_mat := mesh_node.mesh.surface_get_material(s_idx)
			if orig_mat and mat_table.has(orig_mat.resource_name):
				mesh_node.set_surface_override_material(s_idx, mat_table[orig_mat.resource_name])


func _stamp_lanceolate_leaf(img: Image, p0: Vector2, dir: Vector2, length_px: float, half_w_px: float, base_c: Color, tip_c: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var u_axis := dir.normalized()
	var v_axis := Vector2(-u_axis.y, u_axis.x)
	var min_x := maxi(0, int(floor(minf(p0.x, p0.x + u_axis.x * length_px) - half_w_px - 2.0)))
	var max_x := mini(w - 1, int(ceil(maxf(p0.x, p0.x + u_axis.x * length_px) + half_w_px + 2.0)))
	var min_y := maxi(0, int(floor(minf(p0.y, p0.y + u_axis.y * length_px) - half_w_px - 2.0)))
	var max_y := mini(h - 1, int(ceil(maxf(p0.y, p0.y + u_axis.y * length_px) + half_w_px + 2.0)))
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			var rel := Vector2(float(px) + 0.5, float(py) + 0.5) - p0
			var along := rel.dot(u_axis) / length_px
			if along < 0.0 or along > 1.0:
				continue
			var across := absf(rel.dot(v_axis))
			var prof := sin(pow(along, 0.74) * PI) * (1.0 - 0.16 * along)
			var max_hw := half_w_px * prof
			if across > max_hw + 0.85:
				continue
			var edge_a := clampf(1.0 - (across - max_hw * 0.72) / maxf(0.85, max_hw * 0.36), 0.0, 1.0)
			if edge_a <= 0.04:
				continue
			var vein := clampf(1.0 - across / maxf(0.65, max_hw * 0.22), 0.0, 1.0)
			var col := base_c.lerp(tip_c, along)
			col = col.lightened(vein * 0.10)
			var prev := img.get_pixel(px, py)
			if edge_a >= prev.a:
				img.set_pixel(px, py, Color(col.r, col.g, col.b, edge_a))


func _build_willow_curtain_tex() -> ImageTexture:
	var w := 144
	var h := 208
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var stems := [0.10, 0.23, 0.36, 0.50, 0.64, 0.77, 0.90]
	for si in stems.size():
		var sx0 := float(w) * float(stems[si])
		var phase := float(si) * 1.35
		for y in range(2, h - 5):
			var t := float(y) / float(h)
			var cx := sx0 + sin(t * 4.8 + phase) * 3.8
			var ix := clampi(int(cx), 1, w - 2)
			img.set_pixel(ix, y, Color(0.32, 0.46, 0.22, 0.90 * (1.0 - 0.30 * t)))
			if y % 8 == (si * 3) % 8 and y > 6:
				for side in [-1.0, 1.0]:
					var ldir := Vector2(side * 0.38, 0.925).normalized()
					var llen := lerpf(18.5, 11.5, t)
					_stamp_lanceolate_leaf(
						img,
						Vector2(cx, float(y)),
						ldir,
						llen,
						1.35,
						Color(0.20, 0.39, 0.19),
						Color(0.46, 0.63, 0.27)
					)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_bamboo_spray_tex() -> ImageTexture:
	var sz := 108
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var root := Vector2(float(sz) * 0.50, float(sz) * 0.12)
	var fan_angles := [-1.02, -0.74, -0.48, -0.22, 0.0, 0.24, 0.50, 0.76, 1.04]
	for i in fan_angles.size():
		var ang: float = float(fan_angles[i])
		var dir := Vector2(sin(ang), cos(ang)).normalized()
		var origin := root + Vector2(sin(ang) * 8.0, float(i % 3) * 6.5)
		var llen := 52.0 - absf(ang) * 11.0
		_stamp_lanceolate_leaf(
			img,
			origin,
			dir,
			llen,
			4.4,
			Color(0.16, 0.34, 0.17),
			Color(0.42, 0.58, 0.25)
		)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_camphor_spray_tex() -> ImageTexture:
	var sz := 108
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(sz) * 0.50, float(sz) * 0.24)
	for i in 13:
		var ang := lerpf(-1.35, 1.35, float(i) / 12.0) + sin(float(i) * 2.3) * 0.08
		var dir := Vector2(sin(ang), cos(ang) * 0.86 + 0.22).normalized()
		var origin := center + Vector2(sin(ang * 1.4) * 12.0, float(i % 4) * 7.2)
		var is_tender := (i % 4 == 0)
		_stamp_lanceolate_leaf(
			img,
			origin,
			dir,
			38.0 - float(i % 3) * 4.5,
			7.2,
			Color(0.18, 0.33, 0.17) if not is_tender else Color(0.32, 0.42, 0.20),
			Color(0.36, 0.52, 0.24) if not is_tender else Color(0.56, 0.62, 0.28)
		)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_curved_foliage_card_mesh(width: float, height: float, arch: float, crossed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var planes := [0.0, PI * 0.46] if crossed else [0.0]
	for rot_y: float in planes:
		var cr := cos(rot_y)
		var sr := sin(rot_y)
		var segs := 3
		for iy in segs:
			var v0 := float(iy) / float(segs)
			var v1 := float(iy + 1) / float(segs)
			var y0 := -v0 * height
			var y1 := -v1 * height
			var z0 := sin(v0 * PI) * arch
			var z1 := sin(v1 * PI) * arch
			var hw := width * 0.5
			var p00 := Vector3(-hw * cr - z0 * sr, y0, -hw * sr + z0 * cr)
			var p10 := Vector3(hw * cr - z0 * sr, y0, hw * sr + z0 * cr)
			var p01 := Vector3(-hw * cr - z1 * sr, y1, -hw * sr + z1 * cr)
			var p11 := Vector3(hw * cr - z1 * sr, y1, hw * sr + z1 * cr)
			var nrm := Vector3(-sr, 0.22, cr).normalized()
			st.set_normal(nrm)
			st.set_uv(Vector2(0.0, v0))
			st.add_vertex(p00)
			st.set_normal(nrm)
			st.set_uv(Vector2(1.0, v0))
			st.add_vertex(p10)
			st.set_normal(nrm)
			st.set_uv(Vector2(1.0, v1))
			st.add_vertex(p11)

			st.set_normal(nrm)
			st.set_uv(Vector2(0.0, v0))
			st.add_vertex(p00)
			st.set_normal(nrm)
			st.set_uv(Vector2(1.0, v1))
			st.add_vertex(p11)
			st.set_normal(nrm)
			st.set_uv(Vector2(0.0, v1))
			st.add_vertex(p01)
	return st.commit()


func _setup_botanical_canopies() -> void:
	_willow_frond_tex = _build_willow_curtain_tex()
	_bamboo_spray_tex = _build_bamboo_spray_tex()
	_camphor_spray_tex = _build_camphor_spray_tex()

	# 1. North Bay Weeping-Willow Curtains (垂柳丝绦) framing the stone pier & Longwu Bay
	var willow_mat := _make_alpha_foliage_shader(
		_willow_frond_tex,
		Color(0.20, 0.39, 0.19),
		Color(0.46, 0.62, 0.27),
		0.075,
		1.05,
		0.44
	)
	var willow_mesh := _build_curved_foliage_card_mesh(1.38, 2.55, 0.26, true)
	willow_mesh.surface_set_material(0, willow_mat)

	var willow_crowns := [
		Vector3(-7.0, 4.15, -12.2),
		Vector3(-4.5, 3.95, -13.8),
		Vector3(4.65, 4.25, -13.45),
		Vector3(7.1, 4.25, -14.0),
		Vector3(9.6, 3.95, -12.4),
	]
	var willow_xforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260401
	for c_idx in willow_crowns.size():
		var crown: Vector3 = willow_crowns[c_idx]
		var per_tree := 14 if c_idx < 4 else 12
		for j in per_tree:
			var ang := TAU * float(j) / float(per_tree) + rng.randf_range(-0.18, 0.18)
			var rad := rng.randf_range(0.75, 2.25)
			var pos := crown + Vector3(cos(ang) * rad, rng.randf_range(-0.45, 0.55), sin(ang) * rad)
			var basis := Basis.IDENTITY.rotated(Vector3.UP, ang + rng.randf_range(-0.4, 0.4))
			basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.10, 0.12))
			var sc := rng.randf_range(0.86, 1.24)
			willow_xforms.append(Transform3D(basis.scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.18), sc)), pos))

	var willow_mm := MultiMesh.new()
	willow_mm.transform_format = MultiMesh.TRANSFORM_3D
	willow_mm.mesh = willow_mesh
	willow_mm.instance_count = willow_xforms.size()
	for i in willow_xforms.size():
		willow_mm.set_instance_transform(i, willow_xforms[i])
	var willow_mmi := MultiMeshInstance3D.new()
	willow_mmi.name = "BotanicalWillowCurtains"
	willow_mmi.multimesh = willow_mm
	willow_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(willow_mmi)

	# 2. West Ravine, Central Bamboo Trail & East Ridge Feathery Moso Bamboo Canopies (修篁翠叶)
	var bamboo_mat := _make_alpha_foliage_shader(
		_bamboo_spray_tex,
		Color(0.15, 0.33, 0.17),
		Color(0.39, 0.56, 0.24),
		0.062,
		0.46,
		0.40
	)
	var bamboo_mesh := _build_curved_foliage_card_mesh(1.56, 1.48, 0.24, true)
	bamboo_mesh.surface_set_material(0, bamboo_mat)

	var bamboo_zones := [
		# West Ravine mossy stone bridge & creek cascade arch
		[Vector3(-15.6, 3.8, -3.6), Vector3(2.4, 1.1, 2.6), 22],
		[Vector3(-10.6, 4.0, -2.8), Vector3(2.2, 1.2, 2.8), 22],
		[Vector3(-14.2, 4.2, 2.6),  Vector3(2.8, 1.2, 3.2), 20],
		# Arrival trail flanking Lin Zhixia
		[Vector3(-4.6, 4.1, 0.4),   Vector3(2.2, 1.1, 3.4), 18],
		[Vector3(4.2, 4.2, 1.2),    Vector3(2.4, 1.1, 3.2), 18],
		# East Ridge pavilion bamboo flanks (keeping vista_ridge central sightline to pavilion clear)
		[Vector3(8.4, 5.1, -5.0),   Vector3(2.3, 1.1, 1.9), 20],
		[Vector3(17.9, 5.5, -4.5),  Vector3(1.8, 1.1, 1.8), 18],
	]
	var bamboo_xforms: Array[Transform3D] = []
	for zone: Array in bamboo_zones:
		var zc: Vector3 = zone[0]
		var ze: Vector3 = zone[1]
		var zcnt: int = int(zone[2])
		for j in zcnt:
			var p := zc + Vector3(
				rng.randf_range(-ze.x, ze.x),
				rng.randf_range(-ze.y, ze.y),
				rng.randf_range(-ze.z, ze.z)
			)
			var b := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
			b = b.rotated(Vector3.RIGHT, rng.randf_range(0.35, 0.85))
			var sc := rng.randf_range(0.85, 1.32)
			bamboo_xforms.append(Transform3D(b.scaled(Vector3.ONE * sc), p))

	var bamboo_mm := MultiMesh.new()
	bamboo_mm.transform_format = MultiMesh.TRANSFORM_3D
	bamboo_mm.mesh = bamboo_mesh
	bamboo_mm.instance_count = bamboo_xforms.size()
	for i in bamboo_xforms.size():
		bamboo_mm.set_instance_transform(i, bamboo_xforms[i])
	var bamboo_mmi := MultiMeshInstance3D.new()
	bamboo_mmi.name = "BotanicalBambooCanopies"
	bamboo_mmi.multimesh = bamboo_mm
	bamboo_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(bamboo_mmi)

	# 3. South Valley Ancient Camphor Botanical Leaf Clusters (千年古樟华盖)
	var camphor_mat := _make_alpha_foliage_shader(
		_camphor_spray_tex,
		Color(0.14, 0.30, 0.16),
		Color(0.36, 0.52, 0.23),
		0.052,
		0.32,
		0.38
	)
	var camphor_mesh := _build_curved_foliage_card_mesh(1.85, 1.65, 0.22, true)
	camphor_mesh.surface_set_material(0, camphor_mat)

	var camphor_xforms: Array[Transform3D] = []
	var camphor_center := Vector3(2.35, 6.85, 17.20)
	for i in 96:
		var u := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * 6.4
		var dome_y := (1.0 - (r / 6.8) * (r / 6.8)) * 2.15 + rng.randf_range(-0.65, 0.65)
		var p := camphor_center + Vector3(cos(u) * r, dome_y - 0.55, sin(u) * r * 0.94)
		var b := Basis.IDENTITY.rotated(Vector3.UP, u + rng.randf_range(-0.6, 0.6))
		b = b.rotated(Vector3.RIGHT, rng.randf_range(0.28, 0.78))
		var sc := rng.randf_range(0.90, 1.38)
		camphor_xforms.append(Transform3D(b.scaled(Vector3.ONE * sc), p))

	var camphor_mm := MultiMesh.new()
	camphor_mm.transform_format = MultiMesh.TRANSFORM_3D
	camphor_mm.mesh = camphor_mesh
	camphor_mm.instance_count = camphor_xforms.size()
	for i in camphor_xforms.size():
		camphor_mm.set_instance_transform(i, camphor_xforms[i])
	var camphor_mmi := MultiMeshInstance3D.new()
	camphor_mmi.name = "BotanicalCamphorCanopy"
	camphor_mmi.multimesh = camphor_mm
	camphor_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(camphor_mmi)


func _setup_waypoints() -> void:
	var walk_torus := TorusMesh.new()
	walk_torus.inner_radius = 0.22
	walk_torus.outer_radius = 0.28
	walk_torus.rings = 24
	walk_torus.ring_segments = 12
	_walk_ring = MeshInstance3D.new()
	_walk_ring.mesh = walk_torus
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.66, 0.92, 0.82, 0.85)
	_walk_ring.material_override = wm
	_walk_ring.visible = false
	%WaypointsRoot.add_child(_walk_ring)

	for key: String in VISTA_ORDER:
		var vdata: Dictionary = vistas[key]
		var anchor := Node3D.new()
		anchor.name = "Beacon_" + key
		anchor.position = vdata["beacon"]
		%WaypointsRoot.add_child(anchor)

		var outer_t := TorusMesh.new()
		outer_t.inner_radius = 0.34
		outer_t.outer_radius = 0.42
		outer_t.rings = 28
		outer_t.ring_segments = 12
		var ring_inst := MeshInstance3D.new()
		ring_inst.mesh = outer_t
		ring_inst.position = Vector3(0.0, 0.04, 0.0)
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(0.58, 0.90, 0.78, 0.82)
		ring_inst.material_override = rm
		anchor.add_child(ring_inst)

		var prism := PrismMesh.new()
		prism.size = Vector3(0.18, 0.26, 0.18)
		var gem := MeshInstance3D.new()
		gem.name = "JadeGem"
		gem.mesh = prism
		gem.position = Vector3(0.0, 0.56, 0.0)
		gem.material_override = rm
		anchor.add_child(gem)

		_beacon_rings[key] = {"anchor": anchor, "ring": ring_inst, "gem": gem, "mat": rm}

		var body := StaticBody3D.new()
		body.set_meta(&"vista", key)
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.85
		col.shape = sph
		col.position = Vector3(0.0, 0.42, 0.0)
		body.add_child(col)
		body.input_event.connect(func(_cam: Node, ev: InputEvent, _pos: Vector3, _nrm: Vector3, _idx: int) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				_on_vista_requested(key)
		)
		anchor.add_child(body)

		var pin_btn := Button.new()
		pin_btn.theme_type_variation = &"VistaPin"
		pin_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pin_btn.pressed.connect(_on_vista_requested.bind(key))
		%PinLayer.add_child(pin_btn)
		_pin_buttons[key] = pin_btn


func _setup_bio_macro_markers() -> void:
	# Subtle 3D ecological micro-habitat shimmer rings unlocked/highlighted when inspecting indicator species
	var short_labels := {
		"vista_mist": _text("mist_reading"),
		"vista_creek": _text("creek_reading"),
		"vista_ridge": _text("ridge_reading"),
		"vista_firefly": _text("firefly_reading"),
	}
	for k: String in VISTA_ORDER:
		var spot: Vector3 = vistas[k]["bio_spot"]
		var node := Node3D.new()
		node.position = spot
		node.visible = false
		%EcologyRoot.add_child(node)

		var torus := TorusMesh.new()
		torus.inner_radius = 0.28
		torus.outer_radius = 0.34
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.86, 0.96, 0.56, 0.72) if k == "vista_firefly" else Color(0.68, 0.94, 0.82, 0.72)
		ring.material_override = mat
		node.add_child(ring)

		var lbl := Label3D.new()
		lbl.font = FONT_MED
		lbl.font_size = 24
		lbl.pixel_size = 0.0035
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = Color(0.94, 0.96, 0.84, 0.92)
		lbl.outline_modulate = Color(0.03, 0.05, 0.05, 0.86)
		lbl.outline_size = 7
		lbl.position = Vector3(0.0, 0.52, 0.0)
		lbl.text = String(short_labels[k])
		node.add_child(lbl)

		_bio_markers_3d[k] = {"node": node, "ring": ring, "label": lbl}


var _ink_brush_tex: ImageTexture

func _get_ink_brush_tex() -> ImageTexture:
	if _ink_brush_tex != null:
		return _ink_brush_tex
	var img := Image.create_empty(128, 1, false, Image.FORMAT_RGBA8)
	for x in 128:
		var u := float(x) / 127.0
		var a := pow(1.0 - u, 1.55)
		img.set_pixel(x, 0, Color(1.0, 1.0, 1.0, a))
	_ink_brush_tex = ImageTexture.create_from_image(img)
	return _ink_brush_tex


func _setup_frameless_hud() -> void:
	var ov: Control = %BioRoamOverlay
	ov.draw.connect(func() -> void:
		var osz := ov.size
		ov.draw_texture_rect(_get_ink_brush_tex(), Rect2(-16.0, -10.0, osz.x + 64.0, osz.y + 20.0), false, Color(0.03, 0.05, 0.05, 0.54))
	)
	var seal_ctrl: Control = %SealMark
	seal_ctrl.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, seal_ctrl.size)
		seal_ctrl.draw_rect(r, Color(0.62, 0.16, 0.13, 0.92), true)
		seal_ctrl.draw_rect(r.grow(-1.5), Color(0.95, 0.89, 0.79, 0.42), false, 1.0)
		seal_ctrl.draw_string(FONT_MED, Vector2(3.5, 13.5), _text("seal_top"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.97, 0.93, 0.86, 0.96))
		seal_ctrl.draw_string(FONT_MED, Vector2(3.5, 26.5), _text("seal_bottom"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.97, 0.93, 0.86, 0.96))
	)
	seal_ctrl.queue_redraw()

	_bind_ink_blade(%BtnBioRoam, _text("inspect_mist"), "[F]", false)
	_bind_ink_blade(%BtnEnterNearest, _text("enter_mist"), "[E]", true)


func _bind_ink_blade(btn: Button, label_text: String, key_hint: String, primary_accent: bool) -> void:
	var state := {
		"label": label_text,
		"key": key_hint,
		"primary": primary_accent,
		"hover": 0.0,
		"done": false,
		"active": false,
	}
	_ink_rows[btn] = state
	btn.text = ""
	btn.mouse_entered.connect(func() -> void:
		state["hover"] = 1.0
		btn.queue_redraw()
	)
	btn.mouse_exited.connect(func() -> void:
		state["hover"] = 0.0
		btn.queue_redraw()
	)
	btn.focus_entered.connect(func() -> void:
		state["hover"] = 1.0
		btn.queue_redraw()
	)
	btn.focus_exited.connect(func() -> void:
		state["hover"] = 0.0
		btn.queue_redraw()
	)
	btn.draw.connect(func() -> void:
		var sz := btn.size
		var hv: float = float(state["hover"])
		var is_done: bool = bool(state["done"])
		var is_act: bool = bool(state["active"])
		var emph := maxf(hv, 0.55 if is_act else 0.0)

		var base_rgb := Color(0.05, 0.07, 0.07, 1.0).lerp(Color(0.24, 0.14, 0.08, 1.0) if bool(state["primary"]) else Color(0.13, 0.17, 0.14, 1.0), emph * 0.72)
		var btex := _get_ink_brush_tex()
		btn.draw_rect(Rect2(0.0, 2.0, sz.x, sz.y - 4.0), Color(base_rgb.r, base_rgb.g, base_rgb.b, 0.14 + 0.10 * emph), true)
		btn.draw_texture_rect(btex, Rect2(0.0, 2.0, sz.x, sz.y - 4.0), false, Color(base_rgb.r, base_rgb.g, base_rgb.b, 0.46 + 0.32 * emph))

		if emph > 0.02:
			var l_rgb := Color(0.85, 0.36, 0.26, 1.0) if bool(state["primary"]) else Color(0.76, 0.84, 0.62, 1.0)
			btn.draw_texture_rect(btex, Rect2(0.0, sz.y - 2.0, sz.x, 1.6), false, Color(l_rgb.r, l_rgb.g, l_rgb.b, emph * 0.95))

		var diamond := "◆" if (hv > 0.4 or is_done or is_act) else "◇"
		var dia_col := Color(0.84, 0.72, 0.48, 0.92)
		if hv > 0.4:
			dia_col = Color(0.88, 0.32, 0.24, 1.0) if bool(state["primary"]) else Color(0.96, 0.86, 0.56, 1.0)
		elif is_done:
			dia_col = Color(0.62, 0.88, 0.76, 0.96)

		var txt_col := Color(0.98, 0.96, 0.91, 1.0) if hv > 0.4 else (Color(0.86, 0.91, 0.87, 0.92) if is_done else Color(0.93, 0.91, 0.86, 0.94))
		var baseline_y := sz.y * 0.5 + 6.0

		btn.draw_string_outline(FONT_MED, Vector2(12.0, baseline_y), diamond, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color(0.02, 0.04, 0.04, 0.94))
		btn.draw_string(FONT_MED, Vector2(12.0, baseline_y), diamond, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, dia_col)

		var main_txt := String(state["label"])
		btn.draw_string_outline(FONT_REG, Vector2(38.0, baseline_y), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, Color(0.02, 0.04, 0.04, 0.94))
		btn.draw_string(FONT_REG, Vector2(38.0, baseline_y), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, txt_col)

		var kh := String(state["key"])
		if not kh.is_empty():
			var key_col := Color(0.96, 0.85, 0.58, 0.98) if hv > 0.4 else Color(0.86, 0.82, 0.72, 0.90)
			btn.draw_string_outline(FONT_MED, Vector2(sz.x - 49.0, baseline_y - 0.5), kh, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 13, 3, Color(0.02, 0.04, 0.04, 0.94))
			btn.draw_string(FONT_MED, Vector2(sz.x - 49.0, baseline_y - 0.5), kh, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 13, key_col)
	)
	btn.queue_redraw()


func _make_radial_glow_tex(inner_col: Color, mid_col: Color, outer_col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.30, 0.68, 1.0])
	grad.colors = PackedColorArray([
		inner_col,
		mid_col,
		outer_col,
		Color(outer_col.r, outer_col.g, outer_col.b, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex


func _setup_ecology_details() -> void:
	var lantern_glow_tex := _make_radial_glow_tex(
		Color(1.0, 0.92, 0.70, 0.95),
		Color(1.0, 0.74, 0.34, 0.52),
		Color(0.92, 0.52, 0.18, 0.12)
	)
	for lpos: Vector3 in [Vector3(-1.2, 1.52, 13.6), Vector3(4.6, 1.52, 14.2), Vector3(0.2, 1.62, 17.2)]:
		var omni := OmniLight3D.new()
		omni.position = lpos
		omni.light_color = Color(1.0, 0.74, 0.36)
		omni.light_energy = 0.08
		omni.omni_range = 5.2
		omni.omni_attenuation = 1.35
		%EcologyRoot.add_child(omni)
		_lantern_lights.append(omni)

		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		hmat.no_depth_test = false
		hmat.albedo_texture = lantern_glow_tex
		hmat.albedo_color = Color(1.0, 0.78, 0.42, 0.08)
		var hq := QuadMesh.new()
		hq.size = Vector2(1.35, 1.35)
		hq.material = hmat
		var halo := MeshInstance3D.new()
		halo.mesh = hq
		halo.position = lpos
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		%EcologyRoot.add_child(halo)
		_lantern_halos.append(hmat)

	# Subtle bioluminescent glade fill light under the South Valley ancient camphor
	_firefly_glade_light = OmniLight3D.new()
	_firefly_glade_light.name = "FireflyGladeBiolumLight"
	_firefly_glade_light.position = Vector3(2.1, 1.55, 15.8)
	_firefly_glade_light.light_color = Color(0.68, 0.98, 0.48)
	_firefly_glade_light.light_energy = 0.0
	_firefly_glade_light.omni_range = 8.5
	_firefly_glade_light.omni_attenuation = 1.45
	%EcologyRoot.add_child(_firefly_glade_light)

	_godray_mat = ShaderMaterial.new()
	_godray_mat.shader = SHADER_GODRAYS
	var beam_specs := [
		# West Ravine bamboo & stone-bridge sunbeams
		[Vector3(-13.8, 4.6, -2.4), Vector3(-14.0, 28.0, -24.0), Vector2(4.6, 9.8)],
		[Vector3(-12.9, 3.9, -0.8), Vector3(-13.0, 12.0, -22.0), Vector2(3.8, 8.6)],
		[Vector3(-11.2, 4.8, 1.8),  Vector3(-12.0, -18.0, -26.0), Vector2(4.2, 9.2)],
		# East Ridge pavilion golden sunbeams
		[Vector3(11.6, 5.8, -3.2),  Vector3(-15.0, 22.0, -22.0), Vector2(5.0, 9.2)],
		[Vector3(14.5, 5.9, -1.3),  Vector3(-16.0, 18.0, -20.0), Vector2(4.4, 8.8)],
		[Vector3(9.4, 5.1, -4.6),   Vector3(-14.0, 26.0, -24.0), Vector2(4.2, 8.6)],
		# South Valley camphor glade filtered beam
		[Vector3(1.8, 5.2, 15.6),   Vector3(-14.0, -16.0, -25.0), Vector2(5.2, 10.2)],
	]
	for spec: Array in beam_specs:
		var beam := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = spec[2]
		qm.material = _godray_mat
		beam.mesh = qm
		beam.position = spec[0]
		beam.rotation_degrees = spec[1]
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		%EcologyRoot.add_child(beam)

	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ripple_mat.albedo_color = Color(0.86, 0.95, 0.93, 0.30)
	for rpos: Vector3 in [Vector3(2.35, -0.16, -16.5), Vector3(-1.30, -0.16, -17.6), Vector3(-13.15, 0.08, -2.2), Vector3(-13.45, 0.14, -0.4), Vector3(-14.2, 0.24, 2.2)]:
		var rt := TorusMesh.new()
		rt.inner_radius = 0.42
		rt.outer_radius = 0.46
		rt.rings = 24
		rt.ring_segments = 8
		var ri := MeshInstance3D.new()
		ri.mesh = rt
		ri.position = rpos
		ri.material_override = ripple_mat
		%EcologyRoot.add_child(ri)
		_water_ripples.append(ri)

	var egret_mat := StandardMaterial3D.new()
	egret_mat.albedo_color = Color(0.96, 0.97, 0.95)
	egret_mat.roughness = 0.62
	egret_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var bird := Node3D.new()
		bird.name = "Egret_%d" % i
		var body_m := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.055
		cap.height = 0.48
		body_m.mesh = cap
		body_m.rotation_degrees.x = 90.0
		body_m.material_override = egret_mat
		bird.add_child(body_m)
		for side in [-1.0, 1.0]:
			var wing_pivot := Node3D.new()
			wing_pivot.name = "WingL" if side < 0.0 else "WingR"
			var w_mesh := MeshInstance3D.new()
			var wq := QuadMesh.new()
			wq.size = Vector2(0.56, 0.20)
			w_mesh.mesh = wq
			w_mesh.rotation_degrees.x = 90.0
			w_mesh.position.x = side * 0.28
			w_mesh.material_override = egret_mat
			wing_pivot.add_child(w_mesh)
			bird.add_child(wing_pivot)
		%EcologyRoot.add_child(bird)
		_egrets.append(bird)

	if DisplayServer.get_name() == "headless" or EntryPreferences.reduced_motion:
		return

	# ---- 140+ Dual-Layer Pulsing Fireflies under South Valley Ancient Camphor + Creekside ----
	# Layer 1: Near Warm-Gold Layer (92 fireflies, Pygoluciola qingyu warm amber-gold near mossy roots)
	var ff_gold_tex := _make_radial_glow_tex(
		Color(1.0, 1.0, 0.88, 1.0),
		Color(1.0, 0.88, 0.34, 0.84),
		Color(0.86, 0.62, 0.14, 0.24)
	)
	_firefly_near_mat = StandardMaterial3D.new()
	_firefly_near_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_firefly_near_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_firefly_near_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_firefly_near_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_firefly_near_mat.albedo_texture = ff_gold_tex
	_firefly_near_mat.albedo_color = Color(1.0, 0.90, 0.38, 0.0)

	var fq_near := QuadMesh.new()
	fq_near.size = Vector2(0.25, 0.25)
	fq_near.material = _firefly_near_mat

	_fireflies_near_gold = CPUParticles3D.new()
	_fireflies_near_gold.name = "FirefliesNearWarmGold"
	_fireflies_near_gold.amount = 92
	_fireflies_near_gold.lifetime = 6.2
	_fireflies_near_gold.preprocess = 3.2
	_fireflies_near_gold.position = Vector3(1.55, 1.32, 14.85)
	_fireflies_near_gold.mesh = fq_near
	_fireflies_near_gold.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies_near_gold.emission_box_extents = Vector3(7.6, 1.15, 6.2)
	_fireflies_near_gold.direction = Vector3(0.0, 1.0, 0.0)
	_fireflies_near_gold.spread = 180.0
	_fireflies_near_gold.gravity = Vector3(0.0, 0.012, 0.0)
	_fireflies_near_gold.initial_velocity_min = 0.07
	_fireflies_near_gold.initial_velocity_max = 0.24
	_fireflies_near_gold.scale_amount_min = 0.65
	_fireflies_near_gold.scale_amount_max = 1.42
	%EcologyRoot.add_child(_fireflies_near_gold)

	# Layer 2: Far Emerald-Jade Layer (76 fireflies, floating higher/deeper beneath ancient camphor boughs -> 168 in South Valley!)
	var ff_jade_tex := _make_radial_glow_tex(
		Color(0.92, 1.0, 0.94, 1.0),
		Color(0.38, 1.0, 0.62, 0.80),
		Color(0.14, 0.72, 0.42, 0.22)
	)
	_firefly_far_mat = StandardMaterial3D.new()
	_firefly_far_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_firefly_far_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_firefly_far_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_firefly_far_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_firefly_far_mat.albedo_texture = ff_jade_tex
	_firefly_far_mat.albedo_color = Color(0.42, 1.0, 0.66, 0.0)

	var fq_far := QuadMesh.new()
	fq_far.size = Vector2(0.21, 0.21)
	fq_far.material = _firefly_far_mat

	_fireflies_far_jade = CPUParticles3D.new()
	_fireflies_far_jade.name = "FirefliesFarEmeraldJade"
	_fireflies_far_jade.amount = 76
	_fireflies_far_jade.lifetime = 7.4
	_fireflies_far_jade.preprocess = 3.8
	_fireflies_far_jade.position = Vector3(2.45, 3.05, 17.75)
	_fireflies_far_jade.mesh = fq_far
	_fireflies_far_jade.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies_far_jade.emission_box_extents = Vector3(8.8, 1.95, 6.8)
	_fireflies_far_jade.direction = Vector3(0.0, 1.0, 0.0)
	_fireflies_far_jade.spread = 180.0
	_fireflies_far_jade.gravity = Vector3(0.0, 0.008, 0.0)
	_fireflies_far_jade.initial_velocity_min = 0.05
	_fireflies_far_jade.initial_velocity_max = 0.19
	_fireflies_far_jade.scale_amount_min = 0.55
	_fireflies_far_jade.scale_amount_max = 1.28
	%EcologyRoot.add_child(_fireflies_far_jade)

	# Creekside Emerald-Lime Fireflies (36 fireflies -> 204 total across sanctuary!)
	_firefly_creek_mat = _firefly_far_mat.duplicate() as StandardMaterial3D
	var fq_creek := QuadMesh.new()
	fq_creek.size = Vector2(0.20, 0.20)
	fq_creek.material = _firefly_creek_mat

	_fireflies_creek = CPUParticles3D.new()
	_fireflies_creek.name = "FirefliesCreekBank"
	_fireflies_creek.amount = 36
	_fireflies_creek.lifetime = 6.2
	_fireflies_creek.preprocess = 2.6
	_fireflies_creek.position = Vector3(-12.6, 1.35, 1.2)
	_fireflies_creek.mesh = fq_creek
	_fireflies_creek.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies_creek.emission_box_extents = Vector3(5.4, 1.3, 7.6)
	_fireflies_creek.spread = 180.0
	_fireflies_creek.gravity = Vector3.ZERO
	_fireflies_creek.initial_velocity_min = 0.06
	_fireflies_creek.initial_velocity_max = 0.20
	%EcologyRoot.add_child(_fireflies_creek)

	# ---- West Ravine Stone-Slab Bridge Cascade Mist & North Bay Morning Mist ----
	var mist_tex := _make_radial_glow_tex(
		Color(0.95, 0.98, 0.97, 0.34),
		Color(0.88, 0.95, 0.94, 0.18),
		Color(0.82, 0.91, 0.90, 0.04)
	)
	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist_mat.albedo_texture = mist_tex
	mist_mat.albedo_color = Color(0.94, 0.98, 0.97, 0.55)
	var mist_q := QuadMesh.new()
	mist_q.size = Vector2(1.45, 1.05)
	mist_q.material = mist_mat

	_cascade_mist_upper = CPUParticles3D.new()
	_cascade_mist_upper.name = "WestRavineBridgeCascadeMist"
	_cascade_mist_upper.amount = 48
	_cascade_mist_upper.lifetime = 3.8
	_cascade_mist_upper.preprocess = 2.0
	_cascade_mist_upper.position = Vector3(-13.22, 0.28, -1.92)
	_cascade_mist_upper.mesh = mist_q
	_cascade_mist_upper.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_cascade_mist_upper.emission_box_extents = Vector3(1.85, 0.18, 1.35)
	_cascade_mist_upper.direction = Vector3(0.08, 0.85, -0.52)
	_cascade_mist_upper.spread = 42.0
	_cascade_mist_upper.gravity = Vector3(0.02, 0.06, -0.05)
	_cascade_mist_upper.initial_velocity_min = 0.12
	_cascade_mist_upper.initial_velocity_max = 0.32
	_cascade_mist_upper.scale_amount_min = 0.75
	_cascade_mist_upper.scale_amount_max = 1.65
	%EcologyRoot.add_child(_cascade_mist_upper)

	_cascade_mist_lower = CPUParticles3D.new()
	_cascade_mist_lower.name = "WestRavineLedgeSprayMist"
	_cascade_mist_lower.amount = 36
	_cascade_mist_lower.lifetime = 4.2
	_cascade_mist_lower.preprocess = 2.0
	_cascade_mist_lower.position = Vector3(-13.48, 0.34, 0.82)
	_cascade_mist_lower.mesh = mist_q
	_cascade_mist_lower.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_cascade_mist_lower.emission_box_extents = Vector3(1.65, 0.16, 1.45)
	_cascade_mist_lower.direction = Vector3(0.0, 0.80, -0.60)
	_cascade_mist_lower.spread = 45.0
	_cascade_mist_lower.gravity = Vector3(0.01, 0.05, -0.04)
	_cascade_mist_lower.initial_velocity_min = 0.10
	_cascade_mist_lower.initial_velocity_max = 0.26
	_cascade_mist_lower.scale_amount_min = 0.70
	_cascade_mist_lower.scale_amount_max = 1.45
	%EcologyRoot.add_child(_cascade_mist_lower)

	var bay_mist_q := QuadMesh.new()
	bay_mist_q.size = Vector2(3.8, 1.55)
	bay_mist_q.material = mist_mat
	_bay_mist_fx = CPUParticles3D.new()
	_bay_mist_fx.name = "NorthBayMorningMist"
	_bay_mist_fx.amount = 28
	_bay_mist_fx.lifetime = 8.5
	_bay_mist_fx.preprocess = 4.0
	_bay_mist_fx.position = Vector3(-0.6, 0.30, -16.8)
	_bay_mist_fx.mesh = bay_mist_q
	_bay_mist_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_bay_mist_fx.emission_box_extents = Vector3(10.5, 0.28, 4.2)
	_bay_mist_fx.direction = Vector3(0.85, 0.12, -0.25)
	_bay_mist_fx.spread = 28.0
	_bay_mist_fx.gravity = Vector3(0.02, 0.008, 0.0)
	_bay_mist_fx.initial_velocity_min = 0.08
	_bay_mist_fx.initial_velocity_max = 0.22
	%EcologyRoot.add_child(_bay_mist_fx)

	# ---- East Ridge Pavilion Drifting Golden Pollen & Longquan Celadon Tea Steam ----
	var pollen_tex := _make_radial_glow_tex(
		Color(1.0, 0.96, 0.78, 0.92),
		Color(1.0, 0.84, 0.44, 0.56),
		Color(0.95, 0.72, 0.28, 0.08)
	)
	var pollen_mat := StandardMaterial3D.new()
	pollen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pollen_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pollen_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pollen_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pollen_mat.albedo_texture = pollen_tex
	pollen_mat.albedo_color = Color(1.0, 0.90, 0.58, 0.72)
	var pollen_q := QuadMesh.new()
	pollen_q.size = Vector2(0.11, 0.11)
	pollen_q.material = pollen_mat

	_ridge_pollen_fx = CPUParticles3D.new()
	_ridge_pollen_fx.name = "EastRidgeGoldenPollen"
	_ridge_pollen_fx.amount = 68
	_ridge_pollen_fx.lifetime = 7.2
	_ridge_pollen_fx.preprocess = 3.5
	_ridge_pollen_fx.position = Vector3(12.8, 4.35, -2.2)
	_ridge_pollen_fx.mesh = pollen_q
	_ridge_pollen_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ridge_pollen_fx.emission_box_extents = Vector3(5.6, 1.65, 4.8)
	_ridge_pollen_fx.direction = Vector3(0.45, 0.25, -0.35)
	_ridge_pollen_fx.spread = 160.0
	_ridge_pollen_fx.gravity = Vector3(0.015, -0.012, -0.01)
	_ridge_pollen_fx.initial_velocity_min = 0.04
	_ridge_pollen_fx.initial_velocity_max = 0.16
	_ridge_pollen_fx.scale_amount_min = 0.60
	_ridge_pollen_fx.scale_amount_max = 1.45
	%EcologyRoot.add_child(_ridge_pollen_fx)

	var steam_q := QuadMesh.new()
	steam_q.size = Vector2(0.22, 0.28)
	steam_q.material = mist_mat
	_ridge_tea_steam_fx = CPUParticles3D.new()
	_ridge_tea_steam_fx.name = "RidgeCeladonTeaSteam"
	_ridge_tea_steam_fx.amount = 18
	_ridge_tea_steam_fx.lifetime = 2.6
	_ridge_tea_steam_fx.preprocess = 1.2
	_ridge_tea_steam_fx.position = Vector3(13.70, 3.80, -2.06)
	_ridge_tea_steam_fx.mesh = steam_q
	_ridge_tea_steam_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_ridge_tea_steam_fx.emission_sphere_radius = 0.08
	_ridge_tea_steam_fx.direction = Vector3(0.12, 1.0, -0.08)
	_ridge_tea_steam_fx.spread = 16.0
	_ridge_tea_steam_fx.gravity = Vector3(0.03, 0.10, -0.02)
	_ridge_tea_steam_fx.initial_velocity_min = 0.08
	_ridge_tea_steam_fx.initial_velocity_max = 0.16
	_ridge_tea_steam_fx.scale_amount_min = 0.55
	_ridge_tea_steam_fx.scale_amount_max = 1.35
	%EcologyRoot.add_child(_ridge_tea_steam_fx)

	_bamboo_leaves_fx = CPUParticles3D.new()
	_bamboo_leaves_fx.name = "DriftingBambooLeaves"
	_bamboo_leaves_fx.amount = 38
	_bamboo_leaves_fx.lifetime = 9.5
	_bamboo_leaves_fx.preprocess = 4.0
	_bamboo_leaves_fx.position = Vector3(-4.0, 6.2, -1.0)
	var lq := QuadMesh.new()
	lq.size = Vector2(0.15, 0.042)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.22, 0.37, 0.18, 0.92)
	lm.roughness = 0.68
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lq.material = lm
	_bamboo_leaves_fx.mesh = lq
	_bamboo_leaves_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_bamboo_leaves_fx.emission_box_extents = Vector3(16.0, 2.2, 16.0)
	_bamboo_leaves_fx.direction = Vector3(0.65, -0.35, -0.25)
	_bamboo_leaves_fx.spread = 30.0
	_bamboo_leaves_fx.gravity = Vector3(0.06, -0.18, -0.04)
	_bamboo_leaves_fx.initial_velocity_min = 0.22
	_bamboo_leaves_fx.initial_velocity_max = 0.48
	_bamboo_leaves_fx.angular_velocity_min = -45.0
	_bamboo_leaves_fx.angular_velocity_max = 45.0
	%EcologyRoot.add_child(_bamboo_leaves_fx)


func _enhance_hm08_character_materials(root_node: Node3D) -> void:
	if root_node == null:
		return
	for mi: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var mname := mi.name.to_lower()
		for s_idx in mi.mesh.get_surface_count():
			var base_mat := mi.get_active_material(s_idx)
			if not (base_mat is StandardMaterial3D):
				continue
			var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			var rname := dup.resource_name.to_lower()
			if "low-poly" in mname or "low-poly" in rname or "eye" in rname:
				# Crisp cinema corneal catchlight on hm08 eyeball
				dup.roughness = 0.05
				dup.metallic_specular = 0.92
				dup.clearcoat_enabled = true
				dup.clearcoat = 0.88
				dup.clearcoat_roughness = 0.04
			elif "skin" in rname or "faceandhands" in mname:
				dup.albedo_color = Color(0.95, 0.91, 0.88)
				dup.roughness = 0.62
				dup.metallic_specular = 0.28
				dup.rim_enabled = true
				dup.rim = 0.22
				dup.rim_tint = 0.45
			elif "bob" in mname or "hair" in rname:
				dup.roughness = 0.44
				dup.rim_enabled = true
				dup.rim = 0.24
				dup.rim_tint = 0.35
			elif "binoclens" in rname:
				dup.roughness = 0.08
				dup.metallic = 0.55
				dup.albedo_color = Color(0.18, 0.42, 0.38)
			else:
				dup.rim_enabled = true
				dup.rim = 0.18
				dup.rim_tint = 0.40
			mi.set_surface_override_material(s_idx, dup)


func _setup_player() -> void:
	player.reduced_motion = EntryPreferences.reduced_motion
	# Calibrated to Fieldworker WALK_STRIDE = 1.48 & JOG_STRIDE = 2.13 for authentic hm08 walk gait with zero fast-forward
	player.walk_speed = 1.72
	player.jog_speed = 3.20
	_enhance_hm08_character_materials(player)
	player.use_heightfield(walkable_height_at, can_walk_step)
	player.moved.connect(_on_player_moved)
	player.route_finished.connect(func(reached: bool) -> void:
		_walk_ring.visible = false
		if reached and not _pending_walk_vista.is_empty():
			var target_v := _pending_walk_vista
			_pending_walk_vista = ""
			enter_contemplation(target_v)
	)


func _reset_footstep_anchor(pos: Vector3) -> void:
	_last_foot_xz = Vector2(pos.x, pos.z)
	_has_last_foot = true
	_footstep_accum = 0.0


func _on_player_moved(feet: Vector3) -> void:
	var cur_xz := Vector2(feet.x, feet.z)
	if not _has_last_foot:
		_last_foot_xz = cur_xz
		_has_last_foot = true
		return
	var step_d := cur_xz.distance_to(_last_foot_xz)
	_last_foot_xz = cur_xz
	if play_mode != PlayMode.ROAM or step_d > 0.85 or step_d <= 0.0005:
		return
	_footstep_accum += step_d
	var half_stride := 1.163 if player.pose == &"jog" else 0.884
	if _footstep_accum < half_stride:
		return
	_footstep_accum = fmod(_footstep_accum, half_stride)
	_footstep_left = not _footstep_left
	if _sfx_footstep == null or DisplayServer.get_name() == "headless":
		return
	var x := cur_xz.x
	var z := cur_xz.y
	var on_pier := (z >= -18.25 and z <= -10.65 and absf(x - (-1.30)) <= 1.82)
	var on_stone := (x >= -16.95 and x <= -9.45 and absf(z - (-1.20)) <= 0.95) or (absf(x - 13.80) <= 2.30 and absf(z - (-2.00)) <= 2.30)
	if on_pier:
		_sfx_footstep.stream = _step_pier_wav
		_sfx_footstep.volume_db = -17.5 if player.pose == &"jog" else -20.5
	elif on_stone:
		_sfx_footstep.stream = _step_stone_wav
		_sfx_footstep.volume_db = -17.0 if player.pose == &"jog" else -20.0
	else:
		_sfx_footstep.stream = _step_moss_wav
		_sfx_footstep.volume_db = -18.5 if player.pose == &"jog" else -21.5
	_sfx_footstep.pitch_scale = (0.96 if _footstep_left else 1.04) * (1.08 if player.pose == &"jog" else 1.0)
	_sfx_footstep.play()


func _restore_arrival_pose() -> void:
	var resume: Dictionary = entry.get("resume", {})
	if resume.has("x") and resume.has("z"):
		var rx := clampf(float(resume["x"]), -21.0, 21.0)
		var rz := clampf(float(resume["z"]), -17.8, 20.5)
		var ry := walkable_height_at(Vector2(rx, rz))
		cam_yaw = float(resume.get("yaw", -0.18))
		cam_pitch = clampf(float(resume.get("pitch", 0.20)), -0.15, 0.65)
		var rpos := Vector3(rx, ry, rz)
		player.place(rpos, cam_yaw)
		_reset_footstep_anchor(rpos)
	else:
		var start_xz := Vector2(-0.2, 1.8)
		var spos := Vector3(start_xz.x, walkable_height_at(start_xz), start_xz.y)
		player.place(spos, -0.12)
		_reset_footstep_anchor(spos)
		cam_yaw = -0.12
		cam_pitch = 0.20
	TaskLink.remember(SITE_ID, _current_pose())


func _current_pose() -> Dictionary:
	return {
		"x": snappedf(player.global_position.x, 0.01),
		"z": snappedf(player.global_position.z, 0.01),
		"yaw": snappedf(cam_yaw, 0.001),
		"pitch": snappedf(cam_pitch, 0.001),
	}


func _setup_audio() -> void:
	_sfx_paper = AudioStreamPlayer.new()
	_sfx_paper.stream = SFX_TURN
	_sfx_paper.volume_db = -13.5
	add_child(_sfx_paper)

	_sfx_stamp = AudioStreamPlayer.new()
	_sfx_stamp.stream = SFX_STAMP
	_sfx_stamp.volume_db = -8.0
	add_child(_sfx_stamp)

	_sfx_chime = AudioStreamPlayer.new()
	_sfx_chime.volume_db = -11.0
	add_child(_sfx_chime)

	OrientalSfxSuite.attach_scene(self)
	_sfx_paper.bus = OrientalSfxSuite.safe_bus("SFX")
	_sfx_stamp.bus = OrientalSfxSuite.safe_bus("SFX")
	_sfx_chime.bus = OrientalSfxSuite.safe_bus("UI")
	_sfx_chime.stream = OrientalSfxSuite.stream("jade_pin")
	_step_stone_wav = OrientalSfxSuite.stream("step_stone_0")
	_step_moss_wav = OrientalSfxSuite.stream("step_earth_0")
	_step_pier_wav = OrientalSfxSuite.stream("step_wood_0")
	_sfx_footstep = AudioStreamPlayer.new()
	_sfx_footstep.bus = OrientalSfxSuite.safe_bus("SFX")
	_sfx_footstep.stream = _step_moss_wav
	_sfx_footstep.volume_db = -16.5
	add_child(_sfx_footstep)

	if DisplayServer.get_name() != "headless":
		_amb_creek = OrientalSfxSuite.add_ambience_loop(self, "creek_water", -19.5, 1.3)
		_amb_crickets = OrientalSfxSuite.add_ambience_loop(self, "night_crickets", -21.0, 1.5)
		_wind = AudioStreamPlayer.new()
		_wind.bus = OrientalSfxSuite.safe_bus("Ambience")
		_wind.stream = AMBIENCE_WIND
		_wind.volume_db = -21.0
		_wind.finished.connect(_wind.play.bind(0.0))
		add_child(_wind)
		_wind.play()

		_bgm = AudioStreamPlayer.new()
		_bgm.add_to_group("field_task_score")
		_bgm.bus = OrientalSfxSuite.safe_bus("Music")
		if BGM_SANCTUARY is AudioStreamOggVorbis:
			var dup_stream := BGM_SANCTUARY.duplicate() as AudioStreamOggVorbis
			dup_stream.loop = true
			_bgm.stream = dup_stream
		else:
			_bgm.stream = BGM_SANCTUARY
		_bgm.volume_db = -36.0
		_bgm.finished.connect(_bgm.play.bind(0.0))
		add_child(_bgm)
		_bgm.play()
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_bgm, "volume_db", -12.0, 1.4)


func _connect_ui() -> void:
	%TopRightActions.set_map_back_text(String(entry.get("back", "")))
	%TopRightActions.map_requested.connect(_leave_scene)
	%TopRightActions.escape_handler = _close_focused_view
	%JournalDrawer.bind_top_actions(%TopRightActions)
	%JournalDrawer.set_header(_text("journal_title"), _text("journal_subtitle"))
	EntryPreferences.subtitles_changed.connect(func(_enabled: bool) -> void: _sync_state(false))

	%NavMist.pressed.connect(_on_vista_requested.bind("vista_mist"))
	%NavCreek.pressed.connect(_on_vista_requested.bind("vista_creek"))
	%NavRidge.pressed.connect(_on_vista_requested.bind("vista_ridge"))
	%NavFirefly.pressed.connect(_on_vista_requested.bind("vista_firefly"))

	%PromptBtn.pressed.connect(func() -> void: enter_contemplation(nearest_vista))
	%BtnEnterNearest.pressed.connect(func() -> void: enter_contemplation(nearest_vista))
	%BtnBioRoam.pressed.connect(func() -> void: inspect_bio_indicator(nearest_vista))
	%BtnViewMode.pressed.connect(_toggle_view_style)
	%BtnMood.pressed.connect(_cycle_mood_override)

	%BtnStampVista.pressed.connect(perform_stamp_vista)
	%BtnBioVista.pressed.connect(toggle_vista_bio_note)
	%BtnExitVista.pressed.connect(exit_contemplation)


# ---- Bio-Indicator Species Macro Observation (博物察看) ----

func _bio_count() -> int:
	var n := 0
	for k: String in _bio_observed:
		if bool(_bio_observed[k]):
			n += 1
	return n


func _record_observation(vista_key: String) -> bool:
	var op := vista_key.replace("vista_", "bio_")
	if bool(TaskLink.entry(TASK).get("record", {}).get(op, false)):
		return true
	if not TaskLink.submit(op):
		return false
	TaskLink.remember(SITE_ID, _current_pose())
	return true


func inspect_bio_indicator(vista_key: String) -> void:
	if not vistas.has(vista_key) or not _record_observation(vista_key):
		return
	_sfx_chime.play()
	if _bio_markers_3d.has(vista_key):
		(_bio_markers_3d[vista_key]["node"] as Node3D).visible = true
		(_bio_markers_3d[vista_key]["label"] as Label3D).visible = (play_mode == PlayMode.ROAM)

	var vdata: Dictionary = vistas[vista_key]
	if play_mode == PlayMode.CONTEMPLATE:
		_vista_bio_mode = true
		_sync_state(false)
		return

	_roam_bio_vista = vista_key
	_roam_bio_origin = Vector2(player.global_position.x, player.global_position.z)
	nearest_vista = vista_key
	%BioRoamOverlay.visible = true
	%BioRoamTag.text = _text("notebook") + String(vdata["full_name"])
	%BioRoamTitle.text = String(vdata["bio_title"])
	%BioRoamBody.text = String(vdata["bio_detail"])
	_speaker = _text("species_guide")
	_guide_line = String(vdata["bio_dialogue"])

	# Gently orient view yaw toward the ecological micro-habitat spot
	var spot: Vector3 = vdata["bio_spot"]
	var delta_xz := Vector2(spot.x - player.global_position.x, spot.z - player.global_position.z)
	if delta_xz.length() > 0.25:
		cam_yaw = atan2(-delta_xz.x, -delta_xz.y)
	_sync_state(false)


func toggle_vista_bio_note() -> void:
	if play_mode != PlayMode.CONTEMPLATE:
		inspect_bio_indicator(nearest_vista)
		return
	if not bool(_bio_observed[active_vista]):
		if not _record_observation(active_vista):
			return
		_vista_bio_mode = true
	else:
		_vista_bio_mode = not _vista_bio_mode
	_sfx_chime.play()
	if _bio_markers_3d.has(active_vista):
		(_bio_markers_3d[active_vista]["node"] as Node3D).visible = _vista_bio_mode
		(_bio_markers_3d[active_vista]["label"] as Label3D).visible = false
	_sync_state(false)


# ---- Vista Navigation & 2.39:1 Contemplation Mode ----

func _on_vista_requested(vista_key: String) -> void:
	if not vistas.has(vista_key):
		return
	if play_mode == PlayMode.CONTEMPLATE:
		enter_contemplation(vista_key)
		return
	var stand: Vector3 = vistas[vista_key]["stand"]
	var dist := Vector2(player.global_position.x - stand.x, player.global_position.z - stand.z).length()
	if dist <= INTERACT_RANGE * 1.15 or EntryPreferences.reduced_motion:
		var spos := Vector3(stand.x, walkable_height_at(Vector2(stand.x, stand.z)), stand.z)
		player.place(spos, float(vistas[vista_key]["stand_yaw"]))
		_reset_footstep_anchor(spos)
		enter_contemplation(vista_key)
	else:
		if dist <= 13.5:
			_pending_walk_vista = vista_key
			var mid := Vector2(player.global_position.x, player.global_position.z).lerp(Vector2(stand.x, stand.z), 0.5)
			var pts := PackedVector2Array()
			if can_walk_step(Vector2.ZERO, mid):
				pts.append(mid)
			pts.append(Vector2(stand.x, stand.z))
			player.follow_path(pts)
			_show_walk_ring(Vector3(stand.x, walkable_height_at(Vector2(stand.x, stand.z)) + 0.04, stand.z))
		else:
			var spos2 := Vector3(stand.x, walkable_height_at(Vector2(stand.x, stand.z)), stand.z)
			player.place(spos2, float(vistas[vista_key]["stand_yaw"]))
			_reset_footstep_anchor(spos2)
			enter_contemplation(vista_key)


func enter_contemplation(vista_key: String) -> void:
	if not vistas.has(vista_key):
		return
	_pending_walk_vista = ""
	player.stop()
	_walk_ring.visible = false
	active_vista = vista_key
	play_mode = PlayMode.CONTEMPLATE
	_vista_bio_mode = false
	_contemplate_elapsed = 0.0

	for k: String in _bio_markers_3d:
		(_bio_markers_3d[k]["node"] as Node3D).visible = false

	var vdata: Dictionary = vistas[vista_key]
	var stand: Vector3 = vdata["stand"]
	var spos := Vector3(stand.x, walkable_height_at(Vector2(stand.x, stand.z)), stand.z)
	player.place(spos, float(vdata["stand_yaw"]))
	_reset_footstep_anchor(spos)
	player.visible = false
	if _npc_lin != null:
		_npc_lin.visible = false
	_sfx_paper.play()
	if _amb_creek != null and _amb_crickets != null:
		_amb_creek.volume_db = -14.5 if vista_key == "vista_creek" else -20.5
		_amb_crickets.volume_db = -13.5 if vista_key == "vista_firefly" else -22.5
	if VISTA_VOICE_MAP.has(vista_key):
		_play_voice_hook(String(VISTA_VOICE_MAP[vista_key]))

	%WaypointsRoot.visible = false
	%RoamHUD.visible = false
	%PinLayer.visible = false
	%TopBar.visible = false
	%ContemplationLayer.visible = true
	_update_letterbox()
	_sync_state(false)


func _close_focused_view() -> bool:
	if play_mode == PlayMode.CONTEMPLATE:
		exit_contemplation()
		return true
	if not _roam_bio_vista.is_empty():
		_roam_bio_vista = ""
		%BioRoamOverlay.hide()
		_sync_state(false)
		return true
	return false


func exit_contemplation() -> void:
	if _busy_stamp:
		return
	play_mode = PlayMode.ROAM
	_vista_bio_mode = false
	player.visible = (view_style == ViewStyle.THIRD_PERSON)
	if _npc_lin != null:
		_npc_lin.visible = true
	%WaypointsRoot.visible = true
	%ContemplationLayer.visible = false
	%RoamHUD.visible = true
	%PinLayer.visible = true
	%TopBar.visible = true
	var vdata: Dictionary = vistas[active_vista]
	cam_yaw = float(vdata["stand_yaw"])
	_sfx_paper.play()
	_sync_state(false)


func perform_stamp_vista() -> void:
	if _busy_stamp or play_mode != PlayMode.CONTEMPLATE:
		return
	entry = TaskLink.entry(TASK)
	var stamped_vista := active_vista
	if stamped_vista not in entry.get("available", []) or not TaskLink.submit(stamped_vista):
		return
	TaskLink.remember(SITE_ID, _current_pose())
	_busy_stamp = true
	_sfx_stamp.play()
	if not EntryPreferences.reduced_motion:
		%SealStampRect.visible = true
		%SealStampRect.modulate = Color(1, 1, 1, 0.0)
		%SealStampRect.scale = Vector2(1.65, 1.65)
		%SealStampRect.rotation = -0.16
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(%SealStampRect, "scale", Vector2.ONE, 0.28)
		tw.tween_property(%SealStampRect, "modulate:a", 0.92, 0.18)
		tw.tween_property(%SealStampRect, "rotation", -0.06, 0.28)
		await tw.finished
	_busy_stamp = false
	_sync_state(false)
	if active_vista == stamped_vista and VISTA_VOICE_MAP.has(stamped_vista) and (_voice_player == null or not bool(_voice_player.call("is_speaking"))):
		_play_voice_hook(String(VISTA_VOICE_MAP[active_vista]))


func _toggle_view_style() -> void:
	view_style = ViewStyle.FIRST_PERSON if view_style == ViewStyle.THIRD_PERSON else ViewStyle.THIRD_PERSON
	if play_mode == PlayMode.ROAM:
		player.visible = (view_style == ViewStyle.THIRD_PERSON)
	%BtnViewMode.text = _text("first_person") if view_style == ViewStyle.FIRST_PERSON else _text("third_person")


func _cycle_mood_override() -> void:
	match mood_override:
		MoodOverride.AUTO:
			mood_override = MoodOverride.TWILIGHT
			%BtnMood.text = _text("twilight")
		MoodOverride.TWILIGHT:
			mood_override = MoodOverride.DAYLIGHT
			%BtnMood.text = _text("daylight")
		MoodOverride.DAYLIGHT:
			mood_override = MoodOverride.AUTO
			%BtnMood.text = _text("auto_mood")


func _update_letterbox() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var target_cinema_h := vp.x / 2.39
	var bar_h := clampf((vp.y - target_cinema_h) * 0.5, 56.0, vp.y * 0.22)
	%LetterboxTop.offset_bottom = bar_h
	%LetterboxBottom.offset_top = -bar_h
	%WatermarkVeil.offset_bottom = -(bar_h + 2.0)
	%WatermarkVeil.offset_top = -(bar_h + 194.0)
	%PoemWatermark.offset_bottom = -(bar_h + 14.0)
	%PoemWatermark.offset_top = -(bar_h + 188.0)
	%VistaSealCluster.offset_bottom = -(bar_h + 14.0)
	%VistaSealCluster.offset_top = -(bar_h + 68.0)


func _sync_state(_initial := false) -> void:
	entry = TaskLink.entry(TASK)
	var record: Dictionary = entry.get("record", {})
	var done_count := 0
	for k: String in VISTA_ORDER:
		_bio_observed[k] = record.get(k.replace("vista_", "bio_"), false)
		if bool(record.get(k, false)):
			done_count += 1
	var all_done := bool(record.get("done", false))
	var bio_cnt := _bio_count()

	var steps := []
	for vista: String in VISTA_ORDER:
		var observed := bool(_bio_observed[vista])
		steps.append({"text": "%s · %s" % [vistas[vista]["short"], _text("observation_done") if observed else _text("observation_open")], "done": bool(record.get(vista, false))})
	%JournalDrawer.set_steps(steps)
	%JournalDrawer.set_footer_note(_text("journal_counts") % [done_count, bio_cnt])
	%MeterStrip.set_standard_readings(entry.get("progress", {}), _text("vista_count") % done_count)
	%MeterStrip.visible = play_mode == PlayMode.ROAM

	var nav_nodes := {
		"vista_mist": %NavMist,
		"vista_creek": %NavCreek,
		"vista_ridge": %NavRidge,
		"vista_firefly": %NavFirefly,
	}
	var nav_short := {
		"vista_mist": _text("north"),
		"vista_creek": _text("west"),
		"vista_ridge": _text("east"),
		"vista_firefly": _text("south"),
	}

	for k: String in VISTA_ORDER:
		var stamped := bool(record.get(k, false))
		var short_name: String = vistas[k]["short"]

		var nav_btn: Button = nav_nodes[k]
		nav_btn.text = ("◆" if stamped else "") + String(nav_short[k])
		nav_btn.theme_type_variation = &"MapAction" if (play_mode == PlayMode.CONTEMPLATE and active_vista == k) else &""

		if _beacon_rings.has(k):
			var rm: StandardMaterial3D = _beacon_rings[k]["mat"]
			rm.albedo_color = Color(0.88, 0.74, 0.44, 0.68) if stamped else Color(0.56, 0.92, 0.78, 0.86)
		if _pin_buttons.has(k):
			var pbtn: Button = _pin_buttons[k]
			pbtn.text = ("◆ " if stamped else "◇ ") + short_name

	if _roam_bio_vista.is_empty():
		_speaker = _text("guide")
		if all_done:
			_guide_line = _text("introduction_complete")
		elif done_count == 0:
			_guide_line = _text("introduction_fresh")
		else:
			_guide_line = _text("introduction_partial") % done_count

	if play_mode == PlayMode.ROAM and EntryPreferences.subtitles_enabled:
		%Dialogue.show_beat(_speaker, _guide_line, [], {"instant": true, "show_continue": false, "capture_confirm_keys": false})
	else:
		%Dialogue.hide_dialogue()

	# Populate 2.39:1 Frameless Calligraphy Watermark (zero white card blocking pavilion or fireflies!)
	var vdata: Dictionary = vistas[active_vista]
	var is_stamped := bool(record.get(active_vista, false))
	%VistaOrderTag.text = vdata["order_tag"]
	%VistaSeasonTag.text = (_text("study_recorded") if _vista_bio_mode else String(vdata["season_tag"]))
	%VistaPoemTitle.text = vdata["title"]
	if _vista_bio_mode:
		%VistaPoemLines.text = String(vdata["bio_title"])
		%VistaEcoNote.text = String(vdata["bio_detail"])
		%BtnBioVista.text = _text("back_to_poem")
	else:
		%VistaPoemLines.text = String(vdata["poem"])
		%VistaEcoNote.text = String(vdata["eco"])
		%BtnBioVista.text = (_text("open_study") if bool(_bio_observed[active_vista]) else _text("observe"))
	%CinematicCaption.text = vdata["caption"]

	%SealStampRect.visible = is_stamped
	if is_stamped:
		%SealStampRect.modulate = Color(1, 1, 1, 0.90)
		%SealStampRect.scale = Vector2.ONE
		%SealStampRect.rotation = -0.06
		%BtnStampVista.disabled = true
		%BtnStampVista.text = _text("stamp_done")
	else:
		%BtnStampVista.disabled = false
		%BtnStampVista.text = _text("stamp")

	_update_roam_ink_rows()


func _update_roam_ink_rows() -> void:
	if not _ink_rows.has(%BtnEnterNearest) or not _ink_rows.has(%BtnBioRoam):
		return
	var vdata: Dictionary = vistas[nearest_vista]
	var record: Dictionary = entry.get("record", {})
	var st_enter: Dictionary = _ink_rows[%BtnEnterNearest]
	st_enter["label"] = _text("enter_vista") + String(vdata["full_name"])
	st_enter["done"] = bool(record.get(nearest_vista, false))
	%BtnEnterNearest.queue_redraw()

	var st_bio: Dictionary = _ink_rows[%BtnBioRoam]
	st_bio["label"] = String(vdata["bio_action"])
	st_bio["done"] = bool(_bio_observed.get(nearest_vista, false))
	st_bio["active"] = (_roam_bio_vista == nearest_vista)
	%BtnBioRoam.queue_redraw()


# ---- Frame & Physics Loops ----

func _hud_modal_open() -> bool:
	return %TopRightActions.is_journal_open() or %TopRightActions.is_quick_settings_open() or %Dialogue.is_history_open()


func _physics_process(delta: float) -> void:
	if _hud_modal_open():
		return
	if play_mode == PlayMode.ROAM:
		var axis := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
		if axis.length_squared() > 0.001:
			_pending_walk_vista = ""
			_walk_ring.visible = false
		player.view_yaw = cam_yaw
		player.advance(delta, axis.rotated(-cam_yaw), Input.is_key_pressed(KEY_SHIFT))


func _process(delta: float) -> void:
	_update_camera(delta, false)
	_update_npc_facing_and_motion(delta)
	_update_nearest_vista()
	_update_atmosphere(delta, false)
	_animate_ecology(delta)
	_update_floating_pins()


func _update_nearest_vista() -> void:
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var best_k := "vista_mist"
	var best_d := INF
	var look_fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw)).normalized()
	var best_score := INF
	for k: String in VISTA_ORDER:
		var bpos: Vector3 = vistas[k]["beacon"]
		var d := p2.distance_to(Vector2(bpos.x, bpos.z))
		var to_v := (Vector2(bpos.x, bpos.z) - p2).normalized()
		var align_bonus := look_fwd.dot(to_v) * (6.5 if d > 6.5 else 1.2)
		var score := d - align_bonus
		if score < best_score:
			best_score = score
			best_d = d
			best_k = k
	if not _roam_bio_vista.is_empty() and p2.distance_to(_roam_bio_origin) < 0.75:
		best_k = _roam_bio_vista
	if best_k != nearest_vista:
		nearest_vista = best_k
		if not _roam_bio_vista.is_empty() and _roam_bio_vista != best_k:
			_roam_bio_vista = ""
			%BioRoamOverlay.visible = false
		_update_roam_ink_rows()
	var full_name: String = vistas[best_k]["full_name"]
	if play_mode == PlayMode.ROAM and best_d <= INTERACT_RANGE:
		%PromptPill.visible = true
		%PromptLabel.text = _text("nearby") % full_name
	else:
		%PromptPill.visible = false


func _target_dusk_factor() -> float:
	if mood_override == MoodOverride.TWILIGHT:
		return 1.0
	if mood_override == MoodOverride.DAYLIGHT:
		return 0.0
	if play_mode == PlayMode.CONTEMPLATE:
		return 1.0 if bool(vistas[active_vista]["wants_dusk"]) else 0.0
	return _smoothstepf(7.5, 12.8, player.global_position.z)


func _update_atmosphere(delta: float, instant: bool) -> void:
	var target_dusk := _target_dusk_factor()
	var rate := 1.0 if (instant or EntryPreferences.reduced_motion) else clampf(delta * 1.65, 0.0, 1.0)
	_dusk_blend = lerpf(_dusk_blend, target_dusk, rate)

	var d := _dusk_blend
	if _sky_mat:
		_sky_mat.set_shader_parameter("sunset", sin(d * PI) * 0.55)
		_sky_mat.set_shader_parameter("dusk", d)
		_sky_mat.set_shader_parameter("mist", lerpf(0.16, 0.08, d))
		_sky_mat.set_shader_parameter("zenith_color", Color(0.15, 0.44, 0.63).lerp(Color(0.05, 0.11, 0.22), d))
		_sky_mat.set_shader_parameter("horizon_color", Color(0.74, 0.86, 0.83).lerp(Color(0.14, 0.25, 0.38), d))

	var env: Environment = (%WorldEnv as WorldEnvironment).environment
	if env:
		env.ambient_light_energy = lerpf(0.46, 0.34, d)
		env.ambient_light_color = Color(0.75, 0.85, 0.83).lerp(Color(0.22, 0.34, 0.52), d)
		env.fog_light_color = Color(0.75, 0.84, 0.81).lerp(Color(0.09, 0.16, 0.25), d)
		env.fog_density = lerpf(0.0060, 0.0082, d)
		env.tonemap_exposure = lerpf(0.84, 0.86, d)

	%SunLight.light_energy = lerpf(0.62, 0.22, d)
	%SunLight.light_color = Color(1.0, 0.95, 0.85).lerp(Color(0.48, 0.64, 0.90), d)
	%SkyFill.light_energy = lerpf(0.22, 0.14, d)

	if _water_mat:
		_water_mat.set_shader_parameter("dusk_factor", d)
		_water_mat.set_shader_parameter("shallow", Color(0.15, 0.40, 0.35).lerp(Color(0.07, 0.20, 0.26), d))
		_water_mat.set_shader_parameter("deep", Color(0.05, 0.19, 0.22).lerp(Color(0.03, 0.09, 0.16), d))
		_water_mat.set_shader_parameter("sky_reflect", Color(0.52, 0.68, 0.67).lerp(Color(0.18, 0.30, 0.44), d))
	for gm: ShaderMaterial in _ground_mats:
		gm.set_shader_parameter("dusk_factor", d)
	for fm: ShaderMaterial in _foliage_mats:
		fm.set_shader_parameter("dusk_factor", d)
	for rm: ShaderMaterial in _ridge_mats:
		rm.set_shader_parameter("dusk_factor", d)
	if _godray_mat:
		_godray_mat.set_shader_parameter("intensity", lerpf(0.056, 0.0, clampf(d * 1.35, 0.0, 1.0)))
	if _lantern_mat:
		_lantern_mat.emission_energy_multiplier = lerpf(0.16, 0.88, d)
	for omni: OmniLight3D in _lantern_lights:
		omni.light_energy = lerpf(0.06, 0.95, d)
	for hmat: StandardMaterial3D in _lantern_halos:
		hmat.albedo_color = Color(1.0, 0.78, 0.40, lerpf(0.08, 0.62, d))
	if _lin_key_light != null:
		_lin_key_light.light_color = Color(1.0, 0.90, 0.74).lerp(Color(1.0, 0.80, 0.52), d)
		_lin_key_light.light_energy = lerpf(0.32, 0.84, d)
	if _lin_fill_light != null:
		_lin_fill_light.light_energy = lerpf(0.14, 0.26, d)
	if _lin_rim_light != null:
		_lin_rim_light.light_color = Color(0.70, 0.88, 1.0).lerp(Color(0.46, 0.72, 1.0), d)
		_lin_rim_light.light_energy = lerpf(0.48, 0.74, d)


func _animate_ecology(delta: float) -> void:
	if EntryPreferences.reduced_motion:
		return
	var sec := Time.get_ticks_msec() * 0.001

	for k: String in _beacon_rings:
		var info: Dictionary = _beacon_rings[k]
		var ring: MeshInstance3D = info["ring"]
		var gem: MeshInstance3D = info["gem"]
		ring.scale = Vector3.ONE * (1.0 + 0.08 * sin(sec * 2.6 + float(k.hash() % 7)))
		gem.position.y = 0.56 + 0.07 * sin(sec * 2.2 + float(k.hash() % 5))
		gem.rotation.y = sec * 0.9

	for k: String in _bio_markers_3d:
		var binfo: Dictionary = _bio_markers_3d[k]
		var bnode: Node3D = binfo["node"]
		if bnode.visible:
			var bring: MeshInstance3D = binfo["ring"]
			bring.scale = Vector3.ONE * (1.0 + 0.14 * sin(sec * 3.1))

	if _walk_ring and _walk_ring.visible:
		_walk_ring_timer += delta
		_walk_ring.scale = Vector3.ONE * (0.85 + 0.22 * sin(_walk_ring_timer * 5.0))

	for i in _water_ripples.size():
		var rp: MeshInstance3D = _water_ripples[i]
		var phase := fposmod(sec * 0.42 + i * 0.27, 1.0)
		rp.scale = Vector3.ONE * lerpf(0.55, 2.15, phase)

	# Dual-layer asynchronous firefly pulsing (near warm-gold + far emerald-jade)
	var base_ff := 0.16 + 0.84 * _dusk_blend
	if _firefly_near_mat:
		var pulse_near := 0.66 + 0.34 * sin(sec * 2.65 + 0.4) * cos(sec * 1.18)
		_firefly_near_mat.albedo_color = Color(1.0, 0.88, 0.34, clampf(base_ff * pulse_near, 0.0, 0.98))
	if _firefly_far_mat:
		var pulse_far := 0.64 + 0.36 * sin(sec * 2.05 + 2.1) * cos(sec * 0.94 + 1.1)
		_firefly_far_mat.albedo_color = Color(0.38, 1.0, 0.62, clampf(base_ff * pulse_far, 0.0, 0.94))
	if _firefly_creek_mat:
		var pulse_creek := 0.65 + 0.35 * sin(sec * 2.35 + 3.4)
		_firefly_creek_mat.albedo_color = Color(0.54, 1.0, 0.50, clampf(base_ff * pulse_creek, 0.0, 0.92))
	if _firefly_glade_light:
		var glade_breath := 0.72 + 0.28 * sin(sec * 1.85)
		_firefly_glade_light.light_energy = _dusk_blend * 0.36 * glade_breath

	if _ridge_pollen_fx:
		_ridge_pollen_fx.emitting = (_dusk_blend < 0.72)
	if _bamboo_leaves_fx:
		_bamboo_leaves_fx.emitting = (_dusk_blend < 0.75)

	for i in _egrets.size():
		var bird: Node3D = _egrets[i]
		var ang := sec * (0.14 + i * 0.02) + i * 2.1
		var rad := 16.5 + i * 4.5
		var bx := cos(ang) * rad
		var bz := -20.0 + sin(ang) * (rad * 0.58)
		var by := 8.8 + i * 1.4 + sin(sec * 0.7 + i) * 0.45
		var next_ang := ang + 0.05
		var nx := cos(next_ang) * rad
		var nz := -20.0 + sin(next_ang) * (rad * 0.58)
		bird.look_at_from_position(Vector3(bx, by, bz), Vector3(nx, by, nz), Vector3.UP)
		var flap := sin(sec * 4.6 + i * 1.7) * 26.0 * (1.0 - _dusk_blend * 0.5)
		var wl := bird.get_node_or_null("WingL") as Node3D
		var wr := bird.get_node_or_null("WingR") as Node3D
		if wl and wr:
			wl.rotation_degrees.z = flap
			wr.rotation_degrees.z = -flap


func _update_camera(delta: float, instant: bool) -> void:
	var target_eye: Vector3
	var target_look: Vector3
	var target_fov: float
	var sec := Time.get_ticks_msec() * 0.001

	if play_mode == PlayMode.CONTEMPLATE:
		_contemplate_elapsed += delta
		var vdata: Dictionary = vistas[active_vista]
		var orbit_t := 0.5 - 0.5 * cos(_contemplate_elapsed * 0.22)
		if EntryPreferences.reduced_motion:
			orbit_t = 0.35
		var eye_a: Vector3 = vdata["eye_a"]
		var eye_b: Vector3 = vdata["eye_b"]
		var look_a: Vector3 = vdata["look_a"]
		var look_b: Vector3 = vdata["look_b"]
		var breath := Vector3.ZERO
		if not EntryPreferences.reduced_motion:
			breath = Vector3(sin(sec * 0.55) * 0.035 + _mouse_norm.x * 0.14, cos(sec * 0.44) * 0.022 - _mouse_norm.y * 0.09, 0.0)
		target_eye = eye_a.lerp(eye_b, orbit_t) + breath
		target_look = look_a.lerp(look_b, orbit_t)
		target_fov = float(vdata["fov"]) - (3.5 if _vista_bio_mode else 0.0)
	else:
		var breath_y := 0.0 if EntryPreferences.reduced_motion else sin(sec * 1.15) * 0.018
		if view_style == ViewStyle.FIRST_PERSON:
			var head := player.global_position + Vector3(0.0, 1.58 + breath_y, 0.0)
			var forward := Vector3(-sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
			target_eye = head
			target_look = head + forward * 8.0
			target_fov = 54.0
		else:
			var anchor := player.global_position + Vector3(0.0, 1.32 + breath_y, 0.0)
			var offset := Vector3(
				sin(cam_yaw) * cos(cam_pitch) * cam_distance,
				sin(cam_pitch) * cam_distance,
				cos(cam_yaw) * cos(cam_pitch) * cam_distance
			)
			target_eye = anchor + offset
			var min_ground := walkable_height_at(Vector2(target_eye.x, target_eye.z)) + 0.42
			target_eye.y = maxf(target_eye.y, min_ground)
			target_look = anchor + Vector3(0.0, 0.12, 0.0)
			target_fov = 46.0

	var k := 1.0 if (instant or EntryPreferences.reduced_motion) else clampf(delta * (3.6 if play_mode == PlayMode.CONTEMPLATE else 8.5), 0.0, 1.0)
	_cam_eye = _cam_eye.lerp(target_eye, k)
	_cam_look = _cam_look.lerp(target_look, k)
	_cam_fov = lerpf(_cam_fov, target_fov, k)

	%Camera3D.fov = _cam_fov
	if _cam_eye.distance_squared_to(_cam_look) > 0.0001:
		%Camera3D.look_at_from_position(_cam_eye, _cam_look, Vector3.UP)


func _update_floating_pins() -> void:
	if play_mode != PlayMode.ROAM:
		return
	var vp := get_viewport().get_visible_rect()
	var cam := %Camera3D as Camera3D
	for k: String in VISTA_ORDER:
		var btn: Button = _pin_buttons[k]
		var world_p: Vector3 = vistas[k]["beacon"] + Vector3(0.0, 1.05, 0.0)
		if cam.is_position_behind(world_p):
			btn.visible = false
			continue
		var sp: Vector2 = cam.unproject_position(world_p)
		if sp.x < 48.0 or sp.x > vp.size.x - 48.0 or sp.y < 64.0 or sp.y > vp.size.y - 210.0:
			btn.visible = false
			continue
		btn.visible = true
		btn.reset_size()
		btn.position = sp - Vector2(btn.size.x * 0.5, btn.size.y * 0.5)


# ---- Input Handling ----

func _unhandled_input(event: InputEvent) -> void:
	if _hud_modal_open():
		return
	if event is InputEventMouseMotion:
		var vp := get_viewport().get_visible_rect().size
		if vp.x > 1.0 and vp.y > 1.0:
			_mouse_norm = (event.position / vp - Vector2(0.5, 0.5)) * 2.0
		if play_mode == PlayMode.ROAM and (_pointer_pressed or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0):
			if _pointer_pressed and event.position.distance_to(_pointer_down_pos) > 6.0:
				_orbit_dragging = true
			if _orbit_dragging or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
				cam_yaw -= event.relative.x * 0.0048
				var pitch_min := -0.45 if view_style == ViewStyle.FIRST_PERSON else 0.04
				var pitch_max := 0.55 if view_style == ViewStyle.FIRST_PERSON else 0.72
				cam_pitch = clampf(cam_pitch + event.relative.y * 0.0038, pitch_min, pitch_max)

	elif event is InputEventMouseButton:
		if play_mode == PlayMode.ROAM:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				cam_distance = clampf(cam_distance - 0.55, 1.8, 9.8)
				if cam_distance <= 1.85 and view_style == ViewStyle.THIRD_PERSON:
					_toggle_view_style()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				if view_style == ViewStyle.FIRST_PERSON:
					_toggle_view_style()
					cam_distance = 2.6
				else:
					cam_distance = clampf(cam_distance + 0.55, 1.8, 9.8)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pointer_pressed = true
					_orbit_dragging = false
					_pointer_down_pos = event.position
				else:
					var was_click := _pointer_pressed and not _orbit_dragging
					_pointer_pressed = false
					_orbit_dragging = false
					if was_click:
						_click_ground_to_walk(event.position)

	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			get_viewport().set_input_as_handled()
			if play_mode == PlayMode.CONTEMPLATE:
				toggle_vista_bio_note()
			else:
				inspect_bio_indicator(nearest_vista)
		elif event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
			if play_mode == PlayMode.ROAM:
				get_viewport().set_input_as_handled()
				var bpos: Vector3 = vistas[nearest_vista]["beacon"]
				var d := Vector2(player.global_position.x - bpos.x, player.global_position.z - bpos.z).length()
				if d <= INTERACT_RANGE * 1.35:
					enter_contemplation(nearest_vista)
				else:
					_on_vista_requested(nearest_vista)
			elif play_mode == PlayMode.CONTEMPLATE and event.keycode in [KEY_E, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				if not %BtnStampVista.disabled:
					perform_stamp_vista()
		elif event.keycode == KEY_V and play_mode == PlayMode.ROAM:
			get_viewport().set_input_as_handled()
			_toggle_view_style()


func _click_ground_to_walk(screen_pos: Vector2) -> void:
	var cam := %Camera3D as Camera3D
	var ray_o: Vector3 = cam.project_ray_origin(screen_pos)
	var ray_d: Vector3 = cam.project_ray_normal(screen_pos)
	if ray_d.y >= -0.02:
		return
	var best_pt := Vector3.ZERO
	var hit := false
	var prev_diff := 1.0
	for step_i in range(1, 90):
		var dist := float(step_i) * 0.45
		var p := ray_o + ray_d * dist
		var gh := walkable_height_at(Vector2(p.x, p.z))
		var diff := p.y - gh
		if diff <= 0.0 and prev_diff > 0.0:
			best_pt = Vector3(p.x, gh, p.z)
			hit = true
			break
		prev_diff = diff
	if not hit:
		return
	var target_xz := Vector2(best_pt.x, best_pt.z)
	if not can_walk_step(Vector2(player.global_position.x, player.global_position.z), target_xz):
		return
	_pending_walk_vista = ""
	for k: String in VISTA_ORDER:
		var bpos: Vector3 = vistas[k]["beacon"]
		if target_xz.distance_to(Vector2(bpos.x, bpos.z)) <= 1.85:
			_pending_walk_vista = k
			var st: Vector3 = vistas[k]["stand"]
			target_xz = Vector2(st.x, st.z)
			best_pt = Vector3(st.x, walkable_height_at(target_xz), st.z)
			break
	player.follow_path(PackedVector2Array([target_xz]))
	_show_walk_ring(best_pt + Vector3(0.0, 0.04, 0.0))


func _show_walk_ring(at: Vector3) -> void:
	_walk_ring.position = at
	_walk_ring_timer = 0.0
	_walk_ring.visible = true


func _leave_scene() -> void:
	if _voice_player != null and _voice_player.has_method("stop_line"):
		_voice_player.call("stop_line")
	TaskLink.remember(SITE_ID, _current_pose())
	if _bgm:
		_bgm.stop()
	if _wind:
		_wind.stop()
	TaskLink.leave()


const NPC_LIN_GLB := "res://assets/models/characters/npc_lin_zhixia.glb"
const VOICE_PLAYER_PATH := "res://src/audio/voice_line_player.gd"
const VISTA_VOICE_MAP := {
	"vista_mist": "sanctuary_mist",
	"vista_creek": "sanctuary_creek",
	"vista_ridge": "sanctuary_ridge",
	"vista_firefly": "sanctuary_firefly",
}

var _npc_lin: Node3D = null
var _npc_lin_anim: AnimationPlayer = null
var _lin_skel: Skeleton3D = null
var _lin_neck_idx := -1
var _lin_head_idx := -1
var _lin_gaze_yaw := 0.0
var _lin_gaze_pitch := 0.0
var _lin_active_clip := ""
var _lin_key_light: OmniLight3D = null
var _lin_fill_light: OmniLight3D = null
var _lin_rim_light: OmniLight3D = null
var _voice_player: Node = null
var _voice_badge: Label = null


func _load_character_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path)
		if packed is PackedScene:
			var inst := (packed as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(abs_p, st) == OK:
			var gen := doc.generate_scene(st)
			if gen is Node3D:
				return gen as Node3D
	if ResourceLoader.exists("res://characters/fieldworker/fieldworker.glb"):
		var fb := ResourceLoader.load("res://characters/fieldworker/fieldworker.glb") as PackedScene
		if fb != null:
			return fb.instantiate() as Node3D
	return null


func _play_npc_clip(clip_name: String) -> void:
	if _npc_lin_anim == null:
		return
	var candidates: Array[String] = [clip_name, "idle"]
	for c in candidates:
		for anim_key: StringName in _npc_lin_anim.get_animation_list():
			var low := String(anim_key).to_lower()
			if low == c or low.ends_with("/" + c):
				var key_str := String(anim_key)
				var anim_res := _npc_lin_anim.get_animation(anim_key)
				if anim_res != null:
					anim_res.loop_mode = Animation.LOOP_LINEAR
				if _lin_active_clip != key_str or not _npc_lin_anim.is_playing():
					_lin_active_clip = key_str
					_npc_lin_anim.play(anim_key, 0.28)
				_npc_lin_anim.speed_scale = 0.0 if EntryPreferences.reduced_motion else 1.0
				return


func _setup_npc_and_voice() -> void:
	var npc_xz := Vector2(-1.45, 0.95)
	_npc_lin = Node3D.new()
	_npc_lin.name = "LinZhixiaHeroNPC"
	CharacterLiveliness.attach(_npc_lin, 104)
	_npc_lin.position = Vector3(npc_xz.x, walkable_height_at(npc_xz), npc_xz.y)
	var look_dir := Vector3(-0.2, _npc_lin.position.y, 1.8) - _npc_lin.position
	_npc_lin.rotation.y = atan2(look_dir.x, look_dir.z)
	add_child(_npc_lin)

	var model := _load_character_glb(NPC_LIN_GLB)
	if model != null:
		_enhance_hm08_character_materials(model)
		_npc_lin.add_child(model)
		_lin_skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _lin_skel != null:
			_lin_neck_idx = _lin_skel.find_bone("Neck")
			_lin_head_idx = _lin_skel.find_bone("Head")
		_npc_lin_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _npc_lin_anim != null:
			_npc_lin_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_play_npc_clip("idle")

	# 3-Point Cinema Portrait Lighting Rig on Lin Zhixia (local +Z is hm08 character forward)
	_lin_key_light = OmniLight3D.new()
	_lin_key_light.name = "LinPortraitKeyLight"
	_lin_key_light.position = Vector3(0.72, 1.72, 1.18)
	_lin_key_light.light_color = Color(1.0, 0.91, 0.76)
	_lin_key_light.light_energy = 0.32
	_lin_key_light.omni_range = 3.25
	_lin_key_light.omni_attenuation = 1.35
	_npc_lin.add_child(_lin_key_light)

	_lin_fill_light = OmniLight3D.new()
	_lin_fill_light.name = "LinPortraitFillLight"
	_lin_fill_light.position = Vector3(-0.78, 1.36, 0.96)
	_lin_fill_light.light_color = Color(0.70, 0.90, 0.84)
	_lin_fill_light.light_energy = 0.14
	_lin_fill_light.omni_range = 2.95
	_lin_fill_light.omni_attenuation = 1.40
	_npc_lin.add_child(_lin_fill_light)

	_lin_rim_light = OmniLight3D.new()
	_lin_rim_light.name = "LinPortraitRimLight"
	_lin_rim_light.position = Vector3(-0.28, 2.02, -1.02)
	_lin_rim_light.light_color = Color(0.72, 0.89, 1.0)
	_lin_rim_light.light_energy = 0.62
	_lin_rim_light.omni_range = 3.10
	_lin_rim_light.omni_attenuation = 1.30
	_npc_lin.add_child(_lin_rim_light)

	# Soft grounded contact shadow disc
	var qm := QuadMesh.new()
	qm.size = Vector2(0.86, 0.86)
	var sh_mi := MeshInstance3D.new()
	sh_mi.mesh = qm
	sh_mi.rotation_degrees.x = -90.0
	sh_mi.position = Vector3(0.0, 0.02, 0.0)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.03, 0.06, 0.05, 0.34)
	sh_mi.material_override = smat
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_npc_lin.add_child(sh_mi)

	_voice_badge = Label.new()
	_voice_badge.name = "VoiceOriginBadge"
	_voice_badge.text = _text("voice")
	_voice_badge.visible = false
	_voice_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voice_badge.add_theme_font_override("font", FONT_MED)
	_voice_badge.add_theme_font_size_override("font_size", 13)
	_voice_badge.add_theme_color_override("font_color", Color(0.93, 0.81, 0.50, 0.96))
	_voice_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_voice_badge.add_theme_constant_override("shadow_offset_y", 1)
	$HUD/TopBar/HeaderRow.add_child(_voice_badge)
	$HUD/TopBar/HeaderRow.move_child(_voice_badge, 2)

	if ResourceLoader.exists(VOICE_PLAYER_PATH):
		var vscript := ResourceLoader.load(VOICE_PLAYER_PATH) as Script
		if vscript != null:
			_voice_player = vscript.new()
			_voice_player.call("setup", self, _bgm)
			_voice_player.connect("speaking_started", func(_lid: String, _spk: String) -> void:
				_voice_badge.visible = true
				_play_npc_clip("talk")
			)
			_voice_player.connect("speaking_finished", func(_lid: String) -> void:
				_voice_badge.visible = false
				_play_npc_clip("idle")
			)


func _play_voice_hook(line_id: String) -> void:
	if _voice_player != null and _voice_player.has_method("play_line"):
		_voice_player.call("play_line", line_id)


func _update_npc_facing_and_motion(delta: float) -> void:
	if _npc_lin == null or not _npc_lin.visible:
		return
	var speaking := _voice_player != null and _voice_player.has_method("is_speaking") and bool(_voice_player.call("is_speaking"))
	_play_npc_clip("talk" if speaking else "idle")
	if _npc_lin_anim != null and not EntryPreferences.reduced_motion:
		_npc_lin_anim.advance(delta)

	var ppos := player.global_position
	var d := Vector2(ppos.x - _npc_lin.position.x, ppos.z - _npc_lin.position.z)
	if d.length() <= 8.5 and d.length() > 0.30:
		_npc_lin.rotation.y = lerp_angle(_npc_lin.rotation.y, atan2(d.x, d.y), 1.0 - exp(-5.2 * delta))

	if _lin_skel != null and (_lin_neck_idx >= 0 or _lin_head_idx >= 0) and not EntryPreferences.reduced_motion:
		var cam := %Camera3D as Camera3D
		var head_world := _npc_lin.global_position + Vector3(0.0, 1.50, 0.0)
		var focus_target := cam.global_position if (view_style == ViewStyle.FIRST_PERSON or head_world.distance_to(cam.global_position) < 6.8) else (ppos + Vector3(0.0, 1.48, 0.0))
		var local_dir := (_npc_lin.global_transform.basis.inverse() * (focus_target - head_world)).normalized()
		var desired_yaw := 0.0
		var desired_pitch := 0.0
		if local_dir.z > -0.20:
			desired_yaw = clampf(atan2(local_dir.x, maxf(0.15, local_dir.z)), -0.44, 0.44)
			desired_pitch = clampf(-asin(clampf(local_dir.y, -0.6, 0.6)) * 0.55, -0.22, 0.22)
		var smooth := 1.0 - exp(-6.5 * delta)
		_lin_gaze_yaw = lerpf(_lin_gaze_yaw, desired_yaw, smooth)
		_lin_gaze_pitch = lerpf(_lin_gaze_pitch, desired_pitch, smooth)
		if _lin_neck_idx >= 0:
			var nq := _lin_skel.get_bone_pose_rotation(_lin_neck_idx)
			_lin_skel.set_bone_pose_rotation(_lin_neck_idx, nq * Quaternion.from_euler(Vector3(_lin_gaze_pitch * 0.42, _lin_gaze_yaw * 0.42, 0.0)))
		if _lin_head_idx >= 0:
			var hq := _lin_skel.get_bone_pose_rotation(_lin_head_idx)
			_lin_skel.set_bone_pose_rotation(_lin_head_idx, hq * Quaternion.from_euler(Vector3(_lin_gaze_pitch * 0.58, _lin_gaze_yaw * 0.58, 0.0)))
