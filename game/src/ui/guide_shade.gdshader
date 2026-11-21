shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float bottom = smoothstep(0.72, 1.0, UV.y);
	float top = 1.0 - smoothstep(0.0, 0.15, UV.y);
	COLOR = vec4(0.044, 0.078, 0.069, bottom * 0.75 + top * 0.18);
}
