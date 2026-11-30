extends Node3D
## Walkable village with six manifest-bound stations and positional audio.

const VILLAGE_SCENE := "res://scenes/world/qingshan_village.tscn"
const HUB_SCENE := "res://scenes/ui/village_hub.tscn"
const VILLAGE_GLB := "res://assets/models/qingshan_village/qingshan_village_hub.glb"
const STROLLER_GLB_REP := "res://assets/models/characters/villager_rep.glb"
const STROLLER_GLB_WITNESS := "res://assets/models/characters/trust_witness.glb"
const STROLLER_GLB_SURVEYOR := "res://assets/models/characters/protagonist_explorer.glb"
const STROLLER_GLB_TEA := "res://assets/models/characters/npc_aming_tea.glb"
const VOICE_PLAYER_SCRIPT := "res://src/audio/voice_line_player.gd"
const VOICE_MANIFEST_PATH := "res://data/voice_manifest.json"

const SceneCurtain = preload("res://src/ui/scene_curtain.gd")
const VillageHub = preload("res://src/ui/village_hub.gd")

const FONT_REG := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const FONT_MED := preload("res://assets/fonts/lxgw_wenkai_medium.ttf")
const SHADER_SKY := preload("res://src/world/qingshan/sky.gdshader")
const TEX_SKY := preload("res://assets/textures/qingshan/sky.webp")

const BGM_VILLAGE := preload("res://assets/audio/bgm/bgm_bamboo_courtyard.ogg")
const AMBIENCE_BREEZE := preload("res://assets/field_desk/sound/winter_bamboo.wav")
const SFX_PAPER := preload("res://assets/field_desk/sound/turn_sheet.wav")

# Shared Qingshan PBR texture library
const TEX_FOREST := preload("res://assets/textures/qingshan/forestFloor.webp")
const NRM_FOOTPATH := preload("res://assets/textures/qingshan/normal-footpath.webp")
const TEX_PAVING := preload("res://assets/textures/qingshan/paving.webp")
const TEX_STONE := preload("res://assets/textures/qingshan/stoneBlock.webp")
const NRM_STONE := preload("res://assets/textures/qingshan/normal-stoneBlock.webp")
const TEX_PLASTER := preload("res://assets/textures/qingshan/plaster.webp")
const NRM_PLASTER := preload("res://assets/textures/qingshan/normal-plaster.webp")
const TEX_BRICK := preload("res://assets/textures/qingshan/brick.webp")
const NRM_BRICK := preload("res://assets/textures/qingshan/normal-brick.webp")
const TEX_ROOF := preload("res://assets/textures/qingshan/roof.webp")
const NRM_ROOF := preload("res://assets/textures/qingshan/normal-roof.webp")
const TEX_TIMBER := preload("res://assets/textures/qingshan/timber.webp")
const NRM_TIMBER := preload("res://assets/textures/qingshan/normal-timber.webp")
const TEX_BARK := preload("res://assets/textures/qingshan/bark.webp")

const STROLLER_WALK_SPEED := 1.50
const STROLLER_WALK_STRIDE := 1.768
const STROLLER_WALK_SCALE := STROLLER_WALK_SPEED / STROLLER_WALK_STRIDE  # 1.0135 -> zero foot-sliding!

# ==============================================================================
# CUSTOM GL COMPATIBILITY 3D SHADERS (AAA ORIENTAL SCENIC SUITE)
# ==============================================================================

const WATER_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform sampler2D normal_detail : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_col : source_color = vec3(0.24, 0.40, 0.26);
uniform vec3 deep_col : source_color = vec3(0.09, 0.23, 0.18);
uniform vec3 sky_col : source_color = vec3(0.68, 0.85, 0.84);
uniform vec3 foam_col : source_color = vec3(0.94, 0.97, 0.92);
uniform float clarity_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = v_world.xz * 0.085 + vec2(TIME * 0.018, -TIME * 0.012);
	vec2 uv2 = v_world.xz * 0.165 + vec2(-TIME * 0.014, TIME * 0.021);
	vec3 n1 = texture(normal_detail, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(normal_detail, uv2).rgb * 2.0 - 1.0;
	vec3 wave_n = normalize(vec3((n1.x + n2.x) * 0.30, (n1.y + n2.y) * 0.30, 1.0));

	float rip = sin(v_world.x * 0.65 - TIME * 1.35 + cos(v_world.z * 0.55) * 1.2) * 0.5 + 0.5;
	float bay_blend = smoothstep(52.0, 88.0, v_world.x);
	vec3 body = mix(shallow_col, deep_col, clamp(0.34 + bay_blend * 0.48 - rip * 0.10, 0.0, 1.0));

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.1);
	float mirror_gain = mix(0.35, 0.72, clarity_factor);
	vec3 col = mix(body, sky_col, fresnel * mirror_gain);

	// Golden-morning sunlit water sparkle halation
	float sun_glint = smoothstep(0.83, 0.985, rip * (0.5 + 0.5 * sin(v_world.z * 1.85 + TIME * 2.15)));
	float sparkle = sun_glint * mix(0.08, 0.28, clarity_factor);
	col = mix(col, foam_col, sparkle);

	ALBEDO = col;
	ALPHA = mix(0.94, 0.87, clarity_factor);
	NORMAL_MAP = wave_n * 0.5 + 0.5;
	ROUGHNESS = mix(0.24, 0.06, clarity_factor);
	SPECULAR = mix(0.48, 0.92, clarity_factor);
}
"""

const FOLIAGE_CARD_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint_base : source_color = vec3(0.76, 0.88, 0.74);
uniform vec3 tint_tip : source_color = vec3(1.08, 1.06, 0.88);
uniform vec3 sss_color : source_color = vec3(0.62, 0.78, 0.26);
uniform float alpha_cut : hint_range(0.1, 0.8) = 0.40;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.075;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.32;
uniform float hang_curtain : hint_range(0.0, 1.0) = 0.0;
uniform float cantilever_h : hint_range(0.0, 16.0) = 0.0;

varying vec3 v_wp;
varying float v_flex;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float card_flex = mix(clamp(UV.y, 0.0, 1.0), clamp(1.0 - UV.y, 0.0, 1.0), hang_curtain);
	v_flex = card_flex;

	float gust = sin(TIME * wind_speed * 0.46 - wp.x * 0.075 - wp.z * 0.065) * 0.5 + 0.5;
	float branch_sway = sin(TIME * wind_speed * 1.08 + wp.x * 0.31 + wp.z * 0.27);
	float leaf_flutter = sin(TIME * wind_speed * 4.15 + wp.x * 3.1 + wp.y * 3.6 + UV.x * 6.283) * 0.24;

	float h_factor = cantilever_h > 0.1 ? clamp(VERTEX.y / cantilever_h, 0.0, 1.0) : clamp((wp.y - 1.2) / 9.5, 0.15, 1.0);
	float macro_amp = wind_strength * (0.62 + 0.65 * gust) * (cantilever_h > 0.1 ? (h_factor * h_factor) : (0.35 + 0.65 * card_flex));

	VERTEX.x += branch_sway * macro_amp + leaf_flutter * wind_strength * card_flex * 0.65;
	VERTEX.z += cos(TIME * wind_speed * 0.86 + wp.z * 0.29 + wp.x * 0.19) * macro_amp * 0.62;
	VERTEX.y += leaf_flutter * wind_strength * card_flex * 0.22;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Soft hemispherical canopy normal blend for plush Oriental painterly lighting
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.38));

	float vvar = sin(v_wp.x * 0.42 + v_wp.z * 0.37) * 0.5 + 0.5;
	vec3 tone = mix(tint_base, tint_tip, clamp(v_flex * 0.68 + vvar * 0.32, 0.0, 1.0));
	ALBEDO = tex.rgb * tone;
	ROUGHNESS = 0.56;
	SPECULAR = 0.26;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = smoothstep(-0.38, 0.82, ndl);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * mix(vec3(0.14, 0.24, 0.23), vec3(1.04, 0.99, 0.91), wrap) * 0.94;
	float trans = pow(clamp(dot(VIEW, -LIGHT + NORMAL * 0.36), 0.0, 1.0), 2.2);
	DIFFUSE_LIGHT += sss_color * LIGHT_COLOR * ATTENUATION * trans * (0.32 + 0.48 * v_flex) * 0.42;
}
"""

const SOLID_FOLIAGE_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 base_color : source_color = vec3(0.15, 0.33, 0.14);
uniform vec3 tip_color : source_color = vec3(0.29, 0.47, 0.20);
uniform vec3 sss_color : source_color = vec3(0.56, 0.70, 0.26);
uniform float wind_strength : hint_range(0.0, 0.3) = 0.025;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.25;

varying vec3 v_wp;
varying float v_h;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_h = clamp((wp.y - 0.8) / 5.0, 0.0, 1.0);
	float sway = sin(TIME * wind_speed + wp.x * 0.45 + wp.z * 0.38);
	VERTEX.x += sway * wind_strength * v_h;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float vvar = sin(v_wp.x * 0.65 + v_wp.z * 0.52) * 0.5 + 0.5;
	ALBEDO = mix(base_color, tip_color, clamp(v_h * 0.55 + vvar * 0.45, 0.0, 1.0));
	ROUGHNESS = 0.62;
	SPECULAR = 0.22;
}

void light() {
	float wrap = smoothstep(-0.35, 0.80, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * mix(vec3(0.14, 0.23, 0.22), vec3(1.02, 0.99, 0.92), wrap) * 0.92;
	float trans = pow(clamp(dot(VIEW, -LIGHT + NORMAL * 0.35), 0.0, 1.0), 2.3);
	DIFFUSE_LIGHT += sss_color * LIGHT_COLOR * ATTENUATION * trans * 0.28;
}
"""

const BAMBOO_CULM_SHADER_CODE := """
shader_type spatial;

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 culm_young : source_color = vec3(0.36, 0.56, 0.26);
uniform vec3 culm_mature : source_color = vec3(0.48, 0.64, 0.32);
uniform vec3 ring_col : source_color = vec3(0.72, 0.76, 0.52);
uniform float wind_strength : hint_range(0.0, 0.5) = 0.135;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.42;
uniform float culm_height : hint_range(2.0, 16.0) = 10.2;

varying float v_y_local;
varying float v_seed;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_y_local = max(VERTEX.y, 0.0);
	v_seed = fract(sin(dot((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz, vec2(12.9898, 78.233))) * 43758.5453);
	float h = clamp(VERTEX.y / culm_height, 0.0, 1.0);
	float gust = sin(TIME * wind_speed * 0.46 - wp.x * 0.075 - wp.z * 0.065) * 0.5 + 0.5;
	float sway = sin(TIME * wind_speed * 1.08 + wp.x * 0.31 + wp.z * 0.27);
	float amp = wind_strength * (0.62 + 0.65 * gust) * (h * h);
	VERTEX.x += sway * amp;
	VERTEX.z += cos(TIME * wind_speed * 0.86 + wp.z * 0.29 + wp.x * 0.19) * amp * 0.62;
}

void fragment() {
	vec3 btex = texture(bark_tex, UV * vec2(1.0, 2.0)).rgb;
	vec3 body = mix(culm_young, culm_mature, v_seed) * mix(vec3(0.86), btex * 1.35, 0.32);
	// Crisp bamboo nodal rings (`竹节`) every ~1.7m
	float node_band = exp(-pow(fract(v_y_local / 1.70 + 0.05) - 0.5, 2.0) / 0.0018);
	ALBEDO = mix(body, ring_col, clamp(node_band * 0.65, 0.0, 0.65));
	ROUGHNESS = mix(0.38, 0.68, clamp(node_band, 0.0, 1.0));
	SPECULAR = 0.42;
}
"""

const CLOTH_BANNER_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 cloth_color : source_color = vec3(0.13, 0.26, 0.40);
uniform vec3 trim_gold : source_color = vec3(0.84, 0.70, 0.42);
uniform float wind_speed : hint_range(0.5, 5.0) = 2.35;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hang = clamp(UV.y, 0.0, 1.0);
	float wave1 = sin(TIME * wind_speed - hang * 4.2 + wp.x * 0.5 + wp.z * 0.4);
	float wave2 = cos(TIME * wind_speed * 1.7 - hang * 7.5 + UV.x * 2.5) * 0.35;
	float disp = (wave1 + wave2) * 0.085 * pow(hang, 1.35);
	VERTEX.x += disp;
	VERTEX.z += disp * 0.75;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float border = step(UV.x, 0.065) + step(0.935, UV.x) + step(0.94, UV.y);
	float weave = 0.95 + 0.05 * sin(UV.x * 120.0) * sin(UV.y * 180.0);
	ALBEDO = mix(cloth_color * weave, trim_gold, clamp(border, 0.0, 1.0) * 0.78);
	ROUGHNESS = 0.74;
}
"""

const RIDGE_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base_pine : source_color = vec3(0.12, 0.27, 0.22);
uniform vec3 crest_azurite : source_color = vec3(0.18, 0.35, 0.38);
uniform vec3 mist_veil : source_color = vec3(0.75, 0.85, 0.83);
uniform float mist_height : hint_range(0.1, 0.95) = 0.44;
uniform float max_elev : hint_range(20.0, 100.0) = 42.0;
uniform float haze_floor : hint_range(0.0, 0.7) = 0.14;

varying float v_y;

void vertex() {
	v_y = clamp((VERTEX.y + 4.0) / max_elev, 0.0, 1.0);
}

void fragment() {
	vec3 mineral = mix(base_pine, crest_azurite, smoothstep(0.14, 0.90, v_y));
	float foot_mist = 1.0 - smoothstep(0.0, mist_height, v_y);
	ALBEDO = mix(mineral, mist_veil, clamp(foot_mist * 0.82 + haze_floor, 0.0, 0.95));
}
"""

const MIST_RIBBON_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 mist_color : source_color = vec3(0.88, 0.94, 0.92);
uniform float opacity : hint_range(0.0, 0.5) = 0.16;
uniform float drift_speed : hint_range(0.0, 0.2) = 0.016;

void fragment() {
	float edge_u = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	float edge_v = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265);
	float wisp1 = sin((UV.x + TIME * drift_speed) * 18.8495 + UV.y * 4.5) * 0.5 + 0.5;
	float wisp2 = cos((UV.x - TIME * drift_speed * 0.65) * 31.4159 - UV.y * 6.2) * 0.5 + 0.5;
	float cloud = smoothstep(0.22, 0.88, wisp1 * 0.62 + wisp2 * 0.38);
	ALBEDO = mist_color;
	ALPHA = clamp(edge_u * edge_v * edge_v * cloud * opacity, 0.0, 0.32);
}
"""

const GODRAY_SHADER_CODE := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 beam_color : source_color = vec3(1.0, 0.93, 0.74);
uniform float intensity : hint_range(0.0, 0.3) = 0.048;

void fragment() {
	float ex = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	float ey = smoothstep(0.0, 0.26, UV.y) * (1.0 - smoothstep(0.56, 1.0, UV.y));
	float streak = 0.72 + 0.28 * sin(UV.x * 14.0 + TIME * 0.32);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	ALBEDO = beam_color;
	ALPHA = clamp(ex * ex * ey * streak * facing * intensity, 0.0, 0.35);
}
"""

const CONTACT_SHADOW_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shadow_color : source_color = vec4(0.03, 0.07, 0.06, 0.44);

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.85) * shadow_color.a;
	ALBEDO = shadow_color.rgb;
	ALPHA = clamp(a, 0.0, 0.65);
}
"""

# Shared Flat Pads & Obstacles (1:1 synchronized with build_qingshan_village_v3.py)
const FLAT_PADS := [
	Vector4(0.0, 0.0, 12.5, 0.85),       # 1. Spawn Plaza (outer_r = 22.0)
	Vector4(65.5, -32.0, 10.5, 0.72),    # 2. East Bay Tea Shed (outer_r = 19.0)
	Vector4(-56.0, 34.0, 12.0, 0.95),    # 3. Southwest Market (outer_r = 21.0)
	Vector4(-42.0, -48.0, 12.5, 3.20),   # 4. Northwest Wang Courtyard (outer_r = 23.0)
	Vector4(36.0, -62.0, 10.5, 2.10),    # 5. Northeast Mossy Ravine (outer_r = 19.5)
	Vector4(8.0, 48.0, 15.0, 1.15),      # 6. Central-South Auditorium (outer_r = 25.0)
	Vector4(0.0, -24.0, 5.5, 1.10),      # North bridgehead fork (outer_r = 12.0)
]
const PAD_OUTER := [22.0, 19.0, 21.0, 23.0, 19.5, 25.0, 12.0]

# Circular building/landmark collision footprints (x, z, radius)
const SOLID_OBSTACLES := [
	Vector3(-7.5, -3.5, 2.55),     # Spawn Ancient Camphor stone ring
	Vector3(-3.6, 11.2, 0.75),     # Paifang West Pillar
	Vector3(3.6, 11.2, 0.75),      # Paifang East Pillar
	Vector3(6.8, -2.5, 1.85),      # 2014 Stele Pavilion plinth
	Vector3(65.2, -32.0, 2.15),    # East Bay Tea Shed table/stove core
	Vector3(-56.0, 38.6, 3.40),    # Market Colonnade stalls
	Vector3(-69.5, 44.5, 2.60),    # Tabian Pagoda
	Vector3(-43.5, -55.2, 4.20),   # Wang Main Hall
	Vector3(32.5, -63.5, 2.35),    # Ravine Pavilion
	Vector3(8.0, 60.5, 6.50),      # Cultural Auditorium Hall
	Vector3(1.2, 50.8, 1.65),      # Forecourt Charter Board
	# Residential Hui houses
	Vector3(-20.5, -5.5, 4.2), Vector3(-28.0, 4.5, 4.0), Vector3(-16.5, 24.5, 4.4),
	Vector3(-34.0, 39.5, 4.5), Vector3(-20.0, 53.5, 4.3), Vector3(22.5, 10.5, 4.1),
	Vector3(19.5, -2.5, 3.9), Vector3(31.5, 38.5, 4.4), Vector3(28.5, 55.5, 4.5),
	Vector3(-16.5, -42.5, 4.0), Vector3(-62.0, -34.0, 4.2), Vector3(16.0, -52.0, 3.9),
	Vector3(54.0, -52.0, 3.8), Vector3(52.0, 18.0, 4.1),
]

const PROXIMITY_GREET_DIST := 6.8
const PROXIMITY_LOOK_DIST := 7.5

# Persistent static state & cached procedural 512x512 RGBA botanical textures
static var _intro_played_session := false
static var _sprig_tex_cache: Dictionary = {}
static var _footstep_wav_cache: Dictionary = {}


# Inner Control class for Top-Right 148x148 Dark-Jade & Hairline-Gold Oriental Compass/Radar
class VillageRadarHUD extends Control:
	var host: Node3D
	var font_reg: Font
	var font_med: Font
	var pulse_phase := 0.0

	func _draw() -> void:
		if host == null:
			return
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 3.0

		draw_circle(c, rad + 2.0, Color(0.015, 0.028, 0.027, 0.52))
		draw_circle(c, rad, Color(0.032, 0.062, 0.058, 0.82))
		draw_arc(c, rad, 0.0, TAU, 64, Color(0.847, 0.729, 0.494, 0.66), 1.35, true)
		draw_arc(c, rad - 4.5, 0.0, TAU, 56, Color(0.847, 0.729, 0.494, 0.22), 1.0, true)
		draw_arc(c, rad * 0.52, 0.0, TAU, 40, Color(0.46, 0.68, 0.62, 0.14), 1.0, true)

		var ppos: Vector3 = host.player.global_position
		var world_scale := (rad - 10.0) / 92.0

		var bay_center := c + Vector2(88.0 - ppos.x, -30.0 - ppos.z) * world_scale
		if bay_center.distance_to(c) < rad + 18.0:
			var clamped_bay := c + (bay_center - c).limit_length(rad - 12.0)
			draw_circle(clamped_bay, clampf(16.0 * world_scale, 6.0, 18.0), Color(0.20, 0.56, 0.50, 0.34))

		var creek_pts := PackedVector2Array()
		for i in range(25):
			var wx := -100.0 + float(i) * 7.4
			var wz: float = host._main_creek_z(wx)
			var rp := c + Vector2(wx - ppos.x, wz - ppos.z) * world_scale
			if rp.distance_to(c) <= rad - 5.0:
				creek_pts.append(rp)
			elif creek_pts.size() >= 2:
				draw_polyline(creek_pts, Color(0.26, 0.66, 0.58, 0.52), 2.4, true)
				creek_pts.clear()
			else:
				creek_pts.clear()
		if creek_pts.size() >= 2:
			draw_polyline(creek_pts, Color(0.26, 0.66, 0.58, 0.52), 2.4, true)

		var cam_ang: float = -host.cam_yaw - PI * 0.5
		var cone_l := Vector2(cos(cam_ang - 0.38), sin(cam_ang - 0.38)) * (rad * 0.42)
		var cone_r := Vector2(cos(cam_ang + 0.38), sin(cam_ang + 0.38)) * (rad * 0.42)
		draw_colored_polygon(
			PackedVector2Array([c, c + cone_l, c + cone_r]),
			Color(0.88, 0.78, 0.52, 0.11)
		)

		var pulse := 0.5 + 0.5 * sin(pulse_phase * 3.4)
		for st: Dictionary in host.stations:
			var spos: Vector3 = st["pos"]
			var rel := Vector2(spos.x - ppos.x, spos.z - ppos.z) * world_scale
			var clamped := rel.limit_length(rad - 11.0)
			var mp := c + clamped
			var is_done: bool = bool(st.get("done", false))
			var is_stele: bool = String(st.get("key", "")) == "stele"
			if is_done:
				draw_circle(mp, 5.2, Color(0.14, 0.38, 0.32, 0.92))
				draw_arc(mp, 5.5, 0.0, TAU, 16, Color(0.46, 0.88, 0.74, 0.95), 1.2, true)
				if font_med:
					draw_string(font_med, mp + Vector2(-4.5, 4.2), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.82, 0.98, 0.90, 0.98))
			elif is_stele:
				var d_pts := PackedVector2Array([
					mp + Vector2(0, -4.8), mp + Vector2(4.8, 0),
					mp + Vector2(0, 4.8), mp + Vector2(-4.8, 0),
				])
				draw_colored_polygon(d_pts, Color(0.82, 0.80, 0.72, 0.90))
			else:
				var r_glow := 5.6 + pulse * 2.8
				draw_circle(mp, r_glow, Color(0.92, 0.76, 0.38, 0.18 + 0.16 * pulse))
				var d_pts := PackedVector2Array([
					mp + Vector2(0, -5.2), mp + Vector2(4.6, 0),
					mp + Vector2(0, 5.2), mp + Vector2(-4.6, 0),
				])
				draw_colored_polygon(d_pts, Color(0.96, 0.82, 0.46, 0.98))

		if font_med:
			draw_string(font_med, Vector2(c.x - 5.5, 13.5), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.76, 0.48, 0.92))
		if font_reg:
			draw_string(font_reg, Vector2(c.x - 5.0, size.y - 5.5), "南", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.80, 0.78, 0.62))
			draw_string(font_reg, Vector2(5.5, c.y + 4.0), "西", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.80, 0.78, 0.62))
			draw_string(font_reg, Vector2(size.x - 15.5, c.y + 4.0), "东", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.80, 0.78, 0.62))

		var p_yaw: float = host.cam_yaw if host.first_person else host.player.global_rotation.y
		var fwd_a := -p_yaw - PI * 0.5
		var dir := Vector2(cos(fwd_a), sin(fwd_a))
		var perp := Vector2(-dir.y, dir.x)
		var arrow := PackedVector2Array([
			c + dir * 7.2,
			c - dir * 4.8 + perp * 4.4,
			c - dir * 2.4,
			c - dir * 4.8 - perp * 4.4,
		])
		draw_colored_polygon(arrow, Color(0.98, 0.95, 0.86, 1.0))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.12, 0.18, 0.16, 0.85), 1.1, true)


