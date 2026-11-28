shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D floor_image : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_image : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 land;
void vertex() {
	land=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	vec3 path=texture(track_image,land*.56).rgb;
	float detail=texture(floor_image,land*.13+vec2(.08,.34)).g;
	float broad=sin(land.x*.94+land.y*.31)+sin(land.y*1.91-land.x*.39)*.55;
	float verge=1.0-smoothstep(-1.50,.45,land.y+broad*.43);
	vec3 trail=mix(path*.64,vec3(.14,.127,.088),.19);
	vec3 moss=mix(vec3(.039,.049,.027),vec3(.16,.20,.077),smoothstep(.04,.35,detail));
	float flecks=texture(track_image,land*1.14+vec2(.14,.63)).r;
	ALBEDO=mix(trail,mix(moss,path*.42,.24),verge*(.60+.36*smoothstep(-1.,1.,broad)))+vec3(.023,.024,.012)*flecks;
	ROUGHNESS=mix(.95,.76,verge);
}
