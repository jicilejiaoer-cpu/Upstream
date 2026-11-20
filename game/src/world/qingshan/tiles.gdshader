shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 shade : source_color = vec4(.24, .27, .295, 1.);
uniform vec4 weathered : source_color = vec4(.45, .475, .48, 1.);

void fragment() {
	vec3 tile = texture(tiles, UV).rgb;
	float value = dot(tile, vec3(.25, .62, .13));
	float broad = texture(tiles, UV * .075 + vec2(.28, .43)).g;
	float patina = smoothstep(.16, .74, value * .73 + broad * .27);
	vec3 ceramic = mix(shade.rgb, weathered.rgb, patina);
	float house_tint = clamp(dot(COLOR.rgb, vec3(.25,.62,.13)), 0., 1.);
	ALBEDO = ceramic * mix(.89, 1.09, house_tint);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = .38;
	ROUGHNESS = mix(.91, .71, patina);
	SPECULAR = .23;
}