@onready var player: Fieldworker = %PlayerWalker
@onready var camera: Camera3D = %Camera3D

var stations: Array[Dictionary] = []
var active_station_index := -1
var first_person := false
var scenic_mode := false
var _scenic_time := 0.0
var _entering_scene := false

# Camera orbit state (smooth spring-arm, slight shoulder framing)
var cam_yaw := 0.0
var cam_pitch := 0.19
var cam_distance := 3.92
var _cam_eye := Vector3(0.0, 3.2, 8.5)
var _cam_look := Vector3(0.0, 1.8, 0.0)
var _orbit_dragging := false

# World, MultiMesh Forest, Skiffs, Strollers & Ecosystem state
var _water_mat: ShaderMaterial
var _lantern_mats: Array[StandardMaterial3D] = []
var _lantern_lights: Array[OmniLight3D] = []
var _skiffs: Array[Dictionary] = []
var _strollers: Array[Dictionary] = []
var _egrets: Array[Dictionary] = []
var _stone_lane_samples := PackedVector2Array()
var _bamboo_culm_mm: MultiMeshInstance3D
var _bamboo_crown_mm: MultiMeshInstance3D
var _pine_ridge_mm: MultiMeshInstance3D
var _creek_flora_mm: MultiMeshInstance3D
var _fireflies_ravine: CPUParticles3D
var _fireflies_plaza: CPUParticles3D
var _mist_particles: CPUParticles3D
var _tea_steam_particles: CPUParticles3D
var _eco_banners: Dictionary = {}
var _player_shadow: MeshInstance3D
var _clock := 0.0

# Footstep audio & heel dust-mote state
var _player_anim_ref: AnimationPlayer = null
var _prev_stride_phase := -1.0
var _step_dist_accum := 0.0
var _prev_player_xz := Vector2.ZERO
var _footstep_player: AudioStreamPlayer
var _footstep_rng := RandomNumberGenerator.new()
var _heel_dust_pool: Array[CPUParticles3D] = []
var _heel_dust_cursor := 0

# Audio & Voice state
var _bgm: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _sfx_paper: AudioStreamPlayer
var _voice_player: Node = null
var _voice_lines_meta: Dictionary = {}
var _greet_cooldowns: Dictionary = {}

# Frameless HUD elements
var _main_hud: Control
var _radar: VillageRadarHUD
var _district_title_lbl: Label
var _stats_lbl: Label
var _view_mode_btn: Button
var _prompt_blade: Button
var _subtitle_box: VBoxContainer
var _speaker_lbl: Label
var _voice_badge_lbl: Label
var _subtitle_lbl: Label
var _subtitle_hide_timer := 0.0
var _scenic_layer: Control
var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _scenic_caption_lbl: Label


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		if "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
			if has_node("%ValleyProbe"):
				%ValleyProbe.cull_mask = 0
		else:
			get_viewport().msaa_3d = Viewport.MSAA_4X
	_footstep_rng.seed = 20261129
	_load_voice_manifest_meta()
	_setup_environment()
	_load_and_bind_village_world()
	_setup_multimesh_forest_and_ecology()
	_setup_shop_banner_calligraphy()
	_setup_godrays_and_particles()
	_setup_egrets()
	_setup_eco_banners()
	_setup_player()
	_setup_footsteps_and_dust()
	_setup_stations_and_npcs()
	_setup_strolling_villagers()
	_setup_frameless_hud()
	_setup_audio_and_voice()

	# Read saved progress here; the panorama owns playback of its queued feedback.
	var ret_info: Dictionary = TaskLink.take_return()

	_apply_ecosystem_snapshot(TaskLink.snapshot())
	_restore_or_spawn_player()
	_prev_player_xz = Vector2(player.global_position.x, player.global_position.z)
	_update_camera(1.0, true)
	_update_letterbox_bars()
	get_viewport().size_changed.connect(_update_letterbox_bars)

	SceneCurtain.unveil_over_scene(get_tree(), Color(0.03, 0.055, 0.052, 0.78), 0.36)

	if not ret_info.is_empty():
		_check_station_proximity(true)
	elif not _intro_played_session:
		_intro_played_session = true
		_trigger_voice_with_subtitle("village_arrive_intro")


# ==============================================================================
# 1. EXACT SHARED HEIGHTFIELD, BRIDGES, SURFACES & OBSTACLES
# ==============================================================================

func _smoothstepf(e0: float, e1: float, x: float) -> float:
	if is_equal_approx(e0, e1):
		return 1.0 if x >= e1 else 0.0
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _main_creek_z(x: float) -> float:
	if x < 0.0:
		var t := (x + 110.0) / 110.0
		var base := 26.0 * (1.0 - t) + (-13.5) * t
		var bend := 5.5 * sin((x + 62.0) * 0.055)
		return base + bend * _smoothstepf(-105.0, -8.0, x) * (1.0 - _smoothstepf(-22.0, -2.0, x))
	var t2 := minf(1.0, x / 72.0)
	return -13.5 * (1.0 - t2) + (-27.0) * t2 - 3.2 * sin(x * 0.065)


func _ravine_stream_x(z: float) -> float:
	var t := clampf((z - (-78.0)) / 55.0, 0.0, 1.0)
	return 40.5 * (1.0 - t) + 44.5 * t - 2.2 * sin((z + 70.0) * 0.11)


func _terrain_height(x: float, z: float) -> float:
	var r_valley := Vector2(x * 0.88, (z + 4.0) * 0.96).length()
	var rim := _smoothstepf(56.0, 118.0, r_valley) * 14.5
	var undul := 0.55 * sin(x * 0.045 + 0.4) * cos(z * 0.048 - 0.3) + 0.32 * sin(x * 0.09 - z * 0.07)
	var nw_hill := _smoothstepf(-10.0, -78.0, x) * _smoothstepf(-12.0, -75.0, z) * 5.8
	var ne_hill := _smoothstepf(10.0, 68.0, x) * _smoothstepf(-32.0, -92.0, z) * 7.6
	var s_hill := _smoothstepf(56.0, 98.0, z) * 6.5
	var h := 1.05 + undul + rim + nw_hill + ne_hill + s_hill

	for i in FLAT_PADS.size():
		var pad: Vector4 = FLAT_PADS[i]
		var orad: float = PAD_OUTER[i]
		var d := Vector2(x - pad.x, z - pad.y).length()
		if d < orad:
			var w := 1.0 - _smoothstepf(pad.z, orad, d)
			h = lerpf(h, pad.w, w)

	var bay_dx := (x - 96.0) / 25.0
	var bay_dz := (z + 28.0) / 38.0
	var bay_ellipse := Vector2(bay_dx, bay_dz).length()
	var bay_wobble := 0.05 * sin(z * 0.14) + 0.04 * cos(x * 0.12)
	var bay_mask := 1.0 - _smoothstepf(0.76, 1.05, bay_ellipse + bay_wobble)
	if bay_mask > 0.001:
		var shed_guard := (1.0 - _smoothstepf(69.5, 73.5, x)) if absf(z + 32.0) < 11.5 else 0.0
		var eff_bay := bay_mask * (1.0 - shed_guard * 0.92)
		h = lerpf(h, -1.35, eff_bay)

	if x < 80.0:
		var cz_c := _main_creek_z(x)
		var half_w := 3.6 + 1.8 * _smoothstepf(25.0, 72.0, x)
		var dc := absf(z - cz_c)
		if dc < half_w + 4.8:
			var c_mask := 1.0 - _smoothstepf(half_w * 0.55, half_w + 4.2, dc)
			h = lerpf(h, -0.92, c_mask)

	if z >= -84.0 and z <= -20.0:
		var sx := _ravine_stream_x(z)
		var ds := absf(x - sx)
		var pool_bed := 1.15
		if z < -68.5:
			pool_bed = 5.4 + (-68.5 - z) * 0.25
		elif z > -63.0:
			var ts := (z - (-63.0)) / 40.0
			pool_bed = lerpf(1.45, -0.65, ts)
		var sw := 3.2 if (z >= -68.5 and z <= -62.5) else 2.0
		if ds < sw + 3.5:
			var s_mask := 1.0 - _smoothstepf(sw * 0.5, sw + 3.2, ds)
			h = minf(h, lerpf(h, pool_bed, s_mask))

	return h


func _bridge_or_dock_height(x: float, z: float) -> float:
	# 1. Central Stone Arch Bridge at (0, -13.5), length 13.0, width 4.2
	if absf(x) <= 2.05 and absf(z - (-13.5)) <= 6.6:
		var u := (z - (-13.5)) / 6.5
		return 0.96 + (2.50 - 0.96) * maxf(0.0, 1.0 - u * u)

	# 2. Southwest Market Stone Arch Bridge at (-45.5, 19.5), yaw -0.22, length 11.6, width 3.6
	var rel_m := Vector2(x - (-45.5), z - 19.5).rotated(0.22)
	if absf(rel_m.x) <= 1.75 and absf(rel_m.y) <= 5.9:
		var um := rel_m.y / 5.8
		return 0.96 + (2.30 - 0.96) * maxf(0.0, 1.0 - um * um)

	# 3. Northeast Ravine Single-Span Stone Slab Bridge at (39.0, -59.5), span 5.8 along X, width 2.6
	if absf(x - 39.0) <= 3.1 and absf(z - (-59.5)) <= 1.35:
		return 2.42

	# 4. East Bay Granite Quay & Stepped Wooden Sampling Dock (+60..+76.2, z in [-39..-25])
	if x >= 60.0 and x <= 70.5 and absf(z - (-32.0)) <= 7.0:
		return 0.80
	if x > 70.5 and x <= 76.2 and absf(z - (-32.0)) <= 1.85:
		var t_dock := clampf((x - 70.5) / 5.7, 0.0, 1.0)
		return lerpf(0.76, 0.08, t_dock)

	return -999.0


func _walkable_height_at(xz: Vector2) -> float:
	var bh := _bridge_or_dock_height(xz.x, xz.y)
	var th := _terrain_height(xz.x, xz.y)
	if xz.distance_to(Vector2.ZERO) < 9.6:
		th = maxf(th, 0.90)
	elif xz.distance_to(Vector2(-56.0, 34.5)) < 8.6:
		th = maxf(th, 1.00)
	elif xz.distance_to(Vector2(-42.0, -49.5)) < 7.2:
		th = maxf(th, 3.25)
	elif xz.distance_to(Vector2(8.0, 48.0)) < 10.5:
		th = maxf(th, 1.20)
	return maxf(th, bh)


func _can_step_village(_from_xz: Vector2, to_xz: Vector2) -> bool:
	if absf(to_xz.x) > 98.0 or to_xz.y < -86.0 or to_xz.y > 82.0:
		return false
	var bh := _bridge_or_dock_height(to_xz.x, to_xz.y)
	if bh > -100.0:
		return true
	var th := _terrain_height(to_xz.x, to_xz.y)
	if th < 0.16:
		return false
	if to_xz.y >= -69.0 and to_xz.y <= -22.0 and absf(to_xz.x - _ravine_stream_x(to_xz.y)) < 1.85:
		return false
	for obs: Vector3 in SOLID_OBSTACLES:
		if to_xz.distance_to(Vector2(obs.x, obs.y)) < obs.z:
			return false
	return true


func _surface_kind_at(xz: Vector2) -> String:
	# East Bay stepped wooden sampling dock & Ravine wooden pavilion deck -> hollow wood
	if xz.x > 70.5 and xz.x <= 76.4 and absf(xz.y - (-32.0)) <= 2.0:
		return "wood"
	if xz.distance_to(Vector2(32.5, -63.5)) < 3.4:
		return "wood"
	# Stone bridges & East Bay granite quay -> crisp bluestone
	if _bridge_or_dock_height(xz.x, xz.y) > -100.0:
		return "stone"
	# Paved plazas & courtyards
	if xz.distance_to(Vector2.ZERO) < 10.8 or xz.distance_to(Vector2(-56.0, 34.5)) < 9.8:
		return "stone"
	if xz.distance_to(Vector2(-42.0, -49.5)) < 8.4 or xz.distance_to(Vector2(8.0, 48.0)) < 12.0:
		return "stone"
	# Flagstone village road splines
	for pt: Vector2 in _stone_lane_samples:
		if absf(xz.x - pt.x) < 2.2 and absf(xz.y - pt.y) < 2.2:
			if xz.distance_to(pt) < 2.1:
				return "stone"
	return "earth"


# ==============================================================================
# 2. PROCEDURAL 512x512 RGBA BOTANICAL TEXTURES & GLB WORLD BINDING
# ==============================================================================

