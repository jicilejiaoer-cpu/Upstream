extends Node3D
## Task 5: 礼堂议事 · 善水长策 — 3D Cultural Auditorium Round-Table Sandbox & Decade Governance.
## Frameless Oriental Cinema UI (《黑神话：悟空》×《燕云十六声》极简无框水墨锋芒设计).
## Communicates exclusively through TaskLink (entry, submit, remember, leave).

enum CamTab { HALL, SANDBOX, SEAL, CONTEMPLATE }

const TASK := "watershed_council"
const COPY := preload("res://tasks/watershed_council/content.json")
const SITE_ID := "hall"

const CouncilRules := preload("res://tasks/watershed_council/rules.gd")

# Audio assets
const BGM_COUNCIL := preload("res://assets/audio/bgm/bgm_watershed_council.ogg")
const AMBIENCE_BREEZE := preload("res://assets/field_desk/sound/winter_bamboo.wav")
const SFX_SHEET := preload("res://assets/field_desk/sound/turn_sheet.wav")
const SFX_STAMP := preload("res://assets/field_desk/sound/registry_stamp.wav")

# Shared Qingshan PBR material library & Task portrait
const FONT_REG := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const FONT_MED := preload("res://assets/fonts/lxgw_wenkai_medium.ttf")

const TEX_TIMBER := preload("res://assets/textures/qingshan/timber.webp")
const NRM_TIMBER := preload("res://assets/textures/qingshan/normal-timber.webp")

const SHADER_GODRAYS := preload("res://tasks/watershed_council/council_godrays.gdshader")
const SHADER_WATER := preload("res://tasks/watershed_council/council_water.gdshader")

const BUILDING_LAYOUT := {
	"bamboo": {
		"op": "build_bamboo",
		"record_key": "built_bamboo",
		"world_offset": Vector3(-0.42, 0.99, -0.36),
	},
	"school": {
		"op": "build_school",
		"record_key": "built_school",
		"world_offset": Vector3(-0.32, 0.92, 0.40),
	},
	"workshop": {
		"op": "build_workshop",
		"record_key": "built_workshop",
		"world_offset": Vector3(-0.56, 0.96, 0.02),
	},
	"teahouse": {
		"op": "build_teahouse",
		"record_key": "built_teahouse",
		"world_offset": Vector3(0.44, 0.91, 0.16),
	},
}

const NODE_ORDER := ["bamboo", "school", "workshop", "teahouse"]

var sandbox_nodes: Dictionary
@onready var copy: Dictionary = COPY.data
var entry: Dictionary = {}
var cam_tab: CamTab = CamTab.HALL
var _prev_tab_before_vista: CamTab = CamTab.HALL
var _speaker: String
var _narrative: String
var _archive_note: String
var _section: String
var _choices: Array[Dictionary] = []
var _choice_callbacks := {}

var active_agenda := "algae"
var focused_sandbox_node := "bamboo"

# Camera & perimeter walk state around the round table
var hall_yaw := -0.48
var hall_pitch := 0.16
var hall_dist := 4.95
var walker_pos := Vector2(0.45, 3.55)
var sandbox_yaw := 0.12
var sandbox_pitch := 0.88
var sandbox_dist := 2.38

var _cam_eye := Vector3(1.2, 2.35, 3.95)
var _cam_look := Vector3(0.0, 0.92, 0.0)
var _cam_fov := 43.0
var _vista_elapsed := 0.0

var _pointer_down := false
var _dragging := false
var _pointer_start := Vector2.ZERO
var _mouse_norm := Vector2.ZERO

# 3D scene references
var _sandbox_water_mat: ShaderMaterial
var _sandbox_terrain_mat: ShaderMaterial
var _godray_mat: ShaderMaterial
var _lantern_lights: Array[OmniLight3D] = []
var _dust_particles: CPUParticles3D = null
var _shen_talk_hold := 0.0
var _shen_voice_active := false
var _token_nodes: Array[Node3D] = []
var _mini_builds: Dictionary = {}
var _mini_glows: Dictionary = {}
var _mini_lights: Dictionary = {}
var _veto_seal: Node3D
var _veto_tallies: Array[Node3D] = []
var _veto_stamp_mark: Node3D
var _scroll_seals: Dictionary = {}
var _sandbox_callouts: Dictionary = {}
var _nav_buttons: Dictionary = {}
var _prev_tokens := -1
var _prev_built := {"bamboo": 0, "school": 0, "workshop": 0, "teahouse": 0}

# Audio players
var _bgm: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _sfx_sheet: AudioStreamPlayer
var _sfx_stamp: AudioStreamPlayer


func _text(key: String) -> String:
	return copy.ui[key]


func _ready() -> void:
	sandbox_nodes = BUILDING_LAYOUT.duplicate(true)
	for id: String in sandbox_nodes:
		sandbox_nodes[id].merge(copy.buildings[id])
	for label_path: String in copy.labels:
		get_node(label_path).text = copy.labels[label_path]
	entry = TaskLink.entry(TASK)
	_setup_environment()
	_bind_world_nodes_and_pbr()
	_setup_sunbeams_and_dust()
	_setup_audio()
	_setup_frameless_ui()
	_setup_npc_and_voice()
	_restore_arrival_pose()
	_auto_select_agenda()
	_sync_all(false)
	_update_letterbox()
	get_viewport().size_changed.connect(_update_letterbox)
	_update_camera(1.0, true)
	_update_sandbox_callouts()
	if bool(entry.get("record", {}).get("done", false)):
		_play_voice_hook("council_ending_harmony")
	else:
		_play_voice_hook("council_intro_algae")


# ---- Environment, PBR Material Binding & Volumetric Sunbeams ----

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.060, 0.060, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.74, 1.0)
	env.ambient_light_energy = 0.54
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.83
	env.tonemap_white = 4.8
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.82
	env.glow_bloom = 0.048
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.12
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.01
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.66, 0.54, 1.0)
	env.fog_light_energy = 0.38
	env.fog_density = 0.0038
	(%WorldEnv as WorldEnvironment).environment = env


func _make_pbr(kind: String, tint: Color, rough: float, uv_scale: Vector3, normal_scale: float) -> StandardMaterial3D:
	var material := FieldPropKit.qingshan_pbr(kind, tint, rough, uv_scale, false)
	material.normal_scale = normal_scale
	return material


func _make_carved_sandbox_terrain_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform sampler2D wood_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float clarity_ratio : hint_range(0.0, 1.0) = 0.35;
varying vec3 local_v;

void vertex() {
	local_v = VERTEX;
}

