shader_type canvas_item;

uniform vec4 ink_color : source_color = vec4(0.031, 0.047, 0.047, 0.68);
uniform bool fade_down = false;
uniform float curve_power : hint_range(0.5, 4.0) = 1.65;

void fragment() {
	float t = fade_down ? (1.0 - UV.y) : UV.y;
	float a = pow(clamp(t, 0.0, 1.0), curve_power);
	// Subtle horizontal vignette softening at extreme left/right edges
	float h_vignette = 0.88 + 0.12 * sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	COLOR = vec4(ink_color.rgb, ink_color.a * a * h_vignette);
}
