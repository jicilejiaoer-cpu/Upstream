shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D old_print : source_color, filter_linear, repeat_disable;
uniform sampler2D new_print : source_color, filter_linear, repeat_disable;
uniform vec2 old_extent = vec2(1.0);
uniform vec2 new_extent = vec2(1.0);
uniform float restoration = 0.0;

vec4 etched(sampler2D source, vec2 extent, vec2 uv) {
	vec2 p = (uv - vec2(0.5, 1.0)) / extent + vec2(0.5, 1.0);
	if (any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) { return vec4(0.0); }
	vec4 ink = texture(source, p);
	return vec4(ink.rgb * ink.a, ink.a);
}

void fragment() {
	vec4 mixed_ink = mix(etched(old_print, old_extent, UV), etched(new_print, new_extent, UV), restoration);
	ALBEDO = mixed_ink.rgb / max(mixed_ink.a, 0.0001);
	ALPHA = mixed_ink.a * 0.98;
}