void fragment() {
	float h = clamp((local_v.y - 0.034) / 0.226, 0.0, 1.0);
	vec2 grain_uv = local_v.xz * 2.35 + vec2(local_v.y * 1.8, -local_v.y * 1.2);
	vec3 grain = texture(wood_tex, grain_uv).rgb;

	// Authentic 96x96 CNC/hand-carved boxwood & camphor contour terrace steps (木雕等高线梯田)
	float contour_freq = 16.5;
	float step_phase = fract((local_v.y - 0.034) * contour_freq / 0.226);
	float contour_groove = 1.0 - smoothstep(0.0, 0.13, step_phase) * (1.0 - smoothstep(0.87, 1.0, step_phase));
	float terrace_lip = smoothstep(0.10, 0.26, step_phase) * (1.0 - smoothstep(0.26, 0.52, step_phase));

	vec3 camphor_low = vec3(0.48, 0.34, 0.20);
	vec3 boxwood_mid = vec3(0.76, 0.58, 0.36);
	vec3 boxwood_peak = vec3(0.88, 0.72, 0.48);
	vec3 wood_col = mix(camphor_low, boxwood_mid, smoothstep(0.04, 0.46, h));
	wood_col = mix(wood_col, boxwood_peak, smoothstep(0.46, 0.96, h));
	wood_col *= (0.78 + 0.44 * grain);

	// Subtle mossy jade patina along upper Moso bamboo catchment slopes as clarity improves
	float nw_catchment = smoothstep(0.18, 0.72, h) * smoothstep(0.35, -0.45, local_v.x + local_v.z * 0.4);
	wood_col = mix(wood_col, vec3(0.38, 0.50, 0.31), nw_catchment * clarity_ratio * 0.24);
	wood_col *= (1.0 - contour_groove * 0.24 + terrace_lip * 0.08);

	ALBEDO = wood_col;
	ROUGHNESS = clamp(mix(0.34, 0.52, contour_groove) - terrace_lip * 0.06, 0.26, 0.68);
	SPECULAR = 0.58;
	vec3 nrm = texture(wood_nrm, grain_uv).rgb;
	nrm.y = clamp(nrm.y + (terrace_lip - contour_groove) * 0.18, 0.0, 1.0);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.55;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("wood_tex", TEX_TIMBER)
	sm.set_shader_parameter("wood_nrm", NRM_TIMBER)
	return sm


func _make_lantern_silk_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 silk_warm : source_color = vec3(1.0, 0.89, 0.66);
uniform vec3 silk_core : source_color = vec3(1.0, 0.78, 0.40);
uniform vec3 ink_motif : source_color = vec3(0.44, 0.28, 0.16);

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float rib = pow(abs(sin(u * 3.14159265 * 6.0)), 0.22);
	float rib_dark = mix(0.68, 1.0, smoothstep(0.0, 0.25, rib));
	float core = sin(clamp(v, 0.0, 1.0) * 3.14159265);
	float mtn_line = 0.68 + 0.07 * sin(u * 18.85) + 0.04 * cos(u * 37.7);
	float ink_wash = smoothstep(mtn_line - 0.04, mtn_line + 0.08, v) * (1.0 - smoothstep(0.84, 0.96, v)) * 0.28;
	vec3 col = mix(silk_warm, ink_motif, ink_wash) * rib_dark;
	ALBEDO = col;
	ROUGHNESS = 0.62;
	EMISSION = mix(silk_warm * 0.95, silk_core * 1.95, pow(core, 1.25)) * rib_dark * (1.0 - ink_wash * 0.45);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _attach_lantern_tassel_and_glow(lantern_node: Node3D, cedar_mat: Material, brass_mat: Material, tassel_mat: Material, energy: float, rng: float) -> void:
	var finial := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.25
	fm.bottom_radius = 0.16
	fm.height = 0.048
	fm.radial_segments = 6
	fm.material = cedar_mat
	finial.mesh = fm
	finial.position = Vector3(0.0, -0.335, 0.0)
	finial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern_node.add_child(finial)

	var bead := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.026
	bm.height = 0.052
	bm.material = brass_mat
	bead.mesh = bm
	bead.position = Vector3(0.0, -0.385, 0.0)
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern_node.add_child(bead)

	var tassel := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.014
	tm.bottom_radius = 0.036
	tm.height = 0.26
	tm.radial_segments = 10
	tm.material = tassel_mat
	tassel.mesh = tm
	tassel.position = Vector3(0.0, -0.53, 0.0)
	tassel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern_node.add_child(tassel)

	var lgt := OmniLight3D.new()
	lgt.name = "PalaceLanternLight"
	lgt.light_color = Color(1.0, 0.83, 0.50)
	lgt.light_energy = energy
	lgt.light_specular = 0.65
	lgt.omni_range = rng
	lgt.omni_attenuation = 1.32
	lgt.shadow_enabled = false
	lgt.position = Vector3(0.0, -0.02, 0.0)
	lantern_node.add_child(lgt)
	_lantern_lights.append(lgt)


func _spawn_hero_truss_palace_lantern(parent: Node3D, node_name: String, pos: Vector3, silk_mat: Material, cedar_mat: Material, brass_mat: Material, tassel_mat: Material) -> void:
	var root_l := Node3D.new()
	root_l.name = node_name
	root_l.position = pos
	parent.add_child(root_l)

	var cord := MeshInstance3D.new()
	var cord_m := CylinderMesh.new()
	cord_m.top_radius = 0.011
	cord_m.bottom_radius = 0.011
	cord_m.height = 1.45
	cord_m.material = cedar_mat
	cord.mesh = cord_m
	cord.position = Vector3(0.0, 1.02, 0.0)
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_l.add_child(cord)

	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.16
	cap_m.bottom_radius = 0.34
	cap_m.height = 0.14
	cap_m.radial_segments = 6
	cap_m.material = cedar_mat
	cap.mesh = cap_m
	cap.position = Vector3(0.0, 0.34, 0.0)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_l.add_child(cap)

	var silk := MeshInstance3D.new()
	var silk_m := CylinderMesh.new()
	silk_m.top_radius = 0.26
	silk_m.bottom_radius = 0.24
	silk_m.height = 0.60
	silk_m.radial_segments = 6
	silk_m.material = silk_mat
	silk.mesh = silk_m
	silk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_l.add_child(silk)

	for r_i in 6:
		var ang := float(r_i) / 6.0 * TAU
		var strut := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.018, 0.62, 0.018)
		sm.material = cedar_mat
		strut.mesh = sm
		strut.position = Vector3(cos(ang) * 0.252, 0.0, sin(ang) * 0.252)
		strut.rotation.y = -ang
		strut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_l.add_child(strut)

	_attach_lantern_tassel_and_glow(root_l, cedar_mat, brass_mat, tassel_mat, 0.52, 8.2)


func _attach_mini_landmark_windows(mb: Node3D, nid: String, win_mat: Material, frame_mat: Material) -> void:
	var win_holder := Node3D.new()
	win_holder.name = "MiniWindows_" + nid
	mb.add_child(win_holder)

	# Tailored facade coordinates matching each carved miniature building's wood block bounds
	var half_x := 0.088
	var half_z := 0.086
	var wy := 0.040
	match nid:
		"bamboo":
			half_x = 0.095
			half_z = 0.095
			wy = 0.044
		"school":
			half_x = 0.105
			half_z = 0.095
			wy = 0.040
		"workshop":
			half_x = 0.095
			half_z = 0.085
			wy = 0.042
		"teahouse":
			half_x = 0.108
			half_z = 0.090
			wy = 0.040

	for side_z in [-1.0, 1.0]:
		for off_x in [-0.036, 0.036]:
			var pane := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.026, 0.024, 0.005)
			pm.material = win_mat
			pane.mesh = pm
			pane.position = Vector3(off_x, wy, side_z * (half_z + 0.0015))
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			win_holder.add_child(pane)

			var mullion := MeshInstance3D.new()
			var mm := BoxMesh.new()
			mm.size = Vector3(0.003, 0.025, 0.0065)
			mm.material = frame_mat
			mullion.mesh = mm
			mullion.position = pane.position
			mullion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			win_holder.add_child(mullion)

	for side_x in [-1.0, 1.0]:
		var spane := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.005, 0.022, 0.028)
		spm.material = win_mat
		spane.mesh = spm
		spane.position = Vector3(side_x * (half_x + 0.0015), wy, 0.0)
		spane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		win_holder.add_child(spane)

	var eave_pearl := MeshInstance3D.new()
	var epm := SphereMesh.new()
	epm.radius = 0.0085
	epm.height = 0.017
	epm.material = win_mat
	eave_pearl.mesh = epm
	eave_pearl.position = Vector3(0.0, wy + 0.024, half_z + 0.014)
	eave_pearl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	win_holder.add_child(eave_pearl)


