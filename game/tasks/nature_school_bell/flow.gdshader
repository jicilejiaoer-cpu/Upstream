shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 tint : source_color = vec4(0.53, 0.68, 0.60, 1.);
uniform float flow_speed = 0.;
varying vec2 water_xy;
void vertex() {
	water_xy = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	float phase = water_xy.x * 12.6 - TIME * flow_speed;
	float wave = sin(phase + water_xy.y * 2.5 + sin(water_xy.y * 6.7 + water_xy.x));
	float ripple = smoothstep(0.79,1.,wave) * (0.45 + 0.55 * sin(water_xy.y * 5.8 + water_xy.x * 0.64));
	ALBEDO = tint.rgb * (0.97 + 0.03 * wave) + vec3(0.13,0.14,0.12) * ripple;
	ROUGHNESS = 0.40;
}
