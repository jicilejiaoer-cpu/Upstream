shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec3 world_pos;
uniform vec4 pine : source_color = vec4(0.30, 0.38, 0.32, 1.0);
uniform vec4 haze : source_color = vec4(0.66, 0.73, 0.70, 1.0);

float hash2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 seeds = vec4(0.0, 1.0, 57.0, 58.0) + cell.x + cell.y * 57.0;
	vec4 v = fract(sin(seeds) * 43758.5453);
	return mix(mix(v.x, v.y, f.x), mix(v.z, v.w, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz + world_pos.y * vec2(0.35, 0.20);
	float foliage = 0.56 * hash2(p * 0.16) + 0.29 * hash2(p * 0.68) + 0.15 * hash2(p * 2.6);
	float depth = smoothstep(26.0, 108.0, length(world_pos.xz));
	float crest_mist = smoothstep(-0.5, 16.0, world_pos.y) * 0.12;
	ALBEDO = mix(pine.rgb * (0.64 + 0.66 * foliage), haze.rgb, clamp(0.16 + 0.64 * depth + crest_mist, 0.0, 0.92));
}
