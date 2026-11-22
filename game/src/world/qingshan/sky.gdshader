shader_type sky;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform float sunset : hint_range(0.,1.) = 0.;
uniform float dusk : hint_range(0.,1.) = 0.;
uniform float mist : hint_range(0.,1.) = 0.;

void sky() {
	vec2 uv = SKY_COORDS + vec2(.35,0.);
	vec3 photo = textureLod(panorama, uv, .6).rgb;
	// Preserve the photographed cloud edges while grading the clear air separately.
	float clear = smoothstep(.025,.25,photo.b-photo.r);
	vec3 blue = mix(vec3(.39,.62,.81),vec3(.16,.40,.69),smoothstep(.015,.54,EYEDIR.y));
	vec3 day = mix(photo, blue*(.72+.36*photo.b),clear*.85);
	float horizon = pow(1.0 - clamp(EYEDIR.y, 0., 1.), 2.5);
	day = mix(vec3(dot(day, vec3(.22,.64,.14))), day, 1.16);
	day = mix(day,vec3(.68,.80,.89),.11*pow(1.-clamp(EYEDIR.y*1.55,0.,1.),3.));
	float cloud = dot(day, vec3(.25,.62,.13));
	vec3 evening = mix(vec3(.22,.32,.47), vec3(.93,.66,.44), horizon);
	vec3 afterglow = mix(vec3(.12,.17,.28), vec3(.60,.46,.48), horizon);
	vec3 overcast = mix(vec3(.46,.53,.55), vec3(.72,.77,.75), horizon);
	day = mix(day, evening*(.60+.49*cloud), sunset*.70);
	day = mix(day, afterglow*(.68+.35*cloud), dusk*.92);
	COLOR = mix(day, overcast*(.81+.23*cloud), mist*.92);
}
