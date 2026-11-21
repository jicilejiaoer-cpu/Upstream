shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;

#include "res://src/world/qingshan/leaf_color.gdshaderinc"
uniform sampler2D boughs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 leaf = texture(boughs, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = .36;
	ALPHA_ANTIALIASING_EDGE = .26;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(boughs, 0));
	ALBEDO = leaf_pigment(leaf.rgb) * mix(vec3(.77),vec3(1.),COLOR.rgb);
	ROUGHNESS = .94;
}