func _bind_world_nodes_and_pbr() -> void:
	var world := %AuditoriumWorld as Node3D

	var mat_stone := _make_pbr("stone", Color(0.33, 0.36, 0.37), 0.50, Vector3(0.45, 0.45, 0.45), 0.68)
	mat_stone.metallic_specular = 0.56
	var mat_brick := _make_pbr("brick", Color(0.44, 0.46, 0.47), 0.80, Vector3(0.55, 0.55, 0.55), 0.80)
	var mat_plaster := _make_pbr("plaster", Color(0.84, 0.81, 0.75), 0.86, Vector3(0.40, 0.40, 0.40), 0.45)
	var mat_truss := _make_pbr("timber", Color(0.42, 0.30, 0.20), 0.62, Vector3(0.50, 0.50, 0.50), 0.74)
	var mat_elm := _make_pbr("timber", Color(0.47, 0.32, 0.20), 0.30, Vector3(0.65, 0.65, 0.65), 0.58)
	mat_elm.metallic_specular = 0.66
	var mat_chair := _make_pbr("timber", Color(0.50, 0.35, 0.23), 0.44, Vector3(0.75, 0.75, 0.75), 0.52)
	var mat_rosewood_rim := _make_pbr("timber", Color(0.32, 0.19, 0.12), 0.34, Vector3(0.9, 0.9, 0.9), 0.50)

	var mat_lantern_silk := _make_lantern_silk_mat()
	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.76, 0.61, 0.33, 1.0)
	mat_brass.metallic = 0.86
	mat_brass.roughness = 0.28

	var mat_crimson_tassel := StandardMaterial3D.new()
	mat_crimson_tassel.albedo_color = Color(0.74, 0.12, 0.10, 1.0)
	mat_crimson_tassel.roughness = 0.52
	mat_crimson_tassel.emission_enabled = true
	mat_crimson_tassel.emission = Color(0.45, 0.06, 0.05)
	mat_crimson_tassel.emission_energy_multiplier = 0.35

	var mat_east_glaze := StandardMaterial3D.new()
	mat_east_glaze.albedo_color = Color(1.0, 0.94, 0.78, 0.88)
	mat_east_glaze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_east_glaze.emission_enabled = true
	mat_east_glaze.emission = Color(1.0, 0.90, 0.66)
	mat_east_glaze.emission_energy_multiplier = 1.55
	mat_east_glaze.roughness = 0.25

	var mat_west_glaze := StandardMaterial3D.new()
	mat_west_glaze.albedo_color = Color(0.72, 0.86, 0.82, 0.86)
	mat_west_glaze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_west_glaze.emission_enabled = true
	mat_west_glaze.emission = Color(0.60, 0.82, 0.78)
	mat_west_glaze.emission_energy_multiplier = 0.46
	mat_west_glaze.roughness = 0.30

	var mat_celadon_token := StandardMaterial3D.new()
	mat_celadon_token.albedo_color = Color(0.56, 0.81, 0.76, 1.0)
	mat_celadon_token.roughness = 0.09
	mat_celadon_token.metallic = 0.06
	mat_celadon_token.metallic_specular = 0.90
	mat_celadon_token.emission_enabled = true
	mat_celadon_token.emission = Color(0.18, 0.42, 0.38)
	mat_celadon_token.emission_energy_multiplier = 0.22

	var mat_mini_wood := _make_pbr("timber", Color(0.82, 0.65, 0.42), 0.42, Vector3(2.4, 2.4, 2.4), 0.35)
	var mat_mini_roof := StandardMaterial3D.new()
	mat_mini_roof.albedo_color = Color(0.20, 0.25, 0.27, 1.0)
	mat_mini_roof.roughness = 0.46
	mat_mini_roof.metallic_specular = 0.55

	var mat_mini_foliage := StandardMaterial3D.new()
	mat_mini_foliage.albedo_color = Color(0.20, 0.46, 0.25, 1.0)
	mat_mini_foliage.roughness = 0.62
	mat_mini_foliage.emission_enabled = true
	mat_mini_foliage.emission = Color(0.12, 0.28, 0.12)
	mat_mini_foliage.emission_energy_multiplier = 0.18

	var mat_mini_window := StandardMaterial3D.new()
	mat_mini_window.albedo_color = Color(1.0, 0.88, 0.56, 1.0)
	mat_mini_window.emission_enabled = true
	mat_mini_window.emission = Color(1.0, 0.78, 0.36)
	mat_mini_window.emission_energy_multiplier = 2.35
	mat_mini_window.roughness = 0.20

	var mat_mini_glow_pad := StandardMaterial3D.new()
	mat_mini_glow_pad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_mini_glow_pad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_mini_glow_pad.albedo_color = Color(1.0, 0.82, 0.44, 0.42)

	_sandbox_terrain_mat = _make_carved_sandbox_terrain_mat()
	_sandbox_water_mat = ShaderMaterial.new()
	_sandbox_water_mat.shader = SHADER_WATER

	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var nm := mi.name
			if nm == "HallFloor":
				mi.material_override = mat_stone
			elif "Dado" in nm or "ArchTrim" in nm:
				mi.material_override = mat_brick
			elif "Pier" in nm or "TopBand" in nm or "Upper" in nm or "Gable" in nm or "Side_" in nm or "OverDoor" in nm:
				mi.material_override = mat_plaster
			elif nm in ["TrussBeams", "RoofRafters", "ScreenInlayPanel"] or "ShelfFrame" in nm or "DoorLeaf" in nm:
				mi.material_override = mat_truss
			elif nm in ["ElmRoundTableTop", "ElmRoundTableBase"]:
				mi.material_override = mat_elm
			elif "ChairFrame" in nm:
				mi.material_override = mat_chair
			elif nm == "SandboxRim" or (nm.begins_with("PalaceLantern_") and nm.ends_with("_Cap")):
				mi.material_override = mat_rosewood_rim
			elif nm.begins_with("PalaceLantern_") and nm.ends_with("_Silk"):
				mi.material_override = mat_lantern_silk
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif nm == "WallEast_Glazing":
				mi.material_override = mat_east_glaze
			elif nm == "WallWest_Glazing":
				mi.material_override = mat_west_glaze
			elif nm == "SandboxTerrain":
				mi.material_override = _sandbox_terrain_mat
			elif nm == "SandboxWater":
				mi.material_override = _sandbox_water_mat
			elif nm in ["EcoVetoSealMesh", "SandboxCompassInlays", "ScreenBrassMedallion", "CampingBrassWeight", "FireflyBrassLamp"]:
				mi.material_override = mat_brass
			elif nm.begins_with("Token_") or nm.begins_with("Celadon"):
				mi.material_override = mat_celadon_token
			elif nm.begins_with("MiniWood_"):
				mi.material_override = mat_mini_wood
			elif nm.begins_with("MiniRoof_"):
				mi.material_override = mat_mini_roof
			elif nm.begins_with("MiniFoliage_"):
				mi.material_override = mat_mini_foliage
			elif nm.begins_with("MiniGlow_"):
				mi.material_override = mat_mini_glow_pad
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if nm == "RoofSoffit" or "Glazing" in nm or "ExteriorBamboo" in nm or ("WallEast" in nm and "Upper" in nm):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Upgrade the 4 existing corner palace lanterns + hang 2 central-truss hero palace lanterns
	_lantern_lights.clear()
	for lname in ["PalaceLantern_NE", "PalaceLantern_NW", "PalaceLantern_SE", "PalaceLantern_SW"]:
		var lnode := world.find_child(lname, true, false) as Node3D
		if lnode != null:
			_attach_lantern_tassel_and_glow(lnode, mat_rosewood_rim, mat_brass, mat_crimson_tassel, 0.44, 7.6)

	var hall_shell := world.find_child("HallShell", true, false) as Node3D
	var lantern_parent := hall_shell if hall_shell != null else world
	_spawn_hero_truss_palace_lantern(lantern_parent, "PalaceLantern_CenterE", Vector3(2.78, 4.26, -0.18), mat_lantern_silk, mat_rosewood_rim, mat_brass, mat_crimson_tassel)
	_spawn_hero_truss_palace_lantern(lantern_parent, "PalaceLantern_CenterW", Vector3(-2.78, 4.26, -0.18), mat_lantern_silk, mat_rosewood_rim, mat_brass, mat_crimson_tassel)

	# Place additional porcelain tokens on the same tray for the 33-token account.
	_token_nodes.clear()
	for i in range(1, 17):
		var tok := world.find_child("Token_%02d" % i, true, false) as Node3D
		if tok != null:
			tok.set_meta("rest_y", tok.position.y)
			_token_nodes.append(tok)

	var base_count := _token_nodes.size()
	if base_count > 0:
		for index in range(base_count, 41):
			var source := _token_nodes[index % base_count]
			var token := source.duplicate(0) as Node3D
			source.get_parent().add_child(token)
			token.name = "Token_%02d" % (index + 1)
			token.position.y += int(index / base_count) * 0.025
			token.set_meta("rest_y", token.position.y)
			_token_nodes.append(token)

	# Bind 4 miniature sandbox architectural nodes + glowing carved windows + warm micro-lantern OmniLights
	for nid: String in NODE_ORDER:
		var mb := world.find_child("MiniBuild_" + nid, true, false) as Node3D
		var mg := world.find_child("MiniGlow_" + nid, true, false) as Node3D
		if mb != null:
			mb.set_meta("rest_y", mb.position.y)
			_mini_builds[nid] = mb
			_attach_mini_landmark_windows(mb, nid, mat_mini_window, mat_rosewood_rim)
			var omni := OmniLight3D.new()
			omni.name = "MiniLight_" + nid
			omni.light_color = Color(1.0, 0.80, 0.42)
			omni.visible = false
			omni.light_energy = 0.38
			omni.light_specular = 0.72
			omni.omni_range = 0.68
			omni.omni_attenuation = 1.25
			omni.position = Vector3(0.0, 0.072, 0.0)
			mb.add_child(omni)
			_mini_lights[nid] = omni
		if mg != null:
			_mini_glows[nid] = mg

	# Bind patinated brass Eco-Veto Seal & tallies & scroll seals
	_veto_seal = world.find_child("EcoVetoSeal", true, false) as Node3D
	if _veto_seal != null:
		_veto_seal.set_meta("rest_y", _veto_seal.position.y)
	for vi in [1, 2]:
		var vt := world.find_child("VetoTally_%02d" % vi, true, false) as Node3D
		if vt != null:
			_veto_tallies.append(vt)
	_veto_stamp_mark = world.find_child("VetoStampMark", true, false) as Node3D

	_scroll_seals["algae"] = world.find_child("ScrollSeal_Algae", true, false) as Node3D
	_scroll_seals["camping"] = world.find_child("ScrollSeal_Camping", true, false) as Node3D
	_scroll_seals["firefly"] = world.find_child("ScrollSeal_Firefly", true, false) as Node3D


func _add_sunbeam_shaft(parent: Node3D, p_top: Vector3, p_bot: Vector3, width: float, mat: Material) -> void:
	var length := p_top.distance_to(p_bot) + 0.6
	var mid := (p_top + p_bot) * 0.5
	var up_axis := (p_top - p_bot).normalized()
	var side_axis := up_axis.cross(Vector3.FORWARD if absf(up_axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd_axis := side_axis.cross(up_axis).normalized()
	var base_basis := Basis(side_axis, up_axis, fwd_axis)
	for cross_rot in [0.0, 0.52]:
		var beam := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(width, length)
		beam.mesh = qm
		beam.material_override = mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = mid
		beam.basis = base_basis * Basis(Vector3.UP, cross_rot)
		parent.add_child(beam)


func _setup_sunbeams_and_dust() -> void:
	var fx_root := %AtmosphereFX as Node3D
	_godray_mat = ShaderMaterial.new()
	_godray_mat.shader = SHADER_GODRAYS
	_godray_mat.set_shader_parameter("ray_color", Color(1.0, 0.91, 0.66, 1.0))
	_godray_mat.set_shader_parameter("intensity", 0.095)

	var clerestory_mat := ShaderMaterial.new()
	clerestory_mat.shader = SHADER_GODRAYS
	clerestory_mat.set_shader_parameter("ray_color", Color(1.0, 0.88, 0.58, 1.0))
	clerestory_mat.set_shader_parameter("intensity", 0.082)

	# 1. East Arched Window Tyndall sunbeam shafts illuminating the Qingshan sand-table & elm roundtable
	for win_z in [-4.2, 0.0, 4.2]:
		_add_sunbeam_shaft(fx_root, Vector3(7.75, 3.65, win_z), Vector3(-0.35, 0.58, win_z * 0.42), 2.05, _godray_mat)

	# 2. High 5-Bay Clerestory sunbeam shafts streaming through the upper timber roof trusses
	var clerestory_z: Array[float] = [-4.8, -1.6, 1.6, 4.8]
	for cz: float in clerestory_z:
		_add_sunbeam_shaft(fx_root, Vector3(7.45, 5.15, cz), Vector3(-1.65, 1.05, cz * 0.52), 2.35, clerestory_mat)

	# 3. Soft radial golden bokeh dust motes drifting through the clerestory sunbeams
	var dust := CPUParticles3D.new()
	dust.name = "SunlitDustMotes"
	dust.amount = 88
	dust.lifetime = 8.0
	dust.preprocess = 3.5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(4.2, 2.2, 3.8)
	dust.position = Vector3(1.2, 2.3, 0.0)
	dust.direction = Vector3(-0.32, 0.18, 0.08)
	dust.spread = 180.0
	dust.gravity = Vector3(0.0, 0.010, 0.0)
	dust.initial_velocity_min = 0.018
	dust.initial_velocity_max = 0.055
	var mote_sh := Shader.new()
	mote_sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled;\nvoid vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz),0.0,0.0,0.0), vec4(0.0,length(MODEL_MATRIX[1].xyz),0.0,0.0), vec4(0.0,0.0,length(MODEL_MATRIX[2].xyz),0.0), vec4(0.0,0.0,0.0,1.0)); }\nvoid fragment() { float d = length(UV - vec2(0.5)) * 2.0; float g = pow(clamp(1.0 - d, 0.0, 1.0), 2.4); ALBEDO = vec3(1.0, 0.91, 0.64) * (0.85 + 0.35 * g); ALPHA = g * 0.56; }\n"
	var d_mat := ShaderMaterial.new()
	d_mat.shader = mote_sh
	var d_mesh := QuadMesh.new()
	d_mesh.size = Vector2(0.032, 0.032)
	d_mesh.material = d_mat
	dust.mesh = d_mesh
	dust.emitting = not EntryPreferences.reduced_motion
	fx_root.add_child(dust)
	_dust_particles = dust


