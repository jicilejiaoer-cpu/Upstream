shader_type spatial;
render_mode specular_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 desk;

void vertex() {
	desk = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Lay one continuous timber sample across the assembly so cup rings and knots
	// occur once on the desk. The bevels and gaps still belong to each actual plank.
	vec2 uv = desk / vec2(13.1, 8.9) + vec2(0.51, 0.50);
	uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
	vec3 wood = texture(grain, uv).rgb;
	float luma = dot(wood, vec3(0.27, 0.59, 0.14));
	vec2 book = mat2(vec2(0.990, -0.139), vec2(0.139, 0.990)) * desk;
	float edge = length(max(abs(book) - vec2(1.90, 2.92), vec2(0.0)));
	float contact = 1.0 - 0.27 * exp(-edge * 6.0);
	float window = smoothstep(-4.0, 2.0, -desk.x + desk.y * 0.48);
	ALBEDO = mix(vec3(luma), wood, 0.81) * contact * (0.86 + 0.20 * window);
	ROUGHNESS = 0.96;
}
