shader_type spatial;

// Anti-tiling Jiangnan ecological ground shader with smooth day/dusk dapple transition
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform vec3 tint_color : source_color = vec3(0.92, 0.89, 0.80);
uniform vec3 moss_tint : source_color = vec3(0.38, 0.60, 0.40);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.28;
uniform float dapple_strength : hint_range(0.0, 0.6) = 0.22;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.90;
uniform float uv_scale = 1.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = UV * uv_scale;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	vec2 uv2 = (rot * UV) * (uv_scale * 0.63) + vec2(0.37, 0.19);

	float blend = vnoise(world_pos.xz * 0.24);
	vec3 tex_a = texture(albedo_tex, uv1).rgb;
	vec3 tex_b = texture(albedo_tex, uv2).rgb;
	vec3 col = mix(tex_a, tex_b, smoothstep(0.25, 0.75, blend)) * tint_color;

	float macro_moss = smoothstep(0.42, 0.80, vnoise(world_pos.xz * 0.15 + vec2(3.1, 7.4)));
	col = mix(col, col * moss_tint * 1.42, macro_moss * moss_amount);

	float dapple = vnoise(world_pos.xz * 0.40 + vec2(sin(TIME * 0.30) * 0.10, cos(TIME * 0.24) * 0.08));
	float sun_patch = smoothstep(0.38, 0.78, dapple);
	float eff_dapple = dapple_strength * (1.0 - dusk_factor * 0.75);
	col *= mix(vec3(0.90, 0.95, 0.96), vec3(1.09, 1.06, 0.95), sun_patch * eff_dapple + (1.0 - eff_dapple) * 0.5);
	col *= mix(vec3(1.0), vec3(0.72, 0.82, 0.94), dusk_factor * 0.55);

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.20;
	if (use_normal) {
		NORMAL_MAP = mix(texture(normal_tex, uv1).rgb, texture(normal_tex, uv2).rgb, smoothstep(0.25, 0.75, blend));
		NORMAL_MAP_DEPTH = 0.68;
	}
}