func _setup_audio() -> void:
	_sfx_sheet = AudioStreamPlayer.new()
	_sfx_sheet.stream = SFX_SHEET
	_sfx_sheet.volume_db = -7.0
	add_child(_sfx_sheet)

	_sfx_stamp = AudioStreamPlayer.new()
	_sfx_stamp.stream = SFX_STAMP
	_sfx_stamp.volume_db = -4.5
	add_child(_sfx_stamp)

	OrientalSfxSuite.attach_scene(self)
	_sfx_sheet.bus = OrientalSfxSuite.safe_bus("SFX")
	_sfx_stamp.bus = OrientalSfxSuite.safe_bus("SFX")
	if DisplayServer.get_name() != "headless":
		_bgm = AudioStreamPlayer.new()
		_bgm.add_to_group("field_task_score")
		_bgm.bus = OrientalSfxSuite.safe_bus("Music")
		_bgm.name = "CouncilBGM"
		var bgm_stream := BGM_COUNCIL.duplicate()
		if bgm_stream is AudioStreamOggVorbis:
			(bgm_stream as AudioStreamOggVorbis).loop = true
		_bgm.stream = bgm_stream
		_bgm.volume_db = -36.0
		_bgm.finished.connect(_bgm.play.bind(0.0))
		add_child(_bgm)
		_bgm.play()
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_bgm, "volume_db", -13.0, 1.3)

		_ambience = AudioStreamPlayer.new()
		_ambience.name = "HallBreezeAmbience"
		_ambience.stream = AMBIENCE_BREEZE
		_ambience.volume_db = -21.0
		_ambience.finished.connect(_ambience.play.bind(0.0))
		add_child(_ambience)
		_ambience.play()


# ---- Frameless Oriental Cinema UI Wiring ----

func _style_nav_button(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, empty)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _setup_frameless_ui() -> void:
	%TopRightActions.map_requested.connect(_leave_scene)
	%TopRightActions.escape_handler = _close_focused_view
	%TopRightActions.set_map_back_text(String(entry.get("back", "")))
	%JournalDrawer.bind_top_actions(%TopRightActions)
	%Dialogue.choice_selected.connect(_choose)

	_nav_buttons = {
		CamTab.HALL: %NavHall as Button,
		CamTab.SANDBOX: %NavSandbox as Button,
		CamTab.SEAL: %NavSeal as Button,
		CamTab.CONTEMPLATE: %NavVista as Button,
	}
	for tab_key in _nav_buttons:
		var b: Button = _nav_buttons[tab_key]
		_style_nav_button(b)
	(%NavHall as Button).pressed.connect(func() -> void: set_camera_tab("hall"))
	(%NavSandbox as Button).pressed.connect(func() -> void: set_camera_tab("sandbox"))
	(%NavSeal as Button).pressed.connect(func() -> void: set_camera_tab("seal"))
	(%NavVista as Button).pressed.connect(func() -> void: toggle_contemplation())

	# Frameless spatial callouts for the 4 sandbox nodes (visible in SANDBOX view)
	var pin_layer := %SandboxCalloutLayer as Control
	for nid: String in NODE_ORDER:
		var btn := Button.new()
		btn.name = "Callout_" + nid
		_style_nav_button(btn)
		btn.add_theme_font_override("font", FONT_MED)
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.04, 0.88))
		btn.add_theme_constant_override("outline_size", 4)
		btn.pressed.connect(func() -> void:
			focused_sandbox_node = nid
			active_agenda = "sandbox"
			_play_paper_sfx()
			_sync_narrative_and_blades()
		)
		pin_layer.add_child(btn)
		_sandbox_callouts[nid] = btn

	_refresh_nav_underlines()


func _refresh_nav_underlines() -> void:
	for tab_key in _nav_buttons:
		var b: Button = _nav_buttons[tab_key]
		var is_active: bool = (int(cam_tab) == int(tab_key))
		var col := Color(0.95, 0.91, 0.82, 1.0) if is_active else Color(0.69, 0.66, 0.59, 0.90)
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", Color(0.98, 0.95, 0.88, 1.0))
		b.add_theme_color_override("font_focus_color", Color(0.98, 0.95, 0.88, 1.0))
		if is_active:
			var ul := StyleBoxFlat.new()
			ul.bg_color = Color(0, 0, 0, 0)
			ul.border_width_bottom = 1
			ul.border_color = Color(0.85, 0.73, 0.49, 0.92)
			ul.content_margin_left = 4.0
			ul.content_margin_right = 4.0
			ul.content_margin_bottom = 4.0
			b.add_theme_stylebox_override("normal", ul)
			b.add_theme_stylebox_override("hover", ul)
			b.add_theme_stylebox_override("pressed", ul)
		else:
			var emp := StyleBoxEmpty.new()
			emp.content_margin_left = 4.0
			emp.content_margin_right = 4.0
			emp.content_margin_bottom = 4.0
			b.add_theme_stylebox_override("normal", emp)
			b.add_theme_stylebox_override("hover", emp)
			b.add_theme_stylebox_override("pressed", emp)

func _restore_arrival_pose() -> void:
	var resume: Dictionary = entry.get("resume", {})
	if resume.has("yaw"):
		hall_yaw = float(resume["yaw"])
	if resume.has("pitch"):
		hall_pitch = clampf(float(resume["pitch"]), 0.10, 0.68)
	if resume.has("x") and resume.has("z"):
		walker_pos = Vector2(float(resume["x"]), float(resume["z"]))
	TaskLink.remember(SITE_ID, _current_pose())


func _current_pose() -> Dictionary:
	return {
		"x": snappedf(walker_pos.x, 0.01),
		"z": snappedf(walker_pos.y, 0.01),
		"yaw": snappedf(hall_yaw, 0.001),
		"pitch": snappedf(hall_pitch, 0.001),
	}


# ---- Core Strategy & Agenda State Synchronization ----

func _auto_select_agenda() -> void:
	var rec: Dictionary = entry.get("record", {})
	var avail: Array = entry.get("available", [])
	if bool(rec.get("done", false)):
		active_agenda = "concluded"
	elif "deliberate_algae" in avail or String(rec.get("motion_algae", "")).is_empty():
		active_agenda = "algae"
	elif not bool(rec.get("seed_grant", false)):
		active_agenda = "seed_grant"
	elif String(rec.get("motion_camping", "")).is_empty():
		active_agenda = "camping"
	elif String(rec.get("motion_firefly", "")).is_empty():
		active_agenda = "firefly"
	elif _has_any_sandbox_avail(avail):
		active_agenda = "sandbox"
	else:
		active_agenda = "conclude"


func _has_any_sandbox_avail(avail: Array) -> bool:
	for op_name in ["build_bamboo", "build_school", "build_workshop", "build_teahouse"]:
		if op_name in avail:
			return true
	return false


func select_agenda(topic: String) -> void:
	active_agenda = topic
	if topic == "sandbox" and cam_tab != CamTab.SANDBOX and cam_tab != CamTab.CONTEMPLATE:
		set_camera_tab("sandbox")
	elif topic in ["algae", "seed_grant", "camping", "firefly", "conclude", "concluded"] and cam_tab in [CamTab.SANDBOX, CamTab.SEAL]:
		set_camera_tab("hall")
	_sync_narrative_and_blades()


func set_camera_tab(tab_name: String) -> void:
	match tab_name:
		"hall":
			cam_tab = CamTab.HALL
			if active_agenda == "sandbox":
				_auto_select_agenda()
				if active_agenda == "sandbox":
					# Keep sandbox agenda valid even in hall view if motions are done
					pass
		"sandbox":
			cam_tab = CamTab.SANDBOX
			if bool(entry.get("record", {}).get("seed_grant", false)) and not bool(entry.get("record", {}).get("done", false)):
				active_agenda = "sandbox"
		"seal":
			cam_tab = CamTab.SEAL
		"contemplate":
			enter_contemplation()
			return
	_update_hud_visibility()
	_refresh_nav_underlines()
	_sync_narrative_and_blades()


func enter_contemplation() -> void:
	if cam_tab != CamTab.CONTEMPLATE:
		_prev_tab_before_vista = cam_tab
	cam_tab = CamTab.CONTEMPLATE
	_vista_elapsed = 0.0
	_update_letterbox()
	_update_hud_visibility()
	_refresh_nav_underlines()


func exit_contemplation() -> void:
	if cam_tab == CamTab.CONTEMPLATE:
		cam_tab = _prev_tab_before_vista if _prev_tab_before_vista != CamTab.CONTEMPLATE else CamTab.HALL
	_update_letterbox()
	_update_hud_visibility()
	_refresh_nav_underlines()
	_sync_narrative_and_blades()


func _close_focused_view() -> bool:
	if cam_tab == CamTab.CONTEMPLATE:
		exit_contemplation()
		return true
	if cam_tab != CamTab.HALL:
		set_camera_tab("hall")
		return true
	return false


