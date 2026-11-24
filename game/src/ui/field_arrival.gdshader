shader_type canvas_item;

uniform float paper_mix : hint_range(0.0, 1.0) = 1.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float tone(vec3 rgb) {
	return dot(rgb, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec4 photograph = texture(TEXTURE, UV);
	vec2 d = TEXTURE_PIXEL_SIZE * 1.35;
	float gx = tone(texture(TEXTURE, UV + vec2(d.x, 0.0)).rgb) - tone(texture(TEXTURE, UV - vec2(d.x, 0.0)).rgb);
	float gy = tone(texture(TEXTURE, UV + vec2(0.0, d.y)).rgb) - tone(texture(TEXTURE, UV - vec2(0.0, d.y)).rgb);
	float pencil = clamp(length(vec2(gx, gy)) * 2.1, 0.0, 0.78);
	float shade = (1.0 - smoothstep(0.12, 0.86, tone(photograph.rgb))) * 0.22;
	vec3 sketch = mix(vec3(0.94, 0.90, 0.79), vec3(0.22, 0.24, 0.18), shade + pencil);
	COLOR = vec4(mix(photograph.rgb, sketch, paper_mix), photograph.a) * tint;
}