func _instantiate_glb_graceful(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
	return _instantiate_glb_direct(res_path)


func _instantiate_glb_direct(res_path: String) -> Node3D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(abs_path, st) == OK:
			var root_n := doc.generate_scene(st)
			if root_n is Node3D:
				return root_n as Node3D
	return null


func _instantiate_village_world_glb() -> Node3D:
	var inst := _instantiate_glb_graceful(VILLAGE_GLB)
	if inst != null and inst.find_child("WillowFoliage", true, false) != null and inst.find_child("VillageRidgeMid", true, false) != null:
		return inst
	if inst != null:
		inst.free()
	return _instantiate_glb_direct(VILLAGE_GLB)


func _stamp_botanical_blade(img: Image, cx: float, cy: float, ang_rad: float, length: float, half_w: float, c_base: Color, c_tip: Color, broad_camphor: bool) -> void:
	var sz := img.get_width()
	var ca := cos(ang_rad)
	var sa := sin(ang_rad)
	var u_steps := maxi(4, int(ceil(length * 1.35)))
	var exp_p := 0.66 if broad_camphor else 0.58
	var midrib_col := Color(0.62, 0.78, 0.34, 1.0)
	for ui in range(u_steps + 1):
		var u := float(ui) / float(u_steps)
		var dist_u := u * length
		var prof := sin(pow(u, exp_p) * PI) * (1.0 - 0.18 * u * u)
		var span_px := prof * half_w
		var v_steps := maxi(1, int(ceil(span_px * 1.4)))
		var tip_fade := clampf(u * 20.0, 0.0, 1.0) * clampf((1.0 - u) * 16.0, 0.0, 1.0)
		var base_col_u := c_base.lerp(c_tip, clampf(u * 0.85, 0.0, 1.0))
		var bx := cx - sa * dist_u
		var by := cy - ca * dist_u
		for vi in range(-v_steps, v_steps + 1):
			var v_off := (float(vi) / float(v_steps)) * span_px
			var px := int(round(bx + ca * v_off))
			var py := int(round(by - sa * v_off))
			if px < 0 or px >= sz or py < 0 or py >= sz:
				continue
			var av_norm := absf(float(vi)) / float(v_steps)
			var edge_a := clampf((1.0 - av_norm) * 5.5, 0.0, 1.0) * tip_fade
			if edge_a <= 0.02:
				continue
			var col := base_col_u.lerp(midrib_col, 0.32) if av_norm < 0.14 else base_col_u
			var prev := img.get_pixel(px, py)
			if edge_a >= prev.a:
				img.set_pixel(px, py, Color(col.r, col.g, col.b, maxf(prev.a, edge_a)))


func _build_botanical_sprig_image(kind: String, sz := 512) -> Image:
	var img := Image.create_empty(sz, sz, true, Image.FORMAT_RGBA8)
	var s := float(sz) / 512.0
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	if kind == "pine":
		# Song-painting Huangshan pine needle star-rosettes (`松针云片`)
		var hubs := [
			Vector2(256, 390), Vector2(148, 316), Vector2(364, 312),
			Vector2(196, 206), Vector2(316, 202), Vector2(256, 134),
		]
		for hpt: Vector2 in hubs:
			for k in 15:
				var a := lerpf(-1.35, 1.35, float(k) / 14.0) + rng.randf_range(-0.06, 0.06)
				_stamp_botanical_blade(img, hpt.x * s, hpt.y * s, a, rng.randf_range(92.0, 128.0) * s, 5.2 * s,
					Color(0.10, 0.25, 0.16), Color(0.24, 0.45, 0.22), false)
	elif kind == "fern_reed":
		# Feathery creekside fern & reed tuft rising from base center (256, 496)
		for k in 13:
			var a := lerpf(-0.92, 0.92, float(k) / 12.0) + rng.randf_range(-0.05, 0.05)
			_stamp_botanical_blade(img, 256.0 * s, 492.0 * s, a, rng.randf_range(220.0, 410.0) * s, rng.randf_range(9.5, 14.5) * s,
				Color(0.14, 0.34, 0.16), Color(0.40, 0.60, 0.25), false)
	elif kind == "willow":
		for w_i in 7:
			var sx := (58.0 + float(w_i) * 66.0) * s
			for st in range(2, 24):
				var wy := (16.0 + float(st) * 20.0) * s
				for side: float in [-1.0, 1.0]:
					var a := PI - side * 0.42 + rng.randf_range(-0.08, 0.08)
					_stamp_botanical_blade(img, sx, wy, a, 58.0 * s, 6.5 * s,
						Color(0.17, 0.38, 0.16), Color(0.46, 0.66, 0.24), false)
	elif kind == "bamboo":
		var fans := [Vector2(138, 312), Vector2(374, 308), Vector2(156, 196), Vector2(356, 192), Vector2(256, 140), Vector2(256, 268)]
		for fpt: Vector2 in fans:
			for k in 6:
				var a := lerpf(-1.05, 1.05, float(k) / 5.0) + rng.randf_range(-0.08, 0.08)
				_stamp_botanical_blade(img, fpt.x * s, fpt.y * s, a, 122.0 * s, 11.5 * s,
					Color(0.16, 0.36, 0.14), Color(0.45, 0.65, 0.23), false)
	else:
		# Dense overlapping camphor sprig leaves
		for row in 18:
			var ly := lerpf(450.0, 118.0, float(row) / 17.0) * s
			var lx := (256.0 + rng.randf_range(-135.0, 135.0)) * s
			var a := rng.randf_range(-1.15, 1.15)
			_stamp_botanical_blade(img, lx, ly, a, 92.0 * s, 23.0 * s,
				Color(0.12, 0.29, 0.14), Color(0.46, 0.66, 0.22), true)
	img.generate_mipmaps()
	return img


func _get_procedural_botanical_tex(kind: String) -> ImageTexture:
	if _sprig_tex_cache.has(kind):
		return _sprig_tex_cache[kind] as ImageTexture
	var tex_sz := 64 if DisplayServer.get_name() == "headless" else 512
	var img := _build_botanical_sprig_image(kind, tex_sz)
	var tex := ImageTexture.create_from_image(img)
	_sprig_tex_cache[kind] = tex
	return tex


func _extract_glb_albedo_or_procedural(world_inst: Node3D, node_name: String, fallback_kind: String) -> Texture2D:
	var mi := world_inst.find_child(node_name, true, false) as MeshInstance3D
	if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var smat := mi.mesh.surface_get_material(0)
		if smat is BaseMaterial3D and (smat as BaseMaterial3D).albedo_texture != null:
			return (smat as BaseMaterial3D).albedo_texture
	return _get_procedural_botanical_tex(fallback_kind)


func _make_pbr(albedo: Texture2D, normal_tex: Texture2D, tint: Color, rough: float, uv_sc := Vector3.ONE, spec := 0.34, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if albedo != null:
		m.albedo_texture = albedo
	if normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = normal_tex
		m.normal_scale = 0.88
	m.roughness = rough
	m.metallic_specular = spec
	m.metallic = metal
	m.uv1_scale = uv_sc
	return m


func _setup_environment() -> void:
	var sun_dir := Vector3(-0.544985, 0.374607, 0.750108).normalized()
	if has_node("%SunLight"):
		%SunLight.light_color = Color(1.0, 0.94, 0.82)
		%SunLight.light_energy = 0.86
		%SunLight.rotation_degrees = Vector3(-22.0, -36.0, 0.0)
		sun_dir = %SunLight.global_transform.basis.z.normalized()

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SHADER_SKY
	sky_mat.set_shader_parameter("panorama", TEX_SKY)
	sky_mat.set_shader_parameter("zenith_color", Color(0.15, 0.44, 0.63))
	sky_mat.set_shader_parameter("horizon_color", Color(0.73, 0.86, 0.83))
	sky_mat.set_shader_parameter("sun_glow_color", Color(1.0, 0.92, 0.74))
	sky_mat.set_shader_parameter("sun_direction", sun_dir)
	sky_mat.set_shader_parameter("sun_glow_strength", 0.50)
	sky_mat.set_shader_parameter("mist", 0.15)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.64, 0.82, 0.83)
	env.ambient_light_sky_contribution = 0.68
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.83
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.85, 0.82)
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.20
	%WorldEnv.environment = env


func _make_foliage_card_mat(sh_card: Shader, tex: Texture2D, base_tint: Color, tip_tint: Color, wind_amp: float, wind_spd: float, hang := 0.0, cant_h := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh_card
	m.set_shader_parameter("leaf_tex", tex)
	m.set_shader_parameter("tint_base", base_tint)
	m.set_shader_parameter("tint_tip", tip_tint)
	m.set_shader_parameter("sss_color", Color(0.64, 0.79, 0.26))
	m.set_shader_parameter("alpha_cut", 0.40)
	m.set_shader_parameter("wind_strength", wind_amp)
	m.set_shader_parameter("wind_speed", wind_spd)
	m.set_shader_parameter("hang_curtain", hang)
	m.set_shader_parameter("cantilever_h", cant_h)
	return m


func _load_and_bind_village_world() -> void:
	var world_inst := _instantiate_village_world_glb()
	if world_inst == null:
		return
	%VillageWorldRoot.add_child(world_inst)

	# Extract 512x512 RGBA sprig textures embedded in GLB (with GDScript procedural fallback)
	var tex_camphor := _extract_glb_albedo_or_procedural(world_inst, "CamphorFoliage", "camphor")
	var tex_bamboo := _extract_glb_albedo_or_procedural(world_inst, "BambooFoliage", "bamboo")
	var tex_willow := _extract_glb_albedo_or_procedural(world_inst, "WillowFoliage", "willow")
	_sprig_tex_cache["camphor_glb"] = tex_camphor
	_sprig_tex_cache["bamboo_glb"] = tex_bamboo
	_sprig_tex_cache["willow_glb"] = tex_willow

	var sh_water := Shader.new()
	sh_water.code = WATER_SHADER_CODE
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = sh_water
	_water_mat.set_shader_parameter("normal_detail", NRM_STONE)

	var sh_card := Shader.new()
	sh_card.code = FOLIAGE_CARD_SHADER_CODE

	var mat_camphor := _make_foliage_card_mat(sh_card, tex_camphor, Color(0.48, 0.66, 0.46), Color(0.76, 0.86, 0.58), 0.058, 1.26)
	var mat_camphor_lit := _make_foliage_card_mat(sh_card, tex_camphor, Color(0.64, 0.80, 0.52), Color(0.94, 0.95, 0.64), 0.078, 1.34)
	var mat_bamboo_leaf := _make_foliage_card_mat(sh_card, tex_bamboo, Color(0.52, 0.72, 0.44), Color(0.86, 0.90, 0.56), 0.115, 1.48)
	var mat_willow := _make_foliage_card_mat(sh_card, tex_willow, Color(0.54, 0.75, 0.46), Color(0.86, 0.92, 0.56), 0.135, 1.38, 1.0)

	var sh_solid_fol := Shader.new()
	sh_solid_fol.code = SOLID_FOLIAGE_SHADER_CODE
	var mat_tea := ShaderMaterial.new()
	mat_tea.shader = sh_solid_fol
	mat_tea.set_shader_parameter("base_color", Color(0.15, 0.33, 0.14))
	mat_tea.set_shader_parameter("tip_color", Color(0.28, 0.46, 0.19))
	mat_tea.set_shader_parameter("wind_strength", 0.022)

	var mat_creek_flora := ShaderMaterial.new()
	mat_creek_flora.shader = sh_solid_fol
	mat_creek_flora.set_shader_parameter("base_color", Color(0.14, 0.36, 0.17))
	mat_creek_flora.set_shader_parameter("tip_color", Color(0.30, 0.52, 0.24))
	mat_creek_flora.set_shader_parameter("wind_strength", 0.015)

	# 3 Concentric Song-Mineral Distant Mountain Horizon Shaders!
	var sh_ridge := Shader.new()
	sh_ridge.code = RIDGE_SHADER_CODE

	var ridge_near := ShaderMaterial.new()
	ridge_near.shader = sh_ridge
	ridge_near.set_shader_parameter("base_pine", Color(0.11, 0.25, 0.20))
	ridge_near.set_shader_parameter("crest_azurite", Color(0.16, 0.33, 0.32))
	ridge_near.set_shader_parameter("mist_height", 0.38)
	ridge_near.set_shader_parameter("max_elev", 40.0)
	ridge_near.set_shader_parameter("haze_floor", 0.10)

	var ridge_mid := ShaderMaterial.new()
	ridge_mid.shader = sh_ridge
	ridge_mid.set_shader_parameter("base_pine", Color(0.17, 0.33, 0.33))
	ridge_mid.set_shader_parameter("crest_azurite", Color(0.23, 0.41, 0.44))
	ridge_mid.set_shader_parameter("mist_height", 0.52)
	ridge_mid.set_shader_parameter("max_elev", 58.0)
	ridge_mid.set_shader_parameter("haze_floor", 0.24)

	var ridge_far := ShaderMaterial.new()
	ridge_far.shader = sh_ridge
	ridge_far.set_shader_parameter("base_pine", Color(0.26, 0.43, 0.47))
	ridge_far.set_shader_parameter("crest_azurite", Color(0.36, 0.54, 0.60))
	ridge_far.set_shader_parameter("mist_height", 0.66)
	ridge_far.set_shader_parameter("max_elev", 82.0)
	ridge_far.set_shader_parameter("haze_floor", 0.40)

	var sh_mist := Shader.new()
	sh_mist.code = MIST_RIBBON_SHADER_CODE
	var mat_mist_ribbon := ShaderMaterial.new()
	mat_mist_ribbon.shader = sh_mist

	var sh_banner := Shader.new()
	sh_banner.code = CLOTH_BANNER_SHADER_CODE
	var mat_banner_indigo := ShaderMaterial.new()
	mat_banner_indigo.shader = sh_banner
	mat_banner_indigo.set_shader_parameter("cloth_color", Color(0.12, 0.24, 0.38))

	var mat_banner_ochre := ShaderMaterial.new()
	mat_banner_ochre.shader = sh_banner
	mat_banner_ochre.set_shader_parameter("cloth_color", Color(0.72, 0.46, 0.18))

	var mat_window_glow := StandardMaterial3D.new()
	mat_window_glow.albedo_color = Color(0.56, 0.38, 0.18)
	mat_window_glow.roughness = 0.52
	mat_window_glow.emission_enabled = true
	mat_window_glow.emission = Color(0.96, 0.62, 0.22)
	mat_window_glow.emission_energy_multiplier = 0.85

	var mat_waterfall := StandardMaterial3D.new()
	mat_waterfall.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_waterfall.albedo_color = Color(0.84, 0.94, 0.92, 0.86)
	mat_waterfall.emission_enabled = true
	mat_waterfall.emission = Color(0.68, 0.86, 0.84)
	mat_waterfall.emission_energy_multiplier = 0.22
	mat_waterfall.roughness = 0.16

	var mat_timber := _make_pbr(TEX_TIMBER, NRM_TIMBER, Color(0.74, 0.58, 0.43), 0.68)
	var mat_timber_dark := _make_pbr(TEX_TIMBER, NRM_TIMBER, Color(0.44, 0.30, 0.20), 0.56)
	var mat_woven := _make_pbr(TEX_TIMBER, NRM_TIMBER, Color(0.84, 0.71, 0.44), 0.74)

	var sh_plaster := Shader.new()
	sh_plaster.code = """
shader_type spatial;
uniform sampler2D tex_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 v_wpos;
void vertex() { v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p1 = texture(tex_alb, UV * 1.35).rgb;
	vec3 p2 = texture(tex_alb, v_wpos.xz * 0.22 + vec2(0.0, v_wpos.y * 0.24)).rgb;
	float pat = clamp(dot(p2, vec3(0.333)), 0.0, 1.0);
	float h_norm = COLOR.r; // 0.0 at terrain ground -> 1.0 at 1.15m height
	float eave_ao = mix(0.74, 1.0, smoothstep(0.0, 0.85, COLOR.g));
	float plinth_mask = 1.0 - smoothstep(0.48, 0.62, h_norm + (pat - 0.5) * 0.08);
	float moss_skirt = (1.0 - smoothstep(0.0, 0.24, h_norm)) * (0.45 + 0.55 * pat);
	vec3 warm_wall = mix(vec3(0.81, 0.79, 0.74), vec3(0.90, 0.88, 0.83), pat) * mix(0.88, 1.04, p1.r) * eave_ao;
	vec3 bluestone_plinth = mix(vec3(0.34, 0.37, 0.36), vec3(0.45, 0.48, 0.46), p1.g);
	vec3 wall_col = mix(warm_wall, bluestone_plinth, plinth_mask * 0.88);
	wall_col = mix(wall_col, vec3(0.24, 0.33, 0.22), moss_skirt * 0.48);
	ALBEDO = wall_col;
	NORMAL_MAP = texture(tex_nrm, UV * 1.6).rgb;
	NORMAL_MAP_DEPTH = mix(0.82, 1.25, plinth_mask);
	ROUGHNESS = mix(0.86, 0.68, plinth_mask);
	SPECULAR = 0.18;
}
"""
	var mat_aged_plaster := ShaderMaterial.new()
	mat_aged_plaster.shader = sh_plaster
	mat_aged_plaster.set_shader_parameter("tex_alb", TEX_PLASTER)
	mat_aged_plaster.set_shader_parameter("tex_nrm", NRM_PLASTER)

	var pbr_by_node := {
		"VillageTerrain": _make_pbr(TEX_FOREST, NRM_FOOTPATH, Color(0.68, 0.77, 0.60), 0.88),
		"VillagePaths": _make_pbr(TEX_PAVING, NRM_STONE, Color(0.80, 0.82, 0.80), 0.54),
		"VillageStone": _make_pbr(TEX_STONE, NRM_STONE, Color(0.78, 0.80, 0.78), 0.64),
		"VillageStoneDark": _make_pbr(TEX_STONE, NRM_STONE, Color(0.45, 0.50, 0.47), 0.50),
		"VillagePlaster": mat_aged_plaster,
		"VillageBrick": _make_pbr(TEX_BRICK, NRM_BRICK, Color(0.60, 0.59, 0.58), 0.78),
		"VillageRedBrick": _make_pbr(TEX_BRICK, NRM_BRICK, Color(0.76, 0.50, 0.42), 0.76),
		"VillageRoof": _make_pbr(TEX_ROOF, NRM_ROOF, Color(0.46, 0.50, 0.54), 0.52),
		"VillageTimber": mat_timber,
		"VillageTimberDark": mat_timber_dark,
		"VillageBark": _make_pbr(TEX_BARK, NRM_TIMBER, Color(0.58, 0.50, 0.42), 0.86),
		"BambooCulms": _make_pbr(TEX_BARK, NRM_TIMBER, Color(0.44, 0.64, 0.34), 0.44),
		"VillageWoven": mat_woven,
		"VillageCeladon": _make_pbr(null, null, Color(0.56, 0.74, 0.66), 0.16, Vector3.ONE, 0.62),
		"VillageBrass": _make_pbr(null, null, Color(0.80, 0.65, 0.32), 0.28, Vector3.ONE, 0.68, 0.80),
		"VillageCinnabar": _make_pbr(null, null, Color(0.72, 0.18, 0.14), 0.46),
	}

	for mi: MeshInstance3D in world_inst.find_children("*", "MeshInstance3D", true, false):
		var nm := mi.name
		if nm == "VillagePaths" and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var arrs := mi.mesh.surface_get_arrays(0)
			if arrs.size() > Mesh.ARRAY_VERTEX:
				var v_arr: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
				var stride := maxi(1, v_arr.size() / 220)
				for idx in range(0, v_arr.size(), stride):
					_stone_lane_samples.append(Vector2(v_arr[idx].x, v_arr[idx].z))
		if nm == "QingshanWater":
			mi.material_override = _water_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm == "RavineWaterfall":
			mi.material_override = mat_waterfall
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm == "CamphorFoliage":
			mi.material_override = mat_camphor
		elif nm == "CamphorFoliageLit":
			mi.material_override = mat_camphor_lit
		elif nm == "BambooFoliage":
			mi.material_override = mat_bamboo_leaf
		elif nm == "WillowFoliage":
			mi.material_override = mat_willow
		elif nm == "TeaTerraces":
			mi.material_override = mat_tea
		elif nm == "CreekFlora":
			mi.material_override = mat_creek_flora
		elif nm.begins_with("WindowGlow"):
			mi.material_override = mat_window_glow
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm == "ShopBannerIndigo":
			mi.material_override = mat_banner_indigo
		elif nm == "ShopBannerOchre":
			mi.material_override = mat_banner_ochre
		elif nm == "VillageRidgeNear":
			mi.material_override = ridge_near
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm == "VillageRidgeMid":
			mi.material_override = ridge_mid
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm == "VillageRidgeFar":
			mi.material_override = ridge_far
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.begins_with("MistRibbon_"):
			mi.material_override = mat_mist_ribbon
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.ends_with("_Hull"):
			mi.material_override = mat_timber_dark
		elif nm.ends_with("_Canopy"):
			mi.material_override = mat_woven
		elif nm.ends_with("_Trim"):
			mi.material_override = mat_timber
		elif nm.begins_with("VillageLantern_"):
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(0.88, 0.60, 0.30)
			lmat.roughness = 0.48
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.60, 0.20)
			lmat.emission_energy_multiplier = 0.18
			mi.material_override = lmat
			_lantern_mats.append(lmat)
		elif pbr_by_node.has(nm):
			mi.material_override = pbr_by_node[nm]

	# Register moored `乌篷船` wooden skiffs for gentle water bobbing!
	_skiffs.clear()
	for idx in 4:
		var sk := world_inst.find_child("Skiff_%02d" % idx, true, false) as Node3D
		if sk != null:
			_skiffs.append({
				"node": sk,
				"base_pos": sk.position,
				"base_rot": sk.rotation,
				"phase": float(idx) * 1.75,
			})

	# Key District Warm Lantern OmniLights (scaled dynamically with `warmth`)
	var key_light_spots := [
		Vector3(4.2, 3.6, 6.5),
		Vector3(62.2, 3.5, -31.8),
		Vector3(-56.0, 3.8, 35.2),
		Vector3(-41.5, 5.8, -46.5),
		Vector3(34.5, 4.9, -60.5),
		Vector3(8.0, 4.2, 50.2),
	]
	for lp: Vector3 in key_light_spots:
		var omni := OmniLight3D.new()
		omni.position = lp
		omni.light_color = Color(1.0, 0.68, 0.32)
		omni.light_energy = 0.15
		omni.omni_range = 11.5
		omni.omni_attenuation = 1.25
		%EcologyRoot.add_child(omni)
		_lantern_lights.append(omni)


