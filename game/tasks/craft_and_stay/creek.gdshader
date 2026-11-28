shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform bool oily = false;
uniform float motion = 1.0;
varying vec2 creek;
void vertex(){ creek=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment(){
	float wave=sin(creek.x*3.2+sin(creek.y*3.4)+TIME*motion*.75);
	float glint=smoothstep(.80,.99,wave)*smoothstep(-.2,.75,sin(creek.y*5.0-creek.x*.43));
	vec3 base=vec3(.145,.30,.28);
	if(oily){
		float film=sin(creek.x*8.1+sin(creek.y*5.6)*4.);
		base=mix(vec3(.27,.21,.12),vec3(.29,.27,.35),smoothstep(-.65,.85,film));
	}
	ALBEDO=base+vec3(.12,.135,.12)*glint;
	ROUGHNESS=.36;
}