func toggle_contemplation() -> void:
	if cam_tab == CamTab.CONTEMPLATE:
		exit_contemplation()
	else:
		enter_contemplation()


func _update_hud_visibility() -> void:
	var in_vista := (cam_tab == CamTab.CONTEMPLATE)
	(%MainCouncilHUD as Control).visible = not in_vista
	(%MeterStrip as Control).visible = not in_vista
	if in_vista:
		%Dialogue.hide_dialogue()
	(%ContemplateOverlay as Control).visible = in_vista
	(%SandboxCalloutLayer as Control).visible = (cam_tab == CamTab.SANDBOX and not in_vista)


func _update_letterbox() -> void:
	var vp := get_viewport().get_visible_rect().size
	var target_h := vp.x / 2.39
	var bar_h := maxf(54.0, floorf((vp.y - target_h) * 0.5))
	(%CinemaTopBar as Control).custom_minimum_size.y = bar_h
	(%CinemaTopBar as Control).offset_bottom = bar_h
	(%CinemaBottomBar as Control).custom_minimum_size.y = bar_h
	(%CinemaBottomBar as Control).offset_top = -bar_h


func _sync_all(animate: bool) -> void:
	entry = TaskLink.entry(TASK)
	_sync_top_readings()
	_sync_3d_artifacts(animate)
	_sync_narrative_and_blades()
	_update_hud_visibility()
	_refresh_nav_underlines()


func _sync_top_readings() -> void:
	var figures := CouncilRules.projection(entry.get("record", {}))
	%MeterStrip.set_standard_readings(figures, _text("sandbox_label"), {"tokens_fmt": _text("tokens_format"), "show_vetoes": true})


func _sync_3d_artifacts(animate: bool) -> void:
	var prog := CouncilRules.projection(entry.get("record", {}))
	var rec: Dictionary = entry.get("record", {})
	var tokens := maxi(0, int(prog.get("tokens", 0)))
	var vetoes := clampi(int(prog.get("vetoes", 0)), 0, 2)
	var clarity := clampi(int(prog.get("clarity", 20)), 0, 100)

	# 1. Sandbox water & carved contour terrain clarity shader transition
	var ratio := clampf(float(clarity - 15) / 75.0, 0.0, 1.0)
	if _sandbox_water_mat != null:
		_sandbox_water_mat.set_shader_parameter("clarity_ratio", ratio)
	if _sandbox_terrain_mat != null:
		_sandbox_terrain_mat.set_shader_parameter("clarity_ratio", ratio)

	# 2. Celadon porcelain token stack (real-time count match!)
	for i in _token_nodes.size():
		var tok := _token_nodes[i]
		var should_show := (i < tokens)
		var rest_y := float(tok.get_meta("rest_y", tok.position.y))
		if should_show and not tok.visible and animate and _prev_tokens >= 0 and not EntryPreferences.reduced_motion:
			tok.visible = true
			tok.position.y = rest_y + 0.09
			var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(tok, "position:y", rest_y, 0.34 + float(i % 4) * 0.05)
		else:
			tok.visible = should_show
			tok.position.y = rest_y
	_prev_tokens = tokens

	# 3. 4 Miniature carved wooden village buildings + amber lantern lights
	for nid: String in NODE_ORDER:
		var spec: Dictionary = sandbox_nodes[nid]
		var built_lvl := int(rec.get(spec["record_key"], 0))
		var mb := _mini_builds.get(nid) as Node3D
		var mg := _mini_glows.get(nid) as Node3D
		var ml := _mini_lights.get(nid) as OmniLight3D
		var was_built := int(_prev_built.get(nid, 0))
		if mb != null:
			var rest_y := float(mb.get_meta("rest_y", mb.position.y))
			if built_lvl > 0:
				mb.visible = true
				if was_built == 0 and animate and not EntryPreferences.reduced_motion:
					mb.scale = Vector3(0.85, 0.05, 0.85)
					mb.position.y = rest_y - 0.02
					var tw_b := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
					tw_b.tween_property(mb, "scale", Vector3.ONE, 0.52)
					tw_b.tween_property(mb, "position:y", rest_y, 0.48)
				else:
					mb.scale = Vector3.ONE
					mb.position.y = rest_y
			else:
				mb.visible = false
		if mg != null:
			mg.visible = (built_lvl > 0)
		if ml != null:
			ml.visible = (built_lvl > 0)
			ml.light_energy = 0.38 if built_lvl > 0 else 0.0
		_prev_built[nid] = built_lvl

	# 4. Heavy Brass Eco-Veto Seal tallies & vermilion scroll seals
	for vi in _veto_tallies.size():
		_veto_tallies[vi].visible = (vi < vetoes)
	if _veto_stamp_mark != null:
		_veto_stamp_mark.visible = (String(rec.get("motion_camping", "")) == "veto")

	if _scroll_seals.get("algae") != null:
		(_scroll_seals["algae"] as Node3D).visible = not String(rec.get("motion_algae", "")).is_empty()
	if _scroll_seals.get("camping") != null:
		(_scroll_seals["camping"] as Node3D).visible = not String(rec.get("motion_camping", "")).is_empty()
	if _scroll_seals.get("firefly") != null:
		(_scroll_seals["firefly"] as Node3D).visible = not String(rec.get("motion_firefly", "")).is_empty()


func _add_blade(title_str: String, tag_str: String, callback: Callable, crimson := false, nav_only := false, is_disabled := false) -> void:
	var choice_id := str(_choices.size())
	var label := title_str if nav_only else "%s %s" % [title_str, tag_str]
	_choices.append({"id": choice_id, "label": label, "disabled": is_disabled, "accent": crimson})
	_choice_callbacks[choice_id] = callback


func _choose(choice_id: String) -> void:
	if _choice_callbacks.has(choice_id):
		_choice_callbacks[choice_id].call()


func _sync_narrative_and_blades() -> void:
	_choices.clear()
	_choice_callbacks.clear()
	_collect_agenda()
	var rec: Dictionary = entry.get("record", {})
	%JournalDrawer.set_header(_text("journal_title"), _section)
	%JournalDrawer.set_steps([
		{"text": _text("algae_step"), "done": not String(rec.get("motion_algae", "")).is_empty()},
		{"text": _text("seed_step"), "done": rec.get("seed_grant", false)},
		{"text": _text("camping_step"), "done": not String(rec.get("motion_camping", "")).is_empty()},
		{"text": _text("firefly_step"), "done": not String(rec.get("motion_firefly", "")).is_empty()},
		{"text": _text("building_count") % _built_count(rec), "done": _built_count(rec) == NODE_ORDER.size()},
		{"text": _text("ending_step"), "done": rec.get("done", false)},
	])
	%JournalDrawer.set_footer_note(_archive_note)
	if cam_tab != CamTab.CONTEMPLATE:
		%Dialogue.show_beat(_speaker, _narrative, _choices, {"show_continue": false})


