shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lime : source_color;
uniform vec4 earth : source_color;
uniform vec4 damp : source_color;
uniform float wear = 0.45;
uniform float courses = 0.0;
varying vec3 local_pos;
varying vec3 face;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 4375.545);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash2(i), hash2(i + vec2(1,0)), f.x),
		mix(hash2(i + vec2(0,1)), hash2(i + vec2(1,1)), f.x), f.y);
}
void vertex() {
	local_pos = VERTEX;
	face = NORMAL;
}
void fragment() {
	vec2 p = abs(face.x) > abs(face.z) ? local_pos.zy : local_pos.xy;
	if (abs(face.y) > 0.75) { p = local_pos.xz; }
	float patches = 0.48 * noise(p * 0.6) + 0.27 * noise(p * 1.7) +
		0.17 * noise(p * 5.1) + 0.08 * noise(p * 13.3);
	float mottled = smoothstep(wear - 0.025, wear + 0.025, patches);
	float base_stain = 1.0 - smoothstep(0.12, 0.48 + patches * 1.1, local_pos.y);
	float band = fract((p.y + 0.09 * noise(vec2(p.x * 0.63, p.y * 0.3))) * 3.7);
	float runoff = noise(p * vec2(3.8, 0.55));
	vec3 color = mix(earth.rgb, lime.rgb, mottled);
	color = mix(color, damp.rgb, base_stain * (0.44 + 0.43 * runoff));
	float grit = dot(texture(grain, p / 2.1).rgb, vec3(0.33));
	ALBEDO = color * (0.69 + 0.23 * patches + 0.33 * grit + 0.09 * runoff)
		* (1.0 - courses * (1.0 - smoothstep(0.015, 0.11, band)));
	ROUGHNESS = 0.97;
	SPECULAR = 0.12;
}
