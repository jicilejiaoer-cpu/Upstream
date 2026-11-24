shader_type spatial;
render_mode cull_disabled, specular_disabled;

float speck(vec2 p) { return fract(sin(dot(p, vec2(47.04, 13.27))) * 1829.19); }
void fragment() {
	float deckle = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float grain = speck(floor(UV * vec2(670.0, 1030.0)));
	float fibres = speck(floor(UV * vec2(160.0, 1260.0)));
	float age = (1.0 - smoothstep(0.0, 0.049, deckle)) * (0.09 + grain * 0.035);
	ALBEDO = vec3(0.61, 0.56, 0.45) * (0.95 + grain * 0.045 + fibres * 0.027 - age);
	ROUGHNESS = 0.98;
}
