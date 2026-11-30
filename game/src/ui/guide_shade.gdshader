shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float bottom = smoothstep(0.68, 1.0, UV.y);
	float top = 1.0 - smoothstep(0.0, 0.18, UV.y);
	float side = pow(abs(UV.x - 0.5) * 2.0, 2.4) * 0.16;
	vec3 jade_ink = mix(vec3(0.042, 0.095, 0.092), vec3(0.028, 0.064, 0.062), bottom);
	COLOR = vec4(jade_ink, clamp(bottom * 0.72 + top * 0.16 + side, 0.0, 0.82));
}
