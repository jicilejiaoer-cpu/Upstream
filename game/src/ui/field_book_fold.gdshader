shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D survey : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float left_fold = 3.139;
uniform float right_fold = 3.139;
uniform float flat_print = 0.0;
// The native survey mesh is 8.33 units wide, with two spine-parallel creases.
const float HINGE = 8.33 / 6.0;

void vertex() {
	float angle = 0.0;
	float pivot = 0.0;
	if (VERTEX.x < -HINGE) { angle = -left_fold; pivot = -HINGE; }
	if (VERTEX.x > HINGE) { angle = right_fold; pivot = HINGE; }
	vec2 p = VERTEX.xy - vec2(pivot, 0.0);
	p.y *= 1.0 - 0.93 * smoothstep(1.8, 3.0, max(left_fold, right_fold));
	mat2 turn = mat2(vec2(cos(angle),sin(angle)), vec2(-sin(angle),cos(angle)));
	VERTEX.xy = turn * p + vec2(pivot, 0.0);
	// Keep the outside wing on top of the folded letter until it leaves the centre.
	if (UV.x < 0.3333) { VERTEX.y += 0.014 * smoothstep(1.7, 3.12, left_fold); }
	if (UV.x > 0.6667) { VERTEX.y += 0.038 * smoothstep(1.7, 3.12, right_fold); }
	NORMAL.xy = turn * NORMAL.xy;
}

void fragment() {
	vec3 ink = texture(survey, UV).rgb;
	// A trace of the other side's ink shows through the thin stock during the fold.
	vec3 face = FRONT_FACING ? ink : mix(vec3(0.65, 0.57, 0.41), ink, 0.20);
	ALBEDO = face * (1.0 - flat_print);
	EMISSION = face * flat_print;
	ROUGHNESS = 1.0;
}
