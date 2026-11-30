shader_type spatial;
render_mode cull_disabled;

varying vec3 ground;
varying vec3 world_normal;

uniform vec4 pine : source_color = vec4(0.14, 0.26, 0.19, 1.0);
uniform vec4 haze : source_color = vec4(0.62, 0.72, 0.74, 1.0);
uniform vec3 azurite : source_color = vec3(0.15, 0.26, 0.33);
uniform vec3 ochre : source_color = vec3(0.30, 0.28, 0.21);
uniform vec3 sun_tint : source_color = vec3(0.98, 0.92, 0.80);
uniform vec3 mist_color : source_color = vec3(0.76, 0.83, 0.84);
uniform float mist_band : hint_range(0.0, 1.0) = 0.44;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 seeds = vec4(0.0, 1.0, 57.0, 58.0) + cell.x + cell.y * 57.0;
	vec4 v = fract(sin(seeds) * 4375.13);
	return mix(mix(v.x, v.y, f.x), mix(v.z, v.w, f.x), f.y);
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = ground.xz + ground.y * vec2(0.32, 0.18);
	float broad = noise2(p * 0.10);
	float medium = noise2(p * 0.45);
	float fine = noise2(p * 2.10);
	float canopy = 0.50 * broad + 0.32 * medium + 0.18 * fine;

	float alt = smoothstep(-2.0, 28.0, ground.y + broad * 4.0);
	vec3 forest = mix(ochre, pine.rgb, smoothstep(0.04, 0.36, alt));
	forest = mix(forest, azurite, smoothstep(0.46, 0.94, alt));

	vec3 sun_dir = normalize(vec3(-0.52, 0.44, -0.72));
	float ndl = clamp(dot(normalize(world_normal), sun_dir) * 0.5 + 0.5, 0.0, 1.0);
	vec3 shaded = forest * (0.64 + 0.50 * canopy);
	shaded = mix(shaded * vec3(0.76, 0.86, 0.94), shaded * sun_tint * 1.10, smoothstep(0.25, 0.82, ndl) * (1.0 - dusk_factor * 0.65));

	float drift = noise2(ground.xz * 0.035 + vec2(TIME * 0.014, -TIME * 0.008));
	float valley_band = exp(-pow((ground.y - (5.2 + drift * 3.5)) * 0.15, 2.0));
	float depth = smoothstep(46.0, 146.0, length(ground.xz));

	vec3 eff_mist = mix(mist_color, vec3(0.18, 0.27, 0.38), dusk_factor * 0.82);
	vec3 eff_haze = mix(haze.rgb, vec3(0.12, 0.20, 0.31), dusk_factor * 0.85);
	shaded *= mix(vec3(1.0), vec3(0.42, 0.54, 0.72), dusk_factor * 0.78);

	vec3 col = mix(shaded, eff_mist, valley_band * mist_band * (0.32 + 0.54 * depth));
	col = mix(col, eff_haze, 0.12 + 0.62 * depth);
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.05;
}
