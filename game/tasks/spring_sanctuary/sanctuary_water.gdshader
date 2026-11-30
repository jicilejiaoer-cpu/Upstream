shader_type spatial;
render_mode cull_disabled;

varying vec3 surface;

uniform vec3 shallow : source_color = vec3(0.15, 0.40, 0.35);
uniform vec3 deep : source_color = vec3(0.05, 0.19, 0.22);
uniform vec3 sky_reflect : source_color = vec3(0.52, 0.68, 0.67);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 0.94);
uniform float caustic_strength : hint_range(0.0, 1.0) = 0.42;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float wave_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = surface.xz;
	float t = TIME;

	float flow_a = p.y * 2.8 - t * 1.18 + sin(p.x * 3.8 + p.y * 0.45) * 0.80;
	float flow_b = p.x * 4.6 - t * 0.95 - cos(p.y * 5.2 - p.x * 0.55) * 0.65;
	float ripple = sin(flow_a) * 0.50 + sin(flow_b) * 0.28;

	float n1 = wave_noise(p * 2.15 + vec2(-t * 0.34, -t * 0.50));
	float n2 = wave_noise(p * 3.65 + vec2(t * 0.24, -t * 0.72));
	float n3 = wave_noise(p * 6.10 + vec2(-t * 0.18, t * 0.44));
	float caustics_a = smoothstep(0.56, 0.86, 1.0 - abs(n1 - n2) * 2.15);
	float caustics_b = smoothstep(0.64, 0.91, 1.0 - abs(n2 - n3) * 2.35);
	float caustics = clamp(caustics_a * 0.72 + caustics_b * 0.46, 0.0, 1.0);

	// Shore, stone pier & West Ravine bridge cascade white-water foam
	float bay_shore = 1.0 - smoothstep(0.15, 1.45, abs(surface.z - (-11.6)) + ripple * 0.12);
	float pier_box = max(abs(surface.x - (-1.30)) - 1.85, max(-18.35 - surface.z, surface.z - (-10.65)));
	float pier_lap = (1.0 - smoothstep(0.0, 1.30, max(pier_box, 0.0))) * (0.5 + 0.5 * sin(pier_box * 10.5 - t * 2.35));
	float creek_cascade = step(-10.5, surface.z) * smoothstep(0.52, 0.90, sin((surface.z - 2.0) * 1.5) * 0.5 + 0.5) * (0.45 + 0.55 * n1);
	float bridge_drop = (1.0 - smoothstep(0.4, 2.6, abs(surface.z - (-1.65)))) * (1.0 - smoothstep(1.2, 3.6, abs(surface.x - (-13.25)))) * (0.52 + 0.48 * n3);
	float foam = clamp(max(max(bay_shore * 0.46, pier_lap * 0.38), max(creek_cascade * 0.58, bridge_drop * 0.76)), 0.0, 0.78);

	float depth_mix = smoothstep(-24.0, -11.5, surface.z);
	vec3 water_col = mix(deep, shallow, depth_mix * 0.74 + ripple * 0.07);
	vec3 caustic_tint = mix(vec3(0.42, 0.74, 0.62), vec3(0.24, 0.56, 0.58), dusk_factor);
	water_col += caustic_tint * caustics * caustic_strength * (0.36 + 0.64 * depth_mix) * (1.0 - dusk_factor * 0.38);

	// Delicate sun/moon water sparkle glints
	float glint = pow(clamp(n3 * (0.5 + 0.5 * sin(flow_a * 1.7 + flow_b)), 0.0, 1.0), 8.5);
	water_col += mix(vec3(1.0, 0.97, 0.86), vec3(0.62, 0.84, 0.96), dusk_factor) * glint * 0.28;

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	water_col = mix(water_col, sky_reflect, fresnel * 0.32);
	water_col = mix(water_col, foam_color * (1.0 - dusk_factor * 0.32), foam);

	ALBEDO = water_col;
	NORMAL_MAP = vec3(0.50 + ripple * 0.13, 0.50 + cos(flow_a + p.x) * 0.09, 1.0);
	ROUGHNESS = mix(0.12, 0.26, depth_mix) + foam * 0.20;
	SPECULAR = 0.36;
}