# ==============================================================================
# 2B. 720+ MULTIMESH MOSO BAMBOO SEA, PINE RIDGES & CREEK FLORA
# ==============================================================================

func _build_segmented_culm_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights := [0.0, 1.7, 3.4, 5.1, 6.8, 8.5, 10.2]
	var radii := [0.068, 0.060, 0.052, 0.044, 0.036, 0.027, 0.016]
	var sides := 5
	for seg in range(heights.size() - 1):
		var y0: float = heights[seg]
		var y1: float = heights[seg + 1]
		var r0: float = radii[seg]
		var r1: float = radii[seg + 1]
		var lean0 := 0.011 * y0 * y0
		var lean1 := 0.011 * y1 * y1
		for s in sides:
			var a0 := float(s) / float(sides) * TAU
			var a1 := float(s + 1) / float(sides) * TAU
			var n0 := Vector3(cos(a0), 0.0, sin(a0))
			var n1 := Vector3(cos(a1), 0.0, sin(a1))
			var p00 := Vector3(lean0 + n0.x * r0, y0, n0.z * r0)
			var p10 := Vector3(lean0 + n1.x * r0, y0, n1.z * r0)
			var p11 := Vector3(lean1 + n1.x * r1, y1, n1.z * r1)
			var p01 := Vector3(lean1 + n0.x * r1, y1, n0.z * r1)
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			st.set_normal(n0); st.set_uv(Vector2(u0, y0 * 0.25)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, y0 * 0.25)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, y1 * 0.25)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, y0 * 0.25)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, y1 * 0.25)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, y1 * 0.25)); st.add_vertex(p01)
	return st.commit()


func _build_crossed_crown_mesh(y_centers: Array, card_sizes: Array, lean_coeff := 0.011) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t_idx in y_centers.size():
		var yc: float = float(y_centers[t_idx])
		var sz: float = float(card_sizes[t_idx])
		var xc := lean_coeff * yc * yc
		for c_i in 3:
			var ang := float(c_i) * (PI / 3.0) + float(t_idx) * 0.55
			var right := Vector3(cos(ang), 0.0, sin(ang)) * (sz * 0.5)
			var up := Vector3(sin(ang) * 0.22, 0.94, -cos(ang) * 0.22).normalized() * sz
			var nrm := Vector3(0.0, 1.0, 0.0)
			var base_p := Vector3(xc, yc - sz * 0.22, 0.0)
			var p0 := base_p - right
			var p1 := base_p + right
			var p2 := base_p + right + up
			var p3 := base_p - right + up
			# Note: UV (0,1) bottom -> (1,0) top in Godot ImageTexture UV space (y=0 is top of image!)
			st.set_normal(nrm); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
			st.set_normal(nrm); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
			st.set_normal(nrm); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
			st.set_normal(nrm); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
			st.set_normal(nrm); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
			st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)
	return st.commit()


func _is_valid_forest_spot(xz: Vector2, min_clear: float) -> bool:
	var th := _terrain_height(xz.x, xz.y)
	if th < 1.25:
		return false
	if absf(xz.y - _main_creek_z(xz.x)) < 6.8:
		return false
	if xz.y >= -84.0 and xz.y <= -18.0 and absf(xz.x - _ravine_stream_x(xz.y)) < 4.8:
		return false
	for i in FLAT_PADS.size():
		var pad: Vector4 = FLAT_PADS[i]
		if xz.distance_to(Vector2(pad.x, pad.y)) < pad.z + min_clear:
			return false
	for obs: Vector3 in SOLID_OBSTACLES:
		if xz.distance_to(Vector2(obs.x, obs.y)) < obs.z + min_clear:
			return false
	for pt: Vector2 in _stone_lane_samples:
		if absf(xz.x - pt.x) < 3.0 and absf(xz.y - pt.y) < 3.0:
			if xz.distance_to(pt) < 2.8:
				return false
	return true


func _setup_multimesh_forest_and_ecology() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260808

	# 1. 720 Swaying Segmented Moso Bamboo Culms + 720 Synchronized Feathery Sunlit Crowns!
	var bamboo_xforms: Array[Transform3D] = []
	# Dense focus zones: NW Wang Bamboo Slope, NE Dongwu Ravine, West Pagoda Slope, & 360° Foothills
	var zones := [
		Rect2(-90.0, -86.0, 68.0, 58.0),   # Northwest Wang Bamboo Sea
		Rect2(14.0, -88.0, 68.0, 52.0),    # Northeast Dongwu Bamboo Ravine
		Rect2(-94.0, -24.0, 44.0, 96.0),   # West Market & Pagoda Slopes
		Rect2(-56.0, 56.0, 118.0, 38.0),   # South Auditorium Backdrop Hills
		Rect2(46.0, -10.0, 46.0, 72.0),    # Southeast Tea Ridge
		Rect2(-24.0, -86.0, 40.0, 42.0),   # North Valley Saddle
	]
	var attempts := 0
	while bamboo_xforms.size() < 720 and attempts < 3600:
		attempts += 1
		var z_rect: Rect2 = zones[attempts % zones.size()]
		var px := rng.randf_range(z_rect.position.x, z_rect.end.x)
		var pz := rng.randf_range(z_rect.position.y, z_rect.end.y)
		var xz := Vector2(px, pz)
		if not _is_valid_forest_spot(xz, 2.2):
			continue
		var py := _terrain_height(px, pz) - 0.14
		var yaw := rng.randf_range(0.0, TAU)
		var sc_y := rng.randf_range(0.82, 1.32)
		var sc_xz := rng.randf_range(0.86, 1.18)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), yaw, rng.randf_range(-0.04, 0.04))).scaled(Vector3(sc_xz, sc_y, sc_xz))
		bamboo_xforms.append(Transform3D(basis, Vector3(px, py, pz)))

	var sh_culm := Shader.new()
	sh_culm.code = BAMBOO_CULM_SHADER_CODE
	var mat_culm_mm := ShaderMaterial.new()
	mat_culm_mm.shader = sh_culm
	mat_culm_mm.set_shader_parameter("bark_tex", TEX_BARK)

	var mm_culm := MultiMesh.new()
	mm_culm.transform_format = MultiMesh.TRANSFORM_3D
	mm_culm.mesh = _build_segmented_culm_mesh()
	mm_culm.instance_count = bamboo_xforms.size()
	for i in bamboo_xforms.size():
		mm_culm.set_instance_transform(i, bamboo_xforms[i])

	_bamboo_culm_mm = MultiMeshInstance3D.new()
	_bamboo_culm_mm.name = "BambooCulmMultiMesh"
	_bamboo_culm_mm.multimesh = mm_culm
	_bamboo_culm_mm.material_override = mat_culm_mm
	if "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
		_bamboo_culm_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(_bamboo_culm_mm)

	var sh_card := Shader.new()
	sh_card.code = FOLIAGE_CARD_SHADER_CODE
	var tex_bamboo_crown: Texture2D = _sprig_tex_cache.get("bamboo_glb", _get_procedural_botanical_tex("bamboo"))
	var mat_crown_mm := _make_foliage_card_mat(
		sh_card, tex_bamboo_crown,
		Color(0.50, 0.70, 0.42), Color(0.84, 0.89, 0.54),
		0.135, 1.42, 0.0, 10.2
	)

	var mm_crown := MultiMesh.new()
	mm_crown.transform_format = MultiMesh.TRANSFORM_3D
	mm_crown.mesh = _build_crossed_crown_mesh([7.4, 9.0, 10.2], [2.45, 2.35, 2.10], 0.011)
	mm_crown.instance_count = bamboo_xforms.size()
	for i in bamboo_xforms.size():
		mm_crown.set_instance_transform(i, bamboo_xforms[i])

	_bamboo_crown_mm = MultiMeshInstance3D.new()
	_bamboo_crown_mm.name = "BambooCrownMultiMesh"
	_bamboo_crown_mm.multimesh = mm_crown
	_bamboo_crown_mm.material_override = mat_crown_mm
	if "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
		_bamboo_crown_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(_bamboo_crown_mm)

	# 2. 210 Song-Mineral Mountain Pine Ridge MultiMesh (`黄山松/马尾松` crowning upper valley rim!)
	var pine_xforms: Array[Transform3D] = []
	var p_attempts := 0
	while pine_xforms.size() < 210 and p_attempts < 1200:
		p_attempts += 1
		var ang := rng.randf_range(0.0, TAU)
		# Keep open vista over East Longwu Reservoir water mirror
		if cos(ang) > 0.55 and absf(sin(ang) + 0.30) < 0.34:
			continue
		var rad := rng.randf_range(76.0, 116.0)
		var px := cos(ang) * rad * 1.04
		var pz := sin(ang) * rad * 0.94 - 4.0
		var py := _terrain_height(px, pz)
		if py < 4.5:
			continue
		var sc := rng.randf_range(0.95, 1.48)
		var basis_p := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		pine_xforms.append(Transform3D(basis_p, Vector3(px, py - 0.3, pz)))

	var tex_pine := _get_procedural_botanical_tex("pine")
	var mat_pine_mm := _make_foliage_card_mat(
		sh_card, tex_pine,
		Color(0.38, 0.56, 0.44), Color(0.64, 0.78, 0.56),
		0.055, 1.15, 0.0, 7.5
	)
	var mm_pine := MultiMesh.new()
	mm_pine.transform_format = MultiMesh.TRANSFORM_3D
	mm_pine.mesh = _build_crossed_crown_mesh([3.2, 5.0, 6.6], [3.6, 3.2, 2.6], 0.004)
	mm_pine.instance_count = pine_xforms.size()
	for i in pine_xforms.size():
		mm_pine.set_instance_transform(i, pine_xforms[i])

	_pine_ridge_mm = MultiMeshInstance3D.new()
	_pine_ridge_mm.name = "PineRidgeMultiMesh"
	_pine_ridge_mm.multimesh = mm_pine
	_pine_ridge_mm.material_override = mat_pine_mm
	_pine_ridge_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(_pine_ridge_mm)

	# 3. 260 Creekside Ferns & Shoreline Reeds MultiMesh along Qingshan Creek & Longwu Bay!
	var reed_xforms: Array[Transform3D] = []
	var r_attempts := 0
	while reed_xforms.size() < 260 and r_attempts < 1500:
		r_attempts += 1
		var rx: float
		var rz: float
		if r_attempts % 4 == 0:
			var ba := rng.randf_range(-2.45, 2.45)
			rx = 92.0 + cos(ba) * rng.randf_range(17.5, 22.0)
			rz = -28.0 + sin(ba) * rng.randf_range(27.0, 34.0)
			if rx < 74.0 and absf(rz + 32.0) < 8.5:
				continue
		else:
			rx = rng.randf_range(-90.0, 66.0)
			if absf(rx) < 4.5 or absf(rx + 45.5) < 4.5:
				continue
			var side := -1.0 if (r_attempts % 2 == 0) else 1.0
			var hw := 3.6 + 1.8 * _smoothstepf(25.0, 72.0, rx)
			rz = _main_creek_z(rx) + side * (hw + rng.randf_range(0.2, 3.2))
		var ry := _terrain_height(rx, rz)
		if ry < -0.35 or ry > 2.15:
			continue
		var rsc := rng.randf_range(0.72, 1.24)
		var rbasis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(rsc, rsc, rsc))
		reed_xforms.append(Transform3D(rbasis, Vector3(rx, ry - 0.08, rz)))

	var tex_fern := _get_procedural_botanical_tex("fern_reed")
	var mat_reed_mm := _make_foliage_card_mat(
		sh_card, tex_fern,
		Color(0.76, 0.90, 0.68), Color(1.06, 1.05, 0.78),
		0.095, 1.65, 0.0, 1.35
	)
	var mm_reed := MultiMesh.new()
	mm_reed.transform_format = MultiMesh.TRANSFORM_3D
	mm_reed.mesh = _build_crossed_crown_mesh([0.52], [1.22], 0.0)
	mm_reed.instance_count = reed_xforms.size()
	for i in reed_xforms.size():
		mm_reed.set_instance_transform(i, reed_xforms[i])

	_creek_flora_mm = MultiMeshInstance3D.new()
	_creek_flora_mm.name = "CreekReedFernMultiMesh"
	_creek_flora_mm.multimesh = mm_reed
	_creek_flora_mm.material_override = mat_reed_mm
	_creek_flora_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	%EcologyRoot.add_child(_creek_flora_mm)


func _setup_shop_banner_calligraphy() -> void:
	# Crisp vertical Chinese shop & hall banner calligraphy flanking both cloth faces
	var banners := [
		{"gx": 61.6, "gz": -27.4, "yaw": 1.57, "w": 0.72, "text": "龙\n坞\n茶\n寮"},
		{"gx": -51.4, "gz": 33.4, "yaw": 0.08, "w": 0.72, "text": "塔\n边\n春\n市"},
		{"gx": -60.6, "gz": 33.8, "yaw": -0.12, "w": 0.68, "text": "冬\n笋\n竹\n艺"},
		{"gx": 2.6, "gz": 49.6, "yaw": 0.0, "w": 0.76, "text": "善\n水\n礼\n堂"},
	]
	for sp: Dictionary in banners:
		var gx := float(sp["gx"])
		var gz := float(sp["gz"])
		var yaw := float(sp["yaw"])
		var w := float(sp["w"])
		var gy := _terrain_height(gx, gz)
		var cx := gx + sin(yaw) * (0.22 + w * 0.5)
		var cz := gz + cos(yaw) * (0.22 + w * 0.5)
		var cy := gy + 2.56
		var holder := Node3D.new()
		holder.position = Vector3(cx, cy, cz)
		holder.rotation.y = yaw + PI * 0.5
		%EcologyRoot.add_child(holder)
		for side: float in [-1.0, 1.0]:
			var lbl := Label3D.new()
			lbl.text = String(sp["text"])
			lbl.font = FONT_MED
			lbl.font_size = 34
			lbl.line_spacing = 4.0
			lbl.pixel_size = 0.0042
			lbl.modulate = Color(0.97, 0.93, 0.82, 0.96)
			lbl.outline_modulate = Color(0.08, 0.12, 0.14, 0.85)
			lbl.outline_size = 4
			lbl.position = Vector3(0.0, 0.0, side * 0.035)
			if side < 0.0:
				lbl.rotation.y = PI
			holder.add_child(lbl)


