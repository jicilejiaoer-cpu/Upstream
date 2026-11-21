shader_type spatial;
render_mode cull_disabled, unshaded;
void vertex() {
	float phase = INSTANCE_CUSTOM.y * 6.28318;
	float dir = INSTANCE_CUSTOM.x < .5 ? -1. : 1.;
	float a = phase + TIME * dir * (.055 + .045 * INSTANCE_CUSTOM.z);
	vec2 radial = vec2(cos(a), sin(a));
	vec2 forward = vec2(-radial.y,radial.x)*dir;
	float radius = 100. + 94.*INSTANCE_CUSTOM.z;
	vec3 bird = VERTEX * (.85+.55*INSTANCE_CUSTOM.w);
	bird.y += abs(bird.x)*sin(TIME*(4.8+2.2*INSTANCE_CUSTOM.z)+phase)*(.24+.16*sin(TIME*.45+phase));
	vec2 offset = radial*radius + vec2(-forward.y,forward.x)*bird.x + forward*bird.z;
	VERTEX = vec3(offset.x,bird.y+5.5*sin(a*2.+phase),offset.y);
}
void fragment() {
	ALBEDO = vec3(.73,.76,.72);
}
