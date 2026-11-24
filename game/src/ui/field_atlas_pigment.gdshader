shader_type canvas_item;
render_mode unshaded;

// The two registered prints differ only in the valley's forest and water washes.
uniform sampler2D clear_print : source_color, filter_linear, repeat_disable;
uniform float clarity = 0.0;

void fragment() {
	vec4 winter = texture(TEXTURE, UV);
	vec4 clear_water = texture(clear_print, UV);
	COLOR = vec4(clamp(mix(winter.rgb, clear_water.rgb, clarity), vec3(0.0), vec3(1.0)), winter.a);
}