func _make_soft_particle_tex() -> ImageTexture:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for py in 32:
		for px in 32:
			var d := Vector2((float(px) - 15.5) / 15.5, (float(py) - 15.5) / 15.5).length()
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _setup_godrays_and_particles() -> void:
	# Volumetric-style Tyndall golden-morning sunbeam shafts across key canopies
	var sh_ray := Shader.new()
	sh_ray.code = GODRAY_SHADER_CODE
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = sh_ray

	var ray_spots := [
		Vector3(-3.5, 6.8, -2.5),
		Vector3(-40.5, 9.2, -49.5),
		Vector3(36.5, 8.4, -62.5),
		Vector3(64.5, 6.5, -31.5),
	]
	for rp: Vector3 in ray_spots:
		for k in 2:
			var qm := QuadMesh.new()
			qm.size = Vector2(5.4, 14.0)
			var beam := MeshInstance3D.new()
			beam.mesh = qm
			beam.material_override = ray_mat
			beam.position = rp + Vector3(float(k) * 2.2 - 1.1, 0.0, float(k) * 1.4)
			beam.rotation_degrees = Vector3(-22.0, 34.0 + float(k) * 56.0, 16.0)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			%EcologyRoot.add_child(beam)

	if DisplayServer.get_name() == "headless":
		return

	var puff_tex := _make_soft_particle_tex()

	# 1. Creek & Bay Morning Mist Particles
	_mist_particles = CPUParticles3D.new()
	_mist_particles.position = Vector3(28.0, 1.35, -18.0)
	_mist_particles.amount = 32
	_mist_particles.lifetime = 9.0
	_mist_particles.preprocess = 3.0
	_mist_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_mist_particles.emission_box_extents = Vector3(60.0, 0.9, 30.0)
	_mist_particles.gravity = Vector3(0.05, 0.01, -0.02)
	var mist_q := QuadMesh.new()
	mist_q.size = Vector2(6.2, 2.8)
	var mist_m := StandardMaterial3D.new()
	mist_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist_m.albedo_texture = puff_tex
	mist_m.albedo_color = Color(0.91, 0.96, 0.93, 0.11)
	mist_q.material = mist_m
	_mist_particles.mesh = mist_q
	_mist_particles.emitting = not EntryPreferences.reduced_motion
	%EcologyRoot.add_child(_mist_particles)

	# 2. Rising White Tea-Kettle Steam in Auntie Aming's East Bay Tea Shed!
	_tea_steam_particles = CPUParticles3D.new()
	_tea_steam_particles.position = Vector3(65.76, 1.82, -33.25)
	_tea_steam_particles.amount = 18
	_tea_steam_particles.lifetime = 2.6
	_tea_steam_particles.preprocess = 1.2
	_tea_steam_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_tea_steam_particles.emission_sphere_radius = 0.045
	_tea_steam_particles.direction = Vector3(0.18, 1.0, -0.06).normalized()
	_tea_steam_particles.spread = 16.0
	_tea_steam_particles.initial_velocity_min = 0.24
	_tea_steam_particles.initial_velocity_max = 0.42
	_tea_steam_particles.gravity = Vector3(0.06, 0.08, -0.02)
	_tea_steam_particles.scale_amount_min = 0.55
	_tea_steam_particles.scale_amount_max = 1.45
	var steam_q := QuadMesh.new()
	steam_q.size = Vector2(0.36, 0.36)
	var steam_m := StandardMaterial3D.new()
	steam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	steam_m.albedo_texture = puff_tex
	steam_m.albedo_color = Color(0.97, 0.98, 0.96, 0.26)
	steam_q.material = steam_m
	_tea_steam_particles.mesh = steam_q
	_tea_steam_particles.emitting = not EntryPreferences.reduced_motion
	%EcologyRoot.add_child(_tea_steam_particles)

	# 3. Firefly Particles (Ravine & Ancient Camphor Glade)
	var ff_q := QuadMesh.new()
	ff_q.size = Vector2(0.24, 0.24)
	var ff_m := StandardMaterial3D.new()
	ff_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ff_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	ff_m.albedo_texture = puff_tex
	ff_m.albedo_color = Color(0.76, 0.98, 0.36, 0.92)
	ff_q.material = ff_m

	_fireflies_ravine = CPUParticles3D.new()
	_fireflies_ravine.position = Vector3(36.5, 3.1, -62.0)
	_fireflies_ravine.amount = 36
	_fireflies_ravine.lifetime = 5.5
	_fireflies_ravine.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies_ravine.emission_box_extents = Vector3(9.5, 1.8, 9.5)
	_fireflies_ravine.gravity = Vector3(0.0, 0.03, 0.0)
	_fireflies_ravine.initial_velocity_min = 0.12
	_fireflies_ravine.initial_velocity_max = 0.35
	_fireflies_ravine.mesh = ff_q
	_fireflies_ravine.emitting = false
	%EcologyRoot.add_child(_fireflies_ravine)

	_fireflies_plaza = CPUParticles3D.new()
	_fireflies_plaza.position = Vector3(-6.5, 2.3, -3.0)
	_fireflies_plaza.amount = 22
	_fireflies_plaza.lifetime = 5.5
	_fireflies_plaza.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies_plaza.emission_box_extents = Vector3(6.5, 1.5, 6.5)
	_fireflies_plaza.gravity = Vector3(0.0, 0.02, 0.0)
	_fireflies_plaza.mesh = ff_q
	_fireflies_plaza.emitting = false
	%EcologyRoot.add_child(_fireflies_plaza)


func _setup_egrets() -> void:
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.97, 0.98, 0.96)
	white_mat.roughness = 0.55

	var orbits := [
		{"center": Vector3(79.0, 3.8, -29.0), "rx": 9.5, "rz": 7.5, "speed": 0.38, "phase": 0.0},
		{"center": Vector3(83.0, 4.6, -34.0), "rx": 11.0, "rz": 8.2, "speed": 0.33, "phase": 2.1},
		{"center": Vector3(18.0, 3.2, -16.0), "rx": 8.0, "rz": 4.2, "speed": 0.42, "phase": 4.0},
		{"center": Vector3(38.5, 4.2, -62.0), "rx": 5.5, "rz": 4.5, "speed": 0.45, "phase": 1.2},
	]
	for spec: Dictionary in orbits:
		var root_b := Node3D.new()
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.09
		cap.height = 0.56
		body.mesh = cap
		body.rotation_degrees.x = 90.0
		body.material_override = white_mat
		root_b.add_child(body)

		var wing_l := MeshInstance3D.new()
		var wbox := BoxMesh.new()
		wbox.size = Vector3(0.58, 0.025, 0.22)
		wing_l.mesh = wbox
		wing_l.position = Vector3(-0.30, 0.02, 0.0)
		wing_l.material_override = white_mat
		root_b.add_child(wing_l)

		var wing_r := MeshInstance3D.new()
		wing_r.mesh = wbox
		wing_r.position = Vector3(0.30, 0.02, 0.0)
		wing_r.material_override = white_mat
		root_b.add_child(wing_r)

		root_b.visible = false
		%EcologyRoot.add_child(root_b)
		var entry_e := spec.duplicate()
		entry_e["node"] = root_b
		entry_e["wl"] = wing_l
		entry_e["wr"] = wing_r
		_egrets.append(entry_e)


func _setup_eco_banners() -> void:
	var banner_specs := {
		"bamboo": {"pos": Vector3(-39.2, 3.25, -45.2), "yaw": 0.35, "title": "水源抚育示范竹林"},
		"school": {"pos": Vector3(34.8, 2.15, -58.8), "yaw": -0.35, "title": "青山自然学校研学径"},
		"workshop": {"pos": Vector3(-52.8, 1.00, 32.8), "yaw": 0.22, "title": "传统竹编手艺合作坊"},
		"teahouse": {"pos": Vector3(62.8, 0.80, -28.6), "yaw": -0.65, "title": "龙坞清泉生态茶寮"},
	}
	var pole_mat := _make_pbr(TEX_TIMBER, NRM_TIMBER, Color(0.42, 0.28, 0.18), 0.62)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.18, 0.44, 0.38)
	cloth_mat.roughness = 0.72
	cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for nid: String in banner_specs:
		var sp: Dictionary = banner_specs[nid]
		var holder := Node3D.new()
		holder.position = sp["pos"]
		holder.rotation.y = float(sp["yaw"])

		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.055
		cyl.height = 3.4
		pole.mesh = cyl
		pole.position.y = 1.7
		pole.material_override = pole_mat
		holder.add_child(pole)

		var flag := MeshInstance3D.new()
		var bmesh_f := BoxMesh.new()
		bmesh_f.size = Vector3(0.68, 1.45, 0.03)
		flag.mesh = bmesh_f
		flag.position = Vector3(0.38, 2.45, 0.0)
		flag.material_override = cloth_mat
		holder.add_child(flag)

		var lbl3d := Label3D.new()
		lbl3d.text = String(sp["title"])
		lbl3d.font = FONT_MED
		lbl3d.font_size = 26
		lbl3d.pixel_size = 0.0042
		lbl3d.modulate = Color(0.95, 0.90, 0.76, 0.96)
		lbl3d.position = Vector3(0.38, 2.45, 0.03)
		holder.add_child(lbl3d)

		holder.visible = false
		%EcologyRoot.add_child(holder)
		_eco_banners[nid] = holder


func _make_contact_shadow(parent_n: Node3D, radius: float) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = CONTACT_SHADOW_SHADER
	var smat := ShaderMaterial.new()
	smat.shader = sh
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.rotation_degrees.x = -90.0
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_n.add_child(mi)
	return mi


# ==============================================================================
# 3. PLAYER, MULTI-SURFACE FOOTSTEPS, DUST MOTES, 6 STATIONS & 3 STROLLERS
# ==============================================================================

func _setup_player() -> void:
	player.reduced_motion = EntryPreferences.reduced_motion
	player.walk_speed = 1.72
	player.jog_speed = 3.20
	player.use_heightfield(_walkable_height_at, _can_step_village)
	_player_shadow = _make_contact_shadow(%EcologyRoot, 0.52)
	_player_anim_ref = player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player.has_signal("footstep"):
		player.connect("footstep", _on_player_footstep_signal)


