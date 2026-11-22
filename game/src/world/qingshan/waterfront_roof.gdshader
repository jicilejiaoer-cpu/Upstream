shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 metres;
void vertex() { metres = VERTEX.xz; }
void fragment() {
	float patina = dot(texture(grain,metres*vec2(.36,.17)).rgb,vec3(.24,.58,.18));
	float sheet = fract(sin(floor(metres.x/.85)*47.3)*315.7);
	vec3 zinc = mix(vec3(.235,.278,.298),vec3(.36,.40,.417),patina*.78+sheet*.15);
	ALBEDO = zinc;
	METALLIC = .52;
	ROUGHNESS = .37+.19*patina;
}
