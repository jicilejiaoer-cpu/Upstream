shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float opacity = 1.0 - smoothstep(0.18, 0.70, UV.x);
	COLOR = vec4(vec3(0.933, 0.933, 0.886), opacity);
}