func _synthesize_footstep_wav(surface: String, variant: int) -> AudioStreamWAV:
	var key := "%s_%d" % [surface, variant]
	if _footstep_wav_cache.has(key):
		return _footstep_wav_cache[key] as AudioStreamWAV
	var mix_rate := 22050
	var dur := 0.095 if surface == "stone" else (0.115 if surface == "wood" else 0.110)
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var lp_state := 0.0
	var f_offset := float(variant) * 14.0

	for i in n_samples:
		var t := float(i) / float(mix_rate)
		var white := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if surface == "stone":
			# Crisp flagstone mineral heel-tap + subtle bluestone body
			lp_state = lerpf(lp_state, white, 0.52)
			var heel := exp(-t * 82.0) * (lp_state * 0.65 + sin(TAU * (410.0 + f_offset) * t) * 0.25)
			var sole := exp(-maxf(t - 0.018, 0.0) * 65.0) * (1.0 if t >= 0.018 else 0.0) * lp_state * 0.38
			s = (heel + sole) * 0.42
		elif surface == "wood":
			# Warm hollow cedar dock plank resonance + soft step
			lp_state = lerpf(lp_state, white, 0.26)
			var body := (sin(TAU * (138.0 + f_offset * 0.6) * t) * 0.58 + sin(TAU * (272.0 + f_offset) * t) * 0.30) * exp(-t * 36.0)
			var tap := lp_state * exp(-t * 68.0) * 0.42
			s = (body + tap) * 0.46
		else:
			# Soft grassy-earth & dry bamboo-leaf rustle
			lp_state = lerpf(lp_state, white, 0.18)
			var thud := sin(TAU * (86.0 + f_offset * 0.4) * t) * exp(-t * 48.0) * 0.34
			var rustle := (white * 0.22 + lp_state * 0.78) * sin(clampf(t / dur, 0.0, 1.0) * PI) * exp(-t * 22.0) * 0.45
			s = (thud + rustle) * 0.42

		var s16 := clampi(int(round(s * 32767.0)), -32767, 32767)
		pcm.encode_s16(i * 2, s16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = pcm
	_footstep_wav_cache[key] = wav
	return wav


func _setup_footsteps_and_dust() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.bus = OrientalSfxSuite.safe_bus("SFX")
	_footstep_player.volume_db = -14.0
	add_child(_footstep_player)
	for surf: String in ["stone", "earth", "wood"]:
		for v in 2:
			_synthesize_footstep_wav(surf, v)

	# Pool of 4 sunlit heel dust-mote puff emitters for jogging (`Shift`)
	var puff_tex := _make_soft_particle_tex()
	var dust_q := QuadMesh.new()
	dust_q.size = Vector2(0.28, 0.28)
	var dust_m := StandardMaterial3D.new()
	dust_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_m.albedo_texture = puff_tex
	dust_m.albedo_color = Color(0.96, 0.90, 0.76, 0.30)
	dust_q.material = dust_m

	for k in 4:
		var dp := CPUParticles3D.new()
		dp.emitting = false
		dp.one_shot = true
		dp.explosiveness = 0.88
		dp.amount = 7
		dp.lifetime = 0.78
		dp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		dp.emission_sphere_radius = 0.12
		dp.direction = Vector3(0.0, 1.0, 0.0)
		dp.spread = 58.0
		dp.initial_velocity_min = 0.22
		dp.initial_velocity_max = 0.52
		dp.gravity = Vector3(0.0, -0.35, 0.0)
		dp.scale_amount_min = 0.55
		dp.scale_amount_max = 1.25
		dp.mesh = dust_q
		%EcologyRoot.add_child(dp)
		_heel_dust_pool.append(dp)


func _on_player_footstep_signal(_foot_idx: Variant = 0, _speed_ratio: Variant = 0.5) -> void:
	_trigger_player_footstep()


func _trigger_player_footstep() -> void:
	if DisplayServer.get_name() == "headless" or scenic_mode or _entering_scene:
		return
	var ppos := player.global_position
	var xz := Vector2(ppos.x, ppos.z)
	var surf := _surface_kind_at(xz)
	var jogging := (player.pose == &"jog")

	if _footstep_player != null:
		var variant := _footstep_rng.randi_range(0, 1)
		_footstep_player.stream = OrientalSfxSuite.footstep_stream(surf, variant)
		_footstep_player.pitch_scale = _footstep_rng.randf_range(0.94, 1.06) * (1.06 if jogging else 1.0)
		_footstep_player.volume_db = -12.5 if jogging else -16.8
		_footstep_player.play()

	if jogging and not EntryPreferences.reduced_motion and not _heel_dust_pool.is_empty():
		var dp := _heel_dust_pool[_heel_dust_cursor]
		_heel_dust_cursor = (_heel_dust_cursor + 1) % _heel_dust_pool.size()
		var back := Vector3(sin(player.global_rotation.y), 0.0, cos(player.global_rotation.y)) * 0.16
		dp.global_position = ppos + back + Vector3(0.0, 0.07, 0.0)
		dp.restart()
		dp.emitting = true


func _update_player_footstep_phase(_delta: float) -> void:
	if DisplayServer.get_name() == "headless" or player.has_signal("footstep"):
		return
	var cur_xz := Vector2(player.global_position.x, player.global_position.z)
	var moved_d := cur_xz.distance_to(_prev_player_xz)
	_prev_player_xz = cur_xz

	if player.pose != &"walk" and player.pose != &"jog":
		_prev_stride_phase = -1.0
		_step_dist_accum = 0.0
		return

	if not EntryPreferences.reduced_motion and _player_anim_ref != null and _player_anim_ref.is_playing() and _player_anim_ref.current_animation_length > 0.05:
		var ph := fposmod(_player_anim_ref.current_animation_position / _player_anim_ref.current_animation_length, 1.0)
		if _prev_stride_phase >= 0.0:
			var crossed_a := (_prev_stride_phase < 0.22 and ph >= 0.22) or (_prev_stride_phase > ph and ph >= 0.22)
			var crossed_b := (_prev_stride_phase < 0.72 and ph >= 0.72) or (_prev_stride_phase > ph and _prev_stride_phase < 0.72)
			if crossed_a or crossed_b:
				_trigger_player_footstep()
		_prev_stride_phase = ph
	else:
		# Reduced-motion fallback: trigger synchronously every half-stride distance
		var half_stride := 1.06 if player.pose == &"jog" else 0.74
		_step_dist_accum += moved_d
		if _step_dist_accum >= half_stride:
			_step_dist_accum = fmod(_step_dist_accum, half_stride)
			_trigger_player_footstep()


func _build_npc_standin(robe_tint: Color) -> Node3D:
	var inst := _instantiate_glb_graceful("res://characters/fieldworker/fieldworker.glb")
	if inst != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = robe_tint
		mat.roughness = 0.78
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			if "shirt" in mi.name.to_lower() or "torso" in mi.name.to_lower() or "coat" in mi.name.to_lower():
				mi.material_override = mat
		return inst
	var root_n := Node3D.new()
	var cap_mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.68
	cap_mi.mesh = cap
	cap_mi.position.y = 0.84
	root_n.add_child(cap_mi)
	return root_n


func _gait_scale_for(anim: AnimationPlayer, ground_speed: float, stride_m: float) -> float:
	if anim == null or stride_m <= 0.05:
		return 1.0
	for existing: StringName in anim.get_animation_list():
		if String(existing).to_lower() == "walk" or String(existing).to_lower().ends_with("/walk"):
			var a := anim.get_animation(existing)
			if a != null and a.length > 0.1:
				return ground_speed * a.length / stride_m
	return ground_speed / stride_m


func _play_npc_clip(anim: AnimationPlayer, clip_hint: String, custom_speed := 1.0) -> void:
	if anim == null:
		return
	var candidates: Array[String] = [clip_hint]
	if clip_hint == "talk":
		candidates.append_array(["stand_talk", "think_nod", "idle"])
	elif clip_hint == "walk":
		candidates.append_array(["walk"])
	else:
		candidates.append_array(["idle_walker", "idle", "idle_guarded"])
	for cname: String in candidates:
		for existing: StringName in anim.get_animation_list():
			if String(existing).to_lower() == cname or String(existing).to_lower().ends_with("/" + cname):
				var a := anim.get_animation(existing)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
				if anim.current_animation != String(existing) or not anim.is_playing():
					anim.play(existing, 0.22)
				anim.speed_scale = 0.0 if EntryPreferences.reduced_motion else custom_speed
				return


func _setup_stations_and_npcs() -> void:
	stations.clear()
	var snap: Dictionary = TaskLink.snapshot()
	var stele_tid := TaskLink.task_at_station("stele")
	stations.append({
		"key": "stele",
		"hotkey": 1,
		"district": "村口古樟  ·  甲午旧志碑亭",
		"npc_name": "甲午旧志石碑",
		"title": "老青山村走访（2014 实录）",
		"task_id": stele_tid,
		"site": "visitor",
		"pos": Vector3(6.8, _walkable_height_at(Vector2(6.8, -2.5)), -2.5),
		"arrive_pos": Vector3(2.8, _walkable_height_at(Vector2(2.8, 1.5)), 1.5),
		"arrive_yaw": -0.72,
		"vo_greet": "village_stele_2014",
		"vo_done": "village_stele_2014",
		"done": false,
		"npc_node": null,
		"npc_anim": null,
		"base_yaw": 0.0,
	})

	# 5 Sculpted NPC Quest Stations (+ Cinema Portrait Key/Catchlight OmniLight3D!)
	var specs := [
		{
			"key": "east_bay",
			"hotkey": 2,
			"district": "龙坞库湾  ·  亲水茶寮",
			"npc_name": "阿茗婶 · 周秀茗",
			"site": "lake",

			"glb": "res://assets/models/characters/npc_aming_tea.glb",
			"tint": Color(0.24, 0.44, 0.40),
			"pos": Vector3(67.6, 0.80, -31.2),
			"arrive_pos": Vector3(70.5, 0.80, -27.0),
			"arrive_yaw": -1.42,
			"base_yaw": 1.52,
			"vo_greet": "village_aming_greet",
			"vo_done": "village_aming_done",
		},
		{
			"key": "market",
			"hotkey": 3,
			"district": "塔边溪畔  ·  菜市廊棚",
			"npc_name": "老陈 · 陈守业",
			"site": "market",

			"glb": "res://assets/models/characters/npc_uncle_chen.glb",
			"tint": Color(0.36, 0.30, 0.24),
			"pos": Vector3(-56.0, 1.00, 33.8),
			"arrive_pos": Vector3(-54.8, 1.00, 29.2),
			"arrive_yaw": 2.92,
			"base_yaw": 0.08,
			"vo_greet": "village_chen_greet",
			"vo_done": "village_chen_done",
		},
		{
			"key": "wang_slope",
			"hotkey": 4,
			"district": "西北竹坡  ·  王家白墙小院",
			"npc_name": "王康云 · 老村长",
			"site": "",

			"glb": "res://assets/models/characters/npc_wang_kangyun.glb",
			"tint": Color(0.25, 0.32, 0.42),
			"pos": Vector3(-42.0, 3.25, -47.8),
			"arrive_pos": Vector3(-39.2, 3.25, -43.2),
			"arrive_yaw": 0.52,
			"base_yaw": -2.58,
			"vo_greet": "village_wang_greet",
			"vo_done": "village_wang_done",
		},
		{
			"key": "ravine",
			"hotkey": 5,
			"district": "东坞竹岭  ·  生态步道口",
			"npc_name": "林知夏 · 自然向导",
			"site": "nature",

			"glb": "res://assets/models/characters/npc_lin_zhixia.glb",
			"tint": Color(0.30, 0.48, 0.34),
			"pos": Vector3(37.6, 2.15, -61.2),
			"arrive_pos": Vector3(34.8, 2.15, -56.2),
			"arrive_yaw": -0.48,
			"base_yaw": 2.62,
			"vo_greet": "village_lin_greet",
			"vo_done": "village_lin_done",
		},
		{
			"key": "auditorium",
			"hotkey": 6,
			"district": "村南中轴  ·  新文化礼堂广场",
			"npc_name": "沈伯 · 沈敬山",
			"site": "hall",

			"glb": "res://assets/models/characters/npc_shen_elder.glb",
			"tint": Color(0.28, 0.28, 0.34),
			"pos": Vector3(8.0, 1.20, 48.5),
			"arrive_pos": Vector3(7.4, 1.20, 43.2),
			"arrive_yaw": 3.12,
			"base_yaw": 0.0,
			"vo_greet": "village_shen_greet",
			"vo_done": "village_shen_done",
		},
	]

	for sp: Dictionary in specs:
		var s_key := String(sp["site"])
		var tid := TaskLink.task_at_station(String(sp.key))
		var pin := TaskLink.map_pin(tid, snap)
		var title := String(pin.get("title", sp["district"]))
		var subtitle := String(pin.get("subtitle", ""))
		var is_done := bool(pin.get("done", false))

		var npc_holder := Node3D.new()
		var ground_y := _walkable_height_at(Vector2(sp["pos"].x, sp["pos"].z))
		var exact_pos := Vector3(sp["pos"].x, ground_y, sp["pos"].z)
		npc_holder.position = exact_pos
		npc_holder.rotation.y = float(sp["base_yaw"])
		%StationsRoot.add_child(npc_holder)

		var model := _instantiate_glb_graceful(String(sp["glb"]))
		if model == null:
			model = _build_npc_standin(sp["tint"])
		model.rotation.y = PI
		npc_holder.add_child(model)
		CharacterLiveliness.attach(model, 200 + int(sp["hotkey"]))
		_make_contact_shadow(npc_holder, 0.46)

		# Cinema Portrait Key/Rim Fill OmniLight3D slightly in front-above NPC face!
		var key_light := OmniLight3D.new()
		key_light.name = "PortraitKeyLight"
		key_light.position = Vector3(0.32, 1.86, -1.12)
		key_light.shadow_enabled = false
		key_light.omni_range = 4.5
		key_light.light_color = Color(1.0, 0.94, 0.84)
		key_light.light_energy = 0.38
		key_light.omni_attenuation = 1.15
		npc_holder.add_child(key_light)

		var marker := Label3D.new()
		marker.name = "QuestMarker"
		marker.text = "✓" if is_done else "◆"
		marker.font = FONT_MED
		marker.font_size = 38
		marker.pixel_size = 0.0055
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.no_depth_test = false
		marker.modulate = Color(0.46, 0.90, 0.74, 0.92) if is_done else Color(0.96, 0.82, 0.46, 0.96)
		marker.position = Vector3(0.0, 2.15, 0.0)
		npc_holder.add_child(marker)

		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_play_npc_clip(anim, "idle")

		# Persona-authentic micro-patrol speed & stride around each NPC's scenic station
		var p_speed := 1.16
		var p_stride := 1.34
		var p_offsets: Array[Vector2] = [Vector2.ZERO, Vector2(-1.8, -2.0)]
		match String(sp["key"]):
			"east_bay":
				p_speed = 1.14; p_stride = 1.34
				p_offsets = [Vector2(0.0, 0.0), Vector2(-1.6, -2.4), Vector2(1.4, -1.8)]
			"market":
				p_speed = 0.94; p_stride = 1.24
				p_offsets = [Vector2(0.0, 0.0), Vector2(2.6, 0.4), Vector2(-1.8, -0.5)]
			"wang_slope":
				p_speed = 1.36; p_stride = 1.64
				p_offsets = [Vector2(0.0, 0.0), Vector2(2.4, -1.3), Vector2(-1.5, 1.1)]
			"ravine":
				p_speed = 1.44; p_stride = 1.52
				p_offsets = [Vector2(0.0, 0.0), Vector2(-2.1, 1.5), Vector2(1.3, 2.0)]
			"auditorium":
				p_speed = 0.82; p_stride = 1.12
				p_offsets = [Vector2(0.0, 0.0), Vector2(2.5, -0.3), Vector2(-2.2, -0.2)]

		stations.append({
			"key": sp["key"],
			"hotkey": sp["hotkey"],
			"district": sp["district"],
			"npc_name": sp["npc_name"],
			"title": title,
			"subtitle": subtitle,
			"task_id": tid,
			"site": s_key,
			"pos": exact_pos,
			"arrive_pos": Vector3(sp["arrive_pos"].x, _walkable_height_at(Vector2(sp["arrive_pos"].x, sp["arrive_pos"].z)), sp["arrive_pos"].z),
			"arrive_yaw": float(sp["arrive_yaw"]),
			"base_yaw": float(sp["base_yaw"]),
			"vo_greet": sp["vo_greet"],
			"vo_done": sp["vo_done"],
			"done": is_done,
			"npc_node": npc_holder,
			"npc_anim": anim,
			"marker_3d": marker,
			"patrol_speed": p_speed,
			"patrol_stride": p_stride,
			"patrol_offsets": p_offsets,
			"patrol_idx": 1,
			"patrol_pause": float(int(sp["hotkey"]) % 3) * 0.9 + 0.6,
		})


func _setup_strolling_villagers() -> void:
	_strollers.clear()
	var loops := [
		{
			"glb": STROLLER_GLB_REP,
			"tint": Color(0.28, 0.38, 0.46),
			"speed": 1.30,
			"stride": 1.44,
			"phase": 0.17,
			"idle_clip": "idle_walker",
			"start_wp": 0,
			"waypoints": [
				{"xz": Vector2(-2.2, 4.2), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(-0.6, -5.8), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(0.0, -13.5), "pause": 3.2, "clip": "lean_watch", "look": Vector2(28.0, -16.0)},
				{"xz": Vector2(0.4, -22.2), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(6.8, -22.8), "pause": 3.0, "clip": "idle_walker", "look": Vector2(18.0, -16.5)},
				{"xz": Vector2(0.5, -21.8), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(0.5, -13.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(-3.6, -0.8), "pause": 3.1, "clip": "idle_walker", "look": Vector2(-7.5, -3.5)},
			],
		},
		{
			"glb": STROLLER_GLB_WITNESS,
			"tint": Color(0.36, 0.42, 0.34),
			"speed": 1.15,
			"stride": 1.36,
			"phase": 0.61,
			"idle_clip": "idle_walker",
			"start_wp": 1,
			"waypoints": [
				{"xz": Vector2(-50.2, 31.8), "pause": 3.2, "clip": "idle_walker", "look": Vector2(-54.5, 36.2)},
				{"xz": Vector2(-47.8, 25.8), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(-45.5, 19.5), "pause": 3.5, "clip": "lean_watch", "look": Vector2(-32.0, 15.0)},
				{"xz": Vector2(-43.6, 12.8), "pause": 3.0, "clip": "idle_walker", "look": Vector2(-36.0, 14.5)},
				{"xz": Vector2(-45.5, 19.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(-49.0, 26.8), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(-59.5, 30.8), "pause": 3.2, "clip": "lean_watch", "look": Vector2(-69.5, 44.5)},
			],
		},
		{
			"glb": STROLLER_GLB_SURVEYOR,
			"tint": Color(0.26, 0.39, 0.37),
			"speed": 1.52,
			"stride": 1.78,
			"phase": 0.39,
			"idle_clip": "idle",
			"start_wp": 0,
			"waypoints": [
				{"xz": Vector2(13.5, 45.8), "pause": 2.8, "clip": "idle", "look": Vector2(8.0, 56.0)},
				{"xz": Vector2(9.2, 37.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(6.5, 27.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(13.8, 28.8), "pause": 3.2, "clip": "idle", "look": Vector2(36.0, 22.0)},
				{"xz": Vector2(16.2, 38.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
			],
		},
		{
			"glb": STROLLER_GLB_TEA,
			"tint": Color(0.34, 0.46, 0.42),
			"speed": 1.12,
			"stride": 1.34,
			"phase": 0.83,
			"idle_clip": "idle",
			"start_wp": 0,
			"waypoints": [
				{"xz": Vector2(38.0, -25.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(49.5, -28.0), "pause": 3.0, "clip": "idle", "look": Vector2(72.0, -28.0)},
				{"xz": Vector2(58.5, -30.5), "pause": 2.8, "clip": "idle", "look": Vector2(67.6, -31.2)},
				{"xz": Vector2(48.0, -27.5), "pause": 0.0, "clip": "", "look": Vector2.ZERO},
				{"xz": Vector2(34.5, -24.0), "pause": 3.0, "clip": "idle", "look": Vector2(22.0, -18.0)},
			],
		},
	]

	for idx in loops.size():
		var spec: Dictionary = loops[idx]
		var wps: Array = spec["waypoints"]
		var wp_idx := int(spec["start_wp"]) % wps.size()
		var start_xz: Vector2 = wps[wp_idx]["xz"]
		var next_idx := (wp_idx + 1) % wps.size()
		var next_xz: Vector2 = wps[next_idx]["xz"]

		var holder := Node3D.new()
		holder.name = "StrollingVillager_%d" % idx
		holder.position = Vector3(start_xz.x, _walkable_height_at(start_xz), start_xz.y)
		var init_dir := next_xz - start_xz
		holder.rotation.y = atan2(-init_dir.x, -init_dir.y)
		%EcologyRoot.add_child(holder)

		var model := _instantiate_glb_graceful(String(spec["glb"]))
		if model == null:
			model = _build_npc_standin(spec["tint"])
		model.rotation.y = PI
		holder.add_child(model)
		CharacterLiveliness.attach(model, 310 + idx)
		_make_contact_shadow(holder, 0.44)

		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var spd := float(spec["speed"])
		var strd := float(spec["stride"])
		var w_scale := _gait_scale_for(anim, spd, strd)
		_play_npc_clip(anim, "walk", w_scale)
		if anim != null and anim.current_animation_length > 0.1:
			anim.seek(float(spec["phase"]) * anim.current_animation_length, true)

		_strollers.append({
			"node": holder,
			"anim": anim,
			"speed": spd,
			"stride": strd,
			"walk_scale": w_scale,
			"idle_clip": String(spec["idle_clip"]),
			"waypoints": wps,
			"target_idx": next_idx,
			"pause_left": 0.0,
			"pause_clip": String(spec["idle_clip"]),
			"look_xz": Vector2.ZERO,
		})


func _update_strolling_villagers(delta: float) -> void:
	var p_xz := Vector2(player.global_position.x, player.global_position.z)
	for st: Dictionary in _strollers:
		var holder := st["node"] as Node3D
		var anim := st["anim"] as AnimationPlayer
		if holder == null:
			continue
		var cur_xz := Vector2(holder.position.x, holder.position.z)
		var idle_c := String(st.get("idle_clip", "idle"))

		# Polite yield if player stands right in front of villager (< 1.15m)
		if cur_xz.distance_to(p_xz) < 1.15:
			var face_p := atan2(cur_xz.x - p_xz.x, cur_xz.y - p_xz.y)
			holder.rotation.y = lerp_angle(holder.rotation.y, face_p, 1.0 - exp(-6.0 * delta))
			_play_npc_clip(anim, idle_c, 1.0)
			continue

		var pause_left := float(st["pause_left"])
		if pause_left > 0.0:
			pause_left -= delta
			st["pause_left"] = pause_left
			var look_xz: Vector2 = st["look_xz"]
			if cur_xz.distance_to(look_xz) > 0.2:
				var look_yaw := atan2(-(look_xz.x - cur_xz.x), -(look_xz.y - cur_xz.y))
				holder.rotation.y = lerp_angle(holder.rotation.y, look_yaw, 1.0 - exp(-5.0 * delta))
			_play_npc_clip(anim, String(st["pause_clip"]), 1.0)
			if pause_left <= 0.0:
				var wps_next: Array = st["waypoints"]
				st["target_idx"] = (int(st["target_idx"]) + 1) % wps_next.size()
			continue

		var wps: Array = st["waypoints"]
		var tidx := int(st["target_idx"])
		var wp: Dictionary = wps[tidx]
		var target_xz: Vector2 = wp["xz"]
		var diff := target_xz - cur_xz
		var dist := diff.length()
		var spd := float(st.get("speed", STROLLER_WALK_SPEED))
		var step_len := spd * delta

		if dist <= maxf(step_len, 0.08):
			cur_xz = target_xz
			holder.position = Vector3(cur_xz.x, _walkable_height_at(cur_xz), cur_xz.y)
			var p_dur := float(wp.get("pause", 0.0))
			if p_dur > 0.1 and not EntryPreferences.reduced_motion:
				st["pause_left"] = p_dur
				st["pause_clip"] = String(wp.get("clip", idle_c))
				st["look_xz"] = wp.get("look", cur_xz)
				_play_npc_clip(anim, String(st["pause_clip"]), 1.0)
			else:
				st["target_idx"] = (tidx + 1) % wps.size()
		else:
			var move_dir := diff / dist
			var next_xz := cur_xz + move_dir * step_len
			var next_y := lerpf(holder.position.y, _walkable_height_at(next_xz), 1.0 - exp(-18.0 * delta))
			holder.position = Vector3(next_xz.x, next_y, next_xz.y)
			var move_yaw := atan2(-move_dir.x, -move_dir.y)
			holder.rotation.y = lerp_angle(holder.rotation.y, move_yaw, 1.0 - exp(-8.5 * delta))
			_play_npc_clip(anim, "walk", float(st.get("walk_scale", 1.0)))


# ==============================================================================
# 4. DYNAMIC LIVING ECOSYSTEM SYNC
# ==============================================================================

func _apply_ecosystem_snapshot(snap: Dictionary) -> void:
	var clarity := int(snap.get("clarity", 20))
	var warmth := int(snap.get("warmth", -1))
	var nodes_dict: Dictionary = snap.get("nodes", {})
	var tasks_dict: Dictionary = snap.get("tasks", {})

	var ct := clampf((float(clarity) - 20.0) / 80.0, 0.0, 1.0)
	if _water_mat != null:
		var murky_shallow := Color(0.35, 0.37, 0.19)
		var clear_shallow := Color(0.10, 0.46, 0.40)
		var murky_deep := Color(0.19, 0.22, 0.11)
		var clear_deep := Color(0.03, 0.20, 0.23)
		var murky_sky := Color(0.56, 0.61, 0.52)
		var clear_sky := Color(0.72, 0.88, 0.86)
		_water_mat.set_shader_parameter("shallow_col", murky_shallow.lerp(clear_shallow, ct))
		_water_mat.set_shader_parameter("deep_col", murky_deep.lerp(clear_deep, ct))
		_water_mat.set_shader_parameter("sky_col", murky_sky.lerp(clear_sky, ct))
		_water_mat.set_shader_parameter("clarity_factor", ct)

	var wt := 0.28 if warmth < 0 else clampf(float(warmth) / 85.0, 0.28, 1.0)
	for lmat: StandardMaterial3D in _lantern_mats:
		lmat.albedo_color = Color(0.76, 0.60, 0.38).lerp(Color(0.98, 0.70, 0.32), wt)
		lmat.emission_energy_multiplier = lerpf(0.24, 1.55, wt)
	for omni: OmniLight3D in _lantern_lights:
		omni.light_energy = lerpf(0.10, 0.78, wt)

	var sanctuary_done := bool(tasks_dict.get(TaskLink.task_at_station("ravine"), {}).get("done", false))
	var show_wildlife := sanctuary_done or clarity >= 50
	for eg: Dictionary in _egrets:
		(eg["node"] as Node3D).visible = show_wildlife
	if _fireflies_ravine != null:
		_fireflies_ravine.emitting = show_wildlife and not EntryPreferences.reduced_motion
	if _fireflies_plaza != null:
		_fireflies_plaza.emitting = (sanctuary_done or clarity >= 75) and not EntryPreferences.reduced_motion

	for nid: String in _eco_banners:
		var lvl := int(nodes_dict.get(nid, 0))
		(_eco_banners[nid] as Node3D).visible = lvl > 0

	var pins := TaskLink.map_pins(snap)
	var done_by_id := {}
	for p: Dictionary in pins:
		done_by_id[String(p.get("id", ""))] = bool(p.get("done", false))
	for st: Dictionary in stations:
		var tid := String(st.get("task_id", ""))
		if done_by_id.has(tid):
			st["done"] = done_by_id[tid]
			if st.has("marker_3d") and st["marker_3d"] != null:
				var m3d := st["marker_3d"] as Label3D
				m3d.text = "✓" if bool(st["done"]) else "◆"
				m3d.modulate = Color(0.46, 0.90, 0.74, 0.92) if bool(st["done"]) else Color(0.96, 0.82, 0.46, 0.96)

	if _stats_lbl != null:
		var w_text := "待访" if warmth < 0 else str(warmth)
		var water_class := "Ⅳ类微浊" if clarity < 35 else ("Ⅲ类渐清" if clarity < 55 else ("Ⅱ类澄碧" if clarity < 80 else "Ⅰ类镜明"))
		_stats_lbl.text = "水质 %d (%s)   ·   烟火 %s   ·   青瓷筹 %d" % [clarity, water_class, w_text, int(snap.get("tokens", 0))]


# ==============================================================================
# 5. FRAMELESS ORIENTAL CINEMA HUD, RADAR, SUBTITLES & [E] BLADE
# ==============================================================================

func _make_feather_shader(top_down: bool, max_alpha: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform bool top_down = true;
uniform float max_alpha = 0.58;
void fragment() {
	float t = top_down ? clamp(1.0 - UV.y, 0.0, 1.0) : clamp(UV.y, 0.0, 1.0);
	float c = t * t * (3.0 - 2.0 * t);
	COLOR = vec4(0.024, 0.040, 0.039, pow(c, 1.25) * max_alpha);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("top_down", top_down)
	sm.set_shader_parameter("max_alpha", max_alpha)
	return sm


func _make_frameless_button(caption: String, font_sz := 14, accent := Color(0.91, 0.88, 0.80, 0.94)) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", FONT_MED)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", accent)
	btn.add_theme_color_override("font_hover_color", Color(0.99, 0.95, 0.84, 1.0))
	btn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	btn.add_theme_constant_override("shadow_offset_y", 2)
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	for st_k: String in ["hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.12, 0.11, 0.55)
		sb.border_width_bottom = 1
		sb.border_color = Color(0.85, 0.73, 0.49, 0.78)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		btn.add_theme_stylebox_override(st_k, sb)
	return btn


func _setup_frameless_hud() -> void:
	_main_hud = Control.new()
	_main_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%HUD.add_child(_main_hud)

	var top_veil := ColorRect.new()
	top_veil.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_veil.offset_bottom = 86.0
	top_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_veil.material = _make_feather_shader(true, 0.56)
	_main_hud.add_child(top_veil)

	var bot_veil := ColorRect.new()
	bot_veil.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_veil.offset_top = -168.0
	bot_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_veil.material = _make_feather_shader(false, 0.68)
	_main_hud.add_child(bot_veil)

	var tl_box := VBoxContainer.new()
	tl_box.position = Vector2(34.0, 20.0)
	tl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_box.add_theme_constant_override("separation", 4)
	_main_hud.add_child(tl_box)

	_district_title_lbl = Label.new()
	_district_title_lbl.text = "青山村  ·  村口古樟与甲午旧志碑亭"
	_district_title_lbl.add_theme_font_override("font", FONT_MED)
	_district_title_lbl.add_theme_font_size_override("font_size", 20)
	_district_title_lbl.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84, 0.98))
	_district_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_district_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	tl_box.add_child(_district_title_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_override("font", FONT_REG)
	_stats_lbl.add_theme_font_size_override("font_size", 13)
	_stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.82, 0.88))
	_stats_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	_stats_lbl.add_theme_constant_override("shadow_offset_y", 1)
	tl_box.add_child(_stats_lbl)

	var controls_hint := Label.new()
	controls_hint.text = "WASD 漫步 · Shift 疾行 · 鼠标拖拽/QE 环顾 · [1-6] 路标速达 · [C] 视角 · [V] 观景 · [M] 全村舆图"
	controls_hint.add_theme_font_override("font", FONT_REG)
	controls_hint.add_theme_font_size_override("font_size", 12)
	controls_hint.add_theme_color_override("font_color", Color(0.80, 0.78, 0.72, 0.68))
	controls_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.80))
	controls_hint.add_theme_constant_override("shadow_offset_y", 1)
	tl_box.add_child(controls_hint)

	_radar = VillageRadarHUD.new()
	_radar.host = self
	_radar.font_reg = FONT_REG
	_radar.font_med = FONT_MED
	_radar.anchor_left = 1.0
	_radar.anchor_right = 1.0
	_radar.offset_left = -176.0
	_radar.offset_top = 18.0
	_radar.offset_right = -28.0
	_radar.offset_bottom = 166.0
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_hud.add_child(_radar)

	var tr_actions := HBoxContainer.new()
	tr_actions.anchor_left = 1.0
	tr_actions.anchor_right = 1.0
	tr_actions.offset_left = -458.0
	tr_actions.offset_top = 22.0
	tr_actions.offset_right = -190.0
	tr_actions.offset_bottom = 54.0
	tr_actions.alignment = BoxContainer.ALIGNMENT_END
	tr_actions.add_theme_constant_override("separation", 12)
	_main_hud.add_child(tr_actions)

	_view_mode_btn = _make_frameless_button("第三人称 [C]", 13, Color(0.84, 0.88, 0.85, 0.90))
	_view_mode_btn.pressed.connect(_toggle_camera_perspective)
	tr_actions.add_child(_view_mode_btn)

	var scenic_btn := _make_frameless_button("观景 [V]", 13, Color(0.84, 0.88, 0.85, 0.90))
	scenic_btn.pressed.connect(func() -> void: _set_scenic_mode(true))
	tr_actions.add_child(scenic_btn)

	var map_btn := _make_frameless_button("全村舆图 [M]", 14, Color(0.90, 0.78, 0.52, 0.96))
	map_btn.pressed.connect(_open_panoramic_map)
	tr_actions.add_child(map_btn)

	var signpost_veil := ColorRect.new()
	signpost_veil.anchor_left = 1.0
	signpost_veil.anchor_right = 1.0
	signpost_veil.offset_left = -196.0
	signpost_veil.offset_top = 168.0
	signpost_veil.offset_right = 0.0
	signpost_veil.offset_bottom = 368.0
	signpost_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sv_sh := Shader.new()
	sv_sh.code = "shader_type canvas_item; void fragment() { float x = smoothstep(0.0, 0.72, UV.x); float y = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265); COLOR = vec4(0.020, 0.036, 0.035, x * pow(y, 0.55) * 0.54); }"
	var sv_mat := ShaderMaterial.new()
	sv_mat.shader = sv_sh
	signpost_veil.material = sv_mat
	_main_hud.add_child(signpost_veil)

	var signpost_row := VBoxContainer.new()
	signpost_row.anchor_left = 1.0
	signpost_row.anchor_right = 1.0
	signpost_row.offset_left = -182.0
	signpost_row.offset_top = 174.0
	signpost_row.offset_right = -26.0
	signpost_row.offset_bottom = 358.0
	signpost_row.add_theme_constant_override("separation", 2)
	_main_hud.add_child(signpost_row)

	var short_labels := ["[1] 古樟碑亭", "[2] 龙坞茶寮", "[3] 塔边菜市", "[4] 王家竹院", "[5] 东坞步道", "[6] 文化礼堂"]
	for idx in stations.size():
		var sb := _make_frameless_button(short_labels[idx], 12, Color(0.92, 0.90, 0.83, 0.92))
		sb.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.04, 0.78))
		sb.add_theme_constant_override("outline_size", 3)
		sb.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sb.pressed.connect(teleport_to_station.bind(idx))
		signpost_row.add_child(sb)

	_prompt_blade = Button.new()
	_prompt_blade.visible = false
	_prompt_blade.anchor_left = 1.0
	_prompt_blade.anchor_right = 1.0
	_prompt_blade.anchor_top = 0.66
	_prompt_blade.anchor_bottom = 0.66
	_prompt_blade.offset_left = -460.0
	_prompt_blade.offset_top = -24.0
	_prompt_blade.offset_right = -36.0
	_prompt_blade.offset_bottom = 26.0
	_prompt_blade.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt_blade.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_blade.add_theme_font_override("font", FONT_MED)
	_prompt_blade.add_theme_font_size_override("font_size", 17)
	_prompt_blade.add_theme_color_override("font_color", Color(0.97, 0.91, 0.74, 0.99))
	_prompt_blade.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86, 1.0))
	_prompt_blade.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	_prompt_blade.add_theme_constant_override("shadow_offset_y", 2)
	var blade_sb := StyleBoxFlat.new()
	blade_sb.bg_color = Color(0.035, 0.068, 0.064, 0.78)
	blade_sb.border_width_right = 3
	blade_sb.border_width_bottom = 1
	blade_sb.border_color = Color(0.86, 0.74, 0.48, 0.90)
	blade_sb.corner_radius_top_left = 3
	blade_sb.corner_radius_bottom_left = 3
	blade_sb.content_margin_left = 18
	blade_sb.content_margin_right = 18
	blade_sb.content_margin_top = 10
	blade_sb.content_margin_bottom = 10
	_prompt_blade.add_theme_stylebox_override("normal", blade_sb)
	var blade_hover := blade_sb.duplicate() as StyleBoxFlat
	blade_hover.bg_color = Color(0.06, 0.13, 0.12, 0.90)
	_prompt_blade.add_theme_stylebox_override("hover", blade_hover)
	_prompt_blade.add_theme_stylebox_override("pressed", blade_hover)
	_prompt_blade.add_theme_stylebox_override("focus", blade_hover)
	_prompt_blade.pressed.connect(_trigger_active_station_quest)
	_main_hud.add_child(_prompt_blade)

	_subtitle_box = VBoxContainer.new()
	_subtitle_box.visible = false
	_subtitle_box.anchor_left = 0.5
	_subtitle_box.anchor_right = 0.5
	_subtitle_box.anchor_top = 1.0
	_subtitle_box.anchor_bottom = 1.0
	_subtitle_box.offset_left = -410.0
	_subtitle_box.offset_top = -126.0
	_subtitle_box.offset_right = 410.0
	_subtitle_box.offset_bottom = -28.0
	_subtitle_box.alignment = BoxContainer.ALIGNMENT_END
	_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_box.add_theme_constant_override("separation", 6)
	_main_hud.add_child(_subtitle_box)

	var spk_row := HBoxContainer.new()
	spk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spk_row.add_theme_constant_override("separation", 10)
	_subtitle_box.add_child(spk_row)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_override("font", FONT_MED)
	_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_speaker_lbl.add_theme_color_override("font_color", Color(0.88, 0.77, 0.52, 0.96))
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 2)
	spk_row.add_child(_speaker_lbl)

	_voice_badge_lbl = Label.new()
	_voice_badge_lbl.text = "◈ 原声"
	_voice_badge_lbl.visible = false
	_voice_badge_lbl.add_theme_font_override("font", FONT_MED)
	_voice_badge_lbl.add_theme_font_size_override("font_size", 13)
	_voice_badge_lbl.add_theme_color_override("font_color", Color(0.94, 0.82, 0.52, 0.96))
	_voice_badge_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_voice_badge_lbl.add_theme_constant_override("shadow_offset_y", 1)
	spk_row.add_child(_voice_badge_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_font_override("font", FONT_REG)
	_subtitle_lbl.add_theme_font_size_override("font_size", 17)
	_subtitle_lbl.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90, 0.98))
	_subtitle_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_subtitle_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_subtitle_box.add_child(_subtitle_lbl)

	_scenic_layer = Control.new()
	_scenic_layer.visible = false
	_scenic_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scenic_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%HUD.add_child(_scenic_layer)

	_letterbox_top = ColorRect.new()
	_letterbox_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_letterbox_top.color = Color(0.015, 0.024, 0.024, 0.98)
	_scenic_layer.add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_letterbox_bot.color = Color(0.015, 0.024, 0.024, 0.98)
	_scenic_layer.add_child(_letterbox_bot)

	_scenic_caption_lbl = Label.new()
	_scenic_caption_lbl.text = "2.39:1 驻足静观  ·  青山溪畔烟岚入画，白墙黛瓦共听春水   （按 V 或 ESC 返回漫游）"
	_scenic_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scenic_caption_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_scenic_caption_lbl.offset_top = -46.0
	_scenic_caption_lbl.offset_bottom = -14.0
	_scenic_caption_lbl.add_theme_font_override("font", FONT_REG)
	_scenic_caption_lbl.add_theme_font_size_override("font_size", 14)
	_scenic_caption_lbl.add_theme_color_override("font_color", Color(0.86, 0.78, 0.58, 0.88))
	_scenic_layer.add_child(_scenic_caption_lbl)


