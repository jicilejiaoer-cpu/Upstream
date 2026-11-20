shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	float grain = texture(aggregate, UV * 1.65).r;
	float wear = texture(aggregate, UV * .13).g;
	float value = smoothstep(.20,.76,grain*.58+wear*.42);
	ALBEDO = mix(vec3(.265,.277,.276),vec3(.385,.387,.367),value);
	NORMAL_MAP = texture(relief, UV * 1.65).rgb;
	NORMAL_MAP_DEPTH = .16;
	ROUGHNESS = .92;
	SPECULAR = .14;
}
