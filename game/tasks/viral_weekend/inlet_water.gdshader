shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 water_tone : source_color = vec4(0.27,0.48,0.46,1.0);
uniform float motion = 1.0;
uniform bool storm = false;
varying vec2 world_xz;
void vertex() {
	world_xz = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	float time = TIME * motion;
	float current = sin(world_xz.y*4.05 + sin(world_xz.x*1.61-time*.36)*.69 + time*.60);
	float fine = sin(world_xz.y*10.5 + world_xz.x*.63 + sin(world_xz.x*2.4)*1.15 - time*.57);
	float crest = smoothstep(.83,.995,current)*smoothstep(.02,.90,fine);
	float depth = smoothstep(-1.5,-13.0,world_xz.y);
	vec3 shallow = mix(water_tone.rgb,vec3(.118,.192,.125),.25);
	vec3 color = mix(shallow,water_tone.rgb*.76,depth)+vec3(.145,.168,.145)*crest*(.55+.45*depth);
	if (storm) {
		float film = sin(world_xz.x*5.35+sin(world_xz.y*4.25)*2.9+time*.66);
		float spill = (1.0-smoothstep(.6,3.15,distance(world_xz,vec2(-3.1,-3.05))));
		color = mix(color,mix(vec3(.105,.072,.041),vec3(.21,.15,.19),smoothstep(-.6,.88,film)),spill*.9);
	}
	ALBEDO = color;
	ROUGHNESS = 0.38;
	SPECULAR = 0.4;
}