func _update_letterbox_bars() -> void:
	if _letterbox_top == null or _letterbox_bot == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var target_h := vp.x / 2.39
	var bar_h := clampf((vp.y - target_h) * 0.5, 54.0, vp.y * 0.22)
	_letterbox_top.offset_bottom = bar_h
	_letterbox_bot.offset_top = -bar_h


# ==============================================================================
# 6. AUDIO & DYNAMIC MANDARIN VOICE LINE PLAYBACK
# ==============================================================================

func _load_voice_manifest_meta() -> void:
	if not FileAccess.file_exists(VOICE_MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(VOICE_MANIFEST_PATH))
	if parsed is Dictionary:
		var lines_v: Variant = (parsed as Dictionary).get("lines", {})
		if lines_v is Dictionary:
			_voice_lines_meta = lines_v


func _setup_audio_and_voice() -> void:
	OrientalSfxSuite.attach_scene(self)
	_sfx_paper = AudioStreamPlayer.new()
	_sfx_paper.bus = OrientalSfxSuite.safe_bus("SFX")
	_sfx_paper.stream = SFX_PAPER
	_sfx_paper.volume_db = -8.0
	add_child(_sfx_paper)

	if DisplayServer.get_name() != "headless":
		OrientalSfxSuite.add_spatial_3d_loop(self, "creek_water", Vector3(0.0, 0.4, -10.5), 14.0, 48.0, -7.5)
		OrientalSfxSuite.add_spatial_3d_loop(self, "creek_water", Vector3(66.5, 0.5, -28.0), 15.0, 52.0, -8.0)
		OrientalSfxSuite.add_spatial_3d_loop(self, "creek_water", Vector3(-52.0, 0.6, 26.0), 13.0, 44.0, -8.5)
		OrientalSfxSuite.add_spatial_3d_loop(self, "morning_birds", Vector3(16.0, 4.2, -32.0), 22.0, 75.0, -10.0)
		_bgm = AudioStreamPlayer.new()
		_bgm.add_to_group(&"field_task_score")
		_bgm.bus = OrientalSfxSuite.safe_bus("Music")
		_bgm.stream = BGM_VILLAGE
		_bgm.volume_db = -28.0
		_bgm.finished.connect(_bgm.play.bind(0.0))
		add_child(_bgm)
		_bgm.play()
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_bgm, "volume_db", -13.5, 1.2)

		_ambience = AudioStreamPlayer.new()
		_ambience.bus = OrientalSfxSuite.safe_bus("Ambience")
		_ambience.stream = AMBIENCE_BREEZE
		_ambience.volume_db = -20.0
		_ambience.finished.connect(_ambience.play.bind(0.0))
		add_child(_ambience)
		_ambience.play()

	if ResourceLoader.exists(VOICE_PLAYER_SCRIPT):
		var vscript := ResourceLoader.load(VOICE_PLAYER_SCRIPT) as Script
		if vscript != null:
			_voice_player = vscript.new()
			_voice_player.call("setup", self, _bgm)
			if _voice_player.has_signal("speaking_started"):
				_voice_player.connect("speaking_started", _on_voice_started)
			if _voice_player.has_signal("speaking_finished"):
				_voice_player.connect("speaking_finished", _on_voice_finished)


func _on_voice_started(_line_id: String, _speaker: String) -> void:
	if _voice_badge_lbl != null:
		_voice_badge_lbl.visible = true
	_sync_npc_talk_animations(true)


func _on_voice_finished(_line_id: String) -> void:
	if _voice_badge_lbl != null:
		_voice_badge_lbl.visible = false
	_sync_npc_talk_animations(false)