func _collect_agenda() -> void:
	var rec: Dictionary = entry.get("record", {})
	var prog := CouncilRules.projection(entry.get("record", {}))
	var done_map: Dictionary = entry.get("done", {})
	var avail: Array = entry.get("available", [])


	# Seal close-up inspection narrative when specifically viewing the brass seal tab
	if cam_tab == CamTab.SEAL and not bool(rec.get("done", false)) and active_agenda != "camping":
		var v_left := int(prog.get("vetoes", 0))
		_speaker = _text("seal_speaker")
		_narrative = _text("seal_dialogue")
		_archive_note = _text("seal_archive") % [v_left, int(prog.get("tokens", 0))]
		_section = _text("seal_section")
		_add_blade(_text("to_table"), _text("table_key"), func() -> void: set_camera_tab("hall"), false, true)
		if bool(rec.get("seed_grant", false)):
			_add_blade(_text("to_sandbox"), _text("sandbox_key"), func() -> void: set_camera_tab("sandbox"), false, true)
		return

	# Completed decade reckoning state
	if bool(rec.get("done", false)) or active_agenda == "concluded":
		var ending := String(rec.get("ending", "emerald_steward"))
		_populate_ending_summary(ending, prog, rec)
		return

	# Phase 1: 2015 Early Summer Algae & Non-Point Pollution Deliberation
	if active_agenda == "algae" and String(rec.get("motion_algae", "")).is_empty():
		_speaker = _text("algae_speaker")
		_narrative = _text("algae_dialogue")
		_archive_note = _text("algae_archive")
		_section = _text("algae_section")
		_add_blade(
			_text("monitor_pilot"),
			_text("monitor_figures"),
			func() -> void: _submit_action("deliberate_algae", {"stance": "monitor_pilot"}, false)
		)
		_add_blade(
			_text("ban"),
			_text("ban_figures"),
			func() -> void: _submit_action("deliberate_algae", {"stance": "strict_ban"}, false)
		)
		_add_blade(
			_text("negotiate"),
			_text("negotiate_figures"),
			func() -> void: _submit_action("deliberate_algae", {"stance": "buffer_negotiate"}, false)
		)
		return

	# The public ledger opens the tabletop simulation. Older council records
	# can have a checked grant before the public ledger was actually opened.
	if not bool(rec.get("seed_grant", false)) or (not bool(rec.get("done", false)) and not bool(done_map.get("shanshui_ledger", false))):
		if "seed_grant" in avail:
			_speaker = _text("seed_speaker")
			_narrative = _text("seed_dialogue")
			_archive_note = _text("seed_archive")
			_section = _text("seed_section")
			_add_blade(
				_text("seed_grant"),
				_text("seed_figures"),
				func() -> void: _submit_action("seed_grant", {}, false)
			)
			_add_blade(
				_text("inspect_seal"),
				_text("seal_key"),
				func() -> void: set_camera_tab("seal"),
				false,
				true
			)
		else:
			_speaker = _text("locked_speaker")
			_narrative = _text("locked_dialogue")
			_archive_note = _text("locked_archive")
			_section = _text("locked_section")
			_add_blade(
				_text("preview_sandbox"),
				_text("sandbox_tag"),
				func() -> void: set_camera_tab("sandbox"),
				false,
				true
			)
			_add_blade(
				_text("hall_vista"),
				_text("vista_key"),
				func() -> void: enter_contemplation(),
				false,
				true
			)
			_add_blade(
				_text("browse_map"),
				_text("map_key"),
				_leave_scene,
				false,
				true
			)
		return

	# Phase 3A: 3D Sandbox Investment View (`active_agenda == "sandbox"` or `cam_tab == CamTab.SANDBOX`)
	if active_agenda == "sandbox":
		var nspec: Dictionary = sandbox_nodes.get(focused_sandbox_node, sandbox_nodes["bamboo"])
		var n_built := int(rec.get(nspec["record_key"], 0)) > 0
		var tokens_now := int(prog.get("tokens", 0))
		_speaker = _text("sandbox_speaker") % [nspec["name"], nspec["place"]]
		_narrative = nspec["story"]
		var status_str := _text("completed_building") if n_built else (String(nspec["need_hint"]) if not String(nspec["need_hint"]).is_empty() else _text("building_cost"))
		_archive_note = "%s  ｜  %s" % [nspec["archive"], status_str]
		_section = _text("sandbox_section") % tokens_now

		for nid: String in NODE_ORDER:
			var sp: Dictionary = sandbox_nodes[nid]
			var built := int(rec.get(sp["record_key"], 0)) > 0
			var op_id := String(sp["op"])
			if built:
				_add_blade(
					_text("inspect_building") % sp["name"],
					_text("inspect_tag"),
					func() -> void:
						focused_sandbox_node = nid
						_sync_narrative_and_blades(),
					false,
					true
				)
			elif op_id in avail:
				_add_blade(
					sp["blade"],
					sp["tag"],
					func() -> void:
						focused_sandbox_node = nid
						_submit_action(op_id, {}, false)
				)
			else:
				var lock_reason := _text("insufficient_tokens") if tokens_now < 2 else "[%s]" % sp["need_hint"]
				_add_blade(
					_text("locked_building") % sp["blade"],
					lock_reason,
					func() -> void:
						focused_sandbox_node = nid
						_sync_narrative_and_blades(),
					false,
					true
				)

		# Navigation blade back to remaining motions or final reckoning
		if String(rec.get("motion_camping", "")).is_empty():
			_add_blade(_text("to_camping"), _text("next_motion"), func() -> void: select_agenda("camping"), false, true)
		elif String(rec.get("motion_firefly", "")).is_empty():
			_add_blade(_text("to_firefly"), _text("next_motion"), func() -> void: select_agenda("firefly"), false, true)
		elif "conclude_council" in avail:
			_add_blade(_text("to_conclusion"), _text("final_tag"), func() -> void: select_agenda("conclude"), true, false)
		return

	# Phase 3B: Motion 2 — Reservoir Meadow 300-Tent Commercial Glamping Crisis
	if active_agenda == "camping" and String(rec.get("motion_camping", "")).is_empty():
		_speaker = _text("camping_speaker")
		_narrative = _text("camping_dialogue")
		_archive_note = _text("camping_archive")
		_section = _text("camping_section")
		if "veto_camping" in avail:
			_add_blade(
				_text("veto_camping"),
				_text("veto_figures"),
				func() -> void: _submit_action("veto_camping", {}, true),
				true
			)
		_add_blade(
			_text("pact_camping"),
			_text("pact_figures"),
			func() -> void: _submit_action("pact_camping", {}, false)
		)
		_add_blade(
			_text("commercial_camping"),
			_text("commercial_figures"),
			func() -> void: _submit_action("commercial_camping", {}, false)
		)
		_add_blade(
			_text("sandbox_before_vote"),
			_text("tokens_left") % int(prog.get("tokens", 0)),
			func() -> void: select_agenda("sandbox"),
			false,
			true
		)
		return

	# Phase 3C: Motion 3 — South Valley 9 PM Dark-Sky Firefly Pact vs Commercial Lightshow
	if active_agenda == "firefly" and String(rec.get("motion_firefly", "")).is_empty():
		_speaker = _text("firefly_speaker")
		_narrative = _text("firefly_dialogue")
		_archive_note = _text("firefly_archive")
		_section = _text("firefly_section")
		_add_blade(
			_text("darksky_firefly"),
			_text("darksky_figures"),
			func() -> void: _submit_action("darksky_firefly", {}, false)
		)
		_add_blade(
			_text("lightshow_firefly"),
			_text("lightshow_figures"),
			func() -> void: _submit_action("lightshow_firefly", {}, false)
		)
		_add_blade(
			_text("revisit_sandbox"),
			_text("tokens_left") % int(prog.get("tokens", 0)),
			func() -> void: select_agenda("sandbox"),
			false,
			true
		)
		return

	# Phase 3D: Ready for 10-Year Stewardship Final Reckoning (`conclude_council`)
	var preview_ending := _predict_ending_title(int(prog.get("clarity", 20)), int(prog.get("warmth", 0)))
	_speaker = _text("conclusion_speaker")
	_narrative = _text("conclusion_dialogue")
	_archive_note = _text("conclusion_archive") % [
		preview_ending,
		int(prog.get("clarity", 20)),
		maxi(0, int(prog.get("warmth", 0))),
		_built_count(rec),
	]
	_section = _text("conclusion_section")
	if _has_any_sandbox_avail(avail):
		_add_blade(
			_text("more_buildings") % int(prog.get("tokens", 0)),
			_text("build_before_sealing"),
			func() -> void: select_agenda("sandbox")
		)
	if "conclude_council" in avail:
		_add_blade(
			_text("conclude"),
			_text("end_tag"),
			func() -> void: _submit_action("conclude_council", {}, true),
			true
		)
	_add_blade(
		_text("entire_sandbox"),
		_text("sandbox_tag"),
		func() -> void: set_camera_tab("sandbox"),
		false,
		true
	)


func _built_count(rec: Dictionary) -> int:
	var n := 0
	for nid in NODE_ORDER:
		if int(rec.get(sandbox_nodes[nid]["record_key"], 0)) > 0:
			n += 1
	return n


func _predict_ending_title(c: int, w: int) -> String:
	if c >= 85 and w >= 75:
		return _text("mirror_title")
	elif c >= 65:
		return _text("emerald_title")
	return _text("fragile_title")


func _populate_ending_summary(ending: String, prog: Dictionary, rec: Dictionary) -> void:
	var c := int(prog.get("clarity", 20))
	var w := maxi(0, int(prog.get("warmth", 0)))
	var built_n := _built_count(rec)
	match ending:
		"mirror_harmony":
			_speaker = _text("mirror_speaker")
			_narrative = _text("mirror_dialogue")
		"emerald_steward":
			_speaker = _text("emerald_speaker")
			_narrative = _text("emerald_dialogue")
		_:
			_speaker = _text("fragile_speaker")
			_narrative = _text("fragile_dialogue")

	_archive_note = _text("ending_archive") % [
		c, w, built_n, int(prog.get("nextRebate", 0))
	]
	_section = _text("ending_section")
	_add_blade(
		_text("finished_sandbox"),
		_text("sandbox_tag"),
		func() -> void: set_camera_tab("sandbox"),
		false,
		true
	)
	_add_blade(
		_text("contemplate"),
		_text("music_tag"),
		func() -> void: enter_contemplation(),
		false,
		true
	)
	_add_blade(
		_text("leave"),
		_text("map_key"),
		_leave_scene
	)


func _submit_action(op: String, args: Dictionary, heavy_stamp: bool) -> void:
	if not TaskLink.submit(op, args):
		return
	TaskLink.remember(SITE_ID, _current_pose())
	if op == "seed_grant":
		OrientalSfxSuite.play(self, "celadon_tokens", -6.5, 1.0, "SFX")
		_animate_veto_seal_stamp()
	elif op == "veto_camping" or op == "conclude_council":
		OrientalSfxSuite.play(self, "bronze_gavel", -5.0, 1.0, "SFX")
		_animate_veto_seal_stamp()
	elif op.begins_with("build_"):
		OrientalSfxSuite.play(self, "sandtable_place", -6.5, 1.0, "SFX")
	elif op == "darksky_firefly":
		OrientalSfxSuite.play(self, "jade_pin", -7.5, 1.0, "UI")
	elif heavy_stamp:
		if _sfx_stamp:
			_sfx_stamp.play()
		_animate_veto_seal_stamp()
	else:
		_play_paper_sfx()

	entry = TaskLink.entry(TASK)
	if op.begins_with("build_"):
		# Stay on sandbox view if more tokens remain and user is building sandbox nodes
		var avail_after: Array = entry.get("available", [])
		if _has_any_sandbox_avail(avail_after):
			active_agenda = "sandbox"
		else:
			_auto_select_agenda()
			if active_agenda != "sandbox" and cam_tab == CamTab.SANDBOX:
				cam_tab = CamTab.HALL
	else:
		_auto_select_agenda()
		if active_agenda == "sandbox":
			cam_tab = CamTab.SANDBOX
		elif cam_tab in [CamTab.SANDBOX, CamTab.SEAL] and active_agenda != "sandbox":
			cam_tab = CamTab.HALL

	_sync_all(true)
	match op:
		"seed_grant":
			_play_voice_hook("council_seed_tokens")
		"veto_camping", "pact_camping":
			_play_voice_hook("council_camping_veto")
		"darksky_firefly":
			_play_voice_hook("council_firefly_darksky")
		"conclude_council":
			_play_voice_hook("council_ending_harmony")
	_trigger_shen_speech_gesture(2.6)


