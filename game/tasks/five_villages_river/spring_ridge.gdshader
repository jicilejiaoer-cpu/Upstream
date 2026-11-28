shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D canopy: source_color, repeat_enable, filter_linear_mipmap;
uniform float mist = 0.0;
varying vec3 place;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = vec2(place.x, place.y * .92 + place.z * .18);
	float crown = texture(canopy, uv * .083).g;
	float patch = texture(canopy, uv * .031).r;
	float sun = .5 + .5 * sin(uv.x * .32 + uv.y * .53);
	float leaves = clamp(crown * 1.2 + patch * .36 + sun * .19, 0., 1.);
	vec3 slope = mix(vec3(.040, .085, .064), vec3(.161, .240, .153), leaves);
	ALBEDO = mix(slope, vec3(.28, .385, .333), mist);
}
