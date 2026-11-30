shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 beam_color : source_color = vec3(1.00, 0.93, 0.74);
uniform float intensity : hint_range(0.0, 0.5) = 0.048;
uniform float speed : hint_range(0.0, 2.0) = 0.26;

void fragment() {
	float edge_x = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	float edge_y = smoothstep(0.0, 0.28, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float streak = 0.68 + 0.32 * sin(UV.x * 15.0 + TIME * speed + sin(UV.y * 4.0) * 0.8);
	float shimmer = 0.84 + 0.16 * sin(TIME * 0.72 + UV.y * 5.0);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	float alpha = edge_x * edge_x * edge_y * streak * shimmer * facing * intensity;
	ALBEDO = beam_color;
	ALPHA = clamp(alpha, 0.0, 0.42);
}
