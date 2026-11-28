shader_type spatial;
render_mode cull_disabled;
uniform float spring_time = 0.0;
varying vec2 bank;
void vertex() {
	bank = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float wave = sin(bank.y * 11.0 - spring_time * 2.0 + sin(bank.x * 3.4) * 1.1);
	float wind = sin(bank.x * 5.3 + bank.y * 2.4 + sin(bank.y * 3.9 + spring_time));
	float shine = smoothstep(.82, .99, wave) * smoothstep(.19, .93, wind);
	float deep = smoothstep(1.0, 18.0, -bank.y);
	ALBEDO = mix(vec3(.118, .238, .193), vec3(.077, .171, .173), deep) + vec3(.093, .126, .109) * shine;
	ROUGHNESS = .38;
	SPECULAR = .26;
}
