shader_type spatial;
render_mode unshaded;
uniform sampler2D canopy : source_color, repeat_enable, filter_linear_mipmap;
uniform bool night = false;
varying vec3 world_point;
void vertex() {
	world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 uv=vec2(world_point.x,world_point.y*.83+world_point.z*.15);
	float flecks=texture(canopy,uv*.16).g+texture(canopy,uv*.053).r*.55;
	float sun=.5+.5*sin(uv.x*.38+uv.y*.28);
	vec3 wood=mix(vec3(.045,.093,.060),vec3(.175,.261,.151),smoothstep(.03,.4,flecks)*.8+sun*.17);
	float haze=smoothstep(26.,60.,-world_point.z);
	wood=mix(wood,vec3(.20,.29,.255),haze*.64);
	ALBEDO=wood*(night?.32:1.0);
}
