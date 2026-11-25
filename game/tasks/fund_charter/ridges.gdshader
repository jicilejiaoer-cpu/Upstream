shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 ground;
uniform vec4 pine : source_color = vec4(.31,.39,.33,1.);
uniform vec4 haze : source_color = vec4(.63,.69,.65,1.);

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec4 seeds = vec4(0., 1., 57., 58.) + cell.x + cell.y*57.;
	vec4 v = fract(sin(seeds) * 4375.13);
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y);
}
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = ground.xz + ground.y * vec2(.38,.22);
	float forest = .56*noise2(p*.17) + .29*noise2(p*.73) + .15*noise2(p*2.95);
	float depth = smoothstep(45.,136.,length(ground.xz));
	ALBEDO = mix(pine.rgb*(.63+.72*forest),haze.rgb, .12 + .68*depth);
}
