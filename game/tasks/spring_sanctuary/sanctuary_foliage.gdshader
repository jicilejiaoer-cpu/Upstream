shader_type spatial;
render_mode cull_disabled;

// Botanical Oriental foliage shader for Moso bamboo sprays, weeping-willow curtains, ferns & ancient camphor crown
uniform vec3 base_color : source_color = vec3(0.13, 0.27, 0.15);
uniform vec3 tip_color : source_color = vec3(0.30, 0.44, 0.21);
uniform vec3 shadow_tint : source_color = vec3(0.08, 0.15, 0.16);
uniform vec3 sss_color : source_color = vec3(0.56, 0.70, 0.30);
uniform vec3 rim_color : source_color = vec3(0.94, 0.89, 0.74);
uniform float wind_strength : hint_range(0.0, 0.5) = 0.055;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.20;
uniform float droop_sway : hint_range(0.0, 1.5) = 0.0;
uniform float sss_strength : hint_range(0.0, 1.5) = 0.30;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.20;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;
uniform bool use_alpha_tex = false;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_scissor : hint_range(0.05, 0.90) = 0.35;

varying vec3 world_pos;
varying float height_factor;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height_factor = clamp((wp.y - 0.5) / 7.8, 0.0, 1.0);
	float phase = wp.x * 0.45 + wp.z * 0.38 + wp.y * 0.18;
	float sway = sin(TIME * wind_speed + phase) * 0.65 + sin(TIME * wind_speed * 1.88 + phase * 1.48) * 0.35;
	float canopy_bend = wind_strength * height_factor * height_factor;
	float hang = clamp(UV.y, 0.0, 1.0);
	float pendular = wind_strength * droop_sway * hang * (0.38 + 0.62 * hang);
	float total_bend = canopy_bend + pendular;
	VERTEX.x += sway * total_bend;
	VERTEX.z += cos(TIME * wind_speed * 0.84 + phase * 1.12) * total_bend * 0.58;
	VERTEX.y += sin(TIME * wind_speed * 1.32 + phase) * pendular * 0.16;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float variation = sin(world_pos.x * 1.15 + world_pos.z * 0.85) * 0.5 + 0.5;
	float crown = clamp(height_factor * 0.62 + variation * 0.38, 0.0, 1.0);
	vec3 day_col = mix(base_color, tip_color, crown * 0.62);
	if (use_alpha_tex) {
		vec4 tex_c = texture(leaf_tex, UV);
		ALPHA = tex_c.a;
		day_col *= mix(vec3(0.84, 0.88, 0.82), vec3(1.14, 1.12, 1.04), clamp(tex_c.g * 1.25, 0.0, 1.0));
	} else {
		ALPHA = 1.0;
	}
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	vec3 dusk_tint = mix(vec3(1.0), vec3(0.56, 0.68, 0.82), dusk_factor);
	ALBEDO = day_col * dusk_tint;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = smoothstep(-0.28, 0.78, ndl);
	vec3 sh_col = mix(shadow_tint * 0.74, vec3(0.06, 0.11, 0.18), dusk_factor * 0.65);
	vec3 lit = mix(sh_col, vec3(1.00, 0.99, 0.94), wrap);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * lit * 0.92;

	float back = pow(clamp(dot(VIEW, -LIGHT + NORMAL * 0.32), 0.0, 1.0), 3.1);
	vec3 active_sss = mix(sss_color, vec3(0.32, 0.64, 0.52), dusk_factor * 0.55);
	DIFFUSE_LIGHT += active_sss * LIGHT_COLOR * ATTENUATION * back * sss_strength;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.4);
	float sun_side = smoothstep(-0.08, 0.80, ndl);
	SPECULAR_LIGHT += rim_color * LIGHT_COLOR * ATTENUATION * fres * sun_side * rim_strength * 0.32;
}
