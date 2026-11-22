shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float saturation : hint_range(0.5, 1.2) = 0.85;
uniform float paper_strength : hint_range(0.0, 0.35) = 0.13;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.018;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.20;
uniform float ink_splash : hint_range(0.0, 1.0) = 0.0;
uniform float mist_cut : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float paper_fiber(vec2 uv) {
	vec2 p = uv * vec2(320.0, 210.0);
	float n1 = hash21(floor(p));
	float n2 = hash21(floor(p * vec2(0.25, 2.2)));
	float n3 = hash21(floor(p * vec2(2.4, 0.25)));
	return 0.84 + 0.16 * (n1 * 0.4 + n2 * 0.3 + n3 * 0.3);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;

	// 1. Hue / saturation shift driven by water quality (Class V: 0.75 -> Class I: 1.0)
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);

	// 2. Subtle Xuan-paper fiber texture (multiply blend)
	float fiber = paper_fiber(SCREEN_UV);
	vec3 paper_tint = vec3(0.96, 0.955, 0.91) * fiber;
	col = mix(col, col * paper_tint, paper_strength);

	// 3. Light analog grain
	float grain = (hash21(SCREEN_UV * 900.0 + vec2(fract(TIME * 0.37) * 53.0)) - 0.5) * grain_strength;
	col += vec3(grain);

	// 4. Soft ink-wash vignette
	vec2 centered = SCREEN_UV - vec2(0.5);
	float vig = smoothstep(0.32, 0.88, length(centered * vec2(1.15, 1.0)));
	col = mix(col, col * vec3(0.84, 0.86, 0.82), vig * vignette_strength);

	// 5. Prologue spilled-tea ink splash transition
	if (ink_splash > 0.001) {
		float dist = length(centered * vec2(1.4, 1.0));
		float angle = atan(centered.y, centered.x);
		float wobble = 0.08 * sin(angle * 7.0 + 1.2) + 0.05 * cos(angle * 13.0);
		float edge = smoothstep(ink_splash * 1.15 + wobble, ink_splash * 1.15 - 0.12 + wobble, dist);
		vec3 ink_col = mix(vec3(0.10, 0.15, 0.12), vec3(0.933, 0.933, 0.886), smoothstep(0.65, 1.0, ink_splash));
		col = mix(col, ink_col, clamp(edge * smoothstep(0.0, 0.18, ink_splash), 0.0, 1.0));
	}

	COLOR = vec4(mix(clamp(col, 0.0, 1.0), vec3(.76, .79, .77), mist_cut), 1.0);
}
