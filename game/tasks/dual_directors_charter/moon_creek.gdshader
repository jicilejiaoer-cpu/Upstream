shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float motion=1.0;
varying vec2 creek;
void vertex(){creek=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;}
void fragment(){
	float t=TIME*motion*.46;
	float outgoing=sin(creek.y*6.1+sin(creek.x*1.81+t)*.67-t);
	float silky=sin(creek.x*3.37+creek.y*.87+sin(creek.y*2.40)*.55);
	float gleam=smoothstep(.86,.995,outgoing)*smoothstep(.13,.9,silky);
	float depth=smoothstep(1.,16.,-creek.y);
	ALBEDO=mix(vec3(.035,.096,.093),vec3(.025,.059,.068),depth)+vec3(.115,.172,.165)*gleam;
	ROUGHNESS=.47;
	SPECULAR=.23;
}
