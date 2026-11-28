shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 water_tint : source_color = vec4(0.21, 0.39, 0.39, 1.0);
uniform float wind = 1.0;
varying vec2 shore;

void vertex() {
	shore = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float drift = TIME * wind;
	float wave = sin(shore.y * 7.3 + sin(shore.x * 0.9 + drift * 0.42) + drift * 0.50);
	float distant = sin(shore.y * 2.1 + sin(shore.x * 0.45 + shore.y * 0.13));
	float glint = smoothstep(0.76, 1.0, wave) * smoothstep(-0.1, 0.84, distant);
	ALBEDO = water_tint.rgb * (0.91 + 0.032 * distant) + vec3(0.13, 0.16, 0.14) * glint * 0.16;
	ROUGHNESS = 0.36;
}
