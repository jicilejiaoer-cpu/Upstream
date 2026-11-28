shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float reveal : hint_range(-1.0, 1.0) = -1.0;
uniform bool still = false;

varying float light_level;
varying float gold;

void vertex() {
	float phase = INSTANCE_CUSTOM.y * TAU;
	float drift = still ? 0.0 : 1.0;
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	center.x += drift * sin(TIME * 0.42 + phase) * 0.085;
	center.y += drift * sin(TIME * 0.71 + phase) * 0.063;
	float size = mix(0.68, 1.40, INSTANCE_CUSTOM.w);
	if (INSTANCE_CUSTOM.x == 0.0) {
		size = 1.55;
	}
	// Work in view space so the soft circles stay round on either bank.
	MODELVIEW_MATRIX = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0), vec4(center, 1.0));
	float chorus = 0.5 + 0.5 * cos(TIME * 2.25 + 0.13 * sin(phase));
	light_level = (still ? 0.76 : mix(0.18, 1.0, chorus * chorus)) * step(INSTANCE_CUSTOM.x, reveal);
	gold = INSTANCE_CUSTOM.z;
}

void fragment() {
	float r2 = dot(UV * 2.0 - 1.0, UV * 2.0 - 1.0);
	float halo = exp(-4.8 * r2) * 0.24 + exp(-26.0 * r2) * 0.76;
	ALBEDO = mix(vec3(0.68, 0.94, 0.23), vec3(1.0, 0.82, 0.30), gold) + vec3(0.15) * exp(-46.0 * r2);
	ALPHA = (1.0 - smoothstep(0.65, 1.0, r2)) * halo * light_level;
}
