shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// AAA 5-Bay Cultural Auditorium Clerestory & Arched Window Tyndall Sunbeams:
// Jiangnan wooden-mullion lattice striations + drifting golden dust haze + grazing-angle Fresnel feathering
uniform vec4 ray_color : source_color = vec4(1.0, 0.90, 0.66, 1.0);
uniform vec3 outer_tint : source_color = vec3(0.92, 0.78, 0.50);
uniform float intensity : hint_range(0.0, 0.4) = 0.085;
uniform float shimmer_speed : hint_range(0.0, 3.0) = 0.32;

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float along = clamp(1.0 - v, 0.0, 1.0);
	float edge = sin(u * 3.14159265);

	// Multi-scale window-lattice shadow striations + slow drifting dust turbulence
	float band1 = 0.66 + 0.34 * sin(u * 16.0 + TIME * shimmer_speed + sin(v * 3.8) * 0.55);
	float band2 = 0.74 + 0.26 * cos(u * 27.0 - TIME * shimmer_speed * 0.68 + v * 2.6);
	float dust_wave = 0.82 + 0.18 * sin(v * 7.5 - TIME * shimmer_speed * 1.15 + u * 4.0);

	// Smooth grazing Fresnel prevents crossed shaft quads from ever showing hard edges
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.38);

	float fade = pow(edge, 1.60) * pow(along, 1.08) * smoothstep(0.0, 0.16, v) * facing;
	vec3 col = mix(outer_tint, ray_color.rgb, smoothstep(0.20, 0.85, edge));

	ALBEDO = col * intensity * band1 * band2 * dust_wave * fade * 1.45;
	ALPHA = clamp(intensity * fade * 2.4, 0.0, 0.65);
}
