shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 dust = texture(soil, UV).rgb;
	float grain = dot(dust, vec3(0.30, 0.56, 0.14));
	vec3 earth = mix(vec3(grain), dust, 0.24) * vec3(1.06, 1.03, 0.96);
	float wear = texture(soil, UV * 0.33 + 0.24).g;
	float edge = clamp(UV2.x + (wear - 0.32) * 0.30, 0.0, 1.0);
	vec3 grass = texture(verge, UV * 0.72).rgb;
	ALBEDO = mix(mix(earth, grass, 0.44), earth, smoothstep(0.14, 0.87, edge));
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.02, 0.82, edge);
}
