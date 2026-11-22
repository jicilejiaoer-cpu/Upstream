shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool meadow = false;
varying vec2 ground;
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	float close = dot(texture(soil,ground*.62).rgb,vec3(.24,.6,.16));
	float patch = dot(texture(soil,ground*.054).rgb,vec3(.24,.6,.16));
	float variation = clamp((close-.34)*.8+(patch-.3)*1.9+.45,0.,1.);
	vec3 green = meadow ? vec3(.16,.255,.105) : vec3(.13,.26,.105);
	vec3 straw = meadow ? vec3(.41,.45,.20) : vec3(.34,.43,.19);
	ALBEDO = mix(green,straw,variation);
	ROUGHNESS = .93;
}
