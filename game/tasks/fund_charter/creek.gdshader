shader_type spatial;
render_mode cull_disabled;
varying vec3 surface;
uniform vec3 shallow : source_color = vec3(0.39, 0.48, 0.39);
uniform vec3 deep : source_color = vec3(0.19, 0.29, 0.26);

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = surface.xz;
	float flow = p.x * 3.2 - TIME * 0.90 + sin(p.y * 5.0 + p.x * 0.37);
	float ripple = sin(flow) * 0.55 + sin(flow * 1.9 + p.y * 6.0) * 0.28;
	float channel = smoothstep(0.0, 1.05, abs(p.y - 4.2));
	ALBEDO = mix(deep, shallow, channel * 0.65 + ripple * 0.07);
	NORMAL_MAP = vec3(0.50 + ripple * 0.14, 0.50 + cos(flow + p.y) * 0.075, 1.0);
	ROUGHNESS = 0.25 + channel * 0.13;
	SPECULAR = 0.65;
}