func _animate_veto_seal_stamp() -> void:
	if _veto_seal == null or EntryPreferences.reduced_motion:
		return
	var rest_y := float(_veto_seal.get_meta("rest_y", 0.0))
	var tw := create_tween()
	tw.tween_property(_veto_seal, "position:y", rest_y + 0.085, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_veto_seal, "position:y", rest_y, 0.11).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)


func _play_paper_sfx() -> void:
	if _sfx_sheet:
		_sfx_sheet.play()


# ---- Frame Loop: Perimeter Walk, Smooth Camera & 3D Callouts ----

func _hud_modal_open() -> bool:
	return %TopRightActions.is_journal_open() or %TopRightActions.is_quick_settings_open() or %Dialogue.is_history_open()


func _physics_process(delta: float) -> void:
	if _hud_modal_open():
		return
	if cam_tab != CamTab.HALL:
		return
	var axis := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	if axis.length_squared() > 0.001:
		var world_dir := axis.rotated(-hall_yaw)
		var candidate := walker_pos + world_dir * (2.6 * delta)
		# Keep stroll smoothly inside auditorium walls and outside the central elm table + chairs
		candidate.x = clampf(candidate.x, -6.6, 6.6)
		candidate.y = clampf(candidate.y, -6.2, 6.2)
		var r := candidate.length()
		if r < 2.85 and r > 0.001:
			candidate = candidate.normalized() * 2.85
		walker_pos = candidate


func _process(delta: float) -> void:
	var allow_motion := not EntryPreferences.reduced_motion
	if is_instance_valid(_dust_particles):
		_dust_particles.visible = allow_motion
		_dust_particles.emitting = allow_motion
	if allow_motion and not _lantern_lights.is_empty():
		var t_sec := Time.get_ticks_msec() * 0.001
		for idx in _lantern_lights.size():
			var lgt := _lantern_lights[idx]
			if is_instance_valid(lgt):
				var base_e := 0.52 if idx >= 4 else 0.44
				lgt.light_energy = base_e + sin(t_sec * 2.1 + float(idx) * 1.3) * 0.025
	if not _shen_voice_active and _shen_talk_hold > 0.0:
		_shen_talk_hold -= delta
		if _shen_talk_hold <= 0.0:
			_play_npc_clip("idle")
	_update_npc_facing(delta)
	_update_camera(delta, false)
	_update_sandbox_callouts()


func _update_camera(delta: float, instant: bool) -> void:
	var target_eye: Vector3
	var target_look: Vector3
	var target_fov: float
	var sec := Time.get_ticks_msec() * 0.001
	var breath := 0.0 if EntryPreferences.reduced_motion else sin(sec * 0.95) * 0.012

	match cam_tab:
		CamTab.SANDBOX:
			var center := Vector3(0.0, 0.88, 0.0)
			var offset := Vector3(
				sin(sandbox_yaw) * cos(sandbox_pitch) * sandbox_dist,
				sin(sandbox_pitch) * sandbox_dist,
				cos(sandbox_yaw) * cos(sandbox_pitch) * sandbox_dist
			)
			target_eye = center + offset + Vector3(0.0, breath * 0.5, 0.0)
			target_look = Vector3(0.0, 0.84, 0.02)
			target_fov = 39.0
		CamTab.SEAL:
			var sway_x := 0.0 if EntryPreferences.reduced_motion else sin(sec * 0.55) * 0.025
			target_eye = Vector3(-1.48 + sway_x, 1.24 + breath * 0.4, 1.42)
			target_look = Vector3(-0.56, 0.83, 0.62)
			target_fov = 35.0
		CamTab.CONTEMPLATE:
			_vista_elapsed += delta
			var u := 0.5 - 0.5 * cos(_vista_elapsed * 0.16)
			if EntryPreferences.reduced_motion:
				u = 0.35
			var eye_a := Vector3(-4.45, 2.15, 4.55)
			var eye_b := Vector3(-2.65, 2.45, 4.95)
			var look_a := Vector3(1.15, 2.05, -0.65)
			var look_b := Vector3(0.55, 2.25, -0.85)
			target_eye = eye_a.lerp(eye_b, u) + Vector3(_mouse_norm.x * 0.12, breath - _mouse_norm.y * 0.08, 0.0)
			target_look = look_a.lerp(look_b, u)
			target_fov = 52.0
		_:
			# CamTab.HALL: orbit around central round table influenced subtly by perimeter stroll
			var pivot := Vector3(walker_pos.x * 0.14, 0.96 + breath, walker_pos.y * 0.14)
			var offset := Vector3(
				sin(hall_yaw) * cos(hall_pitch) * hall_dist,
				sin(hall_pitch) * hall_dist,
				cos(hall_yaw) * cos(hall_pitch) * hall_dist
			)
			target_eye = pivot + offset
			target_eye.x = clampf(target_eye.x, -7.2, 7.2)
			target_eye.z = clampf(target_eye.z, -6.8, 6.8)
			target_eye.y = clampf(target_eye.y, 1.15, 4.45)
			target_look = Vector3(0.28, 1.38, -0.24)
			target_fov = 50.0

	var rate := 1.0 if (instant or EntryPreferences.reduced_motion) else clampf(delta * (3.2 if cam_tab == CamTab.CONTEMPLATE else 7.5), 0.0, 1.0)
	_cam_eye = _cam_eye.lerp(target_eye, rate)
	_cam_look = _cam_look.lerp(target_look, rate)
	_cam_fov = lerpf(_cam_fov, target_fov, rate)

	var cam := %Camera3D as Camera3D
	cam.fov = _cam_fov
	if _cam_eye.distance_squared_to(_cam_look) > 0.0001:
		cam.look_at_from_position(_cam_eye, _cam_look, Vector3.UP)


func _update_sandbox_callouts() -> void:
	if cam_tab != CamTab.SANDBOX:
		return
	var cam := %Camera3D as Camera3D
	var vp := get_viewport().get_visible_rect().size
	var rec: Dictionary = entry.get("record", {})
	for nid: String in NODE_ORDER:
		var btn: Button = _sandbox_callouts[nid]
		var spec: Dictionary = sandbox_nodes[nid]
		var wp: Vector3 = spec["world_offset"]
		if cam.is_position_behind(wp):
			btn.visible = false
			continue
		var sp := cam.unproject_position(wp)
		if sp.x < 40.0 or sp.x > vp.x - 40.0 or sp.y < 70.0 or sp.y > vp.y - 240.0:
			btn.visible = false
			continue
		var built := int(rec.get(spec["record_key"], 0)) > 0
		var sel := (focused_sandbox_node == nid)
		var glyph := "◆" if (built or sel) else "◇"
		var suffix := _text("completed_suffix") if built else ""
		btn.text = "%s %s%s" % [glyph, spec["name"], suffix]
		var c := Color(0.64, 0.90, 0.82, 0.98) if built else (Color(0.96, 0.86, 0.62, 1.0) if sel else Color(0.88, 0.84, 0.76, 0.88))
		btn.add_theme_color_override("font_color", c)
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86, 1.0))
		btn.visible = true
		btn.reset_size()
		btn.position = sp - Vector2(btn.size.x * 0.5, btn.size.y + 8.0)


# ---- Input: Orbit Drag, Wheel Zoom, 3D Tabletop Picking & Hotkeys ----

func _unhandled_input(event: InputEvent) -> void:
	if _hud_modal_open():
		return
	if event is InputEventMouseMotion:
		var vp := get_viewport().get_visible_rect().size
		if vp.x > 1.0 and vp.y > 1.0:
			_mouse_norm = (event.position / vp - Vector2(0.5, 0.5)) * 2.0
		if (_pointer_down or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0) and cam_tab in [CamTab.HALL, CamTab.SANDBOX]:
			if _pointer_down and event.position.distance_to(_pointer_start) > 5.0:
				_dragging = true
			if _dragging or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
				if cam_tab == CamTab.HALL:
					hall_yaw -= event.relative.x * 0.0046
					hall_pitch = clampf(hall_pitch + event.relative.y * 0.0036, 0.12, 0.68)
				elif cam_tab == CamTab.SANDBOX:
					sandbox_yaw -= event.relative.x * 0.0046
					sandbox_pitch = clampf(sandbox_pitch + event.relative.y * 0.0036, 0.48, 1.22)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if cam_tab == CamTab.HALL:
				hall_dist = clampf(hall_dist - 0.35, 2.25, 6.2)
			elif cam_tab == CamTab.SANDBOX:
				sandbox_dist = clampf(sandbox_dist - 0.22, 1.45, 3.3)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if cam_tab == CamTab.HALL:
				hall_dist = clampf(hall_dist + 0.35, 2.25, 6.2)
			elif cam_tab == CamTab.SANDBOX:
				sandbox_dist = clampf(sandbox_dist + 0.22, 1.45, 3.3)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down = true
				_dragging = false
				_pointer_start = event.position
			else:
				var clicked := _pointer_down and not _dragging
				_pointer_down = false
				_dragging = false
				if clicked and cam_tab in [CamTab.HALL, CamTab.SANDBOX]:
					_pick_tabletop_hotspot(event.position)

	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_V:
				get_viewport().set_input_as_handled()
				toggle_contemplation()
			KEY_1:
				get_viewport().set_input_as_handled()
				set_camera_tab("hall")
			KEY_2:
				get_viewport().set_input_as_handled()
				set_camera_tab("sandbox")
			KEY_3:
				get_viewport().set_input_as_handled()
				set_camera_tab("seal")


