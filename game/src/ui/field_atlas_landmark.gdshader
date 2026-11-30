shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D old_print : source_color, filter_linear, repeat_disable;
uniform sampler2D new_print : source_color, filter_linear, repeat_disable;
uniform vec2 old_extent = vec2(1.0);
uniform vec2 new_extent = vec2(1.0);
uniform float restoration : hint_range(0.0, 1.0) = 0.0;
uniform float highlight : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec4 etched(sampler2D source, vec2 extent, vec2 uv) {
	vec2 p = (uv - vec2(0.5, 1.0)) / extent + vec2(0.5, 1.0);
	if (any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) { return vec4(0.0); }
	vec4 ink = texture(source, p);
	return vec4(ink.rgb * ink.a, ink.a);
}

void fragment() {
	// Organic ink-soak transition between historic and restored architectural prints
	float paper_grain = hash21(floor(UV * vec2(220.0, 160.0)));
	float soak = smoothstep(clamp(paper_grain * 0.28, 0.0, 0.28), clamp(paper_grain * 0.28 + 0.72, 0.72, 1.0), restoration);
	vec4 mixed_ink = mix(etched(old_print, old_extent, UV), etched(new_print, new_extent, UV), soak);
	vec3 col = mixed_ink.rgb / max(mixed_ink.a, 0.0001);

	// Subtle warm gilded-jade lift when hovered on the map
	vec3 lifted = mix(col, col * vec3(1.08, 1.05, 0.94) + vec3(0.04, 0.05, 0.03), highlight);
	ALBEDO = clamp(lifted, vec3(0.0), vec3(1.0));
	ALPHA = mixed_ink.a * mix(0.98, 1.0, highlight);
}
