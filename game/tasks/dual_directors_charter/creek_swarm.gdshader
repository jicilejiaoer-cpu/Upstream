shader_type particles;
render_mode disable_velocity;

// Each moth keeps the same roost across simulation restarts and revisits.
float sample_roost(float n) {
	return fract(sin(n * 12.9898 + 2.13) * 437.5453);
}

void start() {
	float id = float(INDEX);
	float along = sample_roost(id + 5.0) * 2.0 - 1.0;
	float across = sample_roost(id + 240.0) * 2.0 - 1.0;
	float height = sample_roost(id + 1270.0);
	float meander = sin(along * 4.3 + 0.4);
	vec3 roost = vec3(along * 6.0, 0.20 + height * height * 1.55 + 0.20 * meander, across * 1.85 + meander * 1.05);
	if (INDEX == 0u) {
		roost = vec3(-0.35, 1.24, 1.1);
	}
	TRANSFORM[3] = vec4(roost, 1.0);
	// Rank zero belongs exclusively to the first light after three seconds.
	CUSTOM = vec4(id / 800.0, sample_roost(id + 733.0), height, sample_roost(id + 96.0));
}
