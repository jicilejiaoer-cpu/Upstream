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
	float pencil = clamp(length(vec2(gx, gy)) * 2.05, 0.0, 0.76);
	float luma = tone(photograph.rgb);
	float shade = (1.0 - smoothstep(0.12, 0.86, luma)) * 0.24;
	// Warm aged silk paper blended with Song-dynasty pine-ink & subtle malachite wash.
	vec3 silk = vec3(0.95, 0.92, 0.82);
	vec3 mineral_ink = mix(vec3(0.14, 0.27, 0.25), vec3(0.20, 0.24, 0.19), smoothstep(0.25, 0.75, luma));
	vec3 sketch = mix(silk, mineral_ink, shade + pencil);
	COLOR = vec4(mix(photograph.rgb, sketch, paper_mix), photograph.a) * tint;
}
