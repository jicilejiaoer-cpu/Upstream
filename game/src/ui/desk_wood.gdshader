shader_type spatial;
render_mode unshaded;
uniform sampler2D baked_wood : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 plank_uv;
void vertex() {
	vec3 desk = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	plank_uv = desk.xz / vec2(20.0, 13.0) + 0.5;
}
void fragment() {
	ALBEDO = texture(baked_wood, plank_uv).rgb;
}
