shader_type spatial;
render_mode specular_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 desk;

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
	desk = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = desk / vec2(13.1, 8.9) + vec2(0.51, 0.50);
	uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
	vec3 wood = texture(grain, uv).rgb;
	float luma = dot(wood, vec3(0.27, 0.59, 0.14));

	vec2 book = mat2(vec2(0.990, -0.139), vec2(0.139, 0.990)) * desk;
	float edge = length(max(abs(book) - vec2(1.90, 2.92), vec2(0.0)));
	float contact = 1.0 - 0.30 * exp(-edge * 5.8);

	float window = smoothstep(-4.2, 2.4, -desk.x + desk.y * 0.48);
	// Soft swaying morning bamboo leaf shadow projected from the courtyard window
	vec2 sway = vec2(sin(TIME * 0.48) * 0.10, cos(TIME * 0.36) * 0.07);
	float leaf_shadow = smoothstep(0.35, 0.78, vnoise(desk * 0.68 + sway) * 0.65 + vnoise(desk * 1.45 - sway * 0.7) * 0.35);
	float gobo = mix(0.87, 1.06, leaf_shadow * window);

	vec3 warm_elm = mix(vec3(luma), wood, 0.88) * vec3(1.04, 1.00, 0.94);
	ALBEDO = warm_elm * contact * (0.84 + 0.22 * window) * gobo;
	ROUGHNESS = 0.88;
}
