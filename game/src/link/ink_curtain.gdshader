shader_type canvas_item;
render_mode unshaded;

uniform float cover : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform vec4 paper_color : source_color = vec4(0.945, 0.918, 0.842, 1.0);
uniform vec4 ink_tint : source_color = vec4(0.185, 0.235, 0.205, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p *= 2.04;
		amp *= 0.48;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - 0.5) * vec2(1.45, 1.0);
	float dist = length(centered);

	// Organic rice-paper fiber & soft wash cloud
	float grain = (hash(floor(FRAGCOORD.xy * 0.75)) - 0.5) * 0.022;
	float wash = fbm(uv * vec2(4.2, 3.0) + vec2(0.12 * sin(time_sec * 0.35), -0.06));
	float fine = fbm(uv * 9.5 + 3.1);

	// Soft ink-bleed vignette along edges of the scroll sheet
	float edge_ink = smoothstep(0.36, 0.92, dist + (wash - 0.5) * 0.24);
	vec3 base = mix(paper_color.rgb, mix(paper_color.rgb, ink_tint.rgb, 0.22), edge_ink * 0.75);
	base += (wash - 0.5) * 0.032 + grain;
	// Subtle vertical scroll crease / fiber bands
	float fiber = sin(uv.x * 180.0 + fine * 6.0) * 0.0045;
	base += fiber;

	// Ink-wash radial unfurl threshold driven by `cover`
	float organic_field = dist * 0.78 + (1.0 - wash) * 0.34;
	float threshold = mix(-0.18, 1.38, cover);
	float alpha = smoothstep(organic_field - 0.20, organic_field + 0.14, threshold);
	// Darken the wet ink frontier slightly as it sweeps across the viewport
	float rim = smoothstep(0.02, 0.42, alpha) * (1.0 - smoothstep(0.55, 0.96, alpha));
	base = mix(base, ink_tint.rgb, rim * 0.26);

	COLOR = vec4(base, clamp(alpha, 0.0, 1.0));
}
