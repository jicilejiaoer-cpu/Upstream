shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float pollution : hint_range(0.0, 1.0) = 0.8;
uniform float flow_speed = 0.50;
uniform float time_scale = 1.0;
uniform bool fade_mouth = false;

void fragment() {
	vec2 uv = UV;
	float t = TIME * flow_speed * time_scale;
	// Flow runs from UV.y = 0 (north bamboo slope) toward UV.y = 1 (south reservoir inlet).
	float streak1 = sin(uv.x * 22.0 + sin(uv.y * 8.0 - t * 2.1) * 1.3) * 0.5 + 0.5;
	float streak2 = sin((uv.x * 15.0 - 0.6) + cos(uv.y * 12.0 - t * 2.8) * 1.1) * 0.5 + 0.5;
	float ripple = sin(uv.y * 30.0 - t * 4.8 + uv.x * 5.0) * 0.5 + 0.5;
	float foam = smoothstep(0.78, 0.97, streak1 * 0.55 + ripple * 0.45) * (0.22 + 0.28 * smoothstep(0.55, 0.92, uv.y));
	float bank_edge = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);

	// Low-saturation Qingshan palette matching water.gdshader
	vec3 clear_col = vec3(0.21, 0.35, 0.34);
	vec3 turbid_col = vec3(0.24, 0.33, 0.28);
	vec3 base = mix(clear_col, turbid_col, pollution);
	vec3 crest = mix(vec3(0.52, 0.64, 0.62), vec3(0.46, 0.53, 0.45), pollution);

	vec3 col = mix(base, crest, foam * 0.52 + streak2 * 0.18 + ripple * 0.08);
	float chevron = sin((uv.y - abs(uv.x - 0.5) * 0.85) * 26.0 - t * 4.0) * 0.5 + 0.5;
	col += crest * smoothstep(0.78, 0.96, chevron) * bank_edge * 0.16;

	float mouth_fade = fade_mouth ? (1.0 - smoothstep(0.38, 0.92, uv.y)) : 1.0;
	float side_fade = fade_mouth ? (smoothstep(0.0, 0.24, uv.x) * smoothstep(1.0, 0.76, uv.x)) : (smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x));
	ALBEDO = col;
	ROUGHNESS = mix(0.22, 0.42, pollution);
	SPECULAR = mix(0.38, 0.20, pollution);
	ALPHA = clamp((0.68 + 0.22 * bank_edge) * mouth_fade * side_fade, 0.0, 1.0);
}