func _sync_npc_talk_animations(talking: bool) -> void:
	for i in stations.size():
		var anim := stations[i].get("npc_anim") as AnimationPlayer
		if anim == null:
			continue
		var should_talk := talking and i == active_station_index
		_play_npc_clip(anim, "talk" if should_talk else "idle")


func _trigger_voice_with_subtitle(line_id: String) -> void:
	if line_id.is_empty():
		return
	var info: Dictionary = _voice_lines_meta.get(line_id, {})
	var spk := String(info.get("speaker", "青山村"))
	var txt := String(info.get("text", ""))
	var dur := float(info.get("duration", 7.5))

	if _voice_player != null and _voice_player.has_method("play_line"):
		var played_dur := float(_voice_player.call("play_line", line_id))
		if played_dur > 0.1:
			dur = played_dur

	if not txt.is_empty() and EntryPreferences.subtitles_enabled:
		_speaker_lbl.text = spk
		_subtitle_lbl.text = "“" + txt + "”"
		_subtitle_box.visible = true
		_subtitle_hide_timer = dur + 1.2


# ==============================================================================
# 7. SPAWN / POSE RESTORATION, SIGNPOST TRAVEL & [E] QUEST LAUNCH
# ==============================================================================

func _restore_or_spawn_player() -> void:
	var _saved_pose := TaskLink.map_view(VILLAGE_SCENE)
	if not _saved_pose.is_empty() and _saved_pose.has("pos"):
		var sp: Vector3 = _saved_pose["pos"]
		var syaw := float(_saved_pose.get("yaw", 0.0))
		cam_yaw = float(_saved_pose.get("cam_yaw", syaw))
		cam_pitch = float(_saved_pose.get("cam_pitch", 0.16))
		first_person = bool(_saved_pose.get("first_person", false))
		player.place(Vector3(sp.x, _walkable_height_at(Vector2(sp.x, sp.z)), sp.z), syaw)
	else:
		var start_xz := Vector2(0.0, 5.8)
		player.place(Vector3(start_xz.x, _walkable_height_at(start_xz), start_xz.y), 0.0)
		cam_yaw = 0.0
		cam_pitch = 0.16
		first_person = false
	player.visible = not first_person and not scenic_mode
	if _view_mode_btn != null:
		_view_mode_btn.text = "第一人称 [C]" if first_person else "第三人称 [C]"


func teleport_to_station(index: int) -> void:
	if index < 0 or index >= stations.size() or _entering_scene:
		return
	if scenic_mode:
		_set_scenic_mode(false)
	var st: Dictionary = stations[index]
	var ap: Vector3 = st["arrive_pos"]
	var ayaw := float(st["arrive_yaw"])
	player.place(Vector3(ap.x, _walkable_height_at(Vector2(ap.x, ap.z)), ap.z), ayaw)
	player.face_point(st["pos"])
	cam_yaw = player.global_rotation.y
	_prev_player_xz = Vector2(player.global_position.x, player.global_position.z)
	_update_camera(1.0, true)
	if _sfx_paper != null and DisplayServer.get_name() != "headless":
		_sfx_paper.play()
	_greet_cooldowns.erase(String(st["key"]))
	_check_station_proximity(true)


func _check_station_proximity(force_voice := false) -> void:
	var ppos := player.global_position
	var best_idx := -1
	var best_dist := PROXIMITY_GREET_DIST

	for i in stations.size():
		var st: Dictionary = stations[i]
		var spos: Vector3 = st["pos"]
		var d := Vector2(ppos.x - spos.x, ppos.z - spos.z).length()
		if d < best_dist:
			best_dist = d
			best_idx = i

	if best_idx != active_station_index or force_voice:
		var prev_idx := active_station_index
		active_station_index = best_idx
		if prev_idx >= 0 and prev_idx != active_station_index:
			_sync_npc_talk_animations(_voice_player != null and bool(_voice_player.call("is_speaking")))

		if active_station_index >= 0:
			var st: Dictionary = stations[active_station_index]
			_district_title_lbl.text = "青山村  ·  " + String(st["district"])
			var is_done := bool(st.get("done", false))
			var is_stele := String(st.get("key", "")) == "stele"
			if is_stele:
				_prompt_blade.text = "◇ [E] 翻阅甲午旧志  ·  《%s》" % String(st["title"])
			elif is_done:
				_prompt_blade.text = "◆ [E] 回访现场  ·  《%s》" % String(st["title"])
			else:
				_prompt_blade.text = "◇ [E] 开启现场任务  ·  《%s》" % String(st["title"])
			_prompt_blade.visible = not scenic_mode and not String(st.get("task_id", "")).is_empty()

			var now_s := Time.get_ticks_msec() * 0.001
			var skey := String(st["key"])
			var last_t := float(_greet_cooldowns.get(skey, -999.0))
			if force_voice or (now_s - last_t > 22.0):
				_greet_cooldowns[skey] = now_s
				var vo_id := String(st["vo_done"] if is_done else st["vo_greet"])
				_trigger_voice_with_subtitle(vo_id)
		else:
			_prompt_blade.visible = false
			_district_title_lbl.text = _nearest_district_caption(ppos)
	elif active_station_index < 0:
		_district_title_lbl.text = _nearest_district_caption(ppos)


func _nearest_district_caption(ppos: Vector3) -> String:
	var best_d := 9999.0
	var best_name := "青山溪谷漫游"
	for st: Dictionary in stations:
		var d := ppos.distance_to(st["pos"])
		if d < best_d:
			best_d = d
			best_name = String(st["district"])
	return "青山村  ·  " + best_name


func _trigger_active_station_quest() -> void:
	if _entering_scene or active_station_index < 0 or active_station_index >= stations.size():
		return
	var st: Dictionary = stations[active_station_index]
	var task_id := String(st.get("task_id", ""))
	if task_id.is_empty():
		return
	if SceneTransition.busy:
		return
	_remember_view()
	if _voice_player != null:
		_voice_player.stop_line()
	if _sfx_paper != null and DisplayServer.get_name() != "headless":
		_sfx_paper.play()
	_entering_scene = true
	if not SceneTransition.enter_task(task_id, VILLAGE_SCENE, "回到青山村", _show_entry_error, String(st.site)):
		_show_entry_error()


func _show_entry_error() -> void:
	_entering_scene = false
	_speaker_lbl.text = ""
	_subtitle_lbl.text = "现场未能打开，请再试一次。"
	_subtitle_box.visible = true
	_subtitle_hide_timer = 4.0


func _remember_view() -> void:
	TaskLink.remember_map_view(VILLAGE_SCENE, {
		"pos": player.global_position, "yaw": player.global_rotation.y,
		"cam_yaw": cam_yaw, "cam_pitch": cam_pitch, "first_person": first_person,
	})


func _open_panoramic_map() -> void:
	if _entering_scene or SceneTransition.busy:
		return
	_remember_view()
	VillageHub.return_to_map(get_tree())


func _toggle_camera_perspective() -> void:
	first_person = not first_person
	if not scenic_mode:
		player.visible = not first_person
	if _view_mode_btn != null:
		_view_mode_btn.text = "第一人称 [C]" if first_person else "第三人称 [C]"
	_update_camera(1.0, true)


func _set_scenic_mode(on: bool) -> void:
	if scenic_mode == on:
		return
	scenic_mode = on
	_scenic_time = 0.0
	_main_hud.visible = not on
	_scenic_layer.visible = on
	player.visible = (not first_person) and (not on)
	_update_letterbox_bars()


# ==============================================================================
# 8. FRAME UPDATES, CAMERA SPRING-ARM & INPUT HANDLING
# ==============================================================================

func _physics_process(delta: float) -> void:
	if _entering_scene:
		return
	if scenic_mode:
		player.advance(delta, Vector2.ZERO, false)
		return

	var yaw_rate := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		yaw_rate += 1.65
	if Input.is_physical_key_pressed(KEY_E) and active_station_index < 0:
		yaw_rate -= 1.65
	if absf(yaw_rate) > 0.001:
		cam_yaw = wrapf(cam_yaw + yaw_rate * delta, -PI, PI)

	player.view_yaw = cam_yaw
	var axis := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var jogging := Input.is_key_pressed(KEY_SHIFT)
	player.advance(delta, axis.rotated(-cam_yaw), jogging)
	if first_person and axis.length_squared() > 0.001:
		player.global_rotation.y = cam_yaw


func _process(delta: float) -> void:
	_clock += delta
	if _player_shadow != null:
		_player_shadow.global_position = Vector3(player.global_position.x, player.global_position.y + 0.03, player.global_position.z)

	_update_player_footstep_phase(delta)
	_update_strolling_villagers(delta)

	# Nearby NPCs turn to greet/talk within 7.5m; distant NPCs stroll naturally around their scenic stations
	var ppos := player.global_position
	var vo_busy := _voice_player != null and bool(_voice_player.call("is_speaking"))
	for s_idx in stations.size():
		var st: Dictionary = stations[s_idx]
		var npc_n := st.get("npc_node") as Node3D
		if npc_n == null:
			continue
		var anim := st.get("npc_anim") as AnimationPlayer
		var home_pos: Vector3 = st["pos"]
		var cur_xz := Vector2(npc_n.position.x, npc_n.position.z)
		var d := Vector2(ppos.x - cur_xz.x, ppos.z - cur_xz.y).length()
		if d <= PROXIMITY_LOOK_DIST or EntryPreferences.reduced_motion or (vo_busy and s_idx == active_station_index):
			var target_yaw := float(st["base_yaw"])
			if d <= PROXIMITY_LOOK_DIST and d > 0.25:
				target_yaw = atan2(cur_xz.x - ppos.x, cur_xz.y - ppos.z)
			npc_n.rotation.y = lerp_angle(npc_n.rotation.y, target_yaw, 1.0 - exp(-5.5 * delta))
			if not (vo_busy and s_idx == active_station_index):
				_play_npc_clip(anim, "idle", 1.0)
		else:
			var p_pause := float(st.get("patrol_pause", 0.0))
			if p_pause > 0.0:
				st["patrol_pause"] = p_pause - delta
				_play_npc_clip(anim, "idle", 1.0)
			else:
				var offs: Array = st.get("patrol_offsets", [Vector2.ZERO])
				var pidx := int(st.get("patrol_idx", 0)) % offs.size()
				var tgt_xz := Vector2(home_pos.x, home_pos.z) + (offs[pidx] as Vector2)
				var diff := tgt_xz - cur_xz
				var dist_p := diff.length()
				var p_spd := float(st.get("patrol_speed", 1.1))
				var p_strd := float(st.get("patrol_stride", 1.34))
				var step_p := p_spd * delta
				if dist_p <= maxf(step_p, 0.06) or not _can_step_village(cur_xz, cur_xz + (diff / maxf(dist_p, 0.001)) * step_p):
					st["patrol_idx"] = (pidx + 1) % offs.size()
					st["patrol_pause"] = 2.8 + float(s_idx % 3) * 0.65
					_play_npc_clip(anim, "idle", 1.0)
				else:
					var mdir := diff / dist_p
					var nxz := cur_xz + mdir * step_p
					npc_n.position = Vector3(nxz.x, lerpf(npc_n.position.y, _walkable_height_at(nxz), 1.0 - exp(-18.0 * delta)), nxz.y)
					npc_n.rotation.y = lerp_angle(npc_n.rotation.y, atan2(-mdir.x, -mdir.y), 1.0 - exp(-7.5 * delta))
					_play_npc_clip(anim, "walk", _gait_scale_for(anim, p_spd, p_strd))
		var m3d := st.get("marker_3d") as Label3D
		if m3d != null and not EntryPreferences.reduced_motion:
			m3d.position.y = 2.14 + 0.07 * sin(_clock * 2.6 + home_pos.x * 0.2)

	# Gentle bobbing of moored `乌篷船` wooden skiffs & gliding white egrets
	if not EntryPreferences.reduced_motion:
		for sk: Dictionary in _skiffs:
			var n_sk := sk["node"] as Node3D
			if n_sk == null:
				continue
			var bpos: Vector3 = sk["base_pos"]
			var brot: Vector3 = sk["base_rot"]
			var ph := float(sk["phase"])
			n_sk.position = Vector3(bpos.x, bpos.y + sin(_clock * 1.45 + ph) * 0.042, bpos.z)
			n_sk.rotation = Vector3(
				brot.x + cos(_clock * 0.95 + ph) * 0.018,
				brot.y + sin(_clock * 0.55 + ph) * 0.022,
				brot.z + sin(_clock * 1.25 + ph) * 0.028
			)

		for eg: Dictionary in _egrets:
			var n_eg := eg["node"] as Node3D
			if not n_eg.visible:
				continue
			var ang := _clock * float(eg["speed"]) + float(eg["phase"])
			var c_pt: Vector3 = eg["center"]
			var rx := float(eg["rx"])
			var rz := float(eg["rz"])
			var pos_now := Vector3(c_pt.x + cos(ang) * rx, c_pt.y + 0.35 * sin(ang * 2.0), c_pt.z + sin(ang) * rz)
			var vel_dir := Vector3(-sin(ang) * rx, 0.0, cos(ang) * rz).normalized()
			n_eg.position = pos_now
			if vel_dir.length_squared() > 0.01:
				n_eg.rotation.y = atan2(-vel_dir.x, -vel_dir.z)
			var flap := sin(_clock * 6.8 + float(eg["phase"])) * 0.42
			(eg["wl"] as Node3D).rotation.z = flap
			(eg["wr"] as Node3D).rotation.z = -flap

	if _subtitle_box != null and _subtitle_box.visible and _subtitle_hide_timer > 0.0:
		_subtitle_hide_timer -= delta
		if _subtitle_hide_timer <= 0.0 and (_voice_player == null or not bool(_voice_player.call("is_speaking"))):
			_subtitle_box.visible = false

	_check_station_proximity(false)
	_update_camera(delta, false)

	if _radar != null and _radar.is_visible_in_tree():
		_radar.pulse_phase = _clock
		_radar.queue_redraw()


func _update_camera(delta: float, instant: bool) -> void:
	var target_eye: Vector3
	var target_look: Vector3
	var target_fov := 48.0

	if scenic_mode:
		_scenic_time += delta
		var anchor := player.global_position
		var drift := sin(_scenic_time * 0.24) * 2.2
		target_eye = anchor + Vector3(cos(cam_yaw) * 8.5 + drift, 5.4, sin(cam_yaw) * 8.5)
		target_eye.y = maxf(target_eye.y, _terrain_height(target_eye.x, target_eye.z) + 2.2)
		target_look = anchor + Vector3(-sin(cam_yaw) * 14.0, 2.2, -cos(cam_yaw) * 14.0)
		target_fov = 44.0
	elif first_person:
		target_eye = player.global_position + Vector3(0.0, 1.62, 0.0)
		var fwd := Vector3(-sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
		target_look = target_eye + fwd * 8.0
		target_fov = 56.0
	else:
		# Smooth spring-arm camera with slight Oriental action-adventure right-shoulder framing
		var right_vec := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		var shoulder := right_vec * 0.22
		var pivot := player.global_position + Vector3(0.0, 1.24, 0.0) + shoulder
		var offset := Vector3(
			sin(cam_yaw) * cos(cam_pitch),
			sin(cam_pitch),
			cos(cam_yaw) * cos(cam_pitch)
		) * cam_distance
		target_eye = pivot + offset
		var ground_under_cam := _walkable_height_at(Vector2(target_eye.x, target_eye.z))
		target_eye.y = maxf(target_eye.y, ground_under_cam + 0.65)
		target_look = pivot + Vector3(0.0, 0.04, 0.0)
		target_fov = 48.0

	if instant or EntryPreferences.reduced_motion:
		_cam_eye = target_eye
		_cam_look = target_look
	else:
		var k := 1.0 - exp(-12.0 * delta)
		_cam_eye = _cam_eye.lerp(target_eye, k)
		_cam_look = _cam_look.lerp(target_look, k)

	camera.global_position = _cam_eye
	if _cam_eye.distance_to(_cam_look) > 0.01:
		camera.look_at(_cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 if instant else (1.0 - exp(-8.0 * delta)))


func _unhandled_input(event: InputEvent) -> void:
	if _entering_scene:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_orbit_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and not first_person and not scenic_mode:
			cam_distance = clampf(cam_distance - 0.55, 2.5, 9.8)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not first_person and not scenic_mode:
			cam_distance = clampf(cam_distance + 0.55, 2.5, 9.8)
	elif event is InputEventMouseMotion and _orbit_dragging and not scenic_mode:
		var mm := event as InputEventMouseMotion
		cam_yaw = wrapf(cam_yaw - mm.relative.x * 0.0048, -PI, PI)
		var min_p := -0.55 if first_person else 0.04
		var max_p := 0.55 if first_person else 0.72
		cam_pitch = clampf(cam_pitch + mm.relative.y * 0.0038, min_p, max_p)


func _input(event: InputEvent) -> void:
	if _entering_scene:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if scenic_mode:
			_set_scenic_mode(false)
		else:
			_open_panoramic_map()
		return

	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo or kev.ctrl_pressed or kev.alt_pressed or kev.meta_pressed:
		return

	var code := kev.keycode if kev.keycode != KEY_NONE else kev.physical_keycode
	match code:
		KEY_E:
			if not scenic_mode and active_station_index >= 0:
				get_viewport().set_input_as_handled()
				_trigger_active_station_quest()
		KEY_C:
			get_viewport().set_input_as_handled()
			_toggle_camera_perspective()
		KEY_V:
			get_viewport().set_input_as_handled()
			_set_scenic_mode(not scenic_mode)
		KEY_M:
			get_viewport().set_input_as_handled()
			_open_panoramic_map()
		KEY_1, KEY_KP_1:
			get_viewport().set_input_as_handled()
			teleport_to_station(0)
		KEY_2, KEY_KP_2:
			get_viewport().set_input_as_handled()
			teleport_to_station(1)
		KEY_3, KEY_KP_3:
			get_viewport().set_input_as_handled()
			teleport_to_station(2)
		KEY_4, KEY_KP_4:
			get_viewport().set_input_as_handled()
			teleport_to_station(3)
		KEY_5, KEY_KP_5:
			get_viewport().set_input_as_handled()
			teleport_to_station(4)
		KEY_6, KEY_KP_6:
			get_viewport().set_input_as_handled()
			teleport_to_station(5)