func _pick_tabletop_hotspot(screen_pos: Vector2) -> void:
	# Intersect camera ray with tabletop plane y = 0.82m to allow intuitive clicking on sandbox, seal, or scrolls
	var cam := %Camera3D as Camera3D
	var ro := cam.project_ray_origin(screen_pos)
	var rd := cam.project_ray_normal(screen_pos)
	if absf(rd.y) < 0.02:
		return
	var t := (0.82 - ro.y) / rd.y
	if t <= 0.0 or t > 18.0:
		return
	var hit := ro + rd * t
	var hit_xz := Vector2(hit.x, hit.z)

	if cam_tab == CamTab.SANDBOX:
		for nid: String in NODE_ORDER:
			var wp: Vector3 = sandbox_nodes[nid]["world_offset"]
			if hit_xz.distance_to(Vector2(wp.x, wp.z)) <= 0.28:
				focused_sandbox_node = nid
				_play_paper_sfx()
				_sync_narrative_and_blades()
				return
		return

	# In HALL mode: clicking center sandbox zooms smoothly to SANDBOX; clicking brass seal opens SEAL
	if hit_xz.length() <= 0.96:
		_play_paper_sfx()
		set_camera_tab("sandbox")
	elif hit_xz.distance_to(Vector2(-0.96, 0.78)) <= 0.42:
		_play_paper_sfx()
		set_camera_tab("seal")


func _leave_scene() -> void:
	if _voice_player != null and _voice_player.has_method("stop_line"):
		_voice_player.call("stop_line")
	TaskLink.remember(SITE_ID, _current_pose())
	if _bgm:
		_bgm.stop()
	if _ambience:
		_ambience.stop()
	TaskLink.leave()


const NPC_SHEN_GLB := "res://assets/models/characters/npc_shen_elder.glb"
const VOICE_PLAYER_PATH := "res://src/audio/voice_line_player.gd"

var _npc_shen: Node3D = null
var _npc_shen_anim: AnimationPlayer = null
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


func _bind_shen_performance_aliases() -> void:
	if _npc_shen_anim == null:
		return
	var lib := _npc_shen_anim.get_animation_library(&"")
	if lib == null:
		return
	# Ensure smooth crossfade aliases between "idle" <-> "think_nod" and "talk" <-> "point_ledger"
	if _npc_shen_anim.has_animation(&"idle") and not _npc_shen_anim.has_animation(&"think_nod"):
		var idle_dup := _npc_shen_anim.get_animation(&"idle").duplicate() as Animation
		idle_dup.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(&"think_nod", idle_dup)
	elif _npc_shen_anim.has_animation(&"think_nod") and not _npc_shen_anim.has_animation(&"idle"):
		var tn_dup := _npc_shen_anim.get_animation(&"think_nod").duplicate() as Animation
		tn_dup.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(&"idle", tn_dup)
	if _npc_shen_anim.has_animation(&"talk") and not _npc_shen_anim.has_animation(&"point_ledger"):
		var talk_dup := _npc_shen_anim.get_animation(&"talk").duplicate() as Animation
		talk_dup.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(&"point_ledger", talk_dup)
	elif _npc_shen_anim.has_animation(&"point_ledger") and not _npc_shen_anim.has_animation(&"talk"):
		var pl_dup := _npc_shen_anim.get_animation(&"point_ledger").duplicate() as Animation
		pl_dup.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(&"talk", pl_dup)


func _play_npc_clip(clip_name: String) -> void:
	if _npc_shen_anim == null:
		return
	var candidates: Array[String] = []
	if clip_name in ["talk", "point_ledger"]:
		candidates = ["talk", "point_ledger", "idle", "think_nod"]
	else:
		candidates = ["idle", "think_nod"]
	for c in candidates:
		for anim_key: StringName in _npc_shen_anim.get_animation_list():
			var low := String(anim_key).to_lower()
			if low == c or low.ends_with("/" + c):
				var anim_res := _npc_shen_anim.get_animation(anim_key)
				if anim_res != null:
					anim_res.loop_mode = Animation.LOOP_LINEAR
				var still := EntryPreferences.reduced_motion
				if _npc_shen_anim.current_animation != String(anim_key) or not _npc_shen_anim.is_playing():
					_npc_shen_anim.play(anim_key, 0.0 if still else 0.36)
				_npc_shen_anim.speed_scale = 0.0 if still else 1.0
				if still and anim_res != null:
					_npc_shen_anim.seek(anim_res.length * 0.28, true)
				return


func _trigger_shen_speech_gesture(duration := 2.4) -> void:
	if EntryPreferences.reduced_motion:
		return
	_shen_talk_hold = maxf(_shen_talk_hold, duration)
	_play_npc_clip("talk")


func _setup_shen_three_point_lighting() -> void:
	var rig_node := Node3D.new()
	rig_node.name = "ShenElderThreePointLighting"
	add_child(rig_node)

	# 1. Warm Clerestory Key Light (45-deg East-South-East -> crisp hm08 corneal catchlight & warm skin tones)
	var key_l := OmniLight3D.new()
	key_l.name = "ShenCinemaKeyLight"
	key_l.position = Vector3(0.56, 2.08, -1.50)
	key_l.light_color = Color(1.0, 0.90, 0.72)
	key_l.light_energy = 0.78
	key_l.light_specular = 0.96
	key_l.omni_range = 3.6
	key_l.omni_attenuation = 1.25
	key_l.shadow_enabled = false
	rig_node.add_child(key_l)

	# 2. Soft Silk-Lantern Fill Light (West-South-West -> gentle shadow-side facial fill)
	var fill_l := OmniLight3D.new()
	fill_l.name = "ShenSilkFillLight"
	fill_l.position = Vector3(-1.26, 1.76, -1.62)
	fill_l.light_color = Color(0.96, 0.85, 0.68)
	fill_l.light_energy = 0.32
	fill_l.light_specular = 0.44
	fill_l.omni_range = 3.2
	fill_l.omni_attenuation = 1.35
	fill_l.shadow_enabled = false
	rig_node.add_child(fill_l)

	# 3. Cool Celadon Rim Light (North-West behind head & shoulders -> silver-frosted hair & collar halo)
	var rim_l := OmniLight3D.new()
	rim_l.name = "ShenCeladonRimLight"
	rim_l.position = Vector3(-0.50, 2.30, -3.22)
	rim_l.light_color = Color(0.58, 0.85, 0.96)
	rim_l.light_energy = 0.66
	rim_l.light_specular = 0.92
	rim_l.omni_range = 3.5
	rim_l.omni_attenuation = 1.28
	rim_l.shadow_enabled = false
	rig_node.add_child(rim_l)


func _setup_npc_and_voice() -> void:
	_npc_shen = Node3D.new()
	_npc_shen.name = "ShenElderHeroNPC"
	_npc_shen.position = Vector3(-0.36, 0.0, -2.36)
	var look_dir := Vector3(0.25, 0.0, 2.50) - _npc_shen.position
	_npc_shen.rotation.y = atan2(look_dir.x, look_dir.z)
	add_child(_npc_shen)
	CharacterLiveliness.attach(_npc_shen, 105)
	_setup_shen_three_point_lighting()

	var model := _load_character_glb(NPC_SHEN_GLB)
	if model != null:
		_npc_shen.add_child(model)
		_npc_shen_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_bind_shen_performance_aliases()
		_play_npc_clip("idle")

	var qm := QuadMesh.new()
	qm.size = Vector2(0.94, 0.94)
	var sh_mi := MeshInstance3D.new()
	sh_mi.mesh = qm
	sh_mi.rotation_degrees.x = -90.0
	sh_mi.position = Vector3(0.0, 0.012, 0.0)
	var sh_shader := Shader.new()
	sh_shader.code = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled;\nvoid fragment() { float d = length(UV - vec2(0.5)) * 2.0; float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.85) * 0.44; ALBEDO = vec3(0.02, 0.04, 0.04); ALPHA = a; }\n"
	var smat := ShaderMaterial.new()
	smat.shader = sh_shader
	sh_mi.material_override = smat
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_npc_shen.add_child(sh_mi)

	_voice_badge = Label.new()
	_voice_badge.name = "VoiceOriginBadge"
	_voice_badge.text = _text("voice")
	_voice_badge.visible = false
	_voice_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voice_badge.add_theme_font_override("font", FONT_MED)
	_voice_badge.add_theme_font_size_override("font_size", 13)
	_voice_badge.add_theme_color_override("font_color", Color(0.93, 0.81, 0.50, 0.96))
	$HUD/MainCouncilHUD/TopBarRow/TitleCluster.add_child(_voice_badge)

	if ResourceLoader.exists(VOICE_PLAYER_PATH):
		var vscript := ResourceLoader.load(VOICE_PLAYER_PATH) as Script
		if vscript != null:
			_voice_player = vscript.new()
			_voice_player.call("setup", self, _bgm)
			_voice_player.connect("speaking_started", func(_lid: String, _spk: String) -> void:
				_shen_voice_active = true
				if _voice_badge != null:
					_voice_badge.visible = true
				_play_npc_clip("talk")
			)
			_voice_player.connect("speaking_finished", func(_lid: String) -> void:
				_shen_voice_active = false
				_shen_talk_hold = 0.0
				if _voice_badge != null:
					_voice_badge.visible = false
				_play_npc_clip("idle")
			)


func _play_voice_hook(line_id: String) -> void:
	if _voice_player != null and _voice_player.has_method("play_line"):
		_voice_player.call("play_line", line_id)


func _update_npc_facing(delta: float) -> void:
	if _npc_shen == null:
		return
	var target := _cam_eye if cam_tab == CamTab.HALL else Vector3(0.0, 0.0, 0.8)
	var d := Vector2(target.x - _npc_shen.position.x, target.z - _npc_shen.position.z)
	if d.length() > 0.35:
		_npc_shen.rotation.y = lerp_angle(_npc_shen.rotation.y, atan2(d.x, d.y), 1.0 - exp(-4.8 * delta))
