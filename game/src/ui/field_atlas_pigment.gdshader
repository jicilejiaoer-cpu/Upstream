shader_type canvas_item;
render_mode unshaded;

// Organic ink-wash watershed clarity transition with crisp Song-mineral relief & gentle water sheen
uniform sampler2D clear_print : source_color, filter_linear, repeat_disable;
uniform float clarity = 0.0;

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

void fragment() {
	float water_mix = clamp(clarity, 0.0, 1.0);
	vec2 texel = TEXTURE_PIXEL_SIZE;

	vec4 winter = texture(TEXTURE, UV);
	vec4 clear_water = texture(clear_print, UV);

	// Natural Xuan-paper ink-bleed spread as watershed clarity recovers
	float bleed = vnoise(UV * 10.0) * 0.62 + vnoise(UV * 24.0) * 0.38;
	float organic = smoothstep(clamp(bleed * 0.34, 0.0, 0.34), clamp(bleed * 0.34 + 0.66, 0.66, 1.0), clarity);
	vec3 col = mix(winter.rgb, clear_water.rgb, organic);

	// Subtle, refined micro-detail sharpness preserving bamboo crowns, contours, and footpaths at 4x zoom
	vec3 w_n = texture(TEXTURE, UV + vec2(0.0, -texel.y)).rgb;
	vec3 w_s = texture(TEXTURE, UV + vec2(0.0, texel.y)).rgb;
	vec3 w_e = texture(TEXTURE, UV + vec2(texel.x, 0.0)).rgb;
	vec3 w_w = texture(TEXTURE, UV + vec2(-texel.x, 0.0)).rgb;
	vec3 c_n = texture(clear_print, UV + vec2(0.0, -texel.y)).rgb;
	vec3 c_s = texture(clear_print, UV + vec2(0.0, texel.y)).rgb;
	vec3 c_e = texture(clear_print, UV + vec2(texel.x, 0.0)).rgb;
	vec3 c_w = texture(clear_print, UV + vec2(-texel.x, 0.0)).rgb;
	vec3 blur_neigh = mix((w_n + w_s + w_e + w_w) * 0.25, (c_n + c_s + c_e + c_w) * 0.25, organic);
	vec3 micro_detail = col - blur_neigh;
	float crisp_gain = mix(0.18, 0.30, water_mix);
	col += clamp(micro_detail * crisp_gain, vec3(-0.045), vec3(0.045));

	// Subtle drifting morning valley mist ribbons along the upper mountain ridges
	float ridge_band = smoothstep(0.46, 0.06, UV.y);
	float mist_n = vnoise(UV * vec2(4.2, 7.5) + vec2(TIME * 0.012, -TIME * 0.004)) * 0.65
		+ vnoise(UV * vec2(9.5, 14.0) - vec2(TIME * 0.008, 0.0)) * 0.35;
	float mist_veil = smoothstep(0.48, 0.86, mist_n) * ridge_band * 0.12;
	col = mix(col, vec3(0.95, 0.94, 0.88), mist_veil);

	// Gentle celadon-jade specular water sheen over reservoir & creek as water_mix approaches 1.0
	float hydro_mask = smoothstep(0.055, 0.16, (clear_water.b - clear_water.r) + 0.35 * (clear_water.g - clear_water.r));
	float sheen_wave = vnoise(UV * vec2(58.0, 96.0) + vec2(TIME * 0.11, -TIME * 0.06)) * 0.6
		+ vnoise(UV * vec2(130.0, 210.0) - vec2(TIME * 0.08, TIME * 0.04)) * 0.4;
	float water_sheen = smoothstep(0.56, 0.90, sheen_wave) * hydro_mask * smoothstep(0.35, 1.0, water_mix);
	vec3 jade_glint = vec3(0.84, 0.96, 0.94) * (water_sheen * 0.055);
	float breath = (vnoise(UV * 20.0 + vec2(TIME * 0.14, -TIME * 0.08)) - 0.5) * 0.018 * water_mix;

	COLOR = vec4(clamp(col + jade_glint + breath, vec3(0.0), vec3(1.0)), winter.a);
}
