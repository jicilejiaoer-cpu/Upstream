shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D photograph : source_color, filter_linear_mipmap, repeat_disable;
float tone(vec2 uv) {
	return dot(texture(photograph, uv).rgb, vec3(.299, .587, .114));
}
void fragment() {
	vec2 d = 2.4 / vec2(textureSize(photograph, 0));
	float gray = tone(UV);
	float soft = (tone(UV + d) + tone(UV - d) + tone(UV + vec2(d.x,-d.y)) + tone(UV - vec2(d.x,-d.y))) * .25;
	float ink = clamp((1.0-gray)*.63 + max(0.0,soft-gray)*2.9, 0.0, 1.0);
	ALBEDO = mix(vec3(.86,.80,.66), vec3(.22,.22,.18), ink);
	ROUGHNESS = .93;
}
